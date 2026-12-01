import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class TaskReviewController extends GetxController {
  final Activity activity;
  final String classroomId;
  final String programId;
  final TaskSubmission submission;

  TaskReviewController({
    required this.activity,
    required this.classroomId,
    required this.programId,
    required this.submission,
  });

  final UserController userController = Get.find<UserController>();
  final FirestoreReferences firestoreRef = Get.find<FirestoreReferences>();
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxString selectedStatus = 'pending'.obs;
  final RxList<UserModel> students = <UserModel>[].obs;
  final RxList<Map<String, dynamic>> rubrics = <Map<String, dynamic>>[].obs;
  final RxString feedback = ''.obs;
  final TextEditingController feedbackController = TextEditingController();
  final List<TextEditingController> rubricScoreControllers = [];

  @override
  void onInit() {
    super.onInit();
    if (activity.type != ActivityType.task) {
      errorMessage.value = 'Invalid activity type';
      return;
    }
    // Initialize rubrics with submission.rubrics or activity.taskRubric with score set to 0
    final initialRubrics = submission.rubrics?.isNotEmpty == true
        ? submission.rubrics!
        : (activity.taskRubric?.map(
                (rubric) => {
                  'description': rubric['description'] ?? 'No description',
                  'score': 0,
                },
              ) ??
              []);
    rubrics.assignAll(
      initialRubrics
          .map(
            (rubric) => {
              'description': rubric['description'] ?? 'No description',
              'score': rubric['score'] ?? 0,
            },
          )
          .toList(),
    );
    feedback.value = submission.feedback ?? '';
    feedbackController.text = feedback.value;
    // Initialize rubric score controllers
    _initializeRubricControllers();
    // Listen for changes in rubrics to update controllers
    rubrics.listen((_) => _updateRubricControllers());
    selectedStatus.value = submission.status ?? 'pending';
    loadStudents();
  }

  void _initializeRubricControllers() {
    rubricScoreControllers.clear();
    for (var rubric in rubrics) {
      rubricScoreControllers.add(
        TextEditingController(text: rubric['score']?.toString() ?? '0'),
      );
    }
  }

  void _updateRubricControllers() {
    if (rubricScoreControllers.length != rubrics.length) {
      _initializeRubricControllers();
    } else {
      for (int i = 0; i < rubrics.length; i++) {
        rubricScoreControllers[i].text = rubrics[i]['score']?.toString() ?? '0';
      }
    }
  }

  Future<void> loadStudents() async {
    try {
      final studentList = await UserService.getUserByListId(submission.studentIds ?? []);
      students.assignAll(studentList);
    } catch (e) {
      errorMessage.value = 'Error loading students: $e';
    }
  }

  bool isTeacherOrAdmin() {
    final user = userController.userData.value;
    return user != null && (user.role == 'teacher' || user.role == 'admin');
  }

  @override
  void onClose() {
    feedbackController.dispose();
    for (var controller in rubricScoreControllers) {
      controller.dispose();
    }
    super.onClose();
  }

  Future<TaskSubmission?> updateSubmission({
    required BuildContext context,
    required String feedback,
    required List<Map<String, dynamic>> rubrics,
  }) async {
    if (!isTeacherOrAdmin()) {
      errorMessage.value = 'Only teachers or admins can review submissions';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return null;
    }

    isLoading.value = true;
    try {
      final user = userController.userData.value;
      if (user == null) {
        errorMessage.value = 'User not authenticated';
        if (context.mounted) {
          AppSnackbar.error(context, errorMessage.value);
        }
        return null;
      }

      // 1. Validate rubric scores against activity.taskRubric and calculate total scores
      final taskRubrics = activity.taskRubric ?? [];
      double totalMaxScore = 0;
      double totalEarnedScore = 0;

      for (var entry in rubrics.asMap().entries) {
        final index = entry.key;
        final rubric = entry.value;
        final inputScore = (rubric['score'] as num?)?.toInt() ?? 0;
        final maxScore = taskRubrics.length > index ? (taskRubrics[index]['score'] as num?)?.toInt() ?? 0 : 0;

        // --- Validation ---
        if (inputScore < 0 || inputScore > maxScore) {
          errorMessage.value = 'Score for "${rubric['description'] ?? 'Rubric ${index + 1}'}" must be between 0 and $maxScore';
          if (context.mounted) {
            AppSnackbar.error(context, errorMessage.value);
          }
          return null;
        }

        // --- Score Calculation ---
        totalEarnedScore += inputScore;
        totalMaxScore += maxScore;
      }

      // 2. Calculate the percentage grade
      int? gradePercentage;
      if (totalMaxScore > 0) {
        // Calculate percentage: (Earned Score / Max Score) * 100, then round to the nearest integer
        gradePercentage = ((totalEarnedScore / totalMaxScore) * 100).round();
      }

      print(submission.id);

      print('Grade Percentage ${gradePercentage}');

      // 3. If validation passes, proceed with update
      final now = Timestamp.now();
      final updatedSubmission = submission.copyWith(
        status: selectedStatus.value,
        rubrics: rubrics,
        feedback: feedback.isNotEmpty ? feedback : null,
        reviewedAt: now,
        // Include the calculated grade percentage
        grade: gradePercentage,
        submissionLog: [
          ...(submission.submissionLog ?? []),
          SubmissionLog(
            status: 'reviewed_${selectedStatus.value}',
            timestamp: now,
            userId: user.id ?? '',
          ),
        ],
      );

      await firestoreRef.taskSubmissionsRef.doc(submission.id).update(updatedSubmission.toFirestore());
      // Update local rubrics and feedback to reflect saved values
      this.rubrics.assignAll(rubrics);
      this.feedback.value = feedback;
      if (context.mounted) {
        AppSnackbar.success(context, 'Submission reviewed successfully');
      }
      AppRoutes.goBack(context: context);
      return updatedSubmission;
    } catch (e) {
      errorMessage.value = 'Error updating submission: $e';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return null;
    } finally {
      isLoading.value = false;
    }
  }
}
