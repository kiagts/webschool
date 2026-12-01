import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

// ---------------------------------------------------------------------------
// Model: one card per subject
// ---------------------------------------------------------------------------
class SubjectSummaryReportModel {
  final SubjectModel subject;
  final String studyProgramId;
  final double finalGrade;
  final double attendancePercentage;
  final double averageTaskGrade;
  final double averageQuizScore;
  final double progressPercentage;
  final double marksAverage; // Rata-rata nilai (marks) per mapel
  final double dailyAttendancePercentage; // Dibiarkan 0.0 (Dipindah ke metrik global di UI)

  final int totalSessions;
  final int tasksAssigned;
  final int tasksGraded;
  final int quizzesAssigned;
  final int activitiesTotal;
  final int activitiesCompleted;

  final Map<String, Map<String, dynamic>> taskDetails;
  final Map<String, List<double>> quizDetails;
  final Map<String, String> marksDetails; // Data detail nilai guru
  final Map<String, String> attendanceLogs;

  SubjectSummaryReportModel({
    required this.subject,
    required this.studyProgramId,
    required this.finalGrade,
    required this.attendancePercentage,
    required this.averageTaskGrade,
    required this.averageQuizScore,
    required this.progressPercentage,
    this.marksAverage = 0.0,
    this.dailyAttendancePercentage = 0.0,
    required this.totalSessions,
    required this.tasksAssigned,
    required this.tasksGraded,
    required this.quizzesAssigned,
    required this.activitiesTotal,
    required this.activitiesCompleted,
    this.taskDetails = const {},
    this.quizDetails = const {},
    this.marksDetails = const {},
    this.attendanceLogs = const {},
  });
}

// ---------------------------------------------------------------------------
// Controller
// ---------------------------------------------------------------------------
class StudentReportViewController extends GetxController {
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  // --- State ---
  final isLoading = true.obs;
  final isGenerating = false.obs;

  final RxList<SubjectSummaryReportModel> reportCards = <SubjectSummaryReportModel>[].obs;
  final Rxn<DateTimeRange> selectedDateRange = Rxn<DateTimeRange>();

  // Metrik Global (Ditampilkan Paling Atas di UI)
  final RxDouble overallDailyAttendance = 0.0.obs;

  // Per-subject study-program filter
  final RxMap<String, List<StudyProgram>> subjectStudyPrograms = <String, List<StudyProgram>>{}.obs;
  final RxMap<String, Set<String>> selectedProgramIds = <String, Set<String>>{}.obs;

  // Local raw-data cache
  List<SubjectModel> _allSubjects = [];
  List<SubjectAttendanceModel> _allAttendance = [];
  List<QuizResultModel> _allQuizResults = [];
  List<TaskSubmission> _allTaskSubmissions = [];
  List<Activity> _allClassroomActivities = [];
  List<StudentStudyProgramRelation> _allRelations = [];
  List<StudentMarksModel> _allMarks = [];
  List<InstitutionAttendanceRecapModel> _allDailyAtt = [];

  String? _classroomId;
  String? _studentId;

  double get overallGrade {
    if (reportCards.isEmpty) return 0.0;
    return reportCards.fold(0.0, (s, r) => s + r.finalGrade) / reportCards.length;
  }

  void setDateRange(DateTimeRange? range) {
    selectedDateRange.value = range;
    generateOverallReport();
  }

  Future<void> generateOverallReport() async {
    isGenerating.value = true;
    await Future.delayed(const Duration(milliseconds: 600));

    // Update Global Daily Attendance
    final range = selectedDateRange.value;
    bool inRange(DateTime? date) {
      if (range == null || date == null) return true;
      final end = range.end.add(const Duration(days: 1)).subtract(const Duration(seconds: 1));
      return !date.isBefore(range.start) && !date.isAfter(end);
    }

    int presentDaily = 0;
    int totalDaily = 0;
    for (final daily in _allDailyAtt) {
      if (inRange(daily.date.toDate()) && daily.attendanceData.containsKey(_studentId)) {
        totalDaily++;
        final detail = daily.attendanceData[_studentId!]!;
        final status = detail.finalStatus.toLowerCase();
        if (status.contains('present') || status.contains('late')) {
          presentDaily++;
        }
      }
    }
    overallDailyAttendance.value = totalDaily > 0 ? (presentDaily / totalDaily) * 100 : 0.0;

    if (_allSubjects.isNotEmpty) {
      reportCards.value = _allSubjects.map(_calculateSingleSubject).toList();
      reportCards.refresh();
    }
    isGenerating.value = false;
  }

  void toggleStudyProgram(String subjectId, String programId) {
    if (!selectedProgramIds.containsKey(subjectId)) return;
    final current = Set<String>.from(selectedProgramIds[subjectId]!);
    current.contains(programId) ? current.remove(programId) : current.add(programId);
    selectedProgramIds[subjectId] = current;
    _recalcSubject(subjectId);
  }

  Future<void> fetchStudentReport(String classroomId, String studentId) async {
    isLoading.value = true;
    _classroomId = classroomId;
    _studentId = studentId;

    reportCards.clear();
    _allSubjects = [];
    _allAttendance = [];
    _allQuizResults = [];
    _allTaskSubmissions = [];
    _allClassroomActivities = [];
    _allRelations = [];
    _allMarks = [];
    _allDailyAtt = [];

    try {
      final runningYear = Get.find<InstitutionSettingController>().schoolSetting.value?.runningYear ?? '${DateTime.now().year}-${DateTime.now().year + 1}';

      final assignSnap = await dbRefs.teachingAssignmentRef.where('classroom_id', isEqualTo: classroomId).where('running_year', isEqualTo: runningYear).get();

      final Set<String> subjectIds = {};
      for (final doc in assignSnap.docs) {
        final ta = TeachingAssignmentModel.fromFirestore(doc);
        if ((ta.subjectId ?? '').isNotEmpty) subjectIds.add(ta.subjectId!);
      }

      if (subjectIds.isEmpty) {
        isLoading.value = false;
        return;
      }

      await Future.wait([
        _fetchSubjects(subjectIds.toList()),
        _fetchStudyPrograms(subjectIds.toList()),
        _fetchActivities(classroomId),
        _fetchRawData(studentId, runningYear),
      ]);

      _initFilters();
      generateOverallReport(); // Panggil logic untuk hitung sekaligus update nilai overall
    } catch (e) {
      debugPrint('[StudentReportView] fetchStudentReport error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchSubjects(List<String> ids) async {
    _allSubjects = await FirebaseService.getItemsByListId<SubjectModel>(
      collectionRef: dbRefs.subjectRef,
      listIds: ids,
      fromFirestore: SubjectModel.fromFirestore,
    );
  }

  Future<void> _fetchStudyPrograms(List<String> subjectIds) async {
    subjectStudyPrograms.clear();
    final programs = await FirebaseService.getItemsByListId<StudyProgram>(
      collectionRef: dbRefs.studyProgramRef,
      listIds: subjectIds,
      field: 'subjectId',
      fromFirestore: StudyProgram.fromFirestore,
    );
    for (final p in programs) {
      subjectStudyPrograms.putIfAbsent(p.subjectId!, () => []).add(p);
    }
  }

  Future<void> _fetchActivities(String classroomId) async {
    final snap = await dbRefs.activityRef.where('assignedClassIds', arrayContains: classroomId).where('type', whereIn: ['quiz', 'task']).get();
    _allClassroomActivities = snap.docs.map((d) => Activity.fromFirebase(d)).toList();
  }

  Future<void> _fetchRawData(String studentId, String runningYear) async {
    final attSnap = await dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: _classroomId).where('running_year', isEqualTo: runningYear).get();
    _allAttendance = attSnap.docs.map((d) => SubjectAttendanceModel.fromFirestore(d)).toList();

    final quizSnap = await dbRefs.quizResultRef.where('userId', isEqualTo: studentId).where('runningYear', isEqualTo: runningYear).where('isValidated', isEqualTo: true).get();
    _allQuizResults = quizSnap.docs.map((d) => QuizResultModel.fromFirestore(d)).toList();

    final taskSnap = await dbRefs.taskSubmissionsRef.where('studentIds', arrayContains: studentId).where('runningYear', isEqualTo: runningYear).get();
    _allTaskSubmissions = taskSnap.docs.map((d) => TaskSubmission.fromFirestore(d)).toList();

    final relSnap = await dbRefs.studentStudyProgramRelationRef.where('studentId', isEqualTo: studentId).get();
    _allRelations = relSnap.docs.map((d) => StudentStudyProgramRelation.fromFirestore(d)).toList();

    // Fetch Marks
    final marksSnap = await dbRefs.studentMarksRef.where('classroom_id', isEqualTo: _classroomId).where('running_year', isEqualTo: runningYear).get();
    _allMarks = marksSnap.docs.map((d) => StudentMarksModel.fromFirestore(d)).toList();

    // Fetch Daily Attendance
    final dailySnap = await dbRefs.institutionAttendanceRecapRef
        .orderBy('date', descending: true)
        .limit(365) // batasi 1 tahun terakhir untuk amannya
        .get();
    _allDailyAtt = dailySnap.docs.map((d) => InstitutionAttendanceRecapModel.fromFirestore(d)).toList();
  }

  void _initFilters() {
    selectedProgramIds.clear();
    for (final subject in _allSubjects) {
      final programs = subjectStudyPrograms[subject.id] ?? [];
      selectedProgramIds[subject.id!] = programs.map((p) => p.id!).toSet();
    }
  }

  void _recalcSubject(String subjectId) {
    final subject = _allSubjects.firstWhereOrNull((s) => s.id == subjectId);
    if (subject == null) return;
    final updated = _calculateSingleSubject(subject);
    final idx = reportCards.indexWhere((r) => r.subject.id == subjectId);
    if (idx != -1)
      reportCards[idx] = updated;
    else
      reportCards.add(updated);
    reportCards.refresh();
  }

  SubjectSummaryReportModel _calculateSingleSubject(SubjectModel subject) {
    final range = selectedDateRange.value;
    final validProgramIds = selectedProgramIds[subject.id] ?? {};

    bool inRange(DateTime? date) {
      if (range == null || date == null) return true;
      final end = range.end.add(const Duration(days: 1)).subtract(const Duration(seconds: 1));
      return !date.isBefore(range.start) && !date.isAfter(end);
    }

    final validActivities = _allClassroomActivities.where((a) => validProgramIds.contains(a.studyProgramId)).toList();
    final validActivityIds = validActivities.map((a) => a.id).toSet();
    final assignedQuizzes = validActivities.where((a) => a.type == ActivityType.quiz).toList();
    final assignedTasks = validActivities.where((a) => a.type == ActivityType.task).toList();

    // ------------------------------------------------------------------
    // ATTENDANCE
    // ------------------------------------------------------------------
    final subjectAtt = _allAttendance.where((a) => a.subjectId == subject.id && inRange(a.dateTime?.toDate()) && (a.attendanceData?.containsKey(_studentId) ?? false)).toList();
    int totalSessions = 0;
    double earnedPoints = 0.0;
    final Map<String, String> attendanceLogs = {};

    for (final att in subjectAtt) {
      totalSessions++;
      final raw = att.attendanceData![_studentId];
      final status = (raw is Map ? raw['status'] : (raw is String ? raw : 'present')).toString().toLowerCase();
      if (status == 'present' || status == 'late') {
        earnedPoints += 1.0;
      } else if (status == 'sick' || status == 'permission') {
        earnedPoints += 0.5;
      }
      final dateLabel = att.dateTime != null ? DateFormat('d MMM yyyy').format(att.dateTime!.toDate()) : '—';
      attendanceLogs['$dateLabel — ${subject.name ?? ''}'] = status;
    }
    final attendanceScore = totalSessions == 0 ? 0.0 : (earnedPoints / totalSessions) * 100;

    // ------------------------------------------------------------------
    // QUIZ
    // ------------------------------------------------------------------
    final Map<String, double> bestQuizScores = {};
    final Map<String, List<double>> quizAttemptMap = {};

    for (final res in _allQuizResults) {
      if (!validActivityIds.contains(res.activityId)) continue;
      if (res.status != QuizResultStatus.finish) continue;
      double score = res.markPercentage ?? 0.0;
      if (score == 0.0 && (res.maxMark ?? 0) > 0) {
        score = (res.totalMark ?? 0) / res.maxMark! * 100;
      }
      if (!bestQuizScores.containsKey(res.activityId) || score > bestQuizScores[res.activityId]!) {
        bestQuizScores[res.activityId] = score;
      }
      quizAttemptMap.putIfAbsent(res.activityId, () => []).add(score);
    }
    final quizScore = assignedQuizzes.isEmpty ? 0.0 : bestQuizScores.values.fold(0.0, (s, v) => s + v) / assignedQuizzes.length;

    final Map<String, List<double>> quizDetails = {};
    for (final quiz in assignedQuizzes) {
      final attempts = quizAttemptMap[quiz.id] ?? [];
      quizDetails[quiz.title ?? quiz.id ?? '—'] = attempts;
    }

    // ------------------------------------------------------------------
    // TASK
    // ------------------------------------------------------------------
    double totalTaskScore = 0.0;
    int gradedTaskCount = 0;
    int submittedTaskCount = 0;
    final Map<String, Map<String, dynamic>> taskDetails = {};

    for (final taskActivity in assignedTasks) {
      final sub = _allTaskSubmissions.firstWhereOrNull((s) => s.activityId == taskActivity.id);
      final title = taskActivity.title ?? taskActivity.id ?? '—';
      if (sub == null) {
        taskDetails[title] = {'status': 'not_submitted', 'score': null};
        continue;
      }
      submittedTaskCount++;
      if (sub.grade != null) {
        final gradeVal = sub.grade!.toDouble();
        totalTaskScore += gradeVal;
        gradedTaskCount++;
        taskDetails[title] = {'status': 'graded', 'score': gradeVal};
      } else {
        taskDetails[title] = {'status': 'submitted', 'score': null};
      }
    }
    final taskScore = gradedTaskCount > 0 ? totalTaskScore / gradedTaskCount : 0.0;

    // ------------------------------------------------------------------
    // PROGRESS
    // ------------------------------------------------------------------
    int totalModules = 0;
    int learnedModules = 0;
    for (final rel in _allRelations.where((r) => validProgramIds.contains(r.studyProgramId))) {
      totalModules += rel.activityProgress.length;
      learnedModules += rel.activityProgress.where((p) => p.isLearned).length;
    }
    final progressScore = totalModules == 0 ? 0.0 : (learnedModules / totalModules) * 100;

    // ------------------------------------------------------------------
    // TEACHER MARKS
    // ------------------------------------------------------------------
    double totalMarksPercent = 0.0;
    int validMarksCount = 0;
    final Map<String, String> marksDetails = {};

    for (final mark in _allMarks) {
      if (mark.subjectId != subject.id) continue;
      if (!inRange(mark.dateTime?.toDate())) continue;
      if (mark.marksData == null || !mark.marksData!.containsKey(_studentId)) continue;

      final rawScore = mark.marksData![_studentId]?['score'];
      final note = mark.marksData![_studentId]?['note'] ?? '';
      String scoreStr = "-";

      if (rawScore != null) {
        double s = (rawScore as num).toDouble();
        double max = mark.maxScore > 0 ? mark.maxScore.toDouble() : 100.0;
        totalMarksPercent += (s / max) * 100;
        validMarksCount++;
        scoreStr = "${s.toStringAsFixed(1)} / ${max.toStringAsFixed(1)}";
      }

      String titleLabel = "${mark.title} (${DateFormat('dd MMM').format(mark.dateTime!.toDate())})";
      if (note.toString().isNotEmpty) titleLabel += " - Note: $note";
      marksDetails[titleLabel] = scoreStr;
    }

    final double marksAverage = validMarksCount > 0 ? totalMarksPercent / validMarksCount : 0.0;

    // ------------------------------------------------------------------
    // FINAL GRADE
    // ------------------------------------------------------------------
    final finalGrade = (attendanceScore + quizScore + taskScore + progressScore) / 4;

    return SubjectSummaryReportModel(
      subject: subject,
      studyProgramId: validProgramIds.join(','),
      finalGrade: finalGrade,
      attendancePercentage: attendanceScore,
      averageTaskGrade: taskScore,
      averageQuizScore: quizScore,
      progressPercentage: progressScore,
      marksAverage: marksAverage,
      dailyAttendancePercentage: 0.0, // Tetap 0 karena global state yg ditampilkan
      totalSessions: totalSessions,
      tasksAssigned: assignedTasks.length,
      tasksGraded: gradedTaskCount,
      quizzesAssigned: assignedQuizzes.length,
      activitiesTotal: totalModules,
      activitiesCompleted: learnedModules,
      taskDetails: taskDetails,
      quizDetails: quizDetails,
      marksDetails: marksDetails,
      attendanceLogs: attendanceLogs,
    );
  }
}
