// student_dashboard_screen.dart

import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_symbols_icons/symbols.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../../../../utils/services/app_service.dart';
import '../../../institution_attendance/views/attendance_records_screen.dart';
import '../../../institution_attendance/views/barcode_attendance_screen.dart';
import '../../../institution_attendance/views/dynamic_qr_attendance_screen.dart';
import '../../../institution_attendance/views/student_qr_scanner_screen.dart';
import '../../announcement_tile_component.dart';
import '../../polling_tile_component.dart';
import '../components/student_today_attendance_card.dart';
import '../controllers/student_dashboard_controller.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  final controller = Get.put(StudentDashboardController());
  final InstitutionSettingController _settingController = Get.find<InstitutionSettingController>();

  // Tab pada Kartu Statistik Kehadiran (true = Per Mata Pelajaran, false = Absensi Sekolah Bulanan)
  final RxBool _showSubjectAttendanceTab = true.obs;

  // Clean Minimalist Color Palette
  static const Color _accentBlue = Color(0xFF6C91F2);
  static const Color _accentPurple = Color(0xFFA17AF2);
  static const Color _emeraldSoft = Color(0xFF51C790);
  static const Color _amberSoft = Color(0xFFF9AC53);
  static const Color _roseSoft = Color(0xFFFF7E84);

  List<QuickMenuItem> _activeMenuOrder = [];
  bool _isLoadingMenus = true;
  Duration _timeOffset = Duration.zero;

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
      id: 'billing_payment',
      translationKey: 'billing_payment',
      icon: EvaIcons.creditCardOutline,
      color: const Color(0xFFF282B9),
      route: AppUrl.billing,
    ),
    QuickMenuItem(
      id: 'support',
      translationKey: 'support',
      icon: EvaIcons.questionMarkCircleOutline,
      color: const Color(0xFF38B2AC),
      route: AppUrl.support,
    ),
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
        setState(
          () => _timeOffset = internetTimeUtc.difference(
            DateTime.now().toUtc(),
          ),
        );
      }
    } catch (e) {
      debugPrint("Gagal sync waktu internet di dashboard: $e");
    }
  }

  Future<void> _loadMenuOrder() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    List<String>? savedIds = prefs.getStringList('student_quick_menu_order');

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
      'student_quick_menu_order',
      _activeMenuOrder.map((item) => item.id).toList(),
    );
  }

  @override
  void dispose() {
    Get.delete<StudentDashboardController>();
    super.dispose();
  }

  Color _getScoreColor(double score) {
    if (score >= 85) return _emeraldSoft;
    if (score >= 70) return _accentBlue;
    if (score >= 55) return _amberSoft;
    return _roseSoft;
  }

  String _getScoreLabel(double score) {
    if (score >= 85) return "Sangat Baik";
    if (score >= 70) return "Baik";
    if (score >= 55) return "Cukup";
    return "Perlu Ditingkatkan";
  }

  Color _getStatusColor(String status) {
    final s = status.toLowerCase();
    if (s == 'present' || s == 'on_time') return _emeraldSoft;
    if (s == 'sick' || s == 'late' || s == 'early') return _amberSoft;
    if (s == 'permission' || s == 'permit') return _accentBlue;
    if (s == 'absent') return _roseSoft;
    return Colors.grey;
  }

  String _getStatusIndoLabel(String status) {
    final s = status.toLowerCase();
    if (s == 'present' || s == 'on_time') return 'Hadir';
    if (s == 'late') return 'Terlambat';
    if (s == 'sick') return 'Sakit';
    if (s == 'permission' || s == 'permit') return 'Izin';
    if (s == 'absent') return 'Alpha';
    return 'Belum Diabsen';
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
          AppHelper.translate("student_dashboard"),
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          AppHelper.translate("manage_academic_activities"),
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
          const StudentTodayAttendanceCard(),
          _buildCustomOfficerAssignmentSection(context),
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
          SizedBox(height: 390, child: _buildAttendanceSection()),
          const SizedBox(height: 14),
          SizedBox(height: 240, child: _buildPerformanceSection()),
          const SizedBox(height: 14),
          SizedBox(height: 410, child: _buildTimelineSection()),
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
                const Expanded(flex: 5, child: StudentTodayAttendanceCard()),
              ],
            ),
          ),
          _buildCustomOfficerAssignmentSection(context),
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
          SizedBox(
            height: 380,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _buildAttendanceSection()),
                const SizedBox(width: 14),
                Expanded(flex: 2, child: _buildPerformanceSection()),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 1,
                child: SizedBox(height: 500, child: _buildTimelineSection()),
              ),
              const SizedBox(width: 14),
              Expanded(flex: 1, child: _buildCalendarSection()),
            ],
          ),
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
                const Expanded(flex: 6, child: StudentTodayAttendanceCard()),
              ],
            ),
          ),
          _buildCustomOfficerAssignmentSection(context),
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
          SizedBox(
            height: 380,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 6, child: _buildAttendanceSection()),
                const SizedBox(width: 16),
                Expanded(flex: 4, child: _buildPerformanceSection()),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 4,
                child: SizedBox(height: 510, child: _buildTimelineSection()),
              ),
              const SizedBox(width: 16),
              Expanded(flex: 3, child: _buildCalendarSection()),
            ],
          ),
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
              _buildScannerLauncherButton(context),
            ],
          ),
          // Pill Status Ringkas Siswa Hari Ini
          Obx(() {
            final totalClasses = controller.totalClassesSelectedDay.value;
            final needWork = controller.totalNeedToDoCount;
            final missedWork = controller.totalMissedCount;

            String infoText = '${controller.currentClassroomName} • $totalClasses Mapel Hari Ini';
            if (missedWork > 0) {
              infoText = '$totalClasses Mapel Hari Ini • $missedWork Tugas/Kuis Terlewat';
            } else if (needWork > 0) {
              infoText = '$totalClasses Mapel Hari Ini • $needWork Perlu Dikerjakan';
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
                      color: missedWork > 0 ? _roseSoft : (needWork > 0 ? _amberSoft : _emeraldSoft),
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
        onTap: () => AppRoutes.pushGlobalScreen(
          child: const StudentQrScannerScreen(),
        ),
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
                AppHelper.translate("scan_qr_attendance"),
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
  // 🔹 1B. DAFTAR TUGAS PETUGAS CUSTOM ATTENDANCE DI BAWAH TODAY ATTENDANCE CARD
  //        (Mengacu ke CustomAttendanceListScreen: Records, Scan Siswa, & Tampilkan QR)
  // ===========================================================================
  Widget _buildCustomOfficerAssignmentSection(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final subtleBorder = isDark ? Colors.white.withOpacity(0.06) : theme.dividerColor.withOpacity(0.06);

    return Obx(() {
      final sessions = controller.todayOfficerSessions.isNotEmpty ? controller.todayOfficerSessions : controller.assignedOfficerSessions;

      if (sessions.isEmpty) {
        return const SizedBox.shrink();
      }

      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: sessions.map((event) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: event == sessions.last ? 0 : 10,
              ),
              child: _buildOfficerEventCard(
                context,
                event: event,
                theme: theme,
                subtleBorder: subtleBorder,
              ),
            );
          }).toList(),
        ),
      );
    });
  }

  Widget _buildOfficerEventCard(
    BuildContext context, {
    required CustomAttendanceSessionModel event,
    required ThemeData theme,
    required Color subtleBorder,
  }) {
    Color accentColor = const Color(0xFF6366F1);
    IconData categoryIcon = Remix.calendar_event_line;
    if (event.category == 'prayer') {
      accentColor = const Color(0xFF10B981);
      categoryIcon = Remix.sparkling_line;
    } else if (event.category == 'routine') {
      accentColor = const Color(0xFF3B82F6);
      categoryIcon = Remix.sun_line;
    } else if (event.category == 'extracurricular') {
      accentColor = const Color(0xFF8B5CF6);
      categoryIcon = Remix.medal_line;
    }

    final currentUserId = controller.userController.userData.value?.id;
    final currentUserRole = controller.userController.userData.value?.role;
    final bool canActAsOfficer = event.canUserActAsOfficer(
      currentUserId,
      currentUserRole,
    );
    final bool canRecap = controller.canRecapCustomSession(event);
    final String scheduleLabel = event.formattedScheduleLabel;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(categoryIcon, color: accentColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            event.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: theme.colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: (canRecap ? _accentPurple : _accentBlue).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                canRecap ? Remix.shield_check_line : Remix.qr_scan_2_line,
                                size: 11,
                                color: canRecap ? _accentPurple : _accentBlue,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                canRecap
                                    ? AppHelper.translate(
                                        "officer_level_scan_and_recap_short",
                                      )
                                    : AppHelper.translate(
                                        "officer_level_scan_only_short",
                                      ),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: canRecap ? _accentPurple : _accentBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          event.isRecurring ? Remix.repeat_line : (event.isDateRange ? Remix.calendar_2_line : Remix.calendar_event_line),
                          size: 12,
                          color: accentColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            scheduleLabel,
                            style: TextStyle(
                              fontSize: 11,
                              color: accentColor,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildOfficerMetaBadge(
                          icon: Remix.time_line,
                          label: '${event.startTime} - ${event.endTime}',
                          theme: theme,
                          subtleBorder: subtleBorder,
                        ),
                        _buildOfficerMetaBadge(
                          icon: event.requireCheckOut ? Remix.arrow_left_right_line : Remix.checkbox_circle_line,
                          label: event.requireCheckOut ? AppHelper.translate("in_and_out_scan") : AppHelper.translate("single_check_in_only"),
                          theme: theme,
                          subtleBorder: subtleBorder,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ── Tombol Aksi Cepat (Sesuai CustomAttendanceListScreen & TodayAttendanceOverviewCard) ──
          const SizedBox(height: 11),
          Divider(height: 1, color: subtleBorder),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _buildOfficerQuickActionButton(
                  label: AppHelper.translate("records_label"),
                  icon: Remix.bar_chart_box_line,
                  color: const Color(0xFF0EA5E9),
                  onTap: () => AppRoutes.pushGlobalScreen(
                    child: AttendanceRecordsScreen(
                      isEventMode: true,
                      initialSession: event,
                      initialSessionId: event.id,
                    ),
                  ),
                ),
              ),
              if (!event.isClosed && event.allowsTeacherScan && canActAsOfficer) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: _buildOfficerQuickActionButton(
                    label: AppHelper.translate("teacher_scans_student_btn"),
                    icon: Remix.qr_scan_2_line,
                    color: accentColor,
                    onTap: () => AppRoutes.pushGlobalScreen(
                      child: BarcodeAttendanceScreen(
                        eventId: event.id,
                        eventTitle: event.title,
                      ),
                    ),
                  ),
                ),
              ],
              if (!event.isClosed && event.allowsStudentScan && canActAsOfficer) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: _buildOfficerQuickActionButton(
                    label: AppHelper.translate("show_qr_for_student_btn"),
                    icon: Remix.qr_code_line,
                    color: theme.primaryColor,
                    onTap: () => AppRoutes.pushGlobalScreen(
                      child: DynamicQrAttendanceScreen(
                        sessionId: event.id,
                        sessionTitle: event.title,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOfficerMetaBadge({
    required IconData icon,
    required String label,
    required ThemeData theme,
    required Color subtleBorder,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: subtleBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: theme.hintColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: theme.hintColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOfficerQuickActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13.5, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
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
      final totalClasses = controller.totalClassesSelectedDay.value;
      final remClasses = controller.pendingClassesSelectedDay.value;

      final subjRate = controller.performanceMetrics['Attendance'] ?? 100.0;
      final subAbs = controller.totalSubjectAbsentCount.value;
      final subPres = controller.totalSubjectPresentCount.value;

      final needCount = controller.totalNeedToDoCount;
      final missedCount = controller.totalMissedCount;
      final doneCount = controller.completedActivitiesCount.value;

      final stats = [
        _StatData(
          'Jadwal ($dayName)',
          '$totalClasses Mapel',
          '$remClasses sesi tersisa',
          EvaIcons.calendarOutline,
          _accentBlue,
        ),
        _StatData(
          'Kehadiran Mapel',
          '${subjRate.toStringAsFixed(0)}%',
          subAbs > 0 ? '$subPres hadir • $subAbs alpha' : '$subPres sesi hadir',
          EvaIcons.pieChartOutline,
          subAbs > 0 ? _amberSoft : _emeraldSoft,
        ),
        _StatData(
          'Perlu Dikerjakan',
          '$needCount Aktif',
          '${controller.pendingTasks.value} tugas • ${controller.pendingQuizzes.value} kuis',
          EvaIcons.edit2Outline,
          needCount > 0 ? _amberSoft : _emeraldSoft,
        ),
        _StatData(
          'Terlewat / Selesai',
          missedCount > 0 ? '$missedCount Terlewat' : '$doneCount Selesai',
          missedCount > 0 ? '$doneCount sudah dikumpulkan' : '0 tugas/kuis terlewat',
          EvaIcons.checkmarkCircle2Outline,
          missedCount > 0 ? _roseSoft : _accentPurple,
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
        int crossAxisCount = isDesktop ? 5 : (isTablet ? 3 : 2);
        double gridSpacing = 10.0;
        double itemWidth = (constraints.maxWidth - (gridSpacing * (crossAxisCount - 1))) / crossAxisCount;
        int limit = isDesktop ? 9 : 5;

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
      useRootNavigator: true,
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
  // 🔹 4. TUGAS & KUIS SAYA (PERLU DIKERJAKAN, TERLEWAT, & SELESAI)
  // ===========================================================================
  Widget _buildActiveActivitiesSection() {
    final theme = Theme.of(context);
    final isMobile = ResponsiveBuilder.isMobile(context);

    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(16),
      child: Obx(() {
        final filter = controller.activeTaskFilter.value;
        final needCount = controller.totalNeedToDoCount;
        final missedCount = controller.totalMissedCount;
        final doneCount = controller.completedActivitiesCount.value;
        final list = controller.filteredActivities;

        final filterPills = SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildMinimalTabPill(
                label: 'Perlu Dikerjakan ($needCount)',
                isSelected: filter == 'need_to_do',
                color: _amberSoft,
                onTap: () => controller.setTaskFilter('need_to_do'),
              ),
              const SizedBox(width: 6),
              _buildMinimalTabPill(
                label: 'Terlewat ($missedCount)',
                isSelected: filter == 'missed',
                color: _roseSoft,
                highlightWhenNonZero: missedCount > 0,
                onTap: () => controller.setTaskFilter('missed'),
              ),
              const SizedBox(width: 6),
              _buildMinimalTabPill(
                label: 'Selesai ($doneCount)',
                isSelected: filter == 'completed',
                color: _emeraldSoft,
                onTap: () => controller.setTaskFilter('completed'),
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
                      AppHelper.translate("my_due_work"),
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
                      AppHelper.translate("my_due_work"),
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

            if (controller.isLoading.value && controller.activeActivities.isEmpty)
              const SizedBox(
                height: 135,
                child: Center(child: LoadingAnimationWidget()),
              )
            else if (list.isEmpty)
              SizedBox(
                height: 110,
                child: Center(
                  child: Text(
                    filter == 'missed' ? 'Bagus! Tidak ada tugas atau kuis yang terlewat.' : (filter == 'need_to_do' ? 'Semua tugas dan kuis aktif sudah dikerjakan.' : 'Belum ada tugas atau kuis yang selesai.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.disabledColor, fontSize: 11.5),
                  ),
                ),
              )
            else
              SizedBox(
                height: 148,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) => _buildActivityInsightCard(list[index]),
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
    bool highlightWhenNonZero = false,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final bgColor = isSelected ? color.withOpacity(0.1) : (highlightWhenNonZero ? color.withOpacity(0.05) : theme.scaffoldBackgroundColor.withOpacity(0.5));
    final borderColor = isSelected ? color.withOpacity(0.28) : (highlightWhenNonZero ? color.withOpacity(0.2) : theme.dividerColor.withOpacity(0.06));
    final txtColor = isSelected || highlightWhenNonZero ? color : theme.disabledColor;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
            color: txtColor,
          ),
        ),
      ),
    );
  }

  Widget _buildActivityInsightCard(StudentActivityInsight activity) {
    final theme = Theme.of(context);
    final isQuiz = activity.type == ActivityType.quiz;
    final Color typeColor = isQuiz ? _accentPurple : _accentBlue;
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;

    Color statusColor = theme.disabledColor;
    String statusText = 'Batas: ${DateFormat('dd MMM, HH:mm').format(activity.dueDate)}';

    if (activity.isMissed) {
      statusColor = _roseSoft;
      statusText = 'Terlewat (${DateFormat('dd MMM').format(activity.dueDate)})';
    } else if (activity.status == ActivityDueStatus.dueToday) {
      statusColor = _roseSoft;
      statusText = 'Hari Ini, ${DateFormat.Hm().format(activity.dueDate)}';
    } else if (activity.status == ActivityDueStatus.nearDue) {
      statusColor = _amberSoft;
    }

    return InkWell(
      onTap: () => context.push(
        '${AppUrl.classroom}/${activity.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.activityId}',
      ),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 235,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: activity.isMissed ? _roseSoft.withOpacity(0.28) : theme.dividerColor.withOpacity(0.07),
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
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: typeColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Icon(typeIcon, color: typeColor, size: 14),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isQuiz ? 'KUIS' : 'TUGAS',
                        style: TextStyle(
                          color: typeColor,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        statusText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: activity.isMissed ? FontWeight.w500 : FontWeight.w400,
                          fontSize: 9.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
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
            const SizedBox(height: 3),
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
                      activity.subjectName.value,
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
            const Spacer(),
            Obx(() {
              final status = activity.submissionStatus.value;
              final score = activity.scoreText.value;

              Color statusBadgeColor = _amberSoft.withOpacity(0.1);
              Color statusTextColor = _amberSoft;
              String statusLabel = 'Perlu Dikerjakan';
              IconData statusIcon = EvaIcons.alertTriangleOutline;

              if (status == StudentSubmissionStatus.missed || activity.isMissed) {
                statusBadgeColor = _roseSoft.withOpacity(0.1);
                statusTextColor = _roseSoft;
                statusLabel = 'Terlewat / Belum Kumpul';
                statusIcon = EvaIcons.closeCircleOutline;
              } else if (status == StudentSubmissionStatus.rejected) {
                statusBadgeColor = _roseSoft.withOpacity(0.1);
                statusTextColor = _roseSoft;
                statusLabel = 'Perlu Revisi';
                statusIcon = EvaIcons.refreshOutline;
              } else if (status == StudentSubmissionStatus.graded && score != null) {
                statusBadgeColor = _emeraldSoft.withOpacity(0.1);
                statusTextColor = _emeraldSoft;
                statusLabel = 'Nilai: $score';
                statusIcon = EvaIcons.checkmarkCircle2;
              } else if (status == StudentSubmissionStatus.submitted) {
                statusBadgeColor = _accentBlue.withOpacity(0.1);
                statusTextColor = _accentBlue;
                statusLabel = 'Sudah Dikumpulkan';
                statusIcon = EvaIcons.checkmarkCircle2;
              }

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBadgeColor,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, size: 10, color: statusTextColor),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        statusLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: statusTextColor,
                          fontSize: 9,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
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

  // ===========================================================================
  // 🔹 5. STATISTIK KEHADIRAN (PIE CHART + RINCIAN MAPEL & HARI TIDAK HADIR)
  // ===========================================================================
  Widget _buildAttendanceSection() {
    final theme = Theme.of(context);

    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(16),
      child: Obx(() {
        final isSubjectTab = _showSubjectAttendanceTab.value;

        // Data PieChart sesuai tab aktif
        final int pres = isSubjectTab ? controller.totalSubjectPresentCount.value : controller.monthlyPresentDays.value;
        final int secondMetric = isSubjectTab ? (controller.totalSubjectSickCount.value + controller.totalSubjectPermitCount.value) : controller.monthlyLateDays.value;
        final int thirdMetric = isSubjectTab ? 0 : controller.monthlySickPermitDays.value;
        final int abs = isSubjectTab ? controller.totalSubjectAbsentCount.value : controller.monthlyAbsentDays.value;

        final int total = pres + secondMetric + thirdMetric + abs;
        final double rate = isSubjectTab ? (controller.performanceMetrics['Attendance'] ?? 100.0) : controller.monthlySchoolAttendanceRate.value;

        final List<PieChartSectionData> pieSections = [];
        if (total == 0) {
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
          if (secondMetric > 0) {
            pieSections.add(
              PieChartSectionData(
                value: secondMetric.toDouble(),
                color: isSubjectTab ? _accentBlue : _amberSoft,
                radius: 14,
                showTitle: false,
              ),
            );
          }
          if (thirdMetric > 0) {
            pieSections.add(
              PieChartSectionData(
                value: thirdMetric.toDouble(),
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

        final subjList = controller.subjectAttendanceSummaries;
        final schoolNonPresent = controller.monthlySchoolNonPresentDays;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Statistik & Riwayat Kehadiran',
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
                      label: 'Per Mapel',
                      isSelected: isSubjectTab,
                      color: _accentBlue,
                      onTap: () => _showSubjectAttendanceTab.value = true,
                    ),
                    const SizedBox(width: 6),
                    _buildMinimalTabPill(
                      label: 'Absensi Sekolah',
                      isSelected: !isSubjectTab,
                      color: _emeraldSoft,
                      onTap: () => _showSubjectAttendanceTab.value = false,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Donut Pie Chart Minimalis + Counter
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
                        if (!isSubjectTab)
                          _buildMiniCounterCol(
                            theme,
                            'Terlambat',
                            secondMetric.toString(),
                            _amberSoft,
                          ),
                        _buildMiniCounterCol(
                          theme,
                          'Sakit/Izin',
                          (isSubjectTab ? secondMetric : thirdMetric).toString(),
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
            const SizedBox(height: 10),

            // Daftar Rincian (Per Mapel beserta Tanggal Tidak Hadir vs Hari Tidak Hadir Sekolah)
            Expanded(
              child: isSubjectTab
                  ? (subjList.isEmpty
                        ? Center(
                            child: Text(
                              'Belum ada data kehadiran mata pelajaran.',
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.disabledColor,
                              ),
                            ),
                          )
                        : ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            itemCount: subjList.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 7),
                            itemBuilder: (_, idx) {
                              final item = subjList[idx];
                              final pct = item.attendancePercentage;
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
                                    color: item.absentCount > 0 ? _roseSoft.withOpacity(0.22) : theme.dividerColor.withOpacity(0.06),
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
                                            item.subjectName,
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
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(2),
                                      child: LinearProgressIndicator(
                                        value: (pct / 100.0).clamp(0.0, 1.0),
                                        minHeight: 3.5,
                                        backgroundColor: theme.dividerColor.withOpacity(0.08),
                                        valueColor: AlwaysStoppedAnimation<Color>(c),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          '${item.totalSessions} Sesi Pertemuan',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            color: theme.disabledColor,
                                          ),
                                        ),
                                        Text(
                                          'Hadir ${item.presentCount} • S/I ${item.sickCount + item.permissionCount} • Alpha ${item.absentCount}',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            color: theme.disabledColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (item.absenceRecords.isNotEmpty) ...[
                                      const SizedBox(height: 5),
                                      Wrap(
                                        spacing: 5,
                                        runSpacing: 4,
                                        children: item.absenceRecords.take(3).map((absRec) {
                                          final ac = _getStatusColor(
                                            absRec.status,
                                          );
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: ac.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '${_getStatusIndoLabel(absRec.status)}: ${DateFormat('EEE, dd MMM').format(absRec.date)}',
                                              style: TextStyle(
                                                fontSize: 8.5,
                                                fontWeight: FontWeight.w500,
                                                color: ac,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ))
                  : (schoolNonPresent.isEmpty
                        ? Center(
                            child: Text(
                              'Anda selalu hadir tepat waktu di sekolah bulan ini.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.disabledColor,
                              ),
                            ),
                          )
                        : ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            itemCount: schoolNonPresent.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 6),
                            itemBuilder: (_, idx) {
                              final item = schoolNonPresent[idx];
                              final c = _getStatusColor(item.status);
                              final inStr = item.checkInTime != null ? ' • Masuk ${DateFormat('HH:mm').format(item.checkInTime!)}' : '';
                              final noteStr = (item.note ?? '').isNotEmpty ? ' (${item.note})' : '';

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
                                      child: Text(
                                        '${DateFormat('EEEE, dd MMM yyyy').format(item.date)}$inStr$noteStr',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        _getStatusIndoLabel(item.status),
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w500,
                                          color: c,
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

  // ===========================================================================
  // 🔹 6. RINGKASAN PERFORMA AKADEMIK (CLEAN MINIMALIST)
  // ===========================================================================
  Widget _buildPerformanceSection() {
    final theme = Theme.of(context);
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
              Expanded(
                child: Text(
                  AppHelper.translate("performance_overview"),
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
                EvaIcons.barChart2Outline,
                color: theme.primaryColor,
                size: 15,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: Obx(() {
              final metrics = controller.performanceMetrics;
              final attendance = metrics['Attendance'] ?? 100.0;
              final quiz = metrics['Quiz'] ?? 100.0;
              final task = metrics['Task'] ?? 100.0;
              final double overallScore = (attendance + quiz + task) / 3;
              final Color scoreColor = _getScoreColor(overallScore);

              return Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 88,
                          width: 88,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                height: 82,
                                width: 82,
                                child: CircularProgressIndicator(
                                  value: (overallScore / 100).clamp(0.0, 1.0),
                                  strokeWidth: 6.5,
                                  backgroundColor: theme.dividerColor.withOpacity(0.08),
                                  strokeCap: StrokeCap.round,
                                  color: scoreColor,
                                ),
                              ),
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '${overallScore.toStringAsFixed(0)}%',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                      color: scoreColor,
                                    ),
                                  ),
                                  Text(
                                    AppHelper.translate("avg"),
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: theme.disabledColor,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: scoreColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _getScoreLabel(overallScore),
                            style: TextStyle(
                              color: scoreColor,
                              fontWeight: FontWeight.w500,
                              fontSize: 9.5,
                            ),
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
                        _buildMetricRow(
                          "Kehadiran Kelas",
                          attendance,
                          EvaIcons.personOutline,
                          _accentBlue,
                        ),
                        const SizedBox(height: 12),
                        _buildMetricRow(
                          "Nilai Kuis",
                          quiz,
                          EvaIcons.questionMarkCircleOutline,
                          _amberSoft,
                        ),
                        const SizedBox(height: 12),
                        _buildMetricRow(
                          "Nilai Tugas",
                          task,
                          EvaIcons.edit2Outline,
                          _accentPurple,
                        ),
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

  Widget _buildMetricRow(
    String label,
    double value,
    IconData icon,
    Color color,
  ) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: theme.disabledColor),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w400,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            Text(
              "${value.toStringAsFixed(0)}%",
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        LinearProgressIndicator(
          value: (value / 100).clamp(0.0, 1.0),
          backgroundColor: color.withOpacity(0.08),
          color: color,
          minHeight: 4,
          borderRadius: BorderRadius.circular(2),
        ),
      ],
    );
  }

  // ===========================================================================
  // 🔹 7. JADWAL PELAJARAN HARIAN (TIMELINE MINIMALIS)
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
                    AppHelper.translate('my_schedule').toTitleCase(),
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
                        Symbols.event_busy_rounded,
                        size: 38,
                        color: theme.disabledColor.withOpacity(0.3),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppHelper.translate("no_classes_scheduled"),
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
      statusText = "Sedang Berlangsung";
      statusIcon = EvaIcons.radioButtonOn;
    } else if (slot.status == ScheduleStatus.passed) {
      accentColor = theme.disabledColor;
      badgeBgColor = theme.dividerColor.withOpacity(0.06);
      badgeTextColor = theme.disabledColor;
      statusText = "Selesai";
      statusIcon = EvaIcons.checkmarkCircle2;
    } else {
      accentColor = theme.disabledColor.withOpacity(0.45);
      badgeBgColor = theme.scaffoldBackgroundColor;
      badgeTextColor = theme.disabledColor;
      statusText = "Akan Datang";
      statusIcon = EvaIcons.clockOutline;
    }

    if (slot.isAttendanceTaken) {
      final status = slot.attendanceStatus?.toLowerCase() ?? 'unknown';

      if (status == 'present') {
        badgeBgColor = _emeraldSoft.withOpacity(0.1);
        badgeTextColor = _emeraldSoft;
        statusText = "Hadir";
        statusIcon = EvaIcons.checkmarkCircle2;
        accentColor = _emeraldSoft;
      } else if (status == 'absent') {
        badgeBgColor = _roseSoft.withOpacity(0.1);
        badgeTextColor = _roseSoft;
        statusText = "Alpha";
        statusIcon = EvaIcons.closeCircleOutline;
        accentColor = _roseSoft;
      } else if (status == 'sick') {
        badgeBgColor = _amberSoft.withOpacity(0.1);
        badgeTextColor = _amberSoft;
        statusText = "Sakit";
        statusIcon = Icons.sick_outlined;
        accentColor = _amberSoft;
      } else if (status == 'permit' || status == 'permission') {
        badgeBgColor = _accentBlue.withOpacity(0.1);
        badgeTextColor = _accentBlue;
        statusText = "Izin";
        statusIcon = Icons.assignment_ind_outlined;
        accentColor = _accentBlue;
      }
    }

    final double cardOpacity = (slot.status == ScheduleStatus.passed) ? 0.72 : 1.0;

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
                                const SizedBox(height: 3),
                                Text(
                                  'Jam ke-${slot.slotNumber} • ${slot.classroomName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: theme.disabledColor,
                                  ),
                                ),
                                if ((slot.note ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Catatan: ${slot.note}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontStyle: FontStyle.italic,
                                      color: theme.colorScheme.onSurface.withOpacity(0.75),
                                    ),
                                  ),
                                ],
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
                AppHelper.translate("academic_calendar"),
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
                AppHelper.translate("all_menus"),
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
                  isEditing ? "Done" : "Edit",
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: isEditing ? const Color(0xFF51C790) : Theme.of(context).primaryColor,
                ),
              ),
            ],
          ),
          if (isEditing)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                AppHelper.translate(
                  "drag_rearrange_quick_menu",
                  args: [limit.toString()],
                ),
                style: TextStyle(
                  color: Theme.of(context).disabledColor,
                  fontSize: 11,
                ),
              ),
            ),
          Divider(
            height: 26,
            thickness: 0.5,
            color: Theme.of(context).dividerColor,
          ),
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
                  AppHelper.translate("visible_quick_menu"),
                  style: const TextStyle(color: Colors.green, fontSize: 9),
                )
              : null,
          trailing: const Icon(
            EvaIcons.menu2Outline,
            color: Colors.grey,
            size: 18,
          ),
        );
      },
    );
  }
}
