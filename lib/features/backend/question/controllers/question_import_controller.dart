import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_quill/quill_delta.dart' as quill;
import 'package:get/get.dart';
import 'package:markdown_quill/markdown_quill.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class QuestionImportFolderNode {
  final QuestionGroupModel group;
  final int depth;
  QuestionImportFolderNode(this.group, this.depth);
}

class QuestionImportController extends GetxController {
  final UserController userController = Get.find<UserController>();
  final FirestoreReferences _firestoreRef = Get.find<FirestoreReferences>();

  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;
  final RxString errorMessage = ''.obs;

  final Rxn<QuestionGroupModel> selectedQuestionGroup = Rxn<QuestionGroupModel>();
  final Rxn<UserModel> selectedTeacher = Rxn<UserModel>();

  final RxList<QuestionModel> importedQuestions = RxList<QuestionModel>([]);
  final Rxn<PlatformFile> selectedFile = Rxn<PlatformFile>();

  final TextEditingController csvTextController = TextEditingController();

  // 🔹 PEMISAHAN CONTROLLER EDITING
  final TextEditingController editExplanationController = TextEditingController();
  quill.QuillController? activeQuillController;

  late MarkdownToDelta _mdToDelta;
  late DeltaToMarkdown _deltaToMd;

  // 🔹 PEMISAHAN STATE INDEX EDITING (Content vs Explanation)
  final RxnInt editingContentIndex = RxnInt(null);
  final RxnInt editingExplanationIndex = RxnInt(null);

  @override
  void onInit() {
    super.onInit();
    final mdDocument = md.Document(
      encodeHtml: false,
      extensionSet: md.ExtensionSet.gitHubFlavored,
    );
    _mdToDelta = MarkdownToDelta(markdownDocument: mdDocument);
    _deltaToMd = DeltaToMarkdown();
  }

  @override
  void onClose() {
    csvTextController.dispose();
    editExplanationController.dispose();
    activeQuillController?.dispose();
    super.onClose();
  }

  Future<List<QuestionImportFolderNode>> getAllPotentialParents() async {
    try {
      Query query = _firestoreRef.questionGroupRef;

      String targetAuthorId = selectedTeacher.value?.id ?? userController.userData.value?.id ?? 'xxx';
      if (userController.userData.value?.role == 'teacher' || targetAuthorId != 'xxx') {
        query = query.where('author_id', isEqualTo: targetAuthorId);
      }

      final snap = await query.get();
      List<QuestionGroupModel> allGroups = snap.docs.map((doc) => QuestionGroupModel.fromFirestore(doc)).toList();

      Map<String?, List<QuestionGroupModel>> childrenMap = {};
      for (var g in allGroups) {
        childrenMap.putIfAbsent(g.parentId, () => []).add(g);
      }

      List<QuestionImportFolderNode> result = [];
      void traverse(String? parentId, int depth) {
        final children = childrenMap[parentId] ?? [];
        children.sort((a, b) => (a.title ?? '').toLowerCase().compareTo((b.title ?? '').toLowerCase()));
        for (var child in children) {
          result.add(QuestionImportFolderNode(child, depth));
          traverse(child.id, depth + 1);
        }
      }

      traverse(null, 0);
      return result;
    } catch (e) {
      debugPrint("Error fetching potential parents: $e");
      return [];
    }
  }

  Future<void> downloadTemplate(BuildContext context) async {
    try {
      var excel = Excel.createExcel();
      String sheetName = 'Questions';
      Sheet sheetObject = excel[sheetName];
      excel.setDefaultSheet(sheetName);

      if (excel.tables.keys.contains('Sheet1')) {
        excel.delete('Sheet1');
      }

      sheetObject.appendRow([
        TextCellValue('Type (MCQ Single, MCQ Multiple, Subjective)'),
        TextCellValue('Question Content'),
        TextCellValue('Mark'),
        TextCellValue('Timer (Seconds)'),
        TextCellValue('Option 1'),
        TextCellValue('Option 2'),
        TextCellValue('Option 3'),
        TextCellValue('Option 4'),
        TextCellValue('Option 5'),
        TextCellValue('Option 6'),
        TextCellValue('Answers (Single: 1 | Multi: 1,3 or 1|3 | Subj: tags)'),
        TextCellValue('Explanation'),
      ]);

      sheetObject.appendRow([
        TextCellValue('MCQ Single'),
        TextCellValue('What is the value of \$ x \$ if \$ 2x + 6 = 10 \$?'),
        TextCellValue('1'),
        TextCellValue('120'),
        TextCellValue('\$ x = 1 \$'),
        TextCellValue('\$ x = 2 \$'),
        TextCellValue('\$ x = 3 \$'),
        TextCellValue('\$ x = 4 \$'),
        TextCellValue(''),
        TextCellValue(''),
        TextCellValue('2'),
        TextCellValue('Subtract 6: \$ 2x = 4 \\implies x = 2 \$.'),
      ]);

      sheetObject.appendRow([
        TextCellValue('MCQ Multiple'),
        TextCellValue('Which of the following numbers are prime numbers?'),
        TextCellValue('1'),
        TextCellValue('120'),
        TextCellValue('2'),
        TextCellValue('4'),
        TextCellValue('5'),
        TextCellValue('9'),
        TextCellValue(''),
        TextCellValue(''),
        TextCellValue('1,3'),
        TextCellValue('2 and 5 only have two positive divisors (1 and themselves).'),
      ]);

      var fileBytes = excel.save();
      if (fileBytes != null) {
        await FileSaver.instance.saveFile(
          name: 'SkulHub_Question_Import_Template',
          bytes: Uint8List.fromList(fileBytes),
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
        AppSnackbar.success(context, 'Template downloaded successfully.');
      }
    } catch (e) {
      AppSnackbar.error(context, 'Failed to download template: $e');
    }
  }

  Future<void> pickExcelFile(BuildContext context) async {
    try {
      FilePickerResult? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        selectedFile.value = result.files.first;
        await _parseExcel(context, selectedFile.value!.bytes!);
      }
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_picking_file')}: $e';
      AppSnackbar.error(context, errorMessage.value);
    }
  }

  Future<void> _parseExcel(BuildContext context, List<int> bytes) async {
    isLoading.value = true;
    errorMessage.value = '';
    importedQuestions.clear();

    try {
      var excel = Excel.decodeBytes(bytes);

      for (var table in excel.tables.keys) {
        var sheet = excel.tables[table]!;
        for (int i = 1; i < sheet.rows.length; i++) {
          var row = sheet.rows[i].map((cell) => cell?.value).toList();
          _processRow(row);
        }
      }
    } catch (e) {
      errorMessage.value = 'Failed to parse Excel: $e';
      AppSnackbar.error(context, errorMessage.value);
    } finally {
      isLoading.value = false;
    }
  }

  void processCsvInput(BuildContext context) {
    String input = csvTextController.text.trim();
    if (input.isEmpty) {
      AppSnackbar.error(context, 'Please paste CSV data first.');
      return;
    }

    isLoading.value = true;
    errorMessage.value = '';
    importedQuestions.clear();

    try {
      List<String> lines = [];
      StringBuffer lineBuffer = StringBuffer();
      bool insideQuotes = false;

      for (int i = 0; i < input.length; i++) {
        String c = input[i];
        if (c == '"') {
          if (insideQuotes && i + 1 < input.length && input[i + 1] == '"') {
            lineBuffer.write('""');
            i++;
            continue;
          }
          insideQuotes = !insideQuotes;
        }

        if ((c == '\n' || c == '\r') && !insideQuotes) {
          if (c == '\r' && i + 1 < input.length && input[i + 1] == '\n') {
            i++;
          }
          if (lineBuffer.toString().trim().isNotEmpty) {
            lines.add(lineBuffer.toString());
          }
          lineBuffer.clear();
        } else {
          lineBuffer.write(c);
        }
      }
      if (lineBuffer.toString().trim().isNotEmpty) {
        lines.add(lineBuffer.toString());
      }

      for (String line in lines) {
        if (line.trim().isEmpty) continue;
        List<String> row = _parseCsvRow(line);
        if (row.isEmpty || row.every((element) => element.trim().isEmpty)) continue;
        _processRow(row);
      }

      if (importedQuestions.isNotEmpty) {
        csvTextController.clear();
        AppSnackbar.success(context, 'CSV Parsed Successfully (${importedQuestions.length} questions)!');
      } else {
        AppSnackbar.error(context, 'No valid questions could be parsed from the CSV input.');
      }
    } catch (e) {
      errorMessage.value = 'Failed to parse CSV: $e';
      AppSnackbar.error(context, errorMessage.value);
    } finally {
      isLoading.value = false;
    }
  }

  List<String> _parseCsvRow(String row) {
    List<String> values = [];
    StringBuffer current = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < row.length; i++) {
      String char = row[i];
      if (char == '"') {
        if (inQuotes && i + 1 < row.length && row[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if ((char == ',' || char == '\t') && !inQuotes) {
        values.add(current.toString().trim());
        current.clear();
      } else {
        current.write(char);
      }
    }
    values.add(current.toString().trim());
    return values;
  }

  void _processRow(List<dynamic> row) {
    if (row.every((cell) => cell == null || cell.toString().trim().isEmpty)) return;

    // 🔹 FIX: Pengecekan length yang ketat dan index by element untuk menghindari error toString()
    String typeString = row.isNotEmpty ? row[0]?.toString().trim() ?? '' : '';
    String contentString = row.length > 1 ? row[1]?.toString().trim() ?? '' : '';

    if (typeString.toLowerCase().contains('type (mcq') || typeString.toLowerCase() == 'type') return;

    contentString = contentString.replaceAll(r'\n', '\n').replaceAll('\r\n', '\n');

    String markString = row.length > 2 ? row[2]?.toString().trim() ?? '1' : '1';
    String timerString = row.length > 3 ? row[3]?.toString().trim() ?? '$defaultQuestionTimer' : '$defaultQuestionTimer';

    List<String> rawOptions = [];
    for (int col = 4; col <= 9; col++) {
      if (row.length > col) {
        String opt = (row[col] ?? '').toString().trim();
        if (opt.isNotEmpty) {
          rawOptions.add(opt);
        }
      }
    }

    String answersString = row.length > 10 ? row[10]?.toString().trim() ?? '' : '';
    String explanationString = row.length > 11 ? row[11]?.toString().trim() ?? '' : '';

    explanationString = explanationString.replaceAll(r'\n', '\n').replaceAll('\r\n', '\n');

    if (typeString.isEmpty || contentString.isEmpty) return;

    final lowerType = typeString.toLowerCase();
    QuestionType? qType;
    if (lowerType.contains('single')) {
      qType = QuestionType.mcqSingleAnswer;
    } else if (lowerType.contains('multi') || lowerType.contains('kompleks') || lowerType.contains('multiple')) {
      qType = QuestionType.mcqMultipleAnswer;
    } else if (lowerType.contains('subjective') || lowerType.contains('subjektif') || lowerType.contains('essay')) {
      qType = QuestionType.subjective;
    } else if (lowerType.contains('mcq')) {
      qType = QuestionType.mcqSingleAnswer;
    }

    if (qType == null) return;

    List<String> rawAnswers = [];
    if (answersString.isNotEmpty) {
      String cleanAnswersStr = answersString.replaceAll('[', '').replaceAll(']', '').replaceAll('"', '').replaceAll("'", '').trim();
      rawAnswers = cleanAnswersStr.split(RegExp(r'[,|;\s]+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    }

    List<McqOptionModel> mcqOptions = [];
    List<String> mcqAnswerIds = [];
    List<String> subjectiveAnswers = [];

    if (qType == QuestionType.mcqSingleAnswer || qType == QuestionType.mcqMultipleAnswer) {
      for (String opt in rawOptions) {
        mcqOptions.add(McqOptionModel(id: AppHelper.generateRandomString(10), text: opt));
      }

      for (String ans in rawAnswers) {
        int? optionIndex;
        if (RegExp(r'^[0-9]+$').hasMatch(ans)) {
          optionIndex = int.tryParse(ans);
        } else if (RegExp(r'^[a-zA-Z]$').hasMatch(ans)) {
          optionIndex = ans.toUpperCase().codeUnitAt(0) - 64;
        }

        if (optionIndex != null && optionIndex >= 1 && optionIndex <= rawOptions.length) {
          String optId = mcqOptions[optionIndex - 1].id!;
          if (!mcqAnswerIds.contains(optId)) {
            mcqAnswerIds.add(optId);
          }
        }
      }

      if (mcqAnswerIds.length > 1 && qType == QuestionType.mcqSingleAnswer) {
        qType = QuestionType.mcqMultipleAnswer;
      }
    } else if (qType == QuestionType.subjective) {
      subjectiveAnswers = rawAnswers.map((e) => e.toLowerCase()).toList();
    }

    List<dynamic> parsedContent = [
      {'type': 'markdown', 'data': contentString},
    ];

    importedQuestions.add(
      QuestionModel(
        authorisedUsers: [selectedTeacher.value?.id ?? userController.userData.value?.id ?? ''],
        id: AppHelper.generateRandomString(15),
        prompt: "Imported via Controller",
        questionType: qType,
        questionContent: parsedContent,
        mark: double.tryParse(markString) ?? 1.0,
        timer: int.tryParse(timerString) ?? defaultQuestionTimer,
        mcqOptions: mcqOptions,
        mcqAnswers: mcqAnswerIds,
        subjectivePossibleAnswers: subjectiveAnswers,
        explanation: explanationString,
      ),
    );
  }

  void toggleMcqAnswer(int questionIndex, String optionId) {
    if (questionIndex < 0 || questionIndex >= importedQuestions.length) return;
    final q = importedQuestions[questionIndex];
    List<String> currentAnswers = List<String>.from(q.mcqAnswers ?? []);

    if (q.questionType == QuestionType.mcqSingleAnswer) {
      currentAnswers = [optionId];
    } else if (q.questionType == QuestionType.mcqMultipleAnswer) {
      if (currentAnswers.contains(optionId)) {
        currentAnswers.remove(optionId);
      } else {
        currentAnswers.add(optionId);
      }
    }

    importedQuestions[questionIndex] = q.copyWith(mcqAnswers: currentAnswers);
    importedQuestions.refresh();
  }

  // ========================================================
  // EDITING SECTION - CONTENT
  // ========================================================
  void startEditingContent(int index) {
    if (editingContentIndex.value != null) cancelEditingContent();

    final q = importedQuestions[index];
    String rawText = "";
    if (q.questionContent != null && q.questionContent!.isNotEmpty) {
      rawText = q.questionContent!.first['data'] as String;
    }

    String protectedText = rawText.replaceAllMapped(
      RegExp(r'(\$\$[\s\S]*?\$\$|\$[\s\S]*?\$)', multiLine: true),
      (match) {
        return match.group(1)!.replaceAll(r'\', r'\\');
      },
    );

    final quillDelta = _mdToDelta.convert(protectedText);

    activeQuillController = quill.QuillController(
      document: quill.Document.fromDelta(quillDelta),
      selection: const TextSelection.collapsed(offset: 0),
    );

    editingContentIndex.value = index;
  }

  void saveEditingContent() {
    if (editingContentIndex.value == null || activeQuillController == null) return;

    final delta = activeQuillController!.document.toDelta();
    String rawMarkdown = _deltaToMd.convert(delta);

    String newMarkdown = rawMarkdown
        .replaceAll(r'\\', r'\')
        .replaceAll(r'\{', r'{')
        .replaceAll(r'\}', r'}')
        .replaceAll(r'\(', r'(')
        .replaceAll(r'\)', r')')
        .replaceAll(r'\[', r'[')
        .replaceAll(r'\]', r']')
        .replaceAll(r'\-', r'-')
        .replaceAll(r'\<', r'<')
        .replaceAll(r'\>', r'>')
        .replaceAll(r'\.', r'.')
        .replaceAll(r'\_', r'_')
        .replaceAll(r'\*', r'*')
        .replaceAll(r'\+', r'+')
        .replaceAll(r'\=', r'=')
        .replaceAll(r'\!', r'!');

    newMarkdown = newMarkdown.replaceAllMapped(
      RegExp(r'^( +|\t+)(?=\S)', multiLine: true),
      (match) {
        int spaceCount = match.group(1)!.replaceAll('\t', '    ').length;
        return '&nbsp;' * spaceCount;
      },
    );
    newMarkdown = newMarkdown.replaceAllMapped(RegExp(r'(\S)[ \t]*$', multiLine: true), (match) => '${match.group(1)}  ');
    newMarkdown = newMarkdown.replaceAll(RegExp(r'\n{3,}'), '\n\n&nbsp;\n\n');

    final index = editingContentIndex.value!;
    final q = importedQuestions[index];

    final newContent = [
      {'type': 'markdown', 'data': newMarkdown},
    ];

    importedQuestions[index] = q.copyWith(questionContent: newContent);

    editingContentIndex.value = null;
    activeQuillController?.dispose();
    activeQuillController = null;
    importedQuestions.refresh();
  }

  void cancelEditingContent() {
    editingContentIndex.value = null;
    activeQuillController?.dispose();
    activeQuillController = null;
  }

  // ========================================================
  // EDITING SECTION - EXPLANATION
  // ========================================================
  void startEditingExplanation(int index) {
    if (editingExplanationIndex.value != null) cancelEditingExplanation();

    final q = importedQuestions[index];
    editExplanationController.text = q.explanation ?? '';
    editingExplanationIndex.value = index;
  }

  void saveEditingExplanation() {
    if (editingExplanationIndex.value == null) return;

    final index = editingExplanationIndex.value!;
    final q = importedQuestions[index];

    importedQuestions[index] = q.copyWith(explanation: editExplanationController.text.trim());

    editingExplanationIndex.value = null;
    editExplanationController.clear();
    importedQuestions.refresh();
  }

  void cancelEditingExplanation() {
    editingExplanationIndex.value = null;
    editExplanationController.clear();
  }

  // ========================================================
  // SAVING
  // ========================================================
  Future<void> saveQuestions(BuildContext context) async {
    if (isSaving.value) return;

    if (importedQuestions.isEmpty) {
      AppSnackbar.error(context, 'No valid questions to save.');
      return;
    }

    if (selectedQuestionGroup.value == null) {
      AppSnackbar.error(context, 'Please select a Question Group.');
      return;
    }

    if (editingContentIndex.value != null || editingExplanationIndex.value != null) {
      AppSnackbar.error(context, 'Please save or cancel your active edits first.');
      return;
    }

    for (int i = 0; i < importedQuestions.length; i++) {
      final q = importedQuestions[i];
      if ((q.questionType == QuestionType.mcqSingleAnswer || q.questionType == QuestionType.mcqMultipleAnswer) && (q.mcqAnswers == null || q.mcqAnswers!.isEmpty)) {
        AppSnackbar.error(context, 'Kunci jawaban belum ditentukan pada soal nomor ${i + 1}.');
        return;
      }
    }

    isSaving.value = true;

    try {
      final batch = FirebaseFirestore.instance.batch();
      String authorId = selectedTeacher.value?.id ?? userController.userData.value?.id ?? '';

      for (var question in importedQuestions) {
        final ref = _firestoreRef.questionRef.doc();

        List questionContent = question.questionContent!;
        if (questionContent.first['type'] == 'markdown') {
          final markdownContent = questionContent.first['data'] as String;
          questionContent = [
            {'type': 'text', 'data': markdownContent},
          ];
        }

        final questionData = question.copyWith(
          id: ref.id,
          authorId: authorId,
          authorisedUsers: [authorId],
          groupId: selectedQuestionGroup.value!.id,
          questionContent: questionContent,
          explanation: question.explanation ?? '',
          createdAt: Timestamp.now(),
        );

        batch.set(ref, questionData.toFirestore(), SetOptions(merge: true));
      }

      await batch.commit();
      AppSnackbar.success(context, 'Imported ${importedQuestions.length} questions successfully!');
      Navigator.pop(context, true);
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_saving_questions')}: $e';
      AppSnackbar.error(context, errorMessage.value);
    } finally {
      isSaving.value = false;
    }
  }

  void clearSelection() {
    selectedFile.value = null;
    importedQuestions.clear();
    errorMessage.value = '';
    csvTextController.clear();
    cancelEditingContent();
    cancelEditingExplanation();
  }
}
