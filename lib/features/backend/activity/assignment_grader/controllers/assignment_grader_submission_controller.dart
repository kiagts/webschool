import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:openai_dart/openai_dart.dart';
import 'package:file_picker/file_picker.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/assignment_grader_submission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AssignmentGraderSubmissionController extends GetxController {
  final Activity activity;
  final String classroomId;
  final String programId;

  AssignmentGraderSubmissionController({
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  final UserController userController = Get.find<UserController>();
  final FirestoreReferences _firestoreRef = Get.find<FirestoreReferences>();

  final TextEditingController submissionTextController = TextEditingController();
  final ScrollController scrollController = ScrollController();

  final Rxn<AssignmentGraderSubmissionModel> submission = Rxn<AssignmentGraderSubmissionModel>();
  final Rx<PlatformFile?> uploadedFile = Rx<PlatformFile?>(null);
  final Rxn<UserModel> author = Rxn<UserModel>();

  // States
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxString errorMessage = ''.obs;
  final RxString feedbackStream = ''.obs;
  final RxBool isStreaming = false.obs;
  final RxString loadingStatusText = ''.obs;

  OpenAIClient? openAIClient;

  @override
  void onInit() {
    super.onInit();
    if (activity.type != ActivityType.assignmentGrader) {
      errorMessage.value = 'Invalid assignment type';
      return;
    }
    loadAuthor();
    loadSubmission();
    _initializeOpenAI();
  }

  @override
  void onClose() {
    submissionTextController.dispose();
    scrollController.dispose();
    super.onClose();
  }

  void scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 300), () {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent + 300,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutQuart,
        );
      }
    });
  }

  Future<void> _initializeOpenAI() async {
    final apiKey = Get.find<InstitutionSettingController>().schoolSetting.value?.gptApiKey ?? '';
    if (apiKey.isNotEmpty) {
      openAIClient = OpenAIClient(apiKey: apiKey);
    } else {
      errorMessage.value = 'OpenAI API key not configured';
    }
  }

  Future<void> loadAuthor() async {
    isLoading.value = true;
    try {
      author.value = await UserService.getUserById(activity.userId ?? 'xxx');
    } catch (e) {
      errorMessage.value = 'Error loading author details: $e';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadSubmission() async {
    if (userController.userData.value == null) return;
    isLoading.value = true;
    try {
      final query = await _firestoreRef.assignmentGraderSubmissionsRef.where('assignment_id', isEqualTo: activity.id).where('user_id', isEqualTo: userController.userData.value!.id).limit(1).get();

      if (query.docs.isNotEmpty) {
        submission.value = AssignmentGraderSubmissionModel.fromFirestore(query.docs.first);
        submissionTextController.text = submission.value!.content ?? '';
        if (submission.value!.feedback != null) {
          feedbackStream.value = submission.value!.feedback!;
        }
      }
    } catch (e) {
      errorMessage.value = 'Error loading submission: $e';
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  // --- SUBMISSION LOGIC ---

  Future<void> submitAssignment(BuildContext context) async {
    if (userController.userData.value == null) {
      AppSnackbar.error(context, 'Please log in to submit');
      return;
    }

    if (submissionTextController.text.isEmpty && uploadedFile.value == null) {
      AppSnackbar.error(context, 'Please provide text or upload a file');
      return;
    }

    if (openAIClient == null) {
      AppSnackbar.error(context, 'Grading system offline (API Key missing)');
      return;
    }

    // Capture input before starting
    final contentForAI = submissionTextController.text;

    // 1. Start UI State
    isLoading.value = true;
    isStreaming.value = true;
    errorMessage.value = '';
    feedbackStream.value = '';

    // 2. OPTIMISTIC UPDATE:
    // Create a temporary "fake" submission model so the UI switches to the "Submitted Card" immediately.
    final optimisticSubmission = AssignmentGraderSubmissionModel(
      id: 'temp_optimistic_id',
      classroomId: classroomId,
      assignmentId: activity.id,
      userId: userController.userData.value?.id ?? '',
      userName: userController.userData.value?.name,
      content: contentForAI,
      fileUrl: null, // We don't have the URL yet, that's fine
      timestamp: Timestamp.now(),
      feedback: null,
      grade: null,
    );

    // Set the value effectively "Hiding the Form" and "Showing the Card"
    submission.value = optimisticSubmission;

    // 3. Scroll to bottom to show loading indicator
    scrollToBottom();

    try {
      // Step A: Upload File
      String? fileUrl;
      if (uploadedFile.value != null) {
        loadingStatusText.value = "Uploading your file...";
        fileUrl = await _uploadFile(uploadedFile.value!);
        if (fileUrl == null) throw Exception("File upload failed");
      }

      // Step B: Generate Grade (IN MEMORY)
      loadingStatusText.value = "Consulting AI Rubric...";

      final aiResult = await _generateFeedbackInternal(contentForAI);
      if (aiResult == null) {
        throw Exception("AI Grading failed. Please try again.");
      }

      // Step C: Save to Firestore
      loadingStatusText.value = "Finalizing Submission...";
      DocumentReference ref = _firestoreRef.assignmentGraderSubmissionsRef.doc();

      final finalSubmissionData = AssignmentGraderSubmissionModel(
        id: ref.id,
        classroomId: classroomId,
        assignmentId: activity.id,
        userId: userController.userData.value?.id ?? '',
        userName: userController.userData.value?.name,
        content: contentForAI,
        fileUrl: fileUrl,
        timestamp: Timestamp.now(),
        feedback: aiResult['feedback'],
        grade: aiResult['grade'],
      );

      await ref.set(finalSubmissionData.toFirestore(), SetOptions(merge: true));

      // Step D: Update State with REAL data
      submission.value = finalSubmissionData;
      feedbackStream.value = aiResult['feedback'];

      await AcademyService.setActivityRelationNoTimer(
        studentIds: [userController.userData.value?.id ?? ''],
        programId: programId,
        activityId: activity.id,
        classroomId: classroomId,
      );

      // 4. Scroll to bottom again to show the Result/Feedback
      scrollToBottom();
    } catch (e) {
      errorMessage.value = 'Submission failed: $e';
      if (context.mounted) AppSnackbar.error(context, errorMessage.value);

      // CRITICAL: REVERT OPTIMISTIC UPDATE
      // Set submission back to null so the Form reappears.
      // The text is still in submissionTextController, so the user doesn't lose work.
      submission.value = null;
    } finally {
      isLoading.value = false;
      isStreaming.value = false;
      loadingStatusText.value = "";
    }
  }

  Future<String?> _uploadFile(PlatformFile file) async {
    try {
      String fileName = DateTime.now().millisecondsSinceEpoch.toString();
      String extension = file.extension ?? 'bin';
      String uploadPath = '${_firestoreRef.schoolId.value}/activity/$fileName.$extension';
      final uploadTask = await StorageService.uploadDocumentFile(
        path: uploadPath,
        file: file,
        contentType: 'application/$extension',
      );
      if (uploadTask == null) return null;
      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      debugPrint("Upload error: $e");
      return null;
    }
  }

  Future<Map<String, dynamic>?> _generateFeedbackInternal(String content) async {
    try {
      final rubricItems = activity.aiRubricItems ?? [];
      double totalPossiblePoints = 0;
      String rubricContext = "";

      if (rubricItems.isNotEmpty) {
        rubricContext = rubricItems
            .map((item) {
              double score = (item.score ?? 0).toDouble();
              totalPossiblePoints += score;
              return '- Item: "${item.content}" (Desc: ${item.description}) [Max: $score]';
            })
            .join('\n');
      }

      final language = activity.aiLanguage ?? 'English';
      final systemPrompt = 'You are an expert academic tutor. You grade strictly but explain concepts clearly.';

      final userPrompt =
          '''
      Analyze the student submission based on the rubric.
      Output language: $language.
      
      CONTEXT:
      Assignment: "${activity.title}"
      Details: "${activity.aiAssignmentGraderDetails ?? ''}"
      Rubric Points Available: $totalPossiblePoints
      
      RUBRIC CRITERIA:
      $rubricContext
      
      STUDENT SUBMISSION:
      "$content"
      ''';

      final completion = await openAIClient!.createChatCompletion(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId('gpt-4o'),
          messages: [
            ChatCompletionMessage.system(content: systemPrompt),
            ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(userPrompt)),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            jsonSchema: JsonSchemaObject(
              name: 'grading_report',
              strict: true,
              schema: {
                'type': 'object',
                'properties': {
                  'overall_feedback': {'type': 'string'},
                  'deep_dive_analysis': {'type': 'string'},
                  'key_strengths': {
                    'type': 'array',
                    'items': {'type': 'string'},
                  },
                  'areas_for_improvement': {
                    'type': 'array',
                    'items': {'type': 'string'},
                  },
                  'study_plan': {
                    'type': 'array',
                    'items': {'type': 'string'},
                  },
                  'rubric_evaluations': {
                    'type': 'array',
                    'items': {
                      'type': 'object',
                      'properties': {
                        'item_name': {'type': 'string'},
                        'score_awarded': {'type': 'number'},
                        'max_score_reference': {'type': 'number'},
                        'feedback': {'type': 'string'},
                      },
                      'required': ['item_name', 'score_awarded', 'max_score_reference', 'feedback'],
                      'additionalProperties': false,
                    },
                  },
                },
                'required': ['overall_feedback', 'deep_dive_analysis', 'key_strengths', 'areas_for_improvement', 'study_plan', 'rubric_evaluations'],
                'additionalProperties': false,
              },
            ),
          ),
        ),
      );

      final responseContent = completion.choices.first.message.content;

      if (responseContent != null) {
        final data = jsonDecode(responseContent);

        double totalAwarded = 0;
        double totalMax = 0;
        final evaluations = data['rubric_evaluations'] as List<dynamic>;

        for (var item in evaluations) {
          totalAwarded += (item['score_awarded'] as num).toDouble();
          totalMax += (item['max_score_reference'] as num).toDouble();
        }

        if (totalMax == 0) totalMax = 100;
        double finalGrade = (totalAwarded / totalMax) * 100;
        if (finalGrade > 100) finalGrade = 100;

        final formattedMarkdown = _constructMarkdownFeedback(data, finalGrade, totalAwarded, totalMax);

        return {
          'feedback': formattedMarkdown,
          'grade': finalGrade,
        };
      }
    } catch (e) {
      debugPrint("AI Generation Error: $e");
    }
    return null;
  }

  String _constructMarkdownFeedback(Map<String, dynamic> data, double grade, double rawScore, double maxScore) {
    StringBuffer sb = StringBuffer();
    sb.writeln('# Score: ${grade.toStringAsFixed(1)}/100');
    sb.writeln();
    sb.writeln('## Overall Feedback');
    sb.writeln(data['overall_feedback']);
    sb.writeln();
    sb.writeln('## Deep Dive Analysis');
    sb.writeln(data['deep_dive_analysis']);
    sb.writeln();
    sb.writeln('## Key Strengths');
    for (var str in (data['key_strengths'] as List)) {
      sb.writeln('* $str');
    }
    sb.writeln();
    sb.writeln('## Areas for Improvement');
    for (var str in (data['areas_for_improvement'] as List)) {
      sb.writeln('* $str');
    }
    sb.writeln();
    sb.writeln('## Recommended Study Plan');
    int i = 1;
    for (var str in (data['study_plan'] as List)) {
      sb.writeln('$i. $str');
      i++;
    }
    sb.writeln();
    sb.writeln('## Rubric Evaluation');
    sb.writeln('| Criteria | Score | Feedback |');
    sb.writeln('|---|---|---|');
    for (var item in (data['rubric_evaluations'] as List)) {
      final name = item['item_name'] ?? 'Item';
      final score = item['score_awarded'] ?? 0;
      final max = item['max_score_reference'] ?? 0;
      final feedback = (item['feedback'] ?? '').toString().replaceAll('\n', ' ');
      sb.writeln('| $name | $score / $max | $feedback |');
    }
    return sb.toString();
  }

  void setSubmissionText(String text) {
    submissionTextController.text = text;
  }

  void setUploadedFile(PlatformFile? file) {
    uploadedFile.value = file;
  }
}
