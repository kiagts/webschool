import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../models/institution_attendance/attendance_special_case_model.dart';

class SpecialCaseListController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<AttendanceSpecialCaseModel>([]);
  final isLoading = false.obs;
  final BuildContext context;

  SpecialCaseListController({required this.context});

  @override
  void onInit() {
    super.onInit();
    fetchData();
  }

  Future<void> fetchData() async {
    isLoading.value = true;
    try {
      // Menampilkan dari yang terbaru / yang akan datang
      final snapshot = await dbRefs.attendanceSpecialCasesRef.orderBy('date', descending: true).get();
      items.value = snapshot.docs.map((doc) => AttendanceSpecialCaseModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Error fetching special cases: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteCase(String id) async {
    try {
      await dbRefs.attendanceSpecialCasesRef.doc(id).delete();
      items.removeWhere((item) => item.id == id);
      if (context.mounted) AppSnackbar.success(context, 'Special case deleted.');
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Failed to delete.');
    }
  }
}
