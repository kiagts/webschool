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
      mobileBuilder: (context, constraints) => _buildMobileLayout(),
      tabletBuilder: (context, constraints) => _buildDesktopLayout(isTablet: true),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(isTablet: false),
    );
  }

  // ===========================================================================
  // MOBILE LAYOUT
  // ===========================================================================
  Widget _buildMobileLayout() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Header (Dengan butang Laporan di dalamnya)
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: _buildModernHeader(true),
        ),

        // 2. Menu Grid (Clean 2x2 Layout)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kSpacing),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Calculate width for 2 columns with spacing
              double itemWidth = (constraints.maxWidth - kSpacing) / 2;
              return Wrap(
                spacing: kSpacing,
                runSpacing: kSpacing,
                children: [
                  _buildMenuCard(
                    title: AppHelper.translate('classroom_detail.subject').toTitleCase(),
                    icon: Symbols.book_2_rounded,
                    color: const Color(0xFF5B8DEF), // Blue
                    width: itemWidth,
                    onTap: () => AppRoutes.pushGlobalScreen(child: ClassSubjectScreen(classroom: widget.classroom)),
                  ),
                  _buildMenuCard(
                    title: AppHelper.translate('classroom_detail.attendance').toTitleCase(),
                    icon: Symbols.event_available_rounded,
                    color: const Color(0xFF32C596), // Green
                    width: itemWidth,
                    onTap: () => _handleAttendanceNavigation(),
                  ),
                  _buildMenuCard(
                    title: AppHelper.translate('classroom_detail.timetable').toTitleCase(),
                    icon: Symbols.calendar_clock_rounded,
                    color: const Color(0xFF8B5CF6), // Purple
                    width: itemWidth,
                    onTap: () => AppRoutes.pushGlobalScreen(child: ClassRoutineScreen(classroomId: widget.classroom.id ?? 'xxx')),
                  ),
                  _buildMenuCard(
                    title: AppHelper.translate('classroom_detail.users').toTitleCase(),
                    icon: Symbols.group_rounded,
                    color: const Color(0xFFFF6B6B), // Red/Pink
                    width: itemWidth,
                    onTap: () => _openMembersSheet(),
                  ),
                ],
              );
            },
          ),
        ),

        const SizedBox(height: kSpacing * 3),

        // 3. Content Sections
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kSpacing),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClassActiveTaskQuizComponent(
                classroomId: widget.classroom.id ?? '',
                user: user.value,
              ),
              const SizedBox(height: kSpacing * 2),
              ClassTodaySlots(
                classroomId: widget.classroom.id ?? '',
                user: user.value ?? UserModel(),
                key: ValueKey(widget.classroom.id),
              ),
              const SizedBox(height: kSpacing * 2),

              _buildSectionTitle("Study Program"),
              ClassStudyProgram(classroomId: widget.classroom.id ?? ''),
              const SizedBox(height: kSpacing * 4),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // DESKTOP & TABLET LAYOUT
  // ===========================================================================
  Widget _buildDesktopLayout({required bool isTablet}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ListView(
            cacheExtent: 100000,
            padding: const EdgeInsets.all(kSpacing * 2),
            children: [
              _buildModernHeader(false),
              const SizedBox(height: kSpacing * 2),

              // Desktop Menu Row (4 Items in a row)
              Row(
                children: [
                  Expanded(
                    child: _buildMenuCard(
                      title: AppHelper.translate('classroom_detail.subject').toTitleCase(),
                      icon: Symbols.book_2_rounded,
                      color: const Color(0xFF5B8DEF),
                      onTap: () => AppRoutes.pushGlobalScreen(child: ClassSubjectScreen(classroom: widget.classroom)),
                    ),
                  ),
                  const SizedBox(width: kSpacing),
                  Expanded(
                    child: _buildMenuCard(
                      title: AppHelper.translate('classroom_detail.attendance').toTitleCase(),
                      icon: Symbols.event_available_rounded,
                      color: const Color(0xFF32C596),
                      onTap: () => _handleAttendanceNavigation(),
                    ),
                  ),
                  const SizedBox(width: kSpacing),
                  Expanded(
                    child: _buildMenuCard(
                      title: AppHelper.translate('classroom_detail.timetable').toTitleCase(),
                      icon: Symbols.calendar_clock_rounded,
                      color: const Color(0xFF8B5CF6),
                      onTap: () => AppRoutes.pushGlobalScreen(child: ClassRoutineScreen(classroomId: widget.classroom.id ?? 'xxx')),
                    ),
                  ),
                  const SizedBox(width: kSpacing),
                  Expanded(
                    child: _buildMenuCard(
                      title: AppHelper.translate('classroom_detail.users').toTitleCase(),
                      icon: Symbols.group_rounded,
                      color: const Color(0xFFFF6B6B),
                      onTap: () => _openMembersSheet(),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: kSpacing * 3),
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
          width: isTablet ? 250 : 300,
          child: ClassMembers(
            classroom: widget.classroom,
            key: ValueKey(widget.classroom),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // WIDGETS
  // ===========================================================================

  Widget _buildModernHeader(bool isMobile) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 16, 20),
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient, // Menggunakan gradien tema anda
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).primaryColor.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Background Decoration
          Positioned(
            right: -20,
            top: -30,
            child: Opacity(
              opacity: 0.1,
              child: SvgPicture.asset(
                ImageVectorPath.happy2,
                height: 140,
                colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
              ),
            ),
          ),

          Row(
            children: [
              // Avatar Image
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
                ),
                child: ImageWidget(
                  width: isMobile ? 56 : 72,
                  height: isMobile ? 56 : 72,
                  borderRadius: 100,
                  imageUrl: widget.classroom.image,
                  initial: AppHelper.getInitials(widget.classroom.name),
                  bgColor: AppHelper.getBgImageColor(widget.classroom.id),
                ),
              ),
              const SizedBox(width: 16),

              // Text Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.classroom.name ?? "Classroom",
                      style: TextStyle(
                        fontSize: isMobile ? 20 : 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.school_outlined, color: Colors.white70, size: 14),
                          const SizedBox(width: 6),
                          Text(
                            widget.classroom.runningYear ?? 'Academic Year',
                            style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // BUTANG LAPORAN (Report) - Di sini kedudukan barunya
              Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      icon: const Icon(Symbols.finance_mode_rounded, color: Colors.white),
                      tooltip: AppHelper.translate('classroom_detail.report').toTitleCase(),
                      onPressed: () => _handleReportNavigation(),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text("Report", style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 10)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Kad Menu yang Seragam dan Cantik
  Widget _buildMenuCard({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    double? width,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
            boxShadow: [
              BoxShadow(
                color: Theme.of(context).shadowColor.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Icon Container
              Container(
                height: 50,
                width: 50,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1), // Warna lembut latar belakang ikon
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: color, // Warna ikon terang
                  size: 26,
                ),
              ),
              const SizedBox(height: 12),
              // Text
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.bold,
      ),
    );
  }

  // ===========================================================================
  // LOGIC
  // ===========================================================================

  void _openMembersSheet() {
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
