import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_permission_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_recap_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Controller khusus untuk Form Pembuatan, Edit, dan Manajemen Perizinan Custom Attendance
/// yang disimpan di subcollection:
/// `school/{schoolId}/custom_attendances/{sessionId}/permissions`
///
/// Mendukung:
/// - Input perizinan oleh Petugas Absen (`assignedOfficerIds`), Admin, maupun Kepala Sekolah (`principal`)
/// - Input untuk **1 siswa** maupun **Multi-Siswa sekaligus** (misal beberapa siswi izin haid bersamaan saat Sholat Dzuhur)
/// - Pilihan bentuk izin:
///   1. `menstruation` (Izin Haid / Halangan Ibadah)
///   2. `permission` (Izin Kegiatan)
///   3. `dispensation` (Dispensasi / Tugas Sekolah)
///   4. `sick` (Sakit)
/// - Statistik Perizinan & Statistik Bentuk Izin secara real-time
/// - Sinkronisasi otomatis ke dokumen Rekapitulasi (`CustomAttendanceRecapModel`) & koleksi `records`
class CustomAttendancePermissionFormController extends GetxController {
  final BuildContext context;
  final CustomAttendanceSessionModel? initialSession;
  final String? initialClassId;
  final DateTime? initialDate;
  final String? preselectedStudentId;
  final CustomAttendancePermissionModel? existingPermission;

  CustomAttendancePermissionFormController({
    required this.context,
    this.initialSession,
    this.initialClassId,
    this.initialDate,
    this.preselectedStudentId,
    this.existingPermission,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  bool get isEditMode => existingPermission != null;

  final isLoading = true.obs;
  final isFetchingStudents = false.obs;
  final isFetchingPermissions = false.obs;
  final isSaving = false.obs;

  // Sesi Custom Attendance
  final allSessions = RxList<CustomAttendanceSessionModel>([]);
  final selectedSession = Rxn<CustomAttendanceSessionModel>();

  // Kelas Peserta
  final allClasses = <ClassroomModel>[];
  final availableClasses = RxList<ClassroomModel>([]);
  final selectedClass = Rxn<ClassroomModel>();

  // Siswa di Kelas Terpilih (Mendukung Multi-Select saat Buat Baru & Single-Select saat Edit)
  final classStudents = RxList<StudentAdmissionModel>([]);
  final filteredStudents = RxList<StudentAdmissionModel>([]);
  final selectedStudentIds = <String>[].obs;
  final selectedStudentNamesMap = <String, String>{}.obs;
  final studentSearchController = TextEditingController();

  // Form Fields Perizinan
  // 'menstruation' | 'permission' | 'dispensation' | 'sick'
  final selectedPermissionType = 'menstruation'.obs;
  final startDate = DateTime.now().obs;
  final endDate = DateTime.now().obs;
  final reasonController = TextEditingController();

  // Daftar Perizinan yang sudah tercatat pada Sesi & Kelas terpilih
  final sessionPermissions = RxList<CustomAttendancePermissionModel>([]);
  // 'all' | 'active_today' | 'menstruation' | 'dispensation' | 'permission' | 'sick'
  final permissionFilterType = 'all'.obs;

  String? get _currentUserId => userController.userData.value?.id;
  String? get _currentUserRole => userController.userData.value?.role;
  String get _currentUserName => userController.userData.value?.name ?? AppHelper.translate('officer');

  bool get isPrayerOrMenstruationEnabled {
    final s = selectedSession.value;
    if (s == null) return true;
    return s.enableMenstruationPermit || s.category == 'prayer';
  }

  int get defaultMaxMenstruationDays => selectedSession.value?.defaultMenstruationDays ?? 7;

  int get selectedDurationDays {
    final s = DateTime(startDate.value.year, startDate.value.month, startDate.value.day);
    final e = DateTime(endDate.value.year, endDate.value.month, endDate.value.day);
    final diff = e.difference(s).inDays + 1;
    return diff < 1 ? 1 : diff;
  }

  // --- STATISTIK PERIZINAN & BENTUK IZIN PADA SESI & KELAS TERPILIH ---
  int get totalRecordedPermissionsCount => sessionPermissions.length;

  int get activeOnReferenceDateCount {
    final refDate = initialDate ?? DateTime.now();
    return sessionPermissions.where((p) => p.appliesToDate(refDate)).length;
  }

  int get menstruationPermissionsCount => sessionPermissions.where((p) => p.permissionType == 'menstruation').length;

  int get dispensationPermissionsCount => sessionPermissions.where((p) => p.permissionType == 'dispensation').length;

  int get activityPermitCount => sessionPermissions.where((p) => p.permissionType == 'permission').length;

  int get sickPermissionsCount => sessionPermissions.where((p) => p.permissionType == 'sick').length;

  List<CustomAttendancePermissionModel> get filteredSessionPermissions {
    final filter = permissionFilterType.value;
    final refDate = initialDate ?? DateTime.now();
    return sessionPermissions.where((p) {
      if (filter == 'active_today') return p.appliesToDate(refDate);
      if (filter == 'menstruation') return p.permissionType == 'menstruation';
      if (filter == 'dispensation') return p.permissionType == 'dispensation';
      if (filter == 'permission') return p.permissionType == 'permission';
      if (filter == 'sick') return p.permissionType == 'sick';
      return true;
    }).toList();
  }

  @override
  void onInit() {
    super.onInit();
    final baseDate = initialDate ?? DateTime.now();
    startDate.value = DateTime(baseDate.year, baseDate.month, baseDate.day);
    endDate.value = DateTime(baseDate.year, baseDate.month, baseDate.day);

    if (existingPermission != null) {
      _populateFromExisting(existingPermission!);
    }

    _initializeData();
  }

  @override
  void onClose() {
    studentSearchController.dispose();
    reasonController.dispose();
    super.onClose();
  }

  void _populateFromExisting(CustomAttendancePermissionModel perm) {
    selectedPermissionType.value = perm.permissionType;
    startDate.value = perm.startDate.toDate();
    endDate.value = perm.endDate.toDate();
    reasonController.text = perm.reason;
    selectedStudentIds.assignAll([perm.studentId]);
    selectedStudentNamesMap[perm.studentId] = perm.studentName;
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchSessions(),
        _fetchClasses(),
      ]);

      _refreshAvailableClassesForSession();

      if (selectedSession.value != null && !isEditMode) {
        if (isPrayerOrMenstruationEnabled) {
          selectedPermissionType.value = 'menstruation';
          reasonController.text = CustomAttendancePermissionModel.defaultReasonForType('menstruation');
        } else {
          selectedPermissionType.value = 'permission';
          reasonController.text = '';
        }
      }

      if (selectedClass.value != null) {
        await Future.wait([
          fetchStudentsForSelectedClass(),
          fetchPermissionsForCurrentSessionAndClass(),
        ]);
      }
    } catch (e) {
      debugPrint("Error initializing CustomAttendancePermissionFormController: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchSessions() async {
    try {
      final snap = await dbRefs.customAttendancesRef.orderBy('date', descending: true).get();
      final List<CustomAttendanceSessionModel> list = [];

      for (final doc in snap.docs) {
        final s = CustomAttendanceSessionModel.fromFirestore(doc);
        if (s.isClosed) continue;
        if (s.targetParticipants == 'teacher') continue;
        if (s.canUserActAsOfficer(_currentUserId, _currentUserRole) || s.canUserOverrideOrRecap(_currentUserId, _currentUserRole)) {
          list.add(s);
        }
      }

      allSessions.assignAll(list);

      if (initialSession != null) {
        selectedSession.value = list.firstWhereOrNull((s) => s.id == initialSession!.id) ?? initialSession;
      } else if (existingPermission != null) {
        selectedSession.value = list.firstWhereOrNull((s) => s.id == existingPermission!.sessionId);
      } else if (list.isNotEmpty) {
        selectedSession.value = list.first;
      }
    } catch (e) {
      debugPrint("Error fetching custom sessions for permission form: $e");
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
    } catch (e) {
      debugPrint("Error fetching classes for permission form: $e");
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

    final targetClassId = existingPermission?.classroomId ?? initialClassId;
    if (targetClassId != null && availableClasses.any((c) => c.id == targetClassId)) {
      selectedClass.value = availableClasses.firstWhere((c) => c.id == targetClassId);
    } else if (selectedClass.value == null || !availableClasses.any((c) => c.id == selectedClass.value?.id)) {
      selectedClass.value = availableClasses.isNotEmpty ? availableClasses.first : null;
    }
  }

  Future<void> changeSession(CustomAttendanceSessionModel session) async {
    if (isEditMode) return;
    selectedSession.value = session;
    _refreshAvailableClassesForSession();

    if (!isPrayerOrMenstruationEnabled && selectedPermissionType.value == 'menstruation') {
      setPermissionType('permission');
    } else if (isPrayerOrMenstruationEnabled && selectedPermissionType.value != 'menstruation' && reasonController.text.isEmpty) {
      setPermissionType('menstruation');
    }

    if (selectedClass.value != null) {
      await Future.wait([
        fetchStudentsForSelectedClass(),
        fetchPermissionsForCurrentSessionAndClass(),
      ]);
    }
  }

  Future<void> changeClass(ClassroomModel newClass) async {
    if (isEditMode) return;
    selectedClass.value = newClass;
    selectedStudentIds.clear();
    selectedStudentNamesMap.clear();
    studentSearchController.clear();
    await Future.wait([
      fetchStudentsForSelectedClass(),
      fetchPermissionsForCurrentSessionAndClass(),
    ]);
  }

  Future<void> fetchStudentsForSelectedClass() async {
    final c = selectedClass.value;
    if (c == null || c.id == null) {
      classStudents.clear();
      filteredStudents.clear();
      return;
    }

    isFetchingStudents.value = true;
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final snap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: c.id).where('admission_status', isEqualTo: 'active').get();

      final list = snap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((s) => s.userId != null && s.userId!.isNotEmpty).toList()..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

      classStudents.assignAll(list);
      filteredStudents.assignAll(list);

      if (preselectedStudentId != null && !isEditMode) {
        final found = list.firstWhereOrNull((s) => s.userId == preselectedStudentId);
        if (found != null && found.userId != null) {
          selectedStudentIds.assignAll([found.userId!]);
          selectedStudentNamesMap[found.userId!] = found.name ?? AppHelper.translate('students');
        }
      }
    } catch (e) {
      debugPrint("Error fetching students for permission form: $e");
    } finally {
      isFetchingStudents.value = false;
    }
  }

  /// Mengambil daftar perizinan dari subcollection `school/{schoolId}/custom_attendances/{sessionId}/permissions`
  Future<void> fetchPermissionsForCurrentSessionAndClass() async {
    final s = selectedSession.value;
    final c = selectedClass.value;
    if (s == null || c == null || c.id == null) {
      sessionPermissions.clear();
      return;
    }

    isFetchingPermissions.value = true;
    try {
      final snap = await s.getPermissionsCollection(dbRefs).where('classroom_id', isEqualTo: c.id).get();

      final list = snap.docs.map((d) => CustomAttendancePermissionModel.fromFirestore(d)).where((p) => p.isActive).toList()..sort((a, b) => b.startDate.compareTo(a.startDate));

      sessionPermissions.assignAll(list);
    } catch (e) {
      debugPrint("Error fetching session permissions: $e");
    } finally {
      isFetchingPermissions.value = false;
    }
  }

  void searchStudents(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      filteredStudents.assignAll(classStudents);
    } else {
      filteredStudents.assignAll(
        classStudents.where((s) => (s.name ?? '').toLowerCase().contains(q)).toList(),
      );
    }
  }

  void toggleStudentSelection(StudentAdmissionModel student) {
    final uid = student.userId;
    if (uid == null || uid.isEmpty) return;

    if (isEditMode) {
      selectedStudentIds.assignAll([uid]);
      selectedStudentNamesMap
        ..clear()
        ..[uid] = student.name ?? AppHelper.translate('students');
      return;
    }

    if (selectedStudentIds.contains(uid)) {
      selectedStudentIds.remove(uid);
      selectedStudentNamesMap.remove(uid);
    } else {
      selectedStudentIds.add(uid);
      selectedStudentNamesMap[uid] = student.name ?? AppHelper.translate('students');
    }
  }

  void selectAllFilteredStudents() {
    if (isEditMode) return;
    for (final s in filteredStudents) {
      if (s.userId != null && s.userId!.isNotEmpty) {
        if (!selectedStudentIds.contains(s.userId)) {
          selectedStudentIds.add(s.userId!);
        }
        selectedStudentNamesMap[s.userId!] = s.name ?? AppHelper.translate('students');
      }
    }
  }

  void clearSelectedStudents() {
    if (isEditMode) return;
    selectedStudentIds.clear();
    selectedStudentNamesMap.clear();
  }

  void setPermissionType(String type) {
    final prevDefault = CustomAttendancePermissionModel.defaultReasonForType(selectedPermissionType.value);
    selectedPermissionType.value = type;
    final currentText = reasonController.text.trim();
    if (currentText.isEmpty || currentText == prevDefault) {
      if (type == 'menstruation') {
        reasonController.text = CustomAttendancePermissionModel.defaultReasonForType('menstruation');
      } else {
        reasonController.text = '';
      }
    }
  }

  void applyDurationPreset(int days) {
    final cleanDays = days.clamp(1, 60);
    final s = DateTime(startDate.value.year, startDate.value.month, startDate.value.day);
    endDate.value = s.add(Duration(days: cleanDays - 1));
  }

  void setStartDate(DateTime picked) {
    final s = DateTime(picked.year, picked.month, picked.day);
    startDate.value = s;
    if (endDate.value.isBefore(s)) {
      endDate.value = s;
    }
  }

  void setEndDate(DateTime picked) {
    final e = DateTime(picked.year, picked.month, picked.day);
    if (e.isBefore(startDate.value)) {
      endDate.value = startDate.value;
    } else {
      endDate.value = e;
    }
  }

  /// Menyimpan perizinan ke subcollection `school/{schoolId}/custom_attendances/{sessionId}/permissions`
  /// dan menyinkronkan ke dokumen rekap jika tanggal tersebut sudah memiliki rekap.
  Future<bool> savePermission() async {
    final s = selectedSession.value;
    final c = selectedClass.value;

    if (s == null) {
      AppSnackbar.error(context, AppHelper.translate('select_event_session_first'));
      return false;
    }
    if (c == null || c.id == null) {
      AppSnackbar.error(context, AppHelper.translate('select_class_first'));
      return false;
    }
    if (selectedStudentIds.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('select_at_least_one_student_for_permission'));
      return false;
    }

    final startOnly = DateTime(startDate.value.year, startDate.value.month, startDate.value.day);
    final endOnly = DateTime(endDate.value.year, endDate.value.month, endDate.value.day, 23, 59, 59);
    if (endOnly.isBefore(startOnly)) {
      AppSnackbar.error(context, AppHelper.translate('end_date_cannot_be_before_start_date'));
      return false;
    }

    isSaving.value = true;
    try {
      final officerId = _currentUserId ?? 'sys';
      final officerName = _currentUserName;
      final pType = selectedPermissionType.value;
      final reasonText = reasonController.text.trim().isNotEmpty ? reasonController.text.trim() : CustomAttendancePermissionModel.defaultReasonForType(pType);

      final permCol = s.getPermissionsCollection(dbRefs);
      final batch = FirebaseFirestore.instance.batch();
      final List<CustomAttendancePermissionModel> savedModels = [];

      for (final studentId in selectedStudentIds) {
        final studentName = selectedStudentNamesMap[studentId] ?? classStudents.firstWhereOrNull((st) => st.userId == studentId)?.name ?? AppHelper.translate('students');

        DocumentReference docRef;
        Timestamp createdAt = Timestamp.now();

        if (isEditMode && existingPermission != null && existingPermission!.studentId == studentId) {
          docRef = permCol.doc(existingPermission!.id);
          createdAt = existingPermission!.createdAt;
        } else {
          final existingActive = sessionPermissions.firstWhereOrNull(
            (p) => p.studentId == studentId && p.appliesToDate(startOnly),
          );
          if (existingActive != null) {
            docRef = permCol.doc(existingActive.id);
            createdAt = existingActive.createdAt;
          } else {
            docRef = permCol.doc();
          }
        }

        final model = CustomAttendancePermissionModel(
          id: docRef.id,
          sessionId: s.id,
          sessionTitle: s.title,
          category: s.category,
          studentId: studentId,
          studentName: studentName,
          classroomId: c.id!,
          className: c.name ?? '-',
          permissionType: pType,
          reason: reasonText,
          startDate: Timestamp.fromDate(startOnly),
          endDate: Timestamp.fromDate(endOnly),
          issuerId: officerId,
          issuerName: officerName,
          isActive: true,
          createdAt: createdAt,
          updatedAt: Timestamp.now(),
        );

        batch.set(docRef, model.toFirestore(), SetOptions(merge: true));
        savedModels.add(model);
      }

      await batch.commit();

      // Sinkronkan ke rekap yang sudah ada pada rentang tanggal izin tersebut (jika sudah pernah di-generate)
      await _syncSavedPermissionsToExistingRecaps(s, c, savedModels);

      await fetchPermissionsForCurrentSessionAndClass();

      if (!isEditMode) {
        selectedStudentIds.clear();
        selectedStudentNamesMap.clear();
      }

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate(
            'permission_saved_for_n_students',
            args: [savedModels.first.permissionTypeLabel, savedModels.length.toString()],
          ),
        );
      }
      return true;
    } catch (e) {
      debugPrint("Error saving custom attendance permission: $e");
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_save_permission')}: $e",
        );
      }
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  /// Menyinkronkan perubahan perizinan ke dokumen rekap yang sudah ada di tanggal terkait
  Future<void> _syncSavedPermissionsToExistingRecaps(
    CustomAttendanceSessionModel session,
    ClassroomModel classroom,
    List<CustomAttendancePermissionModel> perms,
  ) async {
    if (perms.isEmpty || classroom.id == null) return;
    try {
      final first = perms.first;
      final startD = first.startDate.toDate();
      final endD = first.endDate.toDate();
      final daysCount = first.totalDurationDays.clamp(1, 14);

      for (int i = 0; i < daysCount; i++) {
        final d = DateTime(startD.year, startD.month, startD.day).add(Duration(days: i));
        if (d.isAfter(DateTime(endD.year, endD.month, endD.day))) break;
        if (!session.isActiveOnDate(d)) continue;

        final dateKey = DateFormat('dd-MM-yyyy').format(d);
        final recapRef = session.getRecapsCollection(dbRefs, dateKey).doc(classroom.id);
        final recapSnap = await recapRef.get();
        if (!recapSnap.exists) continue;

        final recap = CustomAttendanceRecapModel.fromFirestore(recapSnap);
        if (recap.isFinalized) continue;

        final updatedData = Map<String, CustomAttendanceStudentDetail>.from(recap.attendanceData);
        final recordsCol = session.getRecordsCollection(dbRefs, dateKey);
        final recBatch = FirebaseFirestore.instance.batch();

        for (final perm in perms) {
          final oldDetail = updatedData[perm.studentId];
          if (oldDetail != null) {
            updatedData[perm.studentId] = oldDetail.copyWith(
              finalStatus: perm.attendanceStatus,
              notes: perm.reason,
              permissionId: perm.id,
              permissionSource: 'custom',
              permissionType: perm.permissionType,
              permissionStartDate: perm.startDate,
              permissionEndDate: perm.endDate,
              isManualOverride: true,
              editedById: perm.issuerId,
              editedByName: perm.issuerName,
            );

            recBatch.set(
              recordsCol.doc(perm.studentId),
              {
                'student_name': perm.studentName,
                'barcode': perm.studentId,
                'check_in_time': oldDetail.checkIn.time ?? Timestamp.now(),
                'check_in_status': perm.attendanceStatus,
                'status': perm.attendanceStatus,
                'notes': perm.reason,
                'permission_source': 'custom',
                'permission_type': perm.permissionType,
                'scanned_by': perm.issuerName ?? AppHelper.translate('officer'),
              },
              SetOptions(merge: true),
            );
          }
        }

        int present = 0, late = 0, sick = 0, permit = 0, menstruation = 0, dispensation = 0, customPerm = 0, instPerm = 0, absent = 0, early = 0, lateAndEarly = 0;

        updatedData.forEach((_, detail) {
          if (detail.isDispensation) {
            dispensation++;
          }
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
            case 'menstruation':
              menstruation++;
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

        await Future.wait([
          recapRef.set(updatedRecap.toFirestore(exceptNull: true)),
          recBatch.commit(),
        ]);
      }
    } catch (e) {
      debugPrint("Error syncing saved permissions to existing recaps: $e");
    }
  }

  /// Mengakhiri masa izin multi-hari lebih awal (misal siswi sudah suci hari ini) atau menghapus dokumen izin
  Future<void> endOrDeletePermission(
    CustomAttendancePermissionModel perm, {
    bool endEarlyToday = false,
  }) async {
    final s = selectedSession.value;
    if (s == null) return;

    isSaving.value = true;
    try {
      final docRef = s.getPermissionsCollection(dbRefs).doc(perm.id);
      final refDate = initialDate ?? DateTime.now();
      final todayOnly = DateTime(refDate.year, refDate.month, refDate.day);
      final startOnly = DateTime(
        perm.startDate.toDate().year,
        perm.startDate.toDate().month,
        perm.startDate.toDate().day,
      );

      if (endEarlyToday && todayOnly.isAfter(startOnly)) {
        final yesterdayEnd = todayOnly.subtract(const Duration(seconds: 1));
        await docRef.update({
          'end_date': Timestamp.fromDate(yesterdayEnd),
          'ended_early_at': Timestamp.now(),
          'updated_at': Timestamp.now(),
        });
      } else {
        await docRef.delete();
      }

      await fetchPermissionsForCurrentSessionAndClass();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          endEarlyToday ? AppHelper.translate('permission_ended_today_for_student', args: [perm.studentName]) : AppHelper.translate('permission_deleted_for_student', args: [perm.studentName]),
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
      isSaving.value = false;
    }
  }
}
