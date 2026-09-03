import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/features/backend/activity/slide_deck/components/slide_deck_preview_component.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart' as la;
import 'package:material_ui/material_ui.dart' as mui;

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
  final GlobalKey<FormBuilderState> _formKey = GlobalKey<FormBuilderState>();

  // --- AI Overlay Status Tracker ---
  late Worker _aiWorker;
  bool _isDialogShowing = false;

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

    // Memicu Full Screen Dialog untuk Overlay AI Slide Deck
    _aiWorker = ever(controller.isGenerating, (bool isGenerating) {
      if (isGenerating) {
        _isDialogShowing = true;
        showDialog(
          context: context,
          barrierDismissible: false,
          useRootNavigator: true, // Membuatnya Full Screen
          useSafeArea: false, // Menutupi seluruh tepi area
          barrierColor: Colors.transparent,
          builder: (context) => WillPopScope(
            onWillPop: () async => false, // Mencegah back saat memuat
            child: Material(
              type: MaterialType.transparency,
              child: _AiGeneratingDialogOverlay(controller: controller),
            ),
          ),
        ).then((_) {
          _isDialogShowing = false;
        });
      } else {
        if (_isDialogShowing && mounted) {
          Navigator.of(context, rootNavigator: true).pop();
          _isDialogShowing = false;
        }
      }
    });
  }

  @override
  void dispose() {
    _aiWorker.dispose();
    Get.delete<SlideDeckFormController>(tag: 'form_${widget.activity?.id ?? widget.studyProgramId}');
    scrollController.dispose();
    super.dispose();
  }

  void _showRegenerateConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppHelper.translate('regenerate_slide_deck'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Text(
          AppHelper.translate('regenerate_slide_deck_confirm_desc') != 'regenerate_slide_deck_confirm_desc' ? AppHelper.translate('regenerate_slide_deck_confirm_desc') : 'Are you sure you want to regenerate the entire slide deck? This will overwrite all existing slides and content completely.',
          style: TextStyle(fontSize: 13, color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppHelper.translate('cancel'), style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE56A63),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(context);
              controller.createSlideDeck(context);
            },
            child: Text(AppHelper.translate('regenerate'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _futuristicFormBuilderField(
    String name,
    String title,
    TextEditingController ctrl, {
    TextInputType? type,
    int maxLines = 1,
    String? Function(String?)? validator,
    String? hint,
    required Color textSub,
    required Color inputBg,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: maxLines == 1 ? 45 : null,
          child: FormBuilderTextField(
            name: name,
            controller: ctrl,
            keyboardType: type,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            validator: validator,
            decoration: AppDecoration.muiCustomInputDecoration(
              context,
              hintText: hint ?? '${AppHelper.translate('enter')} ${title.toLowerCase()}...',
              borderRadius: 8,
              bgColor: inputBg,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;
    final Color borderColor = isDark ? const Color(0xFF35384B) : Colors.grey.shade200;
    final Color inputBg = isDark ? scaffoldBg : const Color(0xFFF9FAFB);

    Widget bodyContent() {
      return Obx(
        () => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Remix.slideshow_line, color: Colors.blue, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate('slide_deck_details').toTitleCase(),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textMain),
                      ),
                      Text(AppHelper.translate('enter_slide_deck_info'), style: TextStyle(fontSize: 12, color: textSub)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            _futuristicFormBuilderField(
              'title',
              AppHelper.translate('title'),
              controller.titleController,
              textSub: textSub,
              inputBg: inputBg,
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
            const SizedBox(height: 16),
            _futuristicFormBuilderField('brief_description', AppHelper.translate('brief_description'), controller.briefDescriptionController, maxLines: 3, textSub: textSub, inputBg: inputBg),
            const SizedBox(height: 16),
            _futuristicFormBuilderField(
              'slide_topic',
              AppHelper.translate('slide_topic'),
              controller.topicController,
              textSub: textSub,
              inputBg: inputBg,
              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ),
            const SizedBox(height: 16),
            _futuristicFormBuilderField('slide_instruction', '${AppHelper.translate('additional_instruction')} (optional)', controller.additionalInstructionsController, maxLines: 3, hint: 'ex. Include case studies and visual aids', textSub: textSub, inputBg: inputBg),
            const SizedBox(height: 24),

            _buildThemeField(textSub, borderColor),
            const SizedBox(height: 24),

            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${AppHelper.translate('output_language')}*",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 45,
                        child: FormBuilderDropdown<String>(
                          name: 'output_language',
                          style: AppDecoration.inputTextStyle(context),
                          decoration: AppDecoration.muiCustomInputDecoration(context),
                          items: controller.languages.map((lang) => mui.DropdownMenuItem<String>(value: lang['code'], child: Text(lang['name']!))).toList(),
                          initialValue: controller.outputLanguage.value,
                          onChanged: controller.isGenerating.value ? null : controller.setOutputLanguage,
                          validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${AppHelper.translate('slide_count')}*",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 45,
                        child: FormBuilderDropdown<String>(
                          name: 'number_slide',
                          style: AppDecoration.inputTextStyle(context),
                          decoration: AppDecoration.muiCustomInputDecoration(context),
                          items: controller.slideCountRanges.map((range) => mui.DropdownMenuItem<String>(value: range, child: Text(range))).toList(),
                          initialValue: controller.slideCountRange.value,
                          onChanged: controller.isGenerating.value ? null : controller.setSlideCountRange,
                          validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            isDesktop
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${AppHelper.translate('module')}*",
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                            ),
                            const SizedBox(height: 6),
                            Obx(
                              () => DropdownSearchFieldWidget<Module>(
                                labelText: '',
                                hintText: AppHelper.translate('select_module'),
                                selectedValue: controller.selectedModule.value,
                                asyncItems: (filter) async => controller.modules,
                                itemAsString: (item) => item.title ?? 'Unknown Module',
                                dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_module'), style: AppDecoration.inputTextStyle(context)),
                                onChanged: (item) async {
                                  controller.selectedModule.value = item;
                                  await controller.loadLearningUnits();
                                  controller.selectedLearningUnit.value = null;
                                  controller.classes.clear();
                                  controller.selectedClassIds.clear();
                                },
                                compareFn: (i, s) => i.id == s.id,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${AppHelper.translate('learning_unit')}*",
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                            ),
                            const SizedBox(height: 6),
                            Obx(
                              () => DropdownSearchFieldWidget<LearningUnit>(
                                labelText: '',
                                hintText: AppHelper.translate('select_learning_unit'),
                                selectedValue: controller.selectedLearningUnit.value,
                                asyncItems: (filter) async => controller.learningUnits,
                                itemAsString: (item) => item.title ?? 'Unknown Unit',
                                dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_learning_unit'), style: AppDecoration.inputTextStyle(context)),
                                onChanged: (item) async {
                                  controller.selectedLearningUnit.value = item;
                                  await controller.loadClasses();
                                },
                                compareFn: (i, s) => i.id == s.id,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${AppHelper.translate('module')}*",
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                          ),
                          const SizedBox(height: 6),
                          Obx(
                            () => DropdownSearchFieldWidget<Module>(
                              labelText: '',
                              hintText: AppHelper.translate('select_module'),
                              selectedValue: controller.selectedModule.value,
                              asyncItems: (filter) async => controller.modules,
                              itemAsString: (item) => item.title ?? 'Unknown Module',
                              dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_module'), style: AppDecoration.inputTextStyle(context)),
                              onChanged: (item) async {
                                controller.selectedModule.value = item;
                                await controller.loadLearningUnits();
                                controller.selectedLearningUnit.value = null;
                                controller.classes.clear();
                                controller.selectedClassIds.clear();
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${AppHelper.translate('learning_unit')}*",
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                          ),
                          const SizedBox(height: 6),
                          Obx(
                            () => DropdownSearchFieldWidget<LearningUnit>(
                              labelText: '',
                              hintText: AppHelper.translate('select_learning_unit'),
                              selectedValue: controller.selectedLearningUnit.value,
                              asyncItems: (filter) async => controller.learningUnits,
                              itemAsString: (item) => item.title ?? 'Unknown Unit',
                              dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_learning_unit'), style: AppDecoration.inputTextStyle(context)),
                              onChanged: (item) async {
                                controller.selectedLearningUnit.value = item;
                                await controller.loadClasses();
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
            const SizedBox(height: 16),

            _futuristicFormBuilderField('lesson_note', AppHelper.translate('lesson_note'), controller.noteController, maxLines: 4, textSub: textSub, inputBg: inputBg),
            const SizedBox(height: 24),

            Text(
              AppHelper.translate('assigned_classes').toUpperCase(),
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.2),
            ),
            const SizedBox(height: 12),
            Obx(
              () => controller.classLoading.value
                  ? _buildShimmerPlaceholder(isDark)
                  : controller.classes.isEmpty
                  ? Text(AppHelper.translate('no_classes_associated'), style: TextStyle(color: textSub, fontSize: 12))
                  : Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: controller.classes.map((c) {
                        final isSelected = controller.selectedClassIds.contains(c.id);
                        return InkWell(
                          onTap: () {
                            if (isSelected) {
                              controller.selectedClassIds.remove(c.id);
                              controller.classSchedules.remove(c.id);
                            } else {
                              controller.selectedClassIds.add(c.id ?? '');
                              controller.setClassSchedule(c.id ?? '', startTime: Timestamp.now(), endTime: Timestamp.now());
                            }
                          },
                          borderRadius: BorderRadius.circular(30),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? primaryColor : (isDark ? inputBg : Colors.white),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(color: isSelected ? primaryColor : borderColor, width: 1.5),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(isSelected ? Remix.check_line : Remix.add_line, color: isSelected ? Colors.white : textSub, size: 14),
                                const SizedBox(width: 6),
                                Text(
                                  c.name ?? '',
                                  style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? Colors.white : textSub),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 32),

            if (controller.localActivity.value != null) ...[
              SlideDeckPreviewComponent(controller: controller),
              const SizedBox(height: 32),
            ],

            Obx(
              () => Row(
                children: [
                  // --- START NEW REGENERATE BUTTON ---
                  if (controller.localActivity.value != null) ...[
                    Expanded(
                      flex: 1,
                      child: SizedBox(
                        height: 45,
                        child: DynamicButton(
                          onTap: () {
                            if (_formKey.currentState!.validate()) {
                              _showRegenerateConfirmation(context);
                            }
                          },
                          backgroundColor: const Color(0xFFE56A63), // Soft Red minimalist UI
                          borderRadius: BorderRadius.circular(8),
                          isLoading: controller.isGenerating.value,
                          builder: (isHovered) => Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                (AppHelper.translate('regenerate_all') != 'regenerate_all' ? AppHelper.translate('regenerate_all') : 'REGENERATE ALL').toUpperCase(),
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Remix.refresh_line, color: Colors.white, size: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                  ],

                  // --- END NEW REGENERATE BUTTON ---
                  Expanded(
                    flex: 1,
                    child: SizedBox(
                      height: 45,
                      child: DynamicButton(
                        onTap: () {
                          if (_formKey.currentState!.validate()) {
                            controller.localActivity.value == null ? controller.createSlideDeck(context) : controller.saveSlideDeck();
                          }
                        },
                        backgroundColor: primaryColor,
                        borderRadius: BorderRadius.circular(8),
                        isLoading: controller.isLoading.value || controller.isGenerating.value || controller.isSavingSlideDeck.value,
                        builder: (isHovered) => Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              AppHelper.translate(controller.localActivity.value == null ? 'generate_slide_deck' : 'save').toUpperCase(),
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Remix.arrow_right_up_line, color: Colors.white, size: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        title: Text(
          AppHelper.translate(widget.activity == null ? 'add_slide_deck' : 'edit_slide_deck').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.all(isDesktop ? 32 : 16).copyWith(bottom: MediaQuery.of(context).padding.bottom + 60),
                    child: FormBuilder(key: _formKey, child: bodyContent()),
                  ),
                  Obx(() {
                    if (controller.firstLoading.value) {
                      return Container(
                        color: cardBg,
                        child: const Center(child: CupertinoActivityIndicator()),
                      );
                    }
                    // Hapus overlay lama, sudah di-handle oleh _aiWorker
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThemeField(Color textSub, Color borderColor) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('theme').toSentenceCase(),
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
      ),
      const SizedBox(height: 8),
      Obx(
        () => controller.isThemesLoaded.value
            ? controller.themes.isEmpty
                  ? SizedBox(height: 100, child: Center(child: Text(AppHelper.translate('no_themes_available'))))
                  : SizedBox(
                      height: 100,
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
                                            color: controller.selectedTheme.value == theme.id ? Colors.green : borderColor,
                                            width: controller.selectedTheme.value == theme.id ? 2 : 1,
                                          ),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Stack(
                                          children: [
                                            ImageWidget(imageUrl: theme.image ?? '', height: double.infinity, width: double.infinity, borderRadius: 8),
                                            if (controller.selectedTheme.value == theme.id) const Positioned(right: 5, top: 5, child: Icon(Icons.check_circle, color: Colors.green, size: 18)),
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
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                                  style: ButtonStyle(
                                    backgroundColor: WidgetStateProperty.all(Theme.of(context).cardColor),
                                    shape: WidgetStateProperty.all(CircleBorder(side: BorderSide(color: borderColor))),
                                  ),
                                  onPressed: controller.isGenerating.value
                                      ? null
                                      : () {
                                          final itemWidth = 140.0;
                                          scrollController.animateTo(scrollController.offset - itemWidth, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
                                        },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                                  style: ButtonStyle(
                                    backgroundColor: WidgetStateProperty.all(Theme.of(context).cardColor),
                                    shape: WidgetStateProperty.all(CircleBorder(side: BorderSide(color: borderColor))),
                                  ),
                                  onPressed: controller.isGenerating.value
                                      ? null
                                      : () {
                                          final itemWidth = 140.0;
                                          scrollController.animateTo(scrollController.offset + itemWidth, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
                                        },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
            : SizedBox(
                height: 100,
                child: Center(child: la.LoadingAnimationWidget.staggeredDotsWave(color: Theme.of(context).primaryColor, size: 30)),
              ),
      ),
    ],
  );

  Widget _buildShimmerPlaceholder(bool isDark) => Shimmer.fromColors(
    baseColor: isDark ? const Color(0xFF262837) : Colors.grey.shade100,
    highlightColor: isDark ? const Color(0xFF35384B) : Colors.grey.shade200,
    child: Wrap(
      spacing: 10,
      runSpacing: 10,
      children: List.generate(
        3,
        (index) => Container(
          width: 100,
          height: 36,
          decoration: BoxDecoration(color: isDark ? const Color(0xFF262837) : Colors.white, borderRadius: BorderRadius.circular(30)),
        ),
      ),
    ),
  );
}

// Komponen Overlay Loading yang Diekstrak ke Dialog Full Screen
class _AiGeneratingDialogOverlay extends StatelessWidget {
  final SlideDeckFormController controller;

  const _AiGeneratingDialogOverlay({required this.controller});

  @override
  Widget build(BuildContext context) {
    final Color cardBg = Theme.of(context).cardColor;
    final Color primaryColor = Theme.of(context).primaryColor;

    return Container(
      color: Colors.black.withOpacity(0.5),
      width: double.infinity,
      height: double.infinity,
      child: Center(
        child: Container(
          width: 300,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 20, spreadRadius: 5)],
          ),
          child: Obx(
            () => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                la.LoadingAnimationWidget.staggeredDotsWave(color: primaryColor, size: 40),
                const SizedBox(height: 24),
                Text(
                  AppHelper.translate('generating_slide_deck').toTitleCase(),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: controller.progress.value > 0 && controller.slides.isNotEmpty ? (controller.progress.value / controller.slides.length) : null,
                    minHeight: 6,
                    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  controller.progress.value == 0 ? "${AppHelper.translate('planning_curriculum').toSentenceCase()}..." : "${AppHelper.translate('creating_slide').toSentenceCase()} ${controller.progress.value}...",
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
