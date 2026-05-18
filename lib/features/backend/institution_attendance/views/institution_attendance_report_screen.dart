import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import 'package:skulhub/shared_components/backend/desktop_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_appbar.dart';
import 'package:skulhub/shared_components/backend/mobile_sliver_appbar.dart';

import '../controllers/institution_attendance_report_controller.dart';
import 'package:skulhub/models/student/student_admission_model.dart';

class InstitutionAttendanceReportScreen extends StatefulWidget {
  const InstitutionAttendanceReportScreen({super.key});

  @override
  State<InstitutionAttendanceReportScreen> createState() => _InstitutionAttendanceReportScreenState();
}

class _InstitutionAttendanceReportScreenState extends State<InstitutionAttendanceReportScreen> {
  late final InstitutionAttendanceReportController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(InstitutionAttendanceReportController(context: context));
  }

  @override
  void dispose() {
    Get.delete<InstitutionAttendanceReportController>();
    super.dispose();
  }

  void _showDateRangePicker() {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("Pilih Rentang Tanggal", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                SizedBox(
                  height: 350,
                  // -> MAX WIDTH DIHILANGKAN, BEBAS MENYESUAIKAN BAWAAN
                  child: drp.DateRangePickerWidget(
                    maxDate: DateTime.now(),
                    initialDateRange: controller.selectedDateRange.value,
                    onDateRangeChanged: (range) {
                      if (range != null) controller.updateDateRange(range);
                      Navigator.pop(context);
                    },
                    theme: drp.CalendarTheme(
                      selectedColor: Theme.of(context).primaryColor,
                      dayNameTextStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      inRangeColor: Theme.of(context).primaryColor.withOpacity(0.1),
                      inRangeTextStyle: TextStyle(color: Theme.of(context).primaryColor),
                      selectedTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      todayTextStyle: const TextStyle(fontWeight: FontWeight.bold),
                      defaultTextStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                      disabledTextStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                      radius: 12,
                      tileSize: 40,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSessionsBottomSheet() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: Column(
            mainAxisSize: MainAxisSize.min, // -> TINGGI MENGGUNAKAN MIN
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(top: 16, bottom: 16),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Daftar Lembar Absensi", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    IconButton(icon: const Icon(EvaIcons.close), padding: EdgeInsets.zero, constraints: const BoxConstraints(), onPressed: () => Navigator.pop(ctx)),
                  ],
                ),
              ),
              Divider(height: 24, color: Theme.of(context).dividerColor.withOpacity(0.05)),
              Flexible(
                // -> FLEXIBLE + SHRINKWRAP AGAR BOTTOM SHEET COMPACT
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  itemCount: controller.summarizedSessions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final s = controller.summarizedSessions[index];
                    final stats = s['stats'] as Map<String, dynamic>;
                    final isEvent = s['type'] == 'event';

                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(color: isEvent ? Colors.purple.withOpacity(0.1) : Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
                                child: Icon(isEvent ? EvaIcons.starOutline : EvaIcons.calendarOutline, size: 16, color: isEvent ? Colors.purple : Colors.blue),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s['title'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                    const SizedBox(height: 2),
                                    Text(s['date'], style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (stats['present'] > 0) _buildMicroBadge("Hadir", stats['present'], Colors.green),
                              if (stats['early'] > 0) _buildMicroBadge("Cepat", stats['early'], Colors.blue),
                              if (stats['late'] > 0) _buildMicroBadge("Telat", stats['late'], Colors.orange),
                              if (stats['permission'] > 0) _buildMicroBadge("Izin", stats['permission'], Colors.purple),
                              if (stats['sick'] > 0) _buildMicroBadge("Sakit", stats['sick'], Colors.amber),
                              if (stats['absent'] > 0) _buildMicroBadge("Alpa", stats['absent'], Colors.redAccent),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showClassFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min, // -> TINGGI MINIMAL
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(top: 16, bottom: 16),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Filter Kelas", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    IconButton(icon: const Icon(EvaIcons.close), padding: EdgeInsets.zero, constraints: const BoxConstraints(), onPressed: () => Navigator.pop(ctx)),
                  ],
                ),
              ),
              Divider(height: 24, color: Theme.of(context).dividerColor.withOpacity(0.05)),
              Flexible(
                // -> AGAR BISA SHRINKWRAP SEMPURNA
                child: Obx(
                  () => ListView.builder(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: controller.availableClassrooms.length,
                    itemBuilder: (context, index) {
                      final className = controller.availableClassrooms[index];
                      final isSelected = controller.selectedClassroom.value == className;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                        title: Text(
                          className,
                          style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface),
                        ),
                        trailing: isSelected ? Icon(EvaIcons.checkmark, color: Theme.of(context).primaryColor) : null,
                        onTap: () {
                          controller.updateClassFilter(className);
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDateRange({bool short = false}) {
    final range = controller.selectedDateRange.value;
    if (range == null) return "Pilih Tanggal";
    final fmt = short ? DateFormat('d MMM') : DateFormat('dd MMM yyyy');
    return "${fmt.format(range.start)} - ${fmt.format(range.end)}";
  }

  @override
  Widget build(BuildContext context) {
    // -> PENGGUNAAN CARD COLOR SEBAGAI BG MOBILE
    return Scaffold(
      backgroundColor: ResponsiveBuilder.isMobile(context) ? Theme.of(context).cardColor : Theme.of(context).scaffoldBackgroundColor,
      body: ResponsiveBuilder(
        mobileBuilder: (context, constraints) => CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            const MobileSliverAppbar(),
            ..._buildBodySlivers(context, isMobile: true),
          ],
        ),
        tabletBuilder: (context, constraints) => Column(
          children: [
            const MobileAppbar(),
            const SizedBox(height: 16), // -> JARAK 16px KE APPBAR
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  color: Theme.of(context).cardColor,
                  border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                ),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: _buildBodySlivers(context, isMobile: false),
                ),
              ),
            ),
          ],
        ),
        desktopBuilder: (context, constraints) => Column(
          children: [
            const DesktopAppBar(),
            const SizedBox(height: 16), // -> JARAK 16px KE APPBAR
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  color: Theme.of(context).cardColor,
                  border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                ),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: _buildBodySlivers(context, isMobile: false),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBodySlivers(BuildContext context, {required bool isMobile}) {
    return [
      SliverToBoxAdapter(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Padding(
              padding: isMobile ? const EdgeInsets.all(kSpacing) : EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- JUDUL & EXPORT ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Laporan Kehadiran", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Obx(
                        () => controller.isExporting.value
                            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : DynamicButton(
                                onTap: () => controller.exportToExcel(),
                                backgroundColor: Colors.green.shade600,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                borderRadius: BorderRadius.circular(10),
                                builder: (_) => const Row(
                                  children: [
                                    Icon(Remix.file_excel_2_line, color: Colors.white, size: 16),
                                    SizedBox(width: 6),
                                    Text(
                                      "Export",
                                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // --- RENTANG TANGGAL & DAFTAR ABSENSI (SPACE BETWEEN) ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        onTap: _showDateRangePicker,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(EvaIcons.calendarOutline, size: 18, color: Theme.of(context).primaryColor),
                              const SizedBox(width: 8),
                              Text(
                                _formatDateRange(short: isMobile),
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Theme.of(context).primaryColor),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.arrow_drop_down, size: 20, color: Theme.of(context).primaryColor),
                            ],
                          ),
                        ),
                      ),
                      DynamicButton(
                        onTap: _showSessionsBottomSheet,
                        backgroundColor: Theme.of(context).cardColor,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        borderRadius: BorderRadius.circular(12),
                        builder: (_) => Row(
                          children: [
                            Icon(Remix.file_list_3_line, size: 18, color: Theme.of(context).colorScheme.onSurface),
                            if (!isMobile) ...[
                              const SizedBox(width: 6),
                              Text(
                                "Daftar Absensi",
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // --- GRID STATISTIK TOTAL ---
                  _buildGlobalStatsGrid(isMobile),
                  const SizedBox(height: 24),

                  // --- BARIS PENCARIAN & FILTER KELAS ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween, // -> FILTER ADA DI KANAN
                    children: [
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 450), // -> MEMBATASI LEBAR SEARCH FIELD
                          child: TextField(
                            onChanged: (val) => controller.searchQuery.value = val,
                            decoration: AppDecoration.customInputDecoration(
                              context,
                              hintText: "Cari nama siswa...",
                              prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).disabledColor),
                              borderRadius: 12,
                            ),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      InkWell(
                        onTap: _showClassFilterBottomSheet,
                        borderRadius: BorderRadius.circular(12),
                        child: Obx(() {
                          final isFiltered = controller.selectedClassroom.value != 'Semua Kelas';
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isFiltered ? Theme.of(context).primaryColor.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.03),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: isFiltered ? Theme.of(context).primaryColor.withOpacity(0.3) : Theme.of(context).dividerColor.withOpacity(0.05)),
                            ),
                            child: Icon(EvaIcons.funnelOutline, size: 20, color: isFiltered ? Theme.of(context).primaryColor : Theme.of(context).disabledColor),
                          );
                        }),
                      ),
                    ],
                  ),
                  Obx(() {
                    if (controller.selectedClassroom.value != 'Semua Kelas') {
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          "Filter Aktif: ${controller.selectedClassroom.value}",
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),

      // --- DAFTAR SISWA ---
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? kSpacing : 0),
        sliver: Obx(() {
          if (controller.isLoading.value) {
            return const SliverToBoxAdapter(
              child: Center(
                child: Padding(padding: EdgeInsets.all(40.0), child: LoadingAnimationWidget()),
              ),
            );
          }
          if (controller.filteredStudentDetails.isEmpty) {
            return SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(40.0),
                  child: Column(
                    children: [
                      Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                      const SizedBox(height: 12),
                      Text("Tidak ada siswa ditemukan.", style: TextStyle(color: Theme.of(context).disabledColor)),
                    ],
                  ),
                ),
              ),
            );
          }
          return SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final entry = controller.filteredStudentDetails[index];
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: _StudentCompactCard(student: entry.key, stats: entry.value, isMobile: isMobile),
                  ),
                );
              },
              childCount: controller.filteredStudentDetails.length,
            ),
          );
        }),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 40)),
    ];
  }

  Widget _buildGlobalStatsGrid(bool isMobile) {
    return Obx(() {
      return LayoutBuilder(
        builder: (context, constraints) {
          final double spacing = 10.0;
          final int crossAxisCount = isMobile ? 3 : 6;
          final width = (constraints.maxWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: [
              _buildStatBox(width, "Hadir", controller.totalPresent.value, Colors.green, isMobile),
              _buildStatBox(width, "Cepat", controller.totalEarly.value, Colors.blue, isMobile),
              _buildStatBox(width, "Telat", controller.totalLate.value, Colors.orange, isMobile),
              _buildStatBox(width, "Izin", controller.totalPermission.value, Colors.purple, isMobile),
              _buildStatBox(width, "Sakit", controller.totalSick.value, Colors.amber, isMobile),
              _buildStatBox(width, "Alpa", controller.totalAbsent.value, Colors.redAccent, isMobile),
            ],
          );
        },
      );
    });
  }

  Widget _buildStatBox(double width, String label, int value, Color color, bool isMobile) {
    // Pada mobile gunakan warna dasar yg berbeda sedikit jika backgroundnya cardColor
    final bgColor = isMobile ? Theme.of(context).scaffoldBackgroundColor : Theme.of(context).cardColor;

    return Container(
      width: width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value.toString(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
          ),
        ],
      ),
    );
  }

  Widget _buildMicroBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: color),
          ),
          const SizedBox(width: 4),
          Text(
            count.toString(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// WIDGET KARTU SISWA COMPACT (MENGGUNAKAN BOTTOM SHEET UNTUK HISTORY)
// ============================================================================
class _StudentCompactCard extends StatelessWidget {
  final StudentAdmissionModel student;
  final StudentInstStats stats;
  final bool isMobile;

  const _StudentCompactCard({required this.student, required this.stats, required this.isMobile});

  void _showHistoryBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
          child: Column(
            mainAxisSize: MainAxisSize.min, // -> TINGGI DINAMIS SESUAI KONTEN
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(top: 16, bottom: 16),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                      child: Text(
                        student.name?.isNotEmpty == true ? student.name![0].toUpperCase() : '?',
                        style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            student.name ?? 'Unknown',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(student.className ?? '-', style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor)),
                        ],
                      ),
                    ),
                    IconButton(icon: const Icon(EvaIcons.close), padding: EdgeInsets.zero, constraints: const BoxConstraints(), onPressed: () => Navigator.pop(ctx)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (stats.present > 0) _buildMicroBadge("H", stats.present, Colors.green),
                    if (stats.early > 0) _buildMicroBadge("C", stats.early, Colors.blue),
                    if (stats.late > 0) _buildMicroBadge("T", stats.late, Colors.orange),
                    if (stats.permit > 0) _buildMicroBadge("I", stats.permit, Colors.purple),
                    if (stats.sick > 0) _buildMicroBadge("S", stats.sick, Colors.amber),
                    if (stats.absent > 0) _buildMicroBadge("A", stats.absent, Colors.redAccent),
                  ],
                ),
              ),
              Divider(height: 24, color: Theme.of(context).dividerColor.withOpacity(0.05)),
              Flexible(
                // -> SHRINK WRAP UNTUK ISI BOTTOM SHEET
                child: stats.history.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        child: Center(
                          child: Text("Tidak ada riwayat kehadiran.", style: TextStyle(color: Theme.of(context).disabledColor)),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        itemCount: stats.history.length,
                        itemBuilder: (context, index) => _buildHistoryRow(context, stats.history[index]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMicroBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
          ),
          const SizedBox(width: 4),
          Text(
            count.toString(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryRow(BuildContext context, SessionAttendanceDetail detail) {
    Color statusColor = Colors.redAccent;
    String statusText = "Alpa";

    if (detail.finalStatus == 'present') {
      statusColor = Colors.green;
      statusText = "Hadir";
    } else if (detail.finalStatus == 'late') {
      statusColor = Colors.orange;
      statusText = "Telat";
    } else if (detail.finalStatus == 'early') {
      statusColor = Colors.blue;
      statusText = "Cepat";
    } else if (detail.finalStatus == 'permission') {
      statusColor = Colors.purple;
      statusText = "Izin";
    } else if (detail.finalStatus == 'sick') {
      statusColor = Colors.amber;
      statusText = "Sakit";
    }

    final dateStr = DateFormat('dd MMM yyyy').format(detail.date);
    final inStr = detail.inTime != null ? DateFormat('HH:mm').format(detail.inTime!) : '--:--';
    final outStr = detail.outTime != null ? DateFormat('HH:mm').format(detail.outTime!) : '--:--';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(detail.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 2),
                Text("$dateStr • In: $inStr - Out: $outStr", style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
                if (detail.notes != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      "📝 ${detail.notes}",
                      style: TextStyle(fontSize: 10, color: Colors.purple.shade400, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Text(
              statusText,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // -> PENGATURAN WARNA KARTU AGAR KONTRAS DI MOBILE
    final cardBgColor = isMobile ? Theme.of(context).scaffoldBackgroundColor : Theme.of(context).cardColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showHistoryBottomSheet(context),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBgColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 4))],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start, // -> RATA ATAS (CROSS AXIS ALIGNMENT START)
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                child: Text(
                  student.name?.isNotEmpty == true ? student.name![0].toUpperCase() : '?',
                  style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.name ?? 'Unknown',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(student.className ?? '-', style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (stats.present > 0) _buildMicroBadge("H", stats.present, Colors.green),
                        if (stats.early > 0) _buildMicroBadge("C", stats.early, Colors.blue),
                        if (stats.late > 0) _buildMicroBadge("T", stats.late, Colors.orange),
                        if (stats.permit > 0) _buildMicroBadge("I", stats.permit, Colors.purple),
                        if (stats.sick > 0) _buildMicroBadge("S", stats.sick, Colors.amber),
                        if (stats.absent > 0) _buildMicroBadge("A", stats.absent, Colors.redAccent),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _PercentBadge(percent: stats.percent),
            ],
          ),
        ),
      ),
    );
  }
}

class _PercentBadge extends StatelessWidget {
  final double percent;
  const _PercentBadge({required this.percent});

  @override
  Widget build(BuildContext context) {
    Color c = percent >= 80 ? const Color(0xFF059669) : (percent >= 50 ? const Color(0xFFD97706) : const Color(0xFFDC2626));
    Color bg = percent >= 80 ? const Color(0xFFD1FAE5) : (percent >= 50 ? const Color(0xFFFEF3C7) : const Color(0xFFFEE2E2));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(
        "${percent.toStringAsFixed(0)}%",
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: c),
      ),
    );
  }
}
