// text_lesson_form_controller.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:markdown_quill/markdown_quill.dart';
import 'package:openai_dart/openai_dart.dart' hide Container;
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

class TextLessonFormController extends GetxController {
  final String studyProgramId;
  final Activity? activity;
  final BuildContext context;
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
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
  final lessonTextContent = RxList<Map<String, dynamic>>();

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

  // Translation Settings
  final isTranslatable = RxBool(false);
  final sourceLang = RxString('en');
  final targetLang = RxString('id');

  final Map<String, String> languages = {
    'en': 'English',
    'id': 'Indonesian',
    'de': 'German',
    'fr': 'French',
    'es': 'Spanish',
    'ja': 'Japanese',
    'ko': 'Korean',
    'zh': 'Chinese',
  };

  TextLessonFormController({
    required this.studyProgramId,
    this.activity,
    required this.context,
  });

  @override
  void onInit() {
    super.onInit();
    _initializeOpenAI();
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
        // [UPDATE] Menggunakan .withApiKey
        openAIClient = OpenAIClient.withApiKey(apiKey);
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
          AppSnackbar.error(context, AppHelper.translate("data_file_empty_or_failed"));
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
      }
    } catch (e) {
      debugPrint('Error extracting PDF: $e');
      AppSnackbar.error(context, AppHelper.translate("failed_to_read_pdf"));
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

    final hasLearningUnitContext = selectedLearningUnit.value?.briefDescription?.isNotEmpty == true;

    if (aiPromptController.text.trim().isEmpty && aiPdfContextText.value.isEmpty && !hasLearningUnitContext) {
      AppSnackbar.error(context, 'Silakan pilih Learning Unit dengan deskripsi, unggah PDF, atau masukkan instruksi.');
      return;
    }

    isGeneratingAi.value = true;
    try {
      final language = selectedAiLanguage.value;
      final topic = aiPromptController.text.trim();

      // --- INJEKSI KONTEKS LEARNING UNIT ---
      String unitContextPrompt = "";
      if (hasLearningUnitContext) {
        unitContextPrompt =
            '''
        Learning Unit Context:
        Title: ${selectedLearningUnit.value!.title}
        Description/Material: ${selectedLearningUnit.value!.briefDescription}
        Use this learning unit context as the core foundational material for the text lesson.
        ''';
      }

      String pdfContextPrompt = "";
      if (aiPdfContextText.value.isNotEmpty) {
        pdfContextPrompt =
            '''
        Based on the following document context, generate the text lesson content. 
        Extract the most relevant concepts, materials, or theories from this text:
        """
        ${aiPdfContextText.value}
        """
        ''';
      }

      final prompt =
          '''
      Create a comprehensive educational text lesson.
      Topic/Additional Instructions: "${topic.isNotEmpty ? topic : 'Create a lesson based on the provided context'}".
      
      $unitContextPrompt
      $pdfContextPrompt
      
      Configuration:
      - Primary Language: $language (IMPORTANT: If the request "$topic" explicitly asks for mixed languages e.g., "Campur Indo-Inggris", IGNORE the Primary Language setting and follow the user's request).
      - Format: Markdown.

      STRICT OUTPUT RULES:
      1. Do NOT repeat the user's prompt/request.
      2. START DIRECTLY with the Main Title using Markdown Header 1 (# The Actual Title).
      3. Structure the content using **##** for Section Headers. This is CRITICAL for splitting the content.
      4. Use **bold** for key terms.
      5. Use bullet points (-) for lists.
      ''';

      // [UPDATE] Pemanggilan chat.completions.create dan penyederhanaan ChatMessage
      final completion = await openAIClient!.chat.completions.create(
        ChatCompletionCreateRequest(
          model: gptModel,
          messages: [
            ChatMessage.system(
              'You are an expert educational content creator. You output clean Markdown content only.',
            ),
            ChatMessage.user(prompt),
          ],
          temperature: 1,
        ),
      );

      final responseContent = completion.choices.first.message.content;
      if (responseContent != null) {
        _populateContentFromAi(responseContent);
        AppSnackbar.success(context, AppHelper.translate('content_generated_successfully').toSentenceCase());
      }
    } catch (e) {
      debugPrint('Error generating content: $e');
      AppSnackbar.error(context, '${AppHelper.translate('error_generating_content')}: $e');
    } finally {
      isGeneratingAi.value = false;
    }
  }

  void _populateContentFromAi(String markdownContent) {
    String contentToProcess = markdownContent;

    // 1. Extract and Remove Title (# )
    final lines = markdownContent.split('\n');
    if (lines.isNotEmpty && lines.first.trim().startsWith('# ')) {
      // Set Title Form Field
      if (titleController.text.isEmpty || titleController.text == aiPromptController.text.trim().toTitleCase()) {
        String extractedTitle = lines.first.trim().substring(2).replaceAll('**', '').trim();
        titleController.text = extractedTitle;
      }
      lines.removeAt(0);
      contentToProcess = lines.join('\n').trim();
    } else if (titleController.text.isEmpty) {
      titleController.text = aiPromptController.text.trim().toTitleCase();
    }

    // 2. SMART SPLITTING: Divide content by "## " (Section Headers)
    List<String> sectionBlocks = [];
    List<String> currentBuffer = [];

    for (var line in contentToProcess.split('\n')) {
      if (line.trim().startsWith('## ')) {
        if (currentBuffer.isNotEmpty) {
          sectionBlocks.add(currentBuffer.join('\n').trim());
          currentBuffer = [];
        }
        currentBuffer.add(line);
      } else {
        currentBuffer.add(line);
      }
    }
    if (currentBuffer.isNotEmpty) {
      sectionBlocks.add(currentBuffer.join('\n').trim());
    }

    // 3. Process each block into Quill Delta
    try {
      final mdDocument = md.Document(
        encodeHtml: false,
        extensionSet: md.ExtensionSet.gitHubFlavored,
      );
      final mdToDelta = MarkdownToDelta(markdownDocument: mdDocument);

      for (var sectionMarkdown in sectionBlocks) {
        if (sectionMarkdown.isEmpty) continue;

        final delta = mdToDelta.convert(sectionMarkdown);
        final jsonEncodedContent = jsonEncode(delta.toJson());

        lessonTextContent.add({
          'type': 'text',
          'content': jsonEncodedContent,
        });
      }

      lessonTextContent.refresh();
    } catch (e) {
      debugPrint('Error converting Markdown to Delta: $e');
      AppSnackbar.error(context, 'Error formatting AI content.');
    }
  }

  // ---------------------------------------------------------------------------
  // DATA LOADING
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
        lessonTextContent.addAll(activity!.lessonTextContent ?? []);

        isTranslatable.value = activity!.isTranslatable ?? false;
        sourceLang.value = activity!.sourceLang ?? 'en';
        targetLang.value = activity!.targetLang ?? 'id';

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

  Future<void> saveData(BuildContext context) async {
    if (!formKey.currentState!.validate()) {
      AppSnackbar.error(context, AppHelper.translate('form_validation_failed'));
      return;
    }

    if (selectedModule.value == null || selectedLearningUnit.value == null) {
      AppSnackbar.error(context, AppHelper.translate('required_fields_missing'));
      return;
    }

    if (lessonTextContent.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate("content_cannot_be_empty"));
      return;
    }

    final invalidClassIds = classSchedules.keys.where((classId) => !classes.any((c) => c.id == classId)).toList();
    if (invalidClassIds.isNotEmpty) {
      AppSnackbar.error(context, 'Some classes are invalid.');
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
        type: ActivityType.textLesson,
        title: titleController.text,
        order: activity?.order ?? 0,
        settingsByClass: {},
        assignedClassIds: validClassIds,
        classSchedules: classSchedules.isNotEmpty
            ? Map.fromEntries(
                classSchedules.entries.where((entry) => validClassIds.contains(entry.key)).map((entry) => MapEntry(entry.key, {'startTime': entry.value['startTime'], 'endTime': entry.value['endTime']})),
              )
            : null,
        lessonTextContent: lessonTextContent,
        isTranslatable: isTranslatable.value,
        sourceLang: sourceLang.value,
        targetLang: targetLang.value,
      );
      await dbRefs.activityRef.doc(activityData.id).set(activityData.toFirebase(), SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('text_lesson_saved').toSentenceCase());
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
    super.onClose();
  }
}