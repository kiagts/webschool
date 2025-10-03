import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:screenshot/screenshot.dart';
import 'package:file_saver/file_saver.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/assignment_grader_submission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class AssignmentGraderManagementController extends GetxController {
  final Activity activity;
  final String classroomId;
  final String programId;
  AssignmentGraderManagementController({
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  final UserController userController = Get.find<UserController>();
  final FirestoreReferences _firestoreRef = Get.find<FirestoreReferences>();
  final RxList<AssignmentGraderSubmissionModel> submissions = <AssignmentGraderSubmissionModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxBool allowSubmission = false.obs;
  final ScreenshotController screenshotController = ScreenshotController();
  final TextEditingController renameController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    if (activity.type != ActivityType.assignmentGrader) {
      errorMessage.value = 'Invalid assignment type';
      return;
    }
    allowSubmission.value = activity.aiAllowAssignmentGraderSubmission ?? true;
    renameController.text = activity.title;
    descriptionController.text = activity.briefDescription ?? '';
    loadSubmissions();
  }

  @override
  void dispose() {
    renameController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Future<void> loadSubmissions() async {
    isLoading.value = true;
    try {
      final submissionSnapshot = await _firestoreRef.assignmentGraderSubmissionsRef.where('assignment_id', isEqualTo: activity.id).orderBy('timestamp', descending: true).get();
      submissions.value = submissionSnapshot.docs.map((doc) => AssignmentGraderSubmissionModel.fromFirestore(doc)).toList();
    } catch (e) {
      errorMessage.value = 'Error loading submissions: $e';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> renameAssignment(BuildContext context) async {
    if (activity.id.isEmpty) {
      errorMessage.value = 'No assignment loaded';
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage.value)));
      }
      return;
    }

    final newTitle = renameController.text.trim();
    if (newTitle.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('required'))));
      }
      return;
    }

    isLoading.value = true;
    try {
      await _firestoreRef.activityRef.doc(activity.id).update({
        'title': newTitle,
      });
      // Update activity reactively (create new instance to trigger UI update)
      updateActivity(
        activity.copyWith(title: newTitle),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('title_updated'))));
      }
    } catch (e) {
      errorMessage.value = 'Error renaming assignment: $e';
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage.value)));
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> updateDescription(BuildContext context) async {
    if (activity.id.isEmpty) {
      errorMessage.value = 'No assignment loaded';
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage.value)));
      }
      return;
    }

    final newDescription = descriptionController.text.trim();
    if (newDescription.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('required'))));
      }
      return;
    }

    isLoading.value = true;
    try {
      await _firestoreRef.activityRef.doc(activity.id).update({
        'briefDescription': newDescription,
      });
      // Update activity reactively
      Get.find<AssignmentGraderManagementController>(tag: activity.id).updateActivity(
        activity.copyWith(briefDescription: newDescription),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('description_updated'))));
      }
    } catch (e) {
      errorMessage.value = 'Error updating description: $e';
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage.value)));
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> updateSubmissionStatus(bool value, BuildContext context) async {
    if (!isTeacherOrAdmin()) {
      errorMessage.value = 'Only teachers or admins can update submission status';
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage.value)));
      }
      return;
    }

    isLoading.value = true;
    try {
      await _firestoreRef.activityRef.doc(activity.id).update({
        'aiAllowAssignmentGraderSubmission': value,
      });
      // Update activity reactively
      Get.find<AssignmentGraderManagementController>(tag: activity.id).updateActivity(
        activity.copyWith(aiAllowAssignmentGraderSubmission: value),
      );
      allowSubmission.value = value;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate(value ? 'submissions_enabled' : 'submissions_disabled'))));
      }
    } catch (e) {
      errorMessage.value = 'Error updating submission status: $e';
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage.value)));
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteAllSubmissions(BuildContext context) async {
    if (!isTeacherOrAdmin()) {
      errorMessage.value = 'Only teachers or admins can delete submissions';
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage.value)));
      }
      return;
    }
    isLoading.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      final submissionSnapshot = await _firestoreRef.assignmentGraderSubmissionsRef.where('assignment_id', isEqualTo: activity.id).get();
      for (var doc in submissionSnapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      submissions.clear();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('submissions_deleted'))));
      }
    } catch (e) {
      errorMessage.value = 'Error deleting submissions: $e';
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage.value)));
      }
    } finally {
      isLoading.value = false;
    }
  }

  bool isTeacherOrAdmin() {
    final user = userController.userData.value;
    return user != null && (user.role == 'teacher' || user.role == 'admin');
  }

  String getAssignmentUrl() {
    return '${AppHelper.getFullDomainSchema()}${AppUrl.classroom}/$classroomId/study-program/$programId?activity=${activity.id}';
  }

  Future<void> copyLinkToClipboard(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: getAssignmentUrl()));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('link_copied'))));
    }
  }

  Future<void> saveQrAsPng(BuildContext context) async {
    if (!allowSubmission.value) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('submissions_not_allowed'))));
      }
      return;
    }

    isLoading.value = true;
    try {
      final image = await screenshotController.capture();
      if (image != null) {
        await FileSaver.instance.saveFile(
          name: 'qr_code_${DateTime.now().millisecondsSinceEpoch}',
          bytes: image,
          fileExtension: 'png',
          mimeType: MimeType.png,
        );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('qr_saved'))));
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('qr_capture_failed'))));
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error saving QR code: $e')));
      }
    } finally {
      isLoading.value = false;
    }
  }

  void updateActivity(Activity newActivity) {
    // Update the activity reactively
    update();
  }
}
