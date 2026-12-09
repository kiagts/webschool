import 'package:material_ui/material_ui.dart';
import 'package:get/Get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'admin/views/admin_dashboard_screen.dart';
import 'parent/views/parent_dashboard_screen.dart';
import 'principal/views/principal_dashboard_screen.dart';
import 'public/views/public_dashboard_screen.dart';
import 'staff/views/staff_dashboard_screen.dart';
import 'student/views/student_dashboard_screen.dart';
import 'teacher/views/teacher_dashboard_screen.dart';

class DashboardWrapper extends StatelessWidget {
  const DashboardWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    UserController userController = Get.find<UserController>();

    return Obx(() {
      if (userController.isPublic) {
        return const PublicDashboardScreen();
      }

      switch (userController.userData.value?.role) {
        case 'admin':
          return const AdminDashboardScreen();
        case 'principal':
          return PrincipalDashboardScreen();
        case 'teacher':
          return TeacherDashboardScreen();
        case 'student':
          return StudentDashboardScreen();
        case 'parent':
          return ParentDashboardScreen();
        case 'staff':
          return StaffDashboardScreen();
        default:
          return Center(child: Text(AppHelper.translate("access_denied_role")));
      }
    });
  }
}
