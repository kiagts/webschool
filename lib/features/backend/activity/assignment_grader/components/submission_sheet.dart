import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
import 'package:openai_dart/openai_dart.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/markdown_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';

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
      openAIClient = OpenAIClient(apiKey: apiKey);
    } else {
      errorMessage.value = 'OpenAI API key not configured';
    }
  }

  Future<void> generateFeedback() async {
    if (openAIClient == null) {
      errorMessage.value = 'OpenAI client not initialized';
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

      final stream = openAIClient!.createChatCompletionStream(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId('gpt-4o-mini'),
          messages: [
            ChatCompletionMessage.system(content: 'You are an AI assistant that generates structured feedback in Markdown format for student assignments.'),
            ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(prompt)),
          ],
          temperature: 0.7,
        ),
      );

      StringBuffer buffer = StringBuffer();
      _streamSubscription = stream.listen(
        (event) async {
          final content = event.choices?.first.delta?.content;
          if (content != null) {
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
            errorMessage.value = 'Error saving feedback: $e';
          }
        },
        onError: (e) {
          errorMessage.value = 'Error generating feedback: $e';
          isStreaming.value = false;
        },
      );
    } catch (e) {
      errorMessage.value = 'Error initiating feedback stream: $e';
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
      AppSnackbar.success(context, 'Feedback copied to clipboard');
    } else {
      AppSnackbar.error(context, 'No feedback available to copy');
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
      AppSnackbar.error(context, 'No submission or feedback available to export');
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

      AppSnackbar.success(context, 'Feedback exported to PDF');
    } catch (e) {
      AppSnackbar.error(context, 'Failed to export to PDF: $e');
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
        'Assignment Grader Report',
        style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
      ),
    );
    contentWidgets.add(pw.SizedBox(height: 10));

    final student = widget.managementController.students.firstWhereOrNull((e) => e.id == submission.userId);
    contentWidgets.add(
      pw.Text(
        'Submission from: ${student?.name ?? 'Unknown'}',
        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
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

    return Container(
      padding: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? kSpacing * 2 : kSpacing),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        //borderRadius: const BorderRadius.only(topLeft: Radius.circular(12), bottomLeft: Radius.circular(12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: kSpacing,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('submission_and_feedback').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 22),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Submission from: ${student?.name ?? 'Unknown'}', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 20, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 5),
                      Text(widget.submission.content ?? 'No content provided', style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: kSpacing,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(AppHelper.translate('feedback').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 20, fontWeight: FontWeight.w700)),
                          SizedBox(
                            width: 40,
                            child: PopupMenuButton<String>(
                              icon: const Icon(
                                Icons.more_vert,
                                size: 18,
                              ),
                              surfaceTintColor: Theme.of(context).cardColor,
                              color: Theme.of(context).cardColor,
                              constraints: const BoxConstraints(minWidth: 150, maxWidth: 220),
                              onSelected: (value) {
                                switch (value) {
                                  case 'regenerate':
                                    controller.generateFeedback();
                                    break;
                                  case 'edit':
                                    // TODO: Implement edit functionality
                                    break;
                                }
                              },
                              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                PopupMenuItem<String>(
                                  value: 'regenerate',
                                  child: Row(
                                    children: [
                                      Icon(Remix.refresh_line, size: 18),
                                      SizedBox(width: 8),
                                      Text('Regenerate feedback', style: Theme.of(context).textTheme.bodyMedium),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 0, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                      Obx(
                        () => Markdown(
                          data: controller.feedbackStream.value,
                          styleSheet: MarkdownHelper.markdownStyleSheet(context),
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                        ),
                      ),
                      Obx(
                        () => controller.errorMessage.value.isNotEmpty
                            ? Text(
                                controller.errorMessage.value,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.red),
                              )
                            : const SizedBox.shrink(),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          DynamicButton(
                            onTap: () => _copyFeedback(controller.feedbackStream.value, context),
                            builder: (isHovered) => Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('Copy', style: Theme.of(context).textTheme.bodyMedium),
                                const SizedBox(width: 8),
                                const Icon(Remix.file_copy_line, size: 18),
                              ],
                            ),
                            hoverColor: Theme.of(context).primaryColor.withOpacity(0.6),
                            backgroundColor: Theme.of(context).primaryColor,
                          ),
                          const SizedBox(width: 10),
                          DynamicButton(
                            onTap: () => _exportToPdf(controller.feedbackStream.value, widget.submission, context),
                            builder: (isHovered) => Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('Export PDF', style: Theme.of(context).textTheme.bodyMedium),
                                const SizedBox(width: 8),
                                const Icon(Remix.file_pdf_line, size: 18),
                              ],
                            ),
                            backgroundColor: Theme.of(context).canvasColor,
                            hoverColor: Theme.of(context).canvasColor.withOpacity(0.8),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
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
                            Text(AppHelper.translate('delete_this_submission').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.red)),
                          ],
                        );
                      },
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 15),
                      minimumSize: const Size(50, 50),
                      strokeColor: Colors.red,
                      backgroundColor: Theme.of(context).cardColor,
                      hoverColor: Colors.red.withOpacity(0.1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
