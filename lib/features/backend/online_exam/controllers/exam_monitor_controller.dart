import 'package:flutter/foundation.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart'; // Needed for BuildContext and ScaffoldMessenger
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;

class ExamMonitorController extends GetxController {
  final String examId;
  ExamMonitorController({required this.examId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  // Reactive States
  final isLoading = true.obs;
  final errorMessage = ''.obs;
  final exam = Rxn<OnlineExamModel>();
  final isExporting = false.obs; // ADDED: Loading state for Excel export

  // Data for the UI
  final monitoredClasses = <ClassroomModel>[].obs;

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
      if (!doc.exists) throw Exception("Exam not found");

      final examData = OnlineExamModel.fromFirestore(doc);
      exam.value = examData;

      final currentUser = userController.userData.value;
      if (currentUser == null) throw Exception("User not logged in");

      List<String> relevantClassIds = [];

      // Determine which classes this user is allowed to monitor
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

      // Fetch the classroom models for the tabs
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
        errorMessage.value = "You are not assigned to monitor any classes for this exam.";
      }
    } catch (e) {
      debugPrint("Error loading monitor data: $e");
      errorMessage.value = "Failed to load monitor dashboard. Please try again.";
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

  // ==========================================
  // REAL-TIME STREAM
  // ==========================================

  Stream<List<ExamResultModel>> streamClassExamResults(String classId) {
    return dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('classroomId', isEqualTo: classId).snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => ExamResultModel.fromFirestore(doc)).toList();
    });
  }

  // ==========================================
  // PROCTOR ACTIONS (Using standard ScaffoldMessenger)
  // ==========================================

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
      _showSnackBar(context, 'Pesan berhasil dikirim ke siswa.');
    } catch (e) {
      _showSnackBar(context, 'Gagal mengirim pesan: $e', isError: true);
    }
  }

  Future<void> toggleStudentPause(BuildContext context, ExamResultModel result, {String? pauseMessage}) async {
    try {
      if (result.isPaused) {
        // RESUME: Calculate new end time and clear the pause message
        final newEndAt = DateTime.now().add(Duration(seconds: result.remainingSeconds));
        await dbRefs.examResultsRef.doc(result.id).update({
          'isPaused': false,
          'endAt': Timestamp.fromDate(newEndAt),
          'remainingSeconds': 0,
          'proctorMessage': '', // Clear message when resuming
        });
        _showSnackBar(context, 'Ujian siswa dilanjutkan kembali.');
      } else {
        // PAUSE: Freeze remaining time and set custom message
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
        _showSnackBar(context, 'Ujian siswa di-pause.');
      }
    } catch (e) {
      _showSnackBar(context, 'Gagal melakukan pause/resume: $e', isError: true);
    }
  }

  Future<void> suspendStudentExam(BuildContext context, String resultId) async {
    try {
      await _forceSubmitAndGradeExam(context, resultId, ExamResultStatus.auto_submitted, 'Ujian Anda telah dihentikan paksa oleh pengawas.');
      _showSnackBar(context, 'Ujian siswa berhasil dihentikan (suspend).');
    } catch (e) {
      _showSnackBar(context, 'Gagal suspend ujian: $e', isError: true);
    }
  }

  Future<void> markExamAsDone(BuildContext context, String resultId) async {
    try {
      await _forceSubmitAndGradeExam(context, resultId, ExamResultStatus.submitted, 'Ujian Anda telah diselesaikan secara manual oleh pengawas.');
      _showSnackBar(context, 'Status ujian berhasil diubah menjadi Selesai (Submitted).');
    } catch (e) {
      _showSnackBar(context, 'Gagal menandai ujian selesai: $e', isError: true);
    }
  }

  Future<void> resetStudentExam(BuildContext context, String resultId) async {
    try {
      await dbRefs.examResultsRef.doc(resultId).update({
        'status': examResultStatusRequest(ExamResultStatus.pending),
        'answers': [], // Mengosongkan jawaban
        'currentQuestionId': FieldValue.delete(),
        'startAt': FieldValue.delete(),
        'endAt': FieldValue.delete(),
        'finishAt': FieldValue.delete(),
        'timeSpentSeconds': 0,
        'remainingSeconds': 0,
        'isPaused': false,
        'proctorMessage': 'Ujian Anda telah di-reset oleh pengawas. Silakan mulai kembali.',
      });
      _showSnackBar(context, 'Ujian siswa berhasil di-reset.');
    } catch (e) {
      _showSnackBar(context, 'Gagal reset ujian: $e', isError: true);
    }
  }

  Future<void> _forceSubmitAndGradeExam(BuildContext context, String resultId, ExamResultStatus status, String proctorMessage) async {
    try {
      // 1. Fetch the student's Exam Result
      final resultDoc = await dbRefs.examResultsRef.doc(resultId).get();
      if (!resultDoc.exists) throw Exception("Exam result document not found");

      final examResult = ExamResultModel.fromFirestore(resultDoc);
      final listAnswer = examResult.answers.toList();

      // 2. Fetch Questions based on the student's specific question list
      final listQuestion = await FirebaseService.getItemsByListId<QuestionModel>(
        collectionRef: dbRefs.questionRef, // Ensure this matches your FirestoreReferences
        listIds: examResult.questions.map((e) => e.toString()).toList(),
        fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
      );

      // Create a map for easy lookup by questionId
      final questionMap = {for (var q in listQuestion) q.id!: q};

      // 3. Initialize grading variables
      double maxTotalMark = 0;
      double totalMark = 0;
      ExamPassingStatus passingStatus;
      bool isValidated = true;

      // 4. Calculate Grades
      for (final questionId in examResult.questions) {
        final answer = listAnswer.firstWhereOrNull((element) => element.questionId == questionId);
        final question = questionMap[questionId];

        if (question == null || question.mark == null) continue;

        maxTotalMark += question.mark!;

        if (answer != null) {
          answer.maxMark = question.mark!;

          if (question.questionType == QuestionType.mcqSingleAnswer) {
            // 1. MCQ Single Answer - Sama persis dengan correct answer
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
            // 2. MCQ Multiple Answer - Persentase & Tidak ada negative marking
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

              // Kalkulasi persentase dari jumlah jawaban yang benar, tanpa penalti salah.
              double percentage = correctCount / correctAnswers.length;
              if (percentage > 1.0) percentage = 1.0; // Cap at 100% just in case

              answer.mark = (percentage * question.mark!).clamp(0.0, question.mark!);
              totalMark += answer.mark;
              answer.isCorrect = (answer.mark == question.mark!); // Dianggap true hanya jika benar semua (100%)
            }
          } else if (question.questionType == QuestionType.crossWord) {
            // 3. CrossWord - Persentase dari total jawaban grid (Tidak bergantung pada urutan)

            // Format semua kunci jawaban menjadi huruf kecil dan tanpa spasi berlebih
            final questionAnswerList = (question.crosswordAnswers ?? []).map((e) => e.toString().trim().toLowerCase()).toList();

            // Format jawaban siswa
            final userAnswerList = (answer.crosswordAnswer).map((e) => e.toString().trim().toLowerCase()).toList();

            if (questionAnswerList.isEmpty) {
              answer.mark = 0;
              answer.isCorrect = false;
            } else {
              int correctCount = 0;
              int totalCrosswordAnswers = questionAnswerList.length;

              // Cukup loop jawaban siswa dan cek apakah ada di kunci jawaban
              // Karena UI sudah melarang input ganda di slot yang sama
              for (var ua in userAnswerList) {
                if (ua.isNotEmpty && questionAnswerList.contains(ua)) {
                  correctCount++;
                }
              }

              double percentage = correctCount / totalCrosswordAnswers;
              if (percentage > 1.0) percentage = 1.0; // Mencegah nilai lebih dari 100%

              answer.mark = percentage * question.mark!;
              totalMark += answer.mark;
              answer.isCorrect = (answer.mark == question.mark!); // True jika 100%
            }
          } else if (question.questionType == QuestionType.subjective) {
            // 4. Subjective - Cek auto validate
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
          // If the student never reached/answered this question, initialize a zero-mark answer
          listAnswer.add(ExamResultAnswerModel(questionId: questionId, mcqAnswer: [], crosswordAnswer: [], subjectiveAnswer: '', answerFile: '', isCorrect: false, inReview: false, mark: 0, maxMark: question.mark!));
        }
      }

      final markPercentage = (maxTotalMark == 0) ? 0 : (totalMark / maxTotalMark) * 100;
      passingStatus = markPercentage >= (examResult.passingGrade) ? ExamPassingStatus.passed : ExamPassingStatus.failed;

      // 5. Calculate spent time
      final internetTime = await AppService.getInternetTime() ?? DateTime.now();
      final difference = internetTime.difference((examResult.startAt ?? firestore.Timestamp.now()).toDate());
      final spentTime = difference.inSeconds;

      // 6. Update document with ALL grading details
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
      throw Exception('Failed to calculate grade and submit: $e');
    }
  }

  // FITUR BARU: Menghapus total riwayat ujian siswa (Delete Document)
  Future<void> deleteStudentExam(BuildContext context, String resultId) async {
    try {
      await dbRefs.examResultsRef.doc(resultId).delete();
      _showSnackBar(context, 'Data ujian siswa berhasil dihapus secara permanen.');
    } catch (e) {
      _showSnackBar(context, 'Gagal menghapus data ujian: $e', isError: true);
    }
  }

  // ==========================================
  // EXPORT TO EXCEL
  // ==========================================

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
      // 1. Fetch Class and Exam Data
      final classroom = monitoredClasses.firstWhereOrNull((c) => c.id == classId);
      final currentExam = exam.value;

      if (classroom == null || currentExam == null) {
        throw Exception("Data kelas atau ujian tidak ditemukan.");
      }

      // 2. Fetch Students and Latest Results
      final students = await getStudentsForClass(classId);
      final resultsSnapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('classroomId', isEqualTo: classId).get();

      final results = resultsSnapshot.docs.map((doc) => ExamResultModel.fromFirestore(doc)).toList();
      final resultByStudentMap = {for (var result in results) result.studentId: result};

      // 3. Create Excel & Sheet
      final excel = excel_package.Excel.createExcel();
      final String sheetName = 'Exam Report';
      excel.rename(excel.getDefaultSheet()!, sheetName);
      final excel_package.Sheet sheet = excel[sheetName];

      // 4. Define Styles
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

      // 5. Build Headers (DITAMBAHKAN: Proctor Message)
      List<String> columns = ['No', 'Student Name', 'Status', 'Answered', 'Mark (%)', 'Start Time', 'Finish Time', 'Duration (Min)', 'Validated', 'Proctor Message'];
      int colCount = columns.length;

      // Title rows
      sheet.merge(excel_package.CellIndex.indexByString("A1"), excel_package.CellIndex.indexByColumnRow(columnIndex: colCount - 1, rowIndex: 0));
      var titleCell = sheet.cell(excel_package.CellIndex.indexByString("A1"));
      titleCell.value = excel_package.TextCellValue((currentExam.title).toUpperCase());
      titleCell.cellStyle = titleStyle;
      sheet.setRowHeight(0, 30.0);

      sheet.merge(excel_package.CellIndex.indexByString("A2"), excel_package.CellIndex.indexByColumnRow(columnIndex: colCount - 1, rowIndex: 1));
      var classCell = sheet.cell(excel_package.CellIndex.indexByString("A2"));
      classCell.value = excel_package.TextCellValue("Classroom: ${classroom.name} | Exported: ${DateTime.now().toString().substring(0, 16)}");
      classCell.cellStyle = titleStyle.copyWith(fontSizeVal: 11, boldVal: false);
      sheet.setRowHeight(1, 20.0);
      sheet.setRowHeight(2, 10.0); // Spacer

      // Table Header Row
      int headerRowIndex = 3;
      sheet.setRowHeight(headerRowIndex, 25.0);
      for (var i = 0; i < columns.length; i++) {
        _setCell(sheet, i, headerRowIndex, columns[i], headerStyle);
      }

      // 6. Fill Data Rows
      int currentRowIndex = headerRowIndex + 1;
      int studentCount = 1;

      for (var student in students) {
        sheet.setRowHeight(currentRowIndex, 22.0);
        final result = resultByStudentMap[student.id];

        if (result == null) {
          // Student hasn't started
          _setCell(sheet, 0, currentRowIndex, studentCount, baseStyle);
          _setCell(sheet, 1, currentRowIndex, student.name ?? '-', nameStyle);
          _setCell(sheet, 2, currentRowIndex, 'Not Started', baseStyle);
          // Mengisi sisa kolom dengan strip '-'
          for (int c = 3; c < columns.length; c++) {
            _setCell(sheet, c, currentRowIndex, '-', baseStyle);
          }
        } else {
          // Student has result data
          String statusText = result.status.name.toUpperCase();
          String answered = '${result.answeredCount}/${result.totalQuestionsCount}';
          String mark = result.markPercentage.toStringAsFixed(1);
          String start = result.startAt != null ? result.startAt!.toDate().toString().substring(0, 16) : '-';
          String finish = result.finishAt != null ? result.finishAt!.toDate().toString().substring(0, 16) : '-';
          String duration = (result.timeSpentSeconds / 60).toStringAsFixed(0);
          String validated = result.isValidated ? 'Yes' : 'No';
          String proctorMsg = result.proctorMessage.isNotEmpty ? result.proctorMessage : '-'; // Ambil data message

          _setCell(sheet, 0, currentRowIndex, studentCount, baseStyle);
          _setCell(sheet, 1, currentRowIndex, student.name ?? '-', nameStyle);
          _setCell(sheet, 2, currentRowIndex, statusText, baseStyle);
          _setCell(sheet, 3, currentRowIndex, answered, baseStyle);
          _setCell(sheet, 4, currentRowIndex, mark, baseStyle);
          _setCell(sheet, 5, currentRowIndex, start, baseStyle);
          _setCell(sheet, 6, currentRowIndex, finish, baseStyle);
          _setCell(sheet, 7, currentRowIndex, duration, baseStyle);
          _setCell(sheet, 8, currentRowIndex, validated, baseStyle);

          // DITAMBAHKAN: Set cell untuk Proctor Message dengan perataan teks ke kiri (nameStyle)
          _setCell(sheet, 9, currentRowIndex, proctorMsg, nameStyle);
        }

        currentRowIndex++;
        studentCount++;
      }

      // 7. Column Widths Setup
      sheet.setColumnWidth(0, 8.0);
      sheet.setColumnWidth(1, 35.0);
      for (var i = 2; i < columns.length; i++) {
        sheet.setColumnAutoFit(i);
      }
      sheet.setColumnWidth(5, 18.0); // Start Time
      sheet.setColumnWidth(6, 18.0); // Finish Time
      sheet.setColumnWidth(9, 45.0); // Proctor Message (dibuat agak lebar agar teks muat)

      // 8. Save Excel File
      String safeClassName = classroom.name?.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_') ?? 'Class';
      String fileName = '${DateTime.now().millisecondsSinceEpoch}_${safeClassName}_ExamReport';
      var fileBytes = excel.save();

      if (fileBytes == null) throw Exception("Gagal melakukan encoding file Excel.");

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

      _showSnackBar(context, 'Data ujian kelas berhasil diekspor.');
    } catch (e) {
      _showSnackBar(context, 'Gagal mengekspor data: $e', isError: true);
    } finally {
      isExporting.value = false;
    }
  }
}
