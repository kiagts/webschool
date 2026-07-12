import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:easy_sticky_header/easy_sticky_header.dart';

import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

// --- IMPORT KOMPONEN ABSENSI ---
import '../../../../../utils/services/app_service.dart';
import '../../../institution_attendance/components/scanner_launcher_bottom_sheet.dart';

// Import controller yang baru saja dibuat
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
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isDesktop(context) ? Theme.of(context).canvasColor : Theme.of(context).cardColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => _mobileBuilder(),
        tabletBuilder: (context, constraints) => _tabletDesktopBuilder(isDesktop: false),
        desktopBuilder: (context, constraints) => _tabletDesktopBuilder(isDesktop: true),
      ),
    );
  }

  // --- LAYOUT MOBILE ---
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

                  // Komponen rekap absensi hari ini (Daur ulang dari komponen Teacher)
                  const StaffTodayAttendanceOverviewCard(),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- LAYOUT TABLET & DESKTOP ---
  Widget _tabletDesktopBuilder({required bool isDesktop}) {
    return Column(
      children: [
        //isDesktop ? const DesktopAppBar() : const MobileAppbar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpacing * 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildOperationalHeader(context),
                const SizedBox(height: 24),
                const StaffTodayAttendanceOverviewCard(),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ====================================================================
  // --- HEADER OPERASIONAL (JAM LIVE + TOMBOL SCANNER BERSYARAT) ---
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

              // --- LOGIKA TOMBOL: HANYA MUNCUL JIKA STATUS BISA ABSEN ---
              if (controller.canTakeAttendance)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: _buildScannerLauncherButton(isExpanded: true),
                ),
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

        // --- LOGIKA TOMBOL DI DESKTOP ---
        if (controller.canTakeAttendance) _buildScannerLauncherButton(isExpanded: false),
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
                    style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.0),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              timeString,
              style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 2.0, height: 1.0),
            ),
            const SizedBox(height: 6),
            Text(
              dateString,
              style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 13, fontWeight: FontWeight.w500, letterSpacing: 0.5),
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
          // Membuka modal launcher scanner (pilihan kamera / scanner eksternal)
          ScannerLauncher.showOptions(context);
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: isExpanded ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                "Buka Scanner",
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13, letterSpacing: 0.5),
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
}
