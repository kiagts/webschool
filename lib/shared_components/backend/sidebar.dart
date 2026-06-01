import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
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

// --- COLOR PALETTE ---
const Color _primarySoft = Color(0xFFEEF2FF);
const Color _primaryColor = Color(0xFF6366F1);
const Color _textActive = Color(0xFF4338CA);
const Color _textInactive = Color(0xFF64748B);
const Color _iconInactive = Color(0xFF94A3B8);

class Sidebar extends StatelessWidget {
  final String currentLocation;
  final bool insideDrawer;

  Sidebar({super.key, required this.currentLocation, this.insideDrawer = false});

  final SidebarController c = Get.put(SidebarController());
  final Rxn<UserModel> user = Get.find<UserController>().userData;
  final Rxn<InstitutionSettingModel> setting = Get.find<InstitutionSettingController>().schoolSetting;

  @override
  Widget build(BuildContext context) {
    c.syncWithRoute(currentLocation);

    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: insideDrawer ? null : Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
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
            Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: const SidebarHeader(),
            ),
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 24),
              color: Colors.grey.withOpacity(0.1),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Obx(() {
                  final role = user.value?.role;
                  final isAdmin = role == 'admin';
                  final isTeacher = role == 'teacher';
                  final isStudent = role == 'student';
                  final isParent = role == 'parent';
                  final isStaff = role == 'staff'; // --- PENAMBAHAN UNTUK STAFF ---

                  int notifCount = 0;
                  if (Get.isRegistered<LearningCenterController>()) {
                    final lc = Get.find<LearningCenterController>();
                    notifCount = lc.unreadMessages.values.fold(0, (sum, count) => sum + count);
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionLabel("GENERAL"),
                      _buildAnimatedNavItem(
                        context: context,
                        item: _NavItemData(icon: EvaIcons.gridOutline, label: "dashboard", route: AppUrl.dashboard),
                      ),

                      // Asumsi Classroom disembunyikan untuk parent saja, tetapi staff boleh melihat (jika tidak, tambahkan !isStaff)
                      if (isAdmin || isTeacher || isStudent || isParent)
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

                      if (isParent)
                        _buildAnimatedNavItem(
                          context: context,
                          item: _NavItemData(icon: EvaIcons.pieChartOutline, label: "daily_attendance_report", route: AppUrl.institutionAttendanceReport),
                        ),

                      // --- DISEMBUNYIKAN UNTUK STAFF ---
                      if (!isParent && !isStaff) ...[
                        const SizedBox(height: 16),
                        _buildSectionLabel("ACADEMICS"),
                      ],

                      // --- DISEMBUNYIKAN UNTUK STAFF ---
                      if (!isParent && !isStaff)
                        _buildAnimatedNavItem(
                          context: context,
                          item: _NavItemData(icon: EvaIcons.edit2Outline, label: "online_exam", route: AppUrl.onlineExamEvent),
                        ),

                      if (isStudent && setting.value?.allowStudentViewMark == true)
                        _buildAnimatedNavItem(
                          context: context,
                          item: _NavItemData(icon: EvaIcons.awardOutline, label: "student_mark", route: AppUrl.studentMarksReport),
                        ),

                      if (isStudent)
                        _buildAnimatedNavItem(
                          context: context,
                          item: _NavItemData(icon: EvaIcons.pieChartOutline, label: "institution_attendance_report", route: AppUrl.institutionAttendanceReport),
                        ),

                      if (isAdmin || isTeacher) ...[
                        _buildAttendanceDropdown(context),
                        const SizedBox(height: 4),
                        _buildStudentMarksDropdown(context),
                      ],

                      // --- SECTION LEARNING ---
                      if (isAdmin || isTeacher) ...[
                        const SizedBox(height: 16),
                        _buildSectionLabel("LEARNING"),
                        _buildAnimatedNavItem(
                          context: context,
                          item: _NavItemData(icon: EvaIcons.fileTextOutline, label: "study_program", route: AppUrl.studyProgram),
                        ),
                        _buildAnimatedNavItem(
                          context: context,
                          item: _NavItemData(icon: EvaIcons.questionMarkCircleOutline, label: "question_bank", route: AppUrl.questionBank),
                        ),
                      ],

                      const SizedBox(height: 16),
                      _buildSectionLabel("FINANCE & SUPPORT"),

                      // --- DISEMBUNYIKAN UNTUK STAFF & TEACHER ---
                      if (!isTeacher && !isStaff)
                        _buildAnimatedNavItem(
                          context: context,
                          item: _NavItemData(icon: EvaIcons.creditCardOutline, label: "billing_payment", route: AppUrl.billing),
                        ),

                      _buildAnimatedNavItem(
                        context: context,
                        item: _NavItemData(icon: EvaIcons.questionMarkCircleOutline, label: "support", route: AppUrl.support),
                      ),

                      if (isAdmin) ...[
                        const SizedBox(height: 16),
                        _buildSectionLabel("MANAGEMENT"),
                        _buildAdminDropdown(context),
                      ],

                      const SizedBox(height: 40),
                    ],
                  );
                }),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
              ),
              child: Obx(() {
                if (c.appVersion.value.isEmpty) {
                  return const Center(child: SizedBox(height: 12, width: 12, child: CircularProgressIndicator(strokeWidth: 2)));
                }
                return Text(
                  "App Version ${c.appVersion.value}",
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _iconInactive, fontSize: 12, fontWeight: FontWeight.w500, letterSpacing: 0.5),
                );
              }),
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
          color: Color(0xFF94A3B8),
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildAnimatedNavItem({
    required BuildContext context,
    required _NavItemData item,
  }) {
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
                Icon(item.icon, color: isSelected ? _primaryColor : _iconInactive, size: 20),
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
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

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
                        if (isAdmin || isTeacher) _buildSubMenuItem(context, "institution_attendance_report", EvaIcons.pieChartOutline, AppUrl.institutionAttendanceReport),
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

  Widget _buildAdminDropdown(BuildContext context) {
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
                        _buildSubMenuItem(context, "master_management", EvaIcons.gridOutline, AppUrl.masterManagement),
                        _buildSubMenuItem(context, "school_setting", EvaIcons.settingsOutline, AppUrl.setting),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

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
              Icon(icon, size: 20, color: isExpanded ? _primaryColor : _iconInactive),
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
              Icon(isExpanded ? EvaIcons.chevronUp : EvaIcons.chevronDown, color: _iconInactive, size: 20),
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
  var isAdminExpanded = false.obs;
  var isAttendanceExpanded = false.obs;
  var isStudentMarksExpanded = false.obs;
  var appVersion = ''.obs;

  @override
  void onInit() {
    super.onInit();
    syncWithRoute(Get.currentRoute);
    _fetchAppVersion();
  }

  void toggleAdmin() => isAdminExpanded.value = !isAdminExpanded.value;
  void toggleAttendance() => isAttendanceExpanded.value = !isAttendanceExpanded.value;
  void toggleStudentMarks() => isStudentMarksExpanded.value = !isStudentMarksExpanded.value;

  Future<void> _fetchAppVersion() async {
    try {
      PackageInfo packageInfo = await PackageInfo.fromPlatform();
      appVersion.value = "${packageInfo.version} (${packageInfo.buildNumber})";
    } catch (e) {
      appVersion.value = "Unknown"; // Fallback
    }
  }

  void syncWithRoute(String location) {
    if (location.startsWith(AppUrl.teacherAttendance) || location.startsWith(AppUrl.subjectAttendanceTeacherReport) || location.startsWith(AppUrl.subjectAttendanceStudentReport) || location.startsWith(AppUrl.manageTeacherAttendance) || location.startsWith(AppUrl.institutionAttendanceReport)) {
      isAttendanceExpanded.value = true;
    }

    if (location.startsWith(AppUrl.studentMarksManagement)) {
      isStudentMarksExpanded.value = true;
    }

    final adminRoutes = [
      AppUrl.masterManagement,
      AppUrl.setting,
    ];

    if (adminRoutes.any((r) => location.startsWith(r))) {
      isAdminExpanded.value = true;
    }
  }
}
