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

    if (submission.value == null) {
      errorMessage.value = 'Submission not available';
      return;
    }

    isStreaming.value = true;
    feedbackStream.value = '';
    errorMessage.value = '';

    try {
      // 1. Prepare Rubric Data & Context
      final rubricItems = activity.aiRubricItems;
      double totalPossiblePoints = 0;
      String rubricItemsString = "";

      if (rubricItems != null && rubricItems.isNotEmpty) {
        rubricItemsString = rubricItems
            .map((item) {
              double score = (item.score ?? 0).toDouble();
              totalPossiblePoints += score;
              return 'Item: "${item.content}" (Description: ${item.description}) [Max Score: $score]';
            })
            .join('\n');
      }

      final language = activity.aiLanguage ?? 'English';

      // 2. ENHANCED PROMPT: "The Personal Tutor Strategy"
      final prompt =
          '''
You are an expert, empathetic, and thorough academic tutor. Your goal is not just to grade, but to TEACH.
   
CONTEXT:
Assignment Details: "${activity.aiAssignmentGraderDetails ?? ''}"
Instructions: "${activity.aiAssignmentGraderInstructions ?? ''}"
Student Submission: "${submission.value!.content ?? ''}"

RUBRIC (Total Max Points: $totalPossiblePoints):
$rubricItemsString

YOUR TASK:
Provide a comprehensive, long-form evaluation. Do not be brief.
The student needs to understand exactly WHY they got their score and HOW to improve.

OUTPUT STRUCTURE & CONTENT REQUIREMENTS:

1. **## Overall Feedback & Explanation** (Title translated to $language):
   - Write 2–3 clear paragraphs explaining the overall quality of the submission.
   - Explain WHY the student received their performance level in simple, instructional language.

2. **## Deep Dive Analysis** (Title translated to $language):
   - Write 2 long paragraphs analyzing logical flow, clarity, creativity, and adherence to instructions.
   - Highlight misunderstandings and explain the correct concepts clearly.

3. **## Key Strengths** (Title translated to $language):
   - List 3–4 bullet points with specific evidence from the student’s work.

4. **## Areas for Improvement & Concepts to Review** (Title translated to $language):
   - List 3–4 bullet points.
   - Include a short “Mini-Lesson” for each weakness.

5. **## Recommended Study Plan** (Title translated to $language):
   - Provide a clear step-by-step plan (Step 1, Step 2, Step 3).

6. **## Rubric Evaluation Table** (Title translated to $language):
   - Place this section AT THE VERY END of the response.
   - Create a Markdown table with columns:
     | Item | Score (Awarded / Max) | Detailed Feedback & Evidence |
   - Write 2–3 sentences per item.
   - Quote specific phrases from the student’s submission as evidence.

FORMATTING RULES:
- Output Language: $language.
- Use bold text for emphasis.
- Tone: Encouraging, professional, but strict on grading standards.
- IMPORTANT:
  - Do NOT write a "# Score: X/100" header yourself.
  - The Rubric Evaluation Table MUST appear at the VERY END of the response.
  - Do NOT place the table before comments or analysis.
''';

      final stream = openAIClient!.createChatCompletionStream(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId('gpt-4o-mini'), // or 'gpt-4o' for even better reasoning
          messages: [
            ChatCompletionMessage.system(content: 'You are a dedicated teacher who provides extensive, educational feedback.'),
            ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(prompt)),
          ],
          temperature: 0.4, // Slightly higher to allow for more expressive language, but still controlled
        ),
      );

      StringBuffer buffer = StringBuffer();

      _streamSubscription = stream.listen(
        (event) {
          final content = event.choices?.first.delta?.content;
          if (content != null) {
            buffer.write(content);
            feedbackStream.value = buffer.toString(); // User sees the text growing
          }
        },
        onDone: () async {
          isStreaming.value = false;
          String finalContent = buffer.toString();
          double finalCalculatedGrade = 0.0;

          // --- CALCULATION LOGIC (Same as before for safety) ---
          try {
            double totalAwarded = 0;
            double totalMax = 0;

            // Robust Regex to find table rows like: | Item Name | 8 / 10 | Comment |
            final regExp = RegExp(r'\|\s*.*?\s*\|\s*(\d+(?:\.\d+)?)\s*\/\s*(\d+(?:\.\d+)?)\s*\|');
            final matches = regExp.allMatches(finalContent);

            for (final match in matches) {
              double awarded = double.tryParse(match.group(1) ?? '0') ?? 0;
              double max = double.tryParse(match.group(2) ?? '0') ?? 0;
              totalAwarded += awarded;
              totalMax += max;
            }

            if (totalMax > 0) {
              finalCalculatedGrade = (totalAwarded / totalMax) * 100;
            }

            // Prepend the Score
            finalContent = "# Score: ${finalCalculatedGrade.toStringAsFixed(1)}/100\n\n$finalContent";
            feedbackStream.value = finalContent;
          } catch (e) {
            debugPrint("Error parsing scores: $e");
          }

          // --- SAVE TO FIRESTORE ---
          try {
            await _firestoreRef.assignmentGraderSubmissionsRef.doc(submission.value!.id).update({
              'feedback': finalContent,
              'grade': finalCalculatedGrade,
            });

            if (submission.value != null) {
              submission.value = AssignmentGraderSubmissionModel(
                id: submission.value!.id,
                classroomId: submission.value!.classroomId,
                assignmentId: submission.value!.assignmentId,
                userId: submission.value!.userId,
                userName: submission.value!.userName,
                content: submission.value!.content,
                fileUrl: submission.value!.fileUrl,
                timestamp: submission.value!.timestamp,
                feedback: finalContent,
                grade: finalCalculatedGrade,
              );
              submission.refresh();
            }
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
