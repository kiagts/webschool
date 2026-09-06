import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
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
import 'package:percent_indicator/circular_percent_indicator.dart';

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

class _StudyProgramDetailScreenState extends State<StudyProgramDetailScreen> with SingleTickerProviderStateMixin {
  StudyProgramDetailController get controller => Get.put(
    StudyProgramDetailController(studyProgramId: widget.studyProgramId, classroomId: widget.classroomId),
    tag: widget.studyProgramId,
  );

  late TabController _tabController;

  // Futuristic Soft Palette
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFFB7185);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<StudyProgramDetailController>(tag: widget.studyProgramId)) {
        Get.delete<StudyProgramDetailController>(tag: widget.studyProgramId);
      }
    });
    super.dispose();
  }

  // --- CONFIG: Activity Types Colors ---
  Map<String, dynamic> _getActivityTypeConfig(ActivityType type) {
    Color getSoftBg(Color color) => _isDark ? color.withOpacity(0.15) : color.withOpacity(0.08);

    switch (type) {
      case ActivityType.quiz:
        return {'label': AppHelper.translate('quiz').toTitleCase(), 'color': const Color(0xFF9C27B0), 'bg': getSoftBg(const Color(0xFF9C27B0))};
      case ActivityType.task:
        return {'label': AppHelper.translate('task').toTitleCase(), 'color': const Color(0xFFFF5722), 'bg': getSoftBg(const Color(0xFFFF5722))};
      case ActivityType.assignmentGrader:
        return {'label': AppHelper.translate('assignment').toTitleCase(), 'color': const Color(0xFFFF9800), 'bg': getSoftBg(const Color(0xFFFF9800))};
      case ActivityType.youtubeVideo:
        return {'label': AppHelper.translate('video').toTitleCase(), 'color': const Color(0xFFF44336), 'bg': getSoftBg(const Color(0xFFF44336))};
      case ActivityType.slideDeck:
        return {'label': AppHelper.translate('slides').toTitleCase(), 'color': const Color(0xFF2196F3), 'bg': getSoftBg(const Color(0xFF2196F3))};
      case ActivityType.readingMaterial:
        return {'label': AppHelper.translate('reading').toTitleCase(), 'color': const Color(0xFF009688), 'bg': getSoftBg(const Color(0xFF009688))};
      case ActivityType.textLesson:
        return {'label': AppHelper.translate('lesson').toTitleCase(), 'color': const Color(0xFF3F51B5), 'bg': getSoftBg(const Color(0xFF3F51B5))};
      case ActivityType.whiteboard:
        return {'label': AppHelper.translate('whiteboard').toTitleCase(), 'color': const Color(0xFF673AB7), 'bg': getSoftBg(const Color(0xFF673AB7))};
      case ActivityType.lessonPlan:
        return {'label': AppHelper.translate('plan').toTitleCase(), 'color': const Color(0xFF607D8B), 'bg': getSoftBg(const Color(0xFF607D8B))};
      default:
        return {'label': AppHelper.translate('activity').toTitleCase(), 'color': const Color(0xFF9E9E9E), 'bg': getSoftBg(const Color(0xFF9E9E9E))};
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
    switch (status) {
      case ActivityStatusUI.locked:
        return {'color': Colors.grey, 'icon': Icons.lock_outline_rounded, 'glow': false, 'tooltip': AppHelper.translate('locked').toTitleCase(), 'cardBg': _isDark ? const Color(0xFF252525) : const Color(0xFFF9FAFB)};
      case ActivityStatusUI.finished:
        return {'color': _emeraldSoft, 'icon': Icons.check_rounded, 'glow': true, 'tooltip': AppHelper.translate('class_finished').toTitleCase(), 'cardBg': _isDark ? _cardBg : const Color(0xFFF0FDF4)};
      case ActivityStatusUI.missing:
        return {'color': _roseSoft, 'icon': Icons.priority_high_rounded, 'glow': false, 'tooltip': AppHelper.translate('missing').toTitleCase(), 'cardBg': _isDark ? _cardBg : const Color(0xFFFFF1F2)};
      case ActivityStatusUI.onProgress:
      case ActivityStatusUI.classOpen:
        return {'color': _primarySoft, 'icon': Icons.play_arrow_rounded, 'glow': true, 'tooltip': AppHelper.translate('open').toTitleCase(), 'cardBg': _isDark ? _cardBg : const Color(0xFFEFF6FF)};
      case ActivityStatusUI.upcoming:
      default:
        return {'color': Theme.of(context).dividerColor, 'icon': Icons.circle_outlined, 'glow': false, 'tooltip': AppHelper.translate('upcoming').toTitleCase(), 'cardBg': _cardBg};
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      body: Obx(
        () => controller.firstLoading.value
            ? const Center(child: LoadingAnimationWidget())
            : controller.authorizedAccess.value == false
            ? const UnauthorizedWidget()
            : Align(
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
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                              child: _buildHeaderInfo(),
                            ),
                          ),
                          SliverPersistentHeader(
                            pinned: true,
                            delegate: _SliverAppBarDelegate(
                              TabBar(
                                controller: _tabController,
                                labelColor: _primarySoft,
                                unselectedLabelColor: _textSub,
                                indicatorColor: _primarySoft,
                                indicatorSize: TabBarIndicatorSize.label,
                                dividerColor: _borderColor,
                                labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                tabs: [
                                  Tab(text: AppHelper.translate('overview').toTitleCase()),
                                  Tab(text: AppHelper.translate('curriculum').toTitleCase()),
                                  Tab(text: AppHelper.translate('statistics').toTitleCase()),
                                ],
                              ),
                              _cardBg,
                            ),
                          ),
                          SliverPadding(
                            padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                            sliver: _buildCurrentTabSliver(),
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

  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Obx(() {
        if (controller.firstLoading.value) return const SizedBox.shrink();
        return Text(
          (controller.studyProgram.value?.name ?? AppHelper.translate('study_program')).toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
        );
      }),
    );
  }

  Widget _buildHeaderInfo() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: 80,
            height: 80,
            child: PhotoViewerImage(
              placeholder: (_, __) => const Center(child: LoadingAnimationWidget(height: 20)),
              imageUrl: (controller.studyProgram.value?.image ?? '').isNotEmpty ? controller.studyProgram.value!.image! : 'assets/images/raster/course_bg.webp',
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                controller.studyProgram.value?.name ?? '',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textMain, height: 1.2, letterSpacing: -0.2),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  ImageWidget(
                    imageUrl: controller.author.value?.image,
                    width: 18,
                    height: 18,
                    borderRadius: 18,
                    bgColor: AppHelper.getBgImageColor(controller.author.value?.id),
                    initialFontSize: 8,
                    initial: AppHelper.getInitials(controller.author.value?.name),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      "${AppHelper.translate('instructor').toTitleCase()}: ${controller.author.value?.name ?? ''}",
                      style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Obx(() {
                  final moduleCount = controller.roots.where((n) => n.type == CurriculumEntityType.module).length;
                  final activityCount = controller.roots.expand((n) => n.children).expand((n) => n.children).where((n) => n.type == CurriculumEntityType.activity).length;
                  return Row(
                    children: [
                      _buildCompactBadge(Remix.price_tag_3_line, controller.subject.value?.name ?? AppHelper.translate('unknown'), _primarySoft),
                      const SizedBox(width: 8),
                      _buildCompactBadge(Remix.stack_line, "$moduleCount ${AppHelper.translate('modules')}", Colors.orange),
                      const SizedBox(width: 8),
                      _buildCompactBadge(Remix.task_line, "$activityCount ${AppHelper.translate('activities')}", Colors.teal),
                    ],
                  );
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactBadge(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(_isDark ? 0.15 : 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            text.toTitleCase(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTabSliver() {
    switch (_tabController.index) {
      case 0:
        return _buildOverviewSliver();
      case 1:
        return _buildCurriculumSliver();
      case 2:
        return _buildStatisticSliver();
      default:
        return const SliverToBoxAdapter(child: SizedBox());
    }
  }

  // 1. OVERVIEW SLIVER
  Widget _buildOverviewSliver() {
    final hasDescription = controller.studyProgram.value?.briefDescription?.isNotEmpty ?? false;
    final hasObjective = controller.studyProgram.value?.objectives.isNotEmpty ?? false;
    final hasSyllabus = (controller.studyProgram.value?.syllabusUrl ?? '') != '';

    if (!hasDescription && !hasObjective && !hasSyllabus) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Remix.file_list_3_line, size: 40, color: _textSub.withOpacity(0.3)),
                const SizedBox(height: 12),
                Text(AppHelper.translate('no_overview_data'), style: TextStyle(fontSize: 12, color: _textSub)),
              ],
            ),
          ),
        ),
      );
    }

    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasDescription) ...[
            Text(
              AppHelper.translate('description').toTitleCase(),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
            ),
            const SizedBox(height: 10),
            ReadMoreText(
              controller.studyProgram.value!.briefDescription!,
              trimMode: TrimMode.Line,
              trimLines: 4,
              colorClickableText: _primarySoft,
              trimCollapsedText: ' ${AppHelper.translate('show_more')}',
              trimExpandedText: ' ${AppHelper.translate('show_less')}',
              style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
              moreStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              lessStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 24),
          ],
          if (hasObjective) ...[
            Text(
              AppHelper.translate('what_you_will_learn').toTitleCase(),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
            ),
            const SizedBox(height: 12),
            StaggeredGrid.count(
              crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
              crossAxisSpacing: 16,
              mainAxisSpacing: 12,
              children: controller.studyProgram.value!.objectives!.map((objective) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _primarySoft.withOpacity(0.3)),
                      ),
                      child: Icon(Remix.focus_2_line, color: _primarySoft, size: 12),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(objective, style: TextStyle(fontSize: 12, height: 1.4, color: _textSub)),
                    ),
                  ],
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
          ],
          if (hasSyllabus) ...[
            Text(
              AppHelper.translate('syllabus').toTitleCase(),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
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
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _primarySoft.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.download_cloud_2_line, size: 14, color: _primarySoft),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate('download_syllabus').toTitleCase(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _primarySoft),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 2. CURRICULUM SLIVER (NEW NODE DESIGN)
  Widget _buildCurriculumSliver() {
    return Obx(() {
      if (controller.roots.isEmpty) {
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Center(
              child: Text(AppHelper.translate('no_curriculum_data'), style: TextStyle(fontSize: 12, color: _textSub)),
            ),
          ),
        );
      }

      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStudentMissingNotification(),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: controller.roots.length,
              itemBuilder: (context, index) {
                final isLastRoot = index == controller.roots.length - 1;
                return _DetailCurriculumTreeItem(
                  key: Key(controller.roots[index].id),
                  node: controller.roots[index],
                  userRole: controller.user.value?.role,
                  learnedIds: controller.learnedActivityIds,
                  activityConfigHelper: _getActivityTypeConfig,
                  statusLogicHelper: _getActivityStatus,
                  statusVisualHelper: _getStatusVisuals,
                  onActivityTap: (node) => context.push('${AppUrl.classroom}/${widget.classroomId}/study-program/${widget.studyProgramId}?activity=${node.id}'),
                  onStatusTap: (node) => _showAdminInsights(context, node),
                  ancestorIsLast: const [],
                  isLast: isLastRoot,
                );
              },
            ),
            const SizedBox(height: 50),
          ],
        ),
      );
    });
  }

  // 3. STATISTIC SLIVER
  Widget _buildStatisticSliver() {
    return Obx(() {
      final isStudent = controller.user.value?.role == 'student';

      if (isStudent) {
        final totalAct = controller.totalActivities;
        final completedAct = controller.learnedActivityIds.length;
        final ownProgress = controller.ownProgress;

        int missingCount = 0;
        void checkMissing(List<CurriculumEntity> nodes) {
          for (var node in nodes) {
            if (node.type == CurriculumEntityType.activity) {
              if (_getActivityStatus(node) == ActivityStatusUI.finished && !controller.learnedActivityIds.contains(node.id)) {
                missingCount++;
              }
            }
            checkMissing(node.children);
          }
        }

        checkMissing(controller.roots);

        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStatCard(
                title: AppHelper.translate('your_progress'),
                progress: ownProgress,
                subtitle: "$completedAct / $totalAct ${AppHelper.translate('completed')}",
                color: _primarySoft,
              ),
              const SizedBox(height: 12),
              _buildInfoCard(
                icon: Remix.alarm_warning_line,
                iconColor: _roseSoft,
                title: AppHelper.translate('missing_activities'),
                value: missingCount.toString(),
                desc: AppHelper.translate('needs_attention'),
              ),
              const SizedBox(height: 50),
            ],
          ),
        );
      } else {
        final classProgress = controller.averageClassProgress.value;
        final totalStudents = controller.studentsInClass.length;
        final totalAct = controller.totalActivities;

        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStatCard(
                title: AppHelper.translate('class_average_completion'),
                progress: classProgress,
                subtitle: AppHelper.translate('overall_progress'),
                color: _emeraldSoft,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildInfoCard(
                      icon: Remix.group_line,
                      iconColor: _primarySoft,
                      title: AppHelper.translate('total_students'),
                      value: totalStudents.toString(),
                      desc: AppHelper.translate('enrolled'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildInfoCard(
                      icon: Remix.task_line,
                      iconColor: Colors.orange,
                      title: AppHelper.translate('total_activities'),
                      value: totalAct.toString(),
                      desc: AppHelper.translate('curriculum'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 50),
            ],
          ),
        );
      }
    });
  }

  Widget _buildStatCard({required String title, required double progress, required String subtitle, required Color color}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [if (!_isDark) BoxShadow(color: color.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 8))],
      ),
      child: Row(
        children: [
          CircularPercentIndicator(
            radius: 32,
            lineWidth: 6,
            animation: true,
            percent: progress.isNaN ? 0.0 : progress,
            center: Text(
              "${((progress.isNaN ? 0 : progress) * 100).toInt()}%",
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textMain),
            ),
            circularStrokeCap: CircularStrokeCap.round,
            progressColor: color,
            backgroundColor: Theme.of(context).dividerColor.withOpacity(0.1),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toTitleCase(),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
                ),
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(fontSize: 11, color: _textSub)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({required IconData icon, required Color iconColor, required String title, required String value, required String desc}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: iconColor.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: _textMain),
          ),
          const SizedBox(height: 2),
          Text(
            title.toTitleCase(),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
          ),
          Text(desc, style: TextStyle(fontSize: 10, color: _textSub)),
        ],
      ),
    );
  }

  // --- MISSING ALERT ---
  Widget _buildStudentMissingNotification() {
    if (controller.user.value?.role != 'student') return const SizedBox.shrink();

    int missingCount = 0;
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
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF3B1E22) : const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _roseSoft.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: _roseSoft.withOpacity(0.15), shape: BoxShape.circle),
            child: const Icon(Remix.alarm_warning_fill, color: Color(0xFFE11D48), size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('missing_activities_title'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFE11D48)),
                ),
                const SizedBox(height: 2),
                Text(
                  AppHelper.translate('missing_activities_desc', args: [missingCount.toString()]),
                  style: const TextStyle(fontSize: 11, color: Color(0xFFE11D48)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAdminInsights(BuildContext context, CurriculumEntity node) {
    if (controller.user.value?.role == 'student') return;
    controller.loadActivityAnalytics(node.id);
    final currentSettings = node.data.settingsByClass[widget.classroomId] ?? ClassActivitySettings();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _scaffoldBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.75,
        child: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              TabBar(
                labelColor: _primarySoft,
                unselectedLabelColor: _textSub,
                indicatorColor: _primarySoft,
                indicatorSize: TabBarIndicatorSize.label,
                dividerColor: _borderColor,
                labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                tabs: [
                  Tab(text: AppHelper.translate('settings').toTitleCase(), icon: const Icon(Remix.settings_3_line, size: 16)),
                  Tab(text: AppHelper.translate('student_insight').toTitleCase(), icon: const Icon(Remix.bar_chart_grouped_line, size: 16)),
                ],
              ),
              Expanded(
                child: TabBarView(
                  physics: const BouncingScrollPhysics(),
                  children: [
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('visibility_and_status').toTitleCase(),
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
                          ),
                          const SizedBox(height: 4),
                          Text(AppHelper.translate('control_access_desc'), style: TextStyle(fontSize: 11, color: _textSub)),
                          const SizedBox(height: 20),
                          _buildStatusOption(ctx, Remix.lock_line, Colors.grey, AppHelper.translate('lock_activity').toTitleCase(), AppHelper.translate('lock_activity_desc'), () {
                            Navigator.pop(ctx);
                            controller.updateActivitySettings(activityId: node.id, newSettings: currentSettings.copyWith(isLocked: true));
                          }),
                          _buildStatusOption(ctx, Remix.play_circle_line, Colors.blue, AppHelper.translate('open_class').toTitleCase(), AppHelper.translate('open_class_desc'), () {
                            Navigator.pop(ctx);
                            controller.updateActivitySettings(
                              activityId: node.id,
                              newSettings: currentSettings.copyWith(status: 'onProgress', isLocked: false),
                            );
                          }),
                          _buildStatusOption(ctx, Remix.checkbox_circle_line, _emeraldSoft, AppHelper.translate('mark_finished').toTitleCase(), AppHelper.translate('mark_finished_desc'), () {
                            Navigator.pop(ctx);
                            controller.updateActivitySettings(
                              activityId: node.id,
                              newSettings: currentSettings.copyWith(status: 'finished', isLocked: false),
                            );
                          }),
                          _buildStatusOption(ctx, Remix.refresh_line, Colors.orange, AppHelper.translate('reset').toTitleCase(), AppHelper.translate('reset_desc'), () {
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
                      if (controller.loadingAnalytics.value) return const Center(child: LoadingAnimationWidget(height: 30));
                      final analytics = controller.currentActivityAnalytics;
                      final total = analytics.length;
                      final completed = analytics.where((s) => s.isCompleted).length;

                      if (total == 0) {
                        return Center(
                          child: Text(AppHelper.translate('no_students'), style: TextStyle(fontSize: 12, color: _textSub)),
                        );
                      }

                      return Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                            color: _primarySoft.withOpacity(0.05),
                            child: Row(
                              children: [
                                CircularPercentIndicator(
                                  radius: 22,
                                  lineWidth: 4,
                                  percent: total == 0 ? 0 : completed / total,
                                  center: Text("${((completed / total) * 100).toInt()}%", style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11)),
                                  progressColor: _primarySoft,
                                  backgroundColor: Theme.of(context).dividerColor.withOpacity(0.1),
                                  circularStrokeCap: CircularStrokeCap.round,
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(AppHelper.translate('completion_rate').toTitleCase(), style: TextStyle(fontSize: 11, color: _textSub)),
                                    const SizedBox(height: 2),
                                    Text(
                                      "$completed / $total ${AppHelper.translate('students').toTitleCase()}",
                                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: _textMain),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView.separated(
                              padding: const EdgeInsets.all(20),
                              physics: const BouncingScrollPhysics(),
                              itemCount: analytics.length,
                              separatorBuilder: (_, __) => Divider(height: 20, color: Theme.of(context).dividerColor.withOpacity(0.05)),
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
                                    ImageWidget(imageUrl: item.student.image, width: 32, height: 32, borderRadius: 16, initialFontSize: 10, initial: AppHelper.getInitials(item.student.name), bgColor: AppHelper.getBgImageColor(item.student.id)),
                                    const SizedBox(width: 12),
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
                                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textMain),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (item.isCompleted)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(color: _emeraldSoft.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                                                  child: Text(
                                                    AppHelper.translate('completed').toUpperCase(),
                                                    style: TextStyle(fontSize: 8, color: _emeraldSoft, fontWeight: FontWeight.bold),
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
                                                    Text(AppHelper.translate('first_access'), style: TextStyle(fontSize: 9, color: _textSub)),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      item.firstAccessedAt != null ? dateFormat.format(item.firstAccessedAt!) : "-",
                                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textMain),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(AppHelper.translate('last_access'), style: TextStyle(fontSize: 9, color: _textSub)),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      item.lastAccessedAt != null ? dateFormat.format(item.lastAccessedAt!) : "-",
                                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _textMain),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(AppHelper.translate('duration'), style: TextStyle(fontSize: 9, color: _textSub)),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      formatDuration(item.totalTimeSpentSeconds),
                                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _primarySoft),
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
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 16),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 11, color: Theme.of(ctx).disabledColor)),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        tileColor: Theme.of(context).dividerColor.withOpacity(0.02),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SLIVER DELEGATE UNTUK PINNED TABBAR
// -----------------------------------------------------------------------------
class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar, this.backgroundColor);

  final TabBar _tabBar;
  final Color backgroundColor;

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: backgroundColor,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}

// =====================================================================
// MODERN NODE TREE DESIGN
// =====================================================================
class _DetailCurriculumTreeItem extends StatefulWidget {
  final CurriculumEntity node;
  final String? userRole;
  final List<String> learnedIds;
  final Map<String, dynamic> Function(ActivityType) activityConfigHelper;
  final ActivityStatusUI Function(CurriculumEntity) statusLogicHelper;
  final Map<String, dynamic> Function(ActivityStatusUI) statusVisualHelper;
  final Function(CurriculumEntity) onActivityTap;
  final Function(CurriculumEntity) onStatusTap;
  final List<bool> ancestorIsLast;
  final bool isLast;

  const _DetailCurriculumTreeItem({
    super.key,
    required this.node,
    required this.userRole,
    required this.learnedIds,
    required this.activityConfigHelper,
    required this.statusLogicHelper,
    required this.statusVisualHelper,
    required this.onActivityTap,
    required this.onStatusTap,
    required this.ancestorIsLast,
    required this.isLast,
  });

  @override
  State<_DetailCurriculumTreeItem> createState() => _DetailCurriculumTreeItemState();
}

class _DetailCurriculumTreeItemState extends State<_DetailCurriculumTreeItem> {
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
      for (var child in node.children) checkNode(child);
    }

    if (widget.node.type != CurriculumEntityType.activity) {
      for (var child in widget.node.children) checkNode(child);
    }
    return hasActive;
  }

  // Fungsi memunculkan BottomSheet Detail/Description
  void _showNodeDetail(BuildContext context, CurriculumEntity node, Color primaryColor) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF4F7FC);
    final textMain = Theme.of(context).colorScheme.onSurface;
    final textSub = Theme.of(context).colorScheme.onSurface.withOpacity(0.6);

    String typeLabel = 'Task';
    if (node.type == CurriculumEntityType.module) typeLabel = 'Module';
    if (node.type == CurriculumEntityType.learningUnit) typeLabel = 'Learning Unit';
    if (node.type == CurriculumEntityType.activity) typeLabel = Activity.activityTypeString(node.data.type)?.toTitleCase() ?? 'Activity';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).padding.bottom),
          child: FractionallySizedBox(
            heightFactor: 0.5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(top: 12, bottom: 16),
                    decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          typeLabel,
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: primaryColor),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        node.title,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: textMain, letterSpacing: -0.3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.08)),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    physics: const BouncingScrollPhysics(),
                    child: Text(
                      node.briefDescription ?? AppHelper.translate('no_description_provided'),
                      style: TextStyle(fontSize: 13, height: 1.6, color: textSub),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isModule = widget.node.type == CurriculumEntityType.module;
    final isUnit = widget.node.type == CurriculumEntityType.learningUnit;
    final isContainer = isModule || isUnit;

    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textMain = Theme.of(context).colorScheme.onSurface;
    final Color textSub = Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

    final Color treeLineColor = isDark ? const Color(0xFF374151) : Colors.grey.shade300;
    final Color borderColor = isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color solidModuleBg = Color.alphaBlend(primaryColor.withOpacity(isDark ? 0.08 : 0.04), Theme.of(context).cardColor);

    final double stepWidth = isDesktop ? 24.0 : 16.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // TREE LINE
              SizedBox(
                width: (widget.ancestorIsLast.length + 1) * stepWidth,
                child: CustomPaint(
                  painter: _TreeLinePainter(
                    ancestorIsLast: widget.ancestorIsLast,
                    isLast: widget.isLast,
                    lineColor: treeLineColor,
                    stepWidth: stepWidth,
                  ),
                ),
              ),
              const SizedBox(width: 4),

              // NODE CARD
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isContainer ? 6.0 : 4.0),
                  child: isContainer ? _buildContainerNode(isModule, isUnit, solidModuleBg, borderColor, textMain, textSub, primaryColor) : _buildActivityNode(textMain, textSub, primaryColor),
                ),
              ),
            ],
          ),
        ),

        // CHILDREN
        if (_isExpanded && isContainer)
          if (widget.node.children.isEmpty)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: (widget.ancestorIsLast.length + 2) * stepWidth,
                    child: CustomPaint(
                      painter: _TreeLinePainter(
                        ancestorIsLast: [...widget.ancestorIsLast, widget.isLast],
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
            ...widget.node.children.asMap().entries.map((entry) {
              final childIndex = entry.key;
              final childNode = entry.value;
              final childIsLast = childIndex == widget.node.children.length - 1;

              return _DetailCurriculumTreeItem(
                key: Key(childNode.id),
                node: childNode,
                userRole: widget.userRole,
                learnedIds: widget.learnedIds,
                activityConfigHelper: widget.activityConfigHelper,
                statusLogicHelper: widget.statusLogicHelper,
                statusVisualHelper: widget.statusVisualHelper,
                onActivityTap: widget.onActivityTap,
                onStatusTap: widget.onStatusTap,
                ancestorIsLast: [...widget.ancestorIsLast, widget.isLast],
                isLast: childIsLast,
              );
            }),
      ],
    );
  }

  Widget _buildContainerNode(bool isModule, bool isUnit, Color solidModuleBg, Color borderColor, Color textMain, Color textSub, Color primaryColor) {
    final hasDescription = widget.node.briefDescription != null && widget.node.briefDescription!.isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _isExpanded = !_isExpanded),
        borderRadius: BorderRadius.circular(10),
        hoverColor: textMain.withOpacity(0.02),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isModule ? solidModuleBg : Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: 0.5),
          ),
          child: Row(
            children: [
              _buildIcon(),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.node.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isModule ? 12 : 11,
                    fontWeight: isModule ? FontWeight.w600 : FontWeight.w500,
                    color: textMain.withOpacity(isModule ? 1 : 0.9),
                  ),
                ),
              ),
              if (hasDescription)
                InkWell(
                  onTap: () => _showNodeDetail(context, widget.node, primaryColor),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Icon(Remix.information_line, size: 14, color: textSub),
                  ),
                ),
              const SizedBox(width: 4),
              AnimatedRotation(
                turns: _isExpanded ? 0.25 : 0,
                duration: const Duration(milliseconds: 200),
                child: Icon(EvaIcons.arrowIosForward, size: 14, color: textSub),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActivityNode(Color textMain, Color textSub, Color primaryColor) {
    final status = widget.statusLogicHelper(widget.node);
    final visuals = widget.statusVisualHelper(status);
    final meta = widget.activityConfigHelper(widget.node.data.type);

    final bool isLearned = (status == ActivityStatusUI.finished) && widget.learnedIds.contains(widget.node.id);
    final bool isMissing = (status == ActivityStatusUI.finished) && !isLearned && widget.userRole == 'student';
    final bool isLockedForStudent = status == ActivityStatusUI.locked && widget.userRole == 'student';
    final bool hasDescription = widget.node.briefDescription != null && widget.node.briefDescription!.isNotEmpty;

    Color cardBg = Theme.of(context).scaffoldBackgroundColor;
    if (isMissing) {
      cardBg = Theme.of(context).brightness == Brightness.dark ? const Color(0xFF3B1E22) : const Color(0xFFFFF1F2);
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (isLockedForStudent) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('activity_locked')), duration: const Duration(seconds: 2)));
          } else {
            widget.onActivityTap(widget.node);
          }
        },
        borderRadius: BorderRadius.circular(10),
        hoverColor: textMain.withOpacity(0.02),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              _buildIcon(),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.node.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textMain),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: meta['bg'], borderRadius: BorderRadius.circular(4)),
                          child: Text(
                            "${meta['label']}",
                            style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: meta['color']),
                          ),
                        ),
                        if (isLearned)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Remix.check_line, size: 8, color: Color(0xFF10B981)),
                                const SizedBox(width: 2),
                                Text(
                                  AppHelper.translate('completed').toUpperCase(),
                                  style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Color(0xFF10B981)),
                                ),
                              ],
                            ),
                          )
                        else if (isMissing)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE11D48).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Remix.error_warning_line, size: 8, color: Color(0xFFE11D48)),
                                const SizedBox(width: 2),
                                Text(
                                  AppHelper.translate('missing').toUpperCase(),
                                  style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Color(0xFFE11D48)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              // Actions Indicator (Right side)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasDescription)
                    InkWell(
                      onTap: () => _showNodeDetail(context, widget.node, primaryColor),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(color: textSub.withOpacity(0.05), borderRadius: BorderRadius.circular(6)),
                        child: Icon(Remix.information_line, size: 12, color: textSub),
                      ),
                    ),
                  Tooltip(
                    message: visuals['tooltip'],
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: visuals['color'],
                        shape: BoxShape.circle,
                        boxShadow: visuals['glow'] ? [BoxShadow(color: (visuals['color'] as Color).withOpacity(0.4), blurRadius: 4, offset: const Offset(0, 1))] : null,
                      ),
                      child: visuals['icon'] != null && visuals['glow'] ? Icon(visuals['icon'], size: 8, color: Colors.white) : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (widget.userRole != 'student')
                    InkWell(
                      onTap: () => widget.onStatusTap(widget.node),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                        child: Icon(Remix.settings_3_line, size: 12, color: Theme.of(context).primaryColor),
                      ),
                    )
                  else if (isLockedForStudent)
                    Icon(Remix.lock_line, size: 14, color: textSub)
                  else
                    Icon(Remix.arrow_right_s_line, size: 14, color: textSub),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIcon() {
    if (widget.node.type == CurriculumEntityType.module) {
      return Icon(EvaIcons.cube, color: Colors.blue.shade400, size: 18);
    } else if (widget.node.type == CurriculumEntityType.learningUnit) {
      return Icon(EvaIcons.bookOpenOutline, color: Colors.teal.shade400, size: 16);
    } else {
      final type = Activity.activityTypeString(widget.node.data.type) ?? 'task';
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
      return SvgPicture.asset('assets/images/vector/$icon', height: 16, colorFilter: ColorFilter.mode(c, BlendMode.srcIn));
    }
  }
}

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
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final double halfStep = stepWidth / 2;
    final double halfHeight = size.height / 2;
    final double radius = 8.0;

    for (int i = 0; i < ancestorIsLast.length; i++) {
      if (!ancestorIsLast[i]) {
        double x = (i * stepWidth) + halfStep;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
    }

    double currentX = (ancestorIsLast.length * stepWidth) + halfStep;

    if (!isLast) {
      canvas.drawLine(Offset(currentX, 0), Offset(currentX, size.height), paint);
      final path = Path();
      path.moveTo(currentX, halfHeight - radius);
      path.quadraticBezierTo(currentX, halfHeight, currentX + radius, halfHeight);
      path.lineTo(size.width, halfHeight);
      canvas.drawPath(path, paint);
    } else {
      canvas.drawLine(Offset(currentX, 0), Offset(currentX, halfHeight - radius), paint);
      final path = Path();
      path.moveTo(currentX, halfHeight - radius);
      path.quadraticBezierTo(currentX, halfHeight, currentX + radius, halfHeight);
      path.lineTo(size.width, halfHeight);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
