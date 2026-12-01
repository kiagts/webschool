import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/controllers/classroom_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ClassroomFormController extends GetxController {
  final ClassroomModel? classroomData;
  ClassroomFormController({this.classroomData});

  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController nameController = TextEditingController();
  TextEditingController codeController = TextEditingController();
  final TextEditingController customRoleTitleController = TextEditingController();
  final TextEditingController studentOfficerIdInputController = TextEditingController();
  final TextEditingController candidateSearchController = TextEditingController();

  final RxString candidateSearchQuery = ''.obs;

  final imageUrl = Rx<String>('');
  final fileImage = Rxn<XFile>();
  final runningYears = RxList<String>([]);
  final selectedRunningYear = Rx<String?>(null);
  final selectedFaculty = Rx<FacultyModel?>(null);
  final selectedDepartment = Rx<DepartmentModel?>(null);
  final selectedTrackMajor = Rx<TrackMajorModel?>(null);
  final selectedSection = Rx<SectionModel?>(null);
  final selectedStudyYear = Rx<StudyYearModel?>(null);
  final isLoading = RxBool(false);

  // --- Dynamic Classroom Structure, Teams & Journal Officers ---
  final Rxn<UserModel> selectedHomeroomTeacher = Rxn<UserModel>();
  final RxList<ClassroomStructureMember> structureMembers = <ClassroomStructureMember>[].obs;
  final RxList<ClassroomTeam> classroomTeams = <ClassroomTeam>[].obs;
  final RxList<ClassroomJournalOfficer> journalOfficers = <ClassroomJournalOfficer>[].obs;

  final RxList<UserModel> availableTeachers = <UserModel>[].obs;
  final RxList<UserModel> availableStudents = <UserModel>[].obs;
  final RxBool isLoadingCandidates = false.obs;

  /// Template cepat jabatan struktur kelas (`key`, `title_key`, `level`, `type`, `journal`)
  static const List<Map<String, String>> presetStructureRoles = [
    {
      'title_key': 'homeroom_teacher_role',
      'role_key': 'homeroom_teacher',
      'level': '1',
      'type': 'teacher',
      'journal': 'false',
    },
    {
      'title_key': 'co_homeroom_teacher',
      'role_key': 'co_homeroom_teacher',
      'level': '2',
      'type': 'teacher',
      'journal': 'false',
    },
    {
      'title_key': 'pastoral_advisor',
      'role_key': 'pastoral_advisor',
      'level': '3',
      'type': 'teacher',
      'journal': 'false',
    },
    {
      'title_key': 'academic_advisor',
      'role_key': 'academic_advisor',
      'level': '4',
      'type': 'teacher',
      'journal': 'false',
    },
    {
      'title_key': 'captain_role',
      'role_key': 'captain',
      'level': '1',
      'type': 'student',
      'journal': 'true',
    },
    {
      'title_key': 'vice_captain_role',
      'role_key': 'vice_captain',
      'level': '2',
      'type': 'student',
      'journal': 'true',
    },
    {
      'title_key': 'secretary',
      'role_key': 'secretary',
      'level': '3',
      'type': 'student',
      'journal': 'true',
    },
    {
      'title_key': 'treasurer',
      'role_key': 'treasurer',
      'level': '4',
      'type': 'student',
      'journal': 'false',
    },
    {
      'title_key': 'academic_coordinator',
      'role_key': 'coordinator',
      'level': '5',
      'type': 'student',
      'journal': 'false',
    },
    {
      'title_key': 'cleanliness_coordinator',
      'role_key': 'coordinator',
      'level': '5',
      'type': 'student',
      'journal': 'false',
    },
    {
      'title_key': 'equipment_it_coordinator',
      'role_key': 'coordinator',
      'level': '5',
      'type': 'student',
      'journal': 'false',
    },
  ];

  /// Template cepat untuk Tim / Komite Kerja Kelas yang dapat dibentuk oleh Wali Kelas
  static const List<Map<String, String>> presetClassroomTeams = [
    {
      'name_key': 'team_preset_security_name',
      'category': 'security',
      'desc_key': 'team_preset_security_desc',
    },
    {
      'name_key': 'team_preset_religion_name',
      'category': 'religion',
      'desc_key': 'team_preset_religion_desc',
    },
    {
      'name_key': 'team_preset_cleanliness_name',
      'category': 'cleanliness',
      'desc_key': 'team_preset_cleanliness_desc',
    },
    {
      'name_key': 'team_preset_logistics_name',
      'category': 'logistics',
      'desc_key': 'team_preset_logistics_desc',
    },
    {
      'name_key': 'team_preset_academic_name',
      'category': 'academic',
      'desc_key': 'team_preset_academic_desc',
    },
    {
      'name_key': 'team_preset_wellbeing_name',
      'category': 'wellbeing',
      'desc_key': 'team_preset_wellbeing_desc',
    },
  ];

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    initData();
  }

  @override
  void onClose() {
    nameController.dispose();
    codeController.dispose();
    customRoleTitleController.dispose();
    studentOfficerIdInputController.dispose();
    candidateSearchController.dispose();
    super.onClose();
  }

  Future<void> initData() async {
    if (classroomData != null) {
      nameController.text = classroomData!.name ?? '';
      codeController.text = classroomData!.code ?? '';
      imageUrl.value = classroomData!.image ?? '';
      selectedRunningYear.value = classroomData!.runningYear;

      final List<ClassroomStructureMember> initialStruct = classroomData!.structureMembers.map((e) => e.copyWith()).toList();
      if (!initialStruct.any((m) => m.memberType == 'teacher') && classroomData!.homeroomTeacherName != null && classroomData!.homeroomTeacherName!.trim().isNotEmpty) {
        initialStruct.insert(
          0,
          ClassroomStructureMember(
            id: 'homeroom_legacy_${classroomData!.id ?? "cls"}',
            roleTitle: AppHelper.translate('homeroom_teacher_role'),
            roleKey: 'homeroom_teacher',
            level: 1,
            memberType: 'teacher',
            userId: classroomData!.homeroomTeacherId ?? '',
            userName: classroomData!.homeroomTeacherName!,
            userImage: classroomData!.homeroomTeacherImage,
            orderIndex: 0,
          ),
        );
      }
      structureMembers.assignAll(initialStruct);
      _sortAndReindexStructureMembers();
      classroomTeams.assignAll(
        classroomData!.classroomTeams.map((e) => e.copyWith()).toList(),
      );
      journalOfficers.assignAll(
        classroomData!.journalOfficers.map((e) => e.copyWith()).toList(),
      );

      if (institutionController.schoolSetting.value?.type == 'university') {
        if (classroomData!.facultyId != null && classroomData!.facultyId != '') {
          selectedFaculty.value = await fetchFacultyById(classroomData!.facultyId!);
        }
        if (classroomData!.departmentId != null && classroomData!.departmentId != '') {
          selectedDepartment.value = await fetchDepartmentById(classroomData!.departmentId!);
        }
      }
      if (classroomData!.trackMajorId != null && classroomData!.trackMajorId != '') {
        selectedTrackMajor.value = await fetchTrackMajorById(classroomData!.trackMajorId!);
      }
      if (classroomData!.sectionId != null && classroomData!.sectionId != '') {
        selectedSection.value = await fetchSectionById(classroomData!.sectionId!);
      }
      if (classroomData!.studyYearId != null && classroomData!.studyYearId != '') {
        selectedStudyYear.value = await fetchStudyYearById(classroomData!.studyYearId!);
      }
    }
    selectedRunningYear.value ??= institutionController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();

    await loadTeacherAndStudentCandidates();
  }

  Future<void> loadTeacherAndStudentCandidates() async {
    final classId = classroomData?.id ?? '';

    isLoadingCandidates.value = true;
    try {
      final String activeYear = selectedRunningYear.value ?? classroomData?.runningYear ?? institutionController.schoolSetting.value?.runningYear ?? fiEqualSafety;

      final String schoolId = dbRefs.schoolId.value ?? '';

      // Selalu muat seluruh Guru, Staff, & Kepala Sekolah di institusi (sesuai UserListController)
      final futures = <Future<dynamic>>[
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'teacher').get(),
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'staff').get(),
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'principal').get(),
      ];

      if (classId.isNotEmpty) {
        Query studentQuery = dbRefs.studentAdmissionRef;
        studentQuery = studentQuery.where('running_year', isEqualTo: activeYear);
        studentQuery = studentQuery.where('admission_status', isEqualTo: 'active');
        studentQuery = studentQuery.where('classroom_id', isEqualTo: classId);
        futures.add(studentQuery.get());
      }

      final res = await Future.wait(futures);
      final QuerySnapshot teacherSnap = res[0] as QuerySnapshot;
      final QuerySnapshot staffSnap = res[1] as QuerySnapshot;
      final QuerySnapshot principalSnap = res[2] as QuerySnapshot;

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

      final teachers = mergedTeachersAndStaffMap.values.toList()
        ..sort(
          (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
        );

      List<UserModel> students = [];
      if (classId.isNotEmpty && res.length > 3) {
        final studentSnap = res[3] as QuerySnapshot;
        final List<String> studentIds = studentSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc).userId ?? 'xxx').toSet().toList();
        if (studentIds.isNotEmpty) {
          students = await UserService.getUserByListId(studentIds);
          students.sort(
            (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
          );
        }
      }

      availableTeachers.assignAll(teachers);
      availableStudents.assignAll(students);

      if (classroomData?.homeroomTeacherId != null && classroomData!.homeroomTeacherId!.isNotEmpty) {
        selectedHomeroomTeacher.value = teachers.firstWhereOrNull(
          (t) => t.id == classroomData!.homeroomTeacherId,
        );
      }
    } catch (e) {
      debugPrint('Error loading teacher/student candidates: $e');
    } finally {
      isLoadingCandidates.value = false;
    }
  }

  // --- Dynamic Structure Role Operations ---
  void setHomeroomTeacher(UserModel? teacher) {
    selectedHomeroomTeacher.value = teacher;
    if (teacher == null) {
      structureMembers.removeWhere((m) => m.isPrimaryHomeroomRole);
      _recomputeStructureOrder();
      return;
    }
    final existingIdx = structureMembers.indexWhere(
      (m) => m.isPrimaryHomeroomRole,
    );
    final updatedMember = ClassroomStructureMember(
      id: existingIdx >= 0 ? structureMembers[existingIdx].id : 'role_${DateTime.now().microsecondsSinceEpoch}',
      roleTitle: existingIdx >= 0 ? structureMembers[existingIdx].roleTitle : AppHelper.translate('homeroom_teacher_role'),
      roleKey: 'homeroom_teacher',
      level: 1,
      memberType: 'teacher',
      userId: teacher.id ?? '',
      userName: teacher.name ?? '',
      userImage: teacher.image,
      userIdNumber: teacher.regId,
      orderIndex: 0,
      isJournalOfficer: false,
    );
    if (existingIdx >= 0) {
      structureMembers[existingIdx] = updatedMember;
    } else {
      structureMembers.insert(0, updatedMember);
    }
    _sortAndReindexStructureMembers();
  }

  void addStructureRole({
    required String roleTitle,
    required UserModel user,
    required String memberType,
    String? roleKey,
    int? level,
    bool isJournalOfficer = false,
  }) {
    final cleanTitle = roleTitle.trim();
    if (cleanTitle.isEmpty || (user.id ?? '').trim().isEmpty) return;

    final resolvedType = memberType == 'teacher' ? 'teacher' : 'student';
    final resolvedRoleKey = ClassroomStructureMember.normalizeRoleKey(
      roleKey,
      cleanTitle,
      resolvedType,
    );
    final resolvedLevel = (level != null && level > 0)
        ? level
        : ClassroomStructureMember.defaultLevelForKey(
            resolvedRoleKey,
            resolvedType,
          );

    final newMember = ClassroomStructureMember(
      id: 'role_${DateTime.now().microsecondsSinceEpoch}_${structureMembers.length}',
      roleTitle: cleanTitle,
      roleKey: resolvedRoleKey,
      level: resolvedLevel,
      memberType: resolvedType,
      userId: user.id!.trim(),
      userName: user.name ?? '',
      userImage: user.image,
      userIdNumber: user.regId,
      orderIndex: structureMembers.length,
      isJournalOfficer: resolvedType == 'student' && isJournalOfficer,
    );
    structureMembers.add(newMember);
    _sortAndReindexStructureMembers();

    if (resolvedType == 'teacher' && (resolvedRoleKey == 'homeroom_teacher' || selectedHomeroomTeacher.value == null)) {
      selectedHomeroomTeacher.value = user;
    }
    if (newMember.isJournalOfficer) {
      _ensureStudentInJournalOfficers(
        userId: newMember.userId,
        userName: newMember.userName,
        userImage: newMember.userImage,
        userIdNumber: newMember.userIdNumber,
        roleLabel: newMember.roleTitle,
      );
    }
  }

  void updateStructureRoleAt({
    required int index,
    required String roleTitle,
    required String roleKey,
    required int level,
    required String memberType,
    required UserModel user,
    required bool isJournalOfficer,
  }) {
    if (index < 0 || index >= structureMembers.length) return;
    final oldItem = structureMembers[index];
    final resolvedType = memberType == 'teacher' ? 'teacher' : 'student';
    final normalizedKey = ClassroomStructureMember.normalizeRoleKey(
      roleKey,
      roleTitle,
      resolvedType,
    );
    final effectiveLevel = level > 0
        ? level
        : ClassroomStructureMember.defaultLevelForKey(
            normalizedKey,
            resolvedType,
          );

    final updated = oldItem.copyWith(
      roleTitle: roleTitle.trim(),
      roleKey: normalizedKey,
      level: effectiveLevel,
      memberType: resolvedType,
      userId: user.id ?? '',
      userName: user.name ?? '',
      userImage: user.image,
      userIdNumber: user.regId,
      isJournalOfficer: resolvedType == 'student' && isJournalOfficer,
    );
    structureMembers[index] = updated;
    _sortAndReindexStructureMembers();

    if (updated.isPrimaryHomeroomRole) {
      selectedHomeroomTeacher.value = user;
    }
    if (updated.isJournalOfficer) {
      _ensureStudentInJournalOfficers(
        userId: updated.userId,
        userName: updated.userName,
        userImage: updated.userImage,
        userIdNumber: updated.userIdNumber,
        roleLabel: updated.roleTitle,
      );
    }
  }

  void updateStructureRoleTitle(
    int index,
    String newTitle, {
    String? roleKey,
    int? level,
  }) {
    if (index < 0 || index >= structureMembers.length) return;
    final item = structureMembers[index];
    structureMembers[index] = item.copyWith(
      roleTitle: newTitle.trim(),
      roleKey: roleKey,
      level: level,
    );
    if (item.isJournalOfficer) {
      final jIdx = journalOfficers.indexWhere((o) => o.userId == item.userId);
      if (jIdx >= 0 && newTitle.trim().isNotEmpty) {
        journalOfficers[jIdx] = journalOfficers[jIdx].copyWith(roleLabel: newTitle.trim());
      }
    }
    _sortAndReindexStructureMembers();
  }

  void updateStructureRoleMember(int index, UserModel newUser) {
    if (index < 0 || index >= structureMembers.length) return;
    final oldItem = structureMembers[index];
    final updated = oldItem.copyWith(
      userId: newUser.id ?? '',
      userName: newUser.name ?? '',
      userImage: newUser.image,
      userIdNumber: newUser.regId,
    );
    structureMembers[index] = updated;
    if (updated.isPrimaryHomeroomRole) {
      selectedHomeroomTeacher.value = newUser;
    }
    if (updated.isJournalOfficer) {
      _ensureStudentInJournalOfficers(
        userId: updated.userId,
        userName: updated.userName,
        userImage: updated.userImage,
        userIdNumber: updated.userIdNumber,
        roleLabel: updated.roleTitle,
      );
    }
  }

  void toggleStructureRoleJournalAccess(int index, bool enabled) {
    if (index < 0 || index >= structureMembers.length) return;
    final item = structureMembers[index];
    if (item.memberType != 'student') return;
    structureMembers[index] = item.copyWith(isJournalOfficer: enabled);
    if (enabled) {
      _ensureStudentInJournalOfficers(
        userId: item.userId,
        userName: item.userName,
        userImage: item.userImage,
        userIdNumber: item.userIdNumber,
        roleLabel: item.roleTitle,
      );
    }
  }

  void moveStructureRole(int index, int delta) {
    final target = index + delta;
    if (index < 0 || index >= structureMembers.length || target < 0 || target >= structureMembers.length) {
      return;
    }
    final item = structureMembers.removeAt(index);
    structureMembers.insert(target, item);
    _recomputeStructureOrder();
  }

  void removeStructureRoleAt(int index) {
    if (index < 0 || index >= structureMembers.length) return;
    final removed = structureMembers.removeAt(index);
    if (removed.isTeacherRole && (removed.isPrimaryHomeroomRole || selectedHomeroomTeacher.value?.id == removed.userId)) {
      final nextTeacher = structureMembers.firstWhereOrNull((m) => m.isPrimaryHomeroomRole) ?? structureMembers.firstWhereOrNull((m) => m.isTeacherRole);
      selectedHomeroomTeacher.value = nextTeacher != null
          ? availableTeachers.firstWhereOrNull(
                  (t) => t.id == nextTeacher.userId,
                ) ??
                UserModel(
                  id: nextTeacher.userId,
                  name: nextTeacher.userName,
                  image: nextTeacher.userImage,
                  regId: nextTeacher.userIdNumber,
                )
          : null;
    }
    _recomputeStructureOrder();
  }

  void _sortAndReindexStructureMembers() {
    final list = structureMembers.toList();
    list.sort((a, b) {
      if (a.isTeacherRole != b.isTeacherRole) {
        return a.isTeacherRole ? -1 : 1;
      }
      final cmpLevel = a.level.compareTo(b.level);
      if (cmpLevel != 0) return cmpLevel;
      final cmpDef =
          ClassroomStructureMember.defaultLevelForKey(
            a.roleKey,
            a.memberType,
          ).compareTo(
            ClassroomStructureMember.defaultLevelForKey(b.roleKey, b.memberType),
          );
      if (cmpDef != 0) return cmpDef;
      return a.orderIndex.compareTo(b.orderIndex);
    });
    for (int i = 0; i < list.length; i++) {
      list[i] = list[i].copyWith(orderIndex: i);
    }
    structureMembers.assignAll(list);
  }

  void _recomputeStructureOrder() {
    for (int i = 0; i < structureMembers.length; i++) {
      structureMembers[i] = structureMembers[i].copyWith(orderIndex: i);
    }
  }

  // --- Dynamic Classroom Teams / Committees Operations ---
  void saveClassroomTeam({
    int? editIndex,
    required String name,
    String? categoryKey,
    String description = '',
    bool isJournalOfficerTeam = false,
    required List<ClassroomTeamMember> members,
  }) {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return;

    final resolvedCategory = (categoryKey != null && categoryKey.trim().isNotEmpty) ? categoryKey.trim() : ClassroomTeam.inferCategoryKey(cleanName);

    final team = ClassroomTeam(
      id: (editIndex != null && editIndex >= 0 && editIndex < classroomTeams.length) ? classroomTeams[editIndex].id : 'team_${DateTime.now().microsecondsSinceEpoch}_${classroomTeams.length}',
      name: cleanName,
      categoryKey: resolvedCategory,
      description: description.trim(),
      orderIndex: editIndex ?? classroomTeams.length,
      isJournalOfficerTeam: isJournalOfficerTeam,
      members: members,
    );

    if (editIndex != null && editIndex >= 0 && editIndex < classroomTeams.length) {
      classroomTeams[editIndex] = team;
    } else {
      classroomTeams.add(team);
    }

    if (isJournalOfficerTeam) {
      for (final m in members) {
        _ensureStudentInJournalOfficers(
          userId: m.userId,
          userName: m.userName,
          userImage: m.userImage,
          userIdNumber: m.userIdNumber,
          roleLabel: m.isLeader ? '${AppHelper.translate("team_leader_short")} $cleanName' : cleanName,
        );
      }
    }
  }

  void removeClassroomTeamAt(int index) {
    if (index < 0 || index >= classroomTeams.length) return;
    classroomTeams.removeAt(index);
    for (int i = 0; i < classroomTeams.length; i++) {
      classroomTeams[i] = classroomTeams[i].copyWith(orderIndex: i);
    }
  }

  // --- Journal Officer Operations ---
  void _ensureStudentInJournalOfficers({
    required String userId,
    required String userName,
    String? userImage,
    String? userIdNumber,
    String? roleLabel,
  }) {
    if (userId.trim().isEmpty) return;
    final defaultLabel = AppHelper.translate('class_journal_officer');
    final cleanRoleLabel = (roleLabel != null && roleLabel.trim().isNotEmpty) ? roleLabel.trim() : defaultLabel;

    final currentUser = Get.isRegistered<UserController>() ? Get.find<UserController>().userData.value : null;
    final idx = journalOfficers.indexWhere((o) => o.userId == userId.trim());
    if (idx >= 0) {
      journalOfficers[idx] = journalOfficers[idx].copyWith(
        userName: userName,
        userImage: userImage,
        userIdNumber: userIdNumber,
        roleLabel: cleanRoleLabel,
      );
    } else {
      journalOfficers.add(
        ClassroomJournalOfficer(
          userId: userId.trim(),
          userName: userName,
          userImage: userImage,
          userIdNumber: userIdNumber,
          roleLabel: cleanRoleLabel,
          assignedById: currentUser?.id,
          assignedByName: currentUser?.name,
        ),
      );
    }
  }

  void addJournalOfficerFromStudent(
    UserModel student, {
    String? roleLabel,
  }) {
    final sid = student.id?.trim() ?? '';
    if (sid.isEmpty) return;
    final structRole = structureMembers
        .firstWhereOrNull(
          (m) => m.userId == sid && m.roleTitle.trim().isNotEmpty,
        )
        ?.roleTitle;
    _ensureStudentInJournalOfficers(
      userId: sid,
      userName: student.name ?? '',
      userImage: student.image,
      userIdNumber: student.regId,
      roleLabel: structRole ?? roleLabel,
    );
  }

  bool addJournalOfficerByCodeOrId(String rawQuery, BuildContext context) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return false;

    final matched = availableStudents.firstWhereOrNull(
      (s) => (s.id ?? '').toLowerCase() == q || (s.regId ?? '').toLowerCase() == q || (s.name ?? '').toLowerCase() == q,
    );

    if (matched == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('student_or_officer_not_found_by_barcode'),
      );
      return false;
    }

    addJournalOfficerFromStudent(matched);
    studentOfficerIdInputController.clear();
    AppSnackbar.success(
      context,
      '${matched.name ?? AppHelper.translate("student")} ${AppHelper.translate("added_as_journal_officer")}',
    );
    return true;
  }

  void updateJournalOfficerRoleLabel(String userId, String newLabel) {
    final idx = journalOfficers.indexWhere((o) => o.userId == userId);
    if (idx < 0) return;
    journalOfficers[idx] = journalOfficers[idx].copyWith(
      roleLabel: newLabel.trim().isEmpty ? AppHelper.translate('class_journal_officer') : newLabel.trim(),
    );
  }

  void removeJournalOfficer(String userId) {
    journalOfficers.removeWhere((o) => o.userId == userId);
    for (int i = 0; i < structureMembers.length; i++) {
      if (structureMembers[i].userId == userId && structureMembers[i].isJournalOfficer) {
        structureMembers[i] = structureMembers[i].copyWith(isJournalOfficer: false);
      }
    }
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -4; i <= 4; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      runningYears.add('$startYear-$endYear');
    }
  }

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  Future<List<FacultyModel>> fetchFaculties() async {
    QuerySnapshot snapshot = await dbRefs.facultyRef.get();
    return snapshot.docs.map((doc) => FacultyModel.fromFirestore(doc)).toList();
  }

  Future<FacultyModel?> fetchFacultyById(String id) async {
    DocumentSnapshot doc = await dbRefs.facultyRef.doc(id).get();
    return doc.exists ? FacultyModel.fromFirestore(doc) : null;
  }

  Future<List<DepartmentModel>> fetchDepartments() async {
    if (institutionController.schoolSetting.value?.type != 'university' || selectedFaculty.value == null) {
      return [];
    }
    QuerySnapshot snapshot = await dbRefs.departmentsRef.where('faculty_id', isEqualTo: selectedFaculty.value!.id).get();
    return snapshot.docs.map((doc) => DepartmentModel.fromFirestore(doc)).toList();
  }

  Future<DepartmentModel?> fetchDepartmentById(String id) async {
    DocumentSnapshot doc = await dbRefs.departmentsRef.doc(id).get();
    return doc.exists ? DepartmentModel.fromFirestore(doc) : null;
  }

  Future<List<TrackMajorModel>> fetchTrackMajors() async {
    if (institutionController.schoolSetting.value?.type == 'university') {
      if (selectedDepartment.value == null) return [];
      QuerySnapshot snapshot = await dbRefs.trackMajorRef.where('faculty_id', isEqualTo: selectedFaculty.value!.id).where('department_id', isEqualTo: selectedDepartment.value!.id).get();
      return snapshot.docs.map((doc) => TrackMajorModel.fromFirestore(doc)).toList();
    } else {
      QuerySnapshot snapshot = await dbRefs.trackMajorRef.get();
      return snapshot.docs.map((doc) => TrackMajorModel.fromFirestore(doc)).toList();
    }
  }

  Future<TrackMajorModel?> fetchTrackMajorById(String id) async {
    DocumentSnapshot doc = await dbRefs.trackMajorRef.doc(id).get();
    return doc.exists ? TrackMajorModel.fromFirestore(doc) : null;
  }

  Future<List<SectionModel>> fetchSections() async {
    Query query = dbRefs.sectionRef;
    if (institutionController.schoolSetting.value?.type == 'university') {
      if (selectedFaculty.value != null) {
        query = query.where('faculty_id', isEqualTo: selectedFaculty.value!.id);
      }
      if (selectedDepartment.value != null) {
        query = query.where(
          'department_id',
          isEqualTo: selectedDepartment.value!.id,
        );
      }
    }
    query = query.where(
      'track_major_id',
      isEqualTo: selectedTrackMajor.value?.id ?? 'xxx',
    );
    QuerySnapshot snapshot = await query.get();
    return snapshot.docs.map((doc) => SectionModel.fromFirestore(doc)).toList();
  }

  Future<SectionModel?> fetchSectionById(String id) async {
    DocumentSnapshot doc = await dbRefs.sectionRef.doc(id).get();
    return doc.exists ? SectionModel.fromFirestore(doc) : null;
  }

  Future<List<StudyYearModel>> fetchStudyYears() async {
    QuerySnapshot snapshot = await dbRefs.studyYearRef.get();
    return snapshot.docs.map((doc) => StudyYearModel.fromFirestore(doc)).toList();
  }

  Future<StudyYearModel?> fetchStudyYearById(String id) async {
    DocumentSnapshot doc = await dbRefs.studyYearRef.doc(id).get();
    return doc.exists ? StudyYearModel.fromFirestore(doc) : null;
  }

  void clearData() {
    nameController.clear();
    codeController.clear();
    imageUrl.value = '';
    fileImage.value = null;
    selectedRunningYear.value = institutionController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
    selectedFaculty.value = null;
    selectedDepartment.value = null;
    selectedTrackMajor.value = null;
    selectedSection.value = null;
    selectedStudyYear.value = null;
    selectedHomeroomTeacher.value = null;
    structureMembers.clear();
    classroomTeams.clear();
    journalOfficers.clear();
  }

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('fill_required_field').toSentenceCase(),
        );
      }
      return;
    }
    if (selectedRunningYear.value == null) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('select_running_year').toSentenceCase(),
        );
      }
      return;
    }
    if (institutionController.schoolSetting.value?.type == 'university') {
      if (selectedFaculty.value == null) {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            AppHelper.translate('select_faculty').toSentenceCase(),
          );
        }
        return;
      }
      if (selectedDepartment.value == null) {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            AppHelper.translate('select_department').toSentenceCase(),
          );
        }
        return;
      }
    }
    if (selectedTrackMajor.value == null) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('select_track_major').toSentenceCase(),
        );
      }
      return;
    }
    if (selectedSection.value == null) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('select_section').toSentenceCase(),
        );
      }
      return;
    }
    if (selectedStudyYear.value == null) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('select_study_year').toSentenceCase(),
        );
      }
      return;
    }

    isLoading.value = true;
    DocumentReference ref = dbRefs.classroomRef.doc(classroomData?.id);

    if (fileImage.value != null) {
      await uploadImage();
    }

    // Ambil wali kelas langsung dari structureMembers agar bila dihapus tidak tertinggal dari selectedHomeroomTeacher lama
    final teacherFromStruct = structureMembers.firstWhereOrNull((m) => m.isPrimaryHomeroomRole) ?? structureMembers.firstWhereOrNull((m) => m.memberType == 'teacher');
    final String? homeroomId = teacherFromStruct?.userId;
    final String? homeroomName = teacherFromStruct?.userName;
    final String? homeroomImg = teacherFromStruct?.userImage;

    final Set<String> allOfficerIds = {
      ...journalOfficers.map((o) => o.userId).where((id) => id.isNotEmpty),
      ...structureMembers.where((m) => m.isJournalOfficer && m.userId.isNotEmpty).map((m) => m.userId),
      for (final t in classroomTeams)
        if (t.isJournalOfficerTeam) ...t.members.map((m) => m.userId).where((id) => id.isNotEmpty),
    };

    ClassroomModel dataClassroom = ClassroomModel(
      id: ref.id,
      name: nameController.text.trim(),
      code: codeController.text.trim(),
      searchIndex: AppHelper.searchIndexGenerator(nameController.text.trim()),
      image: imageUrl.value,
      runningYear: selectedRunningYear.value,
      status: 'active',
      facultyId: selectedFaculty.value?.id,
      departmentId: selectedDepartment.value?.id,
      trackMajorId: selectedTrackMajor.value!.id,
      sectionId: selectedSection.value!.id,
      studyYearId: selectedStudyYear.value!.id,
      homeroomTeacherId: homeroomId,
      homeroomTeacherName: homeroomName,
      homeroomTeacherImage: homeroomImg,
      structureMembers: structureMembers.toList(),
      classroomTeams: classroomTeams.toList(),
      journalOfficerIds: allOfficerIds.toList(),
      journalOfficers: journalOfficers.toList(),
    );

    try {
      if (classroomData == null) {
        await ref.set(dataClassroom.toFirestore());
        if (Get.isRegistered<ClassroomController>()) {
          Get.find<ClassroomController>().fetchClassrooms();
        }
        if (context.mounted) {
          AppSnackbar.success(
            context,
            AppHelper.translate('classroom_added_successfully').toSentenceCase(),
          );
        }
        clearData();
      } else {
        await ref.set(
          dataClassroom.toFirestore(exceptNull: true),
          SetOptions(merge: true),
        );
        if (Get.isRegistered<ClassroomController>()) {
          Get.find<ClassroomController>().fetchClassrooms();
        }
        if (context.mounted) {
          AppSnackbar.success(
            context,
            AppHelper.translate('classroom_updated_successfully').toSentenceCase(),
          );
          AppRoutes.goBack(context: context);
        }
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = '${dbRefs.schoolId}/classroom/$fileName$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(
      file: fileImage.value!,
      path: uploadPath,
      contentType: 'image/jpeg',
    );
    if (uploadTasks != null) {
      imageUrl.value = await uploadTasks.ref.getDownloadURL();
    }
  }
}
