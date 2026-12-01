import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/activity/assignment_grader_submission_model.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:file_saver/file_saver.dart';
import 'package:openai_dart/openai_dart.dart' hide Container;
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/markdown_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/assignment_grader_management_controller.dart';

class SubmissionSheet {
  static void show(BuildContext context, AssignmentGraderManagementController managementController, AssignmentGraderSubmissionModel submission) {
    SideSheet.right(
      context: context,
      width: ResponsiveBuilder.isDesktop(context) ? 800 : MediaQuery.of(context).size.width * 0.9,
      body: (BuildContext sheetContext) => _SubmissionSheetContent(
        managementController: managementController,
        submission: submission,
      ),
    );
  }
}

class SubmissionSheetController extends GetxController {
  final AssignmentGraderManagementController managementController;
  final AssignmentGraderSubmissionModel submission;
  final FirestoreReferences _firestoreRef = Get.find<FirestoreReferences>();
  final RxString feedbackStream = ''.obs;
  final RxBool isStreaming = false.obs;
  final RxString errorMessage = ''.obs;
  OpenAIClient? openAIClient;
  StreamSubscription? _streamSubscription;

  SubmissionSheetController({
    required this.managementController,
    required this.submission,
  });

  @override
  void onInit() {
    super.onInit();
    feedbackStream.value = submission.feedback ?? ''; // Initialize with existing feedback
    _initializeOpenAI();
  }

  @override
  void onClose() {
    _streamSubscription?.cancel();
    super.onClose();
  }

  Future<void> _initializeOpenAI() async {
    final apiKey = Get.find<InstitutionSettingController>().schoolSetting.value?.gptApiKey ?? '';
    if (apiKey.isNotEmpty) {
      // [UPDATE] Inisialisasi client sekarang menggunakan .withApiKey
      openAIClient = OpenAIClient.withApiKey(apiKey);
    } else {
      errorMessage.value = AppHelper.translate("openai_api_key_not_configured");
    }
  }

  Future<void> generateFeedback() async {
    if (openAIClient == null) {
      errorMessage.value = AppHelper.translate("openai_client_not_initialized");
      return;
    }

    isStreaming.value = true;
    feedbackStream.value = '';
    errorMessage.value = '';

    try {
      final rubricItems = managementController.activity.aiRubricItems;
      final rubricItemsString = rubricItems != null && rubricItems.isNotEmpty ? rubricItems.map((item) => 'Content: ${item.content}, Description: ${item.description}, Score: ${item.score}').join('; ') : null;
      final language = managementController.activity.aiLanguage ?? 'English';
      final prompt =
          '''
Provide highly descriptive feedback for the following student submission, prioritizing the grading instructions as the primary basis for evaluation, with assignment details${rubricItemsString != null ? ' and rubric items' : ''} as additional context.  
Assignment details: "${managementController.activity.aiAssignmentGraderDetails ?? ''}".  
Grading instructions: "${managementController.activity.aiAssignmentGraderInstructions ?? ''}".  
${rubricItemsString != null ? 'Rubric items: "$rubricItemsString".' : ''}  
Student submission: "${submission.content ?? ''}".  

Output language: "${language}".  
Return feedback in well-formatted Markdown with the following structure, using section headings translated into "${language}" (e.g., in Indonesian, use "## Komentar Keseluruhan" for "## Overall Comments"):  
1. "# Score: X/100" (numerical score from 0-100, keep "Score" in English).  
2. "## Overall Comments" (summary of submission quality, translated, e.g., "## Komentar Keseluruhan" in Indonesian).  
3. "## What you did well" (specific strengths with at least three direct quotes from the submission, translated, e.g., "## Apa yang Anda Lakukan dengan Baik" in Indonesian).  
4. "## What to improve" (specific areas for enhancement with actionable suggestions, translated, e.g., "## Apa yang Perlu Diperbaiki" in Indonesian).  
5. "## Next steps" (actionable items as a list with checkboxes, e.g., "- [ ] Item", translated, e.g., "## Langkah Selanjutnya" in Indonesian).  
${rubricItemsString != null ? '6. "## Rubric Evaluation" (a Markdown table listing each rubric item\'s content, description, awarded score (e.g., X/Y), and brief comments explaining the score, concluding with the total score normalized to 0-100, translated, e.g., "## Evaluasi Rubrik" in Indonesian). ' : ''}  

Ensure feedback is comprehensive, engaging, and aligns primarily with the grading instructions. Include at least three specific examples (quotes) from the submission, clear strengths, actionable improvements, and a constructive, student-friendly tone. All content, including table comments and headings, must be in "${language}". Respond as a stream of text.
''';
      final stream = openAIClient!.chat.completions.createStream(
        ChatCompletionCreateRequest(
          model: gptModel,
          messages: [
            ChatMessage.system('You are an AI assistant that generates structured feedback in Markdown format for student assignments.'),
            ChatMessage.user(prompt),
          ],
          temperature: 1,
        ),
      );

      StringBuffer buffer = StringBuffer();
      _streamSubscription = stream.listen(
        (event) async {
          // [UPDATE] Pengambilan data kini dipermudah dengan extension getter khusus .textDelta
          final content = event.textDelta;
          if (content != null && content.isNotEmpty) {
            buffer.write(content);
            feedbackStream.value = buffer.toString();
          }
        },
        onDone: () async {
          isStreaming.value = false;
          try {
            await _firestoreRef.assignmentGraderSubmissionsRef.doc(submission.id).update({
              'feedback': feedbackStream.value,
            });
            submission.feedback = feedbackStream.value; // Update local submission
          } catch (e) {
            errorMessage.value = AppHelper.translate("error_saving_feedback", args: [e.toString()]);
          }
        },
        onError: (e) {
          errorMessage.value = AppHelper.translate("error_generating_feedback", args: [e.toString()]);
          isStreaming.value = false;
        },
      );
    } catch (e) {
      errorMessage.value = AppHelper.translate("error_initiating_feedback_stream", args: [e.toString()]);
      isStreaming.value = false;
    }
  }
}

class _SubmissionSheetContent extends StatefulWidget {
  final AssignmentGraderManagementController managementController;
  final AssignmentGraderSubmissionModel submission;

  const _SubmissionSheetContent({
    required this.managementController,
    required this.submission,
  });

  @override
  State<_SubmissionSheetContent> createState() => _SubmissionSheetContentState();
}

class _SubmissionSheetContentState extends State<_SubmissionSheetContent> {
  late final SubmissionSheetController controller;

  // Futuristic Soft Palette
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
      SubmissionSheetController(
        managementController: widget.managementController,
        submission: widget.submission,
      ),
      tag: widget.submission.id,
    );
  }

  @override
  void dispose() {
    Get.delete<SubmissionSheetController>(tag: widget.submission.id);
    super.dispose();
  }

  void _copyFeedback(String feedback, BuildContext context) {
    if (feedback.isNotEmpty) {
      Clipboard.setData(ClipboardData(text: feedback));
      AppSnackbar.success(context, AppHelper.translate("feedback_copied"));
    } else {
      AppSnackbar.error(context, AppHelper.translate("no_feedback_available_copy"));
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

  Future<void> _exportToPdf(String feedback, AssignmentGraderSubmissionModel submission, BuildContext context) async {
    if (feedback.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate("no_submission_feedback_export"));
      return;
    }

    try {
      final student = widget.managementController.students.firstWhereOrNull((e) => e.id == submission.userId);
      final pdfBytes = await _generateSubmissionPdf(feedback, submission);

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

      AppSnackbar.success(context, AppHelper.translate("feedback_exported_pdf"));
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate("export_pdf_failed", args: [e.toString()]));
    }
  }

  Future<Uint8List> _generateSubmissionPdf(String feedback, AssignmentGraderSubmissionModel submission) async {
    final pdf = pw.Document();
    final List<pw.Widget> contentWidgets = [];
    final List<List<String>> tableRows = [];
    List<String>? headerRow;
    bool inTable = false;

    contentWidgets.add(
      pw.Text(
        AppHelper.translate("assignment_grader_report"),
        style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
      ),
    );
    contentWidgets.add(pw.SizedBox(height: 10));

    final student = widget.managementController.students.firstWhereOrNull((e) => e.id == submission.userId);
    contentWidgets.add(
      pw.Text(
        AppHelper.translate("submission_from", args: [student?.name ?? AppHelper.translate("unknown")]),
        style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
      ),
    );
    contentWidgets.add(pw.SizedBox(height: 10));

    if (submission.content != null && submission.content!.isNotEmpty) {
      final paragraphs = submission.content!.split('\n\n');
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
        AppHelper.translate("feedback"),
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
          continue;
        }
        if (!inTable && headerRow == null) {
          headerRow = line.substring(1, line.length - 1).split('|').map((e) => e.trim()).toList();
        } else if (inTable) {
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

    return await pdf.save();
  }

  @override
  Widget build(BuildContext context) {
    UserModel? student = widget.managementController.students.firstWhereOrNull((e) => e.id == widget.submission.userId);
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Container(
      decoration: BoxDecoration(
        color: _scaffoldBg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header / App Bar Custom
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _cardBg,
              border: Border(bottom: BorderSide(color: _borderColor)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate("submission_and_feedback").toTitleCase(),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textMain),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      student?.name ?? AppHelper.translate("unknown_student"),
                      style: TextStyle(fontSize: 12, color: _textSub),
                    ),
                  ],
                ),
                Container(
                  decoration: BoxDecoration(
                    color: _borderColor,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: Icon(Remix.close_line, size: 20, color: _textMain),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),

          // Body Content
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isDesktop ? 32 : 24),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Details & Rubric Section
                  _buildDetailsAccordion(),

                  const SizedBox(height: 24),

                  // 2. Original Answer Section
                  _buildSubmissionAnswerCard(student),

                  const SizedBox(height: 24),

                  // 3. AI Feedback Section
                  _buildFeedbackCard(),

                  const SizedBox(height: 40),

                  // 4. Delete Action
                  Center(
                    child: DynamicButton(
                      onTap: () async {
                        await widget.managementController.deleteSubmission(widget.submission, context);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      builder: (isHovered) {
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Remix.delete_bin_line, size: 14, color: Colors.white),
                            const SizedBox(width: 8),
                            Text(
                              AppHelper.translate("delete_this_submission").toTitleCase(),
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                          ],
                        );
                      },
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                      backgroundColor: Colors.redAccent,
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsAccordion() {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.amber.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: const Icon(Remix.book_read_line, color: Colors.amber, size: 16),
          ),
          title: Text(
            AppHelper.translate("details_and_rubric"),
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(color: _borderColor, height: 1),
                  const SizedBox(height: 16),

                  _buildSectionTitle(AppHelper.translate("overview")),
                  Text(
                    widget.managementController.activity.briefDescription ?? AppHelper.translate("no_overview_available"),
                    style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
                  ),
                  const SizedBox(height: 20),

                  _buildSectionTitle(AppHelper.translate("details")),
                  Text(
                    widget.managementController.activity.aiAssignmentGraderDetails ?? AppHelper.translate("no_details_provided"),
                    style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
                  ),
                  const SizedBox(height: 20),

                  _buildSectionTitle(AppHelper.translate("instructions")),
                  Text(
                    widget.managementController.activity.aiAssignmentGraderInstructions ?? AppHelper.translate("no_instructions_provided"),
                    style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
                  ),
                  const SizedBox(height: 20),

                  if ((widget.managementController.activity.aiRubricItems ?? []).isNotEmpty) ...[
                    _buildSectionTitle(AppHelper.translate("rubric")),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: _borderColor),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: widget.managementController.activity.aiRubricItems!.asMap().entries.map((entry) {
                          final item = entry.value;
                          final isLast = entry.key == widget.managementController.activity.aiRubricItems!.length - 1;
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
          ],
        ),
      ),
    );
  }

  Widget _buildSubmissionAnswerCard(UserModel? student) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ImageWidget(
                imageUrl: student?.image,
                width: 24,
                height: 24,
                borderRadius: 12,
                bgColor: AppHelper.getBgImageColor(student?.id),
                initialFontSize: 10,
                initial: AppHelper.getInitials(student?.name),
              ),
              const SizedBox(width: 10),
              Text(
                AppHelper.translate("original_answer"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: _borderColor),
          const SizedBox(height: 12),
          Text(
            widget.submission.content ?? AppHelper.translate("no_content_provided"),
            style: TextStyle(fontSize: 12, height: 1.6, color: _textSub),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedbackCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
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
                    AppHelper.translate("ai_evaluation"),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _primarySoft),
                  ),
                ],
              ),
              Row(
                children: [
                  DynamicButton(
                    onTap: controller.generateFeedback,
                    builder: (isHovered) => const Icon(Remix.refresh_line, color: Colors.white),
                    backgroundColor: _primarySoft,
                    padding: const EdgeInsets.all(8),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(width: 8),
                  DynamicButton(
                    onTap: () => _copyFeedback(controller.feedbackStream.value, context),
                    builder: (isHovered) => const Icon(Remix.file_copy_line, color: Colors.white),
                    padding: const EdgeInsets.all(8),
                    backgroundColor: _emeraldSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  const SizedBox(width: 8),
                  DynamicButton(
                    onTap: () => _exportToPdf(controller.feedbackStream.value, widget.submission, context),
                    builder: (isHovered) => Row(
                      children: [
                        const Icon(Remix.file_pdf_line, color: Colors.white, size: 14),
                        if (ResponsiveBuilder.isDesktop(context)) ...[
                          const SizedBox(width: 6),
                          Text(
                            AppHelper.translate("export_pdf"),
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                    backgroundColor: _roseSoft,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: _primarySoft.withOpacity(0.2)),
          const SizedBox(height: 16),

          Obx(() {
            if (controller.isStreaming.value) {
              return Column(
                children: [
                  Markdown(
                    data: controller.feedbackStream.value,
                    styleSheet: MarkdownHelper.markdownStyleSheet(context).copyWith(
                      p: TextStyle(fontSize: 12, height: 1.6, color: _textSub),
                      h1: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textMain),
                      h2: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
                      h3: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain),
                    ),
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const LoadingAnimationWidget(height: 20),
                      const SizedBox(width: 12),
                      Text(
                        AppHelper.translate("ai_writing_feedback"),
                        style: TextStyle(fontSize: 11, color: _textSub, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ),
                ],
              );
            }

            if (controller.errorMessage.value.isNotEmpty) {
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Text(controller.errorMessage.value, style: const TextStyle(fontSize: 12, color: Colors.redAccent)),
              );
            }

            return Markdown(
              data: controller.feedbackStream.value,
              styleSheet: MarkdownHelper.markdownStyleSheet(context).copyWith(
                p: TextStyle(fontSize: 12, height: 1.6, color: _textSub),
                h1: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textMain),
                h2: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
                h3: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _textMain),
              ),
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
          color: _primarySoft,
        ),
      ),
    );
  }
}
