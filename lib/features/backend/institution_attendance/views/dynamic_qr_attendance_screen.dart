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
        Expanded(flex: 5, child: _buildRecentScansFeed(isMobile: false)),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          _buildModeToggle(),
          const SizedBox(height: 16),
          _buildQrCodeArea(isMobile: true),
          const SizedBox(height: 24),
          _buildRecentScansFeed(isMobile: true),
          const SizedBox(height: 40),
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
          const SizedBox(height: 16),

          // --- TIMER UI ---
          SizedBox(
            width: isMobile ? 200 : 280,
            child: Obx(() {
              final secondsLeft = controller.countdown.value;
              final progress = secondsLeft / 10.0;

              return Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Memperbarui kode...", style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11)),
                      Text(
                        "${secondsLeft}s",
                        style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: progress,
                      backgroundColor: Theme.of(context).dividerColor.withOpacity(0.1),
                      valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
                      minHeight: 6,
                    ),
                  ),
                ],
              );
            }),
          ),

          // --- END TIMER UI ---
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
                  child: Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text("Menyinkronkan jam dengan satelit..."),
                    ],
                  ),
                );
              }
              return QrImageView(
                data: controller.qrDataString.value,
                version: QrVersions.auto,
                size: isMobile ? 200.0 : 280.0,
                foregroundColor: Colors.black87,
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentScansFeed({required bool isMobile}) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.3),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(EvaIcons.activityOutline, color: Theme.of(context).primaryColor),
                ),
                const SizedBox(width: 12),
                const Text("Aktivitas Real-Time", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              ],
            ),
          ),
          Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),

          Obx(() {
            if (controller.recentScans.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(40.0),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.3)),
                      const SizedBox(height: 12),
                      Text("Menunggu siswa melakukan scan...", style: TextStyle(color: Theme.of(context).disabledColor)),
                    ],
                  ),
                ),
              );
            }

            Widget listView = ListView.builder(
              shrinkWrap: isMobile,
              physics: isMobile ? const NeverScrollableScrollPhysics() : const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: controller.recentScans.length,
              itemBuilder: (context, index) {
                final record = controller.recentScans[index];
                return _buildFeedItem(record);
              },
            );

            return isMobile ? listView : Expanded(child: listView);
          }),
        ],
      ),
    );
  }

  Widget _buildFeedItem(AttendanceRecordModel record) {
    final isOut = controller.isCheckOutMode.value;
    final status = record.status;

    Color accentColor = Colors.green;
    IconData icon = EvaIcons.checkmarkCircle2Outline;

    if (isOut) {
      accentColor = Colors.orange;
      icon = EvaIcons.logOutOutline;
    } else {
      if (status == 'late') {
        accentColor = Colors.redAccent;
        icon = EvaIcons.alertCircleOutline;
      }
    }

    final time = isOut ? (record.checkOutTime != null ? DateFormat('HH:mm:ss').format(record.checkOutTime!.toDate()) : '--:--') : (record.checkInTime != null ? DateFormat('HH:mm:ss').format(record.checkInTime!.toDate()) : '--:--');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withOpacity(0.3)),
        boxShadow: [BoxShadow(color: accentColor.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: accentColor.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: accentColor, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(record.studentName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    Text(
                      time,
                      style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).disabledColor),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  controller.getGreetingMessage(record),
                  style: TextStyle(color: accentColor, fontWeight: FontWeight.w600, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
