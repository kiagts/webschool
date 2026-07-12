// admin_dashboard_screen.dart

import 'dart:async'; // Ditambahkan untuk Stream Jam Live
import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:bubble_chart/bubble_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
// NOTE: Please verify the paths below are correct for your project structure
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../../../../../utils/services/app_service.dart';
import '../../../institution_attendance/components/scanner_launcher_bottom_sheet.dart';
import '../../announcement_tile_component.dart';
import 'package:intl/intl.dart';

// Date Picker Import
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

// --- TAMBAHAN IMPORT UNTUK KEAMANAN WAKTU SEKOLAH ---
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

  // Controller pengaturan sekolah untuk mengambil GMT
  final InstitutionSettingController _settingController = Get.find<InstitutionSettingController>();

  // --- QUICK MENU STATE ---
  List<QuickMenuItem> _activeMenuOrder = [];
  bool _isLoadingMenus = true;

  Duration _timeOffset = Duration.zero;

  // Master list of all available menus
  final List<QuickMenuItem> _masterMenuList = [
    QuickMenuItem(id: 'classroom', translationKey: 'classroom', icon: EvaIcons.inboxOutline, color: const Color(0xFF6A82FB), route: AppUrl.classroom),
    QuickMenuItem(id: 'community', translationKey: 'community', icon: EvaIcons.bookOpenOutline, color: const Color(0xFF11998e), route: AppUrl.community),
    QuickMenuItem(id: 'forum', translationKey: 'forum', icon: EvaIcons.messageSquareOutline, color: const Color(0xFFFF9966), route: AppUrl.forum),
    QuickMenuItem(id: 'online_exam', translationKey: 'online_exam', icon: EvaIcons.smartphoneOutline, color: const Color(0xFF8360c3), route: AppUrl.onlineExamEvent),
    QuickMenuItem(id: 'billing_payment', translationKey: 'billing_payment', icon: EvaIcons.creditCardOutline, color: const Color(0xFFFC5C7D), route: AppUrl.billing),
    QuickMenuItem(id: 'support', translationKey: 'support', icon: EvaIcons.questionMarkCircleOutline, color: const Color(0xFF2ebf91), route: AppUrl.support),
    QuickMenuItem(id: 'manage_teacher_attendance', translationKey: 'manage_teacher_attendance', icon: EvaIcons.calendarOutline, color: const Color(0xFFF2994A), route: AppUrl.manageTeacherAttendance),
    QuickMenuItem(id: 'subject_attendance_teacher_report', translationKey: 'subject_attendance_teacher_report', icon: EvaIcons.clipboardOutline, color: const Color(0xFF56CCF2), route: AppUrl.subjectAttendanceTeacherReport),
    QuickMenuItem(id: 'subject_attendance_student_report', translationKey: 'subject_attendance_student_report', icon: EvaIcons.fileTextOutline, color: const Color(0xFF2D9CDB), route: AppUrl.subjectAttendanceStudentReport),
    QuickMenuItem(id: 'student_marks', translationKey: 'student_marks', icon: EvaIcons.awardOutline, color: const Color(0xFF9B51E0), route: AppUrl.studentMarksManagement),
    QuickMenuItem(id: 'master_management', translationKey: 'master_management', icon: EvaIcons.gridOutline, color: const Color(0xFF5B8DEF), route: AppUrl.masterManagement),
    QuickMenuItem(id: 'school_setting', translationKey: 'school_setting', icon: EvaIcons.settingsOutline, color: const Color(0xFF607D8B), route: AppUrl.setting),
  ];

  // ====================================================================
  // GETTER WAKTU ABSOLUT SEKOLAH
  // ====================================================================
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
      // Ambil UTC dari server
      final internetTimeUtc = await AppService.getInternetTime(returnUtc: true);
      if (internetTimeUtc != null) {
        if (mounted) {
          setState(() {
            // Hitung selisih waktu
            _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
          });
        }
      }
    } catch (e) {
      debugPrint("Gagal sync waktu internet di staff dashboard: $e");
    }
  }

  Future<void> _loadMenuOrder() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? savedIds = prefs.getStringList('quick_menu_order');

    if (savedIds != null && savedIds.isNotEmpty) {
      _activeMenuOrder = savedIds.map((id) => _masterMenuList.firstWhere((item) => item.id == id, orElse: () => _masterMenuList.first)).toSet().toList();

      for (var item in _masterMenuList) {
        if (!_activeMenuOrder.any((active) => active.id == item.id)) {
          _activeMenuOrder.add(item);
        }
      }
    } else {
      _activeMenuOrder = List.from(_masterMenuList);
    }

    if (mounted) {
      setState(() {
        _isLoadingMenus = false;
      });
    }
  }

  Future<void> _saveMenuOrder() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String> idsToSave = _activeMenuOrder.map((item) => item.id).toList();
    await prefs.setStringList('quick_menu_order', idsToSave);
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<AdminDashboardController>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).canvasColor : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _mobileBuilder(),
        tabletBuilder: (context, constraints) => _tabletBuilder(),
        desktopBuilder: (context, constraints) => _desktopBuilder(),
      ),
    );
  }

  // --- Layout Builders ---

  Widget _mobileBuilder() {
    return StickyHeader(
      child: CustomScrollView(
        slivers: [
          //const MobileSliverAppbar(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. LIVE CLOCK & SCANNER BUTTON
                  _buildOperationalHeader(context),
                  const SizedBox(height: 24),

                  // 2. TODAY ATTENDANCE OVERVIEW CARD
                  const TodayAttendanceOverviewCard(),
                  const SizedBox(height: 24),

                  _buildSummaryGrid(crossAxisCount: 2),
                  const SizedBox(height: 30),
                  AnnouncementTilePage(),
                  const SizedBox(height: kSpacing),
                  _buildAdminMenuGrid(context),
                  const SizedBox(height: kSpacing),

                  AspectRatio(aspectRatio: 1, child: _buildAdmissionPieChart()),
                  const SizedBox(height: kSpacing),
                  AspectRatio(aspectRatio: 1, child: _buildAttendanceBarChart()),
                  const SizedBox(height: kSpacing),
                  AspectRatio(aspectRatio: 3 / 2, child: _buildMonthlyGrowthChart()),
                  const SizedBox(height: kSpacing),
                  AspectRatio(aspectRatio: 1, child: _buildDailyAttendanceChart()),
                  const SizedBox(height: kSpacing),

                  _buildCalendarSection(),
                  const SafeArea(top: false, child: SizedBox.shrink()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabletBuilder() {
    return Column(
      children: [
        //const MobileAppbar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpacing * 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. LIVE CLOCK & SCANNER BUTTON
                _buildOperationalHeader(context),
                const SizedBox(height: 24),

                // 2. TODAY ATTENDANCE OVERVIEW CARD
                const TodayAttendanceOverviewCard(),
                const SizedBox(height: 24),

                _buildSummaryGrid(crossAxisCount: 4),
                const SizedBox(height: 30),
                AnnouncementTilePage(),
                const SizedBox(height: kSpacing * 2),
                _buildAdminMenuGrid(context),
                const SizedBox(height: kSpacing * 2),

                // Row 1: Pie + Overall Radar
                SizedBox(
                  height: 350,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 3, child: _buildAdmissionPieChart()),
                      const SizedBox(width: kSpacing),
                      Expanded(flex: 4, child: _buildAttendanceBarChart()),
                    ],
                  ),
                ),
                const SizedBox(height: kSpacing * 2),

                // Row 2: Monthly Growth + Daily Stats
                SizedBox(
                  height: 350,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 4, child: _buildMonthlyGrowthChart()),
                      const SizedBox(width: kSpacing),
                      Expanded(flex: 3, child: _buildDailyAttendanceChart()),
                    ],
                  ),
                ),
                const SizedBox(height: kSpacing * 2),

                // Row 3: Calendar + Announcements
                _buildCalendarSection(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _desktopBuilder() {
    return Column(
      children: [
        //const DesktopAppBar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpacing * 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. LIVE CLOCK & SCANNER BUTTON
                _buildOperationalHeader(context),
                const SizedBox(height: 24),

                // 2. TODAY ATTENDANCE OVERVIEW CARD
                const TodayAttendanceOverviewCard(),
                const SizedBox(height: 24),

                _buildSummaryGrid(crossAxisCount: 4),
                const SizedBox(height: 40),
                AnnouncementTilePage(),
                const SizedBox(height: 40),
                _buildAdminMenuGrid(context),
                const SizedBox(height: kSpacing * 2),

                // Row 1: Pie + Overall Radar
                SizedBox(
                  height: 350,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 1, child: _buildAdmissionPieChart()),
                      const SizedBox(width: kSpacing),
                      Expanded(flex: 2, child: _buildAttendanceBarChart()),
                    ],
                  ),
                ),
                const SizedBox(height: kSpacing * 2),

                // Row 2: Monthly Growth + Daily Stats
                SizedBox(
                  height: 350,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 2, child: _buildMonthlyGrowthChart()),
                      const SizedBox(width: kSpacing),
                      Expanded(flex: 1, child: _buildDailyAttendanceChart()),
                    ],
                  ),
                ),
                const SizedBox(height: kSpacing * 2),

                _buildCalendarSection(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ====================================================================
  // --- KOMPONEN: OPERATIONAL HEADER (LIVE CLOCK + SCANNER) ---
  // ====================================================================
  Widget _buildOperationalHeader(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? 20 : 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Theme.of(context).primaryColor, Theme.of(context).primaryColor.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).primaryColor.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ResponsiveBuilder(
        mobileBuilder: (context, constraints) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildLiveClockContent(),
              const SizedBox(height: 20),
              _buildScannerLauncherButton(isExpanded: true),
            ],
          );
        },
        tabletBuilder: (context, constraints) => _buildOperationalHeaderDesktop(),
        desktopBuilder: (context, constraints) => _buildOperationalHeaderDesktop(),
      ),
    );
  }

  Widget _buildOperationalHeaderDesktop() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildLiveClockContent(),
        _buildScannerLauncherButton(isExpanded: false),
      ],
    );
  }

  Widget _buildLiveClockContent() {
    return StreamBuilder(
      stream: Stream.periodic(const Duration(seconds: 1)),
      builder: (context, snapshot) {
        // PENTING: Gunakan Waktu Sekolah, bukan UTC.toLocal()
        final timeNow = _trueSchoolTime;

        final timeString = DateFormat('HH:mm:ss').format(timeNow);
        final dateString = DateFormat('EEEE, dd MMMM yyyy').format(timeNow);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    "WAKTU SISTEM",
                    style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w500, letterSpacing: 1.0),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              timeString,
              style: TextStyle(color: Colors.white, fontSize: ResponsiveBuilder.isDesktop(context) ? 34 : 28, fontWeight: FontWeight.w800, letterSpacing: 2.0, height: 1.0),
            ),
            const SizedBox(height: 6),
            Text(
              dateString,
              style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: ResponsiveBuilder.isDesktop(context) ? 13 : 11, fontWeight: FontWeight.w500, letterSpacing: 0.5),
            ),
          ],
        );
      },
    );
  }

  Widget _buildScannerLauncherButton({required bool isExpanded}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          // Memanggil ScannerLauncher dari bottom sheet file
          ScannerLauncher.showOptions(context);
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: isExpanded ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), // Padding lebih compact
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15), // Efek kaca (Glassmorphism)
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.3), width: 1), // Garis luar putih tipis
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              const Text(
                "Buka Scanner", // Teks dipersingkat agar lebih compact
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  letterSpacing: 0.5,
                ),
              ),
              if (!isExpanded) ...[
                const SizedBox(width: 12),
                const Icon(EvaIcons.arrowIosForwardOutline, color: Colors.white, size: 16),
              ],
            ],
          ),
        ),
      ),
    );
  }
  // ====================================================================

  // --- Quick Menu Components ---

  Widget _buildAdminMenuGrid(BuildContext context) {
    if (_isLoadingMenus) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        bool isDesktop = ResponsiveBuilder.isDesktop(context);
        bool isTablet = ResponsiveBuilder.isTablet(context);
        bool isMobile = ResponsiveBuilder.isMobile(context);

        // 6 Columns for Desktop, 4 for Tablet, 3 for Mobile
        int crossAxisCount = isDesktop ? 6 : (isTablet ? 4 : 3);
        double gridSpacing = isMobile ? 8.0 : 12.0;

        double totalSpacing = gridSpacing * (crossAxisCount - 1);
        double itemWidth = (constraints.maxWidth - totalSpacing) / crossAxisCount;

        // Ensure exactly 11 for Desktop, 7 for Tablet, and 8 for Mobile
        int limit = isDesktop ? 11 : (isTablet ? 7 : 8);

        // Take the top items to leave room for the final "More" button
        List<QuickMenuItem> displayMenus = _activeMenuOrder.take(limit).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('quick_menu').toTitleCase(),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: isMobile ? 10 : 15),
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
                // The "More" Button
                _buildMenuCard(
                  title: AppHelper.translate("more").toTitleCase(),
                  icon: EvaIcons.gridOutline,
                  color: Theme.of(context).iconTheme.color?.withOpacity(0.5) ?? Colors.grey.shade500,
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

  Widget _buildMenuCard({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    double? width,
  }) {
    bool isMobile = ResponsiveBuilder.isMobile(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          padding: EdgeInsets.symmetric(vertical: isMobile ? 12 : 16, horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: color,
                size: isMobile ? 26 : 32,
              ),
              SizedBox(height: isMobile ? 8 : 12),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: isMobile ? 10 : 12,
                  height: 1.2,
                  color: Theme.of(context).textTheme.bodyLarge?.color,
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
      builder: (context) {
        return _MoreMenuSheet(
          menus: _activeMenuOrder,
          onReorder: (oldIndex, newIndex) {
            setState(() {
              if (newIndex > oldIndex) newIndex -= 1;
              final item = _activeMenuOrder.removeAt(oldIndex);
              _activeMenuOrder.insert(newIndex, item);
              _saveMenuOrder(); // Saves to SharedPreferences on drop
            });
          },
          onMenuTap: (route) {
            Navigator.pop(context);
            context.go(route);
          },
        );
      },
    );
  }

  // --- Charts and Grids ---

  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final stats = [
        _StatData(
          AppHelper.translate("students").toTitleCase(),
          controller.totalStudents.value.toString(),
          EvaIcons.people,
          const Color(0xFFD6DFFF),
          const Color(0xFF6A82FB),
        ),
        _StatData(
          AppHelper.translate("teachers").toTitleCase(),
          controller.totalTeachers.value.toString(),
          EvaIcons.person,
          const Color(0xFFC7F0E6),
          const Color(0xFF1CB59C),
        ),
        _StatData(
          AppHelper.translate("classrooms").toTitleCase(),
          controller.totalClassrooms.value.toString(),
          EvaIcons.grid,
          const Color(0xFFFFD6E0),
          const Color(0xFFF05A7E),
        ),
        _StatData(
          AppHelper.translate("subjects").toTitleCase(),
          controller.totalSubjects.value.toString(),
          EvaIcons.book,
          const Color(0xFFFFE8B3),
          const Color(0xFFF59E0B),
        ),
      ];

      return LayoutBuilder(
        builder: (context, constraints) {
          double width = (constraints.maxWidth - (kSpacing * (crossAxisCount - 1))) / crossAxisCount;
          double itemWidth = (width > 120) ? width : constraints.maxWidth;

          return Wrap(
            spacing: kSpacing,
            runSpacing: kSpacing,
            children: stats.map((stat) {
              return Container(
                width: itemWidth,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: stat.backgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: stat.accentColor.withOpacity(0.4),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(stat.icon, color: stat.accentColor, size: 22),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: stat.accentColor.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            AppHelper.translate("active").toTitleCase(),
                            style: TextStyle(color: stat.accentColor, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      stat.value,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: stat.accentColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      stat.title,
                      style: TextStyle(
                        color: stat.accentColor.withOpacity(0.8),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

  Widget _buildAdmissionPieChart() {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate("admission_behaviour").toTitleCase(), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 15),
          Expanded(
            child: Obx(() {
              final data = controller.admissionStatusDistribution;
              if (data.isEmpty) return Center(child: Text(AppHelper.translate("no_data").toTitleCase()));

              return Row(
                children: [
                  Expanded(
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 40,
                        sections: data.entries.map((e) {
                          return PieChartSectionData(
                            color: _getColorForAdmissionStatus(e.key),
                            value: e.value,
                            title: '${e.value.toInt()}',
                            radius: 50,
                            titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: data.entries
                        .map(
                          (e) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                CircleAvatar(backgroundColor: _getColorForAdmissionStatus(e.key), radius: 4),
                                const SizedBox(width: 8),
                                Text("${e.key.toTitleCase()} (${e.value.toInt()})", style: const TextStyle(fontSize: 11)),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceBarChart() {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate("overall_attendance").toTitleCase(), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Obx(() {
                final range = controller.selectedAttendanceRange.value;
                final String label = range == null ? AppHelper.translate("all_time").toTitleCase() : "${DateFormat('d MMM').format(range.start)} - ${DateFormat('d MMM').format(range.end)}";

                return TextButton.icon(
                  onPressed: () => _pickDateRange(context),
                  icon: Icon(EvaIcons.calendarOutline, size: 16, color: Theme.of(context).primaryColor),
                  label: Text(label, style: const TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
                );
              }),
            ],
          ),
          const SizedBox(height: 15),
          Expanded(
            child: Obx(() {
              final data = controller.attendanceOverview;

              if (data.values.every((element) => element == 0)) {
                return Center(child: Text(AppHelper.translate("no_data_for_selected_period")));
              }

              final present = data['Present'] ?? 0.0;
              final absent = data['Absent'] ?? 0.0;
              final sick = data['Sick'] ?? 0.0;
              final permit = data['Permission'] ?? 0.0;

              double maxY = [present, absent, sick, permit].reduce((a, b) => a > b ? a : b) * 1.2;
              if (maxY == 0) maxY = 10;

              return Padding(
                padding: const EdgeInsets.only(top: 10, right: 10),
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY: maxY,
                    barTouchData: BarTouchData(
                      enabled: true,
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (group) => Colors.black87,
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          return BarTooltipItem(
                            rod.toY.toInt().toString(),
                            const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          );
                        },
                      ),
                    ),
                    titlesData: FlTitlesData(
                      show: true,
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 30,
                          getTitlesWidget: (value, meta) {
                            Widget text;
                            switch (value.toInt()) {
                              case 0:
                                text = Text(AppHelper.translate("present").toTitleCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600));
                                break;
                              case 1:
                                text = Text(AppHelper.translate("absent").toTitleCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600));
                                break;
                              case 2:
                                text = Text(AppHelper.translate("sick").toTitleCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600));
                                break;
                              case 3:
                                text = Text(AppHelper.translate("permit").toTitleCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600));
                                break;
                              default:
                                text = const Text('');
                                break;
                            }
                            return SideTitleWidget(meta: meta, child: text);
                          },
                        ),
                      ),
                      leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    ),
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (value) => FlLine(
                        color: Colors.grey.withOpacity(0.15),
                        strokeWidth: 1,
                        dashArray: [5, 5],
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    barGroups: [
                      BarChartGroupData(
                        x: 0,
                        barRods: [BarChartRodData(toY: present, color: Colors.green.withOpacity(0.6), width: 24, borderRadius: BorderRadius.circular(6))],
                      ),
                      BarChartGroupData(
                        x: 1,
                        barRods: [BarChartRodData(toY: absent, color: Colors.red.withOpacity(0.6), width: 24, borderRadius: BorderRadius.circular(6))],
                      ),
                      BarChartGroupData(
                        x: 2,
                        barRods: [BarChartRodData(toY: sick, color: Colors.orange.withOpacity(0.6), width: 24, borderRadius: BorderRadius.circular(6))],
                      ),
                      BarChartGroupData(
                        x: 3,
                        barRods: [BarChartRodData(toY: permit, color: Colors.blue.withOpacity(0.6), width: 24, borderRadius: BorderRadius.circular(6))],
                      ),
                    ],
                  ),
                  swapAnimationDuration: const Duration(milliseconds: 400),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDateRange(BuildContext context) async {
    // Gunakan _trueSchoolTime untuk date picker agar sinkron
    final initialStart = controller.selectedAttendanceRange.value?.start ?? _trueSchoolTime.subtract(const Duration(days: 30));
    final initialEnd = controller.selectedAttendanceRange.value?.end ?? _trueSchoolTime;

    drp.DateRange? pickedRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return Row(
          children: [
            TextButton(
              onPressed: () {
                Navigator.of(context, rootNavigator: true).pop();
              },
              child: Text(AppHelper.translate("close").toTitleCase()),
            ),
            TextButton(
              onPressed: () {
                if (selectedDateRange != null) {
                  controller.updateAttendanceFilter(DateTimeRange(start: selectedDateRange.start, end: selectedDateRange.end));
                }
                Navigator.of(context, rootNavigator: true).pop();
              },
              child: Text(AppHelper.translate("confirm").toTitleCase()),
            ),
          ],
        );
      },
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: drp.DateRange(initialStart, initialEnd),
        onDateRangeChanged: onDateRangeChanged,
        quickDateRanges: !ResponsiveBuilder.isDesktop(context)
            ? []
            : [
                drp.QuickDateRange(dateRange: null, label: AppHelper.translate("all_time_remove_filter")),
                drp.QuickDateRange(
                  label: AppHelper.translate("last_7_days"),
                  dateRange: drp.DateRange(
                    _trueSchoolTime.subtract(const Duration(days: 7)),
                    _trueSchoolTime,
                  ),
                ),
                drp.QuickDateRange(
                  label: AppHelper.translate("last_30_days"),
                  dateRange: drp.DateRange(
                    _trueSchoolTime.subtract(const Duration(days: 30)),
                    _trueSchoolTime,
                  ),
                ),
              ],
        maximumDateRangeLength: 365,
      ),
    );
  }

  Widget _buildMonthlyGrowthChart() {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate("monthly_trend_attendance").toTitleCase(), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 15),
          Expanded(
            child: Obx(() {
              final data = controller.monthlyAttendanceTrend;
              if (data.isEmpty || data.values.every((map) => map.values.every((count) => count == 0))) {
                return Center(child: Text(AppHelper.translate("no_data").toTitleCase()));
              }

              double maxTotalY = 0;
              List<BarChartGroupData> barGroups = [];

              for (int month = 1; month <= 12; month++) {
                double present = (data[month]?['Present'] ?? 0).toDouble();
                double absent = (data[month]?['Absent'] ?? 0).toDouble();
                double sick = (data[month]?['Sick'] ?? 0).toDouble();
                double permit = (data[month]?['Permission'] ?? 0).toDouble();

                double total = present + absent + sick + permit;
                if (total > maxTotalY) maxTotalY = total;

                List<BarChartRodStackItem> stackItems = [];
                double currentY = 0;

                if (present > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + present, Colors.green.withOpacity(0.6)));
                  currentY += present;
                }
                if (absent > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + absent, Colors.red.withOpacity(0.6)));
                  currentY += absent;
                }
                if (sick > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + sick, Colors.orange.withOpacity(0.6)));
                  currentY += sick;
                }
                if (permit > 0) {
                  stackItems.add(BarChartRodStackItem(currentY, currentY + permit, Colors.blue.withOpacity(0.6)));
                  currentY += permit;
                }

                barGroups.add(
                  BarChartGroupData(
                    x: month,
                    barRods: [
                      BarChartRodData(
                        toY: total,
                        width: 16,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        rodStackItems: stackItems,
                      ),
                    ],
                  ),
                );
              }

              double finalMaxY = maxTotalY == 0 ? 10 : maxTotalY * 1.2;

              return BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: finalMaxY,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (group) => Colors.black87,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        int month = group.x.toInt();

                        int present = (data[month]?['Present'] ?? 0).toInt();
                        int absent = (data[month]?['Absent'] ?? 0).toInt();
                        int sick = (data[month]?['Sick'] ?? 0).toInt();
                        int permit = (data[month]?['Permission'] ?? 0).toInt();

                        List<TextSpan> breakdown = [];
                        if (present > 0) {
                          breakdown.add(
                            TextSpan(
                              text: '\n${AppHelper.translate("present").toTitleCase()}: $present',
                              style: const TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.normal),
                            ),
                          );
                        }
                        if (absent > 0) {
                          breakdown.add(
                            TextSpan(
                              text: '\n${AppHelper.translate("absent").toTitleCase()}: $absent',
                              style: const TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.normal),
                            ),
                          );
                        }
                        if (sick > 0) {
                          breakdown.add(
                            TextSpan(
                              text: '\n${AppHelper.translate("sick").toTitleCase()}: $sick',
                              style: const TextStyle(color: Colors.orangeAccent, fontSize: 11, fontWeight: FontWeight.normal),
                            ),
                          );
                        }
                        if (permit > 0) {
                          breakdown.add(
                            TextSpan(
                              text: '\n${AppHelper.translate("permit").toTitleCase()}: $permit',
                              style: const TextStyle(color: Colors.lightBlueAccent, fontSize: 11, fontWeight: FontWeight.normal),
                            ),
                          );
                        }

                        return BarTooltipItem(
                          '${AppHelper.translate("total").toTitleCase()}: ${rod.toY.toInt()}',
                          const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                          children: breakdown,
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 30,
                        getTitlesWidget: (value, meta) {
                          const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                          if (value >= 1 && value <= 12) {
                            return SideTitleWidget(
                              meta: meta,
                              child: Text(months[value.toInt() - 1], style: const TextStyle(fontSize: 10, color: Colors.grey)),
                            );
                          }
                          return Container();
                        },
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) {
                          if (value == 0 || value == finalMaxY) return const SizedBox.shrink();
                          return SideTitleWidget(
                            meta: meta,
                            child: Text(
                              value.toInt().toString(),
                              style: const TextStyle(fontSize: 10, color: Colors.grey),
                            ),
                          );
                        },
                      ),
                    ),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: Colors.grey.withOpacity(0.15),
                      strokeWidth: 1,
                      dashArray: [5, 5],
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: barGroups,
                ),
                swapAnimationDuration: const Duration(milliseconds: 400),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyAttendanceChart() {
    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: _cardDecoration(context),
      child: Obx(() {
        final selectedDate = controller.selectedAttendanceDate.value;
        final dateString = DateFormat('dd/MM/yyyy').format(selectedDate);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(AppHelper.translate("daily_present").toTitleCase(), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                TextButton.icon(
                  icon: const Icon(EvaIcons.calendarOutline, size: 16),
                  label: Text(
                    dateString,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () => _pickDate(context),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Text(
                '${AppHelper.translate("attendance_for")} $dateString (${AppHelper.translate("bubble_size_indicates_present_percentage")})',
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ),
            const SizedBox(height: 15),
            Expanded(
              child: _buildDailyChartContent(selectedDate),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedAttendanceDate.value,
      firstDate: DateTime(2000),
      lastDate: _trueSchoolTime, // Batasi hingga tanggal sekolah saat ini
    );
    if (picked != null) {
      controller.updateSelectedDate(picked);
    }
  }

  Widget _buildDailyChartContent(DateTime selectedDate) {
    final data = controller.dailyAttendanceClassroomData;

    if (data.isEmpty) {
      final now = _trueSchoolTime;
      final isToday = selectedDate.day == now.day && selectedDate.month == now.month && selectedDate.year == now.year;
      return Center(child: Text(isToday ? AppHelper.translate("no_data_found_today") : AppHelper.translate("no_data_found_on_this_date")));
    }

    final List<BubbleNode> leafNodes = data.map((classroomData) {
      final className = classroomData['className'] as String;
      final goodThreshold = 85;
      final warningThreshold = 70;
      final presentPercentage = double.tryParse(classroomData['presentPercentage'].toString()) ?? 0.0;

      Color baseColor = Colors.redAccent.withOpacity(0.8);
      if (presentPercentage >= goodThreshold) {
        baseColor = Colors.green.withOpacity(0.7);
      } else if (presentPercentage >= warningThreshold) {
        baseColor = Colors.orange.withOpacity(0.8);
      }

      return BubbleNode.leaf(
        value: presentPercentage < 10 ? 10 : presentPercentage,
        options: BubbleOptions(
          color: baseColor.withOpacity(0.15),
          border: Border.all(color: baseColor, width: 1.5),
          child: FittedBox(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  className,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: baseColor.withOpacity(0.9),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                Text(
                  '${presentPercentage.toStringAsFixed(0)}%',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: baseColor.withOpacity(0.9),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }).toList();

    final BubbleNode rootNode = BubbleNode.node(
      padding: 10,
      children: leafNodes,
      options: BubbleOptions(color: Colors.transparent),
    );

    return BubbleChartLayout(
      children: [rootNode],
      duration: const Duration(milliseconds: 400),
    );
  }

  Widget _buildCalendarSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate("academic_calendar").toTitleCase(), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Icon(EvaIcons.calendarOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          CalendarComponent(),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).cardColor.withOpacity(0.5),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1),
    );
  }

  Color _getColorForAdmissionStatus(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return const Color(0xFF2ebf91).withOpacity(0.7);
      case 'graduated':
        return const Color(0xFF8360c3).withOpacity(0.7);
      case 'terminated':
        return const Color(0xFFFF5E62).withOpacity(0.7);
      case 'inactive':
        return Colors.grey.withOpacity(0.6);
      default:
        return Colors.blue.withOpacity(0.7);
    }
  }
}

class _StatData {
  final String title;
  final String value;
  final IconData icon;
  final Color backgroundColor;
  final Color accentColor;

  _StatData(this.title, this.value, this.icon, this.backgroundColor, this.accentColor);
}

// --- MENU DATA MODEL ---
class QuickMenuItem {
  final String id;
  final String translationKey;
  final IconData icon;
  final Color color;
  final String route;

  QuickMenuItem({
    required this.id,
    required this.translationKey,
    required this.icon,
    required this.color,
    required this.route,
  });
}

// --- BOTTOM SHEET WIDGET ---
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
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    bool isTablet = ResponsiveBuilder.isTablet(context);

    int limit = isDesktop ? 11 : (isTablet ? 7 : 8);

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate("all_menus").toTitleCase(), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              TextButton.icon(
                onPressed: () {
                  setState(() => isEditing = !isEditing);
                },
                icon: Icon(isEditing ? EvaIcons.checkmark : EvaIcons.editOutline),
                label: Text(isEditing ? AppHelper.translate("done").toTitleCase() : AppHelper.translate("edit").toTitleCase()),
                style: TextButton.styleFrom(
                  foregroundColor: isEditing ? Colors.green : Theme.of(context).primaryColor,
                ),
              ),
            ],
          ),
          if (isEditing)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                AppHelper.translate("drag_items_to_rearrange", args: [limit.toString()]),
                style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color, fontSize: 12),
              ),
            ),
          Divider(color: Theme.of(context).dividerColor, thickness: 0.5, height: 24),
          Expanded(
            child: isEditing ? _buildReorderableList(limit) : _buildAllGrid(),
          ),
        ],
      ),
    );
  }

  Widget _buildAllGrid() {
    bool isMobile = ResponsiveBuilder.isMobile(context);

    return GridView.builder(
      padding: const EdgeInsets.only(top: 10),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isMobile ? 4 : 5,
        crossAxisSpacing: 8,
        mainAxisSpacing: 16,
        childAspectRatio: isMobile ? 1 : 1,
      ),
      itemCount: localMenus.length,
      itemBuilder: (context, index) {
        final item = localMenus[index];
        return InkWell(
          hoverColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: () => widget.onMenuTap(item.route),
          borderRadius: BorderRadius.circular(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Icon(item.icon, color: item.color, size: isMobile ? 26 : 30),
              const SizedBox(height: 8),
              Text(
                AppHelper.translate(item.translationKey).toTitleCase(),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: isMobile ? 10 : 11, height: 1.2),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReorderableList(int limit) {
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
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
        final isInQuickMenu = index < limit;

        return Container(
          key: ValueKey(item.id),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5), width: 0.5)),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: item.color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(item.icon, color: item.color, size: 20),
            ),
            title: Text(AppHelper.translate(item.translationKey).toTitleCase(), style: const TextStyle(fontSize: 13)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isInQuickMenu)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Colors.green.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      AppHelper.translate("visible").toTitleCase(),
                      style: const TextStyle(color: Colors.green, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                const SizedBox(width: 15),

                ReorderableDragStartListener(
                  index: index,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Icon(EvaIcons.menu, color: Theme.of(context).iconTheme.color?.withOpacity(0.4) ?? Colors.grey),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
