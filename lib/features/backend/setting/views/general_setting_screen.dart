import 'package:flutter/material.dart';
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

import '../controllers/general_setting_controller.dart';

class GeneralSettingScreen extends StatefulWidget {
  const GeneralSettingScreen({super.key});

  @override
  State<GeneralSettingScreen> createState() => _GeneralSettingScreenState();
}

class _GeneralSettingScreenState extends State<GeneralSettingScreen> {
  late GeneralSettingController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(GeneralSettingController(context: context));
  }

  @override
  void dispose() {
    // Ensuring controller is deleted safely after frame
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
      mobileBuilder: (context, constraints) => _buildLayout(isDesktop: false),
      desktopBuilder: (context, constraints) => _buildLayout(isDesktop: true),
    );
  }

  Widget _buildLayout({required bool isDesktop}) {
    return Obx(
      () => controller.firstLoading.value
          ? const LoadingAnimationWidget()
          : SingleChildScrollView(
              padding: EdgeInsets.all(isDesktop ? 30 : 20),
              child: FormBuilder(
                key: controller.formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 30),
                    if (isDesktop)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left Column: Identity
                          Expanded(
                            flex: 4,
                            child: _buildIdentitySection(),
                          ),
                          const SizedBox(width: 24),
                          // Right Column: Contact & Social
                          Expanded(
                            flex: 6,
                            child: Column(
                              children: [
                                _buildContactSection(),
                                const SizedBox(height: 24),
                                _buildSocialMediaSection(),
                                // const SizedBox(height: 24),
                                // _buildAdvancedSection(),
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      _buildIdentitySection(),
                      const SizedBox(height: 24),
                      _buildContactSection(),
                      const SizedBox(height: 24),
                      _buildSocialMediaSection(),
                      // const SizedBox(height: 24),
                      // _buildAdvancedSection(),
                    ],
                    const SizedBox(height: 40),
                    _buildFooterAction(),
                    SafeArea(top: false, child: SizedBox()),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'General Settings',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Manage your institution\'s profile, contact details, and social media links.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
      ],
    );
  }

  // --- Sections ---

  Widget _buildIdentitySection() {
    return _SectionCard(
      title: 'Institution Identity',
      icon: Remix.building_4_fill,
      children: [
        Center(
          child: _buildImageField(
            controller.logoController,
            controller.logoImage,
          ),
        ),
        const SizedBox(height: 24),
        _buildTextField(
          name: 'name',
          label: AppHelper.translate('school_name'),
          controller: controller.nameController,
          icon: Remix.school_line,
          isRequired: true,
        ),
        const SizedBox(height: 16),
        _buildTextField(
          name: 'institution_id',
          label: 'Institution id', // Or use AppHelper.translate('institution_code')
          controller: controller.institutionIdController,
          icon: Remix.qr_code_line,
          enabled: false, // <--- Disables the field
        ),
        const SizedBox(height: 16),
        FormBuilderDropdown<String>(
          name: 'type',
          style: AppDecoration.inputTextStyle(context),
          decoration: AppDecoration.customInputDecoration(
            context,
            labelText: '${AppHelper.translate('institution_type').toTitleCase()}*',
            prefixIcon: const Icon(Remix.building_line, size: 20),
          ).copyWith(filled: true, fillColor: Theme.of(context).cardColor),
          items: ['school', 'university'].map((type) {
            return DropdownMenuItem<String>(
              value: type,
              child: Text(AppHelper.translate(type).toTitleCase()),
            );
          }).toList(),
          initialValue: controller.selectedType.value,
          onChanged: (val) => controller.selectedType.value = val,
          validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
        ),
        const SizedBox(height: 16),
        FormBuilderDropdown<String>(
          name: 'running_year',
          style: AppDecoration.inputTextStyle(context),
          decoration: AppDecoration.customInputDecoration(
            context,
            labelText: '${AppHelper.translate('running_year').toTitleCase()}*',
            prefixIcon: const Icon(Remix.calendar_line, size: 20),
          ).copyWith(filled: true, fillColor: Theme.of(context).cardColor),
          items: controller.runningYears.map((year) {
            return DropdownMenuItem<String>(
              value: year,
              child: Text(year),
            );
          }).toList(),
          initialValue: controller.selectedRunningYear.value,
          onChanged: (val) => controller.selectedRunningYear.value = val,
          validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
        ),
        const SizedBox(height: 16),
        _buildTextField(
          name: 'description',
          label: AppHelper.translate('description'),
          controller: controller.descriptionController,
          icon: Remix.file_text_line,
          maxLines: 4,
        ),
        const SizedBox(height: 16),
        Divider(color: Theme.of(context).dividerColor),
        // UPDATED DUAL PATH SECTION
        FormBuilderCheckbox(
          name: 'supports_dual_paths',
          title: Text(
            AppHelper.translate('supports_dual_paths').toTitleCase(),
            style: AppDecoration.inputTextStyle(context)?.copyWith(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            "Enable this if your institution supports both Regular and Remote learning paths.",
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
          ),
          decoration: const InputDecoration(border: InputBorder.none),
          initialValue: controller.supportsDualPaths.value,
          onChanged: (val) => controller.supportsDualPaths.value = val ?? false,
          activeColor: Theme.of(context).primaryColor,
        ),
      ],
    );
  }

  Widget _buildContactSection() {
    return _SectionCard(
      title: 'Contact Information',
      icon: Remix.contacts_book_fill,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildTextField(
                name: 'email',
                label: AppHelper.translate('email'),
                controller: controller.emailController,
                icon: Remix.mail_line,
                isRequired: true,
                validator: FormBuilderValidators.email(),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildTextField(
                name: 'phone',
                label: AppHelper.translate('phone'),
                controller: controller.phoneController,
                icon: Remix.phone_line,
                isRequired: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildTextField(
          name: 'address',
          label: AppHelper.translate('address'),
          controller: controller.addressController,
          icon: Remix.map_pin_line,
          isRequired: true,
          maxLines: 2,
        ),
      ],
    );
  }

  Widget _buildSocialMediaSection() {
    return _SectionCard(
      title: 'Social Media',
      icon: Remix.share_circle_fill,
      children: [
        _buildTextField(
          name: 'whatsapp_url',
          label: 'WhatsApp URL',
          controller: controller.whatsappUrlController,
          icon: Remix.whatsapp_fill,
          hint: 'https://wa.me/62...',
        ),
        const SizedBox(height: 16),
        _buildTextField(
          name: 'facebook_url',
          label: 'Facebook URL',
          controller: controller.facebookUrlController,
          icon: Remix.facebook_circle_fill,
          hint: 'https://facebook.com/...',
        ),
        const SizedBox(height: 16),
        _buildTextField(
          name: 'instagram_url',
          label: 'Instagram URL',
          controller: controller.instagramUrlController,
          icon: Remix.instagram_fill,
          hint: 'https://instagram.com/...',
        ),
        const SizedBox(height: 16),
        _buildTextField(
          name: 'youtube_url',
          label: 'YouTube URL',
          controller: controller.youtubeUrlController,
          icon: Remix.youtube_fill,
          hint: 'https://youtube.com/...',
        ),
      ],
    );
  }

  Widget _buildAdvancedSection() {
    return _SectionCard(
      title: 'Integrations & Keys',
      icon: Remix.shield_keyhole_fill,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.withOpacity(0.1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Remix.openai_fill, size: 20, color: Theme.of(context).primaryColor),
                  const SizedBox(width: 10),
                  Text(
                    "OpenAI / GPT Integration",
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildGptApiKeyField(context),
            ],
          ),
        ),
      ],
    );
  }

  // --- Helper Widgets ---

  Widget _buildFooterAction() {
    return Align(
      alignment: Alignment.centerRight,
      child: DynamicButton(
        isLoading: controller.isSaving.value,
        onTap: () => controller.save(context: context),

        borderRadius: BorderRadius.circular(12),
        backgroundColor: Theme.of(context).primaryColor,
        hoverColor: Theme.of(context).primaryColor.withOpacity(0.9),
        builder: (_) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Remix.save_line, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text(
              AppHelper.translate('save').toTitleCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String name,
    required String label,
    required TextEditingController controller,
    required IconData icon,
    bool isRequired = false,
    String? hint,
    int maxLines = 1,
    String? Function(String?)? validator,
    bool enabled = true,
  }) {
    return FormBuilderTextField(
      name: name,
      controller: controller,
      maxLines: maxLines,
      enabled: enabled,
      decoration:
          AppDecoration.customInputDecoration(
            context,
            labelText: isRequired ? '$label*' : label,
            hintText: hint ?? label,
            prefixIcon: Icon(icon, color: Theme.of(context).iconTheme.color?.withOpacity(0.6), size: 20),
          ).copyWith(
            filled: true,
            fillColor: enabled ? Theme.of(context).cardColor : Theme.of(context).disabledColor.withOpacity(0.05),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          ),
      style: AppDecoration.inputTextStyle(context),
      validator: isRequired
          ? FormBuilderValidators.compose([
              FormBuilderValidators.required(errorText: AppHelper.translate('required')),
              if (validator != null) validator,
            ])
          : validator,
    );
  }

  Widget _buildImageField(TextEditingController urlController, Rx<XFile?> fileImage) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 20,
                    offset: const Offset(0, 5),
                  ),
                ],
                border: Border.all(color: Colors.white, width: 4),
              ),
              child: ImageFieldWidget(
                imageUrl: urlController.text,
                fileImage: fileImage.value,
                width: 140,
                height: 140,
                borderRadius: 140,
                onTap: () => _showImagePicker(context, fileImage),
              ),
            ),
            Positioned(
              bottom: 4,
              right: 4,
              child: InkWell(
                onTap: () => _showImagePicker(context, fileImage),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Remix.camera_fill, color: Colors.white, size: 18),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          AppHelper.translate('logo').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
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
          var getImage = await StorageService.getImage(source: ImageSource.camera, context: context, disableCrop: true);
          if (getImage != null) fileImage.value = getImage;
        },
        galleryTap: () async {
          Navigator.pop(ctx);
          var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context, disableCrop: true);
          if (getImage != null) fileImage.value = getImage;
        },
      ),
      alignment: Alignment.bottomCenter,
    );
  }

  Widget _buildGptApiKeyField(BuildContext context) => Row(
    children: [
      Expanded(
        child: TextField(
          controller: TextEditingController(text: _maskApiKey(controller.gptApiKeyController.text)),
          enabled: false,
          decoration:
              AppDecoration.customInputDecoration(
                context,
                hintText: 'Configured',
                prefixIcon: const Icon(Remix.key_2_line, size: 18),
              ).copyWith(
                filled: true,
                fillColor: Colors.grey.withOpacity(0.05),
              ),
          style: const TextStyle(fontFamily: 'monospace', letterSpacing: 1.5),
        ),
      ),
      const SizedBox(width: 12),
      TextButton(
        onPressed: () => _showApiKeyDialog(context),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
          foregroundColor: Theme.of(context).primaryColor,
        ),
        child: Text(AppHelper.translate('update').toTitleCase()),
      ),
    ],
  );

  String _maskApiKey(String key) {
    if (key.isEmpty) return 'Not Configured';
    if (key.length <= 8) return '****';
    return '${key.substring(0, 4)}••••••••••••${key.substring(key.length - 4)}';
  }

  void _showApiKeyDialog(BuildContext context) {
    final TextEditingController dialogController = TextEditingController(text: controller.gptApiKeyController.text);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppHelper.translate('update_gpt_api_key').toTitleCase()),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Enter your OpenAI API Secret Key starting with 'sk-'."),
              const SizedBox(height: 16),
              TextField(
                controller: dialogController,
                obscureText: true,
                decoration: AppDecoration.customInputDecoration(context, hintText: 'sk-................'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppHelper.translate('cancel').toTitleCase(), style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              controller.gptApiKeyController.text = dialogController.text;
              Navigator.pop(context);
              setState(() {});
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).primaryColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(AppHelper.translate('save').toTitleCase(), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

/// A custom professional card container with soft shadows
class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _SectionCard({required this.title, required this.icon, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: Theme.of(context).primaryColor, size: 22),
                ),
                const SizedBox(width: 16),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: Theme.of(context).dividerColor),
          // Body
          Padding(
            padding: const EdgeInsets.all(24),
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
