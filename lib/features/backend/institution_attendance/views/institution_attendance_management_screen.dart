import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
// Import AppRoutes
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart'; // Tambahkan ini untuk snackbar placeholder

// --- Import Target Screens ---
import 'attendance_device_setting_screen.dart';
import 'attendance_officer_list_screen.dart';
import 'custom_attendance_list_screen.dart';
import 'institution_attendance_setting_screen.dart';
import 'special_case_list_screen.dart';

class InstitutionAttendanceManagementScreen extends StatelessWidget {
  const InstitutionAttendanceManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildMobile(context),
      desktopBuilder: (context, constraints) => _buildDesktop(context),
    );
  }

  // --- MOBILE LAYOUT ---
  Widget _buildMobile(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: const Text("Attendance Settings", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(kSpacing),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildHeader(context),
                const SizedBox(height: 24),
                _buildMenuGrid(context, isMobile: true),
                const SizedBox(height: 100),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktop(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Attendance Settings", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              padding: const EdgeInsets.symmetric(horizontal: kSpacing),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                color: Theme.of(context).cardColor,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _buildHeader(context),
                        const SizedBox(height: 32),
                        _buildMenuGrid(context, isMobile: false),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Pengaturan Absensi",
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        const SizedBox(height: 6),
        Text(
          "Kelola aturan jam masuk, hari libur, metode absensi, dan acara khusus institusi.",
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildMenuGrid(BuildContext context, {required bool isMobile}) {
    // Menu Data
    final List<Map<String, dynamic>> menus = [
      {
        'title': 'Aturan & Jam Kerja',
        'subtitle': 'Atur jam masuk, jam pulang, dan toleransi keterlambatan',
        'icon': EvaIcons.settings2Outline,
        'color': Theme.of(context).primaryColor,
        'onTap': () => AppRoutes.pushGlobalScreen(
          child: const InstitutionAttendanceSettingScreen(),
          type: TransitionType.slideFromRight,
        ),
      },
      {
        'title': 'Metode & Perangkat', // TAMBAHAN MENU BARU
        'subtitle': 'Atur pemindai barcode, fingerprint, geofencing lokasi, dan absensi wajah',
        'icon': EvaIcons.smartphoneOutline, // Ikon device
        'color': Colors.teal,
        'onTap': () {
          AppRoutes.pushGlobalScreen(child: const AttendanceDeviceSettingScreen(), type: TransitionType.slideFromRight);
        },
      },
      {
        'title': 'Special Cases & Libur',
        'subtitle': 'Kelola hari libur nasional atau pengecualian jam masuk',
        'icon': EvaIcons.calendarOutline,
        'color': Colors.orange,
        'onTap': () => AppRoutes.pushGlobalScreen(
          child: const SpecialCaseListScreen(),
          type: TransitionType.slideFromRight,
        ),
      },
      {
        'title': 'Event Attendance',
        'subtitle': 'Buat sesi absensi custom untuk acara, seminar, atau ekskul',
        'icon': EvaIcons.starOutline,
        'color': Colors.blue,
        'onTap': () {
          return AppRoutes.pushGlobalScreen(child: const CustomAttendanceListScreen(), type: TransitionType.slideFromRight);
        },
      },
      {
        'title': 'Petugas Absensi',
        'subtitle': 'Tetapkan guru atau staf sebagai pemindai absensi',
        'icon': EvaIcons.peopleOutline,
        'color': Colors.purple,
        'onTap': () => AppRoutes.pushGlobalScreen(
          child: const AttendanceOfficerListScreen(),
          type: TransitionType.slideFromRight,
        ),
      },
    ];

    if (isMobile) {
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: menus.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _buildMenuCard(context, menus[index]),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        // Saya buat 2 kolom agar 4 menu terlihat balance (2 atas, 2 bawah) jika lebarnya cukup.
        // Jika Anda ingin tetap 3, bisa ganti columnCount = 3.
        final int columnCount = width > 800 ? 3 : 2;
        const double spacing = 16.0;
        final double itemWidth = (width - (spacing * (columnCount - 1))) / columnCount;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: menus.map((menu) {
            return SizedBox(
              width: itemWidth,
              child: _buildMenuCard(context, menu),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildMenuCard(BuildContext context, Map<String, dynamic> menu) {
    final Color iconColor = menu['color'];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: menu['onTap'],
        borderRadius: BorderRadius.circular(16),
        hoverColor: iconColor.withOpacity(0.05),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(menu['icon'], color: iconColor, size: 24),
              ),
              const SizedBox(height: 16),
              Text(
                menu['title'],
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 6),
              Text(
                menu['subtitle'],
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
