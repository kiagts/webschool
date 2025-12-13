import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/fronted/feature_block_model.dart';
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

class _HomeSettingScreenState extends State<HomeSettingScreen> {
  late HomePageSettingController controller;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          form(),
          SafeArea(top: false, child: SizedBox()),
        ],
      ),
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
              ),
              style: AppDecoration.inputTextStyle(context),
              maxLines: 3,
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
          ),
          ...controller.sections.asMap().entries.map((entry) {
            final sectionIndex = entry.key;
            final section = entry.value;
            return StaggeredGridTile.fit(
              crossAxisCellCount: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppHelper.translate('section_${sectionIndex + 1}').toTitleCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (controller.sections.length > 0)
                        DynamicButton(
                          onTap: () => controller.deleteSection(sectionIndex),
                          builder: (isHovered) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Remix.delete_bin_line, color: Colors.white, size: 16),
                              SizedBox(width: 5),
                              Text(
                                AppHelper.translate('delete_section').toTitleCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          backgroundColor: Colors.red,
                          hoverColor: Colors.red.withOpacity(0.8),
                          padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 12),
                          borderRadius: BorderRadius.circular(5),
                        ),
                    ],
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderDropdown(
                    name: 'section_type_$sectionIndex',
                    initialValue: controller.sectionTypeControllers[sectionIndex].text,
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: '${AppHelper.translate('section_type').toTitleCase()}*',
                      hintText: AppHelper.translate('section_type').toTitleCase(),
                    ),
                    items: ['flyer', 'carousel_card']
                        .map(
                          (type) => DropdownMenuItem(
                            value: type,
                            child: Text(AppHelper.translate(type).toTitleCase()),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      controller.sectionTypeControllers[sectionIndex].text = value ?? 'flyer';
                      controller.sections[sectionIndex].sectionType = value;
                      controller.sections.refresh();
                    },
                    style: AppDecoration.inputTextStyle(context),
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'section_title_$sectionIndex',
                    controller: controller.sectionTitleControllers[sectionIndex],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: '${AppHelper.translate('section_title').toTitleCase()}*',
                      hintText: AppHelper.translate('section_title').toTitleCase(),
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'section_subtitle_$sectionIndex',
                    controller: controller.sectionSubtitleControllers[sectionIndex],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: '${AppHelper.translate('section_subtitle').toTitleCase()}*',
                      hintText: AppHelper.translate('section_subtitle').toTitleCase(),
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  ),
                  if (section.sectionType == 'flyer') const SizedBox(height: kSpacing * 2),
                  if (section.sectionType == 'flyer')
                    FormBuilderTextField(
                      name: 'section_description_$sectionIndex',
                      controller: controller.sectionDescriptionControllers[sectionIndex],
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: AppHelper.translate('section_description').toTitleCase(),
                        hintText: AppHelper.translate('section_description').toTitleCase(),
                      ),
                      style: AppDecoration.inputTextStyle(context),
                      maxLines: 3,
                    ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'section_background_color_$sectionIndex',
                    controller: controller.sectionBackgroundColorControllers[sectionIndex],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: AppHelper.translate('section_background_color').toTitleCase(),
                      hintText: '#FFFFFF',
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    // validator: FormBuilderValidators.match(
                    //   RegExp(r'^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{8})$'),
                    //   errorText: AppHelper.translate('invalid_color_format'),
                    // ),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'section_stroke_color_$sectionIndex',
                    controller: controller.sectionStrokeColorControllers[sectionIndex],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: AppHelper.translate('section_stroke_color').toTitleCase(),
                      hintText: '#000000',
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    // validator: FormBuilderValidators.match(
                    //   RegExp(r'^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{8})$'),
                    //   errorText: AppHelper.translate('invalid_color_format'),
                    // ),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  FormBuilderTextField(
                    name: 'section_stroke_width_$sectionIndex',
                    controller: controller.sectionStrokeWidthControllers[sectionIndex],
                    decoration: AppDecoration.customInputDecoration(
                      context,
                      labelText: AppHelper.translate('section_stroke_width').toTitleCase(),
                      hintText: '1.0',
                    ),
                    style: AppDecoration.inputTextStyle(context),
                    // validator: FormBuilderValidators.numeric(
                    //   errorText: AppHelper.translate('invalid_number_format'),
                    // ),
                  ),
                  const SizedBox(height: kSpacing * 2),
                  ...section.blocks?.asMap().entries.map((blockEntry) {
                        final blockIndex = blockEntry.key;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  AppHelper.translate('block_${blockIndex + 1}').toTitleCase(),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                if (section.blocks!.length > 0)
                                  DynamicButton(
                                    onTap: () => controller.deleteBlock(sectionIndex, blockIndex),
                                    builder: (isHovered) => Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Remix.delete_bin_line, color: Colors.white, size: 16),
                                        SizedBox(width: 5),
                                        Text(
                                          AppHelper.translate('delete_block').toTitleCase(),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                    backgroundColor: Colors.red,
                                    hoverColor: Colors.red.withOpacity(0.8),
                                    padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 12),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                              ],
                            ),
                            const SizedBox(height: kSpacing),
                            FormBuilderTextField(
                              name: 'block_title_${sectionIndex}_$blockIndex',
                              controller: controller.blockTitleControllers[sectionIndex][blockIndex],
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: '${AppHelper.translate('block_title').toTitleCase()}*',
                                hintText: AppHelper.translate('block_title').toTitleCase(),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                            ),
                            const SizedBox(height: kSpacing * 2),
                            FormBuilderTextField(
                              name: 'block_description_${sectionIndex}_$blockIndex',
                              controller: controller.blockDescriptionControllers[sectionIndex][blockIndex],
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: '${AppHelper.translate('block_description').toTitleCase()}*',
                                hintText: AppHelper.translate('block_description').toTitleCase(),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              maxLines: section.sectionType == 'flyer' ? 3 : 2,
                              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                            ),
                            const SizedBox(height: kSpacing * 2),
                            _buildImageField(
                              'block_image_${sectionIndex}_$blockIndex',
                              controller.blockImageControllers[sectionIndex][blockIndex],
                              controller.blockImages[sectionIndex][blockIndex],
                              section.sectionType == 'horizontal_carouser' ? 10 : 5,
                            ),
                            const SizedBox(height: kSpacing * 2),
                            FormBuilderDropdown(
                              name: 'block_image_shape_${sectionIndex}_$blockIndex',
                              initialValue: controller.blockImageShapeControllers[sectionIndex][blockIndex].text,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: AppHelper.translate('block_image_shape').toTitleCase(),
                                hintText: AppHelper.translate('block_image_shape').toTitleCase(),
                              ),
                              items: ImageShape.values
                                  .map(
                                    (shape) => DropdownMenuItem(
                                      value: BlockItem.imageShapeString(shape),
                                      child: Text(shape.toString().split('.').last.toTitleCase()),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) => controller.blockImageShapeControllers[sectionIndex][blockIndex].text = value ?? BlockItem.imageShapeString(ImageShape.none)!,
                              style: AppDecoration.inputTextStyle(context),
                            ),
                            const SizedBox(height: kSpacing * 2),
                            FormBuilderTextField(
                              name: 'block_image_stroke_width_${sectionIndex}_$blockIndex',
                              controller: controller.blockImageStrokeWidthControllers[sectionIndex][blockIndex],
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: AppHelper.translate('block_image_stroke_width').toTitleCase(),
                                hintText: '1.0',
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              validator: FormBuilderValidators.numeric(
                                errorText: AppHelper.translate('invalid_number_format'),
                              ),
                            ),
                            const SizedBox(height: kSpacing * 2),
                            FormBuilderTextField(
                              name: 'block_image_stroke_color_${sectionIndex}_$blockIndex',
                              controller: controller.blockImageStrokeColorControllers[sectionIndex][blockIndex],
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: AppHelper.translate('block_image_stroke_color').toTitleCase(),
                                hintText: '#000000',
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              validator: FormBuilderValidators.match(
                                RegExp(r'^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{8})$'),
                                errorText: AppHelper.translate('invalid_color_format'),
                              ),
                            ),
                            const SizedBox(height: kSpacing * 2),
                          ],
                        );
                      }).toList() ??
                      [],
                  DynamicButton(
                    onTap: () => controller.addBlock(sectionIndex),
                    builder: (isHovered) => Text(
                      AppHelper.translate('add_block').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    backgroundColor: Colors.blue,
                    hoverColor: Colors.blue.withOpacity(0.8),
                    padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  const SizedBox(height: kSpacing * 2),
                ],
              ),
            );
          }),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: DynamicButton(
              onTap: controller.addSection,
              builder: (isHovered) => Text(
                AppHelper.translate('add_section').toTitleCase(),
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
