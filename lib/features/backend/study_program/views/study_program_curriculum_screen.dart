import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/routes/app_routes.dart';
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
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/package/flutter_fancy_tree_view/flutter_fancy_tree_view2.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:skulhub/shared_components/backend/widget/chip_button_widget.dart';
import '../../../../models/curriculum_entity.dart';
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
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<StudyProgramCurriculumController>(tag: widget.studyProgramId);
    });
  }

  void _showCreateActivityDialog() {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        contentPadding: const EdgeInsets.all(25),
        insetPadding: const EdgeInsets.all(15),
        backgroundColor: Theme.of(context).cardColor,
        title: Center(
          child: Text(
            AppHelper.translate('create_activity').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        surfaceTintColor: Theme.of(context).cardColor,
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        AppHelper.translate('activity_types').toUpperCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 10),
                      Flexible(child: Divider(color: Theme.of(context).colorScheme.outline.withOpacity(0.1))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8.0,
                    runSpacing: 8.0,
                    children: [
                      _buildCategoryButton(
                        dialogContext,
                        'assets/images/vector/lesson_plan_icon.svg',
                        'lessonPlan',
                        Colors.indigo,
                      ),
                      _buildCategoryButton(
                        dialogContext,
                        'assets/images/vector/summary_note_icon.svg',
                        'textLesson',
                        Colors.deepOrange,
                      ),
                      _buildCategoryButton(
                        dialogContext,
                        'assets/images/vector/reading_activity_icon.svg',
                        'readingMaterial',
                        Colors.indigoAccent,
                      ),
                      _buildCategoryButton(
                        dialogContext,
                        'assets/images/vector/youtube_icon.svg',
                        'youtubeVideo',
                        Colors.red,
                      ),
                      _buildCategoryButton(
                        dialogContext,
                        'assets/images/vector/quiz_maker_icon.svg',
                        'quiz',
                        Colors.pink,
                      ),
                      _buildCategoryButton(
                        dialogContext,
                        'assets/images/vector/task.svg',
                        'task',
                        Colors.purple,
                      ),
                      _buildCategoryButton(dialogContext, 'assets/images/vector/slide_deck_icon.svg', 'slideDeck', Colors.blue),
                      _buildCategoryButton(dialogContext, 'assets/images/vector/whiteboard.svg', 'whiteboard', Colors.greenAccent),
                      _buildCategoryButton(dialogContext, 'assets/images/vector/grading_icon.svg', 'assignmentGrader', Colors.orange),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryButton(BuildContext dialogContext, String icon, String category, Color color) {
    return ChipButtonWidget(
      onTap: () {
        Navigator.pop(dialogContext);
        _gotoCreateActivity(category: category);
      },
      hoverStrokeColor: color,
      strokeColor: color,
      bgColor: color.withOpacity(0.05),
      children: [
        Container(
          width: 30,
          height: 30,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color),
          ),
          child: SvgPicture.asset(
            icon,
            semanticsLabel: category,
            height: 18,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          AppHelper.translate(category).replaceAll('_', ' ').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }

  void _gotoCreateActivity({required String category, Activity? activity}) {
    Widget? widgetData;
    switch (category) {
      case ('task'):
        widgetData = TaskFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case ('quiz'):
        widgetData = QuizFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case ('textLesson'):
        widgetData = TextLessonFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case ('readingMaterial'):
        widgetData = ReadingMaterialFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case ('youtubeVideo'):
        widgetData = YoutubeVideoFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case ('lessonPlan'):
        widgetData = LessonPlanFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case ('slideDeck'):
        widgetData = SlideDeckFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case ('assignmentGrader'):
        widgetData = AssignmentGraderFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      case ('whiteboard'):
        widgetData = WhiteboardFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
      default:
        widgetData = TaskFormScreen(studyProgramId: widget.studyProgramId, activity: activity);
        break;
    }
    AppRoutes.pushGlobalScreen(
      child: widgetData,
      type: TransitionType.slideFromBottom,
    ).then((_) => controller.loadEntities());
  }

  void editEntity(CurriculumEntity entity) {
    final data = entity.data;
    final type = entity.type;
    switch (type) {
      case CurriculumEntityType.module:
        AppRoutes.pushGlobalScreen(
          child: ModuleFormScreen(studyProgramId: widget.studyProgramId, moduleId: data.id),
          type: TransitionType.slideFromBottom,
        ).then((_) => controller.loadEntities());
        break;
      case CurriculumEntityType.learningUnit:
        AppRoutes.pushGlobalScreen(
          child: LearningUnitFormScreen(studyProgramId: widget.studyProgramId, learningUnitId: data.id),
          type: TransitionType.slideFromBottom,
        ).then((_) => controller.loadEntities());
        break;
      case CurriculumEntityType.activity:
        String category = Activity.activityTypeString(data.type) ?? 'task';
        _gotoCreateActivity(category: category, activity: data);
        break;

      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('manage_curriculum').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: controller.firstLoading.value || !controller.firestoreRefs.isInitialized.value
            ? SingleChildScrollView(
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
                    child: _buildShimmerPlaceholder(context),
                  ),
                ),
              )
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
                    child: Obx(
                      () => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            spacing: 5,
                            children: [
                              DynamicButton(
                                onTap: () {
                                  AppRoutes.pushGlobalScreen(
                                    child: ModuleFormScreen(studyProgramId: widget.studyProgramId),
                                    type: TransitionType.slideFromBottom,
                                  ).then((_) => controller.loadEntities());
                                },
                                builder: (isHovered) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(EvaIcons.cubeOutline, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text(
                                      AppHelper.translate('add_module').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white, fontSize: 12),
                                    ),
                                  ],
                                ),
                                backgroundColor: Colors.blue,
                                hoverColor: Colors.blue.withOpacity(0.8),
                              ),
                              DynamicButton(
                                onTap: () {
                                  AppRoutes.pushGlobalScreen(
                                    child: LearningUnitFormScreen(studyProgramId: widget.studyProgramId),
                                    type: TransitionType.slideFromBottom,
                                  ).then((_) => controller.loadEntities());
                                },
                                builder: (isHovered) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(EvaIcons.bookOutline, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text(
                                      AppHelper.translate('add_unit').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white, fontSize: 12),
                                    ),
                                  ],
                                ),
                                backgroundColor: Colors.green,
                                hoverColor: Colors.green.withOpacity(0.8),
                              ),
                              DynamicButton(
                                onTap: _showCreateActivityDialog,
                                builder: (isHovered) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(EvaIcons.activityOutline, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text(
                                      AppHelper.translate('add_activity').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white, fontSize: 12),
                                    ),
                                  ],
                                ),
                                backgroundColor: Colors.orange,
                                hoverColor: Colors.orange.withOpacity(0.8),
                              ),
                            ],
                          ),
                          SizedBox(height: kSpacing * 2),
                          controller.roots.isEmpty
                              ? Center(
                                  child: Text(
                                    AppHelper.translate('no_curriculum_items').toSentenceCase(),
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                    ),
                                  ),
                                )
                              : DefaultIndentGuide(
                                  guide: IndentGuide.connectingLines(
                                    indent: 20,
                                    color: Theme.of(context).colorScheme.outline.withOpacity(0.5),
                                    thickness: 1,
                                    origin: 0.6,
                                    strokeCap: StrokeCap.round,
                                  ),
                                  child: AnimatedTreeView<CurriculumEntity>(
                                    treeController: controller.treeController,
                                    shrinkWrap: true,
                                    nodeBuilder: (BuildContext context, TreeEntry<CurriculumEntity> entry) {
                                      return _buildNodeTile(
                                        context,
                                        entry,
                                        onFolderPressed: () => controller.treeController.toggleExpansion(entry.node),
                                      );
                                    },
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

  Widget _buildNodeTile(BuildContext context, TreeEntry<CurriculumEntity> entry, {VoidCallback? onFolderPressed}) {
    return TreeIndentation(
      entry: entry,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          splashColor: Colors.transparent,
          hoverColor: Colors.transparent,
          onTap: onFolderPressed,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: 6),
              _getNodeIcon(entry),
              const SizedBox(width: 8.0),
              Expanded(
                child: Row(
                  crossAxisAlignment: entry.node.level == NodeLevel.level3 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.node.title,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                            fontWeight: entry.node.level == NodeLevel.level3 ? FontWeight.w500 : FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (entry.node.level == NodeLevel.level3) ...[
                          Row(
                            children: [
                              _getActivityIcon(Activity.activityTypeString(entry.node.data.type) ?? 'task'),
                              const SizedBox(width: 2),
                              Text(
                                AppHelper.translate(Activity.activityTypeString(entry.node.data.type) ?? 'task').toTitleCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11, fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (entry.node.level != NodeLevel.root) ...[
                SizedBox(width: 6),
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'edit') {
                      editEntity(entry.node);
                    } else if (value == 'delete') {
                      AppDialog.show(
                        context: context,
                        title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                        content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                        confirmText: AppHelper.translate('yes').toSentenceCase(),
                        cancelText: AppHelper.translate('cancel').toSentenceCase(),
                        onConfirm: () async {
                          bool success = await controller.deleteEntity(entity: entry.node, context: context);
                          if (success) {
                            AppSnackbar.success(context, AppHelper.translate('${entry.node.type}_deleted').toSentenceCase());
                          } else {
                            AppSnackbar.error(context, AppHelper.translate('error_deleting_${entry.node.type}').toSentenceCase());
                          }
                        },
                      );
                    } else if (value == 'move_up') {
                      await controller.moveUp(entry.node, context);
                    } else if (value == 'move_down') {
                      await controller.moveDown(entry.node, context);
                    }
                  },
                  itemBuilder: (context) {
                    final currentUser = Get.find<UserController>().userData.value;
                    List<PopupMenuItem<String>> items = [];
                    if (currentUser?.role == 'admin') {
                      items.addAll([
                        PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              const Icon(Remix.pencil_line, size: 20, color: Colors.orange),
                              const SizedBox(width: 8),
                              Text(AppHelper.translate('edit').toSentenceCase()),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              const Icon(Remix.delete_bin_4_line, size: 20, color: Colors.red),
                              const SizedBox(width: 8),
                              Text(AppHelper.translate('delete').toSentenceCase()),
                            ],
                          ),
                        ),
                      ]);
                      if (entry.node.type != CurriculumEntityType.studyProgram) {
                        items.addAll([
                          PopupMenuItem(
                            value: 'move_up',
                            child: Row(
                              children: [
                                const Icon(Remix.arrow_up_s_line, size: 20, color: Colors.blue),
                                const SizedBox(width: 8),
                                Text(AppHelper.translate('move_up').toSentenceCase()),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'move_down',
                            child: Row(
                              children: [
                                const Icon(Remix.arrow_down_s_line, size: 20, color: Colors.blue),
                                const SizedBox(width: 8),
                                Text(AppHelper.translate('move_down').toSentenceCase()),
                              ],
                            ),
                          ),
                        ]);
                      }
                    }
                    return items;
                  },
                  icon: Icon(EvaIcons.moreVertical, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _getNodeIcon(TreeEntry<CurriculumEntity> entry) {
    switch (entry.node.level) {
      case NodeLevel.root:
        return Icon(
          entry.isExpanded ? EvaIcons.bookOpenOutline : EvaIcons.bookOpen,
          color: Colors.purple,
          size: 36,
        );
      case NodeLevel.level1:
        return Icon(
          size: 28,
          entry.isExpanded ? EvaIcons.cubeOutline : EvaIcons.cube,
          color: Colors.blue,
        );
      case NodeLevel.level2:
        return Icon(
          entry.isExpanded ? EvaIcons.bookOutline : EvaIcons.book,
          color: Colors.green,
          size: 24,
        );
      case NodeLevel.level3:
        return Icon(
          size: 20,
          entry.isExpanded ? EvaIcons.activityOutline : EvaIcons.activity,
          color: Colors.orange,
        );
    }
  }

  Widget _getActivityIcon(String category) {
    String icon;
    Color color;
    switch (category) {
      case 'lessonPlan':
        icon = 'assets/images/vector/lesson_plan_icon.svg';
        break;
      case 'textLesson':
        icon = 'assets/images/vector/summary_note_icon.svg';
        break;
      case 'readingMaterial':
        icon = 'assets/images/vector/reading_activity_icon.svg';
        break;
      case 'youtubeVideo':
        icon = 'assets/images/vector/youtube_icon.svg';
        break;
      case 'quiz':
        icon = 'assets/images/vector/quiz_maker_icon.svg';
        break;
      case 'task':
        icon = 'assets/images/vector/task.svg';
        break;
      case 'slideDeck':
        icon = 'assets/images/vector/slide_deck_icon.svg';
        break;
      case 'assignmentGrader':
        icon = 'assets/images/vector/grading_icon.svg';
        break;
      case 'whiteboard':
        icon = 'assets/images/vector/whiteboard.svg';
        break;
      default:
        icon = 'assets/images/vector/note_icon.svg';
        break;
    }
    return SvgPicture.asset(
      icon,
      semanticsLabel: category,
      height: 20,
      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
    );
  }

  Widget _buildShimmerPlaceholder(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
      highlightColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
      child: Column(
        children: List.generate(
          3,
          (index) => Container(
            margin: EdgeInsets.only(bottom: 12, left: 8.0 * index, right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(8),
            ),
            height: 60,
          ),
        ),
      ),
    );
  }
}
