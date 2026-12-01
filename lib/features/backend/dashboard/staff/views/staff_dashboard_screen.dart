// staff_dashboard_screen.dart

import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

// --- IMPORT KOMPONEN ABSENSI ---
import '../../../../../utils/services/app_service.dart';
import '../../../institution_attendance/components/scanner_launcher_bottom_sheet.dart';

// Import controller yang baru saja dibuat
import '../../announcement_tile_component.dart';
import '../../polling_tile_component.dart';
import '../components/staff_today_attendance_overview_cards.dart';
import '../controllers/staff_dashboard_controller.dart';

// --- TAMBAHAN IMPORT UNTUK KEAMANAN WAKTU SEKOLAH ---
import 'package:skulhub/controller/institution_setting_controller.dart';

class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({super.key});

  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  final controller = Get.put(StaffDashboardController());

  // Controller pengaturan sekolah untuk mengambil GMT
  final InstitutionSettingController _settingController = Get.find<InstitutionSettingController>();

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

  @override
  void initState() {
    super.initState();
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

  @override
  void dispose() {
    Get.delete<StaffDashboardController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        height: double.infinity,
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
          AppHelper.translate("staff_dashboard"),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          AppHelper.translate("manage_daily_tasks"),
          style: TextStyle(fontSize: 12, color: theme.disabledColor, height: 1.4),
        ),
      ],
    );
  }

  // --- LAYOUT BUILDERS ---

  Widget _mobileBuilder() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSectionTitle(context),
          const SizedBox(height: 20),
          _buildOperationalHeader(context),
          const SizedBox(height: 16),
          const StaffTodayAttendanceOverviewCard(),
          const SizedBox(height: 24),
          AnnouncementTilePage(),
          const SizedBox(height: 12),
          const PollingTileComponent(),
          const SizedBox(height: 40),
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
          _buildSectionTitle(context),
          const SizedBox(height: 20),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: _buildOperationalHeader(context)),
                const SizedBox(width: 16),
                const Expanded(flex: 5, child: StaffTodayAttendanceOverviewCard()),
              ],
            ),
          ),
          const SizedBox(height: 24),
          AnnouncementTilePage(),
          const SizedBox(height: 12),
          const PollingTileComponent(),
          const SizedBox(height: 40),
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
                const Expanded(flex: 6, child: StaffTodayAttendanceOverviewCard()),
              ],
            ),
          ),
          const SizedBox(height: 24),
          AnnouncementTilePage(),
          const SizedBox(height: 12),
          const PollingTileComponent(),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ====================================================================
  // --- HEADER OPERASIONAL (JAM LIVE + TOMBOL SCANNER BERSYARAT) ---
  // ====================================================================
  Widget _buildOperationalHeader(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? theme.scaffoldBackgroundColor.withOpacity(0.5) : const Color(0xFFF9FAFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF6C91F2).withOpacity(0.12), width: 1.0),
        boxShadow: [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 16, offset: const Offset(0, 4))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: _buildLiveClockContent(context)),

          // --- LOGIKA TOMBOL: MUNCUL JIKA PETUGAS ABSENSI HARIAN ATAU CUSTOM ATTENDANCE ---
          Obx(() {
            if (controller.canTakeAttendance) {
              return _buildScannerLauncherButton(context);
            }
            return const SizedBox.shrink();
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
        const softAccent = Color(0xFF6C91F2);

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
                  const Icon(EvaIcons.clockOutline, color: softAccent, size: 10),
                  const SizedBox(width: 4),
                  Text(
                    AppHelper.translate("system_time_label"),
                    style: const TextStyle(color: softAccent, fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              dateString,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: ResponsiveBuilder.isDesktop(context) ? 26 : 22, fontWeight: FontWeight.w300, letterSpacing: -0.5, height: 1.1),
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
    const softAccent = Color(0xFF6C91F2);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          // Membuka modal launcher scanner (pilihan kamera / scanner eksternal)
          ScannerLauncher.showOptions(context);
        },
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
              const Icon(Icons.qr_code_scanner_rounded, color: softAccent, size: 14),
              const SizedBox(width: 6),
              Text(
                AppHelper.translate("open_scanner"),
                style: const TextStyle(color: softAccent, fontWeight: FontWeight.w500, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
