import 'dart:async';

import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';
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

  // Futuristic Palette
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _amberAccent = const Color(0xFFF59E0B);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFF43F5E);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : Theme.of(context).dividerColor.withOpacity(0.09);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      AssignmentGraderSubmissionController(
        activity: widget.activity,
        programId: widget.programId,
        classroomId: widget.classroomId,
      ),
      tag: widget.activity.id,
    );

    controller.feedbackStream.listen((feedback) {
      if (controller.isStreaming.value) {
        _updateDisplayedFeedback(feedback);
      } else {
        if (mounted) {
          setState(() {
            displayedFeedback = feedback;
          });
        }
      }
    });
  }

  void _updateDisplayedFeedback(String feedback) {
    if (!mounted) return;
    setState(() {
      displayedFeedback = feedback;
    });
  }

  void _copyFeedback() {
    final feedback = controller.feedbackStream.value.isNotEmpty ? controller.feedbackStream.value : controller.submission.value?.feedback ?? '';
    if (feedback.isNotEmpty) {
      Clipboard.setData(ClipboardData(text: feedback));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppHelper.translate('feedback_copied'))),
      );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppHelper.translate('nothing_to_export'))),
      );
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
          AppHelper.translate('assignment_report'),
          style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
        ),
      );
      contentWidgets.add(pw.SizedBox(height: 10));

      final student = controller.userController.userData.value;
      contentWidgets.add(
        pw.Text(
          AppHelper.translate(
            'student_label',
            args: [student?.name ?? AppHelper.translate('unknown')],
          ),
          style: const pw.TextStyle(fontSize: 13),
        ),
      );
      contentWidgets.add(pw.SizedBox(height: 10));

      if (submission?.content != null) {
        contentWidgets.add(
          pw.Text(
            AppHelper.translate('submission_label'),
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
        );
        contentWidgets.add(
          pw.Paragraph(
            text: submission!.content!.trim(),
            style: const pw.TextStyle(fontSize: 12),
          ),
        );
        contentWidgets.add(pw.SizedBox(height: 20));
      }

      contentWidgets.add(
        pw.Text(
          AppHelper.translate('ai_feedback_label'),
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
      );
      contentWidgets.add(pw.SizedBox(height: 10));

      for (var line in feedback.split('\n')) {
        line = line.trim();
        if (line.startsWith('# ')) {
          contentWidgets.add(
            pw.Text(
              line.replaceFirst('# ', ''),
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
          );
        } else if (line.startsWith('## ')) {
          contentWidgets.add(
            pw.Text(
              line.replaceFirst('## ', ''),
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
          );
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
              text: pw.TextSpan(
                children: _parseInlineMarkdown(line),
                style: const pw.TextStyle(fontSize: 12),
              ),
            ),
          );
          contentWidgets.add(pw.SizedBox(height: 4));
        }
      }

      if (tableRows.isNotEmpty && headerRow != null) {
        contentWidgets.add(pw.SizedBox(height: 10));
        int maxColumns = headerRow.length;
        for (var row in tableRows) {
          while (row.length < maxColumns) {
            row.add('');
          }
        }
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
                decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                children: headerRow
                    .map(
                      (cell) => pw.Padding(
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.Text(
                          cell,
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
                              children: _parseInlineMarkdown(cell),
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
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) => contentWidgets,
        ),
      );
      final pdfBytes = await pdf.save();

      await FileSaver.instance.saveFile(
        name: 'feedback_${DateTime.now().millisecondsSinceEpoch}',
        bytes: pdfBytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppHelper.translate('export_successful'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppHelper.translate('export_failed', args: [e.toString()]),
            ),
          ),
        );
      }
    }
  }

  int get _totalRubricPoints {
    final items = widget.activity.aiRubricItems ?? [];
    if (items.isEmpty) return 100;
    return items.fold<int>(0, (sum, item) => sum + (item.score ?? 0));
  }

  @override
  void dispose() {
    Get.delete<AssignmentGraderSubmissionController>(tag: widget.activity.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    // Zero individual AppBar — integrates 100% seamlessly into ActivityDetailWrapper
    return Scaffold(
      backgroundColor: _scaffoldBg,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              border: Border.all(color: _borderColor, width: 1),
              boxShadow: [
                if (isDesktop && !_isDark)
                  BoxShadow(
                    color: _primarySoft.withOpacity(0.06),
                    blurRadius: 32,
                    spreadRadius: -4,
                    offset: const Offset(0, 8),
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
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
                        padding: EdgeInsets.fromLTRB(
                          isDesktop ? 28 : 16,
                          18,
                          isDesktop ? 28 : 16,
                          96,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Executive AI Grader Status & Score Hero Card
                            _buildExecutiveStatusHeroCard(submission),
                            const SizedBox(height: 16),

                            // 2. Assignment Prompt, Instructions & AI Rubric Card
                            _buildBlueprintAndRubricCard(),
                            const SizedBox(height: 16),

                            // 3. Submission Editor OR Submitted Response Card
                            if (!isSubmitted) _buildSubmissionFormCard() else _buildSubmittedResponseCard(submission),
                            const SizedBox(height: 16),

                            // 4. Live AI Evaluation Feedback Section
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 350),
                              child: hasFeedback && !controller.isLoading.value
                                  ? _buildAiFeedbackCard()
                                  : controller.isLoading.value
                                  ? _buildStreamingPlaceholderCard()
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

  // =====================================================================
  // 1. EXECUTIVE AI GRADER STATUS & SCORE HERO CARD
  // =====================================================================
  Widget _buildExecutiveStatusHeroCard(
    AssignmentGraderSubmissionModel? submission,
  ) {
    final isSubmitted = submission != null;
    final grade = submission?.grade;

    Color statusColor = _amberAccent;
    IconData statusIcon = Remix.sparkling_2_line;
    String statusTitle = AppHelper.translate('pending').toTitleCase();

    if (isSubmitted && grade != null) {
      statusTitle = AppHelper.translate('graded').toTitleCase();
      statusIcon = Remix.checkbox_circle_fill;
      if (grade >= 75) {
        statusColor = _emeraldSoft;
      } else if (grade >= 50) {
        statusColor = _amberAccent;
      } else {
        statusColor = _roseSoft;
      }
    } else if (isSubmitted) {
      statusTitle = AppHelper.translate('processing');
      statusIcon = Remix.loader_4_line;
      statusColor = _primarySoft;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _isDark
              ? [
                  const Color(0xFF1A2234),
                  Color.alphaBlend(
                    statusColor.withOpacity(0.1),
                    const Color(0xFF131926),
                  ),
                ]
              : [
                  _cardBg,
                  Color.alphaBlend(statusColor.withOpacity(0.05), _scaffoldBg),
                ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: statusColor.withOpacity(_isDark ? 0.38 : 0.25),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: statusColor.withOpacity(_isDark ? 0.12 : 0.06),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: statusColor.withOpacity(0.35)),
            ),
            child: Icon(statusIcon, color: statusColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        statusTitle.toUpperCase(),
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: statusColor,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$_totalRubricPoints ${AppHelper.translate("pts").toUpperCase()}',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: _primarySoft,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  widget.activity.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _textMain,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  AppHelper.translate('assignment_details'),
                  style: TextStyle(fontSize: 11, color: _textSub),
                ),
              ],
            ),
          ),
          if (grade != null) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: statusColor.withOpacity(0.35)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppHelper.translate('grade').toUpperCase(),
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: statusColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    grade.toInt().toString(),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // =====================================================================
  // 2. ASSIGNMENT BLUEPRINT, INSTRUCTIONS & AI RUBRIC CARD
  // =====================================================================
  Widget _buildBlueprintAndRubricCard() {
    final rubricItems = widget.activity.aiRubricItems ?? [];
    final hasInstructions = (widget.activity.aiAssignmentGraderInstructions ?? '').isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF161C2A) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _amberAccent.withOpacity(0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Remix.book_read_line,
              color: _amberAccent,
              size: 16,
            ),
          ),
          title: Text(
            AppHelper.translate('details_and_rubric'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: _textMain,
            ),
          ),
          subtitle: Text(
            '${rubricItems.length} ${AppHelper.translate("criteria")} • $_totalRubricPoints ${AppHelper.translate("pts")}',
            style: TextStyle(fontSize: 10.5, color: _textSub),
          ),
          children: [
            Divider(color: _borderColor, height: 1),
            const SizedBox(height: 14),
            _buildSectionBadge(
              icon: Remix.file_info_line,
              label: AppHelper.translate('overview'),
            ),
            const SizedBox(height: 6),
            Text(
              (widget.activity.briefDescription ?? '').isNotEmpty ? widget.activity.briefDescription! : AppHelper.translate('no_overview_provided'),
              style: TextStyle(fontSize: 12, height: 1.55, color: _textSub),
            ),
            const SizedBox(height: 16),
            _buildSectionBadge(
              icon: Remix.file_list_3_line,
              label: AppHelper.translate('details'),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _scaffoldBg.withOpacity(0.6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderColor),
              ),
              child: Text(
                (widget.activity.aiAssignmentGraderDetails ?? '').isNotEmpty ? widget.activity.aiAssignmentGraderDetails! : AppHelper.translate('no_details_provided'),
                style: TextStyle(fontSize: 12, height: 1.55, color: _textMain),
              ),
            ),
            if (hasInstructions) ...[
              const SizedBox(height: 16),
              _buildSectionBadge(
                icon: Remix.lightbulb_flash_line,
                label: AppHelper.translate('instructions'),
              ),
              const SizedBox(height: 6),
              Text(
                widget.activity.aiAssignmentGraderInstructions!,
                style: TextStyle(fontSize: 12, height: 1.55, color: _textSub),
              ),
            ],
            if (rubricItems.isNotEmpty) ...[
              const SizedBox(height: 18),
              _buildSectionBadge(
                icon: Remix.scales_3_line,
                label: AppHelper.translate('rubric'),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: _borderColor),
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: rubricItems.asMap().entries.map((entry) {
                    final item = entry.value;
                    final isLast = entry.key == rubricItems.length - 1;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: entry.key.isEven ? _scaffoldBg.withOpacity(0.35) : Colors.transparent,
                        border: isLast ? null : Border(bottom: BorderSide(color: _borderColor)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _primarySoft.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${entry.key + 1}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: _primarySoft,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.content ?? '',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                    color: _textMain,
                                  ),
                                ),
                                if ((item.description ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    item.description!,
                                    style: TextStyle(
                                      fontSize: 11,
                                      height: 1.4,
                                      color: _textSub,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _amberAccent.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: _amberAccent.withOpacity(0.3),
                              ),
                            ),
                            child: Text(
                              '${item.score} ${AppHelper.translate("pts")}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 10,
                                color: _amberAccent,
                              ),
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

  // =====================================================================
  // 3. STUDENT SUBMISSION EDITOR OR SUBMITTED VIEW
  // =====================================================================
  Widget _buildSubmissionFormCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF161C2A) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: FormBuilder(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionBadge(
              icon: Remix.edit_box_line,
              label: AppHelper.translate('your_submission'),
            ),
            const SizedBox(height: 12),
            FormBuilderTextField(
              name: 'submission',
              controller: controller.submissionTextController,
              maxLines: 9,
              minLines: 5,
              validator: FormBuilderValidators.required(),
              style: AppDecoration.inputTextStyle(context),
              decoration: AppDecoration.customInputDecoration(
                context,
                hintText: AppHelper.translate('type_your_answer_hint'),
                bgColor: _scaffoldBg,
                borderRadius: 12,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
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
                    const Icon(
                      Remix.sparkling_2_fill,
                      color: Colors.white,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate('submit_assignment').toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                backgroundColor: _primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmittedResponseCard(dynamic submission) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _emeraldSoft.withOpacity(_isDark ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _emeraldSoft.withOpacity(0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: _emeraldSoft.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Remix.file_text_line,
                  color: _emeraldSoft,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppHelper.translate('your_answer'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _textMain,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _emeraldSoft.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  AppHelper.translate('submitted').toUpperCase(),
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: _emeraldSoft,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: _emeraldSoft.withOpacity(0.2)),
          const SizedBox(height: 12),
          SelectableText(
            submission.content ?? AppHelper.translate('no_content'),
            style: TextStyle(
              fontSize: 12.5,
              height: 1.6,
              color: _textMain.withOpacity(0.9),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================================
  // 4. AI EVALUATION FEEDBACK REPORT CARD
  // =====================================================================
  Widget _buildAiFeedbackCard() {
    final feedbackText = controller.isStreaming.value ? displayedFeedback : (controller.feedbackStream.value.isNotEmpty ? controller.feedbackStream.value : controller.submission.value?.feedback ?? '');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _primarySoft.withOpacity(_isDark ? 0.08 : 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _primarySoft.withOpacity(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Remix.sparkling_2_fill,
                      color: _primarySoft,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate('ai_feedback'),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: _primarySoft,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: _copyFeedback,
                    icon: Icon(
                      Remix.file_copy_line,
                      size: 15,
                      color: _primarySoft,
                    ),
                    tooltip: AppHelper.translate('copy'),
                    style: IconButton.styleFrom(
                      backgroundColor: _primarySoft.withOpacity(0.1),
                    ),
                  ),
                  const SizedBox(width: 6),
                  DynamicButton(
                    onTap: _exportToPdf,
                    builder: (isHovered) => Row(
                      children: [
                        const Icon(
                          Remix.file_pdf_line,
                          color: Colors.white,
                          size: 14,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          AppHelper.translate('export_pdf'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    backgroundColor: _primarySoft,
                    borderRadius: BorderRadius.circular(9),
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
              p: TextStyle(fontSize: 12.5, height: 1.65, color: _textMain),
              h1: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _textMain,
              ),
              h2: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
              h3: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
            ),
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
          ),
        ],
      ),
    );
  }

  Widget _buildStreamingPlaceholderCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      width: double.infinity,
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF161C2A) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _primarySoft.withOpacity(0.28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LoadingAnimationWidget(height: 30),
          const SizedBox(height: 16),
          Text(
            AppHelper.translate('processing_submission'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _textMain,
            ),
          ),
          const SizedBox(height: 6),
          Obx(
            () => Text(
              controller.loadingStatusText.value.isNotEmpty ? controller.loadingStatusText.value : AppHelper.translate('please_wait'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: _textSub,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          const SizedBox(height: 14),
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

  Widget _buildSectionBadge({required IconData icon, required String label}) {
    return Row(
      children: [
        Icon(icon, size: 13, color: _primarySoft),
        const SizedBox(width: 6),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
            color: _primarySoft,
          ),
        ),
      ],
    );
  }
}
