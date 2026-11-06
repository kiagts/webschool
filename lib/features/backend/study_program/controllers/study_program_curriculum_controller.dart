// study_program_curriculum_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:openai_dart/openai_dart.dart' hide Container;
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../../../../models/curriculum/curriculum_entity.dart';

class StudyProgramCurriculumController extends GetxController {
  final String studyProgramId;
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();
  final UserController userController = Get.find<UserController>();

  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxBool fetchingEntities = false.obs;
  final RxBool isRefreshing = false.obs;

  // Root nodes
  final RxList<CurriculumEntity> roots = <CurriculumEntity>[].obs;
  final RxInt updateSignal = 0.obs;
  final studyProgram = Rxn<StudyProgram>();
  final RxSet<String> expandedNodeIds = <String>{}.obs;

  // === Futuristic UI & 3D Workspace State ===
  final RxBool show3DCanvas = true.obs;
  // 'swap' (Chapter Swap Deck), 'board' (Clean Modular Cards), 'tree' (Classic Blueprint Tree)
  final RxString layoutMode = 'board'.obs;
  final RxInt activeModuleIndex = 0.obs;
  final RxString searchFilter = ''.obs;

  // === AI Generation States ===
  final TextEditingController aiPromptController = TextEditingController();
  final RxBool isGeneratingAi = false.obs;
  final RxString selectedAiLanguage = 'Indonesian'.obs;
  final RxString aiLoadingMessage = ''.obs;
  OpenAIClient? openAIClient;

  // State untuk Syllabus Control & Preview
  final RxBool useSyllabus = true.obs;
  final RxString aiPdfContextText = ''.obs;
  final RxBool isFetchingSyllabus = false.obs;

  // State untuk menyimpan hasil generate sebelum disave (Preview)
  final RxList<Map<String, dynamic>> generatedPreview = <Map<String, dynamic>>[].obs;

  StudyProgramCurriculumController(this.studyProgramId);

  @override
  void onInit() {
    super.onInit();
    aiLoadingMessage.value = AppHelper.translate('preparing_ai');
    _initializeOpenAI();
    firestoreRefs.init().then((_) {
      loadStudyProgram();
      loadEntities();
    });
  }

  @override
  void onClose() {
    aiPromptController.dispose();
    super.onClose();
  }

  // --- Telemetry & Summary Counters ---
  int get totalModulesCount => roots.where((n) => n.type == CurriculumEntityType.module).length;

  int get totalUnitsCount {
    int count = 0;
    void walk(List<CurriculumEntity> list) {
      for (final n in list) {
        if (n.type == CurriculumEntityType.learningUnit) count++;
        if (n.children.isNotEmpty) walk(n.children);
      }
    }

    walk(roots);
    return count;
  }

  int get totalActivitiesCount {
    int count = 0;
    void walk(List<CurriculumEntity> list) {
      for (final n in list) {
        if (n.type == CurriculumEntityType.activity) count++;
        if (n.children.isNotEmpty) walk(n.children);
      }
    }

    walk(roots);
    return count;
  }

  bool get areAllExpanded => expandedNodeIds.isNotEmpty;

  // --- Expansion Logic ---
  void toggleExpansion(String nodeId) {
    if (expandedNodeIds.contains(nodeId)) {
      expandedNodeIds.remove(nodeId);
    } else {
      expandedNodeIds.add(nodeId);
    }
    updateSignal.value++;
  }

  bool isExpanded(String nodeId) => expandedNodeIds.contains(nodeId);

  void expandAll() {
    void traverse(List<CurriculumEntity> nodes) {
      for (var node in nodes) {
        if (node.type == CurriculumEntityType.module || node.type == CurriculumEntityType.learningUnit) {
          expandedNodeIds.add(node.id);
          if (node.children.isNotEmpty) traverse(node.children);
        }
      }
    }

    traverse(roots);
    updateSignal.value++;
  }

  void collapseAll() {
    expandedNodeIds.clear();
    updateSignal.value++;
  }

  void selectModuleIndex(int index) {
    if (index >= 0 && index < roots.length) {
      activeModuleIndex.value = index;
      final node = roots[index];
      if (!expandedNodeIds.contains(node.id)) {
        expandedNodeIds.add(node.id);
      }
      updateSignal.value++;
    }
  }

  // --- Data Loading ---
  Future<void> loadStudyProgram() async {
    try {
      final doc = await firestoreRefs.studyProgramRef.doc(studyProgramId).get();
      if (doc.exists) {
        studyProgram.value = StudyProgram.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('Error loading study program: $e');
    }
  }

  Future<void> loadEntities() async {
    try {
      fetchingEntities.value = true;

      final moduleSnapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final unitSnapshot = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final activitySnapshot = await firestoreRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).get();

      final modules = moduleSnapshot.docs.map((doc) {
        final m = Module.fromFirestore(doc);
        return ModuleEntity(
          id: doc.id,
          title: m.title.isNotEmpty ? m.title : AppHelper.translate('untitled'),
          briefDescription: m.briefDescription,
          order: m.order,
          data: m,
        );
      }).toList();

      final units = unitSnapshot.docs.map((doc) {
        final u = LearningUnit.fromFirestore(doc);
        return LearningUnitEntity(
          id: doc.id,
          title: u.title.isNotEmpty ? u.title : AppHelper.translate('untitled'),
          briefDescription: u.briefDescription,
          order: u.order,
          moduleId: u.moduleId ?? '',
          data: u,
        );
      }).toList();

      final activities = activitySnapshot.docs.map((doc) {
        final a = Activity.fromFirebase(doc);
        return ActivityEntity(
          id: doc.id,
          title: a.title.isNotEmpty ? a.title : AppHelper.translate('untitled_activity'),
          briefDescription: a.briefDescription,
          order: a.order ?? 0,
          moduleId: a.moduleId ?? '',
          unitId: a.unitId ?? '',
          data: a,
        );
      }).toList();

      buildHierarchy(modules, units, activities);

      if (firstLoading.value) expandAll();
      if (activeModuleIndex.value >= roots.length) {
        activeModuleIndex.value = 0;
      }
    } catch (e) {
      debugPrint('Error loading entities: $e');
    } finally {
      fetchingEntities.value = false;
      firstLoading.value = false;
      roots.refresh();
    }
  }

  void buildHierarchy(
    List<CurriculumEntity> modules,
    List<CurriculumEntity> units,
    List<CurriculumEntity> activities,
  ) {
    modules.sort((a, b) => a.order.compareTo(b.order));
    units.sort((a, b) => a.order.compareTo(b.order));
    activities.sort((a, b) => a.order.compareTo(b.order));

    for (var m in modules) {
      m.children.clear();
    }
    for (var u in units) {
      u.children.clear();
    }

    final unassignedUnits = <CurriculumEntity>[];
    final unassignedActivities = <CurriculumEntity>[];

    for (var unit in units) {
      final moduleId = (unit as LearningUnitEntity).moduleId;
      if (moduleId.isNotEmpty) {
        final module = modules.firstWhereOrNull((m) => m.id == moduleId);
        if (module != null) {
          unit.parent = module;
          module.children.add(unit);
        } else {
          unassignedUnits.add(unit);
        }
      } else {
        unassignedUnits.add(unit);
      }
    }

    for (var activity in activities) {
      final unitId = (activity as ActivityEntity).unitId;
      final moduleId = activity.moduleId;
      bool assigned = false;

      if (unitId.isNotEmpty) {
        final unit = units.firstWhereOrNull((u) => u.id == unitId);
        if (unit != null) {
          activity.parent = unit;
          unit.children.add(activity);
          assigned = true;
        }
      }
      if (!assigned && moduleId.isNotEmpty) {
        final module = modules.firstWhereOrNull((m) => m.id == moduleId);
        if (module != null) {
          activity.parent = module;
          module.children.add(activity);
          assigned = true;
        }
      }
      if (!assigned) unassignedActivities.add(activity);
    }

    final newRoots = [...modules, ...unassignedUnits, ...unassignedActivities];
    newRoots.sort((a, b) => a.order.compareTo(b.order));
    roots.assignAll(newRoots);
  }

  int getNodeLevel(CurriculumEntity node) {
    if (node.type == CurriculumEntityType.module) return 0;
    if (node.type == CurriculumEntityType.learningUnit) return 1;
    return 2;
  }

  Future<void> moveUp(CurriculumEntity entity, BuildContext context) async {
    if (entity.type == CurriculumEntityType.studyProgram) return;
    final parentChildren = entity.parent?.children ?? roots;
    final currentIndex = parentChildren.indexWhere((node) => node.id == entity.id);
    if (currentIndex <= 0) return;

    final prevNode = parentChildren[currentIndex - 1];
    if (getNodeLevel(entity) != getNodeLevel(prevNode)) {
      AppSnackbar.error(
        context,
        AppHelper.translate('cannot_move_different_level'),
      );
      return;
    }

    try {
      isRefreshing.value = true;
      parentChildren[currentIndex] = prevNode;
      parentChildren[currentIndex - 1] = entity;
      updateSignal.value++;
      roots.refresh();

      final batch = FirebaseFirestore.instance.batch();
      final currentDocRef = getDocRef(entity);
      final prevDocRef = getDocRef(prevNode);

      if (currentDocRef != null && prevDocRef != null) {
        batch.update(currentDocRef, {'order': currentIndex - 1});
        batch.update(prevDocRef, {'order': currentIndex});
        await batch.commit();
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_moving_item'));
      }
      loadEntities();
    } finally {
      isRefreshing.value = false;
    }
  }

  Future<void> moveDown(CurriculumEntity entity, BuildContext context) async {
    if (entity.type == CurriculumEntityType.studyProgram) return;
    final parentChildren = entity.parent?.children ?? roots;
    final currentIndex = parentChildren.indexWhere((node) => node.id == entity.id);
    if (currentIndex == -1 || currentIndex >= parentChildren.length - 1) return;

    final nextNode = parentChildren[currentIndex + 1];
    if (getNodeLevel(entity) != getNodeLevel(nextNode)) {
      AppSnackbar.error(
        context,
        AppHelper.translate('cannot_move_different_level'),
      );
      return;
    }

    try {
      isRefreshing.value = true;
      parentChildren[currentIndex] = nextNode;
      parentChildren[currentIndex + 1] = entity;
      updateSignal.value++;
      roots.refresh();

      final batch = FirebaseFirestore.instance.batch();
      final currentDocRef = getDocRef(entity);
      final nextDocRef = getDocRef(nextNode);

      if (currentDocRef != null && nextDocRef != null) {
        batch.update(currentDocRef, {'order': currentIndex + 1});
        batch.update(nextDocRef, {'order': currentIndex});
        await batch.commit();
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_moving_item'));
      }
      loadEntities();
    } finally {
      isRefreshing.value = false;
    }
  }

  Future<bool> deleteEntity({
    required CurriculumEntity entity,
    required BuildContext context,
  }) async {
    try {
      if (entity.type == CurriculumEntityType.studyProgram) return false;
      final docRef = getDocRef(entity);
      if (docRef == null) return false;

      if (entity.children.isNotEmpty) {
        AppSnackbar.error(
          context,
          AppHelper.translate('cannot_delete_entity_with_children'),
        );
        return false;
      }

      if (entity.type == CurriculumEntityType.activity) {
        final activityType = entity.data.type;
        final batch = FirebaseFirestore.instance.batch();
        const int batchLimit = 500;
        int operationCount = 0;

        if (activityType == 'task') {
          final submissionsSnap = await firestoreRefs.taskSubmissionsRef.where('activityId', isEqualTo: entity.id).get();
          for (var doc in submissionsSnap.docs) {
            batch.delete(doc.reference);
            operationCount++;
            if (operationCount >= batchLimit) break;
          }
        } else if (activityType == 'quiz') {
          final resultsSnap = await firestoreRefs.quizResultRef.where('activityId', isEqualTo: entity.id).get();
          for (var doc in resultsSnap.docs) {
            batch.delete(doc.reference);
            operationCount++;
            if (operationCount >= batchLimit) break;
          }
        } else if (activityType == 'assignmentGrader') {
          final graderSubmissionsSnap = await firestoreRefs.assignmentGraderSubmissionsRef.where('assignment_id', isEqualTo: entity.id).get();
          for (var doc in graderSubmissionsSnap.docs) {
            batch.delete(doc.reference);
            operationCount++;
            if (operationCount >= batchLimit) break;
          }
        } else if (activityType == 'whiteboard') {
          final whiteboardDoc = firestoreRefs.whiteboardRef.doc(entity.id);
          batch.delete(whiteboardDoc);
          operationCount++;
        }

        if (operationCount > 0) {
          await batch.commit();
        }
      }

      if (entity.parent != null) {
        entity.parent!.children.removeWhere((e) => e.id == entity.id);
      } else {
        roots.removeWhere((e) => e.id == entity.id);
      }

      updateSignal.value++;
      roots.refresh();

      await docRef.delete();

      return true;
    } catch (e) {
      debugPrint('Error deleting entity: $e');
      loadEntities();
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('error_deleting_data'),
        );
      }
      return false;
    }
  }

  DocumentReference? getDocRef(CurriculumEntity node) {
    switch (node.type) {
      case CurriculumEntityType.module:
        return firestoreRefs.learningModuleRef.doc(node.id);
      case CurriculumEntityType.learningUnit:
        return firestoreRefs.learningUnitRef.doc(node.id);
      case CurriculumEntityType.activity:
        return firestoreRefs.activityRef.doc(node.id);
      default:
        return null;
    }
  }

  // =====================================================================
  // AI GENERATION LOGIC & SYLLABUS EXTRACTION
  // =====================================================================

  void _initializeOpenAI() {
    try {
      final settingsController = Get.find<InstitutionSettingController>();
      final apiKey = settingsController.schoolSetting.value?.gptApiKey ?? '';
      if (apiKey.isNotEmpty) {
        openAIClient = OpenAIClient.withApiKey(apiKey);
      }
    } catch (e) {
      debugPrint('Error initializing OpenAI: $e');
    }
  }

  void setAiLanguage(String language) => selectedAiLanguage.value = language;

  Future<bool> extractSyllabusText(BuildContext context) async {
    if (aiPdfContextText.value.isNotEmpty) return true;

    final syllabusUrl = studyProgram.value?.syllabusUrl;
    if (syllabusUrl == null || syllabusUrl.isEmpty) {
      return false;
    }

    isFetchingSyllabus.value = true;
    try {
      final response = await http.get(Uri.parse(syllabusUrl));
      if (response.statusCode == 200) {
        final document = PdfDocument(inputBytes: response.bodyBytes);
        final extractor = PdfTextExtractor(document);
        String extracted = extractor.extractText();

        if (extracted.length > 30000) extracted = extracted.substring(0, 30000);
        aiPdfContextText.value = extracted;
        document.dispose();
        return true;
      } else {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            '${AppHelper.translate('failed_to_download_syllabus')} (${response.statusCode})',
          );
        }
        return false;
      }
    } catch (e) {
      debugPrint('Gagal mengekstrak PDF dari URL: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_read_pdf'));
      }
      return false;
    } finally {
      isFetchingSyllabus.value = false;
    }
  }

  Future<bool> generateCurriculumWithAi(BuildContext context) async {
    if (openAIClient == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('openai_api_key_not_configured'),
      );
      return false;
    }

    if (studyProgram.value == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('study_program_data_not_found'),
      );
      return false;
    }

    isGeneratingAi.value = true;
    try {
      if (useSyllabus.value && (studyProgram.value?.syllabusUrl ?? '').isNotEmpty) {
        aiLoadingMessage.value = AppHelper.translate('analyzing_syllabus_file');
        await extractSyllabusText(context);
      }

      aiLoadingMessage.value = AppHelper.translate('drafting_curriculum_outline');
      final sp = studyProgram.value!;
      final spContext =
          '''
Judul Program Studi: ${sp.name}
Deskripsi: ${sp.briefDescription ?? '-'}
Tujuan Pembelajaran: ${sp.objectives.isNotEmpty ? sp.objectives.join(', ') : '-'}
''';

      final language = selectedAiLanguage.value;
      final extraInstruction = aiPromptController.text.trim();

      String prompt =
          '''
Buatkan kerangka kurikulum yang komprehensif dalam bahasa $language.
Data Program Studi Saat Ini:
$spContext
''';

      if (useSyllabus.value && aiPdfContextText.value.isNotEmpty) {
        prompt +=
            '''\n
Sebagai REFERENSI UTAMA, gunakan isi dokumen silabus berikut untuk menstrukturkan kurikulum (Modul dan Unit Pembelajaran):
"""
${aiPdfContextText.value}
"""
''';
      } else {
        prompt += '''\n
Gunakan informasi Program Studi di atas sebagai acuan utama untuk merancang Modul dan Unit Pembelajarannya secara logis dan terstruktur.
''';
      }

      if (extraInstruction.isNotEmpty) {
        prompt += '\nInstruksi Tambahan dari User: "$extraInstruction"\n';
      }

      prompt += '''
\nINSTRUKSI SANGAT PENTING: 
Untuk setiap `Learning Unit`, isi atribut `brief_description` dengan ringkasan materi, kata kunci, dan konsep yang sangat spesifik dan terperinci. 
JANGAN isi dengan kalimat basa-basi (seperti "Unit ini membahas..."). Langsung tuliskan poin-poin materi utama dari silabus yang dialokasikan untuk unit tersebut. Deskripsi ini akan disimpan di database dan dijadikan konteks utama oleh AI di masa depan untuk membuat kuis atau rencana pelajaran agar tidak perlu membaca ulang seluruh dokumen silabus.

Hasilkan daftar Modul Pembelajaran beserta Unit Pembelajarannya. Pastikan respon Anda adalah JSON valid sesuai dengan skema yang diberikan.
''';

      aiLoadingMessage.value = AppHelper.translate('generating_instructions');

      final completion = await openAIClient!.chat.completions.create(
        ChatCompletionCreateRequest(
          model: gptModel,
          messages: [
            ChatMessage.system(
              'Anda adalah seorang ahli perancang kurikulum. Kembalikan JSON valid yang mematuhi skema yang diberikan. Format JSON harus ketat.',
            ),
            ChatMessage.user(prompt),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            name: 'CurriculumHierarchy',
            strict: true,
            schema: {
              'type': 'object',
              'properties': {
                'modules': {
                  'type': 'array',
                  'items': {
                    'type': 'object',
                    'properties': {
                      'title': {'type': 'string'},
                      'brief_description': {'type': 'string'},
                      'learning_units': {
                        'type': 'array',
                        'items': {
                          'type': 'object',
                          'properties': {
                            'title': {'type': 'string'},
                            'brief_description': {'type': 'string'},
                          },
                          'required': ['title', 'brief_description'],
                          'additionalProperties': false,
                        },
                      },
                    },
                    'required': ['title', 'brief_description', 'learning_units'],
                    'additionalProperties': false,
                  },
                },
              },
              'required': ['modules'],
              'additionalProperties': false,
            },
          ),
        ),
      );

      aiLoadingMessage.value = AppHelper.translate('finalizing_data');
      final responseContent = completion.choices.first.message.content;

      if (responseContent != null) {
        final data = AppHelper.jsonDecodeHelper(responseContent);
        final List<dynamic> generatedModules = data['modules'] ?? [];

        generatedPreview.assignAll(
          generatedModules.map((e) => e as Map<String, dynamic>).toList(),
        );
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error generating curriculum AI: $e');
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate('error_generating_content')}: $e',
        );
      }
      return false;
    } finally {
      isGeneratingAi.value = false;
    }
  }

  Future<void> saveGeneratedCurriculum(
    BuildContext context, {
    bool isOverride = false,
  }) async {
    if (generatedPreview.isEmpty) return;

    try {
      isLoading.value = true;
      final batch = FirebaseFirestore.instance.batch();

      if (isOverride) {
        final existingModules = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
        for (var doc in existingModules.docs) {
          batch.delete(doc.reference);
        }

        final existingUnits = await firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).get();
        for (var doc in existingUnits.docs) {
          batch.delete(doc.reference);
        }
      }

      int currentModuleOrder = isOverride ? 0 : roots.where((e) => e.type == CurriculumEntityType.module).length;
      final currentUserId = studyProgram.value?.userId ?? userController.userData.value?.id ?? '';
      final assignedClasses = studyProgram.value?.assignedClassIds ?? [];

      for (var modData in generatedPreview) {
        final moduleRef = firestoreRefs.learningModuleRef.doc();
        final newModule = Module(
          id: moduleRef.id,
          userId: currentUserId,
          studyProgramId: studyProgramId,
          title: modData['title'] ?? AppHelper.translate('module'),
          briefDescription: modData['brief_description'],
          order: currentModuleOrder++,
          assignedClassIds: assignedClasses,
        );
        batch.set(moduleRef, newModule.toFirestore());

        final List<dynamic> unitsData = modData['learning_units'] ?? [];
        int currentUnitOrder = 0;

        for (var unitData in unitsData) {
          final unitRef = firestoreRefs.learningUnitRef.doc();
          final newUnit = LearningUnit(
            id: unitRef.id,
            userId: currentUserId,
            studyProgramId: studyProgramId,
            moduleId: moduleRef.id,
            title: unitData['title'] ?? AppHelper.translate('learning_unit'),
            briefDescription: unitData['brief_description'],
            order: currentUnitOrder++,
            assignedClassIds: assignedClasses,
          );
          batch.set(unitRef, newUnit.toFirestore());
        }
      }

      await batch.commit();
      generatedPreview.clear();
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('successfully_saved_to_curriculum'),
        );
      }

      await loadEntities();
      expandAll();
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate('failed_to_save_data')}: $e',
        );
      }
    } finally {
      isLoading.value = false;
    }
  }

  // =====================================================================
  // AI GENERATION UNTUK DAFTAR ACTIVITY DI DALAM LEARNING UNIT
  // =====================================================================

  Future<void> generateActivitiesForUnit(
    CurriculumEntity unitNode,
    BuildContext context,
  ) async {
    if (openAIClient == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('openai_api_key_not_configured'),
      );
      return;
    }

    final unit = unitNode.data as LearningUnit;

    if (unit.briefDescription == null || unit.briefDescription!.isEmpty) {
      AppSnackbar.warning(
        context,
        AppHelper.translate('unit_no_description_ai_warning'),
      );
    }

    isGeneratingAi.value = true;
    aiLoadingMessage.value = AppHelper.translate('analyzing_topic');

    try {
      final language = selectedAiLanguage.value;

      final prompt =
          '''
Rancanglah serangkaian aktivitas pembelajaran (Learning Activities) untuk Unit Pembelajaran berikut dalam bahasa $language:

Judul Unit: ${unit.title}
Materi/Deskripsi Konteks: ${unit.briefDescription ?? 'Tidak ada deskripsi spesifik. Buatkan berdasarkan judul.'}

PILIHAN JENIS AKTIVITAS YANG DIIZINKAN HANYA: 
1. "lessonPlan" (Rencana Pelaksanaan Pembelajaran/RPP panduan untuk guru)
2. "textLesson" (Materi bacaan terstruktur untuk siswa)
3. "readingMaterial" (Materi bacaan PDF/dokumen referensi)
4. "youtubeVideo" (Aktivitas untuk menonton video referensi dari YouTube)
5. "quiz" (Kuis/Ujian untuk menguji pemahaman siswa)
6. "task" (Tugas/Assignment reguler berbasis file/teks untuk dikumpulkan siswa)
7. "slideDeck" (Presentasi slide/PowerPoint interaktif)
8. "assignmentGrader" (Tugas terstruktur yang dinilai secara otomatis oleh AI dengan rubrik)
9. "whiteboard" (Papan tulis digital interaktif untuk sesi diskusi/penjelasan konsep secara visual)

Buatkan alur yang logis dan pedagogis (misalnya: diawali dengan Lesson Plan, lalu YoutubeVideo/TextLesson/ReadingMaterial untuk materi, diikuti Whiteboard/SlideDeck untuk diskusi, dan diakhiri dengan Quiz/Task/AssignmentGrader untuk evaluasi).
Hasilkan response dalam format JSON yang valid.
''';

      final completion = await openAIClient!.chat.completions.create(
        ChatCompletionCreateRequest(
          model: gptModel,
          messages: [
            ChatMessage.system(
              'Anda adalah ahli desain instruksional. Kembalikan JSON dengan struktur array "activities".',
            ),
            ChatMessage.user(prompt),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            name: 'UnitActivities',
            strict: true,
            schema: {
              'type': 'object',
              'properties': {
                'activities': {
                  'type': 'array',
                  'items': {
                    'type': 'object',
                    'properties': {
                      'type': {
                        'type': 'string',
                        'enum': [
                          'lessonPlan',
                          'textLesson',
                          'readingMaterial',
                          'youtubeVideo',
                          'quiz',
                          'task',
                          'slideDeck',
                          'assignmentGrader',
                          'whiteboard',
                        ],
                      },
                      'title': {'type': 'string'},
                      'brief_description': {'type': 'string'},
                    },
                    'required': ['type', 'title', 'brief_description'],
                    'additionalProperties': false,
                  },
                },
              },
              'required': ['activities'],
              'additionalProperties': false,
            },
          ),
        ),
      );

      aiLoadingMessage.value = AppHelper.translate('finalizing_content');
      final responseContent = completion.choices.first.message.content;

      if (responseContent != null) {
        final data = AppHelper.jsonDecodeHelper(responseContent);
        final List<dynamic> generatedActivities = data['activities'] ?? [];

        if (generatedActivities.isEmpty) {
          if (context.mounted) {
            AppSnackbar.warning(
              context,
              AppHelper.translate('ai_returned_no_activities'),
            );
          }
          return;
        }

        final batch = FirebaseFirestore.instance.batch();
        int currentOrder = unitNode.children.length;
        final currentUserId = studyProgram.value?.userId ?? userController.userData.value?.id ?? '';

        for (var act in generatedActivities) {
          ActivityType actType = Activity.activityTypeEnum(act['type']) ?? ActivityType.textLesson;
          final activityRef = firestoreRefs.activityRef.doc();

          final newActivity = Activity(
            id: activityRef.id,
            userId: currentUserId,
            studyProgramId: studyProgramId,
            moduleId: unit.moduleId,
            unitId: unit.id,
            type: actType,
            title: act['title'] ?? AppHelper.translate('ai_activity'),
            briefDescription: act['brief_description'],
            order: currentOrder++,
            settingsByClass: {},
            assignedClassIds: unit.assignedClassIds ?? [],
          );

          batch.set(activityRef, newActivity.toFirebase());

          if (actType == ActivityType.whiteboard) {
            final whiteboardData = {
              'id': activityRef.id,
              'title': newActivity.title,
              'slides': [
                {'drawingData': [], 'backgroundUrl': ''},
              ],
              'adminUserId': currentUserId,
              'currentSlideIndex': 0,
              'userDrawingAccess': [],
              'timestamp': Timestamp.now(),
              'lastUpdatedBy': {'userId': currentUserId},
              'accessedBy': [],
            };
            final databaseRef = firestoreRefs.whiteboardRef.doc(activityRef.id);
            batch.set(databaseRef, whiteboardData);
          }
        }

        await batch.commit();
        expandedNodeIds.add(unitNode.id);
        if (unitNode.parent != null) {
          expandedNodeIds.add(unitNode.parent!.id);
        }
        if (context.mounted) {
          AppSnackbar.success(
            context,
            AppHelper.translate(
              'generated_activities_count_success',
              args: [generatedActivities.length.toString()],
            ),
          );
        }
        await loadEntities();
      }
    } catch (e) {
      debugPrint('Error generating activities for unit: $e');
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${AppHelper.translate('error_generating_content')}: $e',
        );
      }
    } finally {
      isGeneratingAi.value = false;
    }
  }
}
