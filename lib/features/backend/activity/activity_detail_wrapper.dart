import 'package:flutter/material.dart';
import 'package:get/Get.dart';
import 'package:skulhub/features/backend/activity/assignment_grader/views/assignment_grader_detail_screen.dart';
import 'package:skulhub/features/backend/activity/reading_material/views/reading_material_detail_screen.dart';
import 'package:skulhub/features/backend/activity/text_lesson/views/text_lesson_detail_screen.dart';
import 'package:skulhub/features/backend/activity/whiteboard/views/whiteboard_detail_screen.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/unauthorized_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/security_service.dart';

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
  final activity = Rxn<Activity>();
  final firstLoading = RxBool(true);
  final authorizedAccess = RxnBool();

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

    firstLoading.value = false;
  }

  @override
  void initState() {
    super.initState();
    fetchActivity();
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
