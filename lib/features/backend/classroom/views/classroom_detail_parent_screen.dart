import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/features/backend/classroom/components/class_today_slots.dart';
import 'package:skulhub/features/backend/classroom/views/class_routine_screen.dart';
import 'package:skulhub/features/backend/classroom/views/class_subject_screen.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_student_view_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class ClassroomDetailParentScreen extends StatelessWidget {
  final ClassroomModel classroom;
  final UserModel student;
  // Optional: Pass the relation model if available to show "Father of..." etc.
  final StudentParentModel? relation;

  const ClassroomDetailParentScreen({
    super.key,
    required this.classroom,
    required this.student,
    this.relation,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildContent(context, isMobile: true),
        desktopBuilder: (context, constraints) => _buildContent(context, isMobile: false),
      ),
    );
  }

  Widget _buildContent(BuildContext context, {required bool isMobile}) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(kSpacing),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context, isMobile),
            const SizedBox(height: kSpacing * 2),

            // Helpful Section: What is the student doing today?
            Text(
              "Today's Schedule",
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: kSpacing),
            ClassTodaySlots(
              classroomId: classroom.id ?? '',
              key: ValueKey(classroom.id),
            ),
          ],
        ),
      ),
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
                // 1. Parent/Student Context Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.child_care, color: Colors.white, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        // Uses the relation type (Father/Mother) if available, else generic
                        relation?.relationType != null ? "${relation!.relationType!.toSentenceCase()} of ${student.name}" : "Viewing for ${student.name}",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ],
                  ),
                ),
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
                          // Assuming Student View Screen can adapt to context or we pass student ID if modified
                          // If strict strict checking is needed, this might need a specific ParentAttendanceView
                          AppRoutes.pushGlobalScreen(
                            child: SubjectAttendanceStudentViewScreen(classroom: classroom),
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
