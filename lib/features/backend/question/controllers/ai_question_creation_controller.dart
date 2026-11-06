import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:openai_dart/openai_dart.dart' hide Container;
import 'package:markdown_quill/markdown_quill.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// Class untuk menampung data kedalaman/hierarki folder
class AiQuestionCreationFolderNode {
  final QuestionGroupModel group;
  final int depth;
  AiQuestionCreationFolderNode(this.group, this.depth);
}

class AiQuestionCreationController extends GetxController {
  final QuestionGroupModel? initialGroup;
  AiQuestionCreationController({this.initialGroup});
  final UserController userController = Get.find<UserController>();
  final FirestoreReferences _firestoreRef = Get.find<FirestoreReferences>();
  final TextEditingController topicController = TextEditingController();
  final RxInt numQuestions = 5.obs;
  final Rxn<QuestionGroupModel> selectedQuestionGroup = Rxn<QuestionGroupModel>();
  final RxList<QuestionType> selectedQuestionTypes = RxList<QuestionType>([]);
  final RxList<QuestionModel> generatedQuestions = RxList<QuestionModel>([]);

  // Controllers for Editing
  final RxMap<String, TextEditingController> markControllers = RxMap<String, TextEditingController>({});
  final RxMap<String, TextEditingController> explanationControllers = RxMap<String, TextEditingController>({});
  final RxMap<String, TextEditingController> contentControllers = RxMap<String, TextEditingController>({});
  final RxMap<String, List<TextEditingController>> optionControllers = RxMap<String, List<TextEditingController>>({});
  final RxMap<String, RxList<String>> mcqBestAnswers = RxMap<String, RxList<String>>({});

  // Track which questions are currently in Edit Mode
  final RxSet<String> editingQuestionIds = <String>{}.obs;

  final RxBool isGenerating = false.obs;
  final RxBool isSaving = false.obs;
  final RxString errorMessage = ''.obs;
  final RxBool isLoading = false.obs;
  final RxString generationStatus = ''.obs;

  final Rxn<UserModel> selectedTeacher = Rxn<UserModel>();
  final RxString selectedLanguage = 'English'.obs;
  final RxInt progress = 0.obs;
  final RxMap<String, RxBool> questionGeneratingStatus = RxMap<String, RxBool>({});
  OpenAIClient? openAIClient;
  StreamSubscription? _streamSubscription;
  late MarkdownToDelta _mdToDelta;

  final RxList<UserModel> teachers = RxList<UserModel>([]);
  final RxList<QuestionGroupModel> questionGroups = RxList<QuestionGroupModel>([]);

  @override
  void onInit() {
    super.onInit();
    _initializeOpenAI();
    _initializeMarkdownConverter();
    if (initialGroup != null) {
      selectedQuestionGroup.value = initialGroup;
    }
    if (userController.userData.value?.role == 'admin') {
      fetchTeachers();
    }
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
    contentControllers.forEach((_, controller) => controller.dispose());
    optionControllers.forEach((_, list) {
      for (var controller in list) {
        controller.dispose();
      }
    });
    _streamSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeOpenAI() async {
    final apiKey = Get.find<InstitutionSettingController>().schoolSetting.value?.gptApiKey ?? '';

    if (apiKey.isNotEmpty) {
      // [UPDATE] Menggunakan .withApiKey
      openAIClient = OpenAIClient.withApiKey(apiKey);

      final response = await openAIClient!.models.list();

      debugPrint('=== DAFTAR MODEL OPENAI YANG TERSEDIA ===');

      // 3. Looping dan print ID dari setiap model
      for (var model in response.data) {
        debugPrint('- ${model.id}');
      }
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

  // ---> FUNGSI BARU: Ambil Hirarki Folder untuk Dialog Picker <---
  Future<List<AiQuestionCreationFolderNode>> getAllPotentialParents() async {
    try {
      Query query = _firestoreRef.questionGroupRef;

      // Ambil folder milik author/teacher yang terpilih, atau milik user yang sedang login
      String targetAuthorId = selectedTeacher.value?.id ?? userController.userData.value?.id ?? 'xxx';
      if (userController.userData.value?.role == 'teacher' || targetAuthorId != 'xxx') {
        query = query.where('author_id', isEqualTo: targetAuthorId);
      }

      final snap = await query.get();
      List<QuestionGroupModel> allGroups = snap.docs.map((doc) => QuestionGroupModel.fromFirestore(doc)).toList();

      Map<String?, List<QuestionGroupModel>> childrenMap = {};
      for (var g in allGroups) {
        childrenMap.putIfAbsent(g.parentId, () => []).add(g);
      }

      List<AiQuestionCreationFolderNode> result = [];
      void traverse(String? parentId, int depth) {
        final children = childrenMap[parentId] ?? [];
        children.sort((a, b) => (a.title ?? '').toLowerCase().compareTo((b.title ?? '').toLowerCase()));
        for (var child in children) {
          result.add(AiQuestionCreationFolderNode(child, depth));
          traverse(child.id, depth + 1); // Rekursi untuk mencari child
        }
      }

      traverse(null, 0);
      return result;
    } catch (e) {
      debugPrint("Error fetching potential parents: $e");
      return [];
    }
  }

  void toggleQuestionType(QuestionType type) {
    if (type == QuestionType.crossWord) return;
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
    if (!mcqBestAnswers.containsKey(questionId)) return;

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

    final index = generatedQuestions.indexWhere((q) => q.id == questionId);
    if (index != -1) {
      generatedQuestions[index] = question.copyWith(mcqAnswers: mcqBestAnswers[questionId]!.toList());
    }
  }

  // --- Inline Edit Logic ---
  void toggleEditMode(String questionId) {
    if (editingQuestionIds.contains(questionId)) {
      final index = generatedQuestions.indexWhere((q) => q.id == questionId);
      if (index != -1) {
        final q = generatedQuestions[index];

        List<McqOptionModel> updatedOptions = [];
        if (q.mcqOptions != null && optionControllers[questionId] != null) {
          for (int i = 0; i < q.mcqOptions!.length; i++) {
            if (i < optionControllers[questionId]!.length) {
              updatedOptions.add(
                q.mcqOptions![i].copyWith(
                  text: optionControllers[questionId]![i].text,
                ),
              );
            }
          }
        }

        generatedQuestions[index] = q.copyWith(
          questionContent: [
            {'type': 'markdown', 'data': contentControllers[questionId]!.text},
          ],
          mcqOptions: updatedOptions.isNotEmpty ? updatedOptions : q.mcqOptions,
          explanation: explanationControllers[questionId]!.text,
          mark: double.tryParse(markControllers[questionId]!.text) ?? q.mark ?? 1.0,
        );
      }
      editingQuestionIds.remove(questionId);
    } else {
      editingQuestionIds.add(questionId);
    }
    generatedQuestions.refresh();
  }

  // --- Phase 1: Outline Generation ---
  Future<List<String>> _generateQuestionOutlines(String topic, int count, String language) async {
    final outlinePrompt =
        '''
    Generate a professional curriculum outline for $count educational quiz questions in $language about "$topic".
    Return a JSON object with an array called "outlines" containing $count short, distinct string descriptions of the specific concept or scenario each question should cover.
    Make sure each outline is unique and covers a different aspect of the main topic.
    ''';

    // [UPDATE] Pemanggilan chat.completions.create dan ResponseFormat
    final completion = await openAIClient!.chat.completions.create(
      ChatCompletionCreateRequest(
        model: gptModel,
        messages: [
          ChatMessage.system('You are an expert curriculum designer and educator.'),
          ChatMessage.user(outlinePrompt),
        ],
        responseFormat: ResponseFormat.jsonSchema(
          name: 'OutlineList',
          description: 'A list of question outlines',
          strict: true,
          schema: {
            'type': 'object',
            'properties': {
              'outlines': {
                'type': 'array',
                'items': {'type': 'string'},
              },
            },
            'required': ['outlines'],
            'additionalProperties': false,
          },
        ),
      ),
    );

    final response = completion.choices.first.message.content;
    final decoded = AppHelper.jsonDecodeHelper(response);
    return List<String>.from(decoded['outlines']);
  }

  // --- Phase 2: Batch Generation with Real-time Updates ---
  Future<void> _generateBatch(List<QuestionModel> skeletonBatch, String language, int startIndex) async {
    final batchCount = skeletonBatch.length;
    final questionTypesString = selectedQuestionTypes.map((type) => QuestionModel.questionTypeText(type)).join(', ');

    final outlineString = skeletonBatch.asMap().entries.map((e) => '${e.key + 1}. ${e.value.prompt}').join('\n');

    final batchPrompt =
        '''
    Generate exactly $batchCount professional educational quiz questions in $language based on these specific outlines:
    $outlineString

    Main Topic context: "${topicController.text.trim()}".
    Question types allowed: $questionTypesString.

    CRITICAL FORMATTING INSTRUCTIONS FOR JSON & LATEX:
    - Use `\\n` or `\\n\\n` strictly for newlines.
    - ALL mathematical formulas, equations, or matrix representations MUST be formatted in standard LaTeX.
    - IMPORTANT: You MUST use \$ for inline math and \$\$ for block math. Do not provide plain text math.
    - CRITICAL: The \$ and \$\$ wrapping rule applies equally to the "content" field, the "options" array items, AND the "explanation" field. 
    - Because the output is JSON, you MUST properly escape all backslashes in your LaTeX code (e.g., use `\\\\begin{pmatrix}` instead of `\\begin{pmatrix}`).
    - Example Content: "Diketahui matrik \$ A = \\\\begin{pmatrix} 2 & 3 \\\\\\\\ x & y \\\\end{pmatrix} \$. Jika matriks \$ A^{-1} \$ adalah invers matriks \$ A \$... maka \$ |A^{-1}| = .... \$"
    - Example Option: "\$ 2x^2 + 4 \$" (Always wrap in \$ if it is math!)
    
    For each question:
    - For MCQ single answer type, provide between 4 and 6 distinct options as plain text in the options array. Exactly one correct answer marked in the correctAnswer field as a string.
    - Include a numerical mark between 1 and 10.
    - Include a brief, professional explanation of the correct answer in Markdown/LaTeX.
    ''';

    // [UPDATE] Pemanggilan chat.completions.create dan ResponseFormat
    final completion = await openAIClient!.chat.completions.create(
      ChatCompletionCreateRequest(
        model: gptModel,
        messages: [
          ChatMessage.system('You are an AI assistant that generates professional educational quiz questions in a JSON object.'),
          ChatMessage.user(batchPrompt),
        ],
        responseFormat: ResponseFormat.jsonSchema(
          name: 'QuestionBatch',
          description: 'A batch of quiz questions',
          strict: true,
          schema: {
            'type': 'object',
            'properties': {
              'count': {'type': 'integer', 'const': batchCount},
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
                'minItems': batchCount,
                'maxItems': batchCount,
              },
            },
            'required': ['count', 'questions'],
            'additionalProperties': false,
          },
        ),
      ),
    );

    final response = completion.choices.first.message.content;
    final decodedResponse = AppHelper.jsonDecodeHelper(response);
    final List<dynamic> questionsData = decodedResponse['questions'] as List<dynamic>;

    for (int i = 0; i < questionsData.length; i++) {
      final questionData = questionsData[i] as Map<String, dynamic>;
      final skeleton = skeletonBatch[i];

      final String typeText = questionData['type'] as String;
      final String markdownContent = questionData['content'] ?? '';
      final int mark = questionData['mark'] ?? 1;
      final List<dynamic> options = questionData['options'] ?? [];
      final dynamic correctAnswer = questionData['correctAnswer'];
      final String explanation = questionData['explanation'] ?? '';

      final QuestionType questionType = selectedQuestionTypes.firstWhere(
        (type) => QuestionModel.questionTypeText(type) == typeText,
        orElse: () => selectedQuestionTypes[0],
      );

      final List<McqOptionModel> mcqOptions = options.isNotEmpty ? options.asMap().entries.map((e) => McqOptionModel(id: AppHelper.generateRandomString(10), text: e.value.toString())).toList() : [];

      List<String> mcqAnswers = [];
      if ((questionType == QuestionType.mcqSingleAnswer || questionType == QuestionType.mcqMultipleAnswer) && options.isNotEmpty) {
        if (correctAnswer is List) {
          mcqAnswers = options.asMap().entries.where((e) => correctAnswer.contains(e.value)).map((e) => mcqOptions[e.key].id!).toList();
        } else {
          mcqAnswers = options.asMap().entries.where((e) => e.value == correctAnswer).map((e) => mcqOptions[e.key].id!).toList();
        }
      }

      final List<String> subjectiveAnswers = questionType == QuestionType.subjective && correctAnswer != null ? (correctAnswer is List ? correctAnswer.map((e) => e.toString()).toList() : [correctAnswer.toString()]) : [];

      final updatedQuestion = QuestionModel(
        id: skeleton.id,
        authorisedUsers: skeleton.authorisedUsers,
        prompt: skeleton.prompt,
        questionType: questionType,
        questionContent: [
          {'type': 'markdown', 'data': markdownContent},
        ],
        mark: mark.toDouble(),
        timer: defaultQuestionTimer,
        mcqOptions: mcqOptions,
        mcqAnswers: mcqAnswers,
        subjectivePossibleAnswers: subjectiveAnswers,
        subjectiveAutoValidate: false,
        explanation: explanation,
      );

      generatedQuestions[startIndex + i] = updatedQuestion;

      // Update controllers with the newly generated real data
      contentControllers[skeleton.id!]!.text = markdownContent;
      optionControllers[skeleton.id!] = mcqOptions.map((e) => TextEditingController(text: e.text)).toList();
      markControllers[skeleton.id!]!.text = mark.toString();
      explanationControllers[skeleton.id!]!.text = explanation;
      mcqBestAnswers[skeleton.id!] = RxList<String>(mcqAnswers);

      questionGeneratingStatus[skeleton.id!]!.value = false;
      progress.value = startIndex + i + 1;

      generatedQuestions.refresh();
      await Future.delayed(const Duration(milliseconds: 100));
    }
  }

  Future<bool> generateQuestions(BuildContext context) async {
    if (openAIClient == null) {
      errorMessage.value = AppHelper.translate('openai_api_key_not_configured');
      AppSnackbar.error(context, errorMessage.value);
      return false;
    }

    if (topicController.text.isEmpty || selectedQuestionGroup.value == null || selectedQuestionTypes.isEmpty) {
      AppSnackbar.error(context, 'Please complete all required fields.');
      return false;
    }

    isGenerating.value = true;
    progress.value = 0;
    errorMessage.value = '';

    editingQuestionIds.clear();
    generatedQuestions.clear();
    contentControllers.clear();
    optionControllers.clear();
    markControllers.clear();
    explanationControllers.clear();
    mcqBestAnswers.clear();
    questionGeneratingStatus.clear();

    try {
      final language = selectedLanguage.value == 'Indonesian' ? 'Indonesian' : 'English';

      generationStatus.value = 'Drafting curriculum outline...';
      final outlines = await _generateQuestionOutlines(topicController.text.trim(), numQuestions.value, language);

      for (int i = 0; i < outlines.length; i++) {
        final tempId = AppHelper.generateRandomString(10);
        final defaultMarkdown = '_Drafting question regarding:_\n\n**${outlines[i]}**';

        final skeleton = QuestionModel(
          id: tempId,
          authorisedUsers: [selectedTeacher.value?.id ?? userController.userData.value?.id ?? ''],
          prompt: outlines[i],
          questionType: selectedQuestionTypes[i % selectedQuestionTypes.length],
          questionContent: [
            {'type': 'markdown', 'data': defaultMarkdown},
          ],
          mark: 1,
          mcqOptions: [],
          mcqAnswers: [],
          subjectivePossibleAnswers: [],
          explanation: '',
        );

        generatedQuestions.add(skeleton);
        questionGeneratingStatus[tempId] = true.obs;

        contentControllers[tempId] = TextEditingController(text: defaultMarkdown);
        optionControllers[tempId] = [];
        markControllers[tempId] = TextEditingController(text: '1');
        explanationControllers[tempId] = TextEditingController(text: '');
        mcqBestAnswers[tempId] = RxList<String>([]);
      }

      const int batchSize = 5;
      for (int i = 0; i < generatedQuestions.length; i += batchSize) {
        final end = (i + batchSize < generatedQuestions.length) ? i + batchSize : generatedQuestions.length;
        final skeletonBatch = generatedQuestions.sublist(i, end);

        generationStatus.value = 'Expanding questions (Batch ${(i ~/ batchSize) + 1} of ${(generatedQuestions.length / batchSize).ceil()})...';
        await _generateBatch(skeletonBatch, language, i);
      }

      generationStatus.value = 'Complete!';
      return true;
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_generating_questions')}: $e';
      AppSnackbar.error(context, errorMessage.value);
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
      return;
    }

    for (var qId in editingQuestionIds.toList()) {
      toggleEditMode(qId);
    }

    isSaving.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (var question in generatedQuestions) {
        final ref = _firestoreRef.questionRef.doc();

        if (question.mcqAnswers!.isEmpty && (question.questionType == QuestionType.mcqSingleAnswer || question.questionType == QuestionType.mcqMultipleAnswer)) {
          errorMessage.value = '${AppHelper.translate('please_select_correct_answer')} ${question.questionContent!.first['data']}';
          AppSnackbar.error(context, errorMessage.value);
          isSaving.value = false;
          return;
        }

        List questionContent = question.questionContent!;
        if (questionContent.first['type'] == 'markdown') {
          final markdownContent = questionContent.first['data'] as String;
          questionContent = [
            {'type': 'text', 'data': markdownContent},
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
          mark: question.mark ?? 1.0,
          timer: defaultQuestionTimer,
          mcqOptions: question.mcqOptions,
          mcqAnswers: question.mcqAnswers,
          subjectivePossibleAnswers: question.subjectivePossibleAnswers,
          subjectiveAutoValidate: question.subjectiveAutoValidate,
          crosswordGrid: question.crosswordGrid,
          crosswordAnswers: question.crosswordAnswers,
          explanation: question.explanation,
          createdAt: Timestamp.now(),
        );
        batch.set(ref, questionData.toFirestore(), SetOptions(merge: true));
      }

      await batch.commit();
      AppSnackbar.success(context, AppHelper.translate('questions_saved_successfully'));
      Navigator.pop(context, true);
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_saving_questions')}: $e';
      AppSnackbar.error(context, errorMessage.value);
    } finally {
      isSaving.value = false;
    }
  }
}
