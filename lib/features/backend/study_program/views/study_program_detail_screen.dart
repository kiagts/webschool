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

class _StudyProgramDetailScreenState extends State<StudyProgramDetailScreen> with TickerProviderStateMixin {
  StudyProgramDetailController get controller => Get.put(
    StudyProgramDetailController(studyProgramId: widget.studyProgramId, classroomId: widget.classroomId),
    tag: widget.studyProgramId,
  );

  final ScrollController _scrollController = ScrollController();
  final RxBool _showAppBarTitle = false.obs;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 1, vsync: this);
    _scrollController.addListener(_updateTitleVisibility);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.removeListener(_updateTitleVisibility);
    _scrollController.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<StudyProgramDetailController>(tag: widget.studyProgramId);
    });
    super.dispose();
  }

  void _updateTitleVisibility() {
    // Account for SliverAppBar's expanded height, title height, and padding
    const double expandedHeight = 250.0; // SliverAppBar expandedHeight
    const double titleHeight = 20.0; // Approximate height of the title text
    const double padding = kSpacing; // Top padding in SliverToBoxAdapter
    final double titleOutOfViewportOffset = expandedHeight + titleHeight + padding;

    // Show title in SliverAppBar when the body title is scrolled out of view
    _showAppBarTitle.value = _scrollController.offset > titleOutOfViewportOffset;
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(),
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
                        // ────── NEW: progress overlay at the bottom of the image ──────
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
              padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: desktopContentPadding),
              child: Padding(
                padding: const EdgeInsets.only(top: kToolbarHeight),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: kSpacing,
                        children: [
                          title(),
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
    spacing: kSpacing,
    children: [
      Text(
        AppHelper.translate('what_you_will_learn').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 14,
        ),
      ),
      StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
        crossAxisSpacing: kSpacing,
        mainAxisSpacing: kSpacing,
        children: (controller.studyProgram.value?.objectives ?? []).map((objective) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Icon(EvaIcons.checkmark, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8), size: 18),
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

  Widget curriculum() => Obx(
    () {
      final modules = controller.roots.where((node) => node.type == CurriculumEntityType.module).toList();
      if (modules.isEmpty) {
        return Text(
          'No modules available',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
        );
      }

      if (_tabController.length != controller.roots.where((node) => node.type == CurriculumEntityType.module).length) {
        _tabController.dispose();
        _tabController = TabController(
          length: controller.roots.where((node) => node.type == CurriculumEntityType.module).length,
          vsync: this,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: kSpacing,
        children: [
          Text(
            AppHelper.translate('curriculums').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 14),
          ),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.04),
              borderRadius: BorderRadius.circular(kBorderRadius),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              physics: NeverScrollableScrollPhysics(),
              tabAlignment: TabAlignment.start,
              labelColor: Colors.white,
              splashBorderRadius: BorderRadius.circular(kBorderRadius),
              indicatorSize: TabBarIndicatorSize.tab,
              unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              indicator: BoxDecoration(
                borderRadius: BorderRadius.circular(kBorderRadius),
                color: Theme.of(context).colorScheme.primary,
              ),
              indicatorPadding: EdgeInsets.zero,
              dividerColor: Colors.transparent,
              labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
              unselectedLabelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
              padding: EdgeInsets.zero,

              tabs: modules
                  .map(
                    (module) => Tab(
                      height: 30,
                      text: module.title,
                    ),
                  )
                  .toList(),
            ),
          ),
          ContentSizeTabBarView(
            physics: NeverScrollableScrollPhysics(),
            controller: _tabController,
            children: modules.map((module) => _buildModuleContent(module)).toList(),
          ),
        ],
      );
    },
  );

  Widget _buildModuleContent(CurriculumEntity module) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (module.briefDescription != null && module.briefDescription!.isNotEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: kSpacing),
              child: Text(
                module.briefDescription!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                ),
              ),
            ),
          ...module.children.map((child) {
            if (child.type == CurriculumEntityType.learningUnit) {
              return CustomAlignedExpansionTile(
                isExpanded: ValueNotifier(true), // Collapse by default
                leadingBuilder: (expanded) => Icon(
                  expanded ? EvaIcons.checkmarkSquare : EvaIcons.checkmarkSquare,
                  size: 20,
                  color: expanded ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface,
                ),
                titleBuilder: (expanded) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: expanded ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    if (child.briefDescription != null && child.briefDescription!.isNotEmpty && expanded)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          child.briefDescription!,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
                        ),
                      ),
                  ],
                ),
                trailingBuilder: (expanded) => Icon(
                  expanded ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                  color: expanded ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface,
                  size: 18,
                ),
                children: child.children.map((activity) => _buildNodeTile(context, activity)).toList(),
                onExpansionChanged: (expanded) {
                  debugPrint("Node '${child.title}' expanded: $expanded");
                },
              );
            } else {
              return _buildNodeTile(context, child);
            }
          }),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: kSpacing / 2),
      child: Row(
        spacing: 8,
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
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
                    // ────── CIRCULAR PROGRESS – bottom right ──────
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
                  spacing: 8,
                  children: [
                    const Icon(EvaIcons.fileTextOutline, size: 18, color: Colors.white),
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

  Widget _buildNodeTile(BuildContext context, CurriculumEntity node) {
    final isStudent = controller.user.value?.role == 'student';
    final isLearned = isStudent && controller.learnedActivityIds.contains(node.id);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: InkWell(
        hoverColor: Colors.transparent,
        splashColor: Colors.transparent,
        onTap: () => context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${widget.studyProgramId}?activity=${node.id}'),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _getNodeIcon(node),
            const SizedBox(width: 8.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    node.title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      Text(
                        AppHelper.translate(Activity.activityTypeString(node.data.type) ?? 'task').toTitleCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (isLearned) ...[
                        const SizedBox(width: 8),
                        Icon(
                          Icons.check_circle,
                          size: 16,
                          color: Colors.green,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${widget.studyProgramId}?activity=${node.id}'),
              icon: Icon(Icons.play_circle_outline),
            ),
          ],
        ),
      ),
    );
  }

  Widget _getNodeIcon(CurriculumEntity node) {
    return _getActivityIcon(Activity.activityTypeString(node.data.type) ?? 'task');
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
      color: Theme.of(context).colorScheme.onSurface,
    );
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

      final String label = role == 'student' ? '${(progress * 100).toStringAsFixed(0)}%' : '${(progress * 100).toStringAsFixed(0)}%';

      return CircularPercentIndicator(
        radius: 30.0, // 60 / 2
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
