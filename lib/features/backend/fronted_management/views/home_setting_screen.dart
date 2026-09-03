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
import 'package:material_ui/material_ui.dart' as mui;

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
      mobileBuilder: (context, constraints) => _buildMobileLayout(),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(),
    );
  }

  // --- MOBILE LAYOUT ---
  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate('home_setting').toTitleCase(),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(kSpacing),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            form(),
            const SafeArea(top: false, child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate('home_setting').toTitleCase(),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 24, offset: const Offset(0, -4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('home_setting_overview').toTitleCase(),
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppHelper.translate('manage_home_page_content').toSentenceCase(),
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      physics: const BouncingScrollPhysics(),
                      child: form(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
            child: _buildImageField(
              'banner_image',
              controller.bannerImageController,
              controller.bannerImage,
              12,
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 1,
            child: FormBuilderTextField(
              name: 'banner_title',
              controller: controller.titleController,
              decoration: AppDecoration.muiCustomInputDecoration(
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
              decoration: AppDecoration.muiCustomInputDecoration(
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
              decoration: AppDecoration.muiCustomInputDecoration(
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
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppHelper.translate('section_${sectionIndex + 1}').toTitleCase(),
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        if (controller.sections.isNotEmpty)
                          DynamicButton(
                            onTap: () => controller.deleteSection(sectionIndex),
                            builder: (isHovered) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Remix.delete_bin_line, color: Colors.white, size: 16),
                                const SizedBox(width: 6),
                                Text(
                                  AppHelper.translate('delete_section').toTitleCase(),
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                            backgroundColor: Colors.redAccent,
                            hoverColor: Colors.redAccent.withOpacity(0.8),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            borderRadius: BorderRadius.circular(12),
                          ),
                      ],
                    ),
                    const SizedBox(height: kSpacing * 2),
                    FormBuilderDropdown(
                      name: 'section_type_$sectionIndex',
                      initialValue: controller.sectionTypeControllers[sectionIndex].text,
                      decoration: AppDecoration.muiCustomInputDecoration(
                        context,
                        labelText: '${AppHelper.translate('section_type').toTitleCase()}*',
                        hintText: AppHelper.translate('section_type').toTitleCase(),
                      ),
                      items: ['flyer', 'carousel_card']
                          .map(
                            (type) => mui.DropdownMenuItem(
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
                      decoration: AppDecoration.muiCustomInputDecoration(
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
                      decoration: AppDecoration.muiCustomInputDecoration(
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
                        decoration: AppDecoration.muiCustomInputDecoration(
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
                      decoration: AppDecoration.muiCustomInputDecoration(
                        context,
                        labelText: AppHelper.translate('section_background_color').toTitleCase(),
                        hintText: '#FFFFFF',
                      ),
                      style: AppDecoration.inputTextStyle(context),
                    ),
                    const SizedBox(height: kSpacing * 2),
                    FormBuilderTextField(
                      name: 'section_stroke_color_$sectionIndex',
                      controller: controller.sectionStrokeColorControllers[sectionIndex],
                      decoration: AppDecoration.muiCustomInputDecoration(
                        context,
                        labelText: AppHelper.translate('section_stroke_color').toTitleCase(),
                        hintText: '#000000',
                      ),
                      style: AppDecoration.inputTextStyle(context),
                    ),
                    const SizedBox(height: kSpacing * 2),
                    FormBuilderTextField(
                      name: 'section_stroke_width_$sectionIndex',
                      controller: controller.sectionStrokeWidthControllers[sectionIndex],
                      decoration: AppDecoration.muiCustomInputDecoration(
                        context,
                        labelText: AppHelper.translate('section_stroke_width').toTitleCase(),
                        hintText: '1.0',
                      ),
                      style: AppDecoration.inputTextStyle(context),
                    ),
                    const SizedBox(height: kSpacing * 3),

                    // BLOCKS
                    ...section.blocks?.asMap().entries.map((blockEntry) {
                          final blockIndex = blockEntry.key;
                          return Container(
                            margin: const EdgeInsets.only(bottom: kSpacing * 2),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      AppHelper.translate('block_${blockIndex + 1}').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                                    ),
                                    if (section.blocks!.isNotEmpty)
                                      DynamicButton(
                                        onTap: () => controller.deleteBlock(sectionIndex, blockIndex),
                                        builder: (isHovered) => Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Remix.delete_bin_line, color: Colors.white, size: 14),
                                            const SizedBox(width: 4),
                                            Text(
                                              AppHelper.translate('delete_block').toTitleCase(),
                                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                        backgroundColor: Colors.redAccent,
                                        hoverColor: Colors.redAccent.withOpacity(0.8),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: kSpacing),
                                FormBuilderTextField(
                                  name: 'block_title_${sectionIndex}_$blockIndex',
                                  controller: controller.blockTitleControllers[sectionIndex][blockIndex],
                                  decoration: AppDecoration.muiCustomInputDecoration(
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
                                  decoration: AppDecoration.muiCustomInputDecoration(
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
                                  section.sectionType == 'horizontal_carouser' ? 12 : 8,
                                ),
                                const SizedBox(height: kSpacing * 2),
                                FormBuilderDropdown(
                                  name: 'block_image_shape_${sectionIndex}_$blockIndex',
                                  initialValue: controller.blockImageShapeControllers[sectionIndex][blockIndex].text,
                                  decoration: AppDecoration.muiCustomInputDecoration(
                                    context,
                                    labelText: AppHelper.translate('block_image_shape').toTitleCase(),
                                    hintText: AppHelper.translate('block_image_shape').toTitleCase(),
                                  ),
                                  items: ImageShape.values
                                      .map(
                                        (shape) => mui.DropdownMenuItem(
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
                                  decoration: AppDecoration.muiCustomInputDecoration(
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
                                  decoration: AppDecoration.muiCustomInputDecoration(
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
                              ],
                            ),
                          );
                        }).toList() ??
                        [],
                    DynamicButton(
                      onTap: () => controller.addBlock(sectionIndex),
                      builder: (isHovered) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Remix.add_line, color: Colors.white, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            AppHelper.translate('add_block').toTitleCase(),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: Theme.of(context).primaryColor.withOpacity(0.8),
                      hoverColor: Theme.of(context).primaryColor,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ],
                ),
              ),
            );
          }),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: DynamicButton(
              onTap: controller.addSection,
              builder: (isHovered) => Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Remix.add_box_line, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate('add_section').toTitleCase(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              backgroundColor: Theme.of(context).primaryColor,
              hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                '* ${AppHelper.translate('is_required')}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  fontStyle: FontStyle.italic,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: Align(
              alignment: Alignment.centerRight,
              child: DynamicButton(
                isLoading: controller.isSaving.value,
                onTap: () => controller.save(context: context),
                builder: (isHovered) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Remix.save_line, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(
                      AppHelper.translate('save').toTitleCase(),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                backgroundColor: Theme.of(context).primaryColor,
                hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                borderRadius: BorderRadius.circular(12),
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
      width: 120,
      height: 120,
      borderRadius: borderRadius ?? 12,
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
