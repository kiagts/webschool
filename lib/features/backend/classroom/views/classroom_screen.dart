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

      return ClassroomDetailParentScreen(
        controller: controller,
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
                  child: InkWell(
                    onTap: () => _showClassroomDialog(context),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min, // Keep it compact
                        children: [
                          Flexible(
                            child: Text(
                              controller.selectedClassroom.value == null ? AppHelper.translate('select_classroom').toTitleCase() : controller.selectedClassroom.value!.name ?? '',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: controller.selectedClassroom.value == null ? Theme.of(context).colorScheme.onSurface.withOpacity(0.8) : Theme.of(context).colorScheme.onSurface,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.keyboard_arrow_down,
                            size: 20,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ],
                      ),
                    ),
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

  void _showClassroomDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        insetPadding: EdgeInsets.all(kSpacing),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: Theme.of(context).cardColor,
        child: Container(
          padding: const EdgeInsets.all(kSpacing),

          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
            maxWidth: 700,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppHelper.translate('select_classroom').toTitleCase(),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Icon(Icons.close, size: 20, color: Theme.of(context).hintColor),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: Obx(
                    () => Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: controller.classrooms.map((classroom) {
                        bool isSelected = controller.selectedClassroom.value?.id == classroom.id;
                        return InkWell(
                          onTap: () {
                            controller.selectClassroom(classroom);
                            Navigator.pop(context);
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: isSelected ? Theme.of(context).colorScheme.primary.withOpacity(0.1) : Theme.of(context).scaffoldBackgroundColor,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).dividerColor.withOpacity(0.5),
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ImageWidget(
                                  imageUrl: classroom.image,
                                  height: 30,
                                  width: 30,
                                  borderRadius: 30,
                                  initial: AppHelper.getInitials(classroom.name),
                                  bgColor: AppHelper.getBgImageColor(classroom.id ?? ''),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    classroom.name ?? '',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                      color: isSelected ? Theme.of(context).colorScheme.primary : null,
                                      fontSize: 13,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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
