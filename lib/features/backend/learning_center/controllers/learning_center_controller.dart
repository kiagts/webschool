import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../helper/learning_center_helper.dart';

class LearningCenterController extends GetxController {
  final UserController _userController = Get.find<UserController>();
  final RxList<LearningCenter> learningCenters = <LearningCenter>[].obs;
  final TextEditingController searchController = TextEditingController();
  final RxBool isLoading = true.obs;
  final selectedTab = RxString('all');
  final selectedId = RxnString();

  String? get userRole => _userController.userData.value?.role;

  @override
  void onReady() {
    // TODO: implement onReady
    super.onReady();
    fetchLearningCenters(context: AppRoutes.rootNavigatorKey.currentContext!);
  }

  Future<void> fetchLearningCenters({BuildContext? context}) async {
    try {
      isLoading.value = true;
      List<LearningCenter> fetchedLearningCenters = [];
      final user = _userController.userData.value;
      if (user?.role == 'admin') {
        fetchedLearningCenters = await LearningCenterHelper.getLearningCenters('');
      } else if (user?.role == 'teacher') {
        fetchedLearningCenters = await LearningCenterHelper.getTeacherLearningCenters(user?.id ?? 'xxx');
      } else if (user?.role == 'student') {
        fetchedLearningCenters = await LearningCenterHelper.getStudentLearningCenters(user?.id ?? 'xxx');
      }

      fetchedLearningCenters.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      learningCenters.assignAll(fetchedLearningCenters);
    } catch (e) {
      if (context != null && context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_fetch_learning_centers'));
      }
      debugPrint('Error fetching learning centers: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void filterList() {}
}
