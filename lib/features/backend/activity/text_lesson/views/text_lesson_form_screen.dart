import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';
import '../controllers/text_lesson_form_controller.dart';

class TextLessonFormScreen extends StatefulWidget {
  final String studyProgramId;
  final Activity? activity;

  const TextLessonFormScreen({super.key, required this.studyProgramId, this.activity});

  @override
  State<TextLessonFormScreen> createState() => _TextLessonFormScreenState();
}

class _TextLessonFormScreenState extends State<TextLessonFormScreen> {
  late TextLessonFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      TextLessonFormController(
        studyProgramId: widget.studyProgramId,
        activity: widget.activity,
        context: context,
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<TextLessonFormController>();
    super.dispose();
  }

  // --- Helper for Standard TextFormField ---
  Widget _buildTextField({
    required TextEditingController controller,
    required String labelText,
    String? hintText,
    int maxLines = 1,
    bool isRequired = false,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: isRequired ? '$labelText*' : labelText,
        hintText: hintText,
      ),
      style: AppDecoration.inputTextStyle(context),
      validator: isRequired
          ? (value) {
              if (value == null || value.trim().isEmpty) {
                return AppHelper.translate('required');
              }
              return null;
            }
          : null,
    );
  }

  // --- AI UI Widget ---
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
              // Language Selector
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
              // Generate Button
              DynamicButton(
                onTap: () => controller.generateAiContent(),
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

  // --- Reusable UI Component: Section Header ---
  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0, top: 8.0),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Theme.of(context).primaryColor),
          const SizedBox(width: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.9),
            ),
          ),
        ],
      ),
    );
  }

  // --- Reusable UI Component: Modern Container ---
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

  // --- UPDATED TRANSLATION SETTINGS ---
  Widget _buildTranslationSettings() {
    return _buildModernContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Smart Translation', Remix.translate_2),

          // Switch Tile
          Obx(
            () => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: Theme.of(context).primaryColor,
              title: Text(
                'Enable Translation',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Allow students to tap words to see translations.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
              ),
              value: controller.isTranslatable.value,
              onChanged: (value) => controller.isTranslatable.value = value,
            ),
          ),

          // Hidden Section (Animated)
          Obx(
            () => AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              child: controller.isTranslatable.value
                  ? Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: controller.sourceLang.value,
                                decoration: AppDecoration.customInputDecoration(
                                  context,
                                  labelText: 'From (Source)',
                                  hintText: 'Select...',
                                ),
                                items: controller.languages.entries.map((e) {
                                  return DropdownMenuItem(value: e.key, child: Text(e.value));
                                }).toList(),
                                onChanged: (val) => controller.sourceLang.value = val ?? 'en',
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12.0),
                              child: Icon(Remix.arrow_right_line, color: Colors.grey.shade400),
                            ),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: controller.targetLang.value,
                                decoration: AppDecoration.customInputDecoration(
                                  context,
                                  labelText: 'To (Target)',
                                  hintText: 'Select...',
                                ),
                                items: controller.languages.entries.map((e) {
                                  return DropdownMenuItem(value: e.key, child: Text(e.value));
                                }).toList(),
                                onChanged: (val) => controller.targetLang.value = val ?? 'id',
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassSubFormField() => _buildModernContainer(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(AppHelper.translate('assigned_classes').toSentenceCase(), Remix.group_line),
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

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(widget.activity == null ? 'add_text_lesson' : 'edit_text_lesson').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: Stack(
          children: [
            // 1. MAIN CONTENT
            controller.firstLoading.value
                ? LoadingAnimationWidget()
                : SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      vertical: kSpacing,
                      horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                    ),
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: kSpacing),
                      child: Form(
                        key: controller.formKey,
                        child: Column(
                          children: [
                            // SECTION 0: AI GENERATION (NEW)
                            _buildAiGenerationSection(),

                            const SizedBox(height: kSpacing),

                            // SECTION 1: BASIC INFO
                            _buildModernContainer(
                              child: StaggeredGrid.count(
                                crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                                crossAxisSpacing: kSpacing,
                                mainAxisSpacing: kSpacing,
                                children: [
                                  StaggeredGridTile.fit(
                                    crossAxisCellCount: 2,
                                    child: _buildTextField(
                                      controller: controller.titleController,
                                      labelText: AppHelper.translate('title').toTitleCase(),
                                      hintText: AppHelper.translate('title').toTitleCase(),
                                      isRequired: true,
                                    ),
                                  ),
                                  StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildModuleField()),
                                  StaggeredGridTile.fit(crossAxisCellCount: 1, child: _buildLearningUnitField()),
                                ],
                              ),
                            ),

                            SizedBox(height: kSpacing),

                            // SECTION 2: CONTENT EDITOR
                            _buildModernContainer(
                              child: Column(
                                children: [
                                  _buildSectionHeader('Lesson Content', Remix.article_line),
                                  CustomTextArea(
                                    contents: controller.lessonTextContent,
                                    isEditing: RxBool(false),
                                    enableYoutube: true,
                                    onSaveContent: (content) async {},
                                    hintText: AppHelper.translate('type_task_content_here'),
                                  ),
                                ],
                              ),
                            ),

                            SizedBox(height: kSpacing),

                            // SECTION 3: TRANSLATION SETTINGS
                            _buildTranslationSettings(),

                            SizedBox(height: kSpacing),

                            // SECTION 4: CLASS ASSIGNMENT
                            _buildClassSubFormField(),

                            SizedBox(height: kSpacing * 2),

                            // SAVE BUTTON
                            Align(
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

                            SizedBox(height: kSpacing * 2), // Bottom padding
                          ],
                        ),
                      ),
                    ),
                  ),

            // 2. AI THINKING OVERLAY
            if (controller.isGeneratingAi.value) const _AiThinkingOverlay(),
          ],
        ),
      ),
    );
  }
}

// --- AI Thinking Overlay Widget ---
class _AiThinkingOverlay extends StatefulWidget {
  const _AiThinkingOverlay();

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
    if (Get.find<TextLessonFormController>().selectedAiLanguage.value == 'Indonesian') {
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
