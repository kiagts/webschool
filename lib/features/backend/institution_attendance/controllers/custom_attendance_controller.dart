import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../models/institution_attendance/custom_attendance_session_model.dart';

class CustomAttendanceController extends GetxController {
  final BuildContext context;
  CustomAttendanceController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<CustomAttendanceSessionModel>([]);

  final firstLoading = true.obs;
  final isLoading = false.obs;
  final searchText = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    fetchEvents();
  }

  Future<void> fetchEvents() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      // Query ke koleksi custom_attendances
      Query query = dbRefs.customAttendancesRef.orderBy('date', descending: true);

      // Logika pencarian sederhana (jika diperlukan)
      if (searchText.text.trim().isNotEmpty) {
        // Firestore search biasanya butuh index atau array-contains
        // Di sini kita ambil semua dulu atau filter client-side untuk demo
      }

      final snapshot = await query.get();
      items.value = snapshot.docs.map((doc) => CustomAttendanceSessionModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Error fetching events: $e');
      if (context.mounted) {
        AppSnackbar.error(context, 'Gagal memuat daftar acara.');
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
      if (context.mounted) AppSnackbar.success(context, 'Acara berhasil dihapus.');
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal menghapus acara.');
    }
  }
}
