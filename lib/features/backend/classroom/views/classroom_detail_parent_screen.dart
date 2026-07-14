// classroom_detail_parent_screen.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/classroom/components/class_members.dart';
import 'package:skulhub/features/backend/classroom/components/class_today_slots.dart';
import 'package:skulhub/features/backend/classroom/components/class_statistic_component.dart';
import 'package:skulhub/features/backend/classroom/components/class_active_task_quiz_component.dart';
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

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildMobileTabletLayout(context, isTablet: false),
      tabletBuilder: (context, constraints) => _buildMobileTabletLayout(context, isTablet: true),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(context),
    );
  }

  // ===========================================================================
  // MOBILE & TABLET LAYOUT (Selaras dengan classroom_detail_screen)
  // ===========================================================================
  Widget _buildMobileTabletLayout(BuildContext context, {required bool isTablet}) {
    return Obx(() {
      final currentChild = controller.selectedChild.value ?? student;
      final double horizontalPadding = isTablet ? kSpacing * 2.5 : kSpacing * 1.5;

      final subjectCard = Expanded(
        child: _buildCompactMenuCard(
          context,
          title: AppHelper.translate('subject').toTitleCase(),
          icon: Remix.book_open_line,
          color: const Color(0xFF3B82F6),
          onTap: () => AppRoutes.pushGlobalScreen(child: ClassSubjectScreen(classroom: classroom)),
        ),
      );

      final attendanceCard = Expanded(
        child: _buildCompactMenuCard(
          context,
          title: AppHelper.translate('attendance').toTitleCase(),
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
      );

      final timetableCard = Expanded(
        child: _buildCompactMenuCard(
          context,
          title: AppHelper.translate('timetable').toTitleCase(),
          icon: Remix.time_line,
          color: const Color(0xFF8B5CF6),
          onTap: () => AppRoutes.pushGlobalScreen(child: ClassRoutineScreen(classroomId: classroom.id ?? 'xxx')),
        ),
      );

      final usersCard = Expanded(
        child: _buildCompactMenuCard(
          context,
          title: AppHelper.translate('users').toTitleCase(),
          icon: Remix.team_line,
          color: const Color(0xFFF43F5E),
          onTap: () => _openMembersSheet(context),
        ),
      );

      final reportCard = Expanded(
        child: _buildCompactMenuCard(
          context,
          title: AppHelper.translate('report').toTitleCase(),
          icon: Remix.bar_chart_box_line,
          color: const Color(0xFF06B6D4),
          onTap: () {
            if (currentChild == null) return;
            AppRoutes.pushGlobalScreen(
              child: StudentReportViewScreen(classroom: classroom, student: currentChild),
            );
          },
        ),
      );

      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Futuristic Header
            Padding(
              padding: EdgeInsets.fromLTRB(horizontalPadding, kSpacing * 0.5, horizontalPadding, kSpacing * 1.5),
              child: _buildFuturisticHeader(context, !isTablet, currentChild),
            ),

            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: ClassStatisticComponent(classroomId: classroom.id ?? ''),
            ),

            const SizedBox(height: kSpacing * 1.5),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: Text(
                AppHelper.translate('menu_access').toTitleCase(),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(height: kSpacing),

            // 2. Compact Menu Grid Adaptif (Parent tidak ada Lesson program -> 5 items)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: isTablet
                  ? Column(
                      children: [
                        Row(
                          children: [
                            subjectCard,
                            const SizedBox(width: kSpacing),
                            attendanceCard,
                            const SizedBox(width: kSpacing),
                            timetableCard,
                          ],
                        ),
                        const SizedBox(height: kSpacing),
                        Row(
                          children: [
                            usersCard,
                            const SizedBox(width: kSpacing),
                            reportCard,
                            const SizedBox(width: kSpacing),
                            Expanded(child: const SizedBox()), // Spacer
                          ],
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Row(
                          children: [
                            subjectCard,
                            const SizedBox(width: kSpacing),
                            attendanceCard,
                          ],
                        ),
                        const SizedBox(height: kSpacing),
                        Row(
                          children: [
                            timetableCard,
                            const SizedBox(width: kSpacing),
                            usersCard,
                          ],
                        ),
                        const SizedBox(height: kSpacing),
                        Row(
                          children: [
                            reportCard,
                            const SizedBox(width: kSpacing),
                            Expanded(child: const SizedBox()), // Spacer
                          ],
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: kSpacing * 2.5),

            // 3. Content Sections
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClassTodaySlots(
                    classroomId: classroom.id ?? '',
                    key: ValueKey('${classroom.id}_${currentChild?.id}'), // Force update bila child ganti
                    user: currentChild ?? UserModel(),
                  ),
                  const SizedBox(height: kSpacing * 3.5),
                ],
              ),
            ),
            const SafeArea(top: false, child: SizedBox()),
          ],
        ),
      );
    });
  }

  // ===========================================================================
  // DESKTOP LAYOUT (Selaras dengan classroom_detail_screen)
  // ===========================================================================
  Widget _buildDesktopLayout(BuildContext context) {
    return Obx(() {
      final currentChild = controller.selectedChild.value ?? student;

      return Center(
        child: ListView(
          cacheExtent: 100000,
          padding: const EdgeInsets.fromLTRB(kSpacing * 2.5, kSpacing, kSpacing * 2.5, kSpacing * 2.5),
          children: [
            _buildFuturisticHeader(context, false, currentChild),
            const SizedBox(height: kSpacing * 2),

            ClassStatisticComponent(classroomId: classroom.id ?? ''),

            const SizedBox(height: kSpacing * 1.5),
            Text(
              AppHelper.translate('menu_access').toTitleCase(),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: kSpacing),

            Wrap(
              spacing: kSpacing,
              runSpacing: kSpacing,
              children: [
                _buildCompactMenuCard(
                  context,
                  title: AppHelper.translate('subject').toTitleCase(),
                  icon: Remix.book_open_line,
                  color: const Color(0xFF3B82F6),
                  width: 170,
                  onTap: () => AppRoutes.pushGlobalScreen(child: ClassSubjectScreen(classroom: classroom)),
                ),
                _buildCompactMenuCard(
                  context,
                  title: AppHelper.translate('attendance').toTitleCase(),
                  icon: Remix.calendar_check_line,
                  color: const Color(0xFF10B981),
                  width: 170,
                  onTap: () {
                    AppRoutes.pushGlobalScreen(
                      child: SubjectAttendanceStudentViewScreen(
                        classroom: classroom,
                        user: currentChild ?? UserModel(),
                      ),
                    );
                  },
                ),
                _buildCompactMenuCard(
                  context,
                  title: AppHelper.translate('timetable').toTitleCase(),
                  icon: Remix.time_line,
                  color: const Color(0xFF8B5CF6),
                  width: 170,
                  onTap: () => AppRoutes.pushGlobalScreen(child: ClassRoutineScreen(classroomId: classroom.id ?? 'xxx')),
                ),
                _buildCompactMenuCard(
                  context,
                  title: AppHelper.translate('users').toTitleCase(),
                  icon: Remix.team_line,
                  color: const Color(0xFFF43F5E),
                  width: 170,
                  onTap: () => _openMembersSheet(context),
                ),
                _buildCompactMenuCard(
                  context,
                  title: AppHelper.translate('report').toTitleCase(),
                  icon: Remix.bar_chart_box_line,
                  color: const Color(0xFF06B6D4),
                  width: 170,
                  onTap: () {
                    if (currentChild == null) return;
                    AppRoutes.pushGlobalScreen(
                      child: StudentReportViewScreen(classroom: classroom, student: currentChild),
                    );
                  },
                ),
              ],
            ),

            const SizedBox(height: kSpacing * 1.5),
            ClassTodaySlots(
              classroomId: classroom.id ?? '',
              key: ValueKey('${classroom.id}_${currentChild?.id}'),
              user: currentChild ?? UserModel(),
            ),
          ],
        ),
      );
    });
  }

  // ===========================================================================
  // WIDGETS
  // ===========================================================================

  Widget _buildFuturisticHeader(BuildContext context, bool isMobile, UserModel? currentChild) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(kSpacing * 1.5),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.03),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Student Switcher (Fitur khusus Parent)
          PopupMenuButton<UserModel>(
            tooltip: "Switch Child",
            offset: const Offset(0, 40),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            itemBuilder: (context) {
              return controller.myChildren.map((child) {
                return PopupMenuItem(
                  value: child,
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundImage: NetworkImage(child.image ?? ''),
                        backgroundColor: theme.primaryColor.withOpacity(0.1),
                        onBackgroundImageError: (_, __) {},
                        child: child.image == null ? Icon(Remix.user_line, size: 14, color: theme.primaryColor) : null,
                      ),
                      const SizedBox(width: 10),
                      Text(child.name ?? "Student", style: const TextStyle(fontSize: 13)),
                      if (child.id == currentChild?.id) ...[
                        const Spacer(),
                        Icon(Remix.check_line, size: 16, color: theme.primaryColor),
                      ],
                    ],
                  ),
                );
              }).toList();
            },
            onSelected: (selected) {
              if (selected.id != currentChild?.id) {
                controller.selectChild(selected);
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.primaryColor.withOpacity(0.05),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.primaryColor.withOpacity(0.2)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.parent_line, color: theme.primaryColor, size: 14),
                  const SizedBox(width: 8),
                  Text(
                    "Viewing for ${currentChild?.name ?? 'Student'}",
                    style: TextStyle(color: theme.primaryColor, fontWeight: FontWeight.w600, fontSize: 11),
                  ),
                  const SizedBox(width: 4),
                  Icon(Remix.arrow_down_s_line, color: theme.primaryColor, size: 16),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Row 2: Classroom Info (Style mengacu ke classroom_detail_screen)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.primaryColor.withOpacity(0.3), width: 1.2),
                ),
                child: ImageWidget(
                  width: isMobile ? 48 : 56,
                  height: isMobile ? 48 : 56,
                  borderRadius: 100,
                  imageUrl: classroom.image,
                  initial: AppHelper.getInitials(classroom.name),
                  bgColor: AppHelper.getBgImageColor(classroom.id),
                  initialFontSize: isMobile ? 18 : 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      margin: const EdgeInsets.only(bottom: 4),
                      decoration: BoxDecoration(
                        color: theme.primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Remix.price_tag_3_line, color: theme.primaryColor, size: 9),
                          const SizedBox(width: 4),
                          Text(
                            classroom.runningYear ?? AppHelper.translate('academic_year'),
                            style: TextStyle(
                              fontSize: 9,
                              color: theme.primaryColor,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                      child: Text(
                        classroom.name ?? AppHelper.translate('classroom'),
                        style: TextStyle(
                          fontSize: isMobile ? 16 : 18,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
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

  Widget _buildCompactMenuCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    double? width,
  }) {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
            boxShadow: [
              BoxShadow(
                color: theme.shadowColor.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                height: 32,
                width: 32,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withOpacity(0.9),
                  ),
                ),
              ),
              Icon(Remix.arrow_right_s_line, size: 14, color: theme.disabledColor.withOpacity(0.5)),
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
