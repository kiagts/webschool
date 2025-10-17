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
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/youtube_video_player.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';
import '../controllers/youtube_video_form_controller.dart';

class YoutubeVideoFormScreen extends StatefulWidget {
  final String studyProgramId;
  final Activity? activity;

  const YoutubeVideoFormScreen({super.key, required this.studyProgramId, this.activity});

  @override
  State<YoutubeVideoFormScreen> createState() => _YoutubeVideoFormScreenState();
}

class _YoutubeVideoFormScreenState extends State<YoutubeVideoFormScreen> {
  late YoutubeVideoFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      YoutubeVideoFormController(
        studyProgramId: widget.studyProgramId,
        activity: widget.activity,
        context: context,
      ),
      tag: 'form_${widget.activity?.id ?? widget.studyProgramId}',
    );
  }

  @override
  void dispose() {
    Get.delete<YoutubeVideoFormController>(tag: 'form_${widget.activity?.id ?? widget.studyProgramId}');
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

  Widget _buildVideoUrlField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '${AppHelper.translate('youtube_url').toTitleCase()}*',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      Obx(
        () => Row(
          children: [
            Expanded(
              child: FormBuilderTextField(
                name: 'videoUrl',
                controller: controller.videoUrlController,
                decoration: AppDecoration.customInputDecoration(
                  context,
                  labelText: AppHelper.translate('youtube_url').toTitleCase(),
                  hintText: AppHelper.translate('enter_youtube_url').toSentenceCase(),
                ),
                style: AppDecoration.inputTextStyle(context),
                validator: FormBuilderValidators.compose([
                  FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  FormBuilderValidators.url(errorText: AppHelper.translate('invalid_url')),
                ]),
              ),
            ),
            const SizedBox(width: 8),
            DynamicButton(
              isLoading: controller.validatingVideo.value,
              onTap: controller.validateVideoUrl,
              builder: (isHovered) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Remix.check_line, color: Colors.white),
                  SizedBox(width: 5),
                  Text(
                    AppHelper.translate('validate').toTitleCase(),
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
          ],
        ),
      ),
      Obx(
        () => controller.isVideoValid.value != null
            ? Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  controller.isVideoValid.value == true ? AppHelper.translate('video_validated').toSentenceCase() + (controller.videoDuration.value != null ? ' (Duration: ${controller.videoDuration.value})' : '') : AppHelper.translate('invalid_youtube_url').toSentenceCase(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: controller.isVideoValid.value == true ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.error,
                  ),
                ),
              )
            : SizedBox.shrink(),
      ),
    ],
  );

  Widget _buildVideoPreview() => Obx(
    () => controller.validVideoUrl.value != null && controller.isVideoValid.value == true
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('video_preview').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: ResponsiveBuilder.isMobile(context) ? double.infinity : 500),
                child: YoutubeVideoPlayerWidget(youtubeUrl: controller.validVideoUrl.value!),
              ),
            ],
          )
        : SizedBox.shrink(),
  );

  Widget _buildLessonNoteField() => FormBuilderTextField(
    name: 'lessonNote',
    controller: controller.lessonNoteController,
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: AppHelper.translate('lesson_note').toTitleCase(),
      hintText: AppHelper.translate('enter_lesson_note').toSentenceCase(),
    ),
    style: AppDecoration.inputTextStyle(context),
    maxLines: 4,
  );

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(widget.activity == null ? 'add_youtube_video' : 'edit_youtube_video').toTitleCase(),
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
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildModuleField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildLearningUnitField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildVideoUrlField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildVideoPreview()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildLessonNoteField()),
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
