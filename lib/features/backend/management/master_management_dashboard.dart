import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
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
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _buildMobile(context),
        desktopBuilder: (context, constraints) => _buildDesktop(context),
      ),
    );
  }

  Widget _buildMobile(BuildContext context) {
    return CustomScrollView(
      slivers: [
        const MobileSliverAppbar(),
        ..._buildGroupedContent(context, padding: kSpacing),
        const SliverToBoxAdapter(child: SizedBox(height: kSpacing * 4)),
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
              padding: EdgeInsets.all(kSpacing),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
                color: Theme.of(context).cardColor,
                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              ),
              child: CustomScrollView(
                slivers: [
                  ..._buildGroupedContent(context, padding: kSpacing * 1.5),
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
    List<Widget> slivers = [];

    for (var category in _managementCategories) {
      slivers.add(
        SliverPadding(
          padding: EdgeInsets.fromLTRB(padding, 24, padding, 16),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Icon(category.icon, color: category.themeColor.withOpacity(0.7), size: 20),
                const SizedBox(width: 12),
                Text(
                  category.title.toUpperCase(),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.3,
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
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
                // Update: 6 kolom untuk Desktop, 3 untuk Mobile
                final int columnCount = ResponsiveBuilder.isDesktop(context) ? 6 : 3;
                final double itemWidth = (width - (16 * (columnCount - 1))) / columnCount;

                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: category.items.map((item) {
                    return SizedBox(
                      width: itemWidth,
                      child: _buildModernMenuCard(context, item, category),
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

  Widget _buildModernMenuCard(BuildContext context, MenuItem item, MenuCategory category) {
    return Material(
      color: Colors.transparent, // Clean, borderless
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        hoverColor: category.themeColor.withOpacity(0.05),
        splashColor: category.themeColor.withOpacity(0.1),
        onTap: () {
          AppRoutes.pushGlobalScreen(
            child: item.targetScreen,
            type: TransitionType.slideFromRight,
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon wrapped in a rounded container with low opacity
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: category.themeColor.withOpacity(0.08), // Low opacity
                  borderRadius: BorderRadius.circular(16), // Modern rounded
                ),
                child: Icon(
                  item.icon,
                  size: 26,
                  color: category.themeColor,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                AppHelper.translate(item.key).toTitleCase(),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Data Models ---
class MenuCategory {
  final String title;
  final IconData icon;
  final Color themeColor;
  final List<MenuItem> items;

  MenuCategory({
    required this.title,
    required this.icon,
    required this.themeColor,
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

// --- Data Kategori dengan Perubahan Nama & Prioritas ---
final List<MenuCategory> _managementCategories = [
  MenuCategory(
    title: 'User & Assignment', // Update Nama
    icon: EvaIcons.personOutline,
    themeColor: const Color(0xFFE867A5), // Soft Pink
    items: [
      MenuItem(key: 'user_management', icon: EvaIcons.personDoneOutline, targetScreen: const UserManagementScreen()),
      MenuItem(key: 'teaching_assignment', icon: EvaIcons.briefcaseOutline, targetScreen: const TeachingAssignmentManagementScreen()),
      MenuItem(key: 'student_admission', icon: EvaIcons.folderAddOutline, targetScreen: const StudentAdmissionManagementScreen()),
      MenuItem(key: 'graduation', icon: EvaIcons.awardOutline, targetScreen: const GraduationManagementScreen()),
    ],
  ),
  MenuCategory(
    title: 'Academic Setup',
    icon: EvaIcons.bookOpenOutline,
    themeColor: const Color(0xFFE56A63), // Soft Red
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
  // MenuCategory(
  //   title: 'Learning Management',
  //   icon: EvaIcons.monitorOutline,
  //   themeColor: const Color(0xFFFFB03A), // Soft Orange
  //   items: [
  //     MenuItem(key: 'study_program', icon: EvaIcons.fileTextOutline, targetScreen: const StudyProgramListScreen()),
  //     MenuItem(key: 'question_bank', icon: EvaIcons.questionMarkCircleOutline, targetScreen: const QuestionListScreen()),
  //   ],
  // ),
  MenuCategory(
    title: 'Online Exam',
    icon: EvaIcons.edit2Outline,
    themeColor: const Color(0xFF6366F1), // Soft Indigo
    items: [
      MenuItem(key: 'online_exam_management', icon: EvaIcons.monitorOutline, targetScreen: const OnlineExamEventListScreen()),
    ],
  ),
  MenuCategory(
    title: 'Finance Management',
    icon: EvaIcons.creditCardOutline,
    themeColor: const Color(0xFF10B981), // Soft Emerald Green
    items: [
      MenuItem(key: 'institution_invoices', icon: EvaIcons.fileTextOutline, targetScreen: const InstitutionInvoiceManagementScreen()),
      MenuItem(key: 'transaction_payments', icon: EvaIcons.swapOutline, targetScreen: const PaymentTransactionScreen()),
    ],
  ),
  MenuCategory(
    title: 'School Operations',
    icon: EvaIcons.settings2Outline,
    themeColor: const Color(0xFF9C6ADE), // Soft Purple
    items: [
      MenuItem(key: 'timetable', icon: EvaIcons.clockOutline, targetScreen: const ScheduleManagementScreen()),
      MenuItem(key: 'community', icon: EvaIcons.peopleOutline, targetScreen: const LearningCenterManagementScreen()),
    ],
  ),
  MenuCategory(
    title: 'Content Management',
    icon: EvaIcons.fileTextOutline,
    themeColor: const Color(0xFF5A9CFE), // Soft Blue
    items: [
      MenuItem(key: 'event', icon: EvaIcons.calendarOutline, targetScreen: const EventManagementScreen()),
      MenuItem(key: 'noticeboard', icon: EvaIcons.clipboardOutline, targetScreen: const NoticeboardManagementScreen()),
      MenuItem(key: 'article', icon: EvaIcons.bookOutline, targetScreen: const ArticleManagementScreen()),
    ],
  ),
  MenuCategory(
    title: 'Frontend Setting',
    icon: EvaIcons.browserOutline,
    themeColor: const Color(0xFF42CBA5), // Soft Teal
    items: [
      MenuItem(key: 'home_page', icon: EvaIcons.homeOutline, targetScreen: const HomeSettingScreen()),
      MenuItem(key: 'feature_page', icon: EvaIcons.starOutline, targetScreen: const FeatureSettingScreen()),
      MenuItem(key: 'about_page', icon: EvaIcons.infoOutline, targetScreen: const AboutSettingScreen()),
      MenuItem(key: 'contact_page', icon: EvaIcons.phoneOutline, targetScreen: const ContactSettingScreen()),
    ],
  ),
];
