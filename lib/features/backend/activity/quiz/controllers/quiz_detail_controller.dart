import 'package:get/get.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class QuizDetailController extends GetxController {
  final Activity activity;
  final String classroomId;
  final String programId;

  QuizDetailController({
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    if (activity.type != ActivityType.quiz) {
      errorMessage.value = 'Invalid activity type';
      AppSnackbar.error(Get.context!, errorMessage.value);
      return;
    }
    // No additional data loading required as quiz details are provided via activity
    isLoading.value = false;
  }
}
