import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../models/institution_attendance/custom_attendance_session_model.dart';
import '../../../../utils/services/academy_service.dart';

class CustomAttendanceController extends GetxController {
  final BuildContext context;
  CustomAttendanceController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<CustomAttendanceSessionModel>([]);

  final firstLoading = true.obs;
  final isLoading = false.obs;
  final searchText = TextEditingController();

  // Map untuk menyimpan ID Kelas -> Nama Kelas
  final classMap = <String, String>{}.obs;

  @override
  void onInit() {
    super.onInit();
    fetchClasses();
    fetchEvents();
  }

  // --- MENGAMBIL DATA KELAS ---
  Future<void> fetchClasses() async {
    try {
      final classes = await AcademyService.getClassroom();
      for (var cls in classes) {
        classMap[cls.id ?? ''] = cls.name ?? '-';
      }
    } catch (e) {
      debugPrint('Error fetching classes: $e');
    }
  }

  Future<void> fetchEvents() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.customAttendancesRef.orderBy('date', descending: true);
      final snapshot = await query.get();
      items.value = snapshot.docs.map((doc) => CustomAttendanceSessionModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Error fetching events: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_to_load_event_list"));
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  Future<void> deleteEvent(String id) async {
    try {
      await dbRefs.customAttendancesRef.doc(id).delete();
      items.removeWhere((element) => element.id == id);
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate("event_deleted_successfully"));
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_delete_event"));
    }
  }
}
