import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/study_program/controllers/study_program_form_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

class StudyProgramFormScreen extends StatefulWidget {
  final String? studyProgramId;

  const StudyProgramFormScreen({super.key, this.studyProgramId});

  @override
  State<StudyProgramFormScreen> createState() => _StudyProgramFormScreenState();
}

class _StudyProgramFormScreenState extends State<StudyProgramFormScreen> {
  StudyProgramFormController get controller => Get.put(StudyProgramFormController(spId: widget.studyProgramId), tag: 'form_${widget.studyProgramId}');

  @override
  void dispose() {
    super.dispose();
    Get.delete<StudyProgramFormController>(tag: 'form_${widget.studyProgramId}');
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(widget.studyProgramId == null ? 'add_study_program' : 'edit_study_program').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: controller.firstLoading.value || !controller.firestoreRefs.isInitialized.value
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
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildImageField(controller)),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 2,
                            child: FormBuilderTextField(
                              name: 'title',
                              controller: controller.titleController,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: '${AppHelper.translate('title').toTitleCase()}*',
                                hintText: AppHelper.translate('enter_study_program_title').toTitleCase(),
                                prefixIcon: Icon(Remix.text, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              validator: FormBuilderValidators.compose([
                                FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                              ]),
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
                                prefixIcon: Icon(Remix.file_text_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              maxLines: 3,
                              validator: FormBuilderValidators.compose([
                                FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                                FormBuilderValidators.minWordsCount(50, errorText: AppHelper.translate('minimum_50_words')),
                                FormBuilderValidators.maxWordsCount(150, errorText: AppHelper.translate('maximum_150_words')),
                              ]),
                            ),
                          ),
                          if (controller.userController.userData.value?.role == 'admin') StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildTeacherField(controller)),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildRunningYearField(controller)),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: Row(
                              children: [
                                Expanded(
                                  child: FormBuilderTextField(
                                    name: 'syllabus_url',
                                    controller: controller.syllabusUrlController,
                                    decoration: AppDecoration.customInputDecoration(
                                      context,
                                      labelText: AppHelper.translate('syllabus_url').toTitleCase(),
                                      hintText: AppHelper.translate('enter_syllabus_url').toTitleCase(),
                                      prefixIcon: Icon(Remix.file_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                    ),
                                    style: AppDecoration.inputTextStyle(context),
                                  ),
                                ),
                                SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(EvaIcons.cloudUpload),
                                  onPressed: () async {
                                    final file = await StorageService.pickFile(allowedType: ['pdf', 'doc', 'docx']);
                                    if (file != null) {
                                      controller.syllabusFile.value = file;
                                      controller.syllabusUrlController.text = file.name;
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                          if (controller.selectedTeacher.value != null)
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppHelper.translate('subject').toSentenceCase(),
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    height: 40,
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Obx(
                                        () => controller.fetchingSubjects.value
                                            ? _buildShimmerPlaceholder(context)
                                            : controller.subjects.isEmpty
                                            ? Text(
                                                AppHelper.translate('no_subjects_associated').toSentenceCase(),
                                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                                ),
                                              )
                                            : Row(
                                                children: controller.subjects.map((subject) {
                                                  return Padding(
                                                    padding: const EdgeInsets.only(right: 8),
                                                    child: ChoiceChip(
                                                      showCheckmark: false,
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius: BorderRadius.circular(kBorderRadius),
                                                        side: BorderSide(
                                                          color: controller.selectedSubject.value?.id == subject.id ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                                        ),
                                                      ),
                                                      label: Text(
                                                        subject.name ?? 'Unknown Subject',
                                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                          color: controller.selectedSubject.value?.id == subject.id ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                                        ),
                                                      ),
                                                      selected: controller.selectedSubject.value?.id == subject.id,
                                                      onSelected: (selected) {
                                                        if (selected) {
                                                          controller.selectedSubject.value = subject;
                                                          controller.loadClasses();
                                                        } else {
                                                          controller.selectedSubject.value = null;
                                                          controller.classes.clear();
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
                          if (controller.selectedTeacher.value != null && controller.selectedSubject.value != null)
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppHelper.translate('assigned_classes').toSentenceCase(),
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    height: 40,
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Obx(
                                        () => controller.fetchingClasses.value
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate('objectives').toTitleCase(),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: kSpacing),
                                Obx(
                                  () => Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      for (int i = 0; i < controller.objectives.length; i++) ...[
                                        FormBuilderTextField(
                                          name: 'objective_$i',
                                          initialValue: controller.objectives[i],
                                          onChanged: (value) => controller.objectives[i] = value ?? '',
                                          decoration: AppDecoration.customInputDecoration(
                                            context,
                                            labelText: '${AppHelper.translate('objective').toSentenceCase()} ${i + 1}',
                                            hintText: AppHelper.translate('enter_learning_objective').toTitleCase(),
                                          ),
                                          style: AppDecoration.inputTextStyle(context),
                                        ),
                                        const SizedBox(height: kSpacing),
                                      ],
                                      if (controller.objectives.isEmpty)
                                        Text(
                                          AppHelper.translate('no_objectives_added').toTitleCase(),
                                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                          ),
                                        ),
                                      DynamicButton(
                                        isLoading: false,
                                        onTap: controller.addObjective,
                                        builder: (isHovered) => Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Remix.add_line, color: Colors.white),
                                            SizedBox(width: 5),
                                            Text(
                                              AppHelper.translate('add_objective').toTitleCase(),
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
                                      AppHelper.translate(widget.studyProgramId == null ? 'add_study_program' : 'update_study_program').toTitleCase(),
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

  Widget _buildImageField(StudyProgramFormController controller) => Center(
    child: ImageFieldWidget(
      imageUrl: controller.imageUrl.value,
      fileImage: controller.imageFile.value,
      width: 100,
      height: 100,
      borderRadius: 100,
      onTap: () => AppModal.show(
        context: context,
        builder: (ctx) => ImagePickerSheet(
          cameraTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
            if (getImage == null) return;
            controller.imageFile.value = getImage;
          },
          galleryTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
            if (getImage == null) return;
            controller.imageFile.value = getImage;
          },
        ),
        alignment: Alignment.bottomCenter,
      ),
    ),
  );

  Widget _buildRunningYearField(StudyProgramFormController controller) => Obx(
    () => FormBuilderDropdown<String>(
      name: 'running_year',
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('running_year').toTitleCase()}*',
        hintText: AppHelper.translate('select_running_year').toSentenceCase(),
        prefixIcon: Icon(Remix.calendar_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      items: controller.runningYears.map((year) {
        return DropdownMenuItem<String>(
          value: year,
          child: Text(year, style: AppDecoration.inputTextStyle(context)),
        );
      }).toList(),
      initialValue: controller.selectedRunningYear.value,
      onChanged: (value) {
        controller.selectedRunningYear.value = value;
        controller.loadSubjects();
      },
      validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
    ),
  );

  Widget _buildTeacherField(StudyProgramFormController controller) => Obx(
    () => DropdownSearchFieldWidget<UserModel>(
      labelText: '${AppHelper.translate('teacher').toTitleCase()}*',
      hintText: AppHelper.translate('select_teacher').toSentenceCase(),
      selectedValue: controller.selectedTeacher.value,
      asyncItems: (filter) async => UserService.getUserByType('teacher'),
      itemAsString: (UserModel item) => item.name ?? '',
      dropdownBuilder: (context, selectedItem) => Text(
        controller.selectedTeacher.value?.name ?? AppHelper.translate('select_teacher').toSentenceCase(),
        style: AppDecoration.inputTextStyle(context),
      ),
      onChanged: (item) {
        controller.selectedTeacher.value = item;
        controller.subjects.clear();
        controller.classes.clear();
        controller.selectedSubject.value = null;
        controller.selectedClassIds.clear();
        controller.fetchingSubjects.value = false;
        controller.fetchingClasses.value = false;
        controller.loadSubjects();
      },
      compareFn: (i, s) => i.id == s.id,
    ),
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
