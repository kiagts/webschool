import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:flutter_fancy_tree_view2/flutter_fancy_tree_view2.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../../models/curriculum_entity.dart';
import '../controllers/study_program_detail_controller.dart';

class StudyProgramDetailScreen extends StatefulWidget {
  final String studyProgramId;

  const StudyProgramDetailScreen({super.key, required this.studyProgramId});

  @override
  State<StudyProgramDetailScreen> createState() => _StudyProgramDetailScreenState();
}

class _StudyProgramDetailScreenState extends State<StudyProgramDetailScreen> {
  StudyProgramDetailController get controller => Get.put(StudyProgramDetailController(widget.studyProgramId), tag: widget.studyProgramId);

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<StudyProgramDetailController>(tag: widget.studyProgramId);
    });
  }

  Widget _buildNodeTile(BuildContext context, TreeEntry<CurriculumEntity> entry, {VoidCallback? onFolderPressed}) {
    return TreeIndentation(
      entry: entry,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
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
                child: Column(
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
                    if (entry.node.briefDescription != null && entry.node.briefDescription!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        entry.node.briefDescription!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (entry.node.level == NodeLevel.level3) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          _getActivityIcon(Activity.activityTypeString(entry.node.data.type) ?? 'task'),
                          const SizedBox(width: 2),
                          Text(
                            AppHelper.translate(Activity.activityTypeString(entry.node.data.type) ?? 'task').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Obx(
          () => Text(
            controller.studyProgramName.value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ),
      body: Obx(
        () => controller.firstLoading.value
            ? _buildShimmerPlaceholder(context)
            : controller.roots.isEmpty
            ? Center(
                child: Text(
                  AppHelper.translate('no_data_available').toSentenceCase(),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16),
                ),
              )
            : TreeView<CurriculumEntity>(
                treeController: controller.treeController,
                nodeBuilder: (BuildContext context, TreeEntry<CurriculumEntity> entry) {
                  return _buildNodeTile(
                    context,
                    entry,
                    onFolderPressed: () {
                      if (controller.treeController.getExpansionState(entry.node)) {
                        controller.treeController.collapse(entry.node);
                      } else {
                        controller.treeController.expand(entry.node);
                      }
                    },
                  );
                },
              ),
      ),
    );
  }
}
