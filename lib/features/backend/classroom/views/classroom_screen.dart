// classroom_screen.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_detail_parent_screen.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_detail_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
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
  final TextEditingController _searchController = TextEditingController();

  bool get isParent => userController.userData.value?.role == 'parent';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await controller.refreshData();
  }

  Widget _buildSleekRefreshButton({bool isDesktop = false}) {
    final theme = Theme.of(context);
    return Tooltip(
      message: AppHelper.translate('refresh_data').toTitleCase(),
      child: InkWell(
        onTap: _onRefresh,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isDesktop ? theme.scaffoldBackgroundColor : theme.cardColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
          ),
          child: Icon(
            Remix.refresh_line,
            color: isDesktop ? theme.hintColor : theme.primaryColor,
            size: 16,
          ),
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
                  tabletBuilder: (context, constraints) => _buildMobileTeacherStudentLayout(),
                  desktopBuilder: (context, constraints) => _buildDesktopTeacherStudentLayout(),
                ),
        );
      }),
    );
  }

  // ===========================================================================
  // 1. PARENT LAYOUT (Supports Multi-Child Switcher Even If One Child Has No Class)
  // ===========================================================================
  Widget _buildParentContent() {
    return Obx(() {
      final currentChild = controller.selectedChild.value;
      final currentRoom = controller.selectedClassroom.value;

      if (currentRoom == null) {
        return _buildCardWrapper(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (controller.myChildren.length > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: _buildParentChildSelectorStrip(currentChild),
                ),
              Expanded(
                child: _buildEmptyStateContent(
                  AppHelper.translate(
                    'no_classroom_found_for_child',
                    args: [currentChild?.name ?? AppHelper.translate('this_child')],
                  ),
                ),
              ),
            ],
          ),
        );
      }

      return _buildCardWrapper(
        child: ClassroomDetailParentScreen(
          controller: controller,
          classroom: currentRoom,
          student: currentChild,
        ),
      );
    });
  }

  Widget _buildParentChildSelectorStrip(UserModel? currentChild) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: controller.myChildren.map((child) {
          final isSelected = child.id == currentChild?.id;
          final roomName = controller.childClassroomMap[child.id]?.name;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () => controller.selectChild(child),
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? theme.primaryColor.withOpacity(0.1) : theme.cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? theme.primaryColor.withOpacity(0.35) : theme.dividerColor.withOpacity(0.1),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ImageWidget(
                      width: 24,
                      height: 24,
                      borderRadius: 12,
                      imageUrl: child.image,
                      initial: AppHelper.getInitials(child.name),
                      bgColor: AppHelper.getBgImageColor(child.id),
                      initialFontSize: 10,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      child.name ?? 'Siswa',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface,
                      ),
                    ),
                    if (roomName != null && roomName.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isSelected ? theme.primaryColor.withOpacity(0.14) : theme.dividerColor.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          roomName,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: isSelected ? theme.primaryColor : theme.hintColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ===========================================================================
  // 2. MOBILE & TABLET LAYOUT
  // ===========================================================================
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

  Widget _buildModernMobileClassSelector() {
    final theme = Theme.of(context);
    final showSearch = controller.classrooms.length > 3;

    return Obx(() {
      final list = controller.filteredClassrooms;

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.dividerColor.withOpacity(0.07)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: theme.primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Remix.mind_map, color: theme.primaryColor, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('select_your_classroom').toTitleCase(),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${controller.classrooms.length} ${AppHelper.translate('classrooms')}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w400,
                              color: theme.hintColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildSleekRefreshButton(),
                  ],
                ),
                if (showSearch) ...[
                  const SizedBox(height: 12),
                  _buildSearchField(theme),
                ],
              ],
            ),
          ),

          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  AppHelper.translate('no_results_found'),
                  style: TextStyle(fontSize: 12.5, color: theme.hintColor),
                ),
              ),
            )
          else
            ...list.map((classroom) => _buildModernListTile(classroom)),
        ],
      );
    });
  }

  Widget _buildSearchField(ThemeData theme, {bool isCompact = false}) {
    return SizedBox(
      height: isCompact ? 36 : 40,
      child: TextField(
        controller: _searchController,
        onChanged: (val) => controller.searchQuery.value = val,
        style: TextStyle(fontSize: 12.5, color: theme.colorScheme.onSurface),
        decoration: InputDecoration(
          hintText: '${AppHelper.translate('search')} ${AppHelper.translate('classroom')}...',
          hintStyle: TextStyle(fontSize: 12, color: theme.hintColor.withOpacity(0.7)),
          prefixIcon: Icon(Remix.search_line, size: 15, color: theme.hintColor),
          suffixIcon: Obx(() {
            if (controller.searchQuery.value.isEmpty) return const SizedBox.shrink();
            return IconButton(
              icon: Icon(Remix.close_circle_fill, size: 15, color: theme.hintColor),
              onPressed: () {
                _searchController.clear();
                controller.searchQuery.value = '';
              },
            );
          }),
          filled: true,
          fillColor: theme.scaffoldBackgroundColor.withOpacity(0.6),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: theme.dividerColor.withOpacity(0.08)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: theme.dividerColor.withOpacity(0.08)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: theme.primaryColor.withOpacity(0.4)),
          ),
        ),
      ),
    );
  }

  Widget _buildModernListTile(ClassroomModel classroom) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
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
                ImageWidget(
                  width: 42,
                  height: 42,
                  borderRadius: 12,
                  imageUrl: classroom.image,
                  initial: AppHelper.getInitials(classroom.name),
                  bgColor: AppHelper.getBgImageColor(classroom.id),
                  initialFontSize: 14,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        classroom.name ?? AppHelper.translate('unknown'),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: theme.colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (classroom.code != null && classroom.code!.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: theme.primaryColor.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                classroom.code!,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: theme.primaryColor,
                                ),
                              ),
                            ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(EvaIcons.calendarOutline, size: 11, color: theme.hintColor),
                              const SizedBox(width: 4),
                              Text(
                                classroom.runningYear ?? '-',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.hintColor,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: theme.primaryColor.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Remix.arrow_right_s_line, color: theme.primaryColor, size: 16),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 3. DESKTOP SPLIT-PANE LAYOUT
  // ===========================================================================
  Widget _buildDesktopTeacherStudentLayout() {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left Sidebar: Classroom Selector
            SizedBox(
              width: 265,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      AppHelper.translate('classrooms').toTitleCase(),
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: theme.primaryColor.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${controller.classrooms.length}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: theme.primaryColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _buildSleekRefreshButton(isDesktop: true),
                          ],
                        ),
                        if (controller.classrooms.length > 3) ...[
                          const SizedBox(height: 10),
                          _buildSearchField(theme, isCompact: true),
                        ],
                      ],
                    ),
                  ),
                  Divider(height: 1, color: theme.dividerColor.withOpacity(0.06)),
                  Expanded(
                    child: Obx(() {
                      final list = controller.filteredClassrooms;
                      if (list.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Text(
                              AppHelper.translate('no_results_found'),
                              style: TextStyle(fontSize: 12, color: theme.hintColor),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        itemCount: list.length,
                        itemBuilder: (context, index) {
                          final classroom = list[index];
                          return Obx(() {
                            final isSelected = controller.selectedClassroom.value?.id == classroom.id;
                            return _buildSeamlessClassroomTile(classroom, isSelected);
                          });
                        },
                      );
                    }),
                  ),
                ],
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: theme.dividerColor.withOpacity(0.06)),
            // Right Detail Area
            Expanded(
              child: Obx(() {
                final selected = controller.selectedClassroom.value;
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: selected == null
                      ? _buildEmptyStateContent(
                          AppHelper.translate('learning_your_academic_lesson').toSentenceCase(),
                        )
                      : ClassroomDetailScreen(
                          classroom: selected,
                          key: ValueKey(selected.id),
                        ),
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: isSelected ? theme.primaryColor.withOpacity(0.08) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: () => controller.selectClassroom(classroom),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 3,
                  height: isSelected ? 24 : 0,
                  margin: EdgeInsets.only(right: isSelected ? 8 : 0),
                  decoration: BoxDecoration(
                    color: theme.primaryColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                ImageWidget(
                  width: 34,
                  height: 34,
                  borderRadius: 9,
                  imageUrl: classroom.image,
                  initial: AppHelper.getInitials(classroom.name),
                  bgColor: AppHelper.getBgImageColor(classroom.id),
                  initialFontSize: 12,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        classroom.name ?? AppHelper.translate('unknown'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              classroom.code != null && classroom.code!.isNotEmpty ? '${classroom.code} • ${classroom.runningYear ?? ''}' : (classroom.runningYear ?? '-'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w400,
                                color: theme.hintColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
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
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: child,
      ),
    );
  }

  // ===========================================================================
  // EMPTY STATES
  // ===========================================================================
  Widget _buildGlobalEmptyState(String subtitle) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.dividerColor.withOpacity(0.05),
              ),
              child: Icon(EvaIcons.alertCircleOutline, size: 42, color: theme.hintColor),
            ),
            const SizedBox(height: 16),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.hintColor, fontSize: 13, fontWeight: FontWeight.w400),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _onRefresh,
              icon: const Icon(EvaIcons.sync, size: 15),
              label: Text(AppHelper.translate('reload_data'), style: const TextStyle(fontSize: 12.5)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: theme.dividerColor.withOpacity(0.12)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                foregroundColor: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyStateContent(String subtitle) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.scaffoldBackgroundColor,
                border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
              ),
              child: Icon(EvaIcons.inbox, size: 36, color: theme.hintColor),
            ),
            const SizedBox(height: 16),
            Text(
              AppHelper.translate('select_your_classroom').toSentenceCase(),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: TextStyle(fontSize: 12, color: theme.hintColor, fontWeight: FontWeight.w400),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _onRefresh,
              icon: const Icon(EvaIcons.sync, size: 15),
              label: Text(AppHelper.translate('reload_data'), style: const TextStyle(fontSize: 12.5)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: theme.dividerColor.withOpacity(0.12)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                foregroundColor: theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
