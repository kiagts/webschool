import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'dynamic_qr_attendance_screen.dart';
import '../controllers/attendance_recap_controller.dart';
import 'barcode_attendance_screen.dart';

class AttendanceRecapScreen extends StatefulWidget {
  const AttendanceRecapScreen({super.key});

  @override
  State<AttendanceRecapScreen> createState() => _AttendanceRecapScreenState();
}

class _AttendanceRecapScreenState extends State<AttendanceRecapScreen> {
  late AttendanceRecapController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(AttendanceRecapController(context: context));
  }

  @override
  void dispose() {
    Get.delete<AttendanceRecapController>();
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: controller.selectedDate.value,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(primary: Theme.of(context).primaryColor),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      controller.changeDate(picked);
    }
  }

  void _showMethodsBottomSheet() {
    final isToday = controller.selectedDate.value.day == DateTime.now().day && controller.selectedDate.value.month == DateTime.now().month && controller.selectedDate.value.year == DateTime.now().year;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true, // Memungkinkan bottom sheet menyesuaikan isi
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            // FIX: Mengatasi RenderFlex Overflow
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: !isToday
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(EvaIcons.infoOutline, size: 56, color: Colors.orange.withOpacity(0.8)),
                        const SizedBox(height: 16),
                        const Text("Hanya Tersedia Hari Ini", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(
                          "Alat absensi operasional hanya dapat diakses pada tanggal hari ini.",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                        ),
                        const SizedBox(height: 24),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Pilih Metode Absensi", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text("Gunakan salah satu cara di bawah ini untuk mendata kehadiran.", style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
                        const SizedBox(height: 24),

                        _buildBottomSheetOption(
                          icon: Icons.qr_code_scanner,
                          color: Theme.of(context).primaryColor,
                          title: "Stasiun Scanner (Kamera/Barcode)",
                          subtitle: "Admin memindai ID Card atau Barcode Siswa",
                          onTap: () {
                            Navigator.pop(ctx);
                            final sessionTitle = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value)?.title;
                            AppRoutes.pushGlobalScreen(
                              child: BarcodeAttendanceScreen(
                                eventId: controller.selectedSessionId.value,
                                eventTitle: sessionTitle,
                              ),
                            ).then((_) => controller.changeSession(controller.selectedSessionId.value));
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildBottomSheetOption(
                          icon: EvaIcons.monitorOutline,
                          color: Colors.teal,
                          title: "Kiosk QR Code (Siswa Scan)",
                          subtitle: "Buka layar penuh QR Code. Siswa memindai dari HP",
                          onTap: () {
                            Navigator.pop(ctx);
                            final sessionTitle = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value)?.title;
                            AppRoutes.pushGlobalScreen(
                              child: DynamicQrAttendanceScreen(
                                eventId: controller.selectedSessionId.value,
                                eventTitle: sessionTitle,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildBottomSheetOption(
                          icon: EvaIcons.hardDriveOutline,
                          color: Colors.purple,
                          title: "Sinkronisasi Fingerprint",
                          subtitle: "Tarik data terbaru dari mesin ZKTeco / Biometrik",
                          onTap: () {
                            Navigator.pop(ctx);
                            Get.snackbar("Sync Fingerprint", "Proses sinkronisasi berjalan di latar belakang...", backgroundColor: Theme.of(context).cardColor);
                          },
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomSheetOption({required IconData icon, required Color color, required String title, required String subtitle, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.05)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6), fontSize: 11)),
                ],
              ),
            ),
            Icon(EvaIcons.arrowIosForwardOutline, color: color.withOpacity(0.5)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Rekap Kehadiran", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
      ),
      body: Obx(() {
        // HANYA MUNCUL SAAT LOAD AWAL HALAMAN (BUKAN SAAT GANTI TAB)
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(kSpacing),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // --- 1. HEADER TANGGAL & ALAT ABSEN (MODERN) ---
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            InkWell(
                              onTap: () => _pickDate(context),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).primaryColor.withOpacity(0.05),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(EvaIcons.calendarOutline, size: 18, color: Theme.of(context).primaryColor),
                                    const SizedBox(width: 8),
                                    Text(
                                      DateFormat('dd MMM yyyy').format(controller.selectedDate.value),
                                      style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.arrow_drop_down, size: 20, color: Theme.of(context).primaryColor),
                                  ],
                                ),
                              ),
                            ),

                            // TOMBOL MODERN: ALAT ABSEN
                            InkWell(
                              onTap: _showMethodsBottomSheet,
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).primaryColor,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
                                ),
                                child: const Row(
                                  children: [
                                    Icon(EvaIcons.gridOutline, size: 18, color: Colors.white),
                                    SizedBox(width: 8),
                                    Text(
                                      "Alat Absen",
                                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // --- 2. STATISTIK COMPACT ---
                        _buildStatsGrid(),
                        const SizedBox(height: 32),

                        // --- 3. JADWAL SESI & EVENT (MODERN TAB) ---
                        if (controller.availableSessions.length > 1) ...[
                          const Text("Jadwal Sesi & Event", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 40,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: controller.availableSessions.length,
                              separatorBuilder: (context, index) => const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final session = controller.availableSessions[index];
                                final isSelected = controller.selectedSessionId.value == session.id;

                                return _buildModernTab(session, isSelected);
                              },
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],

                        // --- 4. FILTER STATUS ---
                        Row(
                          children: [
                            const Text("Daftar Siswa", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildFilterBtn("Semua", "all"),
                                  _buildFilterBtn("Sudah", "attended"),
                                  _buildFilterBtn("Belum", "absent"),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),

                // --- 5. DAFTAR SISWA & STATUS (DENGAN SILENT LOADING) ---
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: kSpacing),
                  sliver: controller.isFetchingRecords.value
                      // LOADING KHUSUS LIST SAAT GANTI TAB
                      ? const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(40.0),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        )
                      : controller.filteredStudentRecords.isEmpty
                      ? SliverToBoxAdapter(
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
                        )
                      : SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final data = controller.filteredStudentRecords[index];
                              return _buildStudentCard(data);
                            },
                            childCount: controller.filteredStudentRecords.length,
                          ),
                        ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),
        );
      }),
    );
  }

  // --- WIDGET MODERN TAB SESI ---
  Widget _buildModernTab(AttendanceSessionItem session, bool isSelected) {
    return GestureDetector(
      onTap: () => controller.changeSession(session.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.05),
          borderRadius: BorderRadius.circular(20), // Bentuk Pill modern
          boxShadow: isSelected ? [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))] : [],
        ),
        child: Text(
          session.title,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  // --- WIDGET TOMBOL FILTER ---
  Widget _buildFilterBtn(String title, String mode) {
    final isSelected = controller.filterMode.value == mode;
    return InkWell(
      onTap: () => controller.changeFilter(mode),
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).cardColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))] : [],
        ),
        child: Text(
          title,
          style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).disabledColor),
        ),
      ),
    );
  }

  Widget _buildStatsGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double spacing = 12.0; // DIBUAT LEBIH COMPACT (Semula 16)
        final int crossAxisCount = ResponsiveBuilder.isMobile(context) ? 3 : 4;
        final width = (constraints.maxWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            _buildStatBox(width, "Hadir", controller.presentCount.value, EvaIcons.checkmarkCircle2Outline, Colors.green),
            _buildStatBox(width, "Terlambat", controller.lateCount.value, EvaIcons.alertTriangleOutline, Colors.orange),
            _buildStatBox(width, "Belum Absen", controller.absentCount.value, EvaIcons.closeCircleOutline, Colors.redAccent),
            if (!ResponsiveBuilder.isMobile(context)) _buildStatBox(width, "Total Siswa", controller.totalStudents.value, EvaIcons.peopleOutline, Colors.blue),
          ],
        );
      },
    );
  }

  Widget _buildStatBox(double width, String label, int value, IconData icon, Color color) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12), // DIBUAT LEBIH COMPACT
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16), // Ujung lebih membulat
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.03)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6), // Padding icon lebih kecil
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 12),
          Text(
            value.toString(),
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentCard(Map<String, dynamic> data) {
    final status = data['status'];
    final bool isPresent = status == 'present';
    final bool isLate = status == 'late';

    Color statusColor = Colors.redAccent;
    String statusText = "Belum Hadir";

    if (isPresent) {
      statusColor = Colors.green;
      statusText = "Tepat Waktu";
    } else if (isLate) {
      statusColor = Colors.orange;
      statusText = "Terlambat";
    }

    final timeStr = data['check_in_time'] != null ? DateFormat('HH:mm').format((data['check_in_time'] as Timestamp).toDate()) : '--:--';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.03)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: statusColor.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(isPresent ? EvaIcons.checkmark : (isLate ? EvaIcons.clockOutline : EvaIcons.close), color: statusColor, size: 18),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(data['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(6)),
                      child: Text(data['class_name'], style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 8),
                    if (data['scanned_by'] != null) Text("via ${data['scanned_by']}", style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(timeStr, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              const SizedBox(height: 4),
              Text(
                statusText,
                style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
