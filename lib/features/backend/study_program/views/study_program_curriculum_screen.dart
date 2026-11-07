// study_program_curriculum_screen.dart
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/activity/assignment_grader/views/assignment_grader_form_screen.dart';
import 'package:skulhub/features/backend/activity/lesson_plan/views/lesson_plan_form_screen.dart';
import 'package:skulhub/features/backend/activity/quiz/views/quiz_form_screen.dart';
import 'package:skulhub/features/backend/activity/reading_material/views/reading_material_form_screen.dart';
import 'package:skulhub/features/backend/activity/slide_deck/views/slide_deck_form_screen.dart';
import 'package:skulhub/features/backend/activity/task/views/task_form_screen.dart';
import 'package:skulhub/features/backend/activity/text_lesson/views/text_lesson_form_screen.dart';
import 'package:skulhub/features/backend/activity/whiteboard/views/whiteboard_form_screen.dart';
import 'package:skulhub/features/backend/activity/youtube_video/views/youtube_video_form_screen.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/chip_button_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../../../../models/curriculum/curriculum_entity.dart';
import '../../learning_unit/views/learning_unit_form_screen.dart';
import '../../module/views/module_form_screen.dart';
import '../controllers/study_program_curriculum_controller.dart';

class StudyProgramCurriculumScreen extends StatefulWidget {
  final String studyProgramId;
  const StudyProgramCurriculumScreen({
    super.key,
    required this.studyProgramId,
  });

  @override
  State<StudyProgramCurriculumScreen> createState() => _StudyProgramCurriculumScreenState();
}

class _StudyProgramCurriculumScreenState extends State<StudyProgramCurriculumScreen> with SingleTickerProviderStateMixin {
  StudyProgramCurriculumController get controller => Get.put(
    StudyProgramCurriculumController(widget.studyProgramId),
    tag: widget.studyProgramId,
  );

  late Worker _aiWorker;
  late AnimationController _canvasAnimController;
  late PageController _swapPageController;
  double _currentSwapPage = 0.0;

  double _rotX = 0.40;
  double _rotY = -0.35;
  bool _isDialogShowing = false;

  final Color _primarySoft = const Color(0xFF5B8DEF);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : Theme.of(context).dividerColor.withOpacity(0.09);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  bool get _isOwner {
    final user = Get.find<UserController>().userData.value;
    return (user?.id != null && controller.studyProgram.value?.userId == user?.id) || user?.role == 'admin';
  }

  @override
  void initState() {
    super.initState();
    _canvasAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();

    _swapPageController = PageController(viewportFraction: 0.95);
    _swapPageController.addListener(() {
      if (mounted && _swapPageController.hasClients) {
        setState(() {
          _currentSwapPage = _swapPageController.page ?? 0.0;
        });
      }
    });

    _aiWorker = ever(controller.isGeneratingAi, (bool isGenerating) {
      if (isGenerating) {
        _isDialogShowing = true;
        showDialog(
          context: context,
          barrierDismissible: false,
          useRootNavigator: true,
          useSafeArea: false,
          barrierColor: Colors.transparent,
          builder: (context) => WillPopScope(
            onWillPop: () async => false,
            child: Material(
              type: MaterialType.transparency,
              child: _AiThinkingOverlay(
                loadingMessage: controller.aiLoadingMessage,
              ),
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
    _canvasAnimController.dispose();
    _swapPageController.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<StudyProgramCurriculumController>(
        tag: widget.studyProgramId,
      )) {
        Get.delete<StudyProgramCurriculumController>(
          tag: widget.studyProgramId,
        );
      }
    });
    super.dispose();
  }

  void _jumpToSwapChapter(int index) {
    controller.selectModuleIndex(index);
    if (_swapPageController.hasClients) {
      _swapPageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    }
  }

  // =====================================================================
  // DIALOGS
  // =====================================================================
  void _showAiPromptDialog() {
    controller.aiPromptController.clear();
    final hasSyllabus = (controller.studyProgram.value?.syllabusUrl ?? '').isNotEmpty;

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        surfaceTintColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titlePadding: const EdgeInsets.only(top: 22, left: 22, right: 22, bottom: 8),
        contentPadding: const EdgeInsets.only(left: 22, right: 22, bottom: 22, top: 14),
        title: Row(
          children: [
            Icon(Remix.magic_line, color: _primarySoft, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                AppHelper.translate('generate_ai_curriculum'),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: _textMain,
                ),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate(
                  'ai_will_create_module_unit_framework_automatically',
                ),
                style: TextStyle(color: _textSub, fontSize: 11.5),
              ),
              const SizedBox(height: 14),
              if (hasSyllabus)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isDark ? _scaffoldBg : const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(
                                  Remix.file_pdf_line,
                                  color: Colors.redAccent,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    AppHelper.translate(
                                      'use_attached_syllabus',
                                    ),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 11.5,
                                      color: _textMain,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Obx(
                            () => CupertinoSwitch(
                              value: controller.useSyllabus.value,
                              onChanged: (val) => controller.useSyllabus.value = val,
                              activeColor: _primarySoft,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 36,
                        child: Obx(
                          () => OutlinedButton.icon(
                            onPressed: controller.isFetchingSyllabus.value
                                ? null
                                : () async {
                                    final success = await controller.extractSyllabusText(context);
                                    if (success) _showSyllabusPreviewDialog();
                                  },
                            icon: controller.isFetchingSyllabus.value
                                ? SizedBox(
                                    width: 13,
                                    height: 13,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: _primarySoft,
                                    ),
                                  )
                                : const Icon(Remix.eye_line, size: 13),
                            label: Text(
                              controller.isFetchingSyllabus.value
                                  ? AppHelper.translate('loading')
                                  : AppHelper.translate(
                                      'preview_extracted_syllabus',
                                    ),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _textMain,
                              side: BorderSide(color: _borderColor),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Remix.information_line,
                        color: Colors.orange,
                        size: 15,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppHelper.translate(
                            'no_pdf_syllabus_attached_ai_use_details',
                          ),
                          style: TextStyle(fontSize: 11, color: _textMain),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              TextFormField(
                controller: controller.aiPromptController,
                decoration: AppDecoration.customInputDecoration(
                  context,
                  hintText: AppHelper.translate('enter_topic_prompt'),
                  bgColor: _isDark ? _scaffoldBg : Colors.white,
                ),
                style: AppDecoration.inputTextStyle(context),
                maxLines: 2,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    height: 36,
                    decoration: BoxDecoration(
                      color: _isDark ? _scaffoldBg : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Obx(
                      () => DropdownButton<String>(
                        value: controller.selectedAiLanguage.value,
                        underline: const SizedBox(),
                        icon: Icon(
                          Remix.arrow_down_s_line,
                          size: 15,
                          color: _textSub,
                        ),
                        dropdownColor: _cardBg,
                        items: ['Indonesian', 'English']
                            .map(
                              (lang) => DropdownMenuItem(
                                value: lang,
                                child: Text(
                                  lang,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: _textMain,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) controller.setAiLanguage(val);
                        },
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 36,
                    child: DynamicButton(
                      onTap: () async {
                        Navigator.pop(dialogContext);
                        final success = await controller.generateCurriculumWithAi(context);
                        if (success) _showPreviewDialog();
                      },
                      backgroundColor: _primarySoft,
                      borderRadius: BorderRadius.circular(8),
                      builder: (isHovered) => Row(
                        children: [
                          const Icon(
                            Remix.sparkling_line,
                            color: Colors.white,
                            size: 13,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            AppHelper.translate('generate_label'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSyllabusPreviewDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _cardBg,
        surfaceTintColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          AppHelper.translate('preview_extracted_syllabus'),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: _textMain,
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 380),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _isDark ? _scaffoldBg : const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Text(
                controller.aiPdfContextText.value.isNotEmpty ? controller.aiPdfContextText.value : AppHelper.translate('no_content'),
                style: TextStyle(fontSize: 11.5, color: _textSub, height: 1.5),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              AppHelper.translate('close'),
              style: TextStyle(
                color: _textMain,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showPreviewDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        surfaceTintColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titlePadding: const EdgeInsets.all(20),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        actionsPadding: const EdgeInsets.all(20),
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Remix.check_line,
                color: Colors.green,
                size: 24,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              AppHelper.translate('curriculum_successfully_created'),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: _textMain,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate('review_curriculum_structure_before_saving'),
              style: TextStyle(color: _textSub, fontSize: 11.5),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 380),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: controller.generatedPreview.asMap().entries.map((entry) {
                final module = entry.value;
                final units = (module['learning_units'] as List<dynamic>?) ?? [];
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: _isDark ? _scaffoldBg : const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _borderColor),
                  ),
                  child: ExpansionTile(
                    shape: const Border(),
                    leading: Icon(
                      EvaIcons.cube,
                      color: Colors.blue.shade400,
                      size: 18,
                    ),
                    title: Text(
                      module['title'] ?? AppHelper.translate('untitled'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _textMain,
                      ),
                    ),
                    subtitle: Text(
                      module['brief_description'] ?? '',
                      style: TextStyle(fontSize: 11, color: _textSub),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    children: units.map((unit) {
                      return Container(
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: _borderColor)),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 2,
                          ),
                          leading: Icon(
                            EvaIcons.bookOpenOutline,
                            color: Colors.teal.shade400,
                            size: 16,
                          ),
                          title: Text(
                            unit['title'] ?? AppHelper.translate('untitled'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _textMain,
                            ),
                          ),
                          subtitle: Text(
                            unit['brief_description'] ?? '',
                            style: TextStyle(fontSize: 10.5, color: _textSub),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              controller.generatedPreview.clear();
              Navigator.pop(dialogContext);
            },
            child: Text(
              AppHelper.translate('discard_label'),
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ),
          Obx(
            () => DynamicButton(
              onTap: () async {
                await controller.saveGeneratedCurriculum(context);
                if (mounted) Navigator.pop(dialogContext);
              },
              isLoading: controller.isLoading.value,
              backgroundColor: _primarySoft,
              borderRadius: BorderRadius.circular(8),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              builder: (isHovered) => Text(
                AppHelper.translate('save_to_curriculum'),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 11.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateActivityDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _cardBg,
        surfaceTintColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        insetPadding: EdgeInsets.all(kSpacing),
        titlePadding: const EdgeInsets.only(top: 22, left: 22, right: 22, bottom: 8),
        contentPadding: const EdgeInsets.only(left: 22, right: 22, bottom: 22, top: 8),
        title: Center(
          child: Column(
            children: [
              Text(
                AppHelper.translate('create_activity').toTitleCase(),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: _textMain,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                AppHelper.translate('select_activity_type_desc'),
                style: TextStyle(
                  color: _textSub,
                  fontSize: 11,
                  fontWeight: FontWeight.normal,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Divider(color: _borderColor, height: 1),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  alignment: WrapAlignment.center,
                  children: [
                    _buildTypeOption(
                      'lessonPlan',
                      'lesson_plan_icon.svg',
                      Colors.indigo,
                    ),
                    _buildTypeOption(
                      'textLesson',
                      'summary_note_icon.svg',
                      Colors.deepOrange,
                    ),
                    _buildTypeOption(
                      'readingMaterial',
                      'reading_activity_icon.svg',
                      Colors.indigoAccent,
                    ),
                    _buildTypeOption(
                      'youtubeVideo',
                      'youtube_icon.svg',
                      Colors.red,
                    ),
                    _buildTypeOption(
                      'quiz',
                      'quiz_maker_icon.svg',
                      Colors.pink,
                    ),
                    _buildTypeOption('task', 'task.svg', Colors.purple),
                    _buildTypeOption(
                      'slideDeck',
                      'slide_deck_icon.svg',
                      Colors.blue,
                    ),
                    _buildTypeOption(
                      'whiteboard',
                      'whiteboard.svg',
                      Colors.teal,
                    ),
                    _buildTypeOption(
                      'assignmentGrader',
                      'grading_icon.svg',
                      Colors.orange,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTypeOption(String category, String iconName, Color color) {
    return ChipButtonWidget(
      onTap: () {
        Navigator.pop(context);
        _gotoCreateActivity(category: category);
      },
      bgColor: _isDark ? _scaffoldBg : const Color(0xFFFAFAFA),
      strokeColor: _borderColor,
      hoverStrokeColor: color.withOpacity(0.5),
      children: [
        SvgPicture.asset(
          'assets/images/vector/$iconName',
          height: 15,
          color: color,
        ),
        const SizedBox(width: 7),
        Text(
          AppHelper.translate(category).replaceAll('_', ' ').toTitleCase(),
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 11,
            color: _textMain,
          ),
        ),
      ],
    );
  }

  void _gotoCreateActivity({required String category, Activity? activity}) {
    Widget widgetData = TaskFormScreen(
      studyProgramId: widget.studyProgramId,
      activity: activity,
    );
    switch (category) {
      case 'quiz':
        widgetData = QuizFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: activity,
        );
        break;
      case 'textLesson':
        widgetData = TextLessonFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: activity,
        );
        break;
      case 'readingMaterial':
        widgetData = ReadingMaterialFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: activity,
        );
        break;
      case 'youtubeVideo':
        widgetData = YoutubeVideoFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: activity,
        );
        break;
      case 'lessonPlan':
        widgetData = LessonPlanFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: activity,
        );
        break;
      case 'slideDeck':
        widgetData = SlideDeckFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: activity,
        );
        break;
      case 'assignmentGrader':
        widgetData = AssignmentGraderFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: activity,
        );
        break;
      case 'whiteboard':
        widgetData = WhiteboardFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: activity,
        );
        break;
    }
    AppRoutes.pushGlobalScreen(
      child: widgetData,
      type: TransitionType.slideFromBottom,
    ).then((_) => controller.loadEntities());
  }

  void editEntity(CurriculumEntity entity) {
    if (entity.type == CurriculumEntityType.module) {
      AppRoutes.pushGlobalScreen(
        child: ModuleFormScreen(
          studyProgramId: widget.studyProgramId,
          moduleId: entity.data.id,
        ),
        type: TransitionType.slideFromBottom,
      ).then((_) => controller.loadEntities());
    } else if (entity.type == CurriculumEntityType.learningUnit) {
      AppRoutes.pushGlobalScreen(
        child: LearningUnitFormScreen(
          studyProgramId: widget.studyProgramId,
          learningUnitId: entity.data.id,
        ),
        type: TransitionType.slideFromBottom,
      ).then((_) => controller.loadEntities());
    } else if (entity.type == CurriculumEntityType.activity) {
      _gotoCreateActivity(
        category: Activity.activityTypeString(entity.data.type) ?? 'task',
        activity: entity.data,
      );
    }
  }

  void _confirmDeleteEntity(CurriculumEntity entity) {
    AppDialog.show(
      context: context,
      title: AppHelper.translate('delete').toSentenceCase(),
      content: AppHelper.translate('delete_item_permanently_message'),
      confirmText: AppHelper.translate('delete').toTitleCase(),
      cancelText: AppHelper.translate('cancel').toTitleCase(),
      onConfirm: () => controller.deleteEntity(entity: entity, context: context),
    );
  }

  // =====================================================================
  // MAIN BUILD
  // =====================================================================
  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Obx(
      () => Scaffold(
        backgroundColor: _scaffoldBg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: _textMain),
          centerTitle: true,
          title: Column(
            children: [
              Text(
                AppHelper.translate('manage_curriculum').toUpperCase(),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: _textSub,
                  letterSpacing: 1.2,
                ),
              ),
              if ((controller.studyProgram.value?.name ?? '').isNotEmpty)
                Text(
                  controller.studyProgram.value!.name,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _textMain,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: AppHelper.translate('toggle_3d_view'),
              onPressed: () => controller.show3DCanvas.value = !controller.show3DCanvas.value,
              icon: Icon(
                Remix.box_2_line,
                size: 18,
                color: controller.show3DCanvas.value ? _primarySoft : _textSub,
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  if (isDesktop && !_isDark)
                    BoxShadow(
                      color: _primarySoft.withOpacity(0.08),
                      blurRadius: 32,
                      spreadRadius: -5,
                      offset: const Offset(0, 8),
                    ),
                ],
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: Column(
                  children: [
                    // 1. COMPACT OVERFLOW-FREE ACTION DOCK & MODE SWITCHER
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        isDesktop ? 24 : 12,
                        14,
                        isDesktop ? 24 : 12,
                        10,
                      ),
                      child: _buildCompactControlBar(context, !isDesktop),
                    ),
                    Divider(height: 1, color: _borderColor),

                    // 2. COMPACT 3D CURRICULUM CONSTELLATION (COLLAPSIBLE, ZERO OVERFLOW)
                    if (controller.show3DCanvas.value && !controller.firstLoading.value && controller.roots.isNotEmpty) _buildCompact3DCanvasSection(isDesktop),

                    // 3. MAIN WORKSPACE
                    Expanded(
                      child: controller.firstLoading.value
                          ? _buildLoading()
                          : RefreshIndicator(
                              onRefresh: controller.loadEntities,
                              color: _primarySoft,
                              backgroundColor: _cardBg,
                              child: Obx(() {
                                if (controller.roots.isEmpty) {
                                  return _buildEmptyState();
                                }
                                final mode = controller.layoutMode.value;
                                if (mode == 'swap') {
                                  return _buildChapterSwapWorkspace(isDesktop);
                                } else if (mode == 'board') {
                                  return _buildModularBoardWorkspace(isDesktop);
                                } else {
                                  return _buildClassicTreeWorkspace(isDesktop);
                                }
                              }),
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

  // =====================================================================
  // 1. COMPACT MINIMALIST CONTROL BAR (ZERO OVERFLOW ON MOBILE & DESKTOP)
  // =====================================================================
  Widget _buildCompactControlBar(BuildContext context, bool isMobile) {
    final actionButtons = [
      _buildSimpleDockBtn(
        label: AppHelper.translate('module').toTitleCase(),
        icon: EvaIcons.cube,
        color: const Color(0xFF3B82F6),
        onTap: () => AppRoutes.pushGlobalScreen(
          child: ModuleFormScreen(studyProgramId: widget.studyProgramId),
          type: TransitionType.slideFromBottom,
        ).then((_) => controller.loadEntities()),
      ),
      _buildSimpleDockBtn(
        label: AppHelper.translate('learning_unit').toTitleCase(),
        icon: EvaIcons.bookOpen,
        color: const Color(0xFF10B981),
        onTap: () => AppRoutes.pushGlobalScreen(
          child: LearningUnitFormScreen(studyProgramId: widget.studyProgramId),
          type: TransitionType.slideFromBottom,
        ).then((_) => controller.loadEntities()),
      ),
      _buildSimpleDockBtn(
        label: AppHelper.translate('activity').toTitleCase(),
        icon: EvaIcons.activity,
        color: const Color(0xFFF59E0B),
        onTap: _showCreateActivityDialog,
      ),
      _buildSimpleDockBtn(
        label: AppHelper.translate('ai_generate'),
        icon: Remix.sparkling_line,
        color: const Color(0xFF8B5CF6),
        isFilled: true,
        onTap: _showAiPromptDialog,
      ),
    ];

    final modeSwitcher = Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildModeToggleChip(
            label: AppHelper.translate('board_view'),
            icon: Remix.dashboard_line,
            isActive: controller.layoutMode.value == 'board',
            onTap: () => controller.layoutMode.value = 'board',
          ),
          _buildModeToggleChip(
            label: AppHelper.translate('chapter_swap_mode'),
            icon: Remix.swap_box_line,
            isActive: controller.layoutMode.value == 'swap',
            onTap: () => controller.layoutMode.value = 'swap',
          ),
          _buildModeToggleChip(
            label: AppHelper.translate('tree_view'),
            icon: Remix.node_tree,
            isActive: controller.layoutMode.value == 'tree',
            onTap: () => controller.layoutMode.value = 'tree',
          ),
        ],
      ),
    );

    final expandCollapseBtn = controller.layoutMode.value != 'swap'
        ? InkWell(
            onTap: () {
              if (controller.areAllExpanded) {
                controller.collapseAll();
              } else {
                controller.expandAll();
              }
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: _scaffoldBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    controller.areAllExpanded ? Remix.contract_up_down_line : Remix.expand_up_down_line,
                    size: 13,
                    color: _textSub,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    controller.areAllExpanded ? AppHelper.translate('collapse_all') : AppHelper.translate('expand_all'),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: _textMain,
                    ),
                  ),
                ],
              ),
            ),
          )
        : const SizedBox.shrink();

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: actionButtons
                  .map(
                    (b) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: b,
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 8),
          // Scrollable row so modeSwitcher + expandCollapseBtn NEVER overflow on narrow phones!
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                modeSwitcher,
                if (controller.layoutMode.value != 'swap') ...[
                  const SizedBox(width: 8),
                  expandCollapseBtn,
                ],
              ],
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: actionButtons
                  .map(
                    (b) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: b,
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (controller.layoutMode.value != 'swap') ...[
              expandCollapseBtn,
              const SizedBox(width: 8),
            ],
            modeSwitcher,
          ],
        ),
      ],
    );
  }

  Widget _buildSimpleDockBtn({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    bool isFilled = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isFilled ? color : color.withOpacity(0.09),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isFilled ? color : color.withOpacity(0.22),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: isFilled ? Colors.white : color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: isFilled ? Colors.white : color,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeToggleChip({
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: isActive ? _primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 12,
              color: isActive ? Colors.white : _textSub,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? Colors.white : _textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================================
  // 2. COMPACT 3D CURRICULUM CONSTELLATION CANVAS (ZERO OVERFLOW)
  // =====================================================================
  Widget _buildCompact3DCanvasSection(bool isDesktop) {
    return GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          _rotY += details.delta.dx * 0.012;
          _rotX = (_rotX - details.delta.dy * 0.012).clamp(-1.0, 1.0);
        });
      },
      child: Container(
        height: isDesktop ? 132 : 118,
        width: double.infinity,
        margin: EdgeInsets.fromLTRB(
          isDesktop ? 24 : 12,
          10,
          isDesktop ? 24 : 12,
          2,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: _isDark ? const Color(0xFF121723) : _primarySoft.withOpacity(0.05),
          border: Border.all(
            color: _primarySoft.withOpacity(_isDark ? 0.25 : 0.15),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _canvasAnimController,
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _Curriculum3DConstellationPainter(
                        roots: controller.roots,
                        activeModuleIdx: controller.activeModuleIndex.value,
                        progress: _canvasAnimController.value,
                        rotX: _rotX,
                        rotY: _rotY,
                        primaryColor: _primarySoft,
                        isDark: _isDark,
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Scrollable Top Strip so it NEVER overflows on mobile!
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _primarySoft.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Remix.focus_2_line,
                                  size: 11,
                                  color: _isDark ? Colors.cyanAccent : _primarySoft,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  AppHelper.translate('curriculum_3d_map').toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: _isDark ? Colors.cyanAccent : _primarySoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          _buildMiniStatBadge(
                            '${controller.totalModulesCount} ${AppHelper.translate('modules')}',
                            const Color(0xFF3B82F6),
                          ),
                          const SizedBox(width: 5),
                          _buildMiniStatBadge(
                            '${controller.totalUnitsCount} ${AppHelper.translate('units_short')}',
                            const Color(0xFF10B981),
                          ),
                          const SizedBox(width: 5),
                          _buildMiniStatBadge(
                            '${controller.totalActivitiesCount} ${AppHelper.translate('activities')}',
                            const Color(0xFFF59E0B),
                          ),
                        ],
                      ),
                    ),

                    // Bottom Chapter Jump Pills
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: controller.roots.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final node = entry.value;
                          final isSelected = controller.activeModuleIndex.value == idx;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: InkWell(
                              onTap: () => _jumpToSwapChapter(idx),
                              borderRadius: BorderRadius.circular(16),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected ? _primarySoft : (_isDark ? Colors.white.withOpacity(0.07) : Colors.white.withOpacity(0.9)),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected ? _primarySoft : _borderColor,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${idx + 1}. ',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected ? Colors.white : _primarySoft,
                                      ),
                                    ),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 120),
                                      child: Text(
                                        node.title,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: isSelected ? Colors.white : _textMain,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniStatBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  // =====================================================================
  // 3A. COMPACT MINIMALIST MODULAR BOARD (FULL-WIDTH READABLE TITLES!)
  // =====================================================================
  Widget _buildModularBoardWorkspace(bool isDesktop) {
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 24 : 12,
        12,
        isDesktop ? 24 : 12,
        100,
      ),
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      itemCount: controller.roots.length,
      itemBuilder: (context, index) {
        final rootNode = controller.roots[index];
        return _buildModuleBoardCard(rootNode, index, isDesktop);
      },
    );
  }

  Widget _buildModuleBoardCard(
    CurriculumEntity moduleNode,
    int moduleIdx,
    bool isDesktop,
  ) {
    return Obx(() {
      controller.updateSignal.value;
      final isExpanded = controller.isExpanded(moduleNode.id);
      final isModule = moduleNode.type == CurriculumEntityType.module;
      final unitChildren = moduleNode.children.where((c) => c.type == CurriculumEntityType.learningUnit).toList();
      final directActivities = moduleNode.children.where((c) => c.type == CurriculumEntityType.activity).toList();

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF151924) : _scaffoldBg.withOpacity(0.55),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: controller.activeModuleIndex.value == moduleIdx ? _primarySoft.withOpacity(0.35) : _borderColor,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Clean Module Header: Give Title Plenty of Width!
            InkWell(
              onTap: () {
                controller.activeModuleIndex.value = moduleIdx;
                controller.toggleExpansion(moduleNode.id);
              },
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Compact Chapter Number Badge
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${moduleIdx + 1}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: _primarySoft,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Full-width Module Title & Subtitle
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            moduleNode.title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: _textMain,
                              height: 1.25,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if ((moduleNode.briefDescription ?? '').isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              moduleNode.briefDescription!,
                              style: TextStyle(fontSize: 11, color: _textSub),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (_isOwner) _buildNodePopupMenu(moduleNode),
                    AnimatedRotation(
                      turns: isExpanded ? 0.25 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        EvaIcons.arrowIosForward,
                        size: 15,
                        color: _textSub,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Expanded Units & Activities
            if (isExpanded && isModule) ...[
              Divider(height: 1, color: _borderColor),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (unitChildren.isEmpty && directActivities.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Center(
                          child: Text(
                            AppHelper.translate('empty').toSentenceCase(),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _textSub,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ),
                    ...unitChildren.map((unitNode) => _buildUnitBoardCard(unitNode)),
                    if (directActivities.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      ...directActivities.map((actNode) => _buildActivityRowTile(actNode)),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  // Clean Unit Card: Title gets full width, AI Generate & Edit sit cleanly without squishing text!
  Widget _buildUnitBoardCard(CurriculumEntity unitNode) {
    final activities = unitNode.children;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Icon + Full-Width Title & Description + Compact Menu
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 2),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  EvaIcons.bookOpenOutline,
                  color: Color(0xFF10B981),
                  size: 14,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unitNode.title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _textMain,
                        height: 1.3,
                      ),
                    ),
                    if ((unitNode.briefDescription ?? '').isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        unitNode.briefDescription!,
                        style: TextStyle(
                          fontSize: 11,
                          color: _textSub,
                          height: 1.35,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              if (_isOwner) ...[
                const SizedBox(width: 6),
                // Compact 1-Click AI Button
                // InkWell(
                //   onTap: () => controller.generateActivitiesForUnit(unitNode, context),
                //   borderRadius: BorderRadius.circular(7),
                //   child: Container(
                //     padding: const EdgeInsets.symmetric(
                //       horizontal: 8,
                //       vertical: 4,
                //     ),
                //     decoration: BoxDecoration(
                //       color: const Color(0xFF8B5CF6).withOpacity(0.1),
                //       borderRadius: BorderRadius.circular(7),
                //       border: Border.all(
                //         color: const Color(0xFF8B5CF6).withOpacity(0.25),
                //       ),
                //     ),
                //     child: Row(
                //       mainAxisSize: MainAxisSize.min,
                //       children: [
                //         const Icon(
                //           Remix.sparkling_line,
                //           size: 11,
                //           color: Color(0xFF8B5CF6),
                //         ),
                //         const SizedBox(width: 4),
                //         Text(
                //           AppHelper.translate('ai_generate'),
                //           style: const TextStyle(
                //             fontSize: 10,
                //             fontWeight: FontWeight.w700,
                //             color: Color(0xFF8B5CF6),
                //           ),
                //         ),
                //       ],
                //     ),
                //   ),
                // ),
                _buildNodePopupMenu(unitNode),
              ],
            ],
          ),

          if (activities.isNotEmpty) ...[
            const SizedBox(height: 10),
            Column(
              children: activities.map((actNode) => _buildActivityRowTile(actNode)).toList(),
            ),
          ],
        ],
      ),
    );
  }

  // Minimalist Clean Activity Tile inside Unit
  Widget _buildActivityRowTile(CurriculumEntity actNode) {
    final typeStr = Activity.activityTypeString(actNode.data.type) ?? 'task';
    final meta = _getActivityVisuals(typeStr);
    final Color c = meta['color'] as Color;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: () => editEntity(actNode),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: _scaffoldBg.withOpacity(0.6),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: c.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: SvgPicture.asset(
                  'assets/images/vector/${meta['icon']}',
                  height: 13,
                  color: c,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      actNode.title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _textMain,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      AppHelper.translate(typeStr).toTitleCase(),
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: c,
                      ),
                    ),
                  ],
                ),
              ),
              if (_isOwner) _buildNodePopupMenu(actNode),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNodePopupMenu(CurriculumEntity node) {
    return SizedBox(
      width: 28,
      height: 28,
      child: PopupMenuButton<String>(
        icon: Icon(Remix.more_2_fill, size: 15, color: _textSub),
        splashRadius: 16,
        padding: EdgeInsets.zero,
        color: _cardBg,
        surfaceTintColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: _borderColor),
        ),
        onSelected: (val) {
          if (val == 'edit') editEntity(node);
          if (val == 'up') controller.moveUp(node, context);
          if (val == 'down') controller.moveDown(node, context);
          if (val == 'delete') _confirmDeleteEntity(node);
          if (val == 'generate_activities') {
            controller.generateActivitiesForUnit(node, context);
          }
        },
        itemBuilder: (context) => [
          if (node.type == CurriculumEntityType.learningUnit) ...[
            PopupMenuItem<String>(
              value: 'generate_activities',
              height: 34,
              child: Row(
                children: [
                  const Icon(
                    Remix.sparkling_line,
                    size: 14,
                    color: Colors.purple,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate('ai_generate_activities'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.purple,
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuDivider(height: 1, color: _borderColor),
          ],
          PopupMenuItem<String>(
            value: 'edit',
            height: 34,
            child: Row(
              children: [
                Icon(Remix.pencil_line, size: 14, color: _textMain),
                const SizedBox(width: 10),
                Text(
                  AppHelper.translate('edit'),
                  style: TextStyle(fontSize: 11.5, color: _textMain),
                ),
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: 'up',
            height: 34,
            child: Row(
              children: [
                Icon(Remix.arrow_up_line, size: 14, color: _textMain),
                const SizedBox(width: 10),
                Text(
                  AppHelper.translate('move_up'),
                  style: TextStyle(fontSize: 11.5, color: _textMain),
                ),
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: 'down',
            height: 34,
            child: Row(
              children: [
                Icon(Remix.arrow_down_line, size: 14, color: _textMain),
                const SizedBox(width: 10),
                Text(
                  AppHelper.translate('move_down'),
                  style: TextStyle(fontSize: 11.5, color: _textMain),
                ),
              ],
            ),
          ),
          PopupMenuDivider(height: 1, color: _borderColor),
          PopupMenuItem<String>(
            value: 'delete',
            height: 34,
            child: Row(
              children: [
                const Icon(
                  Remix.delete_bin_line,
                  size: 14,
                  color: Colors.redAccent,
                ),
                const SizedBox(width: 10),
                Text(
                  AppHelper.translate('delete'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Colors.redAccent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _getActivityVisuals(String type) {
    switch (type) {
      case 'lessonPlan':
        return {'color': Colors.indigo, 'icon': 'lesson_plan_icon.svg'};
      case 'textLesson':
        return {'color': Colors.deepOrange, 'icon': 'summary_note_icon.svg'};
      case 'readingMaterial':
        return {
          'color': Colors.indigoAccent,
          'icon': 'reading_activity_icon.svg',
        };
      case 'youtubeVideo':
        return {'color': Colors.red, 'icon': 'youtube_icon.svg'};
      case 'quiz':
        return {'color': Colors.pink, 'icon': 'quiz_maker_icon.svg'};
      case 'task':
        return {'color': Colors.purple, 'icon': 'task.svg'};
      case 'slideDeck':
        return {'color': Colors.blue, 'icon': 'slide_deck_icon.svg'};
      case 'whiteboard':
        return {'color': Colors.teal, 'icon': 'whiteboard.svg'};
      case 'assignmentGrader':
        return {'color': Colors.orange, 'icon': 'grading_icon.svg'};
      default:
        return {'color': Colors.blueGrey, 'icon': 'note_icon.svg'};
    }
  }

  // =====================================================================
  // 3B. CHAPTER SWAP WORKSPACE (3D PERSPECTIVE HORIZONTAL PAGEVIEW)
  // =====================================================================
  Widget _buildChapterSwapWorkspace(bool isDesktop) {
    final total = controller.roots.length;
    final activeIdx = controller.activeModuleIndex.value.clamp(0, total - 1);

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 24 : 14,
            10,
            isDesktop ? 24 : 14,
            6,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${AppHelper.translate('chapter_bab')} ${activeIdx + 1} ${AppHelper.translate('of_label')} $total',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _primarySoft,
                ),
              ),
              Row(
                children: [
                  InkWell(
                    onTap: activeIdx > 0 ? () => _jumpToSwapChapter(activeIdx - 1) : null,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Icon(
                        EvaIcons.arrowIosBack,
                        size: 14,
                        color: activeIdx > 0 ? _primarySoft : _textSub,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: activeIdx < total - 1 ? () => _jumpToSwapChapter(activeIdx + 1) : null,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Icon(
                        EvaIcons.arrowIosForward,
                        size: 14,
                        color: activeIdx < total - 1 ? _primarySoft : _textSub,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _swapPageController,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (idx) => controller.activeModuleIndex.value = idx,
            itemCount: total,
            itemBuilder: (context, index) {
              final delta = (index - _currentSwapPage).clamp(-1.0, 1.0);
              final scale = 1.0 - (delta.abs() * 0.04);
              final rotY = delta * 0.1;

              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateY(rotY)
                  ..scale(scale),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  physics: const BouncingScrollPhysics(),
                  child: _buildModuleBoardCard(
                    controller.roots[index],
                    index,
                    isDesktop,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // =====================================================================
  // 3C. CLASSIC TREE WORKSPACE
  // =====================================================================
  Widget _buildClassicTreeWorkspace(bool isDesktop) {
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 24 : 12,
        14,
        isDesktop ? 24 : 12,
        100,
      ),
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      itemCount: controller.roots.length,
      itemBuilder: (context, index) {
        final isLastRoot = index == controller.roots.length - 1;
        return _CurriculumTreeItem(
          key: Key(controller.roots[index].id),
          node: controller.roots[index],
          controller: controller,
          onEdit: editEntity,
          ancestorIsLast: const [],
          isLast: isLastRoot,
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _primarySoft.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                EvaIcons.layersOutline,
                size: 38,
                color: _primarySoft,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              AppHelper.translate('no_curriculum_items'),
              style: TextStyle(
                color: _textMain,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading() {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    return ListView.builder(
      padding: EdgeInsets.all(isDesktop ? 24 : 12),
      itemCount: 6,
      itemBuilder: (_, index) {
        return Shimmer.fromColors(
          baseColor: _isDark ? const Color(0xFF262837) : Colors.grey.shade100,
          highlightColor: _isDark ? const Color(0xFF35384B) : Colors.grey.shade200,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      },
    );
  }
}

class _Curriculum3DConstellationPainter extends CustomPainter {
  final List<CurriculumEntity> roots;
  final int activeModuleIdx;
  final double progress;
  final double rotX;
  final double rotY;
  final Color primaryColor;
  final bool isDark;

  _Curriculum3DConstellationPainter({
    required this.roots,
    required this.activeModuleIdx,
    required this.progress,
    required this.rotX,
    required this.rotY,
    required this.primaryColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Draw a prominent, interactive 3D Open Book on the right-center of the curriculum banner
    final center = Offset(size.width - 92, size.height * 0.56);
    const double focalLength = 250.0;
    final double wavePhase = progress * 2 * math.pi * 3.0;
    final double floatY = math.sin(wavePhase * 0.5) * 3.0;
    const Color emeraldColor = Color(0xFF10B981);

    Offset project(double x, double y, double z) {
      final ry = (rotY * 0.5) + math.sin(wavePhase * 0.25) * 0.08;
      final rx = 0.44 + (rotX * 0.25);

      final cosY = math.cos(ry);
      final sinY = math.sin(ry);
      final x1 = x * cosY - z * sinY;
      final z1 = z * cosY + x * sinY;

      final cosX = math.cos(rx);
      final sinX = math.sin(rx);
      final y2 = (y + floatY) * cosX - z1 * sinX;
      final z2 = z1 * cosX + (y + floatY) * sinX;

      final scale = focalLength / (focalLength + z2 + 95);
      return Offset(center.dx + x1 * scale, center.dy + y2 * scale);
    }

    // 1. Soft Ambient Glow under the 3D Book
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 26),
        width: 136,
        height: 28,
      ),
      Paint()
        ..color = primaryColor.withOpacity(isDark ? 0.22 : 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    const double pageW = 56.0;
    const double pageD = 35.0;

    Path buildPagePath({
      required double side,
      required double liftAngle,
      required double yOffset,
      double widthFactor = 1.0,
      double archHeight = 7.5,
    }) {
      const int segs = 12;
      final List<Offset> topPts = [];
      final List<Offset> botPts = [];
      final double w = pageW * widthFactor;

      for (int i = 0; i <= segs; i++) {
        final t = i / segs;
        final arch = math.sin(t * math.pi) * archHeight;
        final dist = t * w;
        final x = side * dist * math.cos(liftAngle);
        final y = -dist * math.sin(liftAngle) - arch + yOffset;

        topPts.add(project(x, y, -pageD));
        botPts.add(project(x, y, pageD));
      }

      final path = Path()..moveTo(topPts.first.dx, topPts.first.dy);
      for (final p in topPts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      for (final p in botPts.reversed) {
        path.lineTo(p.dx, p.dy);
      }
      path.close();
      return path;
    }

    // 2. Hardcover Base Boards
    final coverFill = Paint()..color = isDark ? Color.alphaBlend(primaryColor.withOpacity(0.38), const Color(0xFF0F172A)) : Color.alphaBlend(primaryColor.withOpacity(0.24), Colors.white);
    final coverStroke = Paint()
      ..color = primaryColor.withOpacity(isDark ? 0.85 : 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final double side in [-1.0, 1.0]) {
      final coverPath = buildPagePath(
        side: side,
        liftAngle: 0.10,
        yOffset: 6.5,
        widthFactor: 1.06,
        archHeight: 3.5,
      );
      canvas.drawPath(coverPath, coverFill);
      canvas.drawPath(coverPath, coverStroke);
    }

    // 3. Thick Page Block Layers
    final blockFill = Paint()..color = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
    final blockStroke = Paint()
      ..color = primaryColor.withOpacity(isDark ? 0.35 : 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final double yOff in [4.2, 2.2]) {
      for (final double side in [-1.0, 1.0]) {
        final layerPath = buildPagePath(
          side: side,
          liftAngle: 0.16,
          yOffset: yOff,
          widthFactor: 1.0,
          archHeight: 6.0,
        );
        canvas.drawPath(layerPath, blockFill);
        canvas.drawPath(layerPath, blockStroke);
      }
    }

    // 4. Top Open Left & Right Pages
    final leftPageFill = Paint()..color = isDark ? const Color(0xFF243247) : const Color(0xFFFFFFFF);
    final rightPageFill = Paint()..color = isDark ? const Color(0xFF1F2C3F) : const Color(0xFFF8FAFC);
    final topPageStroke = Paint()
      ..color = primaryColor.withOpacity(isDark ? 0.55 : 0.40)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final leftOpenPath = buildPagePath(
      side: -1.0,
      liftAngle: 0.22,
      yOffset: 0.0,
      archHeight: 7.5,
    );
    final rightOpenPath = buildPagePath(
      side: 1.0,
      liftAngle: 0.22,
      yOffset: 0.0,
      archHeight: 7.5,
    );
    canvas.drawPath(leftOpenPath, leftPageFill);
    canvas.drawPath(leftOpenPath, topPageStroke);
    canvas.drawPath(rightOpenPath, rightPageFill);
    canvas.drawPath(rightOpenPath, topPageStroke);

    // Content lines on open pages
    final textLinePaint = Paint()
      ..color = primaryColor.withOpacity(isDark ? 0.38 : 0.28)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final accentLinePaint = Paint()
      ..color = emeraldColor.withOpacity(isDark ? 0.55 : 0.45)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    for (final double side in [-1.0, 1.0]) {
      for (int lineIdx = 0; lineIdx < 5; lineIdx++) {
        final zFrac = -0.65 + (lineIdx * 0.32);
        final zPos = zFrac * pageD;
        final startT = 0.18;
        final endT = (lineIdx == 0) ? 0.58 : (lineIdx == 4 ? 0.68 : 0.84);

        Offset pagePt(double t) {
          final arch = math.sin(t * math.pi) * 7.5;
          final dist = t * pageW;
          final x = side * dist * math.cos(0.22);
          final y = -dist * math.sin(0.22) - arch;
          return project(x, y, zPos);
        }

        canvas.drawLine(
          pagePt(startT),
          pagePt(endT),
          lineIdx == 0 ? accentLinePaint : textLinePaint,
        );
      }
    }

    // 5. Smooth Continuous Flipping Page
    final double smoothFlip = 0.5 - 0.5 * math.cos(wavePhase * 0.6);
    final double flipAngle = 0.22 + (smoothFlip * (math.pi - 0.44));

    const int flipSegs = 12;
    final List<Offset> flipTop = [];
    final List<Offset> flipBot = [];
    for (int i = 0; i <= flipSegs; i++) {
      final t = i / flipSegs;
      final dist = t * (pageW * 0.96);
      final airLift = math.sin(smoothFlip * math.pi);
      final curl = math.sin(t * math.pi) * (7.0 + 5.5 * airLift);
      final x = dist * math.cos(flipAngle);
      final y = -dist * math.sin(flipAngle) - curl * math.sin(flipAngle);
      flipTop.add(project(x, y, -pageD * 0.97));
      flipBot.add(project(x, y, pageD * 0.97));
    }

    final flipPath = Path()..moveTo(flipTop.first.dx, flipTop.first.dy);
    for (final p in flipTop.skip(1)) {
      flipPath.lineTo(p.dx, p.dy);
    }
    for (final p in flipBot.reversed) {
      flipPath.lineTo(p.dx, p.dy);
    }
    flipPath.close();

    canvas.drawPath(
      flipPath,
      Paint()..color = isDark ? const Color(0xFF2B3B54).withOpacity(0.94) : Colors.white.withOpacity(0.97),
    );
    canvas.drawPath(
      flipPath,
      Paint()
        ..color = emeraldColor.withOpacity(0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    // 6. Central Book Spine
    final spineTop = project(0, 1.0, -pageD * 1.04);
    final spineBot = project(0, 1.0, pageD * 1.04);
    canvas.drawLine(
      spineTop,
      spineBot,
      Paint()
        ..color = primaryColor
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round,
    );

    // 7. Floating Module Bookmarks rising above the Open Book
    final int count = math.min(math.max(1, roots.length), 6);
    for (int i = 0; i < count; i++) {
      final frac = count == 1 ? 0.5 : (i / (count - 1));
      final spreadX = (frac - 0.5) * 72.0;
      final floatOffset = math.sin(wavePhase + (i * 1.1)) * 4.5;
      final waveY = -28.0 - (math.sin(frac * math.pi) * 10.0) + floatOffset;
      final spreadZ = (i.isEven ? -8.0 : 8.0);
      final pt = project(spreadX, waveY, spreadZ);

      final isSelected = i == (activeModuleIdx % count);
      final badgeColor = isSelected ? emeraldColor : primaryColor;

      final originPt = project(spreadX * 0.25, -4.0, spreadZ * 0.3);
      canvas.drawLine(
        originPt,
        pt,
        Paint()
          ..color = badgeColor.withOpacity(isSelected ? 0.48 : 0.18)
          ..strokeWidth = isSelected ? 1.3 : 0.8,
      );

      canvas.drawCircle(
        pt,
        isSelected ? 4.5 : 3.0,
        Paint()..color = badgeColor,
      );
      if (isSelected) {
        canvas.drawCircle(
          pt,
          7.5,
          Paint()
            ..color = badgeColor.withOpacity(0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Curriculum3DConstellationPainter oldDelegate) => true;
}

class _CurriculumTreeItem extends StatelessWidget {
  final CurriculumEntity node;
  final StudyProgramCurriculumController controller;
  final Function(CurriculumEntity) onEdit;
  final List<bool> ancestorIsLast;
  final bool isLast;

  const _CurriculumTreeItem({
    super.key,
    required this.node,
    required this.controller,
    required this.onEdit,
    required this.ancestorIsLast,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final isModule = node.type == CurriculumEntityType.module;
    final isUnit = node.type == CurriculumEntityType.learningUnit;
    final isContainer = isModule || isUnit;

    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textMain = Theme.of(context).colorScheme.onSurface;
    final Color textSub = Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

    final Color treeLineColor = isDark ? const Color(0xFF374151) : Colors.grey.shade300;
    final Color borderColor = isDark ? Colors.white.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.2);
    final Color primaryColor = Theme.of(context).primaryColor;

    final Color solidModuleBg = Color.alphaBlend(
      primaryColor.withOpacity(isDark ? 0.1 : 0.06),
      Theme.of(context).cardColor,
    );

    return Obx(() {
      controller.updateSignal.value;
      final isExpanded = controller.isExpanded(node.id);
      final double stepWidth = isDesktop ? 22.0 : 14.0;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: (ancestorIsLast.length + 1) * stepWidth,
                  child: CustomPaint(
                    painter: _TreeLinePainter(
                      ancestorIsLast: ancestorIsLast,
                      isLast: isLast,
                      lineColor: treeLineColor,
                      stepWidth: stepWidth,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: isContainer ? 6.0 : 4.0),
                    child: _buildNodeCard(
                      context,
                      isExpanded,
                      isContainer,
                      isModule,
                      isUnit,
                      textMain,
                      textSub,
                      borderColor,
                      solidModuleBg,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (isExpanded && isContainer)
            if (node.children.isEmpty)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: (ancestorIsLast.length + 2) * stepWidth,
                      child: CustomPaint(
                        painter: _TreeLinePainter(
                          ancestorIsLast: [...ancestorIsLast, isLast],
                          isLast: true,
                          lineColor: treeLineColor,
                          stepWidth: stepWidth,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8.0, top: 4.0),
                        child: Text(
                          AppHelper.translate('empty').toSentenceCase(),
                          style: TextStyle(
                            fontSize: 11,
                            color: textSub,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              ...node.children.asMap().entries.map((entry) {
                final childIndex = entry.key;
                final childNode = entry.value;
                final childIsLast = childIndex == node.children.length - 1;

                return _CurriculumTreeItem(
                  key: Key(childNode.id),
                  node: childNode,
                  controller: controller,
                  onEdit: onEdit,
                  ancestorIsLast: [...ancestorIsLast, isLast],
                  isLast: childIsLast,
                );
              }),
        ],
      );
    });
  }

  Widget _buildNodeCard(
    BuildContext context,
    bool isExpanded,
    bool isContainer,
    bool isModule,
    bool isUnit,
    Color textMain,
    Color textSub,
    Color borderColor,
    Color solidModuleBg,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (isContainer) {
            controller.toggleExpansion(node.id);
          } else {
            onEdit(node);
          }
        },
        borderRadius: BorderRadius.circular(10),
        hoverColor: textMain.withOpacity(0.02),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isContainer ? 12 : 8,
            vertical: isContainer ? 10 : 8,
          ),
          decoration: BoxDecoration(
            color: isModule ? solidModuleBg : (isUnit ? Theme.of(context).scaffoldBackgroundColor : Colors.transparent),
            borderRadius: BorderRadius.circular(10),
            border: isModule || isUnit ? Border.all(color: borderColor, width: 0.5) : null,
          ),
          child: Row(
            children: [
              _buildIcon(),
              SizedBox(width: isContainer ? 10 : 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      node.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isModule ? 12.5 : 11.5,
                        fontWeight: isModule ? FontWeight.w600 : (isUnit ? FontWeight.w500 : FontWeight.normal),
                        color: textMain.withOpacity(isModule ? 1 : 0.9),
                      ),
                    ),
                    if (!isContainer)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          AppHelper.translate(
                            Activity.activityTypeString(node.data.type) ?? 'task',
                          ).toTitleCase(),
                          style: TextStyle(
                            fontSize: 9,
                            color: textSub,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              _buildMenu(context, textSub, borderColor),
              if (isContainer) ...[
                const SizedBox(width: 2),
                AnimatedRotation(
                  turns: isExpanded ? 0.25 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    EvaIcons.arrowIosForward,
                    size: 14,
                    color: textSub,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIcon() {
    if (node.type == CurriculumEntityType.module) {
      return Icon(EvaIcons.cube, color: Colors.blue.shade400, size: 19);
    } else if (node.type == CurriculumEntityType.learningUnit) {
      return Icon(
        EvaIcons.bookOpenOutline,
        color: Colors.teal.shade400,
        size: 17,
      );
    } else {
      final type = Activity.activityTypeString(node.data.type) ?? 'task';
      Color c = Colors.grey;
      String icon = 'note_icon.svg';
      switch (type) {
        case 'lessonPlan':
          c = Colors.indigo.shade300;
          icon = 'lesson_plan_icon.svg';
          break;
        case 'textLesson':
          c = Colors.deepOrange.shade300;
          icon = 'summary_note_icon.svg';
          break;
        case 'readingMaterial':
          c = Colors.indigoAccent.shade200;
          icon = 'reading_activity_icon.svg';
          break;
        case 'youtubeVideo':
          c = Colors.red.shade300;
          icon = 'youtube_icon.svg';
          break;
        case 'quiz':
          c = Colors.pink.shade300;
          icon = 'quiz_maker_icon.svg';
          break;
        case 'task':
          c = Colors.purple.shade300;
          icon = 'task.svg';
          break;
        case 'slideDeck':
          c = Colors.blue.shade300;
          icon = 'slide_deck_icon.svg';
          break;
        case 'whiteboard':
          c = Colors.teal.shade300;
          icon = 'whiteboard.svg';
          break;
        case 'assignmentGrader':
          c = Colors.orange.shade300;
          icon = 'grading_icon.svg';
          break;
        default:
          c = Colors.grey.shade400;
          icon = 'note_icon.svg';
      }
      return SvgPicture.asset(
        'assets/images/vector/$icon',
        height: 17,
        color: c,
      );
    }
  }

  Widget _buildMenu(BuildContext context, Color textSub, Color borderColor) {
    final user = Get.find<UserController>().userData.value;
    final isOwner = (user?.id != null && controller.studyProgram.value?.userId == user?.id) || user?.role == 'admin';

    if (!isOwner) return const SizedBox.shrink();

    return SizedBox(
      width: 26,
      height: 26,
      child: PopupMenuButton<String>(
        icon: Icon(Remix.more_2_fill, size: 14, color: textSub),
        splashRadius: 16,
        padding: EdgeInsets.zero,
        color: Theme.of(context).cardColor,
        surfaceTintColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor),
        ),
        onSelected: (val) {
          if (val == 'edit') onEdit(node);
          if (val == 'up') controller.moveUp(node, context);
          if (val == 'down') controller.moveDown(node, context);
          if (val == 'delete') {
            AppDialog.show(
              context: context,
              title: AppHelper.translate('delete').toSentenceCase(),
              content: AppHelper.translate('delete_item_permanently_message'),
              confirmText: AppHelper.translate('delete').toTitleCase(),
              cancelText: AppHelper.translate('cancel').toTitleCase(),
              onConfirm: () => controller.deleteEntity(entity: node, context: context),
            );
          }
          if (val == 'generate_activities') {
            controller.generateActivitiesForUnit(node, context);
          }
        },
        itemBuilder: (context) => [
          if (node.type == CurriculumEntityType.learningUnit) ...[
            _buildPopupItem(
              'generate_activities',
              Remix.sparkling_line,
              AppHelper.translate('ai_generate_activities'),
              colorOverride: Colors.purple,
            ),
            PopupMenuDivider(height: 1, color: borderColor),
          ],
          _buildPopupItem(
            'edit',
            Remix.pencil_line,
            AppHelper.translate('edit'),
          ),
          PopupMenuDivider(height: 1, color: borderColor),
          _buildPopupItem(
            'up',
            Remix.arrow_up_line,
            AppHelper.translate('move_up'),
          ),
          _buildPopupItem(
            'down',
            Remix.arrow_down_line,
            AppHelper.translate('move_down'),
          ),
          PopupMenuDivider(height: 1, color: borderColor),
          _buildPopupItem(
            'delete',
            Remix.delete_bin_line,
            AppHelper.translate('delete'),
            isDestructive: true,
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _buildPopupItem(
    String value,
    IconData icon,
    String text, {
    bool isDestructive = false,
    Color? colorOverride,
  }) {
    final finalColor = isDestructive ? Colors.redAccent : (colorOverride ?? Colors.grey[600]);
    return PopupMenuItem(
      value: value,
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Icon(icon, size: 14, color: finalColor),
          const SizedBox(width: 10),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: finalColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _TreeLinePainter extends CustomPainter {
  final List<bool> ancestorIsLast;
  final bool isLast;
  final Color lineColor;
  final double stepWidth;

  _TreeLinePainter({
    required this.ancestorIsLast,
    required this.isLast,
    required this.lineColor,
    this.stepWidth = 24.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    final double halfStep = stepWidth / 2;
    final double halfHeight = size.height / 2;
    const double radius = 10.0;

    for (int i = 0; i < ancestorIsLast.length; i++) {
      if (!ancestorIsLast[i]) {
        double x = (i * stepWidth) + halfStep;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
    }

    double currentX = (ancestorIsLast.length * stepWidth) + halfStep;

    if (!isLast) {
      canvas.drawLine(
        Offset(currentX, 0),
        Offset(currentX, size.height),
        paint,
      );
      final path = Path()
        ..moveTo(currentX, halfHeight - radius)
        ..quadraticBezierTo(
          currentX,
          halfHeight,
          currentX + radius,
          halfHeight,
        )
        ..lineTo(size.width, halfHeight);
      canvas.drawPath(path, paint);
    } else {
      canvas.drawLine(
        Offset(currentX, 0),
        Offset(currentX, halfHeight - radius),
        paint,
      );
      final path = Path()
        ..moveTo(currentX, halfHeight - radius)
        ..quadraticBezierTo(
          currentX,
          halfHeight,
          currentX + radius,
          halfHeight,
        )
        ..lineTo(size.width, halfHeight);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AiThinkingOverlay extends StatefulWidget {
  final RxString loadingMessage;

  const _AiThinkingOverlay({required this.loadingMessage});

  @override
  State<_AiThinkingOverlay> createState() => _AiThinkingOverlayState();
}

class _AiThinkingOverlayState extends State<_AiThinkingOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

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
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.black.withOpacity(0.45),
      child: Center(
        child: Container(
          height: 240,
          width: 250,
          padding: const EdgeInsets.all(28),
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
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Remix.openai_fill,
                    size: 44,
                    color: Theme.of(context).primaryColor,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Obx(
                () => Text(
                  widget.loadingMessage.value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
