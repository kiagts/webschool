import 'package:flutter/material.dart';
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

  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFFB7185);
  final Color _orangeSoft = const Color(0xFFFF9800);
  final Color _purpleSoft = const Color(0xFF9C27B0);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.06) : Theme.of(context).dividerColor.withOpacity(0.06);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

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

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isScanning = controller.isScanningMode.value;

      return PopScope(
        canPop: !isScanning,
        onPopInvoked: (didPop) {
          if (didPop) return;
          if (isScanning) {
            controller.cancelScan();
          }
        },
        child: Scaffold(
          backgroundColor: _scaffoldBg,
          appBar: isScanning ? null : _buildCompactAppBar(),
          body: isScanning ? _buildScannerMode(context) : _buildSelectionMode(context),
        ),
      );
    });
  }

  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Text(
        AppHelper.translate("choose_attendance_schedule"),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: _textSub,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildSelectionMode(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: Container(
          height: double.infinity,
          margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: _borderColor, width: 1),
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Obx(() {
              if (controller.isInitializing.value) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const LoadingAnimationWidget(),
                      const SizedBox(height: 16),
                      Text(
                        AppHelper.translate("preparing_today_schedule"),
                        style: TextStyle(color: _textSub),
                      ),
                    ],
                  ),
                );
              }

              if (controller.availableSessions.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Remix.calendar_close_line,
                        size: 64,
                        color: _textSub.withOpacity(0.3),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppHelper.translate("no_attendance_schedule_today"),
                        style: TextStyle(color: _textSub),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: EdgeInsets.all(hPadding).copyWith(top: 24),
                physics: const BouncingScrollPhysics(),
                itemCount: controller.availableSessions.length,
                itemBuilder: (context, index) {
                  final session = controller.availableSessions[index];
                  return _buildSessionCard(session);
                },
              );
            }),
          ),
        ),
      ),
    );
  }

  String _translateStatus(String? status, bool isCheckin) {
    if (status == null) return '-';
    if (status == 'present') return isCheckin ? 'Hadir Tepat' : 'Pulang Tepat';
    if (status == 'late') return 'Terlambat';
    if (status == 'early') return 'Pulang Cepat';
    if (status == 'late_checkout') return 'Lembur / Terlambat';
    return status;
  }

  Color _getStatusColor(String? status) {
    if (status == 'present') return _emeraldSoft;
    if (status == 'late' || status == 'early') return _orangeSoft;
    if (status == 'late_checkout') return _purpleSoft;
    return Colors.grey;
  }

  Widget _buildSessionCard(AttendanceSessionUI session) {
    bool isMobile = ResponsiveBuilder.isMobile(context);

    final double cardPadding = isMobile ? 16.0 : 24.0;
    final double holidayPadding = isMobile ? 20.0 : 32.0;
    final double bottomMargin = isMobile ? 16.0 : 24.0;

    if (session.isHoliday) {
      final displayTitle = session.title == 'Holiday' ? 'Today is Free!' : session.title;
      final displayDesc = session.description ?? session.holidayMessage ?? 'Tidak ada absensi yang perlu dilakukan hari ini.';

      return Container(
        margin: EdgeInsets.only(bottom: bottomMargin),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _emeraldSoft.withOpacity(0.25)),
        ),
        child: Padding(
          padding: EdgeInsets.all(holidayPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: _emeraldSoft.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Remix.emotion_happy_line,
                  color: _emeraldSoft,
                  size: 48,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                displayTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: _emeraldSoft,
                  height: 1.2,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                displayDesc,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: _textSub,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      margin: EdgeInsets.only(bottom: bottomMargin),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _borderColor),
      ),
      child: Padding(
        padding: EdgeInsets.all(cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(isMobile ? 10 : 12),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    session.isDaily ? Remix.time_line : Remix.star_line,
                    color: _primarySoft,
                    size: isMobile ? 18 : 20,
                  ),
                ),
                const SizedBox(width: 12),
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
                                fontWeight: FontWeight.w700,
                                fontSize: isMobile ? 15 : 16,
                                color: _textMain,
                                letterSpacing: -0.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (session.scheduleGroupBadge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF6366F1,
                                ).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                session.scheduleGroupBadge!,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF6366F1),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        session.description ?? (session.isDaily ? "Jadwal Rutin Sekolah" : AppHelper.translate("additional_event")),
                        style: TextStyle(color: _textSub, fontSize: 11),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: isMobile ? 16 : 20),

            // INFO RENTANG WAKTU & STATUS
            Row(
              children: [
                Expanded(
                  child: _buildTimeInfoBox(
                    label: AppHelper.translate("absen_masuk_caps"),
                    timeRange: session.checkInTimeRange,
                    scannedTime: session.checkInTime,
                    statusText: _translateStatus(session.checkInStatus, true),
                    statusColor: _getStatusColor(session.checkInStatus),
                    isMobile: isMobile,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTimeInfoBox(
                    label: AppHelper.translate("absen_pulang_caps"),
                    timeRange: session.checkOutTimeRange,
                    scannedTime: session.checkOutTime,
                    statusText: _translateStatus(session.checkOutStatus, false),
                    statusColor: _getStatusColor(session.checkOutStatus),
                    isMobile: isMobile,
                  ),
                ),
              ],
            ),
            SizedBox(height: isMobile ? 16 : 24),

            // TOMBOL AKSI
            Row(
              children: [
                Expanded(
                  child: _buildActionBtn(
                    title: session.hasCheckedIn ? "Tuntas" : "Scan Masuk",
                    icon: Remix.login_circle_line,
                    color: _emeraldSoft,
                    isDisabled: session.hasCheckedIn,
                    isMobile: isMobile,
                    onTap: () => controller.startScan(
                      session.id,
                      session.title,
                      'checkin',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildActionBtn(
                    title: session.hasCheckedOut ? "Tuntas" : "Scan Pulang",
                    icon: Remix.logout_circle_line,
                    color: _roseSoft,
                    isDisabled: !session.hasCheckedIn || session.hasCheckedOut,
                    isMobile: isMobile,
                    onTap: () => controller.startScan(
                      session.id,
                      session.title,
                      'checkout',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeInfoBox({
    required String label,
    required String timeRange,
    required String? scannedTime,
    required String statusText,
    required Color statusColor,
    required bool isMobile,
  }) {
    bool hasScanned = scannedTime != null;

    return Container(
      padding: EdgeInsets.all(isMobile ? 10 : 12),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF252525) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: isMobile ? 9 : 10,
                  fontWeight: FontWeight.bold,
                  color: _textSub,
                ),
              ),
              if (hasScanned)
                Icon(
                  Remix.checkbox_circle_fill,
                  size: isMobile ? 12 : 14,
                  color: statusColor,
                ),
            ],
          ),
          const SizedBox(height: 6),

          Row(
            children: [
              Icon(Remix.time_line, size: 12, color: _textSub),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  timeRange,
                  style: TextStyle(
                    fontSize: isMobile ? 10 : 11,
                    fontWeight: FontWeight.w600,
                    color: _textMain.withOpacity(0.8),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          if (hasScanned)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  scannedTime,
                  style: TextStyle(
                    fontSize: isMobile ? 16 : 18,
                    fontWeight: FontWeight.w900,
                    color: _textMain,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(
                        fontSize: isMobile ? 8 : 9,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            )
          else
            Text(
              "--:--",
              style: TextStyle(
                fontSize: isMobile ? 16 : 18,
                fontWeight: FontWeight.w900,
                color: Colors.grey,
                letterSpacing: -0.5,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActionBtn({
    required String title,
    required IconData icon,
    required Color color,
    required bool isDisabled,
    required bool isMobile,
    required VoidCallback onTap,
  }) {
    return Material(
      color: isDisabled ? Theme.of(context).disabledColor.withOpacity(0.05) : color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        hoverColor: color.withOpacity(0.05),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: isMobile ? 12 : 14),
          child: Column(
            children: [
              Icon(
                icon,
                color: isDisabled ? Theme.of(context).disabledColor : color,
                size: isMobile ? 20 : 24,
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: isMobile ? 11 : 12,
                  color: isDisabled ? Theme.of(context).disabledColor : color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // 2. MODE KAMERA SCANNER
  // =========================================================================
  Widget _buildScannerMode(BuildContext context) {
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

        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 10,
              bottom: 20,
              left: 16,
              right: 16,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black.withOpacity(0.7), Colors.transparent],
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(
                    Remix.close_line,
                    color: Colors.white,
                    size: 32,
                  ),
                  onPressed: () => controller.cancelScan(),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Remix.flashlight_line, color: Colors.white),
                  onPressed: () => controller.cameraController.toggleTorch(),
                ),
              ],
            ),
          ),
        ),

        Center(
          child: Container(
            width: ResponsiveBuilder.isMobile(context) ? 250 : 350,
            height: ResponsiveBuilder.isMobile(context) ? 250 : 350,
            decoration: BoxDecoration(
              border: Border.all(color: _primarySoft, width: 4),
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ),

        Positioned(
          bottom: 100,
          left: 0,
          right: 0,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Column(
                  children: [
                    Text(
                      controller.selectedMode == 'checkin' ? "Scan untuk Masuk" : "Scan untuk Pulang",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      controller.selectedSessionTitle ?? '',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        Obx(() {
          if (controller.isProcessing.value) {
            return Container(
              color: Colors.black.withOpacity(0.8),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const LoadingAnimationWidget(),
                    const SizedBox(height: 20),
                    Text(
                      AppHelper.translate("verifying"),
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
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
}
