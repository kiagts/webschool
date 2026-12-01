import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/config/routes/app_routes.dart';

class LearningCenterManageAdminController extends GetxController {
  final LearningCenter learningCenter;
  LearningCenterManageAdminController({required this.learningCenter});

  final dbRefs = Get.find<FirestoreReferences>();
  final users = RxList<Map<String, dynamic>>([]);
  final isLoading = RxBool(false);
  final pendingChanges = <String, bool>{}.obs;

  @override
  void onInit() {
    super.onInit();
    fetchUsers();
  }

  Future<void> fetchUsers() async {
    isLoading.value = true;
    try {
      List<Map<String, dynamic>> adminUsers = [];
      if (learningCenter.adminIds.isNotEmpty) {
        final adminList = await FirebaseService.getItemsByListId<Map<String, dynamic>>(
          collectionRef: dbRefs.userRef,
          listIds: learningCenter.adminIds,
          fromFirestore: (doc) {
            final data = doc.data() as Map<String, dynamic>;
            data['id'] = doc.id;
            data['isAdmin'] = RxBool(true);
            return data;
          },
        );
        adminUsers.addAll(adminList);
      }

      QuerySnapshot teacherSnapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'teacher').orderBy('name').get();
      final teacherUsers = teacherSnapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        data['isAdmin'] = RxBool(learningCenter.adminIds.contains(doc.id));
        return data;
      }).toList();

      final allUsers = [...teacherUsers];
      final uniqueUsers = <String, Map<String, dynamic>>{};
      for (var user in allUsers) {
        uniqueUsers[user['id']] = user;
      }

      users.assignAll(uniqueUsers.values.toList()..sort((a, b) => (a['name'] ?? '').compareTo(b['name'] ?? '')));
    } catch (e) {
      users.clear();
    } finally {
      isLoading.value = false;
    }
  }

  void toggleAdminStatus(String userId, bool isAdmin) {
    pendingChanges[userId] = isAdmin;
    final userIndex = users.indexWhere((user) => user['id'] == userId);
    if (userIndex != -1) {
      users[userIndex]['isAdmin'].value = isAdmin;
    }
  }

  Future<void> saveChanges(BuildContext context) async {
    if (pendingChanges.isEmpty) {
      if (context.mounted) {
        AppSnackbar.info(context, AppHelper.translate('no_changes_to_save'));
      }
      return;
    }

    isLoading.value = true;
    try {
      final updatedAdminIds = List<String>.from(learningCenter.adminIds);
      pendingChanges.forEach((userId, isAdmin) {
        if (isAdmin && !updatedAdminIds.contains(userId)) {
          updatedAdminIds.add(userId);
        } else if (!isAdmin && updatedAdminIds.contains(userId)) {
          updatedAdminIds.remove(userId);
        }
      });

      await dbRefs.learningCentersRef.doc(learningCenter.id).update({
        'admin_ids': updatedAdminIds,
      });

      pendingChanges.clear();

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('admin_updated_successfully'));
        AppRoutes.goBack(context: context);
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_update_admin'));
      }
    } finally {
      isLoading.value = false;
    }
  }
}
