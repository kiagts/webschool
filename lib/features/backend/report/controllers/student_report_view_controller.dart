import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

class SubjectSummaryReportModel {
  final SubjectModel subject;
  final String studyProgramId; // Comma separated IDs of selected programs
  final double finalGrade;
  final double attendancePercentage;
  final double averageTaskGrade;
  final double averageQuizScore;
  final double progressPercentage;

  // UI Metrics
  final int totalSessions;
  final int tasksAssigned;
  final int quizzesAssigned;
  final int activitiesTotal;
  final int activitiesCompleted;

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
    required this.activitiesCompleted,
  });
}

class StudentReportViewController extends GetxController {
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  // --- State ---
  final isLoading = true.obs;
  final isGenerating = false.obs; // For Overlay Loading

  final RxList<SubjectSummaryReportModel> reportCards = <SubjectSummaryReportModel>[].obs;
  final Rxn<DateTimeRange> selectedDateRange = Rxn<DateTimeRange>();

  // Filters
  final RxMap<String, List<StudyProgram>> subjectStudyPrograms = <String, List<StudyProgram>>{}.obs;
  final RxMap<String, Set<String>> selectedProgramIds = <String, Set<String>>{}.obs;

  // Local Cache
  List<SubjectModel> _allSubjects = [];
  List<SubjectAttendanceModel> _allAttendance = [];
  List<QuizResultModel> _allQuizResults = [];
  List<TaskSubmission> _allTaskSubmissions = [];
  List<Activity> _allClassroomActivities = [];
  List<StudentStudyProgramRelation> _allRelations = [];

  String? _classroomId;
  String? _studentId;

  // --- Actions ---

  // Calculate Overall Average across all subjects
  double get overallGrade {
    if (reportCards.isEmpty) return 0.0;
    double sum = reportCards.fold(0.0, (prev, element) => prev + element.finalGrade);
    return sum / reportCards.length;
  }

  void setDateRange(DateTimeRange? range) {
    selectedDateRange.value = range;
    generateOverallReport();
  }

  Future<void> generateOverallReport() async {
    isGenerating.value = true;

    // Simulate a short delay for UX so user sees the loading overlay
    await Future.delayed(const Duration(milliseconds: 800));

    if (_allSubjects.isNotEmpty) {
      final List<SubjectSummaryReportModel> temp = [];
      for (var subject in _allSubjects) {
        temp.add(_calculateSingleSubject(subject));
      }
      reportCards.value = temp;
      reportCards.refresh();
    }

    isGenerating.value = false;
  }

  void toggleStudyProgram(String subjectId, String programId) {
    if (!selectedProgramIds.containsKey(subjectId)) return;

    final currentSet = selectedProgramIds[subjectId]!;
    final newSet = Set<String>.from(currentSet);

    if (newSet.contains(programId)) {
      newSet.remove(programId);
    } else {
      newSet.add(programId);
    }

    selectedProgramIds[subjectId] = newSet;
    _recalculateSubjectReport(subjectId);
  }

  Future<void> fetchStudentReport(String classroomId, String studentId) async {
    isLoading.value = true;
    _classroomId = classroomId;
    _studentId = studentId;

    try {
      final runningYear = Get.find<InstitutionSettingController>().schoolSetting.value?.runningYear ?? '2025-2026';

      // 1. Fetch Subjects
      final assignmentSnap = await dbRefs.teachingAssignmentRef.where('classroom_id', isEqualTo: classroomId).where('running_year', isEqualTo: runningYear).get();

      final Set<String> subjectIds = {};
      for (var doc in assignmentSnap.docs) {
        TeachingAssignmentModel ta = TeachingAssignmentModel.fromFirestore(doc);
        if ((ta.subjectId ?? '').isNotEmpty) {
          subjectIds.add(ta.subjectId as String);
        }
      }

      if (subjectIds.isEmpty) {
        reportCards.clear();
        isLoading.value = false;
        return;
      }

      // 2. Parallel Fetch
      await Future.wait([
        _fetchSubjects(subjectIds.toList()),
        _fetchStudyPrograms(subjectIds.toList()),
        _fetchClassroomActivities(classroomId),
        _fetchRawData(studentId, runningYear),
      ]);

      // 3. Initialize Filters
      _initializeFilters();

      // 4. Calculate Initial Report
      // We don't need overlay here since we have the main isLoading
      if (_allSubjects.isNotEmpty) {
        final List<SubjectSummaryReportModel> temp = [];
        for (var subject in _allSubjects) {
          temp.add(_calculateSingleSubject(subject));
        }
        reportCards.value = temp;
      }
    } catch (e) {
      debugPrint("Error fetching student report: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // ... (Keep _fetchSubjects, _fetchStudyPrograms, _fetchClassroomActivities, _fetchRawData, _initializeFilters as they were) ...
  Future<void> _fetchSubjects(List<String> ids) async {
    _allSubjects = await FirebaseService.getItemsByListId<SubjectModel>(collectionRef: dbRefs.subjectRef, listIds: ids, fromFirestore: SubjectModel.fromFirestore);
  }

  Future<void> _fetchStudyPrograms(List<String> subjectIds) async {
    subjectStudyPrograms.clear();
    final programs = await FirebaseService.getItemsByListId<StudyProgram>(collectionRef: dbRefs.studyProgramRef, listIds: subjectIds, field: 'subjectId', fromFirestore: StudyProgram.fromFirestore);
    for (var p in programs) {
      if (!subjectStudyPrograms.containsKey(p.subjectId)) subjectStudyPrograms[p.subjectId] = [];
      subjectStudyPrograms[p.subjectId]!.add(p);
    }
  }

  Future<void> _fetchClassroomActivities(String classroomId) async {
    final snapshot = await dbRefs.activityRef.where('assignedClassIds', arrayContains: classroomId).where('type', whereIn: ['quiz', 'task']).get();
    _allClassroomActivities = snapshot.docs.map((doc) => Activity.fromFirebase(doc)).toList();
  }

  Future<void> _fetchRawData(String studentId, String runningYear) async {
    final attSnap = await dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: _classroomId).where('running_year', isEqualTo: runningYear).get();
    _allAttendance = attSnap.docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();
    final quizSnap = await dbRefs.quizResultRef.where('userId', isEqualTo: studentId).where('runningYear', isEqualTo: runningYear).get();
    _allQuizResults = quizSnap.docs.map((d) => QuizResultModel.fromFirestore(d)).toList();
    final taskSnap = await dbRefs.taskSubmissionsRef.where('studentIds', arrayContains: studentId).where('runningYear', isEqualTo: runningYear).where('status', isEqualTo: 'accepted').get();
    _allTaskSubmissions = taskSnap.docs.map((d) => TaskSubmission.fromFirestore(d)).toList();
    final relSnap = await dbRefs.studentStudyProgramRelationRef.where('studentId', isEqualTo: studentId).get();
    _allRelations = relSnap.docs.map((d) => StudentStudyProgramRelation.fromFirestore(d)).toList();
  }

  void _initializeFilters() {
    selectedProgramIds.clear();
    for (var subject in _allSubjects) {
      final programs = subjectStudyPrograms[subject.id] ?? [];
      selectedProgramIds[subject.id!] = programs.map((p) => p.id).toSet();
    }
  }

  void _recalculateSubjectReport(String subjectId) {
    final subject = _allSubjects.firstWhereOrNull((s) => s.id == subjectId);
    if (subject == null) return;
    final updatedReport = _calculateSingleSubject(subject);
    final index = reportCards.indexWhere((r) => r.subject.id == subject.id);
    if (index != -1)
      reportCards[index] = updatedReport;
    else
      reportCards.add(updatedReport);
    reportCards.refresh();
  }

  SubjectSummaryReportModel _calculateSingleSubject(SubjectModel subject) {
    // ... (Same calculation logic as previous correct version) ...
    // Copying the robust calculation logic from previous response:
    final range = selectedDateRange.value;
    final validProgramIds = selectedProgramIds[subject.id] ?? {};

    bool isDateInRange(DateTime? date) {
      if (range == null || date == null) return true;
      final start = range.start;
      final end = range.end.add(const Duration(days: 1)).subtract(const Duration(seconds: 1));
      return date.isAfter(start.subtract(const Duration(seconds: 1))) && date.isBefore(end);
    }

    final validActivities = _allClassroomActivities.where((a) => validProgramIds.contains(a.studyProgramId));
    final validActivityIds = validActivities.map((a) => a.id).toSet();
    final assignedQuizzes = validActivities.where((a) => a.type == ActivityType.quiz).toList();
    final assignedTasks = validActivities.where((a) => a.type == ActivityType.task).toList();

    // Attendance
    final subjectAttendance = _allAttendance.where((a) => a.subjectId == subject.id && isDateInRange(a.dateTime?.toDate())).toList();
    int totalSessions = 0;
    double earnedPoints = 0.0;
    for (var att in subjectAttendance) {
      if (att.attendanceData != null && att.attendanceData!.containsKey(_studentId)) {
        totalSessions++;
        final raw = att.attendanceData![_studentId];
        final status = (raw is Map ? raw['status'] : (raw is String ? raw : 'present')).toString().toLowerCase();
        if (status == 'present')
          earnedPoints += 1.0;
        else if (status == 'sick' || status == 'permission')
          earnedPoints += 0.5;
      }
    }
    double attendanceScore = totalSessions == 0 ? 100.0 : (earnedPoints / totalSessions) * 100;

    // Quiz
    double totalQuizScore = 0.0;
    if (assignedQuizzes.isNotEmpty) {
      final Map<String, double> bestScores = {};
      for (var res in _allQuizResults) {
        if (validActivityIds.contains(res.activityId)) {
          double score = res.markPercentage ?? 0.0;
          if (score == 0.0 && (res.maxMark ?? 0) > 0) score = (res.totalMark ?? 0) / res.maxMark! * 100;
          if (!bestScores.containsKey(res.activityId) || score > bestScores[res.activityId]!) bestScores[res.activityId] = score;
        }
      }
      totalQuizScore = bestScores.values.fold(0.0, (sum, val) => sum + val);
    }
    double quizScore = assignedQuizzes.isEmpty ? 100.0 : (totalQuizScore / assignedQuizzes.length);

    // Task
    double totalTaskScore = 0.0;
    if (assignedTasks.isNotEmpty) {
      final Map<String, double> taskScores = {};
      for (var sub in _allTaskSubmissions) {
        if (validActivityIds.contains(sub.activityId)) {
          double score = (sub.grade ?? 0).toDouble();
          taskScores[sub.activityId] = score;
        }
      }
      totalTaskScore = taskScores.values.fold(0.0, (sum, val) => sum + val);
    }
    double taskScore = assignedTasks.isEmpty ? 100.0 : (totalTaskScore / assignedTasks.length);

    // Progress
    int totalModules = 0;
    int learnedModules = 0;
    final relevantRelations = _allRelations.where((r) => validProgramIds.contains(r.studyProgramId));
    for (var rel in relevantRelations) {
      totalModules += rel.activityProgress.length;
      learnedModules += rel.activityProgress.where((p) => p.isLearned).length;
    }
    double progressScore = totalModules == 0 ? 0.0 : (learnedModules / totalModules) * 100;

    double finalGrade = (attendanceScore + quizScore + taskScore + progressScore) / 4;

    return SubjectSummaryReportModel(
      subject: subject,
      studyProgramId: validProgramIds.join(','),
      finalGrade: finalGrade,
      attendancePercentage: attendanceScore,
      averageTaskGrade: taskScore,
      averageQuizScore: quizScore,
      progressPercentage: progressScore,
      totalSessions: totalSessions,
      tasksAssigned: assignedTasks.length,
      quizzesAssigned: assignedQuizzes.length,
      activitiesTotal: totalModules,
      activitiesCompleted: learnedModules,
    );
  }
}
