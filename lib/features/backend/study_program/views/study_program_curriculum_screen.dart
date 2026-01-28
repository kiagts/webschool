import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/shared_components/backend/widget/chip_button_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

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

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<StudyProgramCurriculumController>(tag: widget.studyProgramId)) {
        Get.delete<StudyProgramCurriculumController>(tag: widget.studyProgramId);
      }
    });
    super.dispose();
  }

  void _showCreateActivityDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        surfaceTintColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: EdgeInsets.all(kSpacing),
        titlePadding: const EdgeInsets.only(top: 24, left: 24, right: 24, bottom: 8),
        contentPadding: const EdgeInsets.only(left: 24, right: 24, bottom: 24, top: 8),
        title: Center(
          child: Column(
            children: [
              Text(
                AppHelper.translate('create_activity').toTitleCase(),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              // TRANSLATED KEY: select_activity_type_desc
              Text(
                AppHelper.translate('select_activity_type_desc'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).hintColor,
                  fontWeight: FontWeight.normal,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Divider(color: Theme.of(context).dividerColor.withOpacity(0.2)),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12.0,
                  runSpacing: 12.0,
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

      bgColor: Theme.of(context).cardColor,
      strokeColor: Theme.of(context).dividerColor.withOpacity(0.5),
      hoverStrokeColor: color,
      children: [
        SvgPicture.asset('assets/images/vector/$iconName', height: 20, color: color),
        const SizedBox(width: 8),
        Text(
          AppHelper.translate(category).replaceAll('_', ' ').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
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
    return Obx(
      () => Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          centerTitle: false,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppHelper.translate('manage_curriculum').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.bold)),
              if (controller.studyProgram.value != null) Text(controller.studyProgram.value!.name, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).hintColor)),
            ],
          ),
          elevation: 0,
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        ),
        body: controller.firstLoading.value
            ? _buildLoading()
            : ResponsiveBuilder(
                mobileBuilder: (context, constraints) => _buildContent(context, isMobile: true),
                desktopBuilder: (context, constraints) => Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: _buildContent(context, isMobile: false),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, {required bool isMobile}) {
    return RefreshIndicator(
      onRefresh: controller.loadEntities,
      child: Column(
        children: [
          const SizedBox(height: 16),
          _buildActionHeader(context, isMobile),
          const SizedBox(height: 24),
          Expanded(
            child: Obx(() {
              if (controller.roots.isEmpty) return _buildEmptyState();

              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 100),
                itemCount: controller.roots.length,
                itemBuilder: (context, index) {
                  return _CurriculumTreeItem(
                    key: Key(controller.roots[index].id),
                    node: controller.roots[index],
                    controller: controller,
                    onEdit: editEntity,
                    depth: 0,
                  );
                },
              );
            }),
          ),
        ],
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
      _buildHeaderBtn(AppHelper.translate('learning_activity').toTitleCase(), EvaIcons.activity, Colors.orange, _showCreateActivityDialog),
    ];

    if (isMobile) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: buttons.map((b) => Padding(padding: const EdgeInsets.only(right: 12), child: b)).toList(),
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
      borderRadius: BorderRadius.circular(10),
      hoverColor: color.withOpacity(0.08),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13),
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
          children: [
            Icon(EvaIcons.layersOutline, size: 60, color: Theme.of(context).dividerColor),
            const SizedBox(height: 16),
            Text(AppHelper.translate('no_curriculum_items_yet'), style: const TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 1000),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ListView.builder(
          padding: EdgeInsets.zero,
          itemCount: 8,
          itemBuilder: (_, index) {
            double indent = 0;
            if (index % 4 == 1) indent = 24;
            if (index % 4 > 1) indent = 48;

            return Shimmer.fromColors(
              baseColor: Theme.of(context).disabledColor.withOpacity(0.05),
              highlightColor: Theme.of(context).disabledColor.withOpacity(0.1),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: EdgeInsets.only(left: 16 + indent, right: 16),
                height: 40,
                child: Row(
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        height: 12,
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// --- Recursive Tree Widget ---

class _CurriculumTreeItem extends StatelessWidget {
  final CurriculumEntity node;
  final StudyProgramCurriculumController controller;
  final Function(CurriculumEntity) onEdit;
  final int depth;

  const _CurriculumTreeItem({
    super.key,
    required this.node,
    required this.controller,
    required this.onEdit,
    this.depth = 0,
  });

  @override
  Widget build(BuildContext context) {
    final isModule = node.type == CurriculumEntityType.module;
    final isUnit = node.type == CurriculumEntityType.learningUnit;
    final isContainer = isModule || isUnit;

    final double indent = depth * 24.0;

    return Obx(() {
      controller.updateSignal.value;
      final isExpanded = controller.isExpanded(node.id);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row
          InkWell(
            onTap: () {
              if (isContainer) controller.toggleExpansion(node.id);
            },
            child: Container(
              padding: EdgeInsets.only(left: 16 + indent, right: 16, top: 12, bottom: 12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.2))),
                color: isModule ? Theme.of(context).colorScheme.primary.withOpacity(0.04) : Colors.transparent,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 20,
                    child: isContainer
                        ? AnimatedRotation(
                            turns: isExpanded ? 0.25 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: Icon(EvaIcons.arrowIosForward, size: 16, color: Theme.of(context).hintColor),
                          )
                        : null,
                  ),
                  const SizedBox(width: 8),

                  _buildIcon(),
                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          node.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: isModule ? FontWeight.bold : (isUnit ? FontWeight.w600 : FontWeight.normal),
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(isModule ? 1 : 0.8),
                          ),
                        ),
                        if (!isContainer)
                          Text(
                            AppHelper.translate(Activity.activityTypeString(node.data.type) ?? 'task').toTitleCase(),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10, color: Theme.of(context).disabledColor),
                          ),
                      ],
                    ),
                  ),
                  _buildMenu(context),
                ],
              ),
            ),
          ),
          // Children
          if (isExpanded && isContainer)
            Stack(
              children: [
                Positioned(
                  left: 16 + indent + 10 + 20,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 1, color: Theme.of(context).dividerColor.withOpacity(0.15)),
                ),
                Column(
                  children: node.children.isEmpty
                      ? [
                          Padding(
                            padding: EdgeInsets.only(left: 16 + indent + 60, top: 8, bottom: 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                AppHelper.translate('empty').toSentenceCase(),
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).disabledColor),
                              ),
                            ),
                          ),
                        ]
                      : node.children
                            .map(
                              (child) => _CurriculumTreeItem(
                                key: Key(child.id),
                                node: child,
                                controller: controller,
                                onEdit: onEdit,
                                depth: depth + 1,
                              ),
                            )
                            .toList(),
                ),
              ],
            ),
        ],
      );
    });
  }

  Widget _buildIcon() {
    if (node.type == CurriculumEntityType.module) {
      return Icon(EvaIcons.cube, color: Colors.blue.shade400, size: 20);
    } else if (node.type == CurriculumEntityType.learningUnit) {
      return Icon(EvaIcons.bookOpenOutline, color: Colors.teal.shade400, size: 18);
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
      return SvgPicture.asset('assets/images/vector/$icon', height: 18, color: c);
    }
  }

  Widget _buildMenu(BuildContext context) {
    final user = Get.find<UserController>().userData.value;
    final isOwner = (user?.id != null && controller.studyProgram.value?.userId == user?.id) || user?.role == 'admin';

    if (!isOwner) return const SizedBox.shrink();

    return PopupMenuButton<String>(
      icon: Icon(Remix.more_2_fill, size: 16, color: Theme.of(context).hintColor),
      splashRadius: 18,
      padding: EdgeInsets.zero,
      color: Theme.of(context).cardColor,
      surfaceTintColor: Theme.of(context).cardColor,
      onSelected: (val) {
        if (val == 'edit') onEdit(node);
        if (val == 'up') controller.moveUp(node, context);
        if (val == 'down') controller.moveDown(node, context);
        if (val == 'delete') {
          AppDialog.show(
            context: context,
            title: AppHelper.translate('delete').toSentenceCase(),
            // TRANSLATED KEY: delete_item_permanently_message
            content: AppHelper.translate('delete_item_permanently_message'),
            confirmText: AppHelper.translate('delete').toTitleCase(),
            cancelText: AppHelper.translate('cancel').toTitleCase(),
            onConfirm: () => controller.deleteEntity(entity: node, context: context),
          );
        }
      },
      itemBuilder: (context) => [
        _buildPopupItem('edit', Remix.pencil_line, AppHelper.translate('edit')),
        PopupMenuDivider(height: 1, color: Theme.of(context).dividerColor),
        _buildPopupItem('up', Remix.arrow_up_line, AppHelper.translate('move_up')),
        _buildPopupItem('down', Remix.arrow_down_line, AppHelper.translate('move_down')),
        PopupMenuDivider(height: 1, color: Theme.of(context).dividerColor),
        _buildPopupItem('delete', Remix.delete_bin_line, AppHelper.translate('delete'), isDestructive: true),
      ],
    );
  }

  PopupMenuItem<String> _buildPopupItem(String value, IconData icon, String text, {bool isDestructive = false}) {
    return PopupMenuItem(
      value: value,
      height: 36,
      child: Row(
        children: [
          Icon(icon, size: 16, color: isDestructive ? Colors.red : Colors.grey[700]),
          const SizedBox(width: 12),
          Text(text, style: TextStyle(fontSize: 13, color: isDestructive ? Colors.red : null)),
        ],
      ),
    );
  }
}
