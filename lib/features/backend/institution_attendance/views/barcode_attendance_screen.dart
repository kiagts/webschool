import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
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

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      BarcodeAttendanceController(context: context, eventId: widget.eventId),
      tag: widget.eventId ?? 'daily_attendance',
    );
  }

  @override
  void dispose() {
    Get.delete<BarcodeAttendanceController>(
      tag: widget.eventId ?? 'daily_attendance',
    );
    super.dispose();
  }

  void _showQueueManager() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Obx(() {
        final items = controller.unsyncedQueue.entries.toList();

        return Container(
          padding: const EdgeInsets.all(24),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("offline_queue"),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        AppHelper.translate(
                          "data_not_sent_to_cloud",
                          args: [items.length.toString()],
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(EvaIcons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: DynamicButton(
                      onTap: controller.isSyncing.value
                          ? null
                          : () => controller.syncPendingData(
                              showNotification: true,
                            ),
                      backgroundColor: Theme.of(context).primaryColor,
                      borderRadius: BorderRadius.circular(16),
                      builder: (_) => Center(
                        child: Padding(
                          padding: const EdgeInsets.all(14.0),
                          child: controller.isSyncing.value
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: LoadingAnimationWidget(),
                                )
                              : Text(
                                  AppHelper.translate("sync_now"),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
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
                            content: AppHelper.translate(
                              "unsynced_attendance_data_lost",
                            ),
                            confirmText: "Hapus Semua",
                            onConfirm: () => controller.clearAllQueue(),
                          ),
                    backgroundColor: Colors.red.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(16),
                    builder: (_) => const Padding(
                      padding: EdgeInsets.all(14.0),
                      child: Icon(
                        EvaIcons.trash2Outline,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              EvaIcons.cloudUploadOutline,
                              size: 48,
                              color: Colors.grey.withOpacity(0.3),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              AppHelper.translate("all_data_synced"),
                              style: const TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final studentId = items[index].key;
                          final data = items[index].value['record_data'];

                          final className = controller.studentCache[studentId]?['class_name'] ?? '-';
                          final scheduleBadge = controller.getStudentScheduleBadge(studentId);
                          final isCheckOutQueue = data.containsKey(
                            'check_out_time',
                          );

                          final rawStatus = isCheckOutQueue ? data['check_out_status'] : data['check_in_status'];

                          Color statusColor = Colors.green;
                          String statusQueueText = "Hadir Tepat";

                          if (rawStatus == 'late') {
                            statusQueueText = "Terlambat";
                            statusColor = Colors.redAccent;
                          } else if (rawStatus == 'early') {
                            statusQueueText = "Pulang Cepat";
                            statusColor = Colors.orange;
                          } else if (rawStatus == 'late_checkout') {
                            statusQueueText = "Terlambat Pulang";
                            statusColor = Colors.purple;
                          } else if (isCheckOutQueue) {
                            statusQueueText = "Pulang Tepat";
                          }

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.03),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: statusColor.withOpacity(0.1),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: statusColor.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isCheckOutQueue ? EvaIcons.logOutOutline : EvaIcons.logInOutline,
                                    color: statusColor,
                                    size: 16,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        data['student_name'] ?? 'Unknown',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.grey.withOpacity(
                                                0.1,
                                              ),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              className,
                                              style: const TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.grey,
                                              ),
                                            ),
                                          ),
                                          if (scheduleBadge != null)
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(
                                                  0xFF6366F1,
                                                ).withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                scheduleBadge,
                                                style: const TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF6366F1),
                                                ),
                                              ),
                                            ),
                                          Text(
                                            statusQueueText,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: statusColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    EvaIcons.trashOutline,
                                    size: 18,
                                    color: Colors.redAccent,
                                  ),
                                  onPressed: () => controller.removeFromQueue(studentId),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final headerTitle = widget.eventId != null && widget.eventId!.isNotEmpty ? "Scanner: ${widget.eventTitle}" : "Scanner Absensi Harian";

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          headerTitle,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        actions: [
          Obx(() {
            final pendingCount = controller.pendingSyncCount.value;
            if (pendingCount == 0 && !controller.isSyncing.value) {
              return const SizedBox.shrink();
            }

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
                    border: Border.all(
                      color: controller.isSyncing.value ? Colors.blue.withOpacity(0.3) : Colors.orange.withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (controller.isSyncing.value)
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: LoadingAnimationWidget(),
                        )
                      else
                        const Icon(
                          EvaIcons.cloudUploadOutline,
                          color: Colors.orange,
                          size: 16,
                        ),
                      const SizedBox(width: 6),
                      Text(
                        controller.isSyncing.value ? "Syncing..." : "$pendingCount pending",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: controller.isSyncing.value ? Colors.blue : Colors.orange.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),

          Obx(() {
            if (controller.isCameraMode.value) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Remix.camera_switch_fill),
                    onPressed: () => controller.switchScannerCamera(),
                    tooltip: AppHelper.translate("switch_camera_front_back"),
                  ),
                ],
              );
            }
            return const SizedBox.shrink();
          }),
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
                  const LoadingAnimationWidget(),
                  const SizedBox(height: 24),
                  Text(
                    AppHelper.translate("preparing_student_db"),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).disabledColor,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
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
              _buildTypeToggle(),
              const SizedBox(height: 16),
              Expanded(child: _buildScannerArea()),
            ],
          ),
        ),
        const SizedBox(width: 24),
        Expanded(flex: 3, child: _buildLogArea(isMobile: false)),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          _buildTypeToggle(),
          const SizedBox(height: 16),
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.45,
            child: _buildScannerArea(),
          ),
          const SizedBox(height: 24),
          _buildLogArea(isMobile: true),
        ],
      ),
    );
  }

  Widget _buildTypeToggle() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Obx(() {
        final isOut = controller.isCheckOutMode.value;
        return Row(
          children: [
            Expanded(
              child: _buildToggleButton(
                title: AppHelper.translate("check_in_label"),
                icon: EvaIcons.logInOutline,
                isSelected: !isOut,
                activeColor: Colors.green,
                onTap: () => controller.toggleCheckOutMode(false),
              ),
            ),
            Expanded(
              child: _buildToggleButton(
                title: AppHelper.translate("check_out_label"),
                icon: EvaIcons.logOutOutline,
                isSelected: isOut,
                activeColor: Colors.orange,
                onTap: () => controller.toggleCheckOutMode(true),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildToggleButton({
    required String title,
    required IconData icon,
    required bool isSelected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).cardColor : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? activeColor : Theme.of(context).disabledColor,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? Theme.of(context).colorScheme.onSurface : Theme.of(context).disabledColor,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScannerArea() {
    final overrideCount = controller.activeClassOverrideCount;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Theme.of(context).dividerColor.withOpacity(0.06),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withOpacity(0.2),
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).dividerColor.withOpacity(0.05),
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Obx(
                          () => Icon(
                            controller.isCameraMode.value ? EvaIcons.cameraOutline : Icons.usb_rounded,
                            color: Theme.of(context).primaryColor,
                            size: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Obx(
                          () => Text(
                            controller.isCameraMode.value ? "Mode Kamera" : "Mode USB Scanner",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                      if (overrideCount > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6366F1).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Remix.git_branch_line,
                                size: 11,
                                color: Color(0xFF6366F1),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Multi-Jadwal Kelas ($overrideCount)',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF6366F1),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Obx(
                  () => Switch(
                    value: controller.isCameraMode.value,
                    onChanged: (val) => controller.toggleMode(val),
                    activeColor: Theme.of(context).primaryColor,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: Obx(() {
              if (controller.isCameraMode.value) {
                return Stack(
                  children: [
                    Obx(
                      () => controller.loadingScanner.value
                          ? const LoadingAnimationWidget()
                          : MobileScanner(
                              controller: controller.cameraController,
                              onDetect: (capture) {
                                final List<Barcode> barcodes = capture.barcodes;
                                if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                                  controller.processBarcode(
                                    barcodes.first.rawValue!,
                                  );
                                }
                              },
                            ),
                    ),
                    Center(
                      child: Obx(
                        () => Container(
                          width: 220,
                          height: 220,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: controller.isCheckOutMode.value ? Colors.orange.withOpacity(0.8) : Colors.green.withOpacity(0.8),
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              } else {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 64,
                        color: Theme.of(context).primaryColor.withOpacity(0.3),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppHelper.translate("ensure_cursor_in_box"),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withOpacity(0.5),
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: controller.externalScannerController,
                        focusNode: controller.externalScannerFocus,
                        autofocus: true,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          letterSpacing: 2,
                        ),
                        decoration: InputDecoration(
                          hintText: AppHelper.translate("focus_typing_here"),
                          hintStyle: TextStyle(
                            color: Theme.of(context).disabledColor,
                            fontSize: 13,
                            letterSpacing: 0,
                          ),
                          filled: true,
                          fillColor: Theme.of(
                            context,
                          ).dividerColor.withOpacity(0.05),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 20,
                            horizontal: 16,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: Theme.of(
                                context,
                              ).primaryColor.withOpacity(0.3),
                              width: 1.5,
                            ),
                          ),
                        ),
                        onSubmitted: (value) => controller.processBarcode(value),
                      ),
                    ],
                  ),
                );
              }
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildLogArea({bool isMobile = false}) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Theme.of(context).dividerColor.withOpacity(0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: isMobile ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              left: 20,
              right: 20,
              top: 16,
              bottom: 8,
            ),
            child: Row(
              children: [
                Icon(
                  EvaIcons.clockOutline,
                  size: 18,
                  color: Theme.of(context).primaryColor,
                ),
                const SizedBox(width: 8),
                Text(
                  AppHelper.translate("history_label"),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const Spacer(),
                Obx(() {
                  final isSearching = controller.searchQuery.value.isNotEmpty;
                  final total = controller.isCheckOutMode.value ? controller.recentCheckOutScans.length : controller.recentCheckInScans.length;
                  final showing = controller.filteredScans.length;

                  if (isSearching) {
                    return Text(
                      AppHelper.translate(
                        "search_results_showing",
                        args: [showing.toString()],
                      ),
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).disabledColor,
                      ),
                    );
                  } else {
                    return Text(
                      AppHelper.translate(
                        "latest_20_total",
                        args: [total.toString()],
                      ),
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).disabledColor,
                      ),
                    );
                  }
                }),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              onChanged: (val) => controller.searchQuery.value = val,
              decoration: InputDecoration(
                hintText: AppHelper.translate("search_student_name"),
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).disabledColor,
                ),
                prefixIcon: Icon(
                  EvaIcons.searchOutline,
                  size: 18,
                  color: Theme.of(context).disabledColor,
                ),
                isDense: true,
                filled: true,
                fillColor: Theme.of(context).scaffoldBackgroundColor,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: Theme.of(context).dividerColor.withOpacity(0.08),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: Theme.of(context).dividerColor.withOpacity(0.08),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: Theme.of(context).primaryColor.withOpacity(0.3),
                  ),
                ),
              ),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),

          Builder(
            builder: (context) {
              Widget logContent = Obx(() {
                final isCheckOutTab = controller.isCheckOutMode.value;
                final scansList = controller.filteredScans;

                if (scansList.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            EvaIcons.inboxOutline,
                            size: 40,
                            color: Theme.of(
                              context,
                            ).disabledColor.withOpacity(0.3),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppHelper.translate("no_data_found"),
                            style: TextStyle(
                              color: Theme.of(context).disabledColor,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: isMobile,
                  physics: isMobile ? const NeverScrollableScrollPhysics() : const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  itemCount: scansList.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    return Obx(() {
                      if (index >= scansList.length) {
                        return const SizedBox.shrink();
                      }

                      final record = scansList[index];

                      final queueData = controller.unsyncedQueue[record.id];
                      final isUnsynced = queueData != null;

                      final timeToShow = isCheckOutTab ? record.checkOutTime : record.checkInTime;

                      final rawStatus = isUnsynced ? (isCheckOutTab ? queueData['record_data']['check_out_status'] : queueData['record_data']['check_in_status']) : (isCheckOutTab ? record.checkOutStatus : record.checkInStatus);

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
                        statusText = AppHelper.translate("event_valid");
                        statusColor = Colors.blue;
                      }

                      final className = controller.studentCache[record.id]?['class_name'] ?? '-';
                      final scheduleBadge = controller.getStudentScheduleBadge(
                        record.id,
                      );

                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.03),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: statusColor.withOpacity(0.1),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isCheckOutTab ? EvaIcons.logOutOutline : EvaIcons.logInOutline,
                                color: statusColor,
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    record.studentName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.grey.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          className,
                                          style: const TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ),
                                      if (scheduleBadge != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(
                                              0xFF6366F1,
                                            ).withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            scheduleBadge,
                                            style: const TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF6366F1),
                                            ),
                                          ),
                                        ),
                                      Text(
                                        statusText,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: statusColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  timeToShow != null
                                      ? DateFormat(
                                          'HH:mm:ss',
                                        ).format(timeToShow.toDate())
                                      : '--:--',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(
                                      isUnsynced ? EvaIcons.wifiOffOutline : EvaIcons.cloudUploadOutline,
                                      size: 10,
                                      color: isUnsynced ? Colors.orange : Colors.green,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      isUnsynced ? "Offline" : "Tersinkron",
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: isUnsynced ? Colors.orange.shade700 : Colors.green.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    });
                  },
                );
              });

              return isMobile ? logContent : Expanded(child: logContent);
            },
          ),
        ],
      ),
    );
  }
}
