import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/attendance_device_setting_controller.dart';

class AttendanceDeviceSettingScreen extends StatefulWidget {
  const AttendanceDeviceSettingScreen({super.key});

  @override
  State<AttendanceDeviceSettingScreen> createState() => _AttendanceDeviceSettingScreenState();
}

class _AttendanceDeviceSettingScreenState extends State<AttendanceDeviceSettingScreen> {
  late AttendanceDeviceSettingController controller;

  // Soft Palette disesuaikan dengan keseluruhan sistem
  final Color blueSoft = const Color(0xFF6C91F2);
  final Color tealSoft = const Color(0xFF38B2AC);
  final Color purpleSoft = const Color(0xFFA17AF2);
  final Color orangeSoft = const Color(0xFFF9AC53);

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
        title: Text(AppHelper.translate("method_and_device"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: theme.colorScheme.onSurface,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line),
          onPressed: () => Navigator.pop(context),
        ),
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
                  builder: (isHovered) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0),
                    child: Text(
                      AppHelper.translate("save_changes"),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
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
                height: 48,
                child: FloatingActionButton.extended(
                  onPressed: controller.isSaving.value ? null : () => controller.saveSettings(),
                  backgroundColor: theme.primaryColor,
                  elevation: 4,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  label: controller.isSaving.value
                      ? const SizedBox(width: 20, height: 20, child: LoadingAnimationWidget())
                      : Row(
                          children: [
                            const Icon(Remix.save_3_line, size: 18, color: Colors.white),
                            const SizedBox(width: 8),
                            Text(
                              AppHelper.translate("save"),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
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
            constraints: const BoxConstraints(maxWidth: 1000), // Diselaraskan menjadi 1000
            child: ListView(
              padding: const EdgeInsets.all(kSpacing),
              physics: const BouncingScrollPhysics(),
              children: [
                _buildSectionHeader(AppHelper.translate("identification_method")),
                _buildSettingCard(
                  title: AppHelper.translate("barcode_qrcode"),
                  icon: Remix.qr_code_line,
                  color: blueSoft,
                  value: controller.enableBarcode,
                  description: AppHelper.translate("barcode_qrcode_desc"),
                ),
                const SizedBox(height: 12),

                // CARD FACIAL RECOGNITION
                _buildFacialCard(),

                const SizedBox(height: 24),
                _buildSectionHeader(AppHelper.translate("hardware_integration")),
                _buildZktecoCard(),

                const SizedBox(height: 24),
                _buildSectionHeader(AppHelper.translate("area_restriction")),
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
      padding: const EdgeInsets.only(left: 4, bottom: 12, top: 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Theme.of(context).primaryColor, letterSpacing: 1),
      ),
    );
  }

  Widget _buildSettingCard({required String title, required String description, required IconData icon, required Color color, required RxBool value}) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(description, style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5))),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _buildCompactSwitch(value),
        ],
      ),
    );
  }

  // --- CARD FACIAL RECOGNITION ---
  Widget _buildFacialCard() {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: tealSoft.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(Remix.focus_3_line, color: tealSoft, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppHelper.translate("facial_recognition"), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(AppHelper.translate("facial_recognition_desc"), style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5))),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _buildCompactSwitch(controller.enableFacial),
            ],
          ),
          Obx(() {
            if (!controller.enableFacial.value) return const SizedBox.shrink();

            final classCount = controller.facialEnabledClassIds.length;
            final isGlobal = classCount == 0;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1, thickness: 1, color: theme.dividerColor.withOpacity(0.05)),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Row(
                    children: [
                      Text(AppHelper.translate("phased_implementation"), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: isGlobal ? Colors.green.withOpacity(0.1) : theme.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                        child: Text(
                          isGlobal ? AppHelper.translate("global_all_classes") : "$classCount ${AppHelper.translate("classes_selected")}",
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: isGlobal ? Colors.green : theme.primaryColor),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6.0),
                    child: Text(AppHelper.translate("phased_implementation_desc"), style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.6))),
                  ),
                  trailing: _SoftActionButton(
                    title: AppHelper.translate("select_classes"),
                    icon: Remix.equalizer_line,
                    color: theme.primaryColor,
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
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: purpleSoft.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(Remix.fingerprint_line, color: purpleSoft, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppHelper.translate("fingerprint_machine"), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(
                  AppHelper.translate("fingerprint_machine_desc"),
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5), height: 1.3),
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
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: orangeSoft.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(Remix.map_pin_line, color: orangeSoft, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppHelper.translate("location_geofencing"), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(AppHelper.translate("location_geofencing_desc"), style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5))),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _buildCompactSwitch(controller.enableGeofence),
            ],
          ),
          Obx(() {
            if (!controller.enableGeofence.value) return const SizedBox.shrink();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1, thickness: 1, color: theme.dividerColor.withOpacity(0.05)),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(AppHelper.translate("registered_polygon_area"), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text("${controller.polygonPoints.length} ${AppHelper.translate("coordinates_marked")}", style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.6))),
                  ),
                  trailing: _SoftActionButton(
                    title: AppHelper.translate("set_area"),
                    icon: Remix.edit_2_line,
                    color: orangeSoft,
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
    final theme = Theme.of(context);
    return SizedBox(
      height: 24,
      child: Transform.scale(
        scale: 0.8,
        child: Obx(
          () => Switch(
            value: rxValue.value,
            onChanged: (val) => rxValue.value = val,
            activeColor: Colors.white,
            activeTrackColor: theme.primaryColor.withOpacity(0.8),
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: theme.dividerColor.withOpacity(0.15),
            trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            splashRadius: 0,
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // DIALOG PEMILIHAN KELAS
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
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(AppHelper.translate("phased_implementation_title"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            Text(AppHelper.translate("phased_implementation_subtitle"), style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withOpacity(0.5))),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),
                  Text(AppHelper.translate("phased_implementation_note"), style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface.withOpacity(0.6))),
                  const SizedBox(height: 16),

                  Flexible(
                    child: Obx(() {
                      if (controller.availableClassrooms.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: Text(
                              AppHelper.translate("no_class_data_found"),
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
                              label: Text(cls.name ?? AppHelper.translate("unnamed"), style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600)),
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
                          AppHelper.translate("reset_global"),
                          style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.6), fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),

                      DynamicButton(
                        onTap: () => Navigator.of(ctx, rootNavigator: true).pop(),
                        backgroundColor: theme.primaryColor,
                        borderRadius: BorderRadius.circular(12),
                        builder: (isHovered) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          child: Text(
                            AppHelper.translate("apply"),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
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
// WIDGET KHUSUS: SOFT ACTION BUTTON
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
          scale: _isPressed ? 0.94 : 1.0,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeInOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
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
