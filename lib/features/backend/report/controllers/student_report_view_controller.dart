import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/report/student_subject_report_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// NEW Model for the overall report: Subject-level summary
class SubjectSummaryReportModel {
  final SubjectModel subject;
  final String studyProgramId;
  final double finalGrade;
  final double attendancePercentage;
  final double averageTaskGrade;
  final double averageQuizScore;
  final double progressPercentage;
  final int totalSessions;
  final int tasksAssigned;
  final int quizzesAssigned;
  final int activitiesTotal;

  SubjectSummaryReportModel({
    required this.subject,
    required this.studyProgramId,
    required this.finalGrade,
    required this.attendancePercentage,
    required this.averageTaskGrade,
    required this.averageQuizScore,
    required this.progressPercentage,
    required this.totalSessions,
    required this.tasksAssigned,
    required this.quizzesAssigned,
    required this.activitiesTotal,
  });
}

class StudentReportViewController extends GetxController {
  final String classroomId;
  final String studentId;
  final BuildContext context;
  final FirestoreReferences firestoreRefs = FirestoreReferences.instance;

  // Dependencies
  final settingController = Get.find<InstitutionSettingController>();

  // Observable state for UI
  var isLoading = false.obs;
  var student = Rxn<UserModel>();
  var subjectReports = <SubjectSummaryReportModel>[].obs;

  // Configuration for filtering
  final availableSubjects = <SubjectModel>[].obs;
  final selectedDateRange = Rxn<ReportDateRange>();

  String get _runningYear => settingController.schoolSetting.value?.runningYear ?? '${DateTime.now().year}-${DateTime.now().year + 1}';

  StudentReportViewController({
    required this.classroomId,
    required this.studentId,
    required this.context,
  });

  @override
  void onInit() {
    super.onInit();
    // Initialize date range to this month for convenience
    final now = DateTime.now();
    selectedDateRange.value = ReportDateRange(start: DateTime(now.year, now.month, 1), end: now);

    fetchStudentAndSubjects();
  }

  /// ----------------------------------------------------
  /// Initial Data Fetching
  /// ----------------------------------------------------

  Future<void> fetchStudentAndSubjects() async {
    isLoading.value = true;
    try {
      // 1. Fetch Student Data
      student.value = await UserService.getUserById(studentId);

      // 2. Fetch all Subjects assigned to the classroom in the running year
      Query query = firestoreRefs.teachingAssignmentRef;
      query = query.where('classroom_id', isEqualTo: classroomId).where('running_year', isEqualTo: _runningYear);

      QuerySnapshot assignmentSnapshot = await query.get();

      final assignments = assignmentSnapshot.docs.map<TeachingAssignmentModel>((document) => TeachingAssignmentModel.fromFirestore(document));
      Set<String> subjectIds = assignments.map((e) => e.subjectId ?? '').toSet();

      if (subjectIds.isNotEmpty) {
        final fetchedSubjects = await AcademyService.getSubjectByListId(subjectIds.toList());
        availableSubjects.assignAll(fetchedSubjects);
      }

      // If all initial data is ready, generate the report
      if (availableSubjects.isNotEmpty && selectedDateRange.value != null) {
        await generateOverallReport();
      }
    } catch (e) {
      debugPrint("Error fetching student/subjects: $e");
      AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
    } finally {
      isLoading.value = false;
    }
  }

  /// ----------------------------------------------------
  /// Report Generation Logic
  /// ----------------------------------------------------

  Future<void> generateOverallReport() async {
    if (availableSubjects.isEmpty || student.value == null || selectedDateRange.value == null) {
      subjectReports.clear();
      return;
    }

    isLoading.value = true;
    subjectReports.clear();

    final futures = availableSubjects.map((subject) => _calculateSubjectReport(subject, selectedDateRange.value!)).toList();
    final results = await Future.wait(futures);

    // Filter out null results (subjects where no program was found)
    subjectReports.assignAll(results.whereType<SubjectSummaryReportModel>());
    // Sort by subject name
    subjectReports.sort((a, b) => a.subject.name!.compareTo(b.subject.name!));

    isLoading.value = false;
  }

  Future<SubjectSummaryReportModel?> _calculateSubjectReport(SubjectModel subject, ReportDateRange dateRange) async {
    final uid = studentId;
    final subjectId = subject.id!;

    // 1. Determine the Study Program (Assuming one primary program per subject/class)
    final programSnapshot = await firestoreRefs.studyProgramRef
        .where('subjectId', isEqualTo: subjectId)
        .limit(1) // Assuming one primary program is enough for the overview
        .get();

    if (programSnapshot.docs.isEmpty) {
      return null;
    }

    final StudyProgram program = StudyProgram.fromFirestore(programSnapshot.docs.first);
    final String studyProgramId = program.id;

    // 2. Fetch all necessary data concurrently for the subject/program
    final Future<QuerySnapshot> attendanceFuture = firestoreRefs.subjectAttendanceRef
        .where('classroom_id', isEqualTo: classroomId)
        .where('subject_id', isEqualTo: subjectId)
        .where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(dateRange.start))
        .where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(dateRange.end))
        .get();

    final Future<QuerySnapshot> tasksFuture = firestoreRefs.taskSubmissionsRef
        .where('classroomId', isEqualTo: classroomId)
        .where('studyProgramId', isEqualTo: studyProgramId)
        .where('studentIds', arrayContains: uid) // Filter for student's submissions
        .get();

    final Future<QuerySnapshot> quizzesFuture = firestoreRefs.quizResultRef
        .where('classroomId', isEqualTo: classroomId)
        .where('programId', isEqualTo: studyProgramId)
        .where('userId', isEqualTo: uid)
        .where('status', isEqualTo: 'finish') // Only finished results
        .get();

    final Future<QuerySnapshot> activityRelationFuture = firestoreRefs.studentStudyProgramRelationRef
        .where('classroomId', isEqualTo: classroomId)
        .where('studyProgramId', isEqualTo: studyProgramId)
        .where('studentId', isEqualTo: uid)
        .limit(1) // Expecting only one relation per student/program
        .get();

    // Fetch all AVAILABLE activities (the true denominator for calculation)
    final Future<QuerySnapshot> activityDefinitionsFuture = firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();

    final results = await Future.wait([attendanceFuture, tasksFuture, quizzesFuture, activityRelationFuture, activityDefinitionsFuture]);

    // 3. Parse Data
    final attendanceList = results[0].docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();
    final taskList = results[1].docs.map((d) => TaskSubmission.fromFirestore(d)).toList();
    final quizList = results[2].docs.map((d) => QuizResultModel.fromFirestore(d)).toList();
    final relationList = results[3].docs.map((d) => StudentStudyProgramRelation.fromFirestore(d)).toList();
    final List<Activity> availableActivities = results[4].docs.map((d) => Activity.fromFirebase(d)).toList();

    // Filter by assumed activity type
    final List<String> availableTaskIds = availableActivities.where((a) => a.type == ActivityType.task).map((a) => a.id).toList();
    final List<String> availableQuizIds = availableActivities.where((a) => a.type == ActivityType.quiz).map((a) => a.id).toList();

    final totalAvailableTasks = availableTaskIds.length;
    final totalAvailableQuizzes = availableQuizIds.length;

    // --- A. Calculate Attendance ---
    int present = 0, late = 0;
    int totalSessions = 0;
    for (var att in attendanceList) {
      if (att.attendanceData != null && att.attendanceData!.containsKey(uid)) {
        totalSessions++;
        String status = att.attendanceData![uid]['status'] ?? 'absent';
        if (status == 'present' || status == 'late') {
          present++;
        }
      }
    }
    // Attendance Score (out of 100)
    double attScore = totalSessions > 0 ? ((present) / totalSessions) * 100 : 0.0;

    // --- B. Calculate Tasks ---
    double totalTaskGradeSum = 0;
    for (var taskId in availableTaskIds) {
      final studentSubmission = taskList.firstWhereOrNull((t) => t.activityId == taskId && t.grade != null);
      // Assuming grade is already a percentage/score out of 100, if not, normalization is required here.
      double grade = double.tryParse('${studentSubmission?.grade ?? 0.0}') ?? 0;
      totalTaskGradeSum += grade;
    }
    // Average Task Grade (out of 100)
    double avgTaskGrade = totalAvailableTasks > 0 ? totalTaskGradeSum / totalAvailableTasks : 0.0;

    // --- C. Calculate Quizzes ---
    double totalBestQuizScoreSum = 0;
    final Map<String, List<QuizResultModel>> resultsByQuizActivityId = {};
    for (var result in quizList) {
      if (result.activityId.isNotEmpty && result.status == QuizResultStatus.finish) {
        resultsByQuizActivityId.putIfAbsent(result.activityId, () => []).add(result);
      }
    }

    for (var quizId in availableQuizIds) {
      final attempts = resultsByQuizActivityId[quizId] ?? [];
      double bestScorePercentage = 0.0;

      if (attempts.isNotEmpty) {
        for (var attempt in attempts) {
          double currentAttemptPercentage = 0.0;
          if (attempt.maxMark != null && attempt.maxMark! > 0 && attempt.totalMark != null) {
            currentAttemptPercentage = (attempt.totalMark! / attempt.maxMark!) * 100;
          } else {
            currentAttemptPercentage = attempt.markPercentage ?? 0.0;
          }
          if (currentAttemptPercentage > bestScorePercentage) {
            bestScorePercentage = currentAttemptPercentage;
          }
        }
        totalBestQuizScoreSum += bestScorePercentage;
      }
    }
    // Average Quiz Score (out of 100)
    double avgQuizScore = totalAvailableQuizzes > 0 ? totalBestQuizScoreSum / totalAvailableQuizzes : 0.0;

    // --- D. Activity Progress ---
    final relation = relationList.isNotEmpty ? relationList.first : null;
    int totalActs = relation?.activityProgress.length ?? 0;
    int learnedActs = relation?.activityProgress.where((a) => a.isLearned).length ?? 0;
    // Activity Progress (out of 100)
    double activityScore = totalActs > 0 ? (learnedActs / totalActs) * 100 : 0.0;

    // --- E. Final Grade Calculation (Unweighted Average) ---
    int componentCount = 4; // Attendance, Task, Quiz, Activity
    double finalGrade = (attScore + avgTaskGrade + avgQuizScore + activityScore) / componentCount;

    return SubjectSummaryReportModel(
      subject: subject,
      studyProgramId: studyProgramId,
      finalGrade: finalGrade,
      attendancePercentage: attScore,
      averageTaskGrade: avgTaskGrade,
      averageQuizScore: avgQuizScore,
      progressPercentage: activityScore,
      totalSessions: totalSessions,
      tasksAssigned: totalAvailableTasks,
      quizzesAssigned: totalAvailableQuizzes,
      activitiesTotal: totalActs,
    );
  }
}
