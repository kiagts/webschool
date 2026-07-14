import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

class ClassroomController extends GetxController {
  final BuildContext context;
  ClassroomController({required this.context});

  final UserController _userController = Get.find<UserController>();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  // Access institution settings for running year
  InstitutionSettingController? get _institutionSettingController {
    if (Get.isRegistered<InstitutionSettingController>()) {
      return Get.find<InstitutionSettingController>();
    }
    return null;
  }

  final classrooms = RxList<ClassroomModel>();
  final selectedClassroom = Rxn<ClassroomModel>();
  final isLoading = RxBool(true);

  // --- Parent Specific State ---
  final RxList<UserModel> myChildren = <UserModel>[].obs;
  final Rxn<UserModel> selectedChild = Rxn<UserModel>();
  final RxBool isLoadingParentData = false.obs;

  // --- Workers & Tracking ---
  Worker? _userWorker;
  String? _lastUserId;

  @override
  void onInit() {
    super.onInit();
    // Memantau perubahan userData dari UserController
    _userWorker = ever(_userController.userData, _handleUserChange);
  }

  @override
  void onReady() {
    super.onReady();
    // Panggil manual saat pertama kali controller siap
    _handleUserChange(_userController.userData.value);
  }

  @override
  void onClose() {
    _userWorker?.dispose();
    super.onClose();
  }

  void _handleUserChange(UserModel? user) {
    final newId = user?.id;

    // 1. Jika data user atau ID masih null (belum kelar init / logout)
    if (newId == null) {
      debugPrint("ClassroomController: Menunggu userData siap...");
      isLoading.value = true;
      isLoadingParentData.value = true;
      _lastUserId = null;
      return;
    }

    // 2. Filter: Jika ID baru sama dengan ID sebelumnya, skip proses fetch.
    // Ini mencegah re-fetch ke Firestore jika hanya sekadar nama/foto profil yang update.
    if (newId == _lastUserId) {
      return;
    }

    // 3. Update track ID dan jalankan fetch
    _lastUserId = newId;
    debugPrint("ClassroomController: Menjalankan fetch untuk user ID: $newId dengan role: ${user?.role}");

    if (user!.role == 'parent') {
      isLoading.value = false; // Matikan default loading untuk UI parent
      fetchChildrenForParent();
    } else {
      fetchClassrooms();
    }
  }

  // --- Teacher/Student/Admin Logic ---
  Future<void> fetchClassrooms() async {
    print('fetching.classroom');

    try {
      isLoading.value = true;
      List<ClassroomModel> fetchedClassrooms = [];
      final user = _userController.userData.value;

      if (user?.role == 'admin') {
        fetchedClassrooms = await AcademyService.getClassroom();
      } else if (user?.role == 'teacher') {
        fetchedClassrooms = await AcademyService.getTeacherClassroom(user?.id ?? 'xxx');
      } else if (user?.role == 'student') {
        fetchedClassrooms = await AcademyService.getStudentClassroom(user?.id ?? 'xxx');
      }

      print(fetchedClassrooms.length);

      fetchedClassrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classrooms.assignAll(fetchedClassrooms);

      // Check for classId in the URL path parameters
      final state = GoRouterState.of(context);
      final classId = state.pathParameters['classId'];

      // AUTO SELECT LOGIC
      if (classId != null) {
        final selected = classrooms.firstWhereOrNull((classroom) => classroom.id == classId);
        if (selected != null) {
          selectedClassroom.value = selected;
        }
      }
      // If there is EXACTLY one classroom, auto-select it regardless of role
      else if (classrooms.length == 1) {
        selectedClassroom.value = classrooms.first;
        updateUrl(classrooms.first);
      }
      // Fallback for students (existing logic) or default selection
      else if (user?.role == 'student' && classrooms.isNotEmpty) {
        selectedClassroom.value = classrooms.first;
        updateUrl(classrooms.first);
      }
    } catch (e) {
      debugPrint('Error fetching classrooms: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // --- Parent Logic ---
  Future<void> fetchChildrenForParent() async {
    final parentId = _userController.userData.value?.id;
    if (parentId == null) return;

    isLoadingParentData.value = true;
    try {
      // 1. Get Parent-Student Relations
      final relationSnapshot = await dbRefs.studentParentRef.where('parent_id', isEqualTo: parentId).get();

      final relations = relationSnapshot.docs.map((doc) => StudentParentModel.fromFirestore(doc)).toList();

      final studentIds = relations.map((r) => r.studentId).where((id) => id != null && id.isNotEmpty).toList();

      // 2. Fetch Student User Models
      if (studentIds.isNotEmpty) {
        final students = await FirebaseService.getItemsByListId<UserModel>(
          collectionRef: dbRefs.userRef,
          listIds: studentIds,
          fromFirestore: UserModel.fromFirestore,
        );

        myChildren.value = students;

        // Select first child automatically if none selected
        if (myChildren.isNotEmpty && selectedChild.value == null) {
          selectChild(myChildren.first);
        }
      }
    } catch (e) {
      debugPrint("Error fetching children for classroom: $e");
    } finally {
      isLoadingParentData.value = false;
    }
  }

  Future<void> selectChild(UserModel child) async {
    selectedChild.value = child;
    selectedClassroom.value = null; // Clear current view while loading
    isLoadingParentData.value = true; // Nyalakan loading untuk mencegah UI flickering

    final runningYear = _institutionSettingController?.schoolSetting.value?.runningYear ?? '2025-2026';

    try {
      // 1. Find Active Admission for this child
      final admissionSnapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: child.id).where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').limit(1).get();

      if (admissionSnapshot.docs.isNotEmpty) {
        final admission = StudentAdmissionModel.fromFirestore(admissionSnapshot.docs.first);

        // 2. Fetch the Classroom details
        if (admission.classroomId != null) {
          final roomDoc = await dbRefs.classroomRef.doc(admission.classroomId).get();
          if (roomDoc.exists) {
            selectedClassroom.value = ClassroomModel.fromFirestore(roomDoc);
          }
        }
      }
    } catch (e) {
      debugPrint("Error fetching child classroom: $e");
    } finally {
      isLoadingParentData.value = false; // Matikan loading
    }
  }

  void selectClassroom(ClassroomModel? classroom) {
    selectedClassroom.value = classroom;
    updateUrl(classroom);
  }

  void updateUrl(ClassroomModel? classroom) {
    String path = '';

    if (classroom == null) {
      path = AppUrl.classroom;
    } else {
      path = '${AppUrl.classroom}/${classroom.id}';
    }

    GoRouter.of(context).go(path);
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
