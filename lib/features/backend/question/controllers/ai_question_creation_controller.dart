import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:openai_dart/openai_dart.dart';
import 'package:markdown_quill/markdown_quill.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:skulhub/controller/school_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AiQuestionCreationController extends GetxController {
  final UserController userController = Get.find<UserController>();
  final FirestoreReferences _firestoreRef = FirestoreReferences.instance;
  final TextEditingController topicController = TextEditingController();
  final RxInt numQuestions = 5.obs;
  final Rxn<QuestionGroupModel> selectedQuestionGroup = Rxn<QuestionGroupModel>();
  final RxList<QuestionType> selectedQuestionTypes = RxList<QuestionType>([]);
  final RxList<QuestionModel> generatedQuestions = RxList<QuestionModel>([]);
  final RxMap<String, TextEditingController> markControllers = RxMap<String, TextEditingController>({});
  final RxMap<String, TextEditingController> explanationControllers = RxMap<String, TextEditingController>({});
  final RxMap<String, RxList<String>> mcqBestAnswers = RxMap<String, RxList<String>>({});
  final RxBool isGenerating = false.obs;
  final RxBool isSaving = false.obs;
  final RxString errorMessage = ''.obs;
  final RxBool isLoading = false.obs;
  final Rxn<UserModel> selectedTeacher = Rxn<UserModel>();
  final RxString selectedLanguage = 'English'.obs;
  final RxInt progress = 0.obs;
  final RxMap<String, RxBool> questionGeneratingStatus = RxMap<String, RxBool>({});
  OpenAIClient? openAIClient;
  StreamSubscription? _streamSubscription;
  late MarkdownToDelta _mdToDelta;

  @override
  void onInit() {
    super.onInit();
    _initializeOpenAI();
    _initializeMarkdownConverter();
    if (userController.userData.value?.role == 'admin') {
      fetchTeachers();
    }
    fetchQuestionGroups();
  }

  void _initializeMarkdownConverter() {
    final mdDocument = md.Document(
      encodeHtml: false,
      extensionSet: md.ExtensionSet.gitHubFlavored,
    );
    _mdToDelta = MarkdownToDelta(markdownDocument: mdDocument);
  }

  @override
  void dispose() {
    topicController.dispose();
    markControllers.forEach((_, controller) => controller.dispose());
    explanationControllers.forEach((_, controller) => controller.dispose());
    _streamSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeOpenAI() async {
    final apiKey = Get.find<SchoolSettingController>().schoolSetting.value?.gptApiKey ?? '';

    print(Get.find<SchoolSettingController>().schoolSetting.value?.toFirestore());

    if (apiKey.isNotEmpty) {
      openAIClient = OpenAIClient(apiKey: apiKey);
    } else {
      errorMessage.value = AppHelper.translate('openai_api_key_not_configured');
      debugPrint('Error: OpenAI API key not configured');
    }
  }

  Future<void> fetchTeachers() async {
    isLoading.value = true;
    try {
      final teacherSnapshot = await _firestoreRef.userRef.where('schoolId', isEqualTo: _firestoreRef.schoolId.value).where('role', isEqualTo: 'teacher').get();
      teachers.assignAll(teacherSnapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList());
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_fetching_teachers')}: $e';
      debugPrint('Error fetching teachers: $e');
    } finally {
      isLoading.value = false;
    }
  }

  final RxList<UserModel> teachers = RxList<UserModel>([]);

  Future<void> fetchQuestionGroups() async {
    isLoading.value = true;
    try {
      Query query = _firestoreRef.questionGroupRef;
      if (userController.userData.value?.role != 'admin') {
        query = query.where('author_id', isEqualTo: userController.userData.value?.id);
      }
      final groupSnapshot = await query.get();
      questionGroups.assignAll(groupSnapshot.docs.map((doc) => QuestionGroupModel.fromFirestore(doc)).toList());
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_fetching_groups')}: $e';
      debugPrint('Error fetching question groups: $e');
    } finally {
      isLoading.value = false;
    }
  }

  final RxList<QuestionGroupModel> questionGroups = RxList<QuestionGroupModel>([]);

  void toggleQuestionType(QuestionType type) {
    if (type == QuestionType.crossWord) return; // Prevent selecting crossword for bulk creation
    if (selectedQuestionTypes.contains(type)) {
      selectedQuestionTypes.remove(type);
    } else {
      selectedQuestionTypes.add(type);
    }
  }

  void setLanguage(String language) {
    selectedLanguage.value = language;
  }

  void updateMcqBestAnswer(String questionId, String optionId, bool selected) {
    if (!mcqBestAnswers.containsKey(questionId)) {
      mcqBestAnswers[questionId] = RxList<String>([]);
    }
    final question = generatedQuestions.firstWhere((q) => q.id == questionId);
    if (question.questionType == QuestionType.mcqSingleAnswer) {
      mcqBestAnswers[questionId]!.clear();
      if (selected) {
        mcqBestAnswers[questionId]!.add(optionId);
      }
    } else if (question.questionType == QuestionType.mcqMultipleAnswer) {
      if (selected && !mcqBestAnswers[questionId]!.contains(optionId)) {
        mcqBestAnswers[questionId]!.add(optionId);
      } else if (!selected) {
        mcqBestAnswers[questionId]!.remove(optionId);
      }
    }
    mcqBestAnswers[questionId]!.refresh();
    generatedQuestions[generatedQuestions.indexWhere((q) => q.id == questionId)] = question.copyWith(
      mcqAnswers: mcqBestAnswers[questionId]!.toList(),
    );
  }

  (int, int) getExpectedQuestionCount() {
    return (numQuestions.value, numQuestions.value);
  }

  Future<bool> generateQuestions(BuildContext context) async {
    if (openAIClient == null) {
      errorMessage.value = AppHelper.translate('openai_api_key_not_configured');
      AppSnackbar.error(context, errorMessage.value);
      debugPrint('Error: OpenAI client not initialized');
      return false;
    }

    if (topicController.text.isEmpty) {
      errorMessage.value = AppHelper.translate('please_enter_prompt');
      AppSnackbar.error(context, errorMessage.value);
      debugPrint('Error: Prompt is empty');
      return false;
    }

    if (selectedQuestionGroup.value == null) {
      errorMessage.value = AppHelper.translate('please_select_group');
      AppSnackbar.error(context, errorMessage.value);
      debugPrint('Error: No question group selected');
      return false;
    }

    if (selectedQuestionTypes.isEmpty) {
      errorMessage.value = AppHelper.translate('please_select_question_type');
      AppSnackbar.error(context, errorMessage.value);
      debugPrint('Error: No question types selected');
      return false;
    }

    if (numQuestions.value < 1 || numQuestions.value > 10) {
      errorMessage.value = AppHelper.translate('invalid_number_questions');
      AppSnackbar.error(context, errorMessage.value);
      debugPrint('Error: Invalid number of questions (${numQuestions.value})');
      return false;
    }

    isGenerating.value = true;
    progress.value = 0;
    errorMessage.value = '';
    generatedQuestions.clear();
    markControllers.clear();
    explanationControllers.clear();
    mcqBestAnswers.clear();
    questionGeneratingStatus.clear();

    try {
      // Generate all questions in a single prompt
      final language = selectedLanguage.value == 'Indonesian' ? 'Indonesian' : 'English';
      final questionTypesString = selectedQuestionTypes.map((type) => QuestionModel.questionTypeText(type)).join(', ');
      final singlePrompt =
          '''
Generate a list of professional educational quiz questions in $language based on the following details.
Main Prompt: "${topicController.text.trim()}".
Question types: $questionTypesString.
Generate exactly ${numQuestions.value} questions, ensuring the count is an integer.
Each question must be thematically derived from the main prompt's topic or command (e.g., for a main prompt requesting "narrative questions," generate questions with a storytelling flavor, fully contained within the question).
If the main prompt specifies a particular story (e.g., "Cinderella"), each question must include a complete, detailed version of that story as part of the question's context within the content field, ensuring the story is fully embedded and self-contained without relying on external references. The story should be comprehensive, covering key events and details, and formatted in well-structured Markdown.
Each question must be fully independent, self-contained, and professional, including all necessary context (e.g., a complete story, scenario, or background) within the question text itself, without relying on any external narrative, specific characters, events, or dialogs unless explicitly included in the question content.
Each question's text must reflect the complexity and intent of the main prompt. For a detailed or complex main prompt (e.g., requesting a "long and complete story"), generate questions with appropriately detailed and complex text, including multi-paragraph narratives or scenarios as needed. For a simpler main prompt, generate appropriately concise but still professional questions.
Each question must be crafted to produce a high-quality, professional question suitable for an educational setting, with precise language, clear intent, and appropriate complexity for the question type.
The content field must contain **only** the question text and, if specified, the complete story, formatted in well-structured Markdown (e.g., use paragraphs for multi-sentence questions or stories, bold or italic text for emphasis if relevant, but do not include headers like ## Question). The content field must **never** include options, correct answers, or explanations, even for MCQ question types. Options must be provided exclusively in the options array for MCQ questions.
Distribute the question types evenly across the selected types ($questionTypesString), cycling through them if necessary to match the requested number of questions.
For each question:
- For MCQ single answer type, provide 4 distinct options as plain text in the options array (do not label as "Option 1", "Option 2", etc., and do not include options in the content field) with exactly one correct answer marked in the correctAnswer field as a string.
- For MCQ multiple answer type, provide 4 distinct options as plain text in the options array (do not label as "Option 1", "Option 2", etc., and do not include options in the content field) with 1-3 correct answers marked, returning their text values in the correctAnswer array.
- For subjective type, provide 1-3 possible answers as short tags or keywords (not long sentences) in the correctAnswer field.
- Include a numerical mark between 1 and 10.
- Include a brief, professional explanation of the correct answer as plain text (not Markdown) in the explanation field, ensuring clarity and educational value.
Return a JSON object with a "count" field (an integer equal to ${numQuestions.value}) and a "questions" field containing an array of objects, each with:
- "type" (string, one of $questionTypesString),
- "content" (well-formatted Markdown string containing only the question text and, if specified, the complete story),
- "mark" (integer, between 1 and 10),
- "options" (array of strings for MCQ, empty for subjective),
- "correctAnswer" (array of strings for MCQ multiple answer or subjective, string for MCQ single answer),
- "explanation" (plain text string).
''';

      final completion = await openAIClient!.createChatCompletion(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId('gpt-4o-mini'),
          messages: [
            ChatCompletionMessage.system(
              content:
                  'You are an AI assistant that generates professional educational quiz questions in a JSON object in $language, with question text in well-formatted Markdown and explanations in plain text. Strictly follow the provided instructions to ensure the content field contains only the question text and any specified story, with no options, correct answers, or explanations included.',
            ),
            ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(singlePrompt)),
          ],
          temperature: 0.7,
          responseFormat: ResponseFormat.jsonSchema(
            jsonSchema: JsonSchemaObject(
              name: 'QuestionList',
              description: 'A list of quiz questions with details',
              strict: true,
              schema: {
                'type': 'object',
                'properties': {
                  'count': {'type': 'integer', 'const': numQuestions.value},
                  'questions': {
                    'type': 'array',
                    'items': {
                      'type': 'object',
                      'properties': {
                        'type': {'type': 'string', 'enum': selectedQuestionTypes.map((type) => QuestionModel.questionTypeText(type)).toList()},
                        'content': {'type': 'string'},
                        'mark': {'type': 'integer', 'minimum': 1, 'maximum': 10},
                        'options': {
                          'type': 'array',
                          'items': {'type': 'string'},
                        },
                        'correctAnswer': {
                          'type': ['string', 'array'],
                          'items': {'type': 'string'},
                        },
                        'explanation': {'type': 'string'},
                      },
                      'required': ['type', 'content', 'mark', 'options', 'correctAnswer', 'explanation'],
                      'additionalProperties': false,
                    },
                    'minItems': numQuestions.value,
                    'maxItems': numQuestions.value,
                  },
                },
                'required': ['count', 'questions'],
                'additionalProperties': false,
              },
            ),
          ),
        ),
      );

      final response = completion.choices.first.message.content;
      final decodedResponse = AppHelper.jsonDecodeHelper(response);
      final int questionCount = decodedResponse['count'] as int;
      final List<dynamic> questionsData = decodedResponse['questions'] as List<dynamic>;

      if (questionCount != numQuestions.value || questionsData.length != questionCount) {
        throw Exception('Invalid question count ($questionCount) or questions list length (${questionsData.length})');
      }

      // Process all questions
      for (int i = 0; i < questionCount; i++) {
        final questionData = questionsData[i] as Map<String, dynamic>;
        final String typeText = questionData['type'] as String;
        final String markdownContent = questionData['content'] ?? '';
        final int mark = questionData['mark'] ?? 1;
        final List<dynamic> options = questionData['options'] ?? [];
        final dynamic correctAnswer = questionData['correctAnswer'];
        final String explanation = questionData['explanation'] ?? '';

        final QuestionType questionType = selectedQuestionTypes.firstWhere(
          (type) => QuestionModel.questionTypeText(type) == typeText,
          orElse: () => selectedQuestionTypes[i % selectedQuestionTypes.length],
        );
        final questionId = AppHelper.generateRandomString(10);

        // Validate Markdown formatting for content (no headers)
        if (markdownContent.contains('##') || markdownContent.trim().isEmpty) {
          debugPrint('Warning: Question content may contain headers or be empty for ID=$questionId: $markdownContent');
        }

        final List<McqOptionModel> mcqOptions = options.isNotEmpty ? options.asMap().entries.map((e) => McqOptionModel(id: AppHelper.generateRandomString(10), text: e.value.toString())).toList() : [];
        final List<String> mcqAnswers = (questionType == QuestionType.mcqSingleAnswer || questionType == QuestionType.mcqMultipleAnswer) && options.isNotEmpty
            ? (correctAnswer is List ? options.asMap().entries.where((e) => correctAnswer.contains(e.value)).map((e) => mcqOptions[e.key].id!).toList() : options.asMap().entries.where((e) => e.value == correctAnswer).map((e) => mcqOptions[e.key].id!).toList())
            : [];
        final List<String> subjectiveAnswers = questionType == QuestionType.subjective && correctAnswer != null ? (correctAnswer is List ? correctAnswer.map((e) => e.toString()).toList() : [correctAnswer.toString()]) : [];

        generatedQuestions.add(
          QuestionModel(
            id: questionId,
            authorisedUsers: [selectedTeacher.value?.id ?? userController.userData.value?.id ?? ''],
            prompt: topicController.text.trim(), // Store main prompt as the question's prompt
            questionType: questionType,
            questionContent: [
              {'type': 'markdown', 'data': markdownContent}, // Store question text as Markdown
            ],
            mark: mark.toDouble(),
            timer: defaultQuestionTimer,
            mcqOptions: mcqOptions,
            mcqAnswers: mcqAnswers,
            subjectivePossibleAnswers: subjectiveAnswers,
            subjectiveAutoValidate: false,
            explanation: explanation,
          ),
        );

        markControllers[questionId] = TextEditingController(text: mark.toString());
        explanationControllers[questionId] = TextEditingController(text: explanation);
        mcqBestAnswers[questionId] = RxList<String>(mcqAnswers);
        questionGeneratingStatus[questionId] = false.obs;
        progress.value = i + 1;

        debugPrint('Generated question $i: ID=$questionId, Main Prompt=${topicController.text.trim()}, Type=$typeText, Content=$markdownContent, Options=$options, CorrectAnswer=$correctAnswer, Explanation=$explanation');

        generatedQuestions.refresh();
        await Future.delayed(const Duration(milliseconds: 100));
      }

      debugPrint('All questions generated: ${generatedQuestions.length} questions');
      return true;
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_generating_questions')}: $e';
      AppSnackbar.error(context, errorMessage.value);
      debugPrint('Error generating questions: $e');
      return false;
    } finally {
      isGenerating.value = false;
    }
  }

  Future<void> saveQuestions(BuildContext context) async {
    if (isSaving.value) return;

    if (generatedQuestions.isEmpty) {
      errorMessage.value = AppHelper.translate('no_questions_to_save');
      AppSnackbar.error(context, errorMessage.value);
      debugPrint('Error: No questions to save');
      return;
    }

    isSaving.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (var question in generatedQuestions) {
        final ref = _firestoreRef.questionRef.doc();
        final markValue = double.tryParse(markControllers[question.id]!.text) ?? question.mark ?? 1.0;
        final explanationValue = explanationControllers[question.id]!.text;
        final mcqAnswersValue = (question.questionType == QuestionType.mcqSingleAnswer || question.questionType == QuestionType.mcqMultipleAnswer) ? mcqBestAnswers[question.id]! : question.mcqAnswers ?? [];

        if (mcqAnswersValue.isEmpty && (question.questionType == QuestionType.mcqSingleAnswer || question.questionType == QuestionType.mcqMultipleAnswer)) {
          errorMessage.value = '${AppHelper.translate('please_select_correct_answer')} ${question.questionContent!.first['data']}';
          AppSnackbar.error(context, errorMessage.value);
          debugPrint('Error: No correct answers selected for MCQ question ${question.id}');
          isSaving.value = false;
          return;
        }

        // Convert Markdown to Quill Delta JSON for storage
        List questionContent = question.questionContent!;
        if (questionContent.first['type'] == 'markdown') {
          final markdownContent = questionContent.first['data'] as String;
          final quillDelta = _mdToDelta.convert(markdownContent);
          final quillDeltaJson = quillDelta.toJson();
          questionContent = [
            {'type': 'text', 'data': AppHelper.jsonEncodeHelper(quillDeltaJson)},
          ];
        }

        final questionData = QuestionModel(
          id: ref.id,
          authorId: selectedTeacher.value?.id ?? userController.userData.value?.id,
          authorisedUsers: [selectedTeacher.value?.id ?? userController.userData.value?.id ?? ''],
          prompt: question.prompt,
          groupId: selectedQuestionGroup.value!.id,
          questionContent: questionContent,
          questionType: question.questionType,
          mark: markValue,
          timer: defaultQuestionTimer,
          mcqOptions: question.mcqOptions,
          mcqAnswers: mcqAnswersValue,
          subjectivePossibleAnswers: question.subjectivePossibleAnswers,
          subjectiveAutoValidate: question.subjectiveAutoValidate,
          crosswordGrid: question.crosswordGrid,
          crosswordAnswers: question.crosswordAnswers,
          explanation: explanationValue,
          createdAt: Timestamp.now(),
        );
        batch.set(ref, questionData.toFirestore(), SetOptions(merge: true));
      }

      await batch.commit();
      AppSnackbar.success(context, AppHelper.translate('questions_saved_successfully'));
      debugPrint('Questions saved successfully: ${generatedQuestions.length} questions');
      Navigator.pop(context, true);
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_saving_questions')}: $e';
      AppSnackbar.error(context, errorMessage.value);
      debugPrint('Error saving questions: $e');
    } finally {
      isSaving.value = false;
    }
  }
}
