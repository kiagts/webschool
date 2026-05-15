import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../controllers/barcode_attendance_controller.dart';

class BarcodeAttendanceScreen extends StatefulWidget {
  final String? eventId;
  final String? eventTitle;

  const BarcodeAttendanceScreen({super.key, this.eventId, this.eventTitle});

  @override
  State<BarcodeAttendanceScreen> createState() => _BarcodeAttendanceScreenState();
}

class _BarcodeAttendanceScreenState extends State<BarcodeAttendanceScreen> {
  late BarcodeAttendanceController controller;
  late MobileScannerController cameraController;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      BarcodeAttendanceController(context: context, eventId: widget.eventId),
      tag: widget.eventId ?? 'daily_attendance',
    );

    cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );
  }

  @override
  void dispose() {
    cameraController.dispose();
    Get.delete<BarcodeAttendanceController>(tag: widget.eventId ?? 'daily_attendance');
    super.dispose();
  }

  void _showQueueManager() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => GetBuilder<BarcodeAttendanceController>(
        tag: widget.eventId ?? 'daily_attendance',
        builder: (ctrl) {
          final items = ctrl.unsyncedQueue.entries.toList();

          return Container(
            padding: const EdgeInsets.all(24),
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Antrean Offline", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        Text("${items.length} data belum terkirim", style: TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                    IconButton(icon: const Icon(EvaIcons.close), onPressed: () => Navigator.pop(context)),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: DynamicButton(
                        onTap: ctrl.isSyncing.value ? null : () => ctrl.syncPendingData(showNotification: true),
                        backgroundColor: Theme.of(context).primaryColor,
                        borderRadius: BorderRadius.circular(12),
                        builder: (_) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: ctrl.isSyncing.value
                                ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : const Text(
                                    "Sync Sekarang",
                                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    DynamicButton(
                      onTap: items.isEmpty
                          ? null
                          : () => AppDialog.show(
                              context: context,
                              title: "Hapus Semua Antrean?",
                              content: "Data absensi yang belum disinkron akan hilang permanen.",
                              confirmText: "Hapus Semua",
                              onConfirm: () => ctrl.clearAllQueue(),
                            ),
                      backgroundColor: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      builder: (_) => const Padding(
                        padding: EdgeInsets.all(12.0),
                        child: Icon(EvaIcons.trash2Outline, color: Colors.red),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(),
                Expanded(
                  child: items.isEmpty
                      ? const Center(child: Text("Antrean kosong"))
                      : ListView.separated(
                          physics: const BouncingScrollPhysics(),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => Divider(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                          itemBuilder: (context, index) {
                            final studentId = items[index].key;
                            final data = items[index].value['record_data'];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(data['student_name'] ?? 'Unknown', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              subtitle: Text("ID: ${data['barcode']}", style: const TextStyle(fontSize: 11)),
                              trailing: IconButton(
                                icon: const Icon(EvaIcons.trashOutline, size: 18, color: Colors.grey),
                                onPressed: () => ctrl.removeFromQueue(studentId),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final headerTitle = widget.eventId != null ? "Scanner: ${widget.eventTitle}" : "Scanner Absensi Harian";

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(headerTitle, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        actions: [
          // --- INDIKATOR OFFLINE/SYNC MANAGER ---
          Obx(() {
            final pendingCount = controller.pendingSyncCount.value;
            if (pendingCount == 0 && !controller.isSyncing.value) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.only(right: 8.0, top: 10, bottom: 10),
              child: InkWell(
                onTap: _showQueueManager,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: controller.isSyncing.value ? Colors.blue.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: controller.isSyncing.value ? Colors.blue.withOpacity(0.3) : Colors.orange.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      if (controller.isSyncing.value) const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)) else const Icon(EvaIcons.cloudUploadOutline, color: Colors.orange, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        controller.isSyncing.value ? "Syncing..." : "$pendingCount pending",
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: controller.isSyncing.value ? Colors.blue : Colors.orange.shade700),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),

          Obx(
            () => controller.isCameraMode.value
                ? IconButton(
                    icon: const Icon(EvaIcons.flashOutline),
                    onPressed: () => cameraController.toggleTorch(),
                    tooltip: "Nyalakan Flash",
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(kSpacing),
        child: Obx(() {
          if (controller.isInitializingData.value) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 24),
                  Text(
                    "Menyiapkan Database Siswa...\nMohon tunggu sebentar agar proses scanning lebih cepat.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w600, height: 1.4),
                  ),
                ],
              ),
            );
          }

          return isDesktop ? _buildDesktopLayout() : _buildMobileLayout();
        }),
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Column(
            children: [
              _buildModeToggle(),
              const SizedBox(height: 16),
              Expanded(child: _buildScannerArea()),
            ],
          ),
        ),
        const SizedBox(width: 24),
        Expanded(flex: 3, child: _buildLogArea()),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return Column(
      children: [
        _buildModeToggle(),
        const SizedBox(height: 16),
        SizedBox(height: MediaQuery.of(context).size.height * 0.4, child: _buildScannerArea()),
        const SizedBox(height: 16),
        Expanded(child: _buildLogArea()),
      ],
    );
  }

  Widget _buildModeToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Obx(
        () => Row(
          children: [
            Expanded(
              child: _buildToggleButton(title: "Kamera Device", icon: EvaIcons.cameraOutline, isSelected: controller.isCameraMode.value, onTap: () => controller.toggleMode(true)),
            ),
            Expanded(
              child: _buildToggleButton(title: "External Scanner", icon: EvaIcons.hardDriveOutline, isSelected: !controller.isCameraMode.value, onTap: () => controller.toggleMode(false)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleButton({required String title, required IconData icon, required bool isSelected, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).cardColor : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: isSelected ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))] : [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScannerArea() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Obx(() {
        if (controller.isCameraMode.value) {
          return Stack(
            children: [
              MobileScanner(
                controller: cameraController,
                onDetect: (capture) {
                  final List<Barcode> barcodes = capture.barcodes;
                  if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                    controller.processBarcode(barcodes.first.rawValue!);
                  }
                },
              ),
              Center(
                child: Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.8), width: 3),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Center(
                    child: Text(
                      'Arahkan Barcode ke sini',
                      style: TextStyle(color: Colors.white.withOpacity(0.8), fontWeight: FontWeight.bold, backgroundColor: Colors.black45),
                    ),
                  ),
                ),
              ),
            ],
          );
        } else {
          return Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(EvaIcons.hardDriveOutline, size: 64, color: Theme.of(context).primaryColor.withOpacity(0.5)),
                const SizedBox(height: 16),
                const Text("Sistem Siap Menerima Input Scanner", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                Text(
                  "Pastikan kursor berada di kotak bawah ini sebelum mulai memindai.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: controller.externalScannerController,
                  focusNode: controller.externalScannerFocus,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, letterSpacing: 2),
                  decoration: InputDecoration(
                    hintText: "Klik disini jika scanner tidak merespon",
                    filled: true,
                    fillColor: Theme.of(context).scaffoldBackgroundColor,
                    contentPadding: const EdgeInsets.symmetric(vertical: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.3)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: Theme.of(context).primaryColor, width: 2),
                    ),
                  ),
                  onSubmitted: (value) => controller.processBarcode(value),
                ),
              ],
            ),
          );
        }
      }),
    );
  }

  Widget _buildLogArea() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                  child: const Icon(EvaIcons.listOutline, size: 18, color: Colors.orange),
                ),
                const SizedBox(width: 12),
                const Text("Riwayat Pemindaian", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
          ),
          Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.1)),
          Expanded(
            child: Obx(() {
              if (controller.recentScans.isEmpty) {
                return Center(
                  child: Text("Belum ada data yang dipindai.", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12)),
                );
              }

              return ListView.separated(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(12),
                itemCount: controller.recentScans.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final record = controller.recentScans[index];
                  final isSuccess = record.status == 'present';

                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSuccess ? Colors.green.withOpacity(0.05) : Colors.red.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isSuccess ? Colors.green.withOpacity(0.2) : Colors.red.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: isSuccess ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1), shape: BoxShape.circle),
                          child: Icon(isSuccess ? EvaIcons.checkmarkCircle2Outline : EvaIcons.closeCircleOutline, color: isSuccess ? Colors.green : Colors.red, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(record.studentName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              const SizedBox(height: 2),
                              Text("ID: ${record.barcode ?? '-'}", style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                            ],
                          ),
                        ),
                        Text(record.checkInTime != null ? DateFormat('HH:mm:ss').format(record.checkInTime!.toDate()) : '--:--', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11)),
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
}
