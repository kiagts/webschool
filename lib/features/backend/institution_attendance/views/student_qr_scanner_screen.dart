import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../controllers/student_qr_scanner_controller.dart';

class StudentQrScannerScreen extends StatefulWidget {
  const StudentQrScannerScreen({super.key});

  @override
  State<StudentQrScannerScreen> createState() => _StudentQrScannerScreenState();
}

class _StudentQrScannerScreenState extends State<StudentQrScannerScreen> {
  late StudentQrScannerController controller;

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
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: isScanning ? _buildScannerMode(context) : _buildSelectionMode(context),
        ),
      );
    });
  }

  Widget _buildSelectionMode(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAppBar(title: "Pilih Jadwal Absensi", showBack: true),
          Expanded(
            child: Obx(() {
              if (controller.isInitializing.value) {
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      LoadingAnimationWidget(),
                      SizedBox(height: 16),
                      Text("Menyiapkan jadwal hari ini...", style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                );
              }

              if (controller.availableSessions.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(EvaIcons.calendarOutline, size: 64, color: Colors.grey.withOpacity(0.3)),
                      const SizedBox(height: 16),
                      const Text("Tidak ada jadwal absensi hari ini", style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: controller.availableSessions.length,
                itemBuilder: (context, index) {
                  final session = controller.availableSessions[index];
                  return _buildSessionCard(session);
                },
              );
            }),
          ),
        ],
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
    if (status == 'present') return Colors.green;
    if (status == 'late' || status == 'early') return Colors.orange;
    if (status == 'late_checkout') return Colors.purple;
    return Colors.grey;
  }

  Widget _buildSessionCard(AttendanceSessionUI session) {
    // === TAMPILAN KHUSUS JIKA HARI INI LIBUR / SPECIAL CASE NON-AKTIF ===
    if (session.isHoliday) {
      // PERBAIKAN: Jika Judul bukan 'Holiday' bawaan, tampilkan judul Special Case-nya
      final displayTitle = session.title == 'Holiday' ? 'Today is Free!' : session.title;
      // Gunakan deskripsi dari DB jika ada, jika tidak, gunakan default
      final displayDesc = session.description ?? session.holidayMessage ?? 'Tidak ada absensi yang perlu dilakukan hari ini.';

      return Container(
        margin: const EdgeInsets.only(bottom: 24),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFF4CAF50).withOpacity(0.15)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 20, offset: const Offset(0, 10))],
        ),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF4CAF50).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(EvaIcons.smilingFaceOutline, color: Color(0xFF4CAF50), size: 48),
              ),
              const SizedBox(height: 20),

              // Menampilkan Judul Acara (Besar)
              Text(
                displayTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF4CAF50), height: 1.2),
              ),
              const SizedBox(height: 12),

              // Menampilkan Deskripsi/Catatan (Lebih Kecil)
              Text(
                displayDesc,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500, height: 1.4),
              ),
            ],
          ),
        ),
      );
    }

    // === TAMPILAN NORMAL (ABSENSI AKTIF) ===
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    session.isDaily ? EvaIcons.clockOutline : EvaIcons.starOutline,
                    color: Theme.of(context).primaryColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.title,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        session.description ?? (session.isDaily ? "Jadwal Rutin Sekolah" : "Acara Tambahan"),
                        style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // INFO RENTANG WAKTU & STATUS (MASUK vs PULANG)
            Row(
              children: [
                Expanded(
                  child: _buildTimeInfoBox(
                    label: "ABSEN MASUK",
                    timeRange: session.checkInTimeRange,
                    scannedTime: session.checkInTime,
                    statusText: _translateStatus(session.checkInStatus, true),
                    statusColor: _getStatusColor(session.checkInStatus),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildTimeInfoBox(
                    label: "ABSEN PULANG",
                    timeRange: session.checkOutTimeRange,
                    scannedTime: session.checkOutTime,
                    statusText: _translateStatus(session.checkOutStatus, false),
                    statusColor: _getStatusColor(session.checkOutStatus),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // TOMBOL AKSI
            Row(
              children: [
                Expanded(
                  child: _buildActionBtn(
                    title: session.hasCheckedIn ? "Tuntas" : "Scan Masuk",
                    icon: EvaIcons.logInOutline,
                    color: const Color(0xFF4CAF50), // Soft Green
                    isDisabled: session.hasCheckedIn,
                    onTap: () => controller.startScan(session.id, session.title, 'checkin'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildActionBtn(
                    title: session.hasCheckedOut ? "Tuntas" : "Scan Pulang",
                    icon: EvaIcons.logOutOutline,
                    color: const Color(0xFFE56A63), // Soft Red
                    isDisabled: !session.hasCheckedIn || session.hasCheckedOut,
                    onTap: () => controller.startScan(session.id, session.title, 'checkout'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // WIDGET KOTAK INFORMASI WAKTU
  Widget _buildTimeInfoBox({required String label, required String timeRange, required String? scannedTime, required String statusText, required Color statusColor}) {
    bool hasScanned = scannedTime != null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Theme.of(context).disabledColor),
              ),
              if (hasScanned) Icon(EvaIcons.checkmarkCircle2, size: 12, color: statusColor),
            ],
          ),
          const SizedBox(height: 8),

          // Rentang Waktu
          Row(
            children: [
              Icon(EvaIcons.clockOutline, size: 12, color: Theme.of(context).disabledColor),
              const SizedBox(width: 4),
              Text(
                timeRange,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Hasil Scan & Badge
          if (hasScanned)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(scannedTime, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                    child: Text(
                      statusText,
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: statusColor),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            )
          else
            const Text(
              "--:--",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.grey),
            ),
        ],
      ),
    );
  }

  Widget _buildActionBtn({required String title, required IconData icon, required Color color, required bool isDisabled, required VoidCallback onTap}) {
    return Material(
      color: isDisabled ? Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5) : color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: [
              Icon(icon, color: isDisabled ? Theme.of(context).disabledColor : color, size: 24),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: isDisabled ? Theme.of(context).disabledColor : color),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // 2. MODE KAMERA SCANNER (DIBUKA SETELAH TOMBOL DI-KLIK)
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
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 10, bottom: 20, left: 16, right: 16),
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
                  icon: const Icon(EvaIcons.close, color: Colors.white, size: 32),
                  onPressed: () => controller.cancelScan(),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(EvaIcons.flashOutline, color: Colors.white),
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
              border: Border.all(color: Theme.of(context).primaryColor, width: 4),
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
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Column(
                  children: [
                    Text(
                      controller.selectedMode == 'checkin' ? "Scan untuk Masuk" : "Scan untuk Pulang",
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      controller.selectedSessionTitle ?? '',
                      style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12),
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
                    LoadingAnimationWidget(),
                    const SizedBox(height: 20),
                    Text(
                      "Memverifikasi...",
                      style: TextStyle(color: Colors.white.withOpacity(0.9), fontWeight: FontWeight.bold, fontSize: 15),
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

  Widget _buildAppBar({required String title, bool showBack = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          if (showBack) IconButton(icon: const Icon(EvaIcons.arrowBackOutline), onPressed: () => context.pop()),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
