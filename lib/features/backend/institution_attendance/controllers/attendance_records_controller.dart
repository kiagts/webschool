import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class AttendanceSessionItem {
  final String? id;
  final String title;
  final String type;

  AttendanceSessionItem({this.id, required this.title, required this.type});
}

class AttendanceRecordsController extends GetxController {
  final BuildContext context;
  AttendanceRecordsController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  final isLoading = true.obs;
  final isFetchingRecords = false.obs;

  final selectedDate = DateTime.now().obs;

  final availableSessions = RxList<AttendanceSessionItem>([]);
  final selectedSessionId = RxnString();

  final studentRecords = RxList<Map<String, dynamic>>([]);

  // --- STATE KHUSUS HARI LIBUR ---
  final isHolidayState = false.obs;
  final holidayMessageState = ''.obs;

  // --- FITUR FILTER, SEARCH & SMART VIEW (BIG DATA) ---
  String get allClassesLabel => AppHelper.translate("all_classes");

  final activeFilters = <String>{}.obs;
  final searchQuery = ''.obs;
  final selectedClassFilter = ''.obs;
  final availableClasses = RxList<String>([]);

  /// Mode tampilan Smart View: 'compact' (Daftar Ringkas) atau 'by_class' (Grup Per Kelas)
  final smartViewMode = 'compact'.obs;
  final expandedClassGroups = <String>{}.obs;

  final totalStudents = 0.obs;

  // -- STATISTIK CHECK IN --
  final inPresentCount = 0.obs;
  final inLateCount = 0.obs;
  final inAbsentCount = 0.obs;

  // -- STATISTIK CHECK OUT --
  final outPresentCount = 0.obs;
  final outEarlyCount = 0.obs;
  final outAbsentCount = 0.obs;

  // ===========================================================================
  // IN-MEMORY CACHE UNTUK MENGHEMAT BIAYA READ FIRESTORE (FAST & CHEAP)
  // ===========================================================================
  // Data siswa aktif dan aturan kehadiran sekolah bersifat statis sepanjang sesi.
  // Dengan menyimpan di memori, ganti tanggal / ganti sesi TIDAK membaca ulang
  // ribuan dokumen studentAdmissionRef & attendanceRuleRef.
  List<StudentAdmissionModel>? _cachedActiveStudents;
  String? _cachedRunningYear;
  InstitutionAttendanceModel? _cachedAttendanceRule;
  bool _ruleLoaded = false;
  bool _classesLoaded = false;

  @override
  void onInit() {
    super.onInit();
    selectedClassFilter.value = allClassesLabel;
    availableClasses.assignAll([allClassesLabel]);

    _initLoadAll();
  }

  Future<void> _initLoadAll() async {
    isLoading.value = true;
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      // Jalankan query data statis (Kelas, Aturan Sekolah, Siswa Aktif) dan
      // data sesi hari ini secara paralel agar waktu tunggu (latency) minimal.
      await Future.wait([
        _ensureClassesLoaded(),
        _ensureAttendanceRuleLoaded(),
        _ensureActiveStudentsLoaded(runningYear),
      ]);

      await _fetchSessionsAndRecords(showFullLoader: false);
    } catch (e) {
      debugPrint("Error initializing attendance records: $e");
    } finally {
      isLoading.value = false;
    }
  }

  /// Paksa muat ulang seluruh cache jika admin menekan tombol Refresh manual
  Future<void> refreshAllData({bool forceRefreshStaticCache = false}) async {
    if (forceRefreshStaticCache) {
      _cachedActiveStudents = null;
      _ruleLoaded = false;
      _classesLoaded = false;
    }
    final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
    await Future.wait([
      _ensureClassesLoaded(),
      _ensureAttendanceRuleLoaded(),
      _ensureActiveStudentsLoaded(runningYear),
    ]);
    await _fetchSessionsAndRecords(showFullLoader: false);
  }

  Future<void> _ensureClassesLoaded() async {
    if (_classesLoaded && availableClasses.length > 1) return;
    try {
      final classModels = await AcademyService.getClassroom();
      final List<String> classNames = classModels.map((c) => c.name ?? '-').toSet().toList()..sort();

      availableClasses.assignAll([allClassesLabel, ...classNames]);
      _classesLoaded = true;
    } catch (e) {
      debugPrint("Error fetching classes: $e");
    }
  }

  Future<void> _ensureAttendanceRuleLoaded() async {
    if (_ruleLoaded) return;
    try {
      final rulesSnap = await dbRefs.attendanceRuleRef.get();
      if (rulesSnap.exists) {
        _cachedAttendanceRule = InstitutionAttendanceModel.fromFirestore(rulesSnap);
      }
      _ruleLoaded = true;
    } catch (e) {
      debugPrint("Error fetching attendance rule: $e");
    }
  }

  Future<List<StudentAdmissionModel>> _ensureActiveStudentsLoaded(
    String runningYear,
  ) async {
    if (_cachedActiveStudents != null && _cachedRunningYear == runningYear) {
      return _cachedActiveStudents!;
    }
    final QuerySnapshot admissionSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();

    final students = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((student) => student.userId != null && student.userId!.isNotEmpty).toList();

    _cachedActiveStudents = students;
    _cachedRunningYear = runningYear;
    return students;
  }

  void changeDate(DateTime newDate) {
    final oldDate = selectedDate.value;
    if (oldDate.year == newDate.year && oldDate.month == newDate.month && oldDate.day == newDate.day) {
      return;
    }
    selectedDate.value = newDate;
    // Hanya mengambil sesi & record pada tanggal tersebut tanpa re-fetch daftar siswa
    _fetchSessionsAndRecords(showFullLoader: false);
  }

  void changeSession(String? sessionId) {
    if (selectedSessionId.value == sessionId) return;
    selectedSessionId.value = sessionId;
    activeFilters.clear();
    searchQuery.value = '';
    selectedClassFilter.value = allClassesLabel;
    _fetchRecordsOnly();
  }

  void toggleFilter(String mode) {
    if (mode == 'all') {
      activeFilters.clear();
    } else {
      if (activeFilters.contains(mode)) {
        activeFilters.remove(mode);
      } else {
        activeFilters.add(mode);
      }
    }
  }

  void toggleClassGroup(String className) {
    if (expandedClassGroups.contains(className)) {
      expandedClassGroups.remove(className);
    } else {
      expandedClassGroups.add(className);
    }
  }

  // --- GETTER UNTUK LIST YANG SUDAH DI-FILTER & DI-SEARCH ---
  List<Map<String, dynamic>> get filteredStudentRecords {
    var list = studentRecords.toList();

    // 1. Filter by 6 Kategori Status (Multiple Select)
    if (activeFilters.isNotEmpty) {
      final inFilters = activeFilters.where((f) => f.startsWith('in_')).toList();
      final outFilters = activeFilters.where((f) => f.startsWith('out_')).toList();

      list = list.where((r) {
        bool matchIn = inFilters.isEmpty;
        if (!matchIn) {
          for (var f in inFilters) {
            if (f == 'in_present' && r['check_in_time'] != null && r['check_in_status'] != 'late' && r['check_in_status'] != 'late_and_early') {
              matchIn = true;
            }
            if (f == 'in_late' && r['check_in_time'] != null && (r['check_in_status'] == 'late' || r['check_in_status'] == 'late_and_early')) {
              matchIn = true;
            }
            if (f == 'in_absent' && r['check_in_time'] == null) {
              matchIn = true;
            }
          }
        }

        bool matchOut = outFilters.isEmpty;
        if (!matchOut) {
          for (var f in outFilters) {
            if (f == 'out_present' && r['check_out_time'] != null && r['check_out_status'] != 'early' && r['check_out_status'] != 'late_and_early') {
              matchOut = true;
            }
            if (f == 'out_early' && r['check_out_time'] != null && (r['check_out_status'] == 'early' || r['check_out_status'] == 'late_and_early')) {
              matchOut = true;
            }
            if (f == 'out_absent' && r['check_out_time'] == null) {
              matchOut = true;
            }
          }
        }

        return matchIn && matchOut;
      }).toList();
    }

    // 2. Filter by Kelas
    if (selectedClassFilter.value.isNotEmpty && selectedClassFilter.value != allClassesLabel) {
      list = list.where((r) => r['class_name'] == selectedClassFilter.value).toList();
    }

    // 3. Filter by Pencarian Nama / Kelas
    if (searchQuery.value.isNotEmpty) {
      final q = searchQuery.value.toLowerCase();
      list = list.where((r) {
        final name = (r['name'] ?? '').toString().toLowerCase();
        final cls = (r['class_name'] ?? '').toString().toLowerCase();
        return name.contains(q) || cls.contains(q);
      }).toList();
    }

    return list;
  }

  /// Pengelompokan data per kelas untuk Smart View (mendukung ratusan/ribuan siswa)
  Map<String, List<Map<String, dynamic>>> get groupedByClass {
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (final rec in filteredStudentRecords) {
      final String cls = (rec['class_name'] ?? '-').toString();
      grouped.putIfAbsent(cls, () => []).add(rec);
    }
    final sortedKeys = grouped.keys.toList()..sort();
    return {for (final k in sortedKeys) k: grouped[k]!};
  }

  /// Ringkasan per kelas untuk header accordion Smart View
  ({int total, int inPresent, int inLate, int inAbsent, int outDone}) getClassSummary(List<Map<String, dynamic>> records) {
    int p = 0, l = 0, a = 0, out = 0;
    for (final r in records) {
      if (r['check_in_time'] != null) {
        if (r['check_in_status'] == 'late' || r['check_in_status'] == 'late_and_early') {
          l++;
        } else {
          p++;
        }
      } else {
        a++;
      }
      if (r['check_out_time'] != null) {
        out++;
      }
    }
    return (
      total: records.length,
      inPresent: p,
      inLate: l,
      inAbsent: a,
      outDone: out,
    );
  }

  /// Distribusi waktu kedatangan (Check-In) untuk grafik batang waktu kedatangan
  List<({String label, int onTime, int late})> get arrivalDistributionBuckets {
    final List<String> labels = [
      '<06:30',
      '06:30',
      '07:00',
      '07:30',
      '08:00',
      '>08:30',
    ];
    final List<int> onTimeCounts = List.filled(6, 0);
    final List<int> lateCounts = List.filled(6, 0);

    for (final r in studentRecords) {
      final Timestamp? ts = r['check_in_time'] as Timestamp?;
      if (ts == null) continue;
      final dt = ts.toDate();
      final int minutes = dt.hour * 60 + dt.minute;
      int bucketIdx;
      if (minutes < 390) {
        bucketIdx = 0; // < 06:30
      } else if (minutes < 420) {
        bucketIdx = 1; // 06:30 - 06:59
      } else if (minutes < 450) {
        bucketIdx = 2; // 07:00 - 07:29
      } else if (minutes < 480) {
        bucketIdx = 3; // 07:30 - 07:59
      } else if (minutes <= 510) {
        bucketIdx = 4; // 08:00 - 08:30
      } else {
        bucketIdx = 5; // > 08:30
      }

      final bool isLate = r['check_in_status'] == 'late' || r['check_in_status'] == 'late_and_early';
      if (isLate) {
        lateCounts[bucketIdx]++;
      } else {
        onTimeCounts[bucketIdx]++;
      }
    }

    return List.generate(
      labels.length,
      (i) => (
        label: labels[i],
        onTime: onTimeCounts[i],
        late: lateCounts[i],
      ),
    );
  }

  Future<void> _fetchSessionsAndRecords({bool showFullLoader = true}) async {
    if (showFullLoader) {
      isLoading.value = true;
    } else {
      isFetchingRecords.value = true;
    }

    try {
      isHolidayState.value = false;
      holidayMessageState.value = '';

      final d = selectedDate.value;
      final startOfDay = Timestamp.fromDate(DateTime(d.year, d.month, d.day));
      final endOfDay = Timestamp.fromDate(DateTime(d.year, d.month, d.day, 23, 59, 59));

      String dailyTitle = AppHelper.translate("routine_daily_attendance");

      // Ambil Special Cases dan Custom Attendance Sessions secara PARALEL (1 round-trip)
      final results = await Future.wait([
        dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get(),
        dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get(),
        _ensureAttendanceRuleLoaded(),
      ]);

      final specialSnap = results[0] as QuerySnapshot;
      final eventSnap = results[1] as QuerySnapshot;

      AttendanceSpecialCaseModel? validSpecialCase;
      for (var doc in specialSnap.docs) {
        final sc = AttendanceSpecialCaseModel.fromFirestore(doc);
        if (sc.appliesGlobally || sc.isForAllStudents || sc.participantType == 'classroom') {
          validSpecialCase = sc;
          break;
        }
      }

      if (validSpecialCase != null) {
        if (!validSpecialCase.allowDailyAttendance) {
          isHolidayState.value = true;
          dailyTitle = validSpecialCase.title ?? AppHelper.translate("holiday_title");
          holidayMessageState.value = validSpecialCase.note ?? validSpecialCase.description ?? AppHelper.translate("today_is_free");
        } else {
          dailyTitle = '${AppHelper.translate("daily_prefix")}: ${validSpecialCase.title ?? AppHelper.translate("special_rules")}';
        }
      } else if (_cachedAttendanceRule != null) {
        final dayName = DateFormat('EEEE', 'en_US').format(selectedDate.value).toLowerCase();
        final ruleForToday = _cachedAttendanceRule!.studentRule.dailyRules[dayName];

        if (ruleForToday == null || !ruleForToday.isActive) {
          isHolidayState.value = true;
          dailyTitle = AppHelper.translate("weekend_holiday");
          holidayMessageState.value = AppHelper.translate("regular_schedule_closed_on_holidays");
        }
      }

      final List<AttendanceSessionItem> sessions = [
        AttendanceSessionItem(id: null, title: dailyTitle, type: 'daily'),
      ];

      for (var doc in eventSnap.docs) {
        final event = CustomAttendanceSessionModel.fromFirestore(doc);
        if (event.isClosed) continue;
        if (event.targetParticipants == 'teacher') continue;
        sessions.add(
          AttendanceSessionItem(
            id: event.id,
            title: event.title,
            type: 'event',
          ),
        );
      }

      availableSessions.assignAll(sessions);
      selectedSessionId.value = null;
      activeFilters.clear();

      await _fetchRecordsOnly();
    } catch (e) {
      debugPrint("Error fetching sessions: $e");
    } finally {
      isLoading.value = false;
      isFetchingRecords.value = false;
    }
  }

  Future<void> _fetchRecordsOnly() async {
    isFetchingRecords.value = true;
    try {
      final currentSession = availableSessions.firstWhereOrNull((s) => s.id == selectedSessionId.value);
      if (isHolidayState.value && currentSession?.type == 'daily') {
        studentRecords.clear();
        totalStudents.value = 0;
        inPresentCount.value = 0;
        inLateCount.value = 0;
        inAbsentCount.value = 0;
        outPresentCount.value = 0;
        outEarlyCount.value = 0;
        outAbsentCount.value = 0;
        return;
      }

      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final dateId = DateFormat('dd-MM-yyyy').format(selectedDate.value);

      // Gunakan cache daftar siswa aktif (0 dokumen read jika sudah di-cache!)
      // dan ambil dokumen absensi hari/sesi tersebut secara paralel.
      final results = await Future.wait([
        _ensureActiveStudentsLoaded(runningYear),
        selectedSessionId.value == null ? dbRefs.dailyAttendanceRecordsRef(dateId: dateId).get() : dbRefs.customAttendanceRecordsRef(sessionId: selectedSessionId.value!).get(),
      ]);

      final List<StudentAdmissionModel> activeStudents = results[0] as List<StudentAdmissionModel>;
      final QuerySnapshot recordsSnap = results[1] as QuerySnapshot;

      final Map<String, AttendanceRecordModel> recordsMap = {};
      for (var doc in recordsSnap.docs) {
        final record = AttendanceRecordModel.fromFirestore(doc);
        recordsMap[record.id] = record;
      }

      final List<Map<String, dynamic>> combinedList = [];
      int tempInPresent = 0, tempInLate = 0, tempInAbsent = 0;
      int tempOutPresent = 0, tempOutEarly = 0, tempOutAbsent = 0;

      for (var student in activeStudents) {
        final record = recordsMap[student.userId];
        String status = 'absent';
        Timestamp? checkInTime;
        Timestamp? checkOutTime;
        String? checkInStatus;
        String? checkOutStatus;
        String? scannedBy;

        if (record != null) {
          status = record.status ?? 'absent';
          checkInTime = record.checkInTime;
          checkOutTime = record.checkOutTime;
          checkInStatus = record.checkInStatus;
          checkOutStatus = record.checkOutStatus;
          scannedBy = record.scannedBy;

          // 1. Hitung Statistik CHECK IN
          if (checkInTime != null) {
            if (checkInStatus == 'late' || checkInStatus == 'late_and_early') {
              tempInLate++;
            } else {
              tempInPresent++;
            }
          } else {
            tempInAbsent++;
          }

          // 2. Hitung Statistik CHECK OUT
          if (checkOutTime != null) {
            if (checkOutStatus == 'early' || checkOutStatus == 'late_and_early') {
              tempOutEarly++;
            } else {
              tempOutPresent++;
            }
          } else {
            tempOutAbsent++;
          }
        } else {
          tempInAbsent++;
          tempOutAbsent++;
        }

        combinedList.add({
          'student_id': student.userId,
          'name': student.name ?? AppHelper.translate("unknown_label"),
          'class_name': student.className ?? '-',
          'status': status,
          'check_in_time': checkInTime,
          'check_out_time': checkOutTime,
          'check_in_status': checkInStatus,
          'check_out_status': checkOutStatus,
          'scanned_by': scannedBy,
        });
      }

      combinedList.sort(
        (a, b) => (a['name'] as String).compareTo(b['name'] as String),
      );

      studentRecords.assignAll(combinedList);
      totalStudents.value = activeStudents.length;

      inPresentCount.value = tempInPresent;
      inLateCount.value = tempInLate;
      inAbsentCount.value = tempInAbsent;
      outPresentCount.value = tempOutPresent;
      outEarlyCount.value = tempOutEarly;
      outAbsentCount.value = tempOutAbsent;

      // Buka otomatis 2 kelas pertama saat mode Per Kelas digunakan pertama kali
      if (expandedClassGroups.isEmpty && combinedList.isNotEmpty) {
        final distinctClasses = combinedList.map((e) => (e['class_name'] ?? '-').toString()).toSet().toList()..sort();
        expandedClassGroups.addAll(distinctClasses.take(2));
      }
    } catch (e) {
      debugPrint("Error fetching records: $e");
    } finally {
      isFetchingRecords.value = false;
    }
  }
}
