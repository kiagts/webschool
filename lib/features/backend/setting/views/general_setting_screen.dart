// general_setting_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:material_ui/material_ui.dart' as mui;

import '../controllers/general_setting_controller.dart';

class GeneralSettingScreen extends StatefulWidget {
  const GeneralSettingScreen({super.key});

  @override
  State<GeneralSettingScreen> createState() => _GeneralSettingScreenState();
}

class _GeneralSettingScreenState extends State<GeneralSettingScreen> {
  late GeneralSettingController controller;

  // ── Soft palette ────────────────────────────────────────────────────────
  static const Color _softBlue = Color(0xFF5B8DEF);
  static const Color _softGreen = Color(0xFF23C16B);
  static const Color _softPurple = Color(0xFF8B5CF6);
  static const Color _softPink = Color(0xFFE56A63);

  @override
  void initState() {
    super.initState();
    controller = Get.put(GeneralSettingController(context: context));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<GeneralSettingController>()) {
        Get.delete<GeneralSettingController>();
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, _) => _buildLayout(isDesktop: false),
      desktopBuilder: (context, _) => _buildLayout(isDesktop: true),
    );
  }

  Widget _buildLayout({required bool isDesktop}) {
    return Obx(
      () => controller.firstLoading.value
          ? const Center(child: LoadingAnimationWidget())
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.all(isDesktop ? 28 : 16),
              child: FormBuilder(
                key: controller.formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isDesktop)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: _buildIdentitySection(isDesktop: isDesktop)),
                          const SizedBox(width: 20),
                          Expanded(
                            flex: 5,
                            child: Column(
                              children: [
                                _buildContactSection(isDesktop: isDesktop),
                                const SizedBox(height: 16),
                                _buildSocialMediaSection(isDesktop: isDesktop),
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      _buildIdentitySection(isDesktop: isDesktop),
                      const SizedBox(height: 20),
                      _buildContactSection(isDesktop: isDesktop),
                      const SizedBox(height: 20),
                      _buildSocialMediaSection(isDesktop: isDesktop),
                    ],
                    const SizedBox(height: 24),
                    _buildFooterAction(isDesktop: isDesktop),
                    const SafeArea(top: false, child: SizedBox()),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildIdentitySection({required bool isDesktop}) {
    return _SectionCard(
      title: 'Institution Identity',
      icon: Remix.building_4_fill,
      iconColor: _softBlue,
      isDesktop: isDesktop,
      children: [
        // Logo pickers
        Center(
          child: Wrap(
            spacing: 24,
            runSpacing: 16,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildImageField(
                controller.logoController,
                controller.logoImage,
                label: AppHelper.translate('logo').toTitleCase(),
                isCircular: true,
                size: 88,
                accentColor: _softBlue,
              ),
              _buildImageField(
                controller.textLogoController,
                controller.textLogoImage,
                label: 'Text Logo',
                isCircular: false,
                width: 148,
                height: 72,
                accentColor: _softBlue,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        _buildTextField(
          name: 'name',
          label: AppHelper.translate('school_name'),
          controller: controller.nameController,
          icon: Remix.school_line,
          iconColor: _softBlue,
          isRequired: true,
        ),
        const SizedBox(height: 20),

        // Institution ID Container dengan tombol Copy
        InputDecorator(
          decoration:
              AppDecoration.customInputDecoration(
                context,
                labelText: 'Institution ID',
                prefixIcon: Icon(Remix.qr_code_line, color: _softBlue.withOpacity(0.7), size: 18),
              ).copyWith(
                filled: true,
                fillColor: Theme.of(context).disabledColor.withOpacity(0.05),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  controller.institutionIdController.text.isEmpty ? '-' : controller.institutionIdController.text,
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              InkWell(
                onTap: () async {
                  if (controller.institutionIdController.text.isNotEmpty) {
                    await Clipboard.setData(ClipboardData(text: controller.institutionIdController.text));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(AppHelper.translate("institution_id_copied"))),
                      );
                    }
                  }
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: Icon(Remix.file_copy_line, size: 18, color: _softBlue.withOpacity(0.8)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        _buildDropdown(
          name: 'type',
          label: AppHelper.translate('institution_type').toTitleCase(),
          icon: Remix.building_line,
          iconColor: _softBlue,
          items: ['school', 'university'],
          initialValue: controller.selectedType.value,
          onChanged: (val) => controller.selectedType.value = val,
        ),
        const SizedBox(height: 20),

        _buildDropdown(
          name: 'running_year',
          label: AppHelper.translate('running_year').toTitleCase(),
          icon: Remix.calendar_line,
          iconColor: _softBlue,
          items: controller.runningYears,
          initialValue: controller.selectedRunningYear.value,
          onChanged: (val) => controller.selectedRunningYear.value = val,
        ),
        const SizedBox(height: 20),

        _buildDropdown(
          name: 'semester',
          label: AppHelper.translate('semester').toTitleCase(),
          icon: Remix.time_line,
          iconColor: _softBlue,
          items: controller.semestersList,
          initialValue: controller.selectedSemester.value,
          onChanged: (val) => controller.selectedSemester.value = val,
        ),
        const SizedBox(height: 20),

        // Timezone dropdown
        FormBuilderDropdown<int>(
          name: 'gmt_offset',
          style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
          decoration:
              AppDecoration.muiCustomInputDecoration(
                context,
                labelText: 'Timezone / GMT Offset*',
                prefixIcon: Icon(Remix.global_line, size: 18, color: _softBlue.withOpacity(0.7)),
              ).copyWith(
                filled: true,
                fillColor: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              ),
          items: controller.timezoneList.map((tz) {
            return mui.DropdownMenuItem<int>(
              value: tz['offset'] as int,
              child: Text(tz['name'] as String, maxLines: 1),
            );
          }).toList(),
          initialValue: controller.selectedGmtOffset.value,
          onChanged: (val) {
            if (val != null) {
              controller.selectedGmtOffset.value = val;
              final selectedTz = controller.timezoneList.firstWhere((e) => e['offset'] == val);
              controller.selectedTimezoneName.value = selectedTz['name'] as String;
            }
          },
          validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
        ),
        const SizedBox(height: 20),

        _buildTextField(
          name: 'description',
          label: AppHelper.translate('description'),
          controller: controller.descriptionController,
          icon: Remix.file_text_line,
          iconColor: _softBlue,
          maxLines: 3,
        ),
        const SizedBox(height: 20),
        Divider(color: Theme.of(context).dividerColor.withOpacity(0.06)),
        const SizedBox(height: 10),

        // Dual paths checkbox
        FormBuilderCheckbox(
          name: 'supports_dual_paths',
          title: Text(
            AppHelper.translate('supports_dual_paths').toTitleCase(),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3.0),
            child: Text(
              AppHelper.translate("enable_if_institution_supports_learning_paths"),
              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12),
            ),
          ),
          decoration: AppDecoration.muiCustomInputDecoration(context),
          initialValue: controller.supportsDualPaths.value,
          onChanged: (val) => controller.supportsDualPaths.value = val ?? false,
          activeColor: _softBlue,
        ),
      ],
    );
  }

  Widget _buildContactSection({required bool isDesktop}) {
    return _SectionCard(
      title: 'Contact Information',
      icon: Remix.contacts_book_fill,
      iconColor: _softGreen,
      isDesktop: isDesktop,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildTextField(
                name: 'email',
                label: AppHelper.translate('email'),
                controller: controller.emailController,
                icon: Remix.mail_line,
                iconColor: _softGreen,
                isRequired: true,
                validator: FormBuilderValidators.email(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTextField(
                name: 'phone',
                label: AppHelper.translate('phone'),
                controller: controller.phoneController,
                icon: Remix.phone_line,
                iconColor: _softGreen,
                isRequired: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _buildTextField(
          name: 'address',
          label: AppHelper.translate('address'),
          controller: controller.addressController,
          icon: Remix.map_pin_line,
          iconColor: _softGreen,
          isRequired: true,
          maxLines: 2,
        ),
      ],
    );
  }

  Widget _buildSocialMediaSection({required bool isDesktop}) {
    return _SectionCard(
      title: 'Social Media',
      icon: Remix.share_circle_fill,
      iconColor: _softPurple,
      isDesktop: isDesktop,
      children: [
        _buildTextField(name: 'whatsapp_url', label: 'WhatsApp URL', controller: controller.whatsappUrlController, icon: Remix.whatsapp_line, iconColor: _softPurple, hint: 'https://wa.me/62...'),
        const SizedBox(height: 20),
        _buildTextField(name: 'facebook_url', label: 'Facebook URL', controller: controller.facebookUrlController, icon: Remix.facebook_circle_line, iconColor: _softPurple, hint: 'https://facebook.com/...'),
        const SizedBox(height: 20),
        _buildTextField(name: 'instagram_url', label: 'Instagram URL', controller: controller.instagramUrlController, icon: Remix.instagram_line, iconColor: _softPurple, hint: 'https://instagram.com/...'),
        const SizedBox(height: 20),
        _buildTextField(name: 'youtube_url', label: 'YouTube URL', controller: controller.youtubeUrlController, icon: Remix.youtube_line, iconColor: _softPurple, hint: 'https://youtube.com/...'),
      ],
    );
  }

  // ── Footer save — right-aligned on desktop, full-width on mobile ─────────
  Widget _buildFooterAction({required bool isDesktop}) {
    return Align(
      alignment: isDesktop ? Alignment.centerRight : Alignment.center,
      child: SizedBox(
        width: isDesktop ? null : double.infinity,
        child: Obx(
          () => DynamicButton(
            isLoading: controller.isSaving.value,
            onTap: () => controller.save(context: context),
            borderRadius: BorderRadius.circular(12),
            builder: (_) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                AppHelper.translate('save').toTitleCase(),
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
    );
  }

  // ── Form helpers ──────────────────────────────────────────────────────────

  Widget _buildTextField({
    required String name,
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required Color iconColor,
    bool isRequired = false,
    String? hint,
    int maxLines = 1,
    String? Function(String?)? validator,
    bool enabled = true,
  }) {
    final theme = Theme.of(context);
    return FormBuilderTextField(
      name: name,
      controller: controller,
      maxLines: maxLines,
      enabled: enabled,
      decoration:
          AppDecoration.muiCustomInputDecoration(
            context,
            labelText: isRequired ? '$label*' : label,
            hintText: hint ?? label,
            prefixIcon: Icon(icon, color: iconColor.withOpacity(0.7), size: 18),
          ).copyWith(
            filled: true,
            fillColor: enabled ? theme.scaffoldBackgroundColor.withOpacity(0.5) : theme.disabledColor.withOpacity(0.05),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          ),
      style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurface),
      validator: isRequired
          ? FormBuilderValidators.compose([
              FormBuilderValidators.required(errorText: AppHelper.translate('required')),
              if (validator != null) validator,
            ])
          : validator,
    );
  }

  Widget _buildDropdown({
    required String name,
    required String label,
    required IconData icon,
    required Color iconColor,
    required List<String> items,
    required String? initialValue,
    required Function(String?) onChanged,
  }) {
    return FormBuilderDropdown<String>(
      name: name,
      style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
      decoration:
          AppDecoration.muiCustomInputDecoration(
            context,
            labelText: '$label*',
            prefixIcon: Icon(icon, size: 18, color: iconColor.withOpacity(0.7)),
          ).copyWith(
            filled: true,
            fillColor: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          ),
      items: items.map((item) {
        return mui.DropdownMenuItem<String>(
          value: item,
          child: Text(AppHelper.translate(item).toTitleCase()),
        );
      }).toList(),
      initialValue: initialValue,
      onChanged: onChanged,
      validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
    );
  }

  Widget _buildImageField(
    TextEditingController urlController,
    Rx<XFile?> fileImage, {
    required String label,
    required Color accentColor,
    bool isCircular = true,
    double? size,
    double? width,
    double? height,
  }) {
    final actWidth = size ?? width ?? 88;
    final actHeight = size ?? height ?? 88;

    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            Container(
              decoration: BoxDecoration(
                shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: isCircular ? null : BorderRadius.circular(12),
                border: Border.all(color: accentColor.withOpacity(0.2), width: 2.5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(isCircular ? actWidth : 10),
                child: ImageFieldWidget(
                  imageUrl: urlController.text,
                  fileImage: fileImage.value,
                  width: actWidth,
                  height: actHeight,
                  borderRadius: isCircular ? actWidth : 10,
                  onTap: () => _showImagePicker(context, fileImage),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: InkWell(
                onTap: () => _showImagePicker(context, fileImage),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Theme.of(context).cardColor, width: 2),
                  ),
                  child: const Icon(Remix.camera_line, color: Colors.white, size: 12),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).disabledColor,
          ),
        ),
      ],
    );
  }

  void _showImagePicker(BuildContext ctx, Rx<XFile?> fileImage) {
    AppModal.show(
      context: ctx,
      builder: (ctx) => ImagePickerSheet(
        cameraTap: () async {
          Navigator.pop(ctx);
          final img = await StorageService.getImage(source: ImageSource.camera, context: context, disableCrop: true);
          if (img != null) fileImage.value = img;
        },
        galleryTap: () async {
          Navigator.pop(ctx);
          final img = await StorageService.getImage(source: ImageSource.gallery, context: context, disableCrop: true);
          if (img != null) fileImage.value = img;
        },
      ),
      alignment: Alignment.bottomCenter,
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// SECTION CARD — responsive padding: tighter on mobile, spacious on desktop
// ═══════════════════════════════════════════════════════════════════════════════
class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final List<Widget> children;
  final bool isDesktop;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.children,
    required this.isDesktop,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final double hPad = isDesktop ? 22 : 16;
    final double vPad = isDesktop ? 18 : 14;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, vPad, hPad, vPad - 2),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(isDesktop ? 9 : 8),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, color: iconColor, size: isDesktop ? 18 : 16),
                ),
                SizedBox(width: isDesktop ? 14 : 12),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: isDesktop ? 14 : 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: theme.dividerColor.withOpacity(0.06)),
          // Body
          Padding(
            padding: EdgeInsets.all(hPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}
