// classroom_detail_parent_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/classroom/components/class_active_task_quiz_component.dart';
import 'package:skulhub/features/backend/classroom/components/class_members.dart';
import 'package:skulhub/features/backend/classroom/components/class_statistic_component.dart';
import 'package:skulhub/features/backend/classroom/components/class_today_slots.dart';
import 'package:skulhub/features/backend/classroom/controllers/classroom_controller.dart';
import 'package:skulhub/features/backend/classroom/views/class_routine_screen.dart';
import 'package:skulhub/features/backend/classroom/views/class_subject_screen.dart';
import 'package:skulhub/features/backend/report/views/student_report_view_screen.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_student_view_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class _ParentQuickMenuItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ParentQuickMenuItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class ClassroomDetailParentScreen extends StatelessWidget {
  final ClassroomController controller;
  final ClassroomModel classroom;
  final UserModel? student;
  final StudentParentModel? relation;

  const ClassroomDetailParentScreen({
    super.key,
    required this.controller,
    required this.classroom,
    this.student,
    this.relation,
  });

  List<_ParentQuickMenuItem> _buildMenuItems(BuildContext context, UserModel? currentChild) {
    return [
      _ParentQuickMenuItem(
        title: AppHelper.translate('subject').toTitleCase(),
        subtitle: 'Mapel Kelas',
        icon: Remix.book_open_line,
        color: const Color(0xFF3B82F6),
        onTap: () => AppRoutes.pushGlobalScreen(child: ClassSubjectScreen(classroom: classroom)),
      ),
      _ParentQuickMenuItem(
        title: AppHelper.translate('attendance').toTitleCase(),
        subtitle: 'Absensi Anak',
        icon: Remix.calendar_check_line,
        color: const Color(0xFF10B981),
        onTap: () {
          AppRoutes.pushGlobalScreen(
            child: SubjectAttendanceStudentViewScreen(
              classroom: classroom,
              user: currentChild ?? UserModel(),
            ),
          );
        },
      ),
      _ParentQuickMenuItem(
        title: AppHelper.translate('timetable').toTitleCase(),
        subtitle: 'Jadwal Pelajaran',
        icon: Remix.time_line,
        color: const Color(0xFF8B5CF6),
        onTap: () => AppRoutes.pushGlobalScreen(
          child: ClassRoutineScreen(classroomId: classroom.id ?? 'xxx'),
        ),
      ),
      _ParentQuickMenuItem(
        title: AppHelper.translate('users').toTitleCase(),
        subtitle: 'Wali & Teman Kelas',
        icon: Remix.team_line,
        color: const Color(0xFFF43F5E),
        onTap: () => _openMembersSheet(context),
      ),
      _ParentQuickMenuItem(
        title: AppHelper.translate('report').toTitleCase(),
        subtitle: 'Nilai & Rapor Anak',
        icon: Remix.bar_chart_box_line,
        color: const Color(0xFF06B6D4),
        onTap: () {
          if (currentChild == null) return;
          AppRoutes.pushGlobalScreen(
            child: StudentReportViewScreen(classroom: classroom, student: currentChild),
          );
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildContentLayout(context, isMobile: true, isTablet: false),
      tabletBuilder: (context, constraints) => _buildContentLayout(context, isMobile: false, isTablet: true),
      desktopBuilder: (context, constraints) => _buildContentLayout(context, isMobile: false, isTablet: false),
    );
  }

  Widget _buildContentLayout(
    BuildContext context, {
    required bool isMobile,
    required bool isTablet,
  }) {
    return Obx(() {
      final currentChild = controller.selectedChild.value ?? student;
      final double horizontalPadding = isMobile ? 16.0 : (isTablet ? 24.0 : 28.0);
      final menuItems = _buildMenuItems(context, currentChild);

      return ListView(
        cacheExtent: 10000,
        padding: EdgeInsets.fromLTRB(horizontalPadding, 14, horizontalPadding, 40),
        children: [
          // 1. Clean Minimalist Parent Header + Multi-Child Pill Strip
          _buildMinimalistParentHeader(context, isMobile: isMobile, currentChild: currentChild),
          const SizedBox(height: 14),

          // 2. Class Overview Statistics
          ClassStatisticComponent(
            classroomId: classroom.id ?? '',
            key: ValueKey('stat_${classroom.id}'),
          ),
          const SizedBox(height: 16),

          // 3. Balanced Quick Menu Grid (No empty spacer boxes)
          _buildSectionTitle(
            context,
            title: AppHelper.translate('menu_access').toTitleCase(),
            subtitle: 'Pantau mata pelajaran, kehadiran, jadwal, dan nilai anak',
            icon: Remix.apps_2_line,
          ),
          const SizedBox(height: 10),
          _buildResponsiveMenuGrid(context, menuItems),
          const SizedBox(height: 22),

          // 4. Child's Active & Missed Quizzes / Tasks in this Classroom
          if (currentChild != null) ...[
            ClassActiveTaskQuizComponent(
              classroomId: classroom.id ?? '',
              user: currentChild,
              key: ValueKey('parent_active_task_${classroom.id}_${currentChild.id}'),
            ),
            const SizedBox(height: 22),
          ],

          // 5. Today's Class Schedule & Child's Per-Slot Attendance Status
          ClassTodaySlots(
            classroomId: classroom.id ?? '',
            key: ValueKey('slots_${classroom.id}_${currentChild?.id}'),
            user: currentChild ?? UserModel(),
          ),
        ],
      );
    });
  }

  // ===========================================================================
  // HEADER & MULTI-CHILD SELECTOR
  // ===========================================================================
  Widget _buildMinimalistParentHeader(
    BuildContext context, {
    required bool isMobile,
    required UserModel? currentChild,
  }) {
    final theme = Theme.of(context);
    final hasMultipleChildren = controller.myChildren.length > 1;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Strip: Multi-Child Horizontal Selector Pills (or Single Child Badge)
          if (hasMultipleChildren) ...[
            Row(
              children: [
                Icon(Remix.parent_line, size: 13, color: theme.hintColor),
                const SizedBox(width: 6),
                Text(
                  'Pilih Anak:',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: theme.hintColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: controller.myChildren.map((child) {
                  final isSelected = child.id == currentChild?.id;
                  final childRoom = controller.childClassroomMap[child.id]?.name;

                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      onTap: () {
                        if (!isSelected) controller.selectChild(child);
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected ? theme.primaryColor.withOpacity(0.1) : theme.scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? theme.primaryColor.withOpacity(0.35) : theme.dividerColor.withOpacity(0.08),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ImageWidget(
                              width: 22,
                              height: 22,
                              borderRadius: 11,
                              imageUrl: child.image,
                              initial: AppHelper.getInitials(child.name),
                              bgColor: AppHelper.getBgImageColor(child.id),
                              initialFontSize: 9,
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
                            if (childRoom != null && childRoom.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: isSelected ? theme.primaryColor.withOpacity(0.14) : theme.dividerColor.withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  childRoom,
                                  style: TextStyle(
                                    fontSize: 9.5,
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
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: theme.dividerColor.withOpacity(0.06)),
            ),
          ] else if (currentChild != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: theme.primaryColor.withOpacity(0.07),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.user_smile_line, color: theme.primaryColor, size: 13),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Menampilkan kelas untuk ${currentChild.name ?? "Anak"}',
                      style: TextStyle(
                        color: theme.primaryColor,
                        fontWeight: FontWeight.w500,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Bottom Row: Classroom Details
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: theme.primaryColor.withOpacity(0.22), width: 1.2),
                ),
                child: ImageWidget(
                  width: isMobile ? 44 : 50,
                  height: isMobile ? 44 : 50,
                  borderRadius: 11,
                  imageUrl: classroom.image,
                  initial: AppHelper.getInitials(classroom.name),
                  bgColor: AppHelper.getBgImageColor(classroom.id),
                  initialFontSize: isMobile ? 16 : 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: theme.primaryColor.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Remix.calendar_2_line, color: theme.primaryColor, size: 10),
                              const SizedBox(width: 4),
                              Text(
                                classroom.runningYear ?? AppHelper.translate('academic_year'),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: theme.primaryColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (classroom.code != null && classroom.code!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: theme.dividerColor.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '#${classroom.code}',
                              style: TextStyle(
                                fontSize: 10,
                                color: theme.hintColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      classroom.name ?? AppHelper.translate('classroom'),
                      style: TextStyle(
                        fontSize: isMobile ? 15.5 : 17,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: theme.primaryColor.withOpacity(0.09),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 15, color: theme.primaryColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  color: theme.hintColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResponsiveMenuGrid(BuildContext context, List<_ParentQuickMenuItem> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final int cols = width >= 860 ? 5 : (width >= 540 ? 3 : 2);
        const double spacing = 10.0;
        final double itemWidth = (width - (spacing * (cols - 1))) / cols;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((item) {
            return SizedBox(
              width: itemWidth,
              child: _buildCompactMenuCard(context, item),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildCompactMenuCard(BuildContext context, _ParentQuickMenuItem item) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: theme.dividerColor.withOpacity(0.07)),
          ),
          child: Row(
            children: [
              Container(
                height: 34,
                width: 34,
                decoration: BoxDecoration(
                  color: item.color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(item.icon, color: item.color, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w400,
                        fontSize: 10,
                        color: theme.hintColor,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Remix.arrow_right_s_line,
                size: 14,
                color: theme.hintColor.withOpacity(0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openMembersSheet(BuildContext context) {
    SideSheet.right(
      context: context,
      useRootNavigator: true,
      sheetColor: Theme.of(context).cardColor,
      width: 320,
      body: (BuildContext modalContext) => SafeArea(
        bottom: false,
        child: ClassMembers(classroom: classroom, key: ValueKey(classroom)),
      ),
    );
  }
}
