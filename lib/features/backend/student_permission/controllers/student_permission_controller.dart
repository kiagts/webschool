import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:signature/signature.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class StudentPermissionController extends GetxController {
  final BuildContext context;
  StudentPermissionController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  final isLoading = false.obs;
  final isLoadingMore = false.obs;
  final hasMoreData = true.obs;
  final isLoadingClasses = false.obs;
  final isLoadingStudents = false.obs;
  final isLoadingSlots = false.obs;
  final isSubmitting = false.obs;

  // --- BIG DATA PAGINATION & SMART VIEW STATE ---
  static const int _pageSize = 50;
  DocumentSnapshot? _lastDocument;

  /// `'compact'` = Daftar Ringkas (Infinite Scroll), `'by_class'` = Smart Group Per Kelas
  final smartViewMode = 'compact'.obs;

  /// Menyimpan kelas mana saja yang sedang dibuka (expanded) pada mode `'by_class'`
  final expandedClassGroups = RxSet<String>();

  // --- LIST & FILTER STATE ---
  final permissions = RxList<StudentPermissionModel>([]);
  final displayPermissions = RxList<StudentPermissionModel>([]);
  final searchQuery = ''.obs;
  final selectedCategoryFilter = 'all'.obs;
  final selectedClassFilter = RxnString();

  /// Filter rentang tanggal atau 1 tanggal pada daftar perizinan (`null` = Semua Tanggal)
  final filterDateRange = Rxn<drp.DateRange>();

  // --- CACHES FOR FAST LOADING ---
  final Map<String, List<StudentAdmissionModel>> _studentsCache = {};
  final Map<String, List<ScheduleSlot>> _classSlotsCache = {};
  final Map<String, String> _subjectNameMap = {};
  final Map<String, String> _teacherNameMap = {};
  final List<DayConfig> _dayConfigs = [];
  bool _metadataLoaded = false;

  // --- FORM STATE ---
  final editingId = RxnString();
  final selectedDateRange = Rxn<drp.DateRange>();
  final permissionType = 'permission'.obs;
  final attendanceStatus = 'permission'.obs;
  final notesController = TextEditingController();
  final errorMessage = ''.obs;

  final availableClasses = RxList<ClassroomModel>([]);
  final selectedClass = Rxn<ClassroomModel>();

  final availableStudents = RxList<StudentAdmissionModel>([]);
  final selectedStudent = Rxn<StudentAdmissionModel>();

  // --- PER-SLOT & SCOPE STATE ---
  final isFullDay = true.obs;
  final affectDailyStatus = false.obs;
  final availableClassSlots = RxList<PermissionSlotDetail>([]);
  final selectedSlotNumbers = RxSet<int>();
  final slotStatusOverrides = RxMap<int, String>();
  final Map<int, TextEditingController> slotNoteControllers = {};

  // --- ATTACHMENT & SIGNATURE STATE ---
  final attachmentUrl = RxnString();
  final signatureUrl = RxnString();
  final attachmentFile = Rxn<XFile>();
  final showSignaturePad = false.obs;
  late SignatureController signatureController;

  bool get isMultiDayRange {
    final range = selectedDateRange.value;
    if (range == null) return false;
    final s = range.start;
    final e = range.end;
    return s.year != e.year || s.month != e.month || s.day != e.day;
  }

  /// Mengelompokkan `displayPermissions` berdasarkan kelas untuk mode Smart View (`'by_class'`)
  Map<String, List<StudentPermissionModel>> get groupedByClass {
    final map = <String, List<StudentPermissionModel>>{};
    for (final p in displayPermissions) {
      final key = p.className.isNotEmpty ? p.className : 'Lainnya';
      map.putIfAbsent(key, () => []).add(p);
    }
    final sortedKeys = map.keys.toList()..sort();
    return {for (final k in sortedKeys) k: map[k]!};
  }

  // --- ANALYTICS & GRAPH COMPUTED METRICS ---
  Map<String, int> get summaryMetrics {
    final now = DateTime.now();
    int activeToday = 0;
    int perSlotCount = 0;
    int fullDayCount = 0;
    int sickCount = 0;
    int permCount = 0;
    int dispensCount = 0;
    int specialCaseCount = 0;

    for (final p in permissions) {
      if (p.appliesToDate(now)) activeToday++;
      if (p.isFullDay) {
        fullDayCount++;
      } else {
        perSlotCount++;
      }

      if (p.permissionType == 'sick') {
        sickCount++;
      } else if (p.permissionType == 'dispensation') {
        dispensCount++;
      } else if (p.permissionType == 'counseling' || p.permissionType == 'problem' || p.permissionType == 'suspension') {
        specialCaseCount++;
      } else {
        permCount++;
      }
    }

    return {
      'total': permissions.length,
      'today': activeToday,
      'per_slot': perSlotCount,
      'full_day': fullDayCount,
      'sick': sickCount,
      'permission': permCount,
      'dispensation': dispensCount,
      'special': specialCaseCount,
    };
  }

  List<({String label, DateTime date, int count, int perSlotCount})> get last7DaysTrend {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final List<({String label, DateTime date, int count, int perSlotCount})> points = [];

    for (int i = 6; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      int totalOnDay = 0;
      int slotOnDay = 0;
      for (final p in permissions) {
        if (p.appliesToDate(d)) {
          totalOnDay++;
          if (!p.isFullDay) slotOnDay++;
        }
      }
      final dayLabel = DateFormat('E').format(d);
      points.add((
        label: dayLabel,
        date: d,
        count: totalOnDay,
        perSlotCount: slotOnDay,
      ));
    }
    return points;
  }

  @override
  void onInit() {
    super.onInit();
    signatureController = SignatureController(
      penStrokeWidth: 3,
      penColor: Colors.black,
      exportBackgroundColor: Colors.white,
    );

    Future.wait([
      _fetchClassesAndScheduleMetadata(),
      fetchPermissions(),
    ]);
  }

  @override
  void onClose() {
    notesController.dispose();
    signatureController.dispose();
    _disposeSlotNoteControllers();
    super.onClose();
  }

  void _disposeSlotNoteControllers() {
    for (final ctrl in slotNoteControllers.values) {
      ctrl.dispose();
    }
    slotNoteControllers.clear();
  }

  bool get canManagePermission {
    final user = userController.userData.value;
    if (user == null) return false;

    final role = user.role?.toLowerCase() ?? '';
    final isCounselor = user.isCounselor == true;

    return role == 'admin' || role == 'admindepartment' || ((role == 'teacher' || role == 'staff') && isCounselor);
  }

  // ===========================================================================
  // 1. PARALLEL METADATA & BIG-DATA PAGINATED LIST MANAGEMENT
  // ===========================================================================

  Future<void> _fetchClassesAndScheduleMetadata() async {
    isLoadingClasses.value = true;
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      final results = await Future.wait([
        AcademyService.getClassroom(),
        AcademyService.getSubject(''),
        UserService.getUserByType('teacher'),
        if (runningYear.isNotEmpty) dbRefs.scheduleRef.doc(runningYear).get() else Future.value(null),
      ]);

      final classrooms = results[0] as List<ClassroomModel>;
      classrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      availableClasses.assignAll(classrooms);

      final subjects = results[1] as List;
      _subjectNameMap.clear();
      for (final s in subjects) {
        if (s.id != null) {
          _subjectNameMap[s.id!] = s.name ?? '-';
        }
      }

      final teachers = results[2] as List;
      _teacherNameMap.clear();
      for (final t in teachers) {
        if (t.id != null) {
          _teacherNameMap[t.id!] = t.name ?? '-';
        }
      }

      final scheduleDoc = results[3] as DocumentSnapshot?;
      _dayConfigs.clear();
      if (scheduleDoc != null && scheduleDoc.exists) {
        final data = scheduleDoc.data() as Map<String, dynamic>?;
        if (data != null && data['dayConfigs'] is List) {
          for (final item in (data['dayConfigs'] as List)) {
            final cfg = DayConfig.fromJson(item);
            cfg.ensureTimeRanges();
            _dayConfigs.add(cfg);
          }
        }
      }
      _metadataLoaded = true;
    } catch (e) {
      debugPrint("Gagal memuat metadata kelas & jadwal: $e");
    } finally {
      isLoadingClasses.value = false;
    }
  }

  Future<void> fetchPermissions() async {
    isLoading.value = true;
    _lastDocument = null;
    hasMoreData.value = true;
    try {
      final int limitCount = filterDateRange.value != null ? 250 : _pageSize;
      Query query = dbRefs.studentPermissionRef.orderBy('created_at', descending: true).limit(limitCount);

      if (selectedClassFilter.value != null && selectedClassFilter.value!.isNotEmpty) {
        query = dbRefs.studentPermissionRef.where('classroom_id', isEqualTo: selectedClassFilter.value).orderBy('created_at', descending: true).limit(limitCount);
      }

      final snap = await query.get();
      if (snap.docs.isNotEmpty) {
        _lastDocument = snap.docs.last;
      }
      hasMoreData.value = snap.docs.length >= _pageSize;

      final list = snap.docs.map((doc) => StudentPermissionModel.fromFirestore(doc)).toList();
      permissions.assignAll(list);
      updateDisplayItems();
    } catch (e) {
      debugPrint("Gagal memuat data perizinan: $e");
    } finally {
      isLoading.value = false;
    }
  }

  /// Memuat halaman berikutnya secara otomatis saat pengguna scroll ke bawah (Big Data Support)
  Future<void> loadMorePermissions() async {
    if (isLoading.value || isLoadingMore.value || !hasMoreData.value || _lastDocument == null) {
      return;
    }

    isLoadingMore.value = true;
    try {
      Query query = dbRefs.studentPermissionRef.orderBy('created_at', descending: true).startAfterDocument(_lastDocument!).limit(_pageSize);

      if (selectedClassFilter.value != null && selectedClassFilter.value!.isNotEmpty) {
        query = dbRefs.studentPermissionRef.where('classroom_id', isEqualTo: selectedClassFilter.value).orderBy('created_at', descending: true).startAfterDocument(_lastDocument!).limit(_pageSize);
      }

      final snap = await query.get();
      if (snap.docs.isNotEmpty) {
        _lastDocument = snap.docs.last;
        final moreItems = snap.docs.map((doc) => StudentPermissionModel.fromFirestore(doc)).toList();
        permissions.addAll(moreItems);
        updateDisplayItems();
      }
      hasMoreData.value = snap.docs.length >= _pageSize;
    } catch (e) {
      debugPrint("Gagal memuat data tambahan: $e");
    } finally {
      isLoadingMore.value = false;
    }
  }

  bool _permissionOverlapsRange(StudentPermissionModel p, drp.DateRange range) {
    final pStart = p.startDate.toDate();
    final pEnd = p.endDate.toDate();
    final pStartOnly = DateTime(pStart.year, pStart.month, pStart.day);
    final pEndOnly = DateTime(pEnd.year, pEnd.month, pEnd.day, 23, 59, 59);

    final rStartOnly = DateTime(
      range.start.year,
      range.start.month,
      range.start.day,
    );
    final rEndOnly = DateTime(
      range.end.year,
      range.end.month,
      range.end.day,
      23,
      59,
      59,
    );
    return !pEndOnly.isBefore(rStartOnly) && !pStartOnly.isAfter(rEndOnly);
  }

  void setFilterDateRange(drp.DateRange? range) {
    filterDateRange.value = range;
    if (range != null && selectedCategoryFilter.value == 'today') {
      selectedCategoryFilter.value = 'all';
    }
    fetchPermissions();
  }

  void clearFilterDateRange() {
    filterDateRange.value = null;
    fetchPermissions();
  }

  /// Mengakhiri masa izin multi-hari lebih cepat (misal siswa sudah sembuh/masuk kembali)
  Future<void> endPermissionEarly(
    StudentPermissionModel perm, {
    DateTime? lastValidDate,
  }) async {
    if (!canManagePermission) return;
    isLoading.value = true;
    try {
      final sDate = perm.startDate.toDate();
      final startOnly = DateTime(sDate.year, sDate.month, sDate.day);
      final now = DateTime.now();
      final todayOnly = DateTime(now.year, now.month, now.day);

      final DateTime targetEndDay = lastValidDate != null ? DateTime(lastValidDate.year, lastValidDate.month, lastValidDate.day) : (todayOnly.isAfter(startOnly) ? todayOnly.subtract(const Duration(days: 1)) : startOnly);

      final DateTime clampedEnd = targetEndDay.isBefore(startOnly) ? startOnly : targetEndDay;
      final newEndTs = Timestamp.fromDate(
        DateTime(clampedEnd.year, clampedEnd.month, clampedEnd.day, 23, 59, 59),
      );

      await dbRefs.studentPermissionRef.doc(perm.id).update({
        'end_date': newEndTs,
        'updated_at': FieldValue.serverTimestamp(),
      });

      await fetchPermissions();
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate(
            'permission_ended_today_for_student',
            args: [perm.studentName],
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_update_permission')}: $e",
        );
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// Menambah atau mengubah durasi hari izin (`+1`, `+2`, `-1` hari, atau pilih tanggal selesai baru)
  Future<void> adjustPermissionDuration(
    StudentPermissionModel perm,
    DateTime newEndDate,
  ) async {
    if (!canManagePermission) return;
    isLoading.value = true;
    try {
      final sDate = perm.startDate.toDate();
      final startOnly = DateTime(sDate.year, sDate.month, sDate.day);
      final targetOnly = DateTime(newEndDate.year, newEndDate.month, newEndDate.day);
      final DateTime validEnd = targetOnly.isBefore(startOnly) ? startOnly : targetOnly;

      final newEndTs = Timestamp.fromDate(
        DateTime(validEnd.year, validEnd.month, validEnd.day, 23, 59, 59),
      );

      await dbRefs.studentPermissionRef.doc(perm.id).update({
        'end_date': newEndTs,
        'updated_at': FieldValue.serverTimestamp(),
      });

      await fetchPermissions();
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('permission_duration_updated_success'),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_update_permission')}: $e",
        );
      }
    } finally {
      isLoading.value = false;
    }
  }

  void updateDisplayItems() {
    final query = searchQuery.value.toLowerCase().trim();
    final catFilter = selectedCategoryFilter.value;
    final clsFilter = selectedClassFilter.value;
    final dateRangeF = filterDateRange.value;
    final now = DateTime.now();

    final filtered = permissions.where((p) {
      if (clsFilter != null && clsFilter.isNotEmpty && p.classroomId != clsFilter) {
        return false;
      }

      if (dateRangeF != null) {
        if (!_permissionOverlapsRange(p, dateRangeF)) return false;
      }

      if (catFilter == 'today') {
        if (!p.appliesToDate(now)) return false;
      } else if (catFilter == 'per_slot') {
        if (p.isFullDay) return false;
      } else if (catFilter == 'full_day') {
        if (!p.isFullDay) return false;
      } else if (catFilter != 'all') {
        if (p.permissionType != catFilter) return false;
      }

      if (query.isNotEmpty) {
        final matchName = p.studentName.toLowerCase().contains(query);
        final matchClass = p.className.toLowerCase().contains(query);
        final matchReason = p.reason.toLowerCase().contains(query);
        final matchCat = p.categoryLabel.toLowerCase().contains(query);
        if (!matchName && !matchClass && !matchReason && !matchCat) {
          return false;
        }
      }
      return true;
    }).toList();

    displayPermissions.assignAll(filtered);

    // Secara default buka 3 grup kelas pertama saat mode 'by_class'
    if (expandedClassGroups.isEmpty && filtered.isNotEmpty) {
      final keys = groupedByClass.keys.take(3);
      expandedClassGroups.addAll(keys);
    }
  }

  void toggleClassGroup(String className) {
    if (expandedClassGroups.contains(className)) {
      expandedClassGroups.remove(className);
    } else {
      expandedClassGroups.add(className);
    }
    expandedClassGroups.refresh();
  }

  void setCategoryFilter(String filter) {
    selectedCategoryFilter.value = filter;
    updateDisplayItems();
  }

  void setClassFilter(String? classId) {
    selectedClassFilter.value = classId;
    fetchPermissions();
  }

  Future<void> deletePermission(String id) async {
    isLoading.value = true;
    try {
      await dbRefs.studentPermissionRef.doc(id).delete();
      permissions.removeWhere((p) => p.id == id);
      updateDisplayItems();
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate("permission_data_deleted"));
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, "Gagal menghapus data: $e");
      }
    } finally {
      isLoading.value = false;
    }
  }

  // ===========================================================================
  // 2. FORM & PER-SLOT SCHEDULE MANAGEMENT (MENDUKUNG RENTANG TANGGAL!)
  // ===========================================================================

  void resetForm() {
    editingId.value = null;
    final today = DateTime.now();
    selectedDateRange.value = drp.DateRange(today, today);
    selectedClass.value = null;
    selectedStudent.value = null;
    availableStudents.clear();
    permissionType.value = 'permission';
    attendanceStatus.value = 'permission';
    isFullDay.value = true;
    affectDailyStatus.value = false;
    availableClassSlots.clear();
    selectedSlotNumbers.clear();
    slotStatusOverrides.clear();
    _disposeSlotNoteControllers();
    notesController.clear();
    errorMessage.value = '';

    attachmentUrl.value = null;
    signatureUrl.value = null;
    attachmentFile.value = null;
    showSignaturePad.value = false;
    signatureController.clear();
  }

  Future<void> changeDateRange(drp.DateRange range) async {
    selectedDateRange.value = range;
    errorMessage.value = '';
    if (selectedClass.value != null && !isFullDay.value) {
      await loadClassSlotsForSelectedDate();
    }
  }

  Future<void> toggleScopeMode(bool fullDay) async {
    isFullDay.value = fullDay;
    errorMessage.value = '';
    if (!fullDay && selectedClass.value != null) {
      await loadClassSlotsForSelectedDate();
    }
  }

  void onPermissionTypeChanged(String type) {
    permissionType.value = type;
    errorMessage.value = '';

    if (type == 'sick') {
      attendanceStatus.value = 'sick';
    } else if (type == 'permission') {
      attendanceStatus.value = 'permission';
    } else if (type == 'dispensation') {
      attendanceStatus.value = 'permission';
    } else if (type == 'counseling') {
      attendanceStatus.value = 'permission';
    } else if (type == 'early_leave') {
      attendanceStatus.value = 'permission';
      affectDailyStatus.value = true;
    } else if (type == 'problem' || type == 'suspension') {
      attendanceStatus.value = 'absent';
    } else {
      attendanceStatus.value = 'permission';
    }

    for (final sn in selectedSlotNumbers) {
      slotStatusOverrides[sn] = attendanceStatus.value;
    }
    slotStatusOverrides.refresh();
  }

  void onGlobalAttendanceStatusChanged(String status) {
    attendanceStatus.value = status;
    errorMessage.value = '';
    for (final sn in selectedSlotNumbers) {
      slotStatusOverrides[sn] = status;
    }
    slotStatusOverrides.refresh();
  }

  void toggleSlotSelection(int slotNum) {
    if (selectedSlotNumbers.contains(slotNum)) {
      selectedSlotNumbers.remove(slotNum);
    } else {
      selectedSlotNumbers.add(slotNum);
      slotStatusOverrides[slotNum] ??= attendanceStatus.value;
    }
    selectedSlotNumbers.refresh();
    slotStatusOverrides.refresh();
  }

  void selectAllSlots() {
    for (final slot in availableClassSlots) {
      selectedSlotNumbers.add(slot.slotNumber);
      slotStatusOverrides[slot.slotNumber] = attendanceStatus.value;
    }
    selectedSlotNumbers.refresh();
    slotStatusOverrides.refresh();
  }

  void clearSelectedSlots() {
    selectedSlotNumbers.clear();
    selectedSlotNumbers.refresh();
  }

  void setSlotStatus(int slotNum, String status) {
    if (!selectedSlotNumbers.contains(slotNum)) {
      selectedSlotNumbers.add(slotNum);
    }
    slotStatusOverrides[slotNum] = status;
    selectedSlotNumbers.refresh();
    slotStatusOverrides.refresh();
  }

  Future<void> onClassChanged(ClassroomModel? classroom) async {
    errorMessage.value = '';
    if (classroom == null) return;
    selectedClass.value = classroom;
    selectedStudent.value = null;

    await Future.wait([
      _loadStudentsForClass(classroom),
      if (!isFullDay.value) loadClassSlotsForSelectedDate(),
    ]);
  }

  Future<void> _loadStudentsForClass(ClassroomModel classroom) async {
    final classId = classroom.id ?? '';
    if (classId.isEmpty) return;

    if (_studentsCache.containsKey(classId)) {
      availableStudents.assignAll(_studentsCache[classId]!);
      return;
    }

    isLoadingStudents.value = true;
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final snap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: classId).where('admission_status', isEqualTo: 'active').get();

      final students = snap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((s) => s.userId != null).toList();

      students.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      _studentsCache[classId] = students;
      availableStudents.assignAll(students);
    } catch (e) {
      errorMessage.value = AppHelper.translate("failed_to_load_student_list");
    } finally {
      isLoadingStudents.value = false;
    }
  }

  Future<void> loadClassSlotsForSelectedDate({
    Map<String, PermissionSlotDetail>? existingSlotDetails,
    List<int>? existingSlotNumbers,
  }) async {
    final cls = selectedClass.value;
    if (cls == null || cls.id == null) {
      availableClassSlots.clear();
      return;
    }

    isLoadingSlots.value = true;
    try {
      if (!_metadataLoaded) {
        await _fetchClassesAndScheduleMetadata();
      }

      final bool multiDay = isMultiDayRange;
      final targetDate = selectedDateRange.value?.start ?? DateTime.now();
      final dayName = DateFormat('EEEE', 'en_US').format(targetDate);
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';

      final Map<int, String> prevNotes = {};
      for (final entry in slotNoteControllers.entries) {
        prevNotes[entry.key] = entry.value.text;
      }
      _disposeSlotNoteControllers();

      final List<PermissionSlotDetail> builtSlots = [];

      if (!multiDay) {
        final cacheKey = '${cls.id}_$dayName';
        List<ScheduleSlot> rawSlots;
        if (_classSlotsCache.containsKey(cacheKey)) {
          rawSlots = _classSlotsCache[cacheKey]!;
        } else {
          final scheduleSnap = await dbRefs.scheduleRef.doc(runningYear).collection('timeslot').where('day', isEqualTo: dayName).where('classroomId', isEqualTo: cls.id).get();

          rawSlots = scheduleSnap.docs.map((d) {
            final mapData = d.data();
            final s = ScheduleSlot.fromJson(mapData);
            s.slotNumber = mapData['slotNumber'] is int ? mapData['slotNumber'] as int : int.tryParse(mapData['slotNumber']?.toString() ?? '');
            return s;
          }).toList();
          rawSlots.sort((a, b) => (a.slotNumber ?? 0).compareTo(b.slotNumber ?? 0));
          _classSlotsCache[cacheKey] = rawSlots;
        }

        final dayConfig = _dayConfigs.firstWhereOrNull((c) => c.day == dayName && c.isActive);
        dayConfig?.ensureTimeRanges();

        for (final slot in rawSlots) {
          if (slot.slotNumber == null) continue;
          final int sNum = slot.slotNumber!;
          final String sKey = sNum.toString();

          String timeRangeStr = '';
          if (dayConfig != null && sNum > 0 && sNum <= dayConfig.slots) {
            if (sNum - 1 < dayConfig.timeRanges.length) {
              timeRangeStr = dayConfig.timeRanges[sNum - 1].format(context);
            }
          }

          final existing = existingSlotDetails?[sKey];
          final String initStatus = existing?.status ?? slotStatusOverrides[sNum] ?? attendanceStatus.value;
          final String initNote = existing?.note ?? prevNotes[sNum] ?? '';

          slotStatusOverrides[sNum] = initStatus;
          slotNoteControllers[sNum] = TextEditingController(text: initNote);

          builtSlots.add(
            PermissionSlotDetail(
              slotNumber: sNum,
              status: initStatus,
              note: initNote,
              subjectId: slot.subjectId,
              subjectName: _subjectNameMap[slot.subjectId] ?? '-',
              teacherId: slot.teacherId,
              teacherName: _teacherNameMap[slot.teacherId] ?? '-',
              timeRange: timeRangeStr,
            ),
          );
        }
      }

      if (builtSlots.isEmpty) {
        int maxSlots = 8;
        DayConfig? refConfig;
        for (final c in _dayConfigs) {
          if (c.isActive && c.slots > maxSlots) {
            maxSlots = c.slots;
          }
          if (c.isActive && refConfig == null) {
            refConfig = c;
          }
        }
        refConfig?.ensureTimeRanges();

        for (int sNum = 1; sNum <= maxSlots; sNum++) {
          final String sKey = sNum.toString();
          String timeRangeStr = '';
          if (refConfig != null && sNum - 1 >= 0 && sNum - 1 < refConfig.timeRanges.length) {
            timeRangeStr = refConfig.timeRanges[sNum - 1].format(context);
          }

          final existing = existingSlotDetails?[sKey];
          final String initStatus = existing?.status ?? slotStatusOverrides[sNum] ?? attendanceStatus.value;
          final String initNote = existing?.note ?? prevNotes[sNum] ?? '';

          slotStatusOverrides[sNum] = initStatus;
          slotNoteControllers[sNum] = TextEditingController(text: initNote);

          builtSlots.add(
            PermissionSlotDetail(
              slotNumber: sNum,
              status: initStatus,
              note: initNote,
              subjectName: 'Jam Ke-$sNum',
              timeRange: timeRangeStr.isNotEmpty ? timeRangeStr : null,
            ),
          );
        }
      }

      availableClassSlots.assignAll(builtSlots);

      if (existingSlotNumbers != null) {
        selectedSlotNumbers
          ..clear()
          ..addAll(existingSlotNumbers);
      }
    } catch (e) {
      debugPrint("Gagal memuat slot jadwal kelas: $e");
    } finally {
      isLoadingSlots.value = false;
    }
  }

  // ===========================================================================
  // 3. SUBMIT PERMISSION / SPECIAL HANDLING
  // ===========================================================================

  Future<void> submitPermission(BuildContext sheetContext) async {
    errorMessage.value = '';

    if (selectedClass.value == null || selectedStudent.value == null) {
      errorMessage.value = "Pilih Kelas dan Siswa terlebih dahulu.";
      return;
    }
    if (selectedDateRange.value == null) {
      errorMessage.value = "Pilih tanggal pelaksanaan.";
      return;
    }
    if (!isFullDay.value && selectedSlotNumbers.isEmpty) {
      errorMessage.value = "Pilih minimal 1 Jam Pelajaran.";
      return;
    }
    if (notesController.text.trim().isEmpty) {
      errorMessage.value = AppHelper.translate("permission_reason_required");
      return;
    }

    isSubmitting.value = true;
    try {
      final student = selectedStudent.value!;
      final admin = userController.userData.value;
      final String currentSchoolId = dbRefs.schoolId.value ?? 'unknown_school';

      final DateTime startDate = selectedDateRange.value!.start;
      final DateTime endDate = selectedDateRange.value!.end;
      final bool multiDay = isMultiDayRange;

      final List<Future<void>> uploadFutures = [];

      if (attachmentFile.value != null) {
        uploadFutures.add(() async {
          final Uint8List originalBytes = await attachmentFile.value!.readAsBytes();
          final Uint8List? compressedAttachment = await FlutterImageCompress.compressWithList(
            originalBytes,
            minWidth: 1024,
            minHeight: 1024,
            quality: 80,
            format: CompressFormat.jpeg,
          );
          final Uint8List finalAttachmentBytes = compressedAttachment ?? originalBytes;
          final String fileName = '${DateTime.now().millisecondsSinceEpoch}_attachment.jpg';
          final String attachmentPath = '$currentSchoolId/student_permissions/attachments/$fileName';

          final uploadTask = await StorageService.uploadBytes(
            path: attachmentPath,
            bytes: finalAttachmentBytes,
            contentType: 'image/jpeg',
          );
          if (uploadTask != null) {
            attachmentUrl.value = await uploadTask.ref.getDownloadURL();
          }
        }());
      }

      if (signatureController.isNotEmpty) {
        uploadFutures.add(() async {
          final signaturePngBytes = await signatureController.toPngBytes();
          if (signaturePngBytes != null) {
            final Uint8List? compressedSignature = await FlutterImageCompress.compressWithList(
              signaturePngBytes,
              quality: 90,
              format: CompressFormat.jpeg,
            );
            if (compressedSignature != null) {
              final String signatureFileName = 'signature_${DateTime.now().millisecondsSinceEpoch}.jpg';
              final String signaturePath = 'school/$currentSchoolId/student_permissions/signatures/$signatureFileName';

              final signatureTask = await StorageService.uploadBytes(
                path: signaturePath,
                bytes: compressedSignature,
                contentType: 'image/jpeg',
              );
              if (signatureTask != null) {
                signatureUrl.value = await signatureTask.ref.getDownloadURL();
              }
            }
          }
        }());
      }

      if (uploadFutures.isNotEmpty) {
        await Future.wait(uploadFutures);
      }

      final List<int> sortedSlots = selectedSlotNumbers.toList()..sort();
      final Map<String, PermissionSlotDetail> compiledSlotDetails = {};

      if (!isFullDay.value) {
        for (final sNum in sortedSlots) {
          final meta = availableClassSlots.firstWhereOrNull((s) => s.slotNumber == sNum);
          final String slotStatus = slotStatusOverrides[sNum] ?? attendanceStatus.value;
          final String slotCustomNote = slotNoteControllers[sNum]?.text.trim() ?? '';
          final String effectiveNote = slotCustomNote.isNotEmpty ? slotCustomNote : notesController.text.trim();

          compiledSlotDetails[sNum.toString()] = PermissionSlotDetail(
            slotNumber: sNum,
            status: slotStatus,
            note: effectiveNote,
            subjectId: multiDay ? null : meta?.subjectId,
            subjectName: multiDay ? 'Jam Ke-$sNum' : meta?.subjectName,
            teacherId: multiDay ? null : meta?.teacherId,
            teacherName: multiDay ? null : meta?.teacherName,
            timeRange: meta?.timeRange,
          );
        }
      }

      final permissionData = StudentPermissionModel(
        studentId: student.userId!,
        studentName: student.name ?? 'Unknown',
        classroomId: selectedClass.value!.id!,
        className: selectedClass.value!.name ?? '-',
        permissionType: permissionType.value,
        attendanceStatus: attendanceStatus.value,
        reason: notesController.text.trim(),
        startDate: Timestamp.fromDate(startDate),
        endDate: Timestamp.fromDate(endDate),
        issuerId: admin?.id ?? 'sys',
        issuerName: admin?.name ?? AppHelper.translate("admin_counselor"),
        createdAt: Timestamp.now(),
        attachment: attachmentUrl.value,
        signature: signatureUrl.value,
        isFullDay: isFullDay.value,
        affectDailyStatus: isFullDay.value ? true : affectDailyStatus.value,
        slotNumbers: isFullDay.value ? const [] : sortedSlots,
        slotDetails: isFullDay.value ? const {} : compiledSlotDetails,
      );

      if (editingId.value != null) {
        final updateData = permissionData.toFirestore();
        updateData.remove('created_at');
        await dbRefs.studentPermissionRef.doc(editingId.value).update(updateData);
      } else {
        await dbRefs.studentPermissionRef.add(permissionData.toFirestore());
      }

      await fetchPermissions();
      resetForm();

      if (sheetContext.mounted) {
        Navigator.pop(sheetContext);
      }

      if (context.mounted) {
        AppSnackbar.success(context, "Data perizinan berhasil disimpan!");
      }
    } catch (e) {
      debugPrint("Error submit permission: $e");
      errorMessage.value = AppHelper.translate("failed_to_save_data_try_again");
    } finally {
      isSubmitting.value = false;
    }
  }
}
