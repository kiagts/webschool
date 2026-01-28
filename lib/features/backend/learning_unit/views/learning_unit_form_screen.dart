import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';

import '../controllers/learning_unit_form_controller.dart';

class LearningUnitFormScreen extends StatefulWidget {
  final String studyProgramId;
  final String? learningUnitId;

  const LearningUnitFormScreen({super.key, required this.studyProgramId, this.learningUnitId});

  @override
  State<LearningUnitFormScreen> createState() => _LearningUnitFormScreenState();
}

class _LearningUnitFormScreenState extends State<LearningUnitFormScreen> {
  late LearningUnitFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      LearningUnitFormController(studyProgramId: widget.studyProgramId, learningUnitId: widget.learningUnitId),
      tag: 'form_${widget.learningUnitId}',
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('Disposing LearningUnitFormScreen for learningUnitId: ${widget.learningUnitId}');
      Get.delete<LearningUnitFormController>(tag: 'form_${widget.learningUnitId}');
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(widget.learningUnitId == null ? 'add_learning_unit' : 'edit_learning_unit').toTitleCase(),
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
                    child: StaggeredGrid.count(
                      crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                      crossAxisSpacing: kSpacing,
                      mainAxisSpacing: kSpacing * 2,
                      children: [
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 2,
                          child: _buildModuleField(),
                        ),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 2,
                          child: FormBuilderTextField(
                            name: 'title',
                            controller: controller.titleController,
                            decoration: AppDecoration.customInputDecoration(
                              context,
                              labelText: '${AppHelper.translate('title').toTitleCase()}*',
                              hintText: AppHelper.translate('enter_learning_unit_title').toTitleCase(),
                              prefixIcon: Icon(Remix.text, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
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
                              labelText: '${AppHelper.translate('brief_description').toTitleCase()}*',
                              hintText: AppHelper.translate('enter_brief_description').toTitleCase(),
                            ),
                            style: AppDecoration.inputTextStyle(context),
                            maxLines: 3,
                            validator: FormBuilderValidators.compose([
                              FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                              FormBuilderValidators.minWordsCount(5, errorText: AppHelper.translate('minimum_5_words')),
                              FormBuilderValidators.maxWordsCount(100, errorText: AppHelper.translate('maximum_100_words')),
                            ]),
                          ),
                        ),
                        // StaggeredGridTile.fit(
                        //   crossAxisCellCount: 2,
                        //   child: Row(
                        //     children: [
                        //       Expanded(
                        //         child: FormBuilderTextField(
                        //           name: 'lesson_plan_url',
                        //           controller: controller.lessonPlanUrlController,
                        //           decoration: AppDecoration.customInputDecoration(
                        //             context,
                        //             labelText: AppHelper.translate('lesson_plan_url').toTitleCase(),
                        //             hintText: AppHelper.translate('enter_lesson_plan_url').toTitleCase(),
                        //             prefixIcon: Icon(Remix.file_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                        //           ),
                        //           style: AppDecoration.inputTextStyle(context),
                        //         ),
                        //       ),
                        //       SizedBox(width: 8),
                        //       IconButton(
                        //         icon: const Icon(Icons.upload_file),
                        //         onPressed: () async {
                        //           final file = await StorageService.pickFile(allowedType: ['pdf', 'doc', 'docx']);
                        //           if (file != null) {
                        //             controller.lessonPlanFile.value = file;
                        //             controller.lessonPlanUrlController.text = file.name;
                        //           }
                        //         },
                        //       ),
                        //     ],
                        //   ),
                        // ),
                        // StaggeredGridTile.fit(
                        //   crossAxisCellCount: 2,
                        //   child: FormBuilderTextField(
                        //     name: 'lesson_plan_content',
                        //     controller: controller.lessonPlanContentController,
                        //     decoration: AppDecoration.customInputDecoration(
                        //       context,
                        //       labelText: AppHelper.translate('lesson_plan_content').toTitleCase(),
                        //       hintText: AppHelper.translate('enter_lesson_plan_content').toTitleCase(),
                        //     ),
                        //     maxLines: 5,
                        //     style: AppDecoration.inputTextStyle(context),
                        //   ),
                        // ),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 2,
                          child: FormBuilderTextField(
                            name: 'order',
                            controller: controller.orderController,
                            decoration: AppDecoration.customInputDecoration(
                              context,
                              labelText: '${AppHelper.translate('order').toTitleCase()}*',
                              hintText: AppHelper.translate('enter_order').toTitleCase(),
                              prefixIcon: Icon(Remix.number_0, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                            ),
                            keyboardType: TextInputType.number,
                            style: AppDecoration.inputTextStyle(context),
                            validator: FormBuilderValidators.compose([
                              FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                              FormBuilderValidators.numeric(errorText: AppHelper.translate('numeric_required')),
                            ]),
                          ),
                        ),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 2,
                          child: Column(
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
                                    child: controller.isLoading.value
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
                                                    } else {
                                                      controller.selectedClassIds.remove(c.id);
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
                          ),
                        ),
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
                                  Icon(EvaIcons.paperPlaneOutline, color: Colors.white),
                                  SizedBox(width: 5),
                                  Text(
                                    AppHelper.translate(widget.learningUnitId == null ? 'add_learning_unit' : 'update_learning_unit').toTitleCase(),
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
    );
  }

  Widget _buildModuleField() => DropdownSearchFieldWidget<Module>(
    labelText: '${AppHelper.translate('module').toTitleCase()}*',
    hintText: AppHelper.translate('select_module').toSentenceCase(),
    selectedValue: controller.selectedModule.value,
    asyncItems: (filter) async => controller.modules,
    itemAsString: (Module item) => item.title ?? 'Unknown Module',
    dropdownBuilder: (context, selectedItem) => Text(
      selectedItem != null ? selectedItem.title : AppHelper.translate('select_module').toSentenceCase(),
      style: AppDecoration.inputTextStyle(context),
    ),
    onChanged: (module) async {
      controller.selectedModule.value = module;
      await controller.loadClasses();
    },
    compareFn: (i, s) => i.id == s.id,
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
