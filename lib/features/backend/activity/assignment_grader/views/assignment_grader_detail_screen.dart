import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/activity/assignment_grader/views/assignment_grader_management_screen.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/error_screen.dart';

import 'assignment_grader_submission_screen.dart';

class AssignmentGraderDetailScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;
  const AssignmentGraderDetailScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<AssignmentGraderDetailScreen> createState() => _AssignmentGraderDetailScreenState();
}

class _AssignmentGraderDetailScreenState extends State<AssignmentGraderDetailScreen> {
  final Rxn<UserModel> user = Get.find<UserController>().userData;
  @override
  Widget build(BuildContext context) {
    if (user.value?.role == 'admin' || user.value?.role == 'teacher') {
      return AssignmentGraderManagementScreen(activity: widget.activity, classroomId: widget.classroomId, programId: widget.programId);
    } else if (user.value?.role == 'student') {
      return AssignmentGraderSubmissionScreen(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
      );
    }
    return ErrorScreen();
  }
}
