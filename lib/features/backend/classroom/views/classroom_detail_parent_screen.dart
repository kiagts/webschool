import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/features/backend/classroom/components/class_members.dart';
import 'package:skulhub/features/backend/classroom/components/class_today_slots.dart';
import 'package:skulhub/features/backend/classroom/controllers/classroom_controller.dart';
import 'package:skulhub/features/backend/classroom/views/class_routine_screen.dart';
import 'package:skulhub/features/backend/classroom/views/class_subject_screen.dart';
import 'package:skulhub/features/backend/report/views/student_report_view_screen.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_student_view_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class ClassroomDetailParentScreen extends StatelessWidget {
  final ClassroomController controller; // Passed via constructor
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
      mobileBuilder: (context, constraints) => _buildMobileLayout(context),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(context),
    );
  }

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktopLayout(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Main Content Area
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpacing * 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context, false),
                const SizedBox(height: kSpacing * 2),
                _buildTodaySchedule(context),
              ],
            ),
          ),
        ),

        // Vertical Divider
        VerticalDivider(
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
          width: 1,
        ),

        // Right Side: Class Members
        SizedBox(
          width: 300,
          child: ClassMembers(
            classroom: classroom,
            key: ValueKey(classroom.id),
          ),
        ),
      ],
    );
  }

  // --- MOBILE LAYOUT ---
  Widget _buildMobileLayout(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context, true),
          const SizedBox(height: kSpacing * 2),
          _buildTodaySchedule(context),
          SafeArea(top: false, child: SizedBox()),
        ],
      ),
    );
  }

  // --- SHARED COMPONENTS ---

  Widget _buildTodaySchedule(BuildContext context) {
    return ClassTodaySlots(
      classroomId: classroom.id ?? '',
      key: ValueKey(classroom.id),
      user: student ?? UserModel(),
    );
  }

  Widget _buildHeader(BuildContext context, bool isMobile) {
    return Container(
      width: double.infinity,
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
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. STUDENT PICKER BADGE
                Obx(() {
                  final currentChild = controller.selectedChild.value ?? student;
                  return PopupMenuButton<UserModel>(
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
                                backgroundColor: Colors.grey.shade200,
                                onBackgroundImageError: (_, __) {},
                                child: child.image == null ? const Icon(Icons.person, size: 14) : null,
                              ),
                              const SizedBox(width: 10),
                              Text(child.name ?? "Student", style: const TextStyle(fontSize: 14)),
                              if (child.id == currentChild?.id) ...[
                                const Spacer(),
                                Icon(Icons.check, size: 16, color: Theme.of(context).primaryColor),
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
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.child_care, color: Colors.white, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            "Viewing for ${currentChild?.name ?? 'Student'}",
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_drop_down, color: Colors.white, size: 16),
                        ],
                      ),
                    ),
                  );
                }),

                const SizedBox(height: 20),

                // 2. Class Info Row
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.25), shape: BoxShape.circle),
                      child: ImageWidget(
                        width: 60,
                        height: 60,
                        borderRadius: 30,
                        imageUrl: classroom.image,
                        initial: AppHelper.getInitials(classroom.name),
                        bgColor: AppHelper.getBgImageColor(classroom.id),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            classroom.name ?? "Classroom",
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "Year: ${classroom.runningYear ?? '-'}",
                            style: TextStyle(fontSize: 14, color: Colors.white.withOpacity(0.9)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // 3. Action Buttons (Menu)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: Wrap(
                    spacing: kSpacing,
                    runSpacing: kSpacing,
                    children: [
                      if (isMobile)
                        _buildGlassButton(
                          context,
                          icon: Symbols.account_child_rounded,
                          label: AppHelper.translate('users').toTitleCase(),
                          onTap: () {
                            SideSheet.right(
                              context: context,
                              useRootNavigator: true,
                              sheetColor: Theme.of(context).cardColor,
                              width: 300,
                              body: (BuildContext modalContext) => SafeArea(
                                bottom: false,
                                child: ClassMembers(
                                  classroom: classroom,
                                  key: ValueKey(classroom),
                                ),
                              ),
                            );
                          },
                        ),
                      _buildGlassButton(
                        context,
                        icon: Symbols.book_2_rounded,
                        label: AppHelper.translate('subject').toTitleCase(),
                        onTap: () => AppRoutes.pushGlobalScreen(
                          child: ClassSubjectScreen(classroom: classroom),
                        ),
                      ),
                      _buildGlassButton(
                        context,
                        icon: Symbols.event_available_rounded,
                        label: AppHelper.translate('attendance').toTitleCase(),
                        onTap: () {
                          AppRoutes.pushGlobalScreen(
                            child: SubjectAttendanceStudentViewScreen(
                              classroom: classroom,
                              user: student ?? UserModel(),
                            ),
                          );
                        },
                      ),
                      _buildGlassButton(
                        context,
                        icon: Symbols.calendar_clock_rounded,
                        label: AppHelper.translate('timetable').toTitleCase(),
                        onTap: () => AppRoutes.pushGlobalScreen(
                          child: ClassRoutineScreen(classroomId: classroom.id ?? 'xxx'),
                        ),
                      ),
                      _buildGlassButton(
                        context,
                        icon: Symbols.finance_mode_rounded,
                        label: AppHelper.translate('report').toTitleCase(),
                        onTap: () {
                          if (student == null) return;
                          AppRoutes.pushGlobalScreen(
                            child: StudentReportViewScreen(classroom: classroom, student: student!),
                          );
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
      minimumSize: const Size(50, 44),
      borderRadius: BorderRadius.circular(kBorderRadius),
      onTap: onTap,
      builder: (isHovered) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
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
