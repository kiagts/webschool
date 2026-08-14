import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class CoCurriculumDetailController extends GetxController {
  final String coCurriculumId;
  CoCurriculumDetailController({required this.coCurriculumId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final isLoading = true.obs;
  final coCurriculum = Rxn<CoCurriculumModel>();
  final supervisors = RxList<UserModel>([]);
  final members = RxList<Map<String, dynamic>>([]);

  // Mengecek apakah user saat ini adalah admin atau supervisor dari ko-kurikuler ini
  bool get canManage {
    final currentUser = userController.userData.value;
    if (currentUser?.role == 'admin') return true;
    if (coCurriculum.value?.adminIds.contains(currentUser?.id) ?? false) return true;
    return false;
  }

  @override
  void onInit() {
    super.onInit();
    fetchDetailData();
  }

  Future<void> fetchDetailData() async {
    isLoading.value = true;
    try {
      final doc = await dbRefs.coCurriculumRef.doc(coCurriculumId).get();
      if (!doc.exists) {
        isLoading.value = false;
        return;
      }

      final data = CoCurriculumModel.fromFirestore(doc);
      coCurriculum.value = data;

      if (data.adminIds.isNotEmpty) {
        final supervisorList = await FirebaseService.getItemsByListId<UserModel>(
          collectionRef: dbRefs.userRef,
          listIds: data.adminIds,
          fromFirestore: (doc) => UserModel.fromFirestore(doc),
        );
        supervisors.assignAll(supervisorList);
      }

      final memberDocs = await dbRefs.coCurriculumMembersRef.where('co_curriculum_id', isEqualTo: coCurriculumId).get();

      List<Map<String, dynamic>> memberList = memberDocs.docs.map((e) => e.data() as Map<String, dynamic>..['doc_id'] = e.id).toList();

      memberList.sort((a, b) {
        final nameA = (a['user_name'] ?? '').toString().toLowerCase();
        final nameB = (b['user_name'] ?? '').toString().toLowerCase();
        return nameA.compareTo(nameB);
      });

      members.assignAll(memberList);
    } catch (e) {
      debugPrint('Error fetching co-curriculum detail: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // --- Fungsi Invite Student ---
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
      final existingCheck = await dbRefs.coCurriculumMembersRef.where('user_id', isEqualTo: user.id).where('co_curriculum_id', isEqualTo: coCurriculumId).limit(1).get();

      if (existingCheck.docs.isNotEmpty) {
        if (context.mounted) AppSnackbar.info(context, AppHelper.translate('student_already_joined'));
        return;
      }

      // Gabungkan Siswa
      WriteBatch batch = FirebaseFirestore.instance.batch();
      final newMemberRef = dbRefs.coCurriculumMembersRef.doc();

      final memberData = {
        'id': newMemberRef.id,
        'co_curriculum_id': coCurriculumId,
        'user_id': user.id,
        'user_name': user.name,
        'user_image': user.image,
        'user_class': user.address ?? '-', // Fallback class information
        'role': 'member',
        'status': 'active',
        'join_at': FieldValue.serverTimestamp(),
        'doc_id': newMemberRef.id,
      };

      batch.set(newMemberRef, memberData);

      // Increment Participant Count
      batch.update(dbRefs.coCurriculumRef.doc(coCurriculumId), {'participants_count': FieldValue.increment(1)});

      await batch.commit();

      // Update UI List
      members.add(memberData);
      members.sort((a, b) => (a['user_name'] ?? '').toString().toLowerCase().compareTo((b['user_name'] ?? '').toString().toLowerCase()));

      if (context.mounted) AppSnackbar.success(context, AppHelper.translate('invite_sent_successfully'));
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_invite'));
      debugPrint('Error inviting student: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
