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
                        // Note: Using Column with SizedBox for spacing instead of 'spacing' property if not using CustomColumn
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
    // Note: Using Column with SizedBox for spacing instead of 'spacing' property if not using CustomColumn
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
            // Note: Using Row with SizedBox for spacing instead of 'spacing' property if not using CustomRow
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

  Widget curriculum() => Obx(
    () {
      final modules = controller.roots.where((node) => node.type == CurriculumEntityType.module).toList();
      if (modules.isEmpty) {
        return Text(
          'No modules available',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
        );
      }

      if (_tabController.length != modules.length) {
        _tabController.dispose();
        _tabController = TabController(
          length: modules.length,
          vsync: this,
        );
      }
      return Padding(
        padding: EdgeInsets.only(top: 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          // Note: Using Column with SizedBox for spacing instead of 'spacing' property if not using CustomColumn
          children: [
            Text(
              AppHelper.translate('curriculums').toTitleCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 14),
            ),
            SizedBox(height: kSpacing),

            // 💡 ENHANCEMENT START: Pill-shaped TabBar container
            Container(
              height: 40, // Ensure fixed height for a clean look
              padding: const EdgeInsets.all(4.0), // Padding inside the container acts as margin around tabs
              decoration: BoxDecoration(
                // Use a light, solid color for the background of the segmented control
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.06),
                borderRadius: BorderRadius.circular(30), // Increased radius for pill shape
              ),
              child: TabBar(
                overlayColor: MaterialStateProperty.all(Colors.transparent),
                controller: _tabController,
                isScrollable: true,
                splashFactory: NoSplash.splashFactory,
                // Removed physics: NeverScrollableScrollPhysics() - allow scrolling if too many tabs
                tabAlignment: TabAlignment.start,
                labelColor: Theme.of(context).colorScheme.onPrimary, // Text color for selected tab (usually white/light color)
                splashBorderRadius: BorderRadius.circular(30),

                // 💡 TabBar Indicator Changes for Pill Shape:
                indicatorSize: TabBarIndicatorSize.tab, // Indicator covers the whole tab area
                unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.8), // Better contrast for unselected
                indicator: BoxDecoration(
                  borderRadius: BorderRadius.circular(25), // Matches container radius for pill shape
                  color: Theme.of(context).colorScheme.primary, // Primary color for the active tab indicator
                  // Optional: Add a subtle shadow for elevation
                  boxShadow: [
                    BoxShadow(
                      color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                indicatorPadding: EdgeInsets.zero,
                dividerColor: Colors.transparent, // Important: removes default divider
                labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600), // Bolder selected text
                unselectedLabelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),

                tabs: modules
                    .map(
                      (module) => Tab(
                        height: 32, // Adjusted height to fit inside the 40 height container with padding
                        text: '${modules.indexOf(module) + 1}. ${module.title}',
                      ),
                    )
                    .toList(),
              ),
            ),

            // 💡 ENHANCEMENT END
            ContentSizeTabBarView(
              physics: NeverScrollableScrollPhysics(),
              controller: _tabController,
              children: modules.map((module) => _buildModuleContent(module)).toList(),
            ),
          ],
        ),
      );
    },
  );

  Widget _buildModuleContent(CurriculumEntity module) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 8),
        // if (module.briefDescription != null && module.briefDescription!.isNotEmpty)
        //   Padding(
        //     padding: EdgeInsets.symmetric(vertical: kSpacing),
        //     child: Text(
        //       module.briefDescription!,
        //       style: Theme.of(context).textTheme.bodySmall?.copyWith(
        //         fontSize: 13,
        //         color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
        //       ),
        //     ),
        //   ),
        ...module.children.map((child) {
          if (child.type == CurriculumEntityType.learningUnit) {
            // 💡 ENHANCEMENT: Wrap in a Container/Card for better visual separation
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0), // Add vertical spacing between units
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(kBorderRadius),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), // Subtle border
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(kBorderRadius),
                  child: CustomAlignedExpansionTile(
                    isExpanded: ValueNotifier(true), // Collapse by default - Keeping true as per original
                    leadingBuilder: (expanded) => Icon(
                      Icons.folder, // Using a slightly different icon for clarity
                      size: 24,
                      color: expanded ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6), // Less aggressive on non-expanded
                    ),
                    titleBuilder: (expanded) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          child.title,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: expanded ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6), // Less aggressive on non-expanded
                          ),
                        ),
                      ],
                    ),
                    trailingBuilder: (expanded) => Icon(
                      expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, // Smoother arrows
                      color: expanded ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6), // Less aggressive on non-expanded

                      size: 24,
                    ),
                    children: child.children.map((activity) => _buildNodeTile(context, activity)).toList(),
                    onExpansionChanged: (expanded) {
                      debugPrint("Node '${child.title}' expanded: $expanded");
                    },
                  ),
                ),
              ),
            );
          } else {
            return _buildNodeTile(context, child);
          }
        }),
      ],
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: kSpacing / 2),
      child: Row(
        // Note: Using Row with SizedBox for spacing instead of 'spacing' property if not using CustomRow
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
                  // Note: Using Row with SizedBox for spacing instead of 'spacing' property if not using CustomRow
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

  // 💡 ENHANCEMENT: Refactored _buildNodeTile for visual appeal and learned state clarity
  Widget _buildNodeTile(BuildContext context, CurriculumEntity node) {
    final isStudent = controller.user.value?.role == 'student';
    // Use Obx to automatically rebuild when learnedActivityIds changes
    final isLearned = isStudent && controller.learnedActivityIds.contains(node.id);

    return InkWell(
      onTap: () => context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${widget.studyProgramId}?activity=${node.id}'),
      // 💡 NEW: Better hover and highlight for learned state
      hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.05),
      splashColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8), // Increased padding
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Icon (left)
            SizedBox(width: 10),
            _getNodeIcon(node),
            const SizedBox(width: 12.0), // Increased spacing
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    node.title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 14, // Slightly larger font
                      fontWeight: FontWeight.w500,
                      color: isLearned ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.onSurface, // Color change for learned title
                    ),
                    maxLines: 2, // Allow two lines for title
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      Text(
                        AppHelper.translate(Activity.activityTypeString(node.data.type) ?? 'task').toTitleCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Status and Action (right)
            if (isLearned)
              const Padding(
                padding: EdgeInsets.only(right: 8.0),
                child: Icon(
                  Icons.check_circle_rounded, // More modern check icon
                  size: 20,
                  color: Colors.green,
                ),
              ),
            IconButton(
              onPressed: () => context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${widget.studyProgramId}?activity=${node.id}'),
              icon: Icon(
                Icons.play_circle_fill_rounded, // Filled/More prominent play icon
                color: Theme.of(context).colorScheme.primary,
              ),
              tooltip: 'Start Activity',
            ),
          ],
        ),
      ),
    );
  }

  // 💡 ENHANCEMENT: Refactored _getNodeIcon to pass learned status/color
  Widget _getNodeIcon(CurriculumEntity node) {
    final isStudent = controller.user.value?.role == 'student';
    final isLearned = isStudent && controller.learnedActivityIds.contains(node.id);

    return _getActivityIcon(
      Activity.activityTypeString(node.data.type) ?? 'task',
      color: isLearned ? Colors.green.shade700 : Theme.of(context).colorScheme.onSurface.withOpacity(0.8), // Use a slight color change for learned
    );
  }

  // 💡 ENHANCEMENT: Refactored _getActivityIcon to accept a color parameter and use ColorFilter
  Widget _getActivityIcon(String category, {Color? color}) {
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
      colorFilter: ColorFilter.mode(color ?? Theme.of(context).colorScheme.onSurface, BlendMode.srcIn), // Use ColorFilter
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
