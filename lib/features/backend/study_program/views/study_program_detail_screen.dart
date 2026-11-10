import 'dart:math' as math;

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
import 'package:skulhub/features/backend/activity/activity_detail_wrapper.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/unauthorized_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import 'package:skulhub/features/backend/activity/assignment_grader/views/assignment_grader_form_screen.dart';
import 'package:skulhub/features/backend/activity/lesson_plan/views/lesson_plan_form_screen.dart';
import 'package:skulhub/features/backend/activity/quiz/views/quiz_form_screen.dart';
import 'package:skulhub/features/backend/activity/reading_material/views/reading_material_form_screen.dart';
import 'package:skulhub/features/backend/activity/slide_deck/views/slide_deck_form_screen.dart';
import 'package:skulhub/features/backend/activity/task/views/task_form_screen.dart';
import 'package:skulhub/features/backend/activity/text_lesson/views/text_lesson_form_screen.dart';
import 'package:skulhub/features/backend/activity/whiteboard/views/whiteboard_form_screen.dart';
import 'package:skulhub/features/backend/activity/youtube_video/views/youtube_video_form_screen.dart';

import '../../../../models/curriculum/curriculum_entity.dart';
import '../../learning_unit/views/learning_unit_form_screen.dart';
import '../../module/views/module_form_screen.dart';
import '../controllers/study_program_detail_controller.dart';
import 'study_program_curriculum_screen.dart';
import 'study_program_form_screen.dart';

enum ActivityStatusUI {
  upcoming,
  onProgress,
  finished,
  locked,
  missing,
  classOpen,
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

class _StudyProgramDetailScreenState extends State<StudyProgramDetailScreen> with TickerProviderStateMixin {
  StudyProgramDetailController get controller => Get.put(
    StudyProgramDetailController(
      studyProgramId: widget.studyProgramId,
      classroomId: widget.classroomId,
    ),
    tag: widget.studyProgramId,
  );

  late TabController _tabController;
  late AnimationController _orbitController;

  // Interactive 3D Card-Stack Swipe State for Chapters (Bab)
  double _chapterDragOffset = 0.0;

  // Interactive 3D Card-Stack Swipe State for Activities inside a Chapter
  double _activityDragOffset = 0.0;

  // Dedicated horizontal ScrollControllers so swiping NEVER scrolls the vertical page!
  final ScrollController _chapterStripScrollCtrl = ScrollController();
  final ScrollController _activityStripScrollCtrl = ScrollController();
  final GlobalKey _chapterStripViewportKey = GlobalKey();
  final GlobalKey _activityStripViewportKey = GlobalKey();
  int _lastScrolledChapterIdx = -1;
  final Map<String, int> _lastScrolledActivityByChapter = {};

  // 3D Open Book interactive tilt & smooth page-turn phase offset
  double _rotX = 0.44;
  double _rotY = -0.26;
  double _extraBookPagePhase = 0.0;

  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFFB7185);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : Theme.of(context).dividerColor.withOpacity(0.09);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  @override
  void initState() {
    super.initState();
    // Default to Curriculum tab (index 1) so students/teachers immediately experience the Card-Stack Swipe!
    _tabController = TabController(length: 3, vsync: this, initialIndex: 1);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });

    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _orbitController.dispose();
    _chapterStripScrollCtrl.dispose();
    _activityStripScrollCtrl.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<StudyProgramDetailController>(
        tag: widget.studyProgramId,
      )) {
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
    final effClassId = controller.effectiveClassroomId;
    final Activity act = node.data as Activity;
    final bool isStudent = controller.user.value?.role == 'student';

    ClassActivitySettings? settings;
    if (effClassId.isNotEmpty && effClassId != 'preview') {
      settings = act.settingsByClass[effClassId];
    }

    if (settings?.isLocked ?? false) {
      return ActivityStatusUI.locked;
    }

    if (isStudent) {
      if (controller.isActivityCompleted(node)) {
        return ActivityStatusUI.finished;
      }
      if (controller.isActivityMissing(node)) {
        return ActivityStatusUI.missing;
      }
      if (settings?.status == 'onProgress') {
        return ActivityStatusUI.classOpen;
      }
      return ActivityStatusUI.upcoming;
    }

    if (settings == null) {
      if (controller.isActivityFinishedForClass(act)) {
        return ActivityStatusUI.finished;
      }
      if (controller.isPreviewMode) return ActivityStatusUI.classOpen;
      settings = ClassActivitySettings();
    }
    if (settings.status == 'finished') return ActivityStatusUI.finished;
    if (settings.status == 'onProgress') return ActivityStatusUI.classOpen;
    return ActivityStatusUI.upcoming;
  }

  bool _isActivityCompletedForCurrentUser(CurriculumEntity actNode) {
    return controller.isActivityCompleted(actNode);
  }

  bool _isActivityMissingForCurrentUser(CurriculumEntity actNode) {
    return controller.isActivityMissing(actNode);
  }

  void _showActivityStatusExplanationDialog(
      BuildContext context,
      CurriculumEntity actNode,
      ) {
    final status = _getActivityStatus(actNode);
    final isStudent = controller.user.value?.role == 'student';
    final isLearned = _isActivityCompletedForCurrentUser(actNode);
    final isMissing = _isActivityMissingForCurrentUser(actNode);
    final isLockedForStudent = status == ActivityStatusUI.locked && isStudent;
    final meta = _getActivityTypeConfig(actNode.data.type);

    late final Color statusColor;
    late final IconData statusIcon;
    late final String statusBadgeText;
    late final String dialogTitle;
    late final String dialogDesc;

    if (isLockedForStudent || status == ActivityStatusUI.locked) {
      statusColor = Colors.grey;
      statusIcon = Remix.lock_2_fill;
      statusBadgeText = AppHelper.translate('locked');
      dialogTitle = AppHelper.translate('status_locked_title');
      dialogDesc = AppHelper.translate('status_locked_desc');
    } else if (isLearned) {
      statusColor = _emeraldSoft;
      statusIcon = Remix.checkbox_circle_fill;
      statusBadgeText = isStudent
          ? AppHelper.translate('completed')
          : AppHelper.translate('class_finished');
      dialogTitle = isStudent
          ? AppHelper.translate('status_completed_title')
          : AppHelper.translate('status_class_finished_title');
      dialogDesc = isStudent
          ? AppHelper.translate('status_completed_desc')
          : AppHelper.translate('status_class_finished_desc');
    } else if (isMissing) {
      statusColor = _roseSoft;
      statusIcon = Remix.error_warning_fill;
      statusBadgeText = AppHelper.translate('missing');
      dialogTitle = AppHelper.translate('status_missing_title');
      dialogDesc = AppHelper.translate('status_missing_desc');
    } else if (status == ActivityStatusUI.classOpen) {
      statusColor = _primarySoft;
      statusIcon = Remix.play_circle_fill;
      statusBadgeText = AppHelper.translate('open');
      dialogTitle = AppHelper.translate('status_open_title');
      dialogDesc = AppHelper.translate('status_open_desc');
    } else {
      statusColor = _primarySoft;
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
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: statusColor.withOpacity(0.35), width: 1.2),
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
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: statusColor.withOpacity(0.35),
                          ),
                        ),
                        child: Icon(statusIcon, color: statusColor, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                statusBadgeText.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: statusColor,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              dialogTitle,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _scaffoldBg.withOpacity(0.7),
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
                            color: (meta['color'] as Color).withOpacity(0.14),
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
                              fontWeight: isLearned ? FontWeight.w400 : FontWeight.w700,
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
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: _textSub,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(
                          AppHelper.translate('got_it_close'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _textSub,
                          ),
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
                            isLearned ? Remix.eye_line : Remix.play_fill,
                            size: 14,
                            color: Colors.white,
                          ),
                          label: Text(
                            isLearned
                                ? AppHelper.translate('review')
                                : AppHelper.translate('open'),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: statusColor,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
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

  /// Renders a clickable status indicator:
  /// - On mobile (`!isDesktop`), renders ICON ONLY (no text label) so cards & lists stay clean.
  /// - When tapped, opens `_showActivityStatusExplanationDialog` explaining the status.
  Widget _buildClickableStatusBadge(
      CurriculumEntity actNode, {
        required bool isDesktop,
        double iconSize = 15,
      }) {
    final status = _getActivityStatus(actNode);
    final isStudent = controller.user.value?.role == 'student';
    final isLearned = _isActivityCompletedForCurrentUser(actNode);
    final isMissing = _isActivityMissingForCurrentUser(actNode);
    final isLockedForStudent = status == ActivityStatusUI.locked && isStudent;

    late final Color statusColor;
    late final IconData statusIcon;
    late final String statusLabel;

    if (isLockedForStudent || status == ActivityStatusUI.locked) {
      statusColor = Colors.grey;
      statusIcon = Remix.lock_2_fill;
      statusLabel = AppHelper.translate('locked');
    } else if (isLearned) {
      statusColor = _emeraldSoft;
      statusIcon = Remix.checkbox_circle_fill;
      statusLabel = isStudent
          ? AppHelper.translate('completed')
          : AppHelper.translate('class_finished');
    } else if (isMissing) {
      statusColor = _roseSoft;
      statusIcon = Remix.error_warning_fill;
      statusLabel = AppHelper.translate('missing');
    } else if (status == ActivityStatusUI.classOpen) {
      statusColor = _primarySoft;
      statusIcon = Remix.play_circle_fill;
      statusLabel = AppHelper.translate('open');
    } else {
      statusColor = _textSub;
      statusIcon = Remix.time_line;
      statusLabel = AppHelper.translate('ready_to_learn');
    }

    return Tooltip(
      message: AppHelper.translate('tap_status_icon_for_info'),
      child: InkWell(
        onTap: () => _showActivityStatusExplanationDialog(context, actNode),
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 8 : 6.5,
            vertical: isDesktop ? 4 : 6.5,
          ),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(_isDark ? 0.18 : 0.12),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: statusColor.withOpacity(0.38),
              width: 0.9,
            ),
          ),
          child: isDesktop
              ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(statusIcon, size: iconSize - 1, color: statusColor),
              const SizedBox(width: 4),
              Text(
                statusLabel,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ],
          )
              : Icon(
            statusIcon,
            size: iconSize,
            color: statusColor,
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
        formWidget = QuizFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: targetActivity,
        );
        break;
      case 'textLesson':
        formWidget = TextLessonFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: targetActivity,
        );
        break;
      case 'readingMaterial':
        formWidget = ReadingMaterialFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: targetActivity,
        );
        break;
      case 'youtubeVideo':
        formWidget = YoutubeVideoFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: targetActivity,
        );
        break;
      case 'lessonPlan':
        formWidget = LessonPlanFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: targetActivity,
        );
        break;
      case 'slideDeck':
        formWidget = SlideDeckFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: targetActivity,
        );
        break;
      case 'assignmentGrader':
        formWidget = AssignmentGraderFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: targetActivity,
        );
        break;
      case 'whiteboard':
        formWidget = WhiteboardFormScreen(
          studyProgramId: widget.studyProgramId,
          activity: targetActivity,
        );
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

  Map<String, dynamic> _getStatusVisuals(ActivityStatusUI status) {
    switch (status) {
      case ActivityStatusUI.locked:
        return {
          'color': Colors.grey,
          'icon': Icons.lock_outline_rounded,
          'glow': false,
          'tooltip': AppHelper.translate('locked').toTitleCase(),
          'cardBg': _isDark ? const Color(0xFF252525) : const Color(0xFFF9FAFB),
        };
      case ActivityStatusUI.finished:
        return {
          'color': _emeraldSoft,
          'icon': Icons.check_rounded,
          'glow': true,
          'tooltip': AppHelper.translate('class_finished').toTitleCase(),
          'cardBg': _isDark ? _cardBg : const Color(0xFFF0FDF4),
        };
      case ActivityStatusUI.missing:
        return {
          'color': _roseSoft,
          'icon': Icons.priority_high_rounded,
          'glow': false,
          'tooltip': AppHelper.translate('missing').toTitleCase(),
          'cardBg': _isDark ? _cardBg : const Color(0xFFFFF1F2),
        };
      case ActivityStatusUI.onProgress:
      case ActivityStatusUI.classOpen:
        return {
          'color': _primarySoft,
          'icon': Icons.play_arrow_rounded,
          'glow': true,
          'tooltip': AppHelper.translate('open').toTitleCase(),
          'cardBg': _isDark ? _cardBg : const Color(0xFFEFF6FF),
        };
      case ActivityStatusUI.upcoming:
      default:
        return {
          'color': Theme.of(context).dividerColor,
          'icon': Icons.circle_outlined,
          'glow': false,
          'tooltip': AppHelper.translate('upcoming').toTitleCase(),
          'cardBg': _cardBg,
        };
    }
  }

  // Launch the Seamless ActivityDetailWrapper (supports both Classroom route and Preview mode!)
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
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 28.0 : 14.0;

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
              margin: EdgeInsets.symmetric(
                horizontal: isDesktop ? 24 : 0,
              ),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                boxShadow: [
                  if (isDesktop && !_isDark)
                    BoxShadow(
                      color: _primarySoft.withOpacity(0.08),
                      blurRadius: 32,
                      spreadRadius: -5,
                      offset: const Offset(0, 8),
                    ),
                ],
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          hPadding,
                          16,
                          hPadding,
                          12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHeaderInfo(),
                            if (controller.show3DHeroCanvas.value && controller.chapterNodes.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              _buildCompact3DProgressBanner(
                                isDesktop,
                              ),
                            ],
                            _buildOneClickNextActivityBanner(),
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
                          labelStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                          unselectedLabelStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                          tabs: [
                            Tab(
                              text: AppHelper.translate('overview').toTitleCase(),
                            ),
                            Tab(
                              text: AppHelper.translate('curriculum').toTitleCase(),
                            ),
                            Tab(
                              text: AppHelper.translate('statistics').toTitleCase(),
                            ),
                          ],
                        ),
                        _cardBg,
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.symmetric(
                        horizontal: hPadding,
                        vertical: 16,
                      ),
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
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Obx(() {
        if (controller.firstLoading.value) return const SizedBox.shrink();
        return Text(
          (controller.studyProgram.value?.name ?? AppHelper.translate('study_program')).toUpperCase(),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: _textSub,
            letterSpacing: 1.1,
          ),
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
                icon: Icon(
                  Remix.edit_2_line,
                  size: 17,
                  color: _primarySoft,
                ),
              ),
              IconButton(
                tooltip: AppHelper.translate('manage_curriculum'),
                onPressed: _openManageCurriculum,
                icon: const Icon(
                  Remix.node_tree,
                  size: 17,
                  color: Color(0xFF06B6D4),
                ),
              ),
            ],
          );
        }),
        Obx(
              () => IconButton(
            tooltip: AppHelper.translate('toggle_3d_view'),
            onPressed: () => controller.show3DHeroCanvas.value = !controller.show3DHeroCanvas.value,
            icon: Icon(
              Remix.box_2_line,
              size: 18,
              color: controller.show3DHeroCanvas.value ? _primarySoft : _textSub,
            ),
          ),
        ),
        const SizedBox(width: 6),
      ],
    );
  }

  Widget _buildHeaderInfo() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 68,
            height: 68,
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
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: _textMain,
                  height: 1.2,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  ImageWidget(
                    imageUrl: controller.author.value?.image,
                    width: 16,
                    height: 16,
                    borderRadius: 16,
                    bgColor: AppHelper.getBgImageColor(
                      controller.author.value?.id,
                    ),
                    initialFontSize: 7.5,
                    initial: AppHelper.getInitials(
                      controller.author.value?.name ?? controller.studyProgram.value?.authorName,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '${AppHelper.translate('instructor').toTitleCase()}: ${controller.author.value?.name ?? controller.studyProgram.value?.authorName ?? ''}',
                      style: TextStyle(
                        fontSize: 11,
                        color: _textSub,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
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
                        Colors.orange,
                      ),
                      const SizedBox(width: 6),
                      _buildCompactBadge(
                        Remix.task_line,
                        '$activityCount ${AppHelper.translate('activities')}',
                        Colors.teal,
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

  Widget _buildCompact3DProgressBanner(bool isDesktop) {
    final isStudent = controller.user.value?.role == 'student';
    final chapters = controller.chapterNodes;
    final overallProgress = isStudent ? controller.ownProgress : controller.averageClassProgress.value;
    final activeChapIdx = chapters.isEmpty ? 0 : controller.currentChapterIndex.value.clamp(0, chapters.length - 1);

    return GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          _rotY = (_rotY + details.delta.dx * 0.011).clamp(-0.75, 0.75);
          _rotX = (_rotX - details.delta.dy * 0.011).clamp(0.18, 0.78);
          _extraBookPagePhase += details.delta.dx * 0.004;
        });
      },
      onTap: () {
        setState(() {
          _extraBookPagePhase += 0.35;
        });
        if (chapters.length > 1) {
          controller.nextChapter();
        }
      },
      child: Container(
        height: 118,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _isDark
                ? [
              const Color(0xFF131926),
              const Color(0xFF1A2336),
            ]
                : [
              _primarySoft.withOpacity(0.06),
              const Color(0xFF10B981).withOpacity(0.04),
            ],
          ),
          border: Border.all(
            color: _primarySoft.withOpacity(_isDark ? 0.28 : 0.18),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              // Large Interactive 3D Open Book Canvas on the right side (No text label!)
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _orbitController,
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _Interactive3DOpenBookPainter(
                        chaptersCount: chapters.length,
                        activeChapterIdx: activeChapIdx,
                        chapterProgressList: chapters.map((c) => controller.getChapterProgress(c)).toList(),
                        idlePhase: (_orbitController.value * 4.0) + _extraBookPagePhase,
                        rotX: _rotX,
                        rotY: _rotY,
                        primaryColor: _primarySoft,
                        emeraldColor: _emeraldSoft,
                        isDark: _isDark,
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    CircularPercentIndicator(
                      radius: 28,
                      lineWidth: 5.5,
                      animation: true,
                      percent: overallProgress.isNaN ? 0.0 : overallProgress.clamp(0.0, 1.0),
                      center: Text(
                        '${((overallProgress.isNaN ? 0 : overallProgress) * 100).toInt()}%',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                          color: _textMain,
                        ),
                      ),
                      circularStrokeCap: CircularStrokeCap.round,
                      progressColor: isStudent ? _primarySoft : _emeraldSoft,
                      backgroundColor: _borderColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: isDesktop ? 165 : 130),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              isStudent
                                  ? AppHelper.translate('your_progress').toUpperCase()
                                  : AppHelper.translate(
                                'class_average_completion',
                              ).toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: _primarySoft,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isStudent
                                  ? '${controller.learnedActivityIds.length} / ${controller.totalActivities} ${AppHelper.translate('completed')}'
                                  : '${controller.finishedClassActivitiesCount} / ${controller.totalActivities} ${AppHelper.translate('class_finished')} • ${chapters.length} ${AppHelper.translate('chapters_bab')}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _textMain,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              chapters.isNotEmpty ? '${AppHelper.translate("chapter_bab")} ${activeChapIdx + 1}: ${chapters[activeChapIdx].title}' : AppHelper.translate('swipe_card_stack_hint'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: _textSub,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOneClickNextActivityBanner() {
    final nextAct = controller.nextRecommendedActivity;
    if (nextAct == null) return const SizedBox.shrink();

    final meta = _getActivityTypeConfig(nextAct.data.type);
    final isMissing = _isActivityMissingForCurrentUser(nextAct);
    final isDone = _isActivityCompletedForCurrentUser(nextAct);
    final Color bannerColor = isMissing
        ? _roseSoft
        : (isDone ? _emeraldSoft : _primarySoft);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: InkWell(
        onTap: () => _launchActivity(nextAct),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: bannerColor.withOpacity(_isDark ? 0.14 : 0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: bannerColor.withOpacity(0.32)),
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => _showActivityStatusExplanationDialog(context, nextAct),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: bannerColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isMissing
                        ? Remix.alarm_warning_fill
                        : (isDone ? Remix.checkbox_circle_fill : Remix.play_fill),
                    color: Colors.white,
                    size: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMissing
                          ? '${AppHelper.translate("missing").toUpperCase()} • ${meta["label"]}'
                          : '${AppHelper.translate("up_next").toUpperCase()} • ${meta["label"]}',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: bannerColor,
                      ),
                    ),
                    Text(
                      nextAct.title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isDone ? FontWeight.w400 : FontWeight.w700,
                        color: _textMain,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: bannerColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  (isMissing
                      ? AppHelper.translate('open')
                      : AppHelper.translate('start'))
                      .toUpperCase(),
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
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
                Icon(
                  Remix.file_list_3_line,
                  size: 38,
                  color: _textSub.withOpacity(0.3),
                ),
                const SizedBox(height: 10),
                Text(
                  AppHelper.translate('no_overview_data'),
                  style: TextStyle(fontSize: 12, color: _textSub),
                ),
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
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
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
              moreStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              lessStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 22),
          ],
          if (hasObjective) ...[
            Text(
              AppHelper.translate('what_you_will_learn').toTitleCase(),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
            ),
            const SizedBox(height: 10),
            StaggeredGrid.count(
              crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
              crossAxisSpacing: 14,
              mainAxisSpacing: 10,
              children: controller.studyProgram.value!.objectives.map((objective) {
                return Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: _scaffoldBg.withOpacity(0.55),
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
                          color: _primarySoft.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(
                          Remix.focus_2_line,
                          color: _primarySoft,
                          size: 12,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          objective,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: _textMain.withOpacity(0.85),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
          ],
          if (hasSyllabus) ...[
            Text(
              AppHelper.translate('syllabus').toTitleCase(),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                onTap: () async {
                  if (kIsWeb) {
                    await FileSaver.instance.saveFile(
                      name: 'syllabus_${controller.studyProgram.value?.name}',
                      link: LinkDetails(
                        link: controller.studyProgram.value?.syllabusUrl ?? '',
                      ),
                      fileExtension: 'pdf',
                    );
                  } else {
                    await FileSaver.instance.saveAs(
                      name: 'syllabus_${controller.studyProgram.value?.name}',
                      link: LinkDetails(
                        link: controller.studyProgram.value?.syllabusUrl ?? '',
                      ),
                      fileExtension: 'pdf',
                      mimeType: MimeType.pdf,
                    );
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _primarySoft.withOpacity(0.22)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.download_cloud_2_line,
                        size: 14,
                        color: _primarySoft,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate('download_syllabus').toTitleCase(),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _primarySoft,
                        ),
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
  // 2. CURRICULUM SLIVER (DUAL 3D CARD-STACK SWIPE: CHAPTERS & ACTIVITIES!)
  // =====================================================================
  void _scrollHorizontalStripToKey({
    required ScrollController scrollCtrl,
    required GlobalKey viewportKey,
    required GlobalObjectKey itemKey,
  }) {
    if (!scrollCtrl.hasClients) return;
    final itemCtx = itemKey.currentContext;
    final viewportCtx = viewportKey.currentContext;
    if (itemCtx == null || viewportCtx == null) return;

    final itemBox = itemCtx.findRenderObject() as RenderBox?;
    final viewportBox = viewportCtx.findRenderObject() as RenderBox?;
    if (itemBox == null || viewportBox == null || !itemBox.hasSize || !viewportBox.hasSize) {
      return;
    }

    final itemOffsetInViewport = itemBox.localToGlobal(Offset.zero, ancestor: viewportBox).dx;
    final desiredOffset = scrollCtrl.offset + itemOffsetInViewport - (viewportBox.size.width / 2) + (itemBox.size.width / 2);
    final clampedOffset = desiredOffset.clamp(0.0, scrollCtrl.position.maxScrollExtent);

    if ((clampedOffset - scrollCtrl.offset).abs() > 4.0) {
      scrollCtrl.animateTo(
        clampedOffset,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _ensureChapterPillVisible(int activeIdx) {
    if (_lastScrolledChapterIdx == activeIdx) return;
    _lastScrolledChapterIdx = activeIdx;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollHorizontalStripToKey(
        scrollCtrl: _chapterStripScrollCtrl,
        viewportKey: _chapterStripViewportKey,
        itemKey: GlobalObjectKey(
          'chap_pill_${widget.studyProgramId}_$activeIdx',
        ),
      );
    });
  }

  void _ensureActivityTabVisible(String chapterId, int activeActIdx) {
    if (_lastScrolledActivityByChapter[chapterId] == activeActIdx) return;
    _lastScrolledActivityByChapter[chapterId] = activeActIdx;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollHorizontalStripToKey(
        scrollCtrl: _activityStripScrollCtrl,
        viewportKey: _activityStripViewportKey,
        itemKey: GlobalObjectKey(
          'act_tab_${widget.studyProgramId}_${chapterId}_$activeActIdx',
        ),
      );
    });
  }

  Widget _buildCurriculumSliver() {
    return Obx(() {
      if (controller.roots.isEmpty) {
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Center(
              child: Text(
                AppHelper.translate('no_curriculum_data'),
                style: TextStyle(fontSize: 12, color: _textSub),
              ),
            ),
          ),
        );
      }

      final chapters = controller.chapterNodes;
      final activeIdx = controller.currentChapterIndex.value.clamp(0, chapters.length - 1);
      final isStackMode = controller.curriculumViewMode.value == 'stack';

      // Auto-scroll active chapter pill into view when chapter changes
      _ensureChapterPillVisible(activeIdx);

      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStudentMissingNotification(),
            _buildCurriculumStatusFilterStrip(),
            const SizedBox(height: 10),

            // Top Chapter Pills + View Switcher
            Row(
              children: [
                Expanded(
                  key: _chapterStripViewportKey,
                  child: SingleChildScrollView(
                    controller: _chapterStripScrollCtrl,
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: chapters.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final chap = entry.value;
                        final isSelected = idx == activeIdx;
                        final chapActs = controller.getActivitiesForNode(chap);
                        final doneInChap = controller.getNodeCompletedCount(chap);
                        final missingInChap = controller.getNodeMissingCount(chap);
                        final isDone = chapActs.isNotEmpty && doneInChap >= chapActs.length;
                        final hasMissing = missingInChap > 0;

                        return Padding(
                          key: GlobalObjectKey(
                            'chap_pill_${widget.studyProgramId}_$idx',
                          ),
                          padding: const EdgeInsets.only(right: 6),
                          child: InkWell(
                            onTap: () {
                              setState(() => _extraBookPagePhase += 0.35);
                              controller.setChapterIndex(idx);
                            },
                            borderRadius: BorderRadius.circular(18),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? (hasMissing ? _roseSoft : (isDone ? _emeraldSoft : _primarySoft))
                                    : (hasMissing
                                    ? _roseSoft.withOpacity(_isDark ? 0.14 : 0.08)
                                    : (isDone
                                    ? _emeraldSoft.withOpacity(_isDark ? 0.14 : 0.08)
                                    : _scaffoldBg.withOpacity(0.75))),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isSelected
                                      ? (hasMissing ? _roseSoft : (isDone ? _emeraldSoft : _primarySoft))
                                      : (hasMissing
                                      ? _roseSoft.withOpacity(0.55)
                                      : (isDone
                                      ? _emeraldSoft.withOpacity(0.45)
                                      : _borderColor)),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    hasMissing
                                        ? Remix.error_warning_fill
                                        : (isDone ? Remix.checkbox_circle_fill : Remix.stack_line),
                                    size: 12,
                                    color: isSelected
                                        ? Colors.white
                                        : (hasMissing
                                        ? _roseSoft
                                        : (isDone ? _emeraldSoft : _primarySoft)),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${AppHelper.translate('chapter_bab')} ${idx + 1}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: isDone ? FontWeight.w400 : FontWeight.w700,
                                      color: isSelected ? Colors.white : _textMain,
                                    ),
                                  ),
                                  if (chapActs.isNotEmpty) ...[
                                    const SizedBox(width: 5),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? Colors.white.withOpacity(0.22)
                                            : (hasMissing
                                            ? _roseSoft.withOpacity(0.16)
                                            : (isDone
                                            ? _emeraldSoft.withOpacity(0.16)
                                            : _textSub.withOpacity(0.10))),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        hasMissing
                                            ? '$missingInChap'
                                            : '$doneInChap/${chapActs.length}',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: isDone ? FontWeight.w500 : FontWeight.w700,
                                          color: isSelected
                                              ? Colors.white
                                              : (hasMissing
                                              ? _roseSoft
                                              : (isDone ? _emeraldSoft : _textSub)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    color: _scaffoldBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildMiniViewBtn(
                        icon: Remix.stack_line,
                        tooltip: AppHelper.translate('card_stack_mode'),
                        isActive: isStackMode,
                        onTap: () => controller.curriculumViewMode.value = 'stack',
                      ),
                      _buildMiniViewBtn(
                        icon: Remix.node_tree,
                        tooltip: AppHelper.translate('tree_view'),
                        isActive: !isStackMode,
                        onTap: () => controller.curriculumViewMode.value = 'tree',
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            if (isStackMode)
              _buildChapterCardStackSwiper(chapters, activeIdx)
            else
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
                    canEdit: controller.isOwner,
                    onEditTap: _openEditEntity,
                    activityConfigHelper: _getActivityTypeConfig,
                    statusLogicHelper: _getActivityStatus,
                    statusVisualHelper: _getStatusVisuals,
                    onActivityTap: _launchActivity,
                    onStatusTap: (node) => _showAdminInsights(context, node),
                    onStatusInfoTap: (node) => _showActivityStatusExplanationDialog(context, node),
                    ancestorIsLast: const [],
                    isLast: isLastRoot,
                  );
                },
              ),
            const SizedBox(height: 40),
          ],
        ),
      );
    });
  }

  Widget _buildCurriculumStatusFilterStrip() {
    return Obx(() {
      final isStudent = controller.user.value?.role == 'student';
      final activeFilter = controller.activityStatusFilter.value;
      final total = controller.totalActivities;
      final completed = controller.completedActivitiesCount;
      final missing = controller.missingActivitiesCount;
      final todo = controller.todoActivitiesCount;

      if (total == 0) return const SizedBox.shrink();

      Widget buildFilterChip({
        required String keyId,
        required String label,
        required int count,
        required IconData icon,
        required Color color,
      }) {
        final bool isSelected = activeFilter == keyId;
        return Padding(
          padding: const EdgeInsets.only(right: 6),
          child: InkWell(
            onTap: () => controller.setActivityStatusFilter(
              isSelected && keyId != 'all' ? 'all' : keyId,
            ),
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5.5),
              decoration: BoxDecoration(
                color: isSelected
                    ? color.withOpacity(_isDark ? 0.22 : 0.12)
                    : _scaffoldBg.withOpacity(0.65),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected ? color : _borderColor,
                  width: isSelected ? 1.2 : 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 12,
                    color: isSelected ? color : color.withOpacity(0.85),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? color : _textMain,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? color.withOpacity(0.20)
                          : color.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            buildFilterChip(
              keyId: 'all',
              label: AppHelper.translate('status_all'),
              count: total,
              icon: Remix.apps_2_line,
              color: _primarySoft,
            ),
            buildFilterChip(
              keyId: 'completed',
              label: isStudent
                  ? AppHelper.translate('completed')
                  : AppHelper.translate('class_finished'),
              count: completed,
              icon: Remix.checkbox_circle_fill,
              color: _emeraldSoft,
            ),
            if (isStudent)
              buildFilterChip(
                keyId: 'missing',
                label: AppHelper.translate('missing'),
                count: missing,
                icon: Remix.error_warning_fill,
                color: _roseSoft,
              ),
            buildFilterChip(
              keyId: 'todo',
              label: AppHelper.translate('ready_to_learn'),
              count: todo,
              icon: Remix.play_circle_line,
              color: const Color(0xFF0EA5E9),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildMiniViewBtn({
    required IconData icon,
    required String tooltip,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.all(5.5),
          decoration: BoxDecoration(
            color: isActive ? _primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 13.5,
            color: isActive ? Colors.white : _textSub,
          ),
        ),
      ),
    );
  }

  // =====================================================================
  // 3D TIERED & ROTATED CHAPTER CARD-STACK SWIPER (ZERO MOBILE OVERFLOW)
  // =====================================================================
  Widget _buildChapterCardStackSwiper(
      List<CurriculumEntity> chapters,
      int activeIdx,
      ) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final total = chapters.length;
    final dragProgress = (_chapterDragOffset.abs() / 220.0).clamp(0.0, 1.0);
    final dragRatio = (_chapterDragOffset / 240.0).clamp(-1.0, 1.0);

    final int nextChapIdx = total > 1 ? (activeIdx + 1) % total : activeIdx;
    final int thirdChapIdx = total > 2 ? (activeIdx + 2) % total : nextChapIdx;
    final CurriculumEntity nextChapter = chapters[nextChapIdx];
    final CurriculumEntity thirdChapter = chapters[thirdChapIdx];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Overflow-Proof Chapter Stack Controls & Activity View Toggle
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: total > 1
                          ? () {
                        setState(() => _extraBookPagePhase += 0.35);
                        controller.prevChapter();
                      }
                          : null,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5.5,
                        ),
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: total > 1 ? _primarySoft.withOpacity(0.3) : _borderColor,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              EvaIcons.arrowIosBack,
                              size: 12,
                              color: total > 1 ? _primarySoft : _textSub,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              AppHelper.translate('prev_chapter'),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: total > 1 ? _primarySoft : _textSub,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _primarySoft.withOpacity(0.25)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Remix.stack_line, size: 11, color: _primarySoft),
                          const SizedBox(width: 4),
                          Text(
                            '${activeIdx + 1}/$total',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _primarySoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: total > 1
                          ? () {
                        setState(() => _extraBookPagePhase += 0.35);
                        controller.nextChapter();
                      }
                          : null,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5.5,
                        ),
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: total > 1 ? _primarySoft.withOpacity(0.3) : _borderColor,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AppHelper.translate('next_chapter'),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: total > 1 ? _primarySoft : _textSub,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              EvaIcons.arrowIosForward,
                              size: 12,
                              color: total > 1 ? _primarySoft : _textSub,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Toggle between Futuristic Activity Card-Stack vs Animated List
            Obx(() {
              final isActCards = controller.activityDisplayMode.value == 'cards';
              return InkWell(
                onTap: () {
                  controller.activityDisplayMode.value = isActCards ? 'list' : 'cards';
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5.5,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        _primarySoft.withOpacity(0.16),
                        const Color(0xFF06B6D4).withOpacity(0.12),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _primarySoft.withOpacity(0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isActCards ? Remix.list_check_2 : Remix.stack_line,
                        size: 12.5,
                        color: _primarySoft,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isActCards ? AppHelper.translate('list_view') : AppHelper.translate('swipe_cards'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _primarySoft,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),

        const SizedBox(height: 18),

        // 3D TIERED & FANNED/ROTATED CHAPTER CARD STACK
        SizedBox(
          height: isDesktop ? 595 : 615,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // ── TIER 2 (Backmost Card Layer — Fanned Clockwise Rotation +0.036 rad) ──
              Positioned(
                top: 2,
                left: 22 - (8 * dragProgress),
                right: 16 - (6 * dragProgress),
                bottom: 0,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: 0.036 * (1.0 - (0.5 * dragProgress)),
                    alignment: Alignment.center,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _isDark ? const Color(0xFF111622).withOpacity(0.88) : _cardBg.withOpacity(0.80),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: _primarySoft.withOpacity(_isDark ? 0.28 : 0.22),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _primarySoft.withOpacity(_isDark ? 0.10 : 0.06),
                            blurRadius: 16,
                            offset: const Offset(4, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            height: 12,
                            alignment: Alignment.center,
                            child: Container(
                              width: 48,
                              height: 3,
                              decoration: BoxDecoration(
                                color: _primarySoft.withOpacity(0.28),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          Container(
                            height: 22,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Remix.stack_line,
                                  size: 10,
                                  color: _textSub.withOpacity(0.65),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    total > 2 ? '${AppHelper.translate("chapter_bab").toUpperCase()} ${thirdChapIdx + 1}: ${thirdChapter.title}' : AppHelper.translate('chapter_stack').toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.6,
                                      color: _textSub.withOpacity(0.7),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── TIER 1 (Middle Card Layer — Fanned Counter-Clockwise Rotation -0.024 rad) ──
              Positioned(
                top: 12 - (12 * dragProgress),
                left: 10 - (10 * dragProgress),
                right: 14 - (14 * dragProgress),
                bottom: 22 + (22 * dragProgress),
                child: GestureDetector(
                  onTap: total > 1
                      ? () {
                    setState(() => _extraBookPagePhase += 0.35);
                    controller.nextChapter();
                  }
                      : null,
                  child: Transform.rotate(
                    angle: -0.024 * (1.0 - dragProgress),
                    alignment: Alignment.center,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _isDark ? const Color(0xFF151B29).withOpacity(0.96) : _cardBg.withOpacity(0.94),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: _primarySoft.withOpacity(_isDark ? 0.40 : 0.30),
                          width: 1.3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(_isDark ? 0.30 : 0.08),
                            blurRadius: 18,
                            offset: const Offset(-3, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            height: 12,
                            alignment: Alignment.center,
                            child: Container(
                              width: 72,
                              height: 3.5,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    _primarySoft.withOpacity(0.2),
                                    _primarySoft.withOpacity(0.55),
                                    _primarySoft.withOpacity(0.2),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          Container(
                            height: 24,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _primarySoft.withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    total > 1 ? '${AppHelper.translate("next_chapter").toUpperCase()} • ${nextChapIdx + 1}/$total' : '${AppHelper.translate("chapter_bab").toUpperCase()} 1/1',
                                    style: TextStyle(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700,
                                      color: _primarySoft,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    nextChapter.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: _textMain.withOpacity(0.8),
                                    ),
                                  ),
                                ),
                                if (total > 1)
                                  Icon(
                                    Remix.arrow_right_s_line,
                                    size: 13,
                                    color: _primarySoft,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── TIER 0 (Front Active Chapter Card with 3D Drag & Flip) ─────
              Positioned(
                top: 24,
                left: 0,
                right: 0,
                bottom: 46,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _chapterDragOffset += details.delta.dx;
                    });
                  },
                  onHorizontalDragEnd: (details) {
                    final vx = details.primaryVelocity ?? 0.0;
                    if (_chapterDragOffset < -70 || vx < -500) {
                      setState(() => _extraBookPagePhase += 0.35);
                      controller.nextChapter();
                    } else if (_chapterDragOffset > 70 || vx > 500) {
                      setState(() => _extraBookPagePhase += 0.35);
                      controller.prevChapter();
                    }
                    setState(() {
                      _chapterDragOffset = 0.0;
                    });
                  },
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey('front_chap_${chapters[activeIdx].id}'),
                    tween: Tween<double>(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutBack,
                    builder: (context, animVal, child) {
                      final entryScale = 0.94 + (0.06 * animVal);
                      final entryRotZ = (1.0 - animVal) * 0.035;
                      return Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0012)
                          ..translate(_chapterDragOffset, 0.0)
                          ..scale(entryScale)
                          ..rotateZ(entryRotZ + (dragRatio * 0.06))
                          ..rotateY(-dragRatio * 0.12),
                        child: child,
                      );
                    },
                    child: _buildChapterDeckCard(
                      chapters[activeIdx],
                      activeIdx,
                      isDesktop,
                      isFront: true,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChapterDeckCard(
      CurriculumEntity chapter,
      int chapterIdx,
      bool isDesktop, {
        required bool isFront,
      }) {
    return Obx(() {
      final chapProg = controller.getChapterProgress(chapter);
      final allChapActs = controller.getActivitiesForNode(chapter);
      final doneInChap = controller.getNodeCompletedCount(chapter);
      final missingInChap = controller.getNodeMissingCount(chapter);
      final activeStatusFilter = controller.activityStatusFilter.value;

      final units = chapter.children.where((c) => c.type == CurriculumEntityType.learningUnit).toList();
      final directActs = chapter.children.where((c) => c.type == CurriculumEntityType.activity).toList();

      final selectedUnitTab = controller.getSelectedUnitIndex(chapter.id);

      List<CurriculumEntity> rawActivities = [];
      if (units.isEmpty) {
        rawActivities = directActs;
      } else if (selectedUnitTab == 0 || selectedUnitTab > units.length) {
        rawActivities = allChapActs;
      } else {
        final chosenUnit = units[selectedUnitTab - 1];
        rawActivities = chosenUnit.children.where((c) => c.type == CurriculumEntityType.activity).toList();
      }

      final List<CurriculumEntity> displayedActivities = activeStatusFilter == 'all'
          ? rawActivities
          : rawActivities
          .where((a) => controller.matchesStatusFilter(a, activeStatusFilter))
          .toList();

      final isActivityCardStack = controller.activityDisplayMode.value == 'cards';

      return Container(
        padding: EdgeInsets.all(isDesktop ? 18 : 14),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF181F30) : _cardBg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isFront ? _primarySoft.withOpacity(_isDark ? 0.5 : 0.35) : _borderColor,
            width: isFront ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(_isDark ? 0.35 : 0.08),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
            if (isFront)
              BoxShadow(
                color: _primarySoft.withOpacity(_isDark ? 0.14 : 0.08),
                blurRadius: 28,
                spreadRadius: 1,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: _primarySoft.withOpacity(0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        _primarySoft,
                        const Color(0xFF6366F1),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: [
                      BoxShadow(
                        color: _primarySoft.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Remix.stack_fill,
                        size: 11,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${AppHelper.translate('chapter_bab').toUpperCase()} ${chapterIdx + 1}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chapter.title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: _textMain,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if ((chapter.briefDescription ?? '').isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          chapter.briefDescription!,
                          style: TextStyle(fontSize: 11, color: _textSub),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                if (controller.isOwner && chapter.id != '__general_chapter__') ...[
                  const SizedBox(width: 6),
                  Tooltip(
                    message: AppHelper.translate('edit'),
                    child: InkWell(
                      onTap: () => _openEditEntity(chapter),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(5.5),
                        decoration: BoxDecoration(
                          color: _primarySoft.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _primarySoft.withOpacity(0.28),
                          ),
                        ),
                        child: Icon(
                          Remix.edit_2_line,
                          size: 13,
                          color: _primarySoft,
                        ),
                      ),
                    ),
                  ),
                ],
                if (missingInChap > 0) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () {
                      final firstMissing = allChapActs.firstWhereOrNull(
                            (a) => _isActivityMissingForCurrentUser(a),
                      );
                      if (firstMissing != null) {
                        _showActivityStatusExplanationDialog(context, firstMissing);
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isDesktop ? 7.5 : 6,
                        vertical: isDesktop ? 4 : 5,
                      ),
                      decoration: BoxDecoration(
                        color: _roseSoft.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _roseSoft.withOpacity(0.45)),
                      ),
                      child: isDesktop
                          ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Remix.error_warning_fill,
                            size: 11,
                            color: _roseSoft,
                          ),
                          const SizedBox(width: 3.5),
                          Text(
                            '$missingInChap ${AppHelper.translate("missing")}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _roseSoft,
                            ),
                          ),
                        ],
                      )
                          : Icon(
                        Remix.error_warning_fill,
                        size: 13,
                        color: _roseSoft,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (chapProg >= 1.0 && allChapActs.isNotEmpty ? _emeraldSoft : _primarySoft).withOpacity(0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (chapProg >= 1.0 && allChapActs.isNotEmpty ? _emeraldSoft : _primarySoft).withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (chapProg >= 1.0 && allChapActs.isNotEmpty) ...[
                        Icon(
                          Remix.checkbox_circle_fill,
                          size: 11,
                          color: _emeraldSoft,
                        ),
                        const SizedBox(width: 3.5),
                      ],
                      Text(
                        '${(chapProg * 100).toInt()}%',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: chapProg >= 1.0 && allChapActs.isNotEmpty ? FontWeight.w500 : FontWeight.w700,
                          color: chapProg >= 1.0 && allChapActs.isNotEmpty ? _emeraldSoft : _primarySoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: chapProg,
                minHeight: 4.5,
                backgroundColor: _borderColor,
                valueColor: AlwaysStoppedAnimation<Color>(
                  missingInChap > 0
                      ? _roseSoft
                      : (chapProg >= 1.0 ? _emeraldSoft : _primarySoft),
                ),
              ),
            ),

            // Unit Filter Strip inside Chapter
            if (units.isNotEmpty) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildUnitSwapChip(
                      label: AppHelper.translate('all_units'),
                      isSelected: selectedUnitTab == 0,
                      doneCount: doneInChap,
                      totalCount: allChapActs.length,
                      missingCount: missingInChap,
                      onTap: () => controller.setSelectedUnitIndex(chapter.id, 0),
                    ),
                    ...units.asMap().entries.map((uEntry) {
                      final uIdx = uEntry.key + 1;
                      final uNode = uEntry.value;
                      final uActs = controller.getActivitiesForNode(uNode);
                      final uDone = controller.getNodeCompletedCount(uNode);
                      final uMissing = controller.getNodeMissingCount(uNode);
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: _buildUnitSwapChip(
                          label: uNode.title,
                          isSelected: selectedUnitTab == uIdx,
                          doneCount: uDone,
                          totalCount: uActs.length,
                          missingCount: uMissing,
                          onTap: () => controller.setSelectedUnitIndex(chapter.id, uIdx),
                          onEdit: controller.isOwner ? () => _openEditEntity(uNode) : null,
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Activities Area: Either 3D Tiered & Rotated Activity Card-Stack OR Animated List
            Expanded(
              child: displayedActivities.isEmpty
                  ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      activeStatusFilter == 'missing'
                          ? Remix.checkbox_circle_line
                          : Remix.file_list_3_line,
                      size: 28,
                      color: activeStatusFilter == 'missing'
                          ? _emeraldSoft
                          : _textSub.withOpacity(0.45),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppHelper.translate('no_activities_available'),
                      style: TextStyle(fontSize: 12, color: _textSub),
                    ),
                    if (activeStatusFilter != 'all') ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () => controller.setActivityStatusFilter('all'),
                        icon: const Icon(Remix.refresh_line, size: 13),
                        label: Text(
                          AppHelper.translate('status_all'),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ],
                ),
              )
                  : isActivityCardStack
                  ? _buildInnerActivityCardStackSwiper(
                chapter.id,
                displayedActivities,
              )
                  : ListView.separated(
                physics: const BouncingScrollPhysics(),
                itemCount: displayedActivities.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, actIdx) {
                  final actNode = displayedActivities[actIdx];
                  return TweenAnimationBuilder<double>(
                    key: ValueKey('anim_row_${actNode.id}'),
                    tween: Tween<double>(begin: 0.0, end: 1.0),
                    duration: Duration(
                      milliseconds: 240 + (math.min(actIdx, 6) * 55),
                    ),
                    curve: Curves.easeOutCubic,
                    builder: (context, val, child) {
                      return Opacity(
                        opacity: val,
                        child: Transform.translate(
                          offset: Offset(18 * (1.0 - val), 0),
                          child: child,
                        ),
                      );
                    },
                    child: _buildStudentFriendlyActivityRow(
                      actNode,
                      index: actIdx + 1,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    });
  }

  // =====================================================================
  // INNER 3D TIERED & ROTATED ACTIVITY CARD-STACK + AUTO-SCROLLING TAB STRIP
  // =====================================================================
  Widget _buildInnerActivityCardStackSwiper(
      String chapterId,
      List<CurriculumEntity> activities,
      ) {
    final total = activities.length;
    final activeActIdx = controller.getActiveActivityIndex(chapterId, total);
    final actDragProgress = (_activityDragOffset.abs() / 180.0).clamp(0.0, 1.0);
    final actDragRatio = (_activityDragOffset / 200.0).clamp(-1.0, 1.0);

    // Ensure the active activity tab (e.g. Activity #7, #10, etc.) is automatically scrolled into view!
    _ensureActivityTabVisible(chapterId, activeActIdx);

    final int nextActIdx = total > 1 ? (activeActIdx + 1) % total : activeActIdx;
    final int thirdActIdx = total > 2 ? (activeActIdx + 2) % total : nextActIdx;

    final CurriculumEntity currentAct = activities[activeActIdx];
    final CurriculumEntity nextAct = activities[nextActIdx];
    final CurriculumEntity thirdAct = activities[thirdActIdx];

    final currentMeta = _getActivityTypeConfig(currentAct.data.type);
    final nextMeta = _getActivityTypeConfig(nextAct.data.type);
    final thirdMeta = _getActivityTypeConfig(thirdAct.data.type);

    final Color currentColor = currentMeta['color'] as Color;
    final Color nextColor = nextMeta['color'] as Color;
    final Color thirdColor = thirdMeta['color'] as Color;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Horizontal-Only Auto-Scrolling Quick-Orbit Activity Tab Strip
        SizedBox(
          height: 34,
          child: Row(
            children: [
              Expanded(
                key: _activityStripViewportKey,
                child: SingleChildScrollView(
                  controller: _activityStripScrollCtrl,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: List.generate(total, (idx) {
                      final item = activities[idx];
                      final isCurrent = idx == activeActIdx;
                      final m = _getActivityTypeConfig(item.data.type);
                      final isDone = _isActivityCompletedForCurrentUser(item);
                      final isMissing = _isActivityMissingForCurrentUser(item);
                      final isLocked = controller.isActivityLocked(item) && controller.user.value?.role == 'student';
                      final Color c = isDone
                          ? _emeraldSoft
                          : (isMissing
                          ? _roseSoft
                          : (isLocked ? Colors.grey : (m['color'] as Color)));

                      return Padding(
                        key: GlobalObjectKey(
                          'act_tab_${widget.studyProgramId}_${chapterId}_$idx',
                        ),
                        padding: EdgeInsets.only(right: idx < total - 1 ? 6 : 0),
                        child: GestureDetector(
                          onTap: () => controller.setActiveActivityIndex(
                            chapterId,
                            idx,
                            total,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            padding: EdgeInsets.symmetric(
                              horizontal: isCurrent ? 11 : 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: isCurrent
                                  ? c.withOpacity(_isDark ? 0.24 : 0.15)
                                  : (isMissing
                                  ? _roseSoft.withOpacity(_isDark ? 0.14 : 0.08)
                                  : (isDone
                                  ? _emeraldSoft.withOpacity(_isDark ? 0.14 : 0.08)
                                  : _scaffoldBg)),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isCurrent
                                    ? c.withOpacity(0.75)
                                    : (isMissing
                                    ? _roseSoft.withOpacity(0.55)
                                    : (isDone
                                    ? _emeraldSoft.withOpacity(0.45)
                                    : _borderColor)),
                                width: isCurrent || isMissing ? 1.3 : 1.0,
                              ),
                              boxShadow: isCurrent
                                  ? [
                                BoxShadow(
                                  color: c.withOpacity(0.22),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                                  : [],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isDone)
                                  Icon(
                                    Remix.checkbox_circle_fill,
                                    size: 12,
                                    color: _emeraldSoft,
                                  )
                                else if (isMissing)
                                  Icon(
                                    Remix.error_warning_fill,
                                    size: 12,
                                    color: _roseSoft,
                                  )
                                else if (isLocked)
                                    const Icon(
                                      Remix.lock_2_fill,
                                      size: 11,
                                      color: Colors.grey,
                                    )
                                  else
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: isCurrent ? c : _textSub.withOpacity(0.4),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                const SizedBox(width: 5),
                                Text(
                                  (idx + 1).toString().padLeft(2, '0'),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: isDone ? FontWeight.w400 : FontWeight.w700,
                                    color: isCurrent || isDone || isMissing ? c : _textSub,
                                  ),
                                ),
                                if (isCurrent) ...[
                                  const SizedBox(width: 5),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 105),
                                    child: Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: isDone ? FontWeight.w400 : FontWeight.w700,
                                        color: _textMain,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              if (total > 1) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => controller.setActiveActivityIndex(
                    chapterId,
                    activeActIdx - 1,
                    total,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Icon(
                      EvaIcons.arrowIosBack,
                      size: 13,
                      color: currentColor,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: () => controller.setActiveActivityIndex(
                    chapterId,
                    activeActIdx + 1,
                    total,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _scaffoldBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Icon(
                      EvaIcons.arrowIosForward,
                      size: 13,
                      color: currentColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 12),

        // 2. 3-TIERED & FANNED/ROTATED 3D ACTIVITY CARD DECK
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // ── ACTIVITY TIER 2 (Backmost Card — Fanned Counter-Clockwise -0.042 rad) ──
              Positioned(
                top: 22 - (6 * actDragProgress),
                left: 16 - (6 * actDragProgress),
                right: 22 - (8 * actDragProgress),
                bottom: 0,
                child: IgnorePointer(
                  child: Transform.rotate(
                    angle: -0.042 * (1.0 - (0.5 * actDragProgress)),
                    alignment: Alignment.center,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _isDark ? const Color(0xFF131926).withOpacity(0.92) : _scaffoldBg.withOpacity(0.82),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: thirdColor.withOpacity(_isDark ? 0.32 : 0.25),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: thirdColor.withOpacity(0.08),
                            blurRadius: 12,
                            offset: const Offset(-4, 6),
                          ),
                        ],
                      ),
                      alignment: Alignment.bottomCenter,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 36,
                            height: 3,
                            decoration: BoxDecoration(
                              color: thirdColor.withOpacity(0.38),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── ACTIVITY TIER 1 (Middle Card — Fanned Clockwise +0.026 rad + Live Peek!) ──
              Positioned(
                top: 11 - (11 * actDragProgress),
                left: 12 - (12 * actDragProgress),
                right: 8 - (8 * actDragProgress),
                bottom: 16 + (22 * actDragProgress),
                child: GestureDetector(
                  onTap: total > 1
                      ? () => controller.setActiveActivityIndex(
                    chapterId,
                    activeActIdx + 1,
                    total,
                  )
                      : null,
                  child: Transform.rotate(
                    angle: 0.026 * (1.0 - actDragProgress),
                    alignment: Alignment.center,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _isDark ? const Color(0xFF182032).withOpacity(0.96) : _cardBg.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: nextColor.withOpacity(_isDark ? 0.45 : 0.34),
                          width: 1.3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(_isDark ? 0.28 : 0.07),
                            blurRadius: 14,
                            offset: const Offset(3, 5),
                          ),
                        ],
                      ),
                      alignment: Alignment.bottomCenter,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: nextColor.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              total > 1 ? '${AppHelper.translate("up_next").toUpperCase()} #${nextActIdx + 1}' : '${AppHelper.translate("activity").toUpperCase()} #1',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                color: nextColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              nextAct.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: _textMain.withOpacity(0.8),
                              ),
                            ),
                          ),
                          if (total > 1)
                            Icon(
                              Remix.skip_forward_mini_fill,
                              size: 13,
                              color: nextColor,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // ── ACTIVITY TIER 0 (Front Active Futuristic Hero Card) ────────
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                bottom: 38,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _activityDragOffset += details.delta.dx;
                    });
                  },
                  onHorizontalDragEnd: (details) {
                    final vx = details.primaryVelocity ?? 0.0;
                    if (_activityDragOffset < -55 || vx < -400) {
                      controller.setActiveActivityIndex(
                        chapterId,
                        activeActIdx + 1,
                        total,
                      );
                    } else if (_activityDragOffset > 55 || vx > 400) {
                      controller.setActiveActivityIndex(
                        chapterId,
                        activeActIdx - 1,
                        total,
                      );
                    }
                    setState(() {
                      _activityDragOffset = 0.0;
                    });
                  },
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey('futuristic_act_${currentAct.id}'),
                    tween: Tween<double>(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 480),
                    curve: Curves.easeOutBack,
                    builder: (context, animVal, child) {
                      final flipAngle = (1.0 - animVal) * 0.26;
                      final rotZ = (1.0 - animVal) * -0.04;
                      final scaleVal = 0.92 + (0.08 * animVal);
                      return Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0014)
                          ..translate(_activityDragOffset, 0.0)
                          ..scale(scaleVal)
                          ..rotateY(flipAngle + (-actDragRatio * 0.14))
                          ..rotateZ(rotZ + (actDragRatio * 0.05)),
                        child: Stack(
                          children: [
                            Positioned.fill(child: child!),
                            if (animVal < 0.98)
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(18),
                                    child: FractionalTranslation(
                                      translation: Offset(
                                        (animVal * 2.4) - 1.2,
                                        0,
                                      ),
                                      child: Container(
                                        width: 90,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              Colors.white.withOpacity(0.0),
                                              currentColor.withOpacity(
                                                0.22 * (1.0 - animVal),
                                              ),
                                              Colors.white.withOpacity(
                                                0.18 * (1.0 - animVal),
                                              ),
                                              Colors.white.withOpacity(0.0),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                    child: _buildSwipeableActivityHeroCard(
                      currentAct,
                      activeActIdx + 1,
                      total,
                      chapterId: chapterId,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSwipeableActivityHeroCard(
      CurriculumEntity actNode,
      int itemNumber,
      int totalCount, {
        String? chapterId,
      }) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final status = _getActivityStatus(actNode);
    final meta = _getActivityTypeConfig(actNode.data.type);
    final unitTitle = controller.getUnitTitleForActivity(actNode);

    final isStudent = controller.user.value?.role == 'student';
    final isLearned = _isActivityCompletedForCurrentUser(actNode);
    final isMissing = _isActivityMissingForCurrentUser(actNode);
    final isLockedForStudent = status == ActivityStatusUI.locked && isStudent;

    final Color accentColor = meta['color'] as Color;
    final Color statusThemeColor = isLearned
        ? _emeraldSoft
        : (isMissing
        ? _roseSoft
        : (isLockedForStudent ? Colors.grey : accentColor));

    final Activity? rawAct = actNode.data is Activity ? actNode.data as Activity : null;

    final List<Map<String, dynamic>> telemetryChips = [];
    if (rawAct != null) {
      if (rawAct.type == ActivityType.quiz) {
        if ((rawAct.quizDuration ?? 0) > 0) {
          telemetryChips.add({
            'icon': Remix.timer_line,
            'text': '${rawAct.quizDuration} ${AppHelper.translate("min_short")}',
          });
        }
        if ((rawAct.quizNumberOfQuestion ?? 0) > 0) {
          telemetryChips.add({
            'icon': Remix.questionnaire_line,
            'text': '${rawAct.quizNumberOfQuestion} ${AppHelper.translate("questions_short")}',
          });
        }
        if ((rawAct.quizPassingGrade ?? 0) > 0) {
          telemetryChips.add({
            'icon': Remix.award_line,
            'text': '${AppHelper.translate("passing_grade_short")} ${rawAct.quizPassingGrade}%',
          });
        }
      } else if (rawAct.type == ActivityType.slideDeck) {
        final slideCount = rawAct.aiSlides?.length ?? 0;
        if (slideCount > 0) {
          telemetryChips.add({
            'icon': Remix.slideshow_line,
            'text': '$slideCount ${AppHelper.translate("slides")}',
          });
        }
      } else if (rawAct.type == ActivityType.lessonPlan) {
        final stepCount = rawAct.lessonPlanProcedure?.length ?? 0;
        if (stepCount > 0) {
          telemetryChips.add({
            'icon': Remix.stack_line,
            'text': '$stepCount ${AppHelper.translate("step_label")}',
          });
        }
      }
    }
    if (unitTitle != null && unitTitle.isNotEmpty) {
      telemetryChips.add({
        'icon': Remix.folder_3_line,
        'text': unitTitle,
      });
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _isDark
              ? [
            const Color(0xFF1E2638),
            Color.alphaBlend(
              statusThemeColor.withOpacity(0.12),
              const Color(0xFF151C2C),
            ),
          ]
              : [
            Colors.white,
            Color.alphaBlend(
              statusThemeColor.withOpacity(0.06),
              _scaffoldBg,
            ),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: statusThemeColor.withOpacity(_isDark ? 0.55 : 0.42),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: statusThemeColor.withOpacity(_isDark ? 0.18 : 0.10),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _CyberDeckGridPainter(
                    accentColor: statusThemeColor,
                    isDark: _isDark,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 46,
                        height: 46,
                        child: AnimatedBuilder(
                          animation: _orbitController,
                          builder: (context, child) {
                            return CustomPaint(
                              painter: _FuturisticActivityRingPainter(
                                progress: _orbitController.value,
                                color: statusThemeColor,
                              ),
                              child: child,
                            );
                          },
                          child: Center(
                            child: Container(
                              width: 34,
                              height: 34,
                              padding: const EdgeInsets.all(7.5),
                              decoration: BoxDecoration(
                                color: accentColor.withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: SvgPicture.asset(
                                'assets/images/vector/${meta['icon']}',
                                colorFilter: ColorFilter.mode(
                                  accentColor,
                                  BlendMode.srcIn,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accentColor.withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: accentColor.withOpacity(0.35),
                                    ),
                                  ),
                                  child: Text(
                                    '${AppHelper.translate("act").toUpperCase()} ${itemNumber.toString().padLeft(2, "0")} // ${totalCount.toString().padLeft(2, "0")}',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: isLearned ? FontWeight.w500 : FontWeight.w700,
                                      letterSpacing: 0.7,
                                      color: accentColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    '${meta['label']}'.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: isLearned ? FontWeight.w500 : FontWeight.w700,
                                      letterSpacing: 0.5,
                                      color: _textSub,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Clickable Status Icon (Icon-only on mobile, opens explanation dialog on tap!)
                      _buildClickableStatusBadge(
                        actNode,
                        isDesktop: isDesktop,
                        iconSize: 15,
                      ),
                      if (controller.isOwner) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message: AppHelper.translate('edit'),
                          child: InkWell(
                            onTap: () => _openEditEntity(actNode),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: _cardBg.withOpacity(0.9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: _borderColor),
                              ),
                              child: Icon(
                                Remix.edit_2_line,
                                size: 14.5,
                                color: _primarySoft,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (!isStudent && !controller.isPreviewMode) ...[
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => _showAdminInsights(context, actNode),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: _cardBg.withOpacity(0.9),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Icon(
                              Remix.equalizer_line,
                              size: 15,
                              color: accentColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Completed activities use regular weight (w400), uncompleted activities use bold (w700)
                  Text(
                    actNode.title,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: isLearned ? FontWeight.w400 : FontWeight.w700,
                      color: isLearned ? _textMain.withOpacity(0.78) : _textMain,
                      height: 1.22,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  Expanded(
                    child: Text(
                      (actNode.briefDescription ?? '').isNotEmpty
                          ? actNode.briefDescription!
                          : AppHelper.translate('no_description_provided'),
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.4,
                        color: _textSub,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (telemetryChips.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: telemetryChips.map((chip) {
                          return Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: _cardBg.withOpacity(0.85),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  chip['icon'] as IconData,
                                  size: 11,
                                  color: accentColor,
                                ),
                                const SizedBox(width: 4),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 130),
                                  child: Text(
                                    '${chip['text']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: isLearned ? FontWeight.w400 : FontWeight.w600,
                                      color: _textMain,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 38,
                          child: ElevatedButton.icon(
                            onPressed: () => _launchActivity(actNode),
                            icon: Icon(
                              isLockedForStudent
                                  ? Remix.lock_line
                                  : (isLearned
                                  ? Remix.eye_line
                                  : (isMissing
                                  ? Remix.alarm_warning_fill
                                  : Remix.flashlight_fill)),
                              size: 15,
                              color: Colors.white,
                            ),
                            label: Text(
                              isLockedForStudent
                                  ? AppHelper.translate('locked').toUpperCase()
                                  : (isLearned
                                  ? AppHelper.translate('review').toUpperCase()
                                  : AppHelper.translate('open_full_activity').toUpperCase()),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isLearned ? FontWeight.w500 : FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.6,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: statusThemeColor,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (totalCount > 1 && chapterId != null) ...[
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => controller.setActiveActivityIndex(
                            chapterId,
                            itemNumber,
                            totalCount,
                          ),
                          borderRadius: BorderRadius.circular(11),
                          child: Container(
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 11),
                            decoration: BoxDecoration(
                              color: statusThemeColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: statusThemeColor.withOpacity(0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Remix.stack_line,
                                  size: 13,
                                  color: statusThemeColor,
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Remix.arrow_right_s_line,
                                  size: 15,
                                  color: statusThemeColor,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnitSwapChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    int doneCount = 0,
    int totalCount = 0,
    int missingCount = 0,
    VoidCallback? onEdit,
  }) {
    final bool isAllDone = totalCount > 0 && doneCount >= totalCount;
    final bool hasMissing = missingCount > 0;
    final Color chipColor = hasMissing
        ? _roseSoft
        : (isAllDone ? _emeraldSoft : _primarySoft);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? chipColor
              : (hasMissing
              ? _roseSoft.withOpacity(_isDark ? 0.14 : 0.08)
              : _cardBg.withOpacity(0.85)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? chipColor
                : (hasMissing
                ? _roseSoft.withOpacity(0.45)
                : (isAllDone ? _emeraldSoft.withOpacity(0.4) : _borderColor)),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasMissing || isAllDone) ...[
              Icon(
                hasMissing ? Remix.error_warning_fill : Remix.checkbox_circle_fill,
                size: 11.5,
                color: isSelected ? Colors.white : chipColor,
              ),
              const SizedBox(width: 4),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 135),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: isAllDone
                      ? FontWeight.w400
                      : (isSelected ? FontWeight.w700 : FontWeight.w600),
                  color: isSelected ? Colors.white : _textMain,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (totalCount > 0) ...[
              const SizedBox(width: 5),
              Text(
                hasMissing ? '$missingCount' : '$doneCount/$totalCount',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: isAllDone ? FontWeight.w400 : FontWeight.w700,
                  color: isSelected ? Colors.white.withOpacity(0.92) : chipColor,
                ),
              ),
            ],
            if (onEdit != null) ...[
              const SizedBox(width: 5),
              GestureDetector(
                onTap: onEdit,
                child: Icon(
                  Remix.edit_2_line,
                  size: 11.5,
                  color: isSelected ? Colors.white : _primarySoft,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStudentFriendlyActivityRow(
      CurriculumEntity actNode, {
        int? index,
      }) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final status = _getActivityStatus(actNode);
    final meta = _getActivityTypeConfig(actNode.data.type);

    final isStudent = controller.user.value?.role == 'student';
    final isLearned = _isActivityCompletedForCurrentUser(actNode);
    final isMissing = _isActivityMissingForCurrentUser(actNode);
    final isLockedForStudent = status == ActivityStatusUI.locked && isStudent;

    final Color accentColor = meta['color'] as Color;
    final Color statusColor = isLearned
        ? _emeraldSoft
        : (isMissing
        ? _roseSoft
        : (isLockedForStudent ? Colors.grey : accentColor));

    return InkWell(
      onTap: () => _launchActivity(actNode),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isMissing
              ? (_isDark ? const Color(0xFF3B1E22) : const Color(0xFFFFF1F2))
              : (isLearned
              ? (_isDark ? const Color(0xFF0F2922) : const Color(0xFFF0FDF4))
              : _cardBg),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isLearned
                ? _emeraldSoft.withOpacity(0.40)
                : (isMissing
                ? _roseSoft.withOpacity(0.48)
                : accentColor.withOpacity(0.22)),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 28,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                color: statusColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Container(
              width: 34,
              height: 34,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accentColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: SvgPicture.asset(
                'assets/images/vector/${meta['icon']}',
                colorFilter: ColorFilter.mode(accentColor, BlendMode.srcIn),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (index != null) ...[
                        Text(
                          '#${index.toString().padLeft(2, '0')} ',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: isLearned ? FontWeight.w400 : FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ],
                      Expanded(
                        child: Text(
                          actNode.title,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isLearned ? FontWeight.w400 : FontWeight.w700,
                            color: isLearned ? _textMain.withOpacity(0.75) : _textMain,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${meta['label']}',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: isLearned ? FontWeight.w400 : FontWeight.w600,
                      color: accentColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            // Clickable Status Icon (Icon-only on mobile, opens explanation dialog on tap!)
            _buildClickableStatusBadge(
              actNode,
              isDesktop: isDesktop,
              iconSize: 14,
            ),
            if (controller.isOwner) ...[
              const SizedBox(width: 4),
              InkWell(
                onTap: () => _openEditEntity(actNode),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    Remix.edit_2_line,
                    size: 14,
                    color: _primarySoft,
                  ),
                ),
              ),
            ],
            if (!isStudent && !controller.isPreviewMode) ...[
              const SizedBox(width: 2),
              InkWell(
                onTap: () => _showAdminInsights(context, actNode),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    Remix.settings_3_line,
                    size: 14,
                    color: _primarySoft,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // =====================================================================
  // 3. PROFESSIONAL EXECUTIVE STATISTIC SLIVER (BENTO KPI + ANALYTICS)
  // =====================================================================
  Widget _buildStatisticSliver() {
    return Obx(() {
      final isStudent = controller.user.value?.role == 'student';
      final isDesktop = ResponsiveBuilder.isDesktop(context);
      final chapters = controller.chapterNodes;
      final totalChapters = chapters.length;
      final totalAct = controller.totalActivities;
      final completedAct = isStudent ? controller.learnedActivityIds.length : controller.finishedClassActivitiesCount;
      final overallProg = isStudent ? controller.ownProgress : controller.averageClassProgress.value;
      final safeOverall = overallProg.isNaN ? 0.0 : overallProg.clamp(0.0, 1.0);

      int completedChapters = 0;
      for (final ch in chapters) {
        if (controller.getChapterProgress(ch) >= 1.0) {
          completedChapters++;
        }
      }

      // Gather activity counts by status and by ActivityType
      int missingCount = 0;
      int lockedCount = 0;
      int activeOrUpcomingCount = 0;
      final Map<ActivityType, int> typeTotalMap = {};
      final Map<ActivityType, int> typeDoneMap = {};

      void analyzeNodes(List<CurriculumEntity> nodes) {
        for (final node in nodes) {
          if (node.type == CurriculumEntityType.activity) {
            final status = _getActivityStatus(node);
            final isDone = _isActivityCompletedForCurrentUser(node);
            final ActivityType aType = node.data.type;

            typeTotalMap[aType] = (typeTotalMap[aType] ?? 0) + 1;
            if (isDone) {
              typeDoneMap[aType] = (typeDoneMap[aType] ?? 0) + 1;
            }

            if (status == ActivityStatusUI.locked) {
              lockedCount++;
            } else if (_isActivityMissingForCurrentUser(node)) {
              missingCount++;
            } else if (!isDone) {
              activeOrUpcomingCount++;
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
            // 1. EXECUTIVE HERO ANALYTICS CARD
            Container(
              padding: EdgeInsets.all(isDesktop ? 22 : 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _isDark
                      ? [
                    const Color(0xFF182032),
                    const Color(0xFF131926),
                  ]
                      : [
                    _cardBg,
                    Color.alphaBlend(
                      accentMain.withOpacity(0.04),
                      _scaffoldBg,
                    ),
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: accentMain.withOpacity(_isDark ? 0.35 : 0.22),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(_isDark ? 0.25 : 0.05),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircularPercentIndicator(
                        radius: 36,
                        lineWidth: 6.5,
                        animation: true,
                        percent: safeOverall,
                        center: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${(safeOverall * 100).toInt()}%',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: _textMain,
                              ),
                            ),
                          ],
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: accentMain.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isStudent
                                    ? AppHelper.translate('your_progress').toUpperCase()
                                    : AppHelper.translate(
                                  'class_average_completion',
                                ).toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: accentMain,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isStudent ? '$completedAct / $totalAct ${AppHelper.translate("activities")} ${AppHelper.translate("completed")}' : '$totalStudents ${AppHelper.translate("students")} • $totalAct ${AppHelper.translate("activities")}',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _textMain,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isStudent ? '$completedChapters / $totalChapters ${AppHelper.translate("chapters_bab")} ${AppHelper.translate("completed").toLowerCase()}' : AppHelper.translate('overall_progress'),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: _textSub,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(height: 1, color: _borderColor),
                  const SizedBox(height: 14),
                  // 3-Column Executive KPI Strip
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
                      Container(width: 1, height: 30, color: _borderColor),
                      Expanded(
                        child: _buildKpiMetricCol(
                          icon: Remix.checkbox_circle_line,
                          color: _emeraldSoft,
                          value: '$completedAct/$totalAct',
                          label: AppHelper.translate('activities'),
                        ),
                      ),
                      Container(width: 1, height: 30, color: _borderColor),
                      Expanded(
                        child: _buildKpiMetricCol(
                          icon: isStudent ? Remix.alarm_warning_line : Remix.group_line,
                          color: isStudent ? (missingCount > 0 ? _roseSoft : _emeraldSoft) : Colors.amber.shade600,
                          value: isStudent ? '$missingCount' : '$totalStudents',
                          label: isStudent ? AppHelper.translate('needs_attention') : AppHelper.translate('enrolled'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 2. LEARNING STATUS DISTRIBUTION BAR (FOR STUDENTS & TEACHERS)
            if (totalAct > 0) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Remix.pie_chart_2_line,
                          size: 15,
                          color: _primarySoft,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppHelper.translate('activity_status_distribution'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _textMain,
                            ),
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
                            if (activeOrUpcomingCount > 0)
                              Expanded(
                                flex: activeOrUpcomingCount,
                                child: Container(color: _primarySoft),
                              ),
                            if (missingCount > 0)
                              Expanded(
                                flex: missingCount,
                                child: Container(color: _roseSoft),
                              ),
                            if (lockedCount > 0)
                              Expanded(
                                flex: lockedCount,
                                child: Container(
                                  color: _textSub.withOpacity(0.35),
                                ),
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
                        _buildLegendDot(
                          _emeraldSoft,
                          '${AppHelper.translate("completed")} ($completedAct)',
                        ),
                        _buildLegendDot(
                          _primarySoft,
                          '${AppHelper.translate("ready_to_learn")} ($activeOrUpcomingCount)',
                        ),
                        if (isStudent && missingCount > 0)
                          _buildLegendDot(
                            _roseSoft,
                            '${AppHelper.translate("missing")} ($missingCount)',
                          ),
                        if (lockedCount > 0)
                          _buildLegendDot(
                            _textSub.withOpacity(0.5),
                            '${AppHelper.translate("locked")} ($lockedCount)',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 3. CHAPTER-BY-CHAPTER MASTERY MATRIX
            if (chapters.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Remix.bar_chart_horizontal_line,
                          size: 15,
                          color: _primarySoft,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppHelper.translate('chapter_progress_breakdown'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _textMain,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ...chapters.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final ch = entry.value;
                      final prog = controller.getChapterProgress(ch).clamp(0.0, 1.0);
                      final chActs = controller.getActivitiesForNode(ch);
                      final doneInCh = chActs.where((a) => _isActivityCompletedForCurrentUser(a)).length;
                      final isDone = prog >= 1.0;

                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: idx < chapters.length - 1 ? 12 : 0,
                        ),
                        child: InkWell(
                          onTap: () {
                            controller.setChapterIndex(idx);
                            _tabController.animateTo(1);
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: _scaffoldBg.withOpacity(0.65),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: (isDone ? _emeraldSoft : _primarySoft).withOpacity(0.14),
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        '${AppHelper.translate("chapter_bab").toUpperCase()} ${idx + 1}',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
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
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: _textMain,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$doneInCh/${chActs.length} (${(prog * 100).toInt()}%)',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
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
                                    minHeight: 5,
                                    backgroundColor: _borderColor,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      isDone ? _emeraldSoft : _primarySoft,
                                    ),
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
              const SizedBox(height: 16),
            ],

            // 4. ACTIVITY TYPE COMPOSITION & MASTERY CARD
            if (typeTotalMap.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Remix.apps_2_line,
                          size: 15,
                          color: _primarySoft,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppHelper.translate('activity_type_breakdown'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _textMain,
                            ),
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
                              width: 30,
                              height: 30,
                              padding: const EdgeInsets.all(6.5),
                              decoration: BoxDecoration(
                                color: c.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(8),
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
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: _textMain,
                                        ),
                                      ),
                                      Text(
                                        '$done / $count',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: c,
                                        ),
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

            const SizedBox(height: 50),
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
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _textMain,
                ),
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
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: _textSub,
          ),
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

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF3B1E22) : const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _roseSoft.withOpacity(0.45), width: 1.1),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _showActivityStatusExplanationDialog(
              context,
              missingNodes.first,
            ),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _roseSoft.withOpacity(0.18),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Remix.alarm_warning_fill,
                color: Color(0xFFE11D48),
                size: 15,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('missing_activities_title'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFE11D48),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  AppHelper.translate(
                    'missing_activities_desc',
                    args: [missingCount.toString()],
                  ),
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Color(0xFFE11D48),
                  ),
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFE11D48),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                isFilteringMissing
                    ? AppHelper.translate('status_all').toUpperCase()
                    : AppHelper.translate('missing').toUpperCase(),
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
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
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor.withOpacity(0.2),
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
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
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
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _textMain,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppHelper.translate('control_access_desc'),
                            style: TextStyle(fontSize: 11, color: _textSub),
                          ),
                          const SizedBox(height: 20),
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
                            Colors.blue,
                            AppHelper.translate('open_class').toTitleCase(),
                            AppHelper.translate('open_class_desc'),
                                () {
                              Navigator.pop(ctx);
                              controller.updateActivitySettings(
                                activityId: node.id,
                                newSettings: currentSettings.copyWith(
                                  status: 'onProgress',
                                  isLocked: false,
                                ),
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
                                newSettings: currentSettings.copyWith(
                                  status: 'finished',
                                  isLocked: false,
                                ),
                              );
                            },
                          ),
                          _buildStatusOption(
                            ctx,
                            Remix.refresh_line,
                            Colors.orange,
                            AppHelper.translate('reset').toTitleCase(),
                            AppHelper.translate('reset_desc'),
                                () {
                              Navigator.pop(ctx);
                              controller.updateActivitySettings(
                                activityId: node.id,
                                newSettings: currentSettings.copyWith(
                                  status: 'upcoming',
                                  isLocked: false,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    Obx(() {
                      if (controller.loadingAnalytics.value) {
                        return const Center(
                          child: LoadingAnimationWidget(height: 30),
                        );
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 16,
                            ),
                            color: _primarySoft.withOpacity(0.05),
                            child: Row(
                              children: [
                                CircularPercentIndicator(
                                  radius: 22,
                                  lineWidth: 4,
                                  percent: total == 0 ? 0 : completed / total,
                                  center: Text(
                                    '${((completed / total) * 100).toInt()}%',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                    ),
                                  ),
                                  progressColor: _primarySoft,
                                  backgroundColor: Theme.of(context).dividerColor.withOpacity(0.1),
                                  circularStrokeCap: CircularStrokeCap.round,
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate('completion_rate').toTitleCase(),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: _textSub,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$completed / $total ${AppHelper.translate('students').toTitleCase()}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: _textMain,
                                      ),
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
                              separatorBuilder: (_, __) => Divider(
                                height: 20,
                                color: Theme.of(context).dividerColor.withOpacity(0.05),
                              ),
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

                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ImageWidget(
                                      imageUrl: item.student.image,
                                      width: 32,
                                      height: 32,
                                      borderRadius: 16,
                                      initialFontSize: 10,
                                      initial: AppHelper.getInitials(
                                        item.student.name,
                                      ),
                                      bgColor: AppHelper.getBgImageColor(
                                        item.student.id,
                                      ),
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
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 12,
                                                    color: _textMain,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (item.isCompleted)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: _emeraldSoft.withOpacity(0.1),
                                                    borderRadius: BorderRadius.circular(
                                                      4,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    AppHelper.translate(
                                                      'completed',
                                                    ).toUpperCase(),
                                                    style: TextStyle(
                                                      fontSize: 8,
                                                      color: _emeraldSoft,
                                                      fontWeight: FontWeight.w700,
                                                    ),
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
                                                    Text(
                                                      AppHelper.translate(
                                                        'first_access',
                                                      ),
                                                      style: TextStyle(
                                                        fontSize: 9,
                                                        color: _textSub,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      item.firstAccessedAt != null
                                                          ? dateFormat.format(
                                                        item.firstAccessedAt!,
                                                      )
                                                          : '-',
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
                                                      AppHelper.translate(
                                                        'last_access',
                                                      ),
                                                      style: TextStyle(
                                                        fontSize: 9,
                                                        color: _textSub,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      item.lastAccessedAt != null
                                                          ? dateFormat.format(
                                                        item.lastAccessedAt!,
                                                      )
                                                          : '-',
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
                                                      AppHelper.translate(
                                                        'duration',
                                                      ),
                                                      style: TextStyle(
                                                        fontSize: 9,
                                                        color: _textSub,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      formatDuration(
                                                        item.totalTimeSpentSeconds,
                                                      ),
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w700,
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
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 16),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(fontSize: 11, color: Theme.of(ctx).disabledColor),
        ),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        tileColor: Theme.of(context).dividerColor.withOpacity(0.02),
      ),
    );
  }
}

class _Interactive3DOpenBookPainter extends CustomPainter {
  final int chaptersCount;
  final int activeChapterIdx;
  final List<double> chapterProgressList;
  final double idlePhase;
  final double rotX;
  final double rotY;
  final Color primaryColor;
  final Color emeraldColor;
  final bool isDark;

  _Interactive3DOpenBookPainter({
    required this.chaptersCount,
    required this.activeChapterIdx,
    required this.chapterProgressList,
    required this.idlePhase,
    required this.rotX,
    required this.rotY,
    required this.primaryColor,
    required this.emeraldColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Positioned prominently on the right side, larger & centered vertically
    final center = Offset(size.width - 78, size.height * 0.58);
    const double focalLength = 250.0;
    final double wavePhase = idlePhase * 2 * math.pi;
    final double floatY = math.sin(wavePhase * 0.5) * 3.0;

    Offset project(double x, double y, double z) {
      final ry = rotY + math.sin(wavePhase * 0.25) * 0.06;
      final rx = rotX + math.cos(wavePhase * 0.25) * 0.03;

      final cosY = math.cos(ry);
      final sinY = math.sin(ry);
      final x1 = x * cosY - z * sinY;
      final z1 = z * cosY + x * sinY;

      final cosX = math.cos(rx);
      final sinX = math.sin(rx);
      final y2 = (y + floatY) * cosX - z1 * sinX;
      final z2 = z1 * cosX + (y + floatY) * sinX;

      final scale = focalLength / (focalLength + z2 + 100);
      return Offset(center.dx + x1 * scale, center.dy + y2 * scale);
    }

    // 1. Soft Ambient Magical Glow under the 3D Book
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 26),
        width: 132,
        height: 28,
      ),
      Paint()
        ..color = primaryColor.withOpacity(isDark ? 0.22 : 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    // Enlarged 3D Book Dimensions
    const double pageW = 54.0;
    const double pageD = 34.0;

    // Helper to build a curved 3D page surface
    Path buildPagePath({
      required double side,
      required double liftAngle,
      required double yOffset,
      double widthFactor = 1.0,
      double archHeight = 7.5,
    }) {
      const int segs = 12;
      final List<Offset> topPts = [];
      final List<Offset> botPts = [];
      final double w = pageW * widthFactor;

      for (int i = 0; i <= segs; i++) {
        final t = i / segs;
        final arch = math.sin(t * math.pi) * archHeight;
        final dist = t * w;
        final x = side * dist * math.cos(liftAngle);
        final y = -dist * math.sin(liftAngle) - arch + yOffset;

        topPts.add(project(x, y, -pageD));
        botPts.add(project(x, y, pageD));
      }

      final path = Path()..moveTo(topPts.first.dx, topPts.first.dy);
      for (final p in topPts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      for (final p in botPts.reversed) {
        path.lineTo(p.dx, p.dy);
      }
      path.close();
      return path;
    }

    // 2. Hardcover Base Boards (Left & Right)
    final coverFill = Paint()..color = isDark ? Color.alphaBlend(primaryColor.withOpacity(0.38), const Color(0xFF0F172A)) : Color.alphaBlend(primaryColor.withOpacity(0.24), Colors.white);
    final coverStroke = Paint()
      ..color = primaryColor.withOpacity(isDark ? 0.85 : 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final double side in [-1.0, 1.0]) {
      final coverPath = buildPagePath(
        side: side,
        liftAngle: 0.10,
        yOffset: 6.5,
        widthFactor: 1.06,
        archHeight: 3.5,
      );
      canvas.drawPath(coverPath, coverFill);
      canvas.drawPath(coverPath, coverStroke);
    }

    // 3. Thick Page Block Layers (Gives realistic 3D book thickness)
    final blockFillDark = Paint()..color = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
    final blockStroke = Paint()
      ..color = primaryColor.withOpacity(isDark ? 0.35 : 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final double yOff in [4.2, 2.2]) {
      for (final double side in [-1.0, 1.0]) {
        final layerPath = buildPagePath(
          side: side,
          liftAngle: 0.16,
          yOffset: yOff,
          widthFactor: 1.0,
          archHeight: 6.0,
        );
        canvas.drawPath(layerPath, blockFillDark);
        canvas.drawPath(layerPath, blockStroke);
      }
    }

    // 4. Top Open Left & Right Pages with Engraved Lines & Illustration Box
    final leftPageFill = Paint()..color = isDark ? const Color(0xFF243247) : const Color(0xFFFFFFFF);
    final rightPageFill = Paint()..color = isDark ? const Color(0xFF1F2C3F) : const Color(0xFFF8FAFC);
    final topPageStroke = Paint()
      ..color = primaryColor.withOpacity(isDark ? 0.55 : 0.40)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final leftOpenPath = buildPagePath(
      side: -1.0,
      liftAngle: 0.22,
      yOffset: 0.0,
      archHeight: 7.5,
    );
    final rightOpenPath = buildPagePath(
      side: 1.0,
      liftAngle: 0.22,
      yOffset: 0.0,
      archHeight: 7.5,
    );
    canvas.drawPath(leftOpenPath, leftPageFill);
    canvas.drawPath(leftOpenPath, topPageStroke);
    canvas.drawPath(rightOpenPath, rightPageFill);
    canvas.drawPath(rightOpenPath, topPageStroke);

    // Draw crisp content lines on the open pages
    final textLinePaint = Paint()
      ..color = primaryColor.withOpacity(isDark ? 0.38 : 0.28)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final accentLinePaint = Paint()
      ..color = emeraldColor.withOpacity(isDark ? 0.55 : 0.45)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    for (final double side in [-1.0, 1.0]) {
      for (int lineIdx = 0; lineIdx < 5; lineIdx++) {
        final zFrac = -0.65 + (lineIdx * 0.32);
        final zPos = zFrac * pageD;
        final startT = 0.18;
        final endT = (lineIdx == 0) ? 0.58 : (lineIdx == 4 ? 0.68 : 0.84);

        Offset pagePt(double t) {
          final arch = math.sin(t * math.pi) * 7.5;
          final dist = t * pageW;
          final x = side * dist * math.cos(0.22);
          final y = -dist * math.sin(0.22) - arch;
          return project(x, y, zPos);
        }

        canvas.drawLine(
          pagePt(startT),
          pagePt(endT),
          lineIdx == 0 ? accentLinePaint : textLinePaint,
        );
      }
    }

    // 5. Smooth Continuous Flipping Page (Glides fluidly across the spine!)
    // Uses a smooth sine/triangle wave so it NEVER snaps or jumps!
    final double rawCycle = (idlePhase * 0.55) % 1.0;
    final double smoothFlip = 0.5 - 0.5 * math.cos(rawCycle * 2 * math.pi);
    final double flipAngle = 0.22 + (smoothFlip * (math.pi - 0.44));

    const int flipSegs = 12;
    final List<Offset> flipTop = [];
    final List<Offset> flipBot = [];
    for (int i = 0; i <= flipSegs; i++) {
      final t = i / flipSegs;
      final dist = t * (pageW * 0.96);
      // Dynamic S-curl as the page turns through the air
      final airLift = math.sin(smoothFlip * math.pi);
      final curl = math.sin(t * math.pi) * (7.0 + 5.5 * airLift);
      final x = dist * math.cos(flipAngle);
      final y = -dist * math.sin(flipAngle) - curl * math.sin(flipAngle);
      flipTop.add(project(x, y, -pageD * 0.97));
      flipBot.add(project(x, y, pageD * 0.97));
    }

    final flipPath = Path()..moveTo(flipTop.first.dx, flipTop.first.dy);
    for (final p in flipTop.skip(1)) {
      flipPath.lineTo(p.dx, p.dy);
    }
    for (final p in flipBot.reversed) {
      flipPath.lineTo(p.dx, p.dy);
    }
    flipPath.close();

    canvas.drawPath(
      flipPath,
      Paint()..color = isDark ? const Color(0xFF2B3B54).withOpacity(0.94) : Colors.white.withOpacity(0.97),
    );
    canvas.drawPath(
      flipPath,
      Paint()
        ..color = emeraldColor.withOpacity(0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    // 6. Central Book Spine & Bookmark Ribbon
    final spineTop = project(0, 1.0, -pageD * 1.04);
    final spineBot = project(0, 1.0, pageD * 1.04);
    canvas.drawLine(
      spineTop,
      spineBot,
      Paint()
        ..color = primaryColor
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round,
    );

    // 7. Floating Knowledge Sparkles / Chapter Nodes rising gently above the Book
    final int count = math.min(math.max(1, chaptersCount), 6);
    for (int i = 0; i < count; i++) {
      final frac = count == 1 ? 0.5 : (i / (count - 1));
      final spreadX = (frac - 0.5) * 68.0;
      final floatOffset = math.sin(wavePhase + (i * 1.1)) * 4.5;
      final waveY = -28.0 - (math.sin(frac * math.pi) * 10.0) + floatOffset;
      final spreadZ = (i.isEven ? -8.0 : 8.0);
      final pt = project(spreadX, waveY, spreadZ);

      final isSelected = i == (activeChapterIdx % count);
      final prog = i < chapterProgressList.length ? chapterProgressList[i] : 0.0;
      final badgeColor = prog >= 1.0 ? emeraldColor : primaryColor;

      // Subtle glowing stream from book spine to floating chapter gem
      final originPt = project(spreadX * 0.25, -4.0, spreadZ * 0.3);
      canvas.drawLine(
        originPt,
        pt,
        Paint()
          ..color = badgeColor.withOpacity(isSelected ? 0.45 : 0.16)
          ..strokeWidth = isSelected ? 1.3 : 0.8,
      );

      // Draw glowing diamond/star node
      canvas.drawCircle(
        pt,
        isSelected ? 4.5 : 3.0,
        Paint()..color = badgeColor,
      );
      if (isSelected) {
        canvas.drawCircle(
          pt,
          7.5,
          Paint()
            ..color = badgeColor.withOpacity(0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Interactive3DOpenBookPainter oldDelegate) => true;
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar, this.backgroundColor);

  final TabBar _tabBar;
  final Color backgroundColor;

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(
      BuildContext context,
      double shrinkOffset,
      bool overlapsContent,
      ) {
    return Container(
      color: backgroundColor,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}

class _DetailCurriculumTreeItem extends StatefulWidget {
  final CurriculumEntity node;
  final String? userRole;
  final List<String> learnedIds;
  final bool canEdit;
  final Function(CurriculumEntity)? onEditTap;
  final Map<String, dynamic> Function(ActivityType) activityConfigHelper;
  final ActivityStatusUI Function(CurriculumEntity) statusLogicHelper;
  final Map<String, dynamic> Function(ActivityStatusUI) statusVisualHelper;
  final Function(CurriculumEntity) onActivityTap;
  final Function(CurriculumEntity) onStatusTap;
  final Function(CurriculumEntity)? onStatusInfoTap;
  final List<bool> ancestorIsLast;
  final bool isLast;

  const _DetailCurriculumTreeItem({
    super.key,
    required this.node,
    required this.userRole,
    required this.learnedIds,
    this.canEdit = false,
    this.onEditTap,
    required this.activityConfigHelper,
    required this.statusLogicHelper,
    required this.statusVisualHelper,
    required this.onActivityTap,
    required this.onStatusTap,
    this.onStatusInfoTap,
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
    _isExpanded = true;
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
    final Color solidModuleBg = Color.alphaBlend(
      primaryColor.withOpacity(isDark ? 0.08 : 0.04),
      Theme.of(context).cardColor,
    );

    final double stepWidth = isDesktop ? 22.0 : 14.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isContainer ? 6.0 : 4.0),
                  child: isContainer
                      ? _buildContainerNode(
                    isModule,
                    isUnit,
                    solidModuleBg,
                    borderColor,
                    textMain,
                    textSub,
                    primaryColor,
                  )
                      : _buildActivityNode(textMain, textSub, primaryColor),
                ),
              ),
            ],
          ),
        ),
        if (_isExpanded && isContainer)
          ...widget.node.children.asMap().entries.map((entry) {
            final childIndex = entry.key;
            final childNode = entry.value;
            final childIsLast = childIndex == widget.node.children.length - 1;

            return _DetailCurriculumTreeItem(
              key: Key(childNode.id),
              node: childNode,
              userRole: widget.userRole,
              learnedIds: widget.learnedIds,
              canEdit: widget.canEdit,
              onEditTap: widget.onEditTap,
              activityConfigHelper: widget.activityConfigHelper,
              statusLogicHelper: widget.statusLogicHelper,
              statusVisualHelper: widget.statusVisualHelper,
              onActivityTap: widget.onActivityTap,
              onStatusTap: widget.onStatusTap,
              onStatusInfoTap: widget.onStatusInfoTap,
              ancestorIsLast: [...widget.ancestorIsLast, widget.isLast],
              isLast: childIsLast,
            );
          }),
      ],
    );
  }

  List<CurriculumEntity> _collectActivities(CurriculumEntity root) {
    final list = <CurriculumEntity>[];
    void walk(CurriculumEntity cur) {
      if (cur.type == CurriculumEntityType.activity) {
        list.add(cur);
      }
      for (final c in cur.children) {
        walk(c);
      }
    }

    walk(root);
    return list;
  }

  Widget _buildContainerNode(
      bool isModule,
      bool isUnit,
      Color solidModuleBg,
      Color borderColor,
      Color textMain,
      Color textSub,
      Color primaryColor,
      ) {
    final childActs = _collectActivities(widget.node);
    final isStudent = widget.userRole == 'student';
    int doneCount = 0;
    CurriculumEntity? firstMissingNode;
    int missingCount = 0;
    for (final act in childActs) {
      final st = widget.statusLogicHelper(act);
      final done = isStudent
          ? widget.learnedIds.contains(act.id)
          : st == ActivityStatusUI.finished;
      if (done) {
        doneCount++;
      } else if (st == ActivityStatusUI.missing ||
          (isStudent && st == ActivityStatusUI.finished && !done)) {
        missingCount++;
        firstMissingNode ??= act;
      }
    }
    final bool allDone = childActs.isNotEmpty && doneCount >= childActs.length;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _isExpanded = !_isExpanded),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isModule ? solidModuleBg : Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: missingCount > 0
                  ? const Color(0xFFFB7185).withOpacity(0.45)
                  : (allDone
                  ? const Color(0xFF10B981).withOpacity(0.40)
                  : borderColor),
              width: missingCount > 0 || allDone ? 1.0 : 0.5,
            ),
          ),
          child: Row(
            children: [
              _buildIcon(),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.node.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isModule ? 12.5 : 11.5,
                    fontWeight: allDone
                        ? FontWeight.w400
                        : FontWeight.w700,
                    color: allDone ? textMain.withOpacity(0.78) : textMain,
                  ),
                ),
              ),
              if (missingCount > 0) ...[
                InkWell(
                  onTap: firstMissingNode != null && widget.onStatusInfoTap != null
                      ? () => widget.onStatusInfoTap!(firstMissingNode!)
                      : null,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFB7185).withOpacity(0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Remix.error_warning_fill,
                      size: 13,
                      color: Color(0xFFE11D48),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (childActs.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: (allDone ? const Color(0xFF10B981) : primaryColor).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$doneCount/${childActs.length}',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: allDone ? FontWeight.w400 : FontWeight.w700,
                      color: allDone ? const Color(0xFF10B981) : primaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (widget.canEdit && widget.onEditTap != null && widget.node.id != '__general_chapter__') ...[
                InkWell(
                  onTap: () => widget.onEditTap!(widget.node),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Icon(
                      Remix.edit_2_line,
                      size: 13.5,
                      color: primaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              AnimatedRotation(
                turns: _isExpanded ? 0.25 : 0,
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  EvaIcons.arrowIosForward,
                  size: 14,
                  color: textSub,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActivityNode(
      Color textMain,
      Color textSub,
      Color primaryColor,
      ) {
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final status = widget.statusLogicHelper(widget.node);
    final meta = widget.activityConfigHelper(widget.node.data.type);
    final bool isStudent = widget.userRole == 'student';
    final bool isLearned = isStudent
        ? widget.learnedIds.contains(widget.node.id)
        : status == ActivityStatusUI.finished;
    final bool isMissing = status == ActivityStatusUI.missing ||
        (isStudent && status == ActivityStatusUI.finished && !isLearned);
    final bool isLocked = status == ActivityStatusUI.locked && isStudent;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    late final Color statusColor;
    late final IconData statusIcon;
    late final String statusText;

    if (isLocked) {
      statusColor = Colors.grey;
      statusIcon = Remix.lock_2_fill;
      statusText = AppHelper.translate('locked');
    } else if (isLearned) {
      statusColor = const Color(0xFF10B981);
      statusIcon = Remix.checkbox_circle_fill;
      statusText = isStudent
          ? AppHelper.translate('completed')
          : AppHelper.translate('class_finished');
    } else if (isMissing) {
      statusColor = const Color(0xFFE11D48);
      statusIcon = Remix.error_warning_fill;
      statusText = AppHelper.translate('missing');
    } else if (status == ActivityStatusUI.classOpen) {
      statusColor = primaryColor;
      statusIcon = Remix.play_circle_fill;
      statusText = AppHelper.translate('open');
    } else {
      statusColor = textSub;
      statusIcon = Remix.time_line;
      statusText = AppHelper.translate('ready_to_learn');
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => widget.onActivityTap(widget.node),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isMissing
                ? (isDark ? const Color(0xFF3B1E22) : const Color(0xFFFFF1F2))
                : (isLearned
                ? (isDark ? const Color(0xFF0F2922) : const Color(0xFFF0FDF4))
                : Theme.of(context).scaffoldBackgroundColor),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isMissing
                  ? const Color(0xFFFB7185).withOpacity(0.45)
                  : (isLearned
                  ? const Color(0xFF10B981).withOpacity(0.35)
                  : Colors.transparent),
            ),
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
                    fontSize: 12,
                    fontWeight: isLearned ? FontWeight.w400 : FontWeight.w700,
                    color: isLearned ? textMain.withOpacity(0.75) : textMain,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: meta['bg'],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '${meta['label']}',
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: isLearned ? FontWeight.w400 : FontWeight.w700,
                    color: meta['color'],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Clickable status icon (icon-only on mobile, opens explanation dialog on tap!)
              InkWell(
                onTap: widget.onStatusInfoTap != null
                    ? () => widget.onStatusInfoTap!(widget.node)
                    : null,
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isDesktop ? 7 : 5.5,
                    vertical: isDesktop ? 3 : 5.5,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: isDesktop
                      ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 12, color: statusColor),
                      const SizedBox(width: 3.5),
                      Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ],
                  )
                      : Icon(statusIcon, size: 13.5, color: statusColor),
                ),
              ),
              if (widget.canEdit && widget.onEditTap != null) ...[
                const SizedBox(width: 4),
                InkWell(
                  onTap: () => widget.onEditTap!(widget.node),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Icon(
                      Remix.edit_2_line,
                      size: 13,
                      color: primaryColor,
                    ),
                  ),
                ),
              ],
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
      return Icon(
        EvaIcons.bookOpenOutline,
        color: Colors.teal.shade400,
        size: 16,
      );
    } else {
      final meta = widget.activityConfigHelper(widget.node.data.type);
      return SvgPicture.asset(
        'assets/images/vector/${meta['icon']}',
        height: 16,
        colorFilter: ColorFilter.mode(
          meta['color'] as Color,
          BlendMode.srcIn,
        ),
      );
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
    const double radius = 8.0;

    for (int i = 0; i < ancestorIsLast.length; i++) {
      if (!ancestorIsLast[i]) {
        double x = (i * stepWidth) + halfStep;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
    }

    double currentX = (ancestorIsLast.length * stepWidth) + halfStep;

    if (!isLast) {
      canvas.drawLine(
        Offset(currentX, 0),
        Offset(currentX, size.height),
        paint,
      );
      final path = Path()
        ..moveTo(currentX, halfHeight - radius)
        ..quadraticBezierTo(
          currentX,
          halfHeight,
          currentX + radius,
          halfHeight,
        )
        ..lineTo(size.width, halfHeight);
      canvas.drawPath(path, paint);
    } else {
      canvas.drawLine(
        Offset(currentX, 0),
        Offset(currentX, halfHeight - radius),
        paint,
      );
      final path = Path()
        ..moveTo(currentX, halfHeight - radius)
        ..quadraticBezierTo(
          currentX,
          halfHeight,
          currentX + radius,
          halfHeight,
        )
        ..lineTo(size.width, halfHeight);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// =========================================================================
// FUTURISTIC CYBER-RING & HOLO-GRID PAINTERS FOR ACTIVITY CARD STACK
// =========================================================================
class _FuturisticActivityRingPainter extends CustomPainter {
  final double progress;
  final Color color;

  _FuturisticActivityRingPainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 1.5;

    final trackPaint = Paint()
      ..color = color.withOpacity(0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..color = color.withOpacity(0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final startAngle1 = progress * 2 * math.pi;
    final startAngle2 = startAngle1 + math.pi;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle1,
      math.pi * 0.45,
      false,
      arcPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle2,
      math.pi * 0.35,
      false,
      arcPaint..color = color.withOpacity(0.45),
    );
  }

  @override
  bool shouldRepaint(covariant _FuturisticActivityRingPainter oldDelegate) => oldDelegate.progress != progress || oldDelegate.color != color;
}

class _CyberDeckGridPainter extends CustomPainter {
  final Color accentColor;
  final bool isDark;

  _CyberDeckGridPainter({
    required this.accentColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = accentColor.withOpacity(isDark ? 0.05 : 0.035)
      ..strokeWidth = 0.8;

    const double step = 28.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Subtle futuristic glowing corner bracket on top-right
    final cornerPaint = Paint()
      ..color = accentColor.withOpacity(isDark ? 0.25 : 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final path = Path()
      ..moveTo(size.width - 28, 6)
      ..lineTo(size.width - 6, 6)
      ..lineTo(size.width - 6, 28);
    canvas.drawPath(path, cornerPaint);
  }

  @override
  bool shouldRepaint(covariant _CyberDeckGridPainter oldDelegate) => oldDelegate.accentColor != accentColor || oldDelegate.isDark != isDark;
}