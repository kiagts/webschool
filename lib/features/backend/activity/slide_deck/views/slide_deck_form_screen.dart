// (This code remains largely the same as the previous correct version,
// just confirming the Stack structure for the overlay)

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/features/backend/activity/slide_deck/components/slide_deck_preview_component.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart' as la;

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
  ScrollController scrollController = ScrollController();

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

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Stack(
        children: [
          Scaffold(
            appBar: AppBar(
              title: Text(
                AppHelper.translate(widget.activity == null ? 'generated_slide_deck' : 'edit_slide_deck').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
            body: controller.firstLoading.value
                ? LoadingAnimationWidget()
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
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: FormBuilderTextField(
                                  name: 'brief_description',
                                  controller: controller.briefDescriptionController,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: AppHelper.translate('brief_description').toTitleCase(),
                                    hintText: AppHelper.translate('enter_brief_description').toSentenceCase(),
                                  ),
                                  style: AppDecoration.inputTextStyle(context),
                                  maxLines: 3,
                                ),
                              ),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: FormBuilderTextField(
                                  name: 'slide_topic',
                                  controller: controller.topicController,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: '${AppHelper.translate('slide_topic').toTitleCase()}*',
                                    hintText: AppHelper.translate('slide_topic').toTitleCase(),
                                  ),
                                  style: AppDecoration.inputTextStyle(context),
                                  validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                                ),
                              ),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: FormBuilderTextField(
                                  name: 'slide_instruction',
                                  controller: controller.additionalInstructionsController,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: '${AppHelper.translate('additional_instruction').toTitleCase()} (optional)',
                                    hintText: 'ex. Include case studies and visual aids',
                                  ),
                                  style: AppDecoration.inputTextStyle(context),
                                  maxLines: 4,
                                ),
                              ),
                              StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildThemeField()),
                              StaggeredGridTile.fit(crossAxisCellCount: 1, child: _languageOutput()),
                              StaggeredGridTile.fit(crossAxisCellCount: 1, child: _slideCountField()),
                              StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildModuleField()),
                              StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildLearningUnitField()),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: FormBuilderTextField(
                                  name: 'lesson_note',
                                  controller: controller.noteController,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: AppHelper.translate('lesson_note').toTitleCase(),
                                    hintText: AppHelper.translate('note_description_about_the_lesson').toSentenceCase(),
                                  ),
                                  style: AppDecoration.inputTextStyle(context),
                                  maxLines: 4,
                                ),
                              ),

                              StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildClassSubFormField()),
                              if (controller.localActivity.value != null) StaggeredGridTile.fit(crossAxisCellCount: 2, child: SlideDeckPreviewComponent(controller: controller)),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: Align(
                                  alignment: Alignment.topRight,
                                  child: DynamicButton(
                                    isLoading: controller.isLoading.value || controller.isGenerating.value || controller.isSavingSlideDeck.value,
                                    onTap: () => controller.localActivity.value == null ? controller.createSlideDeck(context) : controller.saveSlideDeck(),
                                    builder: (isHovered) => Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(EvaIcons.paperPlaneOutline, color: Colors.white),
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

          if (controller.isGenerating.value)
            Container(
              color: Colors.black.withOpacity(0.5),
              width: double.infinity,
              height: double.infinity,
              child: Center(
                child: Container(
                  width: 300,
                  padding: const EdgeInsets.all(kSpacing * 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(kBorderRadius),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      la.LoadingAnimationWidget.staggeredDotsWave(
                        color: Theme.of(context).primaryColor,
                        size: 40,
                      ),
                      const SizedBox(height: kSpacing * 2),
                      Text(
                        AppHelper.translate('generating_slide_deck').toTitleCase(),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: kSpacing),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: controller.progress.value > 0 && controller.slides.isNotEmpty ? (controller.progress.value / controller.slides.length) : null,
                          minHeight: 8,
                          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                          valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
                        ),
                      ),
                      const SizedBox(height: kSpacing),
                      Text(
                        controller.progress.value == 0 ? "${AppHelper.translate('planning_curriculum').toSentenceCase()}..." : "${AppHelper.translate('creating_slide').toSentenceCase()} ${controller.progress.value}...",
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ... (Helper widgets _buildModuleField, _buildLearningUnitField, etc. remain the same as previous response)

  Widget _buildModuleField() => DropdownSearchFieldWidget<Module>(
    labelText: '${AppHelper.translate('module').toTitleCase()}*',
    hintText: AppHelper.translate('select_module').toSentenceCase(),
    selectedValue: controller.selectedModule.value,
    asyncItems: (filter) async => controller.modules,
    itemAsString: (item) => item.title,
    dropdownBuilder: (context, selectedItem) => Text(
      selectedItem?.title ?? AppHelper.translate('select_module').toSentenceCase(),
      style: AppDecoration.inputTextStyle(context),
    ),
    onChanged: (item) async {
      controller.selectedModule.value = item;
      await controller.loadLearningUnits();
      controller.selectedLearningUnit.value = null;
      controller.classes.clear();
      controller.selectedClassIds.clear();
    },
    compareFn: (i, s) => i.id == s.id,
  );

  Widget _buildLearningUnitField() => DropdownSearchFieldWidget<LearningUnit>(
    labelText: '${AppHelper.translate('learning_unit').toTitleCase()}*',
    hintText: AppHelper.translate('select_learning_unit').toSentenceCase(),
    selectedValue: controller.selectedLearningUnit.value,
    asyncItems: (filter) async => controller.learningUnits,
    itemAsString: (item) => item.title,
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

  Widget _languageOutput() => Obx(
    () => FormBuilderDropdown<String>(
      name: 'output_language',
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('output_language').toTitleCase()}*',
        hintText: AppHelper.translate('output_language').toSentenceCase(),
      ),
      items: controller.languages.map((lang) {
        return DropdownMenuItem<String>(
          value: lang['code'],
          child: Text(lang['name']!),
        );
      }).toList(),
      initialValue: controller.outputLanguage.value,
      onChanged: controller.isGenerating.value ? null : controller.setOutputLanguage,
      validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
    ),
  );

  Widget _slideCountField() => Obx(
    () => FormBuilderDropdown<String>(
      name: 'number_slide',
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('slide_count').toTitleCase()}*',
        hintText: AppHelper.translate('slide_count').toSentenceCase(),
      ),
      items: controller.slideCountRanges.map((range) {
        return DropdownMenuItem<String>(value: range, child: Text(range));
      }).toList(),
      initialValue: controller.slideCountRange.value,
      onChanged: controller.isGenerating.value ? null : controller.setSlideCountRange,
      validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
    ),
  );

  Widget _buildThemeField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      Text(
        AppHelper.translate('theme').toSentenceCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      Obx(
        () => controller.isThemesLoaded.value
            ? controller.themes.isEmpty
                  ? SizedBox(
                      height: ResponsiveBuilder.isDesktop(context) ? 120 : 100,
                      child: Center(child: Text(AppHelper.translate('no_themes_available'))),
                    )
                  : SizedBox(
                      height: ResponsiveBuilder.isDesktop(context) ? 120 : 100,
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        alignment: Alignment.center,
                        children: [
                          ListView.builder(
                            controller: scrollController,
                            scrollDirection: Axis.horizontal,
                            itemCount: controller.themes.length * 2,
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemBuilder: (context, index) {
                              final effectiveIndex = index % controller.themes.length;
                              final theme = controller.themes[effectiveIndex];
                              return MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: controller.isGenerating.value ? null : () => controller.setTheme(theme.id),
                                  child: Obx(
                                    () => AspectRatio(
                                      aspectRatio: 16 / 9,
                                      child: Container(
                                        margin: const EdgeInsets.symmetric(horizontal: 6),
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: controller.selectedTheme.value == theme.id ? Colors.green : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                            width: controller.selectedTheme.value == theme.id ? 2 : 1,
                                          ),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Stack(
                                          children: [
                                            ImageWidget(
                                              imageUrl: theme.image ?? '',
                                              height: double.infinity,
                                              width: double.infinity,
                                              borderRadius: 8,
                                            ),
                                            if (controller.selectedTheme.value == theme.id)
                                              Positioned(
                                                right: 5,
                                                top: 5,
                                                child: Icon(
                                                  Icons.check_circle,
                                                  color: Colors.green,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                                  style: ButtonStyle(
                                    backgroundColor: WidgetStateProperty.all(Theme.of(context).cardColor),
                                    shape: WidgetStateProperty.all(CircleBorder(side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)))),
                                  ),
                                  onPressed: controller.isGenerating.value
                                      ? null
                                      : () {
                                          final currentOffset = scrollController.offset;
                                          final itemWidth = ResponsiveBuilder.isDesktop(context) ? 150.0 : 120.0;
                                          final newOffset = currentOffset - itemWidth - 6;
                                          scrollController.animateTo(
                                            newOffset < 0 ? (controller.themes.length * (itemWidth + 6)) + newOffset : newOffset,
                                            duration: const Duration(milliseconds: 300),
                                            curve: Curves.easeInOut,
                                          );
                                        },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                                  style: ButtonStyle(
                                    backgroundColor: WidgetStateProperty.all(Theme.of(context).cardColor),
                                    shape: WidgetStateProperty.all(CircleBorder(side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)))),
                                  ),
                                  onPressed: controller.isGenerating.value
                                      ? null
                                      : () {
                                          final currentOffset = scrollController.offset;
                                          final itemWidth = ResponsiveBuilder.isDesktop(context) ? 150.0 : 120.0;
                                          final newOffset = currentOffset + itemWidth + 6;
                                          scrollController.animateTo(
                                            newOffset,
                                            duration: const Duration(milliseconds: 300),
                                            curve: Curves.easeInOut,
                                          );
                                        },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
            : SizedBox(
                height: ResponsiveBuilder.isDesktop(context) ? 120 : 100,
                child: Center(
                  child: la.LoadingAnimationWidget.staggeredDotsWave(
                    color: Theme.of(context).primaryColor,
                    size: 30,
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
}
