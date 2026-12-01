import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/user/user_model.dart';

import 'teacher_attendance_admin_screen.dart';
import 'teacher_attendance_view_screen.dart';

class TeacherAttendance extends StatefulWidget {
  const TeacherAttendance({super.key});

  @override
  State<TeacherAttendance> createState() => _TeacherAttendanceState();
}

class _TeacherAttendanceState extends State<TeacherAttendance> {
  Rxn<UserModel> user = Get.find<UserController>().userData;
  @override
  Widget build(BuildContext context) {
    return Obx(() => user.value?.role == 'admin' ? TeacherAttendanceAdminScreen() : TeacherAttendanceViewScreen());
  }
}
