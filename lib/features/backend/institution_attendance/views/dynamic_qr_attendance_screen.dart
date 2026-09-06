import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:kiosk_mode/kiosk_mode.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/dynamic_qr_attendance_controller.dart';

class DynamicQrAttendanceScreen extends StatefulWidget {
  const DynamicQrAttendanceScreen({super.key});

  @override
  State<DynamicQrAttendanceScreen> createState() => _DynamicQrAttendanceScreenState();
}

class _DynamicQrAttendanceScreenState extends State<DynamicQrAttendanceScreen> {
  late DynamicQrAttendanceController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(DynamicQrAttendanceController());
  }

  @override
  void dispose() {
    // FAIL-SAFE: Paksa matikan Kiosk Mode & kembalikan UI ke normal saat keluar halaman
    stopKioskMode();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    Get.delete<DynamicQrAttendanceController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Mendapatkan orientasi dan ukuran layar secara real-time
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Stack(
          children: [
            // --- KONTEN UTAMA RESPONSIF ---
            Padding(
              padding: const EdgeInsets.all(32.0),
              child: Center(
                child: isLandscape ? _buildLandscapeLayout(size) : _buildPortraitLayout(size),
              ),
            ),

            // --- TOMBOL TOGGLE PINNING (Kanan Atas) ---
            Positioned(
              top: 16,
              right: 16,
              child: Obx(() {
                final isPinned = controller.isAppPinned.value;
                return Material(
                  color: isPinned ? Colors.green.withOpacity(0.1) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: controller.toggleAppPinning,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Icon(
                        isPinned ? EvaIcons.lockOutline : EvaIcons.unlockOutline,
                        color: isPinned ? Colors.green : Theme.of(context).disabledColor,
                        size: 32, // Sedikit diperbesar agar mudah ditekan di tablet
                      ),
                    ),
                  ),
                );
              }),
            ),

            // --- TOMBOL KEMBALI (Kiri Atas) - Hilang saat di-Pin ---
            Positioned(
              top: 16,
              left: 16,
              child: Obx(
                () => Visibility(
                  visible: !controller.isAppPinned.value,
                  child: IconButton(
                    iconSize: 32,
                    onPressed: () => context.pop(),
                    icon: const Icon(EvaIcons.arrowBackOutline),
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- LAYOUT UNTUK PORTRAIT (ATAS BAWAH) ---
  Widget _buildPortraitLayout(Size size) {
    // Di portrait, patokannya adalah lebar layar
    final double qrSize = size.width * 0.7;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildHeaderTexts(isLandscape: false),
        const SizedBox(height: 48),
        _buildQrCard(qrSize),
      ],
    );
  }

  // --- LAYOUT UNTUK LANDSCAPE (KIRI KANAN) ---
  Widget _buildLandscapeLayout(Size size) {
    // Di landscape, patokannya adalah tinggi layar agar tidak overflow ke bawah
    final double qrSize = size.height * 0.65;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: _buildHeaderTexts(isLandscape: true),
        ),
        _buildQrCard(qrSize),
        const SizedBox(width: 32), // Spacer dari ujung kanan
      ],
    );
  }

  // --- WIDGET TEKS (DIPISAH AGAR BISA DIPAKAI ULANG) ---
  Widget _buildHeaderTexts({required bool isLandscape}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: isLandscape ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Text(
          AppHelper.translate("scan_for_attendance"),
          textAlign: isLandscape ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontSize: isLandscape ? 48 : 40,
            fontWeight: FontWeight.w900,
            color: Theme.of(context).primaryColor,
            letterSpacing: 2.0,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          AppHelper.translate("point_camera_to_qr"),
          textAlign: isLandscape ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).disabledColor,
            fontSize: isLandscape ? 20 : 18,
          ),
        ),
      ],
    );
  }

  // --- WIDGET CARD QR CODE ---
  Widget _buildQrCard(double calculatedSize) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(40),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 40,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: Obx(() {
        if (controller.qrDataString.value.isEmpty) {
          return SizedBox(
            width: calculatedSize,
            height: calculatedSize,
            child: const Center(child: LoadingAnimationWidget()),
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            QrImageView(
              data: controller.qrDataString.value,
              version: QrVersions.auto,
              size: calculatedSize,
              foregroundColor: Colors.black87,
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                AppHelper.translate('refresh_in_second', args: [controller.countdown.value.toString()]),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).primaryColor,
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}
