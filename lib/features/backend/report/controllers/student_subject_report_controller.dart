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

  // Selection State
  final selectedSubject = Rxn<SubjectModel>();
  final selectedPrograms = <StudyProgram>[].obs; // Changed to List for Multi-select

  // Dynamic Weights
  var weightAttendance = 25.0.obs;
  var weightTask = 25.0.obs;
  var weightQuiz = 25.0.obs;
  var weightActivity = 25.0.obs;

  var totalAssignedTasks = 0.obs;
  var totalAssignedQuizzes = 0.obs;
  var totalAvailableActivities = 0.obs;

  // Overall Averages for the class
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
    selectedPrograms.clear();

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
    selectedPrograms.clear();

    if (subjectId.isEmpty) {
      isLoading.value = false;
      return;
    }

    try {
      QuerySnapshot snapshot = await firestoreRefs.studyProgramRef.where('subjectId', isEqualTo: subjectId).get();

      final programs = snapshot.docs.map((d) => StudyProgram.fromFirestore(d)).toList();
      availablePrograms.assignAll(programs);

      // Auto-select all by default for convenience
      selectedPrograms.assignAll(programs);
    } catch (e) {
      debugPrint("Error fetching study programs: $e");
      AppSnackbar.error(context, AppHelper.translate('error_fetching_programs').toSentenceCase());
    } finally {
      isLoading.value = false;
    }
  }

  void onSubjectSelected(SubjectModel? subject) {
    selectedSubject.value = subject;
    if (subject != null) {
      fetchProgramsBySubject(subject.id!);
    } else {
      availablePrograms.clear();
      selectedPrograms.clear();
    }
  }

  void toggleProgram(StudyProgram program) {
    if (selectedPrograms.contains(program)) {
      selectedPrograms.remove(program);
    } else {
      selectedPrograms.add(program);
    }
  }

  void toggleAllPrograms() {
    if (selectedPrograms.length == availablePrograms.length) {
      selectedPrograms.clear();
    } else {
      selectedPrograms.assignAll(availablePrograms);
    }
  }

  /// ----------------------------------------------------
  /// Report Generation Logic
  /// ----------------------------------------------------
  Future<void> generateReport({
    required String subjectId,
    required ReportDateRange dateRange,
    String? specificStudentId,
  }) async {
    if (selectedPrograms.isEmpty) {
      AppSnackbar.error(context, "Please select at least one study program.");
      return;
    }

    isLoading.value = true;
    reportList.clear();
    detailedStudentData.clear();

    // Reset counts
    totalAssignedTasks.value = 0;
    totalAssignedQuizzes.value = 0;
    totalAvailableActivities.value = 0;
    overallAttAverage.value = 0.0;
    overallTaskAverage.value = 0.0;
    overallQuizAverage.value = 0.0;
    overallActivityAverage.value = 0.0;

    try {
      final validProgramIds = selectedPrograms.map((p) => p.id).toSet();

      // 1. Fetch Students
      List<UserModel> targetStudents = [];
      if (specificStudentId != null) {
        final student = await UserService.getUserById(specificStudentId);
        if (student != null) targetStudents.add(student);
      } else {
        targetStudents = await UserService.getStudentByClass(classroomId);
      }

      if (targetStudents.isEmpty) return;

      // 2. Fetch ALL Data for Classroom/Subject/RunningYear (Broad Fetch)

      // A. Attendance (Filtered by Date & Subject)
      final Future<QuerySnapshot> attendanceFuture = firestoreRefs.subjectAttendanceRef
          .where('classroom_id', isEqualTo: classroomId)
          .where('subject_id', isEqualTo: subjectId)
          .where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(dateRange.start))
          .where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(dateRange.end))
          .get();

      // B. Activities (The "Master List" of what should be done)
      // Note: We fetch activities assigned to this class.
      final Future<QuerySnapshot> activitiesFuture = firestoreRefs.activityRef.where('assignedClassIds', arrayContains: classroomId).where('type', whereIn: ['quiz', 'task']).get();

      // C. Submissions & Results (Raw Data)
      // We fetch broadly for the class/subject context to avoid "in" query limits on program IDs
      final Future<QuerySnapshot> tasksFuture = firestoreRefs.taskSubmissionsRef.where('classroomId', isEqualTo: classroomId).where('runningYear', isEqualTo: _runningYear).get(); // We will filter by valid activity IDs in memory

      final Future<QuerySnapshot> quizzesFuture = firestoreRefs.quizResultRef
          .where('classroomId', isEqualTo: classroomId)
          .where('runningYear', isEqualTo: _runningYear)
          .where('isValidated', isEqualTo: true) // Check status in memory to be safe
          .get();

      final Future<QuerySnapshot> relationsFuture = firestoreRefs.studentStudyProgramRelationRef.where('classroomId', isEqualTo: classroomId).get();

      final results = await Future.wait([attendanceFuture, activitiesFuture, tasksFuture, quizzesFuture, relationsFuture]);

      // 3. Process & Filter Data In-Memory

      // A. Identify Valid Activities based on Selected Programs
      final allClassActivities = results[1].docs.map((d) => Activity.fromFirebase(d)).toList();

      // FILTER: Only keep activities belonging to the selected programs
      final validActivities = allClassActivities.where((a) => validProgramIds.contains(a.studyProgramId)).toList();
      final validActivityIds = validActivities.map((a) => a.id).toSet();

      final availableTaskActivities = validActivities.where((a) => a.type == ActivityType.task).toList();
      final availableQuizActivities = validActivities.where((a) => a.type == ActivityType.quiz).toList();

      final availableTaskIds = availableTaskActivities.map((a) => a.id).toSet();
      final availableQuizIds = availableQuizActivities.map((a) => a.id).toSet();

      // Update Globals
      totalAssignedTasks.value = availableTaskIds.length;
      totalAssignedQuizzes.value = availableQuizIds.length;

      // Map for Modal Details
      final Map<String, String> activityIdToName = {for (var a in validActivities) a.id: a.title};

      // B. Parse Raw Data
      final attendanceList = results[0].docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();

      final allTaskSubmissions = results[2].docs.map((d) => TaskSubmission.fromFirestore(d)).toList();
      final allQuizResults = results[3].docs.map((d) => QuizResultModel.fromFirestore(d)).toList();
      final allRelations = results[4].docs.map((d) => StudentStudyProgramRelation.fromFirestore(d)).toList();

      // 4. Calculate Scores per Student
      List<StudentSubjectReportModel> generatedReports = [];
      int maxTotalModules = 0; // For activity progress denominator

      for (var student in targetStudents) {
        final uid = student.id ?? '';

        // Modal Data
        final Map<String, dynamic> studentDetails = {
          'tasks': <String, double>{},
          'quizzes': <String, List<double>>{},
        };

        // --- ATTENDANCE ---
        int present = 0, absent = 0, late = 0, sick = 0, permission = 0, totalSessions = 0;

        for (var att in attendanceList) {
          if (att.attendanceData != null && att.attendanceData!.containsKey(uid)) {
            totalSessions++;
            final raw = att.attendanceData![uid];
            String status = (raw is Map ? raw['status'] : (raw is String ? raw : 'present')).toString().toLowerCase();

            if (status == 'present')
              present++;
            else if (status == 'late')
              late++;
            else if (status == 'sick')
              sick++;
            else if (status == 'permission')
              permission++;
            else
              absent++;
          }
        }

        // Calculate Attendance Score
        // Logic: Present/Late = 1 point, Sick/Permission = 0.5 (optional logic from other controller), Absent = 0
        // Keeping simple percentage for now based on previous controller logic (Present + Late / Total)
        // Or using reference logic:
        double earnedPoints = 0.0;
        for (var att in attendanceList) {
          if (att.attendanceData != null && att.attendanceData!.containsKey(uid)) {
            final raw = att.attendanceData![uid];
            String status = (raw is Map ? raw['status'] : (raw is String ? raw : 'present')).toString().toLowerCase();
            if (status == 'present' || status == 'late')
              earnedPoints += 1.0;
            else if (status == 'sick' || status == 'permission')
              earnedPoints += 0.5;
          }
        }

        double attScore = totalSessions > 0 ? (earnedPoints / totalSessions) * 100 : 100.0;
        // If no sessions recorded in range, assume 100% or 0%? Reference says 100 if totalSessions == 0.

        // --- TASKS ---
        double totalTaskScore = 0.0;
        int submittedTaskCount = 0;

        // We iterate through AVAILABLE tasks (the denominator)
        for (var taskActivity in availableTaskActivities) {
          // Find submission for this specific task
          final submission = allTaskSubmissions.firstWhereOrNull((s) => s.activityId == taskActivity.id && (s.studentIds ?? []).contains(uid));

          double score = 0.0;
          if (submission != null && submission.grade != null) {
            score = submission.grade!.toDouble();
            submittedTaskCount++;
          }

          studentDetails['tasks'][taskActivity.title] = score;
          totalTaskScore += score;
        }

        double avgTaskGrade = availableTaskActivities.isNotEmpty ? totalTaskScore / availableTaskActivities.length : 100.0; // Default to 100 if no tasks assigned? Or 0? Reference implies 100 if empty, but 0 if assigned and not done.
        // Logic: If assignedTasks.isEmpty ? 100 : (sum / count).
        if (availableTaskActivities.isEmpty) avgTaskGrade = 100.0;

        // --- QUIZZES ---
        double totalQuizScore = 0.0;
        int attemptedQuizCount = 0;

        for (var quizActivity in availableQuizActivities) {
          // Find all results for this quiz & student
          final attempts = allQuizResults.where((r) => r.activityId == quizActivity.id && r.userId == uid && r.status == QuizResultStatus.finish).toList();

          double bestScore = 0.0;
          List<double> attemptScores = [];

          if (attempts.isNotEmpty) {
            attemptedQuizCount++;
            for (var attempt in attempts) {
              double score = attempt.markPercentage ?? 0.0;
              // Safety calc if percentage missing
              if (score == 0.0 && (attempt.maxMark ?? 0) > 0) {
                score = (attempt.totalMark ?? 0) / attempt.maxMark! * 100;
              }
              attemptScores.add(score);
              if (score > bestScore) bestScore = score;
            }
          }

          studentDetails['quizzes'][quizActivity.title] = attemptScores;
          totalQuizScore += bestScore;
        }

        double avgQuizScore = availableQuizActivities.isNotEmpty ? totalQuizScore / availableQuizActivities.length : 100.0;

        // --- PROGRESS (Modules) ---
        // Filter relations for selected programs
        final studentRelations = allRelations.where((r) => r.studentId == uid && validProgramIds.contains(r.studyProgramId)).toList();

        int totalModules = 0;
        int learnedModules = 0;

        for (var rel in studentRelations) {
          totalModules += rel.activityProgress.length;
          learnedModules += rel.activityProgress.where((p) => p.isLearned).length;
        }

        if (totalModules > maxTotalModules) maxTotalModules = totalModules;

        // Note: Progress score usually calculated against *Student's* specific program assignment or *Class* total?
        // Reference logic: calculates percentage based on relation data.
        double progressScore = totalModules > 0 ? (learnedModules / totalModules) * 100 : 0.0;

        // --- FINAL GRADE ---
        double totalWeight = weightAttendance.value + weightTask.value + weightQuiz.value + weightActivity.value;
        if (totalWeight == 0) totalWeight = 100;

        double finalGrade = ((attScore * weightAttendance.value) + (avgTaskGrade * weightTask.value) + (avgQuizScore * weightQuiz.value) + (progressScore * weightActivity.value)) / totalWeight;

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
            tasksAssigned: availableTaskActivities.length,
            tasksSubmitted: submittedTaskCount,
            averageTaskGrade: avgTaskGrade,
            quizzesTaken: attemptedQuizCount,
            averageQuizScore: avgQuizScore,
            totalActivities: totalModules,
            activitiesCompleted: learnedModules,
            progressPercentage: progressScore,
            finalGrade: finalGrade,
            attendanceDateRange: dateRange,
          ),
        );

        detailedStudentData[uid] = studentDetails;
      }

      // Update Total Available Activities (Max across students or logic based on relations)
      totalAvailableActivities.value = maxTotalModules;

      // 5. Calculate Class Averages
      if (generatedReports.isNotEmpty) {
        overallAttAverage.value = generatedReports.map((r) => r.attendancePercentage).reduce((a, b) => a + b) / generatedReports.length;
        overallTaskAverage.value = generatedReports.map((r) => r.averageTaskGrade).reduce((a, b) => a + b) / generatedReports.length;
        overallQuizAverage.value = generatedReports.map((r) => r.averageQuizScore).reduce((a, b) => a + b) / generatedReports.length;
        overallActivityAverage.value = generatedReports.map((r) => r.progressPercentage).reduce((a, b) => a + b) / generatedReports.length;
      }

      generatedReports.sort((a, b) => (a.student.name ?? '').compareTo(b.student.name ?? ''));
      reportList.assignAll(generatedReports);
    } catch (e) {
      debugPrint("Error generating report: $e");
      AppSnackbar.error(context, "An error occurred while generating the report.");
    } finally {
      isLoading.value = false;
    }
  }
}
