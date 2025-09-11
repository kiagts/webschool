import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/components/class_today_slots.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/infinite_dragable_slider.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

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
    final desktop = ResponsiveBuilder.isDesktop(context);
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: kSpacing),
          child: Row(
            spacing: desktop ? 10 : 8,
            children: menuItems.asMap().entries.map((entry) {
              final item = entry.value;
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {},
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    //height: desktop ? 100 : 80,
                    width: desktop ? 120 : 90,
                    // decoration: BoxDecoration(
                    //   color: Theme.of(context).canvasColor,
                    //   borderRadius: BorderRadius.circular(8),
                    //   border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                    // ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          item['icon'],
                          height: desktop ? 34 : 30,
                          width: desktop ? 34 : 30,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppHelper.translate(item['title']).toTitleCase(),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: desktop ? 13 : 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        SizedBox(height: kSpacing * 3),
        desktop ? desktopLayout() : mobileLayout(),
      ],
    );
  }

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
