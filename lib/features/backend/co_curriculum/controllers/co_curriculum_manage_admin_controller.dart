import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/config/routes/app_routes.dart';

class CoCurriculumManageAdminController extends GetxController {
  final CoCurriculumModel data;
  CoCurriculumManageAdminController({required this.data});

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
      List<String> currentAdminIds = data.adminIds ?? [];

      if (currentAdminIds.isNotEmpty) {
        final adminList = await FirebaseService.getItemsByListId<Map<String, dynamic>>(
          collectionRef: dbRefs.userRef,
          listIds: currentAdminIds,
          fromFirestore: (doc) {
            final docData = doc.data() as Map<String, dynamic>;
            docData['id'] = doc.id;
            docData['isAdmin'] = RxBool(true);
            return docData;
          },
        );
        adminUsers.addAll(adminList);
      }

      QuerySnapshot teacherSnapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'teacher').orderBy('name').get();

      final teacherUsers = teacherSnapshot.docs.map((doc) {
        final docData = doc.data() as Map<String, dynamic>;
        docData['id'] = doc.id;
        docData['isAdmin'] = RxBool(currentAdminIds.contains(doc.id));
        return docData;
      }).toList();

      final allUsers = [...adminUsers, ...teacherUsers];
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
      final updatedAdminIds = List<String>.from(data.adminIds ?? []);

      pendingChanges.forEach((userId, isAdmin) {
        if (isAdmin && !updatedAdminIds.contains(userId)) {
          updatedAdminIds.add(userId);
        } else if (!isAdmin && updatedAdminIds.contains(userId)) {
          updatedAdminIds.remove(userId);
        }
      });

      await dbRefs.coCurriculumRef.doc(data.id).update({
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
