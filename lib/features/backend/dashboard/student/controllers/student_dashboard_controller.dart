// student_dashboard_controller.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

enum ScheduleStatus { passed, inProgress, upcoming }

enum ActivityDueStatus { passed, nearDue, dueToday, upcoming }

enum StudentSubmissionStatus {
  pending,
  missed,
  submitted,
  graded,
  rejected,
  unknown,
}

/// Catatan tanggal ketika siswa tidak hadir (Alpha / Sakit / Izin) pada suatu Mata Pelajaran
class StudentSubjectAbsenceRecord {
  final DateTime date;
  final String status; // 'absent', 'sick', 'permission'
  final String slotInfo;
  final String? note;

  StudentSubjectAbsenceRecord({
    required this.date,
    required this.status,
    required this.slotInfo,
    this.note,
  });
}

/// Rekapitulasi kehadiran per Mata Pelajaran untuk siswa
class StudentSubjectAttendanceSummary {
  final String subjectId;
  final String subjectName;
  int totalSessions = 0;
  int presentCount = 0;
  int sickCount = 0;
  int permissionCount = 0;
  int absentCount = 0;
  final List<StudentSubjectAbsenceRecord> absenceRecords = [];

  StudentSubjectAttendanceSummary({
    required this.subjectId,
    required this.subjectName,
  });

  int get nonPresentCount => absentCount + sickCount + permissionCount;
  bool get hasAbsence => nonPresentCount > 0;

  double get attendancePercentage {
    if (totalSessions == 0) return 100.0;
    final double earned = presentCount + ((sickCount + permissionCount) * 0.5);
    return ((earned / totalSessions) * 100.0).clamp(0.0, 100.0);
  }
}

/// Catatan hari tidak hadir / terlambat pada Absensi Sekolah (Institution Attendance)
class StudentSchoolAbsenceDay {
  final DateTime date;
  final String status; // 'absent', 'sick', 'permission', 'late'
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String? note;

  StudentSchoolAbsenceDay({
    required this.date,
    required this.status,
    this.checkInTime,
    this.checkOutTime,
    this.note,
  });
}

class StudentScheduleSlotData {
  final String id;
  final String subjectId;
  final String subjectName;
  final String classroomId;
  final String classroomName;
  final TimeRange timeRange;
  final ScheduleStatus status;
  final int slotNumber;
  final bool isAttendanceTaken;
  final String? attendanceStatus;
  final String? note;

  StudentScheduleSlotData({
    required this.id,
    this.subjectId = '',
    required this.subjectName,
    this.classroomId = '',
    required this.classroomName,
    required this.timeRange,
    required this.status,
    required this.slotNumber,
    required this.isAttendanceTaken,
    this.attendanceStatus,
    this.note,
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

  final RxString subjectName;
  final RxString studyProgramName;
  final Rx<StudentSubmissionStatus> submissionStatus;
  final RxnString scoreText;
  final RxnString feedbackText;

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
    String? initialScore,
    String? initialFeedback,
  }) : subjectName = (initialSubject ?? 'Mata Pelajaran').obs,
       studyProgramName = (initialProgram ?? '').obs,
       submissionStatus = (initialStatus ?? StudentSubmissionStatus.unknown).obs,
       scoreText = RxnString(initialScore),
       feedbackText = RxnString(initialFeedback);

  bool get isStatusLoaded => submissionStatus.value != StudentSubmissionStatus.unknown;

  bool get isMissed => submissionStatus.value == StudentSubmissionStatus.missed || (submissionStatus.value == StudentSubmissionStatus.pending && status == ActivityDueStatus.passed);

  bool get isNeedToDo => (submissionStatus.value == StudentSubmissionStatus.pending || submissionStatus.value == StudentSubmissionStatus.rejected) && status != ActivityDueStatus.passed;

  bool get isCompleted => submissionStatus.value == StudentSubmissionStatus.submitted || submissionStatus.value == StudentSubmissionStatus.graded;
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

  // --- Filter Tab Tugas & Kuis Siswa ---
  // 'need_to_do' (Perlu Dikerjakan) | 'missed' (Terlewat) | 'completed' (Selesai)
  final activeTaskFilter = 'need_to_do'.obs;

  // --- Main State ---
  final isLoading = true.obs;
  final updatingDate = false.obs;
  final selectedDate = DateTime.now().obs;

  final RxList<StudentScheduleSlotData> scheduleSlots = <StudentScheduleSlotData>[].obs;
  final RxList<StudentActivityInsight> activeActivities = <StudentActivityInsight>[].obs;
  final RxList<StudentSubjectAttendanceSummary> subjectAttendanceSummaries = <StudentSubjectAttendanceSummary>[].obs;
  final RxList<DayConfig> _dayConfigs = <DayConfig>[].obs;

  // --- Penugasan Petugas Custom Attendance untuk Siswa ---
  final RxList<CustomAttendanceSessionModel> assignedOfficerSessions = <CustomAttendanceSessionModel>[].obs;
  final RxList<CustomAttendanceSessionModel> todayOfficerSessions = <CustomAttendanceSessionModel>[].obs;

  bool get isCustomAttendanceOfficer => userController.isAttendanceOfficer || assignedOfficerSessions.isNotEmpty;

  bool get hasTodayOfficerSession => userController.isAttendanceOfficer || todayOfficerSessions.isNotEmpty;

  bool canRecapCustomSession(CustomAttendanceSessionModel session) {
    final uid = userController.userData.value?.id;
    final role = userController.userData.value?.role;
    return session.canUserOverrideOrRecap(uid, role);
  }

  // --- Caches for Instant 0ms Filtering ---
  final Map<String, String> _subjectNameMap = {};
  StudentAdmissionModel? _currentAdmission;
  String _cachedClassroomName = 'Kelas Saya';
  List<ScheduleSlot> _cachedClassroomTimetable = [];
  List<SubjectAttendanceModel> _cachedAttendanceDocs = [];

  final selectedAttendanceRange = Rx<DateTimeRange>(
    DateTimeRange(
      start: DateTime.now().subtract(const Duration(days: 180)),
      end: DateTime.now().add(const Duration(days: 180)),
    ),
  );

  // --- Summary Stats ---
  final totalClassesSelectedDay = 0.obs;
  final pendingClassesSelectedDay = 0.obs;
  final pendingTasks = 0.obs;
  final pendingQuizzes = 0.obs;
  final missedTasksCount = 0.obs;
  final missedQuizzesCount = 0.obs;
  final completedActivitiesCount = 0.obs;

  int get totalNeedToDoCount => pendingTasks.value + pendingQuizzes.value;
  int get totalMissedCount => missedTasksCount.value + missedQuizzesCount.value;

  // --- Subject Attendance Counters (For Donut PieChart) ---
  final totalSubjectSessionsCount = 0.obs;
  final totalSubjectPresentCount = 0.obs;
  final totalSubjectSickCount = 0.obs;
  final totalSubjectPermitCount = 0.obs;
  final totalSubjectAbsentCount = 0.obs;

  // --- Monthly School Attendance Counters & Non-Present Days ---
  final selectedSchoolAttendanceMonth = DateTime.now().obs;
  final monthlyPresentDays = 0.obs;
  final monthlyLateDays = 0.obs;
  final monthlySickPermitDays = 0.obs;
  final monthlyAbsentDays = 0.obs;
  final monthlySchoolAttendanceRate = 100.0.obs;
  final monthlySchoolNonPresentDays = <StudentSchoolAbsenceDay>[].obs;

  // --- Performance Stats ---
  final performanceMetrics = <String, double>{
    'Attendance': 100.0,
    'Quiz': 100.0,
    'Task': 100.0,
  }.obs;

  final filteredAttendanceStats = <DateTime, Map<String, int>>{}.obs;

  String get _selectedDayName => DateFormat('EEEE', 'en_US').format(selectedDate.value);
  String get _currentClassroomId => _currentAdmission?.classroomId ?? '';
  String get currentClassroomName => _cachedClassroomName;
  String get runningYear => institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';

  /// Daftar Mata Pelajaran yang pernah tidak dihadiri siswa
  List<StudentSubjectAttendanceSummary> get subjectsWithAbsences {
    return subjectAttendanceSummaries.where((s) => s.hasAbsence).toList();
  }

  /// Daftar Tugas & Kuis sesuai tab yang dipilih siswa
  List<StudentActivityInsight> get filteredActivities {
    final f = activeTaskFilter.value;
    if (f == 'need_to_do') {
      final list = activeActivities.where((a) => a.isNeedToDo).toList();
      list.sort((a, b) => a.dueDate.compareTo(b.dueDate));
      return list;
    } else if (f == 'missed') {
      final list = activeActivities.where((a) => a.isMissed).toList();
      list.sort((a, b) => b.dueDate.compareTo(a.dueDate));
      return list;
    } else if (f == 'completed') {
      final list = activeActivities.where((a) => a.isCompleted).toList();
      list.sort((a, b) => b.dueDate.compareTo(a.dueDate));
      return list;
    }
    return activeActivities;
  }

  @override
  void onInit() {
    super.onInit();
    fetchDashboardData();
  }

  void setTaskFilter(String filter) {
    activeTaskFilter.value = filter;
  }

  void stepSelectedDate(int daysDelta) {
    updateSelectedDate(selectedDate.value.add(Duration(days: daysDelta)));
  }

  // ===========================================================================
  // 🔹 1. INSTANT DATE SWITCHING (0ms IN-MEMORY FROM CACHED TIMETABLE)
  // ===========================================================================
  void updateSelectedDate(DateTime date) async {
    final newDateOnly = DateTime(date.year, date.month, date.day);
    final currentSelectedDateOnly = DateTime(
      selectedDate.value.year,
      selectedDate.value.month,
      selectedDate.value.day,
    );

    if (newDateOnly != currentSelectedDateOnly) {
      selectedDate.value = newDateOnly;
      final studentId = userController.userData.value?.id;
      if (_cachedClassroomTimetable.isNotEmpty && studentId != null) {
        _buildScheduleSlotsFromCache(studentId);
      } else if (_currentAdmission != null && studentId != null) {
        updatingDate.value = true;
        try {
          await _fetchUnifiedScheduleAndSubjectAttendance(
            runningYear,
            _currentClassroomId,
            studentId,
          );
        } finally {
          updatingDate.value = false;
        }
      }
    }
  }

  void updateAttendanceFilter(DateTimeRange? range) {
    if (range != null) {
      selectedAttendanceRange.value = range;
      _processAttendanceStats();
    }
  }

  // ===========================================================================
  // 🔹 2. PARALLELIZED MAIN DASHBOARD FETCH (MAXIMIZED SPEED, ZERO DUPLICATES)
  // ===========================================================================
  Future<void> fetchDashboardData() async {
    isLoading.value = true;
    final year = runningYear;
    final studentId = userController.userData.value?.id;

    if (studentId == null) {
      isLoading.value = false;
      return;
    }

    try {
      // Gelombang 1: Ambil admission siswa, konfigurasi jam, & sesi petugas custom attendance secara paralel
      final Future<void> admissionFuture = _fetchStudentAdmission(year, studentId);
      final Future<void> dayConfigFuture = _ensureDayConfigs(year);
      final Future<void> officerSessionsFuture = _fetchAssignedOfficerSessions(studentId);

      await Future.wait<dynamic>([
        admissionFuture,
        dayConfigFuture,
        officerSessionsFuture,
      ]);

      if (_currentAdmission != null && _currentClassroomId.isNotEmpty) {
        // Ambil nama kelas & daftar mata pelajaran kelas terlebih dahulu
        await _fetchClassroomAndSubjects(year, _currentClassroomId);

        // Gelombang 2: Ambil jadwal+absensi mapel, tugas/kuis+nilai, dan absensi sekolah bulanan secara PARALEL (Tanpa duplikasi!)
        final Future<void> schedFuture = _fetchUnifiedScheduleAndSubjectAttendance(
          year,
          _currentClassroomId,
          studentId,
        );
        final Future<void> actFuture = _fetchUnifiedActivitiesAndPerformance(
          year,
          studentId,
          _currentClassroomId,
        );
        final Future<void> schoolAttFuture = _fetchMonthlySchoolAttendance(studentId);

        await Future.wait<dynamic>([
          schedFuture,
          actFuture,
          schoolAttFuture,
        ]);
      } else {
        await _fetchMonthlySchoolAttendance(studentId);
      }
    } catch (e) {
      debugPrint("Error loading student dashboard: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchAssignedOfficerSessions(String studentId) async {
    try {
      final snap = await dbRefs.customAttendancesRef.where('is_closed', isEqualTo: false).get();

      final today = DateTime.now();
      final List<CustomAttendanceSessionModel> allAssigned = [];
      final List<CustomAttendanceSessionModel> activeToday = [];

      for (final doc in snap.docs) {
        final session = CustomAttendanceSessionModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        if (session.isAssignedOfficer(studentId)) {
          allAssigned.add(session);
          if (session.isActiveOnDate(today)) {
            activeToday.add(session);
          }
        }
      }

      assignedOfficerSessions.assignAll(allAssigned);
      todayOfficerSessions.assignAll(activeToday);
    } catch (e) {
      debugPrint("Error fetching student assigned officer sessions: $e");
    }
  }

  Future<void> fetchAttendanceHistory() async {
    final studentId = userController.userData.value?.id;
    if (studentId == null || _currentAdmission == null) return;
    await _fetchUnifiedScheduleAndSubjectAttendance(
      runningYear,
      _currentClassroomId,
      studentId,
    );
  }

  Future<void> _fetchStudentAdmission(
    String year,
    String studentId,
  ) async {
    final snapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: studentId).where('running_year', isEqualTo: year).where('admission_status', isEqualTo: 'active').limit(1).get();

    if (snapshot.docs.isNotEmpty) {
      _currentAdmission = StudentAdmissionModel.fromFirestore(
        snapshot.docs.first,
      );
    }
  }

  Future<void> _ensureDayConfigs(String year) async {
    if (_dayConfigs.isNotEmpty) return;
    final days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    try {
      final settingsDoc = await dbRefs.scheduleRef.doc(year).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          _dayConfigs.value = (data['dayConfigs'] as List<dynamic>).map((json) => DayConfig.fromJson(json)).toList();
        }
      }
    } catch (_) {}
    if (_dayConfigs.isEmpty) {
      _dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
    }
    for (var config in _dayConfigs) {
      config.ensureTimeRanges();
    }
  }

  Future<void> _fetchClassroomAndSubjects(
    String year,
    String classroomId,
  ) async {
    _subjectNameMap.clear();

    final results = await Future.wait<dynamic>([
      dbRefs.classroomRef.doc(classroomId).get(),
      dbRefs.teachingAssignmentRef.where('classroom_id', isEqualTo: classroomId).where('running_year', isEqualTo: year).get(),
    ]);

    final roomDoc = results[0] as DocumentSnapshot;
    final assignmentSnapshot = results[1] as QuerySnapshot;

    if (roomDoc.exists) {
      final room = ClassroomModel.fromFirestore(
        roomDoc as DocumentSnapshot<Map<String, dynamic>>,
      );
      _cachedClassroomName = room.name ?? 'Kelas Saya';
    }

    final uniqueSubjectIds = <String>{};
    for (var doc in assignmentSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final subjectId = data['subject_id'] as String?;
      if (subjectId != null && subjectId.isNotEmpty) {
        uniqueSubjectIds.add(subjectId);
      }
    }

    if (uniqueSubjectIds.isNotEmpty) {
      final subjects = await FirebaseService.getItemsByListId<SubjectModel>(
        collectionRef: dbRefs.subjectRef,
        listIds: uniqueSubjectIds.toList(),
        fromFirestore: SubjectModel.fromFirestore,
      );
      for (var s in subjects) {
        _subjectNameMap[s.id ?? 'xxx'] = s.name ?? 'Mata Pelajaran';
      }
    }
  }

  // ===========================================================================
  // 🔹 3. UNIFIED SCHEDULE + SUBJECT ATTENDANCE (1 QUERY INSTEAD OF 3!)
  // ===========================================================================
  Future<void> _fetchUnifiedScheduleAndSubjectAttendance(
    String year,
    String classroomId,
    String studentId,
  ) async {
    try {
      final results = await Future.wait<dynamic>([
        dbRefs.scheduleRef.doc(year).collection('timeslot').where('classroomId', isEqualTo: classroomId).get(),
        dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroomId).where('running_year', isEqualTo: year).get(),
      ]);

      final schedSnap = results[0] as QuerySnapshot;
      final attSnap = results[1] as QuerySnapshot;

      _cachedClassroomTimetable = schedSnap.docs
          .map((doc) {
            final mapData = doc.data() as Map<String, dynamic>;
            final s = ScheduleSlot.fromJson(mapData);
            s.slotNumber = mapData['slotNumber'] as int?;
            return s;
          })
          .where((s) => !s.isEmpty)
          .toList();

      _cachedAttendanceDocs = attSnap.docs
          .map(
            (doc) => SubjectAttendanceModel.fromFirestore(
              doc as DocumentSnapshot<Map<String, dynamic>>,
            ),
          )
          .toList();

      // 1. Bangun Jadwal Hari Terpilih (0ms)
      _buildScheduleSlotsFromCache(studentId);

      // 2. Hitung Rekap per Mata Pelajaran + Daftar Hari Tidak Hadir per Mapel (0ms)
      _computeSubjectBreakdownFromCache(studentId);

      // 3. Hitung Statistik Rentang Waktu (0ms)
      _processAttendanceStats();
    } catch (e) {
      debugPrint("Error in _fetchUnifiedScheduleAndSubjectAttendance: $e");
    }
  }

  void _buildScheduleSlotsFromCache(String studentId) {
    scheduleSlots.clear();
    final rawSlots = _cachedClassroomTimetable.where((s) => s.day == _selectedDayName).toList();

    if (rawSlots.isEmpty) {
      totalClassesSelectedDay.value = 0;
      pendingClassesSelectedDay.value = 0;
      return;
    }

    final selDate = selectedDate.value;
    final Map<int, String> attendanceMap = {};
    final Map<int, String?> noteMap = {};

    for (var data in _cachedAttendanceDocs) {
      final dt = data.dateTime?.toDate();
      if (dt == null) continue;
      if (dt.year == selDate.year && dt.month == selDate.month && dt.day == selDate.day) {
        if (data.attendanceData != null && data.attendanceData!.containsKey(studentId)) {
          final studentData = data.attendanceData![studentId];
          String status = 'present';
          String? sNote;
          if (studentData is Map) {
            status = studentData['status']?.toString().toLowerCase() ?? 'present';
            sNote = studentData['note']?.toString();
          } else if (studentData is String) {
            status = studentData.toLowerCase();
          }
          for (var slot in (data.slotNumbers ?? <int>[])) {
            attendanceMap[slot] = status;
            noteMap[slot] = (sNote ?? '').isNotEmpty ? sNote : data.note;
          }
        }
      }
    }

    final now = DateTime.now();
    final isToday = selDate.year == now.year && selDate.month == now.month && selDate.day == now.day;
    final isPastDate = selDate.isBefore(DateTime(now.year, now.month, now.day));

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

        if (nowMinutes > endMinutes) {
          status = ScheduleStatus.passed;
        } else if (nowMinutes >= startMinutes && nowMinutes <= endMinutes) {
          status = ScheduleStatus.inProgress;
        } else {
          status = ScheduleStatus.upcoming;
        }
      }

      scheduleSlots.add(
        StudentScheduleSlotData(
          id: '${slot.day}_${slot.slotNumber}',
          subjectId: slot.subjectId ?? '',
          subjectName: _subjectNameMap[slot.subjectId] ?? 'Mata Pelajaran',
          classroomId: _currentClassroomId,
          classroomName: _cachedClassroomName,
          timeRange: timeRange,
          status: status,
          slotNumber: slotNum,
          isAttendanceTaken: attendanceMap.containsKey(slotNum),
          attendanceStatus: attendanceMap[slotNum],
          note: noteMap[slotNum],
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

  void _computeSubjectBreakdownFromCache(String studentId) {
    int totalSessions = 0;
    int totPresent = 0;
    int totSick = 0;
    int totPermit = 0;
    int totAbsent = 0;
    double earnedPoints = 0.0;

    final Map<String, StudentSubjectAttendanceSummary> subjMap = {};
    _subjectNameMap.forEach((sid, sName) {
      subjMap[sid] = StudentSubjectAttendanceSummary(
        subjectId: sid,
        subjectName: sName,
      );
    });

    for (var data in _cachedAttendanceDocs) {
      final sid = data.subjectId ?? 'unknown';
      if (data.attendanceData != null && data.attendanceData!.containsKey(studentId)) {
        totalSessions++;

        final subjItem = subjMap.putIfAbsent(
          sid,
          () => StudentSubjectAttendanceSummary(
            subjectId: sid,
            subjectName: _subjectNameMap[sid] ?? 'Mata Pelajaran',
          ),
        );
        subjItem.totalSessions++;

        final raw = data.attendanceData![studentId];
        String status = 'present';
        String? studentNote;
        if (raw is Map) {
          status = (raw['status'] ?? 'present').toString().toLowerCase();
          studentNote = raw['note']?.toString();
        } else if (raw is String) {
          status = raw.toLowerCase();
        }

        final dt = data.dateTime?.toDate() ?? DateTime.now();
        final slots = List<int>.from(data.slotNumbers ?? [])..sort();
        final slotInfoStr = slots.isNotEmpty ? 'Jam ke-${slots.join(",")}' : 'Sesi Kelas';

        if (status == 'present') {
          earnedPoints += 1.0;
          totPresent++;
          subjItem.presentCount++;
        } else {
          if (status == 'sick') {
            earnedPoints += 0.5;
            totSick++;
            subjItem.sickCount++;
          } else if (status == 'permission' || status == 'permit') {
            earnedPoints += 0.5;
            totPermit++;
            subjItem.permissionCount++;
          } else {
            totAbsent++;
            subjItem.absentCount++;
          }

          subjItem.absenceRecords.add(
            StudentSubjectAbsenceRecord(
              date: dt,
              status: status == 'permit' ? 'permission' : status,
              slotInfo: slotInfoStr,
              note: (studentNote ?? '').isNotEmpty ? studentNote : data.note,
            ),
          );
        }
      }
    }

    for (var s in subjMap.values) {
      s.absenceRecords.sort((a, b) => b.date.compareTo(a.date));
    }

    totalSubjectSessionsCount.value = totalSessions;
    totalSubjectPresentCount.value = totPresent;
    totalSubjectSickCount.value = totSick;
    totalSubjectPermitCount.value = totPermit;
    totalSubjectAbsentCount.value = totAbsent;

    final sortedList = subjMap.values.toList()
      ..sort((a, b) {
        final absCmp = b.absentCount.compareTo(a.absentCount);
        if (absCmp != 0) return absCmp;
        final nonPresCmp = b.nonPresentCount.compareTo(a.nonPresentCount);
        if (nonPresCmp != 0) return nonPresCmp;
        return b.totalSessions.compareTo(a.totalSessions);
      });

    subjectAttendanceSummaries.assignAll(sortedList);

    performanceMetrics['Attendance'] = totalSessions == 0 ? 100.0 : (earnedPoints / totalSessions) * 100.0;
  }

  // ===========================================================================
  // 🔹 4. UNIFIED ACTIVITIES, SCORES, DUE & MISSED TASKS/QUIZZES (NO N+1!)
  // ===========================================================================
  Future<void> _fetchUnifiedActivitiesAndPerformance(
    String year,
    String studentId,
    String classroomId,
  ) async {
    try {
      activeActivities.clear();

      // Jalankan 3 query secara paralel sekaligus (Tanpa N+1 loop per kartu!)
      final results = await Future.wait<dynamic>([
        dbRefs.activityRef
            .where('assignedClassIds', arrayContains: classroomId)
            .where(
              'type',
              whereIn: [
                Activity.activityTypeString(ActivityType.quiz),
                Activity.activityTypeString(ActivityType.task),
              ],
            )
            .get(),
        dbRefs.quizResultRef.where('userId', isEqualTo: studentId).get(),
        dbRefs.taskSubmissionsRef.where('studentIds', arrayContains: studentId).get(),
      ]);

      final activitySnapshot = results[0] as QuerySnapshot;
      final quizResultsSnapshot = results[1] as QuerySnapshot;
      final taskSubSnapshot = results[2] as QuerySnapshot;

      final Map<String, QuizResultModel> bestQuizAttemptMap = {};
      final Map<String, double> bestQuizPercentageMap = {};
      for (var doc in quizResultsSnapshot.docs) {
        final result = QuizResultModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        final actId = result.activityId ?? '';
        if (actId.isEmpty) continue;

        double pct = result.markPercentage ?? 0.0;
        if (pct == 0.0 && (result.maxMark ?? 0) > 0) {
          pct = ((result.totalMark ?? 0) / result.maxMark!) * 100.0;
        }
        if (!bestQuizPercentageMap.containsKey(actId) || pct >= bestQuizPercentageMap[actId]!) {
          bestQuizPercentageMap[actId] = pct;
          bestQuizAttemptMap[actId] = result;
        }
      }

      final Map<String, TaskSubmission> taskSubmissionMap = {};
      for (var doc in taskSubSnapshot.docs) {
        final sub = TaskSubmission.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        final actId = sub.activityId ?? '';
        if (actId.isNotEmpty) {
          taskSubmissionMap[actId] = sub;
        }
      }

      final List<Activity> activities = activitySnapshot.docs
          .map(
            (doc) => Activity.fromFirebase(
              doc as DocumentSnapshot<Map<String, dynamic>>,
            ),
          )
          .toList();

      final Set<String> studyProgramIds = activities.map((a) => a.studyProgramId).where((id) => id.isNotEmpty).toSet();
      final Map<String, StudyProgram> studyProgramMap = {};

      if (studyProgramIds.isNotEmpty) {
        final studyPrograms = await FirebaseService.getItemsByListId<StudyProgram>(
          collectionRef: dbRefs.studyProgramRef,
          listIds: studyProgramIds.toList(),
          fromFirestore: StudyProgram.fromFirestore,
        );
        final Set<String> missingSubjIds = {};
        for (var sp in studyPrograms) {
          studyProgramMap[sp.id] = sp;
          if (!_subjectNameMap.containsKey(sp.subjectId)) {
            missingSubjIds.add(sp.subjectId);
          }
        }
        if (missingSubjIds.isNotEmpty) {
          final extraSubjects = await FirebaseService.getItemsByListId<SubjectModel>(
            collectionRef: dbRefs.subjectRef,
            listIds: missingSubjIds.toList(),
            fromFirestore: SubjectModel.fromFirestore,
          );
          for (var s in extraSubjects) {
            if ((s.id ?? '').isNotEmpty) {
              _subjectNameMap[s.id!] = s.name ?? 'Mata Pelajaran';
            }
          }
        }
      }

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final threeDaysFromNow = today.add(const Duration(days: 3));

      int assignedQuizCount = 0;
      int assignedTaskCount = 0;
      double totalQuizScore = 0.0;
      double totalTaskScore = 0.0;

      int needTasks = 0;
      int needQuizzes = 0;
      int missTasks = 0;
      int missQuizzes = 0;
      int compCount = 0;

      final List<StudentActivityInsight> allInsights = [];

      for (var activity in activities) {
        final actId = activity.id;
        if (actId.isEmpty) continue;

        final isQuiz = activity.type == ActivityType.quiz;
        if (isQuiz) {
          assignedQuizCount++;
          totalQuizScore += (bestQuizPercentageMap[actId] ?? 0.0);
        } else {
          assignedTaskCount++;
          final sub = taskSubmissionMap[actId];
          if (sub != null && sub.status?.toLowerCase() == 'accepted') {
            totalTaskScore += (sub.grade ?? 0).toDouble();
          }
        }

        DateTime dueDate = now.add(const Duration(days: 7));
        if (activity.classSchedules != null && activity.classSchedules![classroomId] != null) {
          final dueTs = activity.classSchedules![classroomId]!['endTime'];
          if (dueTs is Timestamp) {
            dueDate = dueTs.toDate();
          }
        }

        final dueDateTime = DateTime(dueDate.year, dueDate.month, dueDate.day);
        ActivityDueStatus dueStatus;
        if (dueDate.isBefore(now)) {
          dueStatus = ActivityDueStatus.passed;
        } else if (dueDateTime.isAtSameMomentAs(today)) {
          dueStatus = ActivityDueStatus.dueToday;
        } else if (dueDateTime.isBefore(threeDaysFromNow)) {
          dueStatus = ActivityDueStatus.nearDue;
        } else {
          dueStatus = ActivityDueStatus.upcoming;
        }

        StudentSubmissionStatus subStatus = StudentSubmissionStatus.pending;
        String? scoreStr;
        String? feedbackStr;

        if (isQuiz) {
          final bestAttempt = bestQuizAttemptMap[actId];
          if (bestAttempt != null) {
            if (bestAttempt.status == null || bestAttempt.isValidated != true) {
              subStatus = StudentSubmissionStatus.submitted;
            } else {
              subStatus = StudentSubmissionStatus.graded;
              final pct = bestAttempt.markPercentage ?? 0.0;
              scoreStr = '${pct.toStringAsFixed(0)}%';
            }
          } else if (dueStatus == ActivityDueStatus.passed) {
            subStatus = StudentSubmissionStatus.missed;
          } else {
            subStatus = StudentSubmissionStatus.pending;
          }
        } else {
          final sub = taskSubmissionMap[actId];
          if (sub != null) {
            final st = sub.status?.toLowerCase();
            feedbackStr = (sub.feedback ?? '').isNotEmpty ? sub.feedback : null;
            if (st == 'accepted') {
              subStatus = StudentSubmissionStatus.graded;
              scoreStr = '${sub.grade ?? 0}/100';
            } else if (st == 'rejected') {
              subStatus = StudentSubmissionStatus.rejected;
            } else {
              subStatus = StudentSubmissionStatus.submitted;
            }
          } else if (dueStatus == ActivityDueStatus.passed) {
            subStatus = StudentSubmissionStatus.missed;
          } else {
            subStatus = StudentSubmissionStatus.pending;
          }
        }

        final progId = activity.studyProgramId;
        final sp = studyProgramMap[progId];
        final resolvedSubjName = sp != null ? (_subjectNameMap[sp.subjectId] ?? 'Mata Pelajaran') : (_subjectNameMap[progId] ?? 'Mata Pelajaran');

        final insight = StudentActivityInsight(
          id: '${actId}_$classroomId',
          activityId: actId,
          title: activity.title,
          type: activity.type,
          classroomId: classroomId,
          studyProgramId: progId,
          dueDate: dueDate,
          status: dueStatus,
          initialSubject: resolvedSubjName,
          initialProgram: sp?.name ?? '',
          initialStatus: subStatus,
          initialScore: scoreStr,
          initialFeedback: feedbackStr,
        );

        if (insight.isNeedToDo) {
          if (isQuiz) {
            needQuizzes++;
          } else {
            needTasks++;
          }
        } else if (insight.isMissed) {
          if (isQuiz) {
            missQuizzes++;
          } else {
            missTasks++;
          }
        } else if (insight.isCompleted) {
          compCount++;
        }

        allInsights.add(insight);
      }

      pendingTasks.value = needTasks;
      pendingQuizzes.value = needQuizzes;
      missedTasksCount.value = missTasks;
      missedQuizzesCount.value = missQuizzes;
      completedActivitiesCount.value = compCount;

      if ((needTasks + needQuizzes) == 0 && (missTasks + missQuizzes) > 0) {
        activeTaskFilter.value = 'missed';
      } else if ((needTasks + needQuizzes) > 0) {
        activeTaskFilter.value = 'need_to_do';
      }

      allInsights.sort((a, b) => a.dueDate.compareTo(b.dueDate));
      activeActivities.assignAll(allInsights);

      performanceMetrics['Quiz'] = assignedQuizCount == 0 ? 100.0 : (totalQuizScore / assignedQuizCount);
      performanceMetrics['Task'] = assignedTaskCount == 0 ? 100.0 : (totalTaskScore / assignedTaskCount);
    } catch (e) {
      debugPrint("Error in _fetchUnifiedActivitiesAndPerformance: $e");
    }
  }

  // ===========================================================================
  // 🔹 5. MONTHLY SCHOOL ATTENDANCE (INSTITUTION ATTENDANCE RECAP)
  // ===========================================================================
  Future<void> _fetchMonthlySchoolAttendance(String studentId) async {
    monthlySchoolNonPresentDays.clear();
    final year = selectedSchoolAttendanceMonth.value.year;
    final month = selectedSchoolAttendanceMonth.value.month;

    final startTs = Timestamp.fromDate(DateTime(year, month, 1, 0, 0, 0));
    final lastDay = DateTime(year, month + 1, 0).day;
    final endTs = Timestamp.fromDate(
      DateTime(year, month, lastDay, 23, 59, 59),
    );

    try {
      final snapshot = await dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: startTs).where('date', isLessThanOrEqualTo: endTs).get();

      int pres = 0;
      int lateC = 0;
      int sp = 0;
      int abs = 0;
      final List<StudentSchoolAbsenceDay> nonPresentList = [];

      for (var doc in snapshot.docs) {
        final recap = InstitutionAttendanceRecapModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        if (recap.attendanceData.containsKey(studentId)) {
          final detail = recap.attendanceData[studentId]!;
          final status = detail.finalStatus.toLowerCase();
          final inStatus = detail.checkIn.status.toLowerCase();
          final isLate = status == 'late' || inStatus == 'late' || inStatus == 'late_and_early';

          if ((status == 'present' || status == 'early') && !isLate) {
            pres++;
          } else if (isLate) {
            lateC++;
          } else if (status == 'sick' || status == 'permission') {
            sp++;
          } else if (status == 'absent') {
            abs++;
          }

          if (status == 'absent' || status == 'sick' || status == 'permission' || isLate) {
            nonPresentList.add(
              StudentSchoolAbsenceDay(
                date: recap.date.toDate(),
                status: isLate && status == 'present' ? 'late' : status,
                checkInTime: detail.checkIn.time?.toDate(),
                checkOutTime: detail.checkOut.time?.toDate(),
                note: detail.notes,
              ),
            );
          }
        }
      }

      nonPresentList.sort((a, b) => b.date.compareTo(a.date));
      monthlySchoolNonPresentDays.assignAll(nonPresentList);

      monthlyPresentDays.value = pres;
      monthlyLateDays.value = lateC;
      monthlySickPermitDays.value = sp;
      monthlyAbsentDays.value = abs;

      final int total = pres + lateC + sp + abs;
      monthlySchoolAttendanceRate.value = total > 0 ? (((pres + lateC + (sp * 0.5)) / total) * 100.0).clamp(0.0, 100.0) : 100.0;
    } catch (e) {
      debugPrint("Error fetching monthly school attendance: $e");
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
      tempStats[current] = {
        'present': 0,
        'absent': 0,
        'sick': 0,
        'permission': 0,
      };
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
    final dayConfig = _dayConfigs.firstWhereOrNull(
      (config) => config.day == day && config.isActive,
    );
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
