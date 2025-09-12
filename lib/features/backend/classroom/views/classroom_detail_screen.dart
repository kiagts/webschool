import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/components/class_today_slots.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../components/class_members.dart';

class ClassroomDetailScreen extends StatefulWidget {
  final ClassroomModel classroom;

  const ClassroomDetailScreen({super.key, required this.classroom});

  @override
  State<ClassroomDetailScreen> createState() => _ClassroomDetailScreenState();
}

class _ClassroomDetailScreenState extends State<ClassroomDetailScreen> {
  Rxn<UserModel> user = Get.find<UserController>().userData;

  List<Map<String, dynamic>> get menuItems => [
    {
      'icon': 'assets/images/raster/teacher.png',
      'title': 'teachers',
      'route': Container(),
    },
    {
      'icon': 'assets/images/raster/students.png',
      'title': 'students',
      'route': Container(),
    },
    {
      'icon': 'assets/images/raster/books.png',
      'title': 'subjects',
      'route': Container(),
    },
    {
      'icon': 'assets/images/raster/timetable.png',
      'title': 'attendance',
      'route': user.value?.role == 'admin' || user.value?.role == 'teacher' ? Container() : Container(),
    },
    {
      'icon': 'assets/images/raster/study-time.png',
      'title': 'class_routine',
      'route': Container(),
    },
    {
      'icon': 'assets/images/raster/material.png',
      'title': 'study_program',
      'route': Container(),
    },
  ];

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => Container(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget desktopBuilder() => Row(
    children: [
      Expanded(
        child: Container(),
      ),
      VerticalDivider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 8),
      SizedBox(
        width: 300,
        child: ClassMembers(
          classroom: widget.classroom,
          key: ValueKey(widget.classroom),
        ),
      ),
    ],
  );

  Widget desktopLayout() => Row(
    children: [
      Flexible(
        child: ClassTodaySlots(classroomId: widget.classroom.id ?? '', key: ValueKey(widget.classroom.id)),
      ),
      Flexible(flex: 3, child: SizedBox()),
    ],
  );

  Widget mobileLayout() => Padding(
    padding: const EdgeInsets.all(kSpacing),
    child: Column(
      children: [
        ClassTodaySlots(
          classroomId: widget.classroom.id ?? '',
          key: ValueKey(widget.classroom.id),
        ),
      ],
    ),
  );
}
