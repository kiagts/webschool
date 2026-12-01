import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/report/student_subject_report_model.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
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
  var isGenerating = false.obs;
  var reportList = <StudentSubjectReportModel>[].obs;

  // Data for Filters
  final availableSubjects = <SubjectModel>[].obs;
  final availablePrograms = <StudyProgram>[].obs;

  // Selection State
  final selectedSubject = Rxn<SubjectModel>();
  final selectedPrograms = <StudyProgram>[].obs;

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

  // Struktur Dictionary Super Lengkap untuk modal:
  // 'tasks', 'quizzes', 'marks', 'subject_attendance_logs', 'daily_attendance_logs'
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
  /// Main Super Report Generation Logic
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

    isGenerating.value = true;
    reportList.clear();
    detailedStudentData.clear();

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

      if (targetStudents.isEmpty) {
        isGenerating.value = false;
        return;
      }

      // 2. FETCH ALL DATA PARALLEL
      final Future<QuerySnapshot> attendanceFuture = firestoreRefs.subjectAttendanceRef
          .where('classroom_id', isEqualTo: classroomId)
          .where('subject_id', isEqualTo: subjectId)
          .where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(dateRange.start))
          .where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(dateRange.end))
          .get();

      final Future<QuerySnapshot> activitiesFuture = firestoreRefs.activityRef.where('assignedClassIds', arrayContains: classroomId).get();

      final Future<QuerySnapshot> tasksFuture = firestoreRefs.taskSubmissionsRef.where('classroomId', isEqualTo: classroomId).where('runningYear', isEqualTo: _runningYear).get();

      final Future<QuerySnapshot> quizzesFuture = firestoreRefs.quizResultRef.where('classroomId', isEqualTo: classroomId).where('runningYear', isEqualTo: _runningYear).where('isValidated', isEqualTo: true).get();

      final Future<QuerySnapshot> relationsFuture = firestoreRefs.studentStudyProgramRelationRef.where('classroomId', isEqualTo: classroomId).get();

      final Future<QuerySnapshot> marksFuture = firestoreRefs.studentMarksRef
          .where('classroom_id', isEqualTo: classroomId)
          .where('subject_id', isEqualTo: subjectId)
          .where('running_year', isEqualTo: _runningYear)
          .where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(dateRange.start))
          .where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(dateRange.end))
          .get();

      // Fetch School Daily Attendance
      final Future<QuerySnapshot> dailyAttFuture = firestoreRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(dateRange.start)).where('date', isLessThanOrEqualTo: Timestamp.fromDate(dateRange.end)).get();

      final results = await Future.wait([
        attendanceFuture,
        activitiesFuture,
        tasksFuture,
        quizzesFuture,
        relationsFuture,
        marksFuture,
        dailyAttFuture,
      ]);

      // 3. Process & Filter Data
      final allClassActivities = results[1].docs.map((d) => Activity.fromFirebase(d)).toList();
      final validActivities = allClassActivities.where((a) => validProgramIds.contains(a.studyProgramId)).toList();
      final availableTaskActivities = validActivities.where((a) => a.type == ActivityType.task).toList();
      final availableQuizActivities = validActivities.where((a) => a.type == ActivityType.quiz).toList();

      totalAvailableActivities.value = validActivities.length;
      totalAssignedTasks.value = availableTaskActivities.length;
      totalAssignedQuizzes.value = availableQuizActivities.length;

      final attendanceList = results[0].docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();
      attendanceList.sort((a, b) => (a.dateTime ?? Timestamp.now()).compareTo(b.dateTime ?? Timestamp.now()));

      final allTaskSubmissions = results[2].docs.map((d) => TaskSubmission.fromFirestore(d)).toList();
      final allQuizResults = results[3].docs.map((d) => QuizResultModel.fromFirestore(d)).toList();
      final allRelations = results[4].docs.map((d) => StudentStudyProgramRelation.fromFirestore(d)).toList();
      final allMarks = results[5].docs.map((d) => StudentMarksModel.fromFirestore(d)).toList();

      final dailyAttList = results[6].docs.map((d) => InstitutionAttendanceRecapModel.fromFirestore(d)).toList();
      dailyAttList.sort((a, b) => a.date.compareTo(b.date));

      // 4. GENERATE REPORT PER STUDENT
      List<StudentSubjectReportModel> generatedReports = [];

      for (var student in targetStudents) {
        final uid = student.id ?? '';

        final Map<String, dynamic> studentDetails = {
          'tasks': <String, dynamic>{},
          'quizzes': <String, List<double>>{},
          'marks': <String, String>{},
          'subject_attendance_logs': <String, String>{},
          'daily_attendance_logs': <String, String>{},
        };

        // --- SUBJECT ATTENDANCE ---
        int present = 0, absent = 0, late = 0, sick = 0, permission = 0, totalSessions = 0;
        double earnedPoints = 0.0;

        for (var att in attendanceList) {
          if (att.attendanceData != null && att.attendanceData!.containsKey(uid)) {
            totalSessions++;
            final raw = att.attendanceData![uid];
            String status = (raw is Map ? raw['status'] : (raw is String ? raw : 'present')).toString().toLowerCase();

            String dateLabel = att.dateTime != null ? DateFormat('dd MMM yyyy').format(att.dateTime!.toDate()) : 'Unknown Date';
            studentDetails['subject_attendance_logs'][dateLabel] = status.toTitleCase();

            if (status == 'present') {
              present++;
              earnedPoints += 1.0;
            } else if (status == 'late') {
              late++;
              earnedPoints += 1.0;
            } else if (status == 'sick') {
              sick++;
              earnedPoints += 0.5;
            } else if (status == 'permission') {
              permission++;
              earnedPoints += 0.5;
            } else {
              absent++;
            }
          }
        }
        double attScore = totalSessions > 0 ? (earnedPoints / totalSessions) * 100 : 100.0;

        // --- SCHOOL DAILY ATTENDANCE ---
        for (var daily in dailyAttList) {
          if (daily.attendanceData.containsKey(uid)) {
            final detail = daily.attendanceData[uid]!;
            String dateLabel = DateFormat('dd MMM yyyy').format(daily.date.toDate());
            String statusStr = detail.finalStatus.toTitleCase();
            String timeInfo = "";
            if (detail.checkIn.time != null) {
              timeInfo = " (In: ${DateFormat('HH:mm').format(detail.checkIn.time!.toDate())})";
            }
            studentDetails['daily_attendance_logs'][dateLabel] = "$statusStr$timeInfo";
          }
        }

        // --- TASKS ---
        // Each entry: { 'score': double?, 'maxScore': double, 'status': String }
        // status: 'graded' | 'submitted' | 'not_submitted'
        double totalTaskScore = 0.0;
        int submittedTaskCount = 0;
        int gradedTaskCount = 0;
        for (var taskActivity in availableTaskActivities) {
          final submission = allTaskSubmissions.firstWhereOrNull(
            (s) => s.activityId == taskActivity.id && (s.studentIds ?? []).contains(uid),
          );
          if (submission == null) {
            // Never submitted
            studentDetails['tasks'][taskActivity.title] = {
              'score': null,
              'maxScore': 100.0,
              'status': 'not_submitted',
            };
          } else if (submission.grade != null) {
            // Graded — grade is a 0-100 raw int
            final rawGrade = submission.grade!.toDouble();
            studentDetails['tasks'][taskActivity.title] = {
              'score': rawGrade,
              'maxScore': 100.0,
              'status': 'graded',
            };
            totalTaskScore += rawGrade;
            gradedTaskCount++;
            submittedTaskCount++;
          } else {
            // Submitted but awaiting grade
            studentDetails['tasks'][taskActivity.title] = {
              'score': null,
              'maxScore': 100.0,
              'status': 'submitted',
            };
            submittedTaskCount++;
          }
        }
        // Average only over graded tasks; 0.0 if nothing graded yet
        double avgTaskGrade = gradedTaskCount > 0 ? totalTaskScore / gradedTaskCount : 0.0;

        // --- QUIZZES ---
        double totalQuizScore = 0.0;
        int attemptedQuizCount = 0;
        for (var quizActivity in availableQuizActivities) {
          final attempts = allQuizResults.where((r) => r.activityId == quizActivity.id && r.userId == uid && r.status == QuizResultStatus.finish).toList();
          double bestScore = 0.0;
          List<double> attemptScores = [];

          if (attempts.isNotEmpty) {
            attemptedQuizCount++;
            for (var attempt in attempts) {
              double score = attempt.markPercentage ?? 0.0;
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

        // --- STUDENT MARKS (MANUAL) ---
        for (var mark in allMarks) {
          if (mark.marksData != null && mark.marksData!.containsKey(uid)) {
            final rawScore = mark.marksData![uid]?['score'];
            final note = mark.marksData![uid]?['note'] ?? '';
            String scoreStr = "-";
            if (rawScore != null) {
              scoreStr = "${(rawScore as num).toDouble().toStringAsFixed(1)} / ${mark.maxScore.toStringAsFixed(1)}";
            }
            String titleLabel = "${mark.title} (${DateFormat('dd MMM').format(mark.dateTime!.toDate())})";
            if (note.toString().isNotEmpty) titleLabel += " - Note: $note";
            studentDetails['marks'][titleLabel] = scoreStr;
          }
        }

        // --- PROGRESS ---
        final studentRelations = allRelations.where((r) => r.studentId == uid && validProgramIds.contains(r.studyProgramId)).toList();
        int learnedModules = 0;
        for (var rel in studentRelations) {
          learnedModules += rel.activityProgress.where((p) => p.isLearned).length;
        }
        double progressScore = validActivities.isNotEmpty ? (learnedModules / validActivities.length) * 100 : 0.0;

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
            totalActivities: validActivities.length,
            activitiesCompleted: learnedModules,
            progressPercentage: progressScore,
            finalGrade: finalGrade,
            attendanceDateRange: dateRange,
          ),
        );

        detailedStudentData[uid] = studentDetails;
      }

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
      isGenerating.value = false;
    }
  }
}
