// classroom_screen.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_detail_screen.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_detail_parent_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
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
  final UserController userController = Get.find<UserController>();

  bool get isParent => userController.userData.value?.role == 'parent';

  Future<void> _onRefresh() async {
    if (isParent) {
      await controller.fetchChildrenForParent();
    } else {
      await controller.fetchClassrooms();
    }
  }

  Widget _buildSleekRefreshButton({bool isDesktop = false}) {
    final theme = Theme.of(context);
    return Tooltip(
      message: AppHelper.translate('refresh_data').toTitleCase(),
      child: InkWell(
        onTap: _onRefresh,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: EdgeInsets.all(isDesktop ? 8 : 8),
          decoration: BoxDecoration(
            color: isDesktop ? theme.scaffoldBackgroundColor : theme.cardColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
            boxShadow: isDesktop ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
          ),
          child: Icon(EvaIcons.sync, color: isDesktop ? theme.disabledColor : theme.primaryColor, size: 18),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Obx(() {
        if (controller.isLoading.value || controller.isLoadingParentData.value) {
          return const LoadingAnimationWidget();
        }

        if (!isParent && controller.classrooms.isEmpty) {
          return _buildGlobalEmptyState(AppHelper.translate('no_classrooms_available_admin'));
        }
        if (isParent && controller.myChildren.isEmpty) {
          return _buildGlobalEmptyState(AppHelper.translate('no_student_data_linked'));
        }

        return RefreshIndicator(
          onRefresh: _onRefresh,
          child: isParent
              ? _buildParentContent()
              : ResponsiveBuilder(
                  mobileBuilder: (context, constraints) => _buildMobileTeacherStudentLayout(),
                  desktopBuilder: (context, constraints) => _buildDesktopTeacherStudentLayout(),
                ),
        );
      }),
    );
  }

  // --- 1. PARENT LAYOUT ---
  Widget _buildParentContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _buildSleekRefreshButton(isDesktop: ResponsiveBuilder.isDesktop(context)),
            ],
          ),
        ),
        Expanded(
          child: Obx(() {
            if (controller.selectedClassroom.value == null) {
              return _buildEmptyStateCard(AppHelper.translate('no_classroom_found_for_child', args: [controller.selectedChild.value?.name ?? AppHelper.translate('this_child')]));
            }
            return _buildCardWrapper(
              child: ClassroomDetailParentScreen(
                controller: controller,
                classroom: controller.selectedClassroom.value!,
                student: controller.selectedChild.value!,
              ),
            );
          }),
        ),
      ],
    );
  }

  // --- 2. MOBILE STUDENT/TEACHER LAYOUT ---
  Widget _buildMobileTeacherStudentLayout() {
    return Obx(() {
      final selected = controller.selectedClassroom.value;

      if (selected == null) {
        return _buildModernMobileClassSelector();
      }

      return _buildCardWrapper(
        child: ClassroomDetailScreen(
          classroom: selected,
          key: ValueKey(selected.id),
        ),
      );
    });
  }

  // Desain List Mobile yang User Friendly & Eye Catching
  Widget _buildModernMobileClassSelector() {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('classroom_list'),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppHelper.translate('select_classroom_to_view_activity'),
                      style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withOpacity(0.5)),
                    ),
                  ],
                ),
              ),
              _buildSleekRefreshButton(isDesktop: false),
            ],
          ),
        ),

        // List Kelas Modern
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 32),
            itemCount: controller.classrooms.length,
            itemBuilder: (context, index) {
              final classroom = controller.classrooms[index];
              return _buildModernListTile(classroom);
            },
          ),
        ),
      ],
    );
  }

  // List Item Minimalis & Produktif
  Widget _buildModernListTile(ClassroomModel classroom) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.04)),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.015),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => controller.selectClassroom(classroom),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                // Avatar Simpel
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
                  ),
                  child: ImageWidget(
                    width: 42,
                    height: 42,
                    borderRadius: 100,
                    imageUrl: classroom.image,
                    initial: AppHelper.getInitials(classroom.name),
                    bgColor: AppHelper.getBgImageColor(classroom.id),
                    initialFontSize: 14,
                  ),
                ),
                const SizedBox(width: 14),

                // Informasi Utama (Rapi & Mudah Dibaca)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        classroom.name ?? AppHelper.translate('unknown'),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: theme.colorScheme.onSurface.withOpacity(0.9),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(EvaIcons.calendarOutline, size: 12, color: theme.disabledColor),
                          const SizedBox(width: 4),
                          Text(
                            classroom.runningYear ?? '-',
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.disabledColor,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Aksen Panah Modern (Soft Color Accent)
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: theme.primaryColor.withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(EvaIcons.arrowIosForward, color: theme.primaryColor, size: 16),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- 3. DESKTOP/TABLET STUDENT/TEACHER LAYOUT ---
  Widget _buildDesktopTeacherStudentLayout() {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 260,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppHelper.translate('classrooms'),
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                        ),
                        _buildSleekRefreshButton(isDesktop: true),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: theme.dividerColor.withOpacity(0.05)),
                  Expanded(
                    child: Obx(() {
                      if (controller.classrooms.isEmpty) {
                        return Center(
                          child: Text(AppHelper.translate('no_classrooms_available'), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
                        );
                      }
                      return ListView.builder(
                        padding: EdgeInsets.zero,
                        itemCount: controller.classrooms.length,
                        itemBuilder: (context, index) {
                          final classroom = controller.classrooms[index];
                          final isSelected = controller.selectedClassroom.value?.id == classroom.id;
                          return _buildSeamlessClassroomTile(classroom, isSelected);
                        },
                      );
                    }),
                  ),
                ],
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: theme.dividerColor.withOpacity(0.05)),
            Expanded(
              child: Obx(() {
                final selected = controller.selectedClassroom.value;
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: selected == null ? _buildEmptyStateContent(AppHelper.translate('learning_your_academic_lesson').toSentenceCase()) : ClassroomDetailScreen(classroom: selected, key: ValueKey(selected.id)),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSeamlessClassroomTile(ClassroomModel classroom, bool isSelected) {
    final theme = Theme.of(context);
    return Material(
      color: isSelected ? theme.primaryColor.withOpacity(0.03) : Colors.transparent,
      child: InkWell(
        onTap: () => controller.selectClassroom(classroom),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: isSelected ? theme.primaryColor : Colors.transparent, width: 3),
              bottom: BorderSide(color: theme.dividerColor.withOpacity(0.02), width: 1),
            ),
          ),
          child: Row(
            children: [
              ImageWidget(
                width: 32,
                height: 32,
                borderRadius: 8,
                imageUrl: classroom.image,
                initial: AppHelper.getInitials(classroom.name),
                bgColor: AppHelper.getBgImageColor(classroom.id),
                initialFontSize: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      classroom.name ?? AppHelper.translate('unknown'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(EvaIcons.hash, size: 10, color: theme.disabledColor),
                        const SizedBox(width: 4),
                        Text(classroom.code ?? '-', style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardWrapper({required Widget child}) {
    if (!ResponsiveBuilder.isDesktop(context)) {
      return child;
    }

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: child,
      ),
    );
  }

  // --- EMPTY STATES ---

  Widget _buildGlobalEmptyState(String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.alertCircleOutline, size: 54, color: Theme.of(context).disabledColor.withOpacity(0.5)),
            const SizedBox(height: 16),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _onRefresh,
              icon: const Icon(EvaIcons.sync, size: 16),
              label: Text(AppHelper.translate('reload_data'), style: const TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                foregroundColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyStateContent(String subtitle) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Theme.of(context).scaffoldBackgroundColor,
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
            ),
            child: Icon(EvaIcons.inbox, size: 42, color: Theme.of(context).disabledColor.withOpacity(0.6)),
          ),
          const SizedBox(height: 20),
          Text(
            AppHelper.translate('select_your_classroom').toSentenceCase(),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _onRefresh,
            icon: const Icon(EvaIcons.sync, size: 16),
            label: Text(AppHelper.translate('reload_data'), style: const TextStyle(fontSize: 13)),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              foregroundColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyStateCard(String subtitle) {
    return _buildCardWrapper(child: _buildEmptyStateContent(subtitle));
  }
}
