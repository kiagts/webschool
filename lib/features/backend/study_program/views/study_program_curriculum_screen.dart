import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/study_program/controllers/study_program_curriculum_controller.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../activity/views/activity_form_screen.dart';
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

  @override
  Widget build(BuildContext context) {
    return Obx(
      () {
        return Scaffold(
          appBar: _buildAppBar(context),
          body: controller.firstLoading.value
              ? LoadingAnimationWidget()
              : SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    vertical: kSpacing,
                    horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                  ),
                  child: CurriculumTreeWidget(
                    entities: controller.entities,
                    controller: controller,
                  ),
                ),
        );
      },
    );
  }

  AppBar _buildAppBar(BuildContext context) {
    return AppBar(
      title: Text(
        AppHelper.translate('curriculum').toTitleCase(),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      actions: [
        PopupMenuButton<String>(
          onSelected: (value) {
            switch (value) {
              case 'module':
                AppRoutes.pushGlobalScreen(
                  child: ModuleFormScreen(studyProgramId: widget.studyProgramId),
                  type: TransitionType.slideFromBottom,
                );
                break;
              case 'learningUnit':
                AppRoutes.pushGlobalScreen(
                  child: LearningUnitFormScreen(studyProgramId: widget.studyProgramId),
                  type: TransitionType.slideFromBottom,
                );
                break;
              case 'activity':
                AppRoutes.pushGlobalScreen(
                  child: ActivityFormScreen(studyProgramId: widget.studyProgramId),
                  type: TransitionType.slideFromBottom,
                );
                break;
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'module',
              child: Text(AppHelper.translate('add_module').toTitleCase()),
            ),
            PopupMenuItem(
              value: 'learningUnit',
              child: Text(AppHelper.translate('add_learning_unit').toTitleCase()),
            ),
            PopupMenuItem(
              value: 'activity',
              child: Text(AppHelper.translate('add_activity').toTitleCase()),
            ),
          ],
        ),
      ],
    );
  }
}

class CurriculumTreeWidget extends StatelessWidget {
  final List<Map<String, dynamic>> entities;
  final StudyProgramCurriculumController controller;
  final int level;

  const CurriculumTreeWidget({
    super.key,
    required this.entities,
    required this.controller,
    this.level = 1,
  });

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false, // Disable default drag handles
      itemCount: entities.length,
      itemBuilder: (context, index) {
        final entity = entities[index];
        return EntityWidget(
          key: ValueKey(entity['id']),
          entity: entity,
          controller: controller,
          level: level,
          parentEntities: entities,
          index: index,
        );
      },
      onReorder: (oldIndex, newIndex) {
        if (oldIndex == newIndex) return;
        if (entities[oldIndex]['type'] != entities[newIndex > oldIndex ? newIndex - 1 : newIndex]['type']) {
          return; // Prevent reordering across different types
        }
        final moved = entities.removeAt(oldIndex);
        entities.insert(newIndex > oldIndex ? newIndex - 1 : newIndex, moved);
        controller.updateSiblingsOrder(entities);
        controller.refreshEntities();
      },
    );
  }
}

class EntityWidget extends StatelessWidget {
  final Map<String, dynamic> entity;
  final StudyProgramCurriculumController controller;
  final int level;
  final List<Map<String, dynamic>> parentEntities;
  final int index;

  const EntityWidget({
    super.key,
    required this.entity,
    required this.controller,
    required this.level,
    required this.parentEntities,
    required this.index,
  });

  IconData _getEntityIcon(String type) {
    switch (type) {
      case 'module':
        return Icons.book;
      case 'learningUnit':
        return Icons.class_;
      case 'activity':
        return Icons.assignment;
      default:
        return Icons.help_outline;
    }
  }

  Color _getBorderColor(String type) {
    switch (type) {
      case 'module':
        return Colors.blue;
      case 'learningUnit':
        return Colors.green;
      case 'activity':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = entity['type'] as String;
    final title = entity['title'] as String;
    final children = entity['children'] as List<Map<String, dynamic>>? ?? [];
    final paddingLeft = 16.0 * (level - 1);
    final borderWidth = 4.0 - (level - 1).clamp(0, 3);

    return Column(
      children: [
        ListTile(
          key: ValueKey(entity['id']),
          contentPadding: EdgeInsets.only(left: paddingLeft, right: 8),
          title: _buildEntityContent(context, paddingLeft, borderWidth, title, type),
          trailing: ReorderableDragStartListener(
            index: index,
            child: Icon(
              Icons.menu, // Custom drag icon
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              size: 24,
            ),
          ),
        ),
        if (children.isNotEmpty)
          CurriculumTreeWidget(
            entities: children,
            controller: controller,
            level: level + 1,
          ),
      ],
    );
  }

  Widget _buildEntityContent(
    BuildContext context,
    double paddingLeft,
    double borderWidth,
    String title,
    String type,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: _getBorderColor(type),
            width: borderWidth,
          ),
        ),
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (type == 'activity' || type == 'learningUnit') ...[
            Icon(
              _getEntityIcon(type),
              color: _getBorderColor(type),
              size: 20,
            ),
            const SizedBox(width: 6),
          ],

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: type == 'module' ? FontWeight.bold : FontWeight.normal,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  AppHelper.translate(type).toTitleCase(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit, size: 16),
            onPressed: () => controller.editEntity(entity),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }
}
