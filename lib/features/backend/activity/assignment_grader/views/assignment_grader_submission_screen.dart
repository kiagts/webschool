import 'dart:async';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/assignment_grader_submission_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/markdown_helper.dart';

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

  String displayedFeedback = '';
  final GlobalKey<FormBuilderState> _formKey = GlobalKey<FormBuilderState>();

  // Colors Palette
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFFB7185);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      AssignmentGraderSubmissionController(activity: widget.activity, programId: widget.programId, classroomId: widget.classroomId),
      tag: widget.activity.id,
    );

    controller.feedbackStream.listen((feedback) {
      if (controller.isStreaming.value) {
        _updateDisplayedFeedback(feedback);
      } else {
        setState(() {
          displayedFeedback = feedback;
        });
      }
    });
  }

  void _updateDisplayedFeedback(String feedback) async {
    if (!mounted) return;
    setState(() {
      displayedFeedback = feedback;
    });
  }

  void _copyFeedback() {
    final feedback = controller.feedbackStream.value.isNotEmpty ? controller.feedbackStream.value : controller.submission.value?.feedback ?? '';
    if (feedback.isNotEmpty) {
      Clipboard.setData(ClipboardData(text: feedback));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('feedback_copied'))));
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('nothing_to_export'))));
      return;
    }

    try {
      final pdf = pw.Document();
      final List<pw.Widget> contentWidgets = [];
      final List<List<String>> tableRows = [];
      List<String>? headerRow;
      bool inTable = false;

      contentWidgets.add(pw.Text(AppHelper.translate('assignment_report'), style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)));
      contentWidgets.add(pw.SizedBox(height: 10));

      final student = controller.userController.userData.value;
      contentWidgets.add(pw.Text(AppHelper.translate('student_label', args: [student?.name ?? AppHelper.translate('unknown')]), style: pw.TextStyle(fontSize: 13)));
      contentWidgets.add(pw.SizedBox(height: 10));

      if (submission?.content != null) {
        contentWidgets.add(pw.Text(AppHelper.translate('submission_label'), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)));
        contentWidgets.add(pw.Paragraph(text: submission!.content!.trim(), style: const pw.TextStyle(fontSize: 12)));
        contentWidgets.add(pw.SizedBox(height: 20));
      }

      contentWidgets.add(pw.Text(AppHelper.translate('ai_feedback_label'), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)));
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

      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('export_successful'))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('export_failed', args: [e.toString()]))));
    }
  }

  @override
  void dispose() {
    Get.delete<AssignmentGraderSubmissionController>(tag: widget.activity.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: _textMain),
        centerTitle: true,
        title: Text(
          widget.activity.title.toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                if (isDesktop && !_isDark) BoxShadow(color: _primarySoft.withOpacity(0.1), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Obx(() {
                if (controller.firstLoading.value) {
                  return const Center(child: LoadingAnimationWidget());
                }

                final submission = controller.submission.value;
                final isSubmitted = submission != null;
                final hasFeedback = controller.feedbackStream.value.isNotEmpty || (submission?.feedback?.isNotEmpty ?? false);

                return CustomScrollView(
                  controller: controller.scrollController,
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(isDesktop ? 32 : 16, 24, isDesktop ? 32 : 16, 100),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header Info
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                                  child: const Icon(Remix.draft_line, color: Colors.orange, size: 20),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.activity.title.toTitleCase(),
                                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _textMain),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(AppHelper.translate('assignment_details'), style: TextStyle(fontSize: 12, color: _textSub)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 32),

                            // 1. Status Card
                            _buildStatusCard(submission),
                            const SizedBox(height: 24),

                            // 2. Info Accordion
                            _buildInfoCard(),
                            const SizedBox(height: 24),

                            // 3. Submission Area OR Submitted View
                            if (!isSubmitted) _buildSubmissionForm() else _buildSubmittedView(submission),
                            const SizedBox(height: 24),

                            // 4. Feedback / Loading Section
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 400),
                              child: hasFeedback && !controller.isLoading.value
                                  ? _buildFeedbackSection()
                                  : controller.isLoading.value
                                  ? _buildStreamingPlaceholder()
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  // --- WIDGET COMPONENTS ---

  Widget _buildStatusCard(AssignmentGraderSubmissionModel? submission) {
    final isSubmitted = submission != null;
    final grade = submission?.grade;

    Color gradeColor = const Color(0xFFE11D48); // Red
    if (grade != null) {
      if (grade >= 75)
        gradeColor = _emeraldSoft; // Green
      else if (grade >= 50)
        gradeColor = Colors.orange;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [if (!_isDark) BoxShadow(color: _primarySoft.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 8))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: (isSubmitted ? _emeraldSoft : Colors.orange).withOpacity(0.15), shape: BoxShape.circle),
            child: Icon(isSubmitted ? Remix.checkbox_circle_fill : Remix.time_line, color: isSubmitted ? _emeraldSoft : Colors.orange, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('submission_status').toTitleCase(),
                  style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                Text(
                  isSubmitted && grade != null
                      ? AppHelper.translate('graded').toTitleCase()
                      : isSubmitted
                      ? AppHelper.translate('processing')
                      : AppHelper.translate('pending').toTitleCase(),
                  style: TextStyle(color: _textMain, fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          if (grade != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: gradeColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: gradeColor.withOpacity(0.2)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppHelper.translate('grade').toUpperCase(),
                    style: TextStyle(fontSize: 9, color: gradeColor, fontWeight: FontWeight.w700, letterSpacing: 0.5),
                  ),
                  Text(
                    grade.toInt().toString(),
                    style: TextStyle(color: gradeColor, fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.amber.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
            child: const Icon(Remix.book_read_line, color: Colors.amber, size: 16),
          ),
          title: Text(
            AppHelper.translate("details_and_rubric"),
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
          ),
          children: [
            Divider(color: _borderColor, height: 1),
            const SizedBox(height: 16),
            _buildLabel(AppHelper.translate("overview")),
            const SizedBox(height: 6),
            Text(widget.activity.briefDescription ?? AppHelper.translate("no_overview_provided"), style: TextStyle(fontSize: 12, height: 1.5, color: _textSub)),
            const SizedBox(height: 20),
            _buildLabel(AppHelper.translate("details")),
            const SizedBox(height: 6),
            Text(widget.activity.aiAssignmentGraderDetails ?? AppHelper.translate("no_details_provided"), style: TextStyle(fontSize: 12, height: 1.5, color: _textSub)),
            const SizedBox(height: 24),
            if ((widget.activity.aiRubricItems ?? []).isNotEmpty) ...[
              _buildLabel(AppHelper.translate("rubric")),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: _borderColor),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: widget.activity.aiRubricItems!.asMap().entries.map((entry) {
                    final item = entry.value;
                    final isLast = entry.key == widget.activity.aiRubricItems!.length - 1;
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: isLast ? null : Border(bottom: BorderSide(color: _borderColor)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              item.content ?? '',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: _textMain),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: Text(item.description ?? '', style: TextStyle(fontSize: 11, color: _textSub)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: _scaffoldBg, borderRadius: BorderRadius.circular(6)),
                            child: Text(
                              "${item.score} ${AppHelper.translate('pts')}",
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 10, color: _textMain),
                            ),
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

  Widget _buildSubmissionForm() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: FormBuilder(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildLabel(AppHelper.translate("your_submission")),
            const SizedBox(height: 12),
            FormBuilderTextField(
              name: 'submission',
              controller: controller.submissionTextController,
              maxLines: 8,
              minLines: 4,
              validator: FormBuilderValidators.required(),
              style: AppDecoration.inputTextStyle(context),
              decoration: AppDecoration.muiCustomInputDecoration(
                context,
                hintText: AppHelper.translate("type_your_answer_hint"),
                bgColor: _scaffoldBg,
                borderRadius: 12,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 45,
              child: DynamicButton(
                isLoading: controller.isLoading.value,
                onTap: () async {
                  if (_formKey.currentState?.saveAndValidate() ?? false) {
                    FocusScope.of(context).unfocus();
                    await controller.submitAssignment(context);
                  }
                },
                builder: (isHovered) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.translate("submit_assignment").toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.0),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Remix.send_plane_line, color: Colors.white, size: 16),
                  ],
                ),
                backgroundColor: _primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmittedView(dynamic submission) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _emeraldSoft.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _emeraldSoft.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.file_text_line, color: _emeraldSoft, size: 18),
              const SizedBox(width: 10),
              Text(
                AppHelper.translate("your_answer"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: _emeraldSoft.withOpacity(0.2)),
          const SizedBox(height: 12),
          Text(submission.content ?? AppHelper.translate("no_content"), style: TextStyle(fontSize: 12, height: 1.6, color: _textSub)),
        ],
      ),
    );
  }

  Widget _buildFeedbackSection() {
    final feedbackText = controller.isStreaming.value ? displayedFeedback : (controller.feedbackStream.value.isNotEmpty ? controller.feedbackStream.value : controller.submission.value?.feedback ?? '');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _primarySoft.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _primarySoft.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Remix.sparkling_2_fill, color: _primarySoft, size: 18),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate("ai_feedback"),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _primarySoft),
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: _copyFeedback,
                    icon: Icon(Remix.file_copy_line, size: 16, color: _primarySoft),
                    tooltip: AppHelper.translate("copy"),
                    style: IconButton.styleFrom(backgroundColor: _primarySoft.withOpacity(0.1)),
                  ),
                  const SizedBox(width: 8),
                  DynamicButton(
                    onTap: _exportToPdf,
                    builder: (isHovered) => Row(
                      children: [
                        const Icon(Remix.file_pdf_line, color: Colors.white, size: 14),
                        if (ResponsiveBuilder.isDesktop(context)) ...[
                          const SizedBox(width: 6),
                          Text(
                            AppHelper.translate("export_pdf"),
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    backgroundColor: _primarySoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: _primarySoft.withOpacity(0.2)),
          const SizedBox(height: 12),
          Markdown(
            data: feedbackText,
            styleSheet: MarkdownHelper.markdownStyleSheet(context).copyWith(
              p: TextStyle(fontSize: 12, height: 1.6, color: _textSub),
              h1: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _textMain),
              h2: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: _textMain),
              h3: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: _textMain),
            ),
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
          ),
        ],
      ),
    );
  }

  Widget _buildStreamingPlaceholder() {
    return Container(
      padding: const EdgeInsets.all(24),
      width: double.infinity,
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _primarySoft.withOpacity(0.2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LoadingAnimationWidget(height: 30),
          const SizedBox(height: 20),
          Text(
            AppHelper.translate("processing_submission"),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
          ),
          const SizedBox(height: 6),
          Obx(
            () => Text(
              controller.loadingStatusText.value.isNotEmpty ? controller.loadingStatusText.value : AppHelper.translate("please_wait"),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: _textSub, fontStyle: FontStyle.italic),
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              backgroundColor: _borderColor,
              color: _primarySoft,
              minHeight: 4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: _primarySoft),
    );
  }
}
