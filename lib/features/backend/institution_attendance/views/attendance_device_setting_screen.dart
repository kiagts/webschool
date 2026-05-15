import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../controllers/attendance_device_setting_controller.dart';

class AttendanceDeviceSettingScreen extends StatefulWidget {
  const AttendanceDeviceSettingScreen({super.key});

  @override
  State<AttendanceDeviceSettingScreen> createState() => _AttendanceDeviceSettingScreenState();
}

class _AttendanceDeviceSettingScreenState extends State<AttendanceDeviceSettingScreen> {
  late AttendanceDeviceSettingController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(AttendanceDeviceSettingController(context: context));
  }

  @override
  void dispose() {
    Get.delete<AttendanceDeviceSettingController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Metode & Perangkat Absensi", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
        actions: [
          if (isDesktop)
            Obx(
              () => Padding(
                padding: const EdgeInsets.only(right: 16.0, top: 8, bottom: 8),
                child: DynamicButton(
                  onTap: controller.isSaving.value ? null : () => controller.saveSettings(),
                  backgroundColor: Theme.of(context).primaryColor,
                  borderRadius: BorderRadius.circular(10),
                  isLoading: controller.isSaving.value,
                  builder: (isHovered) => const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.0),
                    child: Text(
                      "Simpan Perubahan",
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: !isDesktop
          ? Obx(
              () => SizedBox(
                height: 44,
                child: FloatingActionButton.extended(
                  onPressed: controller.isSaving.value ? null : () => controller.saveSettings(),
                  backgroundColor: Theme.of(context).primaryColor,
                  elevation: 4,
                  shape: const StadiumBorder(),
                  label: controller.isSaving.value
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Row(
                          children: [
                            Icon(EvaIcons.saveOutline, size: 18, color: Colors.white),
                            SizedBox(width: 8),
                            Text(
                              "Simpan",
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                ),
              ),
            )
          : null,
      body: Obx(() {
        if (controller.isLoading.value) return const Center(child: LoadingAnimationWidget());

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              padding: const EdgeInsets.all(kSpacing),
              physics: const BouncingScrollPhysics(),
              children: [
                _buildSectionHeader("Metode Identifikasi"),
                _buildSettingCard(
                  title: "Barcode / QR Code",
                  icon: EvaIcons.gridOutline,
                  color: Colors.blue,
                  value: controller.enableBarcode,
                  description: "Absensi via scanner QR pada ID Card.",
                ),
                const SizedBox(height: 12),
                _buildSettingCard(
                  title: "Pengenalan Wajah",
                  icon: EvaIcons.personOutline,
                  color: Colors.teal,
                  value: controller.enableFacial,
                  description: "Verifikasi biometrik wajah via kamera perangkat.",
                ),

                const SizedBox(height: 24),
                _buildSectionHeader("Integrasi Perangkat Keras"),
                _buildZktecoCard(),

                const SizedBox(height: 24),
                _buildSectionHeader("Pembatasan Area"),
                _buildGeofenceCard(),

                const SizedBox(height: 100),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Theme.of(context).primaryColor, letterSpacing: 1),
      ),
    );
  }

  Widget _buildSettingCard({required String title, required String description, required IconData icon, required Color color, required RxBool value}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                Text(description, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              ],
            ),
          ),
          _buildCompactSwitch(value),
        ],
      ),
    );
  }

  // --- CARD KHUSUS FINGERPRINT YANG SUDAH DIBERSIHKAN DARI INPUT IP ---
  Widget _buildZktecoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.purple.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
            child: const Icon(EvaIcons.hardDriveOutline, color: Colors.purple, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Mesin Fingerprint", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(
                  "Aktifkan integrasi mesin sidik jari untuk institusi ini. Pengaturan IP Address dikonfigurasi secara terpisah pada masing-masing perangkat klien (Kiosk).",
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), height: 1.3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _buildCompactSwitch(controller.enableFingerprint),
        ],
      ),
    );
  }

  Widget _buildGeofenceCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: const Icon(EvaIcons.pinOutline, color: Colors.orange, size: 20),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Geofencing Lokasi", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    Text("Batasi area absen mandiri di peta.", style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ),
              ),
              _buildCompactSwitch(controller.enableGeofence),
            ],
          ),
          Obx(() {
            if (!controller.enableGeofence.value) return const SizedBox.shrink();
            return Column(
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, thickness: 1, color: Colors.black12),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text("Area Polygon Terdaftar", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  subtitle: Text("${controller.polygonPoints.length} titik koordinat ditandai.", style: const TextStyle(fontSize: 11)),
                  trailing: TextButton.icon(
                    onPressed: () => controller.openMapScreen(),
                    icon: const Icon(EvaIcons.editOutline, size: 16),
                    label: const Text("Atur Area", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  // --- Helpers ---
  Widget _buildCompactSwitch(RxBool rxValue) {
    return SizedBox(
      height: 24,
      child: Transform.scale(
        scale: 0.8,
        child: Obx(
          () => Switch(
            value: rxValue.value,
            onChanged: (val) => rxValue.value = val,
            activeColor: Colors.white,
            activeTrackColor: Theme.of(context).primaryColor.withOpacity(0.8),
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: Theme.of(context).dividerColor.withOpacity(0.15),
            trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            splashRadius: 0,
          ),
        ),
      ),
    );
  }
}
