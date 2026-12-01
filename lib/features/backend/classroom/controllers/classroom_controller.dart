import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ClassroomController extends GetxController {
  final BuildContext? context;
  ClassroomController({this.context});

  final UserController _userController = Get.find<UserController>();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  InstitutionSettingController? get _institutionSettingController {
    if (Get.isRegistered<InstitutionSettingController>()) {
      return Get.find<InstitutionSettingController>();
    }
    return null;
  }

  final classrooms = RxList<ClassroomModel>();
  final selectedClassroom = Rxn<ClassroomModel>();
  final isLoading = RxBool(true);

  /// Counter reaktif untuk memaksa pembaruan UI instan ketika struktur/wali kelas diubah
  /// meskipun `ClassroomModel.operator ==` hanya membandingkan `id`.
  final RxInt structureRevision = 0.obs;

  // --- Search & Filter State ---
  final RxString searchQuery = ''.obs;

  List<ClassroomModel> get filteredClassrooms {
    final q = searchQuery.value.trim().toLowerCase();
    if (q.isEmpty) return classrooms;
    return classrooms.where((c) {
      final name = (c.name ?? '').toLowerCase();
      final code = (c.code ?? '').toLowerCase();
      final year = (c.runningYear ?? '').toLowerCase();
      return name.contains(q) || code.contains(q) || year.contains(q);
    }).toList();
  }

  // --- Parent Specific State ---
  final RxList<UserModel> myChildren = <UserModel>[].obs;
  final Rxn<UserModel> selectedChild = Rxn<UserModel>();
  final RxMap<String, ClassroomModel> childClassroomMap = <String, ClassroomModel>{}.obs;
  final RxBool isLoadingParentData = false.obs;

  // --- Classroom Structure, Teams & Journal Officers State ---
  final RxList<UserModel> classroomStudents = <UserModel>[].obs;
  final RxList<UserModel> availableTeachers = <UserModel>[].obs;
  final RxBool isLoadingStructureMembers = false.obs;
  final RxBool isSavingStructure = false.obs;

  String? _loadedStructureClassId;

  // --- Workers & Tracking ---
  Worker? _userWorker;
  String? _lastUserId;

  UserModel? get currentUser => _userController.userData.value;

  String get activeRunningYear => selectedClassroom.value?.runningYear ?? _institutionSettingController?.schoolSetting.value?.runningYear ?? '${DateTime.now().year}-${DateTime.now().year + 1}';

  /// Membaca path lokasi aktif langsung dari GoRouter tanpa menggunakan BuildContext yang berisiko unmounted
  String get _currentRouterLocation {
    try {
      return AppRoutes.router.routeInformationProvider.value.uri.path;
    } catch (_) {
      return '';
    }
  }

  /// Mengecek apakah user saat ini sedang berada di halaman Classroom
  bool get _isCurrentlyOnClassroomRoute {
    final loc = _currentRouterLocation;
    return loc == AppUrl.classroom || loc.startsWith('${AppUrl.classroom}/');
  }

  /// Mengambil instance `ClassroomModel` paling mutakhir dari state reaktif
  ClassroomModel resolveLatestClassroom(ClassroomModel fallback) {
    final _ = structureRevision.value;
    final sel = selectedClassroom.value;
    if (sel != null && sel.id == fallback.id) {
      return sel;
    }
    final fromList = classrooms.firstWhereOrNull((c) => c.id == fallback.id);
    if (fromList != null) {
      return fromList;
    }
    for (final room in childClassroomMap.values) {
      if (room.id == fallback.id) {
        return room;
      }
    }
    return fallback;
  }

  /// Mengecek apakah user yang login dapat mengedit struktur organisasi siswa, membentuk tim kelas, & mengatur daftar petugas jurnal:
  /// - Admin & Kepala Sekolah: selalu bisa.
  /// - Guru: HANYA Wali Kelas Utama (`homeroom_teacher`) atau Wakil Wali Kelas (`co_homeroom_teacher`) yang sudah ditetapkan di kelas tersebut.
  /// - Guru Mapel biasa, Siswa, & Orang Tua: TIDAK BISA (hanya dapat melihat Mode Tampilan / View Mode).
  bool canManageStructureAndOfficers(ClassroomModel? room) {
    final u = currentUser;
    if (u == null || room == null) return false;
    return room.canUserEditStudentStructure(u.id, u.role);
  }

  /// Mengecek apakah user yang login boleh menambah / mengedit / menghapus Peran Guru (Wali Kelas, Co-Wali Kelas, Pembina):
  /// - HANYA Admin & Kepala Sekolah (`admin` / `principal`).
  /// - Wali Kelas hanya mengatur struktur pengurus siswa, tim kerja siswa, dan petugas jurnal siswa.
  bool canManageTeacherStructureRoles(ClassroomModel? room) {
    final u = currentUser;
    if (u == null || room == null) return false;
    return room.canUserEditTeacherStructure(u.id, u.role);
  }

  /// Mengecek apakah user yang login berhak membuka / mengisi Jurnal Kelas & Absensi Per Jam
  bool canFillClassJournal(ClassroomModel? room) {
    final u = currentUser;
    if (u == null || room == null) return false;
    return room.canAccessClassJournal(u.id, u.role);
  }

  @override
  void onInit() {
    super.onInit();
    _userWorker = ever(_userController.userData, _handleUserChange);
  }

  @override
  void onReady() {
    super.onReady();
    _handleUserChange(_userController.userData.value);
  }

  @override
  void onClose() {
    _userWorker?.dispose();
    super.onClose();
  }

  void _handleUserChange(UserModel? user) {
    final newId = user?.id;

    if (newId == null) {
      classrooms.clear();
      selectedClassroom.value = null;
      myChildren.clear();
      selectedChild.value = null;
      childClassroomMap.clear();
      classroomStudents.clear();
      availableTeachers.clear();
      _loadedStructureClassId = null;
      searchQuery.value = '';
      isLoading.value = true;
      isLoadingParentData.value = true;
      _lastUserId = null;
      return;
    }

    if (newId == _lastUserId) {
      return;
    }

    _lastUserId = newId;
    selectedClassroom.value = null;
    _loadedStructureClassId = null;

    if (user!.role == 'parent') {
      isLoading.value = false;
      fetchChildrenForParent();
    } else {
      fetchClassrooms();
    }
  }

  /// Helper untuk memperbarui `selectedClassroom` secara paksa walaupun `id`-nya sama
  void _forceAssignSelectedClassroom(ClassroomModel? nextModel) {
    if (nextModel == null) {
      selectedClassroom.value = null;
      return;
    }
    if (selectedClassroom.value?.id == nextModel.id) {
      selectedClassroom.value = null;
    }
    selectedClassroom.value = nextModel;
    selectedClassroom.refresh();
    structureRevision.value++;
  }

  // --- Teacher / Student / Admin / Principal Logic ---
  Future<void> fetchClassrooms() async {
    try {
      isLoading.value = true;
      List<ClassroomModel> fetchedClassrooms = [];
      final user = _userController.userData.value;
      final role = user?.role ?? '';

      final String uid = (user?.id ?? '').trim();
      if (role == 'admin' || role == 'principal') {
        fetchedClassrooms = await AcademyService.getClassroom();
      } else if (role == 'teacher' || role == 'staff') {
        // Gabungkan kelas yang diajar sebagai guru mapel (jika role == 'teacher')
        // DENGAN kelas di mana guru/staff tersebut masuk dalam Struktur Organisasi Kelas (Wali Kelas, Co-Wali Kelas, atau Advisor Level 1..6)
        final results = await Future.wait<List<ClassroomModel>>([
          if (role == 'teacher' && uid.isNotEmpty) AcademyService.getTeacherClassroom(uid) else Future.value(<ClassroomModel>[]),
          AcademyService.getClassroom(),
        ]);

        final List<ClassroomModel> teachingRooms = results[0];
        final List<ClassroomModel> allSchoolRooms = results[1];

        final Map<String, ClassroomModel> mergedRoomsMap = {};
        for (final room in teachingRooms) {
          if (room.id != null && room.id!.isNotEmpty) {
            mergedRoomsMap[room.id!] = room;
          }
        }
        for (final room in allSchoolRooms) {
          if (room.id != null && room.id!.isNotEmpty && room.isTeacherInClassStructure(uid)) {
            mergedRoomsMap[room.id!] = room;
          }
        }
        fetchedClassrooms = mergedRoomsMap.values.toList();
      } else if (role == 'student') {
        fetchedClassrooms = await AcademyService.getStudentClassroom(
          uid.isEmpty ? 'xxx' : uid,
        );
      }

      fetchedClassrooms.sort(
        (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
      );
      classrooms.assignAll(fetchedClassrooms);

      String? classId;
      final currentPath = _currentRouterLocation;
      if (currentPath.startsWith('${AppUrl.classroom}/')) {
        final segment = currentPath.substring('${AppUrl.classroom}/'.length).split('/').first.trim();
        if (segment.isNotEmpty) {
          classId = segment;
        }
      }

      if (classId != null) {
        final selected = classrooms.firstWhereOrNull(
          (classroom) => classroom.id == classId,
        );
        if (selected != null) {
          _forceAssignSelectedClassroom(selected);
        } else if (classrooms.length == 1) {
          _forceAssignSelectedClassroom(classrooms.first);
          if (_isCurrentlyOnClassroomRoute) {
            updateUrl(classrooms.first);
          }
        } else if (role == 'student' && classrooms.isNotEmpty) {
          _forceAssignSelectedClassroom(classrooms.first);
          if (_isCurrentlyOnClassroomRoute) {
            updateUrl(classrooms.first);
          }
        } else {
          _forceAssignSelectedClassroom(null);
          if (_isCurrentlyOnClassroomRoute) {
            updateUrl(null);
          }
        }
      } else if (classrooms.length == 1) {
        _forceAssignSelectedClassroom(classrooms.first);
        if (_isCurrentlyOnClassroomRoute) {
          updateUrl(classrooms.first);
        }
      } else if (role == 'student' && classrooms.isNotEmpty) {
        _forceAssignSelectedClassroom(classrooms.first);
        if (_isCurrentlyOnClassroomRoute) {
          updateUrl(classrooms.first);
        }
      } else if (selectedClassroom.value != null) {
        final refreshed = classrooms.firstWhereOrNull(
          (c) => c.id == selectedClassroom.value?.id,
        );
        _forceAssignSelectedClassroom(refreshed);
      }
      structureRevision.value++;
    } catch (e) {
      debugPrint('Error fetching classrooms: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // ===========================================================================
  // 🔹 STRUKTUR KELAS DINAMIS, TIM KELAS & PETUGAS JURNAL KELAS
  // ===========================================================================
  Future<void> ensureClassroomMembersLoaded(
    String classroomId, {
    String? runningYear,
    bool force = false,
  }) async {
    if (classroomId.isEmpty) return;
    final String activeYear = (runningYear != null && runningYear.trim().isNotEmpty) ? runningYear.trim() : (_institutionSettingController?.schoolSetting.value?.runningYear ?? selectedClassroom.value?.runningYear ?? fiEqualSafety);
    final String cacheKey = '${classroomId}_$activeYear';

    if (!force && _loadedStructureClassId == cacheKey && (classroomStudents.isNotEmpty || availableTeachers.isNotEmpty)) {
      return;
    }
    isLoadingStructureMembers.value = true;
    try {
      Query studentQuery = dbRefs.studentAdmissionRef;
      studentQuery = studentQuery.where('running_year', isEqualTo: activeYear);
      studentQuery = studentQuery.where('admission_status', isEqualTo: 'active');
      studentQuery = studentQuery.where('classroom_id', isEqualTo: classroomId);

      final String schoolId = dbRefs.schoolId.value ?? '';

      // Muat seluruh Guru, Staff, & Kepala Sekolah di institusi (sesuai UserListController)
      // beserta daftar siswa aktif di kelas secara paralel
      final parallelResults = await Future.wait<dynamic>([
        studentQuery.get(),
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'teacher').get(),
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'staff').get(),
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'principal').get(),
      ]);

      final QuerySnapshot studentSnap = parallelResults[0] as QuerySnapshot;
      final QuerySnapshot teacherSnap = parallelResults[1] as QuerySnapshot;
      final QuerySnapshot staffSnap = parallelResults[2] as QuerySnapshot;
      final QuerySnapshot principalSnap = parallelResults[3] as QuerySnapshot;

      final List<String> studentIds = studentSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc).userId ?? 'xxx').toSet().toList();

      final List<UserModel> students = studentIds.isEmpty ? <UserModel>[] : await UserService.getUserByListId(studentIds);
      students.sort(
        (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
      );

      final Map<String, UserModel> mergedTeachersAndStaffMap = {};
      for (final doc in [
        ...teacherSnap.docs,
        ...staffSnap.docs,
        ...principalSnap.docs,
      ]) {
        final u = UserModel.fromFirestore(doc);
        final uid = (u.id ?? '').trim();
        if (uid.isNotEmpty && u.role != 'admin') {
          mergedTeachersAndStaffMap[uid] = u;
        }
      }

      if (mergedTeachersAndStaffMap.isEmpty) {
        final fallbackList = await Future.wait([
          UserService.getUserByType('teacher'),
          UserService.getUserByType('staff'),
        ]);
        for (final u in [...fallbackList[0], ...fallbackList[1]]) {
          final uid = (u.id ?? '').trim();
          if (uid.isNotEmpty) {
            mergedTeachersAndStaffMap[uid] = u;
          }
        }
      }

      final teachersAndStaff = mergedTeachersAndStaffMap.values.toList()
        ..sort(
          (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
        );

      classroomStudents.assignAll(students);
      availableTeachers.assignAll(teachersAndStaff);
      _loadedStructureClassId = cacheKey;
    } catch (e) {
      debugPrint('Error loading classroom members for structure: $e');
    } finally {
      isLoadingStructureMembers.value = false;
    }
  }

  /// Menyimpan perubahan Struktur Organisasi Kelas, Tim Kelas & Petugas Jurnal Kelas langsung ke dokumen `classroom`.
  /// - Jika yang menyimpan adalah Admin/Principal (`allowTeacherEdit == true`) dan posisi Wali Kelas dihapus,
  ///   maka `homeroom_teacher_id`, `homeroom_teacher_name`, dan `homeroom_teacher_image` ikut di-reset ke `null`.
  /// - Jika yang menyimpan adalah Wali Kelas / Co-Wali Kelas (`allowTeacherEdit == false`), posisi Guru dipertahankan utuh.
  Future<bool> saveClassroomStructureAndOfficers({
    required ClassroomModel classroom,
    required List<ClassroomStructureMember> updatedStructure,
    List<ClassroomTeam>? updatedTeams,
    required List<ClassroomJournalOfficer> updatedOfficers,
    required BuildContext dialogContext,
  }) async {
    if (classroom.id == null || classroom.id!.isEmpty || isSavingStructure.value) {
      return false;
    }
    if (!canManageStructureAndOfficers(classroom)) {
      return false;
    }

    isSavingStructure.value = true;
    try {
      final bool allowTeacherEdit = canManageTeacherStructureRoles(classroom);

      final List<ClassroomStructureMember> finalStructure;
      if (allowTeacherEdit) {
        finalStructure = updatedStructure.map((e) => e.copyWith()).toList();
      } else {
        // Wali Kelas / Co-Wali Kelas HANYA boleh mengubah struktur siswa; posisi guru tetap dikunci sesuai ketetapan Admin
        final lockedTeachers = classroom.structureMembers.where((m) => m.memberType == 'teacher').map((e) => e.copyWith()).toList();
        final studentOnly = updatedStructure.where((m) => m.memberType != 'teacher').map((e) => e.copyWith(memberType: 'student')).toList();
        finalStructure = [...lockedTeachers, ...studentOnly];
      }

      for (int i = 0; i < finalStructure.length; i++) {
        finalStructure[i].orderIndex = i;
      }

      final List<ClassroomTeam> effectiveTeams = updatedTeams ?? classroom.classroomTeams.map((e) => e.copyWith()).toList();
      for (int i = 0; i < effectiveTeams.length; i++) {
        effectiveTeams[i].orderIndex = i;
      }

      // PENTING: Jika allowTeacherEdit == true, ambil wali kelas HANYA dari finalStructure
      // (JANGAN fallback ke classroom.homeroomTeacherId agar ketika wali kelas dihapus benar-benar menjadi null!)
      final teacherMember = finalStructure.firstWhereOrNull((m) => m.isPrimaryHomeroomRole) ?? finalStructure.firstWhereOrNull((m) => m.memberType == 'teacher');
      final String? homeroomId = allowTeacherEdit ? teacherMember?.userId : classroom.homeroomTeacherId;
      final String? homeroomName = allowTeacherEdit ? teacherMember?.userName : classroom.homeroomTeacherName;
      final String? homeroomImage = allowTeacherEdit ? teacherMember?.userImage : classroom.homeroomTeacherImage;
      final bool shouldClearHomeroom = allowTeacherEdit && teacherMember == null;

      final Set<String> allOfficerIds = {
        ...updatedOfficers.map((o) => o.userId.trim()).where((id) => id.isNotEmpty),
        ...finalStructure.where((m) => m.isJournalOfficer && m.userId.trim().isNotEmpty).map((m) => m.userId.trim()),
        for (final t in effectiveTeams)
          if (t.isJournalOfficerTeam) ...t.members.map((m) => m.userId.trim()).where((id) => id.isNotEmpty),
      };

      final updatedModel = classroom.copyWith(
        homeroomTeacherId: homeroomId,
        homeroomTeacherName: homeroomName,
        homeroomTeacherImage: homeroomImage,
        clearHomeroomTeacher: shouldClearHomeroom,
        structureMembers: finalStructure,
        classroomTeams: effectiveTeams,
        journalOfficerIds: allOfficerIds.toList(),
        journalOfficers: updatedOfficers,
      );

      await dbRefs.classroomRef.doc(classroom.id).set(
        {
          'homeroom_teacher_id': homeroomId,
          'homeroom_teacher_name': homeroomName,
          'homeroom_teacher_image': homeroomImage,
          'structure_members': finalStructure.map((m) => m.toMap()).toList(),
          'classroom_teams': effectiveTeams.map((t) => t.toMap()).toList(),
          'journal_officer_ids': allOfficerIds.toList(),
          'journal_officers': updatedOfficers.map((o) => o.toMap()).toList(),
        },
        SetOptions(merge: true),
      );

      final idx = classrooms.indexWhere((c) => c.id == classroom.id);
      if (idx >= 0) {
        classrooms[idx] = updatedModel;
        classrooms.refresh();
      }
      for (final entry in childClassroomMap.entries.toList()) {
        if (entry.value.id == classroom.id) {
          childClassroomMap[entry.key] = updatedModel;
        }
      }
      childClassroomMap.refresh();

      if (selectedClassroom.value?.id == classroom.id) {
        _forceAssignSelectedClassroom(updatedModel);
      } else {
        structureRevision.value++;
      }

      if (dialogContext.mounted) {
        AppSnackbar.success(
          dialogContext,
          AppHelper.translate('class_structure_saved_successfully'),
        );
      }
      return true;
    } catch (e) {
      debugPrint('Error saving classroom structure & officers: $e');
      if (dialogContext.mounted) {
        AppSnackbar.error(dialogContext, e.toString());
      }
      return false;
    } finally {
      isSavingStructure.value = false;
    }
  }

  // --- Parent Logic (Parallelized Child + Classroom Prefetch) ---
  Future<void> fetchChildrenForParent() async {
    final parentId = _userController.userData.value?.id;
    if (parentId == null) return;

    isLoadingParentData.value = true;
    try {
      final relationSnapshot = await dbRefs.studentParentRef.where('parent_id', isEqualTo: parentId).get();

      final relations = relationSnapshot.docs.map((doc) => StudentParentModel.fromFirestore(doc)).toList();

      final studentIds = relations.map((r) => r.studentId).whereType<String>().where((id) => id.isNotEmpty).toSet().toList();

      if (studentIds.isEmpty) {
        myChildren.clear();
        childClassroomMap.clear();
        selectedChild.value = null;
        selectedClassroom.value = null;
        return;
      }

      final runningYear = _institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';

      final studentsFuture = FirebaseService.getItemsByListId<UserModel>(
        collectionRef: dbRefs.userRef,
        listIds: studentIds,
        fromFirestore: UserModel.fromFirestore,
      );

      final admissionsFutures = studentIds.map((sid) {
        return dbRefs.studentAdmissionRef.where('user_id', isEqualTo: sid).where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').limit(1).get();
      }).toList();

      final students = await studentsFuture;
      final admissionSnaps = await Future.wait(admissionsFutures);

      final Map<String, String> studentToClassId = {};
      for (int i = 0; i < studentIds.length; i++) {
        final snap = admissionSnaps[i];
        if (snap.docs.isNotEmpty) {
          final adm = StudentAdmissionModel.fromFirestore(snap.docs.first);
          if (adm.classroomId != null && adm.classroomId!.isNotEmpty) {
            studentToClassId[studentIds[i]] = adm.classroomId!;
          }
        }
      }

      final uniqueClassIds = studentToClassId.values.toSet().toList();
      final Map<String, ClassroomModel> loadedClassrooms = {};

      if (uniqueClassIds.isNotEmpty) {
        final classList = await FirebaseService.getItemsByListId<ClassroomModel>(
          collectionRef: dbRefs.classroomRef,
          listIds: uniqueClassIds,
          fromFirestore: ClassroomModel.fromFirestore,
        );
        for (var c in classList) {
          if (c.id != null) loadedClassrooms[c.id!] = c;
        }
      }

      final Map<String, ClassroomModel> newChildClassMap = {};
      for (final entry in studentToClassId.entries) {
        final room = loadedClassrooms[entry.value];
        if (room != null) {
          newChildClassMap[entry.key] = room;
        }
      }

      childClassroomMap.assignAll(newChildClassMap);
      myChildren.assignAll(students);

      if (myChildren.isNotEmpty) {
        final currentSelectedId = selectedChild.value?.id;
        final targetChild = myChildren.firstWhereOrNull((c) => c.id == currentSelectedId) ?? myChildren.first;
        await selectChild(targetChild);
      }
    } catch (e) {
      debugPrint('Error fetching children for classroom: $e');
    } finally {
      isLoadingParentData.value = false;
    }
  }

  Future<void> selectChild(UserModel child) async {
    selectedChild.value = child;
    final childId = child.id ?? '';

    if (childClassroomMap.containsKey(childId)) {
      _forceAssignSelectedClassroom(childClassroomMap[childId]);
      return;
    }

    selectedClassroom.value = null;
    isLoadingParentData.value = true;

    final runningYear = _institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';

    try {
      final admissionSnapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: child.id).where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').limit(1).get();

      if (admissionSnapshot.docs.isNotEmpty) {
        final admission = StudentAdmissionModel.fromFirestore(
          admissionSnapshot.docs.first,
        );
        if (admission.classroomId != null && admission.classroomId!.isNotEmpty) {
          final roomDoc = await dbRefs.classroomRef.doc(admission.classroomId).get();
          if (roomDoc.exists) {
            final room = ClassroomModel.fromFirestore(roomDoc);
            childClassroomMap[childId] = room;
            _forceAssignSelectedClassroom(room);
          }
        }
      }
    } catch (e) {
      debugPrint('Error fetching child classroom: $e');
    } finally {
      isLoadingParentData.value = false;
    }
  }

  void selectClassroom(ClassroomModel? classroom) {
    _forceAssignSelectedClassroom(classroom);
    updateUrl(classroom);
  }

  void updateUrl(ClassroomModel? classroom) {
    if (!_isCurrentlyOnClassroomRoute) return;
    try {
      final String path = classroom == null ? AppUrl.classroom : '${AppUrl.classroom}/${classroom.id}';
      if (_currentRouterLocation != path) {
        AppRoutes.router.go(path);
      }
    } catch (_) {}
  }

  Future<void> refreshData() async {
    final role = _userController.userData.value?.role;
    if (role == 'parent') {
      await fetchChildrenForParent();
    } else {
      await fetchClassrooms();
    }
  }
}
