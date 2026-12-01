// study_program_curriculum_screen.dart
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/config/themes/app_theme.dart';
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

class _StudyProgramCurriculumScreenState extends State<StudyProgramCurriculumScreen> {
  StudyProgramCurriculumController get controller => Get.put(
    StudyProgramCurriculumController(widget.studyProgramId),
    tag: widget.studyProgramId,
  );

  late Worker _aiWorker;
  bool _isDialogShowing = false;

  Color get _primarySoft => AppTheme.primary(context);

  bool get _isDark => AppTheme.isDark(context);
  Color get _cardBg => AppTheme.cardBg(context);
  Color get _scaffoldBg => AppTheme.subtleBg(context);
  Color get _borderColor => AppTheme.borderColor(context);
  Color get _textMain => AppTheme.textMain(context);
  Color get _textSub => AppTheme.textSub(context);

  bool get _isOwner {
    final user = Get.find<UserController>().userData.value;
    return (user?.id != null && controller.studyProgram.value?.userId == user?.id) || user?.role == 'admin';
  }

  @override
  void initState() {
    super.initState();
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
                    color: _isDark ? _scaffoldBg : AppTheme.subtleBg(context),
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
              color: _isDark ? _scaffoldBg : AppTheme.subtleBg(context),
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
                    color: _isDark ? _scaffoldBg : AppTheme.subtleBg(context),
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
      bgColor: _isDark ? _scaffoldBg : AppTheme.subtleBg(context),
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
                      child: Obx(() => _buildCompactControlBar(context, !isDesktop)),
                    ),
                    Divider(height: 1, color: _borderColor),

                    // 2. CLEAN MINIMALIST SUMMARY STRIP (NO 3D / NO SWIPE)
                    Obx(() {
                      if (controller.firstLoading.value || controller.roots.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return _buildCurriculumSummaryStrip(isDesktop);
                    }),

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
                                if (controller.layoutMode.value == 'tree') {
                                  return _buildClassicTreeWorkspace(isDesktop);
                                }
                                return _buildModularBoardWorkspace(isDesktop);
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
        color: _primarySoft,
        onTap: () => AppRoutes.pushGlobalScreen(
          child: ModuleFormScreen(studyProgramId: widget.studyProgramId),
          type: TransitionType.slideFromBottom,
        ).then((_) => controller.loadEntities()),
      ),
      _buildSimpleDockBtn(
        label: AppHelper.translate('learning_unit').toTitleCase(),
        icon: EvaIcons.bookOpen,
        color: AppTheme.successColor,
        onTap: () => AppRoutes.pushGlobalScreen(
          child: LearningUnitFormScreen(studyProgramId: widget.studyProgramId),
          type: TransitionType.slideFromBottom,
        ).then((_) => controller.loadEntities()),
      ),
      _buildSimpleDockBtn(
        label: AppHelper.translate('activity').toTitleCase(),
        icon: EvaIcons.activity,
        color: AppTheme.warningColor,
        onTap: _showCreateActivityDialog,
      ),
      _buildSimpleDockBtn(
        label: AppHelper.translate('ai_generate'),
        icon: Remix.sparkling_line,
        color: AppTheme.purple,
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
            label: AppHelper.translate('tree_view'),
            icon: Remix.node_tree,
            isActive: controller.layoutMode.value == 'tree',
            onTap: () => controller.layoutMode.value = 'tree',
          ),
        ],
      ),
    );

    final expandCollapseBtn = true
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
                if (true) ...[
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
            if (true) ...[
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
  // 2. CLEAN MINIMALIST CURRICULUM SUMMARY STRIP
  // =====================================================================
  Widget _buildCurriculumSummaryStrip(bool isDesktop) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? 24 : 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        border: Border(bottom: BorderSide(color: _borderColor)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildMiniStatBadge(
              '${controller.totalModulesCount} ${AppHelper.translate('modules')}',
              _primarySoft,
            ),
            const SizedBox(width: 8),
            _buildMiniStatBadge(
              '${controller.totalUnitsCount} ${AppHelper.translate('units_short')}',
              AppTheme.successColor,
            ),
            const SizedBox(width: 8),
            _buildMiniStatBadge(
              '${controller.totalActivitiesCount} ${AppHelper.translate('activities')}',
              AppTheme.warningColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniStatBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: color.withOpacity(_isDark ? 0.16 : 0.09),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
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
          color: _isDark ? AppTheme.subtleBg(context) : _scaffoldBg.withOpacity(0.55),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isExpanded ? _primarySoft.withOpacity(0.28) : _borderColor,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Clean Module Header: Give Title Plenty of Width!
            InkWell(
              onTap: () {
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
                  color: AppTheme.successColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  EvaIcons.bookOpenOutline,
                  color: AppTheme.successColor,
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
          baseColor: _isDark ? AppTheme.cardBg(context) : Colors.grey.shade100,
          highlightColor: _isDark ? AppTheme.borderColor(context) : Colors.grey.shade200,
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

    final Color treeLineColor = isDark ? AppTheme.borderColor(context) : Colors.grey.shade300;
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
