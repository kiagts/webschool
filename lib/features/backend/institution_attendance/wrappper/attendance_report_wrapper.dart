import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../views/institution_attendance_report_screen.dart';
import '../views/parent_attendance_report_screen.dart';
import '../views/student_attendance_report_screen.dart';

class AttendanceReportWrapper extends StatelessWidget {
  const AttendanceReportWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    // Menemukan UserController yang sudah terdaftar secara global
    final UserController userController = Get.find<UserController>();

    return Obx(() {
      final role = userController.userData.value?.role;

      switch (role) {
        case 'admin':
        case 'adminDepartment':
        case 'teacher':
        case 'staff':
          // Admin, Admin Departemen, dan Guru akan diarahkan ke Laporan Kompilasi/Institusi
          return const InstitutionAttendanceReportScreen();

        case 'student':
          // Siswa akan diarahkan ke halaman Laporan Kehadiranku pribadi
          return const StudentAttendanceReportScreen();

        case 'parent':
          // Orang tua akan diarahkan ke halaman Laporan Kehadiran Anak (dengan Child Selector)
          return const ParentAttendanceReportScreen();

        default:
          return Scaffold(
            body: Center(
              child: Text(
                AppHelper.translate("access_denied_or_unknown_role"),
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          );
      }
    });
  }
}
