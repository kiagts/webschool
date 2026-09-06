// study_program_curriculum_screen.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/shared_components/backend/widget/chip_button_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/config/themes/app_decoration.dart';

// --- Feature Imports ---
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

import '../../../../models/curriculum/curriculum_entity.dart';
import '../controllers/study_program_curriculum_controller.dart';
import '../../learning_unit/views/learning_unit_form_screen.dart';
import '../../module/views/module_form_screen.dart';

class StudyProgramCurriculumScreen extends StatefulWidget {
  final String studyProgramId;
  const StudyProgramCurriculumScreen({super.key, required this.studyProgramId});

  @override
  State<StudyProgramCurriculumScreen> createState() => _StudyProgramCurriculumScreenState();
}

class _StudyProgramCurriculumScreenState extends State<StudyProgramCurriculumScreen> {
  StudyProgramCurriculumController get controller => Get.put(StudyProgramCurriculumController(widget.studyProgramId), tag: widget.studyProgramId);

  late Worker _aiWorker;
  bool _isDialogShowing = false;

  final Color _primarySoft = const Color(0xFF5B8DEF);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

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
              child: _AiThinkingOverlay(loadingMessage: controller.aiLoadingMessage),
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
      if (Get.isRegistered<StudyProgramCurriculumController>(tag: widget.studyProgramId)) {
        Get.delete<StudyProgramCurriculumController>(tag: widget.studyProgramId);
      }
    });
    super.dispose();
  }

  void _showAiPromptDialog() {
    controller.aiPromptController.clear();
    final hasSyllabus = (controller.studyProgram.value?.syllabusUrl ?? '').isNotEmpty;

    showDialog(
      context: context,
      // PERBAIKAN: Gunakan dialogContext di sini
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        surfaceTintColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.only(top: 24, left: 24, right: 24, bottom: 8),
        contentPadding: const EdgeInsets.only(left: 24, right: 24, bottom: 24, top: 16),
        title: Row(
          children: [
            Icon(Remix.magic_line, color: _primarySoft, size: 20),
            const SizedBox(width: 8),
            Text(
              AppHelper.translate("generate_ai_curriculum"),
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: _textMain),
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
                AppHelper.translate("ai_will_create_module_unit_framework_automatically"),
                style: TextStyle(color: _textSub, fontSize: 12),
              ),
              const SizedBox(height: 16),

              // === BAGIAN SILABUS (TOGGLE & PREVIEW) ===
              if (hasSyllabus)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isDark ? _scaffoldBg : const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Remix.file_pdf_line, color: Colors.redAccent, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                AppHelper.translate("use_attached_syllabus"),
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textMain),
                              ),
                            ],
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
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 38,
                        child: Obx(
                          () => OutlinedButton.icon(
                            onPressed: controller.isFetchingSyllabus.value
                                ? null
                                : () async {
                                    final success = await controller.extractSyllabusText(context);
                                    if (success) _showSyllabusPreviewDialog();
                                  },
                            icon: controller.isFetchingSyllabus.value ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: _primarySoft)) : const Icon(Remix.eye_line, size: 14),
                            label: Text(
                              controller.isFetchingSyllabus.value ? 'Memuat PDF...' : 'Preview Teks Silabus',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _textMain,
                              side: BorderSide(color: _borderColor),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      const Icon(Remix.information_line, color: Colors.orange, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppHelper.translate("no_pdf_syllabus_attached_ai_use_details"),
                          style: TextStyle(fontSize: 11, color: _textMain),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 16),
              TextFormField(
                controller: controller.aiPromptController,
                decoration: AppDecoration.customInputDecoration(context, hintText: 'Instruksi tambahan (misal: "Buatkan modul 12 minggu")', bgColor: _isDark ? _scaffoldBg : Colors.white),
                style: AppDecoration.inputTextStyle(context),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    height: 38,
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
                        icon: Icon(Remix.arrow_down_s_line, size: 16, color: _textSub),
                        dropdownColor: _cardBg,
                        items: ['Indonesian', 'English']
                            .map(
                              (lang) => DropdownMenuItem(
                                value: lang,
                                child: Text(lang, style: TextStyle(fontSize: 12, color: _textMain)),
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
                    height: 38,
                    child: DynamicButton(
                      onTap: () async {
                        // PERBAIKAN: Tutup menggunakan dialogContext
                        Navigator.pop(dialogContext);
                        // PERBAIKAN: Fungsi controller menggunakan state context yang aman
                        final success = await controller.generateCurriculumWithAi(context);
                        if (success) _showPreviewDialog();
                      },
                      backgroundColor: _primarySoft,
                      borderRadius: BorderRadius.circular(8),
                      builder: (isHovered) => Row(
                        children: [
                          const Icon(Remix.sparkling_line, color: Colors.white, size: 14),
                          const SizedBox(width: 6),
                          Text(
                            AppHelper.translate("generate_label"),
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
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
          AppHelper.translate("preview_extracted_syllabus"),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _textMain),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500, maxHeight: 400),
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
                controller.aiPdfContextText.value.isNotEmpty ? controller.aiPdfContextText.value : "Teks kosong atau tidak terbaca.",
                style: TextStyle(fontSize: 12, color: _textSub, height: 1.5),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              AppHelper.translate("close"),
              style: TextStyle(color: _textMain, fontSize: 13, fontWeight: FontWeight.w600),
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
      // PERBAIKAN: Gunakan dialogContext di sini
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        surfaceTintColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.all(24),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        actionsPadding: const EdgeInsets.all(24),
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.green.withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(Remix.check_line, color: Colors.green, size: 28),
            ),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate("curriculum_successfully_created"),
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18, color: _textMain),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              AppHelper.translate("review_curriculum_structure_before_saving"),
              style: TextStyle(color: _textSub, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500, maxHeight: 400),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: controller.generatedPreview.asMap().entries.map((entry) {
                final module = entry.value;
                final units = (module['learning_units'] as List<dynamic>?) ?? [];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: _isDark ? _scaffoldBg : const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderColor),
                  ),
                  child: ExpansionTile(
                    shape: const Border(),
                    leading: Icon(EvaIcons.cube, color: Colors.blue.shade400, size: 20),
                    title: Text(
                      module['title'] ?? 'Tanpa Judul',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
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
                          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                          leading: Icon(EvaIcons.bookOpenOutline, color: Colors.teal.shade400, size: 18),
                          title: Text(
                            unit['title'] ?? 'Tanpa Judul',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _textMain),
                          ),
                          subtitle: Text(unit['brief_description'] ?? '', style: TextStyle(fontSize: 11, color: _textSub)),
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
              // PERBAIKAN: Tutup menggunakan dialogContext
              Navigator.pop(dialogContext);
            },
            child: Text(AppHelper.translate("discard_label"), style: TextStyle(color: Colors.redAccent, fontSize: 13)),
          ),
          Obx(
            () => DynamicButton(
              onTap: () async {
                // PERBAIKAN: Fungsi ini tetap menggunakan screen `context` utama
                await controller.saveGeneratedCurriculum(context);
                // PERBAIKAN: Tutup menggunakan dialogContext
                if (mounted) Navigator.pop(dialogContext);
              },
              isLoading: controller.isLoading.value,
              backgroundColor: _primarySoft,
              borderRadius: BorderRadius.circular(8),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              builder: (isHovered) => Text(
                AppHelper.translate("save_to_curriculum"),
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: EdgeInsets.all(kSpacing),
        titlePadding: const EdgeInsets.only(top: 24, left: 24, right: 24, bottom: 8),
        contentPadding: const EdgeInsets.only(left: 24, right: 24, bottom: 24, top: 8),
        title: Center(
          child: Column(
            children: [
              Text(
                AppHelper.translate('create_activity').toTitleCase(),
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: _textMain),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                AppHelper.translate('select_activity_type_desc'),
                style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.normal),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Divider(color: _borderColor, height: 1),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10.0,
                  runSpacing: 10.0,
                  alignment: WrapAlignment.center,
                  children: [
                    _buildTypeOption('lessonPlan', 'lesson_plan_icon.svg', Colors.indigo),
                    _buildTypeOption('textLesson', 'summary_note_icon.svg', Colors.deepOrange),
                    _buildTypeOption('readingMaterial', 'reading_activity_icon.svg', Colors.indigoAccent),
                    _buildTypeOption('youtubeVideo', 'youtube_icon.svg', Colors.red),
                    _buildTypeOption('quiz', 'quiz_maker_icon.svg', Colors.pink),
                    _buildTypeOption('task', 'task.svg', Colors.purple),
                    _buildTypeOption('slideDeck', 'slide_deck_icon.svg', Colors.blue),
                    _buildTypeOption('whiteboard', 'whiteboard.svg', Colors.teal),
                    _buildTypeOption('assignmentGrader', 'grading_icon.svg', Colors.orange),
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
        SvgPicture.asset('assets/images/vector/$iconName', height: 16, color: color),
        const SizedBox(width: 8),
        Text(
          AppHelper.translate(category).replaceAll('_', ' ').toTitleCase(),
          style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11, color: _textMain),
        ),
      ],
    );
  }

  void _gotoCreateActivity({required String category, Activity? activity}) {
    Widget widgetData = TaskFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
    switch (category) {
      case 'quiz':
        widgetData = QuizFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case 'textLesson':
        widgetData = TextLessonFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case 'readingMaterial':
        widgetData = ReadingMaterialFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case 'youtubeVideo':
        widgetData = YoutubeVideoFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case 'lessonPlan':
        widgetData = LessonPlanFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case 'slideDeck':
        widgetData = SlideDeckFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case 'assignmentGrader':
        widgetData = AssignmentGraderFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case 'whiteboard':
        widgetData = WhiteboardFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
    }
    AppRoutes.pushGlobalScreen(child: widgetData, type: TransitionType.slideFromBottom).then((_) => controller.loadEntities());
  }

  void editEntity(CurriculumEntity entity) {
    if (entity.type == CurriculumEntityType.module) {
      AppRoutes.pushGlobalScreen(
        child: ModuleFormScreen(studyProgramId: widget.studyProgramId, moduleId: entity.data.id),
        type: TransitionType.slideFromBottom,
      ).then((_) => controller.loadEntities());
    } else if (entity.type == CurriculumEntityType.learningUnit) {
      AppRoutes.pushGlobalScreen(
        child: LearningUnitFormScreen(studyProgramId: widget.studyProgramId, learningUnitId: entity.data.id),
        type: TransitionType.slideFromBottom,
      ).then((_) => controller.loadEntities());
    } else if (entity.type == CurriculumEntityType.activity) {
      _gotoCreateActivity(category: Activity.activityTypeString(entity.data.type) ?? 'task', activity: entity.data);
    }
  }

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
          title: Text(
            AppHelper.translate('manage_curriculum').toUpperCase(),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
          ),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  if (isDesktop && !_isDark) BoxShadow(color: _primarySoft.withOpacity(0.1), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
                ],
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: Column(
                  children: [
                    // Sticky Header: Action Buttons
                    Padding(
                      padding: EdgeInsets.fromLTRB(isDesktop ? 24 : 12, 16, isDesktop ? 24 : 12, 12),
                      child: _buildActionHeader(context, !isDesktop),
                    ),
                    Divider(height: 1, color: _borderColor),

                    // Main Scrollable List
                    Expanded(
                      child: controller.firstLoading.value
                          ? _buildLoading()
                          : RefreshIndicator(
                              onRefresh: controller.loadEntities,
                              color: _primarySoft,
                              backgroundColor: _cardBg,
                              child: Obx(() {
                                if (controller.roots.isEmpty) return _buildEmptyState();

                                return ListView.builder(
                                  padding: EdgeInsets.fromLTRB(isDesktop ? 24 : 12, 16, isDesktop ? 24 : 12, 100),
                                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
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

  Widget _buildActionHeader(BuildContext context, bool isMobile) {
    final buttons = [
      _buildHeaderBtn(
        AppHelper.translate('module').toTitleCase(),
        EvaIcons.cube,
        Colors.blue,
        () => AppRoutes.pushGlobalScreen(
          child: ModuleFormScreen(studyProgramId: widget.studyProgramId),
          type: TransitionType.slideFromBottom,
        ).then((_) => controller.loadEntities()),
      ),
      _buildHeaderBtn(
        AppHelper.translate('learning_unit').toTitleCase(),
        EvaIcons.bookOpen,
        Colors.teal,
        () => AppRoutes.pushGlobalScreen(
          child: LearningUnitFormScreen(studyProgramId: widget.studyProgramId),
          type: TransitionType.slideFromBottom,
        ).then((_) => controller.loadEntities()),
      ),
      _buildHeaderBtn(
        AppHelper.translate('learning_activity').toTitleCase(),
        EvaIcons.activity,
        Colors.orange,
        _showCreateActivityDialog,
      ),
      // --- AI Button Tambahan ---
      _buildHeaderBtn(
        'AI Generate',
        Remix.sparkling_line,
        Colors.purple,
        _showAiPromptDialog,
      ),
    ];

    if (isMobile) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: buttons.map((b) => Padding(padding: const EdgeInsets.only(right: 8), child: b)).toList(),
        ),
      );
    } else {
      return Row(
        children: buttons.map((b) => Padding(padding: const EdgeInsets.only(right: 12), child: b)).toList(),
      );
    }
  }

  Widget _buildHeaderBtn(String label, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      hoverColor: color.withOpacity(0.08),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 11),
            ),
          ],
        ),
      ),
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
              decoration: BoxDecoration(color: _borderColor, shape: BoxShape.circle),
              child: Icon(EvaIcons.layersOutline, size: 40, color: _textSub),
            ),
            const SizedBox(height: 16),
            Text(
              AppHelper.translate('no_curriculum_items_yet'),
              style: TextStyle(color: _textSub, fontSize: 12, fontWeight: FontWeight.w500),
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
      itemCount: 8,
      itemBuilder: (_, index) {
        double indent = 0;
        if (index % 4 == 1) indent = 24;
        if (index % 4 > 1) indent = 48;

        return Shimmer.fromColors(
          baseColor: _isDark ? const Color(0xFF262837) : Colors.grey.shade100,
          highlightColor: _isDark ? const Color(0xFF35384B) : Colors.grey.shade200,
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: EdgeInsets.only(left: 12 + indent, right: 12),
            height: 36,
            child: Row(
              children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 10,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// =====================================================================
// MODERN CURRICULUM TREE DENGAN CUSTOM PAINTER
// =====================================================================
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

    final Color solidModuleBg = Color.alphaBlend(primaryColor.withOpacity(isDark ? 0.1 : 0.06), Theme.of(context).cardColor);

    return Obx(() {
      controller.updateSignal.value;
      final isExpanded = controller.isExpanded(node.id);
      final double stepWidth = isDesktop ? 24.0 : 16.0;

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
                    padding: EdgeInsets.only(bottom: isContainer ? 8.0 : 4.0),
                    child: _buildNodeCard(context, isExpanded, isContainer, isModule, isUnit, textMain, textSub, borderColor, solidModuleBg),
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
                          style: TextStyle(fontSize: 11, color: textSub, fontStyle: FontStyle.italic),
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

  Widget _buildNodeCard(BuildContext context, bool isExpanded, bool isContainer, bool isModule, bool isUnit, Color textMain, Color textSub, Color borderColor, Color solidModuleBg) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (isContainer) controller.toggleExpansion(node.id);
        },
        borderRadius: BorderRadius.circular(10),
        hoverColor: textMain.withOpacity(0.02),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: isContainer ? 14 : 8, vertical: isContainer ? 12 : 8),
          decoration: BoxDecoration(
            color: isModule ? solidModuleBg : (isUnit ? Theme.of(context).scaffoldBackgroundColor : Colors.transparent),
            borderRadius: BorderRadius.circular(10),
            border: isModule || isUnit ? Border.all(color: borderColor, width: 0.5) : null,
          ),
          child: Row(
            children: [
              _buildIcon(),
              SizedBox(width: isContainer ? 12 : 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      node.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isModule ? 13 : 12,
                        fontWeight: isModule ? FontWeight.w600 : (isUnit ? FontWeight.w500 : FontWeight.normal),
                        color: textMain.withOpacity(isModule ? 1 : 0.9),
                      ),
                    ),
                    if (!isContainer)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          AppHelper.translate(Activity.activityTypeString(node.data.type) ?? 'task').toTitleCase(),
                          style: TextStyle(fontSize: 9, color: textSub, fontWeight: FontWeight.w500),
                        ),
                      ),
                  ],
                ),
              ),
              _buildMenu(context, textSub, borderColor),
              if (isContainer) ...[
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: isExpanded ? 0.25 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(EvaIcons.arrowIosForward, size: 14, color: textSub),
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
      return Icon(EvaIcons.cube, color: Colors.blue.shade400, size: 22);
    } else if (node.type == CurriculumEntityType.learningUnit) {
      return Icon(EvaIcons.bookOpenOutline, color: Colors.teal.shade400, size: 20);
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
      return SvgPicture.asset('assets/images/vector/$icon', height: 20, color: c);
    }
  }

  Widget _buildMenu(BuildContext context, Color textSub, Color borderColor) {
    final user = Get.find<UserController>().userData.value;
    final isOwner = (user?.id != null && controller.studyProgram.value?.userId == user?.id) || user?.role == 'admin';

    if (!isOwner) return const SizedBox.shrink();

    return PopupMenuButton<String>(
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
          _buildPopupItem('generate_activities', Remix.sparkling_line, 'AI Generate Activities', colorOverride: Colors.purple),
          PopupMenuDivider(height: 1, color: borderColor),
        ],
        _buildPopupItem('edit', Remix.pencil_line, AppHelper.translate('edit')),
        PopupMenuDivider(height: 1, color: borderColor),
        _buildPopupItem('up', Remix.arrow_up_line, AppHelper.translate('move_up')),
        _buildPopupItem('down', Remix.arrow_down_line, AppHelper.translate('move_down')),
        PopupMenuDivider(height: 1, color: borderColor),
        _buildPopupItem('delete', Remix.delete_bin_line, AppHelper.translate('delete'), isDestructive: true),
      ],
    );
  }

  PopupMenuItem<String> _buildPopupItem(String value, IconData icon, String text, {bool isDestructive = false, Color? colorOverride}) {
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
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: finalColor),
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

  _TreeLinePainter({required this.ancestorIsLast, required this.isLast, required this.lineColor, this.stepWidth = 24.0});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    final double halfStep = stepWidth / 2;
    final double halfHeight = size.height / 2;
    final double radius = 10.0;

    for (int i = 0; i < ancestorIsLast.length; i++) {
      if (!ancestorIsLast[i]) {
        double x = (i * stepWidth) + halfStep;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
    }

    double currentX = (ancestorIsLast.length * stepWidth) + halfStep;

    if (!isLast) {
      canvas.drawLine(Offset(currentX, 0), Offset(currentX, size.height), paint);
      final path = Path()
        ..moveTo(currentX, halfHeight - radius)
        ..quadraticBezierTo(currentX, halfHeight, currentX + radius, halfHeight)
        ..lineTo(size.width, halfHeight);
      canvas.drawPath(path, paint);
    } else {
      canvas.drawLine(Offset(currentX, 0), Offset(currentX, halfHeight - radius), paint);
      final path = Path()
        ..moveTo(currentX, halfHeight - radius)
        ..quadraticBezierTo(currentX, halfHeight, currentX + radius, halfHeight)
        ..lineTo(size.width, halfHeight);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// === KOMPONEN OVERLAY UNTUK ANIMASI AI ===
class _AiThinkingOverlay extends StatefulWidget {
  final RxString loadingMessage;

  const _AiThinkingOverlay({super.key, required this.loadingMessage});

  @override
  State<_AiThinkingOverlay> createState() => _AiThinkingOverlayState();
}

class _AiThinkingOverlayState extends State<_AiThinkingOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat(reverse: true);
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(CurvedAnimation(parent: _animController, curve: Curves.easeInOut));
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
      color: Colors.black.withOpacity(0.4),
      child: Center(
        child: Container(
          height: 250,
          width: 250,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 20, spreadRadius: 5)],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(Remix.openai_fill, size: 48, color: Theme.of(context).primaryColor),
                ),
              ),
              const SizedBox(height: 24),
              Obx(
                () => Text(
                  widget.loadingMessage.value,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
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
