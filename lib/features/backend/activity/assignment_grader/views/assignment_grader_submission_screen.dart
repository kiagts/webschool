import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:file_saver/file_saver.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:skulhub/utils/helpers/markdown_helper.dart';
import 'package:universal_platform/universal_platform.dart';
import '../controllers/assignment_grader_submission_controller.dart';

class AssignmentGraderSubmissionScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;
  const AssignmentGraderSubmissionScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<AssignmentGraderSubmissionScreen> createState() => _AssignmentGraderSubmissionScreenState();
}

class _AssignmentGraderSubmissionScreenState extends State<AssignmentGraderSubmissionScreen> {
  final Rxn user = Get.find<UserController>().userData;
  late final AssignmentGraderSubmissionController controller;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);
  String displayedFeedback = ''; // For typewriter animation
  final GlobalKey<FormBuilderState> _formKey = GlobalKey<FormBuilderState>();

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      AssignmentGraderSubmissionController(activity: widget.activity, programId: widget.programId, classroomId: widget.classroomId),
      tag: widget.activity.id,
    );
    // Listen to feedbackStream for typewriter effect
    controller.feedbackStream.listen((feedback) {
      if (controller.isStreaming.value) {
        _updateDisplayedFeedback(feedback);
      } else {
        setState(() {
          displayedFeedback = feedback;
        });
      }
    });
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    // Adjust the threshold as needed (e.g., when title is out of view)
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  void _updateDisplayedFeedback(String feedback) async {
    // Simple typewriter effect: append characters gradually
    for (int i = displayedFeedback.length; i <= feedback.length; i++) {
      if (!mounted) return;
      setState(() {
        displayedFeedback = feedback.substring(0, i);
      });
      await Future.delayed(const Duration(milliseconds: 10)); // Adjust speed
    }
  }

  // Copy feedback to clipboard
  void _copyFeedback() {
    final feedback = controller.feedbackStream.value.isNotEmpty ? controller.feedbackStream.value : controller.submission.value?.feedback ?? '';
    if (feedback.isNotEmpty) {
      Clipboard.setData(ClipboardData(text: feedback));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Feedback copied to clipboard')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No feedback available to copy')),
      );
    }
  }

  // Parse inline Markdown for bold and italic
  List<pw.TextSpan> _parseInlineMarkdown(String text) {
    final spans = <pw.TextSpan>[];
    final regex = RegExp(r'(\*\*|__)(.*?)\1|(\*|_)(.*?)\3');
    int lastEnd = 0;

    for (final match in regex.allMatches(text)) {
      // Add plain text before the match
      if (match.start > lastEnd) {
        spans.add(pw.TextSpan(text: text.substring(lastEnd, match.start)));
      }

      // Handle bold (**text** or __text__)
      if (match.group(1) != null) {
        spans.add(
          pw.TextSpan(
            text: match.group(2),
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
        );
      }
      // Handle italic (*text* or _text_)
      else if (match.group(3) != null) {
        spans.add(
          pw.TextSpan(
            text: match.group(4),
            style: pw.TextStyle(fontStyle: pw.FontStyle.italic),
          ),
        );
      }

      lastEnd = match.end;
    }

    // Add remaining plain text
    if (lastEnd < text.length) {
      spans.add(pw.TextSpan(text: text.substring(lastEnd)));
    }

    return spans;
  }

  // Export feedback to PDF
  Future<void> _exportToPdf() async {
    final feedback = controller.feedbackStream.value.isNotEmpty ? controller.feedbackStream.value : controller.submission.value?.feedback ?? '';
    final submission = controller.submission.value;
    if (feedback.isEmpty && submission == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No submission or feedback available to export')),
        );
      }
      return;
    }

    try {
      final pdf = pw.Document();
      final List<pw.Widget> contentWidgets = [];
      final List<List<String>> tableRows = [];
      List<String>? headerRow;
      bool inTable = false;

      contentWidgets.add(
        pw.Text(
          'Assignment Grader Report',
          style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
        ),
      );
      contentWidgets.add(pw.SizedBox(height: 10));

      final student = controller.userController.userData.value;
      contentWidgets.add(
        pw.Text(
          'Submission from: ${student?.name ?? 'Unknown'}',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
      );
      contentWidgets.add(pw.SizedBox(height: 10));

      if (controller.submission.value?.content != null && controller.submission.value!.content!.isNotEmpty) {
        final paragraphs = controller.submission.value!.content!.split('\n\n');
        for (var paragraph in paragraphs) {
          contentWidgets.add(
            pw.Paragraph(
              text: paragraph.trim(),
              style: const pw.TextStyle(fontSize: 12),
            ),
          );
          contentWidgets.add(pw.SizedBox(height: 8));
        }
      }
      contentWidgets.add(pw.SizedBox(height: 20));

      contentWidgets.add(
        pw.Text(
          'Feedback',
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
        ),
      );
      contentWidgets.add(pw.SizedBox(height: 10));

      for (var line in feedback.split('\n')) {
        line = line.trim();
        if (line.startsWith('# ')) {
          contentWidgets.add(
            pw.Text(
              line.replaceFirst('# ', ''),
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          );
          contentWidgets.add(pw.SizedBox(height: 8));
        } else if (line.startsWith('## ')) {
          contentWidgets.add(
            pw.Text(
              line.replaceFirst('## ', ''),
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
          );
          contentWidgets.add(pw.SizedBox(height: 8));
        } else if (line.startsWith('|') && line.endsWith('|')) {
          if (line.contains('---')) {
            inTable = true;
            continue; // Skip the delimiter row
          }
          if (!inTable && headerRow == null) {
            // Capture the header row (first row before delimiter)
            headerRow = line.substring(1, line.length - 1).split('|').map((e) => e.trim()).toList();
          } else if (inTable) {
            // Capture data rows
            final cells = line.substring(1, line.length - 1).split('|').map((e) => e.trim()).toList();
            tableRows.add(cells);
          }
        } else if (line.isNotEmpty && !inTable) {
          if (line.startsWith('☐')) {
            final text = line.substring(2).trim();
            contentWidgets.add(
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(left: 10, right: 5),
                    child: pw.Text('☐', style: const pw.TextStyle(fontSize: 12)),
                  ),
                  pw.Flexible(
                    child: pw.RichText(
                      text: pw.TextSpan(
                        children: _parseInlineMarkdown(text),
                        style: const pw.TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
            );
          } else {
            contentWidgets.add(
              pw.RichText(
                text: pw.TextSpan(
                  children: _parseInlineMarkdown(line),
                  style: const pw.TextStyle(fontSize: 12),
                ),
              ),
            );
          }
          contentWidgets.add(pw.SizedBox(height: 4));
        }
      }

      if (tableRows.isNotEmpty && headerRow != null) {
        // Debug: Print table rows to verify content
        debugPrint('Header row: $headerRow');
        debugPrint('Table rows: $tableRows');

        // Determine the maximum number of columns
        int maxColumns = headerRow.length;

        // Ensure all rows have the same number of columns by padding with empty strings
        for (var row in tableRows) {
          while (row.length < maxColumns) {
            row.add('');
          }
        }

        // Dynamically create column widths (equal distribution)
        final columnWidths = <int, pw.TableColumnWidth>{};
        for (int i = 0; i < maxColumns; i++) {
          columnWidths[i] = const pw.FlexColumnWidth(1);
        }

        contentWidgets.add(
          pw.Table(
            border: pw.TableBorder.all(),
            columnWidths: columnWidths,
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: PdfColors.grey300),
                children: headerRow
                    .map(
                      (cell) => pw.Padding(
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.Text(
                          cell.isEmpty ? ' ' : cell,
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                    )
                    .toList(),
              ),
              ...tableRows.map(
                (row) => pw.TableRow(
                  children: row
                      .map(
                        (cell) => pw.Padding(
                          padding: const pw.EdgeInsets.all(4),
                          child: pw.RichText(
                            text: pw.TextSpan(
                              children: _parseInlineMarkdown(cell.isEmpty ? ' ' : cell),
                              style: const pw.TextStyle(fontSize: 10),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        );
        contentWidgets.add(pw.SizedBox(height: 10));
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) => contentWidgets,
        ),
      );

      final pdfBytes = await pdf.save();

      if (kIsWeb) {
        await FileSaver.instance.saveFile(
          name: 'feedback_${student?.name ?? 'unknown'}_${DateTime.now().millisecondsSinceEpoch}',
          bytes: pdfBytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
      } else {
        final saveAs = await FileSaver.instance.saveAs(
          name: 'feedback_${student?.name ?? 'unknown'}_${DateTime.now().millisecondsSinceEpoch}',
          bytes: pdfBytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );

        if (saveAs == null) return;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Feedback exported to PDF')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export to PDF: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    Get.delete<AssignmentGraderSubmissionController>(tag: widget.activity.id);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        backgroundColor: Theme.of(context).cardColor,
        body: controller.firstLoading.value
            ? LoadingAnimationWidget()
            : CustomScrollView(
                controller: _scrollController,
                slivers: [
                  SliverAppBar(
                    pinned: true,
                    centerTitle: false,
                    titleSpacing: 0,
                    automaticallyImplyLeading: false,
                    title: ValueListenableBuilder<bool>(
                      valueListenable: _showTitleInAppBar,
                      builder: (context, showTitle, _) {
                        return showTitle
                            ? Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                                ),
                                child: Text(
                                  widget.activity.title,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              )
                            : const SizedBox.shrink();
                      },
                    ),
                    actions: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: kSpacing),
                        child: IconButton(
                          onPressed: () => AppRoutes.goBack(context: context),
                          icon: Icon(
                            EvaIcons.close,
                            size: 24,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: kSpacing,
                        horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Assignment Header
                          Text(
                            widget.activity.title,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if ((widget.activity.briefDescription ?? '') != '')
                            Text(
                              widget.activity.briefDescription ?? '',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                fontWeight: FontWeight.w400,
                              ),
                            ),

                          Padding(
                            padding: const EdgeInsets.only(top: kSpacing * 2),
                            child: Text(
                              '${AppHelper.translate('assignment_detail').toSentenceCase()}:',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          // Assignment Details
                          Text(
                            widget.activity.aiAssignmentGraderDetails ?? '',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                            ),
                          ),

                          if ((widget.activity.aiRubricItems ?? []).isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.only(top: kSpacing * 2),
                              child: Text(
                                '${AppHelper.translate('rubric').toSentenceCase()}:',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                border: TableBorder.all(
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2),
                                  width: 1,
                                ),
                                columnSpacing: 16,
                                columns: [
                                  DataColumn(
                                    label: Text(
                                      AppHelper.translate('content').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                                      ),
                                    ),
                                  ),
                                  DataColumn(
                                    label: Text(
                                      AppHelper.translate('description').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                                      ),
                                    ),
                                  ),
                                  DataColumn(
                                    label: Text(
                                      AppHelper.translate('score').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                                      ),
                                    ),
                                  ),
                                ],
                                rows: widget.activity.aiRubricItems!
                                    .map(
                                      (item) => DataRow(
                                        cells: [
                                          DataCell(
                                            Text(
                                              item.content ?? '',
                                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                              ),
                                            ),
                                          ),
                                          DataCell(
                                            Text(
                                              item.description ?? '',
                                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                              ),
                                            ),
                                          ),
                                          DataCell(
                                            Text(
                                              item.score.toString() ?? '',
                                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],

                          if (controller.submission.value == null) ...[
                            Padding(
                              padding: const EdgeInsets.only(top: 20),
                              child: FormBuilder(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate('submit_your_work'),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    Text(
                                      AppHelper.translate('please_submit_your_work'),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: kSpacing),
                                    FormBuilderTextField(
                                      name: 'submission',
                                      controller: controller.submissionTextController,
                                      decoration: AppDecoration.customInputDecoration(
                                        context,
                                        //labelText: AppHelper.translate('submission').toTitleCase(),
                                        hintText: AppHelper.translate('enter_your_submission').toSentenceCase(),
                                      ),
                                      style: AppDecoration.inputTextStyle(context),
                                      maxLines: 5,
                                      validator: FormBuilderValidators.required(
                                        errorText: AppHelper.translate('required'),
                                      ),
                                    ),
                                    const SizedBox(height: kSpacing),
                                    Align(
                                      alignment: Alignment.topRight,
                                      child: DynamicButton(
                                        isLoading: controller.isLoading.value,
                                        onTap: () {
                                          if (_formKey.currentState?.saveAndValidate() ?? false) {
                                            controller.submitAssignment(context);
                                          }
                                        },
                                        builder: (isHovered) => Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              EvaIcons.paperPlaneOutline,
                                              color: Colors.white,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              AppHelper.translate('submit').toTitleCase(),
                                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                                                color: Colors.white,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                        backgroundColor: Theme.of(context).colorScheme.primary,
                                        hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                                        padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ] else if (controller.submission.value != null) ...[
                            const SizedBox(height: kSpacing),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Your submission:',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: kSpacing),
                                Text(
                                  controller.submission.value?.content ?? 'No submission yet',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: kSpacing * 3),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Feedback',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: kSpacing),
                                Markdown(
                                  data: controller.isStreaming.value
                                      ? displayedFeedback
                                      : controller.feedbackStream.value.isNotEmpty
                                      ? controller.feedbackStream.value
                                      : controller.submission.value?.feedback ?? '',
                                  styleSheet: MarkdownHelper.markdownStyleSheet(context),
                                  padding: EdgeInsets.zero,
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                ),
                                if (controller.errorMessage.value.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.all(kSpacing),
                                    child: Text(
                                      controller.errorMessage.value,
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                                        color: Colors.red,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: kSpacing),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    DynamicButton(
                                      isLoading: false,
                                      onTap: _copyFeedback,
                                      builder: (isHovered) => Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            EvaIcons.copyOutline,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            AppHelper.translate('copy').toTitleCase(),
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                              color: Colors.white,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                      backgroundColor: Theme.of(context).colorScheme.primary,
                                      hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                                      padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    const SizedBox(width: kSpacing),
                                    DynamicButton(
                                      isLoading: false,
                                      onTap: _exportToPdf,
                                      builder: (isHovered) => Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            EvaIcons.fileTextOutline,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            AppHelper.translate('export_pdf').toTitleCase(),
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                              color: Colors.white,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                      backgroundColor: Theme.of(context).colorScheme.primary,
                                      hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                                      padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
