import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:markdown_quill/markdown_quill.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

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

  late MarkdownToDelta _mdToDelta;

  @override
  void onInit() {
    super.onInit();
    // Initialize the Markdown to Quill Delta converter
    final mdDocument = md.Document(
      encodeHtml: false,
      extensionSet: md.ExtensionSet.gitHubFlavored,
    );
    _mdToDelta = MarkdownToDelta(markdownDocument: mdDocument);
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

      // Add Headers
      sheetObject.appendRow([
        TextCellValue('Type (MCQ Single, MCQ Multi, Subjective)'),
        TextCellValue('Question Content'),
        TextCellValue('Mark'),
        TextCellValue('Timer (Seconds)'),
        TextCellValue('Option 1'),
        TextCellValue('Option 2'),
        TextCellValue('Option 3'),
        TextCellValue('Option 4'),
        TextCellValue('Option 5'),
        TextCellValue('Option 6'),
        TextCellValue('Answers (MCQ: 1, 2, 3 etc | Subjective: tags)'),
        TextCellValue('Explanation'),
      ]);

      // Example 1: MCQ Single
      sheetObject.appendRow([
        TextCellValue('MCQ Single'),
        TextCellValue('What is the capital of Indonesia?'),
        TextCellValue('1'),
        TextCellValue('120'),
        TextCellValue('Jakarta'),
        TextCellValue('Bandung'),
        TextCellValue('Surabaya'),
        TextCellValue('Medan'),
        TextCellValue(''),
        TextCellValue(''),
        TextCellValue('1'),
        TextCellValue('Jakarta is the capital and largest city.'),
      ]);

      // Example 2: MCQ Multi
      sheetObject.appendRow([
        TextCellValue('MCQ Multi'),
        TextCellValue('Which of these are programming languages?'),
        TextCellValue('2'),
        TextCellValue('120'),
        TextCellValue('Dart'),
        TextCellValue('HTML'),
        TextCellValue('Flutter'),
        TextCellValue('Python'),
        TextCellValue('Banana'),
        TextCellValue('C++'),
        TextCellValue('1|4|6'),
        TextCellValue('HTML is markup, Flutter is a framework, Banana is a fruit.'),
      ]);

      // Example 3: Subjective
      sheetObject.appendRow([
        TextCellValue('Subjective'),
        TextCellValue('Explain the core concept of Firebase briefly.'),
        TextCellValue('5'),
        TextCellValue('300'),
        TextCellValue(''),
        TextCellValue(''),
        TextCellValue(''),
        TextCellValue(''),
        TextCellValue(''),
        TextCellValue(''),
        TextCellValue('database|backend|nosql'),
        TextCellValue('Firebase is a Backend-as-a-Service.'),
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
      FilePickerResult? result = await FilePicker.platform.pickFiles(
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
          var row = sheet.rows[i];

          if (row.every((cell) => cell?.value == null)) continue;

          String typeString = row.length > 0 ? row[0]?.value.toString().trim() ?? '' : '';
          String contentString = row.length > 1 ? row[1]?.value.toString().trim() ?? '' : '';
          String markString = row.length > 2 ? row[2]?.value.toString().trim() ?? '1' : '1';
          String timerString = row.length > 3 ? row[3]?.value.toString().trim() ?? '$defaultQuestionTimer' : '$defaultQuestionTimer';

          List<String> rawOptions = [];
          for (int col = 4; col <= 9; col++) {
            if (row.length > col) {
              String opt = row[col]?.value.toString().trim() ?? '';
              if (opt.isNotEmpty) {
                rawOptions.add(opt);
              }
            }
          }

          String answersString = row.length > 10 ? row[10]?.value.toString().trim() ?? '' : '';
          String explanationString = row.length > 11 ? row[11]?.value.toString().trim() ?? '' : '';

          if (typeString.isEmpty || contentString.isEmpty) {
            continue;
          }

          QuestionType? qType;
          if (typeString.toLowerCase().contains('single')) {
            qType = QuestionType.mcqSingleAnswer;
          } else if (typeString.toLowerCase().contains('multi')) {
            qType = QuestionType.mcqMultipleAnswer;
          } else if (typeString.toLowerCase().contains('subjective')) {
            qType = QuestionType.subjective;
          }

          if (qType == null) continue;

          List<String> rawAnswers = answersString.isNotEmpty ? answersString.split('|').map((e) => e.trim()).toList() : [];

          List<McqOptionModel> mcqOptions = [];
          List<String> mcqAnswerIds = [];
          List<String> subjectiveAnswers = [];

          if (qType == QuestionType.mcqSingleAnswer || qType == QuestionType.mcqMultipleAnswer) {
            for (String opt in rawOptions) {
              mcqOptions.add(McqOptionModel(id: AppHelper.generateRandomString(10), text: opt));
            }

            for (String ans in rawAnswers) {
              String cleanAns = ans.replaceAll(RegExp(r'[^0-9]'), '');
              int? optionIndex = int.tryParse(cleanAns);

              if (optionIndex != null && optionIndex >= 1 && optionIndex <= rawOptions.length) {
                mcqAnswerIds.add(mcqOptions[optionIndex - 1].id!);
              }
            }
          } else if (qType == QuestionType.subjective) {
            subjectiveAnswers = rawAnswers.map((e) => e.toLowerCase()).toList();
          }

          // Temporarily hold as markdown, identically to AiQuestionCreationController
          List<dynamic> parsedContent = [
            {'type': 'markdown', 'data': contentString},
          ];

          importedQuestions.add(
            QuestionModel(
              authorisedUsers: [selectedTeacher.value?.id ?? userController.userData.value?.id ?? ''],
              id: AppHelper.generateRandomString(15),
              prompt: "Imported from Excel",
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
      }
    } catch (e) {
      errorMessage.value = 'Failed to parse Excel: $e';
      AppSnackbar.error(context, errorMessage.value);
    } finally {
      isLoading.value = false;
    }
  }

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

    isSaving.value = true;

    try {
      final batch = FirebaseFirestore.instance.batch();
      String authorId = selectedTeacher.value?.id ?? userController.userData.value?.id ?? '';

      for (var question in importedQuestions) {
        final ref = _firestoreRef.questionRef.doc();

        // CONVERT MARKDOWN TO DELTA HERE (Same logic as AI controller)
        List questionContent = question.questionContent!;
        if (questionContent.first['type'] == 'markdown') {
          final markdownContent = questionContent.first['data'] as String;
          final quillDelta = _mdToDelta.convert(markdownContent);
          final quillDeltaJson = quillDelta.toJson();
          questionContent = [
            {'type': 'text', 'data': AppHelper.jsonEncodeHelper(quillDeltaJson)},
          ];
        }

        final questionData = question.copyWith(
          id: ref.id,
          authorId: authorId,
          authorisedUsers: [authorId],
          groupId: selectedQuestionGroup.value!.id,
          questionContent: questionContent,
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
  }
}
