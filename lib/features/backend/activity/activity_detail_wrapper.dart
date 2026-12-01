import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/activity/assignment_grader/views/assignment_grader_detail_screen.dart';
import 'package:skulhub/features/backend/activity/assignment_grader/views/assignment_grader_form_screen.dart';
import 'package:skulhub/features/backend/activity/lesson_plan/views/lesson_plan_form_screen.dart';
import 'package:skulhub/features/backend/activity/quiz/views/quiz_form_screen.dart';
import 'package:skulhub/features/backend/activity/reading_material/views/reading_material_detail_screen.dart';
import 'package:skulhub/features/backend/activity/reading_material/views/reading_material_form_screen.dart';
import 'package:skulhub/features/backend/activity/slide_deck/views/slide_deck_form_screen.dart';
import 'package:skulhub/features/backend/activity/task/views/task_form_screen.dart';
import 'package:skulhub/features/backend/activity/text_lesson/views/text_lesson_detail_screen.dart';
import 'package:skulhub/features/backend/activity/text_lesson/views/text_lesson_form_screen.dart';
import 'package:skulhub/features/backend/activity/whiteboard/views/whiteboard_detail_screen.dart';
import 'package:skulhub/features/backend/activity/whiteboard/views/whiteboard_form_screen.dart';
import 'package:skulhub/features/backend/activity/youtube_video/views/youtube_video_form_screen.dart';
import 'package:skulhub/features/backend/learning_unit/views/learning_unit_form_screen.dart';
import 'package:skulhub/features/backend/module/views/module_form_screen.dart';
import 'package:skulhub/features/backend/study_program/views/study_program_curriculum_screen.dart';
import 'package:skulhub/features/backend/study_program/views/study_program_form_screen.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/unauthorized_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/security_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import 'lesson_plan/views/lesson_plan_detail_screen.dart';
import 'quiz/views/quiz_detail_screen.dart';
import 'slide_deck/views/slide_deck_detail_screen.dart';
import 'task/views/task_detail_screen.dart';
import 'youtube_video/views/youtube_video_detail_screen.dart';

class PlaylistActivityItem {
  final Activity activity;
  final String moduleId;
  final String moduleTitle;
  final String unitId;
  final String unitTitle;
  final int globalIndex;
  final String compactBadgeNumber;

  PlaylistActivityItem({
    required this.activity,
    required this.moduleId,
    required this.moduleTitle,
    required this.unitId,
    required this.unitTitle,
    required this.globalIndex,
    required this.compactBadgeNumber,
  });
}

class PlaylistUnitNode {
  final String id;
  final String title;
  final String briefDescription;
  final int order;
  final String unitNumberBadge;
  final List<PlaylistActivityItem> activities;

  PlaylistUnitNode({
    required this.id,
    required this.title,
    this.briefDescription = '',
    this.order = 0,
    required this.unitNumberBadge,
    required this.activities,
  });
}

class PlaylistChapterNode {
  final String id;
  final String title;
  final String briefDescription;
  final int order;
  final List<PlaylistUnitNode> units;
  final List<PlaylistActivityItem> directActivities;

  PlaylistChapterNode({
    required this.id,
    required this.title,
    this.briefDescription = '',
    this.order = 0,
    required this.units,
    required this.directActivities,
  });

  List<PlaylistActivityItem> get allActivities {
    final list = <PlaylistActivityItem>[];
    for (final u in units) {
      list.addAll(u.activities);
    }
    list.addAll(directActivities);
    return list;
  }
}

class ActivityDetailWrapper extends StatefulWidget {
  final String studyProgramId;
  final String classroomId;
  final String activityId;

  const ActivityDetailWrapper({
    super.key,
    required this.studyProgramId,
    required this.classroomId,
    required this.activityId,
  });

  @override
  State<ActivityDetailWrapper> createState() => _ActivityDetailWrapperState();
}

class _ActivityDetailWrapperState extends State<ActivityDetailWrapper> with TickerProviderStateMixin {
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();
  final UserController userController = Get.find<UserController>();

  final Rxn<Activity> activity = Rxn<Activity>();
  final Rxn<StudyProgram> studyProgram = Rxn<StudyProgram>();
  final RxList<PlaylistActivityItem> playlist = <PlaylistActivityItem>[].obs;
  final RxList<PlaylistChapterNode> playlistChapters = <PlaylistChapterNode>[].obs;
  final RxSet<String> expandedChapterIds = <String>{}.obs;
  final RxSet<String> expandedUnitIds = <String>{}.obs;
  final RxInt currentIndex = 0.obs;
  final RxSet<String> learnedIds = <String>{}.obs;

  final RxBool firstLoading = true.obs;
  final RxnBool authorizedAccess = RxnBool();

  // EPUB Horizontal Swipe & 3D Page-Turn State
  double _dragDeltaX = 0.0;
  int _slideDirection = 1; // 1 = next page, -1 = prev page

  // Futuristic Speed Dial State
  final RxBool _isSpeedDialOpen = false.obs;
  late final AnimationController _speedDialController;
  late final Animation<double> _speedDialAnimation;
  late final AnimationController _pulseController;

  DateTime? _startTime;
  int _timeSpentSeconds = 0;
  int minimumDuration = 30;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _primary => Theme.of(context).primaryColor;
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.08) : Theme.of(context).dividerColor.withOpacity(0.1);

  bool get _isPreviewMode => widget.classroomId.isEmpty || widget.classroomId == 'preview';

  bool get _isStudent => userController.userData.value?.role == 'student';

  /// True if the current user is the teacher who created the Study Program or an Admin.
  bool get _canEditProgram {
    final currentUser = userController.userData.value;
    if (currentUser == null) return false;
    if (currentUser.role == 'admin') return true;
    final authorId = studyProgram.value?.userId;
    return authorId != null && authorId.isNotEmpty && currentUser.id == authorId;
  }

  String get _effectiveClassId => _isPreviewMode && (studyProgram.value?.assignedClassIds ?? []).isNotEmpty ? studyProgram.value!.assignedClassIds.first : widget.classroomId;

  /// Strictly checks that a Module, LearningUnit, or Activity has `assignedClassIds`
  /// and is assigned to the target classroom (never shows unassigned items).
  bool _isEntityAssignedToClass(List<String>? assignedClassIds) {
    final cleaned = (assignedClassIds ?? const <String>[])
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList();
    if (cleaned.isEmpty) return false;
    if (_isPreviewMode) {
      final effId = _effectiveClassId;
      if (effId.isNotEmpty && effId != 'preview') {
        return cleaned.contains(effId);
      }
      return true;
    }
    return cleaned.contains(widget.classroomId);
  }

  int get _totalUnitsInPlaylist => playlistChapters.fold<int>(
    0,
        (sum, ch) => sum + ch.units.length,
  );

  /// Differentiates Student progress (`learnedIds`) vs Teacher/Admin class progress (`settingsByClass[classId].status == 'finished'`).
  bool _isActivityCompleted(Activity? targetAct) {
    if (targetAct == null) return false;
    if (_isStudent) {
      return learnedIds.contains(targetAct.id);
    }
    final effClassId = _effectiveClassId;
    if (effClassId.isNotEmpty && effClassId != 'preview') {
      final s = targetAct.settingsByClass[effClassId];
      if (s != null) return s.status == 'finished';
      return false;
    }
    return targetAct.settingsByClass.values.any((s) => s.status == 'finished');
  }

  /// Evaluates whether an activity is MISSING for a student (class session finished or past deadline, but not yet learned).
  bool _isActivityMissingForStudent(Activity? targetAct) {
    if (targetAct == null || !_isStudent) return false;
    if (learnedIds.contains(targetAct.id)) return false;
    if (_isActivityLockedForCurrentUser(targetAct)) return false;

    final effClassId = _effectiveClassId;
    final ClassActivitySettings? settings =
    (effClassId.isNotEmpty && effClassId != 'preview')
        ? targetAct.settingsByClass[effClassId]
        : null;
    final bool classFinished = settings != null
        ? settings.status == 'finished'
        : targetAct.settingsByClass.values.any((s) => s.status == 'finished');
    final bool pastDeadline = settings?.endTime != null &&
        settings!.endTime!.toDate().isBefore(DateTime.now());
    return classFinished || pastDeadline;
  }

  int get _completedActivitiesCount => playlist.where((item) => _isActivityCompleted(item.activity)).length;

  void _showActivityStatusExplanationDialog(
      BuildContext context,
      Activity targetAct,
      ) {
    final isDone = _isActivityCompleted(targetAct);
    final isMissing = _isActivityMissingForStudent(targetAct);
    final isLocked = _isActivityLockedForCurrentUser(targetAct);
    final effClassId = _effectiveClassId;
    final ClassActivitySettings? settings =
    (effClassId.isNotEmpty && effClassId != 'preview')
        ? targetAct.settingsByClass[effClassId]
        : null;
    final isClassOpen = settings?.status == 'onProgress';

    late final Color statusColor;
    late final IconData statusIcon;
    late final String statusBadgeText;
    late final String dialogTitle;
    late final String dialogDesc;

    if (isLocked) {
      statusColor = Colors.grey;
      statusIcon = Remix.lock_2_fill;
      statusBadgeText = AppHelper.translate('locked');
      dialogTitle = AppHelper.translate('status_locked_title');
      dialogDesc = AppHelper.translate('status_locked_desc');
    } else if (isDone) {
      statusColor = const Color(0xFF10B981);
      statusIcon = Remix.checkbox_circle_fill;
      statusBadgeText = _isStudent
          ? AppHelper.translate('completed')
          : AppHelper.translate('class_finished');
      dialogTitle = _isStudent
          ? AppHelper.translate('status_completed_title')
          : AppHelper.translate('status_class_finished_title');
      dialogDesc = _isStudent
          ? AppHelper.translate('status_completed_desc')
          : AppHelper.translate('status_class_finished_desc');
    } else if (isMissing) {
      statusColor = const Color(0xFFF43F5E);
      statusIcon = Remix.error_warning_fill;
      statusBadgeText = AppHelper.translate('missing');
      dialogTitle = AppHelper.translate('status_missing_title');
      dialogDesc = AppHelper.translate('status_missing_desc');
    } else if (isClassOpen) {
      statusColor = _primary;
      statusIcon = Remix.play_circle_fill;
      statusBadgeText = AppHelper.translate('open');
      dialogTitle = AppHelper.translate('status_open_title');
      dialogDesc = AppHelper.translate('status_open_desc');
    } else {
      statusColor = _primary;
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
                  const SizedBox(height: 12),
                  Text(
                    targetAct.title,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isDone ? FontWeight.w400 : FontWeight.w700,
                      color: _textMain,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    dialogDesc,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: _textSub,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text(
                        AppHelper.translate('got_it_close'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _speedDialController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _speedDialAnimation = CurvedAnimation(
      parent: _speedDialController,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    _initSeamlessHub();
  }

  @override
  void dispose() {
    _commitCurrentActivityProgress();
    _speedDialController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _toggleSpeedDial() {
    if (_isSpeedDialOpen.value) {
      _isSpeedDialOpen.value = false;
      _speedDialController.reverse();
    } else {
      _isSpeedDialOpen.value = true;
      _speedDialController.forward();
    }
  }

  void _closeSpeedDial() {
    if (_isSpeedDialOpen.value) {
      _isSpeedDialOpen.value = false;
      _speedDialController.reverse();
    }
  }

  /// Strict lock verification so students can NEVER open or swipe into a locked activity.
  bool _isActivityLockedForCurrentUser(Activity? targetAct) {
    if (targetAct == null) return false;
    if (!_isStudent || _isPreviewMode) return false;
    final settings = targetAct.settingsByClass[widget.classroomId];
    return settings?.isLocked ?? false;
  }

  // =====================================================================
  // DIRECT EDIT FORM NAVIGATION FOR AUTHOR TEACHER OR ADMIN
  // =====================================================================
  Future<void> _openEditStudyProgramForm() async {
    _closeSpeedDial();
    final result = await AppRoutes.pushGlobalScreen(
      child: StudyProgramFormScreen(studyProgramId: widget.studyProgramId),
    );
    if (result != null || mounted) {
      await _reloadProgramAndPlaylist();
    }
  }

  Future<void> _openManageCurriculumScreen() async {
    _closeSpeedDial();
    await AppRoutes.pushGlobalScreen(
      child: StudyProgramCurriculumScreen(
        studyProgramId: widget.studyProgramId,
      ),
    );
    if (mounted) {
      await _reloadProgramAndPlaylist();
    }
  }

  Future<void> _openEditChapterForm(String moduleId) async {
    if (moduleId.isEmpty || moduleId == '__general_chapter__') return;
    await AppRoutes.pushGlobalScreen(
      child: ModuleFormScreen(
        studyProgramId: widget.studyProgramId,
        moduleId: moduleId,
      ),
      type: TransitionType.slideFromBottom,
    );
    if (mounted) {
      await _reloadProgramAndPlaylist();
    }
  }

  Future<void> _openEditUnitForm(String unitId) async {
    if (unitId.isEmpty) return;
    await AppRoutes.pushGlobalScreen(
      child: LearningUnitFormScreen(
        studyProgramId: widget.studyProgramId,
        learningUnitId: unitId,
      ),
      type: TransitionType.slideFromBottom,
    );
    if (mounted) {
      await _reloadProgramAndPlaylist();
    }
  }

  Future<void> _openEditActivityForm(Activity targetActivity) async {
    _closeSpeedDial();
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
      await _reloadProgramAndPlaylist();
    }
  }

  Future<void> _reloadProgramAndPlaylist() async {
    try {
      final currentActId = activity.value?.id ?? widget.activityId;
      final doc = await firestoreRefs.studyProgramRef.doc(widget.studyProgramId).get();
      if (doc.exists) {
        studyProgram.value = StudyProgram.fromFirestore(doc);
      }
      await _loadCurriculumPlaylist();
      final idx = playlist.indexWhere((item) => item.activity.id == currentActId);
      if (idx >= 0) {
        currentIndex.value = idx;
        activity.value = playlist[idx].activity;
      } else {
        final refreshed = await FirebaseService.getItemById<Activity>(
          collectionRef: firestoreRefs.activityRef,
          id: currentActId,
          fromFirestore: (d) => Activity.fromFirebase(d),
        );
        if (refreshed != null && _isEntityAssignedToClass(refreshed.assignedClassIds)) {
          activity.value = refreshed;
        }
      }
    } catch (e) {
      debugPrint('Error reloading curriculum playlist: $e');
    }
  }

  Future<void> _initSeamlessHub() async {
    try {
      final doc = await firestoreRefs.studyProgramRef.doc(widget.studyProgramId).get();
      if (doc.exists) {
        final spData = StudyProgram.fromFirestore(doc);
        studyProgram.value = spData;

        final role = userController.userData.value?.role;
        final userId = userController.userData.value?.id;
        final isAdminOrAuthor = role == 'admin' || (userId != null && userId == spData.userId);

        if (_isPreviewMode && isAdminOrAuthor) {
          authorizedAccess.value = true;
        } else {
          authorizedAccess.value = await SecurityService.ensureAuthorizedAccess(
            classroomId: _effectiveClassId,
            authorId: spData.userId,
          );
          if (authorizedAccess.value == false && isAdminOrAuthor) {
            authorizedAccess.value = true;
          }
        }

        if (authorizedAccess.value == false) {
          firstLoading.value = false;
          return;
        }
      }

      await Future.wait([
        _loadStudentLearnedIds(),
        _loadCurriculumPlaylist(),
      ]);

      if (playlist.isNotEmpty) {
        final idx = playlist.indexWhere((item) => item.activity.id == widget.activityId);
        if (idx >= 0) {
          currentIndex.value = idx;
          activity.value = playlist[idx].activity;
          _ensureActiveChapterAndUnitExpanded(playlist[idx]);
        } else {
          final firstUnlockedIdx = playlist.indexWhere(
                (item) => !_isActivityLockedForCurrentUser(item.activity),
          );
          final chosenIdx = firstUnlockedIdx >= 0 ? firstUnlockedIdx : 0;
          currentIndex.value = chosenIdx;
          activity.value = playlist[chosenIdx].activity;
          _ensureActiveChapterAndUnitExpanded(playlist[chosenIdx]);
        }
      } else {
        final fetched = await FirebaseService.getItemById<Activity>(
          collectionRef: firestoreRefs.activityRef,
          id: widget.activityId,
          fromFirestore: (d) => Activity.fromFirebase(d),
        );
        if (fetched != null && _isEntityAssignedToClass(fetched.assignedClassIds)) {
          activity.value = fetched;
        }
      }

      if (!_isActivityLockedForCurrentUser(activity.value)) {
        _resetAndStartTracking();
      }
    } catch (e) {
      debugPrint('Error initializing seamless learning hub: $e');
    } finally {
      firstLoading.value = false;
    }
  }

  void _ensureActiveChapterAndUnitExpanded(PlaylistActivityItem item) {
    if (item.moduleId.isNotEmpty) {
      expandedChapterIds.add(item.moduleId);
    }
    if (item.unitId.isNotEmpty) {
      expandedUnitIds.add(item.unitId);
    }
  }

  Future<void> _loadStudentLearnedIds() async {
    if (!_isStudent) return;
    try {
      final relationId = '${userController.userData.value!.id}_${widget.studyProgramId}';
      final doc = await firestoreRefs.studentStudyProgramRelationRef.doc(relationId).get();
      if (doc.exists) {
        final relation = StudentStudyProgramRelation.fromFirestore(doc);
        learnedIds.assignAll(
          relation.activityProgress.where((p) => p.isLearned).map((p) => p.activityId),
        );
      }
    } catch (e) {
      debugPrint('Error loading student progress in wrapper: $e');
    }
  }

  Future<void> _loadCurriculumPlaylist() async {
    try {
      final targetClassId = _effectiveClassId;
      QuerySnapshot allModSnap;
      QuerySnapshot allUnitSnap;
      QuerySnapshot actSnap;

      if (!_isPreviewMode && widget.classroomId.isNotEmpty) {
        allModSnap = await firestoreRefs.learningModuleRef
            .where('studyProgramId', isEqualTo: widget.studyProgramId)
            .where('assignedClassIds', arrayContains: widget.classroomId)
            .get();
        allUnitSnap = await firestoreRefs.learningUnitRef
            .where('studyProgramId', isEqualTo: widget.studyProgramId)
            .where('assignedClassIds', arrayContains: widget.classroomId)
            .get();
        actSnap = await firestoreRefs.activityRef
            .where('studyProgramId', isEqualTo: widget.studyProgramId)
            .where('assignedClassIds', arrayContains: widget.classroomId)
            .get();
      } else if (targetClassId.isNotEmpty && targetClassId != 'preview') {
        allModSnap = await firestoreRefs.learningModuleRef
            .where('studyProgramId', isEqualTo: widget.studyProgramId)
            .where('assignedClassIds', arrayContains: targetClassId)
            .get();
        allUnitSnap = await firestoreRefs.learningUnitRef
            .where('studyProgramId', isEqualTo: widget.studyProgramId)
            .where('assignedClassIds', arrayContains: targetClassId)
            .get();
        actSnap = await firestoreRefs.activityRef
            .where('studyProgramId', isEqualTo: widget.studyProgramId)
            .where('assignedClassIds', arrayContains: targetClassId)
            .get();
      } else {
        allModSnap = await firestoreRefs.learningModuleRef
            .where('studyProgramId', isEqualTo: widget.studyProgramId)
            .get();
        allUnitSnap = await firestoreRefs.learningUnitRef
            .where('studyProgramId', isEqualTo: widget.studyProgramId)
            .get();
        actSnap = await firestoreRefs.activityRef
            .where('studyProgramId', isEqualTo: widget.studyProgramId)
            .get();
      }

      // Strictly filter modules, units, and activities so unassigned items NEVER appear
      final List<Module> modules = allModSnap.docs
          .map((d) {
        final m = Module.fromFirestore(d);
        return m.id.isNotEmpty ? m : m.copyWith(id: d.id);
      })
          .where((m) => _isEntityAssignedToClass(m.assignedClassIds))
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order));

      final Map<String, Module> modMap = {
        for (final m in modules) m.id: m,
      };

      // Only keep assigned units whose parent module is ALSO assigned (or root-level units with no moduleId)
      final List<LearningUnit> units = allUnitSnap.docs
          .map((d) {
        final u = LearningUnit.fromFirestore(d);
        return u.id.isNotEmpty ? u : u.copyWith(id: d.id);
      })
          .where((u) {
        if (!_isEntityAssignedToClass(u.assignedClassIds)) return false;
        final mId = u.moduleId ?? '';
        if (mId.isNotEmpty && !modMap.containsKey(mId)) return false;
        return true;
      })
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order));

      final Map<String, LearningUnit> unitMap = {
        for (final u in units) u.id: u,
      };

      // Only keep assigned activities whose parent unit/module is ALSO assigned
      final List<Activity> activities = actSnap.docs
          .map((d) {
        final a = Activity.fromFirebase(d);
        return a.id.isNotEmpty ? a : a.copyWith(id: d.id);
      })
          .where((a) {
        if (!_isEntityAssignedToClass(a.assignedClassIds)) return false;
        final uId = a.unitId ?? '';
        final mId = a.moduleId ?? '';
        if (uId.isNotEmpty && !unitMap.containsKey(uId)) return false;
        if (uId.isEmpty && mId.isNotEmpty && !modMap.containsKey(mId)) return false;
        return true;
      })
          .toList()
        ..sort((a, b) => (a.order).compareTo(b.order));

      final List<PlaylistActivityItem> ordered = [];
      final List<PlaylistChapterNode> chapters = [];
      final Set<String> addedUnitIds = {};
      final Set<String> addedActIds = {};

      // 1. Build Hierarchical Chapters (Modules) -> Units -> Activities
      for (int mIdx = 0; mIdx < modules.length; mIdx++) {
        final m = modules[mIdx];
        final chapterNumber = mIdx + 1;
        final mTitle = m.title.isNotEmpty ? m.title : AppHelper.translate('untitled');
        final mUnits = units.where((u) => u.moduleId == m.id).toList();
        final List<PlaylistUnitNode> unitNodes = [];

        for (int uIdx = 0; uIdx < mUnits.length; uIdx++) {
          final u = mUnits[uIdx];
          addedUnitIds.add(u.id);
          final unitBadge = '$chapterNumber.${uIdx + 1}';
          final uTitle = u.title.isNotEmpty ? u.title : AppHelper.translate('untitled');
          final uActs = activities.where((a) => a.unitId == u.id).toList();
          final List<PlaylistActivityItem> unitActItems = [];

          for (final a in uActs) {
            if (addedActIds.add(a.id)) {
              final actNumber = ordered.length + 1;
              final item = PlaylistActivityItem(
                activity: a,
                moduleId: m.id,
                moduleTitle: mTitle,
                unitId: u.id,
                unitTitle: uTitle,
                globalIndex: ordered.length,
                compactBadgeNumber: '$actNumber',
              );
              ordered.add(item);
              unitActItems.add(item);
            }
          }

          unitNodes.add(
            PlaylistUnitNode(
              id: u.id,
              title: uTitle,
              briefDescription: u.briefDescription ?? '',
              order: u.order,
              unitNumberBadge: unitBadge,
              activities: unitActItems,
            ),
          );
        }

        // Direct activities inside this module (with no unitId)
        final directActs = activities
            .where(
              (a) => !addedActIds.contains(a.id) && a.moduleId == m.id && (a.unitId ?? '').isEmpty,
        )
            .toList();
        final List<PlaylistActivityItem> directActItems = [];

        for (int dIdx = 0; dIdx < directActs.length; dIdx++) {
          final a = directActs[dIdx];
          if (addedActIds.add(a.id)) {
            final actNumber = ordered.length + 1;
            final item = PlaylistActivityItem(
              activity: a,
              moduleId: m.id,
              moduleTitle: mTitle,
              unitId: '',
              unitTitle: '',
              globalIndex: ordered.length,
              compactBadgeNumber: '$actNumber',
            );
            ordered.add(item);
            directActItems.add(item);
          }
        }

        chapters.add(
          PlaylistChapterNode(
            id: m.id,
            title: mTitle,
            briefDescription: m.briefDescription ?? '',
            order: m.order,
            units: unitNodes,
            directActivities: directActItems,
          ),
        );
      }

      // 2. Collect Root-Level Assigned Units (units without a parent moduleId)
      final int generalChapNum = chapters.length + 1;
      final List<PlaylistUnitNode> unassignedUnitNodes = [];
      int unassignedUnitIdx = 0;
      for (final u in units) {
        if ((u.moduleId ?? '').isEmpty && addedUnitIds.add(u.id)) {
          unassignedUnitIdx++;
          final unitBadge = '$generalChapNum.$unassignedUnitIdx';
          final uTitle = u.title.isNotEmpty ? u.title : AppHelper.translate('untitled');
          const mId = '__general_chapter__';
          final mTitle = AppHelper.translate('general_materials_chapter');

          final uActs = activities.where((a) => a.unitId == u.id).toList();
          final List<PlaylistActivityItem> unitActItems = [];
          for (final a in uActs) {
            if (addedActIds.add(a.id)) {
              final actNumber = ordered.length + 1;
              final item = PlaylistActivityItem(
                activity: a,
                moduleId: mId,
                moduleTitle: mTitle,
                unitId: u.id,
                unitTitle: uTitle,
                globalIndex: ordered.length,
                compactBadgeNumber: '$actNumber',
              );
              ordered.add(item);
              unitActItems.add(item);
            }
          }

          unassignedUnitNodes.add(
            PlaylistUnitNode(
              id: u.id,
              title: uTitle,
              briefDescription: u.briefDescription ?? '',
              order: u.order,
              unitNumberBadge: unitBadge,
              activities: unitActItems,
            ),
          );
        }
      }

      // 3. Collect Root-Level Assigned Activities (neither in any module nor in any unit)
      final List<PlaylistActivityItem> unassignedActItems = [];
      for (final a in activities) {
        if ((a.moduleId ?? '').isEmpty && (a.unitId ?? '').isEmpty && addedActIds.add(a.id)) {
          const mId = '__general_chapter__';
          final mTitle = AppHelper.translate('general_materials_chapter');

          final actNumber = ordered.length + 1;
          final item = PlaylistActivityItem(
            activity: a,
            moduleId: mId,
            moduleTitle: mTitle,
            unitId: '',
            unitTitle: '',
            globalIndex: ordered.length,
            compactBadgeNumber: '$actNumber',
          );
          ordered.add(item);
          unassignedActItems.add(item);
        }
      }

      if (unassignedUnitNodes.isNotEmpty || unassignedActItems.isNotEmpty) {
        chapters.add(
          PlaylistChapterNode(
            id: '__general_chapter__',
            title: AppHelper.translate('general_materials_chapter'),
            briefDescription: AppHelper.translate('general_materials_chapter_desc'),
            order: 9999,
            units: unassignedUnitNodes,
            directActivities: unassignedActItems,
          ),
        );
      }

      playlist.assignAll(ordered);
      playlistChapters.assignAll(chapters);

      if (expandedChapterIds.isEmpty) {
        expandedChapterIds.assignAll(chapters.map((c) => c.id));
      }
      if (expandedUnitIds.isEmpty) {
        expandedUnitIds.assignAll(
          chapters.expand((c) => c.units.map((u) => u.id)),
        );
      }
    } catch (e) {
      debugPrint('Error building curriculum playlist: $e');
    }
  }

  void _resetAndStartTracking() {
    _startTime = null;
    _timeSpentSeconds = 0;
    final currentAct = activity.value;
    if (currentAct == null) return;
    if (_isActivityLockedForCurrentUser(currentAct)) return;

    if (currentAct.type != ActivityType.quiz && currentAct.type != ActivityType.assignmentGrader && currentAct.type != ActivityType.task) {
      if (_isStudent) {
        _startTime = DateTime.now();
      }
    }
  }

  Future<void> _commitCurrentActivityProgress({
    bool forceComplete = false,
  }) async {
    final currentAct = activity.value;
    if (currentAct == null || !_isStudent) return;
    if (_isActivityLockedForCurrentUser(currentAct)) return;
    if (_startTime == null && !forceComplete) return;

    final currentTime = DateTime.now();
    final timeSpent = _startTime != null ? currentTime.difference(_startTime!).inSeconds : minimumDuration;
    _timeSpentSeconds += timeSpent;

    final relationId = '${userController.userData.value!.id}_${widget.studyProgramId}';
    final relationRef = firestoreRefs.studentStudyProgramRelationRef.doc(relationId);
    final relationDoc = await relationRef.get();

    final bool isNowLearned = forceComplete || (_timeSpentSeconds >= minimumDuration);
    if (isNowLearned) {
      learnedIds.add(currentAct.id);
    }

    StudentStudyProgramRelation relation;
    if (relationDoc.exists) {
      relation = StudentStudyProgramRelation.fromFirestore(relationDoc);
      final existingProgressIndex = relation.activityProgress.indexWhere((progress) => progress.activityId == currentAct.id);

      List<ActivityProgress> updatedProgress = List.from(relation.activityProgress);
      if (existingProgressIndex >= 0) {
        final existingProgress = updatedProgress[existingProgressIndex];
        final newTotalTime = existingProgress.totalTimeSpentSeconds + timeSpent;
        final learnedFlag = existingProgress.isLearned || forceComplete || newTotalTime >= minimumDuration;
        if (learnedFlag) learnedIds.add(currentAct.id);

        updatedProgress[existingProgressIndex] = ActivityProgress(
          activityId: currentAct.id,
          firstAccessedAt: existingProgress.firstAccessedAt,
          lastAccessedAt: Timestamp.now(),
          totalTimeSpentSeconds: newTotalTime,
          isLearned: learnedFlag,
        );
      } else {
        updatedProgress.add(
          ActivityProgress(
            activityId: currentAct.id,
            firstAccessedAt: Timestamp.fromDate(_startTime ?? DateTime.now()),
            lastAccessedAt: Timestamp.now(),
            totalTimeSpentSeconds: timeSpent,
            isLearned: isNowLearned,
          ),
        );
      }

      relation = relation.copyWith(
        activityProgress: updatedProgress,
        updatedAt: Timestamp.now(),
      );
    } else {
      relation = StudentStudyProgramRelation(
        id: relationId,
        studentId: userController.userData.value!.id!,
        studyProgramId: widget.studyProgramId,
        classroomId: widget.classroomId,
        activityProgress: [
          ActivityProgress(
            activityId: currentAct.id,
            firstAccessedAt: Timestamp.fromDate(_startTime ?? DateTime.now()),
            lastAccessedAt: Timestamp.now(),
            totalTimeSpentSeconds: timeSpent,
            isLearned: isNowLearned,
          ),
        ],
        createdAt: Timestamp.now(),
        updatedAt: Timestamp.now(),
      );
    }

    await relationRef.set(relation.toFirestore());
  }

  // --- EPUB-STYLE ACTIVITY SWITCHING WITH STRICT LOCK PROTECTION ---
  Future<void> _switchToActivityIndex(int newIdx) async {
    _closeSpeedDial();
    if (newIdx < 0 || newIdx >= playlist.length) return;
    if (newIdx == currentIndex.value) return;

    final targetItem = playlist[newIdx];
    final targetAct = targetItem.activity;
    if (_isActivityLockedForCurrentUser(targetAct)) {
      AppSnackbar.warning(context, AppHelper.translate('activity_locked'));
      return;
    }

    await _commitCurrentActivityProgress();

    setState(() {
      _slideDirection = newIdx > currentIndex.value ? 1 : -1;
      currentIndex.value = newIdx;
      activity.value = targetAct;
      _ensureActiveChapterAndUnitExpanded(targetItem);
    });

    _resetAndStartTracking();
  }

  void _goNextActivity() {
    if (currentIndex.value < playlist.length - 1) {
      _switchToActivityIndex(currentIndex.value + 1);
    }
  }

  void _goPrevActivity() {
    if (currentIndex.value > 0) {
      _switchToActivityIndex(currentIndex.value - 1);
    }
  }

  bool get _canDirectBodySwipe {
    final t = activity.value?.type;
    return t != ActivityType.whiteboard && t != ActivityType.slideDeck && t != ActivityType.readingMaterial;
  }

  void _onEpubDragStart(DragStartDetails details) {
    _closeSpeedDial();
    setState(() {
      _dragDeltaX = 0.0;
    });
  }

  void _onEpubDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragDeltaX = (_dragDeltaX + details.delta.dx).clamp(-220.0, 220.0);
    });
  }

  void _onEpubDragEnd(DragEndDetails details) {
    final vx = details.primaryVelocity ?? 0.0;
    final delta = _dragDeltaX;
    setState(() {
      _dragDeltaX = 0.0;
    });

    if (delta < -75 || vx < -550) {
      _goNextActivity();
    } else if (delta > 75 || vx > 550) {
      _goPrevActivity();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
          () {
        if (firstLoading.value) {
          return Scaffold(
            backgroundColor: _cardBg,
            body: const Center(child: LoadingAnimationWidget()),
          );
        }
        if (authorizedAccess.value == false) {
          return Scaffold(
            backgroundColor: _cardBg,
            body: const UnauthorizedWidget(),
          );
        }
        if (activity.value == null) {
          return Scaffold(
            backgroundColor: _cardBg,
            body: Center(
              child: Text(
                AppHelper.translate('data_not_exist').toSentenceCase(),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          );
        }

        // Strict Lock Guard: If a student lands on a locked activity by any means, block access immediately!
        if (_isActivityLockedForCurrentUser(activity.value)) {
          return _buildLockedActivityGuardScreen(context);
        }

        final hasPlaylist = playlist.length > 1 || playlistChapters.isNotEmpty;
        final dragRatio = (_dragDeltaX / 220.0).clamp(-1.0, 1.0);

        return Scaffold(
          backgroundColor: _scaffoldBg,
          body: Stack(
            children: [
              // 1. Unified Seamless Column: Single Top Header + Full-Screen Activity Content
              Positioned.fill(
                child: Column(
                  children: [
                    // Single Unified Futuristic Header across ALL activity categories
                    _buildUnifiedSeamlessHeader(context, hasPlaylist),

                    // Seamless Activity Content Body (Zero Individual AppBars!)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onHorizontalDragStart: (playlist.length > 1 && _canDirectBodySwipe) ? _onEpubDragStart : null,
                        onHorizontalDragUpdate: (playlist.length > 1 && _canDirectBodySwipe) ? _onEpubDragUpdate : null,
                        onHorizontalDragEnd: (playlist.length > 1 && _canDirectBodySwipe) ? _onEpubDragEnd : null,
                        child: AnimatedContainer(
                          duration: _dragDeltaX == 0 ? const Duration(milliseconds: 220) : Duration.zero,
                          curve: Curves.easeOutCubic,
                          transformAlignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.001)
                            ..translate(_dragDeltaX * 0.18, 0.0)
                            ..rotateY(-dragRatio * 0.08),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 380),
                            switchInCurve: Curves.easeOutQuart,
                            switchOutCurve: Curves.easeInQuart,
                            transitionBuilder: (child, animation) {
                              final isIncoming = child.key == ValueKey<String>(activity.value!.id);
                              final dir = isIncoming ? _slideDirection : -_slideDirection;
                              final offsetTween = Tween<Offset>(
                                begin: Offset(dir * 0.16, 0.0),
                                end: Offset.zero,
                              );
                              return AnimatedBuilder(
                                animation: animation,
                                builder: (context, _) {
                                  final rotY = (1.0 - animation.value) * (dir * 0.14);
                                  return Opacity(
                                    opacity: animation.value.clamp(0.0, 1.0),
                                    child: Transform(
                                      alignment: dir > 0 ? Alignment.centerRight : Alignment.centerLeft,
                                      transform: Matrix4.identity()
                                        ..setEntry(3, 2, 0.0012)
                                        ..rotateY(rotY),
                                      child: SlideTransition(
                                        position: offsetTween.animate(animation),
                                        child: child,
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                            child: KeyedSubtree(
                              key: ValueKey<String>(activity.value!.id),
                              child: buildActivity(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Subtle Edge-Swipe Zones for Canvas Activities (PDF, SlideDeck, Whiteboard)
              if (playlist.length > 1 && !_canDirectBodySwipe) ...[
                Positioned(
                  left: 0,
                  top: 90,
                  bottom: 90,
                  width: 22,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragStart: _onEpubDragStart,
                    onHorizontalDragUpdate: _onEpubDragUpdate,
                    onHorizontalDragEnd: _onEpubDragEnd,
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 90,
                  bottom: 90,
                  width: 22,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragStart: _onEpubDragStart,
                    onHorizontalDragUpdate: _onEpubDragUpdate,
                    onHorizontalDragEnd: _onEpubDragEnd,
                  ),
                ),
              ],

              // 3. Live EPUB Page-Turn Edge Pull Indicator (Appears while swiping!)
              if (playlist.length > 1 && _dragDeltaX.abs() > 14) _buildEpubSwipeEdgeIndicator(),

              // 4. Scrim Overlay when Futuristic Speed Dial is Open
              if (_isSpeedDialOpen.value)
                Positioned.fill(
                  child: GestureDetector(
                    onTap: _closeSpeedDial,
                    child: Container(
                      color: Colors.black.withOpacity(_isDark ? 0.45 : 0.25),
                    ),
                  ),
                ),

              // 5. Futuristic Speed Dial Menu & Orb (Bottom-Right)
              if (hasPlaylist)
                Positioned(
                  right: 16,
                  bottom: 18,
                  child: SafeArea(
                    top: false,
                    child: _buildFuturisticSpeedDial(context),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  // =====================================================================
  // UNIFIED SEAMLESS TOP HEADER (CENTRALIZED BACK + CHAPTER/UNIT + EDIT + EPUB PILL)
  // =====================================================================
  Widget _buildUnifiedSeamlessHeader(BuildContext context, bool hasPlaylist) {
    final currentAct = activity.value!;
    final idx = currentIndex.value;
    final total = playlist.length;
    final currentItem = (idx >= 0 && idx < total) ? playlist[idx] : null;
    final typeStr = Activity.activityTypeString(currentAct.type) ?? 'textLesson';
    final meta = _getActivityVisuals(typeStr);
    final Color accentColor = meta['color'] as Color;
    final String categoryLabel = meta['label'] as String;
    final isDone = _isActivityCompleted(currentAct);
    final isMissing = _isActivityMissingForStudent(currentAct);

    return GestureDetector(
      onHorizontalDragEnd: playlist.length > 1
          ? (details) {
        final vx = details.primaryVelocity ?? 0.0;
        if (vx < -220) {
          _goNextActivity();
        } else if (vx > 220) {
          _goPrevActivity();
        }
      }
          : null,
      child: Container(
        decoration: BoxDecoration(
          color: _cardBg.withOpacity(_isDark ? 0.94 : 0.98),
          border: Border(
            bottom: BorderSide(color: _borderColor, width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(_isDark ? 0.2 : 0.03),
              blurRadius: 12,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    // Centralized Back Button
                    InkWell(
                      onTap: () => Navigator.of(context).maybePop(),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Icon(
                          Remix.arrow_left_s_line,
                          size: 20,
                          color: _textMain,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Category Icon Orb with Compact Unit Badge
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          padding: const EdgeInsets.all(7.5),
                          decoration: BoxDecoration(
                            color: accentColor.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: accentColor.withOpacity(0.3),
                            ),
                          ),
                          child: SvgPicture.asset(
                            'assets/images/vector/${meta['icon']}',
                            colorFilter: ColorFilter.mode(
                              accentColor,
                              BlendMode.srcIn,
                            ),
                          ),
                        ),
                        if (currentItem != null && currentItem.compactBadgeNumber.isNotEmpty)
                          Positioned(
                            right: -4,
                            bottom: -3,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: isDone ? const Color(0xFF10B981) : (isMissing ? const Color(0xFFF43F5E) : accentColor),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: _cardBg,
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                currentItem.compactBadgeNumber,
                                style: const TextStyle(
                                  fontSize: 7.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 10),

                    // Category Badge + Chapter/Unit Breadcrumb + Activity Title
                    Expanded(
                      child: InkWell(
                        onTap: hasPlaylist ? () => _showPlaylistBottomSheet(context) : null,
                        borderRadius: BorderRadius.circular(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accentColor.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    categoryLabel.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.6,
                                      color: accentColor,
                                    ),
                                  ),
                                ),
                                if (isDone || isMissing) ...[
                                  const SizedBox(width: 5),
                                  GestureDetector(
                                    onTap: () => _showActivityStatusExplanationDialog(
                                      context,
                                      currentAct,
                                    ),
                                    child: Icon(
                                      isDone
                                          ? Remix.checkbox_circle_fill
                                          : Remix.error_warning_fill,
                                      size: 13,
                                      color: isDone
                                          ? const Color(0xFF10B981)
                                          : const Color(0xFFF43F5E),
                                    ),
                                  ),
                                ],
                                if (currentItem != null && currentItem.moduleTitle.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Icon(
                                    Remix.folder_2_line,
                                    size: 10.5,
                                    color: _textSub,
                                  ),
                                  const SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      currentItem.unitTitle.isNotEmpty ? '${currentItem.moduleTitle} › ${currentItem.unitTitle}' : currentItem.moduleTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: _textSub,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              currentAct.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isDone ? FontWeight.w400 : FontWeight.w700,
                                color: _textMain,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Direct Edit Activity Form Button for Author Teacher or Admin
                    if (_canEditProgram) ...[
                      const SizedBox(width: 6),
                      Tooltip(
                        message: AppHelper.translate('edit'),
                        child: InkWell(
                          onTap: () => _openEditActivityForm(currentAct),
                          borderRadius: BorderRadius.circular(11),
                          child: Container(
                            padding: const EdgeInsets.all(7.5),
                            decoration: BoxDecoration(
                              color: _primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: _primary.withOpacity(0.28),
                              ),
                            ),
                            child: Icon(
                              Remix.edit_2_line,
                              size: 15,
                              color: _primary,
                            ),
                          ),
                        ),
                      ),
                    ],

                    // Right EPUB Page Indicator & Playlist Drawer Trigger
                    if (hasPlaylist) ...[
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () => _showPlaylistBottomSheet(context),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: (isDone ? const Color(0xFF10B981) : (isMissing ? const Color(0xFFF43F5E) : accentColor)).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: (isDone ? const Color(0xFF10B981) : (isMissing ? const Color(0xFFF43F5E) : accentColor)).withOpacity(0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isDone) ...[
                                const Icon(
                                  Remix.checkbox_circle_fill,
                                  size: 13,
                                  color: Color(0xFF10B981),
                                ),
                                const SizedBox(width: 4),
                              ] else if (isMissing) ...[
                                const Icon(
                                  Remix.error_warning_fill,
                                  size: 13,
                                  color: Color(0xFFF43F5E),
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                total > 0 ? '${idx + 1}/$total' : '1/1',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDone ? const Color(0xFF10B981) : (isMissing ? const Color(0xFFF43F5E) : accentColor),
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Remix.node_tree,
                                size: 13,
                                color: isDone ? const Color(0xFF10B981) : (isMissing ? const Color(0xFFF43F5E) : accentColor),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (total > 0)
                LinearProgressIndicator(
                  value: (idx + 1) / total,
                  minHeight: 2.5,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    (isDone ? const Color(0xFF10B981) : (isMissing ? const Color(0xFFF43F5E) : accentColor)).withOpacity(0.85),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================================
  // STRICT LOCKED ACTIVITY GUARD SCREEN (BLOCKS STUDENT ACCESS)
  // =====================================================================
  Widget _buildLockedActivityGuardScreen(BuildContext context) {
    final nextUnlockedIdx = playlist.indexWhere(
          (item) => !_isActivityLockedForCurrentUser(item.activity),
    );

    return Scaffold(
      backgroundColor: _scaffoldBg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFFF43F5E).withOpacity(0.35),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF43F5E).withOpacity(0.1),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF43F5E).withOpacity(0.12),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFF43F5E).withOpacity(0.35),
                        ),
                      ),
                      child: const Icon(
                        Remix.lock_2_fill,
                        size: 28,
                        color: Color(0xFFF43F5E),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      AppHelper.translate('activity_locked').toTitleCase(),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: _textMain,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      activity.value?.title ?? '',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _textSub,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(Remix.arrow_left_line, size: 16),
                            label: Text(AppHelper.translate('back')),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _textMain,
                              side: BorderSide(color: _borderColor),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        if (nextUnlockedIdx >= 0) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _switchToActivityIndex(nextUnlockedIdx),
                              icon: const Icon(
                                Remix.play_fill,
                                size: 16,
                                color: Colors.white,
                              ),
                              label: Text(
                                AppHelper.translate('open').toTitleCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _primary,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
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
          ),
        ),
      ),
    );
  }

  // =====================================================================
  // LIVE EPUB PAGE-TURN EDGE INDICATOR WHILE SWIPING
  // =====================================================================
  Widget _buildEpubSwipeEdgeIndicator() {
    final isSwipingNext = _dragDeltaX < 0;
    final targetIdx = isSwipingNext ? currentIndex.value + 1 : currentIndex.value - 1;
    final hasTarget = targetIdx >= 0 && targetIdx < playlist.length;
    final PlaylistActivityItem? targetItem = hasTarget ? playlist[targetIdx] : null;
    final bool isTargetLocked = _isActivityLockedForCurrentUser(targetItem?.activity);
    final double pullProgress = (_dragDeltaX.abs() / 85.0).clamp(0.0, 1.0);

    final Color pillColor = !hasTarget ? Colors.grey : (isTargetLocked ? const Color(0xFFF43F5E) : _primary);

    return Positioned(
      top: MediaQuery.of(context).size.height * 0.42,
      left: isSwipingNext ? null : 12,
      right: isSwipingNext ? 12 : null,
      child: IgnorePointer(
        child: Opacity(
          opacity: pullProgress,
          child: Transform.scale(
            scale: 0.88 + (0.12 * pullProgress),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 210),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: _cardBg.withOpacity(0.96),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: pillColor.withOpacity(0.55),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: pillColor.withOpacity(0.22),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isSwipingNext) ...[
                    Icon(
                      isTargetLocked ? Remix.lock_2_fill : EvaIcons.arrowIosBack,
                      size: 16,
                      color: pillColor,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Column(
                      crossAxisAlignment: isSwipingNext ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          !hasTarget ? AppHelper.translate('end_of_playlist').toUpperCase() : (isTargetLocked ? AppHelper.translate('locked').toUpperCase() : '${AppHelper.translate("page_label").toUpperCase()} ${targetIdx + 1} / ${playlist.length}'),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: pillColor,
                          ),
                        ),
                        if (targetItem != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            targetItem.activity.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _textMain,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (isSwipingNext) ...[
                    const SizedBox(width: 8),
                    Icon(
                      isTargetLocked ? Remix.lock_2_fill : EvaIcons.arrowIosForward,
                      size: 16,
                      color: pillColor,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =====================================================================
  // FUTURISTIC SPEED DIAL MENU & ORB (EPUB QUICK NAVIGATION)
  // =====================================================================
  Widget _buildFuturisticSpeedDial(BuildContext context) {
    final idx = currentIndex.value;
    final total = playlist.length;
    final hasPrev = idx > 0;
    final hasNext = idx < total - 1;
    final nextItem = hasNext ? playlist[idx + 1] : null;
    final prevItem = hasPrev ? playlist[idx - 1] : null;
    final isNextLocked = _isActivityLockedForCurrentUser(nextItem?.activity);
    final isPrevLocked = _isActivityLockedForCurrentUser(prevItem?.activity);

    final currentAct = activity.value;
    final isDone = currentAct != null && _isActivityCompleted(currentAct);
    final doneTotal = _completedActivitiesCount;
    final typeStr = Activity.activityTypeString(currentAct?.type) ?? 'textLesson';
    final meta = _getActivityVisuals(typeStr);
    final Color accentColor = meta['color'] as Color;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizeTransition(
          sizeFactor: _speedDialAnimation,
          axisAlignment: 1.0,
          child: FadeTransition(
            opacity: _speedDialAnimation,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _buildSpeedDialActionTile(
                    icon: Remix.node_tree,
                    label: AppHelper.translate('learning_playlist'),
                    subtitle: '${playlistChapters.length} ${AppHelper.translate("chapters_bab")} • $_totalUnitsInPlaylist ${AppHelper.translate("units_short")} • $doneTotal/$total ${_isStudent ? AppHelper.translate("completed") : AppHelper.translate("class_finished")}',
                    color: _primary,
                    onTap: () {
                      _closeSpeedDial();
                      _showPlaylistBottomSheet(context);
                    },
                  ),
                  const SizedBox(height: 8),
                  if (_canEditProgram && currentAct != null) ...[
                    _buildSpeedDialActionTile(
                      icon: Remix.edit_2_line,
                      label: '${AppHelper.translate("edit")}: ${currentAct.title}',
                      subtitle: categoryLabelForType(currentAct.type),
                      color: const Color(0xFF8B5CF6),
                      onTap: () => _openEditActivityForm(currentAct),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (hasNext) ...[
                    _buildSpeedDialActionTile(
                      icon: isNextLocked ? Remix.lock_2_fill : Remix.skip_forward_fill,
                      label: isNextLocked ? '${AppHelper.translate("locked")}: ${nextItem!.activity.title}' : '${AppHelper.translate("next_activity")}: ${nextItem!.activity.title}',
                      subtitle: '${AppHelper.translate("page_label")} ${idx + 2} / $total',
                      color: isNextLocked ? const Color(0xFFF43F5E) : const Color(0xFF10B981),
                      onTap: _goNextActivity,
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (hasPrev) ...[
                    _buildSpeedDialActionTile(
                      icon: isPrevLocked ? Remix.lock_2_fill : Remix.skip_back_fill,
                      label: isPrevLocked ? '${AppHelper.translate("locked")}: ${prevItem!.activity.title}' : '${AppHelper.translate("prev_activity")}: ${prevItem!.activity.title}',
                      subtitle: '${AppHelper.translate("page_label")} $idx / $total',
                      color: isPrevLocked ? const Color(0xFFF43F5E) : accentColor,
                      onTap: _goPrevActivity,
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (_isStudent && !isDone && currentAct != null && currentAct.type != ActivityType.quiz && currentAct.type != ActivityType.task && currentAct.type != ActivityType.assignmentGrader) ...[
                    _buildSpeedDialActionTile(
                      icon: Remix.checkbox_circle_fill,
                      label: AppHelper.translate('done_label'),
                      subtitle: AppHelper.translate(
                        'tap_to_finish_or_continue',
                      ),
                      color: const Color(0xFF10B981),
                      onTap: () async {
                        _closeSpeedDial();
                        await _commitCurrentActivityProgress(
                          forceComplete: true,
                        );
                        if (hasNext && !isNextLocked) {
                          _goNextActivity();
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                  _buildSpeedDialActionTile(
                    icon: Remix.arrow_go_back_line,
                    label: AppHelper.translate('back'),
                    subtitle: studyProgram.value?.name ?? AppHelper.translate('curriculum'),
                    color: _textSub,
                    onTap: () {
                      _closeSpeedDial();
                      Navigator.of(context).maybePop();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        GestureDetector(
          onTap: _toggleSpeedDial,
          onHorizontalDragEnd: (details) {
            final vx = details.primaryVelocity ?? 0.0;
            if (vx < -220) {
              _goNextActivity();
            } else if (vx > 220) {
              _goPrevActivity();
            }
          },
          child: AnimatedBuilder(
            animation: _pulseController,
            builder: (context, child) {
              return Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: _cardBg.withOpacity(_isDark ? 0.94 : 0.96),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: (isDone ? const Color(0xFF10B981) : accentColor).withOpacity(0.55),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (isDone ? const Color(0xFF10B981) : accentColor).withOpacity(_isDark ? 0.28 : 0.16),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: child,
              );
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isDone)
                  const Icon(
                    Remix.checkbox_circle_fill,
                    size: 16,
                    color: Color(0xFF10B981),
                  )
                else
                  Icon(
                    _isSpeedDialOpen.value ? Remix.close_line : Remix.compass_discover_line,
                    size: 17,
                    color: accentColor,
                  ),
                const SizedBox(width: 7),
                Text(
                  total > 0 ? '${idx + 1} / $total' : '1 / 1',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _textMain,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  _isSpeedDialOpen.value ? EvaIcons.chevronDown : EvaIcons.chevronUp,
                  size: 14,
                  color: _textSub,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String categoryLabelForType(ActivityType? type) {
    final typeStr = Activity.activityTypeString(type) ?? 'task';
    return (_getActivityVisuals(typeStr)['label'] as String?) ?? AppHelper.translate('activity');
  }

  Widget _buildSpeedDialActionTile({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 280),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: _cardBg.withOpacity(0.96),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: color.withOpacity(0.35),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(_isDark ? 0.3 : 0.08),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _textMain,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        color: _textSub,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================================
  // HIERARCHICAL PLAYLIST DRAWER (CHAPTER NODES -> UNIT NODES -> ACTIVITIES)
  // =====================================================================
  void _showPlaylistBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return FractionallySizedBox(
          heightFactor: 0.80,
          child: Obx(
                () {
              final totalActs = playlist.length;
              final doneActs = _completedActivitiesCount;
              final overallProgress = totalActs > 0 ? (doneActs / totalActs).clamp(0.0, 1.0) : 0.0;
              final percentInt = (overallProgress * 100).toInt();
              final allExpanded = expandedChapterIds.length >= playlistChapters.length && expandedUnitIds.length >= _totalUnitsInPlaylist;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag Handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(top: 12, bottom: 12),
                      decoration: BoxDecoration(
                        color: _borderColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),

                  // Top Header: Program Title + Edit Study Program + Expand/Collapse All
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                _primary.withOpacity(0.18),
                                const Color(0xFF06B6D4).withOpacity(0.14),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _primary.withOpacity(0.3),
                            ),
                          ),
                          child: Icon(
                            Remix.node_tree,
                            color: _primary,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                studyProgram.value?.name ?? AppHelper.translate('learning_playlist'),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: _textMain,
                                  letterSpacing: -0.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _buildHeaderTelemetryBadge(
                                    icon: Remix.folder_2_line,
                                    text: '${playlistChapters.length} ${AppHelper.translate("chapters_bab")}',
                                    color: _primary,
                                  ),
                                  _buildHeaderTelemetryBadge(
                                    icon: Remix.git_branch_line,
                                    text: '$_totalUnitsInPlaylist ${AppHelper.translate("units_short")}',
                                    color: const Color(0xFF06B6D4),
                                  ),
                                  _buildHeaderTelemetryBadge(
                                    icon: Remix.play_list_2_line,
                                    text: '$totalActs ${AppHelper.translate("activities")}',
                                    color: const Color(0xFF10B981),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (_canEditProgram) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: AppHelper.translate('edit_study_program'),
                            child: InkWell(
                              onTap: () {
                                Navigator.pop(ctx);
                                _openEditStudyProgramForm();
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: _primary.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _primary.withOpacity(0.28),
                                  ),
                                ),
                                child: Icon(
                                  Remix.edit_2_line,
                                  size: 14,
                                  color: _primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Tooltip(
                            message: AppHelper.translate('manage_curriculum'),
                            child: InkWell(
                              onTap: () {
                                Navigator.pop(ctx);
                                _openManageCurriculumScreen();
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF06B6D4).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFF06B6D4).withOpacity(0.28),
                                  ),
                                ),
                                child: const Icon(
                                  Remix.settings_4_line,
                                  size: 14,
                                  color: Color(0xFF06B6D4),
                                ),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        // Expand / Collapse All Toggle Button
                        InkWell(
                          onTap: () {
                            if (allExpanded) {
                              expandedChapterIds.clear();
                              expandedUnitIds.clear();
                            } else {
                              expandedChapterIds.assignAll(
                                playlistChapters.map((c) => c.id),
                              );
                              expandedUnitIds.assignAll(
                                playlistChapters.expand(
                                      (c) => c.units.map((u) => u.id),
                                ),
                              );
                            }
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: _scaffoldBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _borderColor),
                            ),
                            child: Icon(
                              allExpanded ? Remix.ri_collapse_diagonal_line : Remix.expand_up_down_line,
                              size: 14,
                              color: _textMain,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Role-Aware Progress Bar (Student Progress vs Teacher/Admin Class Progress)
                  if (totalActs > 0) ...[
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: _scaffoldBg.withOpacity(0.65),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _borderColor),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      _isStudent ? Remix.user_star_line : Remix.bar_chart_box_line,
                                      size: 13,
                                      color: _isStudent ? _primary : const Color(0xFF10B981),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      (_isStudent
                                          ? AppHelper.translate(
                                        'your_progress',
                                      )
                                          : AppHelper.translate(
                                        'class_average_completion',
                                      ))
                                          .toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5,
                                        color: _isStudent ? _primary : const Color(0xFF10B981),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '$percentInt% • $doneActs/$totalActs ${_isStudent ? AppHelper.translate("completed") : AppHelper.translate("class_finished")}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: _textMain,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: overallProgress,
                                minHeight: 5.5,
                                backgroundColor: _borderColor,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  _isStudent ? _primary : const Color(0xFF10B981),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),
                  Divider(height: 1, color: _borderColor),

                  // Hierarchical Tree: Chapter Nodes -> Unit Nodes -> Activity Items
                  Expanded(
                    child: playlistChapters.isEmpty
                        ? Center(
                      child: Text(
                        AppHelper.translate('no_curriculum_items'),
                        style: TextStyle(
                          fontSize: 12,
                          color: _textSub,
                        ),
                      ),
                    )
                        : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      physics: const BouncingScrollPhysics(),
                      itemCount: playlistChapters.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, chapterIdx) {
                        final chapter = playlistChapters[chapterIdx];
                        return _buildPlaylistChapterNodeCard(
                          context: context,
                          sheetContext: ctx,
                          chapter: chapter,
                          chapterIndex: chapterIdx,
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildHeaderTelemetryBadge({
    required IconData icon,
    required String text,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 3.5),
          Text(
            text,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // LEVEL 1: CHAPTER (MODULE) NODE CARD
  Widget _buildPlaylistChapterNodeCard({
    required BuildContext context,
    required BuildContext sheetContext,
    required PlaylistChapterNode chapter,
    required int chapterIndex,
  }) {
    final isExpanded = expandedChapterIds.contains(chapter.id);
    final chapterActs = chapter.allActivities;
    final doneCount = chapterActs.where((item) => _isActivityCompleted(item.activity)).length;
    final missingCount = chapterActs.where((item) => _isActivityMissingForStudent(item.activity)).length;
    final chapPercent = chapterActs.isNotEmpty ? ((doneCount / chapterActs.length) * 100).toInt() : 0;
    final containsActive = chapterActs.any(
          (item) => item.activity.id == activity.value?.id,
    );
    final chapterNum = (chapterIndex + 1).toString().padLeft(2, '0');
    final isEditableChapter = _canEditProgram && chapter.id != '__general_chapter__';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: containsActive ? _primary.withOpacity(_isDark ? 0.08 : 0.04) : _scaffoldBg.withOpacity(_isDark ? 0.45 : 0.65),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: missingCount > 0 ? const Color(0xFFF43F5E).withOpacity(0.45) : (containsActive ? _primary.withOpacity(0.55) : _borderColor),
          width: containsActive ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Chapter Node Header
          InkWell(
            onTap: () {
              if (isExpanded) {
                expandedChapterIds.remove(chapter.id);
              } else {
                expandedChapterIds.add(chapter.id);
              }
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  // Chapter Icon with Compact Number Badge (Not side-by-side!)
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: containsActive ? _primary : _primary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Remix.folder_2_fill,
                          size: 16,
                          color: containsActive ? Colors.white : _primary,
                        ),
                      ),
                      Positioned(
                        right: -4,
                        bottom: -3,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4.5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: containsActive ? const Color(0xFF10B981) : _primary,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: _cardBg, width: 1.2),
                          ),
                          child: Text(
                            chapterNum,
                            style: const TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),

                  // Chapter Title & Unit/Activity Counters
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          chapter.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _textMain,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${chapter.units.length} ${AppHelper.translate("units_short")} • ${chapterActs.length} ${AppHelper.translate("activities")}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _textSub,
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (missingCount > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF43F5E).withOpacity(0.14),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Remix.error_warning_fill,
                            size: 11,
                            color: Color(0xFFF43F5E),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '$missingCount',
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFF43F5E),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 5),
                  ],

                  // Chapter Progress Badge
                  if (chapterActs.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7.5,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: (doneCount == chapterActs.length ? const Color(0xFF10B981) : _primary).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$chapPercent% ($doneCount/${chapterActs.length})',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: doneCount == chapterActs.length ? const Color(0xFF10B981) : _primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],

                  if (isEditableChapter) ...[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: AppHelper.translate('edit'),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _openEditChapterForm(chapter.id);
                      },
                      icon: Icon(
                        Remix.edit_2_line,
                        size: 14,
                        color: _primary,
                      ),
                    ),
                  ],

                  Icon(
                    isExpanded ? EvaIcons.chevronUp : EvaIcons.chevronDown,
                    size: 18,
                    color: _textSub,
                  ),
                ],
              ),
            ),
          ),

          // Expanded Chapter Children: Unit Nodes + Direct Chapter Activities
          if (isExpanded) ...[
            Divider(height: 1, color: _borderColor),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: (chapter.units.isEmpty && chapter.directActivities.isEmpty)
                  ? Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 6,
                ),
                child: Text(
                  AppHelper.translate('no_activities_in_chapter'),
                  style: TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: _textSub,
                  ),
                ),
              )
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // LEVEL 2: UNIT (LEARNING UNIT) NODES
                  for (int uIdx = 0; uIdx < chapter.units.length; uIdx++) ...[
                    if (uIdx > 0) const SizedBox(height: 10),
                    _buildPlaylistUnitNodeSection(
                      context: context,
                      sheetContext: sheetContext,
                      chapterIndex: chapterIndex,
                      unit: chapter.units[uIdx],
                      unitIndex: uIdx,
                    ),
                  ],

                  // DIRECT CHAPTER ACTIVITIES
                  if (chapter.directActivities.isNotEmpty) ...[
                    if (chapter.units.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.only(
                          left: 6,
                          bottom: 6,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Remix.flashlight_line,
                              size: 12,
                              color: _textSub,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              AppHelper.translate(
                                'direct_chapter_activities',
                              ).toUpperCase(),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: _textSub,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    for (int aIdx = 0; aIdx < chapter.directActivities.length; aIdx++) ...[
                      if (aIdx > 0) const SizedBox(height: 6),
                      _buildPlaylistActivityTile(
                        context: context,
                        sheetContext: sheetContext,
                        item: chapter.directActivities[aIdx],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // LEVEL 2: UNIT (LEARNING UNIT) NODE SECTION (COMPACT BADGE ON ICON!)
  Widget _buildPlaylistUnitNodeSection({
    required BuildContext context,
    required BuildContext sheetContext,
    required int chapterIndex,
    required PlaylistUnitNode unit,
    required int unitIndex,
  }) {
    final isUnitExpanded = expandedUnitIds.contains(unit.id);
    final unitActs = unit.activities;
    final doneInUnit = unitActs.where((item) => _isActivityCompleted(item.activity)).length;
    final missingInUnit = unitActs.where((item) => _isActivityMissingForStudent(item.activity)).length;
    final containsActive = unitActs.any(
          (item) => item.activity.id == activity.value?.id,
    );
    const Color unitAccent = Color(0xFF06B6D4);

    return Container(
      decoration: BoxDecoration(
        color: _cardBg.withOpacity(_isDark ? 0.75 : 0.92),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: missingInUnit > 0 ? const Color(0xFFF43F5E).withOpacity(0.45) : (containsActive ? unitAccent.withOpacity(0.55) : _borderColor),
          width: containsActive ? 1.2 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Unit Node Header with Compact Unit Badge Overlaid on Icon
          InkWell(
            onTap: () {
              if (isUnitExpanded) {
                expandedUnitIds.remove(unit.id);
              } else {
                expandedUnitIds.add(unit.id);
              }
            },
            borderRadius: BorderRadius.circular(13),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: unitAccent.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Remix.git_branch_line,
                          size: 13.5,
                          color: unitAccent,
                        ),
                      ),
                      Positioned(
                        right: -5,
                        bottom: -3,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 0.8,
                          ),
                          decoration: BoxDecoration(
                            color: unitAccent,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: _cardBg, width: 1.1),
                          ),
                          child: Text(
                            unit.unitNumberBadge,
                            style: const TextStyle(
                              fontSize: 7.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      unit.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _textMain,
                      ),
                    ),
                  ),
                  if (missingInUnit > 0) ...[
                    GestureDetector(
                      onTap: () {
                        final firstMissing = unitActs.firstWhereOrNull(
                              (item) => _isActivityMissingForStudent(item.activity),
                        );
                        if (firstMissing != null) {
                          _showActivityStatusExplanationDialog(
                            context,
                            firstMissing.activity,
                          );
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF43F5E).withOpacity(0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Remix.error_warning_fill,
                          size: 12,
                          color: Color(0xFFF43F5E),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  const SizedBox(width: 4),
                  Text(
                    '$doneInUnit/${unitActs.length}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: doneInUnit == unitActs.length && unitActs.isNotEmpty ? const Color(0xFF10B981) : _textSub,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (_canEditProgram) ...[
                    const SizedBox(width: 2),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 26,
                        minHeight: 26,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: AppHelper.translate('edit'),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _openEditUnitForm(unit.id);
                      },
                      icon: const Icon(
                        Remix.edit_2_line,
                        size: 13,
                        color: unitAccent,
                      ),
                    ),
                  ],
                  const SizedBox(width: 2),
                  Icon(
                    isUnitExpanded ? EvaIcons.chevronUp : EvaIcons.chevronDown,
                    size: 15,
                    color: _textSub,
                  ),
                ],
              ),
            ),
          ),

          // Unit Activities List with Left Tree Line
          if (isUnitExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
              child: unitActs.isEmpty
                  ? Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 4,
                ),
                child: Text(
                  AppHelper.translate('no_activities_in_unit'),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontStyle: FontStyle.italic,
                    color: _textSub,
                  ),
                ),
              )
                  : Container(
                padding: const EdgeInsets.only(left: 10),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: unitAccent.withOpacity(0.35),
                      width: 1.5,
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    for (int aIdx = 0; aIdx < unitActs.length; aIdx++) ...[
                      if (aIdx > 0) const SizedBox(height: 6),
                      _buildPlaylistActivityTile(
                        context: context,
                        sheetContext: sheetContext,
                        item: unitActs[aIdx],
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // LEVEL 3: ACTIVITY NODE TILE (COMPACT UNIT/NUMBER BADGE OVERLAID ON ACTIVITY ICON!)
  Widget _buildPlaylistActivityTile({
    required BuildContext context,
    required BuildContext sheetContext,
    required PlaylistActivityItem item,
  }) {
    final index = item.globalIndex;
    final isCurrent = item.activity.id == activity.value?.id;
    final isDone = _isActivityCompleted(item.activity);
    final isMissing = _isActivityMissingForStudent(item.activity);
    final isLocked = _isActivityLockedForCurrentUser(item.activity);
    final typeStr = Activity.activityTypeString(item.activity.type) ?? 'task';
    final meta = _getActivityVisuals(typeStr);
    final Color c = isLocked ? Colors.grey : (meta['color'] as Color);
    final String catLabel = meta['label'] as String;

    return Opacity(
      opacity: isLocked ? 0.6 : 1.0,
      child: InkWell(
        onTap: () {
          if (isLocked) {
            AppSnackbar.warning(
              context,
              AppHelper.translate('activity_locked'),
            );
            return;
          }
          Navigator.pop(sheetContext);
          _switchToActivityIndex(index);
        },
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8.5),
          decoration: BoxDecoration(
            color: isCurrent
                ? _primary.withOpacity(_isDark ? 0.16 : 0.1)
                : (isMissing
                ? (_isDark ? const Color(0xFF3B1E22) : const Color(0xFFFFF1F2))
                : (isDone
                ? (_isDark ? const Color(0xFF0F2922) : const Color(0xFFF0FDF4))
                : _scaffoldBg.withOpacity(_isDark ? 0.4 : 0.6))),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: isCurrent
                  ? _primary
                  : (isMissing
                  ? const Color(0xFFF43F5E).withOpacity(0.5)
                  : (isDone
                  ? const Color(0xFF10B981).withOpacity(0.45)
                  : _borderColor)),
              width: isCurrent || isMissing ? 1.3 : 1.0,
            ),
          ),
          child: Row(
            children: [
              // Single Compact Activity Icon with Unit/Number Badge Overlaid (Not side-by-side!)
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    padding: const EdgeInsets.all(7.5),
                    decoration: BoxDecoration(
                      color: isCurrent ? _primary.withOpacity(0.18) : c.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (isCurrent ? _primary : c).withOpacity(0.28),
                      ),
                    ),
                    child: SvgPicture.asset(
                      'assets/images/vector/${meta['icon']}',
                      colorFilter: ColorFilter.mode(
                        isCurrent ? _primary : c,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -5,
                    bottom: -3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: isDone
                            ? const Color(0xFF10B981)
                            : (isMissing
                            ? const Color(0xFFF43F5E)
                            : (isCurrent ? _primary : c)),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: _cardBg, width: 1.2),
                      ),
                      child: Text(
                        item.compactBadgeNumber,
                        style: const TextStyle(
                          fontSize: 7.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 11),

              // Activity Title & Category Label (Completed = regular w400, Uncompleted = bold w700)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.activity.title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isDone ? FontWeight.w400 : FontWeight.w700,
                        color: isCurrent
                            ? _primary
                            : (isDone ? _textMain.withOpacity(0.75) : _textMain),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      catLabel,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: isDone ? FontWeight.w400 : FontWeight.w600,
                        color: c,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),

              // Direct Edit Button for Author Teacher or Admin
              if (_canEditProgram) ...[
                IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  padding: EdgeInsets.zero,
                  tooltip: AppHelper.translate('edit'),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _openEditActivityForm(item.activity);
                  },
                  icon: Icon(
                    Remix.edit_2_line,
                    size: 13.5,
                    color: _textSub,
                  ),
                ),
                const SizedBox(width: 2),
              ],

              // Right Clickable Status Icon (Icon-only, opens explanation dialog on tap!)
              InkWell(
                onTap: () => _showActivityStatusExplanationDialog(
                  context,
                  item.activity,
                ),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: (isLocked
                        ? Colors.grey
                        : (isDone
                        ? const Color(0xFF10B981)
                        : (isMissing
                        ? const Color(0xFFF43F5E)
                        : _primary)))
                        .withOpacity(0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isLocked
                        ? Remix.lock_2_fill
                        : (isDone
                        ? Remix.checkbox_circle_fill
                        : (isMissing
                        ? Remix.error_warning_fill
                        : (isCurrent
                        ? Remix.play_circle_fill
                        : Remix.time_line))),
                    size: 14,
                    color: isLocked
                        ? Colors.grey
                        : (isDone
                        ? const Color(0xFF10B981)
                        : (isMissing
                        ? const Color(0xFFF43F5E)
                        : _primary)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> _getActivityVisuals(String type) {
    switch (type) {
      case 'lessonPlan':
        return {
          'color': const Color(0xFF6366F1),
          'icon': 'lesson_plan_icon.svg',
          'label': AppHelper.translate('lesson_plan'),
        };
      case 'textLesson':
        return {
          'color': const Color(0xFF0EA5E9),
          'icon': 'summary_note_icon.svg',
          'label': AppHelper.translate('text_lesson'),
        };
      case 'readingMaterial':
        return {
          'color': const Color(0xFF06B6D4),
          'icon': 'reading_activity_icon.svg',
          'label': AppHelper.translate('reading_material'),
        };
      case 'youtubeVideo':
        return {
          'color': const Color(0xFFF43F5E),
          'icon': 'youtube_icon.svg',
          'label': AppHelper.translate('video_lesson'),
        };
      case 'quiz':
        return {
          'color': const Color(0xFF8B5CF6),
          'icon': 'quiz_maker_icon.svg',
          'label': AppHelper.translate('quiz_activity'),
        };
      case 'task':
        return {
          'color': const Color(0xFF14B8A6),
          'icon': 'task.svg',
          'label': AppHelper.translate('task'),
        };
      case 'slideDeck':
        return {
          'color': const Color(0xFFE56A63),
          'icon': 'slide_deck_icon.svg',
          'label': AppHelper.translate('slide_deck'),
        };
      case 'whiteboard':
        return {
          'color': const Color(0xFF3B82F6),
          'icon': 'whiteboard.svg',
          'label': AppHelper.translate('whiteboard'),
        };
      case 'assignmentGrader':
        return {
          'color': const Color(0xFFF59E0B),
          'icon': 'grading_icon.svg',
          'label': AppHelper.translate('assignment'),
        };
      default:
        return {
          'color': const Color(0xFF6366F1),
          'icon': 'note_icon.svg',
          'label': AppHelper.translate('activity'),
        };
    }
  }

  Widget buildActivity() {
    final currentAct = activity.value!;
    final effectiveClassId = _effectiveClassId;

    switch (currentAct.type) {
      case ActivityType.textLesson:
        return TextLessonDetailScreen(
          activity: currentAct,
          onCompleteLesson: () async {
            await _commitCurrentActivityProgress(forceComplete: true);
            if (currentIndex.value < playlist.length - 1) {
              _goNextActivity();
            } else if (mounted) {
              Navigator.of(context).maybePop();
            }
          },
        );
      case ActivityType.lessonPlan:
        return LessonPlanDetailScreen(activity: currentAct);
      case ActivityType.readingMaterial:
        return ReadingMaterialDetailScreen(activity: currentAct);
      case ActivityType.youtubeVideo:
        return YoutubeVideoDetailScreen(activity: currentAct);
      case ActivityType.slideDeck:
        return SlideDeckDetailScreen(activity: currentAct);
      case ActivityType.assignmentGrader:
        return AssignmentGraderDetailScreen(
          activity: currentAct,
          classroomId: effectiveClassId,
          programId: widget.studyProgramId,
        );
      case ActivityType.whiteboard:
        return WhiteboardDetailScreen(
          activity: currentAct,
          classroomId: effectiveClassId,
          programId: widget.studyProgramId,
        );
      case ActivityType.task:
        return TaskDetailScreen(
          activity: currentAct,
          classroomId: effectiveClassId,
          programId: widget.studyProgramId,
        );
      case ActivityType.quiz:
        return QuizDetailScreen(
          activity: currentAct,
          classroomId: effectiveClassId,
          programId: widget.studyProgramId,
        );
      default:
        return const SizedBox.shrink();
    }
  }
}