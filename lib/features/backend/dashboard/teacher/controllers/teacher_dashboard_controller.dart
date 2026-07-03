import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';

enum ScheduleStatus { passed, inProgress, upcoming }

enum ActivityDueStatus { passed, nearDue, dueToday, upcoming }

class TeacherScheduleSlotData {
  final String id;
  final String subjectName;
  final String classroomName;
  final TimeRange timeRange;
  final ScheduleStatus status;
  final int slotNumber;
  final bool isAttendanceTaken;

  TeacherScheduleSlotData({
    required this.id,
    required this.subjectName,
    required this.classroomName,
    required this.timeRange,
    required this.status,
    required this.slotNumber,
    required this.isAttendanceTaken,
  });
}

// MODIFIED: Properties are now Reactive (Rx) to support lazy loading updates
class TeacherActivityInsight {
  final String id;
  final String activityId; // Added for lookups
  final String title;
  final ActivityType type;
  final String classroomId; // Added for lookups
  final String classroomName;
  final String studyProgramId; // Added for lookups
  final DateTime dueDate;
  final ActivityDueStatus status;

  // Lazy Loaded Fields
  final RxString subjectName;
  final RxString studyProgramName;
  final RxInt submittedCount;
  final RxInt totalStudents;

  TeacherActivityInsight({
    required this.id,
    required this.activityId,
    required this.title,
    required this.type,
    required this.classroomId,
    required this.classroomName,
    required this.studyProgramId,
    required this.dueDate,
    required this.status,
    String? initialSubject,
    String? initialProgram,
    int? initialSubmitted,
    int? initialTotal,
  }) : subjectName = (initialSubject ?? 'Loading...').obs,
       studyProgramName = (initialProgram ?? '...').obs,
       submittedCount = (initialSubmitted ?? -1).obs, // -1 represents loading state
       totalStudents = (initialTotal ?? -1).obs;

  // Computed progress based on reactive values
  double get progress => totalStudents.value > 0 ? submittedCount.value / totalStudents.value : 0.0;
  bool get isCountsLoaded => totalStudents.value != -1 && submittedCount.value != -1;
}

class TeacherDashboardController extends GetxController {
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
  final RxList<TeacherScheduleSlotData> scheduleSlots = <TeacherScheduleSlotData>[].obs;
  final RxList<TeacherActivityInsight> activeActivities = <TeacherActivityInsight>[].obs;
  final RxList<DayConfig> _dayConfigs = <DayConfig>[].obs;

  // Caches
  final Map<String, String> _classroomNameMap = {};
  final Map<String, int> _classStudentCountMap = {}; // Cache for student counts
  final Map<String, String> _subjectNameMap = {};

  // Summary Stats
  final totalClassesSelectedDay = 0.obs;
  final pendingClassesSelectedDay = 0.obs;
  final totalSubjects = 0.obs;
  final totalClassrooms = 0.obs;

  String get _selectedDayName => DateFormat('EEEE', 'en_US').format(selectedDate.value);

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
        final teacherId = userController.userData.value?.id;
        if (teacherId == null) {
          updatingDate.value = false;
          return;
        }
        await _fetchTeacherStatsAndCaches(runningYear, teacherId);
        // Fetch schedule (Blocking/Standard)
        await _fetchScheduleAndSlots(runningYear, teacherId);
      } catch (e) {
        debugPrint("Error updating Slots: $e");
      } finally {
        updatingDate.value = false;
      }
    }
  }

  Future<void> fetchDashboardData() async {
    isLoading.value = true;
    final runningYear = institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';
    final teacherId = userController.userData.value?.id;

    if (teacherId == null) {
      isLoading.value = false;
      return;
    }

    try {
      await _fetchTeacherStatsAndCaches(runningYear, teacherId);

      // Fetch schedule (Blocking/Standard)
      await _fetchScheduleAndSlots(runningYear, teacherId);

      // Fetch Activities (Non-blocking lazy load)
      await _fetchActiveQuizzesAndTasks(runningYear, teacherId);
    } catch (e) {
      debugPrint("Error loading teacher dashboard: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // ... [ _fetchTeacherStatsAndCaches REMAINS SAME ] ...
  Future<void> _fetchTeacherStatsAndCaches(String runningYear, String teacherId) async {
    _classroomNameMap.clear();
    _subjectNameMap.clear();

    final assignmentSnapshot = await dbRefs.teachingAssignmentRef.where('teacher_id', isEqualTo: teacherId).where('running_year', isEqualTo: runningYear).get();

    final uniqueSubjectIds = <String>{};
    final uniqueClassroomIds = <String>{};

    for (var doc in assignmentSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final subjectId = data['subject_id'] as String?;
      final classroomId = data['classroom_id'] as String?;

      if (subjectId != null) uniqueSubjectIds.add(subjectId);
      if (classroomId != null) uniqueClassroomIds.add(classroomId);
    }

    // Only fetch basic classroom names and initial subject names here
    // Heavy lifting for student counts and dynamic subjects happens later
    final classrooms = await FirebaseService.getItemsByListId<ClassroomModel>(
      collectionRef: dbRefs.classroomRef,
      listIds: uniqueClassroomIds.toList(),
      fromFirestore: ClassroomModel.fromFirestore,
    );

    for (var c in classrooms) {
      _classroomNameMap[c.id ?? 'xxx'] = c.name ?? '';
    }

    // Note: We also fetch subjects here for the stats cards,
    // but the specific activity subjects will be lazy loaded if not found here.
    final subjects = await FirebaseService.getItemsByListId<SubjectModel>(
      collectionRef: dbRefs.subjectRef,
      listIds: uniqueSubjectIds.toList(),
      fromFirestore: SubjectModel.fromFirestore,
    );
    for (var s in subjects) {
      _subjectNameMap[s.id ?? 'xxx'] = s.name ?? '';
    }

    totalSubjects.value = uniqueSubjectIds.length;
    totalClassrooms.value = uniqueClassroomIds.length;
  }

  // ... [ _fetchScheduleAndSlots REMAINS SAME ] ...
  Future<void> _fetchScheduleAndSlots(String runningYear, String teacherId) async {
    scheduleSlots.clear();
    // 1. Setup Time Configs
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

    final snapshot = await dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: _selectedDayName).where('teacherId', isEqualTo: teacherId).get();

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

    final attendanceSet = await _fetchAttendanceSet(teacherId);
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

      scheduleSlots.add(
        TeacherScheduleSlotData(
          id: '${slot.day}_${slot.slotNumber}',
          subjectName: _subjectNameMap[slot.subjectId] ?? 'Unknown Subject',
          classroomName: _classroomNameMap[slot.classroomId] ?? 'Unknown Class',
          timeRange: timeRange,
          status: status,
          slotNumber: slotNum,
          isAttendanceTaken: attendanceSet.contains(slotNum),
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

  // ... [ _fetchAttendanceSet REMAINS SAME ] ...
  Future<Set<int>> _fetchAttendanceSet(String teacherId) async {
    try {
      final dateStart = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);
      final dateEnd = dateStart.add(const Duration(days: 1));
      final CollectionReference attendanceRef = dbRefs.subjectAttendanceRef;
      final snapshot = await attendanceRef.where('teacher_id', isEqualTo: teacherId).where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(dateStart)).where('date_time', isLessThan: Timestamp.fromDate(dateEnd)).get();
      final Set<int> completedSlots = {};
      for (var doc in snapshot.docs) {
        final data = SubjectAttendanceModel.fromFirestore(doc);
        if (data.slotNumbers != null) {
          completedSlots.addAll(data.slotNumbers!);
        }
      }
      return completedSlots;
    } catch (e) {
      return {};
    }
  }

  // MODIFIED: Fetch basic Activity data immediately, then trigger lazy load for details
  Future<void> _fetchActiveQuizzesAndTasks(String runningYear, String teacherId) async {
    try {
      activeActivities.clear();
      final assignedClassIds = _classroomNameMap.keys.toList();
      if (assignedClassIds.isEmpty) return;

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final threeDaysFromNow = today.add(const Duration(days: 3));
      final sevenDaysFromNow = today.add(const Duration(days: 7));
      final List<ActivityType> targetTypes = [ActivityType.quiz, ActivityType.task];

      // 1. Fetch Activities (Fastest part)
      final snapshot = await dbRefs.activityRef.where('type', whereIn: targetTypes.map((t) => Activity.activityTypeString(t)).toList()).where('userId', isEqualTo: teacherId).get();

      final List<Activity> activities = snapshot.docs.map((doc) => Activity.fromFirebase(doc)).toList();

      // 2. Build Initial Objects (Without heavy details)
      for (var activity in activities) {
        if (activity.assignedClassIds == null || activity.classSchedules == null) continue;

        final relevantClassIds = activity.assignedClassIds!.where((classId) => assignedClassIds.contains(classId));

        for (var classId in relevantClassIds) {
          final scheduleMap = activity.classSchedules![classId];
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

          // Add to list IMMEDIATELY with loading states (-1) and placeholders
          activeActivities.add(
            TeacherActivityInsight(
              id: '${activity.id}_$classId',
              activityId: activity.id,
              title: activity.title,
              type: activity.type,
              classroomId: classId,
              classroomName: _classroomNameMap[classId] ?? 'Unknown Class',
              studyProgramId: activity.studyProgramId,
              dueDate: dueDate,
              status: status,
              initialSubject: _subjectNameMap[activity.studyProgramId], // Might be null initially
              initialProgram: '...', // Placeholder
              initialSubmitted: -1, // Loading
              initialTotal: -1, // Loading
            ),
          );
        }
      }

      activeActivities.sort((a, b) => a.dueDate.compareTo(b.dueDate));

      // 3. Trigger Lazy Loading in Background (Do not await this if you want UI to render now)
      _lazyLoadActivityDetails();
    } catch (e) {
      debugPrint("Error in _fetchActiveQuizzesAndTasks: $e");
    }
  }

  // NEW: Background method to fetch heavy data
  Future<void> _lazyLoadActivityDetails() async {
    // A. Batch Fetch Study Programs & Subjects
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

      // Fetch missing subjects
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

    // Update Names First (Fast UI feedback)
    for (var insight in activeActivities) {
      final sp = studyProgramMap[insight.studyProgramId];
      if (sp != null) {
        insight.studyProgramName.value = sp.name ?? 'Unknown Program';
        insight.subjectName.value = _subjectNameMap[sp.subjectId] ?? 'Unknown Subject';
      }
    }

    // B. Fetch Student & Submission Counts (Heavier)
    // We can do this safely in parallel groupings or just loop through
    for (var insight in activeActivities) {
      // 1. Get/Cache Student Count
      int totalStudents = 0;
      if (_classStudentCountMap.containsKey(insight.classroomId)) {
        totalStudents = _classStudentCountMap[insight.classroomId]!;
      } else {
        try {
          final students = await UserService.getStudentByClass(insight.classroomId);
          totalStudents = students.length;
          _classStudentCountMap[insight.classroomId] = totalStudents;
        } catch (e) {
          debugPrint("Lazy Load Error (Student Count): $e");
        }
      }

      // 2. Get Submission Count
      int submittedCount = 0;
      try {
        submittedCount = await _fetchSubmissionCount(insight.type, insight.activityId, insight.classroomId);
      } catch (e) {
        debugPrint("Lazy Load Error (Submissions): $e");
      }

      // 3. Update Observable properties to trigger UI refresh for this specific card
      insight.totalStudents.value = totalStudents;
      insight.submittedCount.value = submittedCount;
    }
  }

  // ... [ _fetchSubmissionCount REMAINS SAME ] ...
  Future<int> _fetchSubmissionCount(ActivityType type, String activityId, String classroomId) async {
    try {
      if (type == ActivityType.quiz) {
        final snapshot = await dbRefs.quizResultRef.where('activityId', isEqualTo: activityId).where('classroomId', isEqualTo: classroomId).get();
        final uniqueUserIds = snapshot.docs.map((doc) => (doc.data() as Map<String, dynamic>)['userId'] as String?).where((uid) => uid != null && uid.isNotEmpty).toSet();
        return uniqueUserIds.length;
      } else if (type == ActivityType.task) {
        final snapshot = await dbRefs.taskSubmissionsRef.where('activityId', isEqualTo: activityId).where('classroomId', isEqualTo: classroomId).get();
        final uniqueStudentIds = <String>{};
        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final studentIds = data['studentIds'];
          if (studentIds is List && studentIds.isNotEmpty) {
            uniqueStudentIds.addAll(List<String>.from(studentIds));
          } else {
            final submittedBy = data['submittedBy'] as String?;
            if (submittedBy != null && submittedBy.isNotEmpty) {
              uniqueStudentIds.add(submittedBy);
            }
          }
        }
        return uniqueStudentIds.length;
      }
    } catch (e) {
      debugPrint("Error fetching submissions for $activityId: $e");
    }
    return 0;
  }

  // ... [ _getTimeRangeForSlot REMAINS SAME ] ...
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
