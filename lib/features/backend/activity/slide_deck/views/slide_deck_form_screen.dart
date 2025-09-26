import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/models/learning_unit.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';
import '../controllers/slide_deck_form_controller.dart';

class SlideDeckFormScreen extends StatefulWidget {
  final String studyProgramId;
  final Activity? activity;

  const SlideDeckFormScreen({super.key, required this.studyProgramId, this.activity});

  @override
  State<SlideDeckFormScreen> createState() => _SlideDeckFormScreenState();
}

class _SlideDeckFormScreenState extends State<SlideDeckFormScreen> {
  late SlideDeckFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      SlideDeckFormController(
        studyProgramId: widget.studyProgramId,
        activity: widget.activity,
        context: context,
      ),
      tag: 'form_${widget.activity?.id ?? widget.studyProgramId}',
    );
  }

  @override
  void dispose() {
    Get.delete<SlideDeckFormController>(tag: 'form_${widget.activity?.id ?? widget.studyProgramId}');
    super.dispose();
  }

  Widget _buildModuleField() => DropdownSearchFieldWidget<Module>(
    labelText: '${AppHelper.translate('module').toTitleCase()}*',
    hintText: AppHelper.translate('select_module').toSentenceCase(),
    selectedValue: controller.selectedModule.value,
    asyncItems: (filter) async => controller.modules,
    itemAsString: (item) => item.title ?? 'Unknown Module',
    dropdownBuilder: (context, selectedItem) => Text(
      selectedItem?.title ?? AppHelper.translate('select_module').toSentenceCase(),
      style: AppDecoration.inputTextStyle(context),
    ),
    onChanged: (item) async {
      controller.selectedModule.value = item;
      await controller.loadLearningUnits(isUserTriggered: true);
    },
    compareFn: (i, s) => i.id == s.id,
  );

  Widget _buildLearningUnitField() => DropdownSearchFieldWidget<LearningUnit>(
    labelText: '${AppHelper.translate('learning_unit').toTitleCase()}*',
    hintText: AppHelper.translate('select_learning_unit').toSentenceCase(),
    selectedValue: controller.selectedLearningUnit.value,
    asyncItems: (filter) async => controller.learningUnits,
    itemAsString: (item) => item.title ?? 'Unknown Unit',
    dropdownBuilder: (context, selectedItem) => Text(
      selectedItem?.title ?? AppHelper.translate('select_learning_unit').toSentenceCase(),
      style: AppDecoration.inputTextStyle(context),
    ),
    onChanged: (item) async {
      controller.selectedLearningUnit.value = item;
      await controller.loadClasses();
    },
    compareFn: (i, s) => i.id == s.id,
  );

  Widget _buildClassSubFormField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('assigned_classes').toSentenceCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      Obx(
        () => SizedBox(
          height: 40,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: controller.classLoading.value
                ? _buildShimmerPlaceholder(context)
                : controller.classes.isEmpty
                ? Text(
                    AppHelper.translate('no_classes_associated').toSentenceCase(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                    ),
                  )
                : Row(
                    children: controller.classes.map((c) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          showCheckmark: false,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(kBorderRadius),
                            side: BorderSide(
                              color: controller.selectedClassIds.contains(c.id) ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                            ),
                          ),
                          label: Text(
                            c.name ?? 'Unknown Class',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: controller.selectedClassIds.contains(c.id) ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                          selected: controller.selectedClassIds.contains(c.id),
                          onSelected: (selected) {
                            if (selected) {
                              controller.selectedClassIds.add(c.id ?? '');
                              controller.setClassSchedule(c.id ?? '', startTime: Timestamp.now(), endTime: Timestamp.now());
                            } else {
                              controller.selectedClassIds.remove(c.id);
                              controller.classSchedules.remove(c.id);
                            }
                          },
                          selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                          backgroundColor: Theme.of(context).cardColor,
                        ),
                      );
                    }).toList(),
                  ),
          ),
        ),
      ),
    ],
  );

  Widget _buildShimmerPlaceholder(BuildContext context) => Shimmer.fromColors(
    baseColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
    highlightColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
    child: Row(
      children: List.generate(
        3,
        (index) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Container(
            width: 100,
            height: 32,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(kBorderRadius),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildTopicField() => FormBuilderTextField(
    name: 'topic',
    controller: controller.topicController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: '${AppHelper.translate('topic').toTitleCase()}*',
      hintText: AppHelper.translate('enter_slide_deck_topic').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    maxLines: 3,
    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
  );

  Widget _buildInstructionsField() => FormBuilderTextField(
    name: 'instructions',
    controller: controller.instructionsController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: AppHelper.translate('additional_instructions').toTitleCase(),
      hintText: AppHelper.translate('enter_additional_instructions').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    maxLines: 3,
  );

  Widget _buildSlideCountField() => FormBuilderDropdown<String>(
    name: 'slide_count',
    initialValue: controller.slideCountRange.value,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: '${AppHelper.translate('number_of_slides').toTitleCase()}*',
      hintText: AppHelper.translate('select_number_of_slides').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    items: controller.slideCountRanges.map((range) {
      return DropdownMenuItem<String>(
        value: range,
        child: Text(range),
      );
    }).toList(),
    onChanged: controller.setSlideCountRange,
    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
  );

  Widget _buildLanguageField() => FormBuilderDropdown<String>(
    name: 'language',
    initialValue: controller.outputLanguage.value,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: '${AppHelper.translate('language').toTitleCase()}*',
      hintText: AppHelper.translate('select_language').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    items: controller.languages.map((lang) {
      return DropdownMenuItem<String>(
        value: lang['code'],
        child: Text(lang['name']!),
      );
    }).toList(),
    onChanged: controller.setOutputLanguage,
    validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
  );

  Widget _buildThemeField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '${AppHelper.translate('theme').toTitleCase()}*',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      Obx(
        () => controller.isThemesLoading.value
            ? _buildShimmerPlaceholder(context)
            : controller.themes.isEmpty
            ? Text(
                AppHelper.translate('no_themes_available').toSentenceCase(),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                ),
              )
            : SizedBox(
                height: 40,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: controller.themes.map((theme) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          showCheckmark: false,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(kBorderRadius),
                            side: BorderSide(
                              color: controller.selectedTheme.value == theme.id ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                            ),
                          ),
                          label: Text(
                            theme.name,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: controller.selectedTheme.value == theme.id ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                          selected: controller.selectedTheme.value == theme.id,
                          onSelected: (selected) {
                            if (selected) {
                              controller.selectedTheme.value = theme.id;
                            }
                          },
                          selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                          backgroundColor: Theme.of(context).cardColor,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
      ),
    ],
  );

  Widget _buildSlidesField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '${AppHelper.translate('slides').toTitleCase()}*',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          DynamicButton(
            onTap: controller.addSlide,
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.add_line, color: Colors.white, size: 16),
                SizedBox(width: 5),
                Text(
                  AppHelper.translate('add_slide').toTitleCase(),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            backgroundColor: Theme.of(context).primaryColor,
            hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            borderRadius: BorderRadius.circular(5),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Obx(
        () => ListView.builder(
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          itemCount: controller.slides.length,
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${AppHelper.translate('slide').toTitleCase()} ${index + 1}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Remix.delete_bin_line, color: Theme.of(context).colorScheme.error),
                      onPressed: () => controller.removeSlide(index),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FormBuilderTextField(
                  name: 'slide_title_$index',
                  controller: controller.slideTitleControllers[index],
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    labelText: '${AppHelper.translate('slide_title').toTitleCase()}*',
                    hintText: AppHelper.translate('enter_slide_title').toSentenceCase(),
                  ),
                  style: AppDecoration.inputTextStyle(context),
                  validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  onChanged: (value) => controller.updateSlide(index, title: value),
                ),
                const SizedBox(height: 8),
                FormBuilderTextField(
                  name: 'slide_description_$index',
                  controller: controller.slideDescriptionControllers[index],
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    labelText: AppHelper.translate('description').toTitleCase(),
                    hintText: AppHelper.translate('enter_slide_description').toSentenceCase(),
                  ),
                  style: AppDecoration.inputTextStyle(context),
                  maxLines: 4,
                  onChanged: (value) => controller.updateSlide(index, description: value),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(widget.activity == null ? 'add_slide_deck' : 'edit_slide_deck').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: controller.firstLoading.value
            ? Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  vertical: kSpacing,
                  horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                ),
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: kSpacing),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(kBorderRadius),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(kSpacing),
                    child: FormBuilder(
                      key: controller.formKey,
                      child: StaggeredGrid.count(
                        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                        crossAxisSpacing: kSpacing,
                        mainAxisSpacing: kSpacing * 2,
                        children: [
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 2,
                            child: FormBuilderTextField(
                              name: 'title',
                              controller: controller.titleController,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: '${AppHelper.translate('title').toTitleCase()}*',
                                hintText: AppHelper.translate('title').toTitleCase(),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                            ),
                          ),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildTopicField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildInstructionsField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildSlideCountField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildLanguageField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildThemeField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildSlidesField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildModuleField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildLearningUnitField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildClassSubFormField()),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 2,
                            child: Align(
                              alignment: Alignment.topRight,
                              child: DynamicButton(
                                isLoading: controller.isLoading.value,
                                onTap: () => controller.saveData(context),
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
                  ),
                ),
              ),
      ),
    );
  }
}
