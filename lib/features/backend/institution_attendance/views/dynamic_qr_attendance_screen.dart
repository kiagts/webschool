import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:kiosk_mode/kiosk_mode.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/dynamic_qr_attendance_controller.dart';

class DynamicQrAttendanceScreen extends StatefulWidget {
  final String? eventId;
  final String? eventTitle;
  final String? sessionId;
  final String? sessionTitle;
  final String? forcedStatus;

  const DynamicQrAttendanceScreen({
    super.key,
    this.eventId,
    this.eventTitle,
    this.sessionId,
    this.sessionTitle,
    this.forcedStatus,
  });

  @override
  State<DynamicQrAttendanceScreen> createState() => _DynamicQrAttendanceScreenState();
}

class _DynamicQrAttendanceScreenState extends State<DynamicQrAttendanceScreen> {
  late DynamicQrAttendanceController controller;

  String? get _effectiveEventId => widget.eventId ?? widget.sessionId;
  String? get _effectiveEventTitle => widget.eventTitle ?? widget.sessionTitle;
  String get _tag => 'dynamic_qr_${_effectiveEventId ?? "daily"}';

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      DynamicQrAttendanceController(
        eventId: _effectiveEventId,
        eventTitle: _effectiveEventTitle,
        initialForcedStatus: widget.forcedStatus,
      ),
      tag: _tag,
    );
  }

  @override
  void dispose() {
    if (Get.isRegistered<DynamicQrAttendanceController>(tag: _tag)) {
      Get.delete<DynamicQrAttendanceController>(tag: _tag);
    }
    super.dispose();
  }

  /// Penanganan tombol Back yang aman di semua platform (Mobile, Web, Desktop)
  Future<void> _handleBackNavigation(BuildContext context) async {
    try {
      if (controller.isAppPinned.value) {
        final currentMode = await getKioskMode();
        if (currentMode == KioskMode.enabled) {
          await stopKioskMode();
          await Future.delayed(const Duration(milliseconds: 200));
        }
      }
    } catch (_) {}

    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {}

    if (!context.mounted) return;

    final rootNav = AppRoutes.rootNavigatorKey.currentState;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else if (rootNav != null && rootNav.canPop()) {
      rootNav.pop();
    } else if (GoRouter.of(context).canPop()) {
      context.pop();
    } else {
      AppRoutes.goBack(context: context);
    }
  }

  /// Bottom sheet tersembunyi khusus Petugas Rekap / Admin / Principal
  /// agar pengaturan status tidak ter-expose langsung di layar Kiosk siswa.
  void _showOfficerOverrideBottomSheet(BuildContext context) {
    if (!controller.canOverrideStatus.value) return;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white.withOpacity(0.08) : theme.dividerColor.withOpacity(0.1);

    final options = [
      {
        'id': null,
        'label': AppHelper.translate("auto_by_schedule"),
        'desc': 'Status ditentukan otomatis berdasarkan jam scan siswa',
        'icon': Remix.time_line,
        'color': theme.primaryColor,
      },
      {
        'id': 'present',
        'label': AppHelper.translate("force_present_dispensation"),
        'desc': 'Siswa yang men-scan QR ini dicatat Hadir Tepat (Dispensasi)',
        'icon': Remix.checkbox_circle_line,
        'color': const Color(0xFF10B981),
      },
      {
        'id': 'late',
        'label': AppHelper.translate("late_label"),
        'desc': 'Siswa yang men-scan QR ini dicatat Terlambat',
        'icon': Remix.error_warning_line,
        'color': const Color(0xFFF59E0B),
      },
      {
        'id': 'early',
        'label': AppHelper.translate("early_leave_label"),
        'desc': 'Siswa yang men-scan QR ini dicatat Pulang Cepat',
        'icon': Remix.logout_box_r_line,
        'color': const Color(0xFF8B5CF6),
      },
    ];

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: theme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Obx(() {
            final currentStatus = controller.selectedForcedStatus.value;
            final isLegacy = controller.legacyCompatibleMode.value;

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
                      color: borderColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Remix.shield_user_line,
                          size: 17,
                          color: theme.primaryColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppHelper.translate("officer_status_override_mode"),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Remix.close_line, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...options.map((opt) {
                  final String? id = opt['id'] as String?;
                  final String label = opt['label'] as String;
                  final String desc = opt['desc'] as String;
                  final IconData icon = opt['icon'] as IconData;
                  final Color color = opt['color'] as Color;
                  final bool selected = currentStatus == id;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () {
                        controller.setForcedStatus(id);
                        Navigator.pop(ctx);
                      },
                      borderRadius: BorderRadius.circular(11),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? color.withOpacity(0.08) : theme.scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: selected ? color.withOpacity(0.4) : borderColor,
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
                                      color: selected ? color : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    desc,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: theme.hintColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (selected) Icon(Remix.check_line, size: 16, color: color),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 4),
                Divider(height: 1, color: borderColor),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => controller.toggleLegacyCompatibleMode(!isLegacy),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(
                          isLegacy ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                          size: 16,
                          color: isLegacy ? const Color(0xFF10B981) : theme.hintColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppHelper.translate("legacy_qr_compatible_mode"),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color cardColor = Theme.of(context).cardColor;
    final Color textColor = Theme.of(context).colorScheme.onSurface;
    final Color subtleBorder = isDark ? Colors.white.withOpacity(0.07) : Theme.of(context).dividerColor.withOpacity(0.08);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        await _handleBackNavigation(context);
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: Column(
            children: [
              Text(
                AppHelper.translate("attendance_qr_terminal"),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              Text(
                controller.displaySessionTitle,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: primaryColor,
                ),
              ),
            ],
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: textColor,
          leading: IconButton(
            icon: const Icon(EvaIcons.arrowIosBackOutline),
            onPressed: () => _handleBackNavigation(context),
          ),
          actions: [
            // Tombol Pengaturan Status Petugas (Discreet di AppBar, hanya muncul jika berwenang)
            Obx(() {
              if (!controller.canOverrideStatus.value) {
                return const SizedBox.shrink();
              }
              final hasOverride = controller.selectedForcedStatus.value != null;
              return Padding(
                padding: const EdgeInsets.only(right: 6.0),
                child: IconButton(
                  onPressed: () => _showOfficerOverrideBottomSheet(context),
                  style: IconButton.styleFrom(
                    backgroundColor: hasOverride ? const Color(0xFF10B981).withOpacity(0.12) : primaryColor.withOpacity(0.08),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        Remix.shield_keyhole_line,
                        color: hasOverride ? const Color(0xFF10B981) : primaryColor,
                        size: 18,
                      ),
                      if (hasOverride)
                        Positioned(
                          right: -2,
                          top: -2,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: Color(0xFF10B981),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  tooltip: AppHelper.translate("officer_status_override_mode"),
                ),
              );
            }),

            // Tombol Kiosk Pinning
            Obx(
              () => Padding(
                padding: const EdgeInsets.only(right: 12.0),
                child: IconButton(
                  onPressed: () => controller.toggleAppPinning(),
                  style: IconButton.styleFrom(
                    backgroundColor: controller.isAppPinned.value ? Colors.green.withOpacity(0.12) : primaryColor.withOpacity(0.08),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: Icon(
                    controller.isAppPinned.value ? EvaIcons.lock : EvaIcons.unlockOutline,
                    color: controller.isAppPinned.value ? Colors.green : primaryColor,
                    size: 19,
                  ),
                  tooltip: controller.isAppPinned.value ? AppHelper.translate("unlock_screen") : AppHelper.translate("pin_screen_kiosk"),
                ),
              ),
            ),
          ],
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: subtleBorder),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.25 : 0.04),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          EvaIcons.shieldOutline,
                          color: primaryColor,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppHelper.translate("dynamic_anti_fraud_qr"),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: primaryColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppHelper.translate("point_student_camera_to_qr"),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textColor.withOpacity(0.6),
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // --- KOTAK QR CODE ---
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: primaryColor.withOpacity(0.18),
                          width: 1.5,
                        ),
                      ),
                      child: Obx(() {
                        if (controller.qrDataString.value.isEmpty) {
                          return const SizedBox(
                            width: 230,
                            height: 230,
                            child: Center(child: LoadingAnimationWidget()),
                          );
                        }

                        return QrImageView(
                          data: controller.qrDataString.value,
                          version: QrVersions.auto,
                          size: 230.0,
                          backgroundColor: Colors.white,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: Colors.black87,
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Colors.black87,
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 22),

                    // --- PROGRESS BAR COUNTDOWN ---
                    Obx(() {
                      double progress = controller.countdown.value / 10.0;
                      bool isUrgent = controller.countdown.value <= 3;

                      return Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                AppHelper.translate("updating_code_in"),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: textColor.withOpacity(0.55),
                                ),
                              ),
                              Text(
                                "${controller.countdown.value} ${AppHelper.translate("seconds")}",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isUrgent ? Colors.red : primaryColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 6,
                              backgroundColor: primaryColor.withOpacity(0.1),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                isUrgent ? Colors.red : primaryColor,
                              ),
                            ),
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
