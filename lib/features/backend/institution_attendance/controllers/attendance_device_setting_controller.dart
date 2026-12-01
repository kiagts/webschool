import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// Sesuaikan path import ini jika berbeda
import '../../../../models/institution_attendance/attendance_device_setting_model.dart';
import '../../../../models/classroom/classroom_model.dart';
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

  // 🔹 State untuk Phased Rollout Facial Attendance
  final facialEnabledClassIds = <String>[].obs;
  final availableClassrooms = <ClassroomModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    fetchClassrooms(); // 🔹 Ambil daftar kelas tahun ajaran ini
    fetchSettings();
  }

  // 🔹 Mengambil daftar kelas berdasarkan tahun ajaran aktif via AcademyService
  Future<void> fetchClassrooms() async {
    try {
      final classes = await AcademyService.getClassroom();

      // 🔹 Local sort berdasarkan nama kelas (A-Z, case-insensitive)
      classes.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

      availableClassrooms.assignAll(classes);
    } catch (e) {
      debugPrint('Error fetching classrooms: $e');
    }
  }

  Future<void> fetchSettings() async {
    isLoading.value = true;
    try {
      await dbRefs.waitForInitialization();

      final doc = await dbRefs.attendanceDeviceSettingRef.get();

      if (doc.exists) {
        final data = AttendanceDeviceSettingModel.fromFirestore(doc);
        enableBarcode.value = data.enableBarcode;
        enableFacial.value = data.enableFacial;
        enableFingerprint.value = data.enableFingerprint;
        enableGeofence.value = data.enableGeofence;
        polygonPoints.assignAll(data.polygonArea);

        // 🔹 Assign id kelas yang sudah diaktifkan sebelumnya
        facialEnabledClassIds.assignAll(data.facialEnabledClassIds);
      }
    } catch (e) {
      debugPrint('Error fetching device settings: $e');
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
      await dbRefs.waitForInitialization();

      final schoolId = dbRefs.schoolId.value ?? 'default_school';

      final model = AttendanceDeviceSettingModel(
        institutionId: schoolId,
        enableBarcode: enableBarcode.value,
        enableFacial: enableFacial.value,
        enableFingerprint: enableFingerprint.value,
        enableGeofence: enableGeofence.value,
        polygonArea: polygonPoints.toList(),
        facialEnabledClassIds: facialEnabledClassIds.toList(), // 🔹 Simpan list id kelas
        updatedAt: Timestamp.now(),
      );

      await dbRefs.attendanceDeviceSettingRef.set(model.toFirestore(), SetOptions(merge: true));

      if (context.mounted) AppSnackbar.success(context, 'Pengaturan perangkat berhasil disimpan.');
    } catch (e) {
      debugPrint('Error saving device settings: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_save_settings"));
    } finally {
      isSaving.value = false;
    }
  }
}
