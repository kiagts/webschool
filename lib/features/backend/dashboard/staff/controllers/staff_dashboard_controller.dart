import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';

class StaffDashboardController extends GetxController {
  final UserController userController = Get.find<UserController>();

  // --- CEK STATUS PETUGAS ABSENSI ---
  // Bernilai true jika staff memiliki role sebagai petugas absensi (Bisa melakukan scan QR)
  bool get canTakeAttendance => userController.isAttendanceOfficer;

  final isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    // Anda bisa menambahkan inisialisasi data khusus staff di sini jika kedepannya dibutuhkan
  }
}
