import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class StaffDashboardController extends GetxController {
  final UserController userController = Get.find<UserController>();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  final hasCustomAttendanceOfficerAssignmentToday = false.obs;

  // --- CEK STATUS PETUGAS ABSENSI ---
  // Bernilai true jika staff adalah petugas absensi harian, admin/kepsek,
  // atau ditugaskan sebagai petugas pada sesi Custom Attendance yang aktif hari ini.
  bool get canTakeAttendance =>
      userController.isAttendanceOfficer ||
      CustomAttendanceSessionModel.isAdminOrPrincipalRole(
        userController.userData.value?.role,
      ) ||
      hasCustomAttendanceOfficerAssignmentToday.value;

  final isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    checkTodayCustomAttendanceAssignment();
  }

  Future<void> checkTodayCustomAttendanceAssignment() async {
    try {
      final user = userController.userData.value;
      if (user == null || (user.id ?? '').isEmpty) return;

      final today = DateTime.now();
      final snap = await dbRefs.customAttendancesRef.where('is_closed', isEqualTo: false).get();

      bool hasAssigned = false;
      for (final doc in snap.docs) {
        final ev = CustomAttendanceSessionModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        if (ev.isActiveOnDate(today) && ev.canUserActAsOfficer(user.id, user.role)) {
          hasAssigned = true;
          break;
        }
      }
      hasCustomAttendanceOfficerAssignmentToday.value = hasAssigned;
    } catch (e) {
      debugPrint("Error checking staff custom attendance officer assignment: $e");
    }
  }
}
