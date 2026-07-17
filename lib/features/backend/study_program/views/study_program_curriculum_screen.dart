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

  // Colors Palette
  final Color _primarySoft = const Color(0xFF5B8DEF);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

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
              height: double.infinity, // Membentang penuh ke bawah layar (Full Height)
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

                    // Main Scrollable List di tangani langsung oleh ListView tanpa padding Container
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
                                  // Padding diminimalkan agar ruang tengah lebih padat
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
                                      ancestorIsLast: const [], // Root tidak punya ancestor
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

  // Variabel untuk melacak garis vertikal (Tree View)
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

    // Warna SOLID tanpa opacity untuk mencegah warna bertumpuk jadi gelap/hitam
    final Color treeLineColor = isDark ? const Color(0xFF374151) : Colors.grey.shade300;
    final Color borderColor = isDark ? Colors.white.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.2);
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    // Background Module SOLID
    final Color solidModuleBg = Color.alphaBlend(primaryColor.withOpacity(isDark ? 0.1 : 0.06), Theme.of(context).cardColor);

    return Obx(() {
      controller.updateSignal.value;
      final isExpanded = controller.isExpanded(node.id);
      final bool hasExpandedChildren = isContainer && isExpanded && node.children.isNotEmpty;

      // INDENTASI RESPONSIF: Dipersempit sangat signifikan untuk Mobile agar tidak memakan ruang
      final double stepWidth = isDesktop ? 24.0 : 16.0;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // TREE LINE PAINTER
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

                const SizedBox(width: 4), // Jarak tipis ekstra antara garis tree dengan card
                // ACTUAL NODE CARD
                Expanded(
                  child: Padding(
                    // Margin bawah dikecilkan untuk activity agar jauh lebih compact
                    padding: EdgeInsets.only(bottom: isContainer ? 8.0 : 4.0),
                    child: _buildNodeCard(context, isExpanded, isContainer, isModule, isUnit, textMain, textSub, borderColor, solidModuleBg),
                  ),
                ),
              ],
            ),
          ),

          // RENDER CHILDREN RECURSIVELY
          if (isExpanded && isContainer)
            if (node.children.isEmpty)
              // Handle Empty Child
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
                  ancestorIsLast: [...ancestorIsLast, isLast], // Kirim rekam jejak posisi ke anak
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
          // Padding dinamis: Activity jauh lebih tipis dan compact
          padding: EdgeInsets.symmetric(horizontal: isContainer ? 14 : 8, vertical: isContainer ? 12 : 8),
          decoration: BoxDecoration(
            color: isModule ? solidModuleBg : (isUnit ? Theme.of(context).scaffoldBackgroundColor : Colors.transparent),
            borderRadius: BorderRadius.circular(10),
            // Border hanya diberikan pada Container (Module/Unit), Activity tanpa border (clean)
            border: isModule || isUnit ? Border.all(color: borderColor, width: 0.5) : null,
          ),
          child: Row(
            children: [
              _buildIcon(),
              SizedBox(width: isContainer ? 12 : 8), // Tighter spacing for activity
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

  // --- ICON DIPERBESAR SEDIKIT ---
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
      },
      itemBuilder: (context) => [
        _buildPopupItem('edit', Remix.pencil_line, AppHelper.translate('edit')),
        PopupMenuDivider(height: 1, color: borderColor),
        _buildPopupItem('up', Remix.arrow_up_line, AppHelper.translate('move_up')),
        _buildPopupItem('down', Remix.arrow_down_line, AppHelper.translate('move_down')),
        PopupMenuDivider(height: 1, color: borderColor),
        _buildPopupItem('delete', Remix.delete_bin_line, AppHelper.translate('delete'), isDestructive: true),
      ],
    );
  }

  PopupMenuItem<String> _buildPopupItem(String value, IconData icon, String text, {bool isDestructive = false}) {
    return PopupMenuItem(
      value: value,
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Icon(icon, size: 14, color: isDestructive ? Colors.redAccent : Colors.grey[600]),
          const SizedBox(width: 10),
          Text(
            text,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: isDestructive ? Colors.redAccent : null),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// CUSTOM PAINTER UNTUK GARIS NODE TREE YANG MODERN & HALUS
// =====================================================================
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
      ..strokeWidth =
          1.0 // Garis tipis 1.0px (Solid tanpa opacity)
      ..style = PaintingStyle.stroke;

    final double halfStep = stepWidth / 2;
    final double halfHeight = size.height / 2;
    final double radius = 10.0; // Radius lengkungan L-Shape

    // 1. Gambar garis vertikal passthrough untuk leluhur (ancestors)
    for (int i = 0; i < ancestorIsLast.length; i++) {
      if (!ancestorIsLast[i]) {
        double x = (i * stepWidth) + halfStep;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
    }

    // 2. Gambar garis untuk Node (Card) ini
    double currentX = (ancestorIsLast.length * stepWidth) + halfStep;

    if (!isLast) {
      // Jika BUKAN item terakhir (T-Junction)
      // Tarik garis lurus penuh dari atas ke bawah untuk menyambung.
      canvas.drawLine(Offset(currentX, 0), Offset(currentX, size.height), paint);

      // Buat cabang ke kanan (T-Junction) dengan lengkungan kecil
      final path = Path();
      path.moveTo(currentX, halfHeight - radius);
      path.quadraticBezierTo(currentX, halfHeight, currentX + radius, halfHeight);

      // FIX OVERSHOOT: Berhenti pas di ujung lebar canvas (SizedBox)
      path.lineTo(size.width, halfHeight);
      canvas.drawPath(path, paint);
    } else {
      // JIKA INI BENAR-BENAR ITEM TERAKHIR (L-Shape):
      // Tarik garis lurus dari atas dan BERHENTI TEPAT SEBELUM lengkungan dimulai.
      // Ini menghentikan 'Ekor' dan overshoot ke bawah.
      canvas.drawLine(Offset(currentX, 0), Offset(currentX, halfHeight - radius), paint);

      // Belok ke kanan (L-Curve sempurna)
      final path = Path();
      path.moveTo(currentX, halfHeight - radius);
      path.quadraticBezierTo(currentX, halfHeight, currentX + radius, halfHeight);

      // FIX OVERSHOOT: Berhenti pas di ujung lebar canvas (SizedBox)
      path.lineTo(size.width, halfHeight);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
