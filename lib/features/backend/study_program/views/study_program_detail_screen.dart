import 'package:contentsize_tabbarview/contentsize_tabbarview.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:percent_indicator/flutter_percent_indicator.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:readmore/readmore.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/custom_aligned_expansion_tile.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/unauthorized_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../../models/curriculum/curriculum_entity.dart';
import '../controllers/study_program_detail_controller.dart';

class StudyProgramDetailScreen extends StatefulWidget {
  final String studyProgramId;
  final String classroomId;

  const StudyProgramDetailScreen({
    super.key,
    required this.studyProgramId,
    required this.classroomId,
  });

  @override
  State<StudyProgramDetailScreen> createState() => _StudyProgramDetailScreenState();
}

class _StudyProgramDetailScreenState extends State<StudyProgramDetailScreen> {
  StudyProgramDetailController get controller => Get.put(
    StudyProgramDetailController(studyProgramId: widget.studyProgramId, classroomId: widget.classroomId),
    tag: widget.studyProgramId,
  );

  final ScrollController _scrollController = ScrollController();
  final RxBool _showAppBarTitle = false.obs;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateTitleVisibility);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateTitleVisibility);
    _scrollController.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<StudyProgramDetailController>(tag: widget.studyProgramId);
    });
    super.dispose();
  }

  void _updateTitleVisibility() {
    const double expandedHeight = 250.0;
    const double titleHeight = 20.0;
    const double padding = kSpacing;
    final double titleOutOfViewportOffset = expandedHeight + titleHeight + padding;
    _showAppBarTitle.value = _scrollController.offset > titleOutOfViewportOffset;
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(),
      tabletBuilder: (context, constraints) => desktopBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget mobileBuilder() => Scaffold(
    backgroundColor: Theme.of(context).cardColor,
    body: Obx(
      () => controller.firstLoading.value
          ? LoadingAnimationWidget()
          : controller.authorizedAccess.value == false
          ? UnauthorizedWidget()
          : CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverAppBar(
                  expandedHeight: 250.0,
                  floating: false,
                  pinned: true,
                  backgroundColor: Theme.of(context).cardColor,
                  centerTitle: false,
                  leadingWidth: 30,
                  title: Obx(
                    () => _showAppBarTitle.value
                        ? Text(
                            controller.studyProgram.value?.name ?? '',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          )
                        : SizedBox.shrink(),
                  ),
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        PhotoViewerImage(
                          placeholder: (_, __) => LoadingAnimationWidget(),
                          imageUrl: (controller.studyProgram.value?.image ?? '').isNotEmpty ? controller.studyProgram.value!.image! : 'assets/images/raster/course_bg.webp',
                          fit: BoxFit.cover,
                        ),
                        Positioned(
                          right: 16,
                          bottom: 16,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor.withOpacity(0.5),
                              shape: BoxShape.circle,
                            ),
                            child: _buildCircularProgress(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: kSpacing),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          controller.studyProgram.value?.name ?? '',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: _buildAuthor(),
                        ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.zero,
                          child: Obx(
                            () {
                              final moduleCount = controller.roots.where((n) => n.type == CurriculumEntityType.module).length;
                              final unitCount = controller.roots.expand((n) => n.children).where((n) => n.type == CurriculumEntityType.learningUnit).length;
                              final activityCount = controller.roots.expand((n) => n.children).expand((n) => n.children).where((n) => n.type == CurriculumEntityType.activity).length;

                              return Row(
                                children: [
                                  TextButton.icon(
                                    onPressed: () async {
                                      if (kIsWeb) {
                                        await FileSaver.instance.saveFile(
                                          name: "syllabus_${controller.studyProgram.value?.name}",
                                          link: LinkDetails(link: controller.studyProgram.value?.syllabusUrl ?? ''),
                                          fileExtension: "pdf",
                                          includeExtension: false,
                                        );
                                      } else {
                                        final saveAs = await FileSaver.instance.saveAs(
                                          name: "syllabus_${controller.studyProgram.value?.name}",
                                          link: LinkDetails(link: controller.studyProgram.value?.syllabusUrl ?? ''),
                                          fileExtension: "pdf",
                                          mimeType: MimeType.pdf,
                                          includeExtension: false,
                                        );

                                        if (saveAs == null) return;
                                      }
                                    },
                                    label: Text(
                                      AppHelper.translate('download_syllabus').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                                      ),
                                    ),
                                    icon: Icon(EvaIcons.fileTextOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                                  ),
                                  _infoRow(EvaIcons.globe, controller.subject.value?.name ?? 'Unknown Subject'),
                                  _infoRow(EvaIcons.bookOpenOutline, 'Modules ($moduleCount)'),
                                  _infoRow(EvaIcons.cubeOutline, 'Learning Units ($unitCount)'),
                                  _infoRow(EvaIcons.activityOutline, 'Activities ($activityCount)'),
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: kSpacing),
                        briefDescription(),
                        const SizedBox(height: kSpacing * 2),
                        objective(),
                        const SizedBox(height: kSpacing * 2),
                        curriculum(),
                        const SizedBox(height: 50),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    ),
  );

  Widget desktopBuilder() => Scaffold(
    backgroundColor: Theme.of(context).cardColor,
    extendBodyBehindAppBar: true,
    appBar: AppBar(backgroundColor: Theme.of(context).cardColor.withOpacity(0.8), elevation: 0),
    body: Obx(
      () => controller.firstLoading.value
          ? LoadingAnimationWidget()
          : SingleChildScrollView(
              padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isTablet(context) ? kSpacing : desktopContentPadding),
              child: Padding(
                padding: const EdgeInsets.only(top: 70),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          title(),
                          SizedBox(height: kSpacing),
                          briefDescription(),
                          Padding(
                            padding: EdgeInsets.only(top: kSpacing * 2),
                            child: objective(),
                          ),
                          Padding(
                            padding: EdgeInsets.only(top: kSpacing * 2),
                            child: curriculum(),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 50),
                    Flexible(
                      flex: 2,
                      child: _buildDesktopOverview(),
                    ),
                  ],
                ),
              ),
            ),
    ),
  );

  Widget title() => Text(
    controller.studyProgram.value?.name ?? '',
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
      fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 16,
    ),
  );

  Widget briefDescription() => ReadMoreText(
    controller.studyProgram.value?.briefDescription ?? '',
    trimMode: TrimMode.Line,
    trimLines: 2,
    trimCollapsedText: 'Show more',
    trimExpandedText: 'Show less',
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w400,
      fontSize: 13,
      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
    ),
    moreStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
    lessStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
  );

  Widget objective() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('what_you_will_learn').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 14,
        ),
      ),
      SizedBox(height: kSpacing),
      StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
        crossAxisSpacing: kSpacing,
        mainAxisSpacing: kSpacing,
        children: (controller.studyProgram.value?.objectives ?? []).map((objective) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(EvaIcons.checkmark, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8), size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  objective,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w400,
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    ],
  );

  // ---------------------------------------------------------------------------
  // PROFESSIONAL TREE CURRICULUM
  // ---------------------------------------------------------------------------

  Widget curriculum() => Obx(() {
    final modules = controller.roots.where((node) => node.type == CurriculumEntityType.module).toList();

    if (modules.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              Icon(EvaIcons.inboxOutline, size: 40, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3)),
              const SizedBox(height: 8),
              Text(
                'No modules available',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ],
          ),
        ),
      );
    }

    int totalItems = 0;
    for (var m in modules) {
      totalItems += m.children.length;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate('curriculum').toTitleCase(),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                ),
              ),
              Text(
                '${modules.length} Modules • $totalItems Units',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpacing),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: modules.length,
            separatorBuilder: (context, index) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              return _buildModernModuleCard(modules[index], index + 1);
            },
          ),
        ],
      ),
    );
  });

  Widget _buildModernModuleCard(CurriculumEntity module, int index) {
    return Obx(() {
      final isStudent = controller.user.value?.role == 'student';
      bool isModuleCompleted = false;
      if (isStudent && module.children.isNotEmpty) {
        isModuleCompleted = module.children.every((child) => controller.learnedActivityIds.contains(child.id));
      }

      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: index == 1,
            tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            childrenPadding: EdgeInsets.zero,
            leading: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isModuleCompleted ? Colors.green.withOpacity(0.1) : Theme.of(context).colorScheme.primary.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: isModuleCompleted
                  ? const Icon(Icons.check, color: Colors.green, size: 20)
                  : Text(
                      "$index",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
            ),
            title: Text(
              module.title,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            subtitle: Text(
              "${module.children.length} Units",
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
            children: [
              Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.2)),

              Padding(
                // NO TOP PADDING inside the module, so the timeline touches the top
                padding: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 16.0),
                child: Column(
                  children: module.children.asMap().entries.map((entry) {
                    final child = entry.value;
                    final int idx = entry.key;
                    final isFirst = idx == 0;
                    final isLast = idx == module.children.length - 1;

                    if (child.type == CurriculumEntityType.learningUnit) {
                      return _buildLearningUnitSection(child, isFirst: isFirst, isLast: isLast);
                    } else {
                      return _buildTimelineActivityItem(child, isSubNode: false, isFirst: isFirst, isLast: isLast);
                    }
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildLearningUnitSection(CurriculumEntity unit, {bool isFirst = false, bool isLast = false}) {
    const double trackWidth = 40.0;
    const double lineWidth = 1.0;
    // UPDATED GAP HEIGHT to 20.0
    const double gapHeight = 20.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. THE GAP ROW (Always Visible for Units)
        // This provides the "Margin" from the top (if first)
        // OR the "Space" from the previous unit (if not first).
        Row(
          children: [
            SizedBox(
              width: trackWidth,
              height: gapHeight,
              child: Center(
                child: Container(
                  width: lineWidth,
                  // Always visible to ensure connection to module header or previous unit
                  color: Theme.of(context).dividerColor.withOpacity(0.5),
                ),
              ),
            ),
            const Expanded(child: SizedBox(height: gapHeight)),
          ],
        ),

        // 2. THE UNIT HEADER (Parent Node)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --- Left Column: Icon & Lines ---
              SizedBox(
                width: trackWidth,
                child: Column(
                  children: [
                    // Top connection (connects to the gap row above)
                    Expanded(
                      child: Container(
                        width: lineWidth,
                        color: Theme.of(context).dividerColor.withOpacity(0.5),
                      ),
                    ),
                    // FOLDER ICON NODE
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary.withOpacity(0.7),
                          width: 1.5,
                        ),
                      ),
                      child: Icon(EvaIcons.folderOutline, size: 16, color: Theme.of(context).colorScheme.primary),
                    ),
                    // Bottom connection
                    Expanded(
                      child: Container(width: lineWidth, color: Theme.of(context).dividerColor.withOpacity(0.5)),
                    ),
                  ],
                ),
              ),

              // --- Right Column: Title ---
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 8.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        unit.title.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // 3. THE ACTIVITIES
        ...unit.children.asMap().entries.map((entry) {
          final isLastChild = entry.key == unit.children.length - 1;
          final bool isTrulyLast = isLast && isLastChild;

          return _buildTimelineActivityItem(
            entry.value,
            isSubNode: true,
            isFirst: false,
            isLast: isTrulyLast,
            // UPDATED: No bottom padding if it's the last child, to avoid double spacing with the next Unit's Gap
            showBottomPadding: !isLastChild,
          );
        }).toList(),
      ],
    );
  }

  Widget _buildTimelineActivityItem(CurriculumEntity node, {bool isSubNode = false, bool isFirst = false, bool isLast = false, bool showBottomPadding = true}) {
    // TRACK WIDTH 40.0, Branch Start 20.0
    const double trackWidth = 40.0;
    const double lineWidth = 1.0;
    const double branchStart = 20.0;

    return Obx(() {
      final isStudent = controller.user.value?.role == 'student';
      final isLearned = isStudent && controller.learnedActivityIds.contains(node.id);

      return InkWell(
        onTap: () => context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${widget.studyProgramId}?activity=${node.id}'),
        hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.02),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --- TIMELINE TRACK ---
              SizedBox(
                width: trackWidth,
                child: Stack(
                  children: [
                    // Main Vertical Line
                    Align(
                      alignment: Alignment.center,
                      child: Column(
                        children: [
                          Expanded(
                            child: Container(width: lineWidth, color: isFirst ? Colors.transparent : Theme.of(context).dividerColor.withOpacity(0.5)),
                          ),
                          Expanded(
                            child: Container(width: lineWidth, color: isLast ? Colors.transparent : Theme.of(context).dividerColor.withOpacity(0.5)),
                          ),
                        ],
                      ),
                    ),

                    // Branch Connector (L-Shape)
                    if (isSubNode)
                      Positioned(
                        top: 0,
                        bottom: 0,
                        left: branchStart,
                        right: 0,
                        child: Center(
                          child: Row(
                            children: [
                              Expanded(
                                child: Container(height: lineWidth, color: Theme.of(context).dividerColor.withOpacity(0.5)),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // --- ACTIVITY ICON ---
              Container(
                width: 36.0,
                alignment: Alignment.center,
                padding: isSubNode ? const EdgeInsets.only(right: 6) : EdgeInsets.zero,
                child: Container(
                  width: isSubNode ? 30.0 : 36.0,
                  height: isSubNode ? 30.0 : 36.0,
                  decoration: BoxDecoration(
                    color: isLearned ? Colors.green : Theme.of(context).cardColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isLearned ? Colors.green : Theme.of(context).dividerColor,
                      width: isSubNode ? 1.0 : 1.5,
                    ),
                  ),
                  child: Center(
                    child: isLearned
                        ? Icon(Icons.check, size: isSubNode ? 16 : 20, color: Colors.white)
                        // Icon size: 18 for subnodes, 24 for main nodes
                        : _getNodeIconSimple(node, size: isSubNode ? 18 : 24),
                  ),
                ),
              ),

              // --- CONTENT TEXT ---
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 12.0, bottom: showBottomPadding ? 12.0 : 0.0, left: 8.0, right: 8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        node.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isLearned ? FontWeight.w500 : FontWeight.w600,
                          color: isLearned ? Theme.of(context).colorScheme.onSurface.withOpacity(0.6) : Theme.of(context).colorScheme.onSurface,
                          decoration: isLearned ? TextDecoration.lineThrough : null,
                          decorationColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(EvaIcons.clockOutline, size: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                          const SizedBox(width: 4),
                          Text(
                            AppHelper.translate(Activity.activityTypeString(node.data.type) ?? 'Activity').toTitleCase(),
                            style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                            ),
                          ),
                          if (isLearned) ...[
                            const SizedBox(width: 8),
                            Text(
                              "Completed",
                              style: TextStyle(fontSize: 10, color: Colors.green[700], fontWeight: FontWeight.bold),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // --- ACTION ARROW ---
              Center(
                child: Icon(
                  isLearned ? Icons.refresh : Icons.play_arrow_rounded,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _getNodeIconSimple(CurriculumEntity node, {double size = 14}) {
    String iconPath;
    final typeStr = Activity.activityTypeString(node.data.type) ?? 'task';

    switch (typeStr) {
      case 'lessonPlan':
        iconPath = 'assets/images/vector/lesson_plan_icon.svg';
        break;
      case 'textLesson':
        iconPath = 'assets/images/vector/summary_note_icon.svg';
        break;
      case 'readingMaterial':
        iconPath = 'assets/images/vector/reading_activity_icon.svg';
        break;
      case 'youtubeVideo':
        iconPath = 'assets/images/vector/youtube_icon.svg';
        break;
      case 'quiz':
        iconPath = 'assets/images/vector/quiz_maker_icon.svg';
        break;
      case 'task':
        iconPath = 'assets/images/vector/task.svg';
        break;
      case 'slideDeck':
        iconPath = 'assets/images/vector/slide_deck_icon.svg';
        break;
      case 'assignmentGrader':
        iconPath = 'assets/images/vector/grading_icon.svg';
        break;
      case 'whiteboard':
        iconPath = 'assets/images/vector/whiteboard.svg';
        break;
      default:
        iconPath = 'assets/images/vector/note_icon.svg';
        break;
    }

    return SvgPicture.asset(
      iconPath,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(
        Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
        BlendMode.srcIn,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // OLDER WIDGETS (UNCHANGED)
  // ---------------------------------------------------------------------------

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: kSpacing / 2),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
          SizedBox(width: 8),
          Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopOverview() {
    return Obx(() {
      final studyProgram = controller.studyProgram.value;
      final moduleCount = controller.roots.where((n) => n.type == CurriculumEntityType.module).length;
      final unitCount = controller.roots.expand((n) => n.children).where((n) => n.type == CurriculumEntityType.learningUnit).length;
      final activityCount = controller.roots.expand((n) => n.children).expand((n) => n.children).where((n) => n.type == CurriculumEntityType.activity).length;

      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 3 / 2,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PhotoViewerImage(
                      placeholder: (_, __) => LoadingAnimationWidget(),
                      imageUrl: (studyProgram?.image ?? '').isNotEmpty ? studyProgram!.image! : 'assets/images/raster/course_bg.webp',
                      fit: BoxFit.cover,
                    ),
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor.withOpacity(0.5),
                          shape: BoxShape.circle,
                        ),
                        child: _buildCircularProgress(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: kSpacing),
              child: _buildAuthor(),
            ),
            _infoRow(EvaIcons.globe, controller.subject.value?.name ?? 'Unknown Subject'),
            _infoRow(EvaIcons.bookOpenOutline, 'Modules ($moduleCount)'),
            _infoRow(EvaIcons.cubeOutline, 'Learning Units ($unitCount)'),
            _infoRow(EvaIcons.activityOutline, 'Activities ($activityCount)'),
            Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: DynamicButton(
                onTap: () async {
                  if (kIsWeb) {
                    await FileSaver.instance.saveFile(
                      name: "syllabus_${controller.studyProgram.value?.name}",
                      link: LinkDetails(link: controller.studyProgram.value?.syllabusUrl ?? ''),
                      fileExtension: "pdf",
                      includeExtension: false,
                      mimeType: MimeType.pdf,
                    );
                  } else {
                    final saveAs = await FileSaver.instance.saveAs(
                      name: "syllabus_${controller.studyProgram.value?.name}",
                      link: LinkDetails(link: controller.studyProgram.value?.syllabusUrl ?? ''),
                      fileExtension: "pdf",
                      includeExtension: false,
                      mimeType: MimeType.pdf,
                    );

                    if (saveAs == null) return;
                  }
                },
                builder: (_) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(EvaIcons.fileTextOutline, size: 18, color: Colors.white),
                    SizedBox(width: 8),
                    Text(
                      AppHelper.translate('download_syllabus').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                backgroundColor: Theme.of(context).colorScheme.primary,
                hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.7),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildAuthor() => Row(
    children: [
      ImageWidget(
        imageUrl: controller.author.value?.image,
        width: 40,
        height: 40,
        borderRadius: 40,
        bgColor: AppHelper.getBgImageColor(controller.author.value?.id),
        initial: AppHelper.getInitials(controller.author.value?.name),
      ),
      SizedBox(width: 5),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              controller.author.value?.name ?? '',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Container(
              margin: EdgeInsets.only(top: 2),
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: AppHelper.getBgImageColor(controller.author.value?.id),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(
                controller.author.value?.role ?? '',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _buildCircularProgress() {
    return Obx(() {
      if (controller.firstLoading.value || controller.totalActivities == 0) {
        return const SizedBox.shrink();
      }

      final role = controller.user.value?.role ?? '';
      final double progress = role == 'student' ? controller.ownProgress : controller.averageClassProgress.value;

      final String label = '${(progress * 100).toStringAsFixed(0)}%';

      return CircularPercentIndicator(
        radius: 30.0,
        lineWidth: 5.0,
        percent: progress,
        center: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
        progressColor: Theme.of(context).colorScheme.primary,
        animation: true,
        animationDuration: 800,
      );
    });
  }
}
