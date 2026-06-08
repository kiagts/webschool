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
import 'package:skulhub/utils/helpers/capitalize.dart';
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
  final isResyncing = false.obs;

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
      // MENGGUNAKAN WAKTU INTERNET UNTUK AKURASI DURASI
      final now = await AppService.getInternetTime() ?? DateTime.now();

      if (result.isPaused) {
        final newEndAt = now.add(Duration(seconds: result.remainingSeconds));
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
          remaining = result.endAt!.toDate().difference(now).inSeconds;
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
      await _forceSubmitAndGradeExam(
        context,
        resultId,
        ExamResultStatus.suspended,
        AppHelper.translate('exam_force_stopped_msg'),
      );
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

  Future<void> resyncStudentScore(BuildContext context, String resultId, {bool showSnack = true}) async {
    try {
      final resultDoc = await dbRefs.examResultsRef.doc(resultId).get();
      if (!resultDoc.exists) return;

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
            }
          }
        }
      }

      final markPercentage = (maxTotalMark == 0) ? 0 : (totalMark / maxTotalMark) * 100;
      final passingStatus = markPercentage >= (examResult.passingGrade) ? ExamPassingStatus.passed : ExamPassingStatus.failed;

      await dbRefs.examResultsRef.doc(resultId).update({
        'answers': listAnswer.map((e) => e.toMap()).toList(),
        'totalMark': totalMark,
        'maxMark': maxTotalMark,
        'markPercentage': double.tryParse('$markPercentage') ?? 0,
        'passingStatus': examPassingStatusRequest(passingStatus),
      });

      if (showSnack) _showSnackBar(context, 'Berhasil melakukan sinkronisasi nilai.');
    } catch (e) {
      if (showSnack) _showSnackBar(context, 'Gagal sinkronisasi: $e', isError: true);
    }
  }

  Future<void> bulkResyncClassScores(BuildContext context, String classId) async {
    if (isResyncing.value) return;
    isResyncing.value = true;

    try {
      final resultsSnapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('classroomId', isEqualTo: classId).get();

      int count = 0;
      for (var doc in resultsSnapshot.docs) {
        await resyncStudentScore(context, doc.id, showSnack: false);
        count++;
      }

      _showSnackBar(context, 'Berhasil sinkronisasi ulang nilai untuk $count siswa.');
    } catch (e) {
      _showSnackBar(context, 'Gagal sinkronisasi massal: $e', isError: true);
    } finally {
      isResyncing.value = false;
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

  // Fungsi Helper untuk membersihkan nama sheet (Excel punya limit 31 karakter & dilarang simbol tertentu)
  String _sanitizeSheetName(String name) {
    String clean = name.replaceAll(RegExp(r'[\\/?*\[\]:]'), '');
    if (clean.length > 30) return clean.substring(0, 30);
    return clean;
  }

  Future<void> exportToExcel(BuildContext context, {String? specificClassId, bool exportAll = false}) async {
    if (isExporting.value) return;
    isExporting.value = true;

    try {
      final currentExam = exam.value;
      if (currentExam == null) throw Exception("Ujian tidak ditemukan");

      List<ClassroomModel> classesToExport = [];
      if (exportAll) {
        classesToExport = monitoredClasses;
      } else if (specificClassId != null) {
        final target = monitoredClasses.firstWhereOrNull((c) => c.id == specificClassId);
        if (target != null) classesToExport.add(target);
      }

      if (classesToExport.isEmpty) throw Exception("Tidak ada kelas untuk di-export");

      final excel = excel_package.Excel.createExcel();
      String? defaultSheet = excel.getDefaultSheet();

      for (var classroom in classesToExport) {
        String sheetName = _sanitizeSheetName(classroom.name ?? 'Kelas');
        excel_package.Sheet sheet = excel[sheetName];

        // --- STYLING AREA ---
        final borderSide = excel_package.Border(
          borderStyle: excel_package.BorderStyle.Thin,
          borderColorHex: excel_package.ExcelColor.fromHexString('FFD6D6D6'),
        );

        final mainTitleStyle = excel_package.CellStyle(
          bold: true,
          fontSize: 16,
          fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
          horizontalAlign: excel_package.HorizontalAlign.Center,
          verticalAlign: excel_package.VerticalAlign.Center,
          backgroundColorHex: excel_package.ExcelColor.fromHexString('FFF5F5F5'),
        );

        final infoStyle = excel_package.CellStyle(
          fontSize: 11,
          fontFamily: excel_package.getFontFamily(excel_package.FontFamily.Calibri),
          horizontalAlign: excel_package.HorizontalAlign.Center,
          verticalAlign: excel_package.VerticalAlign.Center,
        );

        final baseStyle = excel_package.CellStyle(
          fontSize: 10,
          verticalAlign: excel_package.VerticalAlign.Center,
          horizontalAlign: excel_package.HorizontalAlign.Center,
          leftBorder: borderSide,
          rightBorder: borderSide,
          topBorder: borderSide,
          bottomBorder: borderSide,
          textWrapping: excel_package.TextWrapping.WrapText,
        );

        final headerTableStyle = baseStyle.copyWith(
          fontSizeVal: 11,
          boldVal: true,
          fontColorHexVal: excel_package.ExcelColor.white,
          backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FF1A237E'),
        );

        // Style khusus untuk Highlight Merah (Status Belum Mulai / Pending)
        final alertStyle = baseStyle.copyWith(
          boldVal: true,
          fontColorHexVal: excel_package.ExcelColor.white,
          backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFD32F2F'), // Merah Solid
        );

        // --- DATA PREPARATION ---
        final students = await getStudentsForClass(classroom.id ?? '');
        final resultsSnapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('classroomId', isEqualTo: classroom.id).get();

        final results = resultsSnapshot.docs.map((doc) => ExamResultModel.fromFirestore(doc)).toList();
        final resultByStudentMap = {for (var result in results) result.studentId: result};

        List<String> columns = [
          AppHelper.translate('col_no').toTitleCase(),
          AppHelper.translate('col_student_name').toTitleCase(),
          AppHelper.translate('col_status').toTitleCase(),
          AppHelper.translate('col_suspicious').toTitleCase(), // Pastikan key ini sudah ada di file terjemahan Anda
          AppHelper.translate('col_answered').toTitleCase(),
          AppHelper.translate('col_mark').toTitleCase(),
          AppHelper.translate('col_start_time').toTitleCase(),
          AppHelper.translate('col_finish_time').toTitleCase(),
          AppHelper.translate('col_duration').toTitleCase(),
          AppHelper.translate('col_validated').toTitleCase(),
          AppHelper.translate('col_proctor_message').toTitleCase(),
        ];

        // --- DRAW PROFESSIONAL HEADER ---
        sheet.merge(excel_package.CellIndex.indexByString("A1"), excel_package.CellIndex.indexByColumnRow(columnIndex: columns.length - 1, rowIndex: 0));
        var cellA1 = sheet.cell(excel_package.CellIndex.indexByString("A1"));
        cellA1.value = excel_package.TextCellValue("LAPORAN HASIL UJIAN ONLINE");
        cellA1.cellStyle = mainTitleStyle;
        sheet.setRowHeight(0, 40);

        sheet.merge(excel_package.CellIndex.indexByString("A2"), excel_package.CellIndex.indexByColumnRow(columnIndex: columns.length - 1, rowIndex: 1));
        var cellA2 = sheet.cell(excel_package.CellIndex.indexByString("A2"));
        cellA2.value = excel_package.TextCellValue("${currentExam.title} | Kelas: ${classroom.name}");
        cellA2.cellStyle = infoStyle.copyWith(boldVal: true);
        sheet.setRowHeight(1, 25);

        sheet.merge(excel_package.CellIndex.indexByString("A3"), excel_package.CellIndex.indexByColumnRow(columnIndex: columns.length - 1, rowIndex: 2));
        var cellA3 = sheet.cell(excel_package.CellIndex.indexByString("A3"));
        String timestamp = DateTime.now().toString().substring(0, 16);
        cellA3.value = excel_package.TextCellValue("Dicetak pada: $timestamp");
        cellA3.cellStyle = infoStyle.copyWith(fontSizeVal: 9, fontColorHexVal: excel_package.ExcelColor.fromHexString('FF757575'));
        sheet.setRowHeight(2, 20);

        sheet.setRowHeight(3, 15); // Spasi

        int headerRow = 4;
        sheet.setRowHeight(headerRow, 30);
        for (var i = 0; i < columns.length; i++) {
          _setCell(sheet, i, headerRow, columns[i], headerTableStyle);
        }

        // --- DRAW TABLE BODY ---
        int currentRow = headerRow + 1;
        int no = 1;

        for (var student in students) {
          final result = resultByStudentMap[student.id];

          _setCell(sheet, 0, currentRow, no, baseStyle);
          _setCell(sheet, 1, currentRow, student.name ?? '-', baseStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left));

          if (result == null) {
            // Highlight Merah jika data result kosong (Belum Mulai)
            _setCell(sheet, 2, currentRow, "BELUM MULAI", alertStyle);
            _setCell(sheet, 3, currentRow, "-", baseStyle);
            for (int c = 4; c < columns.length; c++) _setCell(sheet, c, currentRow, "-", baseStyle);
          } else {
            String statusText = result.status.name.toUpperCase();
            bool isPending = statusText == 'PENDING';

            // Gunakan alertStyle jika statusnya PENDING, selain itu pakai baseStyle biasa
            _setCell(sheet, 2, currentRow, statusText, isPending ? alertStyle : baseStyle);

            _setCell(sheet, 3, currentRow, "${result.suspiciousAttempts ?? 0} Kali", baseStyle);
            _setCell(sheet, 4, currentRow, '${result.answeredCount}/${result.totalQuestionsCount}', baseStyle);
            _setCell(sheet, 5, currentRow, result.markPercentage.toStringAsFixed(1), baseStyle.copyWith(boldVal: true));
            _setCell(sheet, 6, currentRow, result.startAt != null ? result.startAt!.toDate().toString().substring(11, 16) : '-', baseStyle);
            _setCell(sheet, 7, currentRow, result.finishAt != null ? result.finishAt!.toDate().toString().substring(11, 16) : '-', baseStyle);
            _setCell(sheet, 8, currentRow, "${(result.timeSpentSeconds / 60).toStringAsFixed(0)} m", baseStyle);
            _setCell(sheet, 9, currentRow, result.isValidated ? "YA" : "TIDAK", baseStyle);
            _setCell(sheet, 10, currentRow, result.proctorMessage.isNotEmpty ? result.proctorMessage : "-", baseStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left));
          }
          currentRow++;
          no++;
        }

        // --- COLUMN WIDTH ADJUSTMENTS ---
        sheet.setColumnWidth(0, 6.0);
        sheet.setColumnWidth(1, 35.0);
        sheet.setColumnWidth(2, 20.0);
        sheet.setColumnWidth(3, 18.0);
        sheet.setColumnWidth(4, 12.0);
        sheet.setColumnWidth(5, 10.0);
        sheet.setColumnWidth(6, 12.0);
        sheet.setColumnWidth(7, 12.0);
        sheet.setColumnWidth(8, 10.0);
        sheet.setColumnWidth(9, 10.0);
        sheet.setColumnWidth(10, 45.0);
      }

      if (defaultSheet != null && excel.sheets.length > 1) {
        excel.delete(defaultSheet);
      }

      String suffix = exportAll ? "Semua_Kelas" : (specificClassId ?? "Report");
      String fileName = 'Laporan_Ujian_${currentExam.title.replaceAll(' ', '_')}_$suffix';

      var fileBytes = excel.save();
      if (fileBytes != null) {
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: fileName,
            bytes: Uint8List.fromList(fileBytes),
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        } else {
          await FileSaver.instance.saveAs(
            name: fileName,
            bytes: Uint8List.fromList(fileBytes),
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        }
      }

      _showSnackBar(context, "Export Berhasil!");
    } catch (e) {
      _showSnackBar(context, "Export Gagal: $e", isError: true);
    } finally {
      isExporting.value = false;
    }
  }
}
