import 'dart:async';

import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:intl/intl.dart';

import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../../../../utils/services/app_service.dart';
import '../../../institution_attendance/components/scanner_launcher_bottom_sheet.dart';
import '../../announcement_tile_component.dart';
import '../../polling_tile_component.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';

import '../components/today_attendance_overview_card.dart';
import '../controllers/admin_dashboard_controller.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final controller = Get.put(AdminDashboardController());
  final InstitutionSettingController _settingController = Get.find<InstitutionSettingController>();

  List<QuickMenuItem> _activeMenuOrder = [];
  bool _isLoadingMenus = true;
  Duration _timeOffset = Duration.zero;

  final List<QuickMenuItem> _masterMenuList = [
    QuickMenuItem(id: 'classroom', translationKey: 'classroom', icon: Remix.inbox_line, color: const Color(0xFF6C91F2), route: AppUrl.classroom),
    QuickMenuItem(id: 'community', translationKey: 'community', icon: Remix.book_open_line, color: const Color(0xFF51C790), route: AppUrl.community),
    QuickMenuItem(id: 'forum', translationKey: 'forum', icon: Remix.message_2_line, color: const Color(0xFFFF7E84), route: AppUrl.forum),
    QuickMenuItem(id: 'online_exam', translationKey: 'online_exam', icon: Remix.smartphone_line, color: const Color(0xFFA17AF2), route: AppUrl.onlineExamEvent),
    QuickMenuItem(id: 'billing_payment', translationKey: 'billing_payment', icon: Remix.bank_card_line, color: const Color(0xFFF282B9), route: AppUrl.billing),
    QuickMenuItem(id: 'support', translationKey: 'support', icon: Remix.question_line, color: const Color(0xFF38B2AC), route: AppUrl.support),
    QuickMenuItem(id: 'manage_teacher_attendance', translationKey: 'manage_teacher_attendance', icon: Remix.calendar_event_line, color: const Color(0xFFF9AC53), route: AppUrl.manageTeacherAttendance),
    QuickMenuItem(id: 'subject_attendance_teacher_report', translationKey: 'subject_attendance_teacher_report', icon: Remix.clipboard_line, color: const Color(0xFF4A90E2), route: AppUrl.subjectAttendanceTeacherReport),
    QuickMenuItem(id: 'subject_attendance_student_report', translationKey: 'subject_attendance_student_report', icon: Remix.file_text_line, color: const Color(0xFFE2A45C), route: AppUrl.subjectAttendanceStudentReport),
    QuickMenuItem(id: 'student_marks', translationKey: 'student_marks', icon: Remix.award_line, color: const Color(0xFF788896), route: AppUrl.studentMarksManagement),
    QuickMenuItem(id: 'master_management', translationKey: 'master_management', icon: Remix.grid_line, color: const Color(0xFF5B8DEF), route: AppUrl.masterManagement),
    QuickMenuItem(id: 'school_setting', translationKey: 'school_setting', icon: Remix.settings_3_line, color: const Color(0xFF90A4AE), route: AppUrl.setting),
  ];

  DateTime get _trueSchoolTime {
    final trueNowUtc = DateTime.now().toUtc().add(_timeOffset);
    final int schoolGmtOffset = _settingController.schoolSetting.value?.gmtOffset ?? 7;
    final shifted = trueNowUtc.add(Duration(hours: schoolGmtOffset));
    return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour, shifted.minute, shifted.second);
  }

  @override
  void initState() {
    super.initState();
    _loadMenuOrder();
    _syncTimeOffset();
  }

  Future<void> _syncTimeOffset() async {
    try {
      final internetTimeUtc = await AppService.getInternetTime(returnUtc: true);
      if (internetTimeUtc != null && mounted) {
        setState(() => _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc()));
      }
    } catch (e) {
      debugPrint("Gagal sync waktu: $e");
    }
  }

  Future<void> _loadMenuOrder() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? savedIds = prefs.getStringList('quick_menu_order');

    if (savedIds != null && savedIds.isNotEmpty) {
      _activeMenuOrder = savedIds.map((id) => _masterMenuList.firstWhere((item) => item.id == id, orElse: () => _masterMenuList.first)).toSet().toList();
      for (var item in _masterMenuList) {
        if (!_activeMenuOrder.any((active) => active.id == item.id)) _activeMenuOrder.add(item);
      }
    } else {
      _activeMenuOrder = List.from(_masterMenuList);
    }
    if (mounted) setState(() => _isLoadingMenus = false);
  }

  Future<void> _saveMenuOrder() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('quick_menu_order', _activeMenuOrder.map((item) => item.id).toList());
  }

  @override
  void dispose() {
    Get.delete<AdminDashboardController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: isDesktop ? Border.all(color: theme.dividerColor.withOpacity(0.04), width: 1.0) : null,
          boxShadow: !isDesktop ? [BoxShadow(color: theme.shadowColor.withOpacity(0.015), blurRadius: 15, offset: const Offset(0, -2))] : null,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: ResponsiveBuilder(
            mobileBuilder: (context, constraints) => _mobileBuilder(),
            tabletBuilder: (context, constraints) => _tabletBuilder(),
            desktopBuilder: (context, constraints) => _desktopBuilder(),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("dashboard_overview"),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          AppHelper.translate("monitor_institution_activities"),
          style: TextStyle(fontSize: 12, color: theme.disabledColor, height: 1.4),
        ),
      ],
    );
  }

  // --- LAYOUT BUILDERS ---

  Widget _mobileBuilder() {
    return StickyHeader(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(aspectRatio: 2 / 1, child: _buildOperationalHeader(context)),
                  const SizedBox(height: 16),
                  const TodayAttendanceOverviewCard(),
                  const SizedBox(height: 20),

                  _buildSummaryGrid(crossAxisCount: 2),
                  const SizedBox(height: 24),

                  // Announcements & Pollings
                  const AnnouncementTilePage(),
                  const SizedBox(height: 12),
                  const PollingTileComponent(),

                  const SizedBox(height: 24),
                  _buildAdminMenuGrid(context),
                  const SizedBox(height: 24),

                  AspectRatio(aspectRatio: 1.2, child: _buildDemographicsChart()),
                  const SizedBox(height: 16),
                  AspectRatio(aspectRatio: 1.2, child: _buildAdmissionPieChart()),
                  const SizedBox(height: 16),
                  AspectRatio(aspectRatio: 1.2, child: _buildDailyAttendanceChart()),
                  const SizedBox(height: 16),
                  AspectRatio(aspectRatio: 1.2, child: _buildAttendanceBarChart()),
                  const SizedBox(height: 16),
                  AspectRatio(aspectRatio: 1.2, child: _buildMonthlyGrowthChart()),
                  const SizedBox(height: 16),

                  _buildCalendarSection(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabletBuilder() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _buildOperationalHeader(context)),
                const SizedBox(width: 16),
                const Expanded(flex: 5, child: TodayAttendanceOverviewCard()),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildSummaryGrid(crossAxisCount: 4),
          const SizedBox(height: 24),

          // Announcements & Pollings
          const AnnouncementTilePage(),
          const SizedBox(height: 12),
          const PollingTileComponent(),

          const SizedBox(height: 24),
          _buildAdminMenuGrid(context),
          const SizedBox(height: 20),

          SizedBox(
            height: 300,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 2, child: _buildDemographicsChart()),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: _buildAdmissionPieChart()),
              ],
            ),
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 300,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _buildAttendanceBarChart()),
                const SizedBox(width: 16),
                Expanded(flex: 4, child: _buildDailyAttendanceChart()),
              ],
            ),
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 300,
            child: _buildMonthlyGrowthChart(),
          ),
          const SizedBox(height: 16),

          _buildCalendarSection(),
        ],
      ),
    );
  }

  Widget _desktopBuilder() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle(context),
          const SizedBox(height: 24),

          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _buildOperationalHeader(context)),
                const SizedBox(width: 16),
                const Expanded(flex: 6, child: TodayAttendanceOverviewCard()),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _buildSummaryGrid(crossAxisCount: 4),
          const SizedBox(height: 24),

          // Announcements & Pollings
          const AnnouncementTilePage(),
          const SizedBox(height: 12),
          const PollingTileComponent(),

          const SizedBox(height: 24),
          _buildAdminMenuGrid(context),
          const SizedBox(height: 24),

          SizedBox(
            height: 320,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 2, child: _buildDemographicsChart()),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: _buildAdmissionPieChart()),
                const SizedBox(width: 16),
                Expanded(flex: 4, child: _buildDailyAttendanceChart()),
              ],
            ),
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 320,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _buildAttendanceBarChart()),
                const SizedBox(width: 16),
                Expanded(flex: 5, child: _buildMonthlyGrowthChart()),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildCalendarSection(),
        ],
      ),
    );
  }

  // --- OPERATIONAL HEADER ---
  Widget _buildOperationalHeader(BuildContext context) {
    final theme = Theme.of(context);

    final timeNow = _trueSchoolTime;
    final dayString = DateFormat('EEEE', 'en_US').format(timeNow);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        image: DecorationImage(image: AssetImage("assets/images/raster/${dayString.toLowerCase()}.png"), fit: BoxFit.cover),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF6C91F2).withOpacity(0.12), width: 1.0),
        boxShadow: [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 16, offset: const Offset(0, 4))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: _buildLiveClockContent(context)),
          _buildScannerLauncherButton(context),
        ],
      ),
    );
  }

  Widget _buildLiveClockContent(BuildContext context) {
    return StreamBuilder(
      stream: Stream.periodic(const Duration(seconds: 1)),
      builder: (context, snapshot) {
        final timeNow = _trueSchoolTime;
        final dateString = DateFormat('dd MMMM yyyy').format(timeNow);
        final timeString = DateFormat('HH:mm:ss').format(timeNow);
        final dayString = DateFormat('EEEE', 'en_US').format(timeNow);

        final softAccent = const Color(0xFF6C91F2);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: softAccent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.time_line, color: softAccent, size: 10),
                  const SizedBox(width: 4),
                  Text(
                    AppHelper.translate("system_time_label"),
                    style: TextStyle(color: softAccent, fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              dateString,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: ResponsiveBuilder.isDesktop(context) ? 26 : 22, fontWeight: FontWeight.w600, letterSpacing: -0.5, height: 1.1),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              "$dayString • $timeString",
              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12, fontWeight: FontWeight.w400, letterSpacing: 0.2),
            ),
          ],
        );
      },
    );
  }

  Widget _buildScannerLauncherButton(BuildContext context) {
    final softAccent = const Color(0xFF6C91F2);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => ScannerLauncher.showOptions(context),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: softAccent.withOpacity(0.1),
            border: Border.all(color: softAccent.withOpacity(0.3), width: 1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Remix.qr_scan_2_line, color: softAccent, size: 14),
              const SizedBox(width: 6),
              Text(
                AppHelper.translate("open_attendance"),
                style: TextStyle(color: softAccent, fontWeight: FontWeight.w500, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- QUICK MENU ---
  Widget _buildAdminMenuGrid(BuildContext context) {
    if (_isLoadingMenus) return const Center(child: LoadingAnimationWidget());

    return LayoutBuilder(
      builder: (context, constraints) {
        bool isDesktop = ResponsiveBuilder.isDesktop(context);
        bool isTablet = ResponsiveBuilder.isTablet(context);

        int crossAxisCount = isDesktop ? 5 : (isTablet ? 3 : 2);
        double gridSpacing = 12.0;
        double itemWidth = (constraints.maxWidth - (gridSpacing * (crossAxisCount - 1))) / crossAxisCount;
        int limit = isDesktop ? 9 : (isTablet ? 8 : 7);

        List<QuickMenuItem> displayMenus = _activeMenuOrder.take(limit).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate("quick_menu"),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: gridSpacing,
              runSpacing: gridSpacing,
              children: [
                ...displayMenus.map(
                  (item) => _buildMenuCard(
                    title: AppHelper.translate(item.translationKey).toTitleCase(),
                    icon: item.icon,
                    color: item.color,
                    width: itemWidth,
                    onTap: () => context.go(item.route),
                  ),
                ),
                _buildMenuCard(
                  title: AppHelper.translate("more").toTitleCase(),
                  icon: Remix.function_line,
                  color: Theme.of(context).disabledColor,
                  width: itemWidth,
                  onTap: () => _showMoreMenuBottomSheet(context),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildMenuCard({required String title, required IconData icon, required Color color, required VoidCallback onTap, double? width}) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.15), width: 1.0),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [BoxShadow(color: color.withOpacity(0.2), blurRadius: 4, offset: const Offset(0, 2))],
                ),
                child: Icon(icon, color: color, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11, color: theme.colorScheme.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMoreMenuBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => _MoreMenuSheet(
        menus: _activeMenuOrder,
        onReorder: (oldIndex, newIndex) {
          setState(() {
            if (newIndex > oldIndex) newIndex -= 1;
            final item = _activeMenuOrder.removeAt(oldIndex);
            _activeMenuOrder.insert(newIndex, item);
            _saveMenuOrder();
          });
        },
        onMenuTap: (route) {
          Navigator.pop(context);
          context.go(route);
        },
      ),
    );
  }

  // --- STATS GRIDS ---
  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final stats = [
        _StatData("Total Students", controller.totalStudents.value.toString(), Remix.user_3_line, const Color(0xFF6C91F2)),
        _StatData("Total Teachers", controller.totalTeachers.value.toString(), Remix.presentation_line, const Color(0xFF51C790)),
        _StatData("Total Classrooms", controller.totalClassrooms.value.toString(), Remix.building_4_line, const Color(0xFFFF7E84)),
        _StatData("Total Subjects", controller.totalSubjects.value.toString(), Remix.book_read_line, const Color(0xFFA17AF2)),
      ];

      return LayoutBuilder(
        builder: (context, constraints) {
          double totalSpacing = ResponsiveBuilder.isMobile(context) ? 10 : 16 * (crossAxisCount - 1);
          double width = (constraints.maxWidth - totalSpacing) / crossAxisCount;

          return Wrap(
            spacing: ResponsiveBuilder.isMobile(context) ? 10 : 16,
            runSpacing: ResponsiveBuilder.isMobile(context) ? 10 : 16,
            children: stats.map((stat) {
              return Container(
                width: width,
                padding: EdgeInsets.all(ResponsiveBuilder.isMobile(context) ? 10 : 16),
                decoration: _cardDecoration(context),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: ResponsiveBuilder.isMobile(context) ? 36 : 42,
                      height: ResponsiveBuilder.isMobile(context) ? 36 : 42,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: stat.color.withOpacity(0.12)),
                      child: Icon(stat.icon, color: stat.color, size: 18),
                    ),
                    SizedBox(width: ResponsiveBuilder.isMobile(context) ? 10 : 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            stat.title,
                            style: TextStyle(color: Theme.of(context).disabledColor, fontSize: ResponsiveBuilder.isMobile(context) ? 9 : 11, fontWeight: FontWeight.w400),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            stat.value,
                            style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          );
        },
      );
    });
  }

  // --- CHART 1: STUDENT DEMOGRAPHICS ---
  Widget _buildDemographicsChart() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate("student_demographics"),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Obx(() {
              final data = controller.studentDemographics;
              if (data.isEmpty) return Center(child: Text(AppHelper.translate("no_data")));

              double total = data.values.fold(0, (sum, item) => sum + item);

              return Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        PieChart(
                          PieChartData(
                            sectionsSpace: 4,
                            centerSpaceRadius: 40,
                            sections: data.entries.map((e) {
                              Color color;
                              if (e.key == 'male') {
                                color = const Color(0xFF6C91F2);
                              } else if (e.key == 'female') {
                                color = const Color(0xFFFF7E84);
                              } else {
                                color = const Color(0xFF90A4AE);
                              }
                              return PieChartSectionData(color: color, value: e.value, radius: 20, showTitle: false);
                            }).toList(),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              total.toInt().toString(),
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
                            ),
                            Text(AppHelper.translate("student_id"), style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: data.entries
                          .where((e) => e.value > 0)
                          .map(
                            (e) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Icon(Icons.circle, size: 8, color: e.key == 'male' ? const Color(0xFF6C91F2) : (e.key == 'female' ? const Color(0xFFFF7E84) : const Color(0xFF90A4AE))),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      e.key == 'unspecified' ? 'Belum diset' : e.key.toTitleCase(),
                                      style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w400),
                                    ),
                                  ),
                                  Text(
                                    "${e.value.toInt()}",
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  // --- CHART 2: ADMISSION BEHAVIOUR ---
  Widget _buildAdmissionPieChart() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate("admission_behaviour"),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Obx(() {
              final data = controller.admissionStatusDistribution;
              if (data.isEmpty) return Center(child: Text(AppHelper.translate("no_data")));
              return Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 35,
                        sections: data.entries.map((e) {
                          return PieChartSectionData(
                            color: _getColorForAdmissionStatus(e.key),
                            value: e.value,
                            title: '',
                            radius: 28,
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: data.entries
                          .map(
                            (e) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Icon(Icons.circle, size: 8, color: _getColorForAdmissionStatus(e.key)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      e.key.toTitleCase(),
                                      style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w400),
                                    ),
                                  ),
                                  Text(
                                    "${e.value.toInt()}",
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  // --- CHART 3: DAILY PRESENT BY CLASS ---
  Widget _buildDailyAttendanceChart() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("daily_present_by_class"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              Obx(() {
                final softAccent = const Color(0xFF6C91F2);
                return InkWell(
                  onTap: () => _pickDate(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: softAccent.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                    child: Text(
                      DateFormat('dd MMM yyyy').format(controller.selectedAttendanceDate.value),
                      style: TextStyle(fontSize: 10, color: softAccent, fontWeight: FontWeight.w500),
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(child: Obx(() => _buildDailyChartContent(controller.selectedAttendanceDate.value))),
        ],
      ),
    );
  }

  Widget _buildDailyChartContent(DateTime selectedDate) {
    final data = controller.dailyAttendanceClassroomData;
    if (data.isEmpty) {
      return Center(
        child: Text(
          AppHelper.translate("no_data"),
          style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11, fontWeight: FontWeight.w300),
        ),
      );
    }

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: 100,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (group) => Theme.of(context).colorScheme.onSurface,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final className = data[group.x.toInt()]['className'];
              return BarTooltipItem('$className\n${rod.toY.toInt()}% Present', TextStyle(color: Theme.of(context).colorScheme.surface, fontWeight: FontWeight.w500, fontSize: 10));
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              getTitlesWidget: (value, meta) {
                if (value.toInt() >= 0 && value.toInt() < data.length) {
                  final classCode = data[value.toInt()]['classCode'] as String;
                  final displayText = classCode.isNotEmpty ? classCode : data[value.toInt()]['className'] as String;
                  return SideTitleWidget(
                    meta: meta,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6.0),
                      child: Text(
                        displayText,
                        style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w400),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  );
                }
                return const SizedBox();
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                meta: meta,
                child: Text('${value.toInt()}%', style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor)),
              ),
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (value) => FlLine(color: Theme.of(context).dividerColor.withOpacity(0.08), strokeWidth: 0.5, dashArray: [4, 4]),
        ),
        borderData: FlBorderData(show: false),
        barGroups: data.asMap().entries.map((entry) {
          final index = entry.key;
          final classroomData = entry.value;
          final presentPercentage = double.tryParse(classroomData['presentPercentage'].toString()) ?? 0.0;
          Color baseColor = presentPercentage >= 85 ? const Color(0xFF51C790) : (presentPercentage >= 70 ? const Color(0xFFF9AC53) : const Color(0xFFFF7E84));

          return BarChartGroupData(
            x: index,
            barRods: [BarChartRodData(toY: presentPercentage, color: baseColor, width: 12, borderRadius: BorderRadius.circular(4))],
          );
        }).toList(),
      ),
    );
  }

  // --- CHART 4: OVERALL ATTENDANCE ---
  Widget _buildAttendanceBarChart() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("monthly_accumulation"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              Obx(() {
                final month = controller.selectedAttendanceMonth.value;
                final label = DateFormat('MMMM yyyy').format(month);
                final softAccent = const Color(0xFF6C91F2);
                return InkWell(
                  onTap: () => _pickMonth(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: softAccent.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                    child: Row(
                      children: [
                        Icon(Remix.calendar_2_line, size: 12, color: softAccent),
                        const SizedBox(width: 4),
                        Text(
                          label,
                          style: TextStyle(fontSize: 10, color: softAccent, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: Obx(() {
              final data = controller.attendanceOverview;
              final present = data['present'] ?? 0.0;
              final lateCount = data['late'] ?? 0.0;
              final absent = data['absent'] ?? 0.0;
              final sick = data['sick'] ?? 0.0;
              final permit = data['permission'] ?? 0.0;
              double maxY = [present, lateCount, absent, sick, permit].reduce((a, b) => a > b ? a : b) * 1.2;

              return BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxY == 0 ? 10 : maxY,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(getTooltipColor: (group) => Theme.of(context).colorScheme.onSurface),
                  ),
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (value, meta) {
                          final titles = ["Present", "Late", "Absent", "Sick", "Permit"];
                          return SideTitleWidget(
                            meta: meta,
                            child: Text(
                              titles[value.toInt()],
                              style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w400),
                            ),
                          );
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, m) => SideTitleWidget(
                          meta: m,
                          child: Text(v.toInt().toString(), style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor)),
                        ),
                      ),
                    ),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => FlLine(color: Theme.of(context).dividerColor.withOpacity(0.08), strokeWidth: 0.5, dashArray: [4, 4]),
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    _buildCleanBar(0, present, const Color(0xFF51C790)),
                    _buildCleanBar(1, lateCount, const Color(0xFFF9AC53)),
                    _buildCleanBar(2, absent, const Color(0xFFFF7E84)),
                    _buildCleanBar(3, sick, const Color(0xFFE2A45C)),
                    _buildCleanBar(4, permit, const Color(0xFF6C91F2)),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  BarChartGroupData _buildCleanBar(int x, double y, Color color) {
    return BarChartGroupData(
      x: x,
      barRods: [BarChartRodData(toY: y, color: color, width: 14, borderRadius: BorderRadius.circular(4))],
    );
  }

  // --- CHART 5: DAILY ATTENDANCE STACK ---
  Widget _buildMonthlyGrowthChart() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("daily_attendance_stack"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              Obx(() {
                final month = controller.selectedAttendanceMonth.value;
                final label = DateFormat('MMMM yyyy').format(month);
                final softAccent = const Color(0xFF6C91F2);
                return InkWell(
                  onTap: () => _pickMonth(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: softAccent.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                    child: Row(
                      children: [
                        Icon(Remix.calendar_2_line, size: 12, color: softAccent),
                        const SizedBox(width: 4),
                        Text(
                          label,
                          style: TextStyle(fontSize: 10, color: softAccent, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: Obx(() {
              final data = controller.monthlyAttendanceTrend;
              final selectedMonth = controller.selectedAttendanceMonth.value;
              final daysInMonth = DateTime(selectedMonth.year, selectedMonth.month + 1, 0).day;

              List<BarChartGroupData> barGroups = [];
              double maxTotal = 0;

              for (int i = 1; i <= daysInMonth; i++) {
                final dayData = data[i] ?? {};
                final present = dayData['present'] ?? 0.0;
                final lateCount = dayData['late'] ?? 0.0;
                final absent = dayData['absent'] ?? 0.0;
                final sick = dayData['sick'] ?? 0.0;
                final permit = dayData['permission'] ?? 0.0;

                final total = present + lateCount + absent + sick + permit;
                if (total > maxTotal) maxTotal = total;

                double currentY = 0;
                List<BarChartRodStackItem> stackItems = [];
                if (present > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + present, const Color(0xFF51C790)));
                  currentY += present;
                }
                if (lateCount > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + lateCount, const Color(0xFFF9AC53)));
                  currentY += lateCount;
                }
                if (absent > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + absent, const Color(0xFFFF7E84)));
                  currentY += absent;
                }
                if (sick > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + sick, const Color(0xFFE2A45C)));
                  currentY += sick;
                }
                if (permit > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + permit, const Color(0xFF6C91F2)));
                  currentY += permit;
                }

                barGroups.add(
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: total,
                        width: ResponsiveBuilder.isDesktop(context) ? 10 : 6,
                        borderRadius: BorderRadius.circular(2),
                        rodStackItems: stackItems,
                        color: Colors.transparent,
                      ),
                    ],
                  ),
                );
              }

              return BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxTotal == 0 ? 10 : maxTotal * 1.2,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (group) => Theme.of(context).colorScheme.onSurface,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final day = group.x.toInt();
                        final dayData = data[day] ?? {};
                        final dateStr = DateFormat('dd MMM yyyy').format(DateTime(selectedMonth.year, selectedMonth.month, day));

                        return BarTooltipItem(
                          '$dateStr\nTotal: ${rod.toY.toInt()}\n'
                          'Present: ${dayData['present']?.toInt() ?? 0}\n'
                          'Late: ${dayData['late']?.toInt() ?? 0}\n'
                          'Absent: ${dayData['absent']?.toInt() ?? 0}\n'
                          'Sick: ${dayData['sick']?.toInt() ?? 0}\n'
                          'Permit: ${dayData['permission']?.toInt() ?? 0}',
                          TextStyle(color: Theme.of(context).colorScheme.surface, fontWeight: FontWeight.w400, fontSize: 10, height: 1.4),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (value, meta) {
                          int day = value.toInt();
                          if (day == 1 || day == daysInMonth || day % 5 == 0) {
                            return SideTitleWidget(
                              meta: meta,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 6.0),
                                child: Text(
                                  day.toString(),
                                  style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w400),
                                ),
                              ),
                            );
                          }
                          return const SizedBox();
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, m) => SideTitleWidget(
                          meta: m,
                          child: Text(v.toInt().toString(), style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor)),
                        ),
                      ),
                    ),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => FlLine(color: Theme.of(context).dividerColor.withOpacity(0.08), strokeWidth: 0.5, dashArray: [4, 4]),
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: barGroups,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // --- CALENDAR WIDGET ---
  Widget _buildCalendarSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("academic_calendar"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              const Icon(Remix.calendar_2_line, color: Color(0xFF6C91F2), size: 14),
            ],
          ),
          const SizedBox(height: 16),
          CalendarComponent(),
        ],
      ),
    );
  }

  // --- HELPER DATES ---
  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(context: context, initialDate: controller.selectedAttendanceDate.value, firstDate: DateTime(2000), lastDate: _trueSchoolTime);
    if (picked != null) controller.updateSelectedDate(picked);
  }

  Future<void> _pickMonth(BuildContext context) async {
    final DateTime? picked = await showDialog<DateTime>(
      context: context,
      builder: (context) => _MonthYearPickerDialog(initialDate: controller.selectedAttendanceMonth.value),
    );
    if (picked != null) controller.updateAttendanceMonth(picked);
  }

  // --- STYLING HELPERS ---
  BoxDecoration _cardDecoration(BuildContext context) {
    final theme = Theme.of(context);
    return BoxDecoration(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: theme.dividerColor.withOpacity(0.1), width: 1.0),
      boxShadow: [BoxShadow(color: theme.shadowColor.withOpacity(0.015), blurRadius: 12, offset: const Offset(0, 4))],
    );
  }

  Color _getColorForAdmissionStatus(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return const Color(0xFF6C91F2);
      case 'graduated':
        return const Color(0xFF51C790);
      case 'terminated':
        return const Color(0xFFFF7E84);
      case 'inactive':
        return const Color(0xFF90A4AE);
      default:
        return const Color(0xFFF9AC53);
    }
  }
}

// --- MODELS ---
class _StatData {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  _StatData(this.title, this.value, this.icon, this.color);
}

class QuickMenuItem {
  final String id;
  final String translationKey;
  final IconData icon;
  final Color color;
  final String route;
  QuickMenuItem({required this.id, required this.translationKey, required this.icon, required this.color, required this.route});
}

// --- CUSTOM MONTH PICKER DIALOG ---
class _MonthYearPickerDialog extends StatefulWidget {
  final DateTime initialDate;
  const _MonthYearPickerDialog({required this.initialDate});

  @override
  State<_MonthYearPickerDialog> createState() => _MonthYearPickerDialogState();
}

class _MonthYearPickerDialogState extends State<_MonthYearPickerDialog> {
  late int _selectedYear;

  @override
  void initState() {
    super.initState();
    _selectedYear = widget.initialDate.year;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: theme.cardColor,
      child: Container(
        width: 300,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: Icon(Remix.arrow_left_s_line, color: theme.colorScheme.onSurface),
                  onPressed: () => setState(() => _selectedYear--),
                ),
                Text(
                  _selectedYear.toString(),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
                ),
                IconButton(
                  icon: Icon(Remix.arrow_right_s_line, color: theme.colorScheme.onSurface),
                  onPressed: () => setState(() => _selectedYear++),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 2,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: 12,
              itemBuilder: (context, index) {
                final isSelected = widget.initialDate.year == _selectedYear && widget.initialDate.month == index + 1;
                final softAccent = const Color(0xFF6C91F2);

                return InkWell(
                  onTap: () => Navigator.pop(context, DateTime(_selectedYear, index + 1, 1)),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected ? softAccent : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: isSelected ? softAccent : theme.dividerColor.withOpacity(0.1)),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      months[index],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                        color: isSelected ? Colors.white : theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// --- BOTTOM SHEET MENU REORDER ---
class _MoreMenuSheet extends StatefulWidget {
  final List<QuickMenuItem> menus;
  final Function(int, int) onReorder;
  final Function(String) onMenuTap;
  const _MoreMenuSheet({required this.menus, required this.onReorder, required this.onMenuTap});
  @override
  State<_MoreMenuSheet> createState() => _MoreMenuSheetState();
}

class _MoreMenuSheetState extends State<_MoreMenuSheet> {
  bool isEditing = false;
  late List<QuickMenuItem> localMenus;

  @override
  void initState() {
    super.initState();
    localMenus = List.from(widget.menus);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("all_menus"),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
              ),
              TextButton.icon(
                onPressed: () => setState(() => isEditing = !isEditing),
                icon: Icon(isEditing ? Remix.check_line : Remix.edit_line, size: 14),
                label: Text(isEditing ? "Done" : "Edit", style: const TextStyle(fontWeight: FontWeight.w500)),
                style: TextButton.styleFrom(foregroundColor: isEditing ? Colors.green : const Color(0xFF6C91F2)),
              ),
            ],
          ),
          const Divider(height: 30, thickness: 0.5),
          Expanded(child: isEditing ? _buildReorderableList() : _buildAllGrid()),
        ],
      ),
    );
  }

  Widget _buildAllGrid() {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 2.5),
      itemCount: localMenus.length,
      itemBuilder: (context, index) {
        final item = localMenus[index];
        return InkWell(
          onTap: () => widget.onMenuTap(item.route),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: item.color.withOpacity(0.06),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: item.color.withOpacity(0.12)),
            ),
            child: Row(
              children: [
                Icon(item.icon, color: item.color, size: 14),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppHelper.translate(item.translationKey).toTitleCase(),
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReorderableList() {
    return ReorderableListView.builder(
      itemCount: localMenus.length,
      onReorder: (oldIndex, newIndex) {
        setState(() {
          if (newIndex > oldIndex) newIndex -= 1;
          final item = localMenus.removeAt(oldIndex);
          localMenus.insert(newIndex, item);
        });
        widget.onReorder(oldIndex, newIndex);
      },
      itemBuilder: (context, index) {
        final item = localMenus[index];
        return ListTile(
          key: ValueKey(item.id),
          leading: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: item.color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
            child: Icon(item.icon, color: item.color, size: 14),
          ),
          title: Text(
            AppHelper.translate(item.translationKey).toTitleCase(),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
          ),
          trailing: const Icon(Remix.draggable, color: Colors.grey, size: 18),
        );
      },
    );
  }
}
