import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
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
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("Scan QR Absensi", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(EvaIcons.flashOutline),
            onPressed: () => controller.cameraController.toggleTorch(),
            tooltip: "Nyalakan Flash",
          ),
          const SizedBox(width: 8),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          // 1. KAMERA SCANNER
          MobileScanner(
            controller: controller.cameraController,
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                controller.processBarcode(barcodes.first.rawValue!);
              }
            },
          ),

          // 2. OVERLAY BOX (Kotak Pembidik)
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

          // 3. TEKS PANDUAN
          Positioned(
            bottom: 100,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    "Arahkan kamera ke QR Code di layar Kiosk",
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),

          // 4. OVERLAY LOADING (Saat Inisialisasi Profil / Memproses Absen)
          Obx(() {
            if (controller.isInitializing.value) {
              return Container(
                color: Colors.black.withOpacity(0.9),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: Theme.of(context).primaryColor),
                      const SizedBox(height: 20),
                      Text(
                        "Menyiapkan profil siswa...",
                        style: TextStyle(color: Colors.white.withOpacity(0.9), fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (controller.isProcessing.value) {
              return Container(
                color: Colors.black.withOpacity(0.8),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: Theme.of(context).primaryColor),
                      const SizedBox(height: 20),
                      Text(
                        "Memverifikasi Kehadiran...",
                        style: TextStyle(color: Colors.white.withOpacity(0.9), fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        "Mohon tunggu sebentar",
                        style: TextStyle(color: Colors.grey, fontSize: 12),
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
    );
  }
}
