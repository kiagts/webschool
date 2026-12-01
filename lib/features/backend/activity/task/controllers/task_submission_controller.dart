import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/services/app_service.dart'; // Import AppService

class TaskSubmissionController extends GetxController {
  final Activity activity;
  final String classroomId;
  final String programId;

  TaskSubmissionController({
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();
  final FirestoreReferences firestoreRef = Get.find<FirestoreReferences>();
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
    if (isGroupTask()) {
      loadGroupStudents();
    }
  }

  bool isGroupTask() {
    return activity.taskIsGroupTask?[classroomId] ?? false;
  }

  Future<bool> isSubmissionWindowOpen() async {
    final currentTime = await AppService.getInternetTime();
    if (currentTime == null) {
      errorMessage.value = 'Unable to fetch current time';
      return false;
    }

    final startTime = activity.classSchedules?[classroomId]?['startTime'];
    final endTime = activity.classSchedules?[classroomId]?['endTime'];

    if (startTime == null || endTime == null) {
      errorMessage.value = 'Invalid schedule configuration';
      return false;
    }

    final startDateTime = startTime.toDate();
    final endDateTime = endTime.toDate();

    return currentTime.isAfter(startDateTime) && currentTime.isBefore(endDateTime);
  }

  Future<void> loadGroupStudents() async {
    try {
      isLoading.value = true;
      final user = userController.userData.value;
      if (user == null) {
        errorMessage.value = 'User not authenticated';
        return;
      }
      final groupAssignments = activity.taskGroups?[classroomId] ?? [];
      final userGroup = groupAssignments.firstWhereOrNull(
        (group) => group.leaderId == user.id || group.memberIds.contains(user.id),
      );
      if (userGroup == null) {
        isStudentLoaded.value = true;
        return;
      }
      final studentIds = {userGroup.leaderId, ...userGroup.memberIds}.toList();
      students.assignAll(await UserService.getUserByListId(studentIds));
      students.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      isStudentLoaded.value = true;
    } catch (e) {
      errorMessage.value = 'Error loading group students: $e';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadSubmissions() async {
    try {
      isLoading.value = true;
      final submissionSnapshot = await firestoreRef.taskSubmissionsRef.where('activityId', isEqualTo: activity.id).where('classroomId', isEqualTo: classroomId).get();
      submissions.value = submissionSnapshot.docs.map((doc) => TaskSubmission.fromFirestore(doc)).toList();
    } catch (e) {
      errorMessage.value = 'Error loading submissions: $e';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> createOrUpdateSubmission({
    required BuildContext context,
    required List<SubmissionData> submissionData,
    TaskSubmission? existingSubmission,
  }) async {
    if (!isStudent() && !isTeacherOrAdmin()) {
      errorMessage.value = 'Unauthorized to submit';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return;
    }

    final user = userController.userData.value;
    if (user == null) {
      errorMessage.value = 'User not authenticated';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return;
    }

    isLoading.value = true;
    try {
      final now = Timestamp.now();
      final isGroupTask = activity.taskIsGroupTask?[classroomId] ?? false;
      final group = isGroupTask
          ? (activity.taskGroups?[classroomId])?.firstWhereOrNull(
              (g) => g.leaderId == user.id || g.memberIds.contains(user.id),
            )
          : null;

      String? groupId;
      if (isGroupTask && group != null) {
        groupId = group.groupId;
      }

      final submission = existingSubmission != null
          ? existingSubmission.copyWith(
              submissionData: submissionData,
              submissionLog: [
                ...(existingSubmission.submissionLog ?? []),
                SubmissionLog(
                  status: 'resubmitted',
                  timestamp: now,
                  userId: user.id ?? '',
                ),
              ],
              editedAt: now,
              status: 'pending',
            )
          : TaskSubmission(
              id: firestoreRef.taskSubmissionsRef.doc().id,
              classroomId: classroomId,
              activityId: activity.id,
              programId: programId,
              studentIds: isGroupTask ? group?.memberIds ?? [] : [user.id ?? ''],
              submittedBy: user.id,
              submissionData: submissionData,
              submissionLog: [
                SubmissionLog(
                  status: 'initial_submit',
                  timestamp: now,
                  userId: user.id ?? '',
                ),
              ],
              submittedAt: now,
              editedAt: now,
              status: 'pending',
              runningYear: settingController.schoolSetting.value?.runningYear,
              groupId: groupId,
              isGroupTask: isGroupTask,
            );

      await firestoreRef.taskSubmissionsRef.doc(submission.id).set(submission.toFirestore());
      submissions.removeWhere((s) => s.id == submission.id);
      submissions.add(submission);

      AcademyService.setActivityRelationNoTimer(
        studentIds: isGroupTask ? group?.memberIds ?? [] : [user.id ?? ''],
        programId: programId,
        activityId: activity.id,
        classroomId: classroomId,
      );

      if (context.mounted) {
        AppSnackbar.success(context, existingSubmission == null ? 'Submission created' : 'Submission updated');
      }
    } catch (e) {
      errorMessage.value = 'Error saving submission: $e';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
    } finally {
      isLoading.value = false;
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
      await firestoreRef.taskSubmissionsRef.doc(submission.id).delete();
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
      final submissionSnapshot = await firestoreRef.taskSubmissionsRef.where('activityId', isEqualTo: activity.id).get();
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

  bool isStudent() {
    final user = userController.userData.value;
    return user != null && user.role == 'student';
  }
}
