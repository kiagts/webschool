// parent_dashboard_controller.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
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
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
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

/// Ringkasan cepat per anak (ditampilkan di bar atas agar orang tua bisa memantau semua anaknya sekaligus)
class ParentChildQuickOverview {
  final UserModel student;
  final String classroomId;
  final String classroomName;
  final String todayStatus; // 'present', 'late', 'sick', 'permission', 'absent', 'holiday', 'not_yet'
  final String todayStatusLabel;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String? checkInStatus;
  final String? checkOutStatus;

  ParentChildQuickOverview({
    required this.student,
    required this.classroomId,
    required this.classroomName,
    required this.todayStatus,
    required this.todayStatusLabel,
    this.checkInTime,
    this.checkOutTime,
    this.checkInStatus,
    this.checkOutStatus,
  });
}

/// Model sesi kehadiran harian / event khusus
class ParentAttendanceSessionOption {
  final String? id;
  final String title;
  final String type; // 'daily' | 'event'

  ParentAttendanceSessionOption({
    this.id,
    required this.title,
    required this.type,
  });
}

/// Detail Attendance Record anak pada suatu tanggal / sesi (Check-In & Check-Out)
class ChildAttendanceRecordDetail {
  final DateTime date;
  final String sessionTitle;
  final String sessionType;
  final bool isHoliday;
  final String holidayMessage;
  final String status; // 'present', 'late', 'sick', 'permission', 'absent', 'not_recorded'
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String? checkInStatus; // 'on_time', 'late', 'late_and_early'
  final String? checkOutStatus; // 'on_time', 'early', 'late_and_early'
  final String? scannedBy;
  final String? note;

  ChildAttendanceRecordDetail({
    required this.date,
    required this.sessionTitle,
    required this.sessionType,
    this.isHoliday = false,
    this.holidayMessage = '',
    required this.status,
    this.checkInTime,
    this.checkOutTime,
    this.checkInStatus,
    this.checkOutStatus,
    this.scannedBy,
    this.note,
  });

  bool get hasCheckedIn => checkInTime != null;
  bool get hasCheckedOut => checkOutTime != null;
  bool get isLateIn =>
      checkInStatus == 'late' ||
          checkInStatus == 'late_and_early' ||
          status == 'late';
  bool get isEarlyOut =>
      checkOutStatus == 'early' || checkOutStatus == 'late_and_early';
}

/// Catatan tanggal ketika anak tidak hadir (Alpha / Sakit / Izin) pada suatu Mata Pelajaran
class SubjectAbsenceRecord {
  final DateTime date;
  final String status; // 'absent', 'sick', 'permission'
  final String slotInfo;
  final String? note;

  SubjectAbsenceRecord({
    required this.date,
    required this.status,
    required this.slotInfo,
    this.note,
  });
}

/// Rekapitulasi kehadiran per Mata Pelajaran untuk anak yang dipilih
class ChildSubjectAttendanceSummary {
  final String subjectId;
  final String subjectName;
  int totalSessions = 0;
  int presentCount = 0;
  int sickCount = 0;
  int permissionCount = 0;
  int absentCount = 0;
  final List<SubjectAbsenceRecord> absenceRecords = [];

  ChildSubjectAttendanceSummary({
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
        submissionStatus =
            (initialStatus ?? StudentSubmissionStatus.unknown).obs,
        scoreText = RxnString(initialScore),
        feedbackText = RxnString(initialFeedback);

  bool get isStatusLoaded =>
      submissionStatus.value != StudentSubmissionStatus.unknown;

  bool get isMissed =>
      submissionStatus.value == StudentSubmissionStatus.missed ||
          (submissionStatus.value == StudentSubmissionStatus.pending &&
              status == ActivityDueStatus.passed);

  bool get isNeedToDo =>
      (submissionStatus.value == StudentSubmissionStatus.pending ||
          submissionStatus.value == StudentSubmissionStatus.rejected) &&
          status != ActivityDueStatus.passed;

  bool get isCompleted =>
      submissionStatus.value == StudentSubmissionStatus.submitted ||
          submissionStatus.value == StudentSubmissionStatus.graded;
}

class DailyAttendanceEvent {
  final String subjectName;
  final String status;
  final Color color;
  final DateTime date;
  final String slotInfo;
  final String timeRangeString;
  final String? studentNote;
  final String? classNote;

  DailyAttendanceEvent({
    required this.subjectName,
    required this.status,
    required this.color,
    required this.date,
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

  // --- Mode Filter Fokus Seksi di Layar ---
  // 'all' | 'institution_attendance' | 'subject_attendance' | 'academics'
  final activeDashboardSection = 'all'.obs;

  // --- Filter Tab Tugas & Kuis ---
  // 'need_to_do' (Perlu Dikerjakan) | 'missed' (Terlewat) | 'completed' (Selesai) | 'all'
  final activeTaskFilter = 'need_to_do'.obs;

  // --- Parent & Multi-Children State ---
  final isLoadingChildren = true.obs;
  final RxList<UserModel> myChildren = <UserModel>[].obs;
  final Rxn<UserModel> selectedChild = Rxn<UserModel>();
  final RxList<ParentChildQuickOverview> childrenOverviews =
      <ParentChildQuickOverview>[].obs;

  // --- Dashboard State ---
  final isLoadingDashboard = true.obs;
  final updatingDate = false.obs;
  final selectedDate = DateTime.now().obs;

  // --- Attendance Record (Check-In / Check-Out) State ---
  final selectedRecordDate = DateTime.now().obs;
  final isLoadingAttendanceRecord = false.obs;
  final availableRecordSessions = <ParentAttendanceSessionOption>[].obs;
  final selectedRecordSessionId = RxnString();
  final currentAttendanceRecord = Rxn<ChildAttendanceRecordDetail>();
  final recentAttendanceRecords = <ChildAttendanceRecordDetail>[].obs;

  // --- Monthly Institution Attendance State ---
  final selectedInstitutionAttendanceMonth = DateTime.now().obs;
  final monthlyInstitutionAttendanceTrend = <int, Map<String, double>>{}.obs;
  final monthlyNonPresentRecords = <ChildAttendanceRecordDetail>[].obs;
  final isLoadingInstitutionAttendance = false.obs;

  // --- Monthly Institution Attendance Summary Counters ---
  final monthlyPresentDays = 0.obs;
  final monthlyLateDays = 0.obs;
  final monthlySickDays = 0.obs;
  final monthlyPermitDays = 0.obs;
  final monthlySickPermitDays = 0.obs;
  final monthlyAbsentDays = 0.obs;
  final monthlyAttendanceRate = 100.0.obs;

  // --- Subject Attendance Per-Subject Summary ---
  final subjectAttendanceSummaries = <ChildSubjectAttendanceSummary>[].obs;
  final allSubjectAbsenceEvents = <DailyAttendanceEvent>[].obs;
  final totalSubjectSessionsCount = 0.obs;
  final totalSubjectPresentCount = 0.obs;
  final totalSubjectSickCount = 0.obs;
  final totalSubjectPermitCount = 0.obs;
  final totalSubjectSickPermitCount = 0.obs;
  final totalSubjectAbsentCount = 0.obs;

  // --- Schedule & Activities Data Lists ---
  final RxList<StudentScheduleSlotData> scheduleSlots =
      <StudentScheduleSlotData>[].obs;
  final RxList<StudentActivityInsight> activeActivities =
      <StudentActivityInsight>[].obs;
  final RxList<DayConfig> _dayConfigs = <DayConfig>[].obs;

  // --- In-Memory Caches for Fast Database Fetching ---
  final Map<String, String> _subjectNameMap = {};
  final Map<String, Map<String, String>> _classroomSubjectsCache = {};
  final Map<String, StudentAdmissionModel> _childAdmissionMap = {};
  final Map<String, String> _classroomNameCache = {};
  final Map<String, List<_ScheduleSlotSimple>> _classroomTimetableCache = {};
  List<SubjectAttendanceModel> _cachedClassSubjectAttendances = [];
  InstitutionAttendanceModel? _cachedAttendanceRules;
  final Map<String, ActivityDetailResult> _activityScoreCache = {};

  StudentAdmissionModel? _currentAdmission;
  String? _cachedClassroomName;

  // --- Counters Tugas & Kuis (Perlu Dikerjakan vs Terlewat) ---
  final totalClassesSelectedDay = 0.obs;
  final pendingClassesSelectedDay = 0.obs;
  final pendingTasks = 0.obs;
  final pendingQuizzes = 0.obs;
  final missedTasksCount = 0.obs;
  final missedQuizzesCount = 0.obs;
  final completedActivitiesCount = 0.obs;

  int get totalNeedToDoCount => pendingTasks.value + pendingQuizzes.value;
  int get totalMissedCount => missedTasksCount.value + missedQuizzesCount.value;

  final performanceMetrics = <String, double>{
    'Attendance': 100.0,
    'Quiz': 100.0,
    'Task': 100.0,
  }.obs;

  // --- Weekly Subject Attendance Log State ---
  final selectedWeekStart = _getStartOfWeek(DateTime.now()).obs;
  final weeklyAttendanceEvents = <DateTime, List<DailyAttendanceEvent>>{}.obs;
  final isLoadingAttendanceLog = false.obs;

  static DateTime _getStartOfWeek(DateTime date) {
    return DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(Duration(days: date.weekday - 1));
  }

  String get _selectedDayName =>
      DateFormat('EEEE', 'en_US').format(selectedDate.value);
  String get _currentClassroomId => _currentAdmission?.classroomId ?? '';
  String get currentClassroomName => _cachedClassroomName ?? '-';
  String get runningYear =>
      institutionSettingController?.schoolSetting.value?.runningYear ??
          '2025-2026';

  /// Flattened list of weekly subject attendance events (sorted newest first)
  List<DailyAttendanceEvent> get flatWeeklySubjectEvents {
    final List<DailyAttendanceEvent> all = [];
    weeklyAttendanceEvents.forEach((_, list) => all.addAll(list));
    all.sort((a, b) => b.date.compareTo(a.date));
    return all;
  }

  /// Daftar mata pelajaran yang pernah tidak dihadiri (Alpha / Sakit / Izin)
  List<ChildSubjectAttendanceSummary> get subjectsWithAbsences {
    return subjectAttendanceSummaries.where((s) => s.hasAbsence).toList();
  }

  /// Daftar Tugas & Kuis sesuai tab filter yang dipilih orang tua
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
    _fetchMyChildren();
  }

  void setDashboardSection(String section) {
    activeDashboardSection.value = section;
  }

  void setTaskFilter(String filter) {
    activeTaskFilter.value = filter;
  }

  // ===========================================================================
  // 🔹 1. FAST FETCH LINKED CHILDREN & TODAY'S OVERVIEW (TARGETED QUERIES)
  // ===========================================================================
  Future<void> _fetchMyChildren() async {
    isLoadingChildren.value = true;
    final parentId = userController.userData.value?.id;
    if (parentId == null) {
      isLoadingChildren.value = false;
      return;
    }

    try {
      final relationSnapshot = await dbRefs.studentParentRef
          .where('parent_id', isEqualTo: parentId)
          .get();
      final relations = relationSnapshot.docs
          .map((doc) => StudentParentModel.fromFirestore(doc))
          .toList();
      final studentIds = relations
          .map((r) => r.studentId)
          .whereType<String>()
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();

      if (studentIds.isNotEmpty) {
        final students = await FirebaseService.getItemsByListId<UserModel>(
          collectionRef: dbRefs.userRef,
          listIds: studentIds,
          fromFirestore: UserModel.fromFirestore,
        );

        students.sort(
              (a, b) => (a.name ?? '').toLowerCase().compareTo(
            (b.name ?? '').toLowerCase(),
          ),
        );
        myChildren.assignAll(students);

        await _buildAllChildrenQuickOverviews(students);

        if (myChildren.isNotEmpty && selectedChild.value == null) {
          selectedChild.value = myChildren.first;
          userController.selectedStudent.value = myChildren.first;
          await fetchDashboardData();
        }
      }
    } catch (e) {
      debugPrint("Error fetching children: $e");
    } finally {
      isLoadingChildren.value = false;
    }
  }

  Future<void> _buildAllChildrenQuickOverviews(List<UserModel> children) async {
    if (children.isEmpty) return;
    try {
      final now = DateTime.now();
      final dateId = DateFormat('dd-MM-yyyy').format(now);
      final year = runningYear;
      final childIds = children
          .map((c) => c.id ?? '')
          .where((id) => id.isNotEmpty)
          .toList();

      // Hanya ambil admission milik anak-anak dari orang tua ini + dokumen kehadiran hari ini per anak secara paralel
      final admFuture = dbRefs.studentAdmissionRef
          .where('running_year', isEqualTo: year)
          .where('admission_status', isEqualTo: 'active')
          .where('user_id', whereIn: childIds.take(10).toList())
          .get();

      final todayRecordFutures = childIds.map(
            (cid) => dbRefs.dailyAttendanceRecordsRef(dateId: dateId).doc(cid).get(),
      );

      final results = await Future.wait([
        admFuture,
        Future.wait(todayRecordFutures),
      ]);

      final admSnap = results[0] as QuerySnapshot;
      final todayDocSnaps = results[1] as List<DocumentSnapshot>;

      _childAdmissionMap.clear();
      final Set<String> neededClassroomIds = {};
      for (var doc in admSnap.docs) {
        final adm = StudentAdmissionModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        final uid = adm.userId ?? '';
        if (uid.isNotEmpty) {
          _childAdmissionMap[uid] = adm;
          if ((adm.classroomId ?? '').isNotEmpty) {
            neededClassroomIds.add(adm.classroomId!);
          }
        }
      }

      // Ambil hanya dokumen kelas yang dibutuhkan anak
      if (neededClassroomIds.isNotEmpty) {
        final rooms = await FirebaseService.getItemsByListId<ClassroomModel>(
          collectionRef: dbRefs.classroomRef,
          listIds: neededClassroomIds.toList(),
          fromFirestore: ClassroomModel.fromFirestore,
        );
        for (var r in rooms) {
          if ((r.id ?? '').isNotEmpty) {
            _classroomNameCache[r.id!] = r.name ?? 'Kelas';
          }
        }
      }

      final Map<String, AttendanceRecordModel> todayRecordsMap = {};
      for (var doc in todayDocSnaps) {
        if (doc.exists) {
          final rec = AttendanceRecordModel.fromFirestore(doc);
          todayRecordsMap[doc.id] = rec;
        }
      }

      final List<ParentChildQuickOverview> overviews = [];
      for (var child in children) {
        final cid = child.id ?? '';
        final adm = _childAdmissionMap[cid];
        final classroomId = adm?.classroomId ?? '';
        final classroomName =
            _classroomNameCache[classroomId] ??
                adm?.className ??
                'Belum Ada Kelas';

        final rec = todayRecordsMap[cid];
        String status = 'not_yet';
        String statusLabel = 'Belum Absen Masuk';
        DateTime? inTime;
        DateTime? outTime;

        if (rec != null) {
          inTime = rec.checkInTime?.toDate();
          outTime = rec.checkOutTime?.toDate();
          final rawStatus = (rec.status ?? '').toLowerCase();
          final inStatus = (rec.checkInStatus ?? '').toLowerCase();

          if (inTime != null) {
            if (inStatus == 'late' ||
                inStatus == 'late_and_early' ||
                rawStatus == 'late') {
              status = 'late';
              statusLabel = 'Terlambat (${DateFormat('HH:mm').format(inTime)})';
            } else {
              status = 'present';
              statusLabel = 'Hadir (${DateFormat('HH:mm').format(inTime)})';
            }
          } else if (rawStatus == 'sick') {
            status = 'sick';
            statusLabel = 'Sakit';
          } else if (rawStatus == 'permission') {
            status = 'permission';
            statusLabel = 'Izin';
          } else if (rawStatus == 'absent') {
            status = 'absent';
            statusLabel = 'Alpha';
          }
        }

        overviews.add(
          ParentChildQuickOverview(
            student: child,
            classroomId: classroomId,
            classroomName: classroomName,
            todayStatus: status,
            todayStatusLabel: statusLabel,
            checkInTime: inTime,
            checkOutTime: outTime,
            checkInStatus: rec?.checkInStatus,
            checkOutStatus: rec?.checkOutStatus,
          ),
        );
      }

      childrenOverviews.assignAll(overviews);
    } catch (e) {
      debugPrint("Error building children quick overviews: $e");
    }
  }

  void selectChild(UserModel child) {
    if (selectedChild.value?.id != child.id) {
      selectedChild.value = child;
      userController.selectedStudent.value = child;
      fetchDashboardData();
    }
  }

  // ===========================================================================
  // 🔹 2. PARALLELIZED MAIN DASHBOARD FETCH (MAXIMIZED SPEED, ZERO DUPLICATES)
  // ===========================================================================
  Future<void> fetchDashboardData() async {
    isLoadingDashboard.value = true;
    final year = runningYear;
    final studentId = selectedChild.value?.id;

    if (studentId == null) {
      isLoadingDashboard.value = false;
      return;
    }

    scheduleSlots.clear();
    activeActivities.clear();
    weeklyAttendanceEvents.clear();
    subjectAttendanceSummaries.clear();
    allSubjectAbsenceEvents.clear();
    recentAttendanceRecords.clear();
    monthlyNonPresentRecords.clear();
    _cachedClassSubjectAttendances = [];
    _activityScoreCache.clear();
    performanceMetrics.value = {
      'Attendance': 100.0,
      'Quiz': 100.0,
      'Task': 100.0,
    };
    _cachedClassroomName = null;

    try {
      // Ambil dari cache memori terlebih dahulu (0ms)
      await _fetchStudentAdmission(year, studentId);

      if (_currentAdmission != null) {
        final classroomId = _currentAdmission!.classroomId ?? '';

        // Langkah 1: Pastikan nama kelas, daftar mapel kelas, dan konfigurasi jam berjalan paralel (menggunakan cache jika sudah ada)
        await Future.wait([
          _fetchClassroomInfo(classroomId),
          _fetchClassSubjects(year, classroomId),
          _ensureDayConfigs(year),
        ]);

        // Langkah 2: Jalankan semua query utama secara paralel tanpa duplikasi
        await Future.wait([
          _fetchUnifiedSubjectAttendanceAndSchedule(
            year,
            classroomId,
            studentId,
          ),
          _fetchUnifiedActivitiesAndPerformance(year, studentId, classroomId),
          _fetchMonthlyInstitutionAttendance(),
          fetchChildAttendanceRecordForDate(selectedRecordDate.value),
        ]);
      } else {
        await Future.wait([
          _fetchMonthlyInstitutionAttendance(),
          fetchChildAttendanceRecordForDate(selectedRecordDate.value),
        ]);
      }
    } catch (e) {
      debugPrint("Error loading parent dashboard: $e");
    } finally {
      isLoadingDashboard.value = false;
    }
  }

  Future<void> _fetchStudentAdmission(String year, String studentId) async {
    if (_childAdmissionMap.containsKey(studentId)) {
      _currentAdmission = _childAdmissionMap[studentId];
      return;
    }
    final snapshot = await dbRefs.studentAdmissionRef
        .where('user_id', isEqualTo: studentId)
        .where('running_year', isEqualTo: year)
        .where('admission_status', isEqualTo: 'active')
        .limit(1)
        .get();

    if (snapshot.docs.isNotEmpty) {
      _currentAdmission = StudentAdmissionModel.fromFirestore(
        snapshot.docs.first,
      );
      _childAdmissionMap[studentId] = _currentAdmission!;
    } else {
      _currentAdmission = null;
    }
  }

  Future<void> _fetchClassroomInfo(String? classroomId) async {
    if (classroomId == null || classroomId.isEmpty) return;
    if (_classroomNameCache.containsKey(classroomId)) {
      _cachedClassroomName = _classroomNameCache[classroomId];
      return;
    }
    try {
      final doc = await dbRefs.classroomRef.doc(classroomId).get();
      if (doc.exists) {
        final room = ClassroomModel.fromFirestore(doc);
        _cachedClassroomName = room.name;
        if (room.name != null) _classroomNameCache[classroomId] = room.name!;
      }
    } catch (_) {}
  }

  Future<void> _fetchClassSubjects(String year, String classroomId) async {
    _subjectNameMap.clear();
    if (classroomId.isEmpty) return;

    final cacheKey = '${year}_$classroomId';
    if (_classroomSubjectsCache.containsKey(cacheKey)) {
      _subjectNameMap.addAll(_classroomSubjectsCache[cacheKey]!);
      return;
    }

    final assignmentSnapshot = await dbRefs.teachingAssignmentRef
        .where('classroom_id', isEqualTo: classroomId)
        .where('running_year', isEqualTo: year)
        .get();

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
    _classroomSubjectsCache[cacheKey] = Map<String, String>.from(
      _subjectNameMap,
    );
  }

  // ===========================================================================
  // 🔹 3. UNIFIED SUBJECT ATTENDANCE + SCHEDULE + WEEKLY LOG (1 QUERY ONLY!)
  // ===========================================================================
  Future<void> _fetchUnifiedSubjectAttendanceAndSchedule(
      String year,
      String classroomId,
      String studentId,
      ) async {
    if (classroomId.isEmpty) return;

    try {
      final timetableKey = '${year}_$classroomId';
      final needTimetableFetch = !_classroomTimetableCache.containsKey(
        timetableKey,
      );

      // Ambil semua dokumen subjectAttendance kelas ini & jadwal kelas secara paralel (1x saja)
      final results = await Future.wait([
        dbRefs.subjectAttendanceRef
            .where('classroom_id', isEqualTo: classroomId)
            .where('running_year', isEqualTo: year)
            .get(),
        if (needTimetableFetch)
          dbRefs.scheduleRef
              .doc(year)
              .collection('timeslot')
              .where('classroomId', isEqualTo: classroomId)
              .get(),
      ]);

      final attSnap = results[0] as QuerySnapshot;
      _cachedClassSubjectAttendances = attSnap.docs
          .map(
            (doc) => SubjectAttendanceModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        ),
      )
          .toList();

      if (needTimetableFetch && results.length > 1) {
        final schedSnap = results[1] as QuerySnapshot;
        _classroomTimetableCache[timetableKey] = schedSnap.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return _ScheduleSlotSimple(
            day: data['day']?.toString(),
            slotNumber: data['slotNumber'] as int?,
            subjectId: data['subjectId']?.toString(),
          );
        }).toList();
      }

      // 1. Hitung Rekap Kehadiran per Mapel + Daftar Tanggal Tidak Hadir per Mapel
      _computeSubjectBreakdownFromCache(studentId);

      // 2. Bangun Jadwal Hari Ini dari Cache (0ms)
      _buildScheduleSlotsFromCache(year, classroomId, studentId);

      // 3. Bangun Log Mingguan dari Cache (0ms)
      _buildWeeklyAttendanceLogFromCache(studentId);
    } catch (e) {
      debugPrint("Error in _fetchUnifiedSubjectAttendanceAndSchedule: $e");
    }
  }

  void _computeSubjectBreakdownFromCache(String studentId) {
    int totalSessions = 0;
    int totPresent = 0;
    int totSick = 0;
    int totPermit = 0;
    int totAbsent = 0;
    double earnedPoints = 0.0;

    final Map<String, ChildSubjectAttendanceSummary> subjSummaryMap = {};
    _subjectNameMap.forEach((sid, sName) {
      subjSummaryMap[sid] = ChildSubjectAttendanceSummary(
        subjectId: sid,
        subjectName: sName,
      );
    });

    final List<DailyAttendanceEvent> absenceEvents = [];

    for (var data in _cachedClassSubjectAttendances) {
      final sid = data.subjectId ?? 'unknown';
      if (data.attendanceData != null &&
          data.attendanceData!.containsKey(studentId)) {
        totalSessions++;

        final subjItem = subjSummaryMap.putIfAbsent(
          sid,
              () => ChildSubjectAttendanceSummary(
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
        final dayName = DateFormat('EEEE', 'en_US').format(dt);
        final slots = List<int>.from(data.slotNumbers ?? [])..sort();
        final slotParts = slots.map((slotNum) {
          final tr = _getTimeRangeForSlot(slotNum, dayName);
          final sH = tr.startTime.hour.toString().padLeft(2, '0');
          final sM = tr.startTime.minute.toString().padLeft(2, '0');
          return 'Jam ke-$slotNum ($sH:$sM)';
        }).toList();
        final slotInfoStr = slotParts.isNotEmpty
            ? slotParts.join(', ')
            : 'Sesi Kelas';

        if (status == 'present') {
          earnedPoints += 1.0;
          totPresent++;
          subjItem.presentCount++;
        } else {
          if (status == 'sick') {
            earnedPoints += 0.5;
            totSick++;
            subjItem.sickCount++;
          } else if (status == 'permission') {
            earnedPoints += 0.5;
            totPermit++;
            subjItem.permissionCount++;
          } else {
            totAbsent++;
            subjItem.absentCount++;
          }

          final combinedNote = (studentNote ?? '').isNotEmpty
              ? studentNote
              : data.note;

          subjItem.absenceRecords.add(
            SubjectAbsenceRecord(
              date: dt,
              status: status,
              slotInfo: slotInfoStr,
              note: combinedNote,
            ),
          );

          Color evColor = const Color(0xFFE56A63);
          if (status == 'sick') evColor = const Color(0xFFF59E0B);
          if (status == 'permission') evColor = const Color(0xFF5B8DEF);

          absenceEvents.add(
            DailyAttendanceEvent(
              subjectName: subjItem.subjectName,
              status: status,
              color: evColor,
              date: dt,
              slotInfo: slotInfoStr,
              timeRangeString: slotInfoStr,
              studentNote: studentNote,
              classNote: data.note,
            ),
          );
        }
      }
    }

    for (var s in subjSummaryMap.values) {
      s.absenceRecords.sort((a, b) => b.date.compareTo(a.date));
    }
    absenceEvents.sort((a, b) => b.date.compareTo(a.date));
    allSubjectAbsenceEvents.assignAll(absenceEvents);

    totalSubjectSessionsCount.value = totalSessions;
    totalSubjectPresentCount.value = totPresent;
    totalSubjectSickCount.value = totSick;
    totalSubjectPermitCount.value = totPermit;
    totalSubjectSickPermitCount.value = totSick + totPermit;
    totalSubjectAbsentCount.value = totAbsent;

    // Urutkan mapel yang pernah tidak hadir di bagian atas agar orang tua langsung tahu
    final sortedSubjList = subjSummaryMap.values.toList()
      ..sort((a, b) {
        final absCmp = b.absentCount.compareTo(a.absentCount);
        if (absCmp != 0) return absCmp;
        final nonPresCmp = b.nonPresentCount.compareTo(a.nonPresentCount);
        if (nonPresCmp != 0) return nonPresCmp;
        final sessCmp = b.totalSessions.compareTo(a.totalSessions);
        if (sessCmp != 0) return sessCmp;
        return a.subjectName.toLowerCase().compareTo(
          b.subjectName.toLowerCase(),
        );
      });
    subjectAttendanceSummaries.assignAll(sortedSubjList);

    performanceMetrics['Attendance'] = totalSessions == 0
        ? 100.0
        : (earnedPoints / totalSessions) * 100;
  }

  // ===========================================================================
  // 🔹 4. SCHEDULE SLOTS & DAILY SCHEDULE (0ms IN-MEMORY FILTER)
  // ===========================================================================
  void updateSelectedDate(DateTime date) {
    final newDateOnly = DateTime(date.year, date.month, date.day);
    final currentSelectedDateOnly = DateTime(
      selectedDate.value.year,
      selectedDate.value.month,
      selectedDate.value.day,
    );

    if (newDateOnly != currentSelectedDateOnly) {
      selectedDate.value = date;
      final studentId = selectedChild.value?.id;
      if (_currentAdmission != null && studentId != null) {
        _buildScheduleSlotsFromCache(
          runningYear,
          _currentClassroomId,
          studentId,
        );
      }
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
    DocumentSnapshot settingsDoc = await dbRefs.scheduleRef.doc(year).get();

    if (settingsDoc.exists) {
      final data = settingsDoc.data() as Map<String, dynamic>?;
      if (data != null && data.containsKey('dayConfigs')) {
        final List<dynamic> configData = data['dayConfigs'];
        _dayConfigs.value = configData
            .map((json) => DayConfig.fromJson(json))
            .toList();
      }
    }
    if (_dayConfigs.isEmpty) {
      _dayConfigs.value = days.map((day) => DayConfig(day: day)).toList();
    }
    for (var config in _dayConfigs) {
      config.ensureTimeRanges();
    }
  }

  void _buildScheduleSlotsFromCache(
      String year,
      String classroomId,
      String studentId,
      ) {
    scheduleSlots.clear();
    if (classroomId.isEmpty) return;

    final timetableKey = '${year}_$classroomId';
    final allClassSlots = _classroomTimetableCache[timetableKey] ?? [];
    final rawSlots = allClassSlots
        .where((s) => s.day == _selectedDayName)
        .toList();

    if (rawSlots.isEmpty) {
      totalClassesSelectedDay.value = 0;
      pendingClassesSelectedDay.value = 0;
      return;
    }

    // Ambil status absensi per slot pada tanggal terpilih dari _cachedClassSubjectAttendances
    final selDate = selectedDate.value;
    final Map<int, String> attendanceMap = {};
    for (var data in _cachedClassSubjectAttendances) {
      final dt = data.dateTime?.toDate();
      if (dt == null) continue;
      if (dt.year == selDate.year &&
          dt.month == selDate.month &&
          dt.day == selDate.day) {
        if (data.attendanceData != null &&
            data.attendanceData!.containsKey(studentId)) {
          final slots = data.slotNumbers ?? [];
          final studentData = data.attendanceData![studentId];
          final status = (studentData is Map)
              ? studentData['status']
              : (studentData is String ? studentData : 'present');
          for (var slot in slots) {
            attendanceMap[slot] =
                status?.toString().toLowerCase() ?? 'present';
          }
        }
      }
    }

    final now = DateTime.now();
    final isToday =
        selDate.year == now.year &&
            selDate.month == now.month &&
            selDate.day == now.day;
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
        final double startMinutes =
            timeRange.startTime.hour * 60.0 + timeRange.startTime.minute;
        final double endMinutes =
            timeRange.endTime.hour * 60.0 + timeRange.endTime.minute;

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
          subjectName: _subjectNameMap[slot.subjectId] ?? 'Mata Pelajaran',
          classroomName: _cachedClassroomName ?? 'Kelas',
          timeRange: timeRange,
          status: status,
          slotNumber: slotNum,
          isAttendanceTaken: attendanceMap.containsKey(slotNum),
          attendanceStatus: attendanceMap[slotNum],
        ),
      );
    }

    scheduleSlots.sort(
          (a, b) => (a.timeRange.startTime.hour * 60 + a.timeRange.startTime.minute)
          .compareTo(
        b.timeRange.startTime.hour * 60 + b.timeRange.startTime.minute,
      ),
    );

    totalClassesSelectedDay.value = scheduleSlots.length;
    pendingClassesSelectedDay.value = scheduleSlots
        .where((s) => s.status != ScheduleStatus.passed)
        .length;
  }

  TimeRange _getTimeRangeForSlot(int slotNum, String day) {
    final dayConfig = _dayConfigs.firstWhereOrNull(
          (config) => config.day == day,
    );
    if (dayConfig != null) {
      dayConfig.ensureTimeRanges();
      if (slotNum > 0 && slotNum <= dayConfig.timeRanges.length) {
        return dayConfig.timeRanges[slotNum - 1];
      }
    }
    return TimeRange(
      startTime: const TimeOfDay(hour: 0, minute: 0),
      endTime: const TimeOfDay(hour: 0, minute: 0),
    );
  }

  // ===========================================================================
  // 🔹 5. UNIFIED ACTIVITIES, SCORES, DUE & MISSED TASKS/QUIZZES (NO N+1!)
  // ===========================================================================
  Future<void> _fetchUnifiedActivitiesAndPerformance(
      String year,
      String studentId,
      String classroomId,
      ) async {
    try {
      activeActivities.clear();
      _activityScoreCache.clear();

      // Jalankan 3 query secara paralel sekaligus (tanpa N+1 query per aktivitas!)
      final results = await Future.wait([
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
        dbRefs.taskSubmissionsRef
            .where('studentIds', arrayContains: studentId)
            .get(),
      ]);

      final activitySnapshot = results[0];
      final quizResultsSnapshot = results[1];
      final taskSubSnapshot = results[2];

      // Petakan semua hasil kuis terbaik per activityId di memori
      final Map<String, QuizResultModel> bestQuizAttemptMap = {};
      final Map<String, double> bestQuizPercentageMap = {};
      for (var doc in quizResultsSnapshot.docs) {
        final result = QuizResultModel.fromFirestore(doc);
        final actId = result.activityId ?? '';
        if (actId.isEmpty) continue;

        double pct = result.markPercentage ?? 0.0;
        if (pct == 0.0 && (result.maxMark ?? 0) > 0) {
          pct = ((result.totalMark ?? 0) / result.maxMark!) * 100.0;
        }
        if (!bestQuizPercentageMap.containsKey(actId) ||
            pct >= bestQuizPercentageMap[actId]!) {
          bestQuizPercentageMap[actId] = pct;
          bestQuizAttemptMap[actId] = result;
        }
      }

      // Petakan semua pengumpulan tugas per activityId di memori
      final Map<String, TaskSubmission> taskSubmissionMap = {};
      for (var doc in taskSubSnapshot.docs) {
        final sub = TaskSubmission.fromFirestore(doc);
        final actId = sub.activityId ?? '';
        if (actId.isNotEmpty) {
          taskSubmissionMap[actId] = sub;
        }
      }

      final List<Activity> activities = activitySnapshot.docs
          .map((doc) => Activity.fromFirebase(doc))
          .toList();

      // Ambil nama StudyProgram & Subject untuk aktivitas secara batch (1x)
      final Set<String> studyProgramIds = activities
          .map((a) => a.studyProgramId ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
      final Map<String, StudyProgram> studyProgramMap = {};

      if (studyProgramIds.isNotEmpty) {
        final studyPrograms =
        await FirebaseService.getItemsByListId<StudyProgram>(
          collectionRef: dbRefs.studyProgramRef,
          listIds: studyProgramIds.toList(),
          fromFirestore: StudyProgram.fromFirestore,
        );
        final Set<String> missingSubjIds = {};
        for (var sp in studyPrograms) {
          if ((sp.id ?? '').isNotEmpty) studyProgramMap[sp.id!] = sp;
          final sId = sp.subjectId ?? '';
          if (sId.isNotEmpty && !_subjectNameMap.containsKey(sId)) {
            missingSubjIds.add(sId);
          }
        }
        if (missingSubjIds.isNotEmpty) {
          final extraSubjects =
          await FirebaseService.getItemsByListId<SubjectModel>(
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
        final actId = activity.id ?? '';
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

        // Cek jadwal tenggat waktu untuk kelas ini
        DateTime dueDate = now.add(const Duration(days: 7));
        if (activity.classSchedules != null &&
            activity.classSchedules![classroomId] != null) {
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

        // Tentukan status pengerjaan & nilai langsung dari memori (0ms)
        StudentSubmissionStatus subStatus = StudentSubmissionStatus.pending;
        String? scoreStr;
        String? feedbackStr;
        ActivityDetailResult detailRes;

        if (isQuiz) {
          final bestAttempt = bestQuizAttemptMap[actId];
          if (bestAttempt != null) {
            if (bestAttempt.status == null || bestAttempt.isValidated != true) {
              subStatus = StudentSubmissionStatus.submitted;
              detailRes = ActivityDetailResult(
                statusText: 'Sudah Dikumpulkan (Menunggu Nilai)',
                statusColor: Colors.orange,
              );
            } else {
              subStatus = StudentSubmissionStatus.graded;
              final total = bestAttempt.totalMark ?? 0;
              final max = bestAttempt.maxMark ?? 100;
              final pct = bestAttempt.markPercentage ?? 0.0;
              String fmt(double v) =>
                  v.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
              scoreStr = '${fmt(total)}/${fmt(max)} (${fmt(pct)}%)';
              detailRes = ActivityDetailResult(
                statusText: 'Sudah Dinilai',
                statusColor: const Color(0xFF23C16B),
                scoreText: scoreStr,
              );
            }
          } else {
            if (dueStatus == ActivityDueStatus.passed) {
              subStatus = StudentSubmissionStatus.missed;
              detailRes = ActivityDetailResult(
                statusText: 'Terlewat (Belum Dikerjakan)',
                statusColor: const Color(0xFFE56A63),
              );
            } else {
              subStatus = StudentSubmissionStatus.pending;
              detailRes = ActivityDetailResult(
                statusText: 'Perlu Dikerjakan',
                statusColor: const Color(0xFFF59E0B),
              );
            }
          }
        } else {
          final sub = taskSubmissionMap[actId];
          if (sub != null) {
            final st = sub.status?.toLowerCase();
            feedbackStr = (sub.feedback ?? '').isNotEmpty ? sub.feedback : null;
            if (st == 'accepted') {
              subStatus = StudentSubmissionStatus.graded;
              scoreStr = '${sub.grade ?? 0}/100';
              detailRes = ActivityDetailResult(
                statusText: 'Diterima & Dinilai',
                statusColor: const Color(0xFF23C16B),
                scoreText: scoreStr,
                feedback: feedbackStr,
              );
            } else if (st == 'rejected') {
              subStatus = StudentSubmissionStatus.rejected;
              detailRes = ActivityDetailResult(
                statusText: 'Perlu Revisi Ulang',
                statusColor: const Color(0xFFE56A63),
                feedback: feedbackStr,
              );
            } else {
              subStatus = StudentSubmissionStatus.submitted;
              detailRes = ActivityDetailResult(
                statusText: 'Sudah Dikumpulkan (Menunggu Koreksi)',
                statusColor: const Color(0xFF5B8DEF),
                feedback: feedbackStr,
              );
            }
          } else {
            if (dueStatus == ActivityDueStatus.passed) {
              subStatus = StudentSubmissionStatus.missed;
              detailRes = ActivityDetailResult(
                statusText: 'Terlewat (Belum Dikumpulkan)',
                statusColor: const Color(0xFFE56A63),
              );
            } else {
              subStatus = StudentSubmissionStatus.pending;
              detailRes = ActivityDetailResult(
                statusText: 'Perlu Dikerjakan',
                statusColor: const Color(0xFFF59E0B),
              );
            }
          }
        }

        _activityScoreCache[actId] = detailRes;

        final progId = activity.studyProgramId ?? '';
        final sp = studyProgramMap[progId];
        final resolvedSubjName = sp != null
            ? (_subjectNameMap[sp.subjectId ?? ''] ?? 'Mata Pelajaran')
            : (_subjectNameMap[progId] ?? 'Mata Pelajaran');

        final insight = StudentActivityInsight(
          id: '${actId}_$classroomId',
          activityId: actId,
          title: activity.title ?? (isQuiz ? 'Kuis' : 'Tugas'),
          type: activity.type ?? ActivityType.task,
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

      // Jika tidak ada yang perlu dikerjakan tapi ada yang terlewat, otomatis tampilkan tab Terlewat agar orang tua sadar
      if ((needTasks + needQuizzes) == 0 && (missTasks + missQuizzes) > 0) {
        activeTaskFilter.value = 'missed';
      } else if ((needTasks + needQuizzes) > 0) {
        activeTaskFilter.value = 'need_to_do';
      }

      allInsights.sort((a, b) => a.dueDate.compareTo(b.dueDate));
      activeActivities.assignAll(allInsights);

      performanceMetrics['Quiz'] = assignedQuizCount == 0
          ? 100.0
          : (totalQuizScore / assignedQuizCount);
      performanceMetrics['Task'] = assignedTaskCount == 0
          ? 100.0
          : (totalTaskScore / assignedTaskCount);
    } catch (e) {
      debugPrint("Error in _fetchUnifiedActivitiesAndPerformance: $e");
    }
  }

  Future<ActivityDetailResult> getActivityScore(
      StudentActivityInsight insight,
      ) async {
    if (_activityScoreCache.containsKey(insight.activityId)) {
      return _activityScoreCache[insight.activityId]!;
    }
    return ActivityDetailResult(
      statusText: insight.isMissed
          ? 'Terlewat (Belum Dikerjakan)'
          : (insight.isCompleted ? 'Sudah Dikumpulkan' : 'Perlu Dikerjakan'),
      statusColor: insight.isMissed
          ? const Color(0xFFE56A63)
          : (insight.isCompleted
          ? const Color(0xFF23C16B)
          : const Color(0xFFF59E0B)),
      scoreText: insight.scoreText.value,
      feedback: insight.feedbackText.value,
    );
  }

  // ===========================================================================
  // 🔹 6. WEEKLY SUBJECT ATTENDANCE LOG (0ms IN-MEMORY FROM CACHE!)
  // ===========================================================================
  void changeAttendanceWeek(int weeksToAdd) {
    selectedWeekStart.value = selectedWeekStart.value.add(
      Duration(days: 7 * weeksToAdd),
    );
    final studentId = selectedChild.value?.id;
    if (studentId != null) {
      _buildWeeklyAttendanceLogFromCache(studentId);
    }
  }

  void _buildWeeklyAttendanceLogFromCache(String studentId) {
    weeklyAttendanceEvents.clear();
    if (_currentAdmission == null) return;

    final startOfWeek = DateTime(
      selectedWeekStart.value.year,
      selectedWeekStart.value.month,
      selectedWeekStart.value.day,
    );
    final endOfWeek = startOfWeek
        .add(const Duration(days: 7))
        .subtract(const Duration(seconds: 1));

    final Map<DateTime, List<DailyAttendanceEvent>> tempMap = {};

    for (var data in _cachedClassSubjectAttendances) {
      final dt = data.dateTime?.toDate();
      if (dt == null) continue;
      if (dt.isBefore(startOfWeek) || dt.isAfter(endOfWeek)) continue;

      if (data.attendanceData != null &&
          data.attendanceData!.containsKey(studentId)) {
        final dateKey = DateTime(dt.year, dt.month, dt.day);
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

        final subjectName =
            _subjectNameMap[data.subjectId] ?? 'Mata Pelajaran';
        final classNote = data.note;

        Color color = const Color(0xFF10B981);
        if (status == 'absent') color = const Color(0xFFEF4444);
        if (status == 'sick') color = const Color(0xFFF59E0B);
        if (status == 'permission') color = const Color(0xFF5B8DEF);

        List<int> slots = List<int>.from(data.slotNumbers ?? [])..sort();
        List<String> formattedSlotParts = [];

        for (var slotNum in slots) {
          final timeRange = _getTimeRangeForSlot(slotNum, dayName);
          final sH = timeRange.startTime.hour.toString().padLeft(2, '0');
          final sM = timeRange.startTime.minute.toString().padLeft(2, '0');
          final eH = timeRange.endTime.hour.toString().padLeft(2, '0');
          final eM = timeRange.endTime.minute.toString().padLeft(2, '0');
          formattedSlotParts.add("Jam ke-$slotNum ($sH:$sM-$eH:$eM)");
        }

        String slotInfo = formattedSlotParts.isNotEmpty
            ? formattedSlotParts.join(", ")
            : "Kelas Tambahan";
        String displayTime = formattedSlotParts.isNotEmpty
            ? formattedSlotParts.first
            : DateFormat('HH:mm').format(dt);

        tempMap.putIfAbsent(dateKey, () => []).add(
          DailyAttendanceEvent(
            subjectName: subjectName,
            status: status,
            date: dt,
            timeRangeString: displayTime,
            slotInfo: slotInfo,
            color: color,
            studentNote: studentNote,
            classNote: classNote,
          ),
        );
      }
    }

    weeklyAttendanceEvents.value = tempMap;
  }

  // ===========================================================================
  // 🔹 7. REAL-TIME ATTENDANCE RECORD (CHECK-IN / CHECK-OUT & SPECIAL SESSIONS)
  // ===========================================================================
  void changeAttendanceRecordDate(DateTime newDate) {
    final normalized = DateTime(newDate.year, newDate.month, newDate.day);
    selectedRecordDate.value = normalized;
    selectedRecordSessionId.value = null;
    fetchChildAttendanceRecordForDate(normalized);
  }

  void stepAttendanceRecordDate(int daysDelta) {
    final next = selectedRecordDate.value.add(Duration(days: daysDelta));
    changeAttendanceRecordDate(next);
  }

  void changeAttendanceRecordSession(String? sessionId) {
    if (selectedRecordSessionId.value == sessionId) return;
    selectedRecordSessionId.value = sessionId;
    _fetchSingleChildRecordForActiveSession(selectedRecordDate.value);
  }

  Future<void> fetchChildAttendanceRecordForDate(DateTime date) async {
    final studentId = selectedChild.value?.id;
    if (studentId == null) return;

    isLoadingAttendanceRecord.value = true;
    try {
      final startOfDay = Timestamp.fromDate(
        DateTime(date.year, date.month, date.day),
      );
      final endOfDay = Timestamp.fromDate(
        DateTime(date.year, date.month, date.day, 23, 59, 59),
      );

      bool isHoliday = false;
      String holidayMsg = '';
      String dailyTitle = AppHelper.translate("routine_daily_attendance");

      // Jalankan query special case, custom event, dan rules (jika belum di-cache) secara paralel
      final futures = <Future>[
        dbRefs.attendanceSpecialCasesRef
            .where('date', isGreaterThanOrEqualTo: startOfDay)
            .where('date', isLessThanOrEqualTo: endOfDay)
            .get(),
        dbRefs.customAttendancesRef
            .where('date', isGreaterThanOrEqualTo: startOfDay)
            .where('date', isLessThanOrEqualTo: endOfDay)
            .get(),
        if (_cachedAttendanceRules == null) dbRefs.attendanceRuleRef.get(),
      ];

      final res = await Future.wait(futures);
      final specialSnap = res[0] as QuerySnapshot;
      final eventSnap = res[1] as QuerySnapshot;
      if (_cachedAttendanceRules == null && res.length > 2) {
        final rulesSnap = res[2] as DocumentSnapshot;
        if (rulesSnap.exists) {
          _cachedAttendanceRules = InstitutionAttendanceModel.fromFirestore(
            rulesSnap as DocumentSnapshot<Map<String, dynamic>>,
          );
        }
      }

      AttendanceSpecialCaseModel? validSpecialCase;
      for (var doc in specialSnap.docs) {
        final sc = AttendanceSpecialCaseModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        if (sc.appliesGlobally ||
            sc.isForAllStudents ||
            sc.participantType == 'classroom') {
          validSpecialCase = sc;
          break;
        }
      }

      if (validSpecialCase != null) {
        if (!validSpecialCase.allowDailyAttendance) {
          isHoliday = true;
          dailyTitle = validSpecialCase.title ?? 'Hari Libur';
          holidayMsg =
              validSpecialCase.note ??
                  validSpecialCase.description ??
                  'Tidak ada jadwal kehadiran reguler pada tanggal ini.';
        } else {
          dailyTitle =
          '${AppHelper.translate("daily_prefix")}: ${validSpecialCase.title ?? "Aturan Khusus"}';
        }
      } else if (_cachedAttendanceRules != null) {
        final dayName = DateFormat('EEEE', 'en_US').format(date).toLowerCase();
        final ruleForToday =
        _cachedAttendanceRules!.studentRule.dailyRules[dayName];
        if (ruleForToday == null || !ruleForToday.isActive) {
          isHoliday = true;
          dailyTitle = AppHelper.translate("weekend_holiday");
          holidayMsg = AppHelper.translate(
            "regular_schedule_closed_on_holidays",
          );
        }
      }

      final List<ParentAttendanceSessionOption> sessions = [
        ParentAttendanceSessionOption(
          id: null,
          title: dailyTitle,
          type: 'daily',
        ),
      ];

      for (var doc in eventSnap.docs) {
        final event = CustomAttendanceSessionModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        if (event.isClosed) continue;
        if (event.targetParticipants == 'teacher') continue;
        sessions.add(
          ParentAttendanceSessionOption(
            id: event.id,
            title: event.title,
            type: 'event',
          ),
        );
      }

      availableRecordSessions.assignAll(sessions);
      await _fetchSingleChildRecordForActiveSession(
        date,
        isDailyHoliday: isHoliday,
        dailyHolidayMessage: holidayMsg,
      );
    } catch (e) {
      debugPrint("Error fetching child attendance record: $e");
    } finally {
      isLoadingAttendanceRecord.value = false;
    }
  }

  Future<void> _fetchSingleChildRecordForActiveSession(
      DateTime date, {
        bool isDailyHoliday = false,
        String dailyHolidayMessage = '',
      }) async {
    final studentId = selectedChild.value?.id;
    if (studentId == null) return;

    isLoadingAttendanceRecord.value = true;
    try {
      final sessionId = selectedRecordSessionId.value;
      final currentSession =
          availableRecordSessions.firstWhereOrNull((s) => s.id == sessionId) ??
              ParentAttendanceSessionOption(
                id: null,
                title: 'Kehadiran Harian',
                type: 'daily',
              );

      if (isDailyHoliday && currentSession.type == 'daily') {
        currentAttendanceRecord.value = ChildAttendanceRecordDetail(
          date: date,
          sessionTitle: currentSession.title,
          sessionType: currentSession.type,
          isHoliday: true,
          holidayMessage: dailyHolidayMessage,
          status: 'holiday',
        );
        return;
      }

      final dateId = DateFormat('dd-MM-yyyy').format(date);
      DocumentSnapshot? recordDoc;

      if (sessionId == null) {
        recordDoc = await dbRefs
            .dailyAttendanceRecordsRef(dateId: dateId)
            .doc(studentId)
            .get();
      } else {
        recordDoc = await dbRefs
            .customAttendanceRecordsRef(sessionId: sessionId)
            .doc(studentId)
            .get();
      }

      if (recordDoc.exists) {
        final rec = AttendanceRecordModel.fromFirestore(recordDoc);
        currentAttendanceRecord.value = ChildAttendanceRecordDetail(
          date: date,
          sessionTitle: currentSession.title,
          sessionType: currentSession.type,
          status: (rec.status ?? 'present').toLowerCase(),
          checkInTime: rec.checkInTime?.toDate(),
          checkOutTime: rec.checkOutTime?.toDate(),
          checkInStatus: rec.checkInStatus,
          checkOutStatus: rec.checkOutStatus,
          scannedBy: rec.scannedBy,
        );
      } else {
        // Cek apakah sudah ada di recentAttendanceRecords memori dulu sebelum query ke Firestore
        final cachedInMonth = recentAttendanceRecords.firstWhereOrNull(
              (r) =>
          r.date.year == date.year &&
              r.date.month == date.month &&
              r.date.day == date.day,
        );
        if (cachedInMonth != null) {
          currentAttendanceRecord.value = cachedInMonth;
          return;
        }

        final startOfDay = Timestamp.fromDate(
          DateTime(date.year, date.month, date.day),
        );
        final endOfDay = Timestamp.fromDate(
          DateTime(date.year, date.month, date.day, 23, 59, 59),
        );
        final recapSnap = await dbRefs.institutionAttendanceRecapRef
            .where('date', isGreaterThanOrEqualTo: startOfDay)
            .where('date', isLessThanOrEqualTo: endOfDay)
            .limit(1)
            .get();

        if (recapSnap.docs.isNotEmpty) {
          final recap = InstitutionAttendanceRecapModel.fromFirestore(
            recapSnap.docs.first as DocumentSnapshot<Map<String, dynamic>>,
          );
          final detail = recap.attendanceData[studentId];
          if (detail != null) {
            currentAttendanceRecord.value = ChildAttendanceRecordDetail(
              date: date,
              sessionTitle: currentSession.title,
              sessionType: currentSession.type,
              status: detail.finalStatus.toLowerCase(),
              checkInTime: detail.checkIn.time?.toDate(),
              checkOutTime: detail.checkOut.time?.toDate(),
              checkInStatus: detail.checkIn.status,
              checkOutStatus: detail.checkOut.status,
              note: detail.notes,
            );
            return;
          }
        }

        currentAttendanceRecord.value = ChildAttendanceRecordDetail(
          date: date,
          sessionTitle: currentSession.title,
          sessionType: currentSession.type,
          status: 'not_recorded',
        );
      }
    } catch (e) {
      debugPrint("Error fetching single child record: $e");
    } finally {
      isLoadingAttendanceRecord.value = false;
    }
  }

  // ===========================================================================
  // 🔹 8. MONTHLY INSTITUTION ATTENDANCE (PIE CHART COUNTS + NON-PRESENT DAYS)
  // ===========================================================================
  void updateInstitutionAttendanceMonth(DateTime newMonth) {
    selectedInstitutionAttendanceMonth.value = newMonth;
    _fetchMonthlyInstitutionAttendance();
  }

  Future<void> _fetchMonthlyInstitutionAttendance() async {
    isLoadingInstitutionAttendance.value = true;
    monthlyInstitutionAttendanceTrend.clear();
    recentAttendanceRecords.clear();
    monthlyNonPresentRecords.clear();

    final studentId = selectedChild.value?.id;
    if (studentId == null) {
      isLoadingInstitutionAttendance.value = false;
      return;
    }

    final year = selectedInstitutionAttendanceMonth.value.year;
    final month = selectedInstitutionAttendanceMonth.value.month;

    final startTs = Timestamp.fromDate(DateTime(year, month, 1, 0, 0, 0));
    final lastDay = DateTime(year, month + 1, 0).day;
    final endTs = Timestamp.fromDate(
      DateTime(year, month, lastDay, 23, 59, 59),
    );

    try {
      final snapshot = await dbRefs.institutionAttendanceRecapRef
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThanOrEqualTo: endTs)
          .get();

      final Map<int, Map<String, double>> dailyCounts = {};
      final List<ChildAttendanceRecordDetail> monthRecordItems = [];
      final List<ChildAttendanceRecordDetail> nonPresentItems = [];

      int presCount = 0;
      int ltCount = 0;
      int sickCount = 0;
      int permCount = 0;
      int absCount = 0;

      final recaps = snapshot.docs
          .map(
            (doc) => InstitutionAttendanceRecapModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        ),
      )
          .toList();

      for (var recap in recaps) {
        final date = recap.date.toDate();
        final day = date.day;

        if (recap.attendanceData.containsKey(studentId)) {
          final detail = recap.attendanceData[studentId]!;
          final status = detail.finalStatus.toLowerCase();
          final inStatus = detail.checkIn.status.toLowerCase();

          dailyCounts.putIfAbsent(
            day,
                () => {
              'present': 0.0,
              'late': 0.0,
              'absent': 0.0,
              'sick': 0.0,
              'permission': 0.0,
            },
          );

          final bool isLate =
              status == 'late' ||
                  inStatus == 'late' ||
                  inStatus == 'late_and_early';

          if ((status == 'present' || status == 'early') && !isLate) {
            dailyCounts[day]!['present'] =
                (dailyCounts[day]!['present'] ?? 0) + 1;
            presCount++;
          } else if (isLate) {
            dailyCounts[day]!['late'] = (dailyCounts[day]!['late'] ?? 0) + 1;
            ltCount++;
          } else if (status == 'absent') {
            dailyCounts[day]!['absent'] =
                (dailyCounts[day]!['absent'] ?? 0) + 1;
            absCount++;
          } else if (status == 'sick') {
            dailyCounts[day]!['sick'] = (dailyCounts[day]!['sick'] ?? 0) + 1;
            sickCount++;
          } else if (status == 'permission') {
            dailyCounts[day]!['permission'] =
                (dailyCounts[day]!['permission'] ?? 0) + 1;
            permCount++;
          }

          final recordItem = ChildAttendanceRecordDetail(
            date: date,
            sessionTitle: recap.title.isNotEmpty
                ? recap.title
                : 'Kehadiran Harian Sekolah',
            sessionType: 'daily',
            status: isLate && status == 'present' ? 'late' : status,
            checkInTime: detail.checkIn.time?.toDate(),
            checkOutTime: detail.checkOut.time?.toDate(),
            checkInStatus: detail.checkIn.status.isNotEmpty
                ? detail.checkIn.status
                : (isLate ? 'late' : 'on_time'),
            checkOutStatus: detail.checkOut.status.isNotEmpty
                ? detail.checkOut.status
                : (status == 'early' ? 'early' : 'on_time'),
            note: detail.notes,
          );

          monthRecordItems.add(recordItem);

          // Simpan tanggal di mana anak pernah Alpha, Sakit, Izin, atau Terlambat agar orang tua bisa langsung memantau
          if (status == 'absent' ||
              status == 'sick' ||
              status == 'permission' ||
              isLate) {
            nonPresentItems.add(recordItem);
          }
        }
      }

      monthRecordItems.sort((a, b) => b.date.compareTo(a.date));
      nonPresentItems.sort((a, b) => b.date.compareTo(a.date));

      recentAttendanceRecords.assignAll(monthRecordItems);
      monthlyNonPresentRecords.assignAll(nonPresentItems);

      monthlyPresentDays.value = presCount;
      monthlyLateDays.value = ltCount;
      monthlySickDays.value = sickCount;
      monthlyPermitDays.value = permCount;
      monthlySickPermitDays.value = sickCount + permCount;
      monthlyAbsentDays.value = absCount;

      final int spCount = sickCount + permCount;
      final int totalTrackedDays = presCount + ltCount + spCount + absCount;
      monthlyAttendanceRate.value = totalTrackedDays > 0
          ? (((presCount + ltCount + (spCount * 0.5)) / totalTrackedDays) *
          100.0)
          .clamp(0.0, 100.0)
          : 100.0;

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