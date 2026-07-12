// master_management_dashboard.dart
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;

    return Scaffold(
      backgroundColor: Colors.transparent, // Menyatu dengan BackendWrapper
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // === GLOBAL HEADER ===
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Master Management',
                  style: TextStyle(
                    fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text('Centralized dashboard for all institutional configurations and operations', style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor)),
              ],
            ),
          ),

          // === MAIN CONTENT CARD ===
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200, width: 1.5),
                boxShadow: [BoxShadow(color: primaryColor.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    const SliverToBoxAdapter(child: SizedBox(height: 16)),
                    ..._buildGroupedContent(context),
                    const SliverToBoxAdapter(child: SizedBox(height: 40)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildGroupedContent(BuildContext context) {
    final Color primaryColor = Theme.of(context).primaryColor;
    List<Widget> slivers = [];
    final settingController = Get.find<InstitutionSettingController>();
    final isSchool = (settingController.schoolSetting.value?.type ?? 'school') == 'school';

    for (var i = 0; i < _managementCategories.length; i++) {
      var category = _managementCategories[i];

      final filteredItems = category.items.where((item) {
        if (isSchool && (item.key == 'faculty' || item.key == 'department')) return false;
        return true;
      }).toList();

      if (filteredItems.isEmpty) continue;

      // Section Title
      slivers.add(
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20, i == 0 ? 8 : 28, 20, 12),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(color: primaryColor, borderRadius: BorderRadius.circular(4)),
                ),
                const SizedBox(width: 8),
                Text(
                  category.title.toUpperCase(),
                  style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.8, fontSize: 11, color: Theme.of(context).disabledColor),
                ),
              ],
            ),
          ),
        ),
      );

      // Grid Items
      slivers.add(
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverToBoxAdapter(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double width = constraints.maxWidth;
                final int columnCount = ResponsiveBuilder.isDesktop(context) ? 7 : (width < 350 ? 2 : 3);
                const double spacing = 12.0;
                final double itemWidth = (width - (spacing * (columnCount - 1))) / columnCount;

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: filteredItems
                      .map(
                        (item) => SizedBox(
                          width: itemWidth,
                          child: InteractiveMenuCard(item: item),
                        ),
                      )
                      .toList(),
                );
              },
            ),
          ),
        ),
      );
    }

    return slivers;
  }
}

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
    final Color primaryColor = Theme.of(context).primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    double scale = _isPressed ? 0.94 : (_isHovered ? 1.03 : 1.0);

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
          curve: Curves.easeInOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: _isHovered ? (isDark ? Colors.white.withOpacity(0.05) : primaryColor.withOpacity(0.04)) : Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _isHovered ? primaryColor.withOpacity(0.3) : Theme.of(context).dividerColor.withOpacity(0.05)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: _isHovered ? primaryColor.withOpacity(0.15) : primaryColor.withOpacity(0.08), shape: BoxShape.circle),
                    child: Icon(widget.item.icon, size: 22, color: primaryColor),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppHelper.translate(widget.item.key).toTitleCase(),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 10.5, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8), height: 1.3),
                  ),
                ],
              ),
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
