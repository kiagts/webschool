import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/schedule/teacher_schedule_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/models/activity/activity.dart';
// Import the attendance model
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
  final bool isAttendanceTaken; // New field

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

class TeacherActivityInsight {
  final String id;
  final String title;
  final ActivityType type;
  final String classroomName;
  final String subjectName;
  final DateTime dueDate;
  final ActivityDueStatus status;
  final int submittedCount;
  final int totalStudents;

  TeacherActivityInsight({
    required this.id,
    required this.title,
    required this.type,
    required this.classroomName,
    required this.subjectName,
    required this.dueDate,
    required this.status,
    required this.submittedCount,
    required this.totalStudents,
  });

  double get progress => totalStudents > 0 ? submittedCount / totalStudents : 0.0;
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
  final selectedDate = DateTime.now().obs;
  final RxList<TeacherScheduleSlotData> scheduleSlots = <TeacherScheduleSlotData>[].obs;
  final RxList<TeacherActivityInsight> activeActivities = <TeacherActivityInsight>[].obs;
  final RxList<DayConfig> _dayConfigs = <DayConfig>[].obs;

  // Caches
  final Map<String, String> _classroomNameMap = {};
  final Map<String, int> _classStudentCountMap = {};
  final Map<String, String> _subjectNameMap = {};
  final Map<String, List<String>> _classToSubjectIdsMap = {};

  // Summary Stats
  final totalClassesSelectedDay = 0.obs;
  final pendingClassesSelectedDay = 0.obs;
  final totalSubjects = 0.obs;
  final totalClassrooms = 0.obs;

  String get _selectedDayName => DateFormat('EEEE').format(selectedDate.value);

  @override
  void onInit() {
    super.onInit();
    fetchDashboardData();
  }

  void updateSelectedDate(DateTime date) {
    final newDateOnly = DateTime(date.year, date.month, date.day);
    final currentSelectedDateOnly = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);

    if (newDateOnly != currentSelectedDateOnly) {
      selectedDate.value = date;
      fetchDashboardData();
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

      await Future.wait([
        _fetchScheduleAndSlots(runningYear, teacherId),
        _fetchActiveQuizzesAndTasks(runningYear, teacherId),
      ]);
    } catch (e) {
      debugPrint("Error loading teacher dashboard: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchTeacherStatsAndCaches(String runningYear, String teacherId) async {
    _classroomNameMap.clear();
    _subjectNameMap.clear();
    _classToSubjectIdsMap.clear();

    final assignmentSnapshot = await dbRefs.teachingAssignmentRef.where('teacher_id', isEqualTo: teacherId).where('running_year', isEqualTo: runningYear).get();

    final uniqueSubjectIds = <String>{};
    final uniqueClassroomIds = <String>{};

    for (var doc in assignmentSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final subjectId = data['subject_id'] as String?;
      final classroomId = data['classroom_id'] as String?;

      if (subjectId != null) uniqueSubjectIds.add(subjectId);
      if (classroomId != null) {
        uniqueClassroomIds.add(classroomId);
        _classToSubjectIdsMap.update(classroomId, (list) {
          if (subjectId != null && !list.contains(subjectId)) list.add(subjectId);
          return list;
        }, ifAbsent: () => subjectId != null ? [subjectId] : []);
      }
    }

    final subjects = await FirebaseService.getItemsByListId<SubjectModel>(
      collectionRef: dbRefs.subjectRef,
      listIds: uniqueSubjectIds.toList(),
      fromFirestore: SubjectModel.fromFirestore,
    );

    final classrooms = await FirebaseService.getItemsByListId<ClassroomModel>(
      collectionRef: dbRefs.classroomRef,
      listIds: uniqueClassroomIds.toList(),
      fromFirestore: ClassroomModel.fromFirestore,
    );

    for (var s in subjects) {
      _subjectNameMap[s.id ?? 'xxx'] = s.name ?? '';
    }
    for (var c in classrooms) {
      _classroomNameMap[c.id ?? 'xxx'] = c.name ?? '';
    }

    totalSubjects.value = uniqueSubjectIds.length;
    totalClassrooms.value = uniqueClassroomIds.length;
  }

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

    // 2. Fetch Schedule Slots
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

    // 3. Fetch Attendance Data for this day to check what is completed
    final attendanceSet = await _fetchAttendanceSet(teacherId);

    // 4. Process Slots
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

      // Check if attendance is taken for this specific slot
      final isAttendanceTaken = attendanceSet.contains(slotNum);

      scheduleSlots.add(
        TeacherScheduleSlotData(
          id: '${slot.day}_${slot.slotNumber}',
          subjectName: _subjectNameMap[slot.subjectId] ?? 'Unknown Subject',
          classroomName: _classroomNameMap[slot.classroomId] ?? 'Unknown Class',
          timeRange: timeRange,
          status: status,
          slotNumber: slotNum,
          isAttendanceTaken: isAttendanceTaken,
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

  // Fetch set of slot numbers where attendance was taken for the selected date
  Future<Set<int>> _fetchAttendanceSet(String teacherId) async {
    try {
      final dateStart = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);
      final dateEnd = dateStart.add(const Duration(days: 1));

      // Assuming 'subject_attendance' collection is available.
      // If dbRefs.subjectAttendanceRef is not defined in your snippets, use raw collection:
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
      debugPrint("Error fetching attendance: $e");
      return {};
    }
  }

  Future<void> _fetchActiveQuizzesAndTasks(String runningYear, String teacherId) async {
    activeActivities.clear();
    final assignedClassIds = _classroomNameMap.keys.toList();
    if (assignedClassIds.isEmpty) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final threeDaysFromNow = today.add(const Duration(days: 3));
    final sevenDaysFromNow = today.add(const Duration(days: 7));

    final List<ActivityType> targetTypes = [ActivityType.quiz, ActivityType.task];

    final snapshot = await dbRefs.activityRef.where('type', whereIn: targetTypes.map((t) => Activity.activityTypeString(t)).toList()).get();

    final List<Activity> activities = snapshot.docs.map((doc) => Activity.fromFirebase(doc)).toList();

    Set<String> requiredClassIds = {};
    for (var activity in activities) {
      if (activity.assignedClassIds != null) {
        requiredClassIds.addAll(activity.assignedClassIds!.where((id) => assignedClassIds.contains(id)));
      }
    }

    for (var classId in requiredClassIds) {
      if (!_classStudentCountMap.containsKey(classId)) {
        try {
          final students = await UserService.getStudentByClass(classId);
          _classStudentCountMap[classId] = students.length;
        } catch (e) {
          debugPrint("Error fetching students for class $classId: $e");
          _classStudentCountMap[classId] = 0;
        }
      }
    }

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

        String subjectName = 'N/A';
        final subjectIdsInClass = _classToSubjectIdsMap[classId];
        if (subjectIdsInClass != null && subjectIdsInClass.isNotEmpty) {
          subjectName = _subjectNameMap[subjectIdsInClass.first] ?? 'N/A';
        }

        final totalStudents = _classStudentCountMap[classId] ?? 0;
        final submittedCount = await _fetchSubmissionCount(activity.type, activity.id, classId);

        activeActivities.add(
          TeacherActivityInsight(
            id: '${activity.id}_$classId',
            title: activity.title,
            type: activity.type,
            classroomName: _classroomNameMap[classId] ?? 'Unknown Class',
            subjectName: subjectName,
            dueDate: dueDate,
            status: status,
            submittedCount: submittedCount,
            totalStudents: totalStudents,
          ),
        );
      }
    }

    activeActivities.sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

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
