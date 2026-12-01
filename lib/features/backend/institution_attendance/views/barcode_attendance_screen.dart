import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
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

  // --- MODERN MINIMALIST PALETTE ---
  static const Color _primarySoft = Color(0xFF4F46E5); // Indigo
  static const Color _successSoft = Color(0xFF10B981); // Emerald
  static const Color _dangerSoft = Color(0xFFF43F5E); // Rose
  static const Color _warningSoft = Color(0xFFF59E0B); // Amber
  static const Color _infoSoft = Color(0xFF3B82F6); // Blue
  static const Color _purpleSoft = Color(0xFF8B5CF6); // Purple

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF8FAFC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.85);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.52);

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

  /// Proteksi saat petugas menekan tombol Kembali ketika masih ada antrean offline yang belum terkirim ke server:
  /// Mencoba sinkronisasi cepat terlebih dahulu, dan jika perangkat sedang tidak ada internet,
  /// memberi kepastian bahwa data sudah tersimpan aman di memori lokal perangkat.
  Future<void> _handleSafeExit() async {
    if (controller.unsyncedQueue.isEmpty) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    if (!controller.isSyncing.value) {
      await controller.syncPendingData(showNotification: false);
    }

    if (!mounted) return;

    if (controller.unsyncedQueue.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    final int pendingCount = controller.unsyncedQueue.length;
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(
              Remix.cloud_off_line,
              color: _warningSoft,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                "Simpan di Brankas Offline",
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          "Terdapat $pendingCount data absensi yang belum terkirim ke server karena koneksi internet belum stabil.\n\n"
          "Tenang, seluruh data tersebut SUDAH TERSIMPAN AMAN di memori perangkat ini dan tidak akan hilang. Data akan otomatis disinkronkan saat halaman scanner dibuka kembali ketika internet terhubung.",
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: _textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              controller.syncPendingData(showNotification: true);
            },
            child: const Text(
              "Coba Sinkron Lagi",
              style: TextStyle(
                color: _primarySoft,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primarySoft,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              if (mounted) Navigator.of(context).pop();
            },
            child: const Text(
              "Keluar dengan Aman",
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Bottom sheet khusus Petugas Level Rekap / Admin / Kepala Sekolah
  /// untuk mengatur mode status scan default (Otomatis vs Dispensasi Hadir Tepat / Telat / Cepat)
  void _showOfficerScanModeSheet() {
    if (!controller.canOverrideStatus.value) return;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (modalCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Obx(() {
            final isOut = controller.supportsCheckOutRx.value && controller.isCheckOutMode.value;
            final current = controller.selectedOverrideStatus.value;

            final options = [
              {
                'id': null,
                'label': AppHelper.translate("auto_by_schedule"),
                'desc': 'Status ditentukan otomatis sesuai jadwal kelas/sesi',
                'icon': Remix.time_line,
                'color': _primarySoft,
              },
              {
                'id': 'present',
                'label': isOut ? 'Pulang Tepat' : AppHelper.translate("force_present_dispensation"),
                'desc': isOut ? 'Semua siswa yang di-scan dicatat Pulang Tepat' : 'Siswa yang mengikuti kegiatan pagi tidak dirugikan (Hadir Tepat)',
                'icon': Remix.checkbox_circle_line,
                'color': _successSoft,
              },
              if (!isOut)
                {
                  'id': 'late',
                  'label': AppHelper.translate("late_label"),
                  'desc': 'Semua siswa yang di-scan dicatat Terlambat Masuk',
                  'icon': Remix.error_warning_line,
                  'color': _dangerSoft,
                }
              else
                {
                  'id': 'early',
                  'label': AppHelper.translate("early_leave_label"),
                  'desc': 'Semua siswa yang di-scan dicatat Pulang Cepat',
                  'icon': Remix.logout_box_r_line,
                  'color': _warningSoft,
                },
            ];

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: _borderColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(
                            Remix.shield_user_line,
                            size: 17,
                            color: _primarySoft,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              AppHelper.translate(
                                "officer_status_override_mode",
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(modalCtx),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Icon(
                          Remix.close_line,
                          size: 16,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...options.map((opt) {
                  final String? id = opt['id'] as String?;
                  final String label = opt['label'] as String;
                  final String desc = opt['desc'] as String;
                  final IconData icon = opt['icon'] as IconData;
                  final Color color = opt['color'] as Color;
                  final bool isSelected = current == id;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () {
                        controller.setOverrideStatus(id);
                        Navigator.pop(modalCtx);
                      },
                      borderRadius: BorderRadius.circular(11),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? color.withOpacity(0.08) : _scaffoldBg,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: isSelected ? color.withOpacity(0.4) : _borderColor,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(icon, size: 17, color: color),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected ? color : _textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    desc,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: _textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected) Icon(Remix.check_line, size: 16, color: color),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            );
          }),
        ),
      ),
    );
  }

  /// Bottom sheet untuk mengubah status 1 siswa tertentu saat baris riwayat diketuk
  /// (Hanya aktif jika petugas memiliki level Rekap `canOverrideStatus.value == true`)
  void _showStatusChangeSheet(
    String studentId,
    String studentName,
    String? currentStatus,
  ) {
    if (!controller.canOverrideStatus.value) return;
    final isOut = controller.supportsCheckOutRx.value && controller.isCheckOutMode.value;

    final options = isOut
        ? [
            {'id': 'present', 'label': 'Pulang Tepat', 'color': _successSoft},
            {'id': 'early', 'label': 'Pulang Cepat', 'color': _warningSoft},
            {
              'id': 'late_checkout',
              'label': 'Terlambat Pulang',
              'color': _purpleSoft,
            },
          ]
        : [
            {
              'id': 'present',
              'label': 'Hadir Tepat (Dispensasi)',
              'color': _successSoft,
            },
            {
              'id': 'late',
              'label': 'Terlambat Masuk',
              'color': _dangerSoft,
            },
          ];

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (modalCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Text(
                'Ubah Status Kehadiran Siswa',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                studentName,
                style: TextStyle(fontSize: 11.5, color: _textSecondary),
              ),
              const SizedBox(height: 14),
              ...options.map((opt) {
                final id = opt['id'] as String;
                final label = opt['label'] as String;
                final color = opt['color'] as Color;
                final isSelected = currentStatus == id;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () {
                      Navigator.pop(modalCtx);
                      controller.updateScannedRecordStatus(studentId, id);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? color.withOpacity(0.08) : _scaffoldBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? color.withOpacity(0.35) : _borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                            size: 16,
                            color: color,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: isSelected ? color : _textPrimary,
                              ),
                            ),
                          ),
                          if (isSelected) Icon(Remix.check_line, size: 16, color: color),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _showQueueManager() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: _cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Obx(() {
          final items = controller.unsyncedQueue.entries.toList();
          final isSyncing = controller.isSyncing.value;

          return Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.78,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: _borderColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate("offline_queue"),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: _textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "${items.length} data tersimpan aman di memori perangkat (siap disinkron)",
                            style: TextStyle(
                              fontSize: 11,
                              color: _textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Icon(
                          Remix.close_line,
                          size: 16,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: DynamicButton(
                        onTap: isSyncing || items.isEmpty
                            ? null
                            : () => controller.syncPendingData(
                                showNotification: true,
                              ),
                        backgroundColor: _primarySoft,
                        borderRadius: BorderRadius.circular(10),
                        builder: (_) => Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: isSyncing
                                ? const SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: LoadingAnimationWidget(),
                                  )
                                : Text(
                                    AppHelper.translate("sync_now"),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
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
                      backgroundColor: _dangerSoft.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      builder: (_) => const Padding(
                        padding: EdgeInsets.all(11.0),
                        child: Icon(
                          Remix.delete_bin_line,
                          size: 17,
                          color: _dangerSoft,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: _borderColor),
                const SizedBox(height: 10),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Remix.cloud_line,
                                size: 36,
                                color: _textSecondary.withOpacity(0.35),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                AppHelper.translate("all_data_synced"),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _textSecondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          physics: const BouncingScrollPhysics(),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor),
                          itemBuilder: (context, index) {
                            final queueKey = items[index].key;
                            final payload = items[index].value;
                            final studentId = (payload['student_id'] ?? (queueKey.contains('__') ? queueKey.split('__').last : queueKey)).toString();
                            final targetDate = (payload['target_date'] ?? '').toString();
                            final data = payload['record_data'] as Map<String, dynamic>;
                            final className = controller.studentCache[studentId]?['class_name'] ?? '-';
                            final isCheckOutQueue = data.containsKey(
                              'check_out_time',
                            );
                            final rawStatus = isCheckOutQueue ? data['check_out_status'] : data['check_in_status'];

                            Color statusColor = _successSoft;
                            String statusQueueText = isCheckOutQueue ? "Pulang Tepat" : "Hadir Tepat";

                            if (rawStatus == 'late') {
                              statusQueueText = "Telat";
                              statusColor = _dangerSoft;
                            } else if (rawStatus == 'early') {
                              statusQueueText = "Pulang Cepat";
                              statusColor = _warningSoft;
                            } else if (rawStatus == 'late_checkout') {
                              statusQueueText = "Pulang Telat";
                              statusColor = _purpleSoft;
                            }

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: _scaffoldBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: _borderColor),
                                    ),
                                    child: Icon(
                                      isCheckOutQueue ? Remix.logout_box_r_line : Remix.login_box_line,
                                      color: statusColor,
                                      size: 15,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          data['student_name'] ?? 'Unknown',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            color: _textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          "$className • $statusQueueText${targetDate.isNotEmpty ? ' • $targetDate' : ''}",
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: _textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      Remix.delete_bin_line,
                                      size: 16,
                                      color: _dangerSoft,
                                    ),
                                    onPressed: () => controller.removeFromQueue(queueKey),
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final isEvent = widget.eventId != null && widget.eventId!.isNotEmpty;
    final headerTitle = isEvent ? (widget.eventTitle ?? AppHelper.translate("additional_event")) : AppHelper.translate("daily_attendance_label");

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleSafeExit();
      },
      child: Scaffold(
        backgroundColor: _scaffoldBg,
        appBar: AppBar(
          backgroundColor: _cardBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          foregroundColor: _textPrimary,
          centerTitle: false,
          leading: IconButton(
            icon: const Icon(Remix.arrow_left_s_line, size: 20),
            onPressed: _handleSafeExit,
          ),
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                headerTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                  color: _textPrimary,
                ),
              ),
              Obx(() {
                final levelLbl = controller.officerAccessLevelLabel.value;
                final isOfflineCache = controller.isOfflineCacheMode.value;
                final baseSub = isEvent ? "Scanner Kegiatan Sekolah" : "Scanner Kehadiran Harian";
                final suffix = isOfflineCache ? " • Mode Cache Offline" : "";
                return Text(
                  levelLbl.isNotEmpty ? "$baseSub • $levelLbl$suffix" : "$baseSub$suffix",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w400,
                    color: isOfflineCache ? _warningSoft : _textSecondary,
                  ),
                );
              }),
            ],
          ),
          actions: [
            // 1. Indikator Antrean Offline / Sync
            Obx(() {
              final pendingCount = controller.pendingSyncCount.value;
              final isSyncing = controller.isSyncing.value;
              if (pendingCount == 0 && !isSyncing) {
                return const SizedBox.shrink();
              }

              return Padding(
                padding: const EdgeInsets.only(right: 6.0),
                child: InkWell(
                  onTap: _showQueueManager,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSyncing)
                          const SizedBox(
                            width: 11,
                            height: 11,
                            child: LoadingAnimationWidget(),
                          )
                        else
                          const Icon(
                            Remix.cloud_off_line,
                            color: _warningSoft,
                            size: 13.5,
                          ),
                        const SizedBox(width: 5),
                        Text(
                          isSyncing ? "Sync..." : "$pendingCount Tersimpan",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isSyncing ? _infoSoft : _warningSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            // 2. Tombol Pengaturan Status Petugas (Hanya tampil bagi Petugas Level Rekap, Admin, atau Kepala Sekolah)
            Obx(() {
              if (!controller.canOverrideStatus.value) {
                return const SizedBox.shrink();
              }
              final hasOverride = controller.selectedOverrideStatus.value != null;
              return Padding(
                padding: const EdgeInsets.only(right: 6.0),
                child: InkWell(
                  onTap: _showOfficerScanModeSheet,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 34,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: hasOverride ? _successSoft.withOpacity(0.1) : _scaffoldBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: hasOverride ? _successSoft.withOpacity(0.35) : _borderColor,
                      ),
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          Remix.shield_keyhole_line,
                          size: 16,
                          color: hasOverride ? _successSoft : _textPrimary,
                        ),
                        if (hasOverride)
                          Positioned(
                            right: -2,
                            top: -2,
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: _successSoft,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            // 3. Tombol Balik Kamera (Depan/Belakang)
            Obx(() {
              if (!controller.isCameraMode.value) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(right: 12.0),
                child: InkWell(
                  onTap: () => controller.switchScannerCamera(),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 34,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Icon(
                      Remix.camera_switch_line,
                      size: 16,
                      color: _textPrimary,
                    ),
                  ),
                ),
              );
            }),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, color: _borderColor),
          ),
        ),
        body: Obx(() {
          if (!controller.isInitializingData.value && !controller.canScanSession.value) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Remix.shield_keyhole_line,
                      size: 42,
                      color: _dangerSoft,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppHelper.translate('officer_access_denied'),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppHelper.translate('officer_access_denied_desc'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: _textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          if (controller.isInitializingData.value) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 34,
                    height: 34,
                    child: LoadingAnimationWidget(),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    AppHelper.translate("preparing_student_db"),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            );
          }

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Padding(
                padding: EdgeInsets.all(isDesktop ? 20 : 14),
                child: isDesktop ? _buildDesktopLayout() : _buildMobileLayout(),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Column(
            children: [
              _buildTypeToggle(),
              const SizedBox(height: 12),
              Expanded(child: _buildScannerArea()),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(flex: 4, child: _buildLogArea(isMobile: false)),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          _buildTypeToggle(),
          const SizedBox(height: 12),
          SizedBox(
            height: 310,
            child: _buildScannerArea(),
          ),
          const SizedBox(height: 14),
          _buildLogArea(isMobile: true),
        ],
      ),
    );
  }

  Widget _buildTypeToggle() {
    return Obx(() {
      final supportsOut = controller.supportsCheckOutRx.value;
      final isOut = controller.isCheckOutMode.value;

      if (!supportsOut) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: _successSoft,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${AppHelper.translate("single_check_in_only")} • ${widget.eventTitle ?? AppHelper.translate("attendance")}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      return Container(
        height: 48,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _buildToggleButton(
                title: AppHelper.translate("check_in_label"),
                icon: Remix.login_box_line,
                isSelected: !isOut,
                activeColor: _successSoft,
                onTap: () => controller.toggleCheckOutMode(false),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _buildToggleButton(
                title: AppHelper.translate("check_out_label"),
                icon: Remix.logout_box_r_line,
                isSelected: isOut,
                activeColor: _warningSoft,
                onTap: () => controller.toggleCheckOutMode(true),
              ),
            ),
          ],
        ),
      );
    });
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
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withOpacity(_isDark ? 0.16 : 0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? activeColor.withOpacity(0.40) : Colors.transparent,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? activeColor : _textSecondary,
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? activeColor : _textSecondary,
                  fontSize: 12.5,
                ),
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
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Top Bar: Mode Kamera vs USB Scanner (Responsif Mobile)
          Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              border: Border(bottom: BorderSide(color: _borderColor)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Obx(() {
                    final cam = controller.isCameraMode.value;
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          cam ? Remix.camera_lens_line : Remix.qr_scan_2_line,
                          size: 15,
                          color: _primarySoft,
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            cam ? "Kamera Perangkat" : "USB / Physical Scanner",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                        if (overrideCount > 0 && widget.eventId == null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _primarySoft.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              '$overrideCount Jadwal',
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: _primarySoft,
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  }),
                ),
                const SizedBox(width: 8),
                // Segmented Pill untuk ganti Kamera vs USB
                Obx(() {
                  final cam = controller.isCameraMode.value;
                  return Container(
                    height: 32,
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHardwareModePill(
                          label: "Kamera",
                          active: cam,
                          onTap: () => controller.toggleMode(true),
                        ),
                        _buildHardwareModePill(
                          label: "USB",
                          active: !cam,
                          onTap: () => controller.toggleMode(false),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),

          // Viewfinder / Input Area
          Expanded(
            child: Obx(() {
              final isCamera = controller.isCameraMode.value;
              final isLoadingCam = controller.loadingScanner.value;
              final isOut = controller.supportsCheckOutRx.value && controller.isCheckOutMode.value;

              if (isCamera) {
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    if (isLoadingCam)
                      const Center(child: LoadingAnimationWidget())
                    else
                      MobileScanner(
                        controller: controller.cameraController,
                        onDetect: (capture) {
                          final List<Barcode> barcodes = capture.barcodes;
                          if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                            controller.processBarcode(barcodes.first.rawValue!);
                          }
                        },
                      ),
                    // Minimalist Scan Frame
                    Container(
                      width: 195,
                      height: 195,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: (isOut ? _warningSoft : _successSoft).withOpacity(0.85),
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    // Subtle Bottom Hint Pill
                    Positioned(
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: isOut ? _warningSoft : _successSoft,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isOut ? "Mode Scan Pulang Aktif" : "Arahkan Kartu QR Siswa ke Kotak",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }

              return Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Remix.qr_scan_2_line,
                        size: 28,
                        color: _primarySoft,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppHelper.translate("ensure_cursor_in_box"),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11.5, color: _textSecondary),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 42,
                      child: TextField(
                        controller: controller.externalScannerController,
                        focusNode: controller.externalScannerFocus,
                        autofocus: true,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          letterSpacing: 1.2,
                          color: _textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: AppHelper.translate("focus_typing_here"),
                          hintStyle: TextStyle(
                            color: _textSecondary,
                            fontSize: 12,
                            letterSpacing: 0,
                          ),
                          filled: true,
                          fillColor: _scaffoldBg,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: _borderColor),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: _borderColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: _primarySoft,
                              width: 1.2,
                            ),
                          ),
                        ),
                        onSubmitted: (value) => controller.processBarcode(value),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildHardwareModePill({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? _textPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? _cardBg : _textSecondary,
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // MODERN MINIMALIST LOG AREA
  // ===========================================================================
  Widget _buildLogArea({bool isMobile = false}) {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: isMobile ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              children: [
                const Icon(
                  Remix.history_line,
                  size: 15,
                  color: _primarySoft,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    AppHelper.translate("history_label"),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: _textPrimary,
                    ),
                  ),
                ),
                Obx(() {
                  final isOut = controller.supportsCheckOutRx.value && controller.isCheckOutMode.value;
                  final total = isOut ? controller.recentCheckOutScans.length : controller.recentCheckInScans.length;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Text(
                      "$total Siswa",
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),

          // Banner informasi jika ada data di Brankas Offline Lokal
          Obx(() {
            final pendingCount = controller.pendingSyncCount.value;
            final isSyncing = controller.isSyncing.value;
            if (pendingCount == 0) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: InkWell(
                onTap: _showQueueManager,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _warningSoft.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _warningSoft.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSyncing ? Remix.refresh_line : Remix.shield_check_line,
                        size: 14,
                        color: _warningSoft,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          isSyncing ? "Menyinkronkan $pendingCount data ke cloud..." : "$pendingCount data tersimpan aman di perangkat (menunggu jaringan)",
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: _textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        "Lihat",
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: _primarySoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),

          // Compact Search Input
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: SizedBox(
              height: 34,
              child: TextField(
                onChanged: (val) => controller.searchQuery.value = val,
                style: TextStyle(fontSize: 11.5, color: _textPrimary),
                decoration: InputDecoration(
                  hintText: AppHelper.translate("search_student_name"),
                  hintStyle: TextStyle(fontSize: 11, color: _textSecondary),
                  prefixIcon: Icon(
                    Remix.search_line,
                    size: 14,
                    color: _textSecondary,
                  ),
                  filled: true,
                  fillColor: _scaffoldBg,
                  contentPadding: EdgeInsets.zero,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(
                      color: _primarySoft,
                      width: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Divider(height: 1, color: _borderColor),

          Builder(
            builder: (context) {
              Widget logContent = Obx(() {
                final isCheckOutTab = controller.supportsCheckOutRx.value && controller.isCheckOutMode.value;
                final canOverride = controller.canOverrideStatus.value;
                // Trigger rebuild saat antrean berubah
                final _ = controller.unsyncedQueue.length;
                final scansList = controller.filteredScans;

                if (scansList.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 36,
                        horizontal: 20,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Remix.inbox_line,
                            size: 32,
                            color: _textSecondary.withOpacity(0.35),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppHelper.translate("no_data_found"),
                            style: TextStyle(
                              color: _textSecondary,
                              fontSize: 11.5,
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
                    horizontal: 14,
                    vertical: 6,
                  ),
                  itemCount: scansList.length,
                  separatorBuilder: (_, __) => Divider(height: 1, color: _borderColor),
                  itemBuilder: (context, index) {
                    if (index >= scansList.length) {
                      return const SizedBox.shrink();
                    }

                    final AttendanceRecordModel record = scansList[index];
                    final queueData = controller.getTodayQueueEntry(record.id);
                    final isUnsynced = queueData != null;

                    final timeToShow = isCheckOutTab ? record.checkOutTime : record.checkInTime;

                    final rawStatus = isUnsynced ? (isCheckOutTab ? queueData['record_data']['check_out_status'] : queueData['record_data']['check_in_status']) : (isCheckOutTab ? record.checkOutStatus : record.checkInStatus);

                    String statusText = isCheckOutTab ? "Pulang" : "Hadir";
                    Color statusColor = _successSoft;

                    if (rawStatus == 'late') {
                      statusText = "Telat";
                      statusColor = _dangerSoft;
                    } else if (rawStatus == 'early') {
                      statusText = "Cepat";
                      statusColor = _warningSoft;
                    } else if (rawStatus == 'late_checkout') {
                      statusText = "Pulang Telat";
                      statusColor = _purpleSoft;
                    }

                    final className = controller.studentCache[record.id]?['class_name'] ?? '-';
                    final scheduleBadge = controller.getStudentScheduleBadge(
                      record.id,
                    );
                    final timeStr = timeToShow != null ? DateFormat('HH:mm:ss').format(timeToShow.toDate()) : '--:--';

                    return InkWell(
                      onTap: canOverride
                          ? () => _showStatusChangeSheet(
                              record.id,
                              record.studentName,
                              rawStatus,
                            )
                          : null,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 9,
                          horizontal: 2,
                        ),
                        child: Row(
                          children: [
                            // Avatar Initial Box
                            Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Text(
                                record.studentName.isNotEmpty ? record.studentName[0].toUpperCase() : '?',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          record.studentName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w500,
                                            fontSize: 12.5,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        "• $className",
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: _textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Icon(
                                        isUnsynced ? Remix.cloud_off_line : Remix.check_double_line,
                                        size: 11,
                                        color: isUnsynced ? _warningSoft : _successSoft,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        timeStr,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: _textSecondary,
                                        ),
                                      ),
                                      if (scheduleBadge != null) ...[
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            "• $scheduleBadge",
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w500,
                                              color: _primarySoft,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Minimalist Status Badge (Dilengkapi ikon edit kecil jika punya hak ubah status)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: statusColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    statusText,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: _textPrimary,
                                    ),
                                  ),
                                  if (canOverride) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      Remix.edit_2_line,
                                      size: 10,
                                      color: _textSecondary,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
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
