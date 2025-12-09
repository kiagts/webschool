import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/report/student_subject_report_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class StudentSubjectReportController extends GetxController {
  final String classroomId;
  final BuildContext context;
  final FirestoreReferences firestoreRefs = FirestoreReferences.instance;

  // Dependencies
  final userController = Get.find<UserController>();
  final settingController = Get.find<InstitutionSettingController>();

  // Observable state for UI
  var isLoading = false.obs;
  var reportList = <StudentSubjectReportModel>[].obs;

  // Data for Filters
  final availableSubjects = <SubjectModel>[].obs;
  final availablePrograms = <StudyProgram>[].obs;
  final selectedSubject = Rxn<SubjectModel>();
  final selectedProgram = Rxn<StudyProgram>();

  // Dynamic Weights
  var weightAttendance = 25.0.obs;
  var weightTask = 25.0.obs;
  var weightQuiz = 25.0.obs;
  var weightActivity = 25.0.obs;

  var totalAssignedTasks = 0.obs;
  var totalAssignedQuizzes = 0.obs;
  var totalAvailableActivities = 0.obs;

  // Overall Averages for the class (NEW)
  var overallAttAverage = 0.0.obs;
  var overallTaskAverage = 0.0.obs;
  var overallQuizAverage = 0.0.obs;
  var overallActivityAverage = 0.0.obs;

  RxMap<String, Map<String, dynamic>> detailedStudentData = <String, Map<String, dynamic>>{}.obs;

  StudentSubjectReportController({required this.classroomId, required this.context});

  @override
  void onInit() {
    super.onInit();
    fetchAvailableSubjects();
  }

  String get _runningYear => settingController.schoolSetting.value?.runningYear ?? '${DateTime.now().year}-${DateTime.now().year + 1}';

  /// ----------------------------------------------------
  /// Picker Logic (Subject/Program)
  /// ----------------------------------------------------

  Future<void> fetchAvailableSubjects() async {
    isLoading.value = true;
    availableSubjects.clear();
    selectedSubject.value = null;
    availablePrograms.clear();
    selectedProgram.value = null;

    try {
      final currentUser = userController.userData.value;
      final isTeacher = currentUser?.role == 'teacher';

      Query query = firestoreRefs.teachingAssignmentRef;
      Set<String> subjectIds = {};

      query = query..where('classroom_id', isEqualTo: classroomId).where('running_year', isEqualTo: _runningYear);

      if (isTeacher && currentUser?.id != null) {
        query = query.where('teacher_id', isEqualTo: currentUser!.id);
      }

      QuerySnapshot assignmentSnapshot = await query.get();

      final assignments = assignmentSnapshot.docs.map<TeachingAssignmentModel>((document) => TeachingAssignmentModel.fromFirestore(document));
      subjectIds.addAll(assignments.map((e) => e.subjectId ?? '').toSet().toList());

      if (subjectIds.isNotEmpty) {
        // Fetch full SubjectModel objects using AcademyService (assuming bulk fetch exists)
        final fetchedSubjects = await AcademyService.getSubjectByListId(subjectIds.toList());
        availableSubjects.assignAll(fetchedSubjects);
      }
    } catch (e) {
      debugPrint("Error fetching subjects: $e");
      AppSnackbar.error(context, AppHelper.translate('error_fetching_subjects').toSentenceCase());
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchProgramsBySubject(String subjectId) async {
    isLoading.value = true;
    availablePrograms.clear();
    selectedProgram.value = null;
    if (subjectId.isEmpty) {
      isLoading.value = false;
      return;
    }

    try {
      // Assuming studyProgramRef has a 'subjectId' field for filtering.
      QuerySnapshot snapshot = await firestoreRefs.studyProgramRef
          .where('subjectId', isEqualTo: subjectId)
          //.where('running_year', isEqualTo: _runningYear) // Added running year filter for safety
          .get();

      final programs = snapshot.docs.map((d) => StudyProgram.fromFirestore(d)).toList();
      availablePrograms.assignAll(programs);
    } catch (e) {
      debugPrint("Error fetching study programs: $e");
      AppSnackbar.error(context, AppHelper.translate('error_fetching_programs').toSentenceCase());
    } finally {
      isLoading.value = false;
    }
  }

  void onSubjectSelected(SubjectModel? subject) {
    selectedSubject.value = subject;
    availablePrograms.clear();
    selectedProgram.value = null;
    if (subject != null) {
      fetchProgramsBySubject(subject.id!);
    }
  }

  void onProgramSelected(StudyProgram? program) {
    selectedProgram.value = program;
  }

  /// ----------------------------------------------------
  /// Report Generation Logic
  /// ----------------------------------------------------
  Future<void> generateReport({
    required String subjectId,
    required String studyProgramId,
    required ReportDateRange dateRange,
    String? specificStudentId,
  }) async {
    isLoading.value = true;
    reportList.clear();
    // Clear the detailed data map for the new report
    detailedStudentData.clear();

    // Reset total assigned counts on new generation (FOR TABLE HEADERS)
    totalAssignedTasks.value = 0;
    totalAssignedQuizzes.value = 0;
    totalAvailableActivities.value = 0;

    // Reset overall averages (NEW)
    overallAttAverage.value = 0.0;
    overallTaskAverage.value = 0.0;
    overallQuizAverage.value = 0.0;
    overallActivityAverage.value = 0.0;

    try {
      // 1. Fetch Students (All in class or single target)
      List<UserModel> targetStudents = [];
      if (specificStudentId != null) {
        final student = await UserService.getUserById(specificStudentId);
        if (student != null) {
          targetStudents.add(student);
        }
      } else {
        targetStudents = await UserService.getStudentByClass(classroomId);
      }

      if (targetStudents.isEmpty) {
        return;
      }

      // 2. Fetch all data concurrently (filtered by selected parameters)
      final Future<QuerySnapshot> attendanceFuture = firestoreRefs.subjectAttendanceRef
          .where('classroom_id', isEqualTo: classroomId)
          .where('subject_id', isEqualTo: subjectId)
          .where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(dateRange.start))
          .where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(dateRange.end))
          .get();

      final Future<QuerySnapshot> tasksFuture = firestoreRefs.taskSubmissionsRef.where('classroomId', isEqualTo: classroomId).where('studyProgramId', isEqualTo: studyProgramId).get();

      final Future<QuerySnapshot> quizzesFuture = firestoreRefs.quizResultRef
          .where('classroomId', isEqualTo: classroomId)
          .where('programId', isEqualTo: studyProgramId)
          .where('status', isEqualTo: 'finish') // Only finished results are considered
          .get();

      final Future<QuerySnapshot> activityRelationFuture = firestoreRefs.studentStudyProgramRelationRef.where('classroomId', isEqualTo: classroomId).where('studyProgramId', isEqualTo: studyProgramId).get();

      // Fetch all AVAILABLE activities (the true denominator for calculation)
      final Future<QuerySnapshot> activityDefinitionsFuture = firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();

      final results = await Future.wait([attendanceFuture, tasksFuture, quizzesFuture, activityRelationFuture, activityDefinitionsFuture]);

      // 3. Parse Data
      final attendanceList = results[0].docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();
      final taskList = results[1].docs.map((d) => TaskSubmission.fromFirestore(d)).toList();
      final quizList = results[2].docs.map((d) => QuizResultModel.fromFirestore(d)).toList();
      final relationList = results[3].docs.map((d) => StudentStudyProgramRelation.fromFirestore(d)).toList();

      // Parse available activities and determine total counts
      final availableActivitiesSnapshot = results[4];
      final List<Activity> availableActivities = availableActivitiesSnapshot.docs.map((d) => Activity.fromFirebase(d)).toList();

      // NEW: Create a map for quick lookup of activity names (for modal display)
      final Map<String, String> activityIdToName = {
        for (var activity in availableActivities) activity.id: activity.title,
      };

      // Filter by assumed activity type
      final List<String> availableTaskIds = availableActivities.where((a) => a.type == ActivityType.task).map((a) => a.id).toList();
      final List<String> availableQuizIds = availableActivities.where((a) => a.type == ActivityType.quiz).map((a) => a.id).toList();

      final totalAvailableTasks = availableTaskIds.length;
      final totalAvailableQuizzes = availableQuizIds.length;

      // --- SET NEW GLOBAL OBSERVABLES FOR HEADERS ---
      totalAssignedTasks.value = totalAvailableTasks;
      totalAssignedQuizzes.value = totalAvailableQuizzes;

      // 4. Process Data for Each Student
      List<StudentSubjectReportModel> generatedReports = [];
      int maxTotalActs = 0; // Use to track the maximum total activities from all student relations

      for (var student in targetStudents) {
        final uid = student.id ?? '';

        // Data structure to hold all detailed scores for this student (for the modal)
        final Map<String, dynamic> studentDetails = {
          'tasks': <String, double>{}, // Task Name -> Grade (0-100)
          'quizzes': <String, List<double>>{}, // Quiz Name -> List of Attempt Percentages (0-100)
        };

        // --- A. Calculate Attendance ---
        int present = 0, absent = 0, late = 0, sick = 0, permission = 0;
        int totalSessions = 0;
        for (var att in attendanceList) {
          if (att.attendanceData != null && att.attendanceData!.containsKey(uid)) {
            totalSessions++;
            String status = att.attendanceData![uid]['status'] ?? 'absent';
            switch (status) {
              case 'present':
                present++;
                break;
              case 'late':
                late++;
                break;
              case 'sick':
                sick++;
                break;
              case 'permission':
                permission++;
                break;
              default:
                absent++;
                break;
            }
          }
        }
        double attScore = totalSessions > 0 ? ((present + late) / totalSessions) * 100 : 0.0;

        // --- B. Calculate Tasks (Detailed Grades) ---
        double totalTaskGradeSum = 0;
        final studentSubmissions = taskList.where((t) => (t.studentIds ?? []).contains(uid)).toList();

        for (var taskId in availableTaskIds) {
          final taskName = activityIdToName[taskId] ?? 'Unknown Task';
          final studentSubmission = studentSubmissions.firstWhereOrNull((t) => t.activityId == taskId && t.grade != null);

          // Assuming grade is already 0-100 or is scaled accordingly before storing
          double grade = double.tryParse('${studentSubmission?.grade ?? 0.0}') ?? 0;
          totalTaskGradeSum += grade;

          // Store the detailed task grade
          studentDetails['tasks'][taskName] = grade;
        }

        double avgTaskGrade = totalAvailableTasks > 0 ? totalTaskGradeSum / totalAvailableTasks : 0.0;
        final gradedTasksCount = studentSubmissions.where((t) => t.grade != null).length;

        // --- C. Calculate Quizzes (Best Attempt & Detailed Scores) ---
        double totalBestQuizScoreSum = 0;
        final studentQuizResults = quizList.where((q) => q.userId == uid).toList();

        final Map<String, List<QuizResultModel>> resultsByQuizActivityId = {};
        for (var result in studentQuizResults) {
          if (result.activityId.isNotEmpty && result.status == QuizResultStatus.finish) {
            resultsByQuizActivityId.putIfAbsent(result.activityId, () => []).add(result);
          }
        }

        for (var quizId in availableQuizIds) {
          final quizName = activityIdToName[quizId] ?? 'Unknown Quiz';
          final attempts = resultsByQuizActivityId[quizId] ?? [];

          double bestScorePercentage = 0.0;
          List<double> attemptScores = [];

          if (attempts.isNotEmpty) {
            for (var attempt in attempts) {
              double currentAttemptPercentage = 0.0;

              if (attempt.maxMark != null && attempt.maxMark! > 0 && attempt.totalMark != null) {
                currentAttemptPercentage = (attempt.totalMark! / attempt.maxMark!) * 100;
              } else {
                currentAttemptPercentage = attempt.markPercentage ?? 0.0;
              }

              attemptScores.add(currentAttemptPercentage);

              if (currentAttemptPercentage > bestScorePercentage) {
                bestScorePercentage = currentAttemptPercentage;
              }
            }

            // Store the list of all attempt percentages for the modal
            studentDetails['quizzes'][quizName] = attemptScores;

            totalBestQuizScoreSum += bestScorePercentage;
          }
        }

        double avgQuizScore = totalAvailableQuizzes > 0 ? totalBestQuizScoreSum / totalAvailableQuizzes : 0.0;
        final quizzesAttemptedCount = resultsByQuizActivityId.keys.length;

        // --- D. Activity Progress ---
        final relation = relationList.firstWhereOrNull((r) => r.studentId == uid);
        int totalActs = relation?.activityProgress.length ?? 0;
        int learnedActs = relation?.activityProgress.where((a) => a.isLearned).length ?? 0;

        // Update maxTotalActs
        if (totalActs > maxTotalActs) {
          maxTotalActs = totalActs;
        }

        double activityScore = totalActs > 0 ? (learnedActs / maxTotalActs) * 100 : 0.0;

        // --- E. Final Weight Calculation ---
        double totalWeight = weightAttendance.value + weightTask.value + weightQuiz.value + weightActivity.value;
        if (totalWeight == 0) totalWeight = 1;

        double finalGrade = ((attScore * weightAttendance.value) + (avgTaskGrade * weightTask.value) + (avgQuizScore * weightQuiz.value) + (activityScore * weightActivity.value)) / totalWeight;

        generatedReports.add(
          StudentSubjectReportModel(
            student: student,
            totalSessions: totalSessions,
            presentCount: present,
            absentCount: absent,
            lateCount: late,
            sickCount: sick,
            permissionCount: permission,
            attendancePercentage: attScore,
            tasksAssigned: totalAvailableTasks,
            tasksSubmitted: gradedTasksCount,
            averageTaskGrade: avgTaskGrade,
            quizzesTaken: quizzesAttemptedCount,
            averageQuizScore: avgQuizScore,
            totalActivities: maxTotalActs,
            activitiesCompleted: learnedActs,
            progressPercentage: activityScore,
            finalGrade: finalGrade,
            attendanceDateRange: dateRange,
          ),
        );

        // Store the detailed data using the student's ID as the key
        detailedStudentData[uid] = studentDetails;
      }

      // Set the global total available activities using the maximum found
      totalAvailableActivities.value = maxTotalActs;

      // 5. Calculate Overall Class Averages (NEW)
      if (generatedReports.isNotEmpty) {
        final count = generatedReports.length;
        final totalAtt = generatedReports.map((r) => r.attendancePercentage).reduce((a, b) => a + b);
        final totalTask = generatedReports.map((r) => r.averageTaskGrade).reduce((a, b) => a + b);
        final totalQuiz = generatedReports.map((r) => r.averageQuizScore).reduce((a, b) => a + b);
        final totalActivity = generatedReports.map((r) => r.progressPercentage).reduce((a, b) => a + b);

        overallAttAverage.value = totalAtt / count;
        overallTaskAverage.value = totalTask / count;
        overallQuizAverage.value = totalQuiz / count;
        overallActivityAverage.value = totalActivity / count;
      } else {
        overallAttAverage.value = 0.0;
        overallTaskAverage.value = 0.0;
        overallQuizAverage.value = 0.0;
        overallActivityAverage.value = 0.0;
      }

      generatedReports.sort((a, b) => (a.student.name ?? '').compareTo(b.student.name ?? ''));
      reportList.assignAll(generatedReports);
    } catch (e) {
      debugPrint("Error generating report: $e");
    } finally {
      isLoading.value = false;
    }
  }
}
