import 'package:flutter/material.dart';
import 'package:get/Get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'admin/views/admin_dashboard_screen.dart';
import 'parent/views/parent_dashboard_screen.dart';
import 'staff/views/staff_dashboard_screen.dart';
import 'student/views/student_dashboard_screen.dart';
import 'teacher/views/teacher_dashboard_screen.dart';

class DashboardWrapper extends StatelessWidget {
  const DashboardWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    UserController userController = Get.find<UserController>();

    return Obx(() {
      switch (userController.userData.value?.role) {
        case 'admin':
          return const AdminDashboardScreen();
        case 'teacher':
          return TeacherDashboardScreen();
        case 'student':
          return StudentDashboardScreen();
        case 'parent':
          return ParentDashboardScreen();
        case 'staff':
          return StaffDashboardScreen();
        default:
          return const Center(child: Text('Access Denied or Unknown Role'));
      }
      if (userController.userData.value?.role == 'admin') return AdminDashboardScreen();
    });

    return AdminDashboardScreen();
  }
}
