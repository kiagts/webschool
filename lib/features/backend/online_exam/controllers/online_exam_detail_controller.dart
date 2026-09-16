import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_player_screen.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_result_statistic_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class LeaderboardItem {
  final ExamResultModel result;
  int rank;
  LeaderboardItem({required this.result, this.rank = 0});
}

class OnlineExamDetailController extends GetxController {
  final String examId;
  OnlineExamDetailController({required this.examId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  // Reactive States
  final isLoading = true.obs;
  final errorMessage = ''.obs;
  final exam = Rxn<OnlineExamModel>();

  // Data UI
  final Rxn<SubjectModel> subject = Rxn<SubjectModel>();
  final classroomsMap = <String, ClassroomModel>{}.obs;

  // History & Scopes
  final myRelevantClassIds = <String>[].obs;
  final examResults = <ExamResultModel>[].obs;
  final isFetchingResults = true.obs;

  // Leaderboard States
  final isLeaderboardLoading = false.obs;
  final leaderboard = <LeaderboardItem>[].obs;
  bool _hasFetchedLeaderboard = false;

  // --- TIME CALIBRATION (Anti-Lag) ---
  Duration _timeOffset = Duration.zero;
  bool _isTimeCalibrated = false;

  DateTime get trueTimeNow => DateTime.now().add(_timeOffset);

  bool get isStudent => userController.userData.value?.role == 'student';

  ExamResultModel? get activeResult => examResults.firstWhereOrNull((r) => r.status == ExamResultStatus.working || r.status == ExamResultStatus.paused || r.status == ExamResultStatus.pending);

  bool get canStartNew => (exam.value?.maxAttempts ?? 1) > examResults.length && activeResult == null;

  @override
  void onInit() {
    super.onInit();
    _calibrateTime();
    _loadExamDetails();
  }

  Future<void> _calibrateTime() async {
    if (_isTimeCalibrated) return;
    try {
      final internetTime = await AppService.getInternetTime(returnUtc: false);
      if (internetTime != null) {
        _timeOffset = internetTime.difference(DateTime.now());
        _isTimeCalibrated = true;
      }
    } catch (e) {
      debugPrint("Gagal kalibrasi waktu di Exam Detail: $e");
    }
  }

  Future<void> _loadExamDetails() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final doc = await dbRefs.onlineExamRef.doc(examId).get();
      if (!doc.exists) throw Exception("Ujian tidak ditemukan");

      final examData = OnlineExamModel.fromFirestore(doc);
      exam.value = examData;

      final subjectDoc = await dbRefs.subjectRef.doc(examData.subjectId).get();
      if (subjectDoc.exists) {
        subject.value = SubjectModel.fromFirestore(subjectDoc);
      }

      final currentUser = userController.userData.value;

      if (currentUser != null) {
        if (isStudent) {
          final myClasses = await AcademyService.getStudentClassroom(currentUser.id ?? '');
          final myClassIds = myClasses.map((c) => c.id ?? '').toList();

          myRelevantClassIds.assignAll(examData.assignedClassIds.where((id) => myClassIds.contains(id)).toList());

          for (var c in myClasses) {
            if (myRelevantClassIds.contains(c.id)) classroomsMap[c.id!] = c;
          }

          isFetchingResults.value = true;
          final resultsQuery = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).where('studentId', isEqualTo: currentUser.id).get();

          examResults.assignAll(resultsQuery.docs.map((e) => ExamResultModel.fromFirestore(e)).toList());
          examResults.sort((a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()));
          isFetchingResults.value = false;
        } else {
          // Teacher/Admin Logic
          List<String> monitoredClasses = [];
          if (currentUser.role == 'admin') {
            monitoredClasses = examData.assignedClassIds;
          } else {
            bool isSpecificClassProctor = false;
            examData.classProctors.forEach((classId, proctors) {
              if (proctors.contains(currentUser.id) && examData.assignedClassIds.contains(classId)) {
                monitoredClasses.add(classId);
                isSpecificClassProctor = true;
              }
            });
            if (!isSpecificClassProctor) monitoredClasses = examData.assignedClassIds;
          }

          myRelevantClassIds.assignAll(monitoredClasses);

          if (monitoredClasses.isNotEmpty) {
            for (var i = 0; i < monitoredClasses.length; i += 10) {
              final chunk = monitoredClasses.skip(i).take(10).toList();
              final classDocs = await dbRefs.classroomRef.where(FieldPath.documentId, whereIn: chunk).get();
              for (var c in classDocs.docs) {
                classroomsMap[c.id] = ClassroomModel.fromFirestore(c);
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint("Error loading exam details: $e");
      errorMessage.value = AppHelper.translate("failed_to_load_exam_details");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchLeaderboardIfNeeded() async {
    if (_hasFetchedLeaderboard) return;
    _hasFetchedLeaderboard = true;
    await _loadLeaderboard();
  }

  Future<void> _loadLeaderboard() async {
    final currentExam = exam.value;
    if (currentExam == null) return;

    try {
      isLeaderboardLoading.value = true;

      final resultsSnapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).get();
      final results = resultsSnapshot.docs.map((e) => ExamResultModel.fromFirestore(e)).toList();

      List<LeaderboardItem> items = [];

      for (var result in results) {
        if (result.status == ExamResultStatus.submitted || result.status == ExamResultStatus.auto_submitted || result.status == ExamResultStatus.suspended) {
          items.add(LeaderboardItem(result: result));
        }
      }

      items.sort((a, b) {
        int scoreCompare = b.result.markPercentage.compareTo(a.result.markPercentage);
        if (scoreCompare != 0) return scoreCompare;

        int suspCompare = a.result.suspiciousAttempts.compareTo(b.result.suspiciousAttempts);
        if (suspCompare != 0) return suspCompare;

        int durationSecs = currentExam.durationMinutes * 60;
        int allowedEarlySecs = (currentExam.submissionAllowedInLastMinutes ?? currentExam.durationMinutes) * 60;
        int minTimeRequiredSecs = durationSecs - allowedEarlySecs;
        if (minTimeRequiredSecs < 0) minTimeRequiredSecs = 0;

        bool isA_ValidTime = a.result.timeSpentSeconds >= minTimeRequiredSecs;
        bool isB_ValidTime = b.result.timeSpentSeconds >= minTimeRequiredSecs;

        if (isA_ValidTime && !isB_ValidTime) return -1;
        if (!isA_ValidTime && isB_ValidTime) return 1;

        if (isA_ValidTime && isB_ValidTime) {
          return a.result.timeSpentSeconds.compareTo(b.result.timeSpentSeconds);
        }

        return b.result.timeSpentSeconds.compareTo(a.result.timeSpentSeconds);
      });

      for (int i = 0; i < items.length; i++) {
        items[i].rank = i + 1;
      }

      leaderboard.assignAll(items);
    } catch (e) {
      debugPrint("Error loading leaderboard: $e");
    } finally {
      isLeaderboardLoading.value = false;
    }
  }

  String getSubjectName() => subject.value?.name ?? exam.value?.subjectId ?? 'Mata Pelajaran';
  String getClassName(String classId) => classroomsMap[classId]?.name ?? 'Kelas Tidak Dikenal';

  bool validateExamAvailability(BuildContext context, String classroomId) {
    final currentExam = exam.value;
    if (currentExam == null) return false;

    if (activeResult == null && examResults.length >= currentExam.maxAttempts) {
      AppSnackbar.error(context, AppHelper.translate("max_exam_attempts_reached"));
      return false;
    }

    final schedule = currentExam.classSchedules[classroomId];
    if (schedule == null) {
      AppSnackbar.error(context, 'Tidak ada jadwal ujian untuk kelas Anda.');
      return false;
    }

    final now = trueTimeNow;

    if (now.isBefore(schedule.start)) {
      AppSnackbar.error(context, 'Ujian belum tersedia. Silakan tunggu waktu yang dijadwalkan.');
      return false;
    }

    if (now.isAfter(schedule.end)) {
      AppSnackbar.error(context, 'Waktu ujian telah berakhir untuk kelas Anda.');
      return false;
    }

    return true;
  }

  // Universal Start Exam Logic (With or Without Token)
  void startExam(BuildContext context, String classroomId, {String? examResultId, String? enteredToken}) {
    final validToken = exam.value?.startToken;
    final requiresToken = validToken != null && validToken.isNotEmpty;

    // Jika butuh token, cocokkan dengan yang diinputkan dari Scanner / TextField
    if (requiresToken) {
      if (enteredToken == null || enteredToken != validToken) {
        AppSnackbar.error(context, 'Token atau QR Code tidak valid.');
        return;
      }
    }

    AppSnackbar.success(context, '${examResultId != null ? "Melanjutkan" : "Memulai"} ujian...');
    AppRoutes.pushGlobalScreen(
      child: ExamPlayerScreen(
        examId: examId,
        examResultId: examResultId,
        classroomId: classroomId,
        examEventId: exam.value?.examEventId ?? '',
        onExamSubmitted: (result) {
          _loadExamDetails();
        },
      ),
    );
  }

  // 🔹 FUNGSI BARU: Routing ke Statistik Siswa dengan Validasi Waktu
  Future<void> routeToStatistic(BuildContext context, ExamResultModel result) async {
    final currentExam = exam.value;
    if (currentExam == null) return;

    if (!currentExam.viewStatisticAfterExamFinish) {
      AppSnackbar.error(context, "Fitur statistik dan kunci jawaban tidak diaktifkan untuk ujian ini.");
      return;
    }

    final schedule = currentExam.classSchedules[result.classroomId];
    if (schedule == null) {
      AppSnackbar.error(context, "Jadwal ujian kelas tidak ditemukan.");
      return;
    }

    // Load state aktif agar UI menampilkan loading
    isLoading.value = true;

    // Fetch waktu valid dari internet
    DateTime validTimeNow = DateTime.now();
    try {
      final internetTime = await AppService.getInternetTime(returnUtc: false);
      if (internetTime != null) {
        validTimeNow = internetTime;
      }
    } catch (e) {
      debugPrint("Gagal mengambil waktu internet untuk validasi statistik: $e");
    } finally {
      isLoading.value = false;
    }

    // Validasi waktu akhir
    if (validTimeNow.isBefore(schedule.end)) {
      AppSnackbar.error(context, "Statistik baru dapat dilihat setelah jadwal ujian kelas ini berakhir pada ${DateFormat('dd MMM HH:mm').format(schedule.end)}.");
      return;
    }

    final student = userController.userData.value;
    if (student == null) return;

    // Route ke Statistik
    AppRoutes.pushGlobalScreen(
      child: ExamResultStatisticScreen(result: result, student: student),
    );
  }
}
