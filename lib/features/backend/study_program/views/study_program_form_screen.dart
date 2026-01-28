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
  StudyProgramFormController get controller => Get.put(StudyProgramFormController(spId: widget.studyProgramId));

  @override
  void dispose() {
    Get.delete<StudyProgramFormController>();
    super.dispose();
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
        body: Stack(
          children: [
            controller.firstLoading.value || !controller.firestoreRefs.isInitialized.value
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
                                child: _buildAiGenerationSection(),
                              ),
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
                                    FormBuilderValidators.minWordsCount(20, errorText: AppHelper.translate('minimum_20_words')),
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
                                            // Updated: Row with TextField and Remove Button
                                            Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: FormBuilderTextField(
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
                                                ),
                                                const SizedBox(width: 8),
                                                Padding(
                                                  padding: const EdgeInsets.only(top: 4.0),
                                                  child: IconButton(
                                                    onPressed: () {
                                                      controller.objectives.removeAt(i);
                                                    },
                                                    icon: const Icon(
                                                      Remix.delete_bin_line,
                                                      color: Colors.red,
                                                      size: 20,
                                                    ),
                                                    tooltip: AppHelper.translate('remove'),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: kSpacing),
                                          ],
                                          if (controller.objectives.isEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(bottom: kSpacing),
                                              child: Text(
                                                AppHelper.translate('no_objectives_added').toTitleCase(),
                                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                                ),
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
            if (controller.isGeneratingAi.value) _AiThinkingOverlay(controller: controller),
          ],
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

  Widget _buildAiGenerationSection() {
    return _buildModernContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.magic_line, color: Theme.of(context).primaryColor),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate('generate_with_ai').toTitleCase(),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpacing),
          Text(
            AppHelper.translate('enter_topic_prompt').toSentenceCase(),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller.aiPromptController,
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: 'e.g., The French Revolution: Causes and Effects',
            ),
            style: AppDecoration.inputTextStyle(context),
            maxLines: 2,
          ),
          const SizedBox(height: kSpacing),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(kBorderRadius),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Obx(
                  () => DropdownButton<String>(
                    value: controller.selectedAiLanguage.value,
                    underline: const SizedBox(),
                    items: ['English', 'Indonesian'].map((lang) {
                      return DropdownMenuItem(
                        value: lang,
                        child: Text(
                          lang,
                          style: AppDecoration.inputTextStyle(context),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) controller.setAiLanguage(val);
                    },
                  ),
                ),
              ),
              const SizedBox(width: kSpacing),
              DynamicButton(
                onTap: () => controller.generateAiContent(context),
                builder: (isHovered) => Row(
                  children: [
                    Icon(Remix.sparkling_line, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate('generate').toTitleCase(),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                backgroundColor: Theme.of(context).primaryColor,
                hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                borderRadius: BorderRadius.circular(kBorderRadius),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModernContainer({required Widget child}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
        ),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: child,
    );
  }
}

class _AiThinkingOverlay extends StatefulWidget {
  final StudyProgramFormController controller;
  const _AiThinkingOverlay({required this.controller});

  @override
  State<_AiThinkingOverlay> createState() => _AiThinkingOverlayState();
}

class _AiThinkingOverlayState extends State<_AiThinkingOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  int _textIndex = 0;

  final List<String> _thinkingMessages = ["Analyzing topic...", "Drafting structure...", "Writing introduction...", "Expanding key concepts...", "Polishing content..."];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );

    _startTextRotation();
  }

  void _startTextRotation() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        setState(() {
          _textIndex = (_textIndex + 1) % _thinkingMessages.length;
        });
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String currentMsg = _thinkingMessages[_textIndex];
    if (widget.controller.selectedAiLanguage.value == 'Indonesian') {
      final indoMessages = ["Menganalisis topik...", "Menyusun struktur...", "Menulis pendahuluan...", "Mengembangkan konsep kunci...", "Menyelesaikan konten..."];
      currentMsg = indoMessages[_textIndex];
    }

    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.black.withOpacity(0.4),
      child: Center(
        child: Container(
          height: 250,
          width: 250,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 20,
                spreadRadius: 5,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Remix.openai_fill,
                    size: 48,
                    color: Theme.of(context).primaryColor,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                transitionBuilder: (Widget child, Animation<double> animation) {
                  return FadeTransition(opacity: animation, child: child);
                },
                child: Text(
                  currentMsg,
                  key: ValueKey<String>(currentMsg),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500, color: Theme.of(context).textTheme.titleMedium?.color, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: 150,
                child: LinearProgressIndicator(
                  backgroundColor: Theme.of(context).dividerColor,
                  valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
