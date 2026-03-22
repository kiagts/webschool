import 'package:flutter/foundation.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;

class ExamMonitorController extends GetxController {
  final String examId;
  ExamMonitorController({required this.examId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final isLoading = true.obs;
  final errorMessage = ''.obs;
  final exam = Rxn<OnlineExamModel>();
  final isExporting = false.obs;

  final selectedFilter = AppHelper.translate('total').obs;
  final monitoredClasses = <ClassroomModel>[].obs;

  void setFilter(String filter) {
    selectedFilter.value = filter;
  }

  @override
  void onInit() {
    super.onInit();
    _loadMonitorData();
  }

  Future<void> _loadMonitorData() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final doc = await dbRefs.onlineExamRef.doc(examId).get();
      if (!doc.exists) throw Exception(AppHelper.translate('exam_not_found'));

      final examData = OnlineExamModel.fromFirestore(doc);
      exam.value = examData;

      final currentUser = userController.userData.value;
      if (currentUser == null) throw Exception(AppHelper.translate('user_not_logged_in'));

      List<String> relevantClassIds = [];

      if (currentUser.role == 'admin' || currentUser.role == 'adminDepartment') {
        relevantClassIds = examData.assignedClassIds;
      } else {
        bool isSpecificClassProctor = false;
        examData.classProctors.forEach((classId, proctors) {
          if (proctors.contains(currentUser.id) && examData.assignedClassIds.contains(classId)) {
            relevantClassIds.add(classId);
            isSpecificClassProctor = true;
          }
        });

        if (!isSpecificClassProctor) {
          relevantClassIds = examData.assignedClassIds;
        }
      }

      if (relevantClassIds.isNotEmpty) {
        List<ClassroomModel> fetchedClasses = [];
        for (var i = 0; i < relevantClassIds.length; i += 10) {
          final chunk = relevantClassIds.skip(i).take(10).toList();
          final classDocs = await dbRefs.classroomRef.where(FieldPath.documentId, whereIn: chunk).get();
          for (var c in classDocs.docs) {
            fetchedClasses.add(ClassroomModel.fromFirestore(c));
          }
        }

        fetchedClasses.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
        monitoredClasses.assignAll(fetchedClasses);
      } else {
        errorMessage.value = AppHelper.translate('not_assigned_monitor');
      }
    } catch (e) {
      debugPrint("Error loading monitor data: $e");
      errorMessage.value = AppHelper.translate('failed_load_monitor');
    } finally {
      isLoading.value = false;
    }
  }

  Future<List<UserModel>> getStudentsForClass(String classId) async {
    try {
      List<UserModel> students = await UserService.getStudentByClass(classId);
      students.sort((a, b) {
        final nameA = (a.name ?? '').toLowerCase();
        final nameB = (b.name ?? '').toLowerCase();
        return nameA.compareTo(nameB);
      });
      return students;
    } catch (e) {
      debugPrint("Error fetching students for class $classId: $e");
      return [];
    }
  }

  Stream<List<ExamResultModel>> streamClassExamResults(String classId) {
    return dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('classroomId', isEqualTo: classId).snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => ExamResultModel.fromFirestore(doc)).toList();
    });
  }

  void _showSnackBar(BuildContext context, String message, {bool isError = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> sendStudentMessage(BuildContext context, String resultId, String message) async {
    try {
      await dbRefs.examResultsRef.doc(resultId).update({'proctorMessage': message});
      _showSnackBar(context, AppHelper.translate('msg_sent_success'));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate('msg_sent_failed', args: [e.toString()]), isError: true);
    }
  }

  Future<void> toggleStudentPause(BuildContext context, ExamResultModel result, {String? pauseMessage}) async {
    try {
      if (result.isPaused) {
        final newEndAt = DateTime.now().add(Duration(seconds: result.remainingSeconds));
        await dbRefs.examResultsRef.doc(result.id).update({
          'isPaused': false,
          'endAt': Timestamp.fromDate(newEndAt),
          'remainingSeconds': 0,
          'proctorMessage': '',
        });
        _showSnackBar(context, AppHelper.translate('exam_resumed'));
      } else {
        int remaining = 0;
        if (result.endAt != null) {
          remaining = result.endAt!.toDate().difference(DateTime.now()).inSeconds;
          if (remaining < 0) remaining = 0;
        }
        await dbRefs.examResultsRef.doc(result.id).update({
          'isPaused': true,
          'remainingSeconds': remaining,
          'endAt': FieldValue.delete(),
          if (pauseMessage != null && pauseMessage.isNotEmpty) 'proctorMessage': pauseMessage,
        });
        _showSnackBar(context, AppHelper.translate('exam_paused'));
      }
    } catch (e) {
      _showSnackBar(context, AppHelper.translate('pause_resume_failed', args: [e.toString()]), isError: true);
    }
  }

  Future<void> suspendStudentExam(BuildContext context, String resultId) async {
    try {
      await _forceSubmitAndGradeExam(context, resultId, ExamResultStatus.auto_submitted, AppHelper.translate('exam_force_stopped_msg'));
      _showSnackBar(context, AppHelper.translate('exam_suspended_success'));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate('exam_suspend_failed', args: [e.toString()]), isError: true);
    }
  }

  Future<void> markExamAsDone(BuildContext context, String resultId) async {
    try {
      await _forceSubmitAndGradeExam(context, resultId, ExamResultStatus.submitted, AppHelper.translate('exam_manual_finish_msg'));
      _showSnackBar(context, AppHelper.translate('exam_marked_done_success'));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate('exam_mark_done_failed', args: [e.toString()]), isError: true);
    }
  }

  Future<void> resetStudentExam(BuildContext context, String resultId) async {
    try {
      await dbRefs.examResultsRef.doc(resultId).update({
        'status': examResultStatusRequest(ExamResultStatus.pending),
        'answers': [],
        'currentQuestionId': FieldValue.delete(),
        'startAt': FieldValue.delete(),
        'endAt': FieldValue.delete(),
        'finishAt': FieldValue.delete(),
        'timeSpentSeconds': 0,
        'remainingSeconds': 0,
        'isPaused': false,
        'proctorMessage': AppHelper.translate('exam_reset_msg'),
      });
      _showSnackBar(context, AppHelper.translate('exam_reset_success'));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate('exam_reset_failed', args: [e.toString()]), isError: true);
    }
  }

  Future<void> _forceSubmitAndGradeExam(BuildContext context, String resultId, ExamResultStatus status, String proctorMessage) async {
    try {
      final resultDoc = await dbRefs.examResultsRef.doc(resultId).get();
      if (!resultDoc.exists) throw Exception("Exam result document not found");

      final examResult = ExamResultModel.fromFirestore(resultDoc);
      final listAnswer = examResult.answers.toList();

      final listQuestion = await FirebaseService.getItemsByListId<QuestionModel>(
        collectionRef: dbRefs.questionRef,
        listIds: examResult.questions.map((e) => e.toString()).toList(),
        fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
      );

      final questionMap = {for (var q in listQuestion) q.id!: q};

      double maxTotalMark = 0;
      double totalMark = 0;
      ExamPassingStatus passingStatus;
      bool isValidated = true;

      for (final questionId in examResult.questions) {
        final answer = listAnswer.firstWhereOrNull((element) => element.questionId == questionId);
        final question = questionMap[questionId];

        if (question == null || question.mark == null) continue;

        maxTotalMark += question.mark!;

        if (answer != null) {
          answer.maxMark = question.mark!;

          if (question.questionType == QuestionType.mcqSingleAnswer) {
            final questionAnswerList = [...(question.mcqAnswers ?? [])];
            final userAnswerList = [...(answer.mcqAnswer)];
            if (userAnswerList.length != 1 || questionAnswerList.length != 1) {
              answer.mark = 0;
              answer.isCorrect = false;
            } else if (questionAnswerList.first == userAnswerList.first) {
              totalMark += question.mark!;
              answer.mark = question.mark!;
              answer.isCorrect = true;
            } else {
              answer.mark = 0;
              answer.isCorrect = false;
            }
          } else if (question.questionType == QuestionType.mcqMultipleAnswer) {
            if ((question.mcqAnswers ?? []).isEmpty || (question.mcqOptions ?? []).isEmpty) {
              answer.mark = 0;
              answer.isCorrect = false;
            } else {
              final correctAnswers = [...(question.mcqAnswers ?? [])];
              final userAnswers = [...(answer.mcqAnswer)];

              int correctCount = 0;
              for (var ua in userAnswers) {
                if (correctAnswers.contains(ua)) {
                  correctCount++;
                }
              }

              double percentage = correctCount / correctAnswers.length;
              if (percentage > 1.0) percentage = 1.0;

              answer.mark = (percentage * question.mark!).clamp(0.0, question.mark!);
              totalMark += answer.mark;
              answer.isCorrect = (answer.mark == question.mark!);
            }
          } else if (question.questionType == QuestionType.crossWord) {
            final questionAnswerList = (question.crosswordAnswers ?? []).map((e) => e.toString().trim().toLowerCase()).toList();
            final userAnswerList = (answer.crosswordAnswer).map((e) => e.toString().trim().toLowerCase()).toList();

            if (questionAnswerList.isEmpty) {
              answer.mark = 0;
              answer.isCorrect = false;
            } else {
              int correctCount = 0;
              int totalCrosswordAnswers = questionAnswerList.length;

              for (var ua in userAnswerList) {
                if (ua.isNotEmpty && questionAnswerList.contains(ua)) {
                  correctCount++;
                }
              }

              double percentage = correctCount / totalCrosswordAnswers;
              if (percentage > 1.0) percentage = 1.0;

              answer.mark = percentage * question.mark!;
              totalMark += answer.mark;
              answer.isCorrect = (answer.mark == question.mark!);
            }
          } else if (question.questionType == QuestionType.subjective) {
            if (question.subjectiveAutoValidate ?? false) {
              if ((question.subjectivePossibleAnswers ?? []).isEmpty) {
                answer.mark = 0;
                answer.isCorrect = false;
              } else {
                final userAnswerText = answer.subjectiveAnswer.trim().toLowerCase();
                final possibleAnswers = question.subjectivePossibleAnswers!.map((e) => e.trim().toLowerCase()).toList();

                final isCorrect = possibleAnswers.contains(userAnswerText);
                answer.mark = isCorrect ? question.mark! : 0;
                answer.isCorrect = isCorrect;
                totalMark += answer.mark;
              }
            } else {
              isValidated = false;
              answer.mark = 0;
              answer.isCorrect = false;
            }
          }
        } else {
          listAnswer.add(ExamResultAnswerModel(questionId: questionId, mcqAnswer: [], crosswordAnswer: [], subjectiveAnswer: '', answerFile: '', isCorrect: false, inReview: false, mark: 0, maxMark: question.mark!));
        }
      }

      final markPercentage = (maxTotalMark == 0) ? 0 : (totalMark / maxTotalMark) * 100;
      passingStatus = markPercentage >= (examResult.passingGrade) ? ExamPassingStatus.passed : ExamPassingStatus.failed;

      final internetTime = await AppService.getInternetTime() ?? DateTime.now();
      final difference = internetTime.difference((examResult.startAt ?? firestore.Timestamp.now()).toDate());
      final spentTime = difference.inSeconds;

      await dbRefs.examResultsRef.doc(resultId).update({
        'answers': listAnswer.map((e) => e.toMap()).toList(),
        'totalMark': totalMark,
        'maxMark': maxTotalMark,
        'markPercentage': double.tryParse('$markPercentage') ?? 0,
        'passingStatus': examPassingStatusRequest(passingStatus),
        'finishAt': firestore.FieldValue.serverTimestamp(),
        'timeSpentSeconds': spentTime,
        'status': examResultStatusRequest(status),
        'isValidated': isValidated,
        'isGraded': isValidated,
        'isPaused': false,
        'proctorMessage': proctorMessage,
      });
    } catch (e) {
      throw Exception(AppHelper.translate('grade_submit_failed', args: [e.toString()]));
    }
  }

  Future<void> deleteStudentExam(BuildContext context, String resultId) async {
    try {
      await dbRefs.examResultsRef.doc(resultId).delete();
      _showSnackBar(context, AppHelper.translate('exam_delete_success'));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate('exam_delete_failed', args: [e.toString()]), isError: true);
    }
  }

  void _setCell(excel_package.Sheet sheet, int colIndex, int rowIndex, dynamic value, excel_package.CellStyle style) {
    var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex));
    if (value is String) {
      cell.value = excel_package.TextCellValue(value);
    } else if (value is int) {
      cell.value = excel_package.IntCellValue(value);
    } else if (value is double) {
      cell.value = excel_package.DoubleCellValue(value);
    }
    cell.cellStyle = style;
  }

  Future<void> exportClassToExcel(BuildContext context, String classId) async {
    if (isExporting.value) return;
    isExporting.value = true;

    try {
      final classroom = monitoredClasses.firstWhereOrNull((c) => c.id == classId);
      final currentExam = exam.value;

      if (classroom == null || currentExam == null) {
        throw Exception(AppHelper.translate('class_exam_not_found'));
      }

      final students = await getStudentsForClass(classId);
      final resultsSnapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('classroomId', isEqualTo: classId).get();

      final results = resultsSnapshot.docs.map((doc) => ExamResultModel.fromFirestore(doc)).toList();
      final resultByStudentMap = {for (var result in results) result.studentId: result};

      final excel = excel_package.Excel.createExcel();
      final String sheetName = AppHelper.translate('exam_report');
      excel.rename(excel.getDefaultSheet()!, sheetName);
      final excel_package.Sheet sheet = excel[sheetName];

      final borderSideSubtle = excel_package.Border(
        borderStyle: excel_package.BorderStyle.Thin,
        borderColorHex: excel_package.ExcelColor.fromHexString('FFD6D6D6'),
      );

      final baseStyle = excel_package.CellStyle(
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        fontSize: 10,
        verticalAlign: excel_package.VerticalAlign.Center,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        leftBorder: borderSideSubtle,
        rightBorder: borderSideSubtle,
        topBorder: borderSideSubtle,
        bottomBorder: borderSideSubtle,
      );

      final headerStyle = baseStyle.copyWith(
        fontSizeVal: 11,
        boldVal: true,
        fontColorHexVal: excel_package.ExcelColor.white,
        backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FF1565C0'),
      );

      final titleStyle = excel_package.CellStyle(
        fontSize: 14,
        bold: true,
        fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
      );

      final nameStyle = baseStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left);

      List<String> columns = [
        AppHelper.translate('col_no'),
        AppHelper.translate('col_student_name'),
        AppHelper.translate('col_status'),
        AppHelper.translate('col_answered'),
        AppHelper.translate('col_mark'),
        AppHelper.translate('col_start_time'),
        AppHelper.translate('col_finish_time'),
        AppHelper.translate('col_duration'),
        AppHelper.translate('col_validated'),
        AppHelper.translate('col_proctor_message'),
      ];
      int colCount = columns.length;

      sheet.merge(excel_package.CellIndex.indexByString("A1"), excel_package.CellIndex.indexByColumnRow(columnIndex: colCount - 1, rowIndex: 0));
      var titleCell = sheet.cell(excel_package.CellIndex.indexByString("A1"));
      titleCell.value = excel_package.TextCellValue((currentExam.title).toUpperCase());
      titleCell.cellStyle = titleStyle;
      sheet.setRowHeight(0, 30.0);

      sheet.merge(excel_package.CellIndex.indexByString("A2"), excel_package.CellIndex.indexByColumnRow(columnIndex: colCount - 1, rowIndex: 1));
      var classCell = sheet.cell(excel_package.CellIndex.indexByString("A2"));
      classCell.value = excel_package.TextCellValue(AppHelper.translate('classroom_label', args: [classroom.name ?? '', DateTime.now().toString().substring(0, 16)]));
      classCell.cellStyle = titleStyle.copyWith(fontSizeVal: 11, boldVal: false);
      sheet.setRowHeight(1, 20.0);
      sheet.setRowHeight(2, 10.0);

      int headerRowIndex = 3;
      sheet.setRowHeight(headerRowIndex, 25.0);
      for (var i = 0; i < columns.length; i++) {
        _setCell(sheet, i, headerRowIndex, columns[i], headerStyle);
      }

      int currentRowIndex = headerRowIndex + 1;
      int studentCount = 1;

      for (var student in students) {
        sheet.setRowHeight(currentRowIndex, 22.0);
        final result = resultByStudentMap[student.id];

        if (result == null) {
          _setCell(sheet, 0, currentRowIndex, studentCount, baseStyle);
          _setCell(sheet, 1, currentRowIndex, student.name ?? '-', nameStyle);
          _setCell(sheet, 2, currentRowIndex, AppHelper.translate('not_started'), baseStyle);
          for (int c = 3; c < columns.length; c++) {
            _setCell(sheet, c, currentRowIndex, '-', baseStyle);
          }
        } else {
          String statusText = AppHelper.translate('status_${result.status.name}');
          String answered = '${result.answeredCount}/${result.totalQuestionsCount}';
          String mark = result.markPercentage.toStringAsFixed(1);
          String start = result.startAt != null ? result.startAt!.toDate().toString().substring(0, 16) : '-';
          String finish = result.finishAt != null ? result.finishAt!.toDate().toString().substring(0, 16) : '-';
          String duration = (result.timeSpentSeconds / 60).toStringAsFixed(0);
          String validated = result.isValidated ? AppHelper.translate('lbl_yes') : AppHelper.translate('lbl_no');
          String proctorMsg = result.proctorMessage.isNotEmpty ? result.proctorMessage : '-';

          _setCell(sheet, 0, currentRowIndex, studentCount, baseStyle);
          _setCell(sheet, 1, currentRowIndex, student.name ?? '-', nameStyle);
          _setCell(sheet, 2, currentRowIndex, statusText.toUpperCase(), baseStyle);
          _setCell(sheet, 3, currentRowIndex, answered, baseStyle);
          _setCell(sheet, 4, currentRowIndex, mark, baseStyle);
          _setCell(sheet, 5, currentRowIndex, start, baseStyle);
          _setCell(sheet, 6, currentRowIndex, finish, baseStyle);
          _setCell(sheet, 7, currentRowIndex, duration, baseStyle);
          _setCell(sheet, 8, currentRowIndex, validated, baseStyle);
          _setCell(sheet, 9, currentRowIndex, proctorMsg, nameStyle);
        }

        currentRowIndex++;
        studentCount++;
      }

      sheet.setColumnWidth(0, 8.0);
      sheet.setColumnWidth(1, 35.0);
      for (var i = 2; i < columns.length; i++) {
        sheet.setColumnAutoFit(i);
      }
      sheet.setColumnWidth(5, 18.0);
      sheet.setColumnWidth(6, 18.0);
      sheet.setColumnWidth(9, 45.0);

      String safeClassName = classroom.name?.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_') ?? 'Class';
      String fileName = '${DateTime.now().millisecondsSinceEpoch}_${safeClassName}_ExamReport';
      var fileBytes = excel.save();

      if (fileBytes == null) throw Exception(AppHelper.translate('excel_encoding_failed'));

      Uint8List uint8list = Uint8List.fromList(fileBytes);

      if (kIsWeb) {
        await FileSaver.instance.saveFile(
          name: fileName,
          bytes: uint8list,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      } else {
        await FileSaver.instance.saveAs(
          name: fileName,
          bytes: uint8list,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      }

      _showSnackBar(context, AppHelper.translate('export_success'));
    } catch (e) {
      _showSnackBar(context, AppHelper.translate('export_failed', args: [e.toString()]), isError: true);
    } finally {
      isExporting.value = false;
    }
  }
}
