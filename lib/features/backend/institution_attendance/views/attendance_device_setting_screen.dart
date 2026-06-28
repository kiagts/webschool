import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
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
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Metode & Perangkat Absensi", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: theme.colorScheme.onSurface,
        centerTitle: true,
        actions: [
          if (isDesktop)
            Obx(
              () => Padding(
                padding: const EdgeInsets.only(right: 16.0, top: 8, bottom: 8),
                child: DynamicButton(
                  onTap: controller.isSaving.value ? null : () => controller.saveSettings(),
                  backgroundColor: theme.primaryColor,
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
                  backgroundColor: theme.primaryColor,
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
            constraints: const BoxConstraints(maxWidth: 1200),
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

                // 🔹 CARD FACIAL DENGAN OPSI PILIH KELAS
                _buildFacialCard(),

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

  // 🔹 IMPLEMENTASI CARD FACIAL BARU
  Widget _buildFacialCard() {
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
                decoration: BoxDecoration(color: Colors.teal.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: const Icon(EvaIcons.personOutline, color: Colors.teal, size: 20),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Pengenalan Wajah", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    Text("Verifikasi biometrik wajah via kamera.", style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ),
              ),
              _buildCompactSwitch(controller.enableFacial),
            ],
          ),
          Obx(() {
            if (!controller.enableFacial.value) return const SizedBox.shrink();

            final classCount = controller.facialEnabledClassIds.length;
            final isGlobal = classCount == 0;

            return Column(
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, thickness: 1, color: Colors.black12),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Row(
                    children: [
                      const Text("Penerapan Bertahap", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: isGlobal ? Colors.green.withOpacity(0.1) : Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                        child: Text(
                          isGlobal ? "Global (Semua Kelas)" : "$classCount Kelas Dipilih",
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: isGlobal ? Colors.green : Theme.of(context).primaryColor),
                        ),
                      ),
                    ],
                  ),
                  subtitle: const Padding(
                    padding: EdgeInsets.only(top: 4.0),
                    child: Text("Atur spesifik ke kelas mana saja fitur wajah diwajibkan.", style: TextStyle(fontSize: 11)),
                  ),
                  // 🔹 MENGGUNAKAN CUSTOM SOFT BUTTON
                  trailing: _SoftActionButton(
                    title: "Pilih Kelas",
                    icon: Remix.equalizer_line,
                    color: Theme.of(context).primaryColor,
                    onTap: _showClassSelectionDialog,
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  // --- ZKTECO CARD ---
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
                  "Aktifkan integrasi mesin sidik jari. Konfigurasi IP dilakukan di sisi klien.",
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

  // --- GEOFENCE CARD ---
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
                  // 🔹 MENGGUNAKAN CUSTOM SOFT BUTTON
                  trailing: _SoftActionButton(
                    title: "Atur Area",
                    icon: EvaIcons.editOutline,
                    color: Colors.orange,
                    onTap: () => controller.openMapScreen(),
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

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

  // ===========================================================================
  // 🔹 DIALOG PEMILIHAN KELAS YANG MODERN & RESPONSIF (DESKTOP FRIENDLY)
  // ===========================================================================
  void _showClassSelectionDialog() {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) {
        final theme = Theme.of(context);

        return Dialog(
          backgroundColor: theme.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          elevation: 10,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480, maxHeight: 600),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: theme.primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                        child: Icon(Remix.group_line, color: theme.primaryColor, size: 20),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("Penerapan Bertahap", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            Text("Pilih spesifik kelas mana saja", style: TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),
                  Text("Kosongkan pilihan jika ingin fitur diterapkan untuk semua kelas secara global.", style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withOpacity(0.6))),
                  const SizedBox(height: 16),

                  Flexible(
                    child: Obx(() {
                      if (controller.availableClassrooms.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: Text(
                              "Tidak ada data kelas yang ditemukan pada tahun ajaran aktif.",
                              textAlign: TextAlign.center,
                              style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.5)),
                            ),
                          ),
                        );
                      }

                      return SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: controller.availableClassrooms.map((cls) {
                            final isSelected = controller.facialEnabledClassIds.contains(cls.id);

                            return FilterChip(
                              label: Text(cls.name ?? 'Unnamed', style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600)),
                              selected: isSelected,
                              showCheckmark: false,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              backgroundColor: theme.scaffoldBackgroundColor,
                              selectedColor: theme.primaryColor,
                              labelStyle: TextStyle(color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.7)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: isSelected ? theme.primaryColor : theme.dividerColor.withOpacity(0.1)),
                              ),
                              onSelected: (bool selected) {
                                if (selected) {
                                  controller.facialEnabledClassIds.add(cls.id!);
                                } else {
                                  controller.facialEnabledClassIds.remove(cls.id);
                                }
                              },
                            );
                          }).toList(),
                        ),
                      );
                    }),
                  ),

                  const SizedBox(height: 32),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () => controller.facialEnabledClassIds.clear(),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(
                          'Reset (Global)',
                          style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.6), fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),

                      DynamicButton(
                        onTap: () => Navigator.of(ctx, rootNavigator: true).pop(),
                        backgroundColor: theme.primaryColor,
                        borderRadius: BorderRadius.circular(12),
                        builder: (isHovered) => const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          child: Text(
                            'Terapkan',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ===========================================================================
// 🔹 WIDGET KHUSUS: SOFT ACTION BUTTON
// Tombol ini dibuat khusus untuk mengatasi masalah shadow/ripple bawaan Material
// yang sering bocor saat menggunakan background ber-opacity transparan.
// Tetap memiliki animasi scale mengecil layaknya DynamicButton.
// ===========================================================================
class _SoftActionButton extends StatefulWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _SoftActionButton({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  State<_SoftActionButton> createState() => _SoftActionButtonState();
}

class _SoftActionButtonState extends State<_SoftActionButton> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) {
          setState(() => _isPressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _isPressed = false),
        child: AnimatedScale(
          scale: _isPressed ? 0.94 : 1.0, // Efek mengecil saat di-klik
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeInOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              // Transisi warna: Makin ditekan, makin pekat
              color: _isPressed
                  ? widget.color.withOpacity(0.25)
                  : _isHovered
                  ? widget.color.withOpacity(0.18)
                  : widget.color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 14, color: widget.color),
                const SizedBox(width: 6),
                Text(
                  widget.title,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: widget.color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
