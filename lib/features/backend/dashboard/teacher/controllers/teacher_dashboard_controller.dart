// teacher_dashboard_controller.dart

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
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

enum ScheduleStatus { passed, inProgress, upcoming }

enum ActivityDueStatus { passed, nearDue, dueToday, upcoming }

/// Data Jadwal Mengajar Guru per Slot beserta Ringkasan Kehadiran Siswa pada Sesi Tersebut
class TeacherScheduleSlotData {
  final String id;
  final String subjectId;
  final String subjectName;
  final String classroomId;
  final String classroomName;
  final TimeRange timeRange;
  final ScheduleStatus status;
  final int slotNumber;
  final bool isAttendanceTaken;
  final int presentCount;
  final int sickPermitCount;
  final int absentCount;
  final String? classNote;

  TeacherScheduleSlotData({
    required this.id,
    this.subjectId = '',
    required this.subjectName,
    this.classroomId = '',
    required this.classroomName,
    required this.timeRange,
    required this.status,
    required this.slotNumber,
    required this.isAttendanceTaken,
    this.presentCount = 0,
    this.sickPermitCount = 0,
    this.absentCount = 0,
    this.classNote,
  });
}

/// Insight Aktivitas (Tugas & Kuis) yang Dibuat Guru (Mendukung Filter: Perlu Dinilai, Aktif, Riwayat)
class TeacherActivityInsight {
  final String id;
  final String activityId;
  final String title;
  final ActivityType type;
  final String classroomId;
  final String classroomName;
  final String studyProgramId;
  final DateTime dueDate;
  final ActivityDueStatus status;

  final RxString subjectName;
  final RxString studyProgramName;
  final RxInt submittedCount;
  final RxInt ungradedCount;
  final RxInt totalStudents;
  final RxDouble averageScore;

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
    int? initialUngraded,
    int? initialTotal,
    double? initialAverageScore,
  }) : subjectName = (initialSubject ?? 'Mata Pelajaran').obs,
       studyProgramName = (initialProgram ?? '').obs,
       submittedCount = (initialSubmitted ?? 0).obs,
       ungradedCount = (initialUngraded ?? 0).obs,
       totalStudents = (initialTotal ?? 0).obs,
       averageScore = (initialAverageScore ?? 0.0).obs;

  double get progress => totalStudents.value > 0 ? submittedCount.value / totalStudents.value : 0.0;
  bool get isCountsLoaded => totalStudents.value != -1 && submittedCount.value != -1;
  int get missingSubmissionCount => (totalStudents.value - submittedCount.value).clamp(0, 9999);
  bool get needsGrading => ungradedCount.value > 0;
  bool get isActive => status != ActivityDueStatus.passed;
}

/// Rekapitulasi Kehadiran per Kelas & Mata Pelajaran yang Diajar Guru
class TeacherClassSubjectSummary {
  final String key;
  final String classroomId;
  final String classroomName;
  final String subjectId;
  final String subjectName;
  final int totalStudentsInClass;
  int totalSessionsHeld = 0;
  int totalPresentRecords = 0;
  int totalSickPermitRecords = 0;
  int totalAbsentRecords = 0;
  DateTime? lastSessionDate;

  TeacherClassSubjectSummary({
    required this.key,
    required this.classroomId,
    required this.classroomName,
    required this.subjectId,
    required this.subjectName,
    required this.totalStudentsInClass,
  });

  int get totalStudentRecords => totalPresentRecords + totalSickPermitRecords + totalAbsentRecords;

  double get attendanceRate {
    if (totalStudentRecords == 0) return 100.0;
    final earned = totalPresentRecords + (totalSickPermitRecords * 0.5);
    return ((earned / totalStudentRecords) * 100.0).clamp(0.0, 100.0);
  }
}

/// Data Siswa yang Sering Tidak Hadir (Alpha / Sakit / Izin) pada Mata Pelajaran Guru
class TeacherStudentAbsenceAlert {
  final String studentId;
  final String studentName;
  final String classroomId;
  final String classroomName;
  final String subjectName;
  int absentCount = 0;
  int sickPermitCount = 0;
  int totalSessions = 0;
  DateTime? lastAbsenceDate;
  String lastAbsenceStatus = 'absent';

  TeacherStudentAbsenceAlert({
    required this.studentId,
    required this.studentName,
    required this.classroomId,
    required this.classroomName,
    required this.subjectName,
  });

  int get totalNonPresent => absentCount + sickPermitCount;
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

  // --- Status Penugasan Petugas Absensi (Harian maupun Custom Attendance Hari Ini) ---
  final hasCustomAttendanceOfficerAssignmentToday = false.obs;

  bool get canTakeAttendance =>
      userController.isAttendanceOfficer ||
      CustomAttendanceSessionModel.isAdminOrPrincipalRole(
        userController.userData.value?.role,
      ) ||
      hasCustomAttendanceOfficerAssignmentToday.value;

  // --- Mode Fokus Seksi di Layar ---
  // 'all' | 'schedule_attendance' | 'activities_grading' | 'class_insights'
  final activeDashboardSection = 'all'.obs;

  // --- Filter Tab Tugas & Kuis Guru ---
  // 'needs_grading' | 'active' | 'past' | 'all'
  final activeActivityFilter = 'active'.obs;

  // --- Main State ---
  final isLoading = true.obs;
  final updatingDate = false.obs;
  final selectedDate = DateTime.now().obs;

  final RxList<TeacherScheduleSlotData> scheduleSlots = <TeacherScheduleSlotData>[].obs;
  final RxList<TeacherActivityInsight> activeActivities = <TeacherActivityInsight>[].obs;
  final RxList<TeacherActivityInsight> allTeacherActivities = <TeacherActivityInsight>[].obs;
  final RxList<TeacherClassSubjectSummary> classSubjectSummaries = <TeacherClassSubjectSummary>[].obs;
  final RxList<TeacherStudentAbsenceAlert> studentAbsenceAlerts = <TeacherStudentAbsenceAlert>[].obs;
  final RxList<DayConfig> _dayConfigs = <DayConfig>[].obs;

  // --- Caches for Maximum Database Speed ---
  final Map<String, String> _classroomNameMap = {};
  final Map<String, int> _classStudentCountMap = {};
  final Map<String, String> _subjectNameMap = {};
  final Map<String, String> _studentNameCache = {};
  List<ScheduleSlot> _cachedTeacherTimetable = [];
  List<SubjectAttendanceModel> _cachedTeacherSubjectAttendances = [];
  final List<Map<String, String>> _teacherAssignments = [];

  // --- Summary Stats ---
  final totalClassesSelectedDay = 0.obs;
  final pendingClassesSelectedDay = 0.obs;
  final completedAttendanceSelectedDay = 0.obs;
  final missingAttendanceSelectedDay = 0.obs;

  final totalSubjects = 0.obs;
  final totalClassrooms = 0.obs;
  final totalStudentsTaught = 0.obs;

  // --- Overall Subject Attendance Stats (For PieChart) ---
  final overallSubjectAttendanceRate = 100.0.obs;
  final totalSessionsConducted = 0.obs;
  final totalPresentRecordsCount = 0.obs;
  final totalSickPermitRecordsCount = 0.obs;
  final totalAbsentRecordsCount = 0.obs;

  // --- Grading & Activity Counters ---
  final ungradedSubmissionsCount = 0.obs;
  final activeActivitiesCount = 0.obs;
  final pastActivitiesCount = 0.obs;

  String get _selectedDayName => DateFormat('EEEE', 'en_US').format(selectedDate.value);

  String get runningYear => institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';

  /// Daftar Aktivitas berdasarkan filter tab yang dipilih guru
  List<TeacherActivityInsight> get filteredTeacherActivities {
    final f = activeActivityFilter.value;
    if (f == 'needs_grading') {
      final list = allTeacherActivities.where((a) => a.needsGrading).toList();
      list.sort(
        (a, b) => b.ungradedCount.value.compareTo(a.ungradedCount.value),
      );
      return list;
    } else if (f == 'active') {
      final list = allTeacherActivities.where((a) => a.isActive).toList();
      list.sort((a, b) => a.dueDate.compareTo(b.dueDate));
      return list;
    } else if (f == 'past') {
      final list = allTeacherActivities.where((a) => !a.isActive).toList();
      list.sort((a, b) => b.dueDate.compareTo(a.dueDate));
      return list;
    }
    return allTeacherActivities;
  }

  @override
  void onInit() {
    super.onInit();
    fetchDashboardData();
  }

  void setDashboardSection(String section) {
    activeDashboardSection.value = section;
  }

  void setActivityFilter(String filter) {
    activeActivityFilter.value = filter;
  }

  void stepSelectedDate(int daysDelta) {
    updateSelectedDate(selectedDate.value.add(Duration(days: daysDelta)));
  }

  // ===========================================================================
  // 🔹 1. INSTANT DATE CHANGE (0ms IN-MEMORY FROM CACHED TIMETABLE & ATTENDANCE)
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
      // Jika cache sudah terisi, langsung bangun jadwal dari memori dalam 0ms tanpa query ulang!
      if (_cachedTeacherTimetable.isNotEmpty) {
        _buildScheduleSlotsFromCache();
      } else {
        updatingDate.value = true;
        try {
          final teacherId = userController.userData.value?.id;
          if (teacherId != null) {
            await _fetchUnifiedScheduleAndAttendance(runningYear, teacherId);
          }
        } finally {
          updatingDate.value = false;
        }
      }
    }
  }

  // ===========================================================================
  // 🔹 2. PARALLELIZED MAIN DASHBOARD FETCH (MAXIMIZED SPEED, ZERO N+1)
  // ===========================================================================
  Future<void> fetchDashboardData() async {
    isLoading.value = true;
    final year = runningYear;
    final teacherId = userController.userData.value?.id;

    if (teacherId == null) {
      isLoading.value = false;
      return;
    }

    try {
      // Gelombang 1: Ambil penugasan mengajar, konfigurasi jam, & cek penugasan petugas Custom Attendance secara paralel
      final Future<void> statsFuture = _fetchTeacherStatsAndCaches(year, teacherId);
      final Future<void> dayConfigsFuture = _ensureDayConfigs(year);
      final Future<void> customOfficerFuture = _checkTodayCustomAttendanceOfficer(teacherId);

      await Future.wait<dynamic>([
        statsFuture,
        dayConfigsFuture,
        customOfficerFuture,
      ]);

      // Gelombang 2: Ambil jadwal + rekap absensi kelas & aktivitas/penilaian secara paralel
      final Future<void> schedFuture = _fetchUnifiedScheduleAndAttendance(year, teacherId);
      final Future<void> actFuture = _fetchUnifiedActivitiesAndGrading(year, teacherId);

      await Future.wait<dynamic>([
        schedFuture,
        actFuture,
      ]);
    } catch (e) {
      debugPrint("Error loading teacher dashboard: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _checkTodayCustomAttendanceOfficer(String teacherId) async {
    try {
      final today = DateTime.now();
      final role = userController.userData.value?.role;
      final snap = await dbRefs.customAttendancesRef.where('is_closed', isEqualTo: false).get();

      bool hasAssigned = false;
      for (final doc in snap.docs) {
        final ev = CustomAttendanceSessionModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        if (ev.isActiveOnDate(today) && ev.canUserActAsOfficer(teacherId, role)) {
          hasAssigned = true;
          break;
        }
      }
      hasCustomAttendanceOfficerAssignmentToday.value = hasAssigned;
    } catch (e) {
      debugPrint("Error checking teacher custom attendance officer status: $e");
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

  Future<void> _fetchTeacherStatsAndCaches(
    String year,
    String teacherId,
  ) async {
    _classroomNameMap.clear();
    _subjectNameMap.clear();
    _classStudentCountMap.clear();
    _teacherAssignments.clear();

    final assignmentSnapshot = await dbRefs.teachingAssignmentRef.where('teacher_id', isEqualTo: teacherId).where('running_year', isEqualTo: year).get();

    final uniqueSubjectIds = <String>{};
    final uniqueClassroomIds = <String>{};

    for (var doc in assignmentSnapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final subjectId = data['subject_id'] as String?;
      final classroomId = data['classroom_id'] as String?;

      if (subjectId != null && subjectId.isNotEmpty) {
        uniqueSubjectIds.add(subjectId);
      }
      if (classroomId != null && classroomId.isNotEmpty) {
        uniqueClassroomIds.add(classroomId);
      }
      if ((subjectId ?? '').isNotEmpty && (classroomId ?? '').isNotEmpty) {
        _teacherAssignments.add({
          'classroomId': classroomId!,
          'subjectId': subjectId!,
        });
      }
    }

    totalSubjects.value = uniqueSubjectIds.length;
    totalClassrooms.value = uniqueClassroomIds.length;

    if (uniqueClassroomIds.isEmpty && uniqueSubjectIds.isEmpty) {
      totalStudentsTaught.value = 0;
      return;
    }

    // Ambil nama kelas, nama mapel, dan daftar admission siswa di kelas-kelas tersebut secara PARALEL (1 gelombang!)
    final classList = uniqueClassroomIds.toList();
    final subjList = uniqueSubjectIds.toList();

    final classroomsFuture = classList.isNotEmpty
        ? FirebaseService.getItemsByListId<ClassroomModel>(
            collectionRef: dbRefs.classroomRef,
            listIds: classList,
            fromFirestore: ClassroomModel.fromFirestore,
          )
        : Future.value(<ClassroomModel>[]);

    final subjectsFuture = subjList.isNotEmpty
        ? FirebaseService.getItemsByListId<SubjectModel>(
            collectionRef: dbRefs.subjectRef,
            listIds: subjList,
            fromFirestore: SubjectModel.fromFirestore,
          )
        : Future.value(<SubjectModel>[]);

    // Batch query studentAdmissionRef per 10 classroomId (menghindari N+1 UserService.getStudentByClass)
    final List<Future<QuerySnapshot>> admissionFutures = [];
    for (var i = 0; i < classList.length; i += 10) {
      final chunk = classList.sublist(
        i,
        i + 10 > classList.length ? classList.length : i + 10,
      );
      admissionFutures.add(
        dbRefs.studentAdmissionRef.where('running_year', isEqualTo: year).where('admission_status', isEqualTo: 'active').where('classroom_id', whereIn: chunk).get(),
      );
    }

    final results = await Future.wait<dynamic>([
      classroomsFuture,
      subjectsFuture,
      Future.wait<QuerySnapshot>(admissionFutures),
    ]);

    final classrooms = results[0] as List<ClassroomModel>;
    final subjects = results[1] as List<SubjectModel>;
    final admSnapshots = results[2] as List<QuerySnapshot>;

    for (var c in classrooms) {
      if ((c.id ?? '').isNotEmpty) {
        _classroomNameMap[c.id!] = c.name ?? 'Kelas';
      }
    }
    for (var s in subjects) {
      if ((s.id ?? '').isNotEmpty) {
        _subjectNameMap[s.id!] = s.name ?? 'Mata Pelajaran';
      }
    }

    int totalStudents = 0;
    for (var snap in admSnapshots) {
      for (var doc in snap.docs) {
        final adm = StudentAdmissionModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        final cid = adm.classroomId ?? '';
        if (cid.isNotEmpty) {
          _classStudentCountMap[cid] = (_classStudentCountMap[cid] ?? 0) + 1;
          totalStudents++;
        }
        final uid = adm.userId ?? '';
        if (uid.isNotEmpty && (adm.name ?? '').isNotEmpty) {
          _studentNameCache[uid] = adm.name!;
        }
      }
    }
    totalStudentsTaught.value = totalStudents;
  }

  // ===========================================================================
  // 🔹 3. UNIFIED SCHEDULE + SUBJECT ATTENDANCE + STUDENT ABSENCE INSIGHTS
  // ===========================================================================
  Future<void> _fetchUnifiedScheduleAndAttendance(
    String year,
    String teacherId,
  ) async {
    try {
      // Ambil seluruh slot jadwal mengajar guru & seluruh riwayat absensi mapel guru secara paralel (1x saja!)
      final results = await Future.wait<dynamic>([
        dbRefs.scheduleRef.doc(year).collection('timeslot').where('teacherId', isEqualTo: teacherId).get(),
        dbRefs.subjectAttendanceRef.where('teacher_id', isEqualTo: teacherId).where('running_year', isEqualTo: year).get(),
      ]);

      final schedSnap = results[0] as QuerySnapshot;
      final attSnap = results[1] as QuerySnapshot;

      _cachedTeacherTimetable = schedSnap.docs
          .map((doc) {
            final mapData = doc.data() as Map<String, dynamic>;
            final s = ScheduleSlot.fromJson(mapData);
            s.slotNumber = mapData['slotNumber'] as int?;
            return s;
          })
          .where((s) => !s.isEmpty)
          .toList();

      _cachedTeacherSubjectAttendances = attSnap.docs
          .map(
            (doc) => SubjectAttendanceModel.fromFirestore(
              doc as DocumentSnapshot<Map<String, dynamic>>,
            ),
          )
          .toList();

      // 1. Bangun Jadwal pada Tanggal Terpilih (0ms)
      _buildScheduleSlotsFromCache();

      // 2. Hitung Rekap Kehadiran per Kelas/Mapel & Daftar Siswa Sering Alpha (0ms + batch nama siswa jika diperlukan)
      await _computeClassAttendanceAndAbsenceAlerts();
    } catch (e) {
      debugPrint("Error in _fetchUnifiedScheduleAndAttendance: $e");
    }
  }

  void _buildScheduleSlotsFromCache() {
    scheduleSlots.clear();
    final rawSlots = _cachedTeacherTimetable.where((s) => s.day == _selectedDayName).toList();

    if (rawSlots.isEmpty) {
      totalClassesSelectedDay.value = 0;
      pendingClassesSelectedDay.value = 0;
      completedAttendanceSelectedDay.value = 0;
      missingAttendanceSelectedDay.value = 0;
      return;
    }

    // Petakan absensi pada tanggal terpilih berdasarkan nomor slot
    final selDate = selectedDate.value;
    final Map<int, SubjectAttendanceModel> slotAttendanceMap = {};
    for (var att in _cachedTeacherSubjectAttendances) {
      final dt = att.dateTime?.toDate();
      if (dt == null) continue;
      if (dt.year == selDate.year && dt.month == selDate.month && dt.day == selDate.day) {
        for (var sNum in (att.slotNumbers ?? <int>[])) {
          slotAttendanceMap[sNum] = att;
        }
      }
    }

    final now = DateTime.now();
    final isToday = selDate.year == now.year && selDate.month == now.month && selDate.day == now.day;
    final isPastDate = selDate.isBefore(DateTime(now.year, now.month, now.day));

    int compCount = 0;
    int missCount = 0;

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

      final attDoc = slotAttendanceMap[slotNum];
      final bool isTaken = attDoc != null;
      int pres = 0;
      int sp = 0;
      int abs = 0;

      if (attDoc != null && attDoc.attendanceData != null) {
        attDoc.attendanceData!.forEach((_, rawVal) {
          final st = (rawVal is Map ? rawVal['status'] : (rawVal is String ? rawVal : 'present')).toString().toLowerCase();
          if (st == 'present') {
            pres++;
          } else if (st == 'sick' || st == 'permission') {
            sp++;
          } else {
            abs++;
          }
        });
      }

      if (isTaken) {
        compCount++;
      } else if (status == ScheduleStatus.passed) {
        missCount++;
      }

      scheduleSlots.add(
        TeacherScheduleSlotData(
          id: '${slot.day}_${slot.slotNumber}',
          subjectId: slot.subjectId ?? '',
          subjectName: _subjectNameMap[slot.subjectId] ?? 'Mata Pelajaran',
          classroomId: slot.classroomId ?? '',
          classroomName: _classroomNameMap[slot.classroomId] ?? 'Kelas',
          timeRange: timeRange,
          status: status,
          slotNumber: slotNum,
          isAttendanceTaken: isTaken,
          presentCount: pres,
          sickPermitCount: sp,
          absentCount: abs,
          classNote: attDoc?.note,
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
    completedAttendanceSelectedDay.value = compCount;
    missingAttendanceSelectedDay.value = missCount;
  }

  Future<void> _computeClassAttendanceAndAbsenceAlerts() async {
    final Map<String, TeacherClassSubjectSummary> summaryMap = {};

    // Inisialisasi dari penugasan mengajar guru
    for (var assign in _teacherAssignments) {
      final cid = assign['classroomId'] ?? '';
      final sid = assign['subjectId'] ?? '';
      final key = '${cid}_$sid';
      summaryMap[key] = TeacherClassSubjectSummary(
        key: key,
        classroomId: cid,
        classroomName: _classroomNameMap[cid] ?? 'Kelas',
        subjectId: sid,
        subjectName: _subjectNameMap[sid] ?? 'Mata Pelajaran',
        totalStudentsInClass: _classStudentCountMap[cid] ?? 0,
      );
    }

    int totSessions = 0;
    int totPresent = 0;
    int totSickPermit = 0;
    int totAbsent = 0;

    final Map<String, TeacherStudentAbsenceAlert> studentAlertsMap = {};
    final Set<String> missingStudentUserIds = {};

    for (var att in _cachedTeacherSubjectAttendances) {
      final cid = att.classroomId ?? '';
      final sid = att.subjectId ?? '';
      if (cid.isEmpty || sid.isEmpty) continue;

      totSessions++;
      final key = '${cid}_$sid';
      final item = summaryMap.putIfAbsent(
        key,
        () => TeacherClassSubjectSummary(
          key: key,
          classroomId: cid,
          classroomName: _classroomNameMap[cid] ?? 'Kelas',
          subjectId: sid,
          subjectName: _subjectNameMap[sid] ?? 'Mata Pelajaran',
          totalStudentsInClass: _classStudentCountMap[cid] ?? 0,
        ),
      );

      item.totalSessionsHeld++;
      final dt = att.dateTime?.toDate();
      if (dt != null && (item.lastSessionDate == null || dt.isAfter(item.lastSessionDate!))) {
        item.lastSessionDate = dt;
      }

      if (att.attendanceData != null) {
        att.attendanceData!.forEach((studentId, rawVal) {
          final st = (rawVal is Map ? rawVal['status'] : (rawVal is String ? rawVal : 'present')).toString().toLowerCase();

          if (st == 'present') {
            item.totalPresentRecords++;
            totPresent++;
          } else if (st == 'sick' || st == 'permission') {
            item.totalSickPermitRecords++;
            totSickPermit++;
          } else {
            item.totalAbsentRecords++;
            totAbsent++;
          }

          if (st != 'present') {
            if (!_studentNameCache.containsKey(studentId)) {
              missingStudentUserIds.add(studentId);
            }
            final alertKey = '${studentId}_${cid}_$sid';
            final alert = studentAlertsMap.putIfAbsent(
              alertKey,
              () => TeacherStudentAbsenceAlert(
                studentId: studentId,
                studentName: _studentNameCache[studentId] ?? 'Siswa',
                classroomId: cid,
                classroomName: item.classroomName,
                subjectName: item.subjectName,
              ),
            );
            if (st == 'absent') {
              alert.absentCount++;
            } else {
              alert.sickPermitCount++;
            }
            alert.totalSessions = item.totalSessionsHeld;
            if (dt != null && (alert.lastAbsenceDate == null || dt.isAfter(alert.lastAbsenceDate!))) {
              alert.lastAbsenceDate = dt;
              alert.lastAbsenceStatus = st;
            }
          }
        });
      }
    }

    // Batch fetch nama siswa yang pernah tidak hadir jika belum ada di cache
    if (missingStudentUserIds.isNotEmpty) {
      try {
        final users = await FirebaseService.getItemsByListId<UserModel>(
          collectionRef: dbRefs.userRef,
          listIds: missingStudentUserIds.take(30).toList(),
          fromFirestore: UserModel.fromFirestore,
        );
        for (var u in users) {
          if ((u.id ?? '').isNotEmpty && (u.name ?? '').isNotEmpty) {
            _studentNameCache[u.id!] = u.name!;
          }
        }
      } catch (_) {}
    }

    final List<TeacherStudentAbsenceAlert> resolvedAlerts = studentAlertsMap.values.map((a) {
      final resolvedName = _studentNameCache[a.studentId] ?? a.studentName;
      return TeacherStudentAbsenceAlert(
          studentId: a.studentId,
          studentName: resolvedName,
          classroomId: a.classroomId,
          classroomName: a.classroomName,
          subjectName: a.subjectName,
        )
        ..absentCount = a.absentCount
        ..sickPermitCount = a.sickPermitCount
        ..totalSessions = a.totalSessions
        ..lastAbsenceDate = a.lastAbsenceDate
        ..lastAbsenceStatus = a.lastAbsenceStatus;
    }).toList();

    resolvedAlerts.sort((a, b) {
      final absCmp = b.absentCount.compareTo(a.absentCount);
      if (absCmp != 0) return absCmp;
      return b.totalNonPresent.compareTo(a.totalNonPresent);
    });

    final sortedClassSummaries = summaryMap.values.toList()
      ..sort((a, b) {
        final sessCmp = b.totalSessionsHeld.compareTo(a.totalSessionsHeld);
        if (sessCmp != 0) return sessCmp;
        return a.classroomName.compareTo(b.classroomName);
      });

    classSubjectSummaries.assignAll(sortedClassSummaries);
    studentAbsenceAlerts.assignAll(resolvedAlerts.take(15).toList());

    totalSessionsConducted.value = totSessions;
    totalPresentRecordsCount.value = totPresent;
    totalSickPermitRecordsCount.value = totSickPermit;
    totalAbsentRecordsCount.value = totAbsent;

    final int allRecs = totPresent + totSickPermit + totAbsent;
    overallSubjectAttendanceRate.value = allRecs > 0
        ? (((totPresent + (totSickPermit * 0.5)) / allRecs) * 100.0).clamp(
            0.0,
            100.0,
          )
        : 100.0;
  }

  // ===========================================================================
  // 🔹 4. UNIFIED ACTIVITIES, SUBMISSIONS & GRADING PROGRESS (BATCHED, NO N+1)
  // ===========================================================================
  Future<void> _fetchUnifiedActivitiesAndGrading(
    String year,
    String teacherId,
  ) async {
    try {
      activeActivities.clear();
      allTeacherActivities.clear();

      final assignedClassIds = _classroomNameMap.keys.toList();
      if (assignedClassIds.isEmpty) return;

      final List<ActivityType> targetTypes = [
        ActivityType.quiz,
        ActivityType.task,
      ];

      final snapshot = await dbRefs.activityRef
          .where(
            'type',
            whereIn: targetTypes.map((t) => Activity.activityTypeString(t)).toList(),
          )
          .where('userId', isEqualTo: teacherId)
          .get();

      final List<Activity> activities = snapshot.docs
          .map(
            (doc) => Activity.fromFirebase(
              doc as DocumentSnapshot<Map<String, dynamic>>,
            ),
          )
          .toList();
      if (activities.isEmpty) return;

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final threeDaysFromNow = today.add(const Duration(days: 3));
      final thirtyDaysAgo = today.subtract(const Duration(days: 30));

      final Set<String> studyProgramIds = {};
      final Set<String> quizActivityIds = {};
      final Set<String> taskActivityIds = {};

      final List<TeacherActivityInsight> builtList = [];

      for (var activity in activities) {
        if (activity.assignedClassIds == null || activity.classSchedules == null) {
          continue;
        }
        final actId = activity.id;
        if (actId.isEmpty) continue;

        final relevantClassIds = activity.assignedClassIds!.where(
          (classId) => assignedClassIds.contains(classId),
        );

        for (var classId in relevantClassIds) {
          final scheduleMap = activity.classSchedules![classId];
          if (scheduleMap == null) continue;

          final dueDateTimestamp = scheduleMap['endTime'];
          if (dueDateTimestamp is! Timestamp) continue;

          final dueDate = dueDateTimestamp.toDate();
          final dueDateTime = DateTime(dueDate.year, dueDate.month, dueDate.day);

          // Simpan tugas aktif maupun tugas 30 hari terakhir (agar guru tetap bisa melihat yang perlu dinilai)
          if (dueDateTime.isBefore(thirtyDaysAgo)) continue;

          ActivityDueStatus status;
          if (dueDate.isBefore(now)) {
            status = ActivityDueStatus.passed;
          } else if (dueDateTime.isAtSameMomentAs(today)) {
            status = ActivityDueStatus.dueToday;
          } else if (dueDateTime.isBefore(threeDaysFromNow)) {
            status = ActivityDueStatus.nearDue;
          } else {
            status = ActivityDueStatus.upcoming;
          }

          if (activity.studyProgramId.isNotEmpty) {
            studyProgramIds.add(activity.studyProgramId);
          }
          if (activity.type == ActivityType.quiz) {
            quizActivityIds.add(actId);
          } else {
            taskActivityIds.add(actId);
          }

          builtList.add(
            TeacherActivityInsight(
              id: '${actId}_$classId',
              activityId: actId,
              title: activity.title,
              type: activity.type,
              classroomId: classId,
              classroomName: _classroomNameMap[classId] ?? 'Kelas',
              studyProgramId: activity.studyProgramId,
              dueDate: dueDate,
              status: status,
              initialSubject: _subjectNameMap[activity.studyProgramId] ?? 'Mata Pelajaran',
              initialProgram: '',
              initialSubmitted: 0,
              initialUngraded: 0,
              initialTotal: _classStudentCountMap[classId] ?? 0,
            ),
          );
        }
      }

      if (builtList.isEmpty) return;

      // Batch fetch StudyPrograms, QuizResults, dan TaskSubmissions secara paralel (Tanpa N+1 loop!)
      final studyProgramFuture = studyProgramIds.isNotEmpty
          ? FirebaseService.getItemsByListId<StudyProgram>(
              collectionRef: dbRefs.studyProgramRef,
              listIds: studyProgramIds.toList(),
              fromFirestore: StudyProgram.fromFirestore,
            )
          : Future.value(<StudyProgram>[]);

      final List<Future<QuerySnapshot>> quizChunks = [];
      final qList = quizActivityIds.toList();
      for (var i = 0; i < qList.length; i += 10) {
        final chunk = qList.sublist(
          i,
          i + 10 > qList.length ? qList.length : i + 10,
        );
        quizChunks.add(
          dbRefs.quizResultRef.where('activityId', whereIn: chunk).get(),
        );
      }

      final List<Future<QuerySnapshot>> taskChunks = [];
      final tList = taskActivityIds.toList();
      for (var i = 0; i < tList.length; i += 10) {
        final chunk = tList.sublist(
          i,
          i + 10 > tList.length ? tList.length : i + 10,
        );
        taskChunks.add(
          dbRefs.taskSubmissionsRef.where('activityId', whereIn: chunk).get(),
        );
      }

      final batchRes = await Future.wait<dynamic>([
        studyProgramFuture,
        Future.wait<QuerySnapshot>(quizChunks),
        Future.wait<QuerySnapshot>(taskChunks),
      ]);

      final studyPrograms = batchRes[0] as List<StudyProgram>;
      final quizSnaps = batchRes[1] as List<QuerySnapshot>;
      final taskSnaps = batchRes[2] as List<QuerySnapshot>;

      final Map<String, StudyProgram> spMap = {};
      final Set<String> missingSubjIds = {};
      for (var sp in studyPrograms) {
        spMap[sp.id] = sp;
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

      // Kelompokkan QuizResult per '${activityId}_$classroomId'
      final Map<String, Set<String>> quizSubmittedUsers = {};
      final Map<String, Set<String>> quizUngradedUsers = {};
      final Map<String, List<double>> quizScores = {};

      for (var snap in quizSnaps) {
        for (var doc in snap.docs) {
          final qr = QuizResultModel.fromFirestore(
            doc as DocumentSnapshot<Map<String, dynamic>>,
          );
          final key = '${qr.activityId}_${qr.classroomId}';
          final uid = qr.userId ?? '';
          if (uid.isEmpty) continue;

          quizSubmittedUsers.putIfAbsent(key, () => {}).add(uid);
          if (qr.isValidated != true) {
            quizUngradedUsers.putIfAbsent(key, () => {}).add(uid);
          } else {
            double pct = qr.markPercentage ?? 0.0;
            if (pct == 0.0 && (qr.maxMark ?? 0) > 0) {
              pct = ((qr.totalMark ?? 0) / qr.maxMark!) * 100.0;
            }
            quizScores.putIfAbsent(key, () => []).add(pct);
          }
        }
      }

      // Kelompokkan TaskSubmission per '${activityId}_$classroomId'
      final Map<String, Set<String>> taskSubmittedUsers = {};
      final Map<String, int> taskUngradedCounts = {};
      final Map<String, List<double>> taskScores = {};

      for (var snap in taskSnaps) {
        for (var doc in snap.docs) {
          final ts = TaskSubmission.fromFirestore(
            doc as DocumentSnapshot<Map<String, dynamic>>,
          );
          final key = '${ts.activityId}_${ts.classroomId}';
          final sIds = ts.studentIds ?? [];
          if (sIds.isNotEmpty) {
            taskSubmittedUsers.putIfAbsent(key, () => {}).addAll(sIds);
          } else if ((ts.submittedBy ?? '').isNotEmpty) {
            taskSubmittedUsers.putIfAbsent(key, () => {}).add(ts.submittedBy!);
          }

          final st = (ts.status ?? '').toLowerCase();
          if (st != 'accepted' && st != 'rejected') {
            taskUngradedCounts[key] = (taskUngradedCounts[key] ?? 0) + 1;
          } else if (st == 'accepted' && ts.grade != null) {
            taskScores.putIfAbsent(key, () => []).add(ts.grade!.toDouble());
          }
        }
      }

      int totalUngraded = 0;
      int actCount = 0;
      int pstCount = 0;

      for (var insight in builtList) {
        final sp = spMap[insight.studyProgramId];
        if (sp != null) {
          insight.studyProgramName.value = sp.name ?? '';
          insight.subjectName.value = _subjectNameMap[sp.subjectId] ?? 'Mata Pelajaran';
        }

        final key = insight.id;
        if (insight.type == ActivityType.quiz) {
          final subSet = quizSubmittedUsers[key] ?? {};
          final ungrSet = quizUngradedUsers[key] ?? {};
          final scores = quizScores[key] ?? [];
          insight.submittedCount.value = subSet.length;
          insight.ungradedCount.value = ungrSet.length;
          if (scores.isNotEmpty) {
            insight.averageScore.value = scores.fold(0.0, (a, b) => a + b) / scores.length;
          }
        } else {
          final subSet = taskSubmittedUsers[key] ?? {};
          final ungr = taskUngradedCounts[key] ?? 0;
          final scores = taskScores[key] ?? [];
          insight.submittedCount.value = subSet.length;
          insight.ungradedCount.value = ungr;
          if (scores.isNotEmpty) {
            insight.averageScore.value = scores.fold(0.0, (a, b) => a + b) / scores.length;
          }
        }

        totalUngraded += insight.ungradedCount.value;
        if (insight.isActive) {
          actCount++;
        } else {
          pstCount++;
        }
      }

      ungradedSubmissionsCount.value = totalUngraded;
      activeActivitiesCount.value = actCount;
      pastActivitiesCount.value = pstCount;

      if (totalUngraded > 0) {
        activeActivityFilter.value = 'needs_grading';
      } else if (actCount > 0) {
        activeActivityFilter.value = 'active';
      } else {
        activeActivityFilter.value = 'past';
      }

      builtList.sort((a, b) => a.dueDate.compareTo(b.dueDate));
      allTeacherActivities.assignAll(builtList);
      activeActivities.assignAll(builtList.where((a) => a.isActive).toList());
    } catch (e) {
      debugPrint("Error in _fetchUnifiedActivitiesAndGrading: $e");
    }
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
