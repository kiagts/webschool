// parent_dashboard_controller.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

enum ScheduleStatus { passed, inProgress, upcoming }

enum ActivityDueStatus { passed, nearDue, dueToday, upcoming }

enum StudentSubmissionStatus { pending, submitted, graded, unknown }

class StudentScheduleSlotData {
  final String id;
  final String subjectName;
  final String classroomName;
  final TimeRange timeRange;
  final ScheduleStatus status;
  final int slotNumber;
  final bool isAttendanceTaken;
  final String? attendanceStatus;

  StudentScheduleSlotData({
    required this.id,
    required this.subjectName,
    required this.classroomName,
    required this.timeRange,
    required this.status,
    required this.slotNumber,
    required this.isAttendanceTaken,
    this.attendanceStatus,
  });
}

class StudentActivityInsight {
  final String id;
  final String activityId;
  final String title;
  final ActivityType type;
  final String classroomId;
  final String studyProgramId;
  final DateTime dueDate;
  final ActivityDueStatus status;

  // Lazy Loaded Fields
  final RxString subjectName;
  final RxString studyProgramName;
  final Rx<StudentSubmissionStatus> submissionStatus;

  StudentActivityInsight({
    required this.id,
    required this.activityId,
    required this.title,
    required this.type,
    required this.classroomId,
    required this.studyProgramId,
    required this.dueDate,
    required this.status,
    String? initialSubject,
    String? initialProgram,
    StudentSubmissionStatus? initialStatus,
  }) : subjectName = (initialSubject ?? 'Loading...').obs,
       studyProgramName = (initialProgram ?? '...').obs,
       submissionStatus = (initialStatus ?? StudentSubmissionStatus.unknown).obs;

  bool get isStatusLoaded => submissionStatus.value != StudentSubmissionStatus.unknown;
}

class DailyAttendanceEvent {
  final String subjectName;
  final String status;
  final Color color;

  final String slotInfo;
  final String timeRangeString;
  final String? studentNote;
  final String? classNote;

  DailyAttendanceEvent({
    required this.subjectName,
    required this.status,
    required this.color,
    required this.slotInfo,
    required this.timeRangeString,
    this.studentNote,
    this.classNote,
  });
}

class ActivityDetailResult {
  final String statusText;
  final Color statusColor;
  final String? scoreText;
  final String? feedback;

  ActivityDetailResult({
    required this.statusText,
    required this.statusColor,
    this.scoreText,
    this.feedback,
  });
}

class ParentDashboardController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  InstitutionSettingController? get institutionSettingController {
    if (Get.isRegistered<InstitutionSettingController>()) {
      return Get.find<InstitutionSettingController>();
    }
    return null;
  }

  // --- Parent Specific State ---
  final isLoadingChildren = true.obs;
  final RxList<UserModel> myChildren = <UserModel>[].obs;
  final Rxn<UserModel> selectedChild = Rxn<UserModel>();

  // --- Dashboard State ---
  final isLoadingDashboard = true.obs;
  final updatingDate = false.obs;
  final selectedDate = DateTime.now().obs;

  // Data Lists
  final RxList<StudentScheduleSlotData> scheduleSlots = <StudentScheduleSlotData>[].obs;
  final RxList<StudentActivityInsight> activeActivities = <StudentActivityInsight>[].obs;
  final RxList<DayConfig> _dayConfigs = <DayConfig>[].obs;

  // Caches
  final Map<String, String> _subjectNameMap = {};
  StudentAdmissionModel? _currentAdmission;
  String? _cachedClassroomName;

  // Stats
  final totalClassesSelectedDay = 0.obs;
  final pendingClassesSelectedDay = 0.obs;
  final pendingTasks = 0.obs;
  final pendingQuizzes = 0.obs;

  final performanceMetrics = <String, double>{
    'Attendance': 0.0,
    'Quiz': 0.0,
    'Task': 0.0,
  }.obs;

  // --- Weekly Attendance State ---
  final selectedWeekStart = _getStartOfWeek(DateTime.now()).obs;
  final weeklyAttendanceEvents = <DateTime, List<DailyAttendanceEvent>>{}.obs;
  final isLoadingAttendanceLog = false.obs;

  // --- Monthly Institution Attendance State ---
  final selectedInstitutionAttendanceMonth = DateTime.now().obs;
  final monthlyInstitutionAttendanceTrend = <int, Map<String, double>>{}.obs;
  final isLoadingInstitutionAttendance = false.obs;

  static DateTime _getStartOfWeek(DateTime date) {
    return date.subtract(Duration(days: date.weekday - 1));
  }

  String get _selectedDayName => DateFormat('EEEE', 'en_US').format(selectedDate.value);
  String get _currentClassroomId => _currentAdmission?.classroomId ?? '';

  @override
  void onInit() {
    super.onInit();
    _fetchMyChildren();
  }

  Future<void> _fetchMyChildren() async {
    isLoadingChildren.value = true;
    final parentId = userController.userData.value?.id;
    if (parentId == null) {
      isLoadingChildren.value = false;
      return;
    }

    try {
      final relationSnapshot = await dbRefs.studentParentRef.where('parent_id', isEqualTo: parentId).get();
      final relations = relationSnapshot.docs.map((doc) => StudentParentModel.fromFirestore(doc)).toList();
      final studentIds = relations.map((r) => r.studentId).where((id) => id != null && id.isNotEmpty).toList();

      if (studentIds.isNotEmpty) {
        final students = await FirebaseService.getItemsByListId<UserModel>(
          collectionRef: dbRefs.userRef,
          listIds: studentIds,
          fromFirestore: UserModel.fromFirestore,
        );

        myChildren.value = students;

        if (myChildren.isNotEmpty && selectedChild.value == null) {
          selectedChild.value = myChildren.first;
          fetchDashboardData();
        }
      }
    } catch (e) {
      debugPrint("Error fetching children: $e");
    } finally {
      isLoadingChildren.value = false;
    }
  }

  void selectChild(UserModel child) {
    if (selectedChild.value?.id != child.id) {
      selectedChild.value = child;
      fetchDashboardData();
    }
  }

  void updateSelectedDate(DateTime date) async {
    updatingDate.value = true;
    final newDateOnly = DateTime(date.year, date.month, date.day);
    final currentSelectedDateOnly = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);

    if (newDateOnly != currentSelectedDateOnly) {
      selectedDate.value = date;
      try {
        final runningYear = institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';
        if (_currentAdmission != null) {
          await _fetchScheduleAndSlots(runningYear, _currentClassroomId);
        }
      } catch (e) {
        debugPrint("Error updating Slots: $e");
      } finally {
        updatingDate.value = false;
      }
    }
  }

  void changeAttendanceWeek(int weeksToAdd) {
    selectedWeekStart.value = selectedWeekStart.value.add(Duration(days: 7 * weeksToAdd));
    _fetchWeeklyAttendanceLog();
  }

  Future<void> fetchDashboardData() async {
    isLoadingDashboard.value = true;
    final runningYear = institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';
    final studentId = selectedChild.value?.id;

    if (studentId == null) {
      isLoadingDashboard.value = false;
      return;
    }

    scheduleSlots.clear();
    activeActivities.clear();
    weeklyAttendanceEvents.clear();
    performanceMetrics.value = {'Attendance': 0.0, 'Quiz': 0.0, 'Task': 0.0};
    _cachedClassroomName = null;

    try {
      await _fetchStudentAdmission(runningYear, studentId);

      if (_currentAdmission != null) {
        await _fetchClassroomInfo(_currentAdmission!.classroomId);
        await _fetchClassSubjects(runningYear, _currentClassroomId);

        await _ensureDayConfigs(runningYear);

        await Future.wait([
          _fetchScheduleAndSlots(runningYear, _currentClassroomId),
          _fetchActiveQuizzesAndTasks(runningYear, studentId, _currentClassroomId),
          _fetchPerformanceStats(runningYear, _currentClassroomId, studentId),
          _fetchWeeklyAttendanceLog(),
          _fetchMonthlyInstitutionAttendance(),
        ]);
      }
    } catch (e) {
      debugPrint("Error loading dashboard: $e");
    } finally {
      isLoadingDashboard.value = false;
    }
  }

  Future<void> _fetchStudentAdmission(String runningYear, String studentId) async {
    final snapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: studentId).where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').limit(1).get();

    if (snapshot.docs.isNotEmpty) {
      _currentAdmission = StudentAdmissionModel.fromFirestore(snapshot.docs.first);
    } else {
      _currentAdmission = null;
    }
  }

  Future<void> _fetchClassroomInfo(String? classroomId) async {
    if (classroomId == null) return;
    try {
      final doc = await dbRefs.classroomRef.doc(classroomId).get();
      if (doc.exists) {
        final room = ClassroomModel.fromFirestore(doc);
        _cachedClassroomName = room.name;
      }
    } catch (_) {}
  }

  Future<void> _fetchClassSubjects(String runningYear, String classroomId) async {
    _subjectNameMap.clear();
    final assignmentSnapshot = await dbRefs.teachingAssignmentRef.where('classroom_id', isEqualTo: classroomId).where('running_year', isEqualTo: runningYear).get();

    final uniqueSubjectIds = <String>{};
    for (var doc in assignmentSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final subjectId = data['subject_id'] as String?;
      if (subjectId != null) uniqueSubjectIds.add(subjectId);
    }

    if (uniqueSubjectIds.isNotEmpty) {
      final subjects = await FirebaseService.getItemsByListId<SubjectModel>(
        collectionRef: dbRefs.subjectRef,
        listIds: uniqueSubjectIds.toList(),
        fromFirestore: SubjectModel.fromFirestore,
      );
      for (var s in subjects) {
        _subjectNameMap[s.id ?? 'xxx'] = s.name ?? '';
      }
    }
  }

  Future<void> _ensureDayConfigs(String runningYear) async {
    if (_dayConfigs.isNotEmpty) return;

    final days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    DocumentSnapshot settingsDoc = await dbRefs.scheduleRef.doc(runningYear).get();

    if (settingsDoc.exists) {
      final data = settingsDoc.data() as Map<String, dynamic>?;
      if (data != null && data.containsKey('dayConfigs')) {
        final List<dynamic> configData = data['dayConfigs'];
        _dayConfigs.value = configData.map((json) => DayConfig.fromJson(json)).toList();
      }
    }
    if (_dayConfigs.isEmpty) {
      _dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
    }
    for (var config in _dayConfigs) {
      config.ensureTimeRanges();
    }
  }

  Future<void> _fetchScheduleAndSlots(String runningYear, String classroomId) async {
    scheduleSlots.clear();

    try {
      await _ensureDayConfigs(runningYear);

      final snapshot = await dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: _selectedDayName).where('classroomId', isEqualTo: classroomId).get();

      final rawSlots = snapshot.docs.map((doc) {
        final data = doc.data();
        return _ScheduleSlotSimple(day: data['day'], slotNumber: data['slotNumber'], subjectId: data['subjectId']);
      }).toList();

      if (rawSlots.isEmpty) {
        totalClassesSelectedDay.value = 0;
        pendingClassesSelectedDay.value = 0;
        return;
      }

      final attendanceMap = await _fetchAttendanceMap(classroomId);

      final now = DateTime.now();
      final isToday = selectedDate.value.year == now.year && selectedDate.value.month == now.month && selectedDate.value.day == now.day;
      final isPastDate = selectedDate.value.isBefore(DateTime(now.year, now.month, now.day));

      for (var slot in rawSlots) {
        final slotNum = slot.slotNumber ?? 0;
        if (slotNum == 0) continue;

        final timeRange = _getTimeRangeForSlot(slotNum, _selectedDayName);
        ScheduleStatus status;

        if (isPastDate) {
          status = ScheduleStatus.passed;
        } else if (!isToday && !isPastDate) {
          status = ScheduleStatus.upcoming;
        } else {
          final currentTime = TimeOfDay.fromDateTime(now);
          final double nowMinutes = currentTime.hour * 60.0 + currentTime.minute;
          final double startMinutes = timeRange.startTime.hour * 60.0 + timeRange.startTime.minute;
          final double endMinutes = timeRange.endTime.hour * 60.0 + timeRange.endTime.minute;

          if (nowMinutes > endMinutes)
            status = ScheduleStatus.passed;
          else if (nowMinutes >= startMinutes && nowMinutes <= endMinutes)
            status = ScheduleStatus.inProgress;
          else
            status = ScheduleStatus.upcoming;
        }

        scheduleSlots.add(
          StudentScheduleSlotData(
            id: '${slot.day}_${slot.slotNumber}',
            subjectName: _subjectNameMap[slot.subjectId] ?? 'Unknown Subject',
            classroomName: _cachedClassroomName ?? 'Classroom',
            timeRange: timeRange,
            status: status,
            slotNumber: slotNum,
            isAttendanceTaken: attendanceMap.containsKey(slotNum),
            attendanceStatus: attendanceMap[slotNum],
          ),
        );
      }

      scheduleSlots.sort((a, b) => (a.timeRange.startTime.hour * 60 + a.timeRange.startTime.minute).compareTo(b.timeRange.startTime.hour * 60 + b.timeRange.startTime.minute));

      totalClassesSelectedDay.value = scheduleSlots.length;
      pendingClassesSelectedDay.value = scheduleSlots.where((s) => s.status != ScheduleStatus.passed).length;
    } catch (e) {
      debugPrint("Error fetching schedule: $e");
    }
  }

  TimeRange _getTimeRangeForSlot(int slotNum, String day) {
    final dayConfig = _dayConfigs.firstWhereOrNull((config) => config.day == day);
    if (dayConfig != null) {
      dayConfig.ensureTimeRanges();
      if (slotNum > 0 && slotNum <= dayConfig.timeRanges.length) {
        return dayConfig.timeRanges[slotNum - 1];
      }
    }
    return TimeRange(startTime: const TimeOfDay(hour: 0, minute: 0), endTime: const TimeOfDay(hour: 0, minute: 0));
  }

  Future<Map<int, String>> _fetchAttendanceMap(String classroomId) async {
    final studentId = selectedChild.value?.id;
    if (studentId == null) return {};

    final runningYear = institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';
    final dayStart = DateTime.utc(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);
    final dayEnd = DateTime.utc(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day, 23, 59, 59, 999);

    final snapshot = await dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroomId).where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(dayStart)).where('date_time', isLessThan: Timestamp.fromDate(dayEnd)).where('running_year', isEqualTo: runningYear).get();

    final Map<int, String> attendanceStatus = {};
    for (var doc in snapshot.docs) {
      final data = SubjectAttendanceModel.fromFirestore(doc);
      if (data.attendanceData != null && data.attendanceData!.containsKey(studentId)) {
        final slots = data.slotNumbers ?? [];
        final studentData = data.attendanceData![studentId];
        final status = (studentData is Map) ? studentData['status'] : 'present';

        for (var slot in slots) {
          attendanceStatus[slot] = status?.toString().toLowerCase() ?? 'present';
        }
      }
    }
    return attendanceStatus;
  }

  Future<void> _fetchActiveQuizzesAndTasks(String runningYear, String studentId, String classroomId) async {
    try {
      activeActivities.clear();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final sevenDaysFromNow = today.add(const Duration(days: 7));
      final threeDaysFromNow = today.add(const Duration(days: 3));
      final List<ActivityType> targetTypes = [ActivityType.quiz, ActivityType.task];

      final snapshot = await dbRefs.activityRef.where('type', whereIn: targetTypes.map((t) => Activity.activityTypeString(t)).toList()).where('assignedClassIds', arrayContains: classroomId).get();

      final List<Activity> activities = snapshot.docs.map((doc) => Activity.fromFirebase(doc)).toList();

      for (var activity in activities) {
        if (activity.classSchedules == null) continue;

        final scheduleMap = activity.classSchedules![classroomId];
        if (scheduleMap == null) continue;

        final dueDateTimestamp = scheduleMap['endTime'];
        if (dueDateTimestamp is! Timestamp) continue;

        final dueDate = dueDateTimestamp.toDate();
        final dueDateTime = DateTime(dueDate.year, dueDate.month, dueDate.day);

        if (dueDateTime.isBefore(today)) continue;
        if (dueDateTime.isAfter(sevenDaysFromNow)) continue;

        ActivityDueStatus status;
        if (dueDateTime.isAtSameMomentAs(today)) {
          status = ActivityDueStatus.dueToday;
        } else if (dueDateTime.isBefore(threeDaysFromNow)) {
          status = ActivityDueStatus.nearDue;
        } else {
          status = ActivityDueStatus.upcoming;
        }

        activeActivities.add(
          StudentActivityInsight(
            id: '${activity.id}_$classroomId',
            activityId: activity.id,
            title: activity.title,
            type: activity.type,
            classroomId: classroomId,
            studyProgramId: activity.studyProgramId,
            dueDate: dueDate,
            status: status,
            initialSubject: _subjectNameMap[activity.studyProgramId],
            initialProgram: '...',
          ),
        );
      }

      activeActivities.sort((a, b) => a.dueDate.compareTo(b.dueDate));

      pendingTasks.value = activeActivities.where((a) => a.type == ActivityType.task).length;
      pendingQuizzes.value = activeActivities.where((a) => a.type == ActivityType.quiz).length;

      _lazyLoadSubmissionStatus(studentId);
    } catch (e) {
      debugPrint("Error in _fetchActiveQuizzesAndTasks: $e");
    }
  }

  Future<void> _lazyLoadSubmissionStatus(String studentId) async {
    final Set<String> studyProgramIds = activeActivities.map((a) => a.studyProgramId).toSet();
    final Map<String, StudyProgram> studyProgramMap = {};

    if (studyProgramIds.isNotEmpty) {
      final studyPrograms = await FirebaseService.getItemsByListId<StudyProgram>(
        collectionRef: dbRefs.studyProgramRef,
        listIds: studyProgramIds.toList(),
        fromFirestore: StudyProgram.fromFirestore,
      );

      final Set<String> subjectIdsToFetch = {};
      for (var sp in studyPrograms) {
        studyProgramMap[sp.id] = sp;
        if (!_subjectNameMap.containsKey(sp.subjectId)) {
          subjectIdsToFetch.add(sp.subjectId);
        }
      }

      if (subjectIdsToFetch.isNotEmpty) {
        final subjects = await FirebaseService.getItemsByListId<SubjectModel>(
          collectionRef: dbRefs.subjectRef,
          listIds: subjectIdsToFetch.toList(),
          fromFirestore: SubjectModel.fromFirestore,
        );
        for (var s in subjects) {
          _subjectNameMap[s.id!] = s.name ?? 'Unknown Subject';
        }
      }
    }

    for (var insight in activeActivities) {
      final sp = studyProgramMap[insight.studyProgramId];
      if (sp != null) {
        insight.studyProgramName.value = sp.name;
        insight.subjectName.value = _subjectNameMap[sp.subjectId] ?? 'Unknown Subject';
      }
    }

    int pTasks = 0;
    int pQuizzes = 0;

    for (var insight in activeActivities) {
      StudentSubmissionStatus status = StudentSubmissionStatus.pending;
      try {
        if (insight.type == ActivityType.quiz) {
          final snapshot = await dbRefs.quizResultRef.where('activityId', isEqualTo: insight.activityId).where('userId', isEqualTo: studentId).limit(1).get();
          if (snapshot.docs.isNotEmpty) {
            status = StudentSubmissionStatus.submitted;
          }
        } else if (insight.type == ActivityType.task) {
          final snapshot = await dbRefs.taskSubmissionsRef.where('activityId', isEqualTo: insight.activityId).where('studentIds', arrayContains: studentId).limit(1).get();

          if (snapshot.docs.isNotEmpty) {
            status = StudentSubmissionStatus.submitted;
          }
        }
      } catch (e) {
        debugPrint("Error checking submission: $e");
      }

      insight.submissionStatus.value = status;

      if (status == StudentSubmissionStatus.pending) {
        if (insight.type == ActivityType.task) {
          pTasks++;
        } else if (insight.type == ActivityType.quiz) {
          pQuizzes++;
        }
      }
    }
    pendingTasks.value = pTasks;
    pendingQuizzes.value = pQuizzes;
  }

  Future<ActivityDetailResult> getActivityScore(StudentActivityInsight insight) async {
    final studentId = selectedChild.value?.id;
    if (studentId == null) return ActivityDetailResult(statusText: 'N/A', statusColor: Colors.grey);

    try {
      if (insight.type == ActivityType.quiz) {
        final snapshot = await dbRefs.quizResultRef.where('activityId', isEqualTo: insight.activityId).where('userId', isEqualTo: studentId).get();

        if (snapshot.docs.isNotEmpty) {
          final attempts = snapshot.docs.map((d) => QuizResultModel.fromFirestore(d)).toList();

          attempts.sort((a, b) => (b.markPercentage ?? 0.0).compareTo(a.markPercentage ?? 0.0));

          final bestAttempt = attempts.first;

          if (bestAttempt.status == null || bestAttempt.isValidated != true) {
            return ActivityDetailResult(statusText: "Submitted (Pending Grade)", statusColor: Colors.orange);
          } else {
            final total = bestAttempt.totalMark ?? 0;
            final max = bestAttempt.maxMark ?? 100;
            final percentage = bestAttempt.markPercentage ?? 0.0;

            String fmt(double v) => v.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
            final scoreStr = "${fmt(total)}/${fmt(max)} (${fmt(percentage)}%)";

            return ActivityDetailResult(statusText: "Graded", statusColor: Colors.green, scoreText: scoreStr);
          }
        } else {
          return ActivityDetailResult(statusText: "Pending Submission", statusColor: Colors.red);
        }
      } else if (insight.type == ActivityType.task) {
        final snapshot = await dbRefs.taskSubmissionsRef.where('activityId', isEqualTo: insight.activityId).where('studentIds', arrayContains: studentId).limit(1).get();

        if (snapshot.docs.isNotEmpty) {
          final submission = TaskSubmission.fromFirestore(snapshot.docs.first);

          final status = submission.status?.toLowerCase();
          final feedback = submission.feedback;

          if (status == 'accepted') {
            final grade = submission.grade ?? 0;
            return ActivityDetailResult(statusText: "Accepted", statusColor: Colors.green, scoreText: "$grade/100", feedback: (feedback ?? '').isNotEmpty ? feedback : null);
          } else if (status == 'rejected') {
            return ActivityDetailResult(statusText: "Rejected (Needs Revision)", statusColor: Colors.red, feedback: (feedback ?? '').isNotEmpty ? feedback : null);
          } else {
            return ActivityDetailResult(statusText: "Submitted (Under Review)", statusColor: Colors.blue, feedback: (feedback ?? '').isNotEmpty ? feedback : null);
          }
        } else {
          return ActivityDetailResult(statusText: "Pending Submission", statusColor: Colors.red);
        }
      }
    } catch (e) {
      debugPrint("Error: $e");
    }
    return ActivityDetailResult(statusText: "Error Loading", statusColor: Colors.grey);
  }

  Future<void> _fetchPerformanceStats(String runningYear, String classroomId, String studentId) async {
    try {
      final attSnap = await dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroomId).where('running_year', isEqualTo: runningYear).get();

      int totalSessions = 0;
      double earnedPoints = 0.0;

      for (var doc in attSnap.docs) {
        final data = SubjectAttendanceModel.fromFirestore(doc);

        if (data.attendanceData != null && data.attendanceData!.containsKey(studentId)) {
          totalSessions++;

          final raw = data.attendanceData![studentId];
          final status = (raw is Map ? raw['status'] : (raw is String ? raw : 'present')).toString().toLowerCase();

          if (status == 'present') {
            earnedPoints += 1.0;
          } else if (status == 'sick' || status == 'permission') {
            earnedPoints += 0.5;
          }
        }
      }

      performanceMetrics['Attendance'] = totalSessions == 0 ? 100.0 : (earnedPoints / totalSessions) * 100;

      final activitySnapshot = await dbRefs.activityRef
          .where('assignedClassIds', arrayContains: classroomId)
          .where(
            'type',
            whereIn: [
              Activity.activityTypeString(ActivityType.quiz),
              Activity.activityTypeString(ActivityType.task),
            ],
          )
          .get();

      final Set<String> assignedQuizIds = {};
      final Set<String> assignedTaskIds = {};

      for (var doc in activitySnapshot.docs) {
        final activity = Activity.fromFirebase(doc);
        if (activity.type == ActivityType.quiz) {
          assignedQuizIds.add(activity.id);
        } else if (activity.type == ActivityType.task) {
          assignedTaskIds.add(activity.id);
        }
      }

      double totalQuizScore = 0.0;

      if (assignedQuizIds.isNotEmpty) {
        final quizResultsSnapshot = await dbRefs.quizResultRef.where('userId', isEqualTo: studentId).where('running_year', isEqualTo: runningYear).get();

        final Map<String, double> bestQuizScores = {};

        for (var doc in quizResultsSnapshot.docs) {
          final result = QuizResultModel.fromFirestore(doc);

          if (assignedQuizIds.contains(result.activityId)) {
            double currentPercentage = result.markPercentage ?? 0.0;

            if (currentPercentage == 0.0 && (result.maxMark ?? 0) > 0) {
              currentPercentage = (result.totalMark ?? 0) / result.maxMark! * 100;
            }

            if (bestQuizScores.containsKey(result.activityId)) {
              if (currentPercentage > bestQuizScores[result.activityId]!) {
                bestQuizScores[result.activityId] = currentPercentage;
              }
            } else {
              bestQuizScores[result.activityId] = currentPercentage;
            }
          }
        }
        totalQuizScore = bestQuizScores.values.fold(0.0, (sum, score) => sum + score);
      }

      performanceMetrics['Quiz'] = assignedQuizIds.isEmpty ? 100.0 : (totalQuizScore / assignedQuizIds.length);

      double totalTaskScore = 0.0;

      if (assignedTaskIds.isNotEmpty) {
        final taskSubSnapshot = await dbRefs.taskSubmissionsRef.where('studentIds', arrayContains: studentId).where('running_year', isEqualTo: runningYear).where('status', isEqualTo: 'accepted').get();

        final Map<String, double> taskScores = {};

        for (var doc in taskSubSnapshot.docs) {
          final submission = TaskSubmission.fromFirestore(doc);

          if (assignedTaskIds.contains(submission.activityId)) {
            double score = (submission.grade ?? 0).toDouble();
            taskScores[submission.activityId] = score;
          }
        }
        totalTaskScore = taskScores.values.fold(0.0, (sum, score) => sum + score);
      }

      performanceMetrics['Task'] = assignedTaskIds.isEmpty ? 100.0 : (totalTaskScore / assignedTaskIds.length);
    } catch (e) {
      debugPrint("Error fetching performance stats: $e");
    }
  }

  Future<void> _fetchWeeklyAttendanceLog() async {
    isLoadingAttendanceLog.value = true;
    weeklyAttendanceEvents.clear();

    final studentId = selectedChild.value?.id;
    if (studentId == null || _currentAdmission == null) {
      isLoadingAttendanceLog.value = false;
      return;
    }

    final runningYear = institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';

    final startOfWeek = DateTime(selectedWeekStart.value.year, selectedWeekStart.value.month, selectedWeekStart.value.day);
    final endOfWeek = startOfWeek.add(const Duration(days: 7)).subtract(const Duration(seconds: 1));

    try {
      final snapshot = await dbRefs.subjectAttendanceRef
          .where('classroom_id', isEqualTo: _currentAdmission!.classroomId)
          .where('running_year', isEqualTo: runningYear)
          .where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfWeek))
          .where('date_time', isLessThan: Timestamp.fromDate(endOfWeek))
          .get();

      final Map<DateTime, List<DailyAttendanceEvent>> tempMap = {};

      for (var doc in snapshot.docs) {
        final data = SubjectAttendanceModel.fromFirestore(doc);

        if (data.dateTime != null && data.attendanceData != null && data.attendanceData!.containsKey(studentId)) {
          final dateKey = DateTime(data.dateTime!.toDate().year, data.dateTime!.toDate().month, data.dateTime!.toDate().day);
          final dayName = DateFormat('EEEE', 'en_US').format(dateKey);

          final raw = data.attendanceData![studentId];
          String status = 'present';
          String? studentNote;
          if (raw is Map) {
            status = raw['status']?.toString().toLowerCase() ?? 'present';
            studentNote = raw['note']?.toString();
          } else if (raw is String) {
            status = raw.toLowerCase();
          }

          final subjectName = _subjectNameMap[data.subjectId] ?? 'Subject';
          final classNote = data.note;

          Color color = const Color(0xFF2ebf91);
          if (status == 'absent') color = const Color(0xFFFF5E62);
          if (status == 'sick') color = Colors.orange;
          if (status == 'permission') color = Colors.blue;

          List<int> slots = data.slotNumbers ?? [];
          slots.sort();
          List<String> formattedSlotParts = [];

          if (slots.isNotEmpty) {
            for (var slotNum in slots) {
              final timeRange = _getTimeRangeForSlot(slotNum, dayName);
              final sH = timeRange.startTime.hour.toString().padLeft(2, '0');
              final sM = timeRange.startTime.minute.toString().padLeft(2, '0');
              final eH = timeRange.endTime.hour.toString().padLeft(2, '0');
              final eM = timeRange.endTime.minute.toString().padLeft(2, '0');

              formattedSlotParts.add("Slot $slotNum($sH:$sM-$eH:$eM)");
            }
          }

          String slotInfo = formattedSlotParts.isNotEmpty ? formattedSlotParts.join(", ") : "Extra Class";
          String displayTime = formattedSlotParts.isNotEmpty ? formattedSlotParts.first : DateFormat('HH:mm').format(data.dateTime!.toDate());

          final event = DailyAttendanceEvent(
            subjectName: subjectName,
            status: status,
            timeRangeString: displayTime,
            slotInfo: slotInfo,
            color: color,
            studentNote: studentNote,
            classNote: classNote,
          );

          if (!tempMap.containsKey(dateKey)) {
            tempMap[dateKey] = [];
          }
          tempMap[dateKey]!.add(event);
        }
      }

      weeklyAttendanceEvents.value = tempMap;
    } catch (e) {
      debugPrint("Error fetching weekly attendance: $e");
    } finally {
      isLoadingAttendanceLog.value = false;
    }
  }

  void updateInstitutionAttendanceMonth(DateTime newMonth) {
    selectedInstitutionAttendanceMonth.value = newMonth;
    _fetchMonthlyInstitutionAttendance();
  }

  Future<void> _fetchMonthlyInstitutionAttendance() async {
    isLoadingInstitutionAttendance.value = true;
    monthlyInstitutionAttendanceTrend.clear();

    final studentId = selectedChild.value?.id;
    if (studentId == null) {
      isLoadingInstitutionAttendance.value = false;
      return;
    }

    final year = selectedInstitutionAttendanceMonth.value.year;
    final month = selectedInstitutionAttendanceMonth.value.month;

    // Ambil tanggal 1 sampai akhir bulan berjalan
    final startTs = Timestamp.fromDate(DateTime(year, month, 1, 0, 0, 0));
    final lastDay = DateTime(year, month + 1, 0).day;
    final endTs = Timestamp.fromDate(DateTime(year, month, lastDay, 23, 59, 59));

    try {
      final snapshot = await dbRefs.institutionAttendanceRecapRef
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThanOrEqualTo: endTs)
          .where('is_finalized', isEqualTo: true) // Pastikan hanya data yang sudah difinalisasi seperti di Student Report
          .get();

      final Map<int, Map<String, double>> dailyCounts = {};

      // Parsing Firestore snapshot menggunakan Model agar lebih aman
      final recaps = snapshot.docs.map((doc) => InstitutionAttendanceRecapModel.fromFirestore(doc as DocumentSnapshot<Map<String, dynamic>>)).toList();

      for (var recap in recaps) {
        final date = recap.date.toDate();
        final day = date.day;

        // Cek spesifik data anak yang sedang dipilih dari Map
        if (recap.attendanceData.containsKey(studentId)) {
          // Ambil object AttendanceStudentDetail milik siswa tersebut
          final detail = recap.attendanceData[studentId]!;
          final status = detail.finalStatus.toLowerCase();

          dailyCounts.putIfAbsent(day, () => {'present': 0.0, 'late': 0.0, 'absent': 0.0, 'sick': 0.0, 'permission': 0.0});

          if (status == 'present' || status == 'early') {
            dailyCounts[day]!['present'] = (dailyCounts[day]!['present'] ?? 0) + 1;
          } else if (status == 'late') {
            dailyCounts[day]!['late'] = (dailyCounts[day]!['late'] ?? 0) + 1;
          } else if (status == 'absent') {
            dailyCounts[day]!['absent'] = (dailyCounts[day]!['absent'] ?? 0) + 1;
          } else if (status == 'sick') {
            dailyCounts[day]!['sick'] = (dailyCounts[day]!['sick'] ?? 0) + 1;
          } else if (status == 'permission') {
            dailyCounts[day]!['permission'] = (dailyCounts[day]!['permission'] ?? 0) + 1;
          }
        }
      }
      monthlyInstitutionAttendanceTrend.value = dailyCounts;
    } catch (e) {
      debugPrint("Error fetching monthly institution attendance: $e");
    } finally {
      isLoadingInstitutionAttendance.value = false;
    }
  }
}

class _ScheduleSlotSimple {
  final String? day;
  final int? slotNumber;
  final String? subjectId;
  _ScheduleSlotSimple({this.day, this.slotNumber, this.subjectId});
}
