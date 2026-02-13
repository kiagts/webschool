import 'package:flutter/material.dart';
import 'package:flutter_sticky_header/flutter_sticky_header.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/Get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_detail_screen.dart';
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

  Future<void> _onRefresh() async {
    if (isParent) {
      await controller.fetchChildrenForParent();
    } else {
      await controller.fetchClassrooms();
    }
  }

  // --- REFRESH BUTTON (Soft & Friendly) ---
  Widget _buildRefreshButton() {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: AppHelper.translate('Refresh Data'),
      decoration: BoxDecoration(
        color: colorScheme.onSurface.withOpacity(0.8),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _onRefresh,
          borderRadius: BorderRadius.circular(12),
          splashColor: colorScheme.primary.withOpacity(0.2),
          highlightColor: colorScheme.primary.withOpacity(0.1),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colorScheme.primary.withOpacity(0.08), // Sangat soft
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colorScheme.primary.withOpacity(0.15),
                width: 1,
              ),
            ),
            child: Icon(
              Icons.refresh_rounded,
              color: colorScheme.primary,
              size: 22,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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

    return Scaffold(
      backgroundColor: bgColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => mobileBuilder(),
        tabletBuilder: (context, constraints) => tabletBuilder(),
        desktopBuilder: (context, constraints) => desktopBuilder(),
      ),
    );
  }

  // ... [Parent Builders tetap sama] ...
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

  Widget _parentMobileBuilder() {
    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const MobileSliverAppbar(),
          SliverToBoxAdapter(
            child: _buildParentContent(),
          ),
        ],
      ),
    );
  }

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
              const SizedBox(height: 16),
              _buildRefreshButton(),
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

  // --- MOBILE BUILDER ---
  Widget mobileBuilder() {
    return RefreshIndicator(
      onRefresh: _onRefresh,
      child: CustomScrollView(
        cacheExtent: 10000,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const MobileSliverAppbar(),
          SliverStickyHeader.builder(
            builder: (context, state) {
              return Obx(() {
                if (controller.classrooms.length == 1) {
                  return const SizedBox.shrink();
                }

                return Container(
                  color: Theme.of(context).cardColor,
                  padding: EdgeInsets.fromLTRB(kSpacing, state.isPinned ? (UniversalPlatform.isMobile ? 40 : kSpacing) : 0, kSpacing, state.isPinned ? 10 : 0),
                  child: Row(
                    children: [
                      // Classroom Picker
                      Expanded(
                        child: InkWell(
                          // MENGGUNAKAN BOTTOM SHEET DISINI
                          onTap: () => _showClassroomBottomSheet(context),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Row(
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
                                  Icons.keyboard_arrow_down_rounded, // Icon yang lebih soft
                                  size: 20,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildRefreshButton(),
                    ],
                  ),
                );
              });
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
      ),
    );
  }

  // --- NEW: AESTHETIC BOTTOM SHEET (FINAL DYNAMIC VERSION) ---
  void _showClassroomBottomSheet(BuildContext context) {
    // 1. Tentukan Deskripsi Berdasarkan Role
    final role = userController.userData.value?.role;
    String description = "";

    if (role == 'student') {
      description = "Pilih kelas untuk mengakses materi pelajaran, jadwal, dan tugas Anda.";
    } else if (role == 'parent') {
      description = "Pilih kelas untuk memantau perkembangan dan aktivitas akademik anak.";
    } else {
      // Untuk Admin / Guru
      description = "Pilih kelas untuk melihat detail akademik dan mengelola data siswa.";
    }

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final theme = Theme.of(context);

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 40,
                offset: const Offset(0, -10),
                spreadRadius: 0,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),

              // Header: Judul & Keterangan Dinamis
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('select_classroom').toTitleCase(),
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          // MENGGUNAKAN VARIABEL DESCRIPTION
                          Text(
                            description,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.textTheme.bodyMedium?.color?.withOpacity(0.6),
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(30),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.dividerColor.withOpacity(0.05),
                        ),
                        child: Icon(Icons.close_rounded, size: 20, color: theme.iconTheme.color?.withOpacity(0.5)),
                      ),
                    ),
                  ],
                ),
              ),

              Divider(height: 1, thickness: 1, color: theme.dividerColor.withOpacity(0.05)),

              // List Kelas
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                  child: Obx(
                    () => Column(
                      children: controller.classrooms.map((classroom) {
                        bool isSelected = controller.selectedClassroom.value?.id == classroom.id;
                        final colorScheme = theme.colorScheme;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                controller.selectClassroom(classroom);
                                Navigator.pop(context);
                              },
                              borderRadius: BorderRadius.circular(20),
                              splashColor: colorScheme.primary.withOpacity(0.05),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isSelected ? colorScheme.primary.withOpacity(0.04) : theme.scaffoldBackgroundColor.withOpacity(0.5),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isSelected ? colorScheme.primary.withOpacity(0.3) : Colors.transparent,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    ImageWidget(
                                      imageUrl: classroom.image,
                                      height: 52,
                                      width: 52,
                                      borderRadius: 16,
                                      initial: AppHelper.getInitials(classroom.name),
                                      bgColor: AppHelper.getBgImageColor(classroom.id ?? ''),
                                      initialFontSize: 18,
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            classroom.name ?? '',
                                            style: theme.textTheme.bodyLarge?.copyWith(
                                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                              fontSize: 15,
                                              color: isSelected ? colorScheme.primary : theme.textTheme.bodyLarge?.color,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 4),
                                          if (isSelected)
                                            Row(
                                              children: [
                                                Icon(Icons.circle, size: 6, color: colorScheme.primary),
                                                const SizedBox(width: 6),
                                                Text(
                                                  "Sedang Aktif",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: colorScheme.primary.withOpacity(0.8),
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            )
                                          else
                                            Text(
                                              "Ketuk untuk memilih",
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: theme.disabledColor,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8.0),
                                      child: isSelected
                                          ? Container(
                                              padding: const EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: colorScheme.primary,
                                                shape: BoxShape.circle,
                                                boxShadow: [BoxShadow(color: colorScheme.primary.withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 4))],
                                              ),
                                              child: const Icon(Icons.check, size: 14, color: Colors.white),
                                            )
                                          : Icon(
                                              Icons.radio_button_unchecked,
                                              size: 24,
                                              color: theme.disabledColor.withOpacity(0.4),
                                            ),
                                    ),
                                  ],
                                ),
                              ),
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
        );
      },
    );
  }

  // --- TABLET BUILDER ---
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
                // SIDEBAR
                if (controller.classrooms.length != 1) ...[
                  SizedBox(
                    width: 70,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0, bottom: 16.0),
                          child: _buildRefreshButton(),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(vertical: 0, horizontal: 0),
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
                      ],
                    ),
                  ),
                  VerticalDivider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
                ],
                // MAIN CONTENT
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

  // --- DESKTOP BUILDER (Sama seperti sebelumnya dengan refresh button baru) ---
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
                    if (controller.classrooms.length != 1) ...[
                      SizedBox(
                        width: 70,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 12.0, bottom: 16.0),
                              child: _buildRefreshButton(),
                            ),
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.symmetric(vertical: 0, horizontal: 0),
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
                          ],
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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
            ),
          ),
        ],
      ),
    ),
  );
}
