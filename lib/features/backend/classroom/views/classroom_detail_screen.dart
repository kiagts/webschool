// classroom_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/components/class_study_program.dart';
import 'package:skulhub/features/backend/classroom/components/class_today_slots.dart';
import 'package:skulhub/features/backend/classroom/views/class_subject_screen.dart';
import 'package:skulhub/features/backend/report/views/student_report_view_screen.dart';
import 'package:skulhub/features/backend/report/views/student_subject_report_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import 'package:skulhub/shared_components/backend/widget/classroom_select_bottom_sheet.dart';

import '../components/class_statistic_component.dart';
import '../controllers/classroom_controller.dart';

import '../../subject_attendance/views/subject_attendance_admin_view_screen.dart';
import '../../subject_attendance/views/subject_attendance_student_view_screen.dart';
import '../components/class_active_task_quiz_component.dart';
import '../components/class_members.dart';
import 'class_routine_screen.dart';

class ClassroomDetailScreen extends StatefulWidget {
  final ClassroomModel classroom;

  const ClassroomDetailScreen({super.key, required this.classroom});

  @override
  State<ClassroomDetailScreen> createState() => _ClassroomDetailScreenState();
}

class _ClassroomDetailScreenState extends State<ClassroomDetailScreen> {
  Rxn<UserModel> user = Get.find<UserController>().userData;

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      // Mobile & Tablet sekarang berbagi logika struktur yang sama (full screen)
      mobileBuilder: (context, constraints) => _buildMobileTabletLayout(isTablet: false),
      tabletBuilder: (context, constraints) => _buildMobileTabletLayout(isTablet: true),
      // Desktop tetap terpusat dengan constrained box
      desktopBuilder: (context, constraints) => _buildDesktopLayout(),
    );
  }

  // ===========================================================================
  // MOBILE & TABLET LAYOUT (Full Screen Adaptif)
  // ===========================================================================
  Widget _buildMobileTabletLayout({required bool isTablet}) {
    // Margin horizontal disesuaikan, tablet sedikit lebih lega
    final double horizontalPadding = isTablet ? kSpacing * 2.5 : kSpacing * 1.5;

    // Persiapan Card Widgets untuk layouting yang lebih bersih
    final subjectCard = Expanded(
      child: _buildCompactMenuCard(
        title: AppHelper.translate('subject').toTitleCase(),
        icon: Remix.book_open_line,
        color: const Color(0xFF3B82F6),
        onTap: () => AppRoutes.pushGlobalScreen(child: ClassSubjectScreen(classroom: widget.classroom)),
      ),
    );

    final lessonCard = Expanded(
      child: _buildCompactMenuCard(
        title: AppHelper.translate('lesson').toTitleCase(),
        icon: Remix.file_list_3_line,
        color: const Color(0xFFF59E0B),
        onTap: () => _handleStudyProgramNavigation(),
      ),
    );

    final attendanceCard = Expanded(
      child: _buildCompactMenuCard(
        title: AppHelper.translate('attendance').toTitleCase(),
        icon: Remix.calendar_check_line,
        color: const Color(0xFF10B981),
        onTap: () => _handleAttendanceNavigation(),
      ),
    );

    final timetableCard = Expanded(
      child: _buildCompactMenuCard(
        title: AppHelper.translate('timetable').toTitleCase(),
        icon: Remix.time_line,
        color: const Color(0xFF8B5CF6),
        onTap: () => AppRoutes.pushGlobalScreen(child: ClassRoutineScreen(classroomId: widget.classroom.id ?? 'xxx')),
      ),
    );

    final usersCard = Expanded(
      child: _buildCompactMenuCard(
        title: AppHelper.translate('users').toTitleCase(),
        icon: Remix.team_line,
        color: const Color(0xFFF43F5E),
        onTap: () => _openMembersSheet(),
      ),
    );

    final reportCard = Expanded(
      child: _buildCompactMenuCard(
        title: AppHelper.translate('report').toTitleCase(),
        icon: Remix.bar_chart_box_line,
        color: const Color(0xFF06B6D4),
        onTap: () => _handleReportNavigation(),
      ),
    );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Futuristic Header
          Padding(
            padding: EdgeInsets.fromLTRB(horizontalPadding, kSpacing * 0.5, horizontalPadding, kSpacing * 1.5),
            // Header menggunakan ukuran desktop jika tablet agar proporsional
            child: _buildFuturisticHeader(!isTablet),
          ),

          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: ClassStatisticComponent(classroomId: widget.classroom.id ?? ''),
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

          // 2. Compact Menu Grid Adaptif
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: isTablet
                // TABLET: 3 Kolom per Baris agar tidak over-stretched
                ? Column(
                    children: [
                      Row(
                        children: [
                          subjectCard,
                          const SizedBox(width: kSpacing),
                          lessonCard,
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
                          const SizedBox(width: kSpacing),
                          reportCard,
                        ],
                      ),
                    ],
                  )
                // MOBILE: 2 Kolom per Baris
                : Column(
                    children: [
                      Row(
                        children: [
                          subjectCard,
                          const SizedBox(width: kSpacing),
                          lessonCard,
                        ],
                      ),
                      const SizedBox(height: kSpacing),
                      Row(
                        children: [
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
                ClassActiveTaskQuizComponent(
                  classroomId: widget.classroom.id ?? '',
                  user: user.value,
                ),
                const SizedBox(height: kSpacing * 1.5),
                ClassTodaySlots(
                  classroomId: widget.classroom.id ?? '',
                  user: user.value ?? UserModel(),
                  key: ValueKey(widget.classroom.id),
                ),
                const SizedBox(height: kSpacing * 3.5),
              ],
            ),
          ),
          const SafeArea(top: false, child: SizedBox()),
        ],
      ),
    );
  }

  // ===========================================================================
  // DESKTOP LAYOUT (Terpusat & Bebas Distraksi)
  // ===========================================================================
  Widget _buildDesktopLayout() {
    return Center(
      child: ListView(
        cacheExtent: 100000,
        padding: const EdgeInsets.fromLTRB(kSpacing * 2.5, kSpacing, kSpacing * 2.5, kSpacing * 2.5),
        children: [
          _buildFuturisticHeader(false),
          const SizedBox(height: kSpacing * 2),
          ClassStatisticComponent(classroomId: widget.classroom.id ?? ''),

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

          // Menu Cards Horizontal Wrap
          Wrap(
            spacing: kSpacing,
            runSpacing: kSpacing,
            children: [
              _buildCompactMenuCard(
                title: AppHelper.translate('subject').toTitleCase(),
                icon: Remix.book_open_line,
                color: const Color(0xFF3B82F6),
                width: 170,
                onTap: () => AppRoutes.pushGlobalScreen(child: ClassSubjectScreen(classroom: widget.classroom)),
              ),
              _buildCompactMenuCard(
                title: AppHelper.translate('lesson').toTitleCase(),
                icon: Remix.file_list_3_line,
                color: const Color(0xFFF59E0B),
                width: 170,
                onTap: () => _handleStudyProgramNavigation(),
              ),
              _buildCompactMenuCard(
                title: AppHelper.translate('attendance').toTitleCase(),
                icon: Remix.calendar_check_line,
                color: const Color(0xFF10B981),
                width: 170,
                onTap: () => _handleAttendanceNavigation(),
              ),
              _buildCompactMenuCard(
                title: AppHelper.translate('timetable').toTitleCase(),
                icon: Remix.time_line,
                color: const Color(0xFF8B5CF6),
                width: 170,
                onTap: () => AppRoutes.pushGlobalScreen(child: ClassRoutineScreen(classroomId: widget.classroom.id ?? 'xxx')),
              ),
              _buildCompactMenuCard(
                title: AppHelper.translate('users').toTitleCase(),
                icon: Remix.team_line,
                color: const Color(0xFFF43F5E),
                width: 170,
                onTap: () => _openMembersSheet(),
              ),
              _buildCompactMenuCard(
                title: AppHelper.translate('report').toTitleCase(),
                icon: Remix.bar_chart_box_line,
                color: const Color(0xFF06B6D4),
                width: 170,
                onTap: () => _handleReportNavigation(),
              ),
            ],
          ),
          const SizedBox(height: kSpacing * 3),

          // Konten Utama Kelas
          ClassActiveTaskQuizComponent(
            classroomId: widget.classroom.id ?? '',
            user: user.value,
          ),
          const SizedBox(height: kSpacing * 1.5),
          ClassTodaySlots(
            classroomId: widget.classroom.id ?? '',
            user: user.value ?? UserModel(),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // WIDGETS
  // ===========================================================================

  Widget _buildFuturisticHeader(bool isMobile) {
    final theme = Theme.of(context);
    final classroomController = Get.find<ClassroomController>();
    final hasMultipleClasses = classroomController.classrooms.length > 1;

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
      child: Row(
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
              imageUrl: widget.classroom.image,
              initial: AppHelper.getInitials(widget.classroom.name),
              bgColor: AppHelper.getBgImageColor(widget.classroom.id),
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
                        widget.classroom.runningYear ?? AppHelper.translate('academic_year'),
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

                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: hasMultipleClasses
                        ? () {
                            ClassroomSelectBottomSheet.show(
                              context,
                              classrooms: classroomController.classrooms,
                              selectedClassroom: widget.classroom,
                              onClassroomSelected: (newClassroom) {
                                classroomController.selectClassroom(newClassroom);
                              },
                            );
                          }
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              widget.classroom.name ?? AppHelper.translate('classroom'),
                              style: TextStyle(
                                fontSize: isMobile ? 16 : 18,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurface,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (hasMultipleClasses) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Remix.arrow_down_s_line,
                              color: theme.disabledColor,
                              size: 18,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactMenuCard({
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

  void _handleStudyProgramNavigation() {
    AppRoutes.pushGlobalScreen(child: ClassStudyProgram(classroomId: widget.classroom.id ?? ''));
  }

  void _openMembersSheet() {
    SideSheet.right(
      context: context,
      useRootNavigator: true,
      sheetColor: Theme.of(context).cardColor,
      width: 320,
      body: (BuildContext modalContext) => SafeArea(
        bottom: false,
        child: ClassMembers(classroom: widget.classroom, key: ValueKey(widget.classroom)),
      ),
    );
  }

  void _handleAttendanceNavigation() {
    if (user.value == null) return;
    if (user.value?.role == 'admin' || user.value?.role == 'teacher') {
      AppRoutes.pushGlobalScreen(child: SubjectAttendanceAdminViewScreen(classroom: widget.classroom));
    } else {
      AppRoutes.pushGlobalScreen(
        child: SubjectAttendanceStudentViewScreen(classroom: widget.classroom, user: user.value!),
      );
    }
  }

  void _handleReportNavigation() {
    if (user.value?.role == 'admin' || user.value?.role == 'teacher') {
      AppRoutes.pushGlobalScreen(child: StudentSubjectReportScreen(classroom: widget.classroom));
    } else if (user.value?.role == 'student') {
      if (user.value == null) return;
      AppRoutes.pushGlobalScreen(
        child: StudentReportViewScreen(classroom: widget.classroom, student: user.value!),
      );
    }
  }
}
