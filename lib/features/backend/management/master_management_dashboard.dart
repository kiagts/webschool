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
import 'package:skulhub/features/backend/co_curriculum/views/co_curriculum_management_screen.dart';

// --- BARU: Import Polling Management ---
import 'package:skulhub/features/backend/polling/views/polling_management_screen.dart';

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
                          AppHelper.translate("master_management"),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppHelper.translate("centralized_dashboard_institutional_configs"),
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
                  maxCrossAxisExtent: 260, // Diperlebar agar teks dan ikon muat secara horizontal
                  mainAxisExtent: 68, // Tinggi card fixed, tidak menggunakan aspect ratio lagi
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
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

// === CARD COMPONENT (QUICK MENU STYLE) ===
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
    final color = widget.item.color;

    double scale = _isPressed ? 0.96 : (_isHovered ? 1.02 : 1.0);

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
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              color: _isHovered ? color.withOpacity(0.12) : color.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.15), width: 1.0),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [BoxShadow(color: color.withOpacity(0.2), blurRadius: 4, offset: const Offset(0, 2))],
                  ),
                  child: Icon(widget.item.icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    AppHelper.translate(widget.item.key).toTitleCase(),
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: onSurfaceColor),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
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
  final Color color;
  final Widget targetScreen;
  MenuItem({required this.key, required this.icon, required this.color, required this.targetScreen});
}

// Soft Palette Colors
const Color _blueSoft = Color(0xFF6C91F2);
const Color _redSoft = Color(0xFFFF7E84);
const Color _greenSoft = Color(0xFF51C790);
const Color _tealSoft = Color(0xFF38B2AC);
const Color _orangeSoft = Color(0xFFF9AC53);
const Color _purpleSoft = Color(0xFFA17AF2);
const Color _pinkSoft = Color(0xFFF48FB1);

final List<MenuCategory> _managementCategories = [
  MenuCategory(
    // UPDATE: Gunakan AppHelper.translate
    title: AppHelper.translate("user_and_assignment"),
    icon: EvaIcons.personOutline,
    items: [
      MenuItem(key: 'user_management', icon: EvaIcons.peopleOutline, color: _blueSoft, targetScreen: const UserManagementScreen()),
      MenuItem(key: 'biometric_data', icon: Icons.face_retouching_natural_sharp, color: _tealSoft, targetScreen: const BiometricManagementScreen()),
      MenuItem(key: 'teaching_assignment', icon: EvaIcons.briefcaseOutline, color: _orangeSoft, targetScreen: const TeachingAssignmentManagementScreen()),
      MenuItem(key: 'student_admission', icon: EvaIcons.folderAddOutline, color: _greenSoft, targetScreen: const StudentAdmissionManagementScreen()),
      MenuItem(key: 'student_promotion', icon: EvaIcons.trendingUpOutline, color: _purpleSoft, targetScreen: const StudentPromotionScreen()),
      MenuItem(key: 'id_card_generator', icon: EvaIcons.creditCardOutline, color: _redSoft, targetScreen: const StudentIdCardPrintScreen()),
      MenuItem(key: 'graduation', icon: EvaIcons.awardOutline, color: _orangeSoft, targetScreen: const GraduationManagementScreen()),
    ],
  ),
  MenuCategory(
    title: AppHelper.translate("academic_setup"),
    icon: EvaIcons.bookOpenOutline,
    items: [
      MenuItem(key: 'faculty', icon: EvaIcons.gridOutline, color: _purpleSoft, targetScreen: const FacultyManagementScreen()),
      MenuItem(key: 'department', icon: EvaIcons.layersOutline, color: _blueSoft, targetScreen: const DepartmentManagementScreen()),
      MenuItem(key: 'major', icon: EvaIcons.awardOutline, color: _orangeSoft, targetScreen: const TrackMajorManagementScreen()),
      MenuItem(key: 'study_year', icon: EvaIcons.calendarOutline, color: _greenSoft, targetScreen: const StudyYearManagementScreen()),
      MenuItem(key: 'section', icon: EvaIcons.pieChartOutline, color: _redSoft, targetScreen: const SectionManagementScreen()),
      MenuItem(key: 'classroom', icon: EvaIcons.layoutOutline, color: _tealSoft, targetScreen: const ClassroomManagementScreen()),
      MenuItem(key: 'subject', icon: EvaIcons.bookmarkOutline, color: _pinkSoft, targetScreen: const SubjectManagementScreen()),
    ],
  ),
  MenuCategory(
    // UPDATE: Gunakan AppHelper.translate
    title: AppHelper.translate("online_exam_label"),
    icon: EvaIcons.edit2Outline,
    items: [
      MenuItem(key: 'online_exam_management', icon: EvaIcons.monitorOutline, color: _redSoft, targetScreen: const OnlineExamEventListScreen()),
    ],
  ),
  MenuCategory(
    title: AppHelper.translate("finance_management"),
    icon: EvaIcons.creditCardOutline,
    items: [
      MenuItem(key: 'institution_invoices', icon: EvaIcons.fileTextOutline, color: _greenSoft, targetScreen: const InstitutionInvoiceManagementScreen()),
      MenuItem(key: 'transaction_payments', icon: EvaIcons.swapOutline, color: _blueSoft, targetScreen: const PaymentTransactionScreen()),
    ],
  ),
  MenuCategory(
    // UPDATE: Gunakan AppHelper.translate
    title: AppHelper.translate("school_operations"),
    icon: EvaIcons.settings2Outline,
    items: [
      MenuItem(key: 'timetable', icon: EvaIcons.clockOutline, color: _tealSoft, targetScreen: const ScheduleManagementScreen()),
      MenuItem(key: 'community', icon: EvaIcons.peopleOutline, color: _purpleSoft, targetScreen: const LearningCenterManagementScreen()),
      MenuItem(key: 'co_curriculum', icon: EvaIcons.awardOutline, color: _pinkSoft, targetScreen: const CoCurriculumManagementScreen()),
      MenuItem(key: 'institution_attendance', icon: EvaIcons.checkmarkSquare2Outline, color: _orangeSoft, targetScreen: InstitutionAttendanceManagementScreen()),
    ],
  ),
  MenuCategory(
    title: AppHelper.translate("content_management_label"),
    icon: EvaIcons.fileTextOutline,
    items: [
      MenuItem(key: 'event', icon: EvaIcons.calendarOutline, color: _pinkSoft, targetScreen: const EventManagementScreen()),
      MenuItem(key: 'noticeboard', icon: EvaIcons.clipboardOutline, color: _blueSoft, targetScreen: const NoticeboardManagementScreen()),
      MenuItem(key: 'article', icon: EvaIcons.bookOutline, color: _greenSoft, targetScreen: const ArticleManagementScreen()),
      // --- BARU: Menu Polling & Election ditambahkan ke Content Management ---
      MenuItem(key: 'polling', icon: EvaIcons.barChart2Outline, color: _redSoft, targetScreen: const PollingManagementScreen()),
    ],
  ),
  MenuCategory(
    title: AppHelper.translate("frontend_setting"),
    icon: EvaIcons.browserOutline,
    items: [
      MenuItem(key: 'home_page', icon: EvaIcons.homeOutline, color: _orangeSoft, targetScreen: const HomeSettingScreen()),
      MenuItem(key: 'feature_page', icon: EvaIcons.starOutline, color: _purpleSoft, targetScreen: const FeatureSettingScreen()),
      MenuItem(key: 'about_page', icon: EvaIcons.infoOutline, color: _tealSoft, targetScreen: const AboutSettingScreen()),
      MenuItem(key: 'contact_page', icon: EvaIcons.phoneOutline, color: _redSoft, targetScreen: const ContactSettingScreen()),
    ],
  ),
];
