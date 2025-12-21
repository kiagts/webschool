import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:openai_dart/openai_dart.dart';
import 'package:file_picker/file_picker.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/assignment_grader_submission_model.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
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
  final Rxn<AssignmentGraderSubmissionModel> submission = Rxn<AssignmentGraderSubmissionModel>();
  final Rx<PlatformFile?> uploadedFile = Rx<PlatformFile?>(null);
  final Rxn<UserModel> author = Rxn<UserModel>();
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxString errorMessage = ''.obs;
  final RxString feedbackStream = ''.obs;
  final RxBool isStreaming = false.obs;
  OpenAIClient? openAIClient;
  StreamSubscription? _streamSubscription;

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
  void dispose() {
    submissionTextController.dispose();
    _streamSubscription?.cancel();
    super.dispose();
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
    if (userController.userData.value == null) {
      return;
    }
    isLoading.value = true;
    try {
      final query = await _firestoreRef.assignmentGraderSubmissionsRef.where('assignment_id', isEqualTo: activity.id).where('user_id', isEqualTo: userController.userData.value!.id).limit(1).get();

      debugPrint('submission of ${userController.userData.value!.id}');
      debugPrint(query.size.toString());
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

  Future<void> submitAssignment(BuildContext context) async {
    if (userController.userData.value == null) {
      errorMessage.value = 'Please log in to submit an assignment';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return;
    }

    if (submissionTextController.text.isEmpty && uploadedFile.value == null) {
      errorMessage.value = 'Please provide text or upload a file';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return;
    }

    isLoading.value = true;

    DocumentReference ref = _firestoreRef.assignmentGraderSubmissionsRef.doc();

    try {
      final submission = AssignmentGraderSubmissionModel(
        id: ref.id,
        classroomId: classroomId,
        assignmentId: activity.id,
        userId: userController.userData.value?.id ?? '',
        content: submissionTextController.text,
        fileUrl: uploadedFile.value != null ? await _uploadFile(uploadedFile.value!) : null,
        timestamp: Timestamp.now(),
        feedback: '',
      );

      await ref.set(submission.toFirestore(), SetOptions(merge: true));
      this.submission.value = submission;

      // Trigger feedback generation after submission
      await generateFeedback();
    } catch (e) {
      errorMessage.value = 'Error submitting assignment: $e';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
    } finally {
      isLoading.value = false;
      AcademyService.setActivityRelationNoTimer(
        studentIds: [userController.userData.value?.id ?? ''],
        programId: programId,
        activityId: activity.id,
        classroomId: classroomId,
      );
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
      if (uploadTask == null) {
        errorMessage.value = 'Failed to upload file';
        return null;
      }
      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      errorMessage.value = 'Error uploading file: $e';
      return null;
    }
  }

  Future<void> generateFeedback() async {
    if (openAIClient == null) {
      errorMessage.value = 'OpenAI client not initialized';
      return;
    }

    if (userController.userData.value == null) {
      errorMessage.value = 'User is empty';
      return;
    }

    if (submission.value == null) {
      errorMessage.value = 'Submission not available';
      return;
    }

    isStreaming.value = true;
    feedbackStream.value = '';
    errorMessage.value = '';

    try {
      // Format rubric items as a string for the prompt
      final rubricItems = activity.aiRubricItems;
      final rubricItemsString = rubricItems != null && rubricItems.isNotEmpty ? rubricItems.map((item) => 'Content: ${item.content}, Description: ${item.description}, Score: ${item.score}').join('; ') : null;
      final language = activity.aiLanguage ?? 'English';
      final prompt =
          '''
Provide highly descriptive feedback for the following student submission, prioritizing the grading instructions as the primary basis for evaluation, with assignment details${rubricItemsString != null ? ' and rubric items' : ''} as additional context.  
Assignment details: "${activity.aiAssignmentGraderDetails ?? ''}".  
Grading instructions: "${activity.aiAssignmentGraderInstructions ?? ''}".  
${rubricItemsString != null ? 'Rubric items: "$rubricItemsString".' : ''}  
Student submission: "${submission.value!.content ?? ''}".  

Output language: "${language}".  
Return feedback in well-formatted Markdown with the following structure, using section headings translated into "${language}" (e.g., in Indonesian, use "## Komentar Keseluruhan" for "## Overall Comments"):  
1. "# Score: X/100" (numerical score from 0-100, keep "Score" in English).  
2. "## Overall Comments" (summary of submission quality, translated, e.g., "## Komentar Keseluruhan" in Indonesian).  
3. "## What you did well" (specific strengths with at least three direct quotes from the submission, translated, e.g., "## Apa yang Anda Lakukan dengan Baik" in Indonesian).  
4. "## What to improve" (specific areas for enhancement with actionable suggestions, translated, e.g., "## Apa yang Perlu Diperbaiki" in Indonesian).  
5. "## Next steps" (actionable items as a list with checkboxes, e.g., "- [ ] Item", translated, e.g., "## Langkah Selanjutnya" in Indonesian).  
${rubricItemsString != null ? '6. "## Rubric Evaluation" (a Markdown table listing each rubric item\'s content, description, awarded score (e.g., X/Y), and brief comments explaining the score, concluding with the total score normalized to 0-100, translated, e.g., "## Evaluasi Rubrik" in Indonesian). ' : ''}  

Ensure feedback is comprehensive, engaging, and aligns primarily with the grading instructions. Include at least three specific examples (quotes) from the submission, clear strengths, actionable improvements, and a constructive, student-friendly tone. All content, including table comments and headings, must be in "${language}". Respond as a stream of text.
''';

      final stream = openAIClient!.createChatCompletionStream(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId('gpt-4o-mini'),
          messages: [
            ChatCompletionMessage.system(content: 'You are an AI assistant that generates structured feedback in Markdown format for student assignments.'),
            ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(prompt)),
          ],
          temperature: 0.7,
        ),
      );

      StringBuffer buffer = StringBuffer();
      _streamSubscription = stream.listen(
        (event) {
          final content = event.choices?.first.delta?.content;
          if (content != null) {
            buffer.write(content);
            feedbackStream.value = buffer.toString();
          }
        },
        onDone: () async {
          isStreaming.value = false;
          try {
            await _firestoreRef.assignmentGraderSubmissionsRef.doc(submission.value!.id).update({
              'feedback': feedbackStream.value,
            });
          } catch (e) {
            errorMessage.value = 'Error saving feedback: $e';
          }
        },
        onError: (e) {
          errorMessage.value = 'Error generating feedback: $e';
          isStreaming.value = false;
        },
      );
    } catch (e) {
      errorMessage.value = 'Error initiating feedback stream: $e';
      isStreaming.value = false;
    }
  }

  void setSubmissionText(String text) {
    submissionTextController.text = text;
  }

  void setUploadedFile(PlatformFile? file) {
    uploadedFile.value = file;
  }
}
