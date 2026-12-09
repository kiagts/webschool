// sidebar.dart
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_controller.dart';
import 'package:skulhub/features/backend/subscriptions/views/user_subscription_screen.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import 'sidebar_header.dart';

class _NavItemData {
  final IconData icon;
  final IconData? activeIcon;
  final String label;
  final String route;
  final int? totalNotif;

  const _NavItemData({
    required this.icon,
    this.activeIcon,
    required this.label,
    required this.route,
    this.totalNotif,
  });
}

class _SubMenuItemData {
  final String label;
  final String route;

  const _SubMenuItemData({required this.label, required this.route});
}

class Sidebar extends StatefulWidget {
  final String currentLocation;
  final bool insideDrawer;

  const Sidebar({
    super.key,
    required this.currentLocation,
    this.insideDrawer = false,
  });

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  final UserController userController = Get.find<UserController>();
  late final Rxn<UserModel> user = userController.userData;
  final Rxn<InstitutionSettingModel> setting = Get.find<InstitutionSettingController>().schoolSetting;

  bool _isAdminExpanded = false;
  bool _isReportsExpanded = false;
  bool _isAttendanceExpanded = false;
  bool _isStudentAffairsExpanded = false;
  bool _isStudentMarksExpanded = false;
  String _appVersion = '';

  @override
  void initState() {
    super.initState();
    _syncWithRoute(widget.currentLocation, notify: false);
    _fetchAppVersion();
  }

  @override
  void didUpdateWidget(covariant Sidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentLocation != widget.currentLocation) {
      _syncWithRoute(widget.currentLocation, notify: true);
    }
  }

  void _syncWithRoute(String location, {required bool notify}) {
    bool nextReports = _isReportsExpanded;
    bool nextAttendance = _isAttendanceExpanded;
    bool nextStudentAffairs = _isStudentAffairsExpanded;
    bool nextStudentMarks = _isStudentMarksExpanded;
    bool nextAdmin = _isAdminExpanded;

    if (location.startsWith(AppUrl.attendanceReport) || location.startsWith(AppUrl.classroomJournalReport) || location.startsWith(AppUrl.learningActivityReport) || location.startsWith(AppUrl.studentMarksOverallReport) || location.startsWith(AppUrl.userSubscriptionReport)) {
      nextReports = true;
    }

    if (location.startsWith(AppUrl.teacherAttendance) ||
        location.startsWith(AppUrl.subjectAttendanceTeacherReport) ||
        location.startsWith(AppUrl.subjectAttendanceStudentReport) ||
        location.startsWith(AppUrl.manageTeacherAttendance) ||
        location.startsWith(AppUrl.institutionAttendanceReport) ||
        location.startsWith(AppUrl.customAttendanceReport)) {
      nextAttendance = true;
    }

    if (location.startsWith(AppUrl.studentPermission) || location.startsWith(AppUrl.studentPoint)) {
      nextStudentAffairs = true;
    }

    if (location.startsWith(AppUrl.studentMarksManagement)) {
      nextStudentMarks = true;
    }

    final adminRoutes = [AppUrl.masterManagement, AppUrl.setting];
    if (adminRoutes.any((r) => location.startsWith(r))) {
      nextAdmin = true;
    }

    final bool hasChanged = nextReports != _isReportsExpanded || nextAttendance != _isAttendanceExpanded || nextStudentAffairs != _isStudentAffairsExpanded || nextStudentMarks != _isStudentMarksExpanded || nextAdmin != _isAdminExpanded;

    if (!hasChanged) return;

    void applyChanges() {
      _isReportsExpanded = nextReports;
      _isAttendanceExpanded = nextAttendance;
      _isStudentAffairsExpanded = nextStudentAffairs;
      _isStudentMarksExpanded = nextStudentMarks;
      _isAdminExpanded = nextAdmin;
    }

    if (notify && mounted) {
      setState(applyChanges);
    } else {
      applyChanges();
    }
  }

  Future<void> _fetchAppVersion() async {
    try {
      final PackageInfo packageInfo = await PackageInfo.fromPlatform();
      final String formatted = "${packageInfo.version} (${packageInfo.buildNumber})";
      if (mounted && _appVersion != formatted) {
        setState(() => _appVersion = formatted);
      }
    } catch (_) {
      if (mounted && _appVersion.isNotEmpty) {
        setState(() => _appVersion = "");
      }
    }
  }

  void _navigate(BuildContext context, String route) {
    if (widget.insideDrawer) {
      Get.find<GlobalController>().toggleDrawer();
    }
    if (widget.currentLocation != route) {
      context.go(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final Color primaryColor = theme.primaryColor;
    final Color primarySoft = primaryColor.withOpacity(isDark ? 0.12 : 0.08);
    final Color textInactive = isDark ? Colors.grey.shade400 : const Color(0xFF64748B);
    final Color borderColor = isDark ? Colors.white.withOpacity(0.06) : theme.dividerColor.withOpacity(0.07);

    return RepaintBoundary(
      child: Container(
        width: 268,
        decoration: BoxDecoration(
          color: theme.cardColor,
          border: widget.insideDrawer ? null : Border(right: BorderSide(color: borderColor, width: 1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Obx(() {
                  final _ = user.value;
                  final isAdmin = userController.isAdmin;
                  final isPrincipal = userController.isPrincipal;
                  final isTeacher = userController.isTeacher;
                  final isStudent = userController.isStudent;
                  final isParent = userController.isParent;
                  final isStaff = userController.isStaff;
                  final isPublic = userController.isPublic;

                  final bool canShowReportsGroup =
                      userController.canAccessRoute(AppUrl.attendanceReport) ||
                      userController.canAccessRoute(AppUrl.classroomJournalReport) ||
                      userController.canAccessRoute(AppUrl.learningActivityReport) ||
                      userController.canAccessRoute(AppUrl.studentMarksOverallReport) ||
                      userController.canAccessRoute(AppUrl.userSubscriptionReport);

                  final bool canShowAttendanceAdminDropdown =
                      !isPrincipal &&
                      !isStudent &&
                      !isParent &&
                      !isPublic &&
                      (userController.canAccessRoute(AppUrl.institutionAttendanceReport) ||
                          userController.canAccessRoute(AppUrl.customAttendanceReport) ||
                          userController.canAccessRoute(AppUrl.teacherAttendance) ||
                          userController.canAccessRoute(AppUrl.manageTeacherAttendance) ||
                          userController.canAccessRoute(AppUrl.subjectAttendanceTeacherReport) ||
                          userController.canAccessRoute(AppUrl.subjectAttendanceStudentReport));

                  final bool canShowStudentAffairsDropdown = !isPublic && (userController.canAccessRoute(AppUrl.studentPermission) || userController.canAccessRoute(AppUrl.studentPoint) || userController.canAccessRoute(AppUrl.institutionAttendanceReport));

                  final bool canShowStudentMarksAdminDropdown = !isPrincipal && !isPublic && userController.canAccessRoute(AppUrl.studentMarksManagement);

                  final bool canShowSystemGroup = userController.canAccessRoute(AppUrl.schoolFacilities) || isAdmin || userController.canAccessRoute(AppUrl.support);

                  int notifCount = 0;
                  if (Get.isRegistered<LearningCenterController>()) {
                    notifCount = Get.find<LearningCenterController>().unreadMessages.values.fold(0, (sum, count) => sum + count);
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SidebarHeader(insideDrawer: widget.insideDrawer),
                      const SizedBox(height: 16),

                      // OVERVIEW
                      _buildSectionLabel(AppHelper.translate("overview"), textInactive),
                      if (userController.canAccessRoute(AppUrl.dashboard))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.home_5_line,
                            activeIcon: Remix.home_5_fill,
                            label: "dashboard",
                            route: AppUrl.dashboard,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.dashboard),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.dashboard),
                        ),
                      _SidebarNavItem(
                        data: const _NavItemData(
                          icon: Remix.global_line,
                          activeIcon: Remix.global_fill,
                          label: "explore",
                          route: AppUrl.explore,
                        ),
                        isSelected: widget.currentLocation.startsWith(AppUrl.explore),
                        primaryColor: primaryColor,
                        primarySoft: primarySoft,
                        textInactive: textInactive,
                        onTap: () => _navigate(context, AppUrl.explore),
                      ),

                      // ACADEMICS & LEARNING
                      if (!isParent && !isStaff && !isPublic) ...[
                        const SizedBox(height: 12),
                        _buildSectionLabel(
                          AppHelper.translate("academics_and_learning"),
                          textInactive,
                        ),
                      ],

                      if (userController.canAccessRoute(AppUrl.classroom))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.inbox_2_line,
                            activeIcon: Remix.inbox_2_fill,
                            label: "classroom",
                            route: AppUrl.classroom,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.classroom),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.classroom),
                        ),

                      if (userController.canAccessRoute(AppUrl.coCurriculum))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.medal_line,
                            activeIcon: Remix.medal_fill,
                            label: "co_curriculum",
                            route: AppUrl.coCurriculum,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.coCurriculum),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.coCurriculum),
                        ),

                      if (userController.canAccessRoute(AppUrl.teacherSchedule))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.calendar_event_line,
                            activeIcon: Remix.calendar_event_fill,
                            label: "my_schedule",
                            route: AppUrl.teacherSchedule,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.teacherSchedule),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.teacherSchedule),
                        ),

                      if (userController.canAccessRoute(AppUrl.studyProgram))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.file_text_line,
                            activeIcon: Remix.file_text_fill,
                            label: "study_program",
                            route: AppUrl.studyProgram,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.studyProgram),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.studyProgram),
                        ),

                      if (userController.canAccessRoute(AppUrl.questionBank))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.folder_line,
                            activeIcon: Remix.folder_fill,
                            label: "question_bank",
                            route: AppUrl.questionBank,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.questionBank),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.questionBank),
                        ),

                      if (userController.canAccessRoute(AppUrl.onlineExamEvent))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.edit_box_line,
                            activeIcon: Remix.edit_box_fill,
                            label: "online_exam",
                            route: AppUrl.onlineExamEvent,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.onlineExamEvent),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.onlineExamEvent),
                        ),

                      // INTERACTIONS
                      if (isAdmin || isPrincipal || isTeacher || isStudent || isParent || isPublic) ...[
                        const SizedBox(height: 12),
                        _buildSectionLabel(AppHelper.translate("interactions"), textInactive),
                      ],

                      if (userController.canAccessRoute(AppUrl.community))
                        _SidebarNavItem(
                          data: _NavItemData(
                            icon: Remix.bubble_chart_line,
                            activeIcon: Remix.bubble_chart_fill,
                            label: "community",
                            route: AppUrl.community,
                            totalNotif: notifCount > 0 ? notifCount : null,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.community),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.community),
                        ),

                      if (userController.canAccessRoute(AppUrl.forum))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.stack_overflow_line,
                            activeIcon: Remix.stack_overflow_fill,
                            label: "forum",
                            route: AppUrl.forum,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.forum),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.forum),
                        ),

                      // REPORTS & ANALYTICS
                      if (canShowReportsGroup) ...[
                        const SizedBox(height: 12),
                        _buildSectionLabel(
                          AppHelper.translate("reports_and_analytics"),
                          textInactive,
                        ),
                        _buildReportsDropdown(context, primaryColor, primarySoft, textInactive),
                      ],

                      // ADMINISTRATION
                      if (!isPublic) ...[
                        const SizedBox(height: 12),
                        _buildSectionLabel(AppHelper.translate("administration"), textInactive),
                      ],

                      if (isParent && userController.canAccessRoute(AppUrl.institutionAttendanceReport))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.pie_chart_line,
                            activeIcon: Remix.pie_chart_fill,
                            label: "daily_attendance_report",
                            route: AppUrl.institutionAttendanceReport,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.institutionAttendanceReport),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.institutionAttendanceReport),
                        ),

                      if (isStudent && userController.canAccessRoute(AppUrl.institutionAttendanceReport))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.pie_chart_line,
                            activeIcon: Remix.pie_chart_fill,
                            label: "institution_attendance",
                            route: AppUrl.institutionAttendanceReport,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.institutionAttendanceReport),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.institutionAttendanceReport),
                        ),

                      if (isStudent && setting.value?.allowStudentViewMark == true && userController.canAccessRoute(AppUrl.studentMarksReport))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.award_line,
                            activeIcon: Remix.award_fill,
                            label: "student_mark",
                            route: AppUrl.studentMarksReport,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.studentMarksReport),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.studentMarksReport),
                        ),

                      if (isAdmin || isPrincipal || isTeacher || isStaff) ...[
                        if (canShowAttendanceAdminDropdown) _buildAttendanceDropdown(context, primaryColor, primarySoft, textInactive),
                        if (canShowStudentAffairsDropdown)
                          _buildStudentAffairsAndDisciplineDropdown(
                            context,
                            primaryColor,
                            primarySoft,
                            textInactive,
                          ),
                        if (canShowStudentMarksAdminDropdown)
                          _buildStudentMarksDropdown(
                            context,
                            primaryColor,
                            primarySoft,
                            textInactive,
                          ),
                      ],

                      if (userController.canAccessRoute(AppUrl.billing))
                        _SidebarNavItem(
                          data: const _NavItemData(
                            icon: Remix.bank_card_line,
                            activeIcon: Remix.bank_card_fill,
                            label: "billing_payment",
                            route: AppUrl.billing,
                          ),
                          isSelected: widget.currentLocation.startsWith(AppUrl.billing),
                          primaryColor: primaryColor,
                          primarySoft: primarySoft,
                          textInactive: textInactive,
                          onTap: () => _navigate(context, AppUrl.billing),
                        ),

                      // SYSTEM
                      if (canShowSystemGroup) ...[
                        const SizedBox(height: 12),
                        _buildSectionLabel(AppHelper.translate("system"), textInactive),
                        if (userController.canAccessRoute(AppUrl.schoolFacilities))
                          _SidebarNavItem(
                            data: const _NavItemData(
                              icon: Remix.archive_drawer_line,
                              activeIcon: Remix.archive_drawer_fill,
                              label: "school_facilities",
                              route: AppUrl.schoolFacilities,
                            ),
                            isSelected: widget.currentLocation.startsWith(AppUrl.schoolFacilities),
                            primaryColor: primaryColor,
                            primarySoft: primarySoft,
                            textInactive: textInactive,
                            onTap: () => _navigate(context, AppUrl.schoolFacilities),
                          ),
                        if (isAdmin) _buildAdminDropdown(context, primaryColor, primarySoft, textInactive),
                        if (userController.canAccessRoute(AppUrl.support))
                          _SidebarNavItem(
                            data: const _NavItemData(
                              icon: Remix.question_line,
                              activeIcon: Remix.question_fill,
                              label: "support",
                              route: AppUrl.support,
                            ),
                            isSelected: widget.currentLocation.startsWith(AppUrl.support),
                            primaryColor: primaryColor,
                            primarySoft: primarySoft,
                            textInactive: textInactive,
                            onTap: () => _navigate(context, AppUrl.support),
                          ),
                      ],

                      const SizedBox(height: 16),
                    ],
                  );
                }),
              ),
            ),

            // Sticky Footer (Subscription Badge + Version)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: borderColor, width: 1)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Obx(
                    () => _buildSubscriptionBadge(
                      context,
                      primaryColor,
                      textInactive,
                      borderColor,
                    ),
                  ),
                  if (_appVersion.isNotEmpty)
                    Text(
                      "${AppHelper.translate('app_version').toTitleCase()} $_appVersion",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textInactive.withOpacity(0.55),
                        fontSize: 10,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubscriptionBadge(
    BuildContext context,
    Color primaryColor,
    Color textInactive,
    Color borderColor,
  ) {
    final currentUser = user.value;
    if (currentUser == null) return const SizedBox.shrink();

    final isPremium = currentUser.isPremiumActive;
    final tierName = isPremium ? (currentUser.subscriptionDetails?.packageName ?? AppHelper.translate('premium')) : AppHelper.translate('free_plan');

    const Color accentColor = Color(0xFFE56A63);
    final Color activeColor = isPremium ? accentColor : textInactive;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            AppRoutes.pushGlobalScreen(
              child: const UserSubscriptionScreen(),
              type: TransitionType.slideFromBottom,
            );
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(
                  isPremium ? Remix.vip_diamond_line : Remix.shield_user_line,
                  color: isPremium ? activeColor : primaryColor,
                  size: 17,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("plan_and_billing").toTitleCase(),
                        style: TextStyle(
                          fontSize: 9.5,
                          color: textInactive,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        tierName.toTitleCase(),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isPremium ? activeColor : Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Icon(
                  Remix.arrow_right_s_line,
                  color: textInactive.withOpacity(0.5),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, bottom: 5, top: 2),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: color.withOpacity(0.55),
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.9,
        ),
      ),
    );
  }

  // ===========================================================================
  // MINIMALIST COLLAPSIBLE GROUP
  // ===========================================================================
  Widget _buildCollapsibleGroup({
    required BuildContext context,
    required String label,
    required IconData icon,
    required bool isExpanded,
    required VoidCallback onToggle,
    required List<_SubMenuItemData> items,
    required Color primaryColor,
    required Color primarySoft,
    required Color textInactive,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();

    final bool hasActiveChild = items.any((it) => widget.currentLocation.startsWith(it.route));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onToggle,
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: hasActiveChild && !isExpanded ? primarySoft : Colors.transparent,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: 18,
                      color: (hasActiveChild || isExpanded) ? primaryColor : textInactive,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        AppHelper.translate(label).toTitleCase(),
                        style: TextStyle(
                          color: (hasActiveChild || isExpanded) ? Theme.of(context).colorScheme.onSurface : textInactive,
                          fontWeight: (hasActiveChild || isExpanded) ? FontWeight.w600 : FontWeight.w400,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Remix.arrow_down_s_line,
                        color: (hasActiveChild || isExpanded) ? primaryColor : textInactive,
                        size: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: isExpanded
              ? Container(
                  margin: const EdgeInsets.only(left: 19, bottom: 4),
                  padding: const EdgeInsets.only(left: 10, top: 2, bottom: 2),
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: Theme.of(context).dividerColor.withOpacity(0.12),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Column(
                    children: items.map((sub) {
                      final bool isSubSelected = widget.currentLocation.startsWith(sub.route);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _navigate(context, sub.route),
                            borderRadius: BorderRadius.circular(8),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7.5),
                              decoration: BoxDecoration(
                                color: isSubSelected ? primarySoft : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      AppHelper.translate(sub.label).toTitleCase(),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isSubSelected ? FontWeight.w600 : FontWeight.w400,
                                        color: isSubSelected ? primaryColor : textInactive,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildReportsDropdown(
    BuildContext context,
    Color primaryColor,
    Color primarySoft,
    Color textInactive,
  ) {
    final List<_SubMenuItemData> items = [
      if (userController.canAccessRoute(AppUrl.attendanceReport)) const _SubMenuItemData(label: "attendance_report", route: AppUrl.attendanceReport),
      if (userController.canAccessRoute(AppUrl.classroomJournalReport))
        const _SubMenuItemData(
          label: "classroom_journal_report",
          route: AppUrl.classroomJournalReport,
        ),
      if (userController.canAccessRoute(AppUrl.learningActivityReport))
        const _SubMenuItemData(
          label: "learning_activity_report",
          route: AppUrl.learningActivityReport,
        ),
      if (userController.canAccessRoute(AppUrl.studentMarksOverallReport))
        const _SubMenuItemData(
          label: "student_marks_report",
          route: AppUrl.studentMarksOverallReport,
        ),
      if (userController.canAccessRoute(AppUrl.userSubscriptionReport))
        const _SubMenuItemData(
          label: "user_subscription_report",
          route: AppUrl.userSubscriptionReport,
        ),
    ];

    return _buildCollapsibleGroup(
      context: context,
      label: "report",
      icon: Remix.bar_chart_box_line,
      isExpanded: _isReportsExpanded,
      onToggle: () => setState(() => _isReportsExpanded = !_isReportsExpanded),
      items: items,
      primaryColor: primaryColor,
      primarySoft: primarySoft,
      textInactive: textInactive,
    );
  }

  Widget _buildAttendanceDropdown(
    BuildContext context,
    Color primaryColor,
    Color primarySoft,
    Color textInactive,
  ) {
    final List<_SubMenuItemData> items = [
      if (userController.canAccessRoute(AppUrl.institutionAttendanceReport))
        const _SubMenuItemData(
          label: "institution_attendance",
          route: AppUrl.institutionAttendanceReport,
        ),
      if (userController.canAccessRoute(AppUrl.customAttendanceReport) || userController.canAccessRoute(AppUrl.institutionAttendanceReport))
        const _SubMenuItemData(
          label: "custom_attendance_report",
          route: AppUrl.customAttendanceReport,
        ),
      if (userController.canAccessRoute(AppUrl.teacherAttendance)) const _SubMenuItemData(label: "teacher_attendance", route: AppUrl.teacherAttendance),
      if (userController.canAccessRoute(AppUrl.manageTeacherAttendance))
        const _SubMenuItemData(
          label: "manage_teacher_attendance",
          route: AppUrl.manageTeacherAttendance,
        ),
      if (userController.canAccessRoute(AppUrl.subjectAttendanceTeacherReport))
        const _SubMenuItemData(
          label: "subject_attendance_teacher",
          route: AppUrl.subjectAttendanceTeacherReport,
        ),
      if (userController.canAccessRoute(AppUrl.subjectAttendanceStudentReport))
        const _SubMenuItemData(
          label: "subject_attendance_student",
          route: AppUrl.subjectAttendanceStudentReport,
        ),
    ];

    return _buildCollapsibleGroup(
      context: context,
      label: "attendance",
      icon: Remix.calendar_line,
      isExpanded: _isAttendanceExpanded,
      onToggle: () => setState(() => _isAttendanceExpanded = !_isAttendanceExpanded),
      items: items,
      primaryColor: primaryColor,
      primarySoft: primarySoft,
      textInactive: textInactive,
    );
  }

  /// Grup Kesiswaan & Disiplin (`student_affairs_and_discipline`)
  /// Menggantikan `manage_leave` yang terlalu sempit sehingga dapat menampung:
  /// 1. Perizinan Siswa (`student_permission`)
  /// 2. Poin & Prestasi Siswa (`student_points_menu`)
  Widget _buildStudentAffairsAndDisciplineDropdown(
    BuildContext context,
    Color primaryColor,
    Color primarySoft,
    Color textInactive,
  ) {
    final bool canAccessPerm = userController.canAccessRoute(AppUrl.studentPermission);
    final bool canAccessPoints = userController.canAccessRoute(AppUrl.studentPoint) || canAccessPerm || userController.canAccessRoute(AppUrl.institutionAttendanceReport);

    final List<_SubMenuItemData> items = [
      if (canAccessPerm)
        const _SubMenuItemData(
          label: "student_permission",
          route: AppUrl.studentPermission,
        ),
      if (canAccessPoints)
        const _SubMenuItemData(
          label: "student_points_menu",
          route: AppUrl.studentPoint,
        ),
    ];

    return _buildCollapsibleGroup(
      context: context,
      label: "student_affairs_and_discipline",
      icon: Remix.shield_user_line,
      isExpanded: _isStudentAffairsExpanded,
      onToggle: () => setState(() => _isStudentAffairsExpanded = !_isStudentAffairsExpanded),
      items: items,
      primaryColor: primaryColor,
      primarySoft: primarySoft,
      textInactive: textInactive,
    );
  }

  Widget _buildStudentMarksDropdown(
    BuildContext context,
    Color primaryColor,
    Color primarySoft,
    Color textInactive,
  ) {
    final List<_SubMenuItemData> items = [
      if (userController.canAccessRoute(AppUrl.studentMarksManagement))
        const _SubMenuItemData(
          label: "student_marks_management",
          route: AppUrl.studentMarksManagement,
        ),
    ];

    return _buildCollapsibleGroup(
      context: context,
      label: "student_marks",
      icon: Remix.award_line,
      isExpanded: _isStudentMarksExpanded,
      onToggle: () => setState(() => _isStudentMarksExpanded = !_isStudentMarksExpanded),
      items: items,
      primaryColor: primaryColor,
      primarySoft: primarySoft,
      textInactive: textInactive,
    );
  }

  Widget _buildAdminDropdown(
    BuildContext context,
    Color primaryColor,
    Color primarySoft,
    Color textInactive,
  ) {
    final List<_SubMenuItemData> items = [
      if (userController.canAccessRoute(AppUrl.masterManagement)) const _SubMenuItemData(label: "master_management", route: AppUrl.masterManagement),
      if (userController.canAccessRoute(AppUrl.setting)) const _SubMenuItemData(label: "school_setting", route: AppUrl.setting),
    ];

    return _buildCollapsibleGroup(
      context: context,
      label: "management",
      icon: Remix.shield_check_line,
      isExpanded: _isAdminExpanded,
      onToggle: () => setState(() => _isAdminExpanded = !_isAdminExpanded),
      items: items,
      primaryColor: primaryColor,
      primarySoft: primarySoft,
      textInactive: textInactive,
    );
  }
}

class _SidebarNavItem extends StatefulWidget {
  final _NavItemData data;
  final bool isSelected;
  final Color primaryColor;
  final Color primarySoft;
  final Color textInactive;
  final VoidCallback onTap;

  const _SidebarNavItem({
    required this.data,
    required this.isSelected,
    required this.primaryColor,
    required this.primarySoft,
    required this.textInactive,
    required this.onTap,
  });

  @override
  State<_SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<_SidebarNavItem> {
  bool _isHovered = false;

  void _setHovered(bool value) {
    if (_isHovered != value && mounted) {
      setState(() => _isHovered = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool active = widget.isSelected;
    final IconData displayIcon = active ? (widget.data.activeIcon ?? widget.data.icon) : widget.data.icon;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: MouseRegion(
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                color: active ? widget.primarySoft : (_isHovered ? theme.colorScheme.onSurface.withOpacity(0.035) : Colors.transparent),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    displayIcon,
                    color: active ? widget.primaryColor : (_isHovered ? theme.colorScheme.onSurface : widget.textInactive),
                    size: 18,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      AppHelper.translate(widget.data.label).toTitleCase(),
                      style: TextStyle(
                        color: active ? widget.primaryColor : (_isHovered ? theme.colorScheme.onSurface : widget.textInactive),
                        fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                        fontSize: 12.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if ((widget.data.totalNotif ?? 0) > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.error,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        (widget.data.totalNotif! > 99) ? '99+' : widget.data.totalNotif.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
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
}
