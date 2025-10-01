import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/config/routes/app_url.dart';

class ClassroomController extends GetxController {
  final BuildContext context;
  ClassroomController({required this.context});

  final UserController _userController = Get.find<UserController>();
  final classrooms = RxList<ClassroomModel>();
  final selectedClassroom = Rxn<ClassroomModel>();
  final isLoading = RxBool(true);

  @override
  void onReady() {
    super.onReady();
    fetchClassrooms();
  }

  Future<void> fetchClassrooms() async {
    try {
      isLoading.value = true;
      List<ClassroomModel> fetchedClassrooms = [];
      final user = _userController.userData.value;

      if (user?.role == 'admin') {
        fetchedClassrooms = await AcademyService.getClassroom('');
      } else if (user?.role == 'teacher') {
        fetchedClassrooms = await AcademyService.getTeacherClassroom(user?.id ?? 'xxx');
      } else if (user?.role == 'student') {
        fetchedClassrooms = await AcademyService.getStudentClassroom(user?.id ?? 'xxx');
      }

      fetchedClassrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classrooms.assignAll(fetchedClassrooms);

      // Check for classId in the URL path parameters
      final state = GoRouterState.of(context);
      final classId = state.pathParameters['classId'];
      if (classId != null) {
        final selected = classrooms.firstWhereOrNull((classroom) => classroom.id == classId);
        if (selected != null) {
          selectedClassroom.value = selected;
        } else if (user?.role == 'student' && classrooms.isNotEmpty) {
          selectedClassroom.value = classrooms.first;
          updateUrl(classrooms.first);
        }
      } else if (user?.role == 'student' && classrooms.isNotEmpty) {
        selectedClassroom.value = classrooms.first;
        updateUrl(classrooms.first);
      }
    } catch (e) {
      debugPrint('Error fetching classrooms: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void selectClassroom(ClassroomModel classroom) {
    selectedClassroom.value = classroom;
    updateUrl(classroom);
  }

  void updateUrl(ClassroomModel classroom) {
    final path = '${AppUrl.classroom}/${classroom.id}';
    GoRouter.of(context).go(path);
  }
}
