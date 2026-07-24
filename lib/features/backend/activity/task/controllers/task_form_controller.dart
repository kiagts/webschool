// task_form_controller.dart
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:openai_dart/openai_dart.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/models/notification_item.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/fcm_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:file_picker/file_picker.dart';

class TaskFormController extends GetxController {
  final String studyProgramId;
  final Activity? activity;
  final BuildContext context;
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final formKey = GlobalKey<FormBuilderState>();

  final titleController = TextEditingController();
  final attachmentController = TextEditingController();
  final passingGradeController = TextEditingController();
  final priority = RxString('Medium');
  final selectedModule = Rxn<Module>();
  final selectedLearningUnit = Rxn<LearningUnit>();
  final rubricItems = RxList<Map<String, TextEditingController>>();
  final taskContent = RxList<Map<String, dynamic>>();
  final classSchedules = RxMap<String, Map<String, dynamic>>();
  final classMembers = RxList<UserModel>();
  final attachmentFile = Rxn<PlatformFile>();
  final isLoading = RxBool(false);
  final classLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final classes = RxList<ClassroomModel>();
  final modules = RxList<Module>();
  final learningUnits = RxList<LearningUnit>();
  final subjects = RxList<SubjectModel>();
  final studyProgram = Rxn<StudyProgram>();

  // --- AI Generation State ---
  final aiPromptController = TextEditingController();
  final RxBool isGeneratingAi = false.obs;
  final RxString selectedAiLanguage = 'English'.obs;
  OpenAIClient? openAIClient;

  // State untuk PDF Extraction
  final aiPdfContextText = RxString('');
  final aiPdfFileName = RxnString();
  final isExtractingPdf = RxBool(false);

  TaskFormController({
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
      if (rubricItems.isEmpty) {
        addRubricItem();
      }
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
      if (isUserTriggered) {
        classes.clear();
        classSchedules.clear();
        classSchedules.refresh();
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
      if (classLoading.value) {
        return;
      }
      classLoading.value = true;

      final classIds = <String>{};
      if (selectedLearningUnit.value != null && selectedLearningUnit.value!.assignedClassIds != null && selectedLearningUnit.value!.assignedClassIds!.isNotEmpty) {
        classIds.addAll(selectedLearningUnit.value!.assignedClassIds!);
      }

      if (classIds.isNotEmpty) {
        final loadedClasses = await AcademyService.getClassroomByListId(classIds.toList());
        classes.assignAll(loadedClasses);
      } else {
        classes.clear();
      }

      classSchedules.refresh();
    } catch (e) {
      AppSnackbar.error(context, 'Error loading classes: $e');
    } finally {
      classLoading.value = false;
    }
  }

  void addRubricItem() {
    rubricItems.add({
      'criterion': TextEditingController(),
      'points': TextEditingController(),
    });
    rubricItems.refresh();
    updateFormState();
  }

  void removeRubricItem(Map<String, TextEditingController> item) {
    rubricItems.remove(item);
    rubricItems.refresh();
    updateFormState();
  }

  void updateFormState() {
    formKey.currentState?.patchValue({
      for (var i = 0; i < rubricItems.length; i++) 'criterion_$i': rubricItems[i]['criterion']?.text ?? '',
      for (var i = 0; i < rubricItems.length; i++) 'points_$i': rubricItems[i]['points']?.text ?? '',
    });
  }

  void removeContent(Map<String, dynamic> content) {
    taskContent.remove(content);
    taskContent.refresh();
  }

  void setClassSchedule(
    String classId, {
    Timestamp? startTime,
    Timestamp? endTime,
    bool? isGroupTask,
    int? groupCount,
    List<Map<String, dynamic>>? groups,
  }) {
    classSchedules[classId] = {
      'startTime': startTime,
      'endTime': endTime,
      'isGroupTask': isGroupTask ?? false,
      'groupCount': groupCount ?? 0,
      'groups': groups ?? [],
    };
    classSchedules.refresh();
  }

  Future<String?> uploadAttachment(PlatformFile? file, String url) async {
    if (file == null) return url.isNotEmpty ? url : null;
    final path = 'task_attachments/$studyProgramId/${DateTime.now().millisecondsSinceEpoch}_${file.name}';
    final taskSnapshot = await StorageService.uploadDocumentFile(path: path, file: file);
    if (taskSnapshot == null) {
      AppSnackbar.error(context, 'Error uploading attachment');
      return null;
    }
    final downloadUrl = await taskSnapshot.ref.getDownloadURL();
    return downloadUrl;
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
                'isGroupTask': activity!.taskIsGroupTask?[key] ?? false,
                'groupCount': activity!.taskGroups?[key]?.length ?? 0,
                'groups':
                    activity!.taskGroups?[key]
                        ?.map(
                          (g) => {
                            'studentIds': g.memberIds,
                            'leaderId': g.leaderId,
                          },
                        )
                        .toList() ??
                    <Map<String, dynamic>>[],
              },
            ),
          );
        }

        titleController.text = activity!.title;
        attachmentController.text = activity!.attachment ?? '';
        passingGradeController.text = activity!.taskPassingGrade?.toString() ?? '';
        priority.value = activity!.taskPriority ?? 'Medium';
        taskContent.value = activity!.taskContent ?? [];
        rubricItems.value =
            activity!.taskRubric
                ?.map(
                  (r) => {
                    'criterion': TextEditingController(text: r['description']),
                    'points': TextEditingController(text: r['score'].toString()),
                  },
                )
                .toList() ??
            [];

        if (activity!.moduleId != null) {
          final moduleDoc = await dbRefs.learningModuleRef.doc(activity!.moduleId).get();
          if (moduleDoc.exists) {
            selectedModule.value = Module.fromFirestore(moduleDoc);
            await loadLearningUnits(isUserTriggered: false);
          } else {
            AppSnackbar.warning(context, 'Module not found for this task. Please select a new module.');
          }
        }

        if (activity!.unitId != null) {
          final unitDoc = await dbRefs.learningUnitRef.doc(activity!.unitId).get();
          if (unitDoc.exists) {
            selectedLearningUnit.value = LearningUnit.fromFirestore(unitDoc);
          } else {
            AppSnackbar.warning(context, 'Learning unit not found for this task. Please select a new learning unit.');
          }
        }

        await loadClasses();
        updateFormState();
      } catch (e) {
        AppSnackbar.error(context, 'Error loading activity: $e');
      } finally {
        isLoading.value = false;
      }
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
    for (var classId in classSchedules.keys) {
      final schedule = classSchedules[classId]!;
      if (schedule['isGroupTask'] == true) {
        final groups = schedule['groups'] as List<Map<String, dynamic>>?;
        if (groups == null || groups.any((Map<String, dynamic> g) => (g['studentIds'] as List<dynamic>?)?.isEmpty ?? true)) {
          AppSnackbar.error(context, AppHelper.translate('all_groups_must_have_students'));
          return;
        }
      }
    }
    isLoading.value = true;
    try {
      final rubric = rubricItems
          .map(
            (item) => {'description': item['criterion']?.text ?? '', 'score': int.tryParse(item['points']?.text ?? '') ?? 0},
          )
          .toList();
      final taskGroups = classSchedules.map((classId, schedule) {
        if (schedule['isGroupTask'] == true) {
          final groups = schedule['groups'] as List<Map<String, dynamic>>?;
          if (groups != null && groups.isNotEmpty) {
            return MapEntry(
              classId,
              groups.map((Map<String, dynamic> g) {
                final studentIds = g['studentIds'] as List<dynamic>? ?? <String>[];
                final leaderId = g['leaderId'] as String? ?? '';
                return GroupAssignment(
                  groupId: 'group_${groups.indexOf(g) + 1}',
                  memberIds: List<String>.from(studentIds),
                  leaderId: leaderId,
                );
              }).toList(),
            );
          }
        }
        return MapEntry(classId, <GroupAssignment>[]);
      });
      final taskIsGroupTask = classSchedules.map((classId, schedule) => MapEntry(classId, schedule['isGroupTask'] as bool));
      final attachmentUrl = await uploadAttachment(attachmentFile.value, attachmentController.text);

      final validClassIds = classSchedules.keys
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
        type: ActivityType.task,
        title: titleController.text,
        order: activity?.order ?? 0,
        settingsByClass: {},
        assignedClassIds: validClassIds,
        classSchedules: classSchedules.isNotEmpty
            ? Map.fromEntries(
                classSchedules.entries.where((entry) => validClassIds.contains(entry.key)).map((entry) => MapEntry(entry.key, {'startTime': entry.value['startTime'], 'endTime': entry.value['endTime']})),
              )
            : null,
        taskIsGroupTask: taskIsGroupTask.isNotEmpty ? taskIsGroupTask : null,
        attachment: attachmentUrl,
        taskContent: taskContent.isNotEmpty ? taskContent.value : null,
        taskRubric: rubric.isNotEmpty ? rubric : null,
        taskPriority: priority.value,
        taskGroups: taskGroups.isNotEmpty ? taskGroups : null,
        taskPassingGrade: int.tryParse(passingGradeController.text),
      );
      await dbRefs.activityRef.doc(activityData.id).set(activityData.toFirebase());

      if (activity == null) {
        final author = await UserService.getUserById(studyProgram.value?.userId ?? dbRefs.auth.currentUser!.uid);

        final batch = FirebaseFirestore.instance.batch();
        for (var classId in validClassIds) {
          final students = await UserService.getStudentByClass(classId);
          final classSchedule = classSchedules[classId];
          if (classSchedule != null) {
            final startTime = (classSchedule['startTime'] as Timestamp?)?.toDate();
            final endTime = (classSchedule['endTime'] as Timestamp?)?.toDate();
            String title = 'New Task: ${activityData.title}';
            String message = '${author?.name} add task from ${AppHelper.dateFormat(timestamp: classSchedule['startTime'], format: 'dd MMM yyyy, hh:mm a')} to ${AppHelper.dateFormat(timestamp: classSchedule['endTime'], format: 'dd MMM yyyy, hh:mm a')}.';

            if (startTime != null && endTime != null) {
              final notification = NotificationItem(
                id: dbRefs.notificationRef.doc().id,
                category: 'activity',
                title: title,
                message: message,
                referenceType: 'activity',
                referenceId: activityData.id,
                extraData: {
                  'studyProgramId': studyProgramId,
                  'moduleId': selectedModule.value!.id,
                  'unitId': selectedLearningUnit.value!.id,
                  'classId': classId,
                },
                createdAt: Timestamp.now(),
                userIds: students.map((student) => student.id ?? '').toList(),
                readByIds: [],
                classroomId: classId,
              );
              batch.set(dbRefs.notificationRef.doc(notification.id), notification.toFirebase());

              final fcmTokens = await FcmService.getTokensByUsers(students.map((student) => student.id ?? '').toList());

              FcmService.sendMultipleNotifications(
                title: title,
                message: message,
                tokens: fcmTokens.map((fcmToken) => fcmToken.token ?? '').toList(),
                routes: '${AppUrl.classroom}/$classId/study-program/$studyProgramId?activity=${notification.referenceId}',
                bigPictureUrl: '',
                largeIconUrl: '',
              );
            }
          }
        }
        await batch.commit();
      }

      AppSnackbar.success(context, AppHelper.translate('task_saved').toSentenceCase());
      Navigator.pop(context, activityData);
    } catch (e) {
      AppSnackbar.error(context, 'Error: $e');
    } finally {
      isLoading.value = false;
    }
  }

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

  // --- Fungsi Ekstraksi PDF Multi-Platform (Pure Dart - Aman untuk Web) ---
  Future<void> pickAndExtractPdfForAi() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: true, // Wajib untuk Web
      );

      if (result != null && result.files.isNotEmpty) {
        isExtractingPdf.value = true;

        final pickedFile = result.files.single;
        aiPdfFileName.value = pickedFile.name;

        Uint8List? fileBytes;

        // Penanganan platform silang (Web vs Mobile/Desktop)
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

        // Membaca teks PDF menggunakan Syncfusion (Pure Dart)
        final PdfDocument document = PdfDocument(inputBytes: fileBytes);
        final PdfTextExtractor extractor = PdfTextExtractor(document);
        String extractedText = extractor.extractText();

        // Bebaskan memory
        document.dispose();

        // Batasi teks agar tidak terkena token limit API OpenAI
        if (extractedText.length > 15000) {
          extractedText = extractedText.substring(0, 15000);
        }

        aiPdfContextText.value = extractedText;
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

  // --- Modifikasi Generate AI Content ---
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

      String linguisticInstruction = "";
      if (language == 'Indonesian') {
        linguisticInstruction = '''
        IMPORTANT LINGUISTIC STYLE FOR INDONESIAN:
        - Do NOT use imperative/command sentences (Kalimat Perintah).
        - You MUST use Active/Descriptive sentences (Kalimat Aktif) starting with the prefix "Me-".
        ''';
      }

      // --- INJEKSI KONTEKS LEARNING UNIT ---
      String unitContextPrompt = "";
      if (hasLearningUnitContext) {
        unitContextPrompt =
            '''
        Learning Unit Context:
        Title: ${selectedLearningUnit.value!.title}
        Description/Material: ${selectedLearningUnit.value!.briefDescription}
        Use this learning unit context as the foundational material for the task assignment.
        ''';
      }

      String pdfContextPrompt = "";
      if (aiPdfContextText.value.isNotEmpty) {
        pdfContextPrompt =
            '''
        Based on the following document context, generate the task instructions and rubrics. 
        Extract the most relevant questions, concepts, or assignments from this text:
        """
        ${aiPdfContextText.value}
        """
        ''';
      }

      // PERUBAHAN UTAMA: Meminta AI secara eksplisit untuk menggunakan format Markdown
      final prompt =
          '''
      Generate a detailed task assignment in $language.
      Topic/Additional Instructions: "${topic.isNotEmpty ? topic : 'Create a task based on the provided document'}".
      
      $unitContextPrompt
      $pdfContextPrompt
      
      Required fields:
      1. Title: The title of the task.
      2. Instructions: A detailed description of what the student needs to do. 
         CRITICAL: You MUST format this 'instructions' field using rich MARKDOWN. Use headings (###), bullet points (-), numbered lists (1. 2.), and bold text (**text**) to make the instructions extremely neat, highly structured, and easy for students to read.
      3. Rubric Items: A list of assessment criteria. 
         - For each item provide: 'criterion' (the name/description) and 'points' (integer max score).
      ''';

      final completion = await openAIClient!.createChatCompletion(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId(gptModel), // Pastikan gptModel didefinisikan di constantamu (misal: 'gpt-4o-mini' atau 'gpt-3.5-turbo')
          messages: [
            ChatCompletionMessage.system(
              content: 'You are an expert academic educator. $linguisticInstruction',
            ),
            ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(prompt)),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            jsonSchema: JsonSchemaObject(
              name: 'TaskAssignment',
              strict: true,
              schema: {
                'type': 'object',
                'properties': {
                  'title': {'type': 'string'},
                  'instructions': {'type': 'string'},
                  'rubricItems': {
                    'type': 'array',
                    'items': {
                      'type': 'object',
                      'properties': {
                        'criterion': {'type': 'string'},
                        'points': {'type': 'integer'},
                      },
                      'required': ['criterion', 'points'],
                      'additionalProperties': false,
                    },
                  },
                },
                'required': ['title', 'instructions', 'rubricItems'],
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

    final instructions = data['instructions'] ?? '';
    if (instructions.isNotEmpty) {
      taskContent.add({
        'type': 'text',
        'content': instructions,
      });
      taskContent.refresh();
    }

    final List<dynamic> newRubrics = data['rubricItems'] ?? [];

    if (newRubrics.isNotEmpty) {
      rubricItems.clear();
      for (var item in newRubrics) {
        rubricItems.add({
          'criterion': TextEditingController(text: item['criterion'] ?? ''),
          'points': TextEditingController(text: (item['points'] ?? 10).toString()),
        });
      }

      rubricItems.refresh();
      updateFormState();
    }
  }
}
