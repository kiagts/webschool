import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'task_management_screen.dart';
import 'task_submission_screen.dart';

class TaskDetailScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;

  const TaskDetailScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  final Rxn<UserModel> user = Get.find<UserController>().userData;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final role = user.value?.role;
      if (role == null) {
        return const Scaffold(body: Center(child: LoadingAnimationWidget()));
      } else if (role == 'student') {
        return TaskSubmissionScreen(
          activity: widget.activity,
          classroomId: widget.classroomId,
          programId: widget.programId,
        );
      } else if (role == 'admin' || role == 'teacher') {
        return TaskManagementScreen(
          activity: widget.activity,
          classroomId: widget.classroomId,
          programId: widget.programId,
        );
      } else {
        return Scaffold(
          body: Center(
            child: Text(AppHelper.translate('unauthorized_access')),
          ),
        );
      }
    });
  }
}
