import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/schedule/teacher_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';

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
  final String? attendanceStatus; // NEW: Stores 'present', 'absent', etc.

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

class StudentDashboardController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  InstitutionSettingController? get institutionSettingController {
    if (Get.isRegistered<InstitutionSettingController>()) {
      return Get.find<InstitutionSettingController>();
    }
    return null;
  }

  // State
  final isLoading = true.obs;
  final updatingDate = false.obs;
  final selectedDate = DateTime.now().obs;
  final RxList<StudentScheduleSlotData> scheduleSlots = <StudentScheduleSlotData>[].obs;
  final RxList<StudentActivityInsight> activeActivities = <StudentActivityInsight>[].obs;
  final RxList<DayConfig> _dayConfigs = <DayConfig>[].obs;

  // Caches
  final Map<String, String> _subjectNameMap = {};
  StudentAdmissionModel? _currentAdmission;

  // --- Attendance Filter State ---
  final selectedAttendanceRange = Rx<DateTimeRange>(DateTimeRange(start: DateTime.now().subtract(const Duration(days: 180)), end: DateTime.now().add(const Duration(days: 180))));

  List<SubjectAttendanceModel> _cachedAttendanceDocs = [];

  // Summary Stats
  final totalClassesSelectedDay = 0.obs;
  final pendingClassesSelectedDay = 0.obs;
  final pendingTasks = 0.obs;
  final pendingQuizzes = 0.obs;

  // Performance Stats
  final performanceMetrics = <String, double>{
    'Attendance': 0.0,
    'Quiz': 0.0,
    'Task': 0.0,
  }.obs;

  final filteredAttendanceStats = <DateTime, Map<String, int>>{}.obs;

  String get _selectedDayName => DateFormat('EEEE', 'en_US').format(selectedDate.value);
  String get _currentClassroomId => _currentAdmission?.classroomId ?? '';

  @override
  void onInit() {
    super.onInit();
    fetchDashboardData();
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

  void updateAttendanceFilter(DateTimeRange? range) {
    if (range != null) {
      selectedAttendanceRange.value = range;
      _processAttendanceStats(); // This will now have data to loop through
    }
  }

  Future<void> fetchDashboardData() async {
    isLoading.value = true;
    final runningYear = institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';
    final studentId = userController.userData.value?.id;

    if (studentId == null) {
      isLoading.value = false;
      return;
    }

    try {
      await _fetchStudentAdmission(runningYear, studentId);

      if (_currentAdmission != null) {
        await _fetchClassSubjects(runningYear, _currentClassroomId);
        await _fetchScheduleAndSlots(runningYear, _currentClassroomId);
        await _fetchActiveQuizzesAndTasks(runningYear, studentId, _currentClassroomId);
        await _fetchPerformanceStats(runningYear, _currentClassroomId, studentId);
        await fetchAttendanceHistory();
      }
    } catch (e) {
      debugPrint("Error loading student dashboard: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchAttendanceHistory() async {
    final studentId = userController.userData.value?.id;
    if (studentId == null || _currentAdmission == null) return;

    try {
      final runningYear = institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';

      // Fetch all attendance for this class in the running year
      final snapshot = await dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: _currentClassroomId).where('running_year', isEqualTo: runningYear).get();

      // Populate the cache
      _cachedAttendanceDocs = snapshot.docs.map((doc) => SubjectAttendanceModel.fromFirestore(doc)).toList();

      // Now process the stats for the chart
      _processAttendanceStats();
    } catch (e) {
      debugPrint("Error fetching attendance history: $e");
    }
  }

  Future<void> _fetchStudentAdmission(String runningYear, String studentId) async {
    final snapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: studentId).where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').limit(1).get();

    if (snapshot.docs.isNotEmpty) {
      _currentAdmission = StudentAdmissionModel.fromFirestore(snapshot.docs.first);
    }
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

  Future<void> _fetchScheduleAndSlots(String runningYear, String classroomId) async {
    scheduleSlots.clear();

    if (_dayConfigs.isEmpty) {
      final days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
      DocumentSnapshot settingsDoc = await dbRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          _dayConfigs.value = (data['dayConfigs'] as List<dynamic>).map((json) => DayConfig.fromJson(json)).toList();
        }
      }
      if (_dayConfigs.isEmpty) {
        _dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
      }
      for (var config in _dayConfigs) {
        config.ensureTimeRanges();
      }
    }

    final snapshot = await dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: _selectedDayName).where('classroomId', isEqualTo: classroomId).get();

    final rawSlots = snapshot.docs
        .map((doc) {
          final s = ScheduleSlot.fromJson(doc.data());
          s.slotNumber = doc['slotNumber'] as int?;
          return s;
        })
        .where((s) => !s.isEmpty)
        .toList();

    if (rawSlots.isEmpty) {
      totalClassesSelectedDay.value = 0;
      pendingClassesSelectedDay.value = 0;
      return;
    }

    // UPDATED: Now returns a Map<SlotNumber, StatusString>
    final attendanceMap = await _fetchAttendanceMap(classroomId);

    print(attendanceMap);

    final now = DateTime.now();
    final isToday = selectedDate.value.year == now.year && selectedDate.value.month == now.month && selectedDate.value.day == now.day;
    final isPastDate = selectedDate.value.isBefore(DateTime(now.year, now.month, now.day));

    for (var slot in rawSlots) {
      final slotNum = slot.slotNumber ?? 0;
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

        if (nowMinutes > endMinutes) {
          status = ScheduleStatus.passed;
        } else if (nowMinutes >= startMinutes && nowMinutes <= endMinutes) {
          status = ScheduleStatus.inProgress;
        } else {
          status = ScheduleStatus.upcoming;
        }
      }

      final myStatus = attendanceMap[slotNum];

      scheduleSlots.add(
        StudentScheduleSlotData(
          id: '${slot.day}_${slot.slotNumber}',
          subjectName: _subjectNameMap[slot.subjectId] ?? 'Unknown Subject',
          classroomName: 'My Class',
          timeRange: timeRange,
          status: status,
          slotNumber: slotNum,
          isAttendanceTaken: attendanceMap.containsKey(slotNum),
          attendanceStatus: myStatus, // Pass the specific status
        ),
      );
    }

    scheduleSlots.sort((a, b) {
      double aVal = a.timeRange.startTime.hour * 60.0 + a.timeRange.startTime.minute;
      double bVal = b.timeRange.startTime.hour * 60.0 + b.timeRange.startTime.minute;
      return aVal.compareTo(bVal);
    });

    totalClassesSelectedDay.value = scheduleSlots.length;
    pendingClassesSelectedDay.value = scheduleSlots.where((s) => s.status != ScheduleStatus.passed).length;
  }

  // --- CHANGED: Return Map<int, String> instead of Set<int> ---
  Future<Map<int, String>> _fetchAttendanceMap(String classroomId) async {
    try {
      final studentId = userController.userData.value?.id;
      if (studentId == null) return {};

      final runningYear = institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';
      final dayStart = DateTime.utc(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);
      final dayEnd = DateTime.utc(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day, 23, 59, 59, 999);

      final snapshot = await dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroomId).where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(dayStart)).where('date_time', isLessThan: Timestamp.fromDate(dayEnd)).where('running_year', isEqualTo: runningYear).get();

      print('attendance Map ${snapshot.size}');

      final Map<int, String> slotStatusMap = {};

      for (var doc in snapshot.docs) {
        final data = SubjectAttendanceModel.fromFirestore(doc);

        // Check if attendance data exists for this student
        String status = 'Unknown';

        if (data.attendanceData != null && data.attendanceData!.containsKey(studentId)) {
          final studentData = data.attendanceData![studentId];
          if (studentData is Map && studentData.containsKey('status')) {
            status = studentData['status']?.toString() ?? 'Unknown';
          }
        }

        if (data.slotNumbers != null) {
          for (var slot in data.slotNumbers!) {
            slotStatusMap[slot] = status;
          }
        }
      }
      return slotStatusMap;
    } catch (e) {
      return {};
    }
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

      print('snapshot ${snapshot.size}');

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

        print('due ${dueDateTime}');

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

  Future<void> _fetchPerformanceStats(String runningYear, String classroomId, String studentId) async {
    try {
      // 1. Calculate Attendance Percentage
      final attSnap = await dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroomId).where('running_year', isEqualTo: runningYear).get();

      int totalSessions = 0;
      int presentSessions = 0;

      for (var doc in attSnap.docs) {
        final data = SubjectAttendanceModel.fromFirestore(doc);
        if (data.attendanceData != null && data.attendanceData!.containsKey(studentId)) {
          totalSessions++;
          final raw = data.attendanceData![studentId];
          final status = (raw is Map ? raw['status'] : 'present').toString().toLowerCase();
          if (status == 'present') presentSessions++;
        }
      }
      performanceMetrics['Attendance'] = totalSessions == 0 ? 0.0 : (presentSessions / totalSessions) * 100;

      // ---------------------------------------------------------
      // 2. Fetch ALL Assigned Activities (The Denominator)
      // ---------------------------------------------------------
      final activitySnapshot = await dbRefs.activityRef.where('assignedClassIds', arrayContains: classroomId).get();

      final Set<String> assignedQuizIds = {};
      final Set<String> assignedTaskIds = {};

      for (var doc in activitySnapshot.docs) {
        final activity = Activity.fromFirebase(doc);

        // Filter by running year if your Activity model has it, otherwise assume active
        // Logic assumes fetching all for the class context
        if (activity.type == ActivityType.quiz) {
          assignedQuizIds.add(activity.id);
        } else if (activity.type == ActivityType.task) {
          assignedTaskIds.add(activity.id);
        }
      }

      // ---------------------------------------------------------
      // 3. Calculate Quiz Performance
      // ---------------------------------------------------------
      double totalQuizScore = 0.0;

      if (assignedQuizIds.isNotEmpty) {
        // Fetch valid results for this student
        final quizResultsSnapshot = await dbRefs.quizResultRef
            .where('userId', isEqualTo: studentId)
            .where('runningYear', isEqualTo: runningYear) // Changed to snake_case to match your DB convention usually
            .where('isValidated', isEqualTo: true) // Optional: specific to your logic
            .get();

        final Map<String, double> bestQuizScores = {};

        for (var doc in quizResultsSnapshot.docs) {
          final result = QuizResultModel.fromFirestore(doc);

          // Only count if this result belongs to a currently assigned quiz
          if (assignedQuizIds.contains(result.activityId)) {
            // Calculate percentage safely
            double currentPercentage = result.markPercentage ?? 0.0;
            if (currentPercentage == 0.0 && (result.maxMark ?? 0) > 0) {
              currentPercentage = (result.totalMark ?? 0) / result.maxMark! * 100;
            }

            // Logic: Keep the BEST score if multiple attempts exist
            if (bestQuizScores.containsKey(result.activityId)) {
              if (currentPercentage > bestQuizScores[result.activityId]!) {
                bestQuizScores[result.activityId] = currentPercentage;
              }
            } else {
              bestQuizScores[result.activityId] = currentPercentage;
            }
          }
        }

        // Sum the best score for every attempted quiz
        totalQuizScore = bestQuizScores.values.fold(0.0, (sum, score) => sum + score);
      }

      // Average = (Total Score of Submitted) / (Total Number of ASSIGNED Quizzes)
      // If a student missed a quiz, it contributes 0 to the sum but keeps the denominator high.
      performanceMetrics['Quiz'] = assignedQuizIds.isNotEmpty ? (totalQuizScore / assignedQuizIds.length) : 0.0;

      // ---------------------------------------------------------
      // 4. Calculate Task Performance
      // ---------------------------------------------------------
      double totalTaskScore = 0.0;

      if (assignedTaskIds.isNotEmpty) {
        // Fetch accepted tasks
        final taskSubSnapshot = await dbRefs.taskSubmissionsRef
            .where('studentIds', arrayContains: studentId)
            .where('runningYear', isEqualTo: runningYear)
            .where('status', isEqualTo: 'accepted') // Only count accepted/graded
            .get();

        final Map<String, double> taskScores = {};

        for (var doc in taskSubSnapshot.docs) {
          final submission = TaskSubmission.fromFirestore(doc);

          if (assignedTaskIds.contains(submission.activityId)) {
            double score = (submission.grade ?? 0).toDouble();
            // Store (overwrite is fine for tasks as usually 1 submission per student)
            taskScores[submission.activityId] = score;
          }
        }

        totalTaskScore = taskScores.values.fold(0.0, (sum, score) => sum + score);
      }

      // Average = (Total Score of Accepted Tasks) / (Total Number of ASSIGNED Tasks)
      performanceMetrics['Task'] = assignedTaskIds.isNotEmpty ? (totalTaskScore / assignedTaskIds.length) : 0.0;
    } catch (e) {
      debugPrint("Error fetching performance stats: $e");
    }
  }

  void _processAttendanceStats() {
    final studentId = userController.userData.value?.id;
    if (studentId == null) return;

    final Map<DateTime, Map<String, int>> tempStats = {};

    final range = selectedAttendanceRange.value;
    DateTime current = DateTime(range.start.year, range.start.month, 1);
    final end = DateTime(range.end.year, range.end.month, 1);

    while (current.isBefore(end) || current.isAtSameMomentAs(end)) {
      tempStats[current] = {'present': 0, 'absent': 0, 'sick': 0, 'permission': 0};
      current = DateTime(current.year, current.month + 1, 1);
    }

    for (var data in _cachedAttendanceDocs) {
      final Timestamp? timestamp = data.dateTime;
      if (timestamp == null) continue;

      final date = timestamp.toDate();
      final monthKey = DateTime(date.year, date.month, 1);

      if (tempStats.containsKey(monthKey)) {
        if (data.attendanceData != null && data.attendanceData!.containsKey(studentId)) {
          final attendanceData = data.attendanceData![studentId] is Map ? data.attendanceData![studentId] : {};
          final status = attendanceData?['status']?.toString().toLowerCase() ?? 'absent';

          if (tempStats[monthKey]!.containsKey(status)) {
            tempStats[monthKey]![status] = (tempStats[monthKey]![status] ?? 0) + 1;
          } else if (status == 'permit') {
            tempStats[monthKey]!['permission'] = (tempStats[monthKey]!['permission'] ?? 0) + 1;
          }
        }
      }
    }

    filteredAttendanceStats.value = tempStats;
  }

  TimeRange _getTimeRangeForSlot(int slotNum, String day) {
    final dayConfig = _dayConfigs.firstWhereOrNull((config) => config.day == day && config.isActive);
    if (dayConfig != null) {
      dayConfig.ensureTimeRanges();
      if (slotNum > 0 && slotNum <= dayConfig.timeRanges.length) {
        return dayConfig.timeRanges[slotNum - 1];
      }
    }
    return TimeRange(
      startTime: TimeOfDay(hour: 7 + slotNum - 1, minute: 0),
      endTime: TimeOfDay(hour: 7 + slotNum, minute: 0),
    );
  }
}
