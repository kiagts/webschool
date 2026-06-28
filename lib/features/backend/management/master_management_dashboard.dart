import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart'; // Added GetX import
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart'; // Added controller import
import 'package:skulhub/features/backend/face_recognition/views/biometric_management_screen.dart';
import 'package:skulhub/features/backend/institution_attendance/views/institution_attendance_management_screen.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

// --- Import Target Screens ---
import 'package:skulhub/features/backend/faculty/views/faculty_management_screen.dart';
import 'package:skulhub/features/backend/department/views/department_management_screen.dart';
import 'package:skulhub/features/backend/track_major/views/track_major_management_screen.dart';
import 'package:skulhub/features/backend/study_year/views/study_year_management_screen.dart';
import 'package:skulhub/features/backend/section/views/section_management_screen.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_management_screen.dart';
import 'package:skulhub/features/backend/subject/views/subject_management_screen.dart';
import 'package:skulhub/features/backend/finance/views/institution_invoice_management_screen.dart';
import 'package:skulhub/features/backend/finance/views/payment_transaction_screen.dart';
import 'package:skulhub/features/backend/online_exam/views/online_exam_event_list_screen.dart';
import 'package:skulhub/features/backend/event/views/event_management_screen.dart';
import 'package:skulhub/features/backend/noticeboard/views/noticeboard_management_screen.dart';
import 'package:skulhub/features/backend/article/views/article_management_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/home_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/feature_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/about_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/contact_setting_screen.dart';
import 'package:skulhub/features/backend/schedule/views/schedule_management_screen.dart';
import 'package:skulhub/features/backend/learning_center/views/learning_center_management_screen.dart';
import 'package:skulhub/features/backend/user/views/user_management_screen.dart';
import 'package:skulhub/features/backend/teaching_assignment/views/teaching_assignment_management_screen.dart';
import 'package:skulhub/features/backend/student_admission/views/student_admission_management_screen.dart';
import 'package:skulhub/features/backend/graduation/views/graduation_management_screen.dart';

class MasterManagementDashboard extends StatelessWidget {
  const MasterManagementDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).scaffoldBackgroundColor : Theme.of(context).colorScheme.surface,
      // Wrapped ResponsiveBuilder with Obx for reactivity
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildMobile(context),
        desktopBuilder: (context, constraints) => _buildDesktop(context),
      ),
    );
  }

  Widget _buildMobile(BuildContext context) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        const MobileSliverAppbar(),
        ..._buildGroupedContent(context, padding: kSpacing),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }

  Widget _buildDesktop(BuildContext context) {
    return Column(
      children: [
        const DesktopAppBar(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                color: Theme.of(context).cardColor,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  ..._buildGroupedContent(context, padding: kSpacing),
                  const SliverToBoxAdapter(child: SizedBox(height: kSpacing * 4)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildGroupedContent(BuildContext context, {required double padding}) {
    final Color primaryColor = Theme.of(context).primaryColor;
    List<Widget> slivers = [];

    // Fetch the controller and check the institution type
    final settingController = Get.find<InstitutionSettingController>();
    final isSchool = (settingController.schoolSetting.value?.type ?? 'school') == 'school';

    for (var i = 0; i < _managementCategories.length; i++) {
      var category = _managementCategories[i];

      // Filter out faculty and department if it's a school
      final filteredItems = category.items.where((item) {
        if (isSchool && (item.key == 'faculty' || item.key == 'department')) {
          return false;
        }
        return true;
      }).toList();

      // Skip the category entirely if all items inside it are filtered out
      if (filteredItems.isEmpty) continue;

      slivers.add(
        SliverPadding(
          padding: EdgeInsets.fromLTRB(padding, i == 0 ? 16 : 28, padding, 12),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  category.title.toUpperCase(),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      slivers.add(
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: padding),
          sliver: SliverToBoxAdapter(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double width = constraints.maxWidth;
                final int columnCount = ResponsiveBuilder.isDesktop(context) ? 7 : 3;
                // Compact spacing
                const double spacing = 12.0;
                final double itemWidth = (width - (spacing * (columnCount - 1))) / columnCount;

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  // Use the filteredItems list instead of category.items
                  children: filteredItems.map((item) {
                    return SizedBox(
                      width: itemWidth,
                      child: InteractiveMenuCard(item: item),
                    );
                  }).toList(),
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

// --- Interactive Card Widget ---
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
    // Base color untuk accent
    final Color primaryColor = Theme.of(context).primaryColor;

    // Scale transformation logic
    double scale = 1.0;
    if (_isPressed) {
      scale = 0.94; // Shrink saat di-tap
    } else if (_isHovered) {
      scale = 1.03; // Enlarge sedikit saat di-hover (desktop)
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) {
          setState(() => _isPressed = false);
          _navigate();
        },
        onTapCancel: () => setState(() => _isPressed = false),
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeInOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              color: _isHovered ? Theme.of(context).cardColor : Theme.of(context).cardColor.withOpacity(0.8),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: _isHovered ? primaryColor.withOpacity(0.08) : Theme.of(context).colorScheme.shadow.withOpacity(0.02),
                  blurRadius: _isHovered ? 12 : 6,
                  offset: Offset(0, _isHovered ? 4 : 2),
                ),
              ],
              border: Border.all(
                color: _isHovered ? primaryColor.withOpacity(0.3) : Colors.transparent, // Clean look tanpa border tegas
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8), // Lebih compact
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(10), // Ikon background lebih kecil
                    decoration: BoxDecoration(
                      color: _isHovered ? primaryColor.withOpacity(0.15) : primaryColor.withOpacity(0.08), // Soft pastel background
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      widget.item.icon,
                      size: 22, // Ukuran ikon diperkecil agar compact
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppHelper.translate(widget.item.key).toTitleCase(),
                    textAlign: TextAlign.center,
                    softWrap: true,
                    //maxLines: 2,
                    //overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 10, // Ukuran font disesuaikan
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _navigate() {
    AppRoutes.pushGlobalScreen(
      child: widget.item.targetScreen,
      type: TransitionType.slideFromRight,
    );
  }
}

// --- Data Models ---
class MenuCategory {
  final String title;
  final IconData icon;
  final List<MenuItem> items;

  MenuCategory({
    required this.title,
    required this.icon,
    required this.items,
  });
}

class MenuItem {
  final String key;
  final IconData icon;
  final Widget targetScreen;

  MenuItem({
    required this.key,
    required this.icon,
    required this.targetScreen,
  });
}

// --- Data Kategori ---
final List<MenuCategory> _managementCategories = [
  MenuCategory(
    title: 'User & Assignment',
    icon: EvaIcons.personOutline,
    items: [
      MenuItem(key: 'user_management', icon: EvaIcons.peopleOutline, targetScreen: const UserManagementScreen()),
      MenuItem(
        key: 'biometric_data', // Pastikan key ini didaftarkan di file translasi JSON Anda (misal: "biometric_data": "Biometric Faces")
        icon: Icons.face_retouching_natural_sharp,
        targetScreen: const BiometricManagementScreen(),
      ),
      MenuItem(key: 'teaching_assignment', icon: EvaIcons.briefcaseOutline, targetScreen: const TeachingAssignmentManagementScreen()),
      MenuItem(key: 'student_admission', icon: EvaIcons.folderAddOutline, targetScreen: const StudentAdmissionManagementScreen()),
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
      MenuItem(
        key: 'institution_attendance',
        icon: EvaIcons.checkmarkSquare2Outline,
        targetScreen: InstitutionAttendanceManagementScreen(),
      ),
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
