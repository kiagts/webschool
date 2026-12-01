import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/controllers/classroom_controller.dart';
import 'package:skulhub/models/classroom/classroom_journal_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class _JournalClassMetaCache {
  final DateTime cachedAt;
  List<UserModel> students = <UserModel>[];
  bool studentsLoaded = false;
  List<DayConfig> dayConfigs = <DayConfig>[];
  bool dayConfigsLoaded = false;
  final Map<String, SubjectModel> subjectsById = <String, SubjectModel>{};
  final Map<String, String> teacherIdBySubject = <String, String>{};
  final Map<String, String> teacherNameBySubject = <String, String>{};
  final Map<String, String> teacherNameById = <String, String>{};
  final Map<String, List<ScheduleSlot>> slotsByDay = <String, List<ScheduleSlot>>{};
  bool allDaysSlotsLoaded = false;
  bool assignmentsLoaded = false;

  _JournalClassMetaCache({required this.cachedAt});

  bool get isFresh => DateTime.now().difference(cachedAt).inMinutes < 15;
}

class _DailyJournalsCacheEntry {
  final DateTime cachedAt;
  final List<ClassroomJournalModel> allJournals;

  _DailyJournalsCacheEntry({
    required this.cachedAt,
    required this.allJournals,
  });

  bool get isFresh => DateTime.now().difference(cachedAt).inMinutes < 2;
}

class _DailyGatePermCacheEntry {
  final DateTime cachedAt;
  final Map<String, AttendanceRecordModel> gateMap;
  final Map<String, List<StudentPermissionModel>> permMap;
  final bool isGateMachineWorking;

  _DailyGatePermCacheEntry({
    required this.cachedAt,
    required this.gateMap,
    required this.permMap,
    required this.isGateMachineWorking,
  });

  bool get isFresh => DateTime.now().difference(cachedAt).inMinutes < 2;
}

class ClassroomJournalController extends GetxController {
  final ClassroomModel classroom;
  ClassroomJournalController({required this.classroom});

  final FirestoreReferences dbRefs = FirestoreReferences.instance;
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  UserModel? get currentUser => Get.find<UserController>().userData.value;

  String get runningYear => classroom.runningYear?.trim().isNotEmpty == true ? classroom.runningYear!.trim() : (institutionSettingController.schoolSetting.value?.runningYear ?? '${DateTime.now().year}-${DateTime.now().year + 1}');

  /// Koleksi khusus Jurnal Kelas: `school/{schoolId}/classroom_journals`
  CollectionReference get journalCollectionRef => dbRefs.classroomJournalRef;

  static bool _missingJournalCompositeIndex = false;
  static bool _missingTimeslotDayCompositeIndex = false;
  static bool _missingPermissionCompositeIndex = false;

  // --- Session In-Memory Caches (Hemat Firestore Read & Instan saat Buka Ulang / Ganti Tanggal) ---
  static final Map<String, _JournalClassMetaCache> _classMetaCache = {};
  static final Map<String, _DailyJournalsCacheEntry> _dailyJournalsCache = {};
  static final Map<String, _DailyGatePermCacheEntry> _dailyGatePermCache = {};

  _JournalClassMetaCache _getOrCreateMetaCache(String classId) {
    final existing = _classMetaCache[classId];
    if (existing != null && existing.isFresh) return existing;
    final created = _JournalClassMetaCache(cachedAt: DateTime.now());
    _classMetaCache[classId] = created;
    return created;
  }

  Future<QuerySnapshot> _queryClassroomJournalsForDate(
    String classId,
    String dateStr,
  ) async {
    if (!_missingJournalCompositeIndex) {
      try {
        return await journalCollectionRef.where('classroom_id', isEqualTo: classId).where('date_str', isEqualTo: dateStr).get();
      } catch (e) {
        debugPrint(
          'ClassroomJournalController: Composite index (classroom_id, date_str) disarankan untuk hemat read: $e',
        );
        _missingJournalCompositeIndex = true;
      }
    }
    return await journalCollectionRef.where('date_str', isEqualTo: dateStr).get();
  }

  Future<QuerySnapshot?> _queryPermissionsForDateSafe(
    String classId,
    Timestamp startOfDay,
  ) async {
    if (!_missingPermissionCompositeIndex) {
      try {
        return await dbRefs.studentPermissionRef.where('classroom_id', isEqualTo: classId).where('end_date', isGreaterThanOrEqualTo: startOfDay).limit(100).get();
      } catch (e) {
        debugPrint(
          'ClassroomJournalController: Composite index (classroom_id, end_date) pada student_permissions disarankan: $e',
        );
        _missingPermissionCompositeIndex = true;
      }
    }
    try {
      return await dbRefs.studentPermissionRef.where('classroom_id', isEqualTo: classId).limit(100).get();
    } catch (e) {
      debugPrint('Error loading student permissions: $e');
      return null;
    }
  }

  // --- Main Hub State ---
  final isLoadingHub = true.obs;
  final isLoadingGateMonitor = false.obs;
  int _hubLoadGeneration = 0;
  String _gateLoadedDateKey = '';
  Future<void>? _inFlightStudentsFuture;
  String? _inFlightGateKey;
  Future<void>? _inFlightGateFuture;
  Worker? _hubTabWorker;
  final selectedDate = DateTime.now().obs;
  final activeHubTab = 0.obs; // 0 = Jurnal Per Jam, 1 = Izin & Belum Tap Masuk, 2 = Log Audit Kelas

  final listStudents = <UserModel>[].obs;
  final classroomSubjects = <SubjectModel>[].obs;
  final subjectTeacherIdMap = <String, String>{}.obs;
  final subjectTeacherNameMap = <String, String>{}.obs;
  final dayConfigs = <DayConfig>[].obs;
  final classroomScheduleSlots = <ScheduleSlot>[].obs;

  final journalsOnSelectedDate = <ClassroomJournalModel>[].obs;
  final allJournalsIncludingDeletedOnDate = <ClassroomJournalModel>[].obs;
  final dailyGateRecordsMap = <String, AttendanceRecordModel>{}.obs;
  final dailyPermissionsByStudent = <String, List<StudentPermissionModel>>{}.obs;
  final isGateMachineWorking = false.obs;

  // --- Precomputed Hub Lists (Mencegah O(N) loop berulang saat build UI) ---
  final permittedStudentsToday = <({UserModel student, String status, String reason, String scopeLabel, String issuer})>[].obs;
  final noTapStudentsToday = <({UserModel student, String gateInfo})>[].obs;
  final tappedInStudentsToday = <({UserModel student, String checkInTime, String status})>[].obs;
  final allAuditLogsOnSelectedDate = <({ClassroomJournalModel journal, ClassroomJournalAuditLogEntry log})>[].obs;

  // --- Active Journal Form State ---
  final isSavingJournal = false.obs;
  final isDeletingJournal = false.obs;
  final editingJournal = Rxn<ClassroomJournalModel>();
  final selectedSubject = Rxn<SubjectModel>();
  final selectedSlotNumbers = <int>[].obs;
  final availableSlotsForSelectedSubject = <Map<String, dynamic>>[].obs;

  /// Status kehadiran guru: 'present' | 'late' | 'substitute' | 'assignment_only' | 'absent_no_info'
  final teacherPresenceStatus = 'present'.obs;
  final teacherArrivalTimeTX = TextEditingController();
  final substituteTeacherNameTX = TextEditingController();
  final lessonTopicTX = TextEditingController();
  final teacherJournalNoteTX = TextEditingController();
  final singleStudentNoteTX = TextEditingController();

  final bulkStatus = 'present'.obs;
  final studentSearchQuery = ''.obs;
  final studentStatusFilter = 'all'.obs; // 'all' | 'no_tap' | 'warning' | 'present' | 'sick' | 'permission' | 'absent'

  /// Map status kehadiran per siswa di form aktif
  final Map<String, Map<String, String>> studentAttendanceStatus = {};

  /// Per-student ValueNotifier agar saat klik Hadir/Sakit/Izin/Alpha HANYA 1 baris siswa itu yang rebuild (O(1), 0 lag, tanpa setState)
  final Map<String, ValueNotifier<Map<String, String>>> _studentRowNotifiers = {};

  /// Precomputed Live Form Stats ValueNotifier (Mencegah loop ulang 40 siswa saat rebuild ringkasan)
  final ValueNotifier<Map<String, int>> formStatsVN = ValueNotifier<Map<String, int>>({
    'present': 0,
    'absent': 0,
    'sick': 0,
    'permission': 0,
    'warning': 0,
    'no_tap': 0,
  });

  /// Precomputed Filtered Students untuk SliverList di Form Jurnal
  final filteredFormStudents = <UserModel>[].obs;

  /// Menyimpan perubahan status & catatan manual yang sudah diinput petugas selama form terbuka
  final Map<String, String> _manualStudentStatusEdits = {};
  final Map<String, String> _manualStudentNoteEdits = {};

  // Baseline snapshot untuk kalkulasi diff Log Audit Anti-Sabotase
  Map<String, Map<String, String>> _baselineStudentSnapshot = {};
  String _baselineTeacherPresenceStatus = 'present';
  String _baselineLessonTopic = '';
  String _baselineTeacherNote = '';

  ValueNotifier<Map<String, String>> getStudentRowNotifier(String studentId) {
    return _studentRowNotifiers.putIfAbsent(
      studentId,
      () => ValueNotifier<Map<String, String>>(
        studentAttendanceStatus[studentId] ?? const {'status': 'present'},
      ),
    );
  }

  Map<String, int> get liveFormStats => formStatsVN.value;

  // ===========================================================================
  // 🔹 HAK AKSES (ADMIN, PRINCIPAL, GURU STRUKTUR KELAS, & PETUGAS JURNAL SISWA)
  // ===========================================================================
  bool get canCurrentUserWriteJournal => classroom.canAccessClassJournal(currentUser?.id, currentUser?.role);

  /// Mengecek apakah user yang login adalah Admin, Kepala Sekolah, atau Wali Kelas / Co-Wali Kelas di kelas ini
  bool get isCurrentUserAdminOrHomeroom {
    final u = currentUser;
    if (u == null) return false;
    final r = (u.role ?? '').trim().toLowerCase();
    if (r == 'admin' || r == 'principal') return true;
    if ((r == 'teacher' || r == 'staff') && classroom.canTeacherManageClassroom(u.id)) return true;
    return false;
  }

  bool get isSelectedDateToday {
    final now = DateTime.now();
    final sel = selectedDate.value;
    return sel.year == now.year && sel.month == now.month && sel.day == now.day;
  }

  bool isJournalOnToday(ClassroomJournalModel journal) {
    final String todayStr = DateFormat('dd-MM-yyyy').format(DateTime.now());
    if (journal.dateStr.trim() == todayStr) return true;
    final dt = journal.dateTime.toDate();
    final now = DateTime.now();
    return dt.year == now.year && dt.month == now.month && dt.day == now.day;
  }

  /// Aturan Edit & Delete:
  /// - Admin & Wali Kelas: bebas edit & hapus jurnal di tanggal mana saja.
  /// - Selain Admin & Wali Kelas (Petugas Jurnal Siswa / Guru Pembina): HANYA bisa edit & hapus jurnal pada hari itu juga (hari ini).
  bool canEditOrDeleteJournal(ClassroomJournalModel journal) {
    if (!canCurrentUserWriteJournal) return false;
    if (isCurrentUserAdminOrHomeroom) return true;
    return isJournalOnToday(journal);
  }

  /// Apakah user saat ini boleh membuat jurnal baru pada tanggal yang sedang dipilih
  bool get canCreateJournalOnSelectedDate {
    if (!canCurrentUserWriteJournal) return false;
    if (isCurrentUserAdminOrHomeroom) return true;
    return isSelectedDateToday;
  }

  String get currentActorClassRoleLabel {
    final u = currentUser;
    if (u == null) return AppHelper.translate('officer');
    final r = (u.role ?? '').toLowerCase();
    if (r == 'admin') return 'Administrator';
    if (r == 'principal') return AppHelper.translate('principal');
    if (r == 'teacher' || r == 'staff') {
      if (classroom.isHomeroomTeacher(u.id)) {
        return classroom.getTeacherRoleTitleInClass(u.id) ?? AppHelper.translate('homeroom_teacher_role');
      }
      return AppHelper.translate('subject_teacher');
    }
    return classroom.getStructureRoleForUser(u.id) ?? AppHelper.translate('class_journal_officer');
  }

  /// Mengurutkan daftar jurnal berdasarkan nomor slot terkecil (Order by Slots)
  void _sortJournalsBySlots(List<ClassroomJournalModel> list) {
    list.sort((a, b) {
      final aSlots = a.slotNumbers.toSet().toList()..sort();
      final bSlots = b.slotNumbers.toSet().toList()..sort();
      final aFirst = aSlots.isNotEmpty ? aSlots.first : 999;
      final bFirst = bSlots.isNotEmpty ? bSlots.first : 999;
      final cmpFirst = aFirst.compareTo(bFirst);
      if (cmpFirst != 0) return cmpFirst;
      final aLast = aSlots.isNotEmpty ? aSlots.last : 999;
      final bLast = bSlots.isNotEmpty ? bSlots.last : 999;
      final cmpLast = aLast.compareTo(bLast);
      if (cmpLast != 0) return cmpLast;
      return a.createdAtMs.compareTo(b.createdAtMs);
    });
  }

  /// Mengembalikan map `{ slotNumber: ClassroomJournalModel }` untuk seluruh slot yang SUDAH TERPAKAI
  /// pada tanggal jurnal tersebut (mengecualikan `excludeJournalId` jika sedang edit).
  Map<int, ClassroomJournalModel> getUsedSlotsMapOnSelectedDate({
    String? excludeJournalId,
  }) {
    final Map<int, ClassroomJournalModel> usedMap = {};
    for (final j in journalsOnSelectedDate) {
      if (excludeJournalId != null && excludeJournalId.isNotEmpty && j.id == excludeJournalId) {
        continue;
      }
      for (final sn in j.slotNumbers) {
        if (sn > 0) {
          usedMap[sn] = j;
        }
      }
    }
    return usedMap;
  }

  /// Mengembalikan daftar nomor slot (tanpa duplikat) yang dijadwalkan untuk mata pelajaran tertentu pada hari aktif
  List<int> getScheduledSlotNumbersForSubjectOnDate(
    String? subjectId, {
    DateTime? dateOverride,
  }) {
    if (subjectId == null || subjectId.trim().isEmpty) return const [];
    final DateTime targetDate = dateOverride ?? editingJournal.value?.dateTime.toDate() ?? selectedDate.value;
    final String dayName = DateFormat('EEEE', 'en_US').format(targetDate).toLowerCase();
    final Set<int> uniqueSlotNums = {};
    for (final s in classroomScheduleSlots) {
      if ((s.day ?? '').trim().toLowerCase() == dayName && (s.subjectId ?? '').trim() == subjectId.trim() && s.slotNumber != null && s.slotNumber! > 0) {
        uniqueSlotNums.add(s.slotNumber!);
      }
    }
    final sorted = uniqueSlotNums.toList()..sort();
    return sorted;
  }

  List<int> getScheduledSlotNumbersForSubjectOnSelectedDay(String? subjectId) => getScheduledSlotNumbersForSubjectOnDate(subjectId);

  /// Daftar mata pelajaran HANYA yang dijadwalkan pada hari tersebut (diurutkan berdasarkan nomor slot).
  List<SubjectModel> get subjectsForSelectedDate {
    final DateTime targetDate = editingJournal.value?.dateTime.toDate() ?? selectedDate.value;
    final String dayName = DateFormat('EEEE', 'en_US').format(targetDate).toLowerCase();

    final Set<String> scheduledSubjectIdsToday = {};
    for (final s in classroomScheduleSlots) {
      final sSubjId = (s.subjectId ?? '').trim();
      if ((s.day ?? '').trim().toLowerCase() == dayName && sSubjId.isNotEmpty && s.slotNumber != null && s.slotNumber! > 0) {
        scheduledSubjectIdsToday.add(sSubjId);
      }
    }

    List<SubjectModel> filteredList;
    if (scheduledSubjectIdsToday.isNotEmpty) {
      filteredList = classroomSubjects.where((s) => scheduledSubjectIdsToday.contains((s.id ?? '').trim())).toList();
    } else {
      filteredList = classroomSubjects.toList();
    }

    final editingSubjId = editingJournal.value?.subjectId.trim() ?? '';
    if (editingSubjId.isNotEmpty && !filteredList.any((s) => (s.id ?? '').trim() == editingSubjId)) {
      final existingSubj =
          classroomSubjects.firstWhereOrNull((s) => (s.id ?? '').trim() == editingSubjId) ??
          SubjectModel(
            id: editingSubjId,
            name: editingJournal.value?.subjectName ?? '',
          );
      filteredList.add(existingSubj);
    }

    filteredList.sort((a, b) {
      final aSlots = getScheduledSlotNumbersForSubjectOnDate(a.id, dateOverride: targetDate);
      final bSlots = getScheduledSlotNumbersForSubjectOnDate(b.id, dateOverride: targetDate);
      if (aSlots.isNotEmpty && bSlots.isEmpty) return -1;
      if (aSlots.isEmpty && bSlots.isNotEmpty) return 1;
      if (aSlots.isNotEmpty && bSlots.isNotEmpty) {
        final cmpSlot = aSlots.first.compareTo(bSlots.first);
        if (cmpSlot != 0) return cmpSlot;
      }
      return (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
    });
    return filteredList;
  }

  /// Mengecek apakah seluruh slot jadwal untuk mata pelajaran tertentu pada hari terpilih sudah terisi jurnal
  bool areAllScheduledSlotsFilledForSubject(String? subjectId) {
    final daySlots = getScheduledSlotNumbersForSubjectOnSelectedDay(subjectId);
    if (daySlots.isEmpty) return false;
    final usedMap = getUsedSlotsMapOnSelectedDate();
    return daySlots.every((sn) => usedMap.containsKey(sn));
  }

  @override
  void onInit() {
    super.onInit();
    _hubTabWorker = ever<int>(activeHubTab, (tab) {
      if (tab == 1) {
        ensureGateAndPermissionDataLoaded();
      }
    });
    loadJournalHubData();
  }

  @override
  void onClose() {
    _hubTabWorker?.dispose();
    for (final vn in _studentRowNotifiers.values) {
      vn.dispose();
    }
    _studentRowNotifiers.clear();
    formStatsVN.dispose();
    teacherArrivalTimeTX.dispose();
    substituteTeacherNameTX.dispose();
    lessonTopicTX.dispose();
    teacherJournalNoteTX.dispose();
    singleStudentNoteTX.dispose();
    super.onClose();
  }

  // ===========================================================================
  // 🔹 1. LOAD DATA HUB JURNAL KELAS (SUPER CEPAT & HEMAT READ: FOKUS DATA HARI INI)
  // ===========================================================================
  String _dateCacheKey(String classId, String dateStr) => '${classId}_$dateStr';

  void _applyJournalsToState(List<ClassroomJournalModel> allJournals) {
    allJournalsIncludingDeletedOnDate.assignAll(allJournals);
    journalsOnSelectedDate.assignAll(
      allJournals.where((j) => !j.isDeleted).toList(),
    );
    _recomputeAuditLogsOnly();
  }

  void _recomputeAuditLogsOnly() {
    final List<({ClassroomJournalModel journal, ClassroomJournalAuditLogEntry log})> nextLogs = [];
    final Iterable<ClassroomJournalModel> auditSourceJournals = allJournalsIncludingDeletedOnDate.isNotEmpty ? allJournalsIncludingDeletedOnDate : journalsOnSelectedDate;
    for (final j in auditSourceJournals) {
      for (final l in j.auditLogs) {
        nextLogs.add((journal: j, log: l));
      }
    }
    nextLogs.sort((a, b) => b.log.timestampMs.compareTo(a.log.timestampMs));
    allAuditLogsOnSelectedDate.assignAll(nextLogs);
  }

  Future<void> loadJournalHubData({
    DateTime? dateOverride,
    bool forceRefresh = false,
  }) async {
    final String classId = classroom.id ?? '';
    if (classId.isEmpty || !canCurrentUserWriteJournal) {
      isLoadingHub.value = false;
      return;
    }

    final int generation = ++_hubLoadGeneration;
    final DateTime targetDate = dateOverride ?? selectedDate.value;
    selectedDate.value = targetDate;
    final String dateStr = DateFormat('dd-MM-yyyy').format(targetDate);
    final String dateKey = _dateCacheKey(classId, dateStr);
    final String dayKey = DateFormat('EEEE', 'en_US').format(targetDate).toLowerCase();

    if (forceRefresh) {
      _dailyJournalsCache.remove(dateKey);
      _dailyGatePermCache.remove(dateKey);
      if (_gateLoadedDateKey == dateKey) {
        _gateLoadedDateKey = '';
      }
    }

    // Reset tampilan data gerbang jika pindah tanggal & belum ada di cache tanggal ini
    final cachedGate = !forceRefresh ? _dailyGatePermCache[dateKey] : null;
    if (cachedGate != null && cachedGate.isFresh) {
      dailyGateRecordsMap.assignAll(cachedGate.gateMap);
      dailyPermissionsByStudent.assignAll(cachedGate.permMap);
      isGateMachineWorking.value = cachedGate.isGateMachineWorking;
      _gateLoadedDateKey = dateKey;
    } else if (_gateLoadedDateKey != dateKey) {
      dailyGateRecordsMap.clear();
      dailyPermissionsByStudent.clear();
      permittedStudentsToday.clear();
      noTapStudentsToday.clear();
      tappedInStudentsToday.clear();
      isGateMachineWorking.value = false;
      _gateLoadedDateKey = '';
    }

    // Hydrate cepat dari cache memori jika tersedia (0ms, 0 Firestore read)
    final meta = _getOrCreateMetaCache(classId);
    _syncMetaCacheToObservables(meta);

    final cachedJournals = !forceRefresh ? _dailyJournalsCache[dateKey] : null;
    final bool hasFreshJournalCache = cachedJournals != null && cachedJournals.isFresh;

    if (hasFreshJournalCache) {
      _applyJournalsToState(cachedJournals.allJournals);
      isLoadingHub.value = false;
    } else {
      isLoadingHub.value = true;
    }

    try {
      // Tahap 1 (Paralel):
      // - Ambil HANYA jurnal kelas ini pada tanggal target (0-10 dokumen)
      // - Muat siswa dari cache ClassroomController / static cache (0ms jika sudah ada)
      // - Muat jadwal & mapel HANYA untuk hari target (bukan seluruh minggu/tahun)
      final Future<void> studentsFuture = _loadStudentsIfNeeded(classId);
      final Future<void> scheduleFuture = _loadScheduleAndSubjectsForDayIfNeeded(
        classId,
        dayKey,
      );

      if (!hasFreshJournalCache) {
        final QuerySnapshot journalsSnap = await _queryClassroomJournalsForDate(
          classId,
          dateStr,
        );
        if (generation != _hubLoadGeneration) return;

        final List<ClassroomJournalModel> allJournals = journalsSnap.docs.map((d) => ClassroomJournalModel.fromFirestore(d)).where((j) => j.classroomId.isEmpty || j.classroomId == classId).map((j) {
          final cleanSlots = j.slotNumbers.toSet().toList()..sort();
          return j.copyWith(slotNumbers: cleanSlots);
        }).toList();
        _sortJournalsBySlots(allJournals);

        _dailyJournalsCache[dateKey] = _DailyJournalsCacheEntry(
          cachedAt: DateTime.now(),
          allJournals: allJournals,
        );
        _applyJournalsToState(allJournals);

        // Selesai First Paint! Tampilkan daftar jurnal & grafik harian segera (1 RTT)
        isLoadingHub.value = false;
      }

      // Tunggu siswa & jadwal hari ini selesai di latar belakang (biasanya sudah 0ms dari cache)
      await Future.wait<void>([studentsFuture, scheduleFuture]);
      if (generation != _hubLoadGeneration) return;

      // Pastikan mapel yang muncul di jurnal hari ini ikut ter-cache jika di luar jadwal reguler
      await _ensureMissingSubjectsFromJournals(classId, journalsOnSelectedDate);
      if (generation != _hubLoadGeneration) return;

      if (_gateLoadedDateKey == dateKey) {
        _recomputeHubSummaries();
      } else if (activeHubTab.value == 1) {
        // Hanya muat data gerbang & izin (36-40 read) jika user memang berada di Tab Monitor Gerbang
        await ensureGateAndPermissionDataLoaded(forceRefresh: forceRefresh);
      }
    } catch (e) {
      debugPrint('Error loading ClassroomJournalController hub data: $e');
    } finally {
      if (generation == _hubLoadGeneration) {
        isLoadingHub.value = false;
      }
    }
  }

  /// Muat data presensi gerbang & perizinan HANYA saat dibutuhkan (Tab 1 atau Form Jurnal).
  /// Menghemat 36-60 Firestore reads setiap kali user sekadar membuka/melihat daftar jurnal hari ini.
  Future<void> ensureGateAndPermissionDataLoaded({bool forceRefresh = false}) async {
    final String classId = classroom.id ?? '';
    if (classId.isEmpty || !canCurrentUserWriteJournal) return;

    final DateTime targetDate = selectedDate.value;
    final String dateStr = DateFormat('dd-MM-yyyy').format(targetDate);
    final String dateKey = _dateCacheKey(classId, dateStr);
    final DateTime dateOnly = DateTime(targetDate.year, targetDate.month, targetDate.day);
    final Timestamp startOfDay = Timestamp.fromDate(dateOnly);

    if (!forceRefresh) {
      final cached = _dailyGatePermCache[dateKey];
      if (cached != null && cached.isFresh) {
        dailyGateRecordsMap.assignAll(cached.gateMap);
        dailyPermissionsByStudent.assignAll(cached.permMap);
        isGateMachineWorking.value = cached.isGateMachineWorking;
        _gateLoadedDateKey = dateKey;
        _recomputeHubSummaries();
        return;
      }
      if (_gateLoadedDateKey == dateKey && !isLoadingGateMonitor.value) {
        return;
      }
      if (_inFlightGateKey == dateKey && _inFlightGateFuture != null) {
        await _inFlightGateFuture;
        return;
      }
    }

    final int generation = _hubLoadGeneration;
    isLoadingGateMonitor.value = true;

    final Future<void> task = () async {
      try {
        await _loadStudentsIfNeeded(classId);
        if (generation != _hubLoadGeneration) return;

        final List<String> classStudentIds = listStudents.map((s) => (s.id ?? '').trim()).where((id) => id.isNotEmpty).toList();

        final CollectionReference gateCol = dbRefs.dailyAttendanceRecordsRef(dateId: dateStr);

        // Jalankan izin & tap gerbang kelas ini secara paralel (bukan berurutan)
        final results = await Future.wait<dynamic>([
          _queryPermissionsForDateSafe(classId, startOfDay),
          classStudentIds.isEmpty
              ? Future.value(const <AttendanceRecordModel>[])
              : FirebaseService.getItemsByListId<AttendanceRecordModel>(
                  collectionRef: gateCol,
                  listIds: classStudentIds,
                  fromFirestore: AttendanceRecordModel.fromFirestore,
                ),
        ]);

        if (generation != _hubLoadGeneration) return;

        final QuerySnapshot? permSnap = results[0] as QuerySnapshot?;
        final List<AttendanceRecordModel> classGateList = results[1] as List<AttendanceRecordModel>;

        final Map<String, AttendanceRecordModel> gateMap = {};
        for (final rec in classGateList) {
          final rid = rec.id.trim();
          if (rid.isNotEmpty) {
            gateMap[rid] = rec;
          }
        }

        bool machineWorking = gateMap.isNotEmpty;
        if (!machineWorking) {
          try {
            // Cek cepat 1 dokumen saja untuk mengetahui apakah mesin tap gerbang aktif hari itu
            final anyGateSnap = await gateCol.limit(1).get();
            machineWorking = anyGateSnap.docs.isNotEmpty;
          } catch (_) {
            machineWorking = false;
          }
        }

        if (generation != _hubLoadGeneration) return;

        final Map<String, List<StudentPermissionModel>> pMap = {};
        if (permSnap != null) {
          for (final doc in permSnap.docs) {
            final perm = StudentPermissionModel.fromFirestore(doc);
            if (perm.appliesToDate(dateOnly)) {
              pMap.putIfAbsent(perm.studentId, () => []).add(perm);
            }
          }
        }

        dailyGateRecordsMap.assignAll(gateMap);
        dailyPermissionsByStudent.assignAll(pMap);
        isGateMachineWorking.value = machineWorking;
        _gateLoadedDateKey = dateKey;

        _dailyGatePermCache[dateKey] = _DailyGatePermCacheEntry(
          cachedAt: DateTime.now(),
          gateMap: Map<String, AttendanceRecordModel>.from(gateMap),
          permMap: Map<String, List<StudentPermissionModel>>.from(pMap),
          isGateMachineWorking: machineWorking,
        );

        _recomputeHubSummaries();
      } catch (e) {
        debugPrint('Error loading gate & permission data: $e');
      } finally {
        if (generation == _hubLoadGeneration) {
          isLoadingGateMonitor.value = false;
        }
        if (_inFlightGateKey == dateKey) {
          _inFlightGateKey = null;
          _inFlightGateFuture = null;
        }
      }
    }();

    _inFlightGateKey = dateKey;
    _inFlightGateFuture = task;
    await task;
  }

  void _syncMetaCacheToObservables(_JournalClassMetaCache meta) {
    if (meta.studentsLoaded && listStudents.isEmpty && meta.students.isNotEmpty) {
      listStudents.assignAll(meta.students);
    }
    if (meta.dayConfigsLoaded && meta.dayConfigs.isNotEmpty) {
      dayConfigs.assignAll(meta.dayConfigs);
    }
    if (meta.subjectsById.isNotEmpty) {
      final sortedSubjects = meta.subjectsById.values.toList()..sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      classroomSubjects.assignAll(sortedSubjects);
    }
    if (meta.slotsByDay.isNotEmpty) {
      final allLoadedSlots = <ScheduleSlot>[];
      for (final dayList in meta.slotsByDay.values) {
        allLoadedSlots.addAll(dayList);
      }
      classroomScheduleSlots.assignAll(allLoadedSlots);
    }
    if (meta.teacherIdBySubject.isNotEmpty) {
      subjectTeacherIdMap.assignAll(meta.teacherIdBySubject);
    }
    if (meta.teacherNameBySubject.isNotEmpty) {
      subjectTeacherNameMap.assignAll(meta.teacherNameBySubject);
    }
  }

  Future<void> _loadStudentsIfNeeded(String classId) async {
    if (listStudents.isNotEmpty) return;

    final meta = _getOrCreateMetaCache(classId);
    if (meta.studentsLoaded && meta.students.isNotEmpty) {
      listStudents.assignAll(meta.students);
      return;
    }

    // Gunakan cache siswa dari ClassroomController jika sudah dimuat untuk kelas yang sama (0ms, 0 read)
    if (Get.isRegistered<ClassroomController>()) {
      final cc = Get.find<ClassroomController>();
      if (cc.selectedClassroom.value?.id == classId && cc.classroomStudents.isNotEmpty) {
        final cached = cc.classroomStudents.toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
        meta.students = cached;
        meta.studentsLoaded = true;
        listStudents.assignAll(cached);
        return;
      }
    }

    if (_inFlightStudentsFuture != null) {
      await _inFlightStudentsFuture;
      return;
    }

    _inFlightStudentsFuture = () async {
      try {
        final String activeYear = institutionSettingController.schoolSetting.value?.runningYear ?? classroom.runningYear ?? fiEqualSafety;

        Query studentQuery = dbRefs.studentAdmissionRef;
        studentQuery = studentQuery.where('running_year', isEqualTo: activeYear);
        studentQuery = studentQuery.where('admission_status', isEqualTo: 'active');
        studentQuery = studentQuery.where('classroom_id', isEqualTo: classId);

        final QuerySnapshot studentSnapshot = await studentQuery.get();
        final List<String> studentIds = studentSnapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc).userId ?? '').where((id) => id.trim().isNotEmpty).toSet().toList();
        final List<UserModel> tmpStudents = studentIds.isEmpty ? <UserModel>[] : await UserService.getUserByListId(studentIds);
        tmpStudents.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
        meta.students = tmpStudents;
        meta.studentsLoaded = true;
        listStudents.assignAll(tmpStudents);
      } catch (e) {
        debugPrint('Error loading classroom students: $e');
      } finally {
        _inFlightStudentsFuture = null;
      }
    }();

    await _inFlightStudentsFuture;
  }

  /// Muat jadwal & mapel HANYA untuk hari yang dipilih (bukan seluruh 7 hari / seluruh mapel setahun).
  Future<void> _loadScheduleAndSubjectsForDayIfNeeded(
    String classId,
    String dayKeyLower,
  ) async {
    final meta = _getOrCreateMetaCache(classId);
    final bool hasSlotsForDay = meta.allDaysSlotsLoaded || meta.slotsByDay.containsKey(dayKeyLower);
    if (meta.dayConfigsLoaded && hasSlotsForDay && meta.subjectsById.isNotEmpty) {
      _syncMetaCacheToObservables(meta);
      return;
    }

    try {
      final String activeYear = institutionSettingController.schoolSetting.value?.runningYear ?? classroom.runningYear ?? fiEqualSafety;
      final String dayNameTitleCase = dayKeyLower.isNotEmpty ? '${dayKeyLower[0].toUpperCase()}${dayKeyLower.substring(1)}' : 'Monday';

      final Future<DocumentSnapshot?> scheduleDocFuture = meta.dayConfigsLoaded ? Future.value(null) : dbRefs.scheduleRef.doc(activeYear).get();

      Future<QuerySnapshot?> slotsFuture;
      bool queriedSingleDay = false;
      if (hasSlotsForDay) {
        slotsFuture = Future<QuerySnapshot?>.value(null);
      } else if (!_missingTimeslotDayCompositeIndex) {
        queriedSingleDay = true;
        slotsFuture = dbRefs.scheduleRef.doc(activeYear).collection('timeslot').where('classroomId', isEqualTo: classId).where('day', isEqualTo: dayNameTitleCase).get().catchError((e) async {
          debugPrint(
            'ClassroomJournalController: Composite index (classroomId, day) pada timeslot disarankan: $e',
          );
          _missingTimeslotDayCompositeIndex = true;
          queriedSingleDay = false;
          return await dbRefs.scheduleRef.doc(activeYear).collection('timeslot').where('classroomId', isEqualTo: classId).get();
        });
      } else {
        slotsFuture = dbRefs.scheduleRef.doc(activeYear).collection('timeslot').where('classroomId', isEqualTo: classId).get();
      }

      DocumentSnapshot? scheduleDoc;
      QuerySnapshot? slotsSnap;
      if (!hasSlotsForDay) {
        final results = await Future.wait<dynamic>([scheduleDocFuture, slotsFuture]);
        scheduleDoc = results[0] as DocumentSnapshot?;
        slotsSnap = results[1] as QuerySnapshot?;
      } else {
        scheduleDoc = await scheduleDocFuture;
      }

      // 1. Parse DayConfigs (sekali per sesi)
      if (!meta.dayConfigsLoaded) {
        if (scheduleDoc != null && scheduleDoc.exists) {
          final sData = scheduleDoc.data() as Map<String, dynamic>?;
          if (sData != null && sData['dayConfigs'] is List) {
            final parsedConfigs = (sData['dayConfigs'] as List).map((j) => DayConfig.fromJson(j)).toList();
            for (final c in parsedConfigs) {
              c.ensureTimeRanges();
            }
            meta.dayConfigs = parsedConfigs;
          }
        }
        if (meta.dayConfigs.isEmpty) {
          final fallback = [
            'Monday',
            'Tuesday',
            'Wednesday',
            'Thursday',
            'Friday',
            'Saturday',
            'Sunday',
          ].map((d) => DayConfig(day: d)).toList();
          for (final c in fallback) {
            c.ensureTimeRanges();
          }
          meta.dayConfigs = fallback;
        }
        meta.dayConfigsLoaded = true;
      }

      // 2. Parse Timeslots (hanya hari target jika index tersedia)
      final Set<String> neededSubjectIds = {};
      final Set<String> neededTeacherIds = {};

      if (slotsSnap != null) {
        final Map<String, Map<String, ScheduleSlot>> dedupByDay = {};
        for (final doc in slotsSnap.docs) {
          final mapData = doc.data() as Map<String, dynamic>;
          final s = ScheduleSlot.fromJson(mapData);
          s.slotNumber = mapData['slotNumber'] is int ? mapData['slotNumber'] as int : int.tryParse(mapData['slotNumber']?.toString() ?? '');
          if (s.slotNumber == null || s.slotNumber! <= 0) continue;

          final dKey = (s.day ?? '').trim().toLowerCase();
          if (dKey.isEmpty) continue;
          final sSubjId = (s.subjectId ?? '').trim();
          final sTeachId = (s.teacherId ?? '').trim();

          if (sSubjId.isNotEmpty && sTeachId.isNotEmpty) {
            meta.teacherIdBySubject.putIfAbsent(sSubjId, () => sTeachId);
          }

          final uniqueSlotKey = '${dKey}_${s.slotNumber}_$sSubjId';
          dedupByDay.putIfAbsent(dKey, () => {})[uniqueSlotKey] = s;
        }

        if (queriedSingleDay) {
          meta.slotsByDay[dayKeyLower] = dedupByDay[dayKeyLower]?.values.toList() ?? <ScheduleSlot>[];
        } else {
          dedupByDay.forEach((dKey, mapVal) {
            meta.slotsByDay[dKey] = mapVal.values.toList();
          });
          meta.slotsByDay.putIfAbsent(dayKeyLower, () => <ScheduleSlot>[]);
          meta.allDaysSlotsLoaded = true;
        }
      }

      final List<ScheduleSlot> todaySlots = meta.slotsByDay[dayKeyLower] ?? const <ScheduleSlot>[];
      for (final s in todaySlots) {
        final sSubjId = (s.subjectId ?? '').trim();
        final sTeachId = (s.teacherId ?? '').trim();
        if (sSubjId.isNotEmpty) neededSubjectIds.add(sSubjId);
        if (sTeachId.isNotEmpty) neededTeacherIds.add(sTeachId);
      }

      // 3. Muat teaching_assignments HANYA jika hari ini tidak ada jadwal slot atau ada mapel yang belum punya teacherId
      final bool needsAssignmentsFallback = !meta.assignmentsLoaded && (todaySlots.isEmpty || neededSubjectIds.any((sid) => (meta.teacherIdBySubject[sid] ?? '').isEmpty));

      if (needsAssignmentsFallback) {
        final assignSnap = await dbRefs.teachingAssignmentRef.where('running_year', isEqualTo: activeYear).where('classroom_id', isEqualTo: classId).get();
        meta.assignmentsLoaded = true;
        for (final doc in assignSnap.docs) {
          final a = TeachingAssignmentModel.fromFirestore(doc);
          final sId = (a.subjectId ?? '').trim();
          final tId = (a.teacherId ?? '').trim();
          if (sId.isNotEmpty) {
            if (todaySlots.isEmpty) {
              neededSubjectIds.add(sId);
            }
            if (tId.isNotEmpty) {
              meta.teacherIdBySubject[sId] = tId;
              if (neededSubjectIds.contains(sId)) {
                neededTeacherIds.add(tId);
              }
            }
          }
        }
      }

      // 4. Ambil HANYA dokumen guru & mapel yang BELUM ada di cache untuk hari ini (3-6 dokumen saja!)
      final List<String> missingSubjectIds = neededSubjectIds.where((id) => !meta.subjectsById.containsKey(id)).toList();
      final List<String> missingTeacherIds = neededTeacherIds.where((id) => !meta.teacherNameById.containsKey(id)).toList();

      if (missingSubjectIds.isNotEmpty || missingTeacherIds.isNotEmpty) {
        final metaFetched = await Future.wait<dynamic>([
          missingTeacherIds.isEmpty ? Future.value(const <UserModel>[]) : UserService.getUserByListId(missingTeacherIds),
          missingSubjectIds.isEmpty
              ? Future.value(const <SubjectModel>[])
              : FirebaseService.getItemsByListId<SubjectModel>(
                  collectionRef: dbRefs.subjectRef,
                  listIds: missingSubjectIds,
                  fromFirestore: SubjectModel.fromFirestore,
                ),
        ]);

        final List<UserModel> teachers = metaFetched[0] as List<UserModel>;
        final List<SubjectModel> fetchedSubjects = metaFetched[1] as List<SubjectModel>;

        for (final t in teachers) {
          if (t.id != null && t.id!.trim().isNotEmpty) {
            meta.teacherNameById[t.id!.trim()] = t.name ?? '';
          }
        }
        for (final subj in fetchedSubjects) {
          final sid = (subj.id ?? '').trim();
          if (sid.isNotEmpty) {
            meta.subjectsById[sid] = subj;
          }
        }
      }

      meta.teacherIdBySubject.forEach((sId, tId) {
        final tName = meta.teacherNameById[tId] ?? '';
        if (tName.isNotEmpty) {
          meta.teacherNameBySubject[sId] = tName;
        }
      });

      _syncMetaCacheToObservables(meta);
    } catch (e) {
      debugPrint('Error loading classroom subjects & schedule for day: $e');
    }
  }

  /// Pastikan subject dari jurnal yang sudah tersimpan ikut tersedia di cache tanpa perlu query penuh
  Future<void> _ensureMissingSubjectsFromJournals(
    String classId,
    List<ClassroomJournalModel> journals,
  ) async {
    if (journals.isEmpty) return;
    final meta = _getOrCreateMetaCache(classId);
    bool changed = false;
    for (final j in journals) {
      final sid = j.subjectId.trim();
      if (sid.isNotEmpty && !meta.subjectsById.containsKey(sid)) {
        meta.subjectsById[sid] = SubjectModel(id: sid, name: j.subjectName);
        changed = true;
      }
      if (sid.isNotEmpty && j.teacherId.trim().isNotEmpty) {
        meta.teacherIdBySubject.putIfAbsent(sid, () => j.teacherId.trim());
      }
      if (sid.isNotEmpty && j.teacherName.trim().isNotEmpty) {
        meta.teacherNameBySubject.putIfAbsent(sid, () => j.teacherName.trim());
      }
    }
    if (changed) {
      _syncMetaCacheToObservables(meta);
    }
  }

  // ===========================================================================
  // 🔹 2. PRECOMPUTE RINGKASAN HUB (IZIN, BELUM TAP GERBANG, & LOG AUDIT)
  // ===========================================================================
  List<StudentPermissionModel> getPermissionsForStudent(String? studentId) {
    if (studentId == null || studentId.isEmpty) return const [];
    return dailyPermissionsByStudent[studentId] ?? const [];
  }

  void _recomputeHubSummaries() {
    final List<({UserModel student, String status, String reason, String scopeLabel, String issuer})> nextPermitted = [];
    final List<({UserModel student, String gateInfo})> nextNoTap = [];
    final List<({UserModel student, String checkInTime, String status})> nextTappedIn = [];

    for (final student in listStudents) {
      final sid = student.id ?? '';
      if (sid.isEmpty) continue;
      final perms = dailyPermissionsByStudent[sid] ?? const [];
      final gateRec = dailyGateRecordsMap[sid];

      // 1. Cek izin / sakit
      if (perms.isNotEmpty) {
        final firstPerm = perms.first;
        final sortedSlots = firstPerm.slotNumbers.toSet().toList()..sort();
        final scope = firstPerm.isFullDay ? AppHelper.translate('full_day_permission') : 'Jam ${sortedSlots.join(", ")}';
        nextPermitted.add((
          student: student,
          status: firstPerm.attendanceStatus,
          reason: firstPerm.reason.isNotEmpty ? firstPerm.reason : firstPerm.categoryLabel,
          scopeLabel: scope,
          issuer: firstPerm.issuerName.isNotEmpty ? firstPerm.issuerName : 'Petugas / Guru Piket',
        ));
      } else if (gateRec != null && (gateRec.status == 'sick' || gateRec.status == 'permission')) {
        nextPermitted.add((
          student: student,
          status: gateRec.status,
          reason: AppHelper.translate(
            gateRec.status == 'sick' ? 'recorded_sick_in_machine' : 'recorded_permission_in_machine',
          ),
          scopeLabel: AppHelper.translate('gate_attendance_machine'),
          issuer: 'Mesin Presensi',
        ));
      } else {
        // 2. Cek belum tap masuk gerbang
        if (gateRec == null) {
          nextNoTap.add((
            student: student,
            gateInfo: AppHelper.translate('not_tapped_in_yet'),
          ));
        } else if (gateRec.status == 'absent' || gateRec.status == 'alpha') {
          nextNoTap.add((
            student: student,
            gateInfo: AppHelper.translate('indicated_absent_in_machine'),
          ));
        }
      }

      // 3. Cek sudah tap masuk gerbang
      if (gateRec != null && (gateRec.status == 'present' || gateRec.status == 'late')) {
        final String tStr = gateRec.checkInTime != null ? DateFormat('HH:mm').format(gateRec.checkInTime!.toDate()) : '-';
        nextTappedIn.add((
          student: student,
          checkInTime: tStr,
          status: gateRec.status,
        ));
      }
    }

    final List<({ClassroomJournalModel journal, ClassroomJournalAuditLogEntry log})> nextLogs = [];
    final Iterable<ClassroomJournalModel> auditSourceJournals = allJournalsIncludingDeletedOnDate.isNotEmpty ? allJournalsIncludingDeletedOnDate : journalsOnSelectedDate;
    for (final j in auditSourceJournals) {
      for (final l in j.auditLogs) {
        nextLogs.add((journal: j, log: l));
      }
    }
    nextLogs.sort((a, b) => b.log.timestampMs.compareTo(a.log.timestampMs));

    permittedStudentsToday.assignAll(nextPermitted);
    noTapStudentsToday.assignAll(nextNoTap);
    tappedInStudentsToday.assignAll(nextTappedIn);
    allAuditLogsOnSelectedDate.assignAll(nextLogs);
  }

  // ===========================================================================
  // 🔹 3. PERSIAPAN FORM PENGISIAN / EDIT JURNAL PER JAM PELAJARAN
  //      (INSTAN TANPA LAG, ANTI DOUBLE SLOTS, & TANGGAL TERKUNCI SAAT EDIT)
  // ===========================================================================
  void prepareJournalForm({
    SubjectModel? subject,
    ClassroomJournalModel? existingJournal,
  }) {
    editingJournal.value = existingJournal;
    studentSearchQuery.value = '';
    studentStatusFilter.value = 'all';
    _manualStudentStatusEdits.clear();
    _manualStudentNoteEdits.clear();

    if (existingJournal != null) {
      final matchedSubj =
          classroomSubjects.firstWhereOrNull((s) => s.id == existingJournal.subjectId) ??
          SubjectModel(
            id: existingJournal.subjectId,
            name: existingJournal.subjectName,
          );
      selectedSubject.value = matchedSubj;
      selectedSlotNumbers.assignAll(
        existingJournal.slotNumbers.toSet().toList()..sort(),
      );
      teacherPresenceStatus.value = existingJournal.teacherPresenceStatus;
      teacherArrivalTimeTX.text = existingJournal.teacherArrivalTime;
      substituteTeacherNameTX.text = existingJournal.substituteTeacherName;
      lessonTopicTX.text = existingJournal.lessonTopic;
      teacherJournalNoteTX.text = existingJournal.teacherJournalNote;
      _computeAvailableSlotsForSubject(
        matchedSubj,
        existingJournal: existingJournal,
      );
      applyJournalAttendanceValidation(existingJournal: existingJournal);
    } else {
      final orderedSubjects = subjectsForSelectedDate;
      final targetSubj =
          subject ??
          orderedSubjects.firstWhereOrNull(
            (s) => !areAllScheduledSlotsFilledForSubject(s.id),
          ) ??
          (orderedSubjects.isNotEmpty ? orderedSubjects.first : null);

      selectedSubject.value = targetSubj;
      selectedSlotNumbers.clear();
      teacherPresenceStatus.value = 'present';
      teacherArrivalTimeTX.text = DateFormat('HH:mm').format(DateTime.now());
      substituteTeacherNameTX.clear();
      lessonTopicTX.text = targetSubj != null ? '${targetSubj.name ?? ""} - ${DateFormat("d MMM yyyy").format(selectedDate.value)}' : '';
      teacherJournalNoteTX.clear();
      if (targetSubj != null) {
        _computeAvailableSlotsForSubject(targetSubj);
      } else {
        availableSlotsForSelectedSubject.clear();
      }
      applyJournalAttendanceValidation();
    }
    _captureBaselineSnapshot();

    // Muat data gerbang & izin hari ini secara asinkron jika belum dimuat, lalu perbarui validasi form otomatis
    final String classId = classroom.id ?? '';
    final String dateStr = DateFormat('dd-MM-yyyy').format(
      existingJournal?.dateTime.toDate() ?? selectedDate.value,
    );
    if (classId.isNotEmpty && _gateLoadedDateKey != _dateCacheKey(classId, dateStr)) {
      ensureGateAndPermissionDataLoaded().then((_) {
        if (editingJournal.value?.id == existingJournal?.id) {
          applyJournalAttendanceValidation(
            existingJournal: existingJournal,
            preserveManualEdits: true,
          );
          if (_manualStudentStatusEdits.isEmpty && _manualStudentNoteEdits.isEmpty) {
            _captureBaselineSnapshot();
          }
        }
      });
    }
  }

  void selectFormSubject(SubjectModel subj) {
    selectedSubject.value = subj;
    selectedSlotNumbers.clear();
    if (editingJournal.value == null) {
      lessonTopicTX.text = '${subj.name ?? ""} - ${DateFormat("d MMM yyyy").format(selectedDate.value)}';
    }
    _computeAvailableSlotsForSubject(
      subj,
      existingJournal: editingJournal.value,
    );
    applyJournalAttendanceValidation(
      existingJournal: editingJournal.value,
      preserveManualEdits: true,
    );
  }

  void setStudentSearchQuery(String query) {
    if (studentSearchQuery.value == query) return;
    studentSearchQuery.value = query;
    _recomputeFilteredStudents();
  }

  void setStudentStatusFilter(String filterKey) {
    if (studentStatusFilter.value == filterKey) return;
    studentStatusFilter.value = filterKey;
    _recomputeFilteredStudents();
  }

  void _computeAvailableSlotsForSubject(
    SubjectModel subj, {
    ClassroomJournalModel? existingJournal,
  }) {
    final DateTime targetDate = existingJournal?.dateTime.toDate() ?? selectedDate.value;
    final String dayName = DateFormat('EEEE', 'en_US').format(targetDate);
    final dayConfig =
        dayConfigs.firstWhereOrNull(
          (c) => c.day.trim().toLowerCase() == dayName.toLowerCase() && c.isActive,
        ) ??
        (dayConfigs.isNotEmpty ? dayConfigs.first : (DayConfig(day: dayName)..ensureTimeRanges()));

    final Map<int, ClassroomJournalModel> usedSlotsMap = getUsedSlotsMapOnSelectedDate(excludeJournalId: existingJournal?.id);

    final Map<int, ScheduleSlot> uniqueScheduledBySlotNum = {};
    for (final s in classroomScheduleSlots) {
      if ((s.day ?? '').trim().toLowerCase() == dayName.toLowerCase() && (s.subjectId ?? '').trim() == (subj.id ?? '').trim() && s.slotNumber != null && s.slotNumber! > 0) {
        uniqueScheduledBySlotNum.putIfAbsent(s.slotNumber!, () => s);
      }
    }

    final bool hasExplicitScheduleForSubj = uniqueScheduledBySlotNum.isNotEmpty;

    if (!hasExplicitScheduleForSubj) {
      final int totalSlots = dayConfig.timeRanges.isNotEmpty ? dayConfig.timeRanges.length : 8;
      for (int i = 1; i <= totalSlots; i++) {
        uniqueScheduledBySlotNum[i] = ScheduleSlot(
          day: dayName,
          slotNumber: i,
          classroomId: classroom.id,
          subjectId: subj.id,
          teacherId: subjectTeacherIdMap[subj.id],
        );
      }
    }

    if (existingJournal != null) {
      for (final sn in existingJournal.slotNumbers) {
        if (sn > 0) {
          uniqueScheduledBySlotNum.putIfAbsent(
            sn,
            () => ScheduleSlot(
              day: dayName,
              slotNumber: sn,
              classroomId: classroom.id,
              subjectId: subj.id,
              teacherId: subjectTeacherIdMap[subj.id],
            ),
          );
        }
      }
    }

    final List<int> sortedSlotNums = uniqueScheduledBySlotNum.keys.toList()..sort();

    availableSlotsForSelectedSubject.assignAll(
      sortedSlotNums.map((slotNum) {
        final idx = slotNum - 1;
        final timeRange = idx >= 0 && idx < dayConfig.timeRanges.length
            ? dayConfig.timeRanges[idx]
            : TimeRange(
                startTime: TimeOfDay(hour: 7 + idx, minute: 0),
                endTime: TimeOfDay(hour: 8 + idx, minute: 0),
              );
        final ClassroomJournalModel? ownerJournal = usedSlotsMap[slotNum];
        final bool isSlotFree = ownerJournal == null;
        final String usedByLabel = ownerJournal != null ? (ownerJournal.subjectName.isNotEmpty ? ownerJournal.subjectName : AppHelper.translate('already_set')) : '';
        return {
          'slotNumber': slotNum,
          'timeRange': timeRange,
          'isAvailable': isSlotFree,
          'isScheduledForSubject': hasExplicitScheduleForSubj,
          'usedByOtherSubject': usedByLabel,
        };
      }).toList(),
    );

    if (existingJournal == null && selectedSlotNumbers.isEmpty) {
      final freeNums = availableSlotsForSelectedSubject.where((s) => s['isAvailable'] == true).map((s) => s['slotNumber'] as int).toSet().toList()..sort();

      if (hasExplicitScheduleForSubj) {
        if (freeNums.isNotEmpty) {
          selectedSlotNumbers.assignAll(freeNums);
        }
      } else {
        if (freeNums.isNotEmpty) {
          selectedSlotNumbers.assignAll([freeNums.first]);
        }
      }
    }
  }

  /// Toggle pilihan slot jam pelajaran pada form (Mencegah memilih slot yang sudah terisi di hari itu)
  void toggleFormSlot(
    int slotNumber,
    bool isAvailable, {
    BuildContext? context,
  }) {
    if (!isAvailable) {
      selectedSlotNumbers.remove(slotNumber);
      if (context != null) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate("slot_already_used_error")}: Jam $slotNumber',
        );
      }
      return;
    }
    final Set<int> uniqueSet = selectedSlotNumbers.toSet();
    if (uniqueSet.contains(slotNumber)) {
      uniqueSet.remove(slotNumber);
    } else {
      uniqueSet.add(slotNumber);
    }
    final sorted = uniqueSet.toList()..sort();
    selectedSlotNumbers.assignAll(sorted);
    applyJournalAttendanceValidation(
      existingJournal: editingJournal.value,
      preserveManualEdits: true,
    );
  }

  void selectAllAvailableFormSlots() {
    final allFreeNums = availableSlotsForSelectedSubject.where((s) => s['isAvailable'] == true).map((s) => s['slotNumber'] as int).toSet().toList()..sort();
    selectedSlotNumbers.assignAll(allFreeNums);
    applyJournalAttendanceValidation(
      existingJournal: editingJournal.value,
      preserveManualEdits: true,
    );
  }

  String _formatPermDateSpan(StudentPermissionModel perm) {
    final s = perm.startDate.toDate();
    final e = perm.endDate.toDate();
    if (s.year == e.year && s.month == e.month && s.day == e.day) return '';
    if (s.year == e.year && s.month == e.month) {
      return '${DateFormat("dd").format(s)}–${DateFormat("dd MMM").format(e)}';
    }
    return '${DateFormat("dd MMM").format(s)}–${DateFormat("dd MMM").format(e)}';
  }

  /// Mengevaluasi status kehadiran setiap siswa berdasarkan Perizinan Formal & Mesin Absensi Gerbang
  void applyJournalAttendanceValidation({
    ClassroomJournalModel? existingJournal,
    bool preserveManualEdits = false,
  }) {
    final List<int> activeSlots = (selectedSlotNumbers.isNotEmpty ? selectedSlotNumbers.toSet().toList() : availableSlotsForSelectedSubject.where((s) => s['isAvailable'] == true).map((s) => s['slotNumber'] as int).toSet().toList())..sort();

    for (final student in listStudents) {
      final String sid = student.id ?? '';
      if (sid.isEmpty) continue;

      String computedStatus = 'present';
      String computedNote = '';
      String systemStatus = 'not_set';
      bool needsWarning = false;
      String warningReason = '';
      String gateStatus = 'not_set';
      String gateCheckInTime = '';

      final gateRecord = dailyGateRecordsMap[sid];
      if (gateRecord != null) {
        if (gateRecord.checkInTime != null) {
          gateCheckInTime = DateFormat('HH:mm').format(gateRecord.checkInTime!.toDate());
        }
        if (gateRecord.status == 'present' || gateRecord.status == 'late') {
          gateStatus = 'tapped_in';
        } else if (gateRecord.status == 'sick') {
          gateStatus = 'gate_sick';
        } else if (gateRecord.status == 'permission') {
          gateStatus = 'gate_permission';
        } else {
          gateStatus = 'no_tap';
        }
      } else if (isGateMachineWorking.value) {
        gateStatus = 'no_tap';
      } else {
        gateStatus = 'no_machine';
      }

      final studentPerms = dailyPermissionsByStudent[sid] ?? const [];
      final Map<int, ({PermissionSlotDetail detail, StudentPermissionModel perm})> slotMatches = {};

      for (final perm in studentPerms) {
        if (!perm.isFullDay) {
          for (final sn in activeSlots) {
            final resolved = perm.resolveForSlot(sn);
            if (resolved != null) {
              slotMatches[sn] = (detail: resolved, perm: perm);
            }
          }
        }
      }

      final StudentPermissionModel? fullDayPerm = studentPerms.firstWhereOrNull((p) => p.isFullDay);

      if (slotMatches.isNotEmpty) {
        final primaryMatch = slotMatches.values.first;
        systemStatus = primaryMatch.detail.status;
        computedStatus = systemStatus;
        computedNote = primaryMatch.detail.note ?? primaryMatch.perm.reason;
        needsWarning = true;
        final matchedNums = slotMatches.keys.toList()..sort();
        final spanStr = _formatPermDateSpan(primaryMatch.perm);
        warningReason = '${primaryMatch.perm.categoryLabel} • Jam ${matchedNums.join(", ")}${spanStr.isNotEmpty ? " ($spanStr)" : ""}';
      } else if (fullDayPerm != null) {
        systemStatus = fullDayPerm.attendanceStatus;
        computedStatus = systemStatus;
        computedNote = fullDayPerm.reason;
        needsWarning = true;
        final spanStr = _formatPermDateSpan(fullDayPerm);
        warningReason = '${fullDayPerm.categoryLabel} • ${AppHelper.translate("full_day_permission")}${spanStr.isNotEmpty ? " ($spanStr)" : ""}';
      } else if (isGateMachineWorking.value) {
        if (gateRecord != null) {
          systemStatus = gateRecord.status;
          if (systemStatus == 'sick' || systemStatus == 'permission') {
            computedStatus = systemStatus;
            needsWarning = true;
            warningReason = systemStatus == 'sick' ? AppHelper.translate('recorded_sick_in_machine') : AppHelper.translate('recorded_permission_in_machine');
          } else if (systemStatus == 'absent') {
            computedStatus = 'absent';
            needsWarning = true;
            warningReason = AppHelper.translate('indicated_absent_in_machine');
          }
        } else {
          systemStatus = 'absent';
          computedStatus = 'absent';
          needsWarning = true;
          warningReason = AppHelper.translate('indicated_absent_no_tap');
        }
      } else {
        computedStatus = 'present';
        systemStatus = 'present';
        needsWarning = false;
      }

      if (existingJournal != null && existingJournal.attendanceData.containsKey(sid)) {
        final saved = existingJournal.attendanceData[sid]!;
        computedStatus = saved['status'] ?? computedStatus;
        if ((saved['note'] ?? '').trim().isNotEmpty) {
          computedNote = saved['note']!.trim();
        }
      }

      if (preserveManualEdits) {
        if (_manualStudentStatusEdits.containsKey(sid)) {
          computedStatus = _manualStudentStatusEdits[sid]!;
        }
        if (_manualStudentNoteEdits.containsKey(sid)) {
          computedNote = _manualStudentNoteEdits[sid]!;
        }
      }

      final rowMap = <String, String>{
        'status': computedStatus,
        'note': computedNote,
        'system_status': systemStatus,
        'needs_warning': needsWarning ? 'true' : 'false',
        'warning_reason': warningReason,
        'gate_status': gateStatus,
        'gate_check_in_time': gateCheckInTime,
        'has_formal_permission': studentPerms.isNotEmpty ? 'true' : 'false',
      };
      studentAttendanceStatus[sid] = rowMap;
      if (_studentRowNotifiers.containsKey(sid)) {
        _studentRowNotifiers[sid]!.value = rowMap;
      } else {
        _studentRowNotifiers[sid] = ValueNotifier<Map<String, String>>(rowMap);
      }
    }

    _recomputeFormStatsCore();
    _recomputeFilteredStudents();
  }

  void _recomputeFormStatsCore() {
    int p = 0, a = 0, s = 0, perm = 0, warn = 0, noTap = 0;
    for (final student in listStudents) {
      final map = studentAttendanceStatus[student.id];
      final st = (map?['status'] ?? 'present').toLowerCase();
      final gateSt = (map?['gate_status'] ?? 'not_set').toLowerCase();
      if (st == 'present') {
        p++;
      } else if (st == 'absent' || st == 'alpha') {
        a++;
      } else if (st == 'sick') {
        s++;
      } else if (st == 'permission') {
        perm++;
      }
      if (map?['needs_warning'] == 'true') warn++;
      if (gateSt == 'no_tap') noTap++;
    }
    formStatsVN.value = {
      'present': p,
      'absent': a,
      'sick': s,
      'permission': perm,
      'warning': warn,
      'no_tap': noTap,
    };
  }

  void _recomputeFilteredStudents() {
    final q = studentSearchQuery.value.trim().toLowerCase();
    final f = studentStatusFilter.value;

    final filtered = listStudents.where((student) {
      final sid = student.id ?? '';
      final attData = studentAttendanceStatus[sid] ?? const {};
      final status = (attData['status'] ?? 'present').toLowerCase();
      final note = (attData['note'] ?? '').toLowerCase();
      final warnReason = (attData['warning_reason'] ?? '').toLowerCase();
      final needsWarn = attData['needs_warning'] == 'true';
      final gateStatus = (attData['gate_status'] ?? 'not_set').toLowerCase();

      if (q.isNotEmpty) {
        final nameMatch = (student.name ?? '').toLowerCase().contains(q);
        final codeMatch = (student.regId ?? '').toLowerCase().contains(q);
        if (!nameMatch && !codeMatch && !note.contains(q) && !warnReason.contains(q)) {
          return false;
        }
      }

      if (f == 'no_tap') return gateStatus == 'no_tap';
      if (f == 'warning') return needsWarn;
      if (f != 'all') return status == f;
      return true;
    }).toList();

    filteredFormStudents.assignAll(filtered);
  }

  void _captureBaselineSnapshot() {
    _baselineStudentSnapshot = {
      for (final entry in studentAttendanceStatus.entries) entry.key: Map<String, String>.from(entry.value),
    };
    _baselineTeacherPresenceStatus = teacherPresenceStatus.value;
    _baselineLessonTopic = lessonTopicTX.text.trim();
    _baselineTeacherNote = teacherJournalNoteTX.text.trim();
  }

  void _applyBulkStatusToAllStudents(String status) {
    for (final student in listStudents) {
      final sid = student.id ?? '';
      if (sid.isEmpty || !studentAttendanceStatus.containsKey(sid)) continue;
      final nextRow = Map<String, String>.from(studentAttendanceStatus[sid]!)..['status'] = status;
      studentAttendanceStatus[sid] = nextRow;
      _manualStudentStatusEdits[sid] = status;
      if (_studentRowNotifiers.containsKey(sid)) {
        _studentRowNotifiers[sid]!.value = nextRow;
      }
    }
    _recomputeFormStatsCore();
    if (studentStatusFilter.value != 'all') {
      _recomputeFilteredStudents();
    }
  }

  void changeFormStatusAll(String status, BuildContext context) {
    bool hasWarning = false;
    for (final student in listStudents) {
      final data = studentAttendanceStatus[student.id];
      if (data?['needs_warning'] == 'true' && status != data?['system_status']) {
        hasWarning = true;
        break;
      }
    }

    if (hasWarning) {
      showDialog(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Colors.orange,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppHelper.translate('authority_warning'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            '${AppHelper.translate("bulk_override_warning_desc")} ${AppHelper.translate(status).toUpperCase()}?\n\n⚠️ ${AppHelper.translate("anti_sabotage_audit_log_subtitle")}',
            style: const TextStyle(fontSize: 12.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppHelper.translate('cancel')),
            ),
            DynamicButton(
              onTap: () {
                Navigator.pop(ctx);
                _applyBulkStatusToAllStudents(status);
              },
              backgroundColor: Colors.orange,
              borderRadius: BorderRadius.circular(8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              builder: (_) => Text(
                AppHelper.translate('yes_override_all'),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
      return;
    }

    _applyBulkStatusToAllStudents(status);
  }

  void _applySingleStudentStatus(String studentId, String status) {
    final currentData = studentAttendanceStatus[studentId];
    if (currentData == null) return;
    if (currentData['status'] == status) return;

    final nextRow = Map<String, String>.from(currentData)..['status'] = status;
    studentAttendanceStatus[studentId] = nextRow;
    _manualStudentStatusEdits[studentId] = status;
    if (_studentRowNotifiers.containsKey(studentId)) {
      _studentRowNotifiers[studentId]!.value = nextRow;
    }
    _recomputeFormStatsCore();
    if (studentStatusFilter.value != 'all') {
      _recomputeFilteredStudents();
    }
  }

  void changeStudentStatus(
    String studentId,
    String status,
    BuildContext context,
  ) {
    final currentData = studentAttendanceStatus[studentId];
    if (currentData == null || currentData['status'] == status) return;

    final sysStatus = currentData['system_status'];
    final needsWarn = currentData['needs_warning'] == 'true';
    final reason = currentData['warning_reason'] ?? AppHelper.translate('system_info');

    if (needsWarn && status != sysStatus) {
      showDialog(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Colors.orange,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppHelper.translate('teacher_authority_confirmation'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            '$reason.\n\n${AppHelper.translate("single_override_warning_desc")} ${AppHelper.translate(status).toUpperCase()}?\n\n⚠️ ${AppHelper.translate("anti_sabotage_audit_log_subtitle")}',
            style: const TextStyle(fontSize: 12.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppHelper.translate('cancel')),
            ),
            DynamicButton(
              onTap: () {
                Navigator.pop(ctx);
                _applySingleStudentStatus(studentId, status);
              },
              backgroundColor: Colors.orange,
              borderRadius: BorderRadius.circular(8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              builder: (_) => Text(
                AppHelper.translate('yes_change_status'),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
      return;
    }

    _applySingleStudentStatus(studentId, status);
  }

  void updateStudentNote(String studentId, String note) {
    final currentData = studentAttendanceStatus[studentId];
    if (currentData == null) return;
    final cleanNote = note.trim();
    final nextRow = Map<String, String>.from(currentData)..['note'] = cleanNote;
    studentAttendanceStatus[studentId] = nextRow;
    _manualStudentNoteEdits[studentId] = cleanNote;
    if (_studentRowNotifiers.containsKey(studentId)) {
      _studentRowNotifiers[studentId]!.value = nextRow;
    }
    if (studentSearchQuery.value.trim().isNotEmpty) {
      _recomputeFilteredStudents();
    }
  }

  // ===========================================================================
  // 🔹 4. SIMPAN & HAPUS JURNAL KELAS (VALIDASI ANTI DOUBLE SLOT & ATURAN HARI INI)
  // ===========================================================================
  ClassroomJournalAuditLogEntry _buildAuditLogForSave() {
    final u = currentUser;
    final String actorId = u?.id ?? 'unknown';
    final String actorName = u?.name ?? AppHelper.translate('officer');
    final String actorRole = u?.role ?? 'student';
    final String actorClassRole = currentActorClassRoleLabel;
    final bool isCreate = editingJournal.value == null;
    final int nowMs = DateTime.now().millisecondsSinceEpoch;

    final List<ClassroomJournalAuditChangeItem> changes = [];

    if (!isCreate && _baselineTeacherPresenceStatus != teacherPresenceStatus.value) {
      changes.add(
        ClassroomJournalAuditChangeItem(
          changeType: 'teacher_presence',
          fromValue: _baselineTeacherPresenceStatus,
          toValue: teacherPresenceStatus.value,
          isSuspicious: actorRole == 'student',
          suspiciousReason: actorRole == 'student' ? 'Petugas mengubah status kehadiran guru ($_baselineTeacherPresenceStatus → ${teacherPresenceStatus.value})' : '',
        ),
      );
    }

    for (final student in listStudents) {
      final sid = student.id ?? '';
      if (sid.isEmpty) continue;
      final currMap = studentAttendanceStatus[sid] ?? const {};
      final prevMap = _baselineStudentSnapshot[sid] ?? const {};

      final String currSt = (currMap['status'] ?? 'present').toLowerCase();
      final String prevSt = (prevMap['status'] ?? 'present').toLowerCase();
      final String currNote = (currMap['note'] ?? '').trim();
      final String prevNote = (prevMap['note'] ?? '').trim();
      final String sysSt = (currMap['system_status'] ?? 'not_set').toLowerCase();
      final String gateSt = (currMap['gate_status'] ?? 'not_set').toLowerCase();
      final bool needsWarn = currMap['needs_warning'] == 'true';

      final bool statusChanged = !isCreate && currSt != prevSt;
      final bool noteChanged = !isCreate && currNote != prevNote;

      bool isSuspicious = false;
      String suspiciousReason = '';

      if (needsWarn && currSt != sysSt) {
        isSuspicious = true;
        if (gateSt == 'no_tap' && currSt == 'present') {
          suspiciousReason = 'Diubah ke Hadir padahal siswa belum tap masuk gerbang';
        } else {
          suspiciousReason = 'Berbeda dengan status sistem/izin resmi (${currMap["warning_reason"] ?? sysSt})';
        }
      } else if (statusChanged && actorRole == 'student') {
        isSuspicious = true;
        suspiciousReason = 'Petugas mengubah status kehadiran yang sudah disimpan sebelumnya ($prevSt → $currSt)';
      }

      if (statusChanged || noteChanged || (isCreate && (currSt != 'present' || isSuspicious || currNote.isNotEmpty))) {
        changes.add(
          ClassroomJournalAuditChangeItem(
            changeType: 'student_status',
            studentId: sid,
            studentName: student.name ?? 'Siswa',
            fromValue: isCreate ? sysSt : prevSt,
            toValue: currSt,
            fromNote: prevNote,
            toNote: currNote,
            gateStatus: gateSt,
            isSuspicious: isSuspicious,
            suspiciousReason: suspiciousReason,
          ),
        );
      }
    }

    final dedupedSlots = selectedSlotNumbers.toSet().toList()..sort();
    final stats = formStatsVN.value;
    final String summary = isCreate
        ? 'Mengisi Jurnal Jam ${dedupedSlots.join(", ")} '
              '(Hadir: ${stats["present"]}, Sakit: ${stats["sick"]}, Izin: ${stats["permission"]}, Alpa: ${stats["absent"]})'
        : (changes.isEmpty ? 'Memperbarui catatan jurnal Jam ${dedupedSlots.join(", ")}' : 'Mengubah ${changes.length} rincian pada Jurnal Jam ${dedupedSlots.join(", ")}');

    return ClassroomJournalAuditLogEntry(
      id: 'log_$nowMs',
      timestampMs: nowMs,
      actorId: actorId,
      actorName: actorName,
      actorRole: actorRole,
      actorClassRole: actorClassRole,
      actionType: isCreate ? 'create' : 'update',
      summary: summary,
      teacherPresenceStatus: teacherPresenceStatus.value,
      hasSuspiciousActivity: changes.any((c) => c.isSuspicious),
      changes: changes,
    );
  }

  Future<bool> saveJournalEntry(BuildContext dialogContext) async {
    if (!canCurrentUserWriteJournal || isSavingJournal.value) return false;

    final existing = editingJournal.value;

    // 1. Validasi Hak Akses Tanggal: Selain Admin & Wali Kelas, edit/tambah wajib di hari itu juga
    if (existing != null) {
      if (!canEditOrDeleteJournal(existing)) {
        AppSnackbar.error(
          dialogContext,
          AppHelper.translate('same_day_edit_delete_only_notice'),
        );
        return false;
      }
    } else {
      if (!canCreateJournalOnSelectedDate) {
        AppSnackbar.error(
          dialogContext,
          AppHelper.translate('same_day_edit_delete_only_notice'),
        );
        return false;
      }
    }

    final subj = selectedSubject.value;
    if (subj == null) {
      AppSnackbar.error(
        dialogContext,
        AppHelper.translate('fill_required_field'),
      );
      return false;
    }

    final dedupedSlots = selectedSlotNumbers.toSet().toList()..sort();
    if (dedupedSlots.isEmpty) {
      AppSnackbar.error(
        dialogContext,
        AppHelper.translate('select_at_least_one_slot'),
      );
      return false;
    }

    // 2. Validasi Anti Double Slots: Tidak boleh ada slot yang bertabrakan dengan jurnal lain di hari itu
    final usedSlotsMap = getUsedSlotsMapOnSelectedDate(excludeJournalId: existing?.id);
    final List<int> conflictingSlots = dedupedSlots.where((sn) => usedSlotsMap.containsKey(sn)).toList();
    if (conflictingSlots.isNotEmpty) {
      AppSnackbar.error(
        dialogContext,
        '${AppHelper.translate("slot_already_used_error")}: Jam ${conflictingSlots.join(", ")}',
      );
      return false;
    }

    isSavingJournal.value = true;
    try {
      final DocumentReference docRef = existing != null ? journalCollectionRef.doc(existing.id) : journalCollectionRef.doc();

      final newAuditEntry = _buildAuditLogForSave();
      final List<ClassroomJournalAuditLogEntry> mergedLogs = [
        ...(existing?.auditLogs ?? const []),
        newAuditEntry,
      ];

      final Map<String, Map<String, String>> compactAtt = {};
      studentAttendanceStatus.forEach((sid, val) {
        compactAtt[sid] = {
          'status': val['status'] ?? 'present',
          'note': (val['note'] ?? '').trim(),
          'gate_status': val['gate_status'] ?? 'not_set',
        };
      });

      final stats = formStatsVN.value;
      final int nowMs = newAuditEntry.timestampMs;

      // 3. Saat Edit, Tanggal TIDAK BISA DIUBAH (selalu dikunci ke tanggal asli jurnal)
      final String lockedDateStr = existing != null ? existing.dateStr : DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final Timestamp lockedTimestamp = existing != null ? existing.dateTime : Timestamp.fromDate(selectedDate.value);

      final String tId = subjectTeacherIdMap[subj.id] ?? existing?.teacherId ?? '';
      final String tName = subjectTeacherNameMap[subj.id] ?? existing?.teacherName ?? '';

      final ClassroomJournalModel journalModel = ClassroomJournalModel(
        id: docRef.id,
        classroomId: classroom.id ?? '',
        classroomName: classroom.name ?? '',
        runningYear: runningYear,
        dateStr: lockedDateStr,
        dateTime: lockedTimestamp,
        subjectId: subj.id ?? '',
        subjectName: subj.name ?? '',
        teacherId: tId,
        teacherName: tName,
        slotNumbers: dedupedSlots,
        teacherPresenceStatus: teacherPresenceStatus.value,
        teacherArrivalTime: teacherArrivalTimeTX.text.trim(),
        substituteTeacherName: substituteTeacherNameTX.text.trim(),
        lessonTopic: lessonTopicTX.text.trim().isEmpty ? '${subj.name ?? ""}' : lessonTopicTX.text.trim(),
        teacherJournalNote: teacherJournalNoteTX.text.trim(),
        attendanceData: compactAtt,
        presentCount: stats['present'] ?? 0,
        sickCount: stats['sick'] ?? 0,
        permissionCount: stats['permission'] ?? 0,
        absentCount: stats['absent'] ?? 0,
        noTapCount: stats['no_tap'] ?? 0,
        createdById: existing?.createdById.isNotEmpty == true ? existing!.createdById : newAuditEntry.actorId,
        createdByName: existing?.createdByName.isNotEmpty == true ? existing!.createdByName : newAuditEntry.actorName,
        createdByClassRole: existing?.createdByClassRole.isNotEmpty == true ? existing!.createdByClassRole : newAuditEntry.actorClassRole,
        lastEditedById: newAuditEntry.actorId,
        lastEditedByName: newAuditEntry.actorName,
        lastEditedByClassRole: newAuditEntry.actorClassRole,
        createdAtMs: existing?.createdAtMs ?? nowMs,
        updatedAtMs: nowMs,
        hasSuspiciousAudit: mergedLogs.any((l) => l.hasSuspiciousActivity),
        auditLogs: mergedLogs,
      );

      await docRef.set(journalModel.toFirestore());

      final updatedList = journalsOnSelectedDate.toList();
      final idx = updatedList.indexWhere((j) => j.id == journalModel.id);
      if (idx >= 0) {
        updatedList[idx] = journalModel;
      } else {
        updatedList.add(journalModel);
      }
      _sortJournalsBySlots(updatedList);
      journalsOnSelectedDate.assignAll(updatedList);

      final updatedAllList = allJournalsIncludingDeletedOnDate.toList();
      final allIdx = updatedAllList.indexWhere((j) => j.id == journalModel.id);
      if (allIdx >= 0) {
        updatedAllList[allIdx] = journalModel;
      } else {
        updatedAllList.add(journalModel);
      }
      _sortJournalsBySlots(updatedAllList);
      allJournalsIncludingDeletedOnDate.assignAll(updatedAllList);
      final String saveCacheKey = _dateCacheKey(classroom.id ?? '', lockedDateStr);
      _dailyJournalsCache[saveCacheKey] = _DailyJournalsCacheEntry(
        cachedAt: DateTime.now(),
        allJournals: updatedAllList,
      );
      _recomputeHubSummaries();

      if (dialogContext.mounted) {
        AppSnackbar.success(
          dialogContext,
          AppHelper.translate('class_journal_saved_successfully'),
        );
      }
      return true;
    } catch (e) {
      debugPrint('Error saving ClassroomJournalModel: $e');
      if (dialogContext.mounted) {
        AppSnackbar.error(dialogContext, e.toString());
      }
      return false;
    } finally {
      isSavingJournal.value = false;
    }
  }

  /// Menghapus entri Jurnal Kelas (Admin & Wali Kelas bisa kapan saja; Petugas hanya di hari itu juga)
  Future<bool> deleteJournalEntry(
    ClassroomJournalModel journal,
    BuildContext context,
  ) async {
    if (isDeletingJournal.value) return false;
    if (!canEditOrDeleteJournal(journal)) {
      AppSnackbar.error(
        context,
        AppHelper.translate('same_day_edit_delete_only_notice'),
      );
      return false;
    }

    isDeletingJournal.value = true;
    try {
      final u = currentUser;
      final String actorId = u?.id ?? 'unknown';
      final String actorName = u?.name ?? AppHelper.translate('officer');
      final String actorRole = (u?.role ?? 'student').trim().toLowerCase();
      final String actorClassRole = currentActorClassRoleLabel;
      final int nowMs = DateTime.now().millisecondsSinceEpoch;
      final List<int> sortedSlots = journal.slotNumbers.toSet().toList()..sort();
      final bool isStudentDeleting = actorRole == 'student';

      final deleteLogEntry = ClassroomJournalAuditLogEntry(
        id: 'log_del_$nowMs',
        timestampMs: nowMs,
        actorId: actorId,
        actorName: actorName,
        actorRole: actorRole,
        actorClassRole: actorClassRole,
        actionType: 'delete',
        summary: 'Menghapus Jurnal ${journal.subjectName.isNotEmpty ? journal.subjectName : AppHelper.translate("subject")} (Jam ${sortedSlots.join(", ")}) — Topik: ${journal.lessonTopic.isNotEmpty ? journal.lessonTopic : "-"}',
        teacherPresenceStatus: journal.teacherPresenceStatus,
        hasSuspiciousActivity: isStudentDeleting,
        changes: [
          ClassroomJournalAuditChangeItem(
            changeType: 'delete_journal',
            fromValue: 'Aktif (H:${journal.presentCount} • S:${journal.sickCount} • I:${journal.permissionCount} • A:${journal.absentCount})',
            toValue: 'Dihapus',
            isSuspicious: isStudentDeleting,
            suspiciousReason: isStudentDeleting ? 'Petugas siswa menghapus entri jurnal kelas' : '',
          ),
        ],
      );

      final List<ClassroomJournalAuditLogEntry> mergedLogs = [
        ...journal.auditLogs,
        deleteLogEntry,
      ];

      final ClassroomJournalModel deletedModel = journal.copyWith(
        isDeleted: true,
        deletedAtMs: nowMs,
        deletedById: actorId,
        deletedByName: actorName,
        deletedByClassRole: actorClassRole,
        lastEditedById: actorId,
        lastEditedByName: actorName,
        lastEditedByClassRole: actorClassRole,
        updatedAtMs: nowMs,
        hasSuspiciousAudit: journal.hasSuspiciousAudit || deleteLogEntry.hasSuspiciousActivity,
        auditLogs: mergedLogs,
      );

      await journalCollectionRef.doc(journal.id).set(deletedModel.toFirestore(), SetOptions(merge: true));

      final updatedList = journalsOnSelectedDate.where((j) => j.id != journal.id).toList();
      _sortJournalsBySlots(updatedList);
      journalsOnSelectedDate.assignAll(updatedList);

      final updatedAllList = allJournalsIncludingDeletedOnDate.toList();
      final allIdx = updatedAllList.indexWhere((j) => j.id == journal.id);
      if (allIdx >= 0) {
        updatedAllList[allIdx] = deletedModel;
      } else {
        updatedAllList.add(deletedModel);
      }
      _sortJournalsBySlots(updatedAllList);
      allJournalsIncludingDeletedOnDate.assignAll(updatedAllList);
      final String delCacheKey = _dateCacheKey(classroom.id ?? '', journal.dateStr);
      _dailyJournalsCache[delCacheKey] = _DailyJournalsCacheEntry(
        cachedAt: DateTime.now(),
        allJournals: updatedAllList,
      );

      _recomputeHubSummaries();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('journal_deleted_successfully'),
        );
      }
      return true;
    } catch (e) {
      debugPrint('Error deleting ClassroomJournalModel: $e');
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
      return false;
    } finally {
      isDeletingJournal.value = false;
    }
  }
}
