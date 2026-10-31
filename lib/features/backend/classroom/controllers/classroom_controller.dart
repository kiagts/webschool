import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

class ClassroomController extends GetxController {
  final BuildContext context;
  ClassroomController({required this.context});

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

  // --- Workers & Tracking ---
  Worker? _userWorker;
  String? _lastUserId;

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
      isLoading.value = true;
      isLoadingParentData.value = true;
      _lastUserId = null;
      return;
    }

    if (newId == _lastUserId) {
      return;
    }

    _lastUserId = newId;

    if (user!.role == 'parent') {
      isLoading.value = false;
      fetchChildrenForParent();
    } else {
      fetchClassrooms();
    }
  }

  // --- Teacher / Student / Admin / Principal Logic ---
  Future<void> fetchClassrooms() async {
    try {
      isLoading.value = true;
      List<ClassroomModel> fetchedClassrooms = [];
      final user = _userController.userData.value;
      final role = user?.role ?? '';

      if (role == 'admin' || role == 'principal') {
        fetchedClassrooms = await AcademyService.getClassroom();
      } else if (role == 'teacher') {
        fetchedClassrooms = await AcademyService.getTeacherClassroom(user?.id ?? 'xxx');
      } else if (role == 'student') {
        fetchedClassrooms = await AcademyService.getStudentClassroom(user?.id ?? 'xxx');
      }

      fetchedClassrooms.sort(
        (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
      );
      classrooms.assignAll(fetchedClassrooms);

      String? classId;
      try {
        final state = GoRouterState.of(context);
        classId = state.pathParameters['classId'];
      } catch (_) {}

      if (classId != null) {
        final selected = classrooms.firstWhereOrNull((classroom) => classroom.id == classId);
        if (selected != null) {
          selectedClassroom.value = selected;
        }
      } else if (classrooms.length == 1) {
        selectedClassroom.value = classrooms.first;
        updateUrl(classrooms.first);
      } else if (role == 'student' && classrooms.isNotEmpty) {
        selectedClassroom.value = classrooms.first;
        updateUrl(classrooms.first);
      } else if (selectedClassroom.value != null) {
        final refreshed = classrooms.firstWhereOrNull((c) => c.id == selectedClassroom.value?.id);
        selectedClassroom.value = refreshed;
      }
    } catch (e) {
      debugPrint('Error fetching classrooms: $e');
    } finally {
      isLoading.value = false;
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
      selectedClassroom.value = childClassroomMap[childId];
      return;
    }

    selectedClassroom.value = null;
    isLoadingParentData.value = true;

    final runningYear = _institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';

    try {
      final admissionSnapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: child.id).where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').limit(1).get();

      if (admissionSnapshot.docs.isNotEmpty) {
        final admission = StudentAdmissionModel.fromFirestore(admissionSnapshot.docs.first);
        if (admission.classroomId != null && admission.classroomId!.isNotEmpty) {
          final roomDoc = await dbRefs.classroomRef.doc(admission.classroomId).get();
          if (roomDoc.exists) {
            final room = ClassroomModel.fromFirestore(roomDoc);
            childClassroomMap[childId] = room;
            selectedClassroom.value = room;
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
    selectedClassroom.value = classroom;
    updateUrl(classroom);
  }

  void updateUrl(ClassroomModel? classroom) {
    try {
      final String path = classroom == null ? AppUrl.classroom : '${AppUrl.classroom}/${classroom.id}';
      GoRouter.of(context).go(path);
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
