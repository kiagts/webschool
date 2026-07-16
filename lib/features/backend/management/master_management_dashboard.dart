// master_management_dashboard.dart
import 'dart:ui';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

// --- Import Target Screens ---
import 'package:skulhub/features/backend/user/views/user_management_screen.dart';
import 'package:skulhub/features/backend/face_recognition/views/biometric_management_screen.dart';
import 'package:skulhub/features/backend/teaching_assignment/views/teaching_assignment_management_screen.dart';
import 'package:skulhub/features/backend/student_admission/views/student_admission_management_screen.dart';
import 'package:skulhub/features/backend/student_promotion/views/student_promotion_screen.dart';
import 'package:skulhub/features/backend/id_card_generator/views/student_id_card_print_screen.dart';
import 'package:skulhub/features/backend/graduation/views/graduation_management_screen.dart';

import 'package:skulhub/features/backend/faculty/views/faculty_management_screen.dart';
import 'package:skulhub/features/backend/department/views/department_management_screen.dart';
import 'package:skulhub/features/backend/track_major/views/track_major_management_screen.dart';
import 'package:skulhub/features/backend/study_year/views/study_year_management_screen.dart';
import 'package:skulhub/features/backend/section/views/section_management_screen.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_management_screen.dart';
import 'package:skulhub/features/backend/subject/views/subject_management_screen.dart';

import 'package:skulhub/features/backend/online_exam/views/online_exam_event_list_screen.dart';
import 'package:skulhub/features/backend/finance/views/institution_invoice_management_screen.dart';
import 'package:skulhub/features/backend/finance/views/payment_transaction_screen.dart';
import 'package:skulhub/features/backend/schedule/views/schedule_management_screen.dart';
import 'package:skulhub/features/backend/learning_center/views/learning_center_management_screen.dart';
import 'package:skulhub/features/backend/institution_attendance/views/institution_attendance_management_screen.dart';
import 'package:skulhub/features/backend/event/views/event_management_screen.dart';
import 'package:skulhub/features/backend/noticeboard/views/noticeboard_management_screen.dart';
import 'package:skulhub/features/backend/article/views/article_management_screen.dart';

import 'package:skulhub/features/backend/fronted_management/views/home_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/feature_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/about_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/contact_setting_screen.dart';

class MasterManagementDashboard extends StatelessWidget {
  const MasterManagementDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Colors.transparent, // Menyatu dengan BackendWrapper
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: isMobile ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, -2))],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // === GLOBAL HEADER ===
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 16, isMobile ? 16 : 24, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Master Management',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Centralized dashboard for all institutional configurations',
                          style: TextStyle(fontSize: 12, color: theme.disabledColor),
                        ),
                      ],
                    ),
                  ),
                ),

                // === MODULE CATEGORIES ===
                ..._buildGroupedContent(context, isMobile),

                SliverToBoxAdapter(child: SizedBox(height: MediaQuery.of(context).padding.bottom + 40)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGroupedContent(BuildContext context, bool isMobile) {
    List<Widget> slivers = [];
    final settingController = Get.find<InstitutionSettingController>();
    final isSchool = (settingController.schoolSetting.value?.type ?? 'school') == 'school';

    for (var category in _managementCategories) {
      final filteredItems = category.items.where((item) {
        if (isSchool && (item.key == 'faculty' || item.key == 'department')) return false;
        return true;
      }).toList();

      if (filteredItems.isEmpty) continue;

      slivers.add(
        SliverMainAxisGroup(
          slivers: [
            // Header Section
            if (!isMobile)
              SliverPersistentHeader(
                pinned: true, // Membuat Sticky Header di Desktop
                delegate: _CategoryHeaderDelegate(title: category.title, icon: category.icon),
              )
            else
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
                  child: Row(
                    children: [
                      Icon(category.icon, size: 16, color: Theme.of(context).colorScheme.onSurface),
                      const SizedBox(width: 8),
                      Text(
                        category.title.toUpperCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: Theme.of(context).colorScheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ),

            // Grid Items Content
            SliverPadding(
              padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, isMobile ? 12 : 16, isMobile ? 16 : 24, 24),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 160, // Responsive Compact Column Size
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.15, // Proporsi kotak yang rapih
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) => InteractiveMenuCard(item: filteredItems[index]),
                  childCount: filteredItems.length,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return slivers;
  }
}

// === DELEGATE: STICKY HEADER FUTURISTIC ===
class _CategoryHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String title;
  final IconData icon;

  _CategoryHeaderDelegate({required this.title, required this.icon});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final theme = Theme.of(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
        child: Container(
          height: maxExtent,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: theme.cardColor.withOpacity(0.85), // Efek Glassmorphism
            border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: theme.colorScheme.onSurface),
              const SizedBox(width: 10),
              Text(
                title.toUpperCase(),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: theme.colorScheme.onSurface),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  double get maxExtent => 44.0;
  @override
  double get minExtent => 44.0;
  @override
  bool shouldRebuild(covariant _CategoryHeaderDelegate oldDelegate) => oldDelegate.title != title;
}

// === CARD COMPONENT (COMPACT & FUTURISTIC) ===
class InteractiveMenuCard extends StatefulWidget {
  final MenuItem item;
  const InteractiveMenuCard({super.key, required this.item});

  @override
  State<InteractiveMenuCard> createState() => _InteractiveMenuCardState();
}

class _InteractiveMenuCardState extends State<InteractiveMenuCard> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurfaceColor = theme.colorScheme.onSurface;

    double scale = _isPressed ? 0.94 : (_isHovered ? 1.02 : 1.0);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) {
          setState(() => _isPressed = false);
          AppRoutes.pushGlobalScreen(child: widget.item.targetScreen, type: TransitionType.slideFromRight);
        },
        onTapCancel: () => setState(() => _isPressed = false),
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: _isHovered ? onSurfaceColor.withOpacity(0.03) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _isHovered ? onSurfaceColor.withOpacity(0.15) : theme.dividerColor.withOpacity(0.06)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(widget.item.icon, size: 26, color: onSurfaceColor),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    AppHelper.translate(widget.item.key).toTitleCase(),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                      color: onSurfaceColor.withOpacity(0.85),
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- DATA STRUCTURES ---
class MenuCategory {
  final String title;
  final IconData icon;
  final List<MenuItem> items;
  MenuCategory({required this.title, required this.icon, required this.items});
}

class MenuItem {
  final String key;
  final IconData icon;
  final Widget targetScreen;
  MenuItem({required this.key, required this.icon, required this.targetScreen});
}

final List<MenuCategory> _managementCategories = [
  MenuCategory(
    title: 'User & Assignment',
    icon: EvaIcons.personOutline,
    items: [
      MenuItem(key: 'user_management', icon: EvaIcons.peopleOutline, targetScreen: const UserManagementScreen()),
      MenuItem(key: 'biometric_data', icon: Icons.face_retouching_natural_sharp, targetScreen: const BiometricManagementScreen()),
      MenuItem(key: 'teaching_assignment', icon: EvaIcons.briefcaseOutline, targetScreen: const TeachingAssignmentManagementScreen()),
      MenuItem(key: 'student_admission', icon: EvaIcons.folderAddOutline, targetScreen: const StudentAdmissionManagementScreen()),
      MenuItem(key: 'student_promotion', icon: EvaIcons.trendingUpOutline, targetScreen: const StudentPromotionScreen()),
      MenuItem(key: 'id_card_generator', icon: EvaIcons.creditCardOutline, targetScreen: const StudentIdCardPrintScreen()),
      MenuItem(key: 'graduation', icon: EvaIcons.awardOutline, targetScreen: const GraduationManagementScreen()),
    ],
  ),
  MenuCategory(
    title: 'Academic Setup',
    icon: EvaIcons.bookOpenOutline,
    items: [
      MenuItem(key: 'faculty', icon: EvaIcons.gridOutline, targetScreen: const FacultyManagementScreen()),
      MenuItem(key: 'department', icon: EvaIcons.layersOutline, targetScreen: const DepartmentManagementScreen()),
      MenuItem(key: 'major', icon: EvaIcons.awardOutline, targetScreen: const TrackMajorManagementScreen()),
      MenuItem(key: 'study_year', icon: EvaIcons.calendarOutline, targetScreen: const StudyYearManagementScreen()),
      MenuItem(key: 'section', icon: EvaIcons.pieChartOutline, targetScreen: const SectionManagementScreen()),
      MenuItem(key: 'classroom', icon: EvaIcons.layoutOutline, targetScreen: const ClassroomManagementScreen()),
      MenuItem(key: 'subject', icon: EvaIcons.bookmarkOutline, targetScreen: const SubjectManagementScreen()),
    ],
  ),
  MenuCategory(
    title: 'Online Exam',
    icon: EvaIcons.edit2Outline,
    items: [
      MenuItem(key: 'online_exam_management', icon: EvaIcons.monitorOutline, targetScreen: const OnlineExamEventListScreen()),
    ],
  ),
  MenuCategory(
    title: 'Finance Management',
    icon: EvaIcons.creditCardOutline,
    items: [
      MenuItem(key: 'institution_invoices', icon: EvaIcons.fileTextOutline, targetScreen: const InstitutionInvoiceManagementScreen()),
      MenuItem(key: 'transaction_payments', icon: EvaIcons.swapOutline, targetScreen: const PaymentTransactionScreen()),
    ],
  ),
  MenuCategory(
    title: 'School Operations',
    icon: EvaIcons.settings2Outline,
    items: [
      MenuItem(key: 'timetable', icon: EvaIcons.clockOutline, targetScreen: const ScheduleManagementScreen()),
      MenuItem(key: 'community', icon: EvaIcons.peopleOutline, targetScreen: const LearningCenterManagementScreen()),
      MenuItem(key: 'institution_attendance', icon: EvaIcons.checkmarkSquare2Outline, targetScreen: InstitutionAttendanceManagementScreen()),
    ],
  ),
  MenuCategory(
    title: 'Content Management',
    icon: EvaIcons.fileTextOutline,
    items: [
      MenuItem(key: 'event', icon: EvaIcons.calendarOutline, targetScreen: const EventManagementScreen()),
      MenuItem(key: 'noticeboard', icon: EvaIcons.clipboardOutline, targetScreen: const NoticeboardManagementScreen()),
      MenuItem(key: 'article', icon: EvaIcons.bookOutline, targetScreen: const ArticleManagementScreen()),
    ],
  ),
  MenuCategory(
    title: 'Frontend Setting',
    icon: EvaIcons.browserOutline,
    items: [
      MenuItem(key: 'home_page', icon: EvaIcons.homeOutline, targetScreen: const HomeSettingScreen()),
      MenuItem(key: 'feature_page', icon: EvaIcons.starOutline, targetScreen: const FeatureSettingScreen()),
      MenuItem(key: 'about_page', icon: EvaIcons.infoOutline, targetScreen: const AboutSettingScreen()),
      MenuItem(key: 'contact_page', icon: EvaIcons.phoneOutline, targetScreen: const ContactSettingScreen()),
    ],
  ),
];
