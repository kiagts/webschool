import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_player_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// --- Helper Class for Leaderboard ---
class LeaderboardItem {
  final UserModel student;
  final ExamResultModel result;
  int rank; // NEW: Added rank property
  LeaderboardItem({required this.student, required this.result, this.rank = 0});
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

  // Statistics States
  final isStatsLoading = false.obs;
  final totalStudents = 0.obs;
  final submittedCount = 0.obs;
  final workingCount = 0.obs;
  final missingCount = 0.obs;

  // Leaderboard States
  final isLeaderboardLoading = false.obs;
  final leaderboard = <LeaderboardItem>[].obs;

  bool get isStudent => userController.userData.value?.role == 'student';

  ExamResultModel? get activeResult => examResults.firstWhereOrNull((r) => r.status == ExamResultStatus.working || r.status == ExamResultStatus.paused || r.status == ExamResultStatus.pending);

  bool get canStartNew => (exam.value?.maxAttempts ?? 1) > examResults.length && activeResult == null;

  @override
  void onInit() {
    super.onInit();
    _loadExamDetails();
  }

  Future<void> _loadExamDetails() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final doc = await dbRefs.onlineExamRef.doc(examId).get();
      if (!doc.exists) throw Exception("Exam not found");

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

            _loadExamStatistics(); // Lazy load stats for teachers
          }
        }

        _loadLeaderboard(); // Lazy load leaderboard
      }
    } catch (e) {
      debugPrint("Error loading exam details: $e");
      errorMessage.value = "Failed to load exam details.";
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadLeaderboard() async {
    final currentExam = exam.value;
    if (currentExam == null) return;

    try {
      isLeaderboardLoading.value = true;

      final allClassIds = currentExam.assignedClassIds;
      if (allClassIds.isEmpty) return;

      List<UserModel> allStudents = [];
      for (String classId in allClassIds) {
        final students = await UserService.getStudentByClass(classId);
        allStudents.addAll(students);
      }

      final resultsSnapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).get();
      final results = resultsSnapshot.docs.map((e) => ExamResultModel.fromFirestore(e)).toList();

      List<LeaderboardItem> items = [];

      for (var student in allStudents) {
        final result = results.firstWhereOrNull((r) => r.studentId == student.id && (r.status == ExamResultStatus.submitted || r.status == ExamResultStatus.auto_submitted));

        if (result != null) {
          items.add(LeaderboardItem(student: student, result: result));
        }
      }

      // TIE-BREAKER SORTING LOGIC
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

      // --- ASSIGN ACTUAL RANK ---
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

  Future<void> _loadExamStatistics() async {
    try {
      isStatsLoading.value = true;
      List<UserModel> allStudents = [];

      for (String classId in myRelevantClassIds) {
        final students = await UserService.getStudentByClass(classId);
        allStudents.addAll(students);
      }

      if (allStudents.isEmpty) {
        totalStudents.value = 0;
        return;
      }

      final resultsSnapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).get();
      final results = resultsSnapshot.docs.map((e) => ExamResultModel.fromFirestore(e)).toList();
      final resultByStudentMap = {for (var r in results) r.studentId: r};

      int submitted = 0;
      int working = 0;
      int missing = 0;

      for (var student in allStudents) {
        final liveData = resultByStudentMap[student.id];

        if (liveData == null || liveData.status == ExamResultStatus.pending) {
          missing++;
        } else if (liveData.status == ExamResultStatus.submitted || liveData.status == ExamResultStatus.auto_submitted) {
          submitted++;
        } else if (liveData.status == ExamResultStatus.working || liveData.isPaused || liveData.status == ExamResultStatus.paused || liveData.status == ExamResultStatus.disconnected) {
          working++;
        } else {
          missing++;
        }
      }

      totalStudents.value = allStudents.length;
      submittedCount.value = submitted;
      workingCount.value = working;
      missingCount.value = missing;
    } catch (e) {
      debugPrint("Error loading exam statistics: $e");
    } finally {
      isStatsLoading.value = false;
    }
  }

  String getSubjectName() => subject.value?.name ?? exam.value?.subjectId ?? 'Unknown Subject';
  String getClassName(String classId) => classroomsMap[classId]?.name ?? 'Unknown Class';

  Future<bool> validateExamAvailability(BuildContext context, String classroomId) async {
    final currentExam = exam.value;
    if (currentExam == null) return false;

    if (activeResult == null && examResults.length >= currentExam.maxAttempts) {
      AppSnackbar.error(context, 'Maximum attempts reached.');
      return false;
    }

    final schedule = currentExam.classSchedules[classroomId];
    if (schedule == null) {
      AppSnackbar.error(context, 'No schedule found for your class.');
      return false;
    }

    final now = await AppService.getInternetTime() ?? DateTime.now();

    if (now.isBefore(schedule.start)) {
      AppSnackbar.error(context, 'The exam is not available yet. Please wait until the scheduled time.');
      return false;
    }

    if (now.isAfter(schedule.end)) {
      AppSnackbar.error(context, 'The exam time has already ended for your class.');
      return false;
    }

    return true;
  }

  void verifyBarcodeAndStartExam(BuildContext context, String scannedCode, String classroomId, {String? examResultId}) {
    final validToken = exam.value?.startToken;

    if (validToken != null && validToken.isNotEmpty && scannedCode == validToken) {
      AppSnackbar.success(context, 'Token Valid! ${examResultId != null ? "Continuing" : "Starting"} exam...');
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
    } else {
      AppSnackbar.error(context, 'Invalid Token or QR Code.');
    }
  }
}
