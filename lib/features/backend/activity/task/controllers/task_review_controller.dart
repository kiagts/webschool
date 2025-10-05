import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class TaskReviewController extends GetxController {
  final Activity activity;
  final String classroomId;
  final String programId;
  final TaskSubmission submission;

  TaskReviewController({
    required this.activity,
    required this.classroomId,
    required this.programId,
    required this.submission,
  });

  final UserController userController = Get.find<UserController>();
  final FirestoreReferences firestoreRef = Get.find<FirestoreReferences>();
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxString selectedStatus = 'pending'.obs;
  final RxList<UserModel> students = <UserModel>[].obs;
  final RxList<Map<String, dynamic>> rubrics = <Map<String, dynamic>>[].obs;
  final RxString feedback = ''.obs;

  @override
  void onInit() {
    super.onInit();
    if (activity.type != ActivityType.task) {
      errorMessage.value = 'Invalid activity type';
      return;
    }
    rubrics.assignAll(submission.rubrics ?? activity.taskRubric?.map((rubric) => Map<String, dynamic>.from(rubric)) ?? []);
    feedback.value = submission.feedback ?? '';
    selectedStatus.value = submission.status ?? 'pending';
    loadStudents();
  }

  Future<void> loadStudents() async {
    try {
      final studentList = await UserService.getUserByListId(submission.studentIds ?? []);
      students.assignAll(studentList);
    } catch (e) {
      errorMessage.value = 'Error loading students: $e';
    }
  }

  bool isTeacherOrAdmin() {
    final user = userController.userData.value;
    return user != null && (user.role == 'teacher' || user.role == 'admin');
  }

  Future<TaskSubmission?> updateSubmission(BuildContext context) async {
    if (!isTeacherOrAdmin()) {
      errorMessage.value = 'Only teachers or admins can revise submissions';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return null;
    }

    isLoading.value = true;
    try {
      final updatedSubmission = submission.copyWith(
        status: selectedStatus.value,
        rubrics: rubrics.toList(),
        feedback: feedback.value.isNotEmpty ? feedback.value : null,
        reviewedAt: Timestamp.now(),
      );

      await firestoreRef.taskSubmissionsRef.doc(submission.id).update(updatedSubmission.toFirestore());
      if (context.mounted) {
        AppSnackbar.success(context, 'Submission updated successfully');
      }
      AppRoutes.goBack(context: context);
      return updatedSubmission;
    } catch (e) {
      errorMessage.value = 'Error updating submission: $e';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  void updateRubricPoints(int index, int points) {
    if (index >= 0 && index < rubrics.length) {
      rubrics[index] = {...rubrics[index], 'points': points};
      rubrics.refresh();
    }
  }
}
