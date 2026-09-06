// student_dashboard_screen.dart

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../../../../utils/services/app_service.dart';
import '../../announcement_tile_component.dart';

import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../../institution_attendance/views/student_qr_scanner_screen.dart';

// --- IMPORT KOMPONEN CARD BARU ---
import '../../polling_tile_component.dart';
import '../components/student_today_attendance_card.dart';

import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import '../controllers/student_dashboard_controller.dart';

import 'package:skulhub/models/activity/activity.dart';

// --- TAMBAHAN IMPORT UNTUK KEAMANAN WAKTU SEKOLAH ---
import 'package:skulhub/controller/institution_setting_controller.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  final controller = Get.put(StudentDashboardController());
  final InstitutionSettingController _settingController = Get.find<InstitutionSettingController>();

  List<QuickMenuItem> _activeMenuOrder = [];
  bool _isLoadingMenus = true;
  Duration _timeOffset = Duration.zero;

  DateTime get _trueSchoolTime {
    final trueNowUtc = DateTime.now().toUtc().add(_timeOffset);
    final int schoolGmtOffset = _settingController.schoolSetting.value?.gmtOffset ?? 7;
    final shifted = trueNowUtc.add(Duration(hours: schoolGmtOffset));
    return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour, shifted.minute, shifted.second);
  }

  final List<QuickMenuItem> _masterMenuList = [
    QuickMenuItem(id: 'classroom', translationKey: 'classroom', icon: EvaIcons.inbox, color: const Color(0xFF6C91F2), route: AppUrl.classroom),
    QuickMenuItem(id: 'community', translationKey: 'community', icon: EvaIcons.bookOpen, color: const Color(0xFF51C790), route: AppUrl.community),
    QuickMenuItem(id: 'forum', translationKey: 'forum', icon: EvaIcons.messageSquare, color: const Color(0xFFFF7E84), route: AppUrl.forum),
    QuickMenuItem(id: 'online_exam', translationKey: 'online_exam', icon: EvaIcons.smartphone, color: const Color(0xFFA17AF2), route: AppUrl.onlineExamEvent),
    QuickMenuItem(id: 'billing_payment', translationKey: 'billing_payment', icon: EvaIcons.creditCard, color: const Color(0xFFF282B9), route: AppUrl.billing),
    QuickMenuItem(id: 'support', translationKey: 'support', icon: EvaIcons.questionMarkCircle, color: const Color(0xFF38B2AC), route: AppUrl.support),
  ];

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
      debugPrint("Gagal sync waktu internet di dashboard: $e");
    }
  }

  Future<void> _loadMenuOrder() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? savedIds = prefs.getStringList('student_quick_menu_order');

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
    await prefs.setStringList('student_quick_menu_order', _activeMenuOrder.map((item) => item.id).toList());
  }

  @override
  void dispose() {
    Get.delete<StudentDashboardController>();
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
          AppHelper.translate("student_dashboard"),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          AppHelper.translate("manage_academic_activities"),
          style: TextStyle(fontSize: 12, color: theme.disabledColor, height: 1.4),
        ),
      ],
    );
  }

  // --- Layout Builders ---

  Widget _mobileBuilder() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(aspectRatio: 2 / 1, child: _buildOperationalHeader(context)),
          const SizedBox(height: 16),
          const StudentTodayAttendanceCard(),
          const SizedBox(height: 20),
          _buildSummaryGrid(crossAxisCount: 2),
          const SizedBox(height: 24),
          AnnouncementTilePage(),
          const SizedBox(height: 12),
          const PollingTileComponent(),
          const SizedBox(height: 24),
          _buildQuickMenuGrid(context),
          const SizedBox(height: 24),
          SizedBox(height: 230, child: _buildActiveActivitiesSection()),
          const SizedBox(height: 16),
          SizedBox(height: 400, child: _buildTimelineSection()),
          const SizedBox(height: 16),
          AspectRatio(aspectRatio: 1.3, child: _buildPerformanceSection()),
          const SizedBox(height: 16),
          AspectRatio(aspectRatio: 4 / 3, child: _buildAttendanceSection()),
          const SizedBox(height: 16),
          _buildCalendarSection(),
          const SafeArea(top: false, child: SizedBox.shrink()),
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
                const Expanded(flex: 5, child: StudentTodayAttendanceCard()),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildSummaryGrid(crossAxisCount: 4),
          const SizedBox(height: 24),
          AnnouncementTilePage(),
          const SizedBox(height: 12),
          const PollingTileComponent(),
          const SizedBox(height: 24),
          _buildQuickMenuGrid(context),
          const SizedBox(height: 20),
          SizedBox(height: 250, child: _buildActiveActivitiesSection()),
          const SizedBox(height: 20),
          SizedBox(
            height: 350,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 1, child: _buildAttendanceSection()),
                const SizedBox(width: 16),
                Expanded(flex: 1, child: _buildPerformanceSection()),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 1, child: SizedBox(height: 530, child: _buildTimelineSection())),
              const SizedBox(width: 16),
              Expanded(flex: 1, child: _buildCalendarSection()),
            ],
          ),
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
                const Expanded(flex: 6, child: StudentTodayAttendanceCard()),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _buildSummaryGrid(crossAxisCount: 4),
          const SizedBox(height: 24),
          AnnouncementTilePage(),
          const SizedBox(height: 12),
          const PollingTileComponent(),
          const SizedBox(height: 24),
          _buildQuickMenuGrid(context),
          const SizedBox(height: 24),
          SizedBox(height: 250, child: _buildActiveActivitiesSection()),
          const SizedBox(height: 16),
          SizedBox(
            height: 350,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 2, child: _buildAttendanceSection()),
                const SizedBox(width: 16),
                Expanded(flex: 1, child: _buildPerformanceSection()),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 4, child: SizedBox(height: 530, child: _buildTimelineSection())),
              const SizedBox(width: 16),
              Expanded(flex: 3, child: _buildCalendarSection()),
            ],
          ),
        ],
      ),
    );
  }

  // --- OPERATIONAL HEADER ---
  Widget _buildOperationalHeader(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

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
                  Icon(EvaIcons.clockOutline, color: softAccent, size: 10),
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
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: ResponsiveBuilder.isDesktop(context) ? 26 : 22, fontWeight: FontWeight.w500, letterSpacing: -0.5, height: 1.1),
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
        onTap: () => AppRoutes.pushGlobalScreen(child: const StudentQrScannerScreen()),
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
              Icon(Icons.qr_code_scanner_rounded, color: softAccent, size: 14),
              const SizedBox(width: 6),
              Text(
                AppHelper.translate("scan_qr_attendance"),
                style: TextStyle(color: softAccent, fontWeight: FontWeight.w500, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Quick Menu Components ---

  Widget _buildQuickMenuGrid(BuildContext context) {
    if (_isLoadingMenus) return const Center(child: LoadingAnimationWidget());

    return LayoutBuilder(
      builder: (context, constraints) {
        bool isDesktop = ResponsiveBuilder.isDesktop(context);
        bool isTablet = ResponsiveBuilder.isTablet(context);

        int crossAxisCount = isDesktop ? 5 : (isTablet ? 3 : 2);
        double gridSpacing = 12.0;
        double itemWidth = (constraints.maxWidth - (gridSpacing * (crossAxisCount - 1))) / crossAxisCount;
        int limit = isDesktop ? 9 : (isTablet ? 5 : 5);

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
                  icon: EvaIcons.gridOutline,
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
      useRootNavigator: true,
      isScrollControlled: true,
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
              _saveMenuOrder();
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

  // --- STATS GRIDS ---
  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final selectedDate = controller.selectedDate.value;
      final dayName = DateFormat('EEE', 'en_US').format(selectedDate);

      final stats = [
        _StatData("Classes ($dayName)", controller.totalClassesSelectedDay.value.toString(), EvaIcons.bellOutline, const Color(0xFF6C91F2)),
        _StatData("Left Today", controller.pendingClassesSelectedDay.value.toString(), EvaIcons.clockOutline, const Color(0xFF51C790)),
        _StatData("Pending Tasks", controller.pendingTasks.value.toString(), EvaIcons.edit2Outline, const Color(0xFFFF7E84)),
        _StatData("Pending Quizzes", controller.pendingQuizzes.value.toString(), EvaIcons.questionMarkCircleOutline, const Color(0xFFA17AF2)),
      ];

      return LayoutBuilder(
        builder: (context, constraints) {
          double totalSpacing = ResponsiveBuilder.isMobile(context) ? 10 : 16 * (crossAxisCount - 1);
          double width = (constraints.maxWidth - totalSpacing) / crossAxisCount;
          double itemWidth = (width > 120) ? width : constraints.maxWidth;

          return Wrap(
            spacing: ResponsiveBuilder.isMobile(context) ? 10 : 16,
            runSpacing: ResponsiveBuilder.isMobile(context) ? 10 : 16,
            children: stats.map((stat) {
              return Container(
                width: itemWidth,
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

  // --- SECTIONS ---

  Widget _buildPerformanceSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("performance_overview"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              Icon(EvaIcons.barChart2Outline, color: Theme.of(context).primaryColor, size: 16),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Obx(() {
              final metrics = controller.performanceMetrics;
              final attendance = metrics['Attendance'] ?? 0.0;
              final quiz = metrics['Quiz'] ?? 0.0;
              final task = metrics['Task'] ?? 0.0;
              final double overallScore = (attendance + quiz + task) / 3;

              return Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 100,
                          width: 100,
                          child: Stack(
                            children: [
                              Center(child: SizedBox(height: 100, width: 100, child: LoadingAnimationWidget())),
                              Center(
                                child: SizedBox(
                                  height: 100,
                                  width: 100,
                                  child: CircularProgressIndicator(value: overallScore / 100, strokeWidth: 8, strokeCap: StrokeCap.round, color: _getScoreColor(overallScore)),
                                ),
                              ),
                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      overallScore.toStringAsFixed(0),
                                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: _getScoreColor(overallScore)),
                                    ),
                                    Text(AppHelper.translate("avg"), style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: _getScoreColor(overallScore).withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            _getScoreLabel(overallScore),
                            style: TextStyle(color: _getScoreColor(overallScore), fontWeight: FontWeight.w600, fontSize: 10),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildMetricRow("Attendance", attendance, EvaIcons.personOutline, const Color(0xFF6C91F2)),
                        const SizedBox(height: 12),
                        _buildMetricRow("Quizzes", quiz, EvaIcons.questionMarkCircleOutline, const Color(0xFFF9AC53)),
                        const SizedBox(height: 12),
                        _buildMetricRow("Tasks", task, EvaIcons.edit2Outline, const Color(0xFFA17AF2)),
                      ],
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

  Widget _buildMetricRow(String label, double value, IconData icon, Color color) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: Theme.of(context).disabledColor),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
            ),
            Text(
              "${value.toStringAsFixed(1)}%",
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: value / 100, backgroundColor: color.withOpacity(0.1), color: color, minHeight: 4, borderRadius: BorderRadius.circular(2)),
      ],
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 85) return const Color(0xFF51C790);
    if (score >= 70) return const Color(0xFF6C91F2);
    if (score >= 50) return const Color(0xFFF9AC53);
    return const Color(0xFFFF7E84);
  }

  String _getScoreLabel(double score) {
    if (score >= 90) return "Excellent";
    if (score >= 80) return "Very Good";
    if (score >= 70) return "Good";
    if (score >= 50) return "Average";
    return "At Risk";
  }

  Widget _buildActiveActivitiesSection() {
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
                AppHelper.translate("my_due_work"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              Icon(EvaIcons.listOutline, color: Theme.of(context).primaryColor, size: 16),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value && controller.activeActivities.isEmpty) {
                return const Center(child: LoadingAnimationWidget());
              }
              if (controller.activeActivities.isEmpty) {
                return Center(
                  child: Text("You're all caught up! No due tasks.", style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
                );
              }
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: controller.activeActivities.length,
                separatorBuilder: (c, i) => const SizedBox(width: 16),
                itemBuilder: (context, index) {
                  return _buildActivityInsightCard(controller.activeActivities[index]);
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityInsightCard(StudentActivityInsight activity) {
    final isQuiz = activity.type == ActivityType.quiz;
    final Color typeColor = isQuiz ? const Color(0xFFA17AF2) : const Color(0xFF6C91F2);
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;

    Color statusColor = Theme.of(context).disabledColor;
    String statusText = 'Due ${DateFormat('MMM dd').format(activity.dueDate)}';

    if (activity.status == ActivityDueStatus.dueToday) {
      statusColor = const Color(0xFFFF7E84);
      statusText = 'Due Today, ${DateFormat.Hm().format(activity.dueDate)}';
    } else if (activity.status == ActivityDueStatus.nearDue) {
      statusColor = const Color(0xFFF9AC53);
    }

    return InkWell(
      onTap: () => context.push('${AppUrl.classroom}/${activity.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.activityId}'),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: typeColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(typeIcon, color: typeColor, size: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Activity.activityTypeString(activity.type)?.toUpperCase() ?? 'ACTIVITY',
                        style: TextStyle(color: typeColor, fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        statusText,
                        style: TextStyle(color: statusColor, fontWeight: FontWeight.w500, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                if (activity.status == ActivityDueStatus.dueToday)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFF7E84)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              activity.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
            ),
            const Spacer(),
            Row(
              children: [
                Icon(EvaIcons.bookOpenOutline, size: 12, color: Theme.of(context).disabledColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Obx(
                    () => Text(
                      activity.subjectName.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Obx(() {
              final isLoadingStatus = !activity.isStatusLoaded;
              final status = activity.submissionStatus.value;

              Color statusBadgeColor = Theme.of(context).dividerColor.withOpacity(0.05);
              Color statusTextColor = Theme.of(context).disabledColor;
              String statusLabel = "Checking...";
              IconData statusIcon = EvaIcons.loaderOutline;

              if (!isLoadingStatus) {
                if (status == StudentSubmissionStatus.submitted) {
                  statusBadgeColor = const Color(0xFF51C790).withOpacity(0.1);
                  statusTextColor = const Color(0xFF51C790);
                  statusLabel = "Submitted";
                  statusIcon = EvaIcons.checkmarkCircle2;
                } else if (status == StudentSubmissionStatus.pending) {
                  statusBadgeColor = const Color(0xFFF9AC53).withOpacity(0.1);
                  statusTextColor = const Color(0xFFF9AC53);
                  statusLabel = "Pending";
                  statusIcon = EvaIcons.alertTriangleOutline;
                }
              }

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: statusBadgeColor, borderRadius: BorderRadius.circular(6)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLoadingStatus) const SizedBox(width: 10, height: 10, child: LoadingAnimationWidget()) else Icon(statusIcon, size: 10, color: statusTextColor),
                    const SizedBox(width: 6),
                    Text(
                      statusLabel.toUpperCase(),
                      style: TextStyle(color: statusTextColor, fontSize: 9, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("monthly_attendance"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              InkWell(
                onTap: () => _showAttendanceDateFilter(context),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(6)),
                  child: Icon(EvaIcons.options2Outline, color: Theme.of(context).primaryColor, size: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Obx(() => Text("${DateFormat('MMM yyyy').format(controller.selectedAttendanceRange.value.start)} - ${DateFormat('MMM yyyy').format(controller.selectedAttendanceRange.value.end)}", style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor))),
          const SizedBox(height: 16),
          Expanded(child: _AttendanceLineChart(controller: controller)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ChartLegend(color: const Color(0xFF51C790), text: "Present"),
              const SizedBox(width: 12),
              _ChartLegend(color: const Color(0xFFFF7E84), text: "Absent"),
              const SizedBox(width: 12),
              _ChartLegend(color: const Color(0xFFF9AC53), text: "Sick"),
              const SizedBox(width: 12),
              _ChartLegend(color: const Color(0xFF6C91F2), text: "Permit"),
            ],
          ),
        ],
      ),
    );
  }

  void _showAttendanceDateFilter(BuildContext context) async {
    final initialStart = controller.selectedAttendanceRange.value.start;
    final initialEnd = controller.selectedAttendanceRange.value.end;

    drp.DateRange? pickedRange = await drp.showDateRangePickerModalDialog(
      context: context,
      footerBuilder: ({selectedDateRange}) {
        return Row(
          children: [
            TextButton(onPressed: () => Navigator.of(context, rootNavigator: true).pop(), child: Text(AppHelper.translate("close_en"))),
            TextButton(
              onPressed: () {
                if (selectedDateRange != null) {
                  controller.updateAttendanceFilter(DateTimeRange(start: selectedDateRange.start, end: selectedDateRange.end));
                }
                Navigator.of(context, rootNavigator: true).pop();
              },
              child: Text(AppHelper.translate("confirm")),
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
                drp.QuickDateRange(dateRange: null, label: "All Time (Remove Filter)"),
                drp.QuickDateRange(
                  label: 'Last 7 days',
                  dateRange: drp.DateRange(_trueSchoolTime.subtract(const Duration(days: 7)), _trueSchoolTime),
                ),
                drp.QuickDateRange(
                  label: 'Last 30 days',
                  dateRange: drp.DateRange(_trueSchoolTime.subtract(const Duration(days: 30)), _trueSchoolTime),
                ),
              ],
        maximumDateRangeLength: 365,
      ),
    );
  }

  Widget _buildTimelineSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final dateString = DateFormat('EEE, dd MMM yyyy').format(controller.selectedDate.value);
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('my_schedule').toTitleCase(),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
                ),
                InkWell(
                  onTap: () => _pickDate(context),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                    child: Row(
                      children: [
                        Icon(EvaIcons.calendarOutline, size: 12, color: Theme.of(context).primaryColor),
                        const SizedBox(width: 4),
                        Text(
                          dateString,
                          style: TextStyle(fontSize: 10, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 16),
          Expanded(
            child: Obx(() {
              if ((controller.isLoading.value && controller.scheduleSlots.isEmpty) || controller.updatingDate.value) {
                return const LoadingAnimationWidget();
              }
              if (controller.scheduleSlots.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Symbols.event_busy_rounded, size: 42, color: Theme.of(context).disabledColor.withOpacity(0.3)),
                      const SizedBox(height: 10),
                      Text(AppHelper.translate("no_classes_scheduled"), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11)),
                    ],
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.only(top: 5, bottom: 20),
                itemCount: controller.scheduleSlots.length,
                itemBuilder: (context, index) {
                  final slot = controller.scheduleSlots[index];
                  final isLast = index == controller.scheduleSlots.length - 1;
                  return _buildTimelineItem(slot, isLast);
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      controller.updateSelectedDate(picked);
    }
  }

  Widget _buildTimelineItem(StudentScheduleSlotData slot, bool isLast) {
    Color accentColor;
    Color badgeBgColor;
    Color badgeTextColor;
    String statusText;
    IconData statusIcon;

    if (slot.status == ScheduleStatus.inProgress) {
      accentColor = const Color(0xFF6C91F2);
      badgeBgColor = const Color(0xFF6C91F2).withOpacity(0.1);
      badgeTextColor = const Color(0xFF6C91F2);
      statusText = "IN CLASS";
      statusIcon = EvaIcons.radioButtonOn;
    } else if (slot.status == ScheduleStatus.passed) {
      accentColor = Theme.of(context).disabledColor;
      badgeBgColor = Theme.of(context).dividerColor.withOpacity(0.05);
      badgeTextColor = Theme.of(context).disabledColor;
      statusText = "Completed";
      statusIcon = EvaIcons.checkmarkCircle2;
    } else {
      accentColor = Theme.of(context).disabledColor.withOpacity(0.5);
      badgeBgColor = Theme.of(context).scaffoldBackgroundColor;
      badgeTextColor = Theme.of(context).disabledColor;
      statusText = "Upcoming";
      statusIcon = EvaIcons.clockOutline;
    }

    if (slot.isAttendanceTaken && slot.status == ScheduleStatus.passed) {
      final status = slot.attendanceStatus?.toLowerCase() ?? 'unknown';

      if (status == 'present') {
        badgeBgColor = const Color(0xFF51C790).withOpacity(0.1);
        badgeTextColor = const Color(0xFF51C790);
        statusText = "Present";
        statusIcon = EvaIcons.checkmarkCircle2;
        accentColor = const Color(0xFF51C790);
      } else if (status == 'absent') {
        badgeBgColor = const Color(0xFFFF7E84).withOpacity(0.1);
        badgeTextColor = const Color(0xFFFF7E84);
        statusText = "Absent";
        statusIcon = EvaIcons.closeCircleOutline;
        accentColor = const Color(0xFFFF7E84);
      } else if (status == 'sick') {
        badgeBgColor = const Color(0xFFF9AC53).withOpacity(0.1);
        badgeTextColor = const Color(0xFFF9AC53);
        statusText = "Sick";
        statusIcon = Icons.sick_outlined;
        accentColor = const Color(0xFFF9AC53);
      } else if (status == 'permit' || status == 'permission') {
        badgeBgColor = const Color(0xFF6C91F2).withOpacity(0.1);
        badgeTextColor = const Color(0xFF6C91F2);
        statusText = "Permission";
        statusIcon = Icons.assignment_ind_outlined;
        accentColor = const Color(0xFF6C91F2);
      }
    }

    final double cardOpacity = (slot.status == ScheduleStatus.passed) ? 0.6 : 1.0;

    return IntrinsicHeight(
      child: Opacity(
        opacity: cardOpacity,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 60,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    slot.timeRange.startTime.format(context),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: slot.status == ScheduleStatus.inProgress ? accentColor : Theme.of(context).colorScheme.onSurface),
                  ),
                  Text(slot.timeRange.endTime.format(context), style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 2),
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context).cardColor,
                    border: Border.all(color: slot.status == ScheduleStatus.inProgress ? accentColor : Theme.of(context).dividerColor.withOpacity(0.2), width: slot.status == ScheduleStatus.inProgress ? 3 : 2),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 1, color: Theme.of(context).dividerColor.withOpacity(0.1), margin: const EdgeInsets.symmetric(vertical: 4)),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20.0),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04), width: 1),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Container(width: 3, color: accentColor),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  slot.subjectName,
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(color: badgeBgColor, borderRadius: BorderRadius.circular(6)),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(statusIcon, size: 10, color: badgeTextColor),
                                      const SizedBox(width: 4),
                                      Text(
                                        statusText.toTitleCase(),
                                        style: TextStyle(color: badgeTextColor, fontSize: 9, fontWeight: FontWeight.w500),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("academic_calendar"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface),
              ),
              Icon(EvaIcons.calendarOutline, color: Theme.of(context).primaryColor, size: 16),
            ],
          ),
          const SizedBox(height: 16),
          CalendarComponent(),
        ],
      ),
    );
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
}

class _StatData {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  _StatData(this.title, this.value, this.icon, this.color);
}

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String text;
  const _ChartLegend({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor)),
      ],
    );
  }
}

class _AttendanceLineChart extends StatelessWidget {
  final StudentDashboardController controller;
  const _AttendanceLineChart({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final statsMap = controller.filteredAttendanceStats;
      final sortedKeys = statsMap.keys.toList()..sort((a, b) => a.compareTo(b));

      if (sortedKeys.isEmpty)
        return Center(
          child: Text(AppHelper.translate("no_data_range"), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11)),
        );

      return LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(color: Theme.of(context).dividerColor.withOpacity(0.05), strokeWidth: 1, dashArray: [4, 4]),
          ),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index >= 0 && index < sortedKeys.length) {
                    final date = sortedKeys[index];
                    if (sortedKeys.length > 10 && index % 2 != 0) return const SizedBox.shrink();
                    return SideTitleWidget(
                      meta: meta,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6.0),
                        child: Text(
                          DateFormat('MMM\nyy').format(date),
                          style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  if (value % 1 == 0)
                    return SideTitleWidget(
                      meta: meta,
                      child: Text(value.toInt().toString(), style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor)),
                    );
                  return const SizedBox.shrink();
                },
                reservedSize: 28,
                interval: 1,
              ),
            ),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            _buildLine(sortedKeys, statsMap, 'present', const Color(0xFF51C790)),
            _buildLine(sortedKeys, statsMap, 'absent', const Color(0xFFFF7E84)),
            _buildLine(sortedKeys, statsMap, 'sick', const Color(0xFFF9AC53)),
            _buildLine(sortedKeys, statsMap, 'permission', const Color(0xFF6C91F2)),
          ],
          minX: 0,
          maxX: (sortedKeys.length - 1).toDouble(),
          minY: 0,
        ),
      );
    });
  }

  LineChartBarData _buildLine(List<DateTime> sortedKeys, Map<DateTime, Map<String, int>> stats, String statusKey, Color color) {
    final List<FlSpot> spots = [];
    for (int i = 0; i < sortedKeys.length; i++) {
      final key = sortedKeys[i];
      double count = 0;
      if (stats.containsKey(key) && stats[key]!.containsKey(statusKey)) count = stats[key]![statusKey]!.toDouble();
      spots.add(FlSpot(i.toDouble(), count));
    }
    return LineChartBarData(
      spots: spots,
      isCurved: true,
      color: color,
      barWidth: 2,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(show: true, color: color.withOpacity(0.1)),
    );
  }
}

class QuickMenuItem {
  final String id;
  final String translationKey;
  final IconData icon;
  final Color color;
  final String route;
  QuickMenuItem({required this.id, required this.translationKey, required this.icon, required this.color, required this.route});
}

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
    int limit = ResponsiveBuilder.isDesktop(context) ? 11 : (ResponsiveBuilder.isTablet(context) ? 7 : 5);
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
                icon: Icon(isEditing ? EvaIcons.checkmark : EvaIcons.editOutline, size: 14),
                label: Text(isEditing ? "Done" : "Edit", style: const TextStyle(fontWeight: FontWeight.w500)),
                style: TextButton.styleFrom(foregroundColor: isEditing ? Colors.green : Theme.of(context).primaryColor),
              ),
            ],
          ),
          if (isEditing)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                AppHelper.translate("drag_rearrange_quick_menu", args: [limit.toString()]),
                style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11),
              ),
            ),
          Divider(height: 30, thickness: 0.5, color: Theme.of(context).dividerColor),
          Expanded(child: isEditing ? _buildReorderableList(limit) : _buildAllGrid()),
        ],
      ),
    );
  }

  Widget _buildAllGrid() {
    bool isMobile = ResponsiveBuilder.isMobile(context);
    return GridView.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: isMobile ? 3 : 5, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 2.5),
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

  Widget _buildReorderableList(int limit) {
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
        final isInQuickMenu = index < limit;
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
          subtitle: isInQuickMenu ? Text(AppHelper.translate("visible_quick_menu"), style: TextStyle(color: Colors.green, fontSize: 9)) : null,
          trailing: const Icon(EvaIcons.menu2Outline, color: Colors.grey, size: 18),
        );
      },
    );
  }
}
