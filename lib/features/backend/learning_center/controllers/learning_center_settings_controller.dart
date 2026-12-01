import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/learning_center/learning_center_admission_model.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../helpers/learning_center_helper.dart';

class LearningCenterSettingsController extends GetxController {
  final LearningCenter learningCenter;
  LearningCenterSettingsController({required this.learningCenter});

  final dbRefs = Get.find<FirestoreReferences>();
  final selectedVisibility = RxnString();
  final RxList<UserModel> members = RxList<UserModel>([]);
  final RxBool isLoading = RxBool(false);

  @override
  void onInit() {
    super.onInit();
    initData();
  }

  Future<void> initData() async {
    selectedVisibility.value = learningCenter.visibility;
    await fetchMembers();
  }

  Future<void> fetchMembers() async {
    try {
      isLoading.value = true;
      // Fetch admission records for the learning center
      final admissionSnapshot = await dbRefs.learningCenterAdmissionRef.where('learning_center_id', isEqualTo: learningCenter.id).where('admission_status', isEqualTo: LearningCenterAdmissionModel.learningCenterAdmissionStatusString(LearningCenterAdmissionStatus.active)).get();
      final userIds = admissionSnapshot.docs.map((doc) => LearningCenterAdmissionModel.fromFirestore(doc).userId).where((id) => id != null).toList().cast<String>();
      final users = await UserService.getUserByListId(userIds);
      members.assignAll(users);
    } catch (e) {
      debugPrint('Error fetching members: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> inviteStudent(BuildContext context, String email) async {
    try {
      isLoading.value = true;
      final user = await UserService.getUserByEmail(email);
      if (user == null) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('user_not_found'));
        }
        return;
      }
      final docId = '${user.id}-${learningCenter.id}';
      final docSnapshot = await dbRefs.learningCenterAdmissionRef.doc(docId).get();
      if (docSnapshot.exists) {
        if (context.mounted) {
          AppSnackbar.info(context, AppHelper.translate('already_joined_learning_center'));
        }
        return;
      }
      await LearningCenterHelper.joinLearningCenter(learningCenter.id!, user.id!);
      members.add(user);
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('invite_sent_successfully'));
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_invite'));
      }
      debugPrint('Error inviting student: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> removeMember(BuildContext context, String userId) async {
    try {
      isLoading.value = true;
      final docId = '$userId-${learningCenter.id}';
      await dbRefs.learningCenterAdmissionRef.doc(docId).delete();
      members.removeWhere((member) => member.id == userId);
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('member_removed_successfully'));
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_remove_member'));
      }
      debugPrint('Error removing member: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> updateLearningCenter(BuildContext context, {String? description}) async {
    try {
      isLoading.value = true;
      final updatedData = LearningCenter(
        id: learningCenter.id,
        name: learningCenter.name,
        adminIds: learningCenter.adminIds,
        image: learningCenter.image,
        description: description ?? learningCenter.description,
        searchIndex: learningCenter.searchIndex ?? AppHelper.searchIndexGenerator(learningCenter.name),
        visibility: selectedVisibility.value ?? learningCenter.visibility,
      );
      await dbRefs.learningCentersRef
          .doc(learningCenter.id)
          .set(
            updatedData.toFirestore(exceptNull: true),
            SetOptions(merge: true),
          );
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_update'));
      }
      debugPrint('Error updating learning center: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
