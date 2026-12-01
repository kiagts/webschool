// master_management_dashboard.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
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
import 'package:skulhub/features/backend/polling/views/polling_management_screen.dart';

import 'package:skulhub/features/backend/fronted_management/views/home_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/feature_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/about_setting_screen.dart';
import 'package:skulhub/features/backend/fronted_management/views/contact_setting_screen.dart';

class MasterManagementDashboard extends StatefulWidget {
  const MasterManagementDashboard({super.key});

  @override
  State<MasterManagementDashboard> createState() => _MasterManagementDashboardState();
}

class _MasterManagementDashboardState extends State<MasterManagementDashboard> {
  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<String> _searchQueryVN = ValueNotifier<String>('');
  final ValueNotifier<String> _selectedGroupKeyVN = ValueNotifier<String>('all');

  @override
  void dispose() {
    _searchController.dispose();
    _searchQueryVN.dispose();
    _selectedGroupKeyVN.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;
    final settingController = Get.find<InstitutionSettingController>();
    final bool isSchool = (settingController.schoolSetting.value?.type ?? 'school') == 'school';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: AppTheme.cardBg(context),
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: AppTheme.borderColor(context), width: 0.9),
          boxShadow: isMobile
              ? const []
              : [
                  BoxShadow(
                    color: theme.shadowColor.withOpacity(0.02),
                    blurRadius: 15,
                    offset: const Offset(0, -2),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: ValueListenableBuilder<String>(
            valueListenable: _selectedGroupKeyVN,
            builder: (context, selectedGroupKey, _) {
              return ValueListenableBuilder<String>(
                valueListenable: _searchQueryVN,
                builder: (context, rawQuery, __) {
                  final query = rawQuery.trim().toLowerCase();
                  final filteredCategories = _filterCategories(
                    isSchool: isSchool,
                    selectedGroupKey: selectedGroupKey,
                    query: query,
                  );

                  return CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      // === HEADER + SEARCH + CATEGORY FILTER PILLS ===
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            isMobile ? 16 : 24,
                            isMobile ? 16 : 22,
                            isMobile ? 16 : 24,
                            8,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildTopHeaderRow(context, isMobile: isMobile, hasQuery: query.isNotEmpty),
                              const SizedBox(height: 14),
                              _buildCategoryFilterBar(context, selectedGroupKey: selectedGroupKey),
                            ],
                          ),
                        ),
                      ),

                      if (filteredCategories.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Remix.search_eye_line,
                                    size: 36,
                                    color: AppTheme.textSub(context).withOpacity(0.45),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    AppHelper.translate('master_search_empty'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: AppTheme.textSub(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else
                        ..._buildGroupedSlivers(
                          context,
                          categories: filteredCategories,
                          isMobile: isMobile,
                        ),

                      SliverToBoxAdapter(
                        child: SizedBox(height: MediaQuery.of(context).padding.bottom + 36),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeaderRow(
    BuildContext context, {
    required bool isMobile,
    required bool hasQuery,
  }) {
    final titleWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('master_management'),
          style: TextStyle(
            fontSize: isMobile ? 17 : 20,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMain(context),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          AppHelper.translate('centralized_dashboard_institutional_configs'),
          style: TextStyle(
            fontSize: 12,
            color: AppTheme.textSub(context),
          ),
        ),
      ],
    );

    final searchBox = SizedBox(
      width: isMobile ? double.infinity : 290,
      height: 40,
      child: TextField(
        controller: _searchController,
        onChanged: (val) => _searchQueryVN.value = val,
        style: TextStyle(fontSize: 12.5, color: AppTheme.textMain(context)),
        decoration: InputDecoration(
          hintText: AppHelper.translate('master_search_hint'),
          hintStyle: TextStyle(fontSize: 12, color: AppTheme.textSub(context)),
          prefixIcon: Icon(Remix.search_line, size: 16, color: AppTheme.textSub(context)),
          suffixIcon: hasQuery
              ? IconButton(
                  padding: EdgeInsets.zero,
                  icon: Icon(Remix.close_line, size: 16, color: AppTheme.textSub(context)),
                  onPressed: () {
                    _searchController.clear();
                    _searchQueryVN.value = '';
                  },
                )
              : null,
          filled: true,
          fillColor: AppTheme.subtleBg(context),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(color: AppTheme.borderColor(context), width: 0.9),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(color: AppTheme.borderColor(context), width: 0.9),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(color: AppTheme.primary(context), width: 1.2),
          ),
        ),
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleWidget,
          const SizedBox(height: 12),
          searchBox,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleWidget),
        const SizedBox(width: 16),
        searchBox,
      ],
    );
  }

  Widget _buildCategoryFilterBar(
    BuildContext context, {
    required String selectedGroupKey,
  }) {
    final primary = AppTheme.primary(context);
    final filterItems = [
      (key: 'all', label: AppHelper.translate('master_filter_all')),
      ..._managementCategories.map(
        (c) => (key: c.id, label: AppHelper.translate(c.titleKey)),
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (int i = 0; i < filterItems.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _selectedGroupKeyVN.value = filterItems[i].key,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: selectedGroupKey == filterItems[i].key ? primary : AppTheme.subtleBg(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selectedGroupKey == filterItems[i].key ? primary : AppTheme.borderColor(context),
                    width: 0.9,
                  ),
                ),
                child: Text(
                  filterItems[i].label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selectedGroupKey == filterItems[i].key ? FontWeight.w600 : FontWeight.w500,
                    color: selectedGroupKey == filterItems[i].key ? Colors.white : AppTheme.textMain(context),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<({MenuCategory category, List<MenuItem> items})> _filterCategories({
    required bool isSchool,
    required String selectedGroupKey,
    required String query,
  }) {
    final List<({MenuCategory category, List<MenuItem> items})> output = [];
    for (final category in _managementCategories) {
      if (selectedGroupKey != 'all' && category.id != selectedGroupKey) continue;

      final items = category.items.where((item) {
        if (isSchool && (item.key == 'faculty' || item.key == 'department')) return false;
        if (query.isEmpty) return true;
        final title = AppHelper.translate(item.key).toLowerCase();
        final desc = AppHelper.translate(item.subtitleKey).toLowerCase();
        final catTitle = AppHelper.translate(category.titleKey).toLowerCase();
        return title.contains(query) || desc.contains(query) || catTitle.contains(query);
      }).toList();

      if (items.isNotEmpty) {
        output.add((category: category, items: items));
      }
    }
    return output;
  }

  List<Widget> _buildGroupedSlivers(
    BuildContext context, {
    required List<({MenuCategory category, List<MenuItem> items})> categories,
    required bool isMobile,
  }) {
    final List<Widget> slivers = [];

    for (final entry in categories) {
      final cat = entry.category;
      final items = entry.items;

      slivers.add(
        SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  isMobile ? 16 : 24,
                  20,
                  isMobile ? 16 : 24,
                  10,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: cat.accentColor.withOpacity(0.11),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(cat.icon, size: 15, color: cat.accentColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  AppHelper.translate(cat.titleKey),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textMain(context),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.subtleBg(context),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: AppTheme.borderColor(context), width: 0.8),
                                ),
                                child: Text(
                                  '${items.length}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textSub(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 1),
                          Text(
                            AppHelper.translate(cat.subtitleKey),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSub(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 16 : 24,
                2,
                isMobile ? 16 : 24,
                6,
              ),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: isMobile ? 380 : 300,
                  mainAxisExtent: 76,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) => RepaintBoundary(
                    child: InteractiveMenuCard(item: items[index]),
                  ),
                  childCount: items.length,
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

// === MODERN MINIMALIST MENU CARD (VALUE NOTIFIER — ZERO setState) ===
class InteractiveMenuCard extends StatefulWidget {
  final MenuItem item;
  const InteractiveMenuCard({super.key, required this.item});

  @override
  State<InteractiveMenuCard> createState() => _InteractiveMenuCardState();
}

class _InteractiveMenuCardState extends State<InteractiveMenuCard> {
  final ValueNotifier<bool> _hoveredVN = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _hoveredVN.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.item.color;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _hoveredVN.value = true,
      onExit: (_) => _hoveredVN.value = false,
      child: ValueListenableBuilder<bool>(
        valueListenable: _hoveredVN,
        builder: (context, isHovered, _) {
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => AppRoutes.pushGlobalScreen(
                child: widget.item.targetScreen,
                type: TransitionType.slideFromRight,
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: isHovered ? AppTheme.subtleBg(context) : AppTheme.cardBg(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isHovered ? color.withOpacity(0.45) : AppTheme.borderColor(context),
                    width: isHovered ? 1.15 : 0.9,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: color.withOpacity(isHovered ? 0.16 : 0.10),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(widget.item.icon, color: color, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate(widget.item.key).toTitleCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                              color: AppTheme.textMain(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppHelper.translate(widget.item.subtitleKey),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSub(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Remix.arrow_right_s_line,
                      size: 16,
                      color: isHovered ? color : AppTheme.textSub(context).withOpacity(0.55),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// --- DATA STRUCTURES ---
class MenuCategory {
  final String id;
  final String titleKey;
  final String subtitleKey;
  final IconData icon;
  final Color accentColor;
  final List<MenuItem> items;

  const MenuCategory({
    required this.id,
    required this.titleKey,
    required this.subtitleKey,
    required this.icon,
    required this.accentColor,
    required this.items,
  });
}

class MenuItem {
  final String key;
  final String subtitleKey;
  final IconData icon;
  final Color color;
  final Widget targetScreen;

  const MenuItem({
    required this.key,
    required this.subtitleKey,
    required this.icon,
    required this.color,
    required this.targetScreen,
  });
}

// Refined Soft Accent Palette
const Color _blueAccent = Color(0xFF3B82F6);
const Color _emeraldAccent = Color(0xFF10B981);
const Color _tealAccent = Color(0xFF0D9488);
const Color _amberAccent = Color(0xFFF59E0B);
const Color _violetAccent = Color(0xFF8B5CF6);
const Color _roseAccent = Color(0xFFF43F5E);
const Color _pinkAccent = Color(0xFFEC4899);

// 6 Clean, Balanced, & Logically Grouped Categories
final List<MenuCategory> _managementCategories = [
  MenuCategory(
    id: 'people_students',
    titleKey: 'master_group_people_students',
    subtitleKey: 'master_group_people_students_sub',
    icon: Remix.team_line,
    accentColor: _blueAccent,
    items: [
      const MenuItem(
        key: 'user_management',
        subtitleKey: 'master_desc_user_management',
        icon: EvaIcons.peopleOutline,
        color: _blueAccent,
        targetScreen: UserManagementScreen(),
      ),
      const MenuItem(
        key: 'student_admission',
        subtitleKey: 'master_desc_student_admission',
        icon: EvaIcons.folderAddOutline,
        color: _emeraldAccent,
        targetScreen: StudentAdmissionManagementScreen(),
      ),
      const MenuItem(
        key: 'student_promotion',
        subtitleKey: 'master_desc_student_promotion',
        icon: EvaIcons.trendingUpOutline,
        color: _violetAccent,
        targetScreen: StudentPromotionScreen(),
      ),
      const MenuItem(
        key: 'graduation',
        subtitleKey: 'master_desc_graduation',
        icon: EvaIcons.awardOutline,
        color: _amberAccent,
        targetScreen: GraduationManagementScreen(),
      ),
      const MenuItem(
        key: 'teaching_assignment',
        subtitleKey: 'master_desc_teaching_assignment',
        icon: EvaIcons.briefcaseOutline,
        color: _tealAccent,
        targetScreen: TeachingAssignmentManagementScreen(),
      ),
      const MenuItem(
        key: 'biometric_data',
        subtitleKey: 'master_desc_biometric_data',
        icon: Icons.face_retouching_natural_sharp,
        color: _blueAccent,
        targetScreen: BiometricManagementScreen(),
      ),
      const MenuItem(
        key: 'id_card_generator',
        subtitleKey: 'master_desc_id_card_generator',
        icon: EvaIcons.creditCardOutline,
        color: _roseAccent,
        targetScreen: StudentIdCardPrintScreen(),
      ),
    ],
  ),
  MenuCategory(
    id: 'academic_structure',
    titleKey: 'master_group_academic_structure',
    subtitleKey: 'master_group_academic_structure_sub',
    icon: Remix.building_2_line,
    accentColor: _violetAccent,
    items: [
      const MenuItem(
        key: 'faculty',
        subtitleKey: 'master_desc_faculty',
        icon: EvaIcons.gridOutline,
        color: _violetAccent,
        targetScreen: FacultyManagementScreen(),
      ),
      const MenuItem(
        key: 'department',
        subtitleKey: 'master_desc_department',
        icon: EvaIcons.layersOutline,
        color: _blueAccent,
        targetScreen: DepartmentManagementScreen(),
      ),
      const MenuItem(
        key: 'major',
        subtitleKey: 'master_desc_major',
        icon: EvaIcons.awardOutline,
        color: _amberAccent,
        targetScreen: TrackMajorManagementScreen(),
      ),
      const MenuItem(
        key: 'study_year',
        subtitleKey: 'master_desc_study_year',
        icon: EvaIcons.calendarOutline,
        color: _emeraldAccent,
        targetScreen: StudyYearManagementScreen(),
      ),
      const MenuItem(
        key: 'section',
        subtitleKey: 'master_desc_section',
        icon: EvaIcons.pieChartOutline,
        color: _roseAccent,
        targetScreen: SectionManagementScreen(),
      ),
      const MenuItem(
        key: 'classroom',
        subtitleKey: 'master_desc_classroom',
        icon: EvaIcons.layoutOutline,
        color: _tealAccent,
        targetScreen: ClassroomManagementScreen(),
      ),
      const MenuItem(
        key: 'subject',
        subtitleKey: 'master_desc_subject',
        icon: EvaIcons.bookmarkOutline,
        color: _pinkAccent,
        targetScreen: SubjectManagementScreen(),
      ),
    ],
  ),
  MenuCategory(
    id: 'learning_operations',
    titleKey: 'master_group_learning_operations',
    subtitleKey: 'master_group_learning_operations_sub',
    icon: Remix.ri_calendar_schedule_line,
    accentColor: _tealAccent,
    items: [
      const MenuItem(
        key: 'timetable',
        subtitleKey: 'master_desc_timetable',
        icon: EvaIcons.clockOutline,
        color: _tealAccent,
        targetScreen: ScheduleManagementScreen(),
      ),
      const MenuItem(
        key: 'online_exam_management',
        subtitleKey: 'master_desc_online_exam',
        icon: EvaIcons.monitorOutline,
        color: _roseAccent,
        targetScreen: OnlineExamEventListScreen(),
      ),
      MenuItem(
        key: 'institution_attendance',
        subtitleKey: 'master_desc_institution_attendance',
        icon: EvaIcons.checkmarkSquare2Outline,
        color: _amberAccent,
        targetScreen: InstitutionAttendanceManagementScreen(),
      ),
      const MenuItem(
        key: 'co_curriculum',
        subtitleKey: 'master_desc_co_curriculum',
        icon: EvaIcons.awardOutline,
        color: _pinkAccent,
        targetScreen: CoCurriculumManagementScreen(),
      ),
      const MenuItem(
        key: 'community',
        subtitleKey: 'master_desc_community',
        icon: EvaIcons.peopleOutline,
        color: _violetAccent,
        targetScreen: LearningCenterManagementScreen(),
      ),
    ],
  ),
  MenuCategory(
    id: 'finance_billing',
    titleKey: 'master_group_finance_billing',
    subtitleKey: 'master_group_finance_billing_sub',
    icon: Remix.wallet_3_line,
    accentColor: _emeraldAccent,
    items: [
      const MenuItem(
        key: 'institution_invoices',
        subtitleKey: 'master_desc_institution_invoices',
        icon: EvaIcons.fileTextOutline,
        color: _emeraldAccent,
        targetScreen: InstitutionInvoiceManagementScreen(),
      ),
      const MenuItem(
        key: 'transaction_payments',
        subtitleKey: 'master_desc_transaction_payments',
        icon: EvaIcons.swapOutline,
        color: _blueAccent,
        targetScreen: PaymentTransactionScreen(),
      ),
    ],
  ),
  MenuCategory(
    id: 'content_engagement',
    titleKey: 'master_group_content_engagement',
    subtitleKey: 'master_group_content_engagement_sub',
    icon: Remix.megaphone_line,
    accentColor: _pinkAccent,
    items: [
      const MenuItem(
        key: 'event',
        subtitleKey: 'master_desc_event',
        icon: EvaIcons.calendarOutline,
        color: _pinkAccent,
        targetScreen: EventManagementScreen(),
      ),
      const MenuItem(
        key: 'noticeboard',
        subtitleKey: 'master_desc_noticeboard',
        icon: EvaIcons.clipboardOutline,
        color: _blueAccent,
        targetScreen: NoticeboardManagementScreen(),
      ),
      const MenuItem(
        key: 'article',
        subtitleKey: 'master_desc_article',
        icon: EvaIcons.bookOutline,
        color: _emeraldAccent,
        targetScreen: ArticleManagementScreen(),
      ),
      const MenuItem(
        key: 'polling',
        subtitleKey: 'master_desc_polling',
        icon: EvaIcons.barChart2Outline,
        color: _roseAccent,
        targetScreen: PollingManagementScreen(),
      ),
    ],
  ),
  MenuCategory(
    id: 'website_portal',
    titleKey: 'master_group_website_portal',
    subtitleKey: 'master_group_website_portal_sub',
    icon: Remix.global_line,
    accentColor: _amberAccent,
    items: [
      const MenuItem(
        key: 'home_page',
        subtitleKey: 'master_desc_home_page',
        icon: EvaIcons.homeOutline,
        color: _amberAccent,
        targetScreen: HomeSettingScreen(),
      ),
      const MenuItem(
        key: 'feature_page',
        subtitleKey: 'master_desc_feature_page',
        icon: EvaIcons.starOutline,
        color: _violetAccent,
        targetScreen: FeatureSettingScreen(),
      ),
      const MenuItem(
        key: 'about_page',
        subtitleKey: 'master_desc_about_page',
        icon: EvaIcons.infoOutline,
        color: _tealAccent,
        targetScreen: AboutSettingScreen(),
      ),
      const MenuItem(
        key: 'contact_page',
        subtitleKey: 'master_desc_contact_page',
        icon: EvaIcons.phoneOutline,
        color: _roseAccent,
        targetScreen: ContactSettingScreen(),
      ),
    ],
  ),
];
