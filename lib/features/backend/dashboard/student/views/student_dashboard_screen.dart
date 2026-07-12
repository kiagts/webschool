// student_dashboard_screen.dart

import 'package:easy_sticky_header/easy_sticky_header.dart';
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
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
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

  // Controller pengaturan sekolah untuk mengambil GMT
  final InstitutionSettingController _settingController = Get.find<InstitutionSettingController>();

  // --- QUICK MENU STATE ---
  List<QuickMenuItem> _activeMenuOrder = [];
  bool _isLoadingMenus = true;

  Duration _timeOffset = Duration.zero;

  // ====================================================================
  // GETTER WAKTU ABSOLUT SEKOLAH
  // ====================================================================
  DateTime get _trueSchoolTime {
    final trueNowUtc = DateTime.now().toUtc().add(_timeOffset);
    final int schoolGmtOffset = _settingController.schoolSetting.value?.gmtOffset ?? 7;
    final shifted = trueNowUtc.add(Duration(hours: schoolGmtOffset));
    return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour, shifted.minute, shifted.second);
  }

  Future<void> _syncTimeOffset() async {
    try {
      final internetTimeUtc = await AppService.getInternetTime(returnUtc: true);
      if (internetTimeUtc != null) {
        if (mounted) {
          setState(() {
            _timeOffset = internetTimeUtc.difference(DateTime.now().toUtc());
          });
        }
      }
    } catch (e) {
      debugPrint("Gagal sync waktu internet di dashboard: $e");
    }
  }

  final List<QuickMenuItem> _masterMenuList = [
    QuickMenuItem(id: 'classroom', translationKey: 'classroom', icon: EvaIcons.inbox, color: const Color(0xFF6A82FB), route: AppUrl.classroom),
    QuickMenuItem(id: 'community', translationKey: 'community', icon: EvaIcons.bookOpen, color: const Color(0xFF11998e), route: AppUrl.community),
    QuickMenuItem(id: 'forum', translationKey: 'forum', icon: EvaIcons.messageSquare, color: const Color(0xFFFF9966), route: AppUrl.forum),
    QuickMenuItem(id: 'online_exam', translationKey: 'online_exam', icon: EvaIcons.smartphone, color: const Color(0xFF8360c3), route: AppUrl.onlineExamEvent),
    QuickMenuItem(id: 'billing_payment', translationKey: 'billing_payment', icon: EvaIcons.creditCard, color: const Color(0xFFFC5C7D), route: AppUrl.billing),
    QuickMenuItem(id: 'support', translationKey: 'support', icon: EvaIcons.questionMarkCircle, color: const Color(0xFF2ebf91), route: AppUrl.support),
  ];

  @override
  void initState() {
    super.initState();
    _loadMenuOrder();
    _syncTimeOffset();
  }

  Future<void> _loadMenuOrder() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? savedIds = prefs.getStringList('student_quick_menu_order');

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
    await prefs.setStringList('student_quick_menu_order', idsToSave);
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<StudentDashboardController>();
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildOperationalHeader(context),
                  const SizedBox(height: 24),

                  // PANGGILAN WIDGET COMPONENT TERPISAH
                  const StudentTodayAttendanceCard(),
                  const SizedBox(height: 24),

                  _buildSummaryGrid(crossAxisCount: 2),
                  const SizedBox(height: 30),
                  AnnouncementTilePage(),
                  const SizedBox(height: kSpacing),
                  _buildQuickMenuGrid(context),
                  const SizedBox(height: kSpacing),
                  SizedBox(height: 230, child: _buildActiveActivitiesSection()),
                  const SizedBox(height: kSpacing),

                  SizedBox(height: 400, child: _buildTimelineSection()),
                  const SizedBox(height: kSpacing),
                  AspectRatio(aspectRatio: 1.3, child: _buildPerformanceSection()),
                  const SizedBox(height: kSpacing),
                  AspectRatio(aspectRatio: 4 / 3, child: _buildAttendanceSection()),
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
                _buildOperationalHeader(context),
                const SizedBox(height: 24),

                // PANGGILAN WIDGET COMPONENT TERPISAH
                const StudentTodayAttendanceCard(),
                const SizedBox(height: 24),

                _buildSummaryGrid(crossAxisCount: 4),
                const SizedBox(height: 30),
                AnnouncementTilePage(),
                const SizedBox(height: kSpacing * 2),
                _buildQuickMenuGrid(context),
                const SizedBox(height: kSpacing * 2),
                SizedBox(height: 250, child: _buildActiveActivitiesSection()),
                const SizedBox(height: kSpacing * 2),

                SizedBox(
                  height: 350,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 1, child: _buildAttendanceSection()),
                      const SizedBox(width: kSpacing * 2),
                      Expanded(flex: 1, child: _buildPerformanceSection()),
                    ],
                  ),
                ),

                const SizedBox(height: kSpacing * 2),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 1, child: SizedBox(height: 530, child: _buildTimelineSection())),
                    const SizedBox(width: kSpacing * 2),
                    Expanded(flex: 1, child: _buildCalendarSection()),
                  ],
                ),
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
                _buildOperationalHeader(context),
                const SizedBox(height: 24),

                // PANGGILAN WIDGET COMPONENT TERPISAH
                const StudentTodayAttendanceCard(),
                const SizedBox(height: 24),

                _buildSummaryGrid(crossAxisCount: 4),
                const SizedBox(height: 40),
                AnnouncementTilePage(),
                const SizedBox(height: kSpacing * 2),
                _buildQuickMenuGrid(context),
                const SizedBox(height: kSpacing * 2),
                SizedBox(height: 250, child: _buildActiveActivitiesSection()),
                const SizedBox(height: kSpacing),

                SizedBox(
                  height: 350,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 2, child: _buildAttendanceSection()),
                      const SizedBox(width: kSpacing * 2),
                      Expanded(flex: 1, child: _buildPerformanceSection()),
                    ],
                  ),
                ),

                const SizedBox(height: kSpacing * 2),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 4, child: SizedBox(height: 530, child: _buildTimelineSection())),
                    const SizedBox(width: kSpacing * 2),
                    Expanded(flex: 3, child: _buildCalendarSection()),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ====================================================================
  // --- KOMPONEN: OPERATIONAL HEADER (LIVE CLOCK + SCANNER SISWA) ---
  // ====================================================================
  Widget _buildOperationalHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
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
        // PENTING: Gunakan Waktu Sekolah Absolut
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
                    decoration: const BoxDecoration(
                      color: Colors.greenAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "WAKTU SISTEM",
                    style: TextStyle(color: Colors.white, fontSize: ResponsiveBuilder.isDesktop(context) ? 10 : 8, fontWeight: FontWeight.w600, letterSpacing: 1.0),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              timeString,
              style: TextStyle(
                color: Colors.white,
                fontSize: ResponsiveBuilder.isDesktop(context) ? 34 : 28,
                fontWeight: FontWeight.w800,
                letterSpacing: 2.0,
                height: 1.0,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              dateString,
              style: TextStyle(
                color: Colors.white.withOpacity(0.85),
                fontSize: ResponsiveBuilder.isDesktop(context) ? 13 : 12,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.5,
              ),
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
          AppRoutes.pushGlobalScreen(child: const StudentQrScannerScreen());
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: isExpanded ? double.infinity : null,
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: ResponsiveBuilder.isDesktop(context) ? 10 : 8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              const Text(
                "Scan QR Absensi",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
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

  // --- Quick Menu Components ---

  Widget _buildQuickMenuGrid(BuildContext context) {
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

        int limit = 5;
        int crossAxisCount = isDesktop ? 6 : 4;
        double gridSpacing = isMobile ? 8.0 : 12.0;

        double totalSpacing = gridSpacing * (crossAxisCount - 1);
        double itemWidth = (constraints.maxWidth - totalSpacing) / crossAxisCount;

        List<QuickMenuItem> displayMenus = _activeMenuOrder.take(limit).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('quick_menu').toTitleCase(),
              style: ResponsiveBuilder.isDesktop(context)
                  ? Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    )
                  : Theme.of(context).textTheme.titleSmall?.copyWith(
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
                _buildMenuCard(
                  title: AppHelper.translate("more").toTitleCase(),
                  icon: EvaIcons.grid,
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
              Icon(icon, color: color, size: isMobile ? 26 : 32),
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

  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final selectedDate = controller.selectedDate.value;
      final dayName = DateFormat('EEE', 'en_US').format(selectedDate);

      final stats = [
        _StatData(
          "Classes ($dayName)",
          controller.totalClassesSelectedDay.value.toString(),
          EvaIcons.bellOutline,
          const Color(0xFFD6DFFF),
          const Color(0xFF6A82FB),
        ),
        _StatData(
          "Left Today",
          controller.pendingClassesSelectedDay.value.toString(),
          EvaIcons.clockOutline,
          const Color(0xFFC7F0E6),
          const Color(0xFF1CB59C),
        ),
        _StatData(
          "Pending Tasks",
          controller.pendingTasks.value.toString(),
          EvaIcons.edit2Outline,
          const Color(0xFFFFD6E0),
          const Color(0xFFF05A7E),
        ),
        _StatData(
          "Pending Quizzes",
          controller.pendingQuizzes.value.toString(),
          EvaIcons.questionMarkCircleOutline,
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
            children: stats.map((stat) => _buildStatCard(stat, itemWidth, context)).toList(),
          );
        },
      );
    });
  }

  Widget _buildStatCard(_StatData stat, double width, BuildContext context) {
    return Container(
      width: width,
      padding: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? 16 : 10),
      decoration: BoxDecoration(
        color: stat.backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: stat.accentColor.withOpacity(0.1), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.6), borderRadius: BorderRadius.circular(10)),
                child: Icon(stat.icon, color: stat.accentColor, size: 22),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: stat.accentColor.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                child: Text(
                  "Active",
                  style: TextStyle(color: stat.accentColor, fontSize: ResponsiveBuilder.isDesktop(context) ? 10 : 8, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            stat.value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold, color: stat.accentColor),
          ),
          const SizedBox(height: 4),
          Text(
            stat.title,
            style: TextStyle(color: stat.accentColor.withOpacity(0.8), fontSize: ResponsiveBuilder.isDesktop(context) ? 13 : 11, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Performance Overview",
                style: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold) : Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              Icon(EvaIcons.barChart2Outline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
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
                              Center(
                                child: SizedBox(height: 100, width: 100, child: CircularProgressIndicator(value: 1, strokeWidth: 10, color: Colors.grey.withOpacity(0.1))),
                              ),
                              Center(
                                child: SizedBox(
                                  height: 100,
                                  width: 100,
                                  child: CircularProgressIndicator(value: overallScore / 100, strokeWidth: 10, strokeCap: StrokeCap.round, color: _getScoreColor(overallScore)),
                                ),
                              ),
                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      overallScore.toStringAsFixed(0),
                                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _getScoreColor(overallScore)),
                                    ),
                                    const Text("Avg.", style: TextStyle(fontSize: 10, color: Colors.grey)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: _getScoreColor(overallScore).withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                          child: Text(
                            _getScoreLabel(overallScore),
                            style: TextStyle(color: _getScoreColor(overallScore), fontWeight: FontWeight.bold, fontSize: 12),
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
                        _buildMetricRow("Attendance", attendance, EvaIcons.personOutline, Colors.blue.withOpacity(0.7)),
                        const SizedBox(height: 12),
                        _buildMetricRow("Quizzes", quiz, EvaIcons.questionMarkCircleOutline, Colors.orange.withOpacity(0.7)),
                        const SizedBox(height: 12),
                        _buildMetricRow("Tasks", task, EvaIcons.edit2Outline, Colors.purple.withOpacity(0.7)),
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
            Icon(icon, size: 14, color: Colors.grey.shade600),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
            ),
            Text(
              "${value.toStringAsFixed(1)}%",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: value / 100, backgroundColor: color.withOpacity(0.1), color: color, minHeight: 6, borderRadius: BorderRadius.circular(3)),
      ],
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 85) return const Color(0xFF2ebf91).withOpacity(0.8);
    if (score >= 70) return Colors.blue.withOpacity(0.8);
    if (score >= 50) return Colors.orange.withOpacity(0.8);
    return const Color(0xFFFF5E62).withOpacity(0.8);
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
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "My Due Work",
                style: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold) : Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              Icon(EvaIcons.listOutline, color: Theme.of(context).primaryColor),
            ],
          ),
          const SizedBox(height: kSpacing),
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value && controller.activeActivities.isEmpty) {
                return const Center(child: LoadingAnimationWidget());
              }
              if (controller.activeActivities.isEmpty) {
                return Center(
                  child: Text("You're all caught up! No due tasks.", style: TextStyle(color: Colors.grey.shade500)),
                );
              }
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: controller.activeActivities.length,
                separatorBuilder: (c, i) => const SizedBox(width: kSpacing),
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
    final LinearGradient typeGradient = isQuiz ? const LinearGradient(colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)]) : const LinearGradient(colors: [Color(0xFF00B4DB), Color(0xFF0083B0)]);

    final Color typeColor = isQuiz ? const Color(0xFF4A00E0) : const Color(0xFF0083B0);
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;

    Color statusColor = Colors.grey.shade600;
    String statusText = 'Due ${DateFormat('MMM dd').format(activity.dueDate)}';

    if (activity.status == ActivityDueStatus.dueToday) {
      statusColor = const Color(0xFFFC5C7D);
      statusText = 'Due Today, ${DateFormat.Hm().format(activity.dueDate)}';
    } else if (activity.status == ActivityDueStatus.nearDue) {
      statusColor = const Color(0xFFFF9966);
    }

    return InkWell(
      onTap: () => context.push('${AppUrl.classroom}/${activity.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.activityId}'),
      child: Container(
        width: 300,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: typeGradient,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [BoxShadow(color: typeColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
                      ),
                      child: Icon(typeIcon, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Activity.activityTypeString(activity.type)?.toUpperCase() ?? 'ACTIVITY',
                            style: TextStyle(color: typeColor, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            statusText,
                            style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  activity.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Row(
                  children: [
                    Icon(EvaIcons.bookOpenOutline, size: 14, color: Colors.grey.shade500),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Obx(
                        () => Text(
                          activity.subjectName.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Obx(() {
                  final isLoadingStatus = !activity.isStatusLoaded;
                  final status = activity.submissionStatus.value;

                  Color statusBadgeColor = Colors.grey.shade100;
                  Color statusTextColor = Colors.grey;
                  String statusLabel = "Checking...";
                  IconData statusIcon = EvaIcons.loaderOutline;

                  if (!isLoadingStatus) {
                    if (status == StudentSubmissionStatus.submitted) {
                      statusBadgeColor = const Color(0xFFE8F5E9).withOpacity(0.6);
                      statusTextColor = const Color(0xFF2E7D32);
                      statusLabel = "Submitted";
                      statusIcon = EvaIcons.checkmarkCircle2;
                    } else if (status == StudentSubmissionStatus.pending) {
                      statusBadgeColor = const Color(0xFFFFF3E0).withOpacity(0.6);
                      statusTextColor = const Color(0xFFEF6C00);
                      statusLabel = "Pending";
                      statusIcon = EvaIcons.alertTriangleOutline;
                    }
                  }

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: statusBadgeColor, borderRadius: BorderRadius.circular(20)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isLoadingStatus) const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)) else Icon(statusIcon, size: 14, color: statusTextColor),
                        const SizedBox(width: 6),
                        Text(
                          statusLabel.toUpperCase(),
                          style: TextStyle(color: statusTextColor, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
            if (activity.status == ActivityDueStatus.dueToday)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.red),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceSection() {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Monthly Attendance",
                style: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold) : Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(EvaIcons.options2Outline, color: Theme.of(context).primaryColor),
                tooltip: "Filter Date Range",
                onPressed: () => _showAttendanceDateFilter(context),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Obx(() => Text("${DateFormat('MMM yyyy').format(controller.selectedAttendanceRange.value.start)} - ${DateFormat('MMM yyyy').format(controller.selectedAttendanceRange.value.end)}", style: TextStyle(fontSize: 11, color: Colors.grey.shade500))),
          const SizedBox(height: kSpacing),
          Expanded(child: _AttendanceLineChart(controller: controller)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: ResponsiveBuilder.isMobile(context) ? MainAxisAlignment.spaceEvenly : MainAxisAlignment.center,
            children: [
              _ChartLegend(color: const Color(0xFF2ebf91).withOpacity(0.6), text: "Present"),
              const SizedBox(width: 10),
              _ChartLegend(color: const Color(0xFFFF5E62).withOpacity(0.6), text: "Absent"),
              const SizedBox(width: 10),
              _ChartLegend(color: Colors.orange.withOpacity(0.6), text: "Sick"),
              const SizedBox(width: 10),
              _ChartLegend(color: Colors.blue.withOpacity(0.6), text: "Permit"),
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
            TextButton(onPressed: () => Navigator.of(context, rootNavigator: true).pop(), child: const Text("Close")),
            TextButton(
              onPressed: () {
                if (selectedDateRange != null) {
                  controller.updateAttendanceFilter(DateTimeRange(start: selectedDateRange.start, end: selectedDateRange.end));
                }
                Navigator.of(context, rootNavigator: true).pop();
              },
              child: const Text("Confirm"),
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
      padding: const EdgeInsets.all(kSpacing),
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
                  style: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold) : Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                TextButton.icon(
                  icon: const Icon(EvaIcons.calendarOutline, size: 16),

                  label: Text(
                    dateString,
                    style: TextStyle(fontSize: ResponsiveBuilder.isDesktop(context) ? 12 : 10, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () => _pickDate(context),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: ResponsiveBuilder.isDesktop(context) ? 6 : 4),
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 15),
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
                      Icon(Symbols.event_busy_rounded, size: 48, color: Colors.grey.shade300),
                      const SizedBox(height: 10),
                      Text("No classes scheduled.", style: TextStyle(color: Colors.grey.shade500)),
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
      accentColor = const Color(0xFF00B4DB);
      badgeBgColor = const Color(0xFFE1F5FE).withOpacity(0.7);
      badgeTextColor = const Color(0xFF0288D1);
      statusText = "IN CLASS";
      statusIcon = EvaIcons.radioButtonOn;
    } else if (slot.status == ScheduleStatus.passed) {
      accentColor = Colors.grey;
      badgeBgColor = const Color(0xFFF5F5F5).withOpacity(0.7);
      badgeTextColor = Colors.grey.shade600;
      statusText = "Completed";
      statusIcon = EvaIcons.checkmarkCircle2;
    } else {
      accentColor = const Color(0xFF9E9E9E);
      badgeBgColor = const Color(0xFFFAFAFA).withOpacity(0.7);
      badgeTextColor = const Color(0xFF616161);
      statusText = "Upcoming";
      statusIcon = EvaIcons.clockOutline;
    }

    if (slot.isAttendanceTaken && slot.status == ScheduleStatus.passed) {
      final status = slot.attendanceStatus?.toLowerCase() ?? 'unknown';

      if (status == 'present') {
        badgeBgColor = const Color(0xFFE8F5E9).withOpacity(0.7);
        badgeTextColor = const Color(0xFF2E7D32);
        statusText = "Present";
        statusIcon = EvaIcons.checkmarkCircle2;
        accentColor = const Color(0xFF00C853);
      } else if (status == 'absent') {
        badgeBgColor = const Color(0xFFFFEBEE).withOpacity(0.7);
        badgeTextColor = const Color(0xFFC62828);
        statusText = "Absent";
        statusIcon = EvaIcons.closeCircleOutline;
        accentColor = const Color(0xFFD32F2F);
      } else if (status == 'sick') {
        badgeBgColor = const Color(0xFFFFF3E0).withOpacity(0.7);
        badgeTextColor = Colors.orange.shade800;
        statusText = "Sick";
        statusIcon = Icons.sick_outlined;
        accentColor = Colors.orange;
      } else if (status == 'permit' || status == 'permission') {
        badgeBgColor = const Color(0xFFE3F2FD).withOpacity(0.7);
        badgeTextColor = const Color(0xFF1565C0);
        statusText = "Permission";
        statusIcon = Icons.assignment_ind_outlined;
        accentColor = Colors.blue;
      } else {
        badgeBgColor = const Color(0xFFE8F5E9).withOpacity(0.7);
        badgeTextColor = const Color(0xFF2E7D32);
        statusText = "Attendance Taken";
        accentColor = const Color(0xFF00C853);
      }
    }

    final double cardOpacity = (slot.status == ScheduleStatus.passed) ? 0.7 : 1.0;

    return IntrinsicHeight(
      child: Opacity(
        opacity: cardOpacity,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 70,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    slot.timeRange.startTime.format(context),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold, color: slot.status == ScheduleStatus.inProgress ? accentColor : null),
                  ),
                  Text(slot.timeRange.endTime.format(context), style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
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
                    color: Colors.white,
                    border: Border.all(color: slot.status == ScheduleStatus.inProgress ? accentColor : Colors.grey.shade300, width: slot.status == ScheduleStatus.inProgress ? 3 : 2),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: Colors.grey.shade200, margin: const EdgeInsets.symmetric(vertical: 4)),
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
                    color: Theme.of(context).cardColor.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Container(width: 4, color: accentColor),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? 16 : 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  slot.subjectName,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14),
                                ),
                                SizedBox(height: ResponsiveBuilder.isDesktop(context) ? 12 : 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                  decoration: BoxDecoration(color: badgeBgColor, borderRadius: BorderRadius.circular(8)),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(statusIcon, size: 14, color: badgeTextColor),
                                      const SizedBox(width: 6),
                                      Text(
                                        statusText.toTitleCase(),
                                        style: TextStyle(color: badgeTextColor, fontSize: ResponsiveBuilder.isDesktop(context) ? 10 : 9, fontWeight: FontWeight.w500),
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
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Academic Calendar",
                style: ResponsiveBuilder.isMobile(context) ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold) : Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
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
      borderRadius: BorderRadius.circular(ResponsiveBuilder.isDesktop(context) ? 16 : 10),
      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1),
    );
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

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String text;
  const _ChartLegend({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: ResponsiveBuilder.isDesktop(context) ? 12 : 10)),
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

      if (sortedKeys.isEmpty) return const Center(child: Text("No data for this range"));

      return LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => FlLine(color: Colors.grey.withOpacity(0.15), strokeWidth: 1, dashArray: [5, 5]),
          ),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index >= 0 && index < sortedKeys.length) {
                    final date = sortedKeys[index];
                    if (sortedKeys.length > 10 && index % 2 != 0) return const SizedBox.shrink();
                    return SideTitleWidget(
                      meta: meta,
                      child: Text(DateFormat('MMM\nyy').format(date), style: const TextStyle(fontSize: 9), textAlign: TextAlign.center),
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
                  if (value % 1 == 0) return Text(value.toInt().toString(), style: const TextStyle(fontSize: 10, color: Colors.grey));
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
            _buildLine(sortedKeys, statsMap, 'present', const Color(0xFF2ebf91).withOpacity(0.6)),
            _buildLine(sortedKeys, statsMap, 'absent', const Color(0xFFFF5E62).withOpacity(0.6)),
            _buildLine(sortedKeys, statsMap, 'sick', Colors.orange.withOpacity(0.6)),
            _buildLine(sortedKeys, statsMap, 'permission', Colors.blue.withOpacity(0.6)),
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
      belowBarData: BarAreaData(show: true, color: color.withOpacity(0.15)),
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
    int limit = 5;
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("All Menus", style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              TextButton.icon(
                onPressed: () => setState(() => isEditing = !isEditing),
                icon: Icon(isEditing ? EvaIcons.checkmark : EvaIcons.editOutline),
                label: Text(isEditing ? "Done" : "Edit"),
                style: TextButton.styleFrom(foregroundColor: isEditing ? Colors.green : Theme.of(context).primaryColor),
              ),
            ],
          ),
          if (isEditing)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text("Drag items to rearrange. The top $limit items will appear in your Quick Menu.", style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color, fontSize: 12)),
            ),
          Divider(color: Theme.of(context).dividerColor, thickness: 0.5, height: 24),
          Expanded(child: isEditing ? _buildReorderableList(limit) : _buildAllGrid()),
        ],
      ),
    );
  }

  Widget _buildAllGrid() {
    bool isMobile = ResponsiveBuilder.isMobile(context);
    return GridView.builder(
      padding: const EdgeInsets.only(top: 10),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: isMobile ? 4 : 5, crossAxisSpacing: 8, mainAxisSpacing: 16, childAspectRatio: isMobile ? 1 : 1),
      itemCount: localMenus.length,
      itemBuilder: (context, index) {
        final item = localMenus[index];
        return InkWell(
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
                    child: const Text(
                      "Visible",
                      style: TextStyle(color: Colors.green, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                const SizedBox(width: 15),
                ReorderableDragStartListener(
                  index: index,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Icon(EvaIcons.menu2Outline, color: Theme.of(context).iconTheme.color?.withOpacity(0.4) ?? Colors.grey),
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
