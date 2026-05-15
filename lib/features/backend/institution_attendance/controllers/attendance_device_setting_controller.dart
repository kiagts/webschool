import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../models/institution_attendance/attendance_device_setting_model.dart';
import '../views/attendance_geofence_map_screen.dart';

class AttendanceDeviceSettingController extends GetxController {
  final BuildContext context;
  AttendanceDeviceSettingController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = true.obs;
  final isSaving = false.obs;

  // --- Global States (Firestore) ---
  final enableBarcode = true.obs;
  final enableFacial = false.obs;
  final enableFingerprint = false.obs;
  final enableGeofence = false.obs;
  final polygonPoints = <Map<String, double>>[].obs;

  @override
  void onInit() {
    super.onInit();
    fetchSettings();
  }

  Future<void> fetchSettings() async {
    isLoading.value = true;
    try {
      final schoolId = dbRefs.schoolId.value ?? 'default_school';

      final doc = await FirebaseFirestore.instance.collection('attendance_device_settings').doc(schoolId).get();
      if (doc.exists) {
        final data = AttendanceDeviceSettingModel.fromFirestore(doc);
        enableBarcode.value = data.enableBarcode;
        enableFacial.value = data.enableFacial;
        enableFingerprint.value = data.enableFingerprint;
        enableGeofence.value = data.enableGeofence;
        polygonPoints.assignAll(data.polygonArea);
      }
    } catch (e) {
      debugPrint('Error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> openMapScreen() async {
    final result = await AppRoutes.pushGlobalScreen<List<Map<String, double>>>(
      child: AttendanceGeofenceMapScreen(initialPoints: polygonPoints.toList()),
    );

    if (result != null) {
      polygonPoints.assignAll(result);
    }
  }

  Future<void> saveSettings() async {
    isSaving.value = true;
    try {
      final schoolId = dbRefs.schoolId.value ?? 'default_school';

      final model = AttendanceDeviceSettingModel(
        institutionId: schoolId,
        enableBarcode: enableBarcode.value,
        enableFacial: enableFacial.value,
        enableFingerprint: enableFingerprint.value,
        enableGeofence: enableGeofence.value,
        polygonArea: polygonPoints.toList(),
        updatedAt: Timestamp.now(),
      );

      await FirebaseFirestore.instance.collection('attendance_device_settings').doc(schoolId).set(model.toFirestore(), SetOptions(merge: true));

      if (context.mounted) AppSnackbar.success(context, 'Pengaturan perangkat berhasil disimpan.');
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal menyimpan pengaturan.');
    } finally {
      isSaving.value = false;
    }
  }
}
