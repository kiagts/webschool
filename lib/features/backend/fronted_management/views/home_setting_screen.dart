import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/constans/app_constants.dart';

import '../controllers/home_page_setting_controller.dart';

class HomeSettingScreen extends StatefulWidget {
  const HomeSettingScreen({super.key});

  @override
  State<HomeSettingScreen> createState() => _HomeSettingScreenState();
}

class _HomeSettingScreenState extends State<HomeSettingScreen> with AutomaticKeepAliveClientMixin {
  late HomePageSettingController controller;

  @override
  bool get wantKeepAlive => true; // Keep the state alive across tab switches

  @override
  void initState() {
    super.initState();
    controller = Get.put(HomePageSettingController(context: context));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<HomePageSettingController>();
    });

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin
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
    return SingleChildScrollView(
      padding: EdgeInsets.all(kSpacing),
      child: form(),
    );
  }

  Widget desktopBuilder() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(kSpacing * 2),
      child: form(),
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
            child: _buildImageField(
              'banner_image',
              controller.bannerImageController,
              controller.bannerImage,
              5,
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'banner_title',
              controller: controller.titleController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('banner_title').toTitleCase()}*',
                hintText: AppHelper.translate('banner_title').toTitleCase(),
                prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'banner_subtitle',
              controller: controller.subtitleController,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('banner_subtitle').toTitleCase()}*',
                hintText: AppHelper.translate('banner_subtitle').toTitleCase(),
                prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: FormBuilderTextField(
              name: 'banner_subtitle2',
              controller: controller.subtitle2Controller,
              decoration: AppDecoration.customInputDecoration(
                context,
                labelText: '${AppHelper.translate('banner_subtitle2').toTitleCase()}*',
                hintText: AppHelper.translate('banner_subtitle2').toTitleCase(),
                prefixIcon: Icon(Remix.text_direction_l, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              style: AppDecoration.inputTextStyle(context),
              maxLines: 3,
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          ...controller.featureBlocks.asMap().entries.map((entry) {
            final index = entry.key;
            return StaggeredGridTile.fit(
              crossAxisCellCount: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate('feature_block_${index + 1}').toTitleCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'feature_title_$index',
                    controller: controller.featureTitleControllers[index],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: '${AppHelper.translate('feature_title').toTitleCase()}*',
                      hintText: AppHelper.translate('feature_title').toTitleCase(),
                      prefixIcon: Icon(Remix.star_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'feature_description_$index',
                    controller: controller.featureDescriptionControllers[index],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: '${AppHelper.translate('feature_description').toTitleCase()}*',
                      hintText: AppHelper.translate('feature_description').toTitleCase(),
                      prefixIcon: Icon(Remix.file_text_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    maxLines: 3,
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  ),
                  if (index > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: kSpacing * 2),
                      child: _buildImageField(
                        'feature_image_$index',
                        controller.featureImageControllers[index],
                        controller.featureImages[index],
                        5,
                      ),
                    ),
                ],
              ),
            );
          }),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: DynamicButton(
              onTap: controller.addFeatureBlock,
              builder: (isHovered) => Text(
                AppHelper.translate('add_feature_block').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              backgroundColor: Colors.green,
              hoverColor: Colors.green.withOpacity(0.8),
              padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
              borderRadius: BorderRadius.circular(5),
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

  Widget _buildImageField(String label, TextEditingController urlController, Rx<XFile?> fileImage, double? borderRadius) => Center(
    child: ImageFieldWidget(
      imageUrl: urlController.text,
      fileImage: fileImage.value,
      width: 100,
      height: 100,
      borderRadius: borderRadius ?? 5,
      onTap: () => AppModal.show(
        context: context,
        builder: (ctx) => ImagePickerSheet(
          cameraTap: () async {
            var getImage = await StorageService.getImage(source: ImageSource.camera, context: context, disableCrop: true);
            if (getImage != null) fileImage.value = getImage;
            Navigator.pop(ctx);
          },
          galleryTap: () async {
            var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context, disableCrop: true);
            if (getImage != null) fileImage.value = getImage;
            Navigator.pop(ctx);
          },
        ),
        alignment: Alignment.bottomCenter,
      ),
    ),
  );
}
