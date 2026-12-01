import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_recap_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/permission/student_menstruation_cycle_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Controller khusus untuk Halaman Daftar Perizinan Siswa & Statistik Perizinan Kegiatan
/// (`CustomAttendancePermissionListScreen`).
///
/// Memisahkan daftar perizinan & statistik dari halaman Form dan halaman Recap agar tampilan
/// lebih bersih, fokus, dan nyaman di perangkat mobile maupun desktop.
/// Mendukung:
/// - Parameter kompatibel ganda (`session` maupun `initialSession`) agar dapat dipanggil dari
///   `CustomAttendanceFormScreen`, `CustomAttendanceRecapScreen`, maupun `CustomAttendancePermissionFormScreen`
/// - Filter Sesi Kegiatan, Kelas (`Semua Kelas` atau per kelas), Tanggal (`Aktif pada Tanggal` atau `Semua Tanggal`)
/// - Filter berdasarkan **Status Kehadiran** (`all`, `permission`, `sick`, `present`, `absent`)
/// - Filter berdasarkan **Alasan** (`all`, `menstruation`, `dispensation`, `permission`, `sick`, `other`)
/// - Evaluasi dampak **Poin Siswa & Perlindungan Streak** (`CustomAttendancePointConfig`) pada setiap kartu izin
/// - Statistik lengkap berdasarkan Status Kehadiran, Kategori Alasan, serta Sumber Izin
///   (Izin Kegiatan vs Izin Sekolah Sehari Penuh `isFullDay == true`)
/// - Aksi Akhiri Masa Izin Hari Ini (misal siswi sudah suci), Edit Izin, dan Hapus Izin beserta sinkronisasi ke Rekap & Poin.
class CustomAttendancePermissionListController extends GetxController {
  final BuildContext context;
  final CustomAttendanceSessionModel? session;
  final CustomAttendanceSessionModel? initialSession;
  final String? initialClassId;
  final DateTime? initialDate;

  CustomAttendancePermissionListController({
    required this.context,
    this.session,
    this.initialSession,
    this.initialClassId,
    this.initialDate,
  });

  /// Mengambil sesi awal baik yang dikirim melalui parameter `session` maupun `initialSession`
  CustomAttendanceSessionModel? get effectiveInitialSession => session ?? initialSession;

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  final isLoading = true.obs;
  final isFetchingPermissions = false.obs;
  final isActionProcessing = false.obs;

  final selectedDate = DateTime.now().obs;
  final selectedDateRange = Rxn<drp.DateRange>();

  /// `true` = Hanya tampilkan izin yang aktif pada `selectedDate`
  /// `false` = Tampilkan seluruh riwayat izin pada sesi kegiatan terpilih
  final onlyActiveOnDate = true.obs;

  /// Tab sumber izin: `0` = Izin Kegiatan (`custom_attendances/{sessionId}/permissions`), `1` = Izin Sekolah Sehari Penuh (`student_permissions`)
  final activeSourceTab = 0.obs;

  /// Filter Status Kehadiran: `'all'` | `'permission'` | `'sick'` | `'present'` | `'absent'`
  final selectedStatusFilter = 'all'.obs;

  /// Filter Kategori Alasan: `'all'` | `'menstruation'` | `'dispensation'` | `'permission'` | `'sick'` | `'other'`
  final selectedReasonFilter = 'all'.obs;

  final searchQuery = ''.obs;
  final searchController = TextEditingController();

  final allSessions = RxList<CustomAttendanceSessionModel>([]);
  final selectedSession = Rxn<CustomAttendanceSessionModel>();

  final allClasses = <ClassroomModel>[];
  final availableClasses = RxList<ClassroomModel>([]);
  final selectedClass = Rxn<ClassroomModel>(); // null = Semua Kelas

  final studentNameById = <String, String>{};
  final studentClassById = <String, String>{};

  final allSessionPermissions = RxList<CustomAttendancePermissionModel>([]);
  final activeSchoolFullDayPermissions = RxList<StudentPermissionModel>([]);
  final studentMenstruationCyclesMap = <String, StudentMenstruationCycleModel>{}.obs;

  /// Apakah ada perubahan data (tambah/edit/hapus) untuk memberi sinyal refresh saat kembali ke layar sebelumnya
  bool hasMutatedData = false;

  String? get _currentUserId => userController.userData.value?.id;
  String? get _currentUserRole => userController.userData.value?.role;

  bool get canManageCurrentSession {
    final s = selectedSession.value;
    if (s == null) return false;
    return s.canUserActAsOfficer(_currentUserId, _currentUserRole) || s.canUserOverrideOrRecap(_currentUserId, _currentUserRole);
  }

  bool get isMenstruationEnabledForSession {
    final s = selectedSession.value;
    if (s == null) return true;
    return s.enableMenstruationPermit || s.category == 'prayer';
  }

  bool get isPointSystemEnabledForSession {
    final globalEnabled = settingController.schoolSetting.value?.pointPolicyConfig.enableStudentPointSystem ?? true;
    final sessionEnabled = selectedSession.value?.pointConfig.enablePoints ?? true;
    return globalEnabled && sessionEnabled;
  }

  String _formatPointNum(double val) {
    if (val == val.roundToDouble()) {
      return val.toInt().toString();
    }
    return val.toStringAsFixed(1);
  }

  /// Mengevaluasi dampak poin & perlindungan streak untuk kartu Izin Kegiatan (`CustomAttendancePermissionModel`)
  ({
    bool isPointsEnabled,
    double pointDelta,
    bool isPositive,
    bool isNeutral,
    bool isStreakFrozen,
    String pointBadgeLabel,
    String? streakBadgeLabel,
  })
  evaluateCustomPermissionPointImpact(CustomAttendancePermissionModel perm) {
    final s = selectedSession.value;
    if (s == null || !isPointSystemEnabledForSession) {
      return (
        isPointsEnabled: false,
        pointDelta: 0.0,
        isPositive: false,
        isNeutral: true,
        isStreakFrozen: false,
        pointBadgeLabel: '',
        streakBadgeLabel: null,
      );
    }

    final cfg = s.pointConfig;
    final ptsUnit = AppHelper.translate('pts_short');
    double delta = 0.0;
    bool isPos = false;
    bool isNeut = true;

    switch (perm.attendanceStatus) {
      case 'present':
        if (cfg.enableRewardPoints && cfg.onTimePresentRewardPoint > 0) {
          delta = cfg.onTimePresentRewardPoint;
          isPos = true;
          isNeut = false;
        }
        break;
      case 'sick':
        if (cfg.sickPoint > 0) {
          delta = cfg.sickPoint;
          isPos = false;
          isNeut = false;
        }
        break;
      case 'absent':
        if (cfg.absentPoint > 0) {
          delta = cfg.absentPoint;
          isPos = false;
          isNeut = false;
        }
        break;
      case 'permission':
      default:
        if (cfg.permissionPoint > 0) {
          delta = cfg.permissionPoint;
          isPos = false;
          isNeut = false;
        }
        break;
    }

    final String pointLabel = isNeut
        ? '0 $ptsUnit'
        : isPos
        ? '+${_formatPointNum(delta)} $ptsUnit'
        : '-${_formatPointNum(delta)} $ptsUnit';

    final bool streakFrozen = cfg.enableStreakReward && cfg.freezeStreakOnMenstruationAndDispensation && (perm.isMenstruation || perm.isDispensation) && perm.attendanceStatus != 'absent';

    return (
      isPointsEnabled: true,
      pointDelta: delta,
      isPositive: isPos,
      isNeutral: isNeut,
      isStreakFrozen: streakFrozen,
      pointBadgeLabel: pointLabel,
      streakBadgeLabel: streakFrozen ? AppHelper.translate('streak_protected_freeze_badge') : null,
    );
  }

  /// Mengevaluasi dampak poin & pembebasan penalti membolos untuk Izin Sekolah Sehari Penuh (`StudentPermissionModel`)
  ({
    bool isPointsEnabled,
    double pointDelta,
    bool isNeutral,
    bool isExemptFromSkipPenalty,
    String pointBadgeLabel,
    String? exemptBadgeLabel,
  })
  evaluateSchoolPermissionPointImpact(StudentPermissionModel perm) {
    final s = selectedSession.value;
    if (s == null || !isPointSystemEnabledForSession) {
      return (
        isPointsEnabled: false,
        pointDelta: 0.0,
        isNeutral: true,
        isExemptFromSkipPenalty: false,
        pointBadgeLabel: '',
        exemptBadgeLabel: null,
      );
    }

    final cfg = s.pointConfig;
    final ptsUnit = AppHelper.translate('pts_short');
    double delta = 0.0;

    if (perm.attendanceStatus == 'sick') {
      delta = cfg.sickPoint;
    } else if (perm.attendanceStatus == 'permission') {
      delta = cfg.permissionPoint;
    } else if (cfg.exemptIfAbsentFullDayInDaily) {
      delta = cfg.absentFullDayCustomPoint;
    } else {
      delta = cfg.absentPoint;
    }

    final bool isNeut = delta <= 0;
    final String pointLabel = isNeut ? '0 $ptsUnit' : '-${_formatPointNum(delta)} $ptsUnit';

    return (
      isPointsEnabled: true,
      pointDelta: delta,
      isNeutral: isNeut,
      isExemptFromSkipPenalty: cfg.exemptIfAbsentFullDayInDaily,
      pointBadgeLabel: pointLabel,
      exemptBadgeLabel: cfg.exemptIfAbsentFullDayInDaily ? AppHelper.translate('exempt_skip_penalty_badge') : null,
    );
  }

  void _logError(String label, Object error, [StackTrace? stackTrace]) {
    final errStr = error.toString();
    final urlMatch = RegExp(r'https://console\.firebase\.google\.com[^\s\]]+').firstMatch(errStr);
    debugPrint(
      "================================================================================\n"
      "🔥 [CUSTOM PERMISSION LIST ERROR] -> $label\n"
      "Pesan Error: $errStr\n"
      "${urlMatch != null ? '👉 KLIK LINK INDEX FIRESTORE: ${urlMatch.group(0)}\n' : ''}"
      "================================================================================",
      wrapWidth: 2048,
    );
    if (stackTrace != null) {
      debugPrintStack(
        label: "StackTrace [$label]",
        stackTrace: stackTrace,
        maxFrames: 10,
      );
    }
  }

  @override
  void onInit() {
    super.onInit();
    if (initialDate != null) {
      selectedDate.value = DateTime(
        initialDate!.year,
        initialDate!.month,
        initialDate!.day,
      );
    }
    fetchInitialData();
  }

  @override
  void onClose() {
    super.onClose();
  }

  Future<void> fetchInitialData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchClasses(),
        _fetchSessions(),
        _fetchActiveStudentsMap(),
      ]);
      _refreshAvailableClassesForSession();

      if (initialClassId != null && initialClassId!.isNotEmpty) {
        selectedClass.value = availableClasses.firstWhereOrNull(
          (c) => c.id == initialClassId,
        );
      }

      await fetchPermissionsData();
    } catch (e, st) {
      _logError('fetchInitialData', e, st);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchClasses() async {
    try {
      final classrooms = await AcademyService.getClassroom();
      classrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      allClasses
        ..clear()
        ..addAll(classrooms);
      availableClasses.assignAll(classrooms);
    } catch (e, st) {
      _logError('_fetchClasses', e, st);
    }
  }

  Future<void> _fetchSessions() async {
    try {
      final snap = await dbRefs.customAttendancesRef.get();
      final List<CustomAttendanceSessionModel> list = [];

      for (final doc in snap.docs) {
        final s = CustomAttendanceSessionModel.fromFirestore(doc);
        if (s.isClosed) continue;
        if (s.targetParticipants == 'teacher') continue;
        if (s.canUserActAsOfficer(_currentUserId, _currentUserRole) || s.canUserOverrideOrRecap(_currentUserId, _currentUserRole)) {
          list.add(s);
        }
      }

      list.sort((a, b) => b.date.compareTo(a.date));

      final initSess = effectiveInitialSession;
      if (initSess != null) {
        final existingIdx = list.indexWhere((s) => s.id == initSess.id);
        if (existingIdx >= 0) {
          selectedSession.value = list[existingIdx];
        } else {
          // Pastikan objek initSess masuk ke daftar agar DropdownButton tidak mengalami error assertion
          list.insert(0, initSess);
          selectedSession.value = initSess;
        }
      } else if (selectedSession.value == null && list.isNotEmpty) {
        selectedSession.value = list.first;
      }

      allSessions.assignAll(list);
    } catch (e, st) {
      _logError('_fetchSessions', e, st);
    }
  }

  Future<void> _fetchActiveStudentsMap() async {
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final snap = runningYear.isNotEmpty ? await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get() : await dbRefs.studentAdmissionRef.where('admission_status', isEqualTo: 'active').get();

      studentNameById.clear();
      studentClassById.clear();
      for (final doc in snap.docs) {
        final st = StudentAdmissionModel.fromFirestore(doc);
        final uid = (st.userId ?? '').trim();
        if (uid.isNotEmpty) {
          studentNameById[uid] = st.name ?? AppHelper.translate('student');
          studentClassById[uid] = st.className ?? '-';
        }
      }
    } catch (e, st) {
      _logError('_fetchActiveStudentsMap', e, st);
    }
  }

  void _refreshAvailableClassesForSession() {
    final s = selectedSession.value;
    if (s != null && s.targetParticipants == 'selected_groups' && s.targetGroupIds != null && s.targetGroupIds!.isNotEmpty) {
      final targeted = allClasses.where((c) => s.targetGroupIds!.contains(c.id)).toList();
      availableClasses.assignAll(targeted.isNotEmpty ? targeted : allClasses);
    } else {
      availableClasses.assignAll(allClasses);
    }

    if (selectedClass.value != null && !availableClasses.any((c) => c.id == selectedClass.value?.id)) {
      selectedClass.value = null;
    }
  }

  Future<void> changeSession(CustomAttendanceSessionModel newSession) async {
    selectedSession.value = newSession;
    _refreshAvailableClassesForSession();
    await fetchPermissionsData();
  }

  Future<void> changeClass(ClassroomModel? cls) async {
    selectedClass.value = cls;
    await fetchPermissionsData();
  }

  Future<void> changeDate(DateTime picked) async {
    final dOnly = DateTime(picked.year, picked.month, picked.day);
    selectedDate.value = dOnly;
    selectedDateRange.value = drp.DateRange(dOnly, dOnly);
    onlyActiveOnDate.value = true;
    await fetchPermissionsData();
  }

  Future<void> changeDateRange(drp.DateRange pickedRange) async {
    final sOnly = DateTime(
      pickedRange.start.year,
      pickedRange.start.month,
      pickedRange.start.day,
    );
    final eOnly = DateTime(
      pickedRange.end.year,
      pickedRange.end.month,
      pickedRange.end.day,
    );
    selectedDate.value = sOnly;
    selectedDateRange.value = drp.DateRange(sOnly, eOnly);
    onlyActiveOnDate.value = true;
    await fetchPermissionsData();
  }

  Future<void> toggleDateScope(bool activeOnDateOnly) async {
    onlyActiveOnDate.value = activeOnDateOnly;
    if (!activeOnDateOnly) {
      selectedDateRange.value = null;
    } else if (selectedDateRange.value == null) {
      final d = selectedDate.value;
      selectedDateRange.value = drp.DateRange(d, d);
    }
    await fetchPermissionsData();
  }

  bool _customPermOverlapsActiveRange(CustomAttendancePermissionModel perm) {
    final range = selectedDateRange.value;
    if (range == null) {
      return perm.appliesToDate(selectedDate.value);
    }
    final pStart = perm.startDate.toDate();
    final pEnd = perm.endDate.toDate();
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

  bool _schoolPermOverlapsActiveRange(StudentPermissionModel perm) {
    final range = selectedDateRange.value;
    if (range == null) {
      return perm.appliesToDate(selectedDate.value);
    }
    final pStart = perm.startDate.toDate();
    final pEnd = perm.endDate.toDate();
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

  /// Mengambil daftar izin kegiatan dari subcollection `custom_attendances/{sessionId}/permissions`
  /// dan izin sekolah seharian penuh (`student_permissions` dengan `isFullDay == true`)
  Future<void> fetchPermissionsData() async {
    final s = selectedSession.value;
    if (s == null) {
      allSessionPermissions.clear();
      activeSchoolFullDayPermissions.clear();
      return;
    }

    isFetchingPermissions.value = true;
    try {
      final targetDate = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
      );
      final startOfDay = Timestamp.fromDate(targetDate);
      final clsId = selectedClass.value?.id;

      final permCol = s.getPermissionsCollection(dbRefs);

      Future<QuerySnapshot> queryCustomPerms() async {
        if (onlyActiveOnDate.value) {
          if (clsId != null && clsId.isNotEmpty) {
            try {
              return await permCol.where('classroom_id', isEqualTo: clsId).where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
            } catch (e, st) {
              _logError(
                'Query Custom Permissions (classroom_id + end_date) butuh Composite Index',
                e,
                st,
              );
              return await permCol.where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
            }
          }
          return await permCol.where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
        } else {
          if (clsId != null && clsId.isNotEmpty) {
            return await permCol.where('classroom_id', isEqualTo: clsId).get();
          }
          return await permCol.get();
        }
      }

      Future<QuerySnapshot> querySchoolFullDayPerms() async {
        if (clsId != null && clsId.isNotEmpty) {
          try {
            return await dbRefs.studentPermissionRef.where('classroom_id', isEqualTo: clsId).where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
          } catch (e, st) {
            _logError(
              'Query School Permissions (classroom_id + end_date) butuh Composite Index',
              e,
              st,
            );
            return await dbRefs.studentPermissionRef.where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
          }
        }
        return await dbRefs.studentPermissionRef.where('end_date', isGreaterThanOrEqualTo: startOfDay).get();
      }

      final results = await Future.wait([
        queryCustomPerms(),
        querySchoolFullDayPerms(),
      ]);

      final customSnap = results[0];
      final schoolSnap = results[1];

      final List<CustomAttendancePermissionModel> customList = [];
      for (final doc in customSnap.docs) {
        final perm = CustomAttendancePermissionModel.fromFirestore(doc);
        if (!perm.isActive) continue;
        if (clsId != null && clsId.isNotEmpty && perm.classroomId != clsId) {
          continue;
        }
        if (onlyActiveOnDate.value && !_customPermOverlapsActiveRange(perm)) {
          continue;
        }
        customList.add(perm);
      }
      customList.sort((a, b) {
        final cmpDate = b.startDate.compareTo(a.startDate);
        if (cmpDate != 0) return cmpDate;
        return a.studentName.compareTo(b.studentName);
      });
      allSessionPermissions.assignAll(customList);

      // Hanya deteksi izin sekolah yang seharian penuh (`perm.isFullDay == true`)
      final List<StudentPermissionModel> schoolList = [];
      for (final doc in schoolSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        if (!perm.isFullDay) continue;
        if (clsId != null && clsId.isNotEmpty && perm.classroomId != clsId) {
          continue;
        }
        if (onlyActiveOnDate.value && !_schoolPermOverlapsActiveRange(perm)) {
          continue;
        }
        schoolList.add(perm);
      }
      schoolList.sort((a, b) => b.startDate.compareTo(a.startDate));
      activeSchoolFullDayPermissions.assignAll(schoolList);
    } catch (e, st) {
      _logError('fetchPermissionsData', e, st);
    } finally {
      isFetchingPermissions.value = false;
    }
  }

  /// Daftar izin kegiatan yang telah difilter berdasarkan Status, Alasan, dan Pencarian
  List<CustomAttendancePermissionModel> get filteredCustomPermissions {
    final statusF = selectedStatusFilter.value;
    final reasonF = selectedReasonFilter.value;
    final q = searchQuery.value.trim().toLowerCase();

    return allSessionPermissions.where((p) {
      if (statusF != 'all' && p.attendanceStatus != statusF) {
        return false;
      }
      if (reasonF != 'all' && p.permissionType != reasonF) {
        return false;
      }
      if (q.isNotEmpty) {
        final matchName = p.studentName.toLowerCase().contains(q);
        final matchClass = p.className.toLowerCase().contains(q);
        final matchReason = p.reason.toLowerCase().contains(q) || p.permissionTypeLabel.toLowerCase().contains(q);
        if (!matchName && !matchClass && !matchReason) return false;
      }
      return true;
    }).toList();
  }

  /// Daftar izin sekolah seharian penuh yang telah difilter berdasarkan Status dan Pencarian
  List<StudentPermissionModel> get filteredSchoolPermissions {
    final statusF = selectedStatusFilter.value;
    final q = searchQuery.value.trim().toLowerCase();

    return activeSchoolFullDayPermissions.where((p) {
      if (statusF != 'all' && p.attendanceStatus != statusF) {
        return false;
      }
      if (q.isNotEmpty) {
        final stName = resolveStudentName(p.studentId).toLowerCase();
        final stClass = resolveStudentClass(p.studentId, p.classroomId).toLowerCase();
        final matchReason = p.reason.toLowerCase().contains(q);
        if (!stName.contains(q) && !stClass.contains(q) && !matchReason) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  String resolveStudentName(String studentId) {
    return studentNameById[studentId.trim()] ?? studentId;
  }

  String resolveStudentClass(String studentId, String? classroomId) {
    final fromStudent = studentClassById[studentId.trim()];
    if (fromStudent != null && fromStudent.isNotEmpty && fromStudent != '-') {
      return fromStudent;
    }
    if (classroomId != null && classroomId.isNotEmpty) {
      final cls = allClasses.firstWhereOrNull((c) => c.id == classroomId);
      if (cls?.name != null) return cls!.name!;
    }
    return '-';
  }

  /// Statistik lengkap Perizinan Siswa (berdasarkan Status Kehadiran, Kategori Alasan, & Sumber Izin)
  ({
    int totalCombined,
    int customCount,
    int schoolFullDayCount,
    int statusPermissionCount,
    int statusSickCount,
    int statusPresentCount,
    int statusAbsentCount,
    int reasonMenstruationCount,
    int reasonDispensationCount,
    int reasonActivityPermitCount,
    int reasonSickCount,
    int streakProtectedCount,
  })
  get permissionStatistics {
    int statusPermission = 0;
    int statusSick = 0;
    int statusPresent = 0;
    int statusAbsent = 0;

    int reasonMenstruation = 0;
    int reasonDispensation = 0;
    int reasonPermit = 0;
    int reasonSick = 0;
    int streakProtected = 0;

    final s = selectedSession.value;
    final freezeEnabled = s != null && s.pointConfig.enableStreakReward && s.pointConfig.freezeStreakOnMenstruationAndDispensation;

    for (final p in allSessionPermissions) {
      switch (p.attendanceStatus) {
        case 'present':
          statusPresent++;
          break;
        case 'sick':
          statusSick++;
          break;
        case 'absent':
          statusAbsent++;
          break;
        case 'permission':
        default:
          statusPermission++;
          break;
      }

      if (p.isMenstruation) {
        reasonMenstruation++;
        if (freezeEnabled && p.attendanceStatus != 'absent') {
          streakProtected++;
        }
      } else if (p.isDispensation) {
        reasonDispensation++;
        if (freezeEnabled && p.attendanceStatus != 'absent') {
          streakProtected++;
        }
      } else if (p.permissionType == 'sick') {
        reasonSick++;
      } else {
        reasonPermit++;
      }
    }

    for (final sp in activeSchoolFullDayPermissions) {
      if (sp.attendanceStatus == 'sick') {
        statusSick++;
        reasonSick++;
      } else {
        statusPermission++;
        reasonPermit++;
      }
    }

    return (
      totalCombined: allSessionPermissions.length + activeSchoolFullDayPermissions.length,
      customCount: allSessionPermissions.length,
      schoolFullDayCount: activeSchoolFullDayPermissions.length,
      statusPermissionCount: statusPermission,
      statusSickCount: statusSick,
      statusPresentCount: statusPresent,
      statusAbsentCount: statusAbsent,
      reasonMenstruationCount: reasonMenstruation,
      reasonDispensationCount: reasonDispensation,
      reasonActivityPermitCount: reasonPermit,
      reasonSickCount: reasonSick,
      streakProtectedCount: streakProtected,
    );
  }

  /// Mengambil atau membangun profil siklus menstruasi untuk siswi [perm]
  StudentMenstruationCycleModel getOrBuildCycleForPermission(
    CustomAttendancePermissionModel perm,
  ) {
    final uid = perm.studentId.trim();
    final existing = studentMenstruationCyclesMap[uid];
    if (existing != null) return existing;

    final studentPerms = allSessionPermissions.where((p) => p.studentId.trim() == uid && p.isMenstruation).toList();
    var model = StudentMenstruationCycleModel(
      studentId: uid,
      studentName: perm.studentName,
      classroomId: perm.classroomId,
      className: perm.className,
    );
    for (final sp in studentPerms) {
      model = model.upsertPeriodLog(
        MenstruationPeriodLog(
          id: sp.id,
          startDate: sp.startDate,
          endDate: sp.endDate,
          plannedDays: sp.totalDurationDays,
          actualDays: sp.totalDurationDays,
          endedEarly: sp.endedEarlyAt != null,
          sessionId: sp.sessionId,
          sessionTitle: sp.sessionTitle,
          recordedBy: sp.issuerName,
          notes: sp.reason,
        ),
      );
    }
    return model;
  }

  Future<void> _syncUpdatedMenstruationPermissionToCycleDoc(
    CustomAttendancePermissionModel updatedPerm, {
    required bool endedEarly,
  }) async {
    if (!updatedPerm.isMenstruation) return;
    final uid = updatedPerm.studentId.trim();
    if (uid.isEmpty) return;
    try {
      final docRef = dbRefs.studentMenstruationCycleDocRef(uid);
      final snap = await docRef.get();
      StudentMenstruationCycleModel cycle = snap.exists
          ? StudentMenstruationCycleModel.fromFirestore(snap)
          : StudentMenstruationCycleModel(
              studentId: uid,
              studentName: updatedPerm.studentName,
              classroomId: updatedPerm.classroomId,
              className: updatedPerm.className,
            );

      cycle = cycle.upsertPeriodLog(
        MenstruationPeriodLog(
          id: updatedPerm.id,
          startDate: updatedPerm.startDate,
          endDate: updatedPerm.endDate,
          plannedDays: updatedPerm.totalDurationDays,
          actualDays: updatedPerm.totalDurationDays,
          endedEarly: endedEarly,
          sessionId: updatedPerm.sessionId,
          sessionTitle: updatedPerm.sessionTitle,
          recordedBy: updatedPerm.issuerName,
          notes: updatedPerm.reason,
        ),
        updatedStudentName: updatedPerm.studentName,
        updatedClassroomId: updatedPerm.classroomId,
        updatedClassName: updatedPerm.className,
      );

      await docRef.set(cycle.toFirestore(), SetOptions(merge: true));
      studentMenstruationCyclesMap[uid] = cycle;
      studentMenstruationCyclesMap.refresh();
    } catch (e) {
      debugPrint('Error syncing updated menstruation cycle ($uid): $e');
    }
  }

  /// Menambah atau mengubah durasi hari izin kegiatan (`+1`, `+2`, `-1` hari, atau pilih tanggal selesai baru)
  Future<void> adjustPermissionDuration(
    CustomAttendancePermissionModel perm,
    DateTime newEndDate,
  ) async {
    final s = selectedSession.value;
    if (s == null) return;

    if (!canManageCurrentSession) {
      AppSnackbar.error(
        context,
        AppHelper.translate('not_authorized_officer_modify_recap'),
      );
      return;
    }

    isActionProcessing.value = true;
    try {
      final startDt = perm.startDate.toDate();
      final startOnly = DateTime(startDt.year, startDt.month, startDt.day);
      final targetOnly = DateTime(newEndDate.year, newEndDate.month, newEndDate.day);
      final DateTime clampedEnd = targetOnly.isBefore(startOnly) ? startOnly : targetOnly;

      final updatedPerm = perm.copyWith(
        endDate: Timestamp.fromDate(
          DateTime(clampedEnd.year, clampedEnd.month, clampedEnd.day, 23, 59, 59),
        ),
        updatedAt: Timestamp.now(),
      );

      final docRef = s.getPermissionsCollection(dbRefs).doc(perm.id);
      await docRef.set(
        updatedPerm.toFirestore(exceptNull: true),
        SetOptions(merge: true),
      );
      await _syncUpdatedMenstruationPermissionToCycleDoc(
        updatedPerm,
        endedEarly: updatedPerm.endedEarlyAt != null,
      );

      hasMutatedData = true;
      await fetchPermissionsData();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('permission_duration_updated_success'),
        );
      }
    } catch (e, st) {
      _logError('adjustPermissionDuration', e, st);
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_update_permission')}: $e",
        );
      }
    } finally {
      isActionProcessing.value = false;
    }
  }

  /// Mengakhiri izin multi-hari lebih awal (misal siswi izin haid 7 hari tetapi hari ke-5 sudah suci) atau menghapus izin
  Future<void> endOrDeletePermission(
    CustomAttendancePermissionModel perm, {
    bool endEarlyToday = false,
  }) async {
    final s = selectedSession.value;
    if (s == null) return;

    if (!canManageCurrentSession) {
      AppSnackbar.error(
        context,
        AppHelper.translate('not_authorized_officer_modify_recap'),
      );
      return;
    }

    isActionProcessing.value = true;
    try {
      final docRef = s.getPermissionsCollection(dbRefs).doc(perm.id);
      final targetDate = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
      );
      final startOnly = DateTime(
        perm.startDate.toDate().year,
        perm.startDate.toDate().month,
        perm.startDate.toDate().day,
      );

      final nowOnly = DateTime(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
      );
      final DateTime effectiveCutDate = onlyActiveOnDate.value ? targetDate : nowOnly;

      if (endEarlyToday) {
        final DateTime newLastPermitDay = effectiveCutDate.isAfter(startOnly) ? effectiveCutDate.subtract(const Duration(days: 1)) : startOnly;
        final newEndTs = Timestamp.fromDate(
          DateTime(
            newLastPermitDay.year,
            newLastPermitDay.month,
            newLastPermitDay.day,
            23,
            59,
            59,
          ),
        );
        final updatedPerm = perm.copyWith(
          endDate: newEndTs,
          endedEarlyAt: Timestamp.now(),
          updatedAt: Timestamp.now(),
        );
        await docRef.set(
          updatedPerm.toFirestore(exceptNull: true),
          SetOptions(merge: true),
        );
        await _syncUpdatedMenstruationPermissionToCycleDoc(
          updatedPerm,
          endedEarly: true,
        );
      } else {
        await docRef.delete();
      }

      hasMutatedData = true;
      await _revertStudentRecapStatusOnDateIfNeeded(s, perm, targetDate);
      await fetchPermissionsData();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          endEarlyToday
              ? AppHelper.translate(
                  'permission_ended_today_for_student',
                  args: [perm.studentName],
                )
              : AppHelper.translate(
                  'permission_deleted_for_student',
                  args: [perm.studentName],
                ),
        );
      }
    } catch (e, st) {
      _logError('endOrDeletePermission', e, st);
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_update_permission')}: $e",
        );
      }
    } finally {
      isActionProcessing.value = false;
    }
  }

  Future<void> _revertStudentRecapStatusOnDateIfNeeded(
    CustomAttendanceSessionModel session,
    CustomAttendancePermissionModel perm,
    DateTime targetDate,
  ) async {
    try {
      if (perm.classroomId.trim().isEmpty) return;
      final dateKey = DateFormat('dd-MM-yyyy').format(targetDate);
      final recapRef = session.getRecapsCollection(dbRefs, dateKey).doc(perm.classroomId);
      final recapSnap = await recapRef.get();
      if (!recapSnap.exists) return;

      final recap = CustomAttendanceRecapModel.fromFirestore(recapSnap);
      if (recap.isFinalized) return;
      if (!recap.attendanceData.containsKey(perm.studentId)) return;

      final updatedData = Map<String, CustomAttendanceStudentDetail>.from(
        recap.attendanceData,
      );
      final oldDetail = updatedData[perm.studentId]!;
      if (oldDetail.permissionId != perm.id && oldDetail.permissionSource != 'custom') {
        return;
      }

      final fallbackStatus = oldDetail.checkIn.time != null ? (oldDetail.checkIn.status != 'none' ? oldDetail.checkIn.status : 'present') : 'absent';

      updatedData[perm.studentId] = oldDetail.copyWith(
        finalStatus: fallbackStatus,
        clearNotes: true,
        clearPermissionMeta: true,
        isManualOverride: false,
        clearEditor: true,
      );

      // Bersihkan pula dokumen poin kegiatan untuk tanggal tersebut jika sebelumnya berasal dari izin ini
      final pointDocId = StudentPointModel.buildCustomDocId(
        session.id,
        dateKey,
        perm.studentId,
      );
      await dbRefs.studentPointsRef.doc(pointDocId).delete().catchError((_) {});

      int present = 0, late = 0, sick = 0, permit = 0, menstruation = 0, dispensation = 0, customPerm = 0, instPerm = 0, absent = 0, early = 0, lateAndEarly = 0;

      updatedData.forEach((_, detail) {
        if (detail.isMenstruation) menstruation++;
        if (detail.isDispensation) dispensation++;
        if (detail.hasCustomPermission) {
          customPerm++;
        } else if (detail.hasInstitutionPermission) {
          instPerm++;
        }

        switch (detail.finalStatus) {
          case 'present':
            present++;
            break;
          case 'late':
            late++;
            break;
          case 'sick':
            sick++;
            break;
          case 'permission':
            permit++;
            break;
          case 'absent':
            absent++;
            break;
          case 'early':
            early++;
            break;
          case 'late_and_early':
            late++;
            early++;
            lateAndEarly++;
            break;
        }
      });

      final updatedRecap = recap.copyWith(
        attendanceData: updatedData,
        presentCount: present,
        lateCount: late,
        sickCount: sick,
        permitCount: permit,
        menstruationCount: menstruation,
        dispensationCount: dispensation,
        customPermissionCount: customPerm,
        institutionPermissionCount: instPerm,
        absentCount: absent,
        earlyCount: early,
        lateAndEarlyCount: lateAndEarly,
      );

      await recapRef.set(updatedRecap.toFirestore(exceptNull: true));
    } catch (e, st) {
      _logError('_revertStudentRecapStatusOnDateIfNeeded', e, st);
    }
  }
}
