import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/error_screen.dart';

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
    if (user.value?.role == 'admin' || user.value?.role == 'teacher') {
      return TaskManagementScreen(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
      );
    } else if (user.value?.role == 'student') {
      return TaskSubmissionScreen(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
      );
    }
    return const ErrorScreen();
  }
}
