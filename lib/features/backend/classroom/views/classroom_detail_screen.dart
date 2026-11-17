// classroom_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/components/class_organization_component.dart';
import 'package:skulhub/features/backend/classroom/components/class_study_program.dart';
import 'package:skulhub/features/backend/classroom/components/class_today_slots.dart';
import 'package:skulhub/features/backend/classroom/views/class_subject_screen.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_journal_screen.dart';
import 'package:skulhub/features/backend/report/views/student_report_view_screen.dart';
import 'package:skulhub/features/backend/report/views/student_subject_report_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/classroom_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../subject_attendance/views/subject_attendance_admin_view_screen.dart';
import '../../subject_attendance/views/subject_attendance_student_view_screen.dart';
import '../components/class_active_task_quiz_component.dart';
import '../components/class_members.dart';
import '../components/class_statistic_component.dart';
import '../controllers/classroom_controller.dart';
import 'class_routine_screen.dart';

class _QuickMenuItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _QuickMenuItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class ClassroomDetailScreen extends StatefulWidget {
  final ClassroomModel classroom;

  const ClassroomDetailScreen({super.key, required this.classroom});

  @override
  State<ClassroomDetailScreen> createState() => _ClassroomDetailScreenState();
}

class _ClassroomDetailScreenState extends State<ClassroomDetailScreen> {
  final Rxn<UserModel> user = Get.find<UserController>().userData;
  ClassroomController get _classroomController => Get.find<ClassroomController>();

  ClassroomModel get _activeClassroom => _classroomController.selectedClassroom.value?.id == widget.classroom.id ? (_classroomController.selectedClassroom.value ?? widget.classroom) : widget.classroom;

  List<_QuickMenuItem> _buildMenuItems(ClassroomModel room) {
    final bool canAccessJournal = room.canAccessClassJournal(user.value?.id, user.value?.role);
    return [
      _QuickMenuItem(
        title: AppHelper.translate('subject').toTitleCase(),
        subtitle: AppHelper.translate('subjects').toTitleCase(),
        icon: Remix.book_open_line,
        color: const Color(0xFF3B82F6),
        onTap: () => AppRoutes.pushGlobalScreen(
          child: ClassSubjectScreen(classroom: room),
        ),
      ),
      _QuickMenuItem(
        title: AppHelper.translate('lesson').toTitleCase(),
        subtitle: AppHelper.translate('modules').toTitleCase(),
        icon: Remix.file_list_3_line,
        color: const Color(0xFF6366F1),
        onTap: _handleStudyProgramNavigation,
      ),
      _QuickMenuItem(
        title: AppHelper.translate('attendance').toTitleCase(),
        subtitle: AppHelper.translate('attendance').toTitleCase(),
        icon: Remix.calendar_check_line,
        color: const Color(0xFF10B981),
        onTap: _handleAttendanceNavigation,
      ),
      if (canAccessJournal)
        _QuickMenuItem(
          title: AppHelper.translate('class_journal').toTitleCase(),
          subtitle: AppHelper.translate('per_period_and_teacher_log'),
          icon: Remix.book_read_line,
          color: const Color(0xFF0EA5E9),
          onTap: () => AppRoutes.pushGlobalScreen(
            child: ClassroomJournalScreen(classroom: room),
          ),
        ),
      _QuickMenuItem(
        title: AppHelper.translate('timetable').toTitleCase(),
        subtitle: AppHelper.translate('timetable').toTitleCase(),
        icon: Remix.time_line,
        color: const Color(0xFF8B5CF6),
        onTap: () => AppRoutes.pushGlobalScreen(
          child: ClassRoutineScreen(classroomId: room.id ?? 'xxx'),
        ),
      ),
      _QuickMenuItem(
        title: AppHelper.translate('users').toTitleCase(),
        subtitle: '${AppHelper.translate('students').toTitleCase()} & ${AppHelper.translate('teachers').toTitleCase()}',
        icon: Remix.team_line,
        color: const Color(0xFFF59E0B),
        onTap: _openMembersSheet,
      ),
      _QuickMenuItem(
        title: AppHelper.translate('report').toTitleCase(),
        subtitle: AppHelper.translate('report').toTitleCase(),
        icon: Remix.bar_chart_box_line,
        color: const Color(0xFF06B6D4),
        onTap: _handleReportNavigation,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildContentLayout(isMobile: true, isTablet: false),
      tabletBuilder: (context, constraints) => _buildContentLayout(isMobile: false, isTablet: true),
      desktopBuilder: (context, constraints) => _buildContentLayout(isMobile: false, isTablet: false),
    );
  }

  Widget _buildContentLayout({required bool isMobile, required bool isTablet}) {
    final double horizontalPadding = isMobile ? 16.0 : (isTablet ? 24.0 : 28.0);

    return ListView(
      cacheExtent: 10000,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        14,
        horizontalPadding,
        40,
      ),
      children: [
        // 1. Clean Minimalist Classroom Header
        Obx(() => _buildMinimalistHeader(_activeClassroom, isMobile: isMobile)),
        const SizedBox(height: 12),

        // 2. Modular Classroom Organization Structure, Teams & Journal Component
        Obx(
          () => ClassOrganizationComponent(
            classroom: _activeClassroom,
            isMobile: isMobile,
            isTablet: isTablet,
          ),
        ),
        const SizedBox(height: 14),

        // 3. Clean Modern Class Statistics & Catchy Gradient Graph
        ClassStatisticComponent(
          classroomId: widget.classroom.id ?? '',
          key: ValueKey('stat_${widget.classroom.id}'),
        ),
        const SizedBox(height: 16),

        // 4. Quick Navigation Menu Grid (Desktop 4 Columns)
        Obx(
          () => _buildResponsiveMenuGrid(
            _buildMenuItems(_activeClassroom),
            isMobile: isMobile,
            isTablet: isTablet,
          ),
        ),
        const SizedBox(height: 22),

        // 5. Active Quizzes & Tasks Section
        ClassActiveTaskQuizComponent(
          classroomId: widget.classroom.id ?? '',
          user: user.value,
          key: ValueKey(
            'active_task_${widget.classroom.id}_${user.value?.id}',
          ),
        ),
        const SizedBox(height: 22),

        // 6. Today's Schedule Slots & Live Progress
        ClassTodaySlots(
          classroomId: widget.classroom.id ?? '',
          user: user.value ?? UserModel(),
          key: ValueKey('slots_${widget.classroom.id}_${user.value?.id}'),
        ),
      ],
    );
  }

  // ===========================================================================
  // HEADER & MENU WIDGETS (SOFT SUBTLE BORDERS)
  // ===========================================================================
  Widget _buildMinimalistHeader(
    ClassroomModel room, {
    required bool isMobile,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final subtleBorder = isDark ? Colors.white.withOpacity(0.06) : theme.dividerColor.withOpacity(0.06);

    final classroomController = Get.find<ClassroomController>();
    final hasMultipleClasses = classroomController.classrooms.length > 1;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: subtleBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (hasMultipleClasses && !ResponsiveBuilder.isDesktop(context)) ...[
            InkWell(
              onTap: () => classroomController.selectClassroom(null),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: subtleBorder),
                ),
                child: Icon(
                  Remix.arrow_left_s_line,
                  size: 18,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],

          // Classroom Avatar
          ImageWidget(
            width: isMobile ? 44 : 48,
            height: isMobile ? 44 : 48,
            borderRadius: 12,
            imageUrl: room.image,
            initial: AppHelper.getInitials(room.name),
            bgColor: AppHelper.getBgImageColor(room.id),
            initialFontSize: isMobile ? 16 : 18,
          ),
          const SizedBox(width: 12),

          // Classroom Name & Badges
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: theme.primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Remix.calendar_2_line,
                            color: theme.primaryColor,
                            size: 10,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            room.runningYear ?? AppHelper.translate('academic_year'),
                            style: TextStyle(
                              fontSize: 10,
                              color: theme.primaryColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (room.code != null && room.code!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: theme.dividerColor.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '#${room.code}',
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
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: hasMultipleClasses
                      ? () {
                          ClassroomSelectBottomSheet.show(
                            context,
                            classrooms: classroomController.classrooms,
                            selectedClassroom: room,
                            onClassroomSelected: (newClassroom) {
                              classroomController.selectClassroom(newClassroom);
                            },
                          );
                        }
                      : null,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          room.name ?? AppHelper.translate('classroom'),
                          style: TextStyle(
                            fontSize: isMobile ? 15.5 : 17,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (hasMultipleClasses) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Remix.arrow_down_s_line,
                          color: theme.hintColor,
                          size: 17,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (hasMultipleClasses && !isMobile) ...[
            const SizedBox(width: 8),
            InkWell(
              onTap: () {
                ClassroomSelectBottomSheet.show(
                  context,
                  classrooms: classroomController.classrooms,
                  selectedClassroom: room,
                  onClassroomSelected: (newClassroom) {
                    classroomController.selectClassroom(newClassroom);
                  },
                );
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: subtleBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Remix.swap_box_line,
                      size: 14,
                      color: theme.primaryColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppHelper.translate('switch_classroom').toTitleCase(),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Quick Menu Grid: Tampilan Desktop = 4 Kolom, Tablet = 3 Kolom, Mobile = 2 Kolom
  Widget _buildResponsiveMenuGrid(
    List<_QuickMenuItem> items, {
    required bool isMobile,
    required bool isTablet,
  }) {
    final int cols = isMobile ? 2 : (isTablet ? 3 : 4);
    final List<Widget> cards = items.map((item) => _buildCompactMenuCard(item)).toList();

    final List<Widget> rows = [];
    for (int i = 0; i < cards.length; i += cols) {
      final int end = (i + cols < cards.length) ? i + cols : cards.length;
      final List<Widget> rowChildren = [];
      for (int j = i; j < i + cols; j++) {
        if (j > i) {
          rowChildren.add(const SizedBox(width: 10));
        }
        if (j < end) {
          rowChildren.add(Expanded(child: cards[j]));
        } else {
          rowChildren.add(const Expanded(child: SizedBox.shrink()));
        }
      }
      if (rows.isNotEmpty) {
        rows.add(const SizedBox(height: 10));
      }
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: rowChildren,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rows,
    );
  }

  Widget _buildCompactMenuCard(_QuickMenuItem item) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final subtleBorder = isDark ? Colors.white.withOpacity(0.06) : theme.dividerColor.withOpacity(0.06);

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
            border: Border.all(color: subtleBorder),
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
                color: theme.hintColor.withOpacity(0.45),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleStudyProgramNavigation() {
    AppRoutes.pushGlobalScreen(
      child: ClassStudyProgram(classroomId: _activeClassroom.id ?? ''),
    );
  }

  void _openMembersSheet() {
    final room = _activeClassroom;
    SideSheet.right(
      context: context,
      useRootNavigator: true,
      sheetColor: Theme.of(context).cardColor,
      width: 320,
      body: (BuildContext modalContext) => SafeArea(
        bottom: false,
        child: ClassMembers(
          classroom: room,
          key: ValueKey(room),
        ),
      ),
    );
  }

  void _handleAttendanceNavigation() {
    if (user.value == null) return;
    final room = _activeClassroom;
    final role = user.value?.role ?? '';
    if (role == 'admin' || role == 'principal' || role == 'teacher') {
      AppRoutes.pushGlobalScreen(
        child: SubjectAttendanceAdminViewScreen(classroom: room),
      );
    } else {
      AppRoutes.pushGlobalScreen(
        child: SubjectAttendanceStudentViewScreen(
          classroom: room,
          user: user.value!,
        ),
      );
    }
  }

  void _handleReportNavigation() {
    final room = _activeClassroom;
    final role = user.value?.role ?? '';
    if (role == 'admin' || role == 'principal' || role == 'teacher') {
      AppRoutes.pushGlobalScreen(
        child: StudentSubjectReportScreen(classroom: room),
      );
    } else if (role == 'student' && user.value != null) {
      AppRoutes.pushGlobalScreen(
        child: StudentReportViewScreen(
          classroom: room,
          student: user.value!,
        ),
      );
    }
  }
}
