import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_controller.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'sidebar_header.dart';

// --- DATA MODEL ---
class _NavItemData {
  final IconData icon;
  final String label;
  final String route;
  final int? totalNotif;

  _NavItemData({
    required this.icon,
    required this.label,
    required this.route,
    this.totalNotif,
  });
}

// --- COLOR PALETTE (Modern Soft Theme) ---
const Color _primarySoft = Color(0xFFEEF2FF); // Soft Indigo Background
const Color _primaryColor = Color(0xFF6366F1); // Modern Indigo
const Color _textActive = Color(0xFF4338CA); // Darker Indigo for text
const Color _textInactive = Color(0xFF64748B); // Slate Gray
const Color _iconInactive = Color(0xFF94A3B8); // Light Slate Gray

// --- SIDEBAR WIDGET ---
class Sidebar extends StatelessWidget {
  final String currentLocation;
  final bool insideDrawer;

  Sidebar({super.key, required this.currentLocation, this.insideDrawer = false});

  final SidebarController c = Get.put(SidebarController());
  final Rxn<UserModel> user = Get.find<UserController>().userData;
  final Rxn<InstitutionSettingModel> setting = Get.find<InstitutionSettingController>().schoolSetting;

  @override
  Widget build(BuildContext context) {
    // Sync active dropdown states on build based purely on the route
    c.syncWithRoute(currentLocation);

    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: insideDrawer ? null : Border.all(color: Colors.grey.withOpacity(0.08)),
        borderRadius: BorderRadius.circular(kBorderRadius),
        boxShadow: insideDrawer
            ? []
            : [
                BoxShadow(
                  color: Colors.blueGrey.withOpacity(0.04),
                  blurRadius: 24,
                  offset: const Offset(4, 0),
                ),
              ],
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Header Area
            Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: const SidebarHeader(),
            ),

            // Soft Divider
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 24),
              color: Colors.grey.withOpacity(0.1),
            ),
            const SizedBox(height: 16),

            // Scrollable Menu
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Obx(() {
                  final role = user.value?.role;
                  final isAdmin = role == 'admin';
                  final isTeacher = role == 'teacher';
                  final isStudent = role == 'student';
                  final isParent = role == 'parent';

                  // --- COUNT LOGIC (Learning Center) ---
                  int notifCount = 0;
                  if (Get.isRegistered<LearningCenterController>()) {
                    final lc = Get.find<LearningCenterController>();
                    notifCount = lc.unreadMessages.values.fold(0, (sum, count) => sum + count);
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // --- GENERAL SECTION ---
                      _buildSectionLabel("GENERAL"),
                      _buildAnimatedNavItem(
                        context: context,
                        item: _NavItemData(icon: EvaIcons.gridOutline, label: "dashboard", route: AppUrl.dashboard),
                      ),
                      _buildAnimatedNavItem(
                        context: context,
                        item: _NavItemData(icon: EvaIcons.inboxOutline, label: "classroom", route: AppUrl.classroom),
                      ),

                      if (isAdmin || isTeacher || isStudent)
                        _buildAnimatedNavItem(
                          context: context,
                          item: _NavItemData(
                            icon: EvaIcons.bookOpenOutline,
                            label: "community",
                            route: AppUrl.community,
                            totalNotif: notifCount > 0 ? notifCount : null,
                          ),
                        ),

                      _buildAnimatedNavItem(
                        context: context,
                        item: _NavItemData(icon: EvaIcons.messageSquareOutline, label: "forum", route: AppUrl.forum),
                      ),

                      // --- ACADEMIC SECTION ---
                      if (!isParent) ...[
                        const SizedBox(height: 16),
                        _buildSectionLabel("ACADEMICS"),
                      ],

                      if (!isParent)
                        _buildAnimatedNavItem(
                          context: context,
                          item: _NavItemData(icon: EvaIcons.edit2Outline, label: "online_exam", route: AppUrl.onlineExamEvent),
                        ),

                      if (isStudent && setting.value?.allowStudentViewMark == true)
                        _buildAnimatedNavItem(
                          context: context,
                          item: _NavItemData(icon: EvaIcons.awardOutline, label: "student_mark", route: AppUrl.studentMarksReport),
                        ),
                      if (isAdmin || isTeacher) ...[
                        _buildAttendanceDropdown(context),
                        const SizedBox(height: 4),
                        _buildStudentMarksDropdown(context),
                      ],

                      // --- FINANCE & SUPPORT SECTION ---
                      const SizedBox(height: 16),
                      _buildSectionLabel("FINANCE & SUPPORT"),

                      if (!isTeacher)
                        _buildAnimatedNavItem(
                          context: context,
                          item: _NavItemData(icon: EvaIcons.creditCardOutline, label: "billing_payment", route: AppUrl.billing),
                        ),

                      _buildAnimatedNavItem(
                        context: context,
                        item: _NavItemData(icon: EvaIcons.questionMarkCircleOutline, label: "support", route: AppUrl.support),
                      ),

                      // --- MANAGEMENT SECTION ---
                      if (isAdmin || isTeacher) ...[
                        const SizedBox(height: 16),
                        _buildSectionLabel("MANAGEMENT"),
                        _buildAdminDropdown(context, isAdmin, isTeacher),
                      ],

                      const SizedBox(height: 40),
                    ],
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigate(BuildContext context, String route) {
    if (insideDrawer) {
      Get.find<GlobalController>().toggleDrawer();
    }
    context.go(route);
  }

  Widget _buildSectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, bottom: 8, top: 8),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF94A3B8), // Soft slate
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  // --- Animated Nav Item ---
  Widget _buildAnimatedNavItem({
    required BuildContext context,
    required _NavItemData item,
  }) {
    // Pure route-based selection logic. No index needed.
    bool isSelected = currentLocation.startsWith(item.route);

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _navigate(context, item.route),
          borderRadius: BorderRadius.circular(12),
          hoverColor: _primarySoft.withOpacity(0.5),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected ? _primarySoft : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  item.icon,
                  color: isSelected ? _primaryColor : _iconInactive,
                  size: 20,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    AppHelper.translate(item.label).toTitleCase(),
                    style: TextStyle(
                      color: isSelected ? _textActive : _textInactive,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ),
                if ((item.totalNotif ?? 0) > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.error.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      (item.totalNotif! > 99) ? '99+' : item.totalNotif.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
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

  // --- Attendance Dropdown ---
  Widget _buildAttendanceDropdown(BuildContext context) {
    final userData = user.value;
    final isAdmin = userData?.role == 'admin';
    final isTeacher = userData?.role == 'teacher';
    final canManage = userData?.canManageTeacherAttendance ?? false;

    return Column(
      children: [
        _buildDropdownHeader(
          label: "attendance",
          icon: EvaIcons.calendarOutline,
          isExpanded: c.isAttendanceExpanded.value,
          onTap: c.toggleAttendance,
        ),
        Obx(
          () => AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            child: c.isAttendanceExpanded.value
                ? Container(
                    margin: const EdgeInsets.only(top: 4, left: 24),
                    padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
                    decoration: BoxDecoration(
                      border: Border(left: BorderSide(color: Colors.grey.shade200, width: 2)),
                    ),
                    child: Column(
                      children: [
                        if (isAdmin || (isTeacher && canManage)) _buildSubMenuItem(context, "manage_teacher_attendance", EvaIcons.peopleOutline, AppUrl.manageTeacherAttendance),
                        if (isTeacher) _buildSubMenuItem(context, "teacher_attendance", EvaIcons.personDoneOutline, AppUrl.teacherAttendance),
                        if (isAdmin || isTeacher) _buildSubMenuItem(context, "subject_attendance_teacher_report", EvaIcons.bookOutline, AppUrl.subjectAttendanceTeacherReport),
                        if (isAdmin || isTeacher) _buildSubMenuItem(context, "subject_attendance_student_report", EvaIcons.fileTextOutline, AppUrl.subjectAttendanceStudentReport),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  // --- Student Marks Dropdown ---
  Widget _buildStudentMarksDropdown(BuildContext context) {
    final userData = user.value;
    final isAdmin = userData?.role == 'admin';
    final isTeacher = userData?.role == 'teacher';

    return Column(
      children: [
        _buildDropdownHeader(
          label: "student_marks",
          icon: EvaIcons.awardOutline,
          isExpanded: c.isStudentMarksExpanded.value,
          onTap: c.toggleStudentMarks,
        ),
        Obx(
          () => AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            child: c.isStudentMarksExpanded.value
                ? Container(
                    margin: const EdgeInsets.only(top: 4, left: 24),
                    padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
                    decoration: BoxDecoration(
                      border: Border(left: BorderSide(color: Colors.grey.shade200, width: 2)),
                    ),
                    child: Column(
                      children: [
                        if (isAdmin || isTeacher) _buildSubMenuItem(context, "student_marks_management", EvaIcons.fileTextOutline, AppUrl.studentMarksManagement),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  // --- Admin Dropdown ---
  Widget _buildAdminDropdown(BuildContext context, bool isAdmin, bool isTeacher) {
    return Column(
      children: [
        _buildDropdownHeader(
          label: "management",
          icon: EvaIcons.shieldOutline,
          isExpanded: c.isAdminExpanded.value,
          onTap: c.toggleAdmin,
        ),
        Obx(
          () => AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            child: c.isAdminExpanded.value
                ? Container(
                    margin: const EdgeInsets.only(top: 4, left: 24),
                    padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
                    decoration: BoxDecoration(
                      border: Border(left: BorderSide(color: Colors.grey.shade200, width: 2)),
                    ),
                    child: Column(
                      children: [
                        _buildSubMenuItem(context, "learning_management", EvaIcons.archiveOutline, AppUrl.learningManagement),
                        if (isAdmin) ...[
                          _buildSubMenuItem(context, "online_exam_management", EvaIcons.monitorOutline, AppUrl.onlineExamManagement),
                          _buildSubMenuItem(context, "academy_management", EvaIcons.briefcaseOutline, AppUrl.academyManagement),
                          _buildSubMenuItem(context, "content_management", EvaIcons.layersOutline, AppUrl.contentManagement),
                          _buildSubMenuItem(context, "finance_management", EvaIcons.creditCardOutline, AppUrl.financeManagement),
                          _buildSubMenuItem(context, "fronted_management", EvaIcons.browserOutline, AppUrl.frontedSetting),
                          _buildSubMenuItem(context, "school_setting", EvaIcons.settingsOutline, AppUrl.setting),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  // --- Reusable Dropdown Header ---
  Widget _buildDropdownHeader({
    required String label,
    required IconData icon,
    required bool isExpanded,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isExpanded ? _primarySoft.withOpacity(0.5) : Colors.transparent,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: isExpanded ? _primaryColor : _iconInactive,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  AppHelper.translate(label).toTitleCase(),
                  style: TextStyle(
                    color: isExpanded ? _textActive : _textInactive,
                    fontWeight: isExpanded ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ),
              Icon(
                isExpanded ? EvaIcons.chevronUp : EvaIcons.chevronDown,
                color: _iconInactive,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubMenuItem(BuildContext context, String label, IconData icon, String route) {
    bool isSelected = currentLocation.startsWith(route);

    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _navigate(context, route),
          borderRadius: BorderRadius.circular(8),
          hoverColor: _primarySoft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? _primarySoft : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(icon, size: 16, color: isSelected ? _primaryColor : _iconInactive),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    AppHelper.translate(label).toTitleCase(),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: isSelected ? _textActive : _textInactive,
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

// --- CONTROLLER ---
class SidebarController extends GetxController {
  // We completely removed 'selectedIndex' because route matching is safer for dynamic lists!
  var isAdminExpanded = false.obs;
  var isAttendanceExpanded = false.obs;
  var isStudentMarksExpanded = false.obs;

  @override
  void onInit() {
    super.onInit();
    syncWithRoute(Get.currentRoute);
  }

  void toggleAdmin() => isAdminExpanded.value = !isAdminExpanded.value;
  void toggleAttendance() => isAttendanceExpanded.value = !isAttendanceExpanded.value;
  void toggleStudentMarks() => isStudentMarksExpanded.value = !isStudentMarksExpanded.value;

  // This function now ONLY handles expanding dropdown categories based on the current URL.
  void syncWithRoute(String location) {
    if (location.startsWith(AppUrl.teacherAttendance) || location.startsWith(AppUrl.subjectAttendanceTeacherReport) || location.startsWith(AppUrl.subjectAttendanceStudentReport) || location.startsWith(AppUrl.manageTeacherAttendance)) {
      isAttendanceExpanded.value = true;
    }

    if (location.startsWith(AppUrl.studentMarksManagement)) {
      isStudentMarksExpanded.value = true;
    }

    final adminRoutes = [
      AppUrl.learningManagement,
      AppUrl.onlineExamManagement,
      AppUrl.academyManagement,
      AppUrl.contentManagement,
      AppUrl.financeManagement,
      AppUrl.frontedSetting,
      AppUrl.setting,
    ];

    if (adminRoutes.any((r) => location.startsWith(r))) {
      isAdminExpanded.value = true;
    }
  }
}
