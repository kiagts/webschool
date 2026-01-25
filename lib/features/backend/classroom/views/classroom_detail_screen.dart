import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/components/class_study_program.dart';
import 'package:skulhub/features/backend/classroom/components/class_today_slots.dart';
import 'package:skulhub/features/backend/classroom/views/class_subject_screen.dart';
import 'package:skulhub/features/backend/report/views/student_report_view_screen.dart';
import 'package:skulhub/features/backend/report/views/student_subject_report_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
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
      mobileBuilder: (context, constraints) => mobileBuilder(),
      tabletBuilder: (context, constraints) => tabletBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget desktopBuilder() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: ListView(
          cacheExtent: 100000,
          padding: const EdgeInsets.all(kSpacing * 2),
          children: [
            buildHeader(false),
            const SizedBox(height: kSpacing * 2),
            ClassActiveTaskQuizComponent(
              classroomId: widget.classroom.id ?? '',
              user: user.value,
            ),
            const SizedBox(height: kSpacing * 2),
            ClassTodaySlots(
              classroomId: widget.classroom.id ?? '',
              user: user.value ?? UserModel(),
            ),
            const SizedBox(height: kSpacing * 2),
            ClassStudyProgram(classroomId: widget.classroom.id ?? ''),
          ],
        ),
      ),
      VerticalDivider(
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
        width: 8,
      ),
      SizedBox(
        width: 300,
        child: ClassMembers(
          classroom: widget.classroom,
          key: ValueKey(widget.classroom),
        ),
      ),
    ],
  );

  Widget mobileBuilder() => SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildHeader(true),
          const SizedBox(height: kSpacing * 2),
          ClassActiveTaskQuizComponent(
            classroomId: widget.classroom.id ?? '',
            user: user.value,
          ),
          const SizedBox(height: kSpacing * 2),
          // Today's Slots
          ClassTodaySlots(
            classroomId: widget.classroom.id ?? '',
            user: user.value ?? UserModel(),
            key: ValueKey(widget.classroom.id),
          ),
          const SizedBox(height: kSpacing * 2),
          ClassStudyProgram(classroomId: widget.classroom.id ?? ''),
        ],
      ),
    ),
  );

  Widget tabletBuilder() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: ListView(
          cacheExtent: 100000,
          padding: const EdgeInsets.all(kSpacing),
          children: [
            buildHeader(false),
            const SizedBox(height: kSpacing),
            ClassActiveTaskQuizComponent(
              classroomId: widget.classroom.id ?? '',
              user: user.value,
            ),
            const SizedBox(height: kSpacing),
            ClassTodaySlots(
              classroomId: widget.classroom.id ?? '',
              user: user.value ?? UserModel(),
            ),
            const SizedBox(height: kSpacing),
            ClassStudyProgram(classroomId: widget.classroom.id ?? ''),
          ],
        ),
      ),
      VerticalDivider(
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
        width: 8,
      ),
      SizedBox(
        width: 250,
        child: ClassMembers(
          classroom: widget.classroom,
          key: ValueKey(widget.classroom),
        ),
      ),
    ],
  );

  Widget buildHeader(bool isMobile) {
    return Container(
      width: double.infinity, // Ensures full width
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFC5C7D).withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Decorative Background
          Positioned(
            right: -20,
            top: -20,
            child: Opacity(
              opacity: 0.15,
              child: SvgPicture.asset(
                ImageVectorPath.happy2,
                height: isMobile ? 150 : 200,
                colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
              ),
            ),
          ),

          Padding(
            padding: EdgeInsets.all(ResponsiveBuilder.isMobile(context) ? kSpacing : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              mainAxisSize: MainAxisSize.max,
              children: [
                // Top Row: Teacher Info & Classroom Name
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.25), shape: BoxShape.circle),
                      child: ImageWidget(
                        width: 60,
                        height: 60,
                        borderRadius: 30,
                        imageUrl: widget.classroom.image,
                        initial: AppHelper.getInitials(widget.classroom.name),
                        bgColor: AppHelper.getBgImageColor(widget.classroom.id),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            // REFACTOR: Added translation for fallback title
                            widget.classroom.name ?? AppHelper.translate('classroom_detail.title_fallback'),
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.classroom.runningYear ?? '-',
                            style: TextStyle(fontSize: 14, color: Colors.white.withOpacity(0.9)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                Padding(
                  padding: EdgeInsets.only(top: ResponsiveBuilder.isMobile(context) ? 30 : 50),
                  child: Wrap(
                    spacing: ResponsiveBuilder.isMobile(context) ? kSpacing / 2 : kSpacing,
                    runSpacing: ResponsiveBuilder.isMobile(context) ? kSpacing / 2 : kSpacing,
                    children: [
                      if (isMobile)
                        _buildGlassButton(
                          context,
                          icon: Symbols.account_child_rounded,
                          // REFACTOR: Namespace key
                          label: AppHelper.translate('classroom_detail.users').toTitleCase(),
                          onTap: () {
                            SideSheet.right(
                              context: context,
                              useRootNavigator: true,
                              sheetColor: Theme.of(context).cardColor,
                              width: 300,
                              body: (BuildContext modalContext) => SafeArea(
                                bottom: false,
                                child: ClassMembers(
                                  classroom: widget.classroom,
                                  key: ValueKey(widget.classroom),
                                ),
                              ),
                            );
                          },
                        ),
                      _buildGlassButton(
                        context,
                        icon: Symbols.book_2_rounded,
                        // REFACTOR: Namespace key
                        label: AppHelper.translate('classroom_detail.subject').toTitleCase(),
                        onTap: () => AppRoutes.pushGlobalScreen(child: ClassSubjectScreen(classroom: widget.classroom)),
                      ),
                      _buildGlassButton(
                        context,
                        icon: Symbols.event_available_rounded,
                        // REFACTOR: Namespace key
                        label: AppHelper.translate('classroom_detail.attendance').toTitleCase(),
                        onTap: () {
                          if (user.value == null) return;

                          if (user.value?.role == 'admin' || user.value?.role == 'teacher') {
                            AppRoutes.pushGlobalScreen(child: SubjectAttendanceAdminViewScreen(classroom: widget.classroom));
                          } else {
                            AppRoutes.pushGlobalScreen(
                              child: SubjectAttendanceStudentViewScreen(classroom: widget.classroom, user: user.value!),
                            );
                          }
                        },
                      ),
                      _buildGlassButton(
                        context,
                        icon: Symbols.calendar_clock_rounded,
                        // REFACTOR: Namespace key
                        label: AppHelper.translate('classroom_detail.timetable').toTitleCase(),
                        onTap: () => AppRoutes.pushGlobalScreen(child: ClassRoutineScreen(classroomId: widget.classroom.id ?? 'xxx')),
                      ),
                      _buildGlassButton(
                        context,
                        icon: Symbols.finance_mode_rounded,
                        // REFACTOR: Namespace key
                        label: AppHelper.translate('classroom_detail.report').toTitleCase(),
                        onTap: () {
                          if (user.value?.role == 'admin' || user.value?.role == 'teacher') {
                            AppRoutes.pushGlobalScreen(child: StudentSubjectReportScreen(classroom: widget.classroom));
                          } else if (user.value?.role == 'student') {
                            if (user.value == null) return;
                            AppRoutes.pushGlobalScreen(
                              child: StudentReportViewScreen(classroom: widget.classroom, student: user.value!),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassButton(BuildContext context, {required IconData icon, required String label, required VoidCallback onTap}) {
    return DynamicButton(
      toolTip: label,
      minimumSize: Size(50, 44),
      borderRadius: BorderRadius.circular(kBorderRadius),
      onTap: onTap,
      builder: (isHovered) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ],
        );
      },
      backgroundColor: Colors.white.withOpacity(0.2),
      hoverColor: Colors.white.withOpacity(0.1),
      strokeColor: Colors.white.withOpacity(0.3),
    );
  }
}
