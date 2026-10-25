import 'package:flutter/material.dart';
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
  final String label;
  final String route;
  final int? totalNotif;

  _NavItemData({required this.icon, required this.label, required this.route, this.totalNotif});
}

class Sidebar extends StatefulWidget {
  final String currentLocation;
  final bool insideDrawer;

  const Sidebar({super.key, required this.currentLocation, this.insideDrawer = false});

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  final Rxn<UserModel> user = Get.find<UserController>().userData;
  final Rxn<InstitutionSettingModel> setting = Get.find<InstitutionSettingController>().schoolSetting;

  bool _isAdminExpanded = false;
  bool _isReportsExpanded = false;
  bool _isAttendanceExpanded = false;
  bool _isManageLeaveExpanded = false;
  bool _isStudentMarksExpanded = false;
  String _appVersion = '';

  bool _isPrincipalRole(String? role) {
    if (role == null) return false;
    final r = role.toLowerCase();
    return r == 'principal' || r == 'headmaster' || r == 'kepala_sekolah';
  }

  @override
  void initState() {
    super.initState();
    _syncWithRoute(widget.currentLocation);
    _fetchAppVersion();
  }

  @override
  void didUpdateWidget(covariant Sidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentLocation != widget.currentLocation) {
      _syncWithRoute(widget.currentLocation);
    }
  }

  void _syncWithRoute(String location) {
    if (location.startsWith(AppUrl.attendanceReport) || location.startsWith(AppUrl.learningActivityReport) || location.startsWith(AppUrl.userSubscriptionReport)) {
      setState(() => _isReportsExpanded = true);
    }
    if (location.startsWith(AppUrl.teacherAttendance) || location.startsWith(AppUrl.subjectAttendanceTeacherReport) || location.startsWith(AppUrl.subjectAttendanceStudentReport) || location.startsWith(AppUrl.manageTeacherAttendance) || location.startsWith(AppUrl.institutionAttendanceReport)) {
      setState(() => _isAttendanceExpanded = true);
    }
    if (location.startsWith(AppUrl.studentPermission)) {
      setState(() => _isManageLeaveExpanded = true);
    }
    if (location.startsWith(AppUrl.studentMarksManagement)) {
      setState(() => _isStudentMarksExpanded = true);
    }
    final adminRoutes = [AppUrl.masterManagement, AppUrl.setting];
    if (adminRoutes.any((r) => location.startsWith(r))) {
      setState(() => _isAdminExpanded = true);
    }
  }

  Future<void> _fetchAppVersion() async {
    try {
      PackageInfo packageInfo = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _appVersion = "${packageInfo.version} (${packageInfo.buildNumber})");
    } catch (e) {
      if (mounted) setState(() => _appVersion = "Unknown");
    }
  }

  void _navigate(BuildContext context, String route) {
    if (widget.insideDrawer) {
      Get.find<GlobalController>().toggleDrawer();
    }
    context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color primarySoft = primaryColor.withOpacity(0.08);
    final Color textInactive = isDark ? Colors.grey.shade400 : const Color(0xFF6B7280);

    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: widget.insideDrawer ? null : Border(right: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.05), width: 1.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Obx(() {
                final role = user.value?.role;
                final isAdmin = role == 'admin';
                final isPrincipal = _isPrincipalRole(role);
                final isTeacher = role == 'teacher';
                final isStudent = role == 'student';
                final isParent = role == 'parent';
                final isStaff = role == 'staff';

                int notifCount = 0;
                if (Get.isRegistered<LearningCenterController>()) {
                  notifCount = Get.find<LearningCenterController>().unreadMessages.values.fold(0, (sum, count) => sum + count);
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 16),
                    SidebarHeader(insideDrawer: widget.insideDrawer),
                    const SizedBox(height: 8),
                    _buildSectionLabel("OVERVIEW", textInactive),
                    _buildAnimatedNavItem(context, _NavItemData(icon: Remix.home_5_line, label: "dashboard", route: AppUrl.dashboard), primaryColor, primarySoft, textInactive),

                    const SizedBox(height: 12),
                    _buildSectionLabel("DISCOVER", textInactive),
                    _buildAnimatedNavItem(context, _NavItemData(icon: Remix.compass_3_line, label: "explore", route: AppUrl.explore), primaryColor, primarySoft, textInactive),

                    if (!isParent && !isStaff) ...[
                      const SizedBox(height: 12),
                      _buildSectionLabel("ACADEMICS & LEARNING", textInactive),
                    ],

                    if (isAdmin || isPrincipal || isTeacher || isStudent || isParent) _buildAnimatedNavItem(context, _NavItemData(icon: Remix.inbox_2_line, label: "classroom", route: AppUrl.classroom), primaryColor, primarySoft, textInactive),

                    if (isAdmin || isPrincipal || isTeacher || isStudent || isStaff) _buildAnimatedNavItem(context, _NavItemData(icon: Remix.medal_line, label: "co_curriculum", route: AppUrl.coCurriculum), primaryColor, primarySoft, textInactive),

                    if (isTeacher) _buildAnimatedNavItem(context, _NavItemData(icon: Remix.calendar_event_line, label: "my_schedule", route: AppUrl.teacherSchedule), primaryColor, primarySoft, textInactive),

                    if (isAdmin || isPrincipal || isTeacher) ...[
                      _buildAnimatedNavItem(context, _NavItemData(icon: Remix.file_text_line, label: "study_program", route: AppUrl.studyProgram), primaryColor, primarySoft, textInactive),
                      _buildAnimatedNavItem(context, _NavItemData(icon: Remix.folder_line, label: "question_bank", route: AppUrl.questionBank), primaryColor, primarySoft, textInactive),
                    ],

                    if (!isParent && !isStaff) _buildAnimatedNavItem(context, _NavItemData(icon: Remix.edit_box_line, label: "online_exam", route: AppUrl.onlineExamEvent), primaryColor, primarySoft, textInactive),

                    if (isAdmin || isPrincipal || isTeacher || isStudent || isParent) ...[
                      const SizedBox(height: 12),
                      _buildSectionLabel("INTERACTIONS", textInactive),
                    ],
                    if (isAdmin || isPrincipal || isTeacher || isStudent) _buildAnimatedNavItem(context, _NavItemData(icon: Remix.group_line, label: "community", route: AppUrl.community, totalNotif: notifCount > 0 ? notifCount : null), primaryColor, primarySoft, textInactive),
                    _buildAnimatedNavItem(context, _NavItemData(icon: Remix.stack_overflow_line, label: "forum", route: AppUrl.forum), primaryColor, primarySoft, textInactive),

                    // --- KELOMPOK REPORT (UNTUK ADMIN & KEPALA SEKOLAH) ---
                    // Catatan: User Subscription Report hanya muncul untuk Kepala Sekolah (isPrincipal)
                    if (isAdmin || isPrincipal) ...[
                      const SizedBox(height: 12),
                      _buildSectionLabel("REPORTS & ANALYTICS", textInactive),
                      _buildReportsDropdown(context, primaryColor, textInactive),
                    ],

                    const SizedBox(height: 12),
                    _buildSectionLabel("ADMINISTRATION", textInactive),

                    if (isParent) _buildAnimatedNavItem(context, _NavItemData(icon: Remix.pie_chart_line, label: "daily_attendance_report", route: AppUrl.institutionAttendanceReport), primaryColor, primarySoft, textInactive),
                    if (isStudent) _buildAnimatedNavItem(context, _NavItemData(icon: Remix.pie_chart_line, label: "institution_attendance", route: AppUrl.institutionAttendanceReport), primaryColor, primarySoft, textInactive),
                    if (isStudent && setting.value?.allowStudentViewMark == true) _buildAnimatedNavItem(context, _NavItemData(icon: Remix.award_line, label: "student_mark", route: AppUrl.studentMarksReport), primaryColor, primarySoft, textInactive),

                    if (isAdmin || isPrincipal || isTeacher || isStaff) ...[
                      if (!isStaff) _buildAttendanceDropdown(context, primaryColor, textInactive),
                      _buildManageLeaveDropdown(context, primaryColor, textInactive),
                      if (!isStaff) _buildStudentMarksDropdown(context, primaryColor, textInactive),
                    ],

                    if (!isTeacher && !isStaff) _buildAnimatedNavItem(context, _NavItemData(icon: Remix.bank_card_line, label: "billing_payment", route: AppUrl.billing), primaryColor, primarySoft, textInactive),

                    const SizedBox(height: 12),
                    _buildSectionLabel("SYSTEM", textInactive),
                    if (isAdmin) _buildAdminDropdown(context, primaryColor, textInactive),
                    _buildAnimatedNavItem(context, _NavItemData(icon: Remix.question_line, label: "support", route: AppUrl.support), primaryColor, primarySoft, textInactive),

                    const SizedBox(height: 24),
                  ],
                );
              }),
            ),
          ),

          // AREA STICKY BAWAH (Badge Subscription & Versi Aplikasi)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.05))),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Obx(() => _buildSubscriptionBadge(context, primaryColor, textInactive)),

                Text(
                  _appVersion.isEmpty ? "Loading..." : "App Version $_appVersion",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: textInactive.withOpacity(0.5), fontSize: 10, fontWeight: FontWeight.w400, letterSpacing: 0.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionBadge(BuildContext context, Color primaryColor, Color textInactive) {
    final currentUser = user.value;
    if (currentUser == null) return const SizedBox.shrink();

    final isPremium = currentUser.isPremiumActive;
    final tierName = isPremium ? (currentUser.subscriptionDetails?.packageName ?? 'Premium') : 'Free Plan';

    const Color accentColor = Color(0xFFE56A63);
    final Color activeColor = isPremium ? accentColor : textInactive;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            AppRoutes.pushGlobalScreen(
              child: const UserSubscriptionScreen(),
              type: TransitionType.slideFromBottom,
            );
          },
          borderRadius: BorderRadius.circular(8),
          hoverColor: activeColor.withOpacity(0.04),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(
                  isPremium ? Remix.vip_diamond_line : Remix.shield_user_line,
                  color: activeColor,
                  size: 18,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("plan_and_billing"),
                        style: TextStyle(
                          fontSize: 9,
                          color: textInactive.withOpacity(0.7),
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tierName.toTitleCase(),
                        style: TextStyle(
                          fontSize: 12,
                          color: isPremium ? activeColor : Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Remix.arrow_right_s_line,
                  color: textInactive.withOpacity(0.4),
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
      padding: const EdgeInsets.only(left: 10, bottom: 6, top: 4),
      child: Text(
        text,
        style: TextStyle(
          color: color.withOpacity(0.5),
          fontSize: 9,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildAnimatedNavItem(BuildContext context, _NavItemData item, Color primaryColor, Color primarySoft, Color textInactive) {
    bool isSelected = widget.currentLocation.startsWith(item.route);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _navigate(context, item.route),
          borderRadius: BorderRadius.circular(8),
          hoverColor: primarySoft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? primarySoft : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: isSelected ? Border(left: BorderSide(color: primaryColor, width: 2)) : null,
            ),
            child: Row(
              children: [
                Icon(item.icon, color: isSelected ? primaryColor : textInactive, size: 18),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    AppHelper.translate(item.label).toTitleCase(),
                    style: TextStyle(
                      color: isSelected ? primaryColor : textInactive,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                      fontSize: 13,
                    ),
                  ),
                ),
                if ((item.totalNotif ?? 0) > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.error, borderRadius: BorderRadius.circular(4)),
                    child: Text(
                      (item.totalNotif! > 99) ? '99+' : item.totalNotif.toString(),
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDropdownHeader({required String label, required IconData icon, required bool isExpanded, required VoidCallback onTap, required Color primaryColor, required Color textInactive}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          hoverColor: primaryColor.withOpacity(0.04),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: isExpanded ? primaryColor.withOpacity(0.04) : Colors.transparent),
            child: Row(
              children: [
                Icon(icon, size: 18, color: isExpanded ? primaryColor : textInactive),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    AppHelper.translate(label).toTitleCase(),
                    style: TextStyle(
                      color: isExpanded ? Theme.of(context).colorScheme.onSurface : textInactive,
                      fontWeight: isExpanded ? FontWeight.w600 : FontWeight.w400,
                      fontSize: 12,
                    ),
                  ),
                ),
                Icon(isExpanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line, color: isExpanded ? primaryColor : textInactive, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubMenuItem(BuildContext context, String label, String route, Color primaryColor, Color textInactive) {
    bool isSelected = widget.currentLocation.startsWith(route);
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _navigate(context, route),
          borderRadius: BorderRadius.circular(6),
          hoverColor: primaryColor.withOpacity(0.04),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? primaryColor.withOpacity(0.06) : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              border: isSelected ? Border(left: BorderSide(color: primaryColor.withOpacity(0.5), width: 2)) : null,
            ),
            child: Row(
              children: [
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppHelper.translate(label).toTitleCase(),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                      color: isSelected ? Theme.of(context).colorScheme.onSurface : textInactive,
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

  // --- DROPDOWN REPORT GROUP ---
  // Catatan: User Subscription Report HANYA ditampilkan untuk Kepala Sekolah (isPrincipal), BUKAN Admin
  Widget _buildReportsDropdown(BuildContext context, Color primaryColor, Color textInactive) {
    final role = user.value?.role;
    final isPrincipal = _isPrincipalRole(role);

    return Column(
      children: [
        _buildDropdownHeader(
          label: "report",
          icon: Remix.bar_chart_box_line,
          isExpanded: _isReportsExpanded,
          onTap: () => setState(() => _isReportsExpanded = !_isReportsExpanded),
          primaryColor: primaryColor,
          textInactive: textInactive,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _isReportsExpanded
              ? Container(
                  margin: const EdgeInsets.only(left: 20, bottom: 4),
                  padding: const EdgeInsets.only(left: 8, top: 4, bottom: 2),
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1), width: 1.5)),
                  ),
                  child: Column(
                    children: [
                      _buildSubMenuItem(
                        context,
                        "attendance_report",
                        AppUrl.attendanceReport,
                        primaryColor,
                        textInactive,
                      ),
                      _buildSubMenuItem(
                        context,
                        "learning_activity_report",
                        AppUrl.learningActivityReport,
                        primaryColor,
                        textInactive,
                      ),
                      // Khusus Kepala Sekolah (Bukan Admin) untuk transparansi pembagian fee langganan
                      //if (isPrincipal)
                      _buildSubMenuItem(
                        context,
                        "user_subscription_report",
                        AppUrl.userSubscriptionReport,
                        primaryColor,
                        textInactive,
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildAttendanceDropdown(BuildContext context, Color primaryColor, Color textInactive) {
    final userData = user.value;
    final role = userData?.role;
    final isAdmin = role == 'admin';
    final isPrincipal = _isPrincipalRole(role);
    final isTeacher = role == 'teacher';

    return Column(
      children: [
        _buildDropdownHeader(
          label: "attendance",
          icon: Remix.calendar_line,
          isExpanded: _isAttendanceExpanded,
          onTap: () => setState(() => _isAttendanceExpanded = !_isAttendanceExpanded),
          primaryColor: primaryColor,
          textInactive: textInactive,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _isAttendanceExpanded
              ? Container(
                  margin: const EdgeInsets.only(left: 20, bottom: 4),
                  padding: const EdgeInsets.only(left: 8, top: 4, bottom: 2),
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1), width: 1.5)),
                  ),
                  child: Column(
                    children: [
                      if (isAdmin || isPrincipal || isTeacher)
                        _buildSubMenuItem(
                          context,
                          "institution_attendance",
                          AppUrl.institutionAttendanceReport,
                          primaryColor,
                          textInactive,
                        ),
                      if (isTeacher)
                        _buildSubMenuItem(
                          context,
                          "teacher_attendance",
                          AppUrl.teacherAttendance,
                          primaryColor,
                          textInactive,
                        ),
                      if (isAdmin || isPrincipal)
                        _buildSubMenuItem(
                          context,
                          "manage_teacher_attendance",
                          AppUrl.manageTeacherAttendance,
                          primaryColor,
                          textInactive,
                        ),
                      if (isAdmin || isPrincipal || isTeacher)
                        _buildSubMenuItem(
                          context,
                          "subject_attendance_teacher",
                          AppUrl.subjectAttendanceTeacherReport,
                          primaryColor,
                          textInactive,
                        ),
                      if (isAdmin || isPrincipal || isTeacher)
                        _buildSubMenuItem(
                          context,
                          "subject_attendance_student",
                          AppUrl.subjectAttendanceStudentReport,
                          primaryColor,
                          textInactive,
                        ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildManageLeaveDropdown(BuildContext context, Color primaryColor, Color textInactive) {
    final userData = user.value;
    final role = userData?.role;
    final isAdmin = role == 'admin';
    final isPrincipal = _isPrincipalRole(role);
    final isTeacher = role == 'teacher';

    return Column(
      children: [
        _buildDropdownHeader(label: "manage_leave", icon: Remix.file_paper_2_line, isExpanded: _isManageLeaveExpanded, onTap: () => setState(() => _isManageLeaveExpanded = !_isManageLeaveExpanded), primaryColor: primaryColor, textInactive: textInactive),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _isManageLeaveExpanded
              ? Container(
                  margin: const EdgeInsets.only(left: 20, bottom: 4),
                  padding: const EdgeInsets.only(left: 8, top: 4, bottom: 2),
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1), width: 1.5)),
                  ),
                  child: Column(
                    children: [
                      if (isAdmin || isPrincipal || isTeacher) _buildSubMenuItem(context, "student_permission", AppUrl.studentPermission, primaryColor, textInactive),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildStudentMarksDropdown(BuildContext context, Color primaryColor, Color textInactive) {
    return Column(
      children: [
        _buildDropdownHeader(label: "student_marks", icon: Remix.award_line, isExpanded: _isStudentMarksExpanded, onTap: () => setState(() => _isStudentMarksExpanded = !_isStudentMarksExpanded), primaryColor: primaryColor, textInactive: textInactive),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _isStudentMarksExpanded
              ? Container(
                  margin: const EdgeInsets.only(left: 20, bottom: 4),
                  padding: const EdgeInsets.only(left: 8, top: 4, bottom: 2),
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1), width: 1.5)),
                  ),
                  child: Column(children: [_buildSubMenuItem(context, "student_marks_management", AppUrl.studentMarksManagement, primaryColor, textInactive)]),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildAdminDropdown(BuildContext context, Color primaryColor, Color textInactive) {
    return Column(
      children: [
        _buildDropdownHeader(label: "management", icon: Remix.shield_check_line, isExpanded: _isAdminExpanded, onTap: () => setState(() => _isAdminExpanded = !_isAdminExpanded), primaryColor: primaryColor, textInactive: textInactive),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _isAdminExpanded
              ? Container(
                  margin: const EdgeInsets.only(left: 20, bottom: 4),
                  padding: const EdgeInsets.only(left: 8, top: 4, bottom: 2),
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1), width: 1.5)),
                  ),
                  child: Column(
                    children: [
                      _buildSubMenuItem(context, "master_management", AppUrl.masterManagement, primaryColor, textInactive),
                      _buildSubMenuItem(context, "school_setting", AppUrl.setting, primaryColor, textInactive),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
