import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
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
import 'package:skulhub/constans/app_constants.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<GeneralSettingController>();
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) {
        return mobileBuilder();
      },
      desktopBuilder: (context, constraints) {
        return desktopBuilder();
      },
    );
  }

  Widget mobileBuilder() {
    return Obx(
      () => controller.firstLoading.value
          ? LoadingAnimationWidget()
          : SingleChildScrollView(
              padding: EdgeInsets.all(kSpacing),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  form(),
                  SafeArea(top: false, child: SizedBox()),
                ],
              ),
            ),
    );
  }

  Widget desktopBuilder() {
    return Obx(
      () => controller.firstLoading.value
          ? LoadingAnimationWidget()
          : SingleChildScrollView(
              padding: EdgeInsets.all(kSpacing * 2),
              child: form(),
            ),
    );
  }

  Widget form() => Obx(
    () => FormBuilder(
      key: controller.formKey,
      child: StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
        crossAxisSpacing: kSpacing * 2,
        mainAxisSpacing: kSpacing * 2,
        children: [
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: Padding(
              padding: const EdgeInsets.only(top: kSpacing, bottom: kSpacing * 2),
              child: _buildImageField(
                'logo',
                controller.logoController,
                controller.logoImage,
                AppHelper.translate('logo').toTitleCase(),
                false,
              ),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'name',
              controller: controller.nameController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('school_name').toTitleCase()}*',
                hintText: AppHelper.translate('school_name').toTitleCase(),
                prefixIcon: Icon(Remix.school_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'email',
              controller: controller.emailController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('email').toTitleCase()}*',
                hintText: AppHelper.translate('email').toTitleCase(),
                prefixIcon: Icon(Remix.mail_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              validator: FormBuilderValidators.compose([
                FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                FormBuilderValidators.email(errorText: AppHelper.translate('invalid_email')),
              ]),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'phone',
              controller: controller.phoneController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('phone').toTitleCase()}*',
                hintText: AppHelper.translate('phone').toTitleCase(),
                prefixIcon: Icon(Remix.phone_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'address',
              controller: controller.addressController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('address').toTitleCase()}*',
                hintText: AppHelper.translate('address').toTitleCase(),
                prefixIcon: Icon(Remix.map_pin_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: FormBuilderTextField(
              name: 'description',
              controller: controller.descriptionController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: AppHelper.translate('description').toTitleCase(),
                hintText: AppHelper.translate('description').toTitleCase(),
                prefixIcon: Icon(Remix.file_text_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              maxLines: 3,
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: FormBuilderDropdown<String>(
              name: 'running_year',
              style: AppDecoration.inputTextStyle(context),
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('running_year').toTitleCase()}*',
                hintText: AppHelper.translate('running_year').toTitleCase(),
              ),
              items: controller.runningYears.map((year) {
                return DropdownMenuItem<String>(
                  value: year,
                  child: Text(year),
                );
              }).toList(),
              initialValue: controller.selectedRunningYear.value,
              onChanged: (value) {
                controller.selectedRunningYear.value = value;
              },
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderDropdown<String>(
              name: 'type',
              style: AppDecoration.inputTextStyle(context),
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('institution_type').toTitleCase()}*',
                hintText: AppHelper.translate('institution_type').toTitleCase(),
                prefixIcon: Icon(Remix.building_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              items: ['school', 'university'].map((type) {
                return DropdownMenuItem<String>(
                  value: type,
                  child: Text(AppHelper.translate(type).toTitleCase()),
                );
              }).toList(),
              initialValue: controller.selectedType.value,
              onChanged: (value) {
                controller.selectedType.value = value;
              },
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderCheckbox(
              name: 'supports_dual_paths',
              title: Text(
                AppHelper.translate('supports_dual_paths').toTitleCase(),
                style: AppDecoration.inputTextStyle(context),
              ),
              initialValue: controller.supportsDualPaths.value,
              onChanged: (value) {
                controller.supportsDualPaths.value = value ?? false;
              },
            ),
          ),
          // New Social Media URL Fields
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'whatsapp_url',
              controller: controller.whatsappUrlController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: AppHelper.translate('whatsapp_url').toTitleCase(),
                hintText: 'https://wa.me/1234567890',
                prefixIcon: Icon(Remix.whatsapp_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              // validator: FormBuilderValidators.url(
              //   errorText: AppHelper.translate('invalid_url'),
              //   protocols: ['https'],
              //   requireProtocol: true,
              // ),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'facebook_url',
              controller: controller.facebookUrlController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: AppHelper.translate('facebook_url').toTitleCase(),
                hintText: 'https://www.facebook.com/yourpage',
                prefixIcon: Icon(Remix.facebook_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              // validator: FormBuilderValidators.url(
              //   errorText: AppHelper.translate('invalid_url'),
              //   protocols: ['https'],
              //   requireProtocol: true,
              // ),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'instagram_url',
              controller: controller.instagramUrlController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: AppHelper.translate('instagram_url').toTitleCase(),
                hintText: 'https://www.instagram.com/yourprofile',
                prefixIcon: Icon(Remix.instagram_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              // validator: FormBuilderValidators.url(
              //   errorText: AppHelper.translate('invalid_url'),
              //   protocols: ['https'],
              //   requireProtocol: true,
              // ),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'youtube_url',
              controller: controller.youtubeUrlController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: AppHelper.translate('youtube_url').toTitleCase(),
                hintText: 'https://www.youtube.com/yourchannel',
                prefixIcon: Icon(Remix.youtube_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              // validator: FormBuilderValidators.url(
              //   errorText: AppHelper.translate('invalid_url'),
              //   protocols: ['https'],
              //   requireProtocol: true,
              // ),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                '* ${AppHelper.translate('is_required')}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: Align(
              alignment: Alignment.topRight,
              child: DynamicButton(
                isLoading: controller.isSaving.value,
                onTap: () => controller.save(context: context),
                builder: (isHovered) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Remix.save_line, color: Colors.white),
                    SizedBox(width: 5),
                    Text(
                      AppHelper.translate('save').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                backgroundColor: Theme.of(context).primaryColor,
                hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildImageField(String name, TextEditingController urlController, Rx<XFile?> fileImage, String label, bool textLogo) => Column(
    children: [
      ImageFieldWidget(
        imageUrl: urlController.text,
        fileImage: fileImage.value,
        width: textLogo ? 300 : 100,
        height: 100,
        borderRadius: 300,
        onTap: () => AppModal.show(
          context: context,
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
        ),
      ),
    ],
  );

  Widget _buildGptApiKeyField(BuildContext context) => Row(
    children: [
      Expanded(
        child: FormBuilderTextField(
          name: 'gpt_api_key',
          controller: TextEditingController(text: _maskApiKey(controller.gptApiKeyController.text)),
          enabled: false,
          decoration: AppDecoration.customInputDecoration(
            context,
            labelText: AppHelper.translate('gpt_api_key').toTitleCase(),
            hintText: AppHelper.translate('gpt_api_key').toTitleCase(),
          ),
          style: AppDecoration.inputTextStyle(context),
        ),
      ),
      SizedBox(width: kSpacing),
      DynamicButton(
        onTap: () => _showApiKeyDialog(context),
        builder: (isHovered) => Text(
          AppHelper.translate('update').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: Theme.of(context).primaryColor,
        hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
        padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
        borderRadius: BorderRadius.circular(5),
      ),
    ],
  );

  String _maskApiKey(String key) {
    if (key.isEmpty) return '';
    if (key.length <= 8) return '****';
    return '${key.substring(0, 4)}****${key.substring(key.length - 4)}';
  }

  void _showApiKeyDialog(BuildContext context) {
    final TextEditingController dialogController = TextEditingController(text: controller.gptApiKeyController.text);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppHelper.translate('update_gpt_api_key').toTitleCase()),
        content: SizedBox(
          width: 500,
          child: TextField(
            controller: dialogController,
            obscureText: true,
            decoration: InputDecoration(
              hintText: AppHelper.translate('enter_gpt_api_key').toTitleCase(),
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppHelper.translate('cancel').toTitleCase()),
          ),
          TextButton(
            onPressed: () {
              controller.gptApiKeyController.text = dialogController.text;
              Navigator.pop(context);
              setState(() {});
            },
            child: Text(AppHelper.translate('save').toTitleCase()),
          ),
        ],
      ),
    );
  }
}
