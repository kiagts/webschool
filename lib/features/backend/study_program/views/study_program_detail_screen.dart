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

// 🔥 Tambahkan SingleTickerProviderStateMixin untuk TabController
class _StudyProgramDetailScreenState extends State<StudyProgramDetailScreen> with SingleTickerProviderStateMixin {
  StudyProgramDetailController get controller => Get.put(
    StudyProgramDetailController(studyProgramId: widget.studyProgramId, classroomId: widget.classroomId),
    tag: widget.studyProgramId,
  );

  late TabController _tabController;

  // Futuristic Soft Palette
  final Color _bgScaffold = const Color(0xFFF4F7FC);
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFFB7185);

  @override
  void initState() {
    super.initState();
    // Inisialisasi TabController untuk trigger perubahan Sliver
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {}); // Memperbarui tampilan secara instan saat tab di-klik
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<StudyProgramDetailController>(tag: widget.studyProgramId);
    });
    super.dispose();
  }

  // --- CONFIG: Activity Types Colors ---
  Map<String, dynamic> _getActivityTypeConfig(ActivityType type) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Color getSoftBg(Color color) => isDark ? color.withOpacity(0.15) : color.withOpacity(0.08);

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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = Theme.of(context).cardColor;

    switch (status) {
      case ActivityStatusUI.locked:
        return {'color': Colors.grey, 'icon': Icons.lock_outline_rounded, 'glow': false, 'tooltip': AppHelper.translate('locked').toTitleCase(), 'cardBg': isDark ? const Color(0xFF252525) : const Color(0xFFF9FAFB)};
      case ActivityStatusUI.finished:
        return {'color': _emeraldSoft, 'icon': Icons.check_rounded, 'glow': true, 'tooltip': AppHelper.translate('class_finished').toTitleCase(), 'cardBg': isDark ? cardColor : const Color(0xFFF0FDF4)};
      case ActivityStatusUI.missing:
        return {'color': _roseSoft, 'icon': Icons.priority_high_rounded, 'glow': false, 'tooltip': AppHelper.translate('missing').toTitleCase(), 'cardBg': isDark ? cardColor : const Color(0xFFFFF1F2)};
      case ActivityStatusUI.onProgress:
      case ActivityStatusUI.classOpen:
        return {'color': _primarySoft, 'icon': Icons.play_arrow_rounded, 'glow': true, 'tooltip': AppHelper.translate('open').toTitleCase(), 'cardBg': isDark ? cardColor : const Color(0xFFEFF6FF)};
      case ActivityStatusUI.upcoming:
      default:
        return {'color': Theme.of(context).dividerColor, 'icon': Icons.circle_outlined, 'glow': false, 'tooltip': AppHelper.translate('upcoming').toTitleCase(), 'cardBg': cardColor};
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = isDark ? theme.scaffoldBackgroundColor : _bgScaffold;

    // 🔥 PADDING RESPONSIVE: 16 untuk Mobile, 32 untuk Desktop
    final double hPadding = ResponsiveBuilder.isDesktop(context) ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: _buildCompactAppBar(isDark),
      body: Obx(
        () => controller.firstLoading.value
            ? const Center(child: LoadingAnimationWidget())
            : controller.authorizedAccess.value == false
            ? const UnauthorizedWidget()
            : Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200), // 🔥 MAX WIDTH 1200
                  // 🔥 SOLUSI PERFORMA: Menggunakan murni CustomScrollView untuk menghindari konflik NestedScrollView
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      // Bagian Header Information
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 20),
                          child: _buildHeaderInfo(isDark),
                        ),
                      ),
                      // Pinned Tab Bar
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _SliverAppBarDelegate(
                          TabBar(
                            controller: _tabController,
                            labelColor: _primarySoft,
                            unselectedLabelColor: theme.disabledColor,
                            indicatorColor: _primarySoft,
                            indicatorSize: TabBarIndicatorSize.label,
                            dividerColor: theme.dividerColor.withOpacity(0.05),
                            labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                            tabs: [
                              Tab(text: AppHelper.translate('overview').toTitleCase()),
                              Tab(text: AppHelper.translate('curriculum').toTitleCase()),
                              Tab(text: AppHelper.translate('statistics').toTitleCase()),
                            ],
                          ),
                          scaffoldBg,
                        ),
                      ),
                      // Content Dinamis dari Tab (Satu Kesatuan dengan Scroll Luar)
                      SliverPadding(
                        padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                        sliver: _buildCurrentTabSliver(isDark),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  // --- COMPACT APP BAR ---
  PreferredSizeWidget _buildCompactAppBar(bool isDark) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: isDark ? Colors.white70 : Colors.black87),
      leading: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Obx(() {
        if (controller.firstLoading.value) return const SizedBox.shrink();
        return Text(
          (controller.studyProgram.value?.name ?? AppHelper.translate('study_program')).toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isDark ? Colors.white60 : Colors.black54, letterSpacing: 1.5),
        );
      }),
    );
  }

  // --- COMPACT HEADER ---
  Widget _buildHeaderInfo(bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            width: 86,
            height: 86,
            child: PhotoViewerImage(
              placeholder: (_, __) => const Center(child: LoadingAnimationWidget(height: 20)),
              imageUrl: (controller.studyProgram.value?.image ?? '').isNotEmpty ? controller.studyProgram.value!.image! : 'assets/images/raster/course_bg.webp',
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                controller.studyProgram.value?.name ?? '',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface, height: 1.2, letterSpacing: -0.2),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  ImageWidget(
                    imageUrl: controller.author.value?.image,
                    width: 20,
                    height: 20,
                    borderRadius: 20,
                    bgColor: AppHelper.getBgImageColor(controller.author.value?.id),
                    initialFontSize: 9,
                    initial: AppHelper.getInitials(controller.author.value?.name),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      "${AppHelper.translate('instructor').toTitleCase()}: ${controller.author.value?.name ?? ''}",
                      style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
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
                      _buildCompactBadge(Remix.task_line, "$activityCount ${AppHelper.translate('activities')}", Colors.blue),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(isDark ? 0.15 : 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 6),
          Text(
            text.toTitleCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // KONTEN TAB MENJADI SLIVER
  // ===========================================================================

  Widget _buildCurrentTabSliver(bool isDark) {
    switch (_tabController.index) {
      case 0:
        return _buildOverviewSliver(isDark);
      case 1:
        return _buildCurriculumSliver(isDark);
      case 2:
        return _buildStatisticSliver(isDark);
      default:
        return const SliverToBoxAdapter(child: SizedBox());
    }
  }

  // 1. OVERVIEW SLIVER
  Widget _buildOverviewSliver(bool isDark) {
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
                Icon(Remix.file_list_3_line, size: 40, color: Theme.of(context).disabledColor.withOpacity(0.3)),
                const SizedBox(height: 12),
                Text(AppHelper.translate('no_overview_data'), style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor)),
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
            Text(AppHelper.translate('description').toTitleCase(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.2)),
            const SizedBox(height: 12),
            ReadMoreText(
              controller.studyProgram.value!.briefDescription!,
              trimMode: TrimMode.Line,
              trimLines: 4,
              colorClickableText: _primarySoft,
              trimCollapsedText: ' ${AppHelper.translate('show_more')}',
              trimExpandedText: ' ${AppHelper.translate('show_less')}',
              style: TextStyle(fontSize: 13, height: 1.6, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
              moreStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              lessStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 32),
          ],
          if (hasObjective) ...[
            Text(AppHelper.translate('what_you_will_learn').toTitleCase(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.2)),
            const SizedBox(height: 16),
            StaggeredGrid.count(
              crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              children: controller.studyProgram.value!.objectives!.map((objective) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 🔥 FUTURISTIC TARGET ICON
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _primarySoft.withOpacity(0.3)),
                        boxShadow: [BoxShadow(color: _primarySoft.withOpacity(0.2), blurRadius: 10, spreadRadius: -2, offset: const Offset(0, 3))],
                      ),
                      child: Icon(Remix.focus_2_line, color: _primarySoft, size: 16),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(objective, style: TextStyle(fontSize: 13, height: 1.5, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8))),
                    ),
                  ],
                );
              }).toList(),
            ),
            const SizedBox(height: 32),
          ],
          if (hasSyllabus) ...[
            Text(AppHelper.translate('syllabus').toTitleCase(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.2)),
            const SizedBox(height: 12),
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
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _primarySoft.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.download_cloud_2_line, size: 16, color: _primarySoft),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('download_syllabus').toTitleCase(),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _primarySoft),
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

  // 2. CURRICULUM SLIVER
  Widget _buildCurriculumSliver(bool isDark) {
    return Obx(() {
      final modules = controller.roots.where((node) => node.type == CurriculumEntityType.module).toList();
      if (modules.isEmpty) {
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Center(
              child: Text(AppHelper.translate('no_curriculum_data'), style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor)),
            ),
          ),
        );
      }

      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStudentMissingNotification(isDark),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(), // Aman karena di dalam SliverToBoxAdapter
              padding: EdgeInsets.zero,
              itemCount: modules.length,
              separatorBuilder: (context, index) => const SizedBox(height: 14),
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
            const SizedBox(height: 50),
          ],
        ),
      );
    });
  }

  // 3. STATISTIC SLIVER
  Widget _buildStatisticSliver(bool isDark) {
    return Obx(() {
      final isStudent = controller.user.value?.role == 'student';

      if (isStudent) {
        // STUDENT VIEW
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
                isDark: isDark,
                title: AppHelper.translate('your_progress'),
                progress: ownProgress,
                subtitle: "$completedAct / $totalAct ${AppHelper.translate('completed')}",
                color: _primarySoft,
              ),
              const SizedBox(height: 16),
              _buildInfoCard(
                isDark: isDark,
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
        // ADMIN / TEACHER VIEW
        final classProgress = controller.averageClassProgress.value;
        final totalStudents = controller.studentsInClass.length;
        final totalAct = controller.totalActivities;

        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStatCard(
                isDark: isDark,
                title: AppHelper.translate('class_average_completion'),
                progress: classProgress,
                subtitle: AppHelper.translate('overall_progress'),
                color: _emeraldSoft,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildInfoCard(
                      isDark: isDark,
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
                      isDark: isDark,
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

  Widget _buildStatCard({required bool isDark, required String title, required double progress, required String subtitle, required Color color}) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
        boxShadow: [if (!isDark) BoxShadow(color: color.withOpacity(0.08), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Row(
        children: [
          CircularPercentIndicator(
            radius: 40,
            lineWidth: 8,
            animation: true,
            percent: progress.isNaN ? 0.0 : progress,
            center: Text(
              "${((progress.isNaN ? 0 : progress) * 100).toInt()}%",
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: theme.colorScheme.onSurface),
            ),
            circularStrokeCap: CircularStrokeCap.round,
            progressColor: color,
            backgroundColor: theme.dividerColor.withOpacity(0.1),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toTitleCase(),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: theme.colorScheme.onSurface),
                ),
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(fontSize: 12, color: theme.disabledColor)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({required bool isDark, required IconData icon, required Color iconColor, required String title, required String value, required String desc}) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
        boxShadow: [if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: iconColor.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(height: 16),
          Text(
            value,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: theme.colorScheme.onSurface),
          ),
          const SizedBox(height: 4),
          Text(
            title.toTitleCase(),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
          ),
          Text(desc, style: TextStyle(fontSize: 11, color: theme.disabledColor)),
        ],
      ),
    );
  }

  // --- MISSING ALERT ---
  Widget _buildStudentMissingNotification(bool isDark) {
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF3B1E22) : const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _roseSoft.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: _roseSoft.withOpacity(0.15), shape: BoxShape.circle),
            child: const Icon(Remix.alarm_warning_fill, color: Color(0xFFE11D48), size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('missing_activities_title'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFFE11D48)),
                ),
                const SizedBox(height: 2),
                Text(
                  AppHelper.translate('missing_activities_desc', args: [missingCount.toString()]),
                  style: const TextStyle(fontSize: 12, color: Color(0xFFE11D48)),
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
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.scaffoldBackgroundColor,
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
                  height: 5,
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              TabBar(
                labelColor: _primarySoft,
                unselectedLabelColor: theme.disabledColor,
                indicatorColor: _primarySoft,
                indicatorSize: TabBarIndicatorSize.label,
                dividerColor: theme.dividerColor.withOpacity(0.1),
                labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                tabs: [
                  Tab(text: AppHelper.translate('settings').toTitleCase(), icon: const Icon(Remix.settings_3_line, size: 18)),
                  Tab(text: AppHelper.translate('student_insight').toTitleCase(), icon: const Icon(Remix.bar_chart_grouped_line, size: 18)),
                ],
              ),
              Expanded(
                child: TabBarView(
                  physics: const BouncingScrollPhysics(),
                  children: [
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('visibility_and_status').toTitleCase(),
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: theme.colorScheme.onSurface),
                          ),
                          const SizedBox(height: 4),
                          Text(AppHelper.translate('control_access_desc'), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
                          const SizedBox(height: 24),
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

                      if (total == 0)
                        return Center(
                          child: Text(AppHelper.translate('no_students'), style: TextStyle(fontSize: 13, color: theme.disabledColor)),
                        );

                      return Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                            color: _primarySoft.withOpacity(0.05),
                            child: Row(
                              children: [
                                CircularPercentIndicator(
                                  radius: 26,
                                  lineWidth: 5,
                                  percent: total == 0 ? 0 : completed / total,
                                  center: Text("${((completed / total) * 100).toInt()}%", style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                                  progressColor: _primarySoft,
                                  backgroundColor: theme.dividerColor.withOpacity(0.1),
                                  circularStrokeCap: CircularStrokeCap.round,
                                ),
                                const SizedBox(width: 16),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(AppHelper.translate('completion_rate').toTitleCase(), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
                                    const SizedBox(height: 2),
                                    Text(
                                      "$completed / $total ${AppHelper.translate('students').toTitleCase()}",
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: theme.colorScheme.onSurface),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView.separated(
                              padding: const EdgeInsets.all(24),
                              physics: const BouncingScrollPhysics(),
                              itemCount: analytics.length,
                              separatorBuilder: (_, __) => Divider(height: 24, color: theme.dividerColor.withOpacity(0.05)),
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
                                    ImageWidget(imageUrl: item.student.image, width: 38, height: 38, borderRadius: 19, initialFontSize: 12, initial: AppHelper.getInitials(item.student.name), bgColor: AppHelper.getBgImageColor(item.student.id)),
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
                                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: theme.colorScheme.onSurface),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (item.isCompleted)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                  decoration: BoxDecoration(color: _emeraldSoft.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                                                  child: Text(
                                                    AppHelper.translate('completed').toUpperCase(),
                                                    style: TextStyle(fontSize: 9, color: _emeraldSoft, fontWeight: FontWeight.bold),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(AppHelper.translate('first_access'), style: TextStyle(fontSize: 10, color: theme.disabledColor)),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      item.firstAccessedAt != null ? dateFormat.format(item.firstAccessedAt!) : "-",
                                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: theme.colorScheme.onSurface),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(AppHelper.translate('last_access'), style: TextStyle(fontSize: 10, color: theme.disabledColor)),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      item.lastAccessedAt != null ? dateFormat.format(item.lastAccessedAt!) : "-",
                                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: theme.colorScheme.onSurface),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(AppHelper.translate('duration'), style: TextStyle(fontSize: 10, color: theme.disabledColor)),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      formatDuration(item.totalTimeSpentSeconds),
                                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _primarySoft),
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
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: Theme.of(ctx).disabledColor)),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        tileColor: Theme.of(ctx).dividerColor.withOpacity(0.02),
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
      color: backgroundColor, // Background solid agar konten tidak menumpuk saat scroll
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return false;
  }
}

// -----------------------------------------------------------------------------
// CUSTOM MODULE CARD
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
        final status = widget.statusLogicHelper(node);
        if (status == ActivityStatusUI.finished) {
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
    if (progress == 0) return Theme.of(context).disabledColor.withOpacity(0.5);
    if (progress < 0.3) return Colors.grey;
    if (progress < 0.8) return Colors.orange;
    return const Color(0xFF10B981);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final stats = _getModuleStats();
    final int units = stats['units'];
    final int activities = stats['activities'];
    final int finished = stats['finished'];
    final double progress = stats['progress'];
    final int percentage = (progress * 100).toInt();
    final Color progressColor = _getProgressColor(progress, context);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor.withOpacity(0.04)),
        boxShadow: [if (!isDark) BoxShadow(color: theme.colorScheme.primary.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            borderRadius: BorderRadius.vertical(top: const Radius.circular(20), bottom: Radius.circular(_isExpanded ? 0 : 20)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "${AppHelper.translate('chapter').toUpperCase()} ${widget.index}",
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.0, color: theme.colorScheme.primary),
                      ),
                      Text(
                        "$units ${AppHelper.translate('units')} • $activities ${AppHelper.translate('activities')}",
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: theme.disabledColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.module.title,
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: -0.2, color: theme.colorScheme.onSurface),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _isExpanded ? 0.0 : -0.25,
                        duration: const Duration(milliseconds: 250),
                        child: Icon(Remix.arrow_down_s_line, size: 20, color: theme.disabledColor),
                      ),
                    ],
                  ),
                  if (activities > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                return Stack(
                                  children: [
                                    Container(
                                      height: 5,
                                      decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                                    ),
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 600),
                                      height: 5,
                                      width: constraints.maxWidth * progress,
                                      decoration: BoxDecoration(color: progressColor, borderRadius: BorderRadius.circular(4)),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            percentage == 100 ? AppHelper.translate('completed') : "$finished/$activities",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: progressColor),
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
                        style: TextStyle(fontSize: 12, color: theme.disabledColor, height: 1.4),
                      ),
                    ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _isExpanded
                ? Column(
                    children: [
                      Divider(height: 1, color: theme.dividerColor.withOpacity(0.05)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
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
    const double leftPadding = 4;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(leftPadding, 6, 16, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 3,
                height: 12,
                margin: const EdgeInsets.only(top: 3),
                decoration: BoxDecoration(color: theme.colorScheme.secondary.withOpacity(0.5), borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unit.title.toUpperCase(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: theme.colorScheme.secondary),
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
    const double trackWidth = 32.0;
    final theme = Theme.of(context);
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
                  top: isFirst ? 24 : 0,
                  bottom: isLast ? null : 0,
                  height: isLast ? 30 : null,
                  child: Container(width: 1.5, color: theme.dividerColor.withOpacity(0.1)),
                ),
                Positioned(
                  top: 20,
                  child: Tooltip(
                    message: statusVisuals['tooltip'],
                    child: InkWell(
                      onTap: widget.userRole != 'student' ? () => widget.onStatusTap(node) : null,
                      borderRadius: BorderRadius.circular(20),
                      child: _buildStatusNode(context, statusVisuals),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14.0, top: 4.0),
              child: InkWell(
                onTap: () {
                  if (isLockedForStudent) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('activity_locked')), duration: const Duration(seconds: 2)));
                  } else {
                    widget.onActivityTap(node);
                  }
                },
                borderRadius: BorderRadius.circular(14),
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
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: visuals['color'],
        shape: BoxShape.circle,
        boxShadow: visuals['glow'] ? [BoxShadow(color: (visuals['color'] as Color).withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2))] : null,
        border: Border.all(color: Theme.of(context).cardColor, width: 2),
      ),
      child: visuals['icon'] != null && visuals['glow'] ? Icon(visuals['icon'], size: 10, color: Colors.white) : null,
    );
  }

  Widget _buildActivityContentCard(BuildContext context, CurriculumEntity node, ActivityStatusUI classStatus) {
    final meta = widget.activityConfigHelper(node.data.type);
    final visuals = widget.statusVisualHelper(classStatus);
    final bool isLearned = (classStatus == ActivityStatusUI.finished) && widget.learnedIds.contains(node.id);
    final bool isMissing = (classStatus == ActivityStatusUI.finished) && !isLearned && widget.userRole == 'student';
    final theme = Theme.of(context);

    Color cardBg = visuals['cardBg'];
    Color borderColor = theme.dividerColor.withOpacity(0.04);

    if (isMissing) {
      bool isDark = theme.brightness == Brightness.dark;
      cardBg = isDark ? const Color(0xFF3B1E22) : const Color(0xFFFFF1F2);
      borderColor = const Color(0xFFFB7185).withOpacity(0.3);
    }

    String classStatusLabel = '';
    Color classStatusColor = Colors.grey;
    if (classStatus == ActivityStatusUI.locked) {
      classStatusLabel = AppHelper.translate('locked');
      classStatusColor = Colors.grey;
    } else if (classStatus == ActivityStatusUI.finished) {
      classStatusLabel = AppHelper.translate('class_finished');
      classStatusColor = const Color(0xFF10B981);
    } else if (classStatus == ActivityStatusUI.classOpen) {
      classStatusLabel = AppHelper.translate('open');
      classStatusColor = Colors.blue;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
        boxShadow: [if (theme.brightness != Brightness.dark) BoxShadow(color: Colors.black.withOpacity(0.015), offset: const Offset(0, 2), blurRadius: 6)],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: theme.brightness == Brightness.dark ? Colors.grey.withOpacity(0.1) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: (meta['color'] as Color).withOpacity(0.15), width: 1),
            ),
            padding: const EdgeInsets.all(8),
            child: _getNodeIconSimple(context, node, colorOverride: meta['color']),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  node.title,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.textTheme.bodyLarge?.color),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: meta['bg'], borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        "${meta['label']}",
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: meta['color']),
                      ),
                    ),
                    if (isLearned)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFF10B981).withOpacity(0.2), width: 0.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Remix.check_line, size: 10, color: Color(0xFF10B981)),
                            const SizedBox(width: 3),
                            Text(
                              AppHelper.translate('completed').toUpperCase(),
                              style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Color(0xFF10B981)),
                            ),
                          ],
                        ),
                      )
                    else if (isMissing)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE11D48).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFE11D48).withOpacity(0.2), width: 0.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Remix.error_warning_line, size: 10, color: Color(0xFFE11D48)),
                            const SizedBox(width: 3),
                            Text(
                              AppHelper.translate('missing').toUpperCase(),
                              style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Color(0xFFE11D48)),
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
                          border: Border.all(color: classStatusColor.withOpacity(0.15), width: 0.5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(classStatus == ActivityStatusUI.locked ? Remix.lock_line : Remix.information_line, size: 10, color: classStatusColor),
                            const SizedBox(width: 3),
                            Text(
                              classStatusLabel.toUpperCase(),
                              style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: classStatusColor),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (classStatus != ActivityStatusUI.locked) Icon(Remix.arrow_right_s_line, color: theme.dividerColor.withOpacity(0.4), size: 20),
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
