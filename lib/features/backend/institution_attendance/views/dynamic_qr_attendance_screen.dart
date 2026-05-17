import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../controllers/dynamic_qr_attendance_controller.dart';

class DynamicQrAttendanceScreen extends StatefulWidget {
  final String? eventId;
  final String? eventTitle;

  const DynamicQrAttendanceScreen({super.key, this.eventId, this.eventTitle});

  @override
  State<DynamicQrAttendanceScreen> createState() => _DynamicQrAttendanceScreenState();
}

class _DynamicQrAttendanceScreenState extends State<DynamicQrAttendanceScreen> {
  late DynamicQrAttendanceController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      DynamicQrAttendanceController(sessionId: widget.eventId, sessionTitle: widget.eventTitle),
    );
  }

  @override
  void dispose() {
    Get.delete<DynamicQrAttendanceController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final String title = widget.eventId == null ? "Kiosk Absensi Harian" : "Kiosk Event: ${widget.eventTitle}";

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(kSpacing),
        child: isDesktop ? _buildDesktopLayout() : _buildMobileLayout(),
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
              const SizedBox(height: 24),
              Expanded(child: _buildQrCodeArea(isMobile: false)),
            ],
          ),
        ),
        const SizedBox(width: 24),
        Expanded(flex: 5, child: _buildLogArea(isMobile: false)),
      ],
    );
  }

  // --- PERBAIKAN MOBILE LAYOUT: KESELURUHAN HALAMAN BISA DI-SCROLL ---
  Widget _buildMobileLayout() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          _buildModeToggle(),
          const SizedBox(height: 16),
          _buildQrCodeArea(isMobile: true),
          const SizedBox(height: 24),
          _buildLogArea(isMobile: true), // Hapus 'Expanded' agar List bisa memanjang
          const SizedBox(height: 40), // Ruang ekstra di bagian bawah
        ],
      ),
    );
  }

  Widget _buildModeToggle() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Obx(() {
        final isOut = controller.isCheckOutMode.value;
        return Row(
          children: [
            Expanded(
              child: _buildToggleBtn(
                title: "Absen Masuk",
                icon: EvaIcons.logInOutline,
                isSelected: !isOut,
                activeColor: Colors.green,
                onTap: () => controller.toggleMode(false),
              ),
            ),
            Expanded(
              child: _buildToggleBtn(
                title: "Absen Pulang",
                icon: EvaIcons.logOutOutline,
                isSelected: isOut,
                activeColor: Colors.orange,
                onTap: () => controller.toggleMode(true),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildToggleBtn({required String title, required IconData icon, required bool isSelected, required Color activeColor, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).cardColor : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isSelected ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))] : [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: isSelected ? activeColor : Theme.of(context).disabledColor),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? Theme.of(context).colorScheme.onSurface : Theme.of(context).disabledColor,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQrCodeArea({required bool isMobile}) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 24 : 32),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Obx(() {
            final isOut = controller.isCheckOutMode.value;
            return Text(
              isOut ? "SCAN UNTUK PULANG" : "SCAN UNTUK MASUK",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: isMobile ? 20 : 24,
                fontWeight: FontWeight.w900,
                color: isOut ? Colors.orange : Colors.green,
                letterSpacing: 1.5,
              ),
            );
          }),
          const SizedBox(height: 8),
          Text(
            "Arahkan kamera HP Anda ke QR Code ini",
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13),
          ),
          SizedBox(height: isMobile ? 20 : 32),
          Container(
            padding: EdgeInsets.all(isMobile ? 12 : 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 10))],
            ),
            child: Obx(() {
              if (controller.isSyncingTime.value) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 40.0),
                    child: Column(
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text("Menyinkronkan jam...", style: TextStyle(color: Colors.black54, fontSize: 12)),
                      ],
                    ),
                  ),
                );
              }

              if (controller.kioskStatusMessage.value.isNotEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40.0, horizontal: 16),
                    child: Column(
                      children: [
                        const Icon(EvaIcons.slashOutline, color: Colors.redAccent, size: 56),
                        const SizedBox(height: 16),
                        Text(
                          controller.kioskStatusMessage.value,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 14, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  QrImageView(
                    data: controller.qrDataString.value,
                    version: QrVersions.auto,
                    size: isMobile ? 200.0 : 280.0,
                    foregroundColor: Colors.black87,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Diperbarui dalam ${controller.countdown.value}s",
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.black38),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  // --- LOG AREA: DESAIN COMPACT, PADDING ZERO, FITUR SEARCH ---
  Widget _buildLogArea({required bool isMobile}) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 20, right: 20, top: 16, bottom: 8),
            child: Row(
              children: [
                Icon(EvaIcons.clockOutline, size: 18, color: Theme.of(context).primaryColor),
                const SizedBox(width: 8),
                const Text("Riwayat Real-Time", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const Spacer(),
                Obx(() {
                  final isSearching = controller.searchQuery.value.isNotEmpty;
                  final total = controller.isCheckOutMode.value ? controller.recentCheckOutScans.length : controller.recentCheckInScans.length;
                  final showing = controller.filteredScans.length;

                  if (isSearching) {
                    return Text("$showing hasil", style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor));
                  } else {
                    return Text("20 terbaru (Total: $total)", style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor));
                  }
                }),
              ],
            ),
          ),

          // --- KOLOM SEARCH ---
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              onChanged: (val) => controller.searchQuery.value = val,
              decoration: InputDecoration(
                hintText: "Cari nama siswa...",
                hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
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

          // --- PENGKONDISIAN LIST BERDASARKAN MOBILE/DESKTOP ---
          isMobile ? _buildListContent(isMobile: true) : Expanded(child: _buildListContent(isMobile: false)),
        ],
      ),
    );
  }

  // --- KONTEN LISTVIEW YANG DIPISAHKAN AGAR LEBIH RAPI ---
  Widget _buildListContent({required bool isMobile}) {
    return Obx(() {
      final isCheckOutTab = controller.isCheckOutMode.value;
      final scansList = controller.filteredScans;

      if (scansList.isEmpty) {
        return Padding(
          padding: const EdgeInsets.all(32.0),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(EvaIcons.inboxOutline, size: 40, color: Theme.of(context).disabledColor.withOpacity(0.3)),
                const SizedBox(height: 12),
                Text("Menunggu aktivitas scan...", style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
              ],
            ),
          ),
        );
      }

      return ListView.builder(
        shrinkWrap: isMobile, // MEMBUAT LIST BERGABUNG DENGAN SINGLECHILD SCROLL VIEW JIKA MOBILE
        physics: isMobile ? const NeverScrollableScrollPhysics() : const BouncingScrollPhysics(), // MATIKAN SCROLL INTERNAL JIKA MOBILE
        padding: EdgeInsets.zero, // MINTAAN USER: PADDING ZERO
        itemCount: scansList.length,
        itemBuilder: (context, index) {
          final record = scansList[index];
          final timeToShow = isCheckOutTab ? record.checkOutTime : record.checkInTime;
          final rawStatus = isCheckOutTab ? record.checkOutStatus : record.checkInStatus;

          String statusText = isCheckOutTab ? "Pulang Tepat" : "Hadir Tepat";
          Color statusColor = Colors.green;

          if (rawStatus == 'late') {
            statusText = "Terlambat Masuk";
            statusColor = Colors.redAccent;
          } else if (rawStatus == 'early') {
            statusText = "Pulang Cepat";
            statusColor = Colors.orange;
          } else if (rawStatus == 'late_checkout') {
            statusText = "Terlambat Pulang";
            statusColor = Colors.purple;
          } else if (widget.eventId != null) {
            statusText = "Event Valid";
            statusColor = Colors.blue;
          }

          // Ambil Class Name dari Cache
          final className = controller.studentCache[record.id]?['class_name'] ?? '-';

          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5), // Jarak antar item dirapatkan
            padding: const EdgeInsets.all(12), // Padding di dalam card diperkecil
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.03),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: statusColor.withOpacity(0.1)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: statusColor.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(isCheckOutTab ? EvaIcons.logOutOutline : EvaIcons.logInOutline, color: statusColor, size: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.studentName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: Colors.grey.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                            child: Text(
                              className,
                              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            statusText,
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: statusColor),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(timeToShow != null ? DateFormat('HH:mm:ss').format(timeToShow.toDate()) : '--:--', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(EvaIcons.cloudUploadOutline, size: 10, color: Colors.blue.shade400),
                        const SizedBox(width: 2),
                        Text(
                          "Real-time ✓",
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.blue.shade700),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    });
  }
}
