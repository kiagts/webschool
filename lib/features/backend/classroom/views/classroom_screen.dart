import 'package:flutter/material.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/Get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_detail_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/classroom_controller.dart';

class ClassroomScreen extends StatefulWidget {
  const ClassroomScreen({super.key});

  @override
  State<ClassroomScreen> createState() => _ClassroomScreenState();
}

class _ClassroomScreenState extends State<ClassroomScreen> {
  final ClassroomController controller = Get.find<ClassroomController>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? null : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => mobileBuilder(),
        desktopBuilder: (context, constraints) => desktopBuilder(),
      ),
    );
  }

  Widget mobileBuilder() {
    return CustomScrollView(
      slivers: [
        MobileSliverAppbar(),
        SliverStickyHeader.builder(
          builder: (context, state) {
            return Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1))),
              ),
              child: Row(
                children: [
                  Flexible(
                    child: Obx(
                      () => Padding(
                        padding: const EdgeInsets.all(kSpacing),
                        child: MenuAnchor(
                          style: MenuStyle(
                            shape: WidgetStateProperty.all(
                              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                          menuChildren: controller.classrooms.map((classroom) {
                            return MenuItemButton(
                              onPressed: () => controller.selectedClassroom.value = classroom,
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Text(classroom.name ?? ''),
                              ),
                            );
                          }).toList(),

                          builder: (context, menuController, child) {
                            return Obx(
                              () => InkWell(
                                hoverColor: Colors.transparent,
                                splashColor: Colors.transparent,
                                onTap: () {
                                  if (menuController.isOpen) {
                                    menuController.close();
                                  } else {
                                    menuController.open();
                                  }
                                },
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        controller.selectedClassroom.value == null ? AppHelper.translate('select_classroom').toTitleCase() : controller.selectedClassroom.value!.name ?? '',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: controller.selectedClassroom.value == null ? Theme.of(context).colorScheme.onSurface.withOpacity(0.8) : Theme.of(context).colorScheme.onSurface,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Icon(Icons.arrow_drop_down, size: 20),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(kSpacing),
                    child: Obx(
                      () => SizedBox(
                        width: 40,
                        height: 40,
                        child: controller.selectedClassroom.value == null
                            ? SizedBox.shrink()
                            : ImageWidget(
                                imageUrl: (controller.selectedClassroom.value?.image ?? '') == '' ? classImageDefault : controller.selectedClassroom.value!.image!,
                                width: 40,
                                height: 40,
                                borderRadius: kBorderRadius,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
          sliver: SliverToBoxAdapter(
            child: Obx(
              () => Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: controller.selectedClassroom.value == null
                    ? placeHolderEmptyClass()
                    : ClassroomDetailScreen(
                        classroom: controller.selectedClassroom.value!,
                        key: ValueKey(controller.selectedClassroom.value),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      children: [
        DesktopAppBar(),
        SizedBox(height: kSpacing),
        Expanded(
          child: Obx(
            () => Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
                color: Theme.of(context).cardColor,
                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 70,
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: 0),
                        child: Column(
                          children: controller.classrooms.map((classroom) {
                            Color primary = Theme.of(context).colorScheme.primary;
                            return Tooltip(
                              padding: const EdgeInsets.all(10),
                              margin: const EdgeInsets.only(left: 50),
                              decoration: BoxDecoration(color: primary, borderRadius: BorderRadius.circular(5)),
                              preferBelow: false,
                              textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
                              message: classroom.name ?? '',
                              child: Stack(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(vertical: 5),
                                    width: double.infinity,
                                    alignment: Alignment.center,
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () {
                                        controller.selectedClassroom.value = classroom;
                                      },
                                      splashFactory: InkRipple.splashFactory,
                                      customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                                      child: ImageWidget(
                                        width: 50,
                                        height: 50,
                                        imageUrl: (classroom.image ?? '') != '' ? classroom.image! : classImageDefault,
                                        borderRadius: kBorderRadius,
                                      ),
                                    ),
                                  ),
                                  if (controller.selectedClassroom.value?.id == classroom.id)
                                    Positioned.fill(
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: Container(
                                          width: 4,
                                          height: 30,
                                          decoration: BoxDecoration(
                                            color: primary,
                                            borderRadius: BorderRadius.horizontal(right: Radius.circular(15)),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    VerticalDivider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
                    Obx(
                      () => Expanded(
                        child: controller.selectedClassroom.value == null
                            ? placeHolderEmptyClass()
                            : ListView(
                                padding: EdgeInsets.all(kSpacing * 2),
                                children: [
                                  SizedBox(height: kSpacing),
                                  Text(
                                    controller.selectedClassroom.value!.name ?? '',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
                                    textAlign: TextAlign.center,
                                  ),

                                  SizedBox(height: kSpacing * 2),
                                  ClassroomDetailScreen(classroom: controller.selectedClassroom.value!, key: ValueKey(controller.selectedClassroom.value)),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget placeHolderEmptyClass() => Padding(
    padding: const EdgeInsets.all(20),
    child: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: ResponsiveBuilder.isDesktop(context) ? 240 : 200,
            child: SvgPicture.asset(ImageVectorPath.happy2, fit: BoxFit.contain),
          ),
          SizedBox(height: kSpacing),
          Text(
            AppHelper.translate('select_your_classroom').toSentenceCase(),
            style: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).textTheme.titleLarge : Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 20),
          ),
          Text(
            AppHelper.translate('learning_your_academic_lesson').toSentenceCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13),
          ),
        ],
      ),
    ),
  );
}
