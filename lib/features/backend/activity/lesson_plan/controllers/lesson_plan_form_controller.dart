// lesson_plan_form_controller.dart
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:openai_dart/openai_dart.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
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

class LessonPlanFormController extends GetxController {
  final String studyProgramId;
  final Activity? activity;
  final BuildContext context;
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  // Changed to standard FormState
  final formKey = GlobalKey<FormState>();

  // --- AI Generation State ---
  final aiPromptController = TextEditingController();
  final RxBool isGeneratingAi = false.obs;
  final RxString selectedAiLanguage = 'English'.obs;
  OpenAIClient? openAIClient;

  // --- PDF Extraction State ---
  final aiPdfContextText = RxString('');
  final aiPdfFileName = RxnString();
  final isExtractingPdf = RxBool(false);

  // --- Form Controllers ---
  final titleController = TextEditingController();
  final overviewController = TextEditingController();
  final objectivesController = TextEditingController();
  final materialsController = TextEditingController();
  final assessmentController = TextEditingController();
  final homeworkController = TextEditingController();

  // Procedures
  final procedureSteps = RxList<ProcedureStep>();
  final procedureTitleControllers = RxList<TextEditingController>();
  final procedureDescriptionControllers = RxList<TextEditingController>();
  final procedureDurationControllers = RxList<TextEditingController>();

  // --- Data State ---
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

  LessonPlanFormController({
    required this.studyProgramId,
    this.activity,
    required this.context,
  });

  @override
  void onInit() {
    super.onInit();
    _initializeOpenAI();

    if (activity == null) {
      addProcedureStep();
    }
    loadInitialData();
  }

  // ---------------------------------------------------------------------------
  // AI GENERATION & PDF LOGIC
  // ---------------------------------------------------------------------------

  Future<void> _initializeOpenAI() async {
    try {
      final settingsController = Get.find<InstitutionSettingController>();
      final apiKey = settingsController.schoolSetting.value?.gptApiKey ?? '';

      if (apiKey.isNotEmpty) {
        openAIClient = OpenAIClient(apiKey: apiKey);
      }
    } catch (e) {
      debugPrint('Error initializing OpenAI: $e');
    }
  }

  void setAiLanguage(String language) {
    selectedAiLanguage.value = language;
  }

  Future<void> pickAndExtractPdfForAi() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        isExtractingPdf.value = true;

        final pickedFile = result.files.single;
        aiPdfFileName.value = pickedFile.name;

        Uint8List? fileBytes;

        if (kIsWeb) {
          fileBytes = pickedFile.bytes;
        } else {
          if (pickedFile.bytes != null) {
            fileBytes = pickedFile.bytes;
          } else if (pickedFile.path != null) {
            fileBytes = await File(pickedFile.path!).readAsBytes();
          }
        }

        if (fileBytes == null) {
          AppSnackbar.error(context, 'Data file kosong atau gagal dibaca.');
          isExtractingPdf.value = false;
          return;
        }

        final PdfDocument document = PdfDocument(inputBytes: fileBytes);
        final PdfTextExtractor extractor = PdfTextExtractor(document);
        String extractedText = extractor.extractText();

        document.dispose();

        if (extractedText.length > 15000) {
          extractedText = extractedText.substring(0, 15000);
        }

        aiPdfContextText.value = extractedText;
        AppSnackbar.success(context, 'PDF berhasil diproses dan siap digunakan oleh AI.');
      }
    } catch (e) {
      debugPrint('Error extracting PDF: $e');
      AppSnackbar.error(context, 'Gagal membaca file PDF.');
      aiPdfFileName.value = null;
      aiPdfContextText.value = '';
    } finally {
      isExtractingPdf.value = false;
    }
  }

  Future<void> generateAiContent() async {
    if (openAIClient == null) {
      AppSnackbar.error(context, AppHelper.translate('openai_api_key_not_configured'));
      return;
    }

    // Ubah validasi: sekarang boleh memproses jika Learning Unit memiliki deskripsi[cite: 26]
    final hasLearningUnitContext = selectedLearningUnit.value?.briefDescription?.isNotEmpty == true;

    if (aiPromptController.text.trim().isEmpty && aiPdfContextText.value.isEmpty && !hasLearningUnitContext) {
      AppSnackbar.error(context, 'Silakan pilih Learning Unit dengan deskripsi, unggah PDF, atau masukkan instruksi.');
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
        - Example: Use "Menjelaskan konsep" instead of "Jelaskan konsep".
        - Example: Use "Memberikan kuis" instead of "Beri kuis".
        ''';
      }

      // --- INJEKSI KONTEKS LEARNING UNIT ---[cite: 26]
      String unitContextPrompt = "";
      if (hasLearningUnitContext) {
        unitContextPrompt =
            '''
        Learning Unit Context:
        Title: ${selectedLearningUnit.value!.title}
        Description/Material: ${selectedLearningUnit.value!.briefDescription}
        Use this learning unit context as the foundational material for the lesson plan.
        ''';
      }

      String pdfContextPrompt = "";
      if (aiPdfContextText.value.isNotEmpty) {
        pdfContextPrompt =
            '''
        Based on the following document context, generate the lesson plan. 
        Extract the most relevant concepts, materials, and procedures from this text:
        """
        ${aiPdfContextText.value}
        """
        ''';
      }

      final prompt =
          '''
      Generate a detailed lesson plan in $language.
      Topic/Additional Instructions: "${topic.isNotEmpty ? topic : 'Create a lesson plan based on the provided context'}".
      
      $unitContextPrompt
      $pdfContextPrompt
      
      Required fields:
      1. Overview: Summary.
      2. Objectives: List of objectives.
      3. Materials: List of materials.
      4. Assessment: Evaluation methods.
      5. Procedure: A step-by-step guide. 
         - For each step provide: 'title', 'description', and 'duration'.
         - IMPORTANT: Do NOT mention the duration inside the 'description' text. The duration has its own field.
      
      Ensure the tone is professional.
      ''';

      final completion = await openAIClient!.createChatCompletion(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId(gptModel),
          messages: [
            ChatCompletionMessage.system(
              content: 'You are an expert curriculum developer. $linguisticInstruction',
            ),
            ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(prompt)),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            jsonSchema: JsonSchemaObject(
              name: 'LessonPlan',
              strict: true,
              schema: {
                'type': 'object',
                'properties': {
                  'overview': {'type': 'string'},
                  'objectives': {'type': 'string'},
                  'materials': {'type': 'string'},
                  'assessment': {'type': 'string'},
                  'procedures': {
                    'type': 'array',
                    'items': {
                      'type': 'object',
                      'properties': {
                        'title': {'type': 'string'},
                        'description': {'type': 'string'},
                        'duration': {'type': 'string'},
                      },
                      'required': ['title', 'description', 'duration'],
                      'additionalProperties': false,
                    },
                  },
                },
                'required': ['overview', 'objectives', 'materials', 'assessment', 'procedures'],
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
        AppSnackbar.success(context, AppHelper.translate('lesson_plan_generated_successfully'));
      }
    } catch (e) {
      debugPrint('Error generating lesson plan: $e');
      AppSnackbar.error(context, '${AppHelper.translate('error_generating_content')}: $e');
    } finally {
      isGeneratingAi.value = false;
    }
  }

  void _populateFormFromAi(Map<String, dynamic> data) {
    if (titleController.text.isEmpty) {
      titleController.text = aiPromptController.text.trim().toTitleCase();
    }

    // Directly update text controllers
    overviewController.text = data['overview'] ?? '';
    objectivesController.text = data['objectives'] ?? '';
    materialsController.text = data['materials'] ?? '';
    assessmentController.text = data['assessment'] ?? '';

    // Handle Procedures
    final List<dynamic> newProcedures = data['procedures'] ?? [];

    if (newProcedures.isNotEmpty) {
      // Clear existing
      procedureSteps.clear();
      for (var c in procedureTitleControllers) {
        c.dispose();
      }
      for (var c in procedureDescriptionControllers) {
        c.dispose();
      }
      for (var c in procedureDurationControllers) {
        c.dispose();
      }
      procedureTitleControllers.clear();
      procedureDescriptionControllers.clear();
      procedureDurationControllers.clear();

      // Add new
      for (var item in newProcedures) {
        final step = ProcedureStep(
          title: item['title'] ?? '',
          description: item['description'] ?? '',
          duration: item['duration'] ?? '',
        );
        procedureSteps.add(step);

        procedureTitleControllers.add(TextEditingController(text: step.title));
        procedureDescriptionControllers.add(TextEditingController(text: step.description));
        procedureDurationControllers.add(TextEditingController(text: step.duration));
      }

      // Refresh Lists
      procedureSteps.refresh();
      procedureTitleControllers.refresh();
      procedureDescriptionControllers.refresh();
      procedureDurationControllers.refresh();
    }
  }

  // ---------------------------------------------------------------------------
  // PROCEDURE MANAGEMENT
  // ---------------------------------------------------------------------------

  void addProcedureStep() {
    procedureSteps.add(ProcedureStep(title: '', description: ''));
    procedureTitleControllers.add(TextEditingController());
    procedureDescriptionControllers.add(TextEditingController());
    procedureDurationControllers.add(TextEditingController());
    procedureSteps.refresh();
  }

  void removeProcedureStep(int index) {
    if (procedureSteps.length > 1) {
      procedureSteps.removeAt(index);
      procedureTitleControllers[index].dispose();
      procedureDescriptionControllers[index].dispose();
      procedureDurationControllers[index].dispose();
      procedureTitleControllers.removeAt(index);
      procedureDescriptionControllers.removeAt(index);
      procedureDurationControllers.removeAt(index);
      procedureSteps.refresh();
    } else {
      AppSnackbar.warning(context, 'At least one procedure step is required.');
    }
  }

  void updateProcedureStep(int index, {String? title, String? description, String? duration}) {
    procedureSteps[index] = ProcedureStep(
      title: title ?? procedureSteps[index].title,
      description: description ?? procedureSteps[index].description,
      duration: duration ?? procedureSteps[index].duration,
    );
    procedureSteps.refresh();
  }

  // ---------------------------------------------------------------------------
  // DATA LOADING (Standard)
  // ---------------------------------------------------------------------------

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
          classSchedules[classId] = {'startTime': now, 'endTime': now};
        }
        classSchedules.refresh();
      }
    } catch (e) {
      AppSnackbar.error(context, 'Error loading classes: $e');
    } finally {
      classLoading.value = false;
    }
  }

  void setClassSchedule(String classId, {Timestamp? startTime, Timestamp? endTime}) {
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
            (key, value) => MapEntry(key, {'startTime': value['startTime'], 'endTime': value['endTime']}),
          );
          selectedClassIds.addAll(activity!.assignedClassIds ?? []);
        }
        titleController.text = activity!.title;
        overviewController.text = activity!.lessonPlanOverview ?? '';
        objectivesController.text = activity!.lessonPlanObjectives ?? '';
        materialsController.text = activity!.lessonPlanMaterials ?? '';
        assessmentController.text = activity!.lessonPlanAssessment ?? '';
        homeworkController.text = activity!.lessonPlanHomework ?? '';

        if (activity!.lessonPlanProcedure != null && activity!.lessonPlanProcedure!.isNotEmpty) {
          procedureSteps.assignAll(activity!.lessonPlanProcedure!);
          procedureTitleControllers.assignAll(
            activity!.lessonPlanProcedure!.map((step) => TextEditingController(text: step.title)).toList(),
          );
          procedureDescriptionControllers.assignAll(
            activity!.lessonPlanProcedure!.map((step) => TextEditingController(text: step.description)).toList(),
          );
          procedureDurationControllers.assignAll(
            activity!.lessonPlanProcedure!.map((step) => TextEditingController(text: step.duration ?? '')).toList(),
          );
        } else {
          addProcedureStep();
        }

        if (activity!.moduleId != null) {
          final moduleDoc = await dbRefs.learningModuleRef.doc(activity!.moduleId).get();
          if (moduleDoc.exists) {
            selectedModule.value = Module.fromFirestore(moduleDoc);
            await loadLearningUnits(isUserTriggered: false);
          }
        }
        if (activity!.unitId != null) {
          final unitDoc = await dbRefs.learningUnitRef.doc(activity!.unitId).get();
          if (unitDoc.exists) {
            selectedLearningUnit.value = LearningUnit.fromFirestore(unitDoc);
            await loadClasses();
          }
        }
      } catch (e) {
        AppSnackbar.error(context, 'Error loading activity: $e');
      } finally {
        isLoading.value = false;
      }
    }
  }

  // ---------------------------------------------------------------------------
  // SAVE LOGIC
  // ---------------------------------------------------------------------------

  Future<void> saveData(BuildContext context) async {
    // 1. Validate Form using Standard FormState
    if (!formKey.currentState!.validate()) {
      AppSnackbar.error(context, AppHelper.translate('form_validation_failed'));
      return;
    }

    // 2. Custom Validations
    if (selectedModule.value == null || selectedLearningUnit.value == null) {
      AppSnackbar.error(context, AppHelper.translate('required_fields_missing'));
      return;
    }
    if (procedureSteps.isEmpty || procedureSteps.any((step) => step.title.isEmpty || step.description.isEmpty)) {
      AppSnackbar.error(context, 'At least one procedure step with a title and description is required.');
      return;
    }

    final invalidClassIds = classSchedules.keys.where((classId) => !classes.any((c) => c.id == classId)).toList();
    if (invalidClassIds.isNotEmpty) {
      AppSnackbar.error(context, 'Some classes are invalid. Please remove them before saving.');
      return;
    }

    isLoading.value = true;
    try {
      final validClassIds = selectedClassIds
          .where(
            (e) => (selectedModule.value?.assignedClassIds ?? []).contains(e) && (studyProgram.value?.assignedClassIds ?? []).contains(e) && (selectedLearningUnit.value?.assignedClassIds ?? []).contains(e),
          )
          .toList();

      final activityData = Activity(
        id: activity?.id ?? dbRefs.activityRef.doc().id,
        code: (activity?.code ?? '') == '' ? AppHelper.generateRandomUppercaseString(4) : activity?.code,
        userId: studyProgram.value?.userId ?? dbRefs.auth.currentUser!.uid,
        studyProgramId: studyProgramId,
        moduleId: selectedModule.value!.id,
        unitId: selectedLearningUnit.value!.id,
        type: ActivityType.lessonPlan,
        title: titleController.text,
        order: activity?.order ?? 0,
        settingsByClass: {},
        assignedClassIds: validClassIds,
        classSchedules: classSchedules.isNotEmpty
            ? Map.fromEntries(
                classSchedules.entries.where((entry) => validClassIds.contains(entry.key)).map((entry) => MapEntry(entry.key, {'startTime': entry.value['startTime'], 'endTime': entry.value['endTime']})),
              )
            : null,
        lessonPlanOverview: overviewController.text.isNotEmpty ? overviewController.text : null,
        lessonPlanObjectives: objectivesController.text.isNotEmpty ? objectivesController.text : null,
        lessonPlanMaterials: materialsController.text.isNotEmpty ? materialsController.text : null,
        lessonPlanProcedure: procedureSteps.isNotEmpty ? procedureSteps.toList() : null,
        lessonPlanAssessment: assessmentController.text.isNotEmpty ? assessmentController.text : null,
        lessonPlanHomework: homeworkController.text.isNotEmpty ? homeworkController.text : null,
      );

      await dbRefs.activityRef.doc(activityData.id).set(activityData.toFirebase(), SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('lesson_plan_saved').toSentenceCase());
      Navigator.pop(context, activityData);
    } catch (e) {
      AppSnackbar.error(context, 'Error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    aiPromptController.dispose();
    titleController.dispose();
    overviewController.dispose();
    objectivesController.dispose();
    materialsController.dispose();
    assessmentController.dispose();
    homeworkController.dispose();
    for (var controller in procedureTitleControllers) {
      controller.dispose();
    }
    for (var controller in procedureDescriptionControllers) {
      controller.dispose();
    }
    for (var controller in procedureDurationControllers) {
      controller.dispose();
    }
    super.onClose();
  }
}
