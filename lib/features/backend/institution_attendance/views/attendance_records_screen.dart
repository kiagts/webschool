import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/institution_attendance/views/institution_attendance_recap_screen.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'dynamic_qr_attendance_screen.dart';
import '../controllers/attendance_records_controller.dart';
import 'barcode_attendance_screen.dart';

// ---> IMPORT USER CONTROLLER <---
import 'package:skulhub/controller/user_controller.dart';

class AttendanceRecordsScreen extends StatefulWidget {
  const AttendanceRecordsScreen({super.key});

  @override
  State<AttendanceRecordsScreen> createState() => _AttendanceRecordsScreenState();
}

class _AttendanceRecordsScreenState extends State<AttendanceRecordsScreen> {
  late AttendanceRecordsController controller;
  // ---> INISIALISASI USER CONTROLLER <---
  final userController = Get.find<UserController>();

  @override
  void initState() {
    super.initState();
    controller = Get.put(AttendanceRecordsController(context: context));
  }

  @override
  void dispose() {
    Get.delete<AttendanceRecordsController>();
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

  void _showClassFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Pilih Kelas", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    IconButton(
                      icon: const Icon(EvaIcons.close),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
              Flexible(
                child: Obx(
                  () => ListView.builder(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    itemCount: controller.availableClasses.length,
                    itemBuilder: (context, index) {
                      final className = controller.availableClasses[index];
                      final isSelected = controller.selectedClassFilter.value == className;

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                        title: Text(
                          className,
                          style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface),
                        ),
                        trailing: isSelected ? Icon(EvaIcons.checkmark, color: Theme.of(context).primaryColor) : null,
                        onTap: () {
                          controller.selectedClassFilter.value = className;
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  void _showMethodsBottomSheet() {
    final isToday = controller.selectedDate.value.day == DateTime.now().day && controller.selectedDate.value.month == DateTime.now().month && controller.selectedDate.value.year == DateTime.now().year;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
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
                          title: "Stasiun Scanner",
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
                            AppRoutes.pushGlobalScreen(
                              child: DynamicQrAttendanceScreen(),
                            );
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
        title: const Text("Rekaman Kehadiran", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
      ),

      // =================================================================
      // FLOATING ACTION BUTTON UNTUK "METODE ABSEN"
      // =================================================================
      floatingActionButton: Obx(() {
        final isAdmin = userController.userData.value?.role == 'admin';
        final isOfficer = userController.isAttendanceOfficer;

        // PENAMBAHAN: Cek jika sesi yang dipilih adalah harian dan sedang libur
        final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
        final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

        if (isCurrentSessionHoliday) return const SizedBox.shrink();

        // Hanya tampilkan jika Admin atau Guru yang ditunjuk sebagai Petugas
        if (isAdmin || isOfficer) {
          return FloatingActionButton.extended(
            onPressed: _showMethodsBottomSheet,
            backgroundColor: Theme.of(context).primaryColor,
            elevation: 4,
            label: const Row(
              children: [
                // Menggunakan Icon yang merepresentasikan Registrasi/Absensi
                Icon(Icons.how_to_reg_rounded, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text(
                  "Metode Absen",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
          );
        }
        return const SizedBox.shrink();
      }),

      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());

        // PENAMBAHAN: Cek State Hari Libur
        final currentSession = controller.availableSessions.firstWhereOrNull((s) => s.id == controller.selectedSessionId.value);
        final isCurrentSessionHoliday = controller.isHolidayState.value && currentSession?.type == 'daily';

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
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // 1. DATE PICKER (DIBUNGKUS FLEXIBLE AGAR TIDAK OVERFLOW)
                            Flexible(
                              child: InkWell(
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
                                      Flexible(
                                        child: Text(
                                          DateFormat('dd MMM yyyy').format(controller.selectedDate.value),
                                          style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(Icons.arrow_drop_down, size: 20, color: Theme.of(context).primaryColor),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(width: 8), // Spacer jika layar terlalu kecil
                            // 2. TOMBOL REKAP SAJA YANG TERSISA DI ATAS
                            Obx(() {
                              final isAdmin = userController.userData.value?.role == 'admin';
                              final isOfficer = userController.isAttendanceOfficer;
                              final canRecap = userController.officerData.value?.canRecapAttendance == true;

                              if (isAdmin || (isOfficer && canRecap)) {
                                return InkWell(
                                  onTap: () {
                                    AppRoutes.pushGlobalScreen(
                                      child: InstitutionAttendanceRecapScreen(),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade400,
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [BoxShadow(color: Colors.orange.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(EvaIcons.fileTextOutline, size: 18, color: Colors.white),
                                        SizedBox(width: 6),
                                        Text(
                                          "Rekap",
                                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }
                              return const SizedBox.shrink();
                            }),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // TAB SESI DIPINDAHKAN KE ATAS AGAR TETAP BISA DIKLIK SAAT LIBUR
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

                        // PENAMBAHAN: KONDISIONAL TAMPILAN LIBUR VS NORMAL
                        if (isCurrentSessionHoliday) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                            decoration: BoxDecoration(
                              color: const Color(0xFF4CAF50).withOpacity(0.05),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: const Color(0xFF4CAF50).withOpacity(0.15)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(EvaIcons.smilingFaceOutline, size: 64, color: Color(0xFF4CAF50)),
                                const SizedBox(height: 16),
                                const Text(
                                  "Today is Free!",
                                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF4CAF50)),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  controller.holidayMessageState.value.isNotEmpty ? controller.holidayMessageState.value : "Tidak ada catatan absensi harian untuk hari libur ini.",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          _buildStatsGrid(),
                          const SizedBox(height: 32),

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
                                    _buildFilterBtn("Hadir", "attended"),
                                    _buildFilterBtn("Alpa", "absent"),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  onChanged: (val) => controller.searchQuery.value = val,
                                  decoration: InputDecoration(
                                    hintText: "Cari nama siswa...",
                                    hintStyle: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor),
                                    prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).disabledColor),
                                    isDense: true,
                                    filled: true,
                                    fillColor: Theme.of(context).scaffoldBackgroundColor,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.3)),
                                    ),
                                  ),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                                ),
                              ),
                              const SizedBox(width: 12),
                              InkWell(
                                onTap: _showClassFilterBottomSheet,
                                borderRadius: BorderRadius.circular(12),
                                child: Obx(() {
                                  final isFiltered = controller.selectedClassFilter.value != 'Semua Kelas';
                                  return Container(
                                    padding: const EdgeInsets.all(11),
                                    decoration: BoxDecoration(
                                      color: isFiltered ? Theme.of(context).primaryColor.withOpacity(0.1) : Theme.of(context).scaffoldBackgroundColor,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: isFiltered ? Theme.of(context).primaryColor.withOpacity(0.3) : Theme.of(context).dividerColor.withOpacity(0.1)),
                                    ),
                                    child: Icon(EvaIcons.funnelOutline, size: 22, color: isFiltered ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                                  );
                                }),
                              ),
                            ],
                          ),

                          Obx(() {
                            if (controller.selectedClassFilter.value != 'Semua Kelas') {
                              return Padding(
                                padding: const EdgeInsets.only(top: 8.0),
                                child: Text(
                                  "Menampilkan kelas: ${controller.selectedClassFilter.value}",
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          }),
                          const SizedBox(height: 16),
                        ], // End Else
                      ],
                    ),
                  ),
                ),

                // PENAMBAHAN: SEMBUNYIKAN DAFTAR SISWA JIKA LIBUR
                if (!isCurrentSessionHoliday)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: kSpacing),
                    sliver: controller.isFetchingRecords.value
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
                const SliverToBoxAdapter(child: SizedBox(height: 80)), // Ruang ekstra di bawah untuk area FAB
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildModernTab(AttendanceSessionItem session, bool isSelected) {
    return GestureDetector(
      onTap: () => controller.changeSession(session.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.05),
          borderRadius: BorderRadius.circular(20),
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
        final double spacing = 12.0;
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
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.03)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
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
    final bool isAbsent = status == 'absent';

    Color globalColor = Colors.green;
    IconData globalIcon = EvaIcons.checkmark;

    if (isAbsent) {
      globalColor = Colors.redAccent;
      globalIcon = EvaIcons.close;
    } else if (status == 'late' || status == 'late_and_early') {
      globalColor = Colors.orange;
      globalIcon = EvaIcons.clockOutline;
    }

    final inTimeStr = data['check_in_time'] != null ? DateFormat('HH:mm').format((data['check_in_time'] as Timestamp).toDate()) : '--:--';
    final outTimeStr = data['check_out_time'] != null ? DateFormat('HH:mm').format((data['check_out_time'] as Timestamp).toDate()) : '--:--';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: globalColor.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(globalIcon, color: globalColor, size: 18),
          ),
          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data['name'],
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),

                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.05), borderRadius: BorderRadius.circular(4)),
                      child: Text(
                        data['class_name'],
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (data['scanned_by'] != null) Text("via ${data['scanned_by']}", style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor)),
                  ],
                ),
                const SizedBox(height: 12),

                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(EvaIcons.logInOutline, size: 14, color: Theme.of(context).disabledColor),
                            const SizedBox(width: 6),
                            Text(inTimeStr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                            const SizedBox(width: 6),
                            _buildStatusChip(data['check_in_status']),
                          ],
                        ),
                      ),
                      Container(height: 16, width: 1, color: Theme.of(context).dividerColor.withOpacity(0.1)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Row(
                          children: [
                            Icon(EvaIcons.logOutOutline, size: 14, color: Theme.of(context).disabledColor),
                            const SizedBox(width: 6),
                            Text(outTimeStr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                            const SizedBox(width: 6),
                            _buildStatusChip(data['check_out_status']),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String? rawStatus) {
    if (rawStatus == null) return Text("-", style: TextStyle(fontSize: 10, color: Theme.of(context).disabledColor));

    String text = "Tepat";
    Color color = Colors.green;

    if (rawStatus == 'late') {
      text = "Telat";
      color = Colors.redAccent;
    } else if (rawStatus == 'early') {
      text = "Cepat";
      color = Colors.orange;
    } else if (rawStatus == 'late_checkout') {
      text = "Lembur";
      color = Colors.purple;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }
}
