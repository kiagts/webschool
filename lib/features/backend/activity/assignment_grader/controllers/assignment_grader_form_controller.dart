import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:openai_dart/openai_dart.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AssignmentGraderFormController extends GetxController {
  final String studyProgramId;
  final Activity? activity;
  final BuildContext context;
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final formKey = GlobalKey<FormBuilderState>();

  final titleController = TextEditingController();
  final assignmentDetailsController = TextEditingController();
  final gradingInstructionsController = TextEditingController();
  final briefDescriptionController = TextEditingController();
  final rubricItems = RxList<RubricItem>();
  final rubricContentControllers = RxList<TextEditingController>();
  final rubricDescriptionControllers = RxList<TextEditingController>();
  final rubricScoreControllers = RxList<TextEditingController>();
  final selectedModule = Rxn<Module>();
  final selectedLearningUnit = Rxn<LearningUnit>();
  final selectedClassIds = RxList<String>();
  final classSchedules = RxMap<String, Map<String, Timestamp?>>();
  final classes = RxList<ClassroomModel>();
  final modules = RxList<Module>();
  final learningUnits = RxList<LearningUnit>();
  final isLoading = RxBool(false);
  final classLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final studyProgram = Rxn<StudyProgram>();
  final outputLanguage = RxString('en');

  final languages = [
    {'code': 'id', 'name': 'Indonesia'},
    {'code': 'en', 'name': 'English'},
    {'code': 'ar', 'name': 'Arabic'},
  ];

  final aiPromptController = TextEditingController();
  final RxBool isGeneratingAi = false.obs;
  final RxString selectedAiLanguage = 'English'.obs; // Matches Lesson Plan logic

  OpenAIClient? openAIClient;

  AssignmentGraderFormController({
    required this.studyProgramId,
    this.activity,
    required this.context,
  });

  @override
  void onInit() {
    super.onInit();
    _initializeOpenAI();
    if (activity == null) {
      addRubricItem();
    }
    loadInitialData();
  }

  Future<void> _initializeOpenAI() async {
    final apiKey = Get.find<InstitutionSettingController>().schoolSetting.value?.gptApiKey ?? '';
    if (apiKey.isNotEmpty) {
      openAIClient = OpenAIClient(apiKey: apiKey);
      try {
        final models = await openAIClient!.listModels();
        //debugPrint('Available OpenAI models: ${models.data.map((m) => m.id).join(', ')}');
      } catch (e) {
        //debugPrint('Error initializing OpenAI: $e');
        AppSnackbar.error(context, 'Failed to initialize AI service: $e');
      }
    } else {
      AppSnackbar.warning(context, 'OpenAI API key not configured. AI description generation will be skipped.');
    }
  }

  void addRubricItem() {
    rubricItems.add(RubricItem(content: '', description: '', score: 0));
    rubricContentControllers.add(TextEditingController());
    rubricDescriptionControllers.add(TextEditingController());
    rubricScoreControllers.add(TextEditingController());
    rubricItems.refresh();
    rubricContentControllers.refresh();
    rubricDescriptionControllers.refresh();
    rubricScoreControllers.refresh();
  }

  void removeRubricItem(int index) {
    if (rubricItems.length > 1) {
      rubricItems.removeAt(index);
      rubricContentControllers[index].dispose();
      rubricDescriptionControllers[index].dispose();
      rubricScoreControllers[index].dispose();
      rubricContentControllers.removeAt(index);
      rubricDescriptionControllers.removeAt(index);
      rubricScoreControllers.removeAt(index);
      rubricItems.refresh();
      rubricContentControllers.refresh();
      rubricDescriptionControllers.refresh();
      rubricScoreControllers.refresh();
    } else {
      AppSnackbar.warning(context, 'At least one rubric item is required.');
    }
  }

  void updateRubricItem(int index, {String? content, String? description, String? score}) {
    rubricItems[index] = RubricItem(
      content: content ?? rubricItems[index].content,
      description: description ?? rubricItems[index].description,
      score: int.tryParse(score ?? rubricItems[index].score.toString()) ?? rubricItems[index].score,
    );
    rubricItems.refresh();
  }

  Future<void> loadInitialData() async {
    firstLoading.value = true;
    try {
      studyProgram.value = await FirebaseService.getItemById<StudyProgram>(
        collectionRef: Get.find<FirestoreReferences>().studyProgramRef,
        id: studyProgramId,
        fromFirestore: (doc) => StudyProgram.fromFirestore(doc),
      );

      if (studyProgram.value == null) {
        isLoading.value = false;
        firstLoading.value = false;
        return;
      }
      await Future.wait([
        loadModules(),
        if (activity != null) loadActivity(),
      ]);
    } catch (e) {
      AppSnackbar.error(context, 'Error loading initial data: $e');
    } finally {
      firstLoading.value = false;
    }
  }

  Future<void> loadModules() async {
    try {
      isLoading.value = true;
      final snapshot = await dbRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      modules.value = snapshot.docs.map((doc) => Module.fromFirestore(doc)).toList();
    } catch (e) {
      AppSnackbar.error(context, 'Error loading modules: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadLearningUnits({bool isUserTriggered = false}) async {
    try {
      isLoading.value = true;
      learningUnits.clear();
      selectedLearningUnit.value = null;
      selectedClassIds.clear();
      classSchedules.clear();
      if (isUserTriggered) {
        classes.clear();
      }
      if (selectedModule.value != null) {
        final snapshot = await dbRefs.learningUnitRef.where('moduleId', isEqualTo: selectedModule.value!.id).where('studyProgramId', isEqualTo: studyProgramId).get();
        learningUnits.value = snapshot.docs.map((doc) => LearningUnit.fromFirestore(doc)).toList();
      }
    } catch (e) {
      AppSnackbar.error(context, 'Error loading learning units: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadClasses() async {
    try {
      if (classLoading.value) return;
      classLoading.value = true;
      classes.clear();
      selectedClassIds.clear();
      classSchedules.clear();

      if (selectedLearningUnit.value != null && selectedLearningUnit.value!.assignedClassIds != null && selectedLearningUnit.value!.assignedClassIds!.isNotEmpty) {
        final classIds = selectedLearningUnit.value!.assignedClassIds!;
        final loadedClasses = await AcademyService.getClassroomByListId(classIds);
        classes.assignAll(loadedClasses);

        selectedClassIds.addAll(classIds);

        final now = Timestamp.now();
        for (var classId in classIds) {
          classSchedules[classId] = {
            'startTime': now,
            'endTime': now,
          };
        }
        classSchedules.refresh();
      }
    } catch (e) {
      AppSnackbar.error(context, 'Error loading classes: $e');
    } finally {
      classLoading.value = false;
    }
  }

  void setClassSchedule(
    String classId, {
    Timestamp? startTime,
    Timestamp? endTime,
  }) {
    classSchedules[classId] = {
      'startTime': startTime ?? classSchedules[classId]?['startTime'] ?? Timestamp.now(),
      'endTime': endTime ?? classSchedules[classId]?['endTime'] ?? Timestamp.now(),
    };
    classSchedules.refresh();
  }

  Future<void> loadActivity() async {
    if (activity != null) {
      isLoading.value = true;
      try {
        if (activity!.classSchedules != null) {
          classSchedules.value = activity!.classSchedules!.map(
            (key, value) => MapEntry(
              key,
              {
                'startTime': value['startTime'],
                'endTime': value['endTime'],
              },
            ),
          );
          selectedClassIds.addAll(activity!.assignedClassIds ?? []);
        }
        titleController.text = activity!.title;
        assignmentDetailsController.text = activity!.aiAssignmentGraderDetails ?? '';
        gradingInstructionsController.text = activity!.aiAssignmentGraderInstructions ?? '';
        briefDescriptionController.text = activity!.briefDescription ?? '';
        outputLanguage.value = activity!.aiLanguage ?? 'en';

        if (activity!.aiRubricItems != null && activity!.aiRubricItems!.isNotEmpty) {
          rubricItems.assignAll(activity!.aiRubricItems!);
          rubricContentControllers.assignAll(
            activity!.aiRubricItems!.map((item) => TextEditingController(text: item.content)).toList(),
          );
          rubricDescriptionControllers.assignAll(
            activity!.aiRubricItems!.map((item) => TextEditingController(text: item.description)).toList(),
          );
          rubricScoreControllers.assignAll(
            activity!.aiRubricItems!.map((item) => TextEditingController(text: item.score.toString())).toList(),
          );
        } else {
          addRubricItem();
        }

        if (activity!.moduleId != null) {
          final moduleDoc = await dbRefs.learningModuleRef.doc(activity!.moduleId).get();
          if (moduleDoc.exists) {
            selectedModule.value = Module.fromFirestore(moduleDoc);
            await loadLearningUnits(isUserTriggered: false);
          } else {
            AppSnackbar.warning(context, 'Module not found for this assignment grader. Please select a new module.');
          }
        }
        if (activity!.unitId != null) {
          final unitDoc = await dbRefs.learningUnitRef.doc(activity!.unitId).get();
          if (unitDoc.exists) {
            selectedLearningUnit.value = LearningUnit.fromFirestore(unitDoc);
            await loadClasses();
          } else {
            AppSnackbar.warning(context, 'Learning unit not found for this assignment grader. Please select a new learning unit.');
          }
        }
      } catch (e) {
        AppSnackbar.error(context, 'Error loading activity: $e');
      } finally {
        isLoading.value = false;
      }
    }
  }

  Future<String?> generateAIDescription() async {
    if (openAIClient == null) {
      AppSnackbar.warning(context, 'AI service not available. Description will not be generated.');
      return null;
    }

    try {
      final rubricItemsString = rubricItems.map((item) => 'Content: ${item.content}, Description: ${item.description}, Score: ${item.score}').join('; ');
      final prompt =
          'Summarize and clarify the following assignment details, grading instructions, and rubric items into a structured assignment grader content. '
          'Assignment details: "${assignmentDetailsController.text.trim()}". '
          'Grading instructions: "${gradingInstructionsController.text.trim()}". '
          'Rubric items: "$rubricItemsString". '
          'Output language: ${languages.firstWhere((lang) => lang['code'] == outputLanguage.value, orElse: () => {'name': 'English'})['name']!}. '
          'Ensure the output is clear, concise, and suitable as a grader instruction for students. Return a JSON object with field: "description".';

      final completion = await openAIClient!.createChatCompletion(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId(gptModel),
          messages: [
            ChatCompletionMessage.system(content: 'You are an AI assistant that generates structured assignment grader content. Respond with a valid JSON object containing a "description" field.'),
            ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(prompt)),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            jsonSchema: JsonSchemaObject(
              name: 'AssignmentGrader',
              description: 'Structured assignment grader content',
              strict: true,
              schema: {
                'type': 'object',
                'properties': {
                  'description': {'type': 'string'},
                },
                'required': ['description'],
                'additionalProperties': false,
              },
            ),
          ),
        ),
      );

      final response = completion.choices.first.message.content;
      final decodedResponse = AppHelper.jsonDecodeHelper(response);
      return decodedResponse['description'] as String?;
    } catch (e) {
      AppSnackbar.error(context, 'Error generating AI description: $e');
      return null;
    }
  }

  Future<void> saveData(BuildContext context) async {
    if (!formKey.currentState!.saveAndValidate()) {
      AppSnackbar.error(context, AppHelper.translate('form_validation_failed'));
      return;
    }
    if (selectedModule.value == null || selectedLearningUnit.value == null) {
      AppSnackbar.error(context, AppHelper.translate('required_fields_missing'));
      return;
    }
    if (rubricItems.isEmpty || rubricItems.any((item) => item.content.isEmpty || item.description.isEmpty || item.score == 0)) {
      AppSnackbar.error(context, 'At least one rubric item with content, description, and valid score is required.');
      return;
    }
    if (assignmentDetailsController.text.isEmpty || gradingInstructionsController.text.isEmpty) {
      AppSnackbar.error(context, 'Assignment details and grading instructions are required.');
      return;
    }
    final invalidClassIds = classSchedules.keys.where((classId) => !classes.any((c) => c.id == classId)).toList();
    if (invalidClassIds.isNotEmpty) {
      final invalidClassNames = await Future.wait(
        invalidClassIds.map((id) async {
          final doc = await dbRefs.classroomRef.doc(id).get();
          return doc.exists ? ClassroomModel.fromFirestore(doc).name ?? 'Unknown Class' : 'Unknown Class ($id)';
        }),
      );
      AppSnackbar.error(
        context,
        'The following classes are not available in the current module or learning unit: ${invalidClassNames.join(', ')}. Please remove them before saving.',
      );
      return;
    }
    isLoading.value = true;
    try {
      final validClassIds = selectedClassIds
          .where(
            (e) => (selectedModule.value?.assignedClassIds ?? []).contains(e) && (studyProgram.value?.assignedClassIds ?? []).contains(e) && (selectedLearningUnit.value?.assignedClassIds ?? []).contains(e),
          )
          .toList();

      //final aiDescription = await generateAIDescription() ?? '';

      final activityData = Activity(
        id: activity?.id ?? dbRefs.activityRef.doc().id,
        userId: studyProgram.value?.userId ?? dbRefs.auth.currentUser!.uid,
        code: (activity?.code ?? '') == '' ? AppHelper.generateRandomUppercaseString(4) : activity?.code,
        studyProgramId: studyProgramId,
        moduleId: selectedModule.value!.id,
        unitId: selectedLearningUnit.value!.id,
        type: ActivityType.assignmentGrader,
        title: titleController.text,
        order: activity?.order ?? 0,
        lockSettingsByClass: {},
        assignedClassIds: validClassIds,
        classSchedules: classSchedules.isNotEmpty
            ? Map.fromEntries(
                classSchedules.entries.where((entry) => validClassIds.contains(entry.key)).map((entry) => MapEntry(entry.key, {'startTime': entry.value['startTime'], 'endTime': entry.value['endTime']})),
              )
            : null,
        aiAssignmentGraderDetails: assignmentDetailsController.text.isNotEmpty ? assignmentDetailsController.text : null,
        aiAssignmentGraderInstructions: gradingInstructionsController.text.isNotEmpty ? gradingInstructionsController.text : null,
        aiRubricItems: rubricItems.isNotEmpty ? rubricItems.toList() : null,
        aiLanguage: outputLanguage.value,
        aiAllowAssignmentGraderSubmission: true,
        briefDescription: briefDescriptionController.text,
      );
      await dbRefs.activityRef.doc(activityData.id).set(activityData.toFirebase(), SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('assignment_grader_saved').toSentenceCase());
      Navigator.pop(context, activityData);
    } catch (e) {
      AppSnackbar.error(context, 'Error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // ---------------------------------------------------------------------------
  // AI GENERATION LOGIC
  // ---------------------------------------------------------------------------

  void setAiLanguage(String language) {
    selectedAiLanguage.value = language;
  }

  Future<void> generateAiContent() async {
    if (openAIClient == null) {
      AppSnackbar.error(context, AppHelper.translate('openai_api_key_not_configured'));
      return;
    }

    if (aiPromptController.text.trim().isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('please_enter_prompt'));
      return;
    }

    isGeneratingAi.value = true;
    try {
      final language = selectedAiLanguage.value;
      final topic = aiPromptController.text.trim();

      String linguisticInstruction = "";
      if (language == 'Indonesian') {
        linguisticInstruction = '''
        IMPORTANT LINGUISTIC STYLE FOR INDONESIAN:
        - Do NOT use imperative/command sentences (Kalimat Perintah).
        - You MUST use Active/Descriptive sentences (Kalimat Aktif) starting with the prefix "Me-".
        ''';
      }

      final prompt =
          '''
      Generate a detailed assignment grader configuration in $language for the topic: "$topic".
      
      Required fields:
      1. Title: The title of the assignment.
      2. Brief Description: A short summary (1-2 sentences).
      3. Assignment Details: Detailed description of what the student needs to do.
      4. Grading Instructions: Instructions for the AI or grader on how to evaluate the work.
      5. Rubric Items: A list of criteria. 
         - For each item provide: 'content' (the criteria name), 'description' (details), and 'score' (integer max points).
      ''';

      final completion = await openAIClient!.createChatCompletion(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId(gptModel),
          messages: [
            ChatCompletionMessage.system(
              content: 'You are an expert academic evaluator. $linguisticInstruction',
            ),
            ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(prompt)),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            jsonSchema: JsonSchemaObject(
              name: 'AssignmentGrader',
              strict: true,
              schema: {
                'type': 'object',
                'properties': {
                  'title': {'type': 'string'},
                  'briefDescription': {'type': 'string'},
                  'assignmentDetails': {'type': 'string'},
                  'gradingInstructions': {'type': 'string'},
                  'rubricItems': {
                    'type': 'array',
                    'items': {
                      'type': 'object',
                      'properties': {
                        'content': {'type': 'string'},
                        'description': {'type': 'string'},
                        'score': {'type': 'integer'},
                      },
                      'required': ['content', 'description', 'score'],
                      'additionalProperties': false,
                    },
                  },
                },
                'required': ['title', 'briefDescription', 'assignmentDetails', 'gradingInstructions', 'rubricItems'],
                'additionalProperties': false,
              },
            ),
          ),
        ),
      );

      final responseContent = completion.choices.first.message.content;
      if (responseContent != null) {
        final data = AppHelper.jsonDecodeHelper(responseContent);
        _populateFormFromAi(data);
        AppSnackbar.success(context, AppHelper.translate('content_generated_successfully').toSentenceCase());
      }
    } catch (e) {
      debugPrint('Error generating content: $e');
      AppSnackbar.error(context, '${AppHelper.translate('error_generating_content')}: $e');
    } finally {
      isGeneratingAi.value = false;
    }
  }

  void _populateFormFromAi(Map<String, dynamic> data) {
    if (titleController.text.isEmpty) {
      titleController.text = (data['title'] ?? aiPromptController.text.trim()).toString().toTitleCase();
    }

    briefDescriptionController.text = data['briefDescription'] ?? '';
    assignmentDetailsController.text = data['assignmentDetails'] ?? '';
    gradingInstructionsController.text = data['gradingInstructions'] ?? '';

    // Handle Rubric Items
    final List<dynamic> newRubrics = data['rubricItems'] ?? [];

    if (newRubrics.isNotEmpty) {
      // Clear existing rubrics
      rubricItems.clear();
      for (var c in rubricContentControllers) c.dispose();
      for (var c in rubricDescriptionControllers) c.dispose();
      for (var c in rubricScoreControllers) c.dispose();

      rubricContentControllers.clear();
      rubricDescriptionControllers.clear();
      rubricScoreControllers.clear();

      // Add new rubrics
      for (var item in newRubrics) {
        final score = item['score'] ?? 10;
        final rubric = RubricItem(
          content: item['content'] ?? '',
          description: item['description'] ?? '',
          score: score is int ? score : int.tryParse(score.toString()) ?? 10,
        );

        rubricItems.add(rubric);
        rubricContentControllers.add(TextEditingController(text: rubric.content));
        rubricDescriptionControllers.add(TextEditingController(text: rubric.description));
        rubricScoreControllers.add(TextEditingController(text: rubric.score.toString()));
      }

      // Refresh Lists
      rubricItems.refresh();
      rubricContentControllers.refresh();
      rubricDescriptionControllers.refresh();
      rubricScoreControllers.refresh();
    }
  }

  @override
  void onClose() {
    titleController.dispose();
    assignmentDetailsController.dispose();
    gradingInstructionsController.dispose();
    for (var controller in rubricContentControllers) {
      controller.dispose();
    }
    for (var controller in rubricDescriptionControllers) {
      controller.dispose();
    }
    for (var controller in rubricScoreControllers) {
      controller.dispose();
    }
    super.onClose();
  }
}
