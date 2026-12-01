import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/student_qr_scanner_controller.dart';

class StudentQrScannerScreen extends StatefulWidget {
  const StudentQrScannerScreen({super.key});

  @override
  State<StudentQrScannerScreen> createState() => _StudentQrScannerScreenState();
}

class _StudentQrScannerScreenState extends State<StudentQrScannerScreen> {
  late StudentQrScannerController controller;

  final Color _primarySoft = const Color(0xFF4F46E5);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFF43F5E);
  final Color _amberSoft = const Color(0xFFF59E0B);
  final Color _purpleSoft = const Color(0xFF8B5CF6);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.06);
  Color get _subtleSurface => _isDark ? Colors.white.withOpacity(0.025) : const Color(0xFFF8FAFC);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.52);

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentQrScannerController(context: context));
  }

  @override
  void dispose() {
    Get.delete<StudentQrScannerController>();
    super.dispose();
  }

  void _handleBackNavigation() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      try {
        context.pop();
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isScanning = controller.isScanningMode.value;

      return PopScope(
        canPop: !isScanning,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (isScanning) {
            controller.cancelScan();
          }
        },
        child: Scaffold(
          backgroundColor: _scaffoldBg,
          appBar: isScanning ? null : _buildMinimalAppBar(),
          body: isScanning ? _buildScannerMode(context) : _buildSelectionMode(context),
        ),
      );
    });
  }

  PreferredSizeWidget _buildMinimalAppBar() {
    return AppBar(
      backgroundColor: _scaffoldBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: _handleBackNavigation,
        icon: const Icon(Remix.arrow_left_s_line, size: 20),
        visualDensity: VisualDensity.compact,
      ),
      titleSpacing: 0,
      title: Text(
        AppHelper.translate("choose_attendance_schedule"),
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: _textMain,
          letterSpacing: -0.1,
        ),
      ),
      actions: [
        IconButton(
          tooltip: "Muat Ulang",
          onPressed: () => controller.refreshSessions(),
          icon: Icon(Remix.refresh_line, size: 17, color: _textSub),
          visualDensity: VisualDensity.compact,
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildSelectionMode(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 24.0 : 14.0;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Obx(() {
          if (controller.isInitializing.value) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const LoadingAnimationWidget(),
                  const SizedBox(height: 12),
                  Text(
                    AppHelper.translate("preparing_today_schedule"),
                    style: TextStyle(fontSize: 12, color: _textSub),
                  ),
                ],
              ),
            );
          }

          if (controller.availableSessions.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Remix.calendar_check_line,
                      size: 32,
                      color: _textSub.withOpacity(0.4),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppHelper.translate("no_attendance_schedule_today"),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: _textSub,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: controller.refreshSessions,
            child: ListView.separated(
              padding: EdgeInsets.symmetric(
                horizontal: hPadding,
                vertical: 8,
              ).copyWith(bottom: 32),
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              itemCount: controller.availableSessions.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final session = controller.availableSessions[index];
                return _buildSessionCard(session);
              },
            ),
          );
        }),
      ),
    );
  }

  String _translateStatus(String? status, bool isCheckin) {
    if (status == null) return 'Belum Absen';
    if (status == 'present') return isCheckin ? 'Hadir Tepat' : 'Pulang Tepat';
    if (status == 'late') return 'Terlambat';
    if (status == 'early') return 'Pulang Cepat';
    if (status == 'late_checkout') return 'Lembur';
    return status;
  }

  Color _getStatusColor(String? status) {
    if (status == 'present') return _emeraldSoft;
    if (status == 'late' || status == 'early') return _amberSoft;
    if (status == 'late_checkout') return _purpleSoft;
    return _textSub;
  }

  IconData _getCategoryIcon(AttendanceSessionUI session) {
    if (session.isDaily) return Remix.calendar_todo_line;
    switch (session.category) {
      case 'prayer':
        return Remix.moon_clear_line;
      case 'habit':
      case 'routine':
        return Remix.sun_line;
      case 'extracurricular':
        return Remix.medal_line;
      default:
        return Remix.calendar_event_line;
    }
  }

  Color _getCategoryColor(AttendanceSessionUI session) {
    if (session.isDaily) return _primarySoft;
    switch (session.category) {
      case 'prayer':
        return _emeraldSoft;
      case 'habit':
      case 'routine':
        return const Color(0xFF0EA5E9);
      case 'extracurricular':
        return _amberSoft;
      default:
        return _purpleSoft;
    }
  }

  String _getCategoryLabel(AttendanceSessionUI session) {
    if (session.isDaily) return "Harian";
    switch (session.category) {
      case 'prayer':
        return AppHelper.translate("prayer_worship");
      case 'habit':
      case 'routine':
        return AppHelper.translate("daily_habit_routine");
      case 'extracurricular':
        return AppHelper.translate("extracurricular_club");
      default:
        return AppHelper.translate("special_event_seminar");
    }
  }

  Widget _buildSessionCard(AttendanceSessionUI session) {
    final Color accentColor = _getCategoryColor(session);

    // ── TAMPILAN HARI LIBUR (MINIMALIS)
    if (session.isHoliday) {
      final displayTitle = session.title == 'Holiday' ? 'Hari Libur' : session.title;
      final displayDesc = session.description ?? session.holidayMessage ?? 'Tidak ada jadwal absensi harian hari ini.';

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _emeraldSoft.withOpacity(0.22)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _emeraldSoft.withOpacity(0.08),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                Remix.emotion_happy_line,
                color: _emeraldSoft,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayTitle,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: _emeraldSoft,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    displayDesc,
                    style: TextStyle(fontSize: 11.5, color: _textSub),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // ── KARTU SESI ULTRA-MINIMALIS
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. HEADER COMPACT
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  _getCategoryIcon(session),
                  color: accentColor,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            session.title,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: _textMain,
                              letterSpacing: -0.1,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _buildSlimBadge(
                          label: _getCategoryLabel(session),
                          color: accentColor,
                        ),
                        if (session.scheduleGroupBadge != null) ...[
                          const SizedBox(width: 4),
                          _buildSlimBadge(
                            label: session.scheduleGroupBadge!,
                            color: _primarySoft,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      session.description ?? (session.isDaily ? "Jadwal Rutin Sekolah" : AppHelper.translate("additional_event")),
                      style: TextStyle(color: _textSub, fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // 2. BARIS WAKTU & STATUS MINIMALIS
          if (!session.requireCheckOut) _buildSingleScanTimeStrip(session) else _buildDualScanTimeStrip(session),

          const SizedBox(height: 11),

          if (session.hasActivePermissionToday && !session.hasCheckedIn) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFEC4899).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFEC4899).withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Remix.heart_pulse_line,
                    size: 15,
                    color: Color(0xFFEC4899),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppHelper.translate(
                        'student_qr_active_permission_hint',
                        args: [
                          session.activePermissionBannerText ?? AppHelper.translate('filter_permission'),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: _textMain,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          // 3. TOMBOL AKSI COMPACT
          if (!session.allowsStudentScan)
            _buildTeacherScanOnlyStrip(session)
          else if (!session.requireCheckOut)
            SizedBox(
              width: double.infinity,
              child: _buildMinimalActionBtn(
                title: session.hasCheckedIn ? "Kehadiran Tercatat" : (session.hasActivePermissionToday ? AppHelper.translate('scan_qr_end_permission_and_attend') : "Scan Kehadiran"),
                icon: session.hasCheckedIn ? Remix.checkbox_circle_line : Remix.qr_scan_2_line,
                color: _emeraldSoft,
                isDisabled: session.hasCheckedIn,
                onTap: () => controller.startScan(
                  session.id,
                  session.title,
                  'checkin',
                  requireCheckOut: false,
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: _buildMinimalActionBtn(
                    title: session.hasCheckedIn ? "Sudah Masuk" : (session.hasActivePermissionToday ? AppHelper.translate('scan_qr_end_permission_and_attend') : "Scan Masuk"),
                    icon: session.hasCheckedIn ? Remix.checkbox_circle_line : Remix.login_circle_line,
                    color: _emeraldSoft,
                    isDisabled: session.hasCheckedIn,
                    onTap: () => controller.startScan(
                      session.id,
                      session.title,
                      'checkin',
                      requireCheckOut: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildMinimalActionBtn(
                    title: session.hasCheckedOut ? "Sudah Pulang" : "Scan Pulang",
                    icon: session.hasCheckedOut ? Remix.checkbox_circle_line : Remix.logout_circle_line,
                    color: _roseSoft,
                    isDisabled: !session.hasCheckedIn || session.hasCheckedOut,
                    onTap: () => controller.startScan(
                      session.id,
                      session.title,
                      'checkout',
                      requireCheckOut: true,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Strip waktu minimalis untuk kegiatan 1x Scan (Sholat Musholla / Apel / Ekskul)
  Widget _buildSingleScanTimeStrip(AttendanceSessionUI session) {
    final bool hasScanned = session.checkInTime != null;
    final Color stColor = _getStatusColor(session.checkInStatus);
    final String stText = _translateStatus(session.checkInStatus, true);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: _subtleSurface,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          Icon(Remix.time_line, size: 13, color: _textSub),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              "Jam Absen: ${session.checkInTimeRange}",
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: _textMain.withOpacity(0.8),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (hasScanned) ...[
            Text(
              session.checkInTime!,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _textMain,
              ),
            ),
            const SizedBox(width: 6),
            _buildSlimBadge(label: stText, color: stColor),
          ] else
            Text(
              "Belum Scan",
              style: TextStyle(fontSize: 11, color: _textSub),
            ),
        ],
      ),
    );
  }

  /// Strip waktu minimalis 2 kolom untuk kegiatan Masuk & Pulang
  Widget _buildDualScanTimeStrip(AttendanceSessionUI session) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: _subtleSurface,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: _borderColor),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _buildCompactTimeColumn(
                label: "Masuk",
                timeRange: session.checkInTimeRange,
                scannedTime: session.checkInTime,
                statusText: _translateStatus(session.checkInStatus, true),
                statusColor: _getStatusColor(session.checkInStatus),
              ),
            ),
            VerticalDivider(
              color: _borderColor,
              width: 18,
              thickness: 1,
            ),
            Expanded(
              child: _buildCompactTimeColumn(
                label: "Pulang",
                timeRange: session.checkOutTimeRange,
                scannedTime: session.checkOutTime,
                statusText: _translateStatus(session.checkOutStatus, false),
                statusColor: _getStatusColor(session.checkOutStatus),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactTimeColumn({
    required String label,
    required String timeRange,
    required String? scannedTime,
    required String statusText,
    required Color statusColor,
  }) {
    final bool hasScanned = scannedTime != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: _textSub,
              ),
            ),
            Text(
              timeRange,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: _textMain.withOpacity(0.7),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              hasScanned ? scannedTime : "--:--",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: hasScanned ? _textMain : _textSub.withOpacity(0.45),
              ),
            ),
            if (hasScanned)
              _buildSlimBadge(label: statusText, color: statusColor)
            else
              Text(
                "-",
                style: TextStyle(fontSize: 10.5, color: _textSub),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSlimBadge({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildTeacherScanOnlyStrip(AttendanceSessionUI session) {
    final bool isDone = session.hasCheckedIn && (!session.requireCheckOut || session.hasCheckedOut);
    final Color tone = isDone ? _emeraldSoft : _primarySoft;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: tone.withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tone.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          Icon(
            isDone ? Remix.checkbox_circle_line : Remix.barcode_box_line,
            size: 14,
            color: tone,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              isDone ? "Kehadiran telah dicatat oleh Guru/Petugas." : "Absensi dilakukan melalui scan kartu oleh Guru/Petugas.",
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: _textMain.withOpacity(0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMinimalActionBtn({
    required String title,
    required IconData icon,
    required Color color,
    required bool isDisabled,
    required VoidCallback onTap,
  }) {
    final Color fgColor = isDisabled ? Theme.of(context).disabledColor : color;

    return Material(
      color: isDisabled ? (_isDark ? Colors.white.withOpacity(0.025) : Colors.black.withOpacity(0.025)) : color.withOpacity(0.08),
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isDisabled ? _borderColor : color.withOpacity(0.2),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fgColor, size: 15),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 11.5,
                    color: fgColor,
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

  // =========================================================================
  // 2. MODE KAMERA SCANNER (MINIMALIST OVERLAY)
  // =========================================================================
  Widget _buildScannerMode(BuildContext context) {
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final double frameSize = isMobile ? 230.0 : 280.0;
    final bool isCheckIn = controller.selectedMode == 'checkin';
    final Color modeColor = isCheckIn ? _emeraldSoft : _roseSoft;
    final String modeLabel = !controller.selectedSessionRequireCheckOut ? "Scan Kehadiran" : (isCheckIn ? "Scan Absen Masuk" : "Scan Absen Pulang");

    return Stack(
      children: [
        MobileScanner(
          controller: controller.cameraController,
          onDetect: (capture) {
            final List<Barcode> barcodes = capture.barcodes;
            if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
              controller.processBarcode(barcodes.first.rawValue!);
            }
          },
        ),

        // Top Bar Minimalis
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 10,
              bottom: 14,
              left: 14,
              right: 14,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.68),
                  Colors.transparent,
                ],
              ),
            ),
            child: Row(
              children: [
                _buildScannerIconButton(
                  icon: Remix.arrow_left_s_line,
                  onTap: () => controller.cancelScan(),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        controller.selectedSessionTitle ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        "Arahkan kamera ke QR Code lokasi / petugas",
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.68),
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                _buildScannerIconButton(
                  icon: Remix.flashlight_line,
                  onTap: () => controller.cameraController.toggleTorch(),
                ),
                const SizedBox(width: 6),
                _buildScannerIconButton(
                  icon: Remix.camera_switch_line,
                  onTap: () => controller.cameraController.switchCamera(),
                ),
              ],
            ),
          ),
        ),

        // Frame Bidik Minimalis
        Center(
          child: Container(
            width: frameSize,
            height: frameSize,
            decoration: BoxDecoration(
              border: Border.all(
                color: modeColor.withOpacity(0.85),
                width: 1.8,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),

        // Bottom Pill Minimalis
        Positioned(
          bottom: 44,
          left: 20,
          right: 20,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.74),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: modeColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      "$modeLabel • ${controller.selectedSessionTitle ?? ''}",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Overlay Verifikasi
        Obx(() {
          if (controller.isProcessing.value) {
            return Container(
              color: Colors.black.withOpacity(0.75),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const LoadingAnimationWidget(),
                    const SizedBox(height: 14),
                    Text(
                      AppHelper.translate("verifying"),
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          return const SizedBox.shrink();
        }),
      ],
    );
  }

  Widget _buildScannerIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withOpacity(0.14),
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}
