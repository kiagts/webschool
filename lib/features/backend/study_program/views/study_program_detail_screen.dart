import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:readmore/readmore.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/unauthorized_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../../models/curriculum/curriculum_entity.dart';
import '../controllers/study_program_detail_controller.dart';
import 'package:intl/intl.dart';

enum ActivityStatusUI { upcoming, onProgress, finished, locked, missing, classOpen }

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

  // --- CONFIG: Activity Types Colors ---
  Map<String, dynamic> _getActivityTypeConfig(ActivityType type) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Color getSoftBg(Color color) => isDark ? color.withOpacity(0.15) : color.withOpacity(0.08);

    switch (type) {
      case ActivityType.quiz:
        const c = Color(0xFF9C27B0);
        return {'label': 'Quiz', 'color': c, 'bg': getSoftBg(c)};
      case ActivityType.task:
        const c = Color(0xFFFF5722);
        return {'label': 'Task', 'color': c, 'bg': getSoftBg(c)};
      case ActivityType.assignmentGrader:
        const c = Color(0xFFFF9800);
        return {'label': 'Assignment', 'color': c, 'bg': getSoftBg(c)};
      case ActivityType.youtubeVideo:
        const c = Color(0xFFF44336);
        return {'label': 'Video', 'color': c, 'bg': getSoftBg(c)};
      case ActivityType.slideDeck:
        const c = Color(0xFF2196F3);
        return {'label': 'Slides', 'color': c, 'bg': getSoftBg(c)};
      case ActivityType.readingMaterial:
        const c = Color(0xFF009688);
        return {'label': 'Reading', 'color': c, 'bg': getSoftBg(c)};
      case ActivityType.textLesson:
        const c = Color(0xFF3F51B5);
        return {'label': 'Lesson', 'color': c, 'bg': getSoftBg(c)};
      case ActivityType.whiteboard:
        const c = Color(0xFF673AB7);
        return {'label': 'Whiteboard', 'color': c, 'bg': getSoftBg(c)};
      case ActivityType.lessonPlan:
        const c = Color(0xFF607D8B);
        return {'label': 'Plan', 'color': c, 'bg': getSoftBg(c)};
      default:
        const c = Color(0xFF9E9E9E);
        return {'label': 'Activity', 'color': c, 'bg': getSoftBg(c)};
    }
  }

  // --- LOGIC: Get Class Status ---
  ActivityStatusUI _getActivityStatus(CurriculumEntity node) {
    final settings = node.data.settingsByClass[widget.classroomId] ?? ClassActivitySettings();
    if (settings.isLocked) return ActivityStatusUI.locked;
    if (settings.status == 'finished') return ActivityStatusUI.finished;
    if (settings.status == 'onProgress') return ActivityStatusUI.classOpen;
    return ActivityStatusUI.upcoming;
  }

  // --- CONFIG: Status Visuals ---
  Map<String, dynamic> _getStatusVisuals(ActivityStatusUI status) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = Theme.of(context).cardColor;

    switch (status) {
      case ActivityStatusUI.locked:
        return {'color': Colors.grey, 'icon': Icons.lock_outline_rounded, 'glow': false, 'tooltip': 'Locked', 'cardBg': cardColor, 'opacity': 0.5};
      case ActivityStatusUI.finished:
        return {'color': Colors.green, 'icon': Icons.check_rounded, 'glow': true, 'tooltip': 'Class Finished', 'cardBg': isDark ? cardColor : const Color(0xFFF1F8E9), 'opacity': 1.0};
      case ActivityStatusUI.missing:
        return {'color': Colors.redAccent, 'icon': Icons.priority_high_rounded, 'glow': false, 'tooltip': 'Missing', 'cardBg': isDark ? cardColor : const Color(0xFFFFEBEE), 'opacity': 1.0};
      case ActivityStatusUI.onProgress:
      case ActivityStatusUI.classOpen:
        return {'color': Colors.blue, 'icon': Icons.play_arrow_rounded, 'glow': true, 'tooltip': 'Open', 'cardBg': isDark ? cardColor : const Color(0xFFE3F2FD), 'opacity': 1.0};
      case ActivityStatusUI.upcoming:
      default:
        return {'color': Theme.of(context).dividerColor, 'icon': Icons.circle_outlined, 'glow': false, 'tooltip': 'Upcoming', 'cardBg': cardColor, 'opacity': 1.0};
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(),
      tabletBuilder: (context, constraints) => desktopBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  // --- SCAFFOLDS ---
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
                _buildSliverAppBar(),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: kSpacing),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeaderInfoMobile(),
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
    appBar: AppBar(backgroundColor: Theme.of(context).cardColor.withOpacity(0.9), elevation: 0),
    body: Obx(
      () => controller.firstLoading.value
          ? LoadingAnimationWidget()
          : SingleChildScrollView(
              padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isTablet(context) ? kSpacing : desktopContentPadding),
              child: Padding(
                padding: const EdgeInsets.only(top: 80),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(controller.studyProgram.value?.name ?? '', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 16),
                          _buildAuthor(),
                          const SizedBox(height: 24),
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
                    const SizedBox(width: 40),
                    Flexible(flex: 2, child: _buildDesktopOverview()),
                  ],
                ),
              ),
            ),
    ),
  );

  // --- WIDGETS ---
  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 250.0,
      floating: false,
      pinned: true,
      backgroundColor: Theme.of(context).cardColor,
      elevation: 0,
      leadingWidth: 50,
      leading: Padding(
        padding: const EdgeInsets.only(left: 8.0),
        child: CircleAvatar(
          backgroundColor: Theme.of(context).cardColor.withOpacity(0.8),
          child: BackButton(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
      title: Obx(
        () => AnimatedOpacity(
          opacity: _showAppBarTitle.value ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 200),
          child: Text(
            controller.studyProgram.value?.name ?? '',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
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
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withOpacity(0.6)]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderInfoMobile() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          controller.studyProgram.value?.name ?? '',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface, height: 1.2),
        ),
        const SizedBox(height: 12),
        _buildAuthor(),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(EvaIcons.bookOpenOutline, size: 14, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 6),
              Text(
                controller.subject.value?.name ?? 'Unknown Subject',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Obx(() {
            final moduleCount = controller.roots.where((n) => n.type == CurriculumEntityType.module).length;
            final activityCount = controller.roots.expand((n) => n.children).expand((n) => n.children).where((n) => n.type == CurriculumEntityType.activity).length;
            return Row(
              children: [
                _buildChip(EvaIcons.layersOutline, '$moduleCount Modules'),
                const SizedBox(width: 8),
                _buildChip(EvaIcons.activityOutline, '$activityCount Activities'),
                if ((controller.studyProgram.value?.syllabusUrl ?? '') != '') ...[
                  const SizedBox(width: 8),
                  _buildSyllabusButton(compact: true),
                ],
              ],
            );
          }),
        ),
      ],
    );
  }

  Widget _buildSyllabusButton({bool compact = false}) {
    return InkWell(
      onTap: () async {
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: "syllabus_${controller.studyProgram.value?.name}",
            link: LinkDetails(link: controller.studyProgram.value?.syllabusUrl ?? ''),
            fileExtension: "pdf",
          );
        } else {
          await FileSaver.instance.saveAs(
            name: "syllabus_${controller.studyProgram.value?.name}",
            link: LinkDetails(link: controller.studyProgram.value?.syllabusUrl ?? ''),
            fileExtension: "pdf",
            mimeType: MimeType.pdf,
          );
        }
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 6 : 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(compact ? 20 : 12),
          border: Border.all(color: Theme.of(context).colorScheme.primary.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisAlignment: compact ? MainAxisAlignment.start : MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.downloadOutline, size: 16, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 6),
            Text(
              "Download Syllabus",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Theme.of(context).hintColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Theme.of(context).hintColor),
          ),
        ],
      ),
    );
  }

  Widget briefDescription() => ReadMoreText(
    controller.studyProgram.value?.briefDescription ?? '',
    trimMode: TrimMode.Line,
    trimLines: 3,
    colorClickableText: Theme.of(context).colorScheme.primary,
    trimCollapsedText: ' Show more',
    trimExpandedText: ' Show less',
    style: TextStyle(fontSize: 14, height: 1.5, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
    moreStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
  );

  Widget objective() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(AppHelper.translate('what_you_will_learn').toTitleCase(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        children: (controller.studyProgram.value?.objectives ?? []).map((objective) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(EvaIcons.checkmarkCircle2, color: Theme.of(context).colorScheme.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(objective, style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8))),
              ),
            ],
          );
        }).toList(),
      ),
    ],
  );

  Widget _buildAuthor() => Row(
    children: [
      ImageWidget(imageUrl: controller.author.value?.image, width: 36, height: 36, borderRadius: 36, bgColor: AppHelper.getBgImageColor(controller.author.value?.id), initial: AppHelper.getInitials(controller.author.value?.name)),
      const SizedBox(width: 10),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Instructor",
            style: TextStyle(fontSize: 10, color: Theme.of(context).hintColor),
          ),
          Text(
            controller.author.value?.name ?? '',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ],
  );

  Widget _buildDesktopOverview() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 16)],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: PhotoViewerImage(imageUrl: controller.studyProgram.value?.image ?? 'assets/images/raster/course_bg.webp', fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(EvaIcons.bookOpenOutline, size: 16, color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(controller.subject.value?.name ?? 'Unknown', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Obx(() {
            final moduleCount = controller.roots.where((n) => n.type == CurriculumEntityType.module).length;
            final activityCount = controller.roots.expand((n) => n.children).expand((n) => n.children).where((n) => n.type == CurriculumEntityType.activity).length;
            return Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), shape: BoxShape.circle),
                      child: const Icon(EvaIcons.layersOutline, size: 16, color: Colors.orange),
                    ),
                    const SizedBox(width: 12),
                    Text("$moduleCount Modules", style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
                      child: const Icon(EvaIcons.activityOutline, size: 16, color: Colors.blue),
                    ),
                    const SizedBox(width: 12),
                    Text("$activityCount Activities", style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                  ],
                ),
              ],
            );
          }),
          if ((controller.studyProgram.value?.syllabusUrl ?? '') != '') ...[
            const SizedBox(height: 24),
            _buildSyllabusButton(compact: false),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // CURRICULUM SECTION
  // ---------------------------------------------------------------------------

  Widget curriculum() => Obx(() {
    final modules = controller.roots.where((node) => node.type == CurriculumEntityType.module).toList();
    if (modules.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(AppHelper.translate('curriculum').toTitleCase(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const Spacer(),
            Text(
              '${modules.length} Modules',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).hintColor),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 1. GLOBAL PROGRESS
        _buildLinearProgress(),

        // 2. MISSING ACTIVITIES NOTIFICATION
        _buildStudentMissingNotification(),

        const SizedBox(height: 24),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: modules.length,
          separatorBuilder: (context, index) => const SizedBox(height: 20),
          itemBuilder: (context, index) => _CustomModuleCard(
            module: modules[index],
            index: index + 1,
            userRole: controller.user.value?.role,
            learnedIds: controller.learnedActivityIds,
            activityConfigHelper: _getActivityTypeConfig,
            statusLogicHelper: _getActivityStatus,
            statusVisualHelper: _getStatusVisuals,
            classroomId: widget.classroomId,
            onActivityTap: (node) => context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${widget.studyProgramId}?activity=${node.id}'),
            onStatusTap: (node) => _showAdminInsights(context, node),
          ),
        ),
      ],
    );
  });

  Widget _buildLinearProgress() {
    return Obx(() {
      if (controller.firstLoading.value || controller.totalActivities == 0) return const SizedBox.shrink();
      final double progress = controller.averageClassProgress.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Class Completion Rate",
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).hintColor),
              ),
              Text(
                "${(progress * 100).toStringAsFixed(0)}%",
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearPercentIndicator(lineHeight: 8.0, percent: progress, backgroundColor: Theme.of(context).dividerColor.withOpacity(0.3), progressColor: Theme.of(context).colorScheme.primary, barRadius: const Radius.circular(10), padding: EdgeInsets.zero, animation: true, animationDuration: 800),
        ],
      );
    });
  }

  // --- STUDENT NOTIFICATION FOR MISSING ACTIVITIES ---
  Widget _buildStudentMissingNotification() {
    return Obx(() {
      if (controller.user.value?.role != 'student') return const SizedBox.shrink();

      int missingCount = 0;
      // Helper function to scan recursively
      void checkNodes(List<CurriculumEntity> nodes) {
        for (var node in nodes) {
          if (node.type == CurriculumEntityType.activity) {
            final status = _getActivityStatus(node);
            final isFinishedInClass = status == ActivityStatusUI.finished;
            final isLearnedByStudent = controller.learnedActivityIds.contains(node.id);

            if (isFinishedInClass && !isLearnedByStudent) {
              missingCount++;
            }
          }
          checkNodes(node.children);
        }
      }

      checkNodes(controller.roots);

      if (missingCount == 0) return const SizedBox.shrink();

      return Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4F4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(Icons.priority_high_rounded, color: Colors.red, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "You have missing activities!",
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFD32F2F)),
                  ),
                  Text("You missed $missingCount activities that are already finished in class.", style: const TextStyle(fontSize: 12, color: Color(0xFFD32F2F))),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  void _showAdminInsights(BuildContext context, CurriculumEntity node) {
    if (controller.user.value?.role == 'student') return;
    controller.loadActivityAnalytics(node.id);
    final currentSettings = node.data.settingsByClass[widget.classroomId] ?? ClassActivitySettings();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.8,
        child: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              TabBar(
                labelColor: Theme.of(context).colorScheme.primary,
                unselectedLabelColor: Colors.grey,
                indicatorColor: Theme.of(context).colorScheme.primary,
                dividerColor: Theme.of(context).dividerColor,
                tabs: const [
                  Tab(text: "Settings", icon: Icon(Icons.settings_outlined, size: 20)),
                  Tab(text: "Student Insight", icon: Icon(Icons.analytics_outlined, size: 20)),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Visibility & Status", style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                          Text("Control access for the entire class.", style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey)),
                          const SizedBox(height: 24),
                          _buildStatusOption(ctx, Icons.lock_outline_rounded, Colors.grey, "Lock Activity", "Students cannot access this.", () {
                            Navigator.pop(ctx);
                            controller.updateActivitySettings(activityId: node.id, newSettings: currentSettings.copyWith(isLocked: true));
                          }),
                          _buildStatusOption(ctx, Icons.play_circle_outline_rounded, Colors.blue, "Open Class", "Activity is open for work.", () {
                            Navigator.pop(ctx);
                            controller.updateActivitySettings(
                              activityId: node.id,
                              newSettings: currentSettings.copyWith(status: 'onProgress', isLocked: false),
                            );
                          }),
                          _buildStatusOption(ctx, Icons.check_circle_outline_rounded, Colors.green, "Mark Finished", "Mark class as finished.", () {
                            Navigator.pop(ctx);
                            controller.updateActivitySettings(
                              activityId: node.id,
                              newSettings: currentSettings.copyWith(status: 'finished', isLocked: false),
                            );
                          }),
                          _buildStatusOption(ctx, Icons.refresh_rounded, Colors.orange, "Reset", "Default state.", () {
                            Navigator.pop(ctx);
                            controller.updateActivitySettings(
                              activityId: node.id,
                              newSettings: currentSettings.copyWith(status: 'upcoming', isLocked: false),
                            );
                          }),
                        ],
                      ),
                    ),
                    Obx(() {
                      if (controller.loadingAnalytics.value) return Center(child: LoadingAnimationWidget());
                      final analytics = controller.currentActivityAnalytics;
                      final total = analytics.length;
                      final completed = analytics.where((s) => s.isCompleted).length;
                      if (total == 0)
                        return Center(
                          child: Text("No students in this class yet.", style: TextStyle(color: Theme.of(context).hintColor)),
                        );
                      return Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            color: Theme.of(context).colorScheme.primary.withOpacity(0.04),
                            child: Row(
                              children: [
                                CircularPercentIndicator(
                                  radius: 30,
                                  lineWidth: 6,
                                  percent: total == 0 ? 0 : completed / total,
                                  center: Text("${((completed / total) * 100).toInt()}%", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                  progressColor: Theme.of(context).colorScheme.primary,
                                  backgroundColor: Theme.of(context).dividerColor.withOpacity(0.3),
                                ),
                                const SizedBox(width: 20),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text("Completion Rate", style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                                    Text("$completed / $total Students", style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Divider(height: 1, color: Theme.of(context).dividerColor),
                          Expanded(
                            child: ListView.separated(
                              padding: const EdgeInsets.all(20),
                              itemCount: analytics.length,
                              separatorBuilder: (_, __) => Divider(height: 24, color: Theme.of(context).dividerColor.withOpacity(0.5)),
                              itemBuilder: (ctx, index) {
                                final item = analytics[index];
                                final dateFormat = DateFormat('dd MMM, HH:mm');
                                String formatDuration(int seconds) {
                                  if (seconds <= 0) return "-";
                                  if (seconds < 60) return "${seconds}s";
                                  final mins = seconds ~/ 60;
                                  if (mins < 60) return "${mins}m";
                                  final hrs = mins ~/ 60;
                                  final remMins = mins % 60;
                                  return "${hrs}h ${remMins}m";
                                }

                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ImageWidget(imageUrl: item.student.image, width: 40, height: 40, borderRadius: 20, initial: AppHelper.getInitials(item.student.name), bgColor: AppHelper.getBgImageColor(item.student.id)),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.student.name ?? '',
                                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (item.isCompleted)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(color: Colors.green.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                                                  child: const Text(
                                                    "Completed",
                                                    style: TextStyle(fontSize: 10, color: Colors.green, fontWeight: FontWeight.bold),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text("First Access", style: TextStyle(fontSize: 10, color: Theme.of(context).hintColor)),
                                                    const SizedBox(height: 2),
                                                    Text(item.firstAccessedAt != null ? dateFormat.format(item.firstAccessedAt!) : "-", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                                                  ],
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text("Last Access", style: TextStyle(fontSize: 10, color: Theme.of(context).hintColor)),
                                                    const SizedBox(height: 2),
                                                    Text(item.lastAccessedAt != null ? dateFormat.format(item.lastAccessedAt!) : "-", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                                                  ],
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text("Duration", style: TextStyle(fontSize: 10, color: Theme.of(context).hintColor)),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      formatDuration(item.totalTimeSpentSeconds),
                                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusOption(BuildContext ctx, IconData icon, Color color, String title, String subtitle, VoidCallback onTap) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}

// -----------------------------------------------------------------------------
// CUSTOM MODULE CARD (COMPLETE WITH LOGIC & UI UPDATES)
// -----------------------------------------------------------------------------

class _CustomModuleCard extends StatefulWidget {
  final CurriculumEntity module;
  final int index;
  final String? userRole;
  final String classroomId;
  final List<String> learnedIds;
  final Map<String, dynamic> Function(ActivityType) activityConfigHelper;
  final ActivityStatusUI Function(CurriculumEntity) statusLogicHelper;
  final Map<String, dynamic> Function(ActivityStatusUI) statusVisualHelper;
  final Function(CurriculumEntity) onActivityTap;
  final Function(CurriculumEntity) onStatusTap;

  const _CustomModuleCard({
    required this.module,
    required this.index,
    required this.userRole,
    required this.learnedIds,
    required this.activityConfigHelper,
    required this.statusLogicHelper,
    required this.statusVisualHelper,
    required this.classroomId,
    required this.onActivityTap,
    required this.onStatusTap,
  });

  @override
  State<_CustomModuleCard> createState() => _CustomModuleCardState();
}

class _CustomModuleCardState extends State<_CustomModuleCard> with SingleTickerProviderStateMixin {
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = _shouldStartExpanded();
  }

  bool _shouldStartExpanded() {
    bool hasActive = false;
    void checkNode(CurriculumEntity node) {
      if (node.type == CurriculumEntityType.activity) {
        final status = widget.statusLogicHelper(node);
        if (status == ActivityStatusUI.classOpen || status == ActivityStatusUI.onProgress) {
          hasActive = true;
        }
      }
      for (var child in node.children) {
        checkNode(child);
      }
    }

    for (var child in widget.module.children) {
      checkNode(child);
    }
    return hasActive;
  }

  // --- LOGIC PROGRESS ---
  Map<String, dynamic> _getModuleStats() {
    int units = 0;
    int activities = 0;
    int finishedCount = 0;

    void processNode(CurriculumEntity node) {
      if (node.type == CurriculumEntityType.learningUnit) {
        units++;
        for (var child in node.children) {
          processNode(child);
        }
      } else if (node.type == CurriculumEntityType.activity) {
        activities++;

        bool isFinished = false;
        if (widget.userRole == 'student') {
          // LOGIKA SISWA: Finished jika sudah dikerjakan (ada di learnedIds)
          if (widget.learnedIds.contains(node.id)) {
            isFinished = true;
          }
        } else {
          // LOGIKA ADMIN/GURU: Finished jika STATUS KELAS adalah 'finished'
          final status = widget.statusLogicHelper(node);
          if (status == ActivityStatusUI.finished) {
            isFinished = true;
          }
        }

        if (isFinished) {
          finishedCount++;
        }
      }
    }

    for (var child in widget.module.children) {
      processNode(child);
    }

    return {
      'units': units,
      'activities': activities,
      'finished': finishedCount,
      'progress': activities > 0 ? (finishedCount / activities) : 0.0,
    };
  }

  Color _getProgressColor(double progress, BuildContext context) {
    if (progress == 0) return Theme.of(context).disabledColor;
    if (progress < 0.3) return Colors.grey;
    if (progress < 0.8) return Colors.orange;
    return Colors.green;
  }

  @override
  Widget build(BuildContext context) {
    final stats = _getModuleStats();
    final int units = stats['units'];
    final int activities = stats['activities'];
    final int finished = stats['finished'];
    final double progress = stats['progress'];
    final int percentage = (progress * 100).toInt();
    final Color progressColor = _getProgressColor(progress, context);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        children: [
          // Header Modul
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            borderRadius: BorderRadius.vertical(top: const Radius.circular(20), bottom: Radius.circular(_isExpanded ? 0 : 20)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Label Chapter
                      Text(
                        "CHAPTER ${widget.index}",
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: Theme.of(context).colorScheme.primary),
                      ),
                      // Stats Kanan
                      Text(
                        "$units Units • $activities Activities",
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).hintColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.module.title,
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Theme.of(context).colorScheme.onSurface),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _isExpanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(Icons.keyboard_arrow_down_rounded, color: Theme.of(context).hintColor),
                      ),
                    ],
                  ),

                  // PROGRESS INFO (Di Bawah Judul)
                  if (activities > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        children: [
                          Icon(
                            percentage == 100 ? Icons.check_circle_rounded : Icons.pie_chart_rounded,
                            size: 16,
                            color: progressColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            "Completed: $finished/$activities ($percentage%)",
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: progressColor),
                          ),
                        ],
                      ),
                    ),

                  if (widget.module.briefDescription != null && widget.module.briefDescription!.isNotEmpty && _isExpanded)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        widget.module.briefDescription!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: Theme.of(context).hintColor, height: 1.4),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Content List
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _isExpanded
                ? Column(
                    children: [
                      Divider(height: 1, color: Theme.of(context).dividerColor),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: widget.module.children.asMap().entries.map((entry) {
                            final child = entry.value;
                            final isLastChild = entry.key == widget.module.children.length - 1;
                            if (child.type == CurriculumEntityType.learningUnit) {
                              return _buildLearningUnitGroup(context, child, isLastGroup: isLastChild);
                            } else {
                              return _buildActivityRow(context, child, isFirst: entry.key == 0, isLast: isLastChild);
                            }
                          }).toList(),
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildLearningUnitGroup(BuildContext context, CurriculumEntity unit, {bool isLastGroup = false}) {
    const double leftPadding = 8;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(leftPadding, 10, 20, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 4,
                height: 16,
                margin: const EdgeInsets.only(top: 2),
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondary, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unit.title.toUpperCase(),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: Theme.of(context).colorScheme.secondary),
                    ),
                    if (unit.briefDescription != null && unit.briefDescription!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          unit.briefDescription!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ...unit.children.asMap().entries.map((entry) {
          final isFirstChild = entry.key == 0;
          final isLastChild = entry.key == unit.children.length - 1;
          return _buildActivityRow(context, entry.value, isFirst: isFirstChild, isLast: isLastChild);
        }).toList(),
      ],
    );
  }

  Widget _buildActivityRow(BuildContext context, CurriculumEntity node, {bool isFirst = false, bool isLast = false}) {
    const double trackWidth = 40.0;
    final ActivityStatusUI status = widget.statusLogicHelper(node);
    final statusVisuals = widget.statusVisualHelper(status);
    final bool isLockedForStudent = status == ActivityStatusUI.locked && widget.userRole == 'student';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: trackWidth,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  top: isFirst ? 28 : 0,
                  bottom: isLast ? null : 0,
                  height: isLast ? 40 : null,
                  child: Container(width: 2, color: Theme.of(context).dividerColor),
                ),
                Positioned(
                  top: 28,
                  child: Tooltip(
                    message: statusVisuals['tooltip'],
                    child: InkWell(onTap: widget.userRole != 'student' ? () => widget.onStatusTap(node) : null, borderRadius: BorderRadius.circular(20), child: _buildStatusNode(context, statusVisuals)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16.0, right: 4.0, top: 4.0),
              child: InkWell(
                onTap: () {
                  if (isLockedForStudent) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("This activity is currently locked."), duration: Duration(seconds: 2)));
                  } else {
                    widget.onActivityTap(node);
                  }
                },
                borderRadius: BorderRadius.circular(16),
                child: _buildActivityContentCard(context, node, status),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusNode(BuildContext context, Map<String, dynamic> visuals) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: visuals['color'],
        shape: BoxShape.circle,
        boxShadow: visuals['glow'] ? [BoxShadow(color: (visuals['color'] as Color).withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2))] : null,
        border: Border.all(color: Theme.of(context).cardColor, width: 2),
      ),
      child: visuals['icon'] != null ? Icon(visuals['icon'], size: 10, color: Colors.white) : null,
    );
  }

  Widget _buildActivityContentCard(BuildContext context, CurriculumEntity node, ActivityStatusUI classStatus) {
    final meta = widget.activityConfigHelper(node.data.type);
    final visuals = widget.statusVisualHelper(classStatus);
    final bool isLearned = widget.learnedIds.contains(node.id);
    final bool isMissing = (classStatus == ActivityStatusUI.finished) && !isLearned && widget.userRole == 'student';

    Color cardBg = visuals['cardBg'];
    Color borderColor = Theme.of(context).dividerColor.withOpacity(0.1);

    if (isMissing) {
      bool isDark = Theme.of(context).brightness == Brightness.dark;
      cardBg = isDark ? const Color(0xFF442B2D) : const Color(0xFFFFF4F4);
      borderColor = Colors.red.withOpacity(0.5);
    }

    String classStatusLabel = '';
    Color classStatusColor = Colors.grey;
    if (classStatus == ActivityStatusUI.locked) {
      classStatusLabel = "Locked";
      classStatusColor = Colors.grey;
    } else if (classStatus == ActivityStatusUI.finished) {
      classStatusLabel = "Class Finished";
      classStatusColor = Colors.green;
    } else if (classStatus == ActivityStatusUI.classOpen) {
      classStatusLabel = "Open";
      classStatusColor = Colors.blue;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), offset: const Offset(0, 2), blurRadius: 6)],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark ? Colors.grey.withOpacity(0.1) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: (meta['color'] as Color).withOpacity(0.2), width: 1),
            ),
            padding: const EdgeInsets.all(10),
            child: _getNodeIconSimple(context, node, colorOverride: meta['color']),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  node.title,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).textTheme.bodyLarge?.color),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: meta['bg'], borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        "${meta['label']}",
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: meta['color']),
                      ),
                    ),
                    if (isLearned)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.green.withOpacity(0.3), width: 0.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.check_circle, size: 10, color: Colors.green),
                            SizedBox(width: 4),
                            Text(
                              "COMPLETED",
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.green),
                            ),
                          ],
                        ),
                      )
                    else if (isMissing)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.red.withOpacity(0.3), width: 0.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.warning_amber_rounded, size: 10, color: Colors.red),
                            SizedBox(width: 4),
                            Text(
                              "MISSING",
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.red),
                            ),
                          ],
                        ),
                      ),
                    if (classStatusLabel.isNotEmpty && !isLearned)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: classStatusColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: classStatusColor.withOpacity(0.2), width: 0.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(classStatus == ActivityStatusUI.locked ? Icons.lock_outline : Icons.info_outline_rounded, size: 10, color: classStatusColor),
                            const SizedBox(width: 4),
                            Text(
                              classStatusLabel.toUpperCase(),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: classStatusColor),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (classStatus != ActivityStatusUI.locked) Icon(Icons.chevron_right_rounded, color: Theme.of(context).dividerColor, size: 24),
        ],
      ),
    );
  }

  Widget _getNodeIconSimple(BuildContext context, CurriculumEntity node, {double size = 16, Color? colorOverride}) {
    String iconPath = 'assets/images/vector/note_icon.svg';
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
    return SvgPicture.asset(iconPath, width: size, height: size, colorFilter: ColorFilter.mode(colorOverride ?? Theme.of(context).colorScheme.primary, BlendMode.srcIn));
  }
}
