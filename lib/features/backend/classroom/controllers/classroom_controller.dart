import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class ClassroomController extends GetxController {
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
        selectedClassroom.value = fetchedClassrooms.firstOrNull;
      }

      fetchedClassrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classrooms.assignAll(fetchedClassrooms);
    } catch (e) {
      debugPrint('Error fetching classrooms: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
