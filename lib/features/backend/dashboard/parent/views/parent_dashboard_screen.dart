// parent_dashboard_screen.dart

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/features/backend/dashboard/calendar_component.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../announcement_tile_component.dart';
import '../../polling_tile_component.dart';
import '../controllers/parent_dashboard_controller.dart';

class ParentDashboardScreen extends StatefulWidget {
  const ParentDashboardScreen({super.key});

  @override
  State<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends State<ParentDashboardScreen> {
  final controller = Get.put(ParentDashboardController());

  // Modern Soft Color Palette
  static const Color _primarySoft = Color(0xFF5B8DEF);
  static const Color _indigoSoft = Color(0xFF6366F1);
  static const Color _emeraldSoft = Color(0xFF23C16B);
  static const Color _amberSoft = Color(0xFFF59E0B);
  static const Color _roseSoft = Color(0xFFE56A63);

  final List<QuickMenuItem> _parentMenus = [
    QuickMenuItem(
      id: 'classroom',
      translationKey: 'classroom',
      icon: Remix.inbox_2_line,
      color: const Color(0xFF5B8DEF),
      route: AppUrl.classroom,
    ),
    QuickMenuItem(
      id: 'daily_attendance_report',
      translationKey: 'daily_attendance_report',
      icon: Remix.calendar_check_line,
      color: const Color(0xFF6366F1),
      route: AppUrl.institutionAttendanceReport,
    ),
    QuickMenuItem(
      id: 'forum',
      translationKey: 'forum',
      icon: Remix.chat_3_line,
      color: const Color(0xFFE56A63),
      route: AppUrl.forum,
    ),
    QuickMenuItem(
      id: 'billing_payment',
      translationKey: 'billing_payment',
      icon: Remix.bank_card_line,
      color: const Color(0xFF23C16B),
      route: AppUrl.billing,
    ),
    QuickMenuItem(
      id: 'support',
      translationKey: 'support',
      icon: Remix.customer_service_2_line,
      color: const Color(0xFF38B2AC),
      route: AppUrl.support,
    ),
  ];

  @override
  void dispose() {
    Get.delete<ParentDashboardController>();
    super.dispose();
  }

  Color _getStatusColor(String status) {
    final s = status.toLowerCase();
    if (s == 'present' || s == 'on_time') return _emeraldSoft;
    if (s == 'late' || s == 'early' || s == 'late_and_early' || s == 'sick') {
      return _amberSoft;
    }
    if (s == 'permission') return _primarySoft;
    if (s == 'absent') return _roseSoft;
    return Colors.grey;
  }

  String _getStatusIndoLabel(String status) {
    final s = status.toLowerCase();
    if (s == 'present' || s == 'on_time') return 'Hadir';
    if (s == 'late') return 'Terlambat';
    if (s == 'early') return 'Pulang Cepat';
    if (s == 'late_and_early') return 'Telat & Pulang Cepat';
    if (s == 'sick') return 'Sakit';
    if (s == 'permission') return 'Izin';
    if (s == 'absent') return 'Tanpa Ket. (Alpha)';
    if (s == 'holiday') return 'Hari Libur';
    return 'Belum Absen';
  }

  Color _getScoreColor(double score) {
    if (score >= 80) return _emeraldSoft;
    if (score >= 65) return _primarySoft;
    if (score >= 50) return _amberSoft;
    return _roseSoft;
  }

  String _getScorePredicateLabel(double score) {
    if (score >= 85) return 'Sangat Baik';
    if (score >= 70) return 'Baik';
    if (score >= 55) return 'Cukup';
    return 'Perlu Perhatian';
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SizedBox.expand(
        child: Container(
          constraints: BoxConstraints(
            minHeight: MediaQuery.of(context).size.height,
          ),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(20)),
            border: isDesktop
                ? Border.all(
                    color: theme.dividerColor.withOpacity(0.06),
                    width: 1.0,
                  )
                : null,
          ),
          child: ClipRRect(
            borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(20)),
            child: Obx(() {
              if (controller.isLoadingChildren.value) {
                return const Center(child: LoadingAnimationWidget());
              }
              if (controller.myChildren.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Remix.parent_line,
                        size: 42,
                        color: theme.disabledColor.withOpacity(0.4),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        AppHelper.translate('no_students_linked'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: theme.disabledColor,
                        ),
                      ),
                    ],
                  ),
                );
              }

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 12 : 22,
                  vertical: isMobile ? 12 : 18,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. HEADER & PEMILIH ANAK (ANTI-OFFSIDE DI MOBILE)
                    _buildCompactHeaderAndChildrenStrip(theme, isMobile),
                    const SizedBox(height: 10),

                    // 2. BANNER KALIMAT RINGKASAN HARI INI (LANGSUNG PAHAM UNTUK ORANG TUA)
                    _buildParentFriendlyTodayBanner(theme, isMobile),
                    const SizedBox(height: 10),

                    // 3. FILTER KATEGORI LAPORAN
                    _buildSectionFocusBar(theme),
                    const SizedBox(height: 12),

                    if (controller.isLoadingDashboard.value)
                      const SizedBox(
                        height: 280,
                        child: Center(child: LoadingAnimationWidget()),
                      )
                    else
                      _buildUnifiedDashboardBody(theme, isMobile, isDesktop),
                  ],
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 HELPER HEADER KARTU ANTI-OFFSIDE (RESPONSIVE UNTUK MOBILE & DESKTOP)
  // ===========================================================================
  Widget _buildResponsiveCardHeader({
    required ThemeData theme,
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    Widget? trailing,
    bool stackTrailingOnMobile = false,
    required bool isMobile,
  }) {
    if (isMobile && stackTrailingOnMobile && trailing != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, size: 13, color: iconColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w400,
                          color: theme.disabledColor,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight, child: trailing),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 13, color: iconColor),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w400,
                    color: theme.disabledColor,
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing,
        ],
      ],
    );
  }

  // ===========================================================================
  // 🔹 1. HEADER & PEMILIH ANAK (SEAMLESS MULTI-CHILD STRIP)
  // ===========================================================================
  Widget _buildCompactHeaderAndChildrenStrip(ThemeData theme, bool isMobile) {
    return Obx(() {
      final selected = controller.selectedChild.value;
      final overviews = controller.childrenOverviews;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Laporan Perkembangan Anak',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Pantau kehadiran sekolah, jam pelajaran, nilai, dan tugas anak',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w400,
                        color: theme.disabledColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (overviews.length > 1) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => _showStudentSwitchModal(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 28,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _primarySoft.withOpacity(0.2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Remix.group_line,
                          size: 12,
                          color: _primarySoft,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Pilih Anak (${overviews.length})',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: _primarySoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),

          // DERETAN PILL ANAK
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: overviews.map((ov) {
                final bool isSelected = ov.student.id == selected?.id;
                final Color stColor = _getStatusColor(ov.todayStatus);

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => controller.selectChild(ov.student),
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? _primarySoft.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.45),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? _primarySoft.withOpacity(0.35) : theme.dividerColor.withOpacity(0.08),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            children: [
                              ImageWidget(
                                imageUrl: ov.student.image ?? '',
                                width: 30,
                                height: 30,
                                borderRadius: 15,
                                initial: AppHelper.getInitials(ov.student.name),
                                bgColor: AppHelper.getBgImageColor(
                                  ov.student.id,
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 8.5,
                                  height: 8.5,
                                  decoration: BoxDecoration(
                                    color: stColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: theme.cardColor,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: isMobile ? 115 : 145,
                                    ),
                                    child: Text(
                                      ov.student.name ?? 'Siswa',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: isSelected ? _primarySoft : theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.dividerColor.withOpacity(
                                        0.08,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      ov.classroomName,
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w500,
                                        color: theme.disabledColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Hari ini: ${ov.todayStatusLabel}',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w400,
                                  color: stColor,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      );
    });
  }

  // ===========================================================================
  // 🔹 2. BANNER KALIMAT RINGKASAN HARI INI (AGAR ORANG TUA LANGSUNG PAHAM)
  // ===========================================================================
  Widget _buildParentFriendlyTodayBanner(ThemeData theme, bool isMobile) {
    return Obx(() {
      final selected = controller.selectedChild.value;
      if (selected == null) return const SizedBox.shrink();

      final ov = controller.childrenOverviews.firstWhereOrNull(
        (e) => e.student.id == selected.id,
      );

      final childName = selected.name ?? 'Anak Anda';
      final className = ov?.classroomName ?? controller.currentClassroomName;
      final todaySt = ov?.todayStatus ?? 'not_yet';
      final stColor = _getStatusColor(todaySt);

      final totalClasses = controller.totalClassesSelectedDay.value;
      final needWork = controller.totalNeedToDoCount;
      final missedWork = controller.totalMissedCount;

      String workInfo = '$needWork tugas/kuis perlu dikerjakan';
      if (missedWork > 0) {
        workInfo += ' • $missedWork terlewat';
      }

      String headline;
      String detailLine;
      IconData bannerIcon;

      if (todaySt == 'present') {
        final inTime = ov?.checkInTime != null ? DateFormat('HH:mm').format(ov!.checkInTime!) : '-';
        final outTime = ov?.checkOutTime != null ? ' • Pulang ${DateFormat('HH:mm').format(ov!.checkOutTime!)}' : '';
        headline = '$childName ($className) sudah hadir di sekolah hari ini';
        detailLine = 'Masuk pukul $inTime (Tepat Waktu)$outTime • $totalClasses mapel hari ini • $workInfo';
        bannerIcon = Remix.checkbox_circle_line;
      } else if (todaySt == 'late') {
        final inTime = ov?.checkInTime != null ? DateFormat('HH:mm').format(ov!.checkInTime!) : '-';
        headline = '$childName ($className) hadir di sekolah (Terlambat)';
        detailLine = 'Tercatat masuk pukul $inTime • $totalClasses mapel hari ini • $workInfo';
        bannerIcon = Remix.time_line;
      } else if (todaySt == 'sick' || todaySt == 'permission') {
        final label = todaySt == 'sick' ? 'Sakit' : 'Izin';
        headline = '$childName ($className) tercatat $label hari ini';
        detailLine = 'Jadwal hari ini: $totalClasses mapel • $workInfo';
        bannerIcon = Remix.information_line;
      } else if (todaySt == 'absent') {
        headline = '$childName ($className) tercatat Tanpa Keterangan (Alpha) hari ini';
        detailLine = 'Silakan periksa rincian absensi sekolah • $workInfo';
        bannerIcon = Remix.error_warning_line;
      } else {
        headline = '$childName ($className) belum tercatat absen masuk hari ini';
        detailLine = 'Jadwal hari ini: $totalClasses mapel • $workInfo';
        bannerIcon = Remix.calendar_event_line;
      }

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: stColor.withOpacity(0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: stColor.withOpacity(0.2)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(bannerIcon, size: 16, color: stColor),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    headline,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 1.5),
                  Text(
                    detailLine,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w400,
                      color: theme.disabledColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  // ===========================================================================
  // 🔹 3. FILTER KATEGORI LAPORAN
  // ===========================================================================
  Widget _buildSectionFocusBar(ThemeData theme) {
    return Obx(() {
      final sec = controller.activeDashboardSection.value;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildFocusChip(
              icon: Remix.apps_2_line,
              label: 'Semua Laporan',
              isSelected: sec == 'all',
              onTap: () => controller.setDashboardSection('all'),
            ),
            const SizedBox(width: 6),
            _buildFocusChip(
              icon: Remix.fingerprint_line,
              label: 'Absensi Sekolah',
              isSelected: sec == 'institution_attendance',
              onTap: () => controller.setDashboardSection('institution_attendance'),
            ),
            const SizedBox(width: 6),
            _buildFocusChip(
              icon: Remix.book_open_line,
              label: 'Jadwal & Mapel',
              isSelected: sec == 'subject_attendance',
              onTap: () => controller.setDashboardSection('subject_attendance'),
            ),
            const SizedBox(width: 6),
            _buildFocusChip(
              icon: Remix.bar_chart_2_line,
              label: 'Nilai & Tugas',
              isSelected: sec == 'academics',
              onTap: () => controller.setDashboardSection('academics'),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildFocusChip({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 29,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isSelected ? _primarySoft.withOpacity(0.1) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? _primarySoft.withOpacity(0.3) : theme.dividerColor.withOpacity(0.07),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 12,
              color: isSelected ? _primarySoft : theme.disabledColor,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                color: isSelected ? _primarySoft : theme.colorScheme.onSurface.withOpacity(0.75),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 4. UNIFIED DASHBOARD BODY
  // ===========================================================================
  Widget _buildUnifiedDashboardBody(
    ThemeData theme,
    bool isMobile,
    bool isDesktop,
  ) {
    return Obx(() {
      final sec = controller.activeDashboardSection.value;
      final showAll = sec == 'all';

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A. 4 RINGKASAN UTAMA (ANTI-OVERFLOW DI MOBILE & DESKTOP)
          _buildComprehensiveKpiRow(theme, isMobile),
          const SizedBox(height: 12),

          // B. SEKSI 1: ABSENSI MASUK/PULANG & PIE CHART REKAP BULANAN + HARI ABSEN
          if (showAll || sec == 'institution_attendance') ...[
            if (isDesktop)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 5,
                      child: _buildLiveAttendanceRecordCard(theme, isMobile),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 6,
                      child: _buildMonthlyInstitutionAttendanceCard(
                        theme,
                        isMobile,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              _buildLiveAttendanceRecordCard(theme, isMobile),
              const SizedBox(height: 12),
              _buildMonthlyInstitutionAttendanceCard(theme, isMobile),
            ],
            const SizedBox(height: 12),
          ],

          // C. SEKSI 2: JADWAL HARI INI, KEHADIRAN PER MAPEL (DENGAN INFO ABSEN), & CATATAN GURU
          if (showAll || sec == 'subject_attendance') ...[
            if (isDesktop)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 5,
                      child: _buildDailyScheduleAndSlotAttendanceCard(
                        theme,
                        isMobile,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 6,
                      child: _buildSubjectAttendanceBreakdownCard(
                        theme,
                        isMobile,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              _buildDailyScheduleAndSlotAttendanceCard(theme, isMobile),
              const SizedBox(height: 12),
              _buildSubjectAttendanceBreakdownCard(theme, isMobile),
            ],
            const SizedBox(height: 12),
            _buildWeeklySubjectAttendanceLogCard(theme, isMobile),
            const SizedBox(height: 12),
          ],

          // D. SEKSI 3: NILAI AKADEMIK, TUGAS/KUIS (PERLU DIKERJAKAN & TERLEWAT), MENU CEPAT
          if (showAll || sec == 'academics') ...[
            if (isDesktop)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 4,
                      child: _buildPerformanceSection(theme, isMobile),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 6,
                      child: _buildActiveActivitiesSection(theme, isMobile),
                    ),
                  ],
                ),
              )
            else ...[
              _buildPerformanceSection(theme, isMobile),
              const SizedBox(height: 12),
              _buildActiveActivitiesSection(theme, isMobile),
            ],
            const SizedBox(height: 12),
            _buildQuickMenuGrid(context),
            const SizedBox(height: 12),
            AnnouncementTilePage(),
            const SizedBox(height: 10),
            const PollingTileComponent(),
            const SizedBox(height: 12),
            _buildCalendarSection(isMobile),
          ],
        ],
      );
    });
  }

  // ===========================================================================
  // 🔹 A. 4 KARTU RINGKASAN UTAMA (MENGGUNAKAN ROW FLEKSIBEL AGAR ANTI-OFFSIDE)
  // ===========================================================================
  Widget _buildComprehensiveKpiRow(ThemeData theme, bool isMobile) {
    return Obx(() {
      final instRate = controller.monthlyAttendanceRate.value;
      final subjRate = controller.performanceMetrics['Attendance'] ?? 100.0;
      final quizRate = controller.performanceMetrics['Quiz'] ?? 100.0;
      final taskRate = controller.performanceMetrics['Task'] ?? 100.0;
      final academicAvg = (quizRate + taskRate) / 2.0;

      final needCount = controller.totalNeedToDoCount;
      final missedCount = controller.totalMissedCount;
      final subAbsCount = controller.totalSubjectAbsentCount.value;
      final instAbsCount = controller.monthlyAbsentDays.value;

      final card1 = _buildKpiStatTile(
        theme: theme,
        title: 'Absensi Sekolah',
        value: '${instRate.toStringAsFixed(0)}%',
        subtitle: instAbsCount > 0 ? '${controller.monthlyPresentDays.value} Hadir • $instAbsCount Alpha' : '${controller.monthlyPresentDays.value} Hadir • ${controller.monthlyLateDays.value} Telat',
        icon: Remix.building_4_line,
        color: instAbsCount > 0 ? _roseSoft : _emeraldSoft,
      );
      final card2 = _buildKpiStatTile(
        theme: theme,
        title: 'Hadir Pelajaran',
        value: '${subjRate.toStringAsFixed(0)}%',
        subtitle: subAbsCount > 0 ? '$subAbsCount Alpha dari ${controller.totalSubjectSessionsCount.value} Sesi' : '${controller.totalSubjectPresentCount.value}/${controller.totalSubjectSessionsCount.value} Sesi Hadir',
        icon: Remix.book_read_line,
        color: subAbsCount > 0 ? _amberSoft : _primarySoft,
      );
      final card3 = _buildKpiStatTile(
        theme: theme,
        title: 'Rata-rata Nilai',
        value: academicAvg.toStringAsFixed(0),
        subtitle: 'Kuis ${quizRate.toStringAsFixed(0)} • Tugas ${taskRate.toStringAsFixed(0)}',
        icon: Remix.award_line,
        color: _indigoSoft,
      );
      final card4 = _buildKpiStatTile(
        theme: theme,
        title: 'Tugas & Kuis',
        value: '$needCount Perlu',
        subtitle: missedCount > 0 ? '$missedCount Terlewat • ${controller.completedActivitiesCount.value} Selesai' : '0 Terlewat • ${controller.completedActivitiesCount.value} Selesai',
        icon: Remix.todo_line,
        color: missedCount > 0 ? _roseSoft : (needCount > 0 ? _amberSoft : _emeraldSoft),
      );

      if (isMobile) {
        return Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: card1),
                  const SizedBox(width: 8),
                  Expanded(child: card2),
                ],
              ),
            ),
            const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: card3),
                  const SizedBox(width: 8),
                  Expanded(child: card4),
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
            Expanded(child: card1),
            const SizedBox(width: 10),
            Expanded(child: card2),
            const SizedBox(width: 10),
            Expanded(child: card3),
            const SizedBox(width: 10),
            Expanded(child: card4),
          ],
        ),
      );
    });
  }

  Widget _buildKpiStatTile({
    required ThemeData theme,
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: _cardDecoration(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 14),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: theme.disabledColor,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w400,
                    color: theme.disabledColor.withOpacity(0.85),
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
  // 🔹 B1. ABSENSI MASUK & PULANG SEKOLAH (CHECK-IN / CHECK-OUT)
  // ===========================================================================
  Widget _buildLiveAttendanceRecordCard(ThemeData theme, bool isMobile) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context),
      child: Obx(() {
        final recDate = controller.selectedRecordDate.value;
        final isLoading = controller.isLoadingAttendanceRecord.value;
        final rec = controller.currentAttendanceRecord.value;
        final sessions = controller.availableRecordSessions;
        final selectedSessId = controller.selectedRecordSessionId.value;

        final dateControl = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () => controller.stepAttendanceRecordDate(-1),
              borderRadius: BorderRadius.circular(6),
              child: const Padding(
                padding: EdgeInsets.all(3),
                child: Icon(Remix.arrow_left_s_line, size: 15),
              ),
            ),
            InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: recDate,
                  firstDate: DateTime(2022),
                  lastDate: DateTime(2030),
                );
                if (picked != null) {
                  controller.changeAttendanceRecordDate(picked);
                }
              },
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Remix.calendar_line,
                      size: 11,
                      color: _primarySoft,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      DateFormat(isMobile ? 'dd MMM yy' : 'dd MMM yyyy').format(
                        recDate,
                      ),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: _primarySoft,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            InkWell(
              onTap: () => controller.stepAttendanceRecordDate(1),
              borderRadius: BorderRadius.circular(6),
              child: const Padding(
                padding: EdgeInsets.all(3),
                child: Icon(Remix.arrow_right_s_line, size: 15),
              ),
            ),
          ],
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildResponsiveCardHeader(
              theme: theme,
              icon: Remix.fingerprint_line,
              iconColor: _primarySoft,
              title: 'Absensi Masuk & Pulang',
              subtitle: 'Jam kedatangan & kepulangan anak di sekolah',
              trailing: dateControl,
              isMobile: isMobile,
            ),

            if (sessions.length > 1) ...[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: sessions.map((s) {
                    final bool active = s.id == selectedSessId;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        onTap: () => controller.changeAttendanceRecordSession(s.id),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? _indigoSoft.withOpacity(0.1)
                                : theme.scaffoldBackgroundColor.withOpacity(
                                    0.5,
                                  ),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: active ? _indigoSoft.withOpacity(0.3) : Colors.transparent,
                            ),
                          ),
                          child: Text(
                            s.title,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: active ? _indigoSoft : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
            const SizedBox(height: 10),

            if (isLoading)
              const SizedBox(
                height: 120,
                child: Center(child: LoadingAnimationWidget()),
              )
            else if (rec == null)
              const SizedBox(
                height: 120,
                child: Center(
                  child: Text(
                    'Data absensi tidak tersedia',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              )
            else if (rec.isHoliday)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _primarySoft.withOpacity(0.15)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Remix.calendar_check_line,
                      size: 18,
                      color: _primarySoft,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rec.sessionTitle,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            rec.holidayMessage,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: theme.disabledColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              // Baris Status Harian
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: _getStatusColor(rec.status).withOpacity(0.06),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _getStatusColor(rec.status).withOpacity(0.18),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Status ${DateFormat('EEEE, dd MMM yyyy').format(rec.date)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _getStatusColor(rec.status).withOpacity(0.14),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        _getStatusIndoLabel(rec.status),
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: _getStatusColor(rec.status),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // 2 Kotak Jam Masuk & Jam Pulang
              Row(
                children: [
                  Expanded(
                    child: _buildCheckInOutBox(
                      theme: theme,
                      title: 'Jam Masuk',
                      timeText: rec.checkInTime != null ? DateFormat('HH:mm').format(rec.checkInTime!) : '--:--',
                      badgeText: rec.checkInTime != null ? (rec.isLateIn ? 'Terlambat' : 'Tepat Waktu') : 'Belum Masuk',
                      badgeColor: rec.checkInTime != null ? (rec.isLateIn ? _amberSoft : _emeraldSoft) : theme.disabledColor,
                      icon: Remix.login_circle_line,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildCheckInOutBox(
                      theme: theme,
                      title: 'Jam Pulang',
                      timeText: rec.checkOutTime != null ? DateFormat('HH:mm').format(rec.checkOutTime!) : '--:--',
                      badgeText: rec.checkOutTime != null ? (rec.isEarlyOut ? 'Pulang Cepat' : 'Tepat Waktu') : 'Belum Pulang',
                      badgeColor: rec.checkOutTime != null ? (rec.isEarlyOut ? _amberSoft : _emeraldSoft) : theme.disabledColor,
                      icon: Remix.logout_circle_r_line,
                    ),
                  ),
                ],
              ),
              if ((rec.note ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _amberSoft.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Keterangan: ${rec.note}',
                    style: TextStyle(
                      fontSize: 10,
                      fontStyle: FontStyle.italic,
                      color: theme.colorScheme.onSurface.withOpacity(0.8),
                    ),
                  ),
                ),
              ],
            ],

            // Riwayat Masuk & Pulang Terbaru Bulan Ini
            const SizedBox(height: 12),
            Text(
              'Riwayat Masuk & Pulang Terbaru',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: theme.disabledColor,
              ),
            ),
            const SizedBox(height: 6),
            if (controller.recentAttendanceRecords.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Belum ada riwayat absensi sekolah pada bulan ini.',
                  style: TextStyle(fontSize: 10.5, color: theme.disabledColor),
                ),
              )
            else
              SizedBox(
                height: 115,
                child: ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  itemCount: controller.recentAttendanceRecords.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 4),
                  itemBuilder: (_, idx) {
                    final item = controller.recentAttendanceRecords[idx];
                    final c = _getStatusColor(item.status);
                    final inStr = item.checkInTime != null ? DateFormat('HH:mm').format(item.checkInTime!) : '--:--';
                    final outStr = item.checkOutTime != null ? DateFormat('HH:mm').format(item.checkOutTime!) : '--:--';
                    return InkWell(
                      onTap: () => controller.changeAttendanceRecordDate(item.date),
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: theme.scaffoldBackgroundColor.withOpacity(0.4),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(
                                DateFormat('EEE, dd MMM').format(item.date),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 4,
                              child: Text(
                                'Masuk $inStr • Pulang $outStr',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: theme.disabledColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: c.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                _getStatusIndoLabel(item.status),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w500,
                                  color: c,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _buildCheckInOutBox({
    required ThemeData theme,
    required String title,
    required String timeText,
    required String badgeText,
    required Color badgeColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 12, color: badgeColor),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w400,
                          color: theme.disabledColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  badgeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                    color: badgeColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Text(
            timeText,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 🔹 B2. PIE CHART KEHADIRAN BULANAN + DAFTAR HARI TIDAK HADIR / TERLAMBAT
  // ===========================================================================
  Widget _buildMonthlyInstitutionAttendanceCard(
    ThemeData theme,
    bool isMobile,
  ) {
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final month = controller.selectedInstitutionAttendanceMonth.value;
            final label = DateFormat('MMM yyyy').format(month);

            final monthPickerBtn = InkWell(
              onTap: () => _pickMonth(context),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      EvaIcons.calendarOutline,
                      size: 11,
                      color: _primarySoft,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 10,
                        color: _primarySoft,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );

            return _buildResponsiveCardHeader(
              theme: theme,
              icon: Remix.pie_chart_2_line,
              iconColor: _indigoSoft,
              title: 'Statistik Absensi Sekolah',
              subtitle: 'Ringkasan kehadiran & daftar hari tidak hadir bulan ini',
              trailing: monthPickerBtn,
              isMobile: isMobile,
            );
          }),
          const SizedBox(height: 12),

          Obx(() {
            if (controller.isLoadingInstitutionAttendance.value) {
              return const SizedBox(
                height: 210,
                child: Center(child: LoadingAnimationWidget()),
              );
            }

            final int pres = controller.monthlyPresentDays.value;
            final int lateCount = controller.monthlyLateDays.value;
            final int sick = controller.monthlySickDays.value;
            final int perm = controller.monthlyPermitDays.value;
            final int abs = controller.monthlyAbsentDays.value;
            final int totalDays = pres + lateCount + sick + perm + abs;
            final double rate = controller.monthlyAttendanceRate.value;
            final nonPresentList = controller.monthlyNonPresentRecords;

            // Buat seksi PieChart
            final List<PieChartSectionData> sections = [];
            if (totalDays == 0) {
              sections.add(
                PieChartSectionData(
                  value: 1,
                  color: theme.dividerColor.withOpacity(0.12),
                  radius: 18,
                  showTitle: false,
                ),
              );
            } else {
              if (pres > 0) {
                sections.add(
                  PieChartSectionData(
                    value: pres.toDouble(),
                    color: _emeraldSoft,
                    radius: 20,
                    showTitle: false,
                  ),
                );
              }
              if (lateCount > 0) {
                sections.add(
                  PieChartSectionData(
                    value: lateCount.toDouble(),
                    color: _amberSoft,
                    radius: 20,
                    showTitle: false,
                  ),
                );
              }
              if (sick > 0) {
                sections.add(
                  PieChartSectionData(
                    value: sick.toDouble(),
                    color: _primarySoft,
                    radius: 20,
                    showTitle: false,
                  ),
                );
              }
              if (perm > 0) {
                sections.add(
                  PieChartSectionData(
                    value: perm.toDouble(),
                    color: _indigoSoft,
                    radius: 20,
                    showTitle: false,
                  ),
                );
              }
              if (abs > 0) {
                sections.add(
                  PieChartSectionData(
                    value: abs.toDouble(),
                    color: _roseSoft,
                    radius: 22,
                    showTitle: false,
                  ),
                );
              }
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. PIE CHART + LEGEND RINCIAN HARI
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: theme.dividerColor.withOpacity(0.05),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 102,
                        height: 102,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            PieChart(
                              PieChartData(
                                sectionsSpace: 2,
                                centerSpaceRadius: 30,
                                sections: sections,
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${rate.toStringAsFixed(0)}%',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: _getScoreColor(rate),
                                  ),
                                ),
                                Text(
                                  '$totalDays Hari',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    color: theme.disabledColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildPieLegendRow(
                              theme: theme,
                              label: 'Hadir Tepat Waktu',
                              countText: '$pres Hari',
                              color: _emeraldSoft,
                            ),
                            const SizedBox(height: 5),
                            _buildPieLegendRow(
                              theme: theme,
                              label: 'Hadir Terlambat',
                              countText: '$lateCount Hari',
                              color: _amberSoft,
                            ),
                            const SizedBox(height: 5),
                            _buildPieLegendRow(
                              theme: theme,
                              label: 'Sakit / Izin',
                              countText: '${sick + perm} Hari',
                              color: _primarySoft,
                            ),
                            const SizedBox(height: 5),
                            _buildPieLegendRow(
                              theme: theme,
                              label: 'Tanpa Ket. (Alpha)',
                              countText: '$abs Hari',
                              color: _roseSoft,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 2. DAFTAR HARI TIDAK HADIR / TERLAMBAT BULAN INI
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Catatan Hari Tidak Hadir / Terlambat Bulan Ini',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: theme.disabledColor,
                        ),
                      ),
                    ),
                    if (nonPresentList.isNotEmpty)
                      Text(
                        '${nonPresentList.length} Hari',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _roseSoft,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),

                if (totalDays == 0)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Belum ada rekap kehadiran tercatat pada bulan ini.',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: theme.disabledColor,
                      ),
                    ),
                  )
                else if (nonPresentList.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _emeraldSoft.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _emeraldSoft.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Remix.checkbox_circle_line,
                          size: 14,
                          color: _emeraldSoft,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Sangat baik! Anak selalu hadir tepat waktu dan tidak pernah Alpha/Sakit/Izin bulan ini.',
                            style: TextStyle(
                              fontSize: 10,
                              color: theme.colorScheme.onSurface.withOpacity(
                                0.85,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  SizedBox(
                    height: 98,
                    child: ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      itemCount: nonPresentList.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 4),
                      itemBuilder: (_, idx) {
                        final rec = nonPresentList[idx];
                        final stColor = _getStatusColor(rec.status);
                        final inStr = rec.checkInTime != null ? ' (Masuk ${DateFormat('HH:mm').format(rec.checkInTime!)})' : '';
                        final noteInfo = (rec.note ?? '').isNotEmpty ? ' • ${rec.note}' : '';

                        return InkWell(
                          onTap: () => controller.changeAttendanceRecordDate(rec.date),
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: stColor.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: stColor.withOpacity(0.18),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  rec.status == 'absent' ? Remix.close_circle_line : Remix.error_warning_line,
                                  size: 13,
                                  color: stColor,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    '${DateFormat('EEEE, dd MMM yyyy').format(rec.date)}$inStr$noteInfo',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: stColor.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    _getStatusIndoLabel(rec.status),
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: stColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildPieLegendRow({
    required ThemeData theme,
    required String label,
    required String countText,
    required Color color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w400,
                    color: theme.colorScheme.onSurface.withOpacity(0.85),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Text(
          countText,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 🔹 C1. JADWAL PELAJARAN HARI INI & STATUS KEHADIRAN KELAS
  // ===========================================================================
  Widget _buildDailyScheduleAndSlotAttendanceCard(
    ThemeData theme,
    bool isMobile,
  ) {
    return Container(
      height: 360,
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final dateString = DateFormat(
              isMobile ? 'dd MMM yy' : 'EEE, dd MMM yyyy',
            ).format(controller.selectedDate.value);

            final dateBtn = InkWell(
              onTap: () => _pickDate(context),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      EvaIcons.calendarOutline,
                      size: 11,
                      color: _primarySoft,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      dateString,
                      style: const TextStyle(
                        fontSize: 10,
                        color: _primarySoft,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );

            return _buildResponsiveCardHeader(
              theme: theme,
              icon: Remix.calendar_todo_line,
              iconColor: _primarySoft,
              title: 'Jadwal Pelajaran Hari Ini',
              subtitle: 'Kehadiran anak di setiap jam pelajaran',
              trailing: dateBtn,
              isMobile: isMobile,
            );
          }),
          const SizedBox(height: 12),
          Expanded(
            child: Obx(() {
              if ((controller.isLoadingDashboard.value && controller.scheduleSlots.isEmpty) || controller.updatingDate.value) {
                return const Center(child: LoadingAnimationWidget());
              }
              if (controller.scheduleSlots.isEmpty) {
                return Center(
                  child: Text(
                    'Tidak ada jadwal mata pelajaran pada tanggal ini.',
                    style: TextStyle(color: theme.disabledColor, fontSize: 11),
                  ),
                );
              }

              return ListView.builder(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(top: 2, bottom: 8),
                itemCount: controller.scheduleSlots.length,
                itemBuilder: (context, index) {
                  final slot = controller.scheduleSlots[index];
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: 48,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                slot.timeRange.startTime.format(context),
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  fontSize: 10,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                              Text(
                                slot.timeRange.endTime.format(context),
                                style: TextStyle(
                                  color: theme.disabledColor,
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          children: [
                            Container(
                              margin: const EdgeInsets.only(top: 3),
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: slot.status == ScheduleStatus.inProgress ? _emeraldSoft : theme.cardColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: slot.status == ScheduleStatus.inProgress ? _emeraldSoft : _primarySoft.withOpacity(0.5),
                                  width: 1.5,
                                ),
                              ),
                            ),
                            if (index != controller.scheduleSlots.length - 1)
                              Expanded(
                                child: Container(
                                  width: 1,
                                  color: theme.dividerColor.withOpacity(0.1),
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: theme.scaffoldBackgroundColor.withOpacity(
                                0.4,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: theme.dividerColor.withOpacity(0.05),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        slot.subjectName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Jam ke-${slot.slotNumber} • ${slot.classroomName}',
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
                                const SizedBox(width: 6),
                                _buildAttendanceBadge(slot.attendanceStatus),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceBadge(String? status) {
    final theme = Theme.of(context);
    if (status == null || status.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
        decoration: BoxDecoration(
          color: theme.dividerColor.withOpacity(0.06),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          'Belum Diabsen',
          style: TextStyle(
            color: theme.disabledColor,
            fontSize: 9,
            fontWeight: FontWeight.w400,
          ),
        ),
      );
    }

    final c = _getStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: c.withOpacity(0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        _getStatusIndoLabel(status),
        style: TextStyle(color: c, fontSize: 9, fontWeight: FontWeight.w500),
      ),
    );
  }

  // ===========================================================================
  // 🔹 C2. KEHADIRAN PER MATA PELAJARAN + INFO TANGGAL PERNAH TIDAK HADIR
  // ===========================================================================
  Widget _buildSubjectAttendanceBreakdownCard(ThemeData theme, bool isMobile) {
    return Container(
      height: 360,
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(
            () => _buildResponsiveCardHeader(
              theme: theme,
              icon: Remix.book_open_line,
              iconColor: _indigoSoft,
              title: 'Kehadiran per Mata Pelajaran',
              subtitle: 'Daftar mapel & tanggal saat anak tidak hadir di kelas',
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: _indigoSoft.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  '${controller.subjectAttendanceSummaries.length} Mapel',
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                    color: _indigoSoft,
                  ),
                ),
              ),
              isMobile: isMobile,
            ),
          ),
          const SizedBox(height: 8),

          // Banner Ringkas: Mapel apa saja yang pernah Alpha / Sakit / Izin
          Obx(() {
            final absSubjects = controller.subjectsWithAbsences;
            if (controller.subjectAttendanceSummaries.isEmpty) {
              return const SizedBox.shrink();
            }
            if (absSubjects.isEmpty) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: _emeraldSoft.withOpacity(0.07),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: _emeraldSoft.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Remix.checkbox_circle_line,
                      size: 13,
                      color: _emeraldSoft,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Anak selalu hadir 100% di semua mata pelajaran.',
                        style: TextStyle(
                          fontSize: 9.5,
                          color: theme.colorScheme.onSurface.withOpacity(0.85),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            final names = absSubjects
                .map((s) {
                  final parts = <String>[];
                  if (s.absentCount > 0) parts.add('${s.absentCount}x Alpha');
                  if (s.sickCount > 0) parts.add('${s.sickCount}x Sakit');
                  if (s.permissionCount > 0) {
                    parts.add('${s.permissionCount}x Izin');
                  }
                  return '${s.subjectName} (${parts.join(", ")})';
                })
                .join(' • ');

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: _roseSoft.withOpacity(0.06),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: _roseSoft.withOpacity(0.2)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Remix.error_warning_line,
                      size: 13,
                      color: _roseSoft,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Pernah tidak hadir di: $names',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        color: theme.colorScheme.onSurface.withOpacity(0.9),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),

          Expanded(
            child: Obx(() {
              final list = controller.subjectAttendanceSummaries;
              if (list.isEmpty) {
                return Center(
                  child: Text(
                    'Belum ada rekap kehadiran mata pelajaran.',
                    style: TextStyle(fontSize: 11, color: theme.disabledColor),
                  ),
                );
              }

              return ListView.separated(
                physics: const BouncingScrollPhysics(),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 7),
                itemBuilder: (_, idx) {
                  final item = list[idx];
                  final pct = item.attendancePercentage;
                  final c = _getScoreColor(pct);

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: item.absentCount > 0 ? _roseSoft.withOpacity(0.25) : theme.dividerColor.withOpacity(0.05),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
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
                              '${pct.toStringAsFixed(0)}% (${_getScorePredicateLabel(pct)})',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: c,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: (pct / 100.0).clamp(0.0, 1.0),
                            minHeight: 4,
                            backgroundColor: theme.dividerColor.withOpacity(0.08),
                            valueColor: AlwaysStoppedAnimation<Color>(c),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          children: [
                            Text(
                              '${item.totalSessions} Sesi:',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w500,
                                color: theme.disabledColor,
                              ),
                            ),
                            Text(
                              'Hadir ${item.presentCount}x',
                              style: const TextStyle(
                                fontSize: 9.5,
                                color: _emeraldSoft,
                              ),
                            ),
                            if (item.sickCount > 0)
                              Text(
                                'Sakit ${item.sickCount}x',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  color: _amberSoft,
                                ),
                              ),
                            if (item.permissionCount > 0)
                              Text(
                                'Izin ${item.permissionCount}x',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  color: _primarySoft,
                                ),
                              ),
                            if (item.absentCount > 0)
                              Text(
                                'Alpha ${item.absentCount}x',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: _roseSoft,
                                ),
                              ),
                          ],
                        ),

                        // Tampilkan rincian hari/tanggal ketika anak tidak hadir di mapel ini
                        if (item.absenceRecords.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 5,
                            runSpacing: 4,
                            children: item.absenceRecords.take(4).map((absRec) {
                              final absColor = _getStatusColor(absRec.status);
                              final dateStr = DateFormat(
                                'EEE, dd MMM',
                              ).format(absRec.date);
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: absColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: absColor.withOpacity(0.25),
                                  ),
                                ),
                                child: Text(
                                  '${_getStatusIndoLabel(absRec.status)}: $dateStr (${absRec.slotInfo})',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w500,
                                    color: absColor,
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
              );
            }),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 🔹 C3. CATATAN GURU & RIWAYAT KEHADIRAN MAPEL MINGGUAN (ANTI-OFFSIDE DI MOBILE)
  // ===========================================================================
  Widget _buildWeeklySubjectAttendanceLogCard(ThemeData theme, bool isMobile) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context),
      child: Obx(() {
        final start = controller.selectedWeekStart.value;
        final end = start.add(const Duration(days: 6));
        final rangeLabel = '${DateFormat('dd MMM').format(start)} - ${DateFormat('dd MMM yy').format(end)}';
        final events = controller.flatWeeklySubjectEvents;

        final weekNavigator = Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: _primarySoft.withOpacity(0.07),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => controller.changeAttendanceWeek(-1),
                borderRadius: BorderRadius.circular(4),
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(
                    Remix.arrow_left_s_line,
                    size: 14,
                    color: _primarySoft,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Text(
                  rangeLabel,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: _primarySoft,
                  ),
                ),
              ),
              InkWell(
                onTap: () => controller.changeAttendanceWeek(1),
                borderRadius: BorderRadius.circular(4),
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(
                    Remix.arrow_right_s_line,
                    size: 14,
                    color: _primarySoft,
                  ),
                ),
              ),
            ],
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildResponsiveCardHeader(
              theme: theme,
              icon: Remix.history_line,
              iconColor: _emeraldSoft,
              title: 'Catatan Guru & Riwayat Mapel',
              subtitle: 'Rekap kehadiran pelajaran & catatan guru mingguan',
              trailing: weekNavigator,
              stackTrailingOnMobile: true,
              isMobile: isMobile,
            ),
            const SizedBox(height: 10),
            if (controller.isLoadingAttendanceLog.value)
              const SizedBox(
                height: 90,
                child: Center(child: LoadingAnimationWidget()),
              )
            else if (events.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Center(
                  child: Text(
                    'Belum ada catatan atau riwayat kehadiran pelajaran pada minggu ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: theme.disabledColor),
                  ),
                ),
              )
            else
              SizedBox(
                height: 118,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: events.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final ev = events[idx];
                    final noteText = (ev.studentNote ?? '').isNotEmpty ? ev.studentNote! : (ev.classNote ?? '');

                    return Container(
                      width: 225,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: theme.dividerColor.withOpacity(0.07),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  DateFormat('EEE, dd MMM').format(ev.date),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: theme.disabledColor,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: ev.color.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  _getStatusIndoLabel(ev.status),
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w500,
                                    color: ev.color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            ev.subjectName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            ev.slotInfo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              color: theme.disabledColor,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: noteText.isNotEmpty ? _primarySoft.withOpacity(0.07) : theme.dividerColor.withOpacity(0.04),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              noteText.isNotEmpty ? 'Catatan Guru: $noteText' : 'Tidak ada catatan khusus',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                fontStyle: noteText.isNotEmpty ? FontStyle.italic : FontStyle.normal,
                                color: noteText.isNotEmpty
                                    ? theme.colorScheme.onSurface.withOpacity(
                                        0.85,
                                      )
                                    : theme.disabledColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      }),
    );
  }

  // ===========================================================================
  // 🔹 D1. RINGKASAN NILAI & KEAKTIFAN + TUGAS/KUIS (PERLU DIKERJAKAN & TERLEWAT)
  // ===========================================================================
  Widget _buildPerformanceSection(ThemeData theme, bool isMobile) {
    return Container(
      height: 265,
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildResponsiveCardHeader(
            theme: theme,
            icon: EvaIcons.pieChartOutline,
            iconColor: _primarySoft,
            title: 'Ringkasan Nilai & Keaktifan',
            subtitle: 'Proporsi kehadiran pelajaran, kuis, dan tugas',
            isMobile: isMobile,
          ),
          const SizedBox(height: 12),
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
                  SizedBox(
                    height: 92,
                    width: 92,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 28,
                            sections: [
                              PieChartSectionData(
                                value: attendance.clamp(5.0, 100.0),
                                color: _primarySoft,
                                radius: 15,
                                showTitle: false,
                              ),
                              PieChartSectionData(
                                value: quiz.clamp(5.0, 100.0),
                                color: _amberSoft,
                                radius: 15,
                                showTitle: false,
                              ),
                              PieChartSectionData(
                                value: task.clamp(5.0, 100.0),
                                color: _indigoSoft,
                                radius: 15,
                                showTitle: false,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${overallScore.toStringAsFixed(0)}%',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: scoreColor,
                              ),
                            ),
                            Text(
                              _getScorePredicateLabel(overallScore),
                              style: TextStyle(
                                fontSize: 7.5,
                                fontWeight: FontWeight.w500,
                                color: scoreColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildMetricRow(
                          'Kehadiran Kelas',
                          attendance,
                          EvaIcons.personOutline,
                          _primarySoft,
                        ),
                        const SizedBox(height: 10),
                        _buildMetricRow(
                          'Rata-rata Kuis',
                          quiz,
                          EvaIcons.questionMarkCircleOutline,
                          _amberSoft,
                        ),
                        const SizedBox(height: 10),
                        _buildMetricRow(
                          'Rata-rata Tugas',
                          task,
                          EvaIcons.edit2Outline,
                          _indigoSoft,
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
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 12, color: Theme.of(context).disabledColor),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w400,
                  color: Theme.of(context).colorScheme.onSurface,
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
        const SizedBox(height: 4),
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

  Widget _buildActiveActivitiesSection(ThemeData theme, bool isMobile) {
    return Container(
      height: 265,
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(14),
      child: Obx(() {
        final filter = controller.activeTaskFilter.value;
        final needCount = controller.totalNeedToDoCount;
        final missedCount = controller.totalMissedCount;
        final doneCount = controller.completedActivitiesCount.value;
        final displayedList = controller.filteredActivities;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildResponsiveCardHeader(
              theme: theme,
              icon: EvaIcons.listOutline,
              iconColor: missedCount > 0 ? _roseSoft : _primarySoft,
              title: 'Tugas & Kuis Anak',
              subtitle: 'Pantau tugas yang perlu dikerjakan maupun yang terlewat',
              isMobile: isMobile,
            ),
            const SizedBox(height: 8),

            // Tab Filter: Perlu Dikerjakan | Terlewat | Sudah Selesai
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildTaskTabPill(
                    theme: theme,
                    label: 'Perlu Dikerjakan ($needCount)',
                    isSelected: filter == 'need_to_do',
                    activeColor: _amberSoft,
                    onTap: () => controller.setTaskFilter('need_to_do'),
                  ),
                  const SizedBox(width: 6),
                  _buildTaskTabPill(
                    theme: theme,
                    label: 'Terlewat ($missedCount)',
                    isSelected: filter == 'missed',
                    activeColor: _roseSoft,
                    highlightWhenNonZero: missedCount > 0,
                    onTap: () => controller.setTaskFilter('missed'),
                  ),
                  const SizedBox(width: 6),
                  _buildTaskTabPill(
                    theme: theme,
                    label: 'Sudah Selesai ($doneCount)',
                    isSelected: filter == 'completed',
                    activeColor: _emeraldSoft,
                    onTap: () => controller.setTaskFilter('completed'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            Expanded(
              child: displayedList.isEmpty
                  ? Center(
                      child: Text(
                        filter == 'missed' ? 'Bagus! Tidak ada tugas atau kuis yang terlewat.' : (filter == 'need_to_do' ? 'Tidak ada tugas atau kuis yang perlu dikerjakan saat ini.' : 'Belum ada tugas atau kuis yang selesai.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: theme.disabledColor,
                          fontSize: 11,
                        ),
                      ),
                    )
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: displayedList.length,
                      separatorBuilder: (c, i) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        return _buildActivityInsightCard(displayedList[index]);
                      },
                    ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildTaskTabPill({
    required ThemeData theme,
    required String label,
    required bool isSelected,
    required Color activeColor,
    bool highlightWhenNonZero = false,
    required VoidCallback onTap,
  }) {
    final bgColor = isSelected ? activeColor.withOpacity(0.12) : (highlightWhenNonZero ? activeColor.withOpacity(0.05) : theme.scaffoldBackgroundColor.withOpacity(0.45));
    final borderColor = isSelected ? activeColor.withOpacity(0.35) : (highlightWhenNonZero ? activeColor.withOpacity(0.2) : theme.dividerColor.withOpacity(0.07));
    final txtColor = isSelected || highlightWhenNonZero ? activeColor : theme.colorScheme.onSurface.withOpacity(0.75);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: txtColor,
          ),
        ),
      ),
    );
  }

  Widget _buildActivityInsightCard(StudentActivityInsight activity) {
    final isQuiz = activity.type == ActivityType.quiz;
    final Color typeColor = isQuiz ? _indigoSoft : _primarySoft;
    final IconData typeIcon = isQuiz ? EvaIcons.questionMarkCircleOutline : EvaIcons.clipboardOutline;

    Color statusColor = Theme.of(context).disabledColor;
    String statusText = 'Batas: ${DateFormat('dd MMM, HH:mm').format(activity.dueDate)}';

    if (activity.isMissed) {
      statusColor = _roseSoft;
      statusText = 'Terlewat (${DateFormat('dd MMM').format(activity.dueDate)})';
    } else if (activity.status == ActivityDueStatus.dueToday) {
      statusColor = _roseSoft;
      statusText = 'Batas Hari Ini, ${DateFormat.Hm().format(activity.dueDate)}';
    } else if (activity.status == ActivityDueStatus.nearDue) {
      statusColor = _amberSoft;
    }

    return InkWell(
      onTap: () => _showActivityDetails(activity),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 215,
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.45),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: activity.isMissed ? _roseSoft.withOpacity(0.3) : Theme.of(context).dividerColor.withOpacity(0.06),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: typeColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(typeIcon, color: typeColor, size: 13),
                ),
                const SizedBox(width: 8),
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
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        statusText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: activity.isMissed ? FontWeight.w600 : FontWeight.w400,
                          fontSize: 9.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              activity.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Icon(
                  EvaIcons.bookOpenOutline,
                  size: 11,
                  color: Theme.of(context).disabledColor,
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
                        color: Theme.of(context).disabledColor,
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
                statusBadgeColor = _roseSoft.withOpacity(0.12);
                statusTextColor = _roseSoft;
                statusLabel = 'Terlewat / Belum Kumpul';
                statusIcon = EvaIcons.closeCircleOutline;
              } else if (status == StudentSubmissionStatus.rejected) {
                statusBadgeColor = _roseSoft.withOpacity(0.12);
                statusTextColor = _roseSoft;
                statusLabel = 'Perlu Revisi';
                statusIcon = EvaIcons.refreshOutline;
              } else if (status == StudentSubmissionStatus.graded && score != null) {
                statusBadgeColor = _emeraldSoft.withOpacity(0.12);
                statusTextColor = _emeraldSoft;
                statusLabel = 'Nilai: $score';
                statusIcon = EvaIcons.checkmarkCircle2;
              } else if (status == StudentSubmissionStatus.submitted) {
                statusBadgeColor = _primarySoft.withOpacity(0.12);
                statusTextColor = _primarySoft;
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
                    const SizedBox(width: 4),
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
  // 🔹 D2. MENU CEPAT, KALENDER SEKOLAH, & MODAL
  // ===========================================================================
  Widget _buildQuickMenuGrid(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = ResponsiveBuilder.isMobile(context);
        final int crossAxisCount = isMobile ? 2 : 5;
        const double gridSpacing = 8.0;
        final double totalSpacing = gridSpacing * (crossAxisCount - 1);
        final double itemWidth = (constraints.maxWidth - totalSpacing) / crossAxisCount;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Menu Cepat Orang Tua',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: gridSpacing,
              runSpacing: gridSpacing,
              children: _parentMenus
                  .map(
                    (item) => _buildMenuCard(
                      title: AppHelper.translate(
                        item.translationKey,
                      ).toTitleCase(),
                      icon: item.icon,
                      color: item.color,
                      width: itemWidth,
                      onTap: () => context.go(item.route),
                    ),
                  )
                  .toList(),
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
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor.withOpacity(0.45),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: theme.dividerColor.withOpacity(0.07)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(icon, color: color, size: 14),
              ),
              const SizedBox(width: 8),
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

  Widget _buildCalendarSection(bool isMobile) {
    final theme = Theme.of(context);
    return Container(
      decoration: _cardDecoration(context),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildResponsiveCardHeader(
            theme: theme,
            icon: EvaIcons.calendarOutline,
            iconColor: _primarySoft,
            title: AppHelper.translate('calendar'),
            subtitle: 'Agenda dan kegiatan akademik sekolah',
            isMobile: isMobile,
          ),
          const SizedBox(height: 12),
          const CalendarComponent(),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration(BuildContext context) {
    final theme = Theme.of(context);
    return BoxDecoration(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: theme.dividerColor.withOpacity(0.07)),
    );
  }

  void _showStudentSwitchModal(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: theme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                AppHelper.translate('select_student'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: controller.childrenOverviews.length,
                  itemBuilder: (context, index) {
                    final ov = controller.childrenOverviews[index];
                    final child = ov.student;
                    final isSelected = child.id == controller.selectedChild.value?.id;
                    final stColor = _getStatusColor(ov.todayStatus);

                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 2,
                        horizontal: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onTap: () {
                        controller.selectChild(child);
                        Navigator.pop(context);
                      },
                      leading: ImageWidget(
                        imageUrl: child.image ?? '',
                        width: 34,
                        height: 34,
                        borderRadius: 17,
                        initial: AppHelper.getInitials(child.name),
                        bgColor: AppHelper.getBgImageColor(child.id),
                      ),
                      title: Text(
                        child.name ?? AppHelper.translate('no_name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected ? _primarySoft : theme.colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        '${ov.classroomName} • ${ov.todayStatusLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10.5, color: stColor),
                      ),
                      trailing: isSelected
                          ? const Icon(
                              EvaIcons.checkmarkCircle2,
                              size: 18,
                              color: _primarySoft,
                            )
                          : null,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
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

  Future<void> _pickMonth(BuildContext context) async {
    final DateTime? picked = await showDialog<DateTime>(
      context: context,
      builder: (context) => _MonthYearPickerDialog(
        initialDate: controller.selectedInstitutionAttendanceMonth.value,
      ),
    );
    if (picked != null) controller.updateInstitutionAttendanceMonth(picked);
  }

  void _showActivityDetails(StudentActivityInsight activity) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text(
          activity.title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        content: FutureBuilder<ActivityDetailResult>(
          future: controller.getActivityScore(activity),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 70,
                child: Center(child: LoadingAnimationWidget()),
              );
            }

            final data =
                snapshot.data ??
                ActivityDetailResult(
                  statusText: AppHelper.translate("error_label"),
                  statusColor: Colors.grey,
                );

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Mata Pelajaran: ${activity.subjectName.value}",
                  style: TextStyle(color: theme.disabledColor, fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(
                  "Batas Waktu: ${DateFormat('EEEE, dd MMM yyyy • HH:mm').format(activity.dueDate)}",
                  style: TextStyle(color: theme.disabledColor, fontSize: 10.5),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Status Pengerjaan:",
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          data.statusText,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: data.statusColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (data.scoreText != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Nilai Anak:",
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 11.5,
                          ),
                        ),
                        Text(
                          data.scoreText!,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (data.feedback != null && data.feedback!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    "Catatan Guru:",
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: theme.disabledColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _primarySoft.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _primarySoft.withOpacity(0.1)),
                    ),
                    child: Text(
                      data.feedback!,
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontStyle: FontStyle.italic,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              AppHelper.translate('close'),
              style: const TextStyle(fontSize: 12),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primarySoft,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              Navigator.pop(context);
              context.push(
                '${AppUrl.classroom}/${activity.classroomId}/study-program/${activity.studyProgramId}?activity=${activity.activityId}',
              );
            },
            child: const Text(
              'Lihat Detail Tugas',
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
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
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: theme.cardColor,
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    EvaIcons.arrowLeft,
                    size: 18,
                    color: theme.colorScheme.onSurface,
                  ),
                  onPressed: () => setState(() => _selectedYear--),
                ),
                Text(
                  _selectedYear.toString(),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    EvaIcons.arrowRight,
                    size: 18,
                    color: theme.colorScheme.onSurface,
                  ),
                  onPressed: () => setState(() => _selectedYear++),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 2.2,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemCount: 12,
              itemBuilder: (context, index) {
                final isSelected = widget.initialDate.year == _selectedYear && widget.initialDate.month == index + 1;
                const softAccent = Color(0xFF5B8DEF);

                return InkWell(
                  onTap: () => Navigator.pop(
                    context,
                    DateTime(_selectedYear, index + 1, 1),
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected ? softAccent.withOpacity(0.12) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? softAccent.withOpacity(0.35) : theme.dividerColor.withOpacity(0.08),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      months[index],
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                        color: isSelected ? softAccent : theme.colorScheme.onSurface,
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
