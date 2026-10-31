// teacher_dashboard_screen.dart

import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../../../../utils/services/app_service.dart';
import '../../../institution_attendance/components/scanner_launcher_bottom_sheet.dart';
import '../../announcement_tile_component.dart';
import '../../polling_tile_component.dart';
import '../components/teacher_today_attendance_overview_card.dart';
import '../controllers/teacher_dashboard_controller.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final controller = Get.put(TeacherDashboardController());
  final InstitutionSettingController _settingController = Get.find<InstitutionSettingController>();

  // Tab pada Kartu Insight Kelas (true = Rekap per Kelas, false = Siswa Perlu Perhatian)
  final RxBool _showClassSummaryTab = true.obs;

  // Clean Minimalist Palette
  static const Color _accentBlue = Color(0xFF6C91F2);
  static const Color _accentPurple = Color(0xFFA17AF2);
  static const Color _emeraldSoft = Color(0xFF51C790);
  static const Color _amberSoft = Color(0xFFF9AC53);
  static const Color _roseSoft = Color(0xFFFF7E84);

  List<QuickMenuItem> _activeMenuOrder = [];
  bool _isLoadingMenus = true;
  Duration _timeOffset = Duration.zero;

  final List<QuickMenuItem> _masterMenuList = [
    QuickMenuItem(
      id: 'classroom',
      translationKey: 'classroom',
      icon: EvaIcons.inboxOutline,
      color: const Color(0xFF6C91F2),
      route: AppUrl.classroom,
    ),
    QuickMenuItem(
      id: 'community',
      translationKey: 'community',
      icon: EvaIcons.bookOpenOutline,
      color: const Color(0xFF51C790),
      route: AppUrl.community,
    ),
    QuickMenuItem(
      id: 'forum',
      translationKey: 'forum',
      icon: EvaIcons.messageSquareOutline,
      color: const Color(0xFFFF7E84),
      route: AppUrl.forum,
    ),
    QuickMenuItem(
      id: 'online_exam',
      translationKey: 'online_exam',
      icon: EvaIcons.smartphoneOutline,
      color: const Color(0xFFA17AF2),
      route: AppUrl.onlineExamEvent,
    ),
    QuickMenuItem(
      id: 'support',
      translationKey: 'support',
      icon: EvaIcons.questionMarkCircleOutline,
      color: const Color(0xFF38B2AC),
      route: AppUrl.support,
    ),
    QuickMenuItem(
      id: 'teacher_attendance',
      translationKey: 'teacher_attendance',
      icon: EvaIcons.personDoneOutline,
      color: const Color(0xFFF2994A),
      route: AppUrl.teacherAttendance,
    ),
    QuickMenuItem(
      id: 'subject_attendance_teacher_report',
      translationKey: 'subject_attendance_teacher_report',
      icon: EvaIcons.bookOutline,
      color: const Color(0xFF2D9CDB),
      route: AppUrl.subjectAttendanceTeacherReport,
    ),
    QuickMenuItem(
      id: 'subject_attendance_student_report',
      translationKey: 'subject_attendance_student_report',
      icon: EvaIcons.fileTextOutline,
      color: const Color(0xFF9B51E0),
      route: AppUrl.subjectAttendanceStudentReport,
    ),
    QuickMenuItem(
      id: 'student_marks',
      translationKey: 'student_marks',
      icon: EvaIcons.awardOutline,
      color: const Color(0xFFFFA000),
      route: AppUrl.studentMarksManagement,
    ),
    QuickMenuItem(
      id: 'master_management',
      translationKey: 'master_management',
      icon: EvaIcons.gridOutline,
      color: const Color(0xFF5B8DEF),
      route: AppUrl.masterManagement,
    ),
  ];

  DateTime get _trueSchoolTime {
    final trueNowUtc = DateTime.now().toUtc().add(_timeOffset);
    final int schoolGmtOffset = _settingController.schoolSetting.value?.gmtOffset ?? 7;
    final shifted = trueNowUtc.add(Duration(hours: schoolGmtOffset));
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
    );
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
        setState(
          () => _timeOffset = internetTimeUtc.difference(
            DateTime.now().toUtc(),
          ),
        );
      }
    } catch (e) {
      debugPrint("Gagal sync waktu internet di teacher dashboard: $e");
    }
  }

  Future<void> _loadMenuOrder() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? savedIds = prefs.getStringList('teacher_quick_menu_order');

    if (savedIds != null && savedIds.isNotEmpty) {
      _activeMenuOrder = savedIds
          .map(
            (id) => _masterMenuList.firstWhere(
              (item) => item.id == id,
              orElse: () => _masterMenuList.first,
            ),
          )
          .toSet()
          .toList();
      for (var item in _masterMenuList) {
        if (!_activeMenuOrder.any((active) => active.id == item.id)) {
          _activeMenuOrder.add(item);
        }
      }
    } else {
      _activeMenuOrder = List.from(_masterMenuList);
    }
    if (mounted) setState(() => _isLoadingMenus = false);
  }

  Future<void> _saveMenuOrder() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'teacher_quick_menu_order',
      _activeMenuOrder.map((item) => item.id).toList(),
    );
  }

  @override
  void dispose() {
    Get.delete<TeacherDashboardController>();
    super.dispose();
  }

  Color _getScoreColor(double score) {
    if (score >= 80) return _emeraldSoft;
    if (score >= 65) return _accentBlue;
    if (score >= 50) return _amberSoft;
    return _roseSoft;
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
          border: isDesktop
              ? Border.all(
                  color: theme.dividerColor.withOpacity(0.04),
                  width: 1.0,
                )
              : null,
          boxShadow: !isDesktop
              ? [
                  BoxShadow(
                    color: theme.shadowColor.withOpacity(0.015),
                    blurRadius: 15,
                    offset: const Offset(0, -2),
                  ),
                ]
              : null,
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
          AppHelper.translate("teacher_dashboard"),
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          AppHelper.translate("manage_academic_classes"),
          style: TextStyle(
            fontSize: 11.5,
            color: theme.disabledColor,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 🔹 RESPONSIVE LAYOUT BUILDERS (CLEAN MINIMALIST & COMPREHENSIVE)
  // ===========================================================================
  Widget _mobileBuilder() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 2.05 / 1,
            child: _buildOperationalHeader(context),
          ),
          const SizedBox(height: 12),
          const TeacherTodayAttendanceOverviewCard(),
          const SizedBox(height: 12),
          _buildSummaryGrid(crossAxisCount: 2),
          const SizedBox(height: 16),
          AnnouncementTilePage(),
          const SizedBox(height: 10),
          const PollingTileComponent(),
          const SizedBox(height: 16),
          _buildQuickMenuGrid(context),
          const SizedBox(height: 16),
          _buildActiveActivitiesSection(),
          const SizedBox(height: 14),
          SizedBox(height: 410, child: _buildTimelineSection()),
          const SizedBox(height: 14),
          SizedBox(height: 400, child: _buildClassAndStudentInsightCard()),
          const SizedBox(height: 14),
          _buildCalendarSection(),
          const SafeArea(top: false, child: SizedBox.shrink()),
        ],
      ),
    );
  }

  Widget _tabletBuilder() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _buildOperationalHeader(context)),
                const SizedBox(width: 14),
                const Expanded(
                  flex: 5,
                  child: TeacherTodayAttendanceOverviewCard(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSummaryGrid(crossAxisCount: 4),
          const SizedBox(height: 18),
          AnnouncementTilePage(),
          const SizedBox(height: 10),
          const PollingTileComponent(),
          const SizedBox(height: 18),
          _buildQuickMenuGrid(context),
          const SizedBox(height: 18),
          _buildActiveActivitiesSection(),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: SizedBox(height: 480, child: _buildTimelineSection()),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 5,
                child: SizedBox(
                  height: 480,
                  child: _buildClassAndStudentInsightCard(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildCalendarSection(),
        ],
      ),
    );
  }

  Widget _desktopBuilder() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle(context),
          const SizedBox(height: 18),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _buildOperationalHeader(context)),
                const SizedBox(width: 16),
                const Expanded(
                  flex: 6,
                  child: TeacherTodayAttendanceOverviewCard(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSummaryGrid(crossAxisCount: 4),
          const SizedBox(height: 20),
          AnnouncementTilePage(),
          const SizedBox(height: 10),
          const PollingTileComponent(),
          const SizedBox(height: 20),
          _buildQuickMenuGrid(context),
          const SizedBox(height: 20),
          _buildActiveActivitiesSection(),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: SizedBox(height: 500, child: _buildTimelineSection()),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 5,
                child: SizedBox(
                  height: 500,
                  child: _buildClassAndStudentInsightCard(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildCalendarSection(),
        ],
      ),
    );
  }

  // ===========================================================================
  // 🔹 1. OPERATIONAL HEADER DENGAN GAMBAR HARIAN (CLEAN MINIMALIST)
  // ===========================================================================
  Widget _buildOperationalHeader(BuildContext context) {
    final theme = Theme.of(context);
    final timeNow = _trueSchoolTime;
    final dayString = DateFormat('EEEE', 'en_US').format(timeNow);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage(
            "assets/images/raster/${dayString.toLowerCase()}.png",
          ),
          fit: BoxFit.cover,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _accentBlue.withOpacity(0.12),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withOpacity(0.02),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: _buildLiveClockContent(context)),
              Obx(() {
                if (controller.userController.isAttendanceOfficer) {
                  return _buildScannerLauncherButton(context);
                }
                return const SizedBox.shrink();
              }),
            ],
          ),
          // Status Ringkas Hari Ini (Minimalis di bagian bawah kartu gambar)
          Obx(() {
            final totalSlots = controller.totalClassesSelectedDay.value;
            final doneAtt = controller.completedAttendanceSelectedDay.value;
            final missAtt = controller.missingAttendanceSelectedDay.value;
            final ungraded = controller.ungradedSubmissionsCount.value;

            String infoText = '$totalSlots Sesi Hari Ini ($doneAtt Diabsen)';
            if (missAtt > 0) {
              infoText = '$missAtt Sesi Belum Diabsen • $ungraded Perlu Dinilai';
            } else if (ungraded > 0) {
              infoText = '$totalSlots Sesi Hari Ini • $ungraded Perlu Dinilai';
            }

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: theme.cardColor.withOpacity(0.82),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: missAtt > 0 ? _amberSoft : _emeraldSoft,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      infoText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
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

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
              decoration: BoxDecoration(
                color: _accentBlue.withOpacity(0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    EvaIcons.clockOutline,
                    color: _accentBlue,
                    size: 10,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    AppHelper.translate("system_time_label"),
                    style: const TextStyle(
                      color: _accentBlue,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              dateString,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: ResponsiveBuilder.isDesktop(context) ? 21 : 18,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.4,
                height: 1.15,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Text(
              "$dayString • $timeString",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Theme.of(context).disabledColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.1,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildScannerLauncherButton(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => ScannerLauncher.showOptions(context),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: _accentBlue.withOpacity(0.1),
            border: Border.all(color: _accentBlue.withOpacity(0.3), width: 1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.qr_code_scanner_rounded,
                color: _accentBlue,
                size: 13,
              ),
              const SizedBox(width: 5),
              Text(
                AppHelper.translate("open_scanner"),
                style: const TextStyle(
                  color: _accentBlue,
                  fontWeight: FontWeight.w500,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 2. 4 KARTU RINGKASAN MINIMALIS (ANTI-OFFSIDE DI MOBILE & DESKTOP)
  // ===========================================================================
  Widget _buildSummaryGrid({required int crossAxisCount}) {
    return Obx(() {
      final selectedDate = controller.selectedDate.value;
      final dayName = DateFormat('EEE', 'en_US').format(selectedDate);
      final totalSlots = controller.totalClassesSelectedDay.value;
      final remSlots = controller.pendingClassesSelectedDay.value;
      final missAtt = controller.missingAttendanceSelectedDay.value;

      final attRate = controller.overallSubjectAttendanceRate.value;
      final ungraded = controller.ungradedSubmissionsCount.value;
      final clsCount = controller.totalClassrooms.value;
      final stuCount = controller.totalStudentsTaught.value;

      final stats = [
        _StatData(
          '${AppHelper.translate('sessions')} ($dayName)',
          totalSlots.toString(),
          missAtt > 0 ? '$missAtt belum diabsen' : '$remSlots sesi tersisa',
          EvaIcons.calendarOutline,
          _accentBlue,
        ),
        _StatData(
          'Kehadiran Kelas',
          '${attRate.toStringAsFixed(0)}%',
          '${controller.totalSessionsConducted.value} pertemuan',
          EvaIcons.pieChartOutline,
          _emeraldSoft,
        ),
        _StatData(
          'Perlu Dinilai',
          ungraded.toString(),
          'Dari ${controller.activeActivitiesCount.value} tugas/kuis',
          EvaIcons.edit2Outline,
          ungraded > 0 ? _roseSoft : _emeraldSoft,
        ),
        _StatData(
          AppHelper.translate('classrooms'),
          '$clsCount Kelas',
          '${controller.totalSubjects.value} Mapel • $stuCount Siswa',
          EvaIcons.gridOutline,
          _accentPurple,
        ),
      ];

      final isMobile = ResponsiveBuilder.isMobile(context);

      if (isMobile) {
        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildStatCard(context, stats[0], true)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildStatCard(context, stats[1], true)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildStatCard(context, stats[2], true)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildStatCard(context, stats[3], true)),
                ],
              ),
            ),
          ],
        );
      }

      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < stats.length; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              Expanded(child: _buildStatCard(context, stats[i], false)),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildStatCard(BuildContext context, _StatData stat, bool isMobile) {
    final theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 11 : 14,
        vertical: isMobile ? 10 : 12,
      ),
      decoration: _cardDecoration(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: isMobile ? 34 : 38,
            height: isMobile ? 34 : 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: stat.color.withOpacity(0.1),
            ),
            child: Icon(stat.icon, color: stat.color, size: 16),
          ),
          SizedBox(width: isMobile ? 9 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  stat.title,
                  style: TextStyle(
                    color: theme.disabledColor,
                    fontSize: isMobile ? 9.5 : 10.5,
                    fontWeight: FontWeight.w400,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  stat.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.colorScheme.onSurface,
                    fontSize: isMobile ? 14.5 : 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  stat.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.disabledColor.withOpacity(0.8),
                    fontSize: 9,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 🔹 3. QUICK MENU MINIMALIS
  // ===========================================================================
  Widget _buildQuickMenuGrid(BuildContext context) {
    if (_isLoadingMenus) return const Center(child: LoadingAnimationWidget());

    return LayoutBuilder(
      builder: (context, constraints) {
        bool isDesktop = ResponsiveBuilder.isDesktop(context);
        bool isTablet = ResponsiveBuilder.isTablet(context);

        int crossAxisCount = isDesktop ? 4 : (isTablet ? 3 : 2);
        double gridSpacing = 10.0;
        double itemWidth = (constraints.maxWidth - (gridSpacing * (crossAxisCount - 1))) / crossAxisCount;
        int limit = isDesktop ? 7 : 5;

        List<QuickMenuItem> displayMenus = _activeMenuOrder.take(limit).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate("quick_menu"),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: gridSpacing,
              runSpacing: gridSpacing,
              children: [
                ...displayMenus.map(
                  (item) => _buildMenuCard(
                    title: AppHelper.translate(
                      item.translationKey,
                    ).toTitleCase(),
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

  Widget _buildMenuCard({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    double? width,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 11),
          decoration: BoxDecoration(
            color: color.withOpacity(0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.12), width: 1.0),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 15),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 11,
                    color: theme.colorScheme.onSurface,
                  ),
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
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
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

  // ===========================================================================
  // 🔹 4. TUGAS, KUIS & ANTREAN PENILAIAN (CLEAN MINIMALIST + FILTER TABS)
  // ===========================================================================
  Widget _buildActiveActivitiesSection() {
    final theme = Theme.of(context);
    final isMobile = ResponsiveBuilder.isMobile(context);

    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(16),
      child: Obx(() {
        final filter = controller.activeActivityFilter.value;
        final ungraded = controller.ungradedSubmissionsCount.value;
        final actCount = controller.activeActivitiesCount.value;
        final pstCount = controller.pastActivitiesCount.value;
        final list = controller.filteredTeacherActivities;

        final filterPills = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildMinimalTabPill(
                label: 'Perlu Dinilai ($ungraded)',
                isSelected: filter == 'needs_grading',
                color: _roseSoft,
                onTap: () => controller.setActivityFilter('needs_grading'),
              ),
              const SizedBox(width: 6),
              _buildMinimalTabPill(
                label: 'Aktif ($actCount)',
                isSelected: filter == 'active',
                color: _accentBlue,
                onTap: () => controller.setActivityFilter('active'),
              ),
              const SizedBox(width: 6),
              _buildMinimalTabPill(
                label: 'Riwayat ($pstCount)',
                isSelected: filter == 'past',
                color: _emeraldSoft,
                onTap: () => controller.setActivityFilter('past'),
              ),
            ],
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isMobile) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      AppHelper.translate('active_quizzes_tasks'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  Icon(
                    EvaIcons.listOutline,
                    color: theme.primaryColor,
                    size: 15,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              filterPills,
            ] else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      AppHelper.translate('active_quizzes_tasks'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  filterPills,
                ],
              ),
            const SizedBox(height: 12),

            if (controller.isLoading.value && controller.allTeacherActivities.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20.0),
                  child: LoadingAnimationWidget(),
                ),
              )
            else if (list.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Text(
                    filter == 'needs_grading' ? 'Semua pengumpulan siswa sudah dinilai.' : AppHelper.translate('no_active_activities'),
                    style: TextStyle(color: theme.disabledColor, fontSize: 11.5),
                  ),
                ),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: list
                      .map(
                        (activity) => Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: _buildActivityInsightCard(activity),
                        ),
                      )
                      .toList(),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _buildMinimalTabPill({
    required String label,
    required bool isSelected,
    required Color color,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? color.withOpacity(0.28) : theme.dividerColor.withOpacity(0.06),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
            color: isSelected ? color : theme.disabledColor,
          ),
        ),
      ),
    );
  }

  Widget _buildActivityInsightCard(TeacherActivityInsight activity) {
    final theme = Theme.of(context);
    final isQuiz = activity.type == ActivityType.quiz;
    final Color typeColor = isQuiz ? _accentPurple : _accentBlue;
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;

    Color statusColor = theme.disabledColor;
    String statusText = AppHelper.translate(
      'due_date_arg',
      args: [DateFormat('MMM dd').format(activity.dueDate)],
    );

    if (activity.status == ActivityDueStatus.dueToday) {
      statusColor = _roseSoft;
      statusText = AppHelper.translate(
        'due_today_arg',
        args: [DateFormat.Hm().format(activity.dueDate)],
      );
    } else if (activity.status == ActivityDueStatus.nearDue) {
      statusColor = _amberSoft;
    } else if (activity.status == ActivityDueStatus.passed) {
      statusText = 'Selesai (${DateFormat('dd MMM').format(activity.dueDate)})';
    }

    double cardWidth = ResponsiveBuilder.isDesktop(context) ? 255 : 235;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.push(
        '${AppUrl.classroom}/${activity.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.activityId}',
      ),
      child: Container(
        width: cardWidth,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: theme.dividerColor.withOpacity(0.08),
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: typeColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(typeIcon, color: typeColor, size: 14),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Activity.activityTypeString(
                              activity.type,
                            )?.toUpperCase() ??
                            AppHelper.translate('activity_fallback'),
                        style: TextStyle(
                          color: typeColor,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        statusText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w400,
                          fontSize: 9.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Obx(() {
                  if (activity.ungradedCount.value > 0) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _roseSoft.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${activity.ungradedCount.value} Perlu Nilai',
                        style: const TextStyle(
                          color: _roseSoft,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                }),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              activity.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  EvaIcons.bookOpenOutline,
                  size: 11,
                  color: theme.disabledColor,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Obx(
                    () => Text(
                      '${activity.classroomName} • ${activity.subjectName.value}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: theme.disabledColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Obx(() {
              final isLoadingCounts = !activity.isCountsLoaded;
              final double percentage = activity.progress.clamp(0.0, 1.0);
              final double avg = activity.averageScore.value;

              Color progressColor = _emeraldSoft;
              if (percentage < 0.3) {
                progressColor = _roseSoft;
              } else if (percentage < 0.7) {
                progressColor = _amberSoft;
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        avg > 0 ? 'Rata-rata Nilai: ${avg.toStringAsFixed(0)}' : AppHelper.translate('submission_progress'),
                        style: TextStyle(
                          fontSize: 9.5,
                          color: theme.disabledColor,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      isLoadingCounts
                          ? const SizedBox(
                              width: 10,
                              height: 10,
                              child: LoadingAnimationWidget(),
                            )
                          : RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: "${activity.submittedCount.value}",
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  TextSpan(
                                    text: "/${activity.totalStudents.value}",
                                    style: TextStyle(
                                      color: theme.disabledColor,
                                      fontSize: 9.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: isLoadingCounts ? 0 : percentage,
                    backgroundColor: progressColor.withOpacity(0.1),
                    color: progressColor,
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 5. JADWAL MENGAJAR HARIAN (TIMELINE MINIMALIS + INFO KEHADIRAN SESI)
  // ===========================================================================
  Widget _buildTimelineSection() {
    final theme = Theme.of(context);
    final isMobile = ResponsiveBuilder.isMobile(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final dateString = DateFormat(
              isMobile ? 'dd MMM yy' : 'EEE, dd MMM yyyy',
            ).format(controller.selectedDate.value);
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    AppHelper.translate('my_schedule'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => controller.stepSelectedDate(-1),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Icon(
                          EvaIcons.chevronLeftOutline,
                          size: 16,
                          color: theme.disabledColor,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => _pickDate(context),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _accentBlue.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              EvaIcons.calendarOutline,
                              size: 11,
                              color: _accentBlue,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              dateString,
                              style: const TextStyle(
                                fontSize: 10,
                                color: _accentBlue,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => controller.stepSelectedDate(1),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Icon(
                          EvaIcons.chevronRightOutline,
                          size: 16,
                          color: theme.disabledColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          }),
          const SizedBox(height: 14),
          Expanded(
            child: Obx(() {
              if ((controller.isLoading.value && controller.scheduleSlots.isEmpty) || controller.updatingDate.value) {
                return const Center(child: LoadingAnimationWidget());
              }
              if (controller.scheduleSlots.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Symbols.coffee_rounded,
                        size: 38,
                        color: theme.disabledColor.withOpacity(0.3),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppHelper.translate('no_classes'),
                        style: TextStyle(
                          color: theme.disabledColor,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                );
              }
              return ListView.builder(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(top: 4, bottom: 12),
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

  Widget _buildTimelineItem(TeacherScheduleSlotData slot, bool isLast) {
    final theme = Theme.of(context);
    Color accentColor;
    Color badgeBgColor;
    Color badgeTextColor;
    String statusText;
    IconData statusIcon;

    if (slot.status == ScheduleStatus.inProgress) {
      accentColor = _accentBlue;
      badgeBgColor = _accentBlue.withOpacity(0.1);
      badgeTextColor = _accentBlue;
      statusText = AppHelper.translate('happening_now');
      statusIcon = EvaIcons.radioButtonOn;
    } else if (slot.isAttendanceTaken) {
      accentColor = _emeraldSoft;
      badgeBgColor = _emeraldSoft.withOpacity(0.1);
      badgeTextColor = _emeraldSoft;
      statusText = AppHelper.translate('attendance_submitted');
      statusIcon = EvaIcons.checkmarkCircle2;
    } else if (slot.status == ScheduleStatus.passed && !slot.isAttendanceTaken) {
      accentColor = _amberSoft;
      badgeBgColor = _amberSoft.withOpacity(0.1);
      badgeTextColor = _amberSoft;
      statusText = AppHelper.translate('attendance_missing');
      statusIcon = EvaIcons.alertTriangleOutline;
    } else {
      accentColor = theme.disabledColor.withOpacity(0.45);
      badgeBgColor = theme.scaffoldBackgroundColor;
      badgeTextColor = theme.disabledColor;
      statusText = AppHelper.translate('upcoming');
      statusIcon = EvaIcons.clockOutline;
    }

    final double cardOpacity = (slot.status == ScheduleStatus.passed && slot.isAttendanceTaken) ? 0.72 : 1.0;

    return IntrinsicHeight(
      child: Opacity(
        opacity: cardOpacity,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 54,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    slot.timeRange.startTime.format(context),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: slot.status == ScheduleStatus.inProgress ? accentColor : theme.colorScheme.onSurface,
                    ),
                  ),
                  Text(
                    slot.timeRange.endTime.format(context),
                    style: TextStyle(fontSize: 9, color: theme.disabledColor),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 2),
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.cardColor,
                    border: Border.all(
                      color: slot.status == ScheduleStatus.inProgress ? accentColor : theme.dividerColor.withOpacity(0.25),
                      width: slot.status == ScheduleStatus.inProgress ? 2.5 : 1.5,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1,
                      color: theme.dividerColor.withOpacity(0.1),
                      margin: const EdgeInsets.symmetric(vertical: 4),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    if (slot.classroomId.isNotEmpty) {
                      context.go('${AppUrl.classroom}/${slot.classroomId}');
                    } else {
                      context.go(AppUrl.classroom);
                    }
                  },
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor.withOpacity(0.45),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.dividerColor.withOpacity(0.08),
                        width: 1,
                      ),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Container(width: 3, color: accentColor),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          slot.subjectName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w500,
                                            fontSize: 12,
                                            color: theme.colorScheme.onSurface,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: badgeBgColor,
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              statusIcon,
                                              size: 9.5,
                                              color: badgeTextColor,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              statusText,
                                              style: TextStyle(
                                                color: badgeTextColor,
                                                fontSize: 8.5,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        EvaIcons.mapOutline,
                                        size: 11,
                                        color: theme.disabledColor,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          '${slot.classroomName} • Jam ke-${slot.slotNumber}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: theme.disabledColor,
                                          ),
                                        ),
                                      ),
                                      if (slot.isAttendanceTaken)
                                        Text(
                                          'Hadir ${slot.presentCount} • S/I ${slot.sickPermitCount} • Alpha ${slot.absentCount}',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w500,
                                            color: slot.absentCount > 0 ? _roseSoft : _emeraldSoft,
                                          ),
                                        ),
                                    ],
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
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 6. KARTU GABUNGAN MINIMALIS: REKAP KELAS (PIE CHART) & SISWA SERING ABSEN
  // ===========================================================================
  Widget _buildClassAndStudentInsightCard() {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Obx(() {
        final isClassTab = _showClassSummaryTab.value;
        final rate = controller.overallSubjectAttendanceRate.value;
        final pres = controller.totalPresentRecordsCount.value;
        final sp = controller.totalSickPermitRecordsCount.value;
        final abs = controller.totalAbsentRecordsCount.value;
        final totRecs = pres + sp + abs;

        final summaries = controller.classSubjectSummaries;
        final alerts = controller.studentAbsenceAlerts;

        final List<PieChartSectionData> pieSections = [];
        if (totRecs == 0) {
          pieSections.add(
            PieChartSectionData(
              value: 1,
              color: theme.dividerColor.withOpacity(0.12),
              radius: 13,
              showTitle: false,
            ),
          );
        } else {
          if (pres > 0) {
            pieSections.add(
              PieChartSectionData(
                value: pres.toDouble(),
                color: _emeraldSoft,
                radius: 14,
                showTitle: false,
              ),
            );
          }
          if (sp > 0) {
            pieSections.add(
              PieChartSectionData(
                value: sp.toDouble(),
                color: _accentBlue,
                radius: 14,
                showTitle: false,
              ),
            );
          }
          if (abs > 0) {
            pieSections.add(
              PieChartSectionData(
                value: abs.toDouble(),
                color: _roseSoft,
                radius: 14,
                showTitle: false,
              ),
            );
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header + Toggle Minimalis ("Per Kelas" | "Siswa Absen")
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Statistik Kelas & Kehadiran Siswa',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildMinimalTabPill(
                      label: 'Per Kelas (${summaries.length})',
                      isSelected: isClassTab,
                      color: _accentBlue,
                      onTap: () => _showClassSummaryTab.value = true,
                    ),
                    const SizedBox(width: 6),
                    _buildMinimalTabPill(
                      label: 'Siswa Absen (${alerts.length})',
                      isSelected: !isClassTab,
                      color: _roseSoft,
                      onTap: () => _showClassSummaryTab.value = false,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Ringkasan Donut Pie Chart Minimalis
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor.withOpacity(0.45),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 62,
                    height: 62,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 19,
                            sections: pieSections,
                          ),
                        ),
                        Text(
                          '${rate.toStringAsFixed(0)}%',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _getScoreColor(rate),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMiniCounterCol(
                          theme,
                          'Hadir',
                          pres.toString(),
                          _emeraldSoft,
                        ),
                        _buildMiniCounterCol(
                          theme,
                          'Sakit/Izin',
                          sp.toString(),
                          _accentBlue,
                        ),
                        _buildMiniCounterCol(
                          theme,
                          'Alpha',
                          abs.toString(),
                          _roseSoft,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Isi Tab (Per Kelas vs Daftar Siswa Pernah Tidak Hadir)
            Expanded(
              child: isClassTab
                  ? (summaries.isEmpty
                        ? Center(
                            child: Text(
                              'Belum ada data kelas yang diampu.',
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.disabledColor,
                              ),
                            ),
                          )
                        : ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            itemCount: summaries.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final item = summaries[idx];
                              final pct = item.attendanceRate;
                              final c = _getScoreColor(pct);

                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.scaffoldBackgroundColor.withOpacity(0.4),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: theme.dividerColor.withOpacity(0.06),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${item.classroomName} • ${item.subjectName}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${pct.toStringAsFixed(0)}%',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: c,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(2),
                                      child: LinearProgressIndicator(
                                        value: (pct / 100.0).clamp(0.0, 1.0),
                                        minHeight: 3.5,
                                        backgroundColor: theme.dividerColor.withOpacity(0.08),
                                        valueColor: AlwaysStoppedAnimation<Color>(c),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          '${item.totalSessionsHeld} Pertemuan • ${item.totalStudentsInClass} Siswa',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            color: theme.disabledColor,
                                          ),
                                        ),
                                        Text(
                                          'Hadir ${item.totalPresentRecords} • S/I ${item.totalSickPermitRecords} • Alpha ${item.totalAbsentRecords}',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            color: theme.disabledColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ))
                  : (alerts.isEmpty
                        ? Center(
                            child: Text(
                              'Semua siswa hadir 100% di kelas yang Anda ajar.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.disabledColor,
                              ),
                            ),
                          )
                        : ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            itemCount: alerts.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 6),
                            itemBuilder: (_, idx) {
                              final a = alerts[idx];
                              final lastDate = a.lastAbsenceDate != null
                                  ? DateFormat(
                                      'dd MMM yyyy',
                                    ).format(a.lastAbsenceDate!)
                                  : '-';

                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.scaffoldBackgroundColor.withOpacity(0.4),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: theme.dividerColor.withOpacity(0.06),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            a.studentName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${a.classroomName} • ${a.subjectName} (Terakhir: $lastDate)',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              color: theme.disabledColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (a.absentCount > 0)
                                      Container(
                                        margin: const EdgeInsets.only(right: 4),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _roseSoft.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                        ),
                                        child: Text(
                                          '${a.absentCount}x Alpha',
                                          style: const TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w600,
                                            color: _roseSoft,
                                          ),
                                        ),
                                      ),
                                    if (a.sickPermitCount > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _amberSoft.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                        ),
                                        child: Text(
                                          '${a.sickPermitCount}x S/I',
                                          style: const TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w500,
                                            color: _amberSoft,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          )),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildMiniCounterCol(
    ThemeData theme,
    String label,
    String value,
    Color color,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(fontSize: 9.5, color: theme.disabledColor),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) controller.updateSelectedDate(picked);
  }

  Widget _buildCalendarSection() {
    final theme = Theme.of(context);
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
                AppHelper.translate('academic_calendar'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              Icon(
                EvaIcons.calendarOutline,
                color: theme.primaryColor,
                size: 15,
              ),
            ],
          ),
          const SizedBox(height: 14),
          const CalendarComponent(),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration(BuildContext context) {
    final theme = Theme.of(context);
    return BoxDecoration(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: theme.dividerColor.withOpacity(0.08),
        width: 1.0,
      ),
      boxShadow: [
        BoxShadow(
          color: theme.shadowColor.withOpacity(0.015),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}

class _StatData {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  _StatData(this.title, this.value, this.subtitle, this.icon, this.color);
}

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

class _MoreMenuSheet extends StatefulWidget {
  final List<QuickMenuItem> menus;
  final Function(int, int) onReorder;
  final Function(String) onMenuTap;
  const _MoreMenuSheet({
    required this.menus,
    required this.onReorder,
    required this.onMenuTap,
  });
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
      height: MediaQuery.of(context).size.height * 0.72,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('all_menus'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => isEditing = !isEditing),
                icon: Icon(
                  isEditing ? EvaIcons.checkmark : EvaIcons.editOutline,
                  size: 14,
                ),
                label: Text(
                  isEditing ? AppHelper.translate('done') : AppHelper.translate('edit'),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: isEditing ? const Color(0xFF51C790) : const Color(0xFF6C91F2),
                ),
              ),
            ],
          ),
          if (isEditing)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                AppHelper.translate(
                  'drag_items_rearrange_arg',
                  args: [limit.toString()],
                ),
                style: TextStyle(
                  color: Theme.of(context).disabledColor,
                  fontSize: 11,
                ),
              ),
            ),
          const Divider(height: 26, thickness: 0.5),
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
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isMobile ? 2 : 5,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 2.6,
      ),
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
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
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
            decoration: BoxDecoration(
              color: item.color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(item.icon, color: item.color, size: 14),
          ),
          title: Text(
            AppHelper.translate(item.translationKey).toTitleCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          subtitle: isInQuickMenu
              ? Text(
                  AppHelper.translate('visible'),
                  style: const TextStyle(color: Colors.green, fontSize: 9),
                )
              : null,
          trailing: const Icon(EvaIcons.menu, color: Colors.grey, size: 18),
        );
      },
    );
  }
}
