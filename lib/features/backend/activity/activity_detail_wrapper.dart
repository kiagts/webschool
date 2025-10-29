import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/Get.dart';
import 'package:skulhub/features/backend/activity/assignment_grader/views/assignment_grader_detail_screen.dart';
import 'package:skulhub/features/backend/activity/reading_material/views/reading_material_detail_screen.dart';
import 'package:skulhub/features/backend/activity/text_lesson/views/text_lesson_detail_screen.dart';
import 'package:skulhub/features/backend/activity/whiteboard/views/whiteboard_detail_screen.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/unauthorized_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/security_service.dart';
import 'package:skulhub/controller/user_controller.dart';

import 'lesson_plan/views/lesson_plan_detail_screen.dart';
import 'quiz/views/quiz_detail_screen.dart';
import 'slide_deck/views/slide_deck_detail_screen.dart';
import 'task/views/task_detail_screen.dart';
import 'youtube_video/views/youtube_video_detail_screen.dart';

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

class _ActivityDetailWrapperState extends State<ActivityDetailWrapper> {
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();
  final UserController userController = Get.find<UserController>();
  final activity = Rxn<Activity>();
  final firstLoading = RxBool(true);
  final authorizedAccess = RxnBool();
  DateTime? _startTime;
  int _timeSpentSeconds = 0;
  int minimumDuration = 30;

  fetchActivity() async {
    final doc = await firestoreRefs.studyProgramRef.doc(widget.studyProgramId).get();
    if (doc.exists) {
      final studyProgramData = StudyProgram.fromFirestore(doc);
      authorizedAccess.value = await SecurityService.ensureAuthorizedAccess(classroomId: widget.classroomId, authorId: studyProgramData.userId);
      if (authorizedAccess.value == false) {
        firstLoading.value = false;
        return;
      }
    }

    activity.value = await FirebaseService.getItemById<Activity>(
      collectionRef: Get.find<FirestoreReferences>().activityRef,
      id: widget.activityId,
      fromFirestore: (doc) => Activity.fromFirebase(doc),
    );

    if (activity.value?.type != ActivityType.quiz && activity.value?.type != ActivityType.assignmentGrader && activity.value?.type != ActivityType.task) {
      _startTrackingTime();
    }

    firstLoading.value = false;
  }

  void _startTrackingTime() {
    if (userController.userData.value?.role == 'student') {
      _startTime = DateTime.now();
    }
  }

  void _updateProgress() async {
    if (_startTime == null || userController.userData.value?.role != 'student') return;

    final currentTime = DateTime.now();
    final timeSpent = currentTime.difference(_startTime!).inSeconds;
    _timeSpentSeconds += timeSpent;

    final relationId = '${userController.userData.value!.id}_${widget.studyProgramId}';
    final relationRef = firestoreRefs.studentStudyProgramRelationRef.doc(relationId);
    final relationDoc = await relationRef.get();

    StudentStudyProgramRelation relation;
    if (relationDoc.exists) {
      relation = StudentStudyProgramRelation.fromFirestore(relationDoc);
      final existingProgressIndex = relation.activityProgress.indexWhere((progress) => progress.activityId == widget.activityId);

      List<ActivityProgress> updatedProgress = List.from(relation.activityProgress);
      if (existingProgressIndex >= 0) {
        final existingProgress = updatedProgress[existingProgressIndex];
        updatedProgress[existingProgressIndex] = ActivityProgress(
          activityId: widget.activityId,
          firstAccessedAt: existingProgress.firstAccessedAt,
          lastAccessedAt: Timestamp.now(),
          totalTimeSpentSeconds: existingProgress.totalTimeSpentSeconds + timeSpent,
          isLearned: (existingProgress.totalTimeSpentSeconds + timeSpent) >= minimumDuration,
        );
      } else {
        updatedProgress.add(
          ActivityProgress(
            activityId: widget.activityId,
            firstAccessedAt: Timestamp.fromDate(_startTime!),
            lastAccessedAt: Timestamp.now(),
            totalTimeSpentSeconds: timeSpent,
            isLearned: timeSpent >= minimumDuration,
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
            activityId: widget.activityId,
            firstAccessedAt: Timestamp.fromDate(_startTime!),
            lastAccessedAt: Timestamp.now(),
            totalTimeSpentSeconds: timeSpent,
            isLearned: timeSpent >= minimumDuration,
          ),
        ],
        createdAt: Timestamp.now(),
        updatedAt: Timestamp.now(),
      );
    }

    await relationRef.set(relation.toFirestore());
    debugPrint('Updated progress for activity ${widget.activityId}: $_timeSpentSeconds seconds');
  }

  @override
  void initState() {
    super.initState();
    fetchActivity();
  }

  @override
  void dispose() {
    _updateProgress();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => firstLoading.value
          ? Scaffold(
              backgroundColor: Theme.of(context).cardColor,
              body: LoadingAnimationWidget(),
            )
          : authorizedAccess.value == false
          ? Scaffold(
              backgroundColor: Theme.of(context).cardColor,
              body: UnauthorizedWidget(),
            )
          : (activity.value == null ? Scaffold(body: emptyData()) : buildActivity()),
    );
  }

  Widget emptyData() => Center(
    child: Text(AppHelper.translate('data_not_exist').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium),
  );

  Widget buildActivity() {
    switch (activity.value?.type) {
      case ActivityType.textLesson:
        return TextLessonDetailScreen(activity: activity.value!);
      case ActivityType.lessonPlan:
        return LessonPlanDetailScreen(activity: activity.value!);
      case ActivityType.readingMaterial:
        return ReadingMaterialDetailScreen(activity: activity.value!);
      case ActivityType.youtubeVideo:
        return YoutubeVideoDetailScreen(activity: activity.value!);
      case ActivityType.slideDeck:
        return SlideDeckDetailScreen(activity: activity.value!);
      case ActivityType.assignmentGrader:
        return AssignmentGraderDetailScreen(activity: activity.value!, classroomId: widget.classroomId, programId: widget.studyProgramId);
      case ActivityType.whiteboard:
        return WhiteboardDetailScreen(activity: activity.value!, classroomId: widget.classroomId, programId: widget.studyProgramId);
      case ActivityType.task:
        return TaskDetailScreen(activity: activity.value!, classroomId: widget.classroomId, programId: widget.studyProgramId);
      case ActivityType.quiz:
        return QuizDetailScreen(activity: activity.value!, classroomId: widget.classroomId, programId: widget.studyProgramId);
      default:
        return SizedBox();
    }
  }
}
