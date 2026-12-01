import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class TaskManagementController extends GetxController {
  final Activity activity;
  final String classroomId;
  final String programId;

  TaskManagementController({
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  final UserController userController = Get.find<UserController>();
  final FirestoreReferences _firestoreRef = Get.find<FirestoreReferences>();
  final RxList<TaskSubmission> submissions = <TaskSubmission>[].obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final isStudentLoaded = RxBool(false);
  final RxList<UserModel> students = <UserModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    if (activity.type != ActivityType.task) {
      errorMessage.value = 'Invalid activity type';
      return;
    }
    loadSubmissions();
    loadStudents();
  }

  Future<void> loadStudents() async {
    try {
      students.assignAll(await UserService.getStudentByClass(classroomId));
      students.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      isStudentLoaded.value = true;
    } catch (e) {
      errorMessage.value = 'Error loading students: $e';
    }
  }

  Future<void> loadSubmissions() async {
    try {
      final submissionSnapshot = await _firestoreRef.taskSubmissionsRef.where('activityId', isEqualTo: activity.id).where('classroomId', isEqualTo: classroomId).get();
      submissions.value = submissionSnapshot.docs.map((doc) => TaskSubmission.fromFirestore(doc)).toList();
    } catch (e) {
      errorMessage.value = 'Error loading submissions: $e';
    }
  }

  Future<void> deleteSubmission(TaskSubmission submission, BuildContext context) async {
    if (!isTeacherOrAdmin()) {
      errorMessage.value = 'Only teachers or admins can delete submissions';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return;
    }
    isLoading.value = true;
    try {
      await _firestoreRef.taskSubmissionsRef.doc(submission.id).delete();
      submissions.removeWhere((s) => s.id == submission.id);
      if (context.mounted) {
        AppSnackbar.success(context, 'Submission deleted');
      }
    } catch (e) {
      errorMessage.value = 'Error deleting submission: $e';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteAllSubmissions(BuildContext context) async {
    if (!isTeacherOrAdmin()) {
      errorMessage.value = 'Only teachers or admins can delete submissions';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return;
    }

    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(
          AppHelper.translate("confirm_deletion"),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        content: Text(
          AppHelper.translate("confirm_delete_all_submissions"),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              AppHelper.translate("cancel"),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              AppHelper.translate("delete_label"),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    isLoading.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      final submissionSnapshot = await _firestoreRef.taskSubmissionsRef.where('activityId', isEqualTo: activity.id).get();
      for (var doc in submissionSnapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      submissions.clear();
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate("all_submissions_deleted"));
      }
    } catch (e) {
      errorMessage.value = 'Error deleting submissions: $e';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
    } finally {
      isLoading.value = false;
    }
  }

  bool isTeacherOrAdmin() {
    final user = userController.userData.value;
    return user != null && (user.role == 'teacher' || user.role == 'admin');
  }
}
