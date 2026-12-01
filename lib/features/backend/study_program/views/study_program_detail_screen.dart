import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:readmore/readmore.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/features/backend/activity/activity_detail_wrapper.dart';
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
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/unauthorized_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../../../../models/curriculum/curriculum_entity.dart';
import '../../learning_unit/views/learning_unit_form_screen.dart';
import '../../module/views/module_form_screen.dart';
import '../controllers/study_program_detail_controller.dart';
import 'study_program_curriculum_screen.dart';
import 'study_program_form_screen.dart';

enum ActivityStatusUI {
  upcoming,
  playing,
  finished,
  locked,
  missing,
}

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
  late final StudyProgramDetailController controller;
  late final TabController _tabController;
  final ValueNotifier<int> _currentTabIndex = ValueNotifier<int>(1);

  // --- APP THEME TOKENS ---
  Color get _primarySoft => AppTheme.primary(context);
  Color get _emeraldSoft => AppTheme.successColor;
  Color get _roseSoft => AppTheme.dangerColor;
  Color get _amberSoft => AppTheme.warningColor;
  Color get _infoSoft => AppTheme.infoColor;

  bool get _isDark => AppTheme.isDark(context);
  Color get _cardBg => AppTheme.cardBg(context);
  Color get _scaffoldBg => AppTheme.subtleBg(context);
  Color get _borderColor => AppTheme.borderColor(context);
  Color get _textMain => AppTheme.textMain(context);
  Color get _textSub => AppTheme.textSub(context);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      StudyProgramDetailController(
        studyProgramId: widget.studyProgramId,
        classroomId: widget.classroomId,
      ),
      tag: widget.studyProgramId,
    );
    _tabController = TabController(length: 3, vsync: this, initialIndex: 1);
    _tabController.addListener(() {
      if (_currentTabIndex.value != _tabController.index) {
        _currentTabIndex.value = _tabController.index;
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _currentTabIndex.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<StudyProgramDetailController>(tag: widget.studyProgramId)) {
        Get.delete<StudyProgramDetailController>(tag: widget.studyProgramId);
      }
    });
    super.dispose();
  }

  Map<String, dynamic> _getActivityTypeConfig(ActivityType type) {
    Color getSoftBg(Color color) => _isDark ? color.withOpacity(0.15) : color.withOpacity(0.08);

    switch (type) {
      case ActivityType.quiz:
        return {
          'label': AppHelper.translate('quiz').toTitleCase(),
          'color': const Color(0xFF9C27B0),
          'bg': getSoftBg(const Color(0xFF9C27B0)),
          'icon': 'quiz_maker_icon.svg',
        };
      case ActivityType.task:
        return {
          'label': AppHelper.translate('task').toTitleCase(),
          'color': const Color(0xFFFF5722),
          'bg': getSoftBg(const Color(0xFFFF5722)),
          'icon': 'task.svg',
        };
      case ActivityType.assignmentGrader:
        return {
          'label': AppHelper.translate('assignment').toTitleCase(),
          'color': const Color(0xFFFF9800),
          'bg': getSoftBg(const Color(0xFFFF9800)),
          'icon': 'grading_icon.svg',
        };
      case ActivityType.youtubeVideo:
        return {
          'label': AppHelper.translate('video').toTitleCase(),
          'color': const Color(0xFFF44336),
          'bg': getSoftBg(const Color(0xFFF44336)),
          'icon': 'youtube_icon.svg',
        };
      case ActivityType.slideDeck:
        return {
          'label': AppHelper.translate('slides').toTitleCase(),
          'color': const Color(0xFF2196F3),
          'bg': getSoftBg(const Color(0xFF2196F3)),
          'icon': 'slide_deck_icon.svg',
        };
      case ActivityType.readingMaterial:
        return {
          'label': AppHelper.translate('reading').toTitleCase(),
          'color': const Color(0xFF009688),
          'bg': getSoftBg(const Color(0xFF009688)),
          'icon': 'reading_activity_icon.svg',
        };
      case ActivityType.textLesson:
        return {
          'label': AppHelper.translate('lesson').toTitleCase(),
          'color': const Color(0xFF3F51B5),
          'bg': getSoftBg(const Color(0xFF3F51B5)),
          'icon': 'summary_note_icon.svg',
        };
      case ActivityType.whiteboard:
        return {
          'label': AppHelper.translate('whiteboard').toTitleCase(),
          'color': const Color(0xFF673AB7),
          'bg': getSoftBg(const Color(0xFF673AB7)),
          'icon': 'whiteboard.svg',
        };
      case ActivityType.lessonPlan:
        return {
          'label': AppHelper.translate('plan').toTitleCase(),
          'color': const Color(0xFF607D8B),
          'bg': getSoftBg(const Color(0xFF607D8B)),
          'icon': 'lesson_plan_icon.svg',
        };
      default:
        return {
          'label': AppHelper.translate('activity').toTitleCase(),
          'color': const Color(0xFF9E9E9E),
          'bg': getSoftBg(const Color(0xFF9E9E9E)),
          'icon': 'note_icon.svg',
        };
    }
  }

  ActivityStatusUI _getActivityStatus(CurriculumEntity node) {
    if (controller.isActivityLocked(node)) {
      return ActivityStatusUI.locked;
    }
    if (controller.isActivityCompleted(node)) {
      return ActivityStatusUI.finished;
    }
    if (controller.isActivityMissing(node)) {
      return ActivityStatusUI.missing;
    }
    if (controller.isActivityPlaying(node)) {
      return ActivityStatusUI.playing;
    }
    return ActivityStatusUI.upcoming;
  }

  String _formatLastOpenedTime(DateTime? dt) {
    if (dt == null) return AppHelper.translate('just_now');
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return AppHelper.translate('just_now');
    return DateFormat('dd MMM, HH:mm').format(dt);
  }

  void _showActivityStatusExplanationDialog(BuildContext context, CurriculumEntity actNode) {
    final status = _getActivityStatus(actNode);
    final isStudent = controller.user.value?.role == 'student';
    final isLockedForStudent = status == ActivityStatusUI.locked && isStudent;
    final meta = _getActivityTypeConfig(actNode.data.type);

    late final Color statusColor;
    late final IconData statusIcon;
    late final String statusBadgeText;
    late final String dialogTitle;
    late final String dialogDesc;

    if (status == ActivityStatusUI.locked) {
      statusColor = Colors.grey;
      statusIcon = Remix.lock_2_fill;
      statusBadgeText = AppHelper.translate('locked');
      dialogTitle = AppHelper.translate('status_locked_title');
      dialogDesc = AppHelper.translate('status_locked_desc');
    } else if (status == ActivityStatusUI.finished) {
      statusColor = _emeraldSoft;
      statusIcon = Remix.checkbox_circle_fill;
      statusBadgeText = isStudent ? AppHelper.translate('finished') : AppHelper.translate('class_finished');
      dialogTitle = isStudent ? AppHelper.translate('status_completed_title') : AppHelper.translate('status_class_finished_title');
      dialogDesc = isStudent ? AppHelper.translate('status_completed_desc') : AppHelper.translate('status_class_finished_desc');
    } else if (status == ActivityStatusUI.missing) {
      statusColor = _roseSoft;
      statusIcon = Remix.error_warning_fill;
      statusBadgeText = AppHelper.translate('missing');
      dialogTitle = AppHelper.translate('status_missing_title');
      dialogDesc = AppHelper.translate('status_missing_desc');
    } else if (status == ActivityStatusUI.playing) {
      statusColor = _primarySoft;
      statusIcon = Remix.play_circle_fill;
      statusBadgeText = AppHelper.translate('playing');
      dialogTitle = AppHelper.translate('status_playing_title');
      dialogDesc = AppHelper.translate('status_playing_desc');
    } else {
      statusColor = _textSub;
      statusIcon = Remix.time_line;
      statusBadgeText = AppHelper.translate('ready_to_learn');
      dialogTitle = AppHelper.translate('status_upcoming_title');
      dialogDesc = AppHelper.translate('status_upcoming_desc');
    }

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: _cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: statusColor.withOpacity(0.3), width: 1),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: statusColor.withOpacity(0.3)),
                        ),
                        child: Icon(statusIcon, color: statusColor, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                statusBadgeText.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: statusColor,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              dialogTitle,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: _textMain,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: (meta['color'] as Color).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: SvgPicture.asset(
                            'assets/images/vector/${meta['icon']}',
                            colorFilter: ColorFilter.mode(
                              meta['color'] as Color,
                              BlendMode.srcIn,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            actNode.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: _textMain,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    dialogDesc,
                    style: TextStyle(fontSize: 11.5, height: 1.45, color: _textSub),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(
                          AppHelper.translate('got_it_close'),
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: _textSub),
                        ),
                      ),
                      if (!isLockedForStudent) ...[
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _launchActivity(actNode);
                          },
                          icon: Icon(
                            status == ActivityStatusUI.finished ? Remix.eye_line : Remix.play_fill,
                            size: 14,
                            color: Colors.white,
                          ),
                          label: Text(
                            status == ActivityStatusUI.finished ? AppHelper.translate('review') : AppHelper.translate('continue_learning'),
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: statusColor == _textSub ? _primarySoft : statusColor,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildClickableStatusBadge(
    CurriculumEntity actNode, {
    required bool isDesktop,
    double iconSize = 14,
  }) {
    final status = _getActivityStatus(actNode);
    final isStudent = controller.user.value?.role == 'student';

    late final AppStatusTone tone;
    late final IconData statusIcon;
    late final String statusLabel;

    switch (status) {
      case ActivityStatusUI.locked:
        tone = AppStatusTone.neutral;
        statusIcon = Remix.lock_2_fill;
        statusLabel = AppHelper.translate('locked');
        break;
      case ActivityStatusUI.finished:
        tone = AppStatusTone.success;
        statusIcon = Remix.checkbox_circle_fill;
        statusLabel = isStudent ? AppHelper.translate('finished') : AppHelper.translate('class_finished');
        break;
      case ActivityStatusUI.missing:
        tone = AppStatusTone.danger;
        statusIcon = Remix.error_warning_fill;
        statusLabel = AppHelper.translate('missing');
        break;
      case ActivityStatusUI.playing:
        tone = AppStatusTone.info;
        statusIcon = Remix.play_circle_fill;
        statusLabel = AppHelper.translate('playing');
        break;
      case ActivityStatusUI.upcoming:
        tone = AppStatusTone.neutral;
        statusIcon = Remix.time_line;
        statusLabel = AppHelper.translate('ready_to_learn');
        break;
    }

    final badgeColors = AppTheme.softBadge(context, tone);
    final Color effectiveColor = status == ActivityStatusUI.playing ? _primarySoft : badgeColors.text;
    final Color effectiveBg = status == ActivityStatusUI.playing ? _primarySoft.withOpacity(_isDark ? 0.18 : 0.10) : badgeColors.bg;
    final Color effectiveBorder = status == ActivityStatusUI.playing ? _primarySoft.withOpacity(0.35) : badgeColors.border;

    return Tooltip(
      message: '$statusLabel • ${AppHelper.translate('tap_status_icon_for_info')}',
      child: InkWell(
        onTap: () => _showActivityStatusExplanationDialog(context, actNode),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 8 : 6,
            vertical: isDesktop ? 4 : 5,
          ),
          decoration: BoxDecoration(
            color: effectiveBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: effectiveBorder,
              width: 0.9,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(statusIcon, size: iconSize, color: effectiveColor),
              if (isDesktop) ...[
                const SizedBox(width: 4),
                Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: effectiveColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // --- DIRECT EDIT TO FORM FOR AUTHOR TEACHER OR ADMIN ---
  Future<void> _openEditStudyProgram() async {
    final result = await AppRoutes.pushGlobalScreen(
      child: StudyProgramFormScreen(studyProgramId: widget.studyProgramId),
    );
    if (result != null || mounted) {
      await controller.loadStudyProgram();
      await controller.loadEntities();
    }
  }

  Future<void> _openManageCurriculum() async {
    await AppRoutes.pushGlobalScreen(
      child: StudyProgramCurriculumScreen(
        studyProgramId: widget.studyProgramId,
      ),
    );
    if (mounted) {
      await controller.loadStudyProgram();
      await controller.loadEntities();
    }
  }

  Future<void> _openEditActivityForm(Activity targetActivity) async {
    final category = Activity.activityTypeString(targetActivity.type) ?? 'task';
    Widget formWidget = TaskFormScreen(
      studyProgramId: widget.studyProgramId,
      activity: targetActivity,
    );
    switch (category) {
      case 'quiz':
        formWidget = QuizFormScreen(studyProgramId: widget.studyProgramId, activity: targetActivity);
        break;
      case 'textLesson':
        formWidget = TextLessonFormScreen(studyProgramId: widget.studyProgramId, activity: targetActivity);
        break;
      case 'readingMaterial':
        formWidget = ReadingMaterialFormScreen(studyProgramId: widget.studyProgramId, activity: targetActivity);
        break;
      case 'youtubeVideo':
        formWidget = YoutubeVideoFormScreen(studyProgramId: widget.studyProgramId, activity: targetActivity);
        break;
      case 'lessonPlan':
        formWidget = LessonPlanFormScreen(studyProgramId: widget.studyProgramId, activity: targetActivity);
        break;
      case 'slideDeck':
        formWidget = SlideDeckFormScreen(studyProgramId: widget.studyProgramId, activity: targetActivity);
        break;
      case 'assignmentGrader':
        formWidget = AssignmentGraderFormScreen(studyProgramId: widget.studyProgramId, activity: targetActivity);
        break;
      case 'whiteboard':
        formWidget = WhiteboardFormScreen(studyProgramId: widget.studyProgramId, activity: targetActivity);
        break;
    }

    await AppRoutes.pushGlobalScreen(
      child: formWidget,
      type: TransitionType.slideFromBottom,
    );
    if (mounted) {
      await controller.loadEntities();
    }
  }

  Future<void> _openEditEntity(CurriculumEntity entity) async {
    if (entity.type == CurriculumEntityType.module) {
      if (entity.id == '__general_chapter__') return;
      await AppRoutes.pushGlobalScreen(
        child: ModuleFormScreen(
          studyProgramId: widget.studyProgramId,
          moduleId: entity.id,
        ),
        type: TransitionType.slideFromBottom,
      );
      if (mounted) await controller.loadEntities();
    } else if (entity.type == CurriculumEntityType.learningUnit) {
      await AppRoutes.pushGlobalScreen(
        child: LearningUnitFormScreen(
          studyProgramId: widget.studyProgramId,
          learningUnitId: entity.id,
        ),
        type: TransitionType.slideFromBottom,
      );
      if (mounted) await controller.loadEntities();
    } else if (entity.type == CurriculumEntityType.activity) {
      await _openEditActivityForm(entity.data as Activity);
    }
  }

  void _launchActivity(CurriculumEntity node) {
    final status = _getActivityStatus(node);
    final isLockedForStudent = status == ActivityStatusUI.locked && controller.user.value?.role == 'student';
    if (isLockedForStudent) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppHelper.translate('activity_locked')),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    // Track locally right away so student sees Last Opened Material & Playing status immediately
    controller.markActivityOpenedLocally(node.id);

    if (controller.isPreviewMode) {
      AppRoutes.pushGlobalScreen(
        child: ActivityDetailWrapper(
          studyProgramId: widget.studyProgramId,
          classroomId: widget.classroomId,
          activityId: node.id,
        ),
      ).then((_) => controller.loadStudentProgress());
      return;
    }

    context
        .push(
          '${AppUrl.classroom}/${widget.classroomId}/study-program/${widget.studyProgramId}?activity=${node.id}',
        )
        .then((_) => controller.loadStudentProgress());
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 24.0 : 14.0;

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
                  constraints: const BoxConstraints(maxWidth: 1020),
                  child: Container(
                    height: double.infinity,
                    margin: EdgeInsets.symmetric(horizontal: isDesktop ? 20 : 0),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(20)) : BorderRadius.zero,
                      border: isDesktop ? Border.all(color: _borderColor, width: 1) : null,
                    ),
                    child: ClipRRect(
                      borderRadius: isDesktop ? const BorderRadius.vertical(top: Radius.circular(20)) : BorderRadius.zero,
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(hPadding, 16, hPadding, 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildHeaderInfo(),
                                  const SizedBox(height: 12),
                                  _buildMinimalistProgressStrip(),
                                  _buildLastOpenedOrNextBanner(),
                                ],
                              ),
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
                                labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
                                tabs: [
                                  Tab(text: AppHelper.translate('overview').toTitleCase()),
                                  Tab(text: AppHelper.translate('curriculum').toTitleCase()),
                                  Tab(text: AppHelper.translate('statistics').toTitleCase()),
                                ],
                              ),
                              _cardBg,
                            ),
                          ),
                          ValueListenableBuilder<int>(
                            valueListenable: _currentTabIndex,
                            builder: (context, tabIdx, _) {
                              return SliverPadding(
                                padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 16),
                                sliver: _buildCurrentTabSliver(tabIdx),
                              );
                            },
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
      backgroundColor: _cardBg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 0,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Obx(() {
        if (controller.firstLoading.value) return const SizedBox.shrink();
        return Text(
          controller.studyProgram.value?.name ?? AppHelper.translate('study_program'),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _textMain,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      }),
      actions: [
        Obx(() {
          if (!controller.isOwner) return const SizedBox.shrink();
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: AppHelper.translate('edit_study_program'),
                onPressed: _openEditStudyProgram,
                icon: Icon(Remix.edit_2_line, size: 17, color: _primarySoft),
              ),
              IconButton(
                tooltip: AppHelper.translate('manage_curriculum'),
                onPressed: _openManageCurriculum,
                icon: const Icon(Remix.node_tree, size: 17, color: Color(0xFF0EA5E9)),
              ),
            ],
          );
        }),
        const SizedBox(width: 6),
      ],
    );
  }

  Widget _buildHeaderInfo() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 60,
            height: 60,
            child: PhotoViewerImage(
              placeholder: (_, __) => const Center(child: LoadingAnimationWidget(height: 18)),
              imageUrl: (controller.studyProgram.value?.image ?? '').isNotEmpty ? controller.studyProgram.value!.image! : 'assets/images/raster/course_bg.webp',
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                controller.studyProgram.value?.name ?? '',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: _textMain,
                  height: 1.25,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  ImageWidget(
                    imageUrl: controller.author.value?.image,
                    width: 16,
                    height: 16,
                    borderRadius: 16,
                    bgColor: AppHelper.getBgImageColor(controller.author.value?.id),
                    initialFontSize: 7.5,
                    initial: AppHelper.getInitials(
                      controller.author.value?.name ?? controller.studyProgram.value?.authorName,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '${AppHelper.translate('instructor').toTitleCase()}: ${controller.author.value?.name ?? controller.studyProgram.value?.authorName ?? ''}',
                      style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w400),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Obx(() {
                  final chapterCount = controller.chapterNodes.length;
                  final activityCount = controller.totalActivities;
                  return Row(
                    children: [
                      _buildCompactBadge(
                        Remix.price_tag_3_line,
                        controller.subject.value?.name ?? controller.studyProgram.value?.subjectName ?? AppHelper.translate('unknown'),
                        _primarySoft,
                      ),
                      const SizedBox(width: 6),
                      _buildCompactBadge(
                        Remix.stack_line,
                        '$chapterCount ${AppHelper.translate('chapters_bab')}',
                        _amberSoft,
                      ),
                      const SizedBox(width: 6),
                      _buildCompactBadge(
                        Remix.task_line,
                        '$activityCount ${AppHelper.translate('activities')}',
                        _emeraldSoft,
                      ),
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

  /// Clean minimalist progress card (replaces 3D Open Book Canvas)
  Widget _buildMinimalistProgressStrip() {
    return Obx(() {
      final isStudent = controller.user.value?.role == 'student';
      final overallProgress = isStudent ? controller.ownProgress : controller.averageClassProgress.value;
      final safeProg = overallProgress.isNaN ? 0.0 : overallProgress.clamp(0.0, 1.0);
      final doneCount = isStudent ? controller.learnedActivityIds.length : controller.finishedClassActivitiesCount;
      final totalCount = controller.totalActivities;
      final playingCount = controller.playingActivitiesCount;
      final accent = isStudent ? _primarySoft : _emeraldSoft;

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Row(
          children: [
            CircularPercentIndicator(
              radius: 22,
              lineWidth: 4.5,
              animation: true,
              percent: safeProg,
              center: Text(
                '${(safeProg * 100).toInt()}%',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 10.5, color: _textMain),
              ),
              circularStrokeCap: CircularStrokeCap.round,
              progressColor: accent,
              backgroundColor: _borderColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isStudent ? AppHelper.translate('your_progress') : AppHelper.translate('class_average_completion'),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: _textSub),
                      ),
                      Text(
                        '$doneCount / $totalCount ${AppHelper.translate('finished')}',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: accent),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: safeProg,
                      minHeight: 5,
                      backgroundColor: _borderColor,
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                  if (playingCount > 0) ...[
                    const SizedBox(height: 5),
                    Text(
                      '$playingCount ${AppHelper.translate('playing').toLowerCase()}',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: _primarySoft),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  /// Prominent "Last Opened Material" card highlighting Playing vs Finished status!
  Widget _buildLastOpenedOrNextBanner() {
    return Obx(() {
      final lastNode = controller.lastAccessedActivityNode;
      final nextNode = controller.nextRecommendedActivity;
      final targetNode = lastNode ?? nextNode;
      if (targetNode == null) return const SizedBox.shrink();

      final bool isLastOpened = lastNode != null;
      final ActivityStatusUI status = _getActivityStatus(targetNode);
      final bool isFinished = status == ActivityStatusUI.finished;
      final bool isMissing = status == ActivityStatusUI.missing;
      final bool isPlaying = status == ActivityStatusUI.playing;

      final Color accentColor = isFinished ? _emeraldSoft : (isMissing ? _roseSoft : _primarySoft);

      final meta = _getActivityTypeConfig(targetNode.data.type);
      final String? chapterTitle = controller.getChapterTitleForActivity(targetNode);
      final String? unitTitle = controller.getUnitTitleForActivity(targetNode);
      final DateTime? lastOpenedAt = controller.getLastAccessedTime(targetNode.id);

      final String statusText = isFinished ? AppHelper.translate('finished') : (isMissing ? AppHelper.translate('missing') : (isPlaying ? AppHelper.translate('playing') : AppHelper.translate('ready_to_learn')));

      final IconData statusIcon = isFinished ? Remix.checkbox_circle_fill : (isMissing ? Remix.error_warning_fill : (isPlaying ? Remix.play_circle_fill : Remix.time_line));

      final bool showUpNextButton = isFinished && nextNode != null && nextNode.id != targetNode.id;

      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: accentColor.withOpacity(_isDark ? 0.12 : 0.05),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: accentColor.withOpacity(0.32), width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isLastOpened ? Remix.history_line : Remix.sparkling_2_line,
                              size: 11.5,
                              color: accentColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              (isLastOpened ? AppHelper.translate('last_opened_material') : AppHelper.translate('up_next')).toUpperCase(),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.4,
                                color: accentColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Prominent PLAYING or FINISHED status pill
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accentColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(statusIcon, size: 11.5, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              statusText.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.4,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (isLastOpened && lastOpenedAt != null)
                    Text(
                      AppHelper.translate('last_opened_at', args: [_formatLastOpenedTime(lastOpenedAt)]),
                      style: TextStyle(fontSize: 10, color: _textSub),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    padding: const EdgeInsets.all(7.5),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: _borderColor),
                    ),
                    child: SvgPicture.asset(
                      'assets/images/vector/${meta['icon']}',
                      colorFilter: ColorFilter.mode(meta['color'] as Color, BlendMode.srcIn),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          targetNode.title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _textMain,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            meta['label'],
                            if (chapterTitle != null) chapterTitle,
                            if (unitTitle != null) unitTitle,
                          ].join(' • '),
                          style: TextStyle(fontSize: 10.5, color: _textSub),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => _launchActivity(targetNode),
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
                      decoration: BoxDecoration(
                        color: accentColor,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isFinished ? Remix.eye_line : Remix.play_fill,
                            size: 13.5,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isFinished ? AppHelper.translate('review') : (isPlaying ? AppHelper.translate('continue_learning') : AppHelper.translate('start')),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (showUpNextButton) ...[
                const SizedBox(height: 10),
                Divider(height: 1, color: accentColor.withOpacity(0.18)),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => _launchActivity(nextNode),
                  borderRadius: BorderRadius.circular(7),
                  child: Row(
                    children: [
                      Icon(Remix.arrow_right_circle_line, size: 14, color: _primarySoft),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${AppHelper.translate("up_next")}: ${nextNode.title}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _primarySoft,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(Remix.arrow_right_s_line, size: 14, color: _primarySoft),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    });
  }

  Widget _buildCompactBadge(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withOpacity(_isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10.5, color: color),
          const SizedBox(width: 4),
          Text(
            text.toTitleCase(),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTabSliver(int tabIndex) {
    switch (tabIndex) {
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

  // =====================================================================
  // 1. OVERVIEW SLIVER
  // =====================================================================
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
                Icon(Remix.file_list_3_line, size: 36, color: _textSub.withOpacity(0.35)),
                const SizedBox(height: 10),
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
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
            ),
            const SizedBox(height: 8),
            ReadMoreText(
              controller.studyProgram.value!.briefDescription!,
              trimMode: TrimMode.Line,
              trimLines: 4,
              colorClickableText: _primarySoft,
              trimCollapsedText: ' ${AppHelper.translate('show_more')}',
              trimExpandedText: ' ${AppHelper.translate('show_less')}',
              style: TextStyle(fontSize: 12, height: 1.5, color: _textSub),
              moreStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
              lessStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 20),
          ],
          if (hasObjective) ...[
            Text(
              AppHelper.translate('what_you_will_learn').toTitleCase(),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
            ),
            const SizedBox(height: 10),
            StaggeredGrid.count(
              crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
              crossAxisSpacing: 12,
              mainAxisSpacing: 10,
              children: controller.studyProgram.value!.objectives.map((objective) {
                return Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _primarySoft.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(Remix.focus_2_line, color: _primarySoft, size: 12),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          objective,
                          style: TextStyle(fontSize: 12, height: 1.4, color: _textMain.withOpacity(0.88)),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
          ],
          if (hasSyllabus) ...[
            Text(
              AppHelper.translate('syllabus').toTitleCase(),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                onTap: () async {
                  if (kIsWeb) {
                    await FileSaver.instance.saveFile(
                      name: 'syllabus_${controller.studyProgram.value?.name}',
                      link: LinkDetails(link: controller.studyProgram.value?.syllabusUrl ?? ''),
                      fileExtension: 'pdf',
                    );
                  } else {
                    await FileSaver.instance.saveAs(
                      name: 'syllabus_${controller.studyProgram.value?.name}',
                      link: LinkDetails(link: controller.studyProgram.value?.syllabusUrl ?? ''),
                      fileExtension: 'pdf',
                      mimeType: MimeType.pdf,
                    );
                  }
                },
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8.5),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: _primarySoft.withOpacity(0.25)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.download_cloud_2_line, size: 14, color: _primarySoft),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate('download_syllabus').toTitleCase(),
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: _primarySoft),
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

  // =====================================================================
  // 2. CURRICULUM SLIVER (CLEAN MINIMALIST CHAPTER & TREE VIEW — NO SWIPE/3D)
  // =====================================================================
  Widget _buildCurriculumSliver() {
    return Obx(() {
      if (controller.roots.isEmpty) {
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Remix.book_open_line, size: 36, color: _textSub.withOpacity(0.35)),
                  const SizedBox(height: 10),
                  Text(AppHelper.translate('no_curriculum_data'), style: TextStyle(fontSize: 12, color: _textSub)),
                ],
              ),
            ),
          ),
        );
      }

      final chapters = controller.chapterNodes;
      final isTreeMode = controller.curriculumViewMode.value == 'tree';
      final filter = controller.activityStatusFilter.value;

      if (isTreeMode) {
        return SliverList(
          delegate: SliverChildListDelegate([
            _buildStudentMissingNotification(),
            _buildCurriculumToolbar(),
            const SizedBox(height: 12),
            ...controller.roots.asMap().entries.map((entry) {
              return _DetailCurriculumTreeItem(
                key: ValueKey(entry.value.id),
                node: entry.value,
                isLast: entry.key == controller.roots.length - 1,
                depth: 0,
                controller: controller,
                isOwner: controller.isOwner,
                isPreviewMode: controller.isPreviewMode,
                cardBg: _cardBg,
                scaffoldBg: _scaffoldBg,
                borderColor: _borderColor,
                textMain: _textMain,
                textSub: _textSub,
                getActivityTypeConfig: _getActivityTypeConfig,
                getActivityStatus: _getActivityStatus,
                statusBadgeBuilder: (node) => _buildClickableStatusBadge(
                  node,
                  isDesktop: ResponsiveBuilder.isDesktop(context),
                  iconSize: 13.5,
                ),
                onTapActivity: _launchActivity,
                onTapSettings: (node) => _showAdminInsights(context, node),
                onTapEdit: _openEditEntity,
              );
            }),
            const SizedBox(height: 40),
          ]),
        );
      }

      final int activeChapterIdx = chapters.isEmpty ? 0 : controller.currentChapterIndex.value.clamp(0, chapters.length - 1);
      final CurriculumEntity? activeChapter = chapters.isNotEmpty ? chapters[activeChapterIdx] : null;

      return SliverList(
        delegate: SliverChildListDelegate([
          _buildStudentMissingNotification(),
          _buildCurriculumToolbar(),
          const SizedBox(height: 12),

          // Horizontal Chapter Pills (Simple, Clean, Clickable — No 3D Swipe)
          if (chapters.length > 1) ...[
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: chapters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 7),
                itemBuilder: (ctx, idx) {
                  final ch = chapters[idx];
                  final isSelected = idx == activeChapterIdx;
                  final chProg = controller.getChapterProgress(ch);
                  final isChDone = chProg >= 1.0;

                  return InkWell(
                    onTap: () => controller.setChapterIndex(idx),
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected ? _primarySoft : _scaffoldBg,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: isSelected ? _primarySoft : _borderColor,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isChDone) ...[
                            Icon(
                              Remix.checkbox_circle_fill,
                              size: 13,
                              color: isSelected ? Colors.white : _emeraldSoft,
                            ),
                            const SizedBox(width: 5),
                          ],
                          Text(
                            '${AppHelper.translate("chapter_bab")} ${idx + 1}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                              color: isSelected ? Colors.white : _textMain,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],

          if (activeChapter != null) _buildCleanChapterSection(activeChapter, activeChapterIdx, filter),

          const SizedBox(height: 44),
        ]),
      );
    });
  }

  Widget _buildCurriculumToolbar() {
    final isStudent = controller.user.value?.role == 'student';
    final isTreeMode = controller.curriculumViewMode.value == 'tree';
    final filter = controller.activityStatusFilter.value;

    final allCount = controller.totalActivities;
    final playingCount = controller.playingActivitiesCount;
    final doneCount = controller.completedActivitiesCount;
    final missingCount = controller.missingActivitiesCount;
    final todoCount = controller.todoActivitiesCount;

    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildFilterPill(
                  label: AppHelper.translate('all'),
                  count: allCount,
                  active: filter == 'all',
                  color: _primarySoft,
                  onTap: () => controller.setActivityStatusFilter('all'),
                ),
                const SizedBox(width: 6),
                _buildFilterPill(
                  label: AppHelper.translate('playing'),
                  count: playingCount,
                  active: filter == 'playing',
                  color: _infoSoft,
                  onTap: () => controller.setActivityStatusFilter(filter == 'playing' ? 'all' : 'playing'),
                ),
                const SizedBox(width: 6),
                _buildFilterPill(
                  label: AppHelper.translate('finished'),
                  count: doneCount,
                  active: filter == 'completed',
                  color: _emeraldSoft,
                  onTap: () => controller.setActivityStatusFilter(filter == 'completed' ? 'all' : 'completed'),
                ),
                const SizedBox(width: 6),
                _buildFilterPill(
                  label: AppHelper.translate('todo'),
                  count: todoCount,
                  active: filter == 'todo',
                  color: _amberSoft,
                  onTap: () => controller.setActivityStatusFilter(filter == 'todo' ? 'all' : 'todo'),
                ),
                if (isStudent && missingCount > 0) ...[
                  const SizedBox(width: 6),
                  _buildFilterPill(
                    label: AppHelper.translate('missing'),
                    count: missingCount,
                    active: filter == 'missing',
                    color: _roseSoft,
                    onTap: () => controller.setActivityStatusFilter(filter == 'missing' ? 'all' : 'missing'),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          height: 30,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: _scaffoldBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildMiniViewBtn(
                icon: Remix.layout_grid_line,
                tooltip: AppHelper.translate('chapter_view'),
                active: !isTreeMode,
                onTap: () => controller.curriculumViewMode.value = 'chapter',
              ),
              _buildMiniViewBtn(
                icon: Remix.node_tree,
                tooltip: AppHelper.translate('tree_view'),
                active: isTreeMode,
                onTap: () => controller.curriculumViewMode.value = 'tree',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterPill({
    required String label,
    required int count,
    required bool active,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: active ? color.withOpacity(0.12) : _scaffoldBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? color.withOpacity(0.45) : _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              '$label ($count)',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: active ? color : _textMain,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniViewBtn({
    required IconData icon,
    required String tooltip,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: active ? _primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, size: 13.5, color: active ? Colors.white : _textSub),
        ),
      ),
    );
  }

  Widget _buildCleanChapterSection(CurriculumEntity chapter, int chapterIdx, String filter) {
    final allActs = controller.getActivitiesForNode(chapter);
    final filteredActs = allActs.where((a) => controller.matchesStatusFilter(a, filter)).toList();
    final doneCount = allActs.where((a) => controller.isActivityCompleted(a)).length;
    final prog = allActs.isEmpty ? 0.0 : (doneCount / allActs.length).clamp(0.0, 1.0);
    final units = chapter.children.where((c) => c.type == CurriculumEntityType.learningUnit).toList();
    final directActs = chapter.children.where((c) => c.type == CurriculumEntityType.activity).toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _scaffoldBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Chapter Title Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                decoration: BoxDecoration(
                  color: (prog >= 1.0 ? _emeraldSoft : _primarySoft).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${AppHelper.translate("chapter_bab").toUpperCase()} ${chapterIdx + 1}',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: prog >= 1.0 ? _emeraldSoft : _primarySoft,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  chapter.title,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: _textMain),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (controller.isOwner && chapter.id != '__general_chapter__')
                IconButton(
                  tooltip: AppHelper.translate('edit'),
                  onPressed: () => _openEditEntity(chapter),
                  icon: Icon(Remix.edit_2_line, size: 15, color: _primarySoft),
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(4),
                ),
              const SizedBox(width: 4),
              Text(
                '$doneCount/${allActs.length}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: prog >= 1.0 ? _emeraldSoft : _primarySoft,
                ),
              ),
            ],
          ),
          if ((chapter.briefDescription ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              chapter.briefDescription!.trim(),
              style: TextStyle(fontSize: 11.5, color: _textSub, height: 1.4),
            ),
          ],
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: prog,
              minHeight: 4,
              backgroundColor: _borderColor,
              valueColor: AlwaysStoppedAnimation<Color>(prog >= 1.0 ? _emeraldSoft : _primarySoft),
            ),
          ),
          const SizedBox(height: 14),

          if (filteredActs.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  AppHelper.translate('no_matches_found'),
                  style: TextStyle(fontSize: 12, color: _textSub),
                ),
              ),
            )
          else if (units.isEmpty) ...[
            ...filteredActs.asMap().entries.map(
              (e) => _buildMinimalActivityCard(e.value, e.key + 1),
            ),
          ] else ...[
            if (directActs.isNotEmpty) ...directActs.where((a) => controller.matchesStatusFilter(a, filter)).toList().asMap().entries.map((e) => _buildMinimalActivityCard(e.value, e.key + 1)),
            ...units.map((unit) {
              final unitActs = controller.getActivitiesForNode(unit).where((a) => controller.matchesStatusFilter(a, filter)).toList();
              if (unitActs.isEmpty) return const SizedBox.shrink();

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Remix.book_2_line, size: 13.5, color: _textSub),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            unit.title,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                          ),
                        ),
                        if (controller.isOwner)
                          IconButton(
                            tooltip: AppHelper.translate('edit'),
                            onPressed: () => _openEditEntity(unit),
                            icon: Icon(Remix.edit_2_line, size: 13.5, color: _primarySoft),
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(3),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...unitActs.asMap().entries.map(
                      (e) => _buildMinimalActivityCard(e.value, e.key + 1),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildMinimalActivityCard(CurriculumEntity actNode, int orderNumber) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final meta = _getActivityTypeConfig(actNode.data.type);
    final status = _getActivityStatus(actNode);
    final bool isLastOpened = controller.lastAccessedActivityId.value == actNode.id;
    final bool isPlaying = status == ActivityStatusUI.playing;
    final bool isFinished = status == ActivityStatusUI.finished;
    final bool isLocked = status == ActivityStatusUI.locked;

    final Color highlightBorder = isLastOpened ? (isFinished ? _emeraldSoft.withOpacity(0.55) : _primarySoft.withOpacity(0.55)) : (isPlaying ? _primarySoft.withOpacity(0.32) : _borderColor);

    final Color bgTint = isLastOpened ? (isFinished ? _emeraldSoft.withOpacity(_isDark ? 0.08 : 0.04) : _primarySoft.withOpacity(_isDark ? 0.10 : 0.04)) : _cardBg;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: bgTint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: highlightBorder, width: isLastOpened ? 1.2 : 1.0),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _launchActivity(actNode),
          borderRadius: BorderRadius.circular(11),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: meta['bg'] as Color,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SvgPicture.asset(
                    'assets/images/vector/${meta['icon']}',
                    colorFilter: ColorFilter.mode(
                      isLocked ? Colors.grey : meta['color'] as Color,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isLastOpened) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 3),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: (isFinished ? _emeraldSoft : _primarySoft).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            AppHelper.translate('last_opened_material').toUpperCase(),
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w600,
                              color: isFinished ? _emeraldSoft : _primarySoft,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ],
                      Text(
                        actNode.title,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isLastOpened || isPlaying ? FontWeight.w600 : FontWeight.w500,
                          color: isLocked ? _textSub : _textMain,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '#$orderNumber • ${meta['label']}',
                        style: TextStyle(fontSize: 10.5, color: _textSub),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _buildClickableStatusBadge(actNode, isDesktop: isDesktop),
                if (controller.user.value?.role != 'student' && !controller.isPreviewMode) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: AppHelper.translate('settings'),
                    onPressed: () => _showAdminInsights(context, actNode),
                    icon: Icon(Remix.settings_3_line, size: 15.5, color: _textSub),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(4),
                  ),
                ],
                if (controller.isOwner) ...[
                  IconButton(
                    tooltip: AppHelper.translate('edit'),
                    onPressed: () => _openEditEntity(actNode),
                    icon: Icon(Remix.edit_2_line, size: 15, color: _primarySoft),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(4),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =====================================================================
  // 3. STATISTICS SLIVER
  // =====================================================================
  Widget _buildStatisticSliver() {
    return Obx(() {
      final isStudent = controller.user.value?.role == 'student';
      final isDesktop = ResponsiveBuilder.isDesktop(context);
      final chapters = controller.chapterNodes;
      final totalChapters = chapters.length;
      final totalAct = controller.totalActivities;
      final completedAct = isStudent ? controller.learnedActivityIds.length : controller.finishedClassActivitiesCount;
      final playingCount = controller.playingActivitiesCount;
      final overallProg = isStudent ? controller.ownProgress : controller.averageClassProgress.value;
      final safeOverall = overallProg.isNaN ? 0.0 : overallProg.clamp(0.0, 1.0);

      int completedChapters = 0;
      for (final ch in chapters) {
        if (controller.getChapterProgress(ch) >= 1.0) {
          completedChapters++;
        }
      }

      int missingCount = 0;
      int lockedCount = 0;
      int upcomingCount = 0;
      final Map<ActivityType, int> typeTotalMap = {};
      final Map<ActivityType, int> typeDoneMap = {};

      void analyzeNodes(List<CurriculumEntity> nodes) {
        for (final node in nodes) {
          if (node.type == CurriculumEntityType.activity) {
            final status = _getActivityStatus(node);
            final ActivityType aType = node.data.type;

            typeTotalMap[aType] = (typeTotalMap[aType] ?? 0) + 1;
            if (status == ActivityStatusUI.finished) {
              typeDoneMap[aType] = (typeDoneMap[aType] ?? 0) + 1;
            } else if (status == ActivityStatusUI.locked) {
              lockedCount++;
            } else if (status == ActivityStatusUI.missing) {
              missingCount++;
            } else if (status == ActivityStatusUI.upcoming) {
              upcomingCount++;
            }
          }
          analyzeNodes(node.children);
        }
      }

      analyzeNodes(controller.roots);

      final int totalStudents = controller.studentsInClass.length;
      final Color accentMain = isStudent ? _primarySoft : _emeraldSoft;

      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(isDesktop ? 20 : 16),
              decoration: BoxDecoration(
                color: _scaffoldBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircularPercentIndicator(
                        radius: 34,
                        lineWidth: 6,
                        animation: true,
                        percent: safeOverall,
                        center: Text(
                          '${(safeOverall * 100).toInt()}%',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _textMain),
                        ),
                        circularStrokeCap: CircularStrokeCap.round,
                        progressColor: accentMain,
                        backgroundColor: _borderColor,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: accentMain.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                (isStudent ? AppHelper.translate('your_progress') : AppHelper.translate('class_average_completion')).toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.5,
                                  color: accentMain,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isStudent ? '$completedAct / $totalAct ${AppHelper.translate("activities")} ${AppHelper.translate("finished")}' : '$totalStudents ${AppHelper.translate("students")} • $totalAct ${AppHelper.translate("activities")}',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textMain),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isStudent ? '$completedChapters / $totalChapters ${AppHelper.translate("chapters_bab")} ${AppHelper.translate("finished").toLowerCase()}' : AppHelper.translate('overall_progress'),
                              style: TextStyle(fontSize: 11.5, color: _textSub),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Divider(height: 1, color: _borderColor),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildKpiMetricCol(
                          icon: Remix.stack_line,
                          color: _primarySoft,
                          value: '$completedChapters/$totalChapters',
                          label: AppHelper.translate('chapters_bab'),
                        ),
                      ),
                      Container(width: 1, height: 28, color: _borderColor),
                      Expanded(
                        child: _buildKpiMetricCol(
                          icon: Remix.checkbox_circle_line,
                          color: _emeraldSoft,
                          value: '$completedAct/$totalAct',
                          label: AppHelper.translate('finished'),
                        ),
                      ),
                      Container(width: 1, height: 28, color: _borderColor),
                      Expanded(
                        child: _buildKpiMetricCol(
                          icon: isStudent ? Remix.play_circle_line : Remix.group_line,
                          color: isStudent ? _infoSoft : _amberSoft,
                          value: isStudent ? '$playingCount' : '$totalStudents',
                          label: isStudent ? AppHelper.translate('playing') : AppHelper.translate('enrolled'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            if (totalAct > 0) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Remix.pie_chart_2_line, size: 15, color: _primarySoft),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppHelper.translate('activity_status_distribution'),
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _textMain),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(
                        height: 8,
                        child: Row(
                          children: [
                            if (completedAct > 0)
                              Expanded(
                                flex: completedAct,
                                child: Container(color: _emeraldSoft),
                              ),
                            if (playingCount > 0)
                              Expanded(
                                flex: playingCount,
                                child: Container(color: _primarySoft),
                              ),
                            if (upcomingCount > 0)
                              Expanded(
                                flex: upcomingCount,
                                child: Container(color: _amberSoft),
                              ),
                            if (missingCount > 0)
                              Expanded(
                                flex: missingCount,
                                child: Container(color: _roseSoft),
                              ),
                            if (lockedCount > 0)
                              Expanded(
                                flex: lockedCount,
                                child: Container(color: _textSub.withOpacity(0.35)),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        _buildLegendDot(_emeraldSoft, '${AppHelper.translate("finished")} ($completedAct)'),
                        _buildLegendDot(_primarySoft, '${AppHelper.translate("playing")} ($playingCount)'),
                        _buildLegendDot(_amberSoft, '${AppHelper.translate("ready_to_learn")} ($upcomingCount)'),
                        if (isStudent && missingCount > 0) _buildLegendDot(_roseSoft, '${AppHelper.translate("missing")} ($missingCount)'),
                        if (lockedCount > 0) _buildLegendDot(_textSub.withOpacity(0.5), '${AppHelper.translate("locked")} ($lockedCount)'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            if (chapters.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Remix.bar_chart_horizontal_line, size: 15, color: _primarySoft),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppHelper.translate('chapter_progress_breakdown'),
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _textMain),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...chapters.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final ch = entry.value;
                      final prog = controller.getChapterProgress(ch).clamp(0.0, 1.0);
                      final chActs = controller.getActivitiesForNode(ch);
                      final doneInCh = chActs.where((a) => controller.isActivityCompleted(a)).length;
                      final isDone = prog >= 1.0;

                      return Padding(
                        padding: EdgeInsets.only(bottom: idx < chapters.length - 1 ? 10 : 0),
                        child: InkWell(
                          onTap: () {
                            controller.setChapterIndex(idx);
                            controller.curriculumViewMode.value = 'chapter';
                            _tabController.animateTo(1);
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: _scaffoldBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: (isDone ? _emeraldSoft : _primarySoft).withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        '${AppHelper.translate("chapter_bab").toUpperCase()} ${idx + 1}',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w600,
                                          color: isDone ? _emeraldSoft : _primarySoft,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        ch.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _textMain),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$doneInCh/${chActs.length} (${(prog * 100).toInt()}%)',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDone ? _emeraldSoft : _primarySoft,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: prog,
                                    minHeight: 4.5,
                                    backgroundColor: _borderColor,
                                    valueColor: AlwaysStoppedAnimation<Color>(isDone ? _emeraldSoft : _primarySoft),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            if (typeTotalMap.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Remix.apps_2_line, size: 15, color: _primarySoft),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppHelper.translate('activity_type_breakdown'),
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _textMain),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...typeTotalMap.entries.map((entry) {
                      final aType = entry.key;
                      final count = entry.value;
                      final done = typeDoneMap[aType] ?? 0;
                      final meta = _getActivityTypeConfig(aType);
                      final Color c = meta['color'] as Color;
                      final ratio = count > 0 ? (done / count).clamp(0.0, 1.0) : 0.0;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: c.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: SvgPicture.asset(
                                'assets/images/vector/${meta['icon']}',
                                colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${meta['label']}',
                                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: _textMain),
                                      ),
                                      Text(
                                        '$done / $count',
                                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: c),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(3),
                                    child: LinearProgressIndicator(
                                      value: ratio,
                                      minHeight: 4,
                                      backgroundColor: _borderColor,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        isStudent ? c : c.withOpacity(0.55),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 44),
          ],
        ),
      );
    });
  }

  Widget _buildKpiMetricCol({
    required IconData icon,
    required Color color,
    required String value,
    required String label,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10, color: _textSub),
        ),
      ],
    );
  }

  Widget _buildLegendDot(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: _textSub),
        ),
      ],
    );
  }

  Widget _buildStudentMissingNotification() {
    if (controller.user.value?.role != 'student') {
      return const SizedBox.shrink();
    }

    final missingNodes = controller.missingActivityNodes;
    final missingCount = missingNodes.length;
    if (missingCount == 0) return const SizedBox.shrink();

    final isFilteringMissing = controller.activityStatusFilter.value == 'missing';

    final dangerBadge = AppTheme.softBadge(context, AppStatusTone.danger);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: dangerBadge.bg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: dangerBadge.border, width: 1),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _showActivityStatusExplanationDialog(context, missingNodes.first),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(color: _roseSoft.withOpacity(0.16), shape: BoxShape.circle),
              child: Icon(Remix.alarm_warning_fill, color: dangerBadge.text, size: 15),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('missing_activities_title'),
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: dangerBadge.text),
                ),
                const SizedBox(height: 1),
                Text(
                  AppHelper.translate('missing_activities_desc', args: [missingCount.toString()]),
                  style: TextStyle(fontSize: 10.5, color: dangerBadge.text),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () {
              if (isFilteringMissing) {
                controller.setActivityStatusFilter('all');
              } else {
                controller.setActivityStatusFilter('missing');
                controller.jumpToFirstMissingActivity();
              }
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
              decoration: BoxDecoration(
                color: _roseSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                isFilteringMissing ? AppHelper.translate('status_all').toUpperCase() : AppHelper.translate('missing').toUpperCase(),
                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAdminInsights(BuildContext context, CurriculumEntity node) {
    if (controller.user.value?.role == 'student' || controller.isPreviewMode) {
      return;
    }
    controller.loadActivityAnalytics(node.id);
    final currentSettings = node.data.settingsByClass[widget.classroomId] ?? ClassActivitySettings();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _scaffoldBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.75,
        child: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              TabBar(
                labelColor: _primarySoft,
                unselectedLabelColor: _textSub,
                indicatorColor: _primarySoft,
                indicatorSize: TabBarIndicatorSize.label,
                dividerColor: _borderColor,
                labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                tabs: [
                  Tab(
                    text: AppHelper.translate('settings').toTitleCase(),
                    icon: const Icon(Remix.settings_3_line, size: 16),
                  ),
                  Tab(
                    text: AppHelper.translate('student_insight').toTitleCase(),
                    icon: const Icon(Remix.bar_chart_grouped_line, size: 16),
                  ),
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
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppHelper.translate('control_access_desc'),
                            style: TextStyle(fontSize: 11, color: _textSub),
                          ),
                          const SizedBox(height: 16),
                          _buildStatusOption(
                            ctx,
                            Remix.lock_line,
                            Colors.grey,
                            AppHelper.translate('lock_activity').toTitleCase(),
                            AppHelper.translate('lock_activity_desc'),
                            () {
                              Navigator.pop(ctx);
                              controller.updateActivitySettings(
                                activityId: node.id,
                                newSettings: currentSettings.copyWith(isLocked: true),
                              );
                            },
                          ),
                          _buildStatusOption(
                            ctx,
                            Remix.play_circle_line,
                            _primarySoft,
                            AppHelper.translate('open_class').toTitleCase(),
                            AppHelper.translate('open_class_desc'),
                            () {
                              Navigator.pop(ctx);
                              controller.updateActivitySettings(
                                activityId: node.id,
                                newSettings: currentSettings.copyWith(status: 'onProgress', isLocked: false),
                              );
                            },
                          ),
                          _buildStatusOption(
                            ctx,
                            Remix.checkbox_circle_line,
                            _emeraldSoft,
                            AppHelper.translate('mark_finished').toTitleCase(),
                            AppHelper.translate('mark_finished_desc'),
                            () {
                              Navigator.pop(ctx);
                              controller.updateActivitySettings(
                                activityId: node.id,
                                newSettings: currentSettings.copyWith(status: 'finished', isLocked: false),
                              );
                            },
                          ),
                          _buildStatusOption(
                            ctx,
                            Remix.refresh_line,
                            _amberSoft,
                            AppHelper.translate('reset').toTitleCase(),
                            AppHelper.translate('reset_desc'),
                            () {
                              Navigator.pop(ctx);
                              controller.updateActivitySettings(
                                activityId: node.id,
                                newSettings: currentSettings.copyWith(status: 'upcoming', isLocked: false),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    Obx(() {
                      if (controller.loadingAnalytics.value) {
                        return const Center(child: LoadingAnimationWidget(height: 30));
                      }
                      final analytics = controller.currentActivityAnalytics;
                      final total = analytics.length;
                      final completed = analytics.where((s) => s.isCompleted).length;

                      if (total == 0) {
                        return Center(
                          child: Text(
                            AppHelper.translate('no_students'),
                            style: TextStyle(fontSize: 12, color: _textSub),
                          ),
                        );
                      }

                      return Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            color: _primarySoft.withOpacity(0.05),
                            child: Row(
                              children: [
                                CircularPercentIndicator(
                                  radius: 22,
                                  lineWidth: 4,
                                  percent: total == 0 ? 0 : completed / total,
                                  center: Text(
                                    '${((completed / total) * 100).toInt()}%',
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
                                  ),
                                  progressColor: _primarySoft,
                                  backgroundColor: _borderColor,
                                  circularStrokeCap: CircularStrokeCap.round,
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate('completion_rate').toTitleCase(),
                                      style: TextStyle(fontSize: 11, color: _textSub),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$completed / $total ${AppHelper.translate('students').toTitleCase()}',
                                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: _textMain),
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
                              separatorBuilder: (_, __) => Divider(height: 18, color: _borderColor),
                              itemBuilder: (ctx, index) {
                                final item = analytics[index];
                                final dateFormat = DateFormat('dd MMM, HH:mm');
                                String formatDuration(int seconds) {
                                  if (seconds <= 0) return '-';
                                  if (seconds < 60) return '${seconds}s';
                                  final mins = seconds ~/ 60;
                                  if (mins < 60) return '${mins}m';
                                  final hrs = mins ~/ 60;
                                  final remMins = mins % 60;
                                  return '${hrs}h ${remMins}m';
                                }

                                final bool isPlayingStudent = !item.isCompleted && item.firstAccessedAt != null;

                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ImageWidget(
                                      imageUrl: item.student.image,
                                      width: 32,
                                      height: 32,
                                      borderRadius: 16,
                                      initialFontSize: 10,
                                      initial: AppHelper.getInitials(item.student.name),
                                      bgColor: AppHelper.getBgImageColor(item.student.id),
                                    ),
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
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w500,
                                                    fontSize: 12,
                                                    color: _textMain,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (item.isCompleted)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: _emeraldSoft.withOpacity(0.12),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: Text(
                                                    AppHelper.translate('finished').toUpperCase(),
                                                    style: TextStyle(
                                                      fontSize: 8.5,
                                                      color: _emeraldSoft,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                )
                                              else if (isPlayingStudent)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: _primarySoft.withOpacity(0.12),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: Text(
                                                    AppHelper.translate('playing').toUpperCase(),
                                                    style: TextStyle(
                                                      fontSize: 8.5,
                                                      color: _primarySoft,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      AppHelper.translate('first_access'),
                                                      style: TextStyle(fontSize: 9, color: _textSub),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      item.firstAccessedAt != null ? dateFormat.format(item.firstAccessedAt!) : '-',
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w500,
                                                        color: _textMain,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      AppHelper.translate('last_access'),
                                                      style: TextStyle(fontSize: 9, color: _textSub),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      item.lastAccessedAt != null ? dateFormat.format(item.lastAccessedAt!) : '-',
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w500,
                                                        color: _textMain,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      AppHelper.translate('duration'),
                                                      style: TextStyle(fontSize: 9, color: _textSub),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      formatDuration(item.totalTimeSpentSeconds),
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w600,
                                                        color: _primarySoft,
                                                      ),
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

  Widget _buildStatusOption(
    BuildContext ctx,
    IconData icon,
    Color color,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, color: color, size: 16),
        ),
        title: Text(
          title,
          style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: _textMain),
        ),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 11, color: _textSub)),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: _borderColor),
        ),
        tileColor: _cardBg,
      ),
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar, this.bgColor);

  final TabBar _tabBar;
  final Color bgColor;

  @override
  double get minExtent => _tabBar.preferredSize.height;

  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(color: bgColor, child: _tabBar);
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return oldDelegate.bgColor != bgColor || oldDelegate._tabBar != _tabBar;
  }
}

// =====================================================================
// CLEAN TREE ITEM WIDGET (100% Stateless + ValueNotifier Expand/Collapse)
// =====================================================================
class _DetailCurriculumTreeItem extends StatelessWidget {
  final CurriculumEntity node;
  final bool isLast;
  final int depth;
  final StudyProgramDetailController controller;
  final bool isOwner;
  final bool isPreviewMode;
  final Color cardBg;
  final Color scaffoldBg;
  final Color borderColor;
  final Color textMain;
  final Color textSub;
  final Map<String, dynamic> Function(ActivityType) getActivityTypeConfig;
  final ActivityStatusUI Function(CurriculumEntity) getActivityStatus;
  final Widget Function(CurriculumEntity) statusBadgeBuilder;
  final Function(CurriculumEntity) onTapActivity;
  final Function(CurriculumEntity) onTapSettings;
  final Function(CurriculumEntity) onTapEdit;

  final ValueNotifier<bool> _isExpanded = ValueNotifier<bool>(true);

  _DetailCurriculumTreeItem({
    super.key,
    required this.node,
    required this.isLast,
    required this.depth,
    required this.controller,
    required this.isOwner,
    required this.isPreviewMode,
    required this.cardBg,
    required this.scaffoldBg,
    required this.borderColor,
    required this.textMain,
    required this.textSub,
    required this.getActivityTypeConfig,
    required this.getActivityStatus,
    required this.statusBadgeBuilder,
    required this.onTapActivity,
    required this.onTapSettings,
    required this.onTapEdit,
  });

  @override
  Widget build(BuildContext context) {
    final isActivity = node.type == CurriculumEntityType.activity;
    final bool hasChildren = node.children.isNotEmpty;

    return ValueListenableBuilder<bool>(
      valueListenable: _isExpanded,
      builder: (context, expanded, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(left: depth * 18.0, bottom: 8),
              child: isActivity ? _buildActivityNode(context) : _buildContainerNode(context, hasChildren, expanded),
            ),
            if (!isActivity && expanded && hasChildren)
              ...node.children.asMap().entries.map((e) {
                return _DetailCurriculumTreeItem(
                  key: ValueKey(e.value.id),
                  node: e.value,
                  isLast: e.key == node.children.length - 1,
                  depth: depth + 1,
                  controller: controller,
                  isOwner: isOwner,
                  isPreviewMode: isPreviewMode,
                  cardBg: cardBg,
                  scaffoldBg: scaffoldBg,
                  borderColor: borderColor,
                  textMain: textMain,
                  textSub: textSub,
                  getActivityTypeConfig: getActivityTypeConfig,
                  getActivityStatus: getActivityStatus,
                  statusBadgeBuilder: statusBadgeBuilder,
                  onTapActivity: onTapActivity,
                  onTapSettings: onTapSettings,
                  onTapEdit: onTapEdit,
                );
              }),
          ],
        );
      },
    );
  }

  Widget _buildContainerNode(BuildContext context, bool hasChildren, bool expanded) {
    final isModule = node.type == CurriculumEntityType.module;
    return InkWell(
      onTap: hasChildren ? () => _isExpanded.value = !expanded : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: isModule ? scaffoldBg : cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(
              isModule ? Remix.folder_2_line : Remix.book_2_line,
              size: 16,
              color: isModule ? AppTheme.primary(context) : textSub,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                node.title,
                style: TextStyle(
                  fontSize: isModule ? 12.5 : 12,
                  fontWeight: isModule ? FontWeight.w600 : FontWeight.w500,
                  color: textMain,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isOwner && node.id != '__general_chapter__')
              IconButton(
                tooltip: AppHelper.translate('edit'),
                onPressed: () => onTapEdit(node),
                icon: Icon(Remix.edit_2_line, size: 14, color: AppTheme.primary(context)),
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
              ),
            if (hasChildren)
              Icon(
                expanded ? Remix.arrow_up_s_line : Remix.arrow_down_s_line,
                size: 16,
                color: textSub,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityNode(BuildContext context) {
    final meta = getActivityTypeConfig(node.data.type);
    final status = getActivityStatus(node);
    final bool isLastOpened = controller.lastAccessedActivityId.value == node.id;
    final bool isFinished = status == ActivityStatusUI.finished;
    final bool isLocked = status == ActivityStatusUI.locked;

    return InkWell(
      onTap: () => onTapActivity(node),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: isLastOpened ? (isFinished ? AppTheme.successColor : AppTheme.primary(context)).withOpacity(0.05) : cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isLastOpened ? (isFinished ? AppTheme.successColor : AppTheme.primary(context)).withOpacity(0.45) : borderColor,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: meta['bg'] as Color,
                borderRadius: BorderRadius.circular(7),
              ),
              child: SvgPicture.asset(
                'assets/images/vector/${meta['icon']}',
                colorFilter: ColorFilter.mode(
                  isLocked ? Colors.grey : meta['color'] as Color,
                  BlendMode.srcIn,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isLastOpened)
                    Text(
                      AppHelper.translate('last_opened_material').toUpperCase(),
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w600,
                        color: isFinished ? AppTheme.successColor : AppTheme.primary(context),
                      ),
                    ),
                  Text(
                    node.title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isLastOpened ? FontWeight.w600 : FontWeight.w500,
                      color: isLocked ? textSub : textMain,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            statusBadgeBuilder(node),
            if (controller.user.value?.role != 'student' && !isPreviewMode)
              IconButton(
                tooltip: AppHelper.translate('settings'),
                onPressed: () => onTapSettings(node),
                icon: Icon(Remix.settings_3_line, size: 15, color: textSub),
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
              ),
            if (isOwner)
              IconButton(
                tooltip: AppHelper.translate('edit'),
                onPressed: () => onTapEdit(node),
                icon: Icon(Remix.edit_2_line, size: 14, color: AppTheme.primary(context)),
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
              ),
          ],
        ),
      ),
    );
  }
}
