import 'package:flutter/foundation.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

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

  final selectedFilter = 'total'.obs;
  final monitoredClasses = <ClassroomModel>[].obs;

  // --- TIME CALIBRATION (Anti-Lag & Anti-Cheat) ---
  Duration _timeOffset = Duration.zero;
  bool _isTimeCalibrated = false;

  DateTime get trueTimeNowUtc => DateTime.now().toUtc().add(_timeOffset);

  void setFilter(String filter) => selectedFilter.value = filter;

  // --- ROLE IDENTIFICATION HELPERS ---
  bool get isAdmin => ['admin', 'principal'].contains(userController.userData.value?.role);

  /// Cek apakah user di-assign sebagai Guru Mapel pada kelas tertentu.
  /// Jika user sudah tercatat di map per-kelas (`classTeachers`), haknya dibatasi HANYA pada kelas tersebut
  /// (tidak bocor ke semua kelas hanya karena ID-nya juga ada di array indeks `teacherIds`).
  bool _isTeacherForClass(OnlineExamModel e, String uid, String classId) {
    final bool hasPerClassAssignment = e.classTeachers.values.any((list) => list.contains(uid));
    if (hasPerClassAssignment) {
      return e.classTeachers[classId]?.contains(uid) ?? false;
    }
    return e.teacherIds.contains(uid);
  }

  /// Cek apakah user di-assign sebagai Proktor pada kelas tertentu (mendukung proktor per-kelas maupun global).
  bool _isProctorForClass(OnlineExamModel e, String uid, String classId) {
    final bool hasPerClassAssignment = e.classProctors.values.any((list) => list.contains(uid));
    if (hasPerClassAssignment) {
      return e.classProctors[classId]?.contains(uid) ?? false;
    }
    return e.proctorIds.contains(uid);
  }

  /// Cek apakah user di-assign sebagai Pengawas pada kelas tertentu (mendukung pengawas per-kelas maupun global).
  bool _isPengawasForClass(OnlineExamModel e, String uid, String classId) {
    final bool hasPerClassAssignment = e.classPengawas.values.any((list) => list.contains(uid));
    if (hasPerClassAssignment) {
      return e.classPengawas[classId]?.contains(uid) ?? false;
    }
    return e.pengawasIds.contains(uid);
  }

  bool hasAcademicRights(String classId) {
    if (isAdmin) return true;
    final uid = userController.userData.value?.id;
    final e = exam.value;
    if (e == null || uid == null) return false;
    return _isTeacherForClass(e, uid, classId);
  }

  bool hasTechnicalRights(String classId) {
    if (isAdmin) return true;
    final uid = userController.userData.value?.id;
    final e = exam.value;
    if (e == null || uid == null) return false;
    return _isProctorForClass(e, uid, classId) || _isPengawasForClass(e, uid, classId);
  }

  bool canPrintToken() {
    if (isAdmin) return true;
    final uid = userController.userData.value?.id;
    final e = exam.value;
    if (e == null || uid == null) return false;
    bool isGlobalProctor = e.proctorIds.contains(uid);
    bool isClassProctor = e.classProctors.values.any((list) => list.contains(uid));
    return isGlobalProctor || isClassProctor;
  }

  @override
  void onInit() {
    super.onInit();
    _calibrateTime();
    _loadMonitorData();
  }

  Future<void> _calibrateTime() async {
    if (_isTimeCalibrated) return;

    try {
      final internetTimeUtc = await AppService.getInternetTime(returnUtc: true);
      if (internetTimeUtc != null) {
        _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
        _isTimeCalibrated = true;
      }
    } catch (e) {
      debugPrint("Gagal kalibrasi waktu di ExamMonitor: $e");
    }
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

      if (isAdmin) {
        relevantClassIds = examData.assignedClassIds;
      } else {
        final uid = currentUser.id ?? '';
        for (var classId in examData.assignedClassIds) {
          final bool isTeacher = _isTeacherForClass(examData, uid, classId);
          final bool isProctor = _isProctorForClass(examData, uid, classId);
          final bool isPengawas = _isPengawasForClass(examData, uid, classId);

          if (isTeacher || isProctor || isPengawas) relevantClassIds.add(classId);
        }
      }

      relevantClassIds = relevantClassIds.toSet().toList();

      if (relevantClassIds.isNotEmpty) {
        List<ClassroomModel> fetchedClasses = [];
        for (var i = 0; i < relevantClassIds.length; i += 10) {
          final chunk = relevantClassIds.skip(i).take(10).toList();
          final classDocs = await dbRefs.classroomRef.where(FieldPath.documentId, whereIn: chunk).get();
          fetchedClasses.addAll(classDocs.docs.map((c) => ClassroomModel.fromFirestore(c)));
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
      students.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      return students;
    } catch (e) {
      return [];
    }
  }

  Stream<List<ExamResultModel>> streamClassExamResults(String classId) {
    return dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('classroomId', isEqualTo: classId).snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => ExamResultModel.fromFirestore(doc)).toList();
    });
  }

  void showSnackBar(BuildContext context, String message, {bool isError = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // =====================================
  // 🔹 FUNGSI BARU: RESET DEVICE / LOGIN
  // =====================================
  Future<void> resetStudentDevice(BuildContext context, String resultId) async {
    try {
      await dbRefs.examResultsRef.doc(resultId).update({
        'deviceId': null,
        'deviceInfo': null,
        'isLogin': false,
      });

      if (context.mounted) {
        showSnackBar(context, AppHelper.translate("device_session_reset_success"));
      }
    } catch (e) {
      debugPrint('Failed to reset device session: $e');
      if (context.mounted) {
        showSnackBar(context, AppHelper.translate("device_session_reset_failed", args: [e.toString()]), isError: true);
      }
    }
  }

  // --- ACTIONS: MESSAGING ---
  Future<void> sendStudentMessage(BuildContext context, String resultId, String message) async {
    try {
      String finalMessage = '';
      if (message.trim().isNotEmpty) {
        final senderName = userController.userData.value?.name ?? AppHelper.translate('pengawas_role_short');
        finalMessage = '[$senderName]: $message';
      }
      await dbRefs.examResultsRef.doc(resultId).update({'proctorMessage': finalMessage});
      showSnackBar(context, AppHelper.translate('msg_sent_success'));
    } catch (e) {
      showSnackBar(context, AppHelper.translate('msg_sent_failed', args: [e.toString()]), isError: true);
    }
  }

  // --- ACTIONS: TECHNICAL (PROCTOR/PENGAWAS) ---
  Future<void> toggleStudentPause(BuildContext context, ExamResultModel result, {String? pauseMessage}) async {
    try {
      final now = trueTimeNowUtc;

      if (result.isPaused) {
        final newEndAt = now.add(Duration(seconds: result.remainingSeconds));
        await dbRefs.examResultsRef.doc(result.id).update({
          'isPaused': false,
          'endAt': Timestamp.fromDate(newEndAt),
          'remainingSeconds': 0,
          'proctorMessage': '',
        });
        showSnackBar(context, AppHelper.translate('exam_resumed'));
      } else {
        int remaining = result.endAt != null ? result.endAt!.toDate().toUtc().difference(now).inSeconds : 0;
        if (remaining < 0) remaining = 0;

        String finalMessage = '';
        if (pauseMessage != null && pauseMessage.isNotEmpty) {
          final senderName = userController.userData.value?.name ?? AppHelper.translate('pengawas_role_short');
          finalMessage = '[$senderName]: $pauseMessage';
        }

        await dbRefs.examResultsRef.doc(result.id).update({
          'isPaused': true,
          'remainingSeconds': remaining,
          'endAt': FieldValue.delete(),
          if (finalMessage.isNotEmpty) 'proctorMessage': finalMessage,
        });
        showSnackBar(context, AppHelper.translate('exam_paused'));
      }
    } catch (e) {
      showSnackBar(context, AppHelper.translate('failed_toggle_pause_exam', args: [e.toString()]), isError: true);
    }
  }

  Future<void> suspendStudentExam(BuildContext context, String resultId) async {
    try {
      await _forceSubmitAndGradeExam(context, resultId, ExamResultStatus.suspended, AppHelper.translate("exam_force_suspended_by_proctor"));
      showSnackBar(context, AppHelper.translate('exam_suspended_success'));
    } catch (e) {
      showSnackBar(context, AppHelper.translate('failed_suspend_exam', args: [e.toString()]), isError: true);
    }
  }

  Future<void> markExamAsDone(BuildContext context, String resultId) async {
    try {
      await _forceSubmitAndGradeExam(context, resultId, ExamResultStatus.submitted, AppHelper.translate("completed_manually_by_proctor"));
      showSnackBar(context, AppHelper.translate('exam_marked_done_success'));
    } catch (e) {
      showSnackBar(context, AppHelper.translate('failed_mark_exam_done', args: [e.toString()]), isError: true);
    }
  }

  // --- ACTIONS: BUKA AKSES KEMBALI (LANJUTKAN UJIAN TANPA MENGHAPUS JAWABAN) ---
  Future<void> reactivateStudentExam(BuildContext context, String resultId) async {
    try {
      final resultDoc = await dbRefs.examResultsRef.doc(resultId).get();
      if (!resultDoc.exists) {
        throw Exception(AppHelper.translate('exam_result_not_found'));
      }

      final result = ExamResultModel.fromFirestore(resultDoc);
      final now = trueTimeNowUtc;
      final currentExam = exam.value;

      // Hitung ulang batas waktu (`endAt`) jika sudah habis/terlewat saat siswa sebelumnya submit atau suspended,
      // agar siswa tidak langsung ter-auto-submit begitu melanjutkan ujian.
      DateTime? restoredEndAt;
      if (result.endAt != null && result.endAt!.toDate().toUtc().isAfter(now)) {
        restoredEndAt = result.endAt!.toDate().toUtc();
      } else {
        int remainingSec = 0;
        if (result.remainingSeconds > 0) {
          remainingSec = result.remainingSeconds;
        } else if (result.endAt != null && result.finishAt != null) {
          final diff = result.endAt!.toDate().toUtc().difference(result.finishAt!.toDate().toUtc()).inSeconds;
          if (diff > 0) remainingSec = diff;
        }
        if (remainingSec <= 0 && currentExam != null && currentExam.durationMinutes > 0) {
          final totalAllowedSec = currentExam.durationMinutes * 60;
          final leftFromDuration = totalAllowedSec - result.timeSpentSeconds;
          if (leftFromDuration > 0) remainingSec = leftFromDuration;
        }
        if (remainingSec > 0) {
          restoredEndAt = now.add(Duration(seconds: remainingSec));
        }
      }

      // PENTING: Gunakan status `working` (BUKAN `pending`) agar ExamPlayer langsung melanjutkan
      // sesi aktif dan TIDAK menginisialisasi ulang dokumen / menghapus `answers` yang sudah tersimpan.
      final Map<String, dynamic> updatePayload = {
        'status': examResultStatusRequest(ExamResultStatus.working),
        'finishAt': FieldValue.delete(),
        'isPaused': false,
        'remainingSeconds': 0,
        'proctorMessage': AppHelper.translate("exam_access_reopened_continue"),
      };
      if (restoredEndAt != null) {
        updatePayload['endAt'] = Timestamp.fromDate(restoredEndAt);
      }

      await dbRefs.examResultsRef.doc(resultId).update(updatePayload);
      showSnackBar(context, AppHelper.translate("exam_access_reopened_time_resumed"));
    } catch (e) {
      showSnackBar(context, AppHelper.translate('failed_reopen_exam_access', args: [e.toString()]), isError: true);
    }
  }

  // --- ACTIONS: ADMIN & TECH (RESET & DELETE) ---
  Future<void> resetStudentExam(BuildContext context, String resultId, String classId) async {
    try {
      final now = trueTimeNowUtc;
      bool isScheduleEnded = false;

      final schedule = exam.value?.classSchedules[classId];
      if (schedule != null && now.isAfter(schedule.end.toUtc())) {
        isScheduleEnded = true;
      }

      if (!isAdmin) {
        if (!hasTechnicalRights(classId)) {
          showSnackBar(context, AppHelper.translate("no_technical_access_in_class"), isError: true);
          return;
        }
        if (isScheduleEnded) {
          showSnackBar(context, AppHelper.translate("access_denied_exam_time_ended"), isError: true);
          return;
        }
      }

      await dbRefs.examResultsRef.doc(resultId).update({
        'status': examResultStatusRequest(ExamResultStatus.pending),
        'currentQuestionId': FieldValue.delete(),
        'startAt': FieldValue.delete(),
        'endAt': FieldValue.delete(),
        'finishAt': FieldValue.delete(),
        'timeSpentSeconds': 0,
        'remainingSeconds': 0,
        'isPaused': false,
        'proctorMessage': AppHelper.translate("exam_time_reset_from_zero_msg"),
      });
      showSnackBar(context, AppHelper.translate('exam_reset_success'));
    } catch (e) {
      showSnackBar(context, AppHelper.translate('failed_reset_exam', args: [e.toString()]), isError: true);
    }
  }

  Future<void> deleteStudentExam(BuildContext context, String resultId, String classId) async {
    try {
      final now = trueTimeNowUtc;
      bool isScheduleEnded = false;

      final schedule = exam.value?.classSchedules[classId];
      if (schedule != null && now.isAfter(schedule.end.toUtc())) {
        isScheduleEnded = true;
      }

      if (!isAdmin) {
        if (!hasTechnicalRights(classId)) {
          showSnackBar(context, AppHelper.translate("no_technical_access_in_class"), isError: true);
          return;
        }
        if (isScheduleEnded) {
          showSnackBar(context, AppHelper.translate("access_denied_exam_time_ended"), isError: true);
          return;
        }
      }

      await dbRefs.examResultsRef.doc(resultId).delete();
      showSnackBar(context, AppHelper.translate('exam_delete_success'));
    } catch (e) {
      showSnackBar(context, AppHelper.translate('failed_delete_exam_history', args: [e.toString()]), isError: true);
    }
  }

  // --- ACTIONS: ACADEMIC (TEACHER/ADMIN) ---
  ({
    List<ExamResultAnswerModel> answers,
    double totalMark,
    double maxTotalMark,
    double markPercentage,
    ExamPassingStatus passingStatus,
  })
  _gradeExamAnswers(
    ExamResultModel examResult,
    Map<String, QuestionModel> questionMap,
  ) {
    final listAnswer = examResult.answers.toList();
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
          if (userAnswerList.length == 1 && questionAnswerList.length == 1 && questionAnswerList.first == userAnswerList.first) {
            totalMark += question.mark!;
            answer.mark = question.mark!;
            answer.isCorrect = true;
          } else {
            answer.mark = 0;
            answer.isCorrect = false;
          }
        } else if (question.questionType == QuestionType.mcqMultipleAnswer) {
          final correctAnswers = [...(question.mcqAnswers ?? [])];
          final userAnswers = [...(answer.mcqAnswer)];
          int correctCount = 0;
          for (var ua in userAnswers) {
            if (correctAnswers.contains(ua)) correctCount++;
          }
          double percentage = correctAnswers.isNotEmpty ? correctCount / correctAnswers.length : 0.0;
          answer.mark = (percentage * question.mark!).clamp(0.0, question.mark!);
          totalMark += answer.mark;
          answer.isCorrect = (answer.mark == question.mark!);
        } else if (question.questionType == QuestionType.crossWord) {
          final questionAnswerList = (question.crosswordAnswers ?? []).map((e) => e.toString().trim().toLowerCase()).toList();
          final userAnswerList = (answer.crosswordAnswer).map((e) => e.toString().trim().toLowerCase()).toList();
          if (questionAnswerList.isNotEmpty) {
            int correctCount = 0;
            for (var ua in userAnswerList) {
              if (ua.isNotEmpty && questionAnswerList.contains(ua)) correctCount++;
            }
            double percentage = correctCount / questionAnswerList.length;
            if (percentage > 1.0) percentage = 1.0;
            answer.mark = percentage * question.mark!;
            totalMark += answer.mark;
            answer.isCorrect = (answer.mark == question.mark!);
          } else {
            answer.mark = 0;
            answer.isCorrect = false;
          }
        } else if (question.questionType == QuestionType.subjective && (question.subjectiveAutoValidate ?? false)) {
          final userAnswerText = answer.subjectiveAnswer.trim().toLowerCase();
          final possibleAnswers = (question.subjectivePossibleAnswers ?? []).map((e) => e.trim().toLowerCase()).toList();
          final isCorrect = possibleAnswers.contains(userAnswerText);
          answer.mark = isCorrect ? question.mark! : 0;
          answer.isCorrect = isCorrect;
          totalMark += answer.mark;
        }
      }
    }

    final double markPercentage = (maxTotalMark == 0) ? 0.0 : (totalMark / maxTotalMark) * 100.0;
    final passingStatus = markPercentage >= (examResult.passingGrade) ? ExamPassingStatus.passed : ExamPassingStatus.failed;

    return (
      answers: listAnswer,
      totalMark: totalMark,
      maxTotalMark: maxTotalMark,
      markPercentage: double.tryParse('$markPercentage') ?? 0.0,
      passingStatus: passingStatus,
    );
  }

  Future<void> resyncStudentScore(BuildContext context, String resultId, {bool showSnack = true}) async {
    try {
      final docRef = dbRefs.examResultsRef.doc(resultId);
      final initialDoc = await docRef.get();
      if (!initialDoc.exists) return;

      final initialResult = ExamResultModel.fromFirestore(initialDoc);
      final listQuestion = await FirebaseService.getItemsByListId<QuestionModel>(
        collectionRef: dbRefs.questionRef,
        listIds: initialResult.questions.map((e) => e.toString()).toList(),
        fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
      );
      final questionMap = {for (var q in listQuestion) q.id: q};

      await dbRefs.examResultsRef.firestore.runTransaction((tx) async {
        final freshDoc = await tx.get(docRef);
        if (!freshDoc.exists) return;

        final freshResult = ExamResultModel.fromFirestore(freshDoc);
        final graded = _gradeExamAnswers(freshResult, questionMap);

        tx.update(docRef, {
          'answers': graded.answers.map((e) => e.toMap()).toList(),
          'totalMark': graded.totalMark,
          'maxMark': graded.maxTotalMark,
          'markPercentage': graded.markPercentage,
          'passingStatus': examPassingStatusRequest(graded.passingStatus),
        });
      });

      if (showSnack) showSnackBar(context, AppHelper.translate("successfully_synced_scores"));
    } catch (e) {
      if (showSnack) showSnackBar(context, AppHelper.translate('failed_sync_score', args: [e.toString()]), isError: true);
    }
  }

  Future<void> bulkResyncClassScores(BuildContext context, String classId) async {
    if (isResyncing.value) return;
    if (!hasAcademicRights(classId)) {
      showSnackBar(context, AppHelper.translate("no_academic_rights_in_class"), isError: true);
      return;
    }

    isResyncing.value = true;
    try {
      final resultsSnapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('classroomId', isEqualTo: classId).get();
      if (resultsSnapshot.docs.isEmpty) {
        showSnackBar(context, AppHelper.translate("no_score_data_in_class"), isError: true);
        return;
      }

      for (var doc in resultsSnapshot.docs) {
        await resyncStudentScore(context, doc.id, showSnack: false);
      }
      showSnackBar(context, AppHelper.translate('bulk_resync_success_count', args: [resultsSnapshot.docs.length.toString()]));
    } catch (e) {
      showSnackBar(context, AppHelper.translate('failed_bulk_sync_score', args: [e.toString()]), isError: true);
    } finally {
      isResyncing.value = false;
    }
  }

  Future<void> _forceSubmitAndGradeExam(BuildContext context, String resultId, ExamResultStatus status, String proctorMessage) async {
    try {
      final docRef = dbRefs.examResultsRef.doc(resultId);
      final initialDoc = await docRef.get();
      if (!initialDoc.exists) throw Exception(AppHelper.translate("exam_result_not_found"));

      final initialResult = ExamResultModel.fromFirestore(initialDoc);
      final listQuestion = await FirebaseService.getItemsByListId<QuestionModel>(
        collectionRef: dbRefs.questionRef,
        listIds: initialResult.questions.map((e) => e.toString()).toList(),
        fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
      );
      final questionMap = {for (var q in listQuestion) q.id: q};

      String finalMessage = '';
      if (proctorMessage.isNotEmpty) {
        final senderName = userController.userData.value?.name ?? 'Sistem';
        finalMessage = '[$senderName]: $proctorMessage';
      }

      final now = trueTimeNowUtc;

      await dbRefs.examResultsRef.firestore.runTransaction((tx) async {
        final freshDoc = await tx.get(docRef);
        if (!freshDoc.exists) throw Exception(AppHelper.translate("exam_result_not_found"));

        final freshResult = ExamResultModel.fromFirestore(freshDoc);
        final spentTime = now.difference((freshResult.startAt ?? Timestamp.now()).toDate().toUtc()).inSeconds;
        final graded = _gradeExamAnswers(freshResult, questionMap);

        tx.update(docRef, {
          'finishAt': FieldValue.serverTimestamp(),
          'timeSpentSeconds': spentTime > 0 ? spentTime : 0,
          'status': examResultStatusRequest(status),
          'isPaused': false,
          'proctorMessage': finalMessage,
          'answers': graded.answers.map((e) => e.toMap()).toList(),
          'totalMark': graded.totalMark,
          'maxMark': graded.maxTotalMark,
          'markPercentage': graded.markPercentage,
          'passingStatus': examPassingStatusRequest(graded.passingStatus),
        });
      });
    } catch (e) {
      throw Exception(AppHelper.translate('grade_submit_failed', args: [e.toString()]));
    }
  }

  // --- PRINT TOKENS PDF ---
  Future<void> printTokensPdf(BuildContext context) async {
    if (!canPrintToken()) {
      showSnackBar(context, AppHelper.translate('only_admin_or_proctor_can_print_token'), isError: true);
      return;
    }

    final currentExam = exam.value;
    if (currentExam == null) return;

    final doc = pw.Document();
    final classNames = monitoredClasses.map((c) => c.name ?? AppHelper.translate('unknown_class')).join(', ');
    final currentDate = AppHelper.dateFormat(timestamp: Timestamp.now(), format: 'dd MMM yyyy, HH:mm');

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(AppHelper.translate("exam_token_credentials"), style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, letterSpacing: 2)),
              pw.SizedBox(height: 12),
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(AppHelper.translate("online_exam_title"), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    pw.Text(currentExam.title, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 4),
                    pw.Text(AppHelper.translate("associated_classrooms"), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    pw.Text(classNames, style: pw.TextStyle(fontSize: 12)),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      AppHelper.translate("printed_on_date", args: [currentDate.toString()]),
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 24),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  _buildPdfToken('START TOKEN', currentExam.startToken),
                  pw.SizedBox(height: 24),
                  pw.Container(
                    width: 300,
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Expanded(
                          child: pw.Divider(color: PdfColors.grey400, borderStyle: pw.BorderStyle.dashed),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 12),
                          child: pw.Text(AppHelper.translate("fold_here"), style: pw.TextStyle(fontSize: 10, color: PdfColors.grey500, letterSpacing: 2)),
                        ),
                        pw.Expanded(
                          child: pw.Divider(color: PdfColors.grey400, borderStyle: pw.BorderStyle.dashed),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 24),
                  _buildPdfToken(AppHelper.translate("end_token_caps"), currentExam.endToken),
                ],
              ),
              pw.Spacer(),
              pw.Divider(color: PdfColors.grey300),
              pw.SizedBox(height: 8),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Start Token: ${currentExam.startToken?.isNotEmpty == true ? currentExam.startToken : "NOT SET"}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
                  pw.Text(AppHelper.translate("strictly_confidential"), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
                  pw.Text('End Token: ${currentExam.endToken?.isNotEmpty == true ? currentExam.endToken : "NOT SET"}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
                ],
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'Exam_Tokens_${currentExam.title.replaceAll(' ', '_')}',
    );
  }

  pw.Widget _buildPdfToken(String label, String? token) {
    final bool hasToken = token != null && token.isNotEmpty;
    return pw.Container(
      padding: const pw.EdgeInsets.all(24),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400, width: 1.5),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(16)),
      ),
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, letterSpacing: 2.0)),
          pw.SizedBox(height: 20),
          if (hasToken)
            pw.Container(
              height: 140,
              width: 140,
              child: pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: token, color: PdfColors.black),
            )
          else
            pw.Container(
              height: 140,
              width: 140,
              alignment: pw.Alignment.center,
              child: pw.Text(
                AppHelper.translate("not_set_caps"),
                style: pw.TextStyle(fontSize: 18, color: PdfColors.red, fontWeight: pw.FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  // --- EXPORT TO EXCEL ---
  void _setCell(excel_package.Sheet sheet, int colIndex, int rowIndex, dynamic value, excel_package.CellStyle style) {
    var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: rowIndex));
    if (value is String)
      cell.value = excel_package.TextCellValue(value);
    else if (value is int)
      cell.value = excel_package.IntCellValue(value);
    else if (value is double)
      cell.value = excel_package.DoubleCellValue(value);
    cell.cellStyle = style;
  }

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
      if (currentExam == null) throw Exception(AppHelper.translate("exam_not_found"));

      List<ClassroomModel> classesToExport = [];
      if (exportAll) {
        classesToExport = monitoredClasses;
      } else if (specificClassId != null) {
        final target = monitoredClasses.firstWhereOrNull((c) => c.id == specificClassId);
        if (target != null) classesToExport.add(target);
      }

      if (classesToExport.isEmpty) throw Exception(AppHelper.translate("no_classes_to_export"));

      final excel = excel_package.Excel.createExcel();
      String? defaultSheet = excel.getDefaultSheet();

      for (var classroom in classesToExport) {
        String sheetName = _sanitizeSheetName(classroom.name ?? 'Kelas');
        excel_package.Sheet sheet = excel[sheetName];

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

        final alertStyle = baseStyle.copyWith(
          boldVal: true,
          fontColorHexVal: excel_package.ExcelColor.white,
          backgroundColorHexVal: excel_package.ExcelColor.fromHexString('FFD32F2F'),
        );

        final students = await getStudentsForClass(classroom.id ?? '');
        final resultsSnapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('classroomId', isEqualTo: classroom.id).get();

        final results = resultsSnapshot.docs.map((doc) => ExamResultModel.fromFirestore(doc)).toList();
        final resultByStudentMap = {for (var result in results) result.studentId: result};

        List<String> columns = [
          AppHelper.translate('col_no').toTitleCase(),
          AppHelper.translate('col_student_name').toTitleCase(),
          AppHelper.translate('col_status').toTitleCase(),
          AppHelper.translate('col_suspicious').toTitleCase(),
          AppHelper.translate('col_answered').toTitleCase(),
          AppHelper.translate('col_mark').toTitleCase(),
          AppHelper.translate('col_start_time').toTitleCase(),
          AppHelper.translate('col_finish_time').toTitleCase(),
          AppHelper.translate('col_duration').toTitleCase(),
          AppHelper.translate('col_validated').toTitleCase(),
          AppHelper.translate('col_proctor_message').toTitleCase(),
        ];

        sheet.merge(excel_package.CellIndex.indexByString("A1"), excel_package.CellIndex.indexByColumnRow(columnIndex: columns.length - 1, rowIndex: 0));
        var cellA1 = sheet.cell(excel_package.CellIndex.indexByString("A1"));
        cellA1.value = excel_package.TextCellValue(AppHelper.translate("online_exam_result_report_title"));
        cellA1.cellStyle = mainTitleStyle;
        sheet.setRowHeight(0, 40);

        sheet.merge(excel_package.CellIndex.indexByString("A2"), excel_package.CellIndex.indexByColumnRow(columnIndex: columns.length - 1, rowIndex: 1));
        var cellA2 = sheet.cell(excel_package.CellIndex.indexByString("A2"));
        cellA2.value = excel_package.TextCellValue("${currentExam.title} | Kelas: ${classroom.name}");
        cellA2.cellStyle = infoStyle.copyWith(boldVal: true);
        sheet.setRowHeight(1, 25);

        sheet.merge(excel_package.CellIndex.indexByString("A3"), excel_package.CellIndex.indexByColumnRow(columnIndex: columns.length - 1, rowIndex: 2));
        var cellA3 = sheet.cell(excel_package.CellIndex.indexByString("A3"));
        String timestamp = AppService.toSchoolTime(trueTimeNowUtc).toString().substring(0, 16);
        cellA3.value = excel_package.TextCellValue(AppHelper.translate("printed_on_date", args: [timestamp]));
        cellA3.cellStyle = infoStyle.copyWith(fontSizeVal: 9, fontColorHexVal: excel_package.ExcelColor.fromHexString('FF757575'));
        sheet.setRowHeight(2, 20);

        sheet.setRowHeight(3, 15);

        int headerRow = 4;
        sheet.setRowHeight(headerRow, 30);
        for (var i = 0; i < columns.length; i++) {
          _setCell(sheet, i, headerRow, columns[i], headerTableStyle);
        }

        int currentRow = headerRow + 1;
        int no = 1;

        for (var student in students) {
          final result = resultByStudentMap[student.id];

          _setCell(sheet, 0, currentRow, no, baseStyle);
          _setCell(sheet, 1, currentRow, student.name ?? '-', baseStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left));

          if (result == null) {
            _setCell(sheet, 2, currentRow, AppHelper.translate("not_started_caps"), alertStyle);
            _setCell(sheet, 3, currentRow, "-", baseStyle);
            for (int c = 4; c < columns.length; c++) _setCell(sheet, c, currentRow, "-", baseStyle);
          } else {
            String statusText = result.status.name.toUpperCase();
            bool isPending = statusText == 'PENDING';

            _setCell(sheet, 2, currentRow, statusText, isPending ? alertStyle : baseStyle);

            _setCell(sheet, 3, currentRow, AppHelper.translate("times_count", args: [((result.suspiciousAttempts) + (result.aiSuspiciousAttempts)).toString()]), baseStyle);
            _setCell(sheet, 4, currentRow, '${result.answeredCount}/${result.totalQuestionsCount}', baseStyle);
            _setCell(sheet, 5, currentRow, result.markPercentage.toStringAsFixed(1), baseStyle.copyWith(boldVal: true));
            _setCell(sheet, 6, currentRow, result.startAt != null ? AppService.toSchoolTime(result.startAt!.toDate()).toString().substring(11, 16) : '-', baseStyle);
            _setCell(sheet, 7, currentRow, result.finishAt != null ? AppService.toSchoolTime(result.finishAt!.toDate()).toString().substring(11, 16) : '-', baseStyle);
            _setCell(sheet, 8, currentRow, "${(result.timeSpentSeconds / 60).toStringAsFixed(0)} m", baseStyle);
            _setCell(sheet, 9, currentRow, result.isValidated ? AppHelper.translate("Validation_yes") : AppHelper.translate("Validation_no"), baseStyle);
            _setCell(sheet, 10, currentRow, result.proctorMessage.isNotEmpty ? result.proctorMessage : "-", baseStyle.copyWith(horizontalAlignVal: excel_package.HorizontalAlign.Left));
          }
          currentRow++;
          no++;
        }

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

      showSnackBar(context, AppHelper.translate("export_excel_report_success"));
    } catch (e) {
      showSnackBar(context, AppHelper.translate("export_failed_msg", args: [e.toString()]), isError: true);
    } finally {
      isExporting.value = false;
    }
  }
}
