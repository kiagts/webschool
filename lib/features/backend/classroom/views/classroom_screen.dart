import 'package:flutter/material.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/Get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_detail_screen.dart';
// Ensure this import points to your actual file location
import 'package:skulhub/features/backend/classroom/views/classroom_detail_parent_screen.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:universal_platform/universal_platform.dart';
import '../controllers/classroom_controller.dart';

class ClassroomScreen extends StatefulWidget {
  const ClassroomScreen({super.key});

  @override
  State<ClassroomScreen> createState() => _ClassroomScreenState();
}

class _ClassroomScreenState extends State<ClassroomScreen> {
  final ClassroomController controller = Get.find<ClassroomController>();
  final UserController userController = Get.find<UserController>();

  bool get isParent => userController.userData.value?.role == 'parent';

  @override
  Widget build(BuildContext context) {
    // 1. Desktop uses null (default background), Mobile uses cardColor
    final bgColor = ResponsiveBuilder.isDesktop(context) ? null : Theme.of(context).cardColor;

    if (isParent) {
      return Scaffold(
        backgroundColor: bgColor,
        body: ResponsiveBuilder(
          mobileBuilder: (context, constraints) => _parentMobileBuilder(),
          desktopBuilder: (context, constraints) => _parentDesktopBuilder(),
        ),
      );
    }

    // Existing Teacher/Student Layout
    return Scaffold(
      backgroundColor: bgColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => mobileBuilder(),
        tabletBuilder: (context, constraints) => tabletBuilder(),
        desktopBuilder: (context, constraints) => desktopBuilder(),
      ),
    );
  }

  // --- PARENT DESKTOP LAYOUT ---
  Widget _parentDesktopBuilder() {
    return Column(
      children: [
        const DesktopAppBar(),
        const SizedBox(height: kSpacing),
        Expanded(
          child: Container(
            // 2. Applied the same decoration as the Teacher/Student view
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              color: Theme.of(context).cardColor,
              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
              child: _buildParentContent(),
            ),
          ),
        ),
      ],
    );
  }

  // --- PARENT MOBILE LAYOUT ---
  Widget _parentMobileBuilder() {
    return CustomScrollView(
      slivers: [
        const MobileSliverAppbar(),
        // Removed Sticky Header with Child Selector
        SliverToBoxAdapter(
          child: _buildParentContent(),
        ),
      ],
    );
  }

  // Shared Logic for Parent Content
  Widget _buildParentContent() {
    return Obx(() {
      if (controller.isLoadingParentData.value) {
        return const Center(child: CircularProgressIndicator());
      }

      if (controller.selectedClassroom.value == null) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 200,
                child: SvgPicture.asset(ImageVectorPath.happy2, fit: BoxFit.contain),
              ),
              const SizedBox(height: 16),
              Text(
                "No Classroom found for ${controller.selectedChild.value?.name ?? 'selected child'}",
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        );
      }

      // Show the Parent Specific Detail Screen
      return ClassroomDetailParentScreen(
        controller: controller, // Passing the controller
        classroom: controller.selectedClassroom.value!,
        student: controller.selectedChild.value!,
      );
    });
  }

  // --- Existing Mobile Builder (Teacher/Student) ---
  Widget mobileBuilder() {
    return CustomScrollView(
      cacheExtent: 10000,
      slivers: [
        const MobileSliverAppbar(),
        SliverStickyHeader.builder(
          builder: (context, state) {
            if (userController.userData.value?.role == 'teacher' || userController.userData.value?.role == 'admin') {
              return Obx(
                () => Container(
                  color: Theme.of(context).cardColor,
                  padding: EdgeInsets.fromLTRB(kSpacing, state.isPinned ? (UniversalPlatform.isMobile ? 40 : kSpacing) : 0, kSpacing, state.isPinned ? 10 : 0),
                  child: MenuAnchor(
                    style: MenuStyle(
                      shape: WidgetStateProperty.all(
                        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    menuChildren: controller.classrooms.map((classroom) {
                      return MenuItemButton(
                        onPressed: () => controller.selectClassroom(classroom),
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
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_drop_down, size: 20),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
            }
            return SizedBox.shrink();
          },
          sliver: SliverToBoxAdapter(
            child: Obx(
              () => controller.selectedClassroom.value == null
                  ? placeHolderEmptyClass()
                  : ClassroomDetailScreen(
                      classroom: controller.selectedClassroom.value!,
                      key: ValueKey(controller.selectedClassroom.value),
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget tabletBuilder() {
    return Column(
      children: [
        const MobileAppbar(),
        const SizedBox(height: kSpacing),
        Expanded(
          child: Obx(
            () => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (userController.userData.value?.role == 'teacher' || userController.userData.value?.role == 'admin') ...[
                  SizedBox(
                    width: 70,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: kSpacing, horizontal: 0),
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
                                    onTap: () => controller.selectClassroom(classroom),
                                    splashFactory: InkRipple.splashFactory,
                                    customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                                    child: ImageWidget(
                                      width: 50,
                                      height: 50,
                                      imageUrl: classroom.image,
                                      bgColor: AppHelper.getBgImageColor(classroom.id),
                                      initial: AppHelper.getInitials(classroom.name),
                                      initialFontSize: 16,
                                      borderRadius: 25,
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
                                          borderRadius: const BorderRadius.horizontal(right: Radius.circular(15)),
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
                ],

                Obx(
                  () => Expanded(
                    child: controller.selectedClassroom.value == null
                        ? placeHolderEmptyClass()
                        : ClassroomDetailScreen(
                            classroom: controller.selectedClassroom.value!,
                            key: ValueKey(controller.selectedClassroom.value),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // --- Existing Desktop Builder (Teacher/Student) ---
  Widget desktopBuilder() {
    return Column(
      children: [
        const DesktopAppBar(),
        const SizedBox(height: kSpacing),
        Expanded(
          child: Obx(
            () => Container(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
                color: Theme.of(context).cardColor,
                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (userController.userData.value?.role == 'teacher' || userController.userData.value?.role == 'admin') ...[
                      SizedBox(
                        width: 70,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(vertical: kSpacing, horizontal: 0),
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
                                        onTap: () => controller.selectClassroom(classroom),
                                        splashFactory: InkRipple.splashFactory,
                                        customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                                        child: ImageWidget(
                                          width: 50,
                                          height: 50,
                                          imageUrl: classroom.image,
                                          bgColor: AppHelper.getBgImageColor(classroom.id),
                                          initial: AppHelper.getInitials(classroom.name),
                                          initialFontSize: 16,
                                          borderRadius: 25,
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
                                              borderRadius: const BorderRadius.horizontal(right: Radius.circular(15)),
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
                    ],

                    Obx(
                      () => Expanded(
                        child: controller.selectedClassroom.value == null
                            ? placeHolderEmptyClass()
                            : ClassroomDetailScreen(
                                classroom: controller.selectedClassroom.value!,
                                key: ValueKey(controller.selectedClassroom.value),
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
          const SizedBox(height: kSpacing),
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
