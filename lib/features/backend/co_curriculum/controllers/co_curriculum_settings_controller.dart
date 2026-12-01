import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import 'co_curriculum_dashboard_controller.dart';

class CoCurriculumSettingsController extends GetxController {
  final CoCurriculumModel coCurriculum;
  CoCurriculumSettingsController({required this.coCurriculum});

  final dbRefs = Get.find<FirestoreReferences>();
  final RxList<Map<String, dynamic>> members = RxList<Map<String, dynamic>>([]);
  final RxBool isLoading = RxBool(false);

  @override
  void onInit() {
    super.onInit();
    fetchMembers();
  }

  Future<void> fetchMembers() async {
    try {
      isLoading.value = true;
      final memberDocs = await dbRefs.coCurriculumMembersRef.where('co_curriculum_id', isEqualTo: coCurriculum.id).get();

      List<Map<String, dynamic>> memberList = memberDocs.docs.map((e) => e.data() as Map<String, dynamic>..['doc_id'] = e.id).toList();

      members.assignAll(memberList);
    } catch (e) {
      debugPrint('Error fetching members: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> inviteStudent(BuildContext context, String email) async {
    try {
      isLoading.value = true;

      // Cari user berdasarkan email (Harus Student)
      final userQuery = await dbRefs.userRef.where('email', isEqualTo: email.trim().toLowerCase()).where('role', isEqualTo: 'student').where('schoolId', isEqualTo: dbRefs.schoolId.value).limit(1).get();

      if (userQuery.docs.isEmpty) {
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate('student_not_found'));
        return;
      }

      final user = UserModel.fromFirestore(userQuery.docs.first);

      // Cek apakah sudah tergabung
      final existingCheck = await dbRefs.coCurriculumMembersRef.where('user_id', isEqualTo: user.id).where('co_curriculum_id', isEqualTo: coCurriculum.id).limit(1).get();

      if (existingCheck.docs.isNotEmpty) {
        if (context.mounted) AppSnackbar.info(context, AppHelper.translate('student_already_joined'));
        return;
      }

      // Gabungkan Siswa
      WriteBatch batch = FirebaseFirestore.instance.batch();
      final newMemberRef = dbRefs.coCurriculumMembersRef.doc();

      final memberData = {
        'id': newMemberRef.id,
        'co_curriculum_id': coCurriculum.id,
        'co_curriculum_name': coCurriculum.name,
        'user_id': user.id,
        'user_name': user.name,
        'user_image': user.image,
        'user_class': user.address ?? '-', // Fallback class information
        'role': 'member',
        'status': 'active',
        'join_at': FieldValue.serverTimestamp(),
      };

      batch.set(newMemberRef, memberData);

      // Increment Participant Count
      batch.update(dbRefs.coCurriculumRef.doc(coCurriculum.id), {'participants_count': FieldValue.increment(1)});

      await batch.commit();
      CoCurriculumDashboardController.invalidateCache();

      // Update UI List
      members.add(memberData);

      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('invite_sent_successfully'));
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_invite'));
      debugPrint('Error inviting student: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> removeMember(BuildContext context, String docId) async {
    try {
      isLoading.value = true;
      WriteBatch batch = FirebaseFirestore.instance.batch();

      batch.delete(dbRefs.coCurriculumMembersRef.doc(docId));

      batch.update(dbRefs.coCurriculumRef.doc(coCurriculum.id), {'participants_count': FieldValue.increment(-1)});

      await batch.commit();
      CoCurriculumDashboardController.invalidateCache();

      members.removeWhere((member) => member['doc_id'] == docId);

      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('member_removed_successfully'));
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_remove_member'));
      debugPrint('Error removing member: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> updateSettings(BuildContext context, {String? schedule, String? location, bool? isActive}) async {
    try {
      isLoading.value = true;

      Map<String, dynamic> updateData = {};
      if (schedule != null) updateData['schedule'] = schedule;
      if (location != null) updateData['location'] = location;
      if (isActive != null) updateData['is_active'] = isActive;

      if (updateData.isNotEmpty) {
        await dbRefs.coCurriculumRef.doc(coCurriculum.id).update(updateData);
        CoCurriculumDashboardController.invalidateCache();
      }

      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_update'));
      debugPrint('Error updating co curriculum: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
