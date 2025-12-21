import 'dart:async';
import 'dart:math';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:remixicon_updated/remixicon_updated.dart';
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
  final ValueNotifier<bool> _isScrolled = ValueNotifier<bool>(false);

  String displayedFeedback = ''; // For typewriter animation
  final GlobalKey<FormBuilderState> _formKey = GlobalKey<FormBuilderState>();

  // --- Theme Colors (Matching Management Screen) ---
  static const Color _gradientStart = Color(0xFF6A82FB);
  static const Color _gradientEnd = Color(0xFFFC5C7D);
  static const Color _accentGreen = Color(0xFF00C853);
  static const Color _accentOrange = Color(0xFFFFAB00);
  static const Color _accentBlue = Color(0xFF6A82FB);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      AssignmentGraderSubmissionController(activity: widget.activity, programId: widget.programId, classroomId: widget.classroomId),
      tag: widget.activity.id,
    );

    // Typewriter effect listener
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
    final isScrolled = _scrollController.offset > 50;
    if (_isScrolled.value != isScrolled) {
      _isScrolled.value = isScrolled;
    }
  }

  void _updateDisplayedFeedback(String feedback) async {
    for (int i = displayedFeedback.length; i <= feedback.length; i++) {
      if (!mounted) return;
      setState(() {
        displayedFeedback = feedback.substring(0, i);
      });
      await Future.delayed(const Duration(milliseconds: 10));
    }
  }

  // --- LOCAL HELPERS ---

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.any, allowMultiple: false);
    if (result != null && result.files.isNotEmpty) {
      controller.setUploadedFile(result.files.first);
    }
  }

  String _formatBytes(int bytes, [int decimals = 2]) {
    if (bytes <= 0) return "0 B";
    const suffixes = ["B", "KB", "MB", "GB", "TB", "PB", "EB", "ZB", "YB"];
    var i = (log(bytes) / log(1024)).floor();
    return '${(bytes / pow(1024, i)).toStringAsFixed(decimals)} ${suffixes[i]}';
  }

  // --- EXPORT PDF LOGIC ---

  void _copyFeedback() {
    final feedback = controller.feedbackStream.value.isNotEmpty ? controller.feedbackStream.value : controller.submission.value?.feedback ?? '';

    if (feedback.isNotEmpty) {
      Clipboard.setData(ClipboardData(text: feedback));
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Feedback copied to clipboard')));
    }
  }

  List<pw.TextSpan> _parseInlineMarkdown(String text) {
    final spans = <pw.TextSpan>[];
    final regex = RegExp(r'(\*\*|__)(.*?)\1|(\*|_)(.*?)\3');
    int lastEnd = 0;

    for (final match in regex.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(pw.TextSpan(text: text.substring(lastEnd, match.start)));
      }
      if (match.group(1) != null) {
        spans.add(
          pw.TextSpan(
            text: match.group(2),
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
        );
      } else if (match.group(3) != null) {
        spans.add(
          pw.TextSpan(
            text: match.group(4),
            style: pw.TextStyle(fontStyle: pw.FontStyle.italic),
          ),
        );
      }
      lastEnd = match.end;
    }
    if (lastEnd < text.length) {
      spans.add(pw.TextSpan(text: text.substring(lastEnd)));
    }
    return spans;
  }

  Future<void> _exportToPdf() async {
    final feedback = controller.feedbackStream.value.isNotEmpty ? controller.feedbackStream.value : controller.submission.value?.feedback ?? '';
    final submission = controller.submission.value;

    if (feedback.isEmpty && submission == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nothing to export')));
      return;
    }

    try {
      final pdf = pw.Document();
      final List<pw.Widget> contentWidgets = [];
      final List<List<String>> tableRows = [];
      List<String>? headerRow;
      bool inTable = false;

      contentWidgets.add(pw.Text('Assignment Report', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)));
      contentWidgets.add(pw.SizedBox(height: 10));

      final student = controller.userController.userData.value;
      contentWidgets.add(pw.Text('Student: ${student?.name ?? 'Unknown'}', style: pw.TextStyle(fontSize: 14)));
      contentWidgets.add(pw.SizedBox(height: 10));

      if (submission?.content != null) {
        contentWidgets.add(pw.Text('Submission:', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)));
        contentWidgets.add(pw.Paragraph(text: submission!.content!.trim(), style: const pw.TextStyle(fontSize: 12)));
        contentWidgets.add(pw.SizedBox(height: 20));
      }

      contentWidgets.add(pw.Text('AI Feedback:', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)));
      contentWidgets.add(pw.SizedBox(height: 10));

      for (var line in feedback.split('\n')) {
        line = line.trim();
        if (line.startsWith('# ')) {
          contentWidgets.add(pw.Text(line.replaceFirst('# ', ''), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)));
        } else if (line.startsWith('## ')) {
          contentWidgets.add(pw.Text(line.replaceFirst('## ', ''), style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)));
        } else if (line.startsWith('|') && line.endsWith('|')) {
          if (line.contains('---')) {
            inTable = true;
            continue;
          }
          if (!inTable && headerRow == null) {
            headerRow = line.substring(1, line.length - 1).split('|').map((e) => e.trim()).toList();
          } else if (inTable) {
            final cells = line.substring(1, line.length - 1).split('|').map((e) => e.trim()).toList();
            tableRows.add(cells);
          }
        } else if (line.isNotEmpty && !inTable) {
          contentWidgets.add(
            pw.RichText(
              text: pw.TextSpan(children: _parseInlineMarkdown(line), style: const pw.TextStyle(fontSize: 12)),
            ),
          );
          contentWidgets.add(pw.SizedBox(height: 4));
        }
      }

      // Add Table if exists
      if (tableRows.isNotEmpty && headerRow != null) {
        contentWidgets.add(pw.SizedBox(height: 10));
        int maxColumns = headerRow.length;
        for (var row in tableRows) {
          while (row.length < maxColumns) row.add('');
        }
        final columnWidths = <int, pw.TableColumnWidth>{};
        for (int i = 0; i < maxColumns; i++) columnWidths[i] = const pw.FlexColumnWidth(1);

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
                        child: pw.Text(cell, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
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
                            text: pw.TextSpan(children: _parseInlineMarkdown(cell), style: const pw.TextStyle(fontSize: 10)),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        );
      }

      pdf.addPage(pw.MultiPage(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(32), build: (pw.Context context) => contentWidgets));
      final pdfBytes = await pdf.save();

      await FileSaver.instance.saveFile(
        name: 'feedback_${DateTime.now().millisecondsSinceEpoch}',
        bytes: pdfBytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );

      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Export successful')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  @override
  void dispose() {
    Get.delete<AssignmentGraderSubmissionController>(tag: widget.activity.id);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _isScrolled.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final padding = EdgeInsets.symmetric(
      horizontal: isDesktop ? desktopContentPadding : kSpacing,
      vertical: kSpacing,
    );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      extendBodyBehindAppBar: true,
      body: Obx(() {
        if (controller.firstLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        final submission = controller.submission.value;
        final isSubmitted = submission != null;
        final hasFeedback = controller.feedbackStream.value.isNotEmpty || (submission?.feedback?.isNotEmpty ?? false);

        return CustomScrollView(
          controller: _scrollController,
          slivers: [
            // --- 1. Transparent AppBar (Same as Management Screen) ---
            ValueListenableBuilder<bool>(
              valueListenable: _isScrolled,
              builder: (context, scrolled, _) {
                return SliverAppBar(
                  pinned: true,
                  floating: false,
                  elevation: scrolled ? 1 : 0,
                  backgroundColor: scrolled ? theme.cardColor : Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  leading: Container(
                    margin: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: scrolled ? Colors.transparent : theme.cardColor.withOpacity(0.5),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      onPressed: () => AppRoutes.goBack(context: context),
                      icon: Icon(EvaIcons.arrowBack, color: theme.colorScheme.onSurface),
                    ),
                  ),
                  centerTitle: true,
                  title: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: scrolled ? 1.0 : 0.0,
                    child: Text(
                      widget.activity.title,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                );
              },
            ),

            // --- 2. Body Content ---
            SliverToBoxAdapter(
              child: Padding(
                padding: padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title Header
                    Text(
                      widget.activity.title,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // 1. Status Card (Gradient - Mimicking Management Screen)
                    _buildStatusCard(context, isSubmitted),
                    const SizedBox(height: 24),

                    // 2. Info Accordion (With Description Inside)
                    _buildInfoCard(context),
                    const SizedBox(height: 24),

                    // 3. Submission Area
                    if (!isSubmitted) _buildSubmissionForm(context) else _buildSubmittedView(context, submission),

                    const SizedBox(height: 24),

                    // 4. Feedback Section
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      child: hasFeedback
                          ? _buildFeedbackSection(context)
                          : (isSubmitted && controller.isStreaming.value)
                          ? _buildStreamingPlaceholder(context)
                          : const SizedBox.shrink(),
                    ),

                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  // --- WIDGET COMPONENTS ---

  Widget _buildStatusCard(BuildContext context, bool isSubmitted) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_gradientStart, _gradientEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _gradientStart.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(isSubmitted ? EvaIcons.checkmarkCircle2 : EvaIcons.clockOutline, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Submission Status",
                  style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  isSubmitted ? "Submitted & Graded" : "Pending Submission",
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.dividerColor.withOpacity(0.1)),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          childrenPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(EvaIcons.bookOpenOutline, color: Colors.amber, size: 20),
          ),
          title: const Text("Assignment Details & Rubric", style: TextStyle(fontWeight: FontWeight.bold)),
          children: [
            Divider(color: theme.dividerColor.withOpacity(0.1)),
            const SizedBox(height: 16),

            // Overview (Description moved here per request)
            _buildLabel(context, "Overview"),
            Text(
              widget.activity.briefDescription ?? "No overview provided.",
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
            const SizedBox(height: 20),

            // Details
            _buildLabel(context, "Details"),
            Text(
              widget.activity.aiAssignmentGraderDetails ?? "No details provided.",
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
            const SizedBox(height: 24),

            // Rubric Table
            if ((widget.activity.aiRubricItems ?? []).isNotEmpty) ...[
              _buildLabel(context, "Rubric"),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: theme.dividerColor.withOpacity(0.2)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: widget.activity.aiRubricItems!.map((item) {
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.1))),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(item.content ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: Text(item.description ?? '', style: TextStyle(color: theme.textTheme.bodySmall?.color)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: theme.scaffoldBackgroundColor,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text("${item.score} pts", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSubmissionForm(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: FormBuilder(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildLabel(context, "Your Submission"),
            const SizedBox(height: 8),
            FormBuilderTextField(
              name: 'submission',
              controller: controller.submissionTextController,
              maxLines: 8,
              minLines: 4,
              validator: FormBuilderValidators.required(),
              decoration:
                  AppDecoration.customInputDecoration(
                    context,
                    hintText: "Type your answer here...",
                  ).copyWith(
                    fillColor: theme.scaffoldBackgroundColor,
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
            ),
            const SizedBox(height: 20),

            // File Upload UI
            // _buildLabel(context, "Attach File (Optional)"),
            // const SizedBox(height: 8),
            // InkWell(
            //   onTap: _pickFile,
            //   borderRadius: BorderRadius.circular(12),
            //   child: Container(
            //     width: double.infinity,
            //     padding: const EdgeInsets.all(16),
            //     decoration: BoxDecoration(
            //       color: theme.scaffoldBackgroundColor,
            //       borderRadius: BorderRadius.circular(12),
            //       border: Border.all(color: theme.dividerColor, style: BorderStyle.solid),
            //     ),
            //     child: Obx(() {
            //       final file = controller.uploadedFile.value;
            //       if (file != null) {
            //         return Row(
            //           children: [
            //             const Icon(Remix.file_text_line, color: _accentBlue),
            //             const SizedBox(width: 12),
            //             Expanded(
            //               child: Column(
            //                 crossAxisAlignment: CrossAxisAlignment.start,
            //                 children: [
            //                   Text(file.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            //                   Text(_formatBytes(file.size), style: theme.textTheme.bodySmall),
            //                 ],
            //               ),
            //             ),
            //             IconButton(icon: const Icon(EvaIcons.close), onPressed: () => controller.setUploadedFile(null)),
            //           ],
            //         );
            //       }
            //       return Row(
            //         mainAxisAlignment: MainAxisAlignment.center,
            //         children: [
            //           Icon(EvaIcons.cloudUploadOutline, color: theme.hintColor),
            //           const SizedBox(width: 8),
            //           Text("Click to upload file", style: TextStyle(color: theme.hintColor)),
            //         ],
            //       );
            //     }),
            //   ),
            // ),
            // const SizedBox(height: 24),

            // Submit Button
            SizedBox(
              width: double.infinity,
              child: DynamicButton(
                isLoading: controller.isLoading.value,
                onTap: () {
                  if (_formKey.currentState?.saveAndValidate() ?? false) {
                    controller.submitAssignment(context);
                  }
                },
                builder: (isHovered) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(EvaIcons.paperPlaneOutline, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      "Submit Assignment",
                      style: theme.textTheme.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                backgroundColor: _accentBlue,
                borderRadius: BorderRadius.circular(12),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmittedView(BuildContext context, dynamic submission) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _accentGreen.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(EvaIcons.fileTextOutline, color: _accentGreen),
              const SizedBox(width: 12),
              Text("Your Submission", style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const Spacer(),
              if (submission.grade != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: _accentOrange.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                  child: Text(
                    "Grade: ${submission.grade}",
                    style: const TextStyle(color: _accentOrange, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          Divider(height: 32, color: theme.dividerColor.withOpacity(0.1)),
          Text(submission.content ?? "No content.", style: theme.textTheme.bodyMedium?.copyWith(height: 1.6)),
          // if (submission.fileUrl != null) ...[
          //   const SizedBox(height: 16),
          //   Container(
          //     padding: const EdgeInsets.all(12),
          //     decoration: BoxDecoration(color: theme.scaffoldBackgroundColor, borderRadius: BorderRadius.circular(10)),
          //     child: Row(
          //       children: const [
          //         Icon(Remix.attachment_line, size: 20),
          //         SizedBox(width: 8),
          //         Text("Attached File", style: TextStyle(fontWeight: FontWeight.bold)),
          //         Spacer(),
          //         Icon(Remix.download_line, size: 20),
          //       ],
          //     ),
          //   ),
          // ],
        ],
      ),
    );
  }

  Widget _buildFeedbackSection(BuildContext context) {
    final theme = Theme.of(context);
    final feedbackText = controller.isStreaming.value ? displayedFeedback : (controller.feedbackStream.value.isNotEmpty ? controller.feedbackStream.value : controller.submission.value?.feedback ?? '');

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _accentBlue.withOpacity(0.2)),
        boxShadow: [BoxShadow(color: _accentBlue.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Remix.sparkling_2_fill, color: _accentBlue),
                  const SizedBox(width: 12),
                  Text(
                    "AI Feedback",
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: _accentBlue),
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: _copyFeedback,
                    icon: Icon(EvaIcons.copyOutline, color: theme.colorScheme.primary),
                    tooltip: "Copy",
                  ),
                  const SizedBox(width: 8),
                  DynamicButton(
                    onTap: _exportToPdf,
                    builder: (isHovered) => Row(
                      children: [
                        const Icon(Remix.file_pdf_line, color: Colors.white, size: 16),
                        if (ResponsiveBuilder.isDesktop(context)) ...[
                          const SizedBox(width: 8),
                          Text(
                            "Export PDF",
                            style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    backgroundColor: _accentBlue,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ],
              ),
            ],
          ),
          Divider(height: 32, color: theme.dividerColor.withOpacity(0.1)),
          Markdown(
            data: feedbackText,
            styleSheet: MarkdownHelper.markdownStyleSheet(context).copyWith(
              p: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
            ),
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
          ),
          if (controller.isStreaming.value)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Row(
                children: [
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 12),
                  Text(
                    "Generating feedback...",
                    style: TextStyle(color: theme.hintColor, fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStreamingPlaceholder(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _accentBlue.withOpacity(0.1)),
      ),
      child: Center(
        child: Column(
          children: [
            const LoadingAnimationWidget(),
            const SizedBox(height: 16),
            Text("AI is analyzing your submission...", style: TextStyle(color: Theme.of(context).hintColor)),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(BuildContext context, String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.0, color: Theme.of(context).colorScheme.primary),
    );
  }
}
