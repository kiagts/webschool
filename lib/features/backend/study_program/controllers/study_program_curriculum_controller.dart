// study_program_curriculum_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:openai_dart/openai_dart.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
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

  // === AI Generation States ===
  final TextEditingController aiPromptController = TextEditingController();
  final RxBool isGeneratingAi = false.obs;
  final RxString selectedAiLanguage = 'Indonesian'.obs;
  final RxString aiLoadingMessage = 'Menyiapkan AI...'.obs;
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
    _initializeOpenAI();
    firestoreRefs.init().then((_) {
      loadStudyProgram();
      loadEntities();
    });
  }

  // --- Expansion Logic ---
  void toggleExpansion(String nodeId) {
    if (expandedNodeIds.contains(nodeId)) {
      expandedNodeIds.remove(nodeId);
    } else {
      expandedNodeIds.add(nodeId);
    }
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
        return ModuleEntity(id: doc.id, title: m.title.isNotEmpty ? m.title : 'Modul Tanpa Judul', order: m.order, data: m);
      }).toList();

      final units = unitSnapshot.docs.map((doc) {
        final u = LearningUnit.fromFirestore(doc);
        return LearningUnitEntity(id: doc.id, title: u.title.isNotEmpty ? u.title : 'Unit Tanpa Judul', order: u.order, moduleId: u.moduleId ?? '', data: u);
      }).toList();

      final activities = activitySnapshot.docs.map((doc) {
        final a = Activity.fromFirebase(doc);
        return ActivityEntity(id: doc.id, title: a.title.isNotEmpty ? a.title : 'Aktivitas Tanpa Judul', order: a.order ?? 0, moduleId: a.moduleId ?? '', unitId: a.unitId ?? '', data: a);
      }).toList();

      buildHierarchy(modules, units, activities);

      if (firstLoading.value) expandAll();
    } catch (e) {
      debugPrint('Error loading entities: $e');
    } finally {
      fetchingEntities.value = false;
      firstLoading.value = false;
      roots.refresh();
    }
  }

  void buildHierarchy(List<CurriculumEntity> modules, List<CurriculumEntity> units, List<CurriculumEntity> activities) {
    modules.sort((a, b) => a.order.compareTo(b.order));
    units.sort((a, b) => a.order.compareTo(b.order));
    activities.sort((a, b) => a.order.compareTo(b.order));

    for (var m in modules) m.children.clear();
    for (var u in units) u.children.clear();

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
      final moduleId = (activity as ActivityEntity).moduleId;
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
      AppSnackbar.error(context, 'Tidak dapat memindahkan: Item harus berada di level yang sama');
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
      AppSnackbar.error(context, 'Terjadi kesalahan saat memindahkan item');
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
      AppSnackbar.error(context, 'Tidak dapat memindahkan: Item harus berada di level yang sama');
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
      AppSnackbar.error(context, 'Terjadi kesalahan saat memindahkan item');
      loadEntities();
    } finally {
      isRefreshing.value = false;
    }
  }

  // === FUNGSI DELETE DIPERBARUI UNTUK MEMBERSIHKAN RELATED DATA ===
  Future<bool> deleteEntity({required CurriculumEntity entity, required BuildContext context}) async {
    try {
      if (entity.type == CurriculumEntityType.studyProgram) return false;
      final docRef = getDocRef(entity);
      if (docRef == null) return false;

      // 1. Cek Hierarchy
      if (entity.children.isNotEmpty) {
        AppSnackbar.error(context, 'Tidak dapat menghapus item yang memiliki sub-item. Hapus sub-item terlebih dahulu.');
        return false;
      }

      // 2. Jika ini adalah Activity, Bersihkan semua Data Terkait (Submission/Result)[cite: 12, 13, 15, 16]
      if (entity.type == CurriculumEntityType.activity) {
        final activityType = entity.data.type;
        final batch = FirebaseFirestore.instance.batch();
        final int batchLimit = 500;
        int operationCount = 0;

        // Cleanup Task Submissions[cite: 12, 16]
        if (activityType == 'task') {
          final submissionsSnap = await firestoreRefs.taskSubmissionsRef.where('activityId', isEqualTo: entity.id).get();
          for (var doc in submissionsSnap.docs) {
            batch.delete(doc.reference);
            operationCount++;
            if (operationCount >= batchLimit) break;
          }
        }
        // Cleanup Quiz Results[cite: 13, 16]
        else if (activityType == 'quiz') {
          final resultsSnap = await firestoreRefs.quizResultRef.where('activityId', isEqualTo: entity.id).get();
          for (var doc in resultsSnap.docs) {
            batch.delete(doc.reference);
            operationCount++;
            if (operationCount >= batchLimit) break;
          }
        }
        // Cleanup Assignment Grader Submissions[cite: 15, 16]
        else if (activityType == 'assignmentGrader') {
          final graderSubmissionsSnap = await firestoreRefs.assignmentGraderSubmissionsRef.where('assignment_id', isEqualTo: entity.id).get();
          for (var doc in graderSubmissionsSnap.docs) {
            batch.delete(doc.reference);
            operationCount++;
            if (operationCount >= batchLimit) break;
          }
        }
        // Cleanup Whiteboard Document[cite: 16]
        else if (activityType == 'whiteboard') {
          final whiteboardDoc = firestoreRefs.whiteboardRef.doc(entity.id);
          batch.delete(whiteboardDoc);
        }

        // Commit batch penghapusan data anak
        if (operationCount > 0) {
          await batch.commit();
        }
      }

      // 3. Update UI Root Nodes
      if (entity.parent != null) {
        entity.parent!.children.removeWhere((e) => e.id == entity.id);
      } else {
        roots.removeWhere((e) => e.id == entity.id);
      }

      updateSignal.value++;
      roots.refresh();

      // 4. Hapus Dokumen Utama (Module/Unit/Activity)
      await docRef.delete();

      return true;
    } catch (e) {
      debugPrint('Error deleting entity: $e');
      loadEntities(); // Reload UI to ensure it reflects reality
      AppSnackbar.error(context, 'Terjadi kesalahan saat menghapus data.');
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
        openAIClient = OpenAIClient(apiKey: apiKey);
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

        if (extracted.length > 15000) extracted = extracted.substring(0, 15000);
        aiPdfContextText.value = extracted;
        document.dispose();
        return true;
      } else {
        AppSnackbar.error(context, 'Gagal mengunduh silabus (Status: ${response.statusCode})');
        return false;
      }
    } catch (e) {
      debugPrint("Gagal mengekstrak PDF dari URL: $e");
      AppSnackbar.error(context, 'Gagal memproses file silabus. Pastikan file valid.');
      return false;
    } finally {
      isFetchingSyllabus.value = false;
    }
  }

  Future<bool> generateCurriculumWithAi(BuildContext context) async {
    if (openAIClient == null) {
      AppSnackbar.error(context, 'API Key OpenAI belum dikonfigurasi.');
      return false;
    }

    if (studyProgram.value == null) {
      AppSnackbar.error(context, 'Data Program Studi tidak ditemukan.');
      return false;
    }

    isGeneratingAi.value = true;
    try {
      if (useSyllabus.value && (studyProgram.value?.syllabusUrl ?? '').isNotEmpty) {
        aiLoadingMessage.value = "Mengunduh dan mengekstrak file silabus PDF...";
        await extractSyllabusText(context);
      }

      aiLoadingMessage.value = "Menyusun instruksi untuk AI...";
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

      aiLoadingMessage.value = "Menunggu respon dan kerangka dari AI...";

      final completion = await openAIClient!.createChatCompletion(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId('gpt-4o'),
          messages: [
            ChatCompletionMessage.system(
              content: 'Anda adalah seorang ahli perancang kurikulum. Kembalikan JSON valid yang mematuhi skema yang diberikan. Format JSON harus ketat.',
            ),
            ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(prompt)),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            jsonSchema: JsonSchemaObject(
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
        ),
      );

      aiLoadingMessage.value = "Menyelesaikan data...";
      final responseContent = completion.choices.first.message.content;

      if (responseContent != null) {
        final data = AppHelper.jsonDecodeHelper(responseContent);
        final List<dynamic> generatedModules = data['modules'] ?? [];

        generatedPreview.assignAll(generatedModules.map((e) => e as Map<String, dynamic>).toList());
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error generating curriculum AI: $e');
      AppSnackbar.error(context, 'Gagal menghasilkan kurikulum: $e');
      return false;
    } finally {
      isGeneratingAi.value = false;
    }
  }

  Future<void> saveGeneratedCurriculum(BuildContext context, {bool isOverride = false}) async {
    if (generatedPreview.isEmpty) return;

    try {
      isLoading.value = true;
      final batch = FirebaseFirestore.instance.batch();

      // Jika Override, hapus semua modul & learning unit lama terlebih dahulu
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
          title: modData['title'] ?? 'Modul AI',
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
            title: unitData['title'] ?? 'Unit AI',
            briefDescription: unitData['brief_description'],
            order: currentUnitOrder++,
            assignedClassIds: assignedClasses,
          );
          batch.set(unitRef, newUnit.toFirestore());
        }
      }

      await batch.commit();
      generatedPreview.clear();
      AppSnackbar.success(context, 'Berhasil disimpan ke kurikulum.');

      await loadEntities();
    } catch (e) {
      AppSnackbar.error(context, 'Error menyimpan kurikulum: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // =====================================================================
  // AI GENERATION UNTUK DAFTAR ACTIVITY DI DALAM LEARNING UNIT
  // =====================================================================

  Future<void> generateActivitiesForUnit(CurriculumEntity unitNode, BuildContext context) async {
    if (openAIClient == null) {
      AppSnackbar.error(context, 'API Key OpenAI belum dikonfigurasi.');
      return;
    }

    final unit = unitNode.data as LearningUnit;

    // Validasi apakah deskripsi unit ada (sebagai konteks AI)
    if (unit.briefDescription == null || unit.briefDescription!.isEmpty) {
      AppSnackbar.warning(context, 'Learning Unit ini tidak memiliki deskripsi. AI mungkin kekurangan konteks.');
    }

    isGeneratingAi.value = true;
    aiLoadingMessage.value = "Menganalisis materi unit dan merancang alur aktivitas...";

    try {
      final language = selectedAiLanguage.value;

      final prompt =
          '''
Rancanglah serangkaian aktivitas pembelajaran (Learning Activities) untuk Unit Pembelajaran berikut dalam bahasa $language:

Judul Unit: ${unit.title}
Materi/Deskripsi Konteks: ${unit.briefDescription ?? 'Tidak ada deskripsi spesifik. Buatkan berdasarkan judul.'}

PILIHAN JENIS AKTIVITAS YANG DIIZINKAN HANYA: 
1. "lessonPlan" (Rencana Pelaksanaan Pembelajaran/RPP panduan untuk guru)
2. "textLesson" (Materi bacaan berbasis teks/artikel untuk siswa)
3. "assignmentGrader" (Tugas terstruktur yang dinilai secara otomatis oleh AI dengan rubrik)
4. "whiteboard" (Papan tulis digital interaktif untuk sesi diskusi/penjelasan konsep secara visual)
5. "youtubeVideo" (Aktivitas untuk menonton video referensi dari YouTube)
6. "task" (Tugas/Assignment reguler berbasis file/teks untuk dikumpulkan siswa)
7. "quiz" (Kuis/Ujian untuk menguji pemahaman siswa)

Buatkan alur yang logis dan pedagogis (misalnya: diawali dengan Lesson Plan, lalu YoutubeVideo/TextLesson untuk materi, diikuti Whiteboard untuk diskusi, dan diakhiri dengan Quiz/Task/AssignmentGrader untuk evaluasi).
Hasilkan response dalam format JSON yang valid.
''';

      final completion = await openAIClient!.createChatCompletion(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId('gpt-4o'),
          messages: [
            ChatCompletionMessage.system(
              content: 'Anda adalah ahli desain instruksional. Kembalikan JSON dengan struktur array "activities".',
            ),
            ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(prompt)),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            jsonSchema: JsonSchemaObject(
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
                          // Menambahkan semua enum activity yang baru
                          'enum': ['lessonPlan', 'textLesson', 'assignmentGrader', 'whiteboard', 'youtubeVideo', 'task', 'quiz'],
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
        ),
      );

      aiLoadingMessage.value = "Menyimpan aktivitas ke kurikulum...";
      final responseContent = completion.choices.first.message.content;

      if (responseContent != null) {
        final data = AppHelper.jsonDecodeHelper(responseContent);
        final List<dynamic> generatedActivities = data['activities'] ?? [];

        if (generatedActivities.isEmpty) {
          AppSnackbar.warning(context, 'AI tidak mengembalikan aktivitas apapun.');
          return;
        }

        // Simpan langsung ke database menggunakan batch (Append ke urutan terakhir)
        final batch = FirebaseFirestore.instance.batch();
        int currentOrder = unitNode.children.length;
        final currentUserId = studyProgram.value?.userId ?? userController.userData.value?.id ?? '';

        for (var act in generatedActivities) {
          // Parse tipe aktivitas secara dinamis
          ActivityType actType = Activity.activityTypeEnum(act['type']) ?? ActivityType.textLesson;
          final activityRef = firestoreRefs.activityRef.doc();

          final newActivity = Activity(
            id: activityRef.id,
            userId: currentUserId,
            studyProgramId: studyProgramId,
            moduleId: unit.moduleId,
            unitId: unit.id,
            type: actType,
            title: act['title'] ?? 'Aktivitas AI',
            briefDescription: act['brief_description'],
            order: currentOrder++,
            settingsByClass: {}, // Default settings
            assignedClassIds: unit.assignedClassIds ?? [],
          );

          // Simpan Activity Utama
          batch.set(activityRef, newActivity.toFirebase());

          // KHUSUS WHITEBOARD: Inisialisasi data Realtime Database agar form tidak error saat dibuka nantinya
          if (actType == ActivityType.whiteboard) {
            final whiteboardData = {
              'id': activityRef.id,
              'title': newActivity.title,
              'slides': [
                {'drawingData': [], 'backgroundUrl': ""},
              ],
              'adminUserId': currentUserId,
              'currentSlideIndex': 0,
              'userDrawingAccess': [],
              'timestamp': Timestamp.now(),
              'lastUpdatedBy': {'userId': currentUserId},
              'accessedBy': [],
            };
            // Gunakan reference whiteboard dari firestoreRefs
            final databaseRef = firestoreRefs.whiteboardRef.doc(activityRef.id);
            batch.set(databaseRef, whiteboardData);
          }
        }

        await batch.commit();
        AppSnackbar.success(context, 'Berhasil men-generate ${generatedActivities.length} aktivitas baru.');
        await loadEntities(); // Refresh tampilan Tree
      }
    } catch (e) {
      debugPrint('Error generating activities for unit: $e');
      AppSnackbar.error(context, 'Gagal menghasilkan aktivitas: $e');
    } finally {
      isGeneratingAi.value = false;
    }
  }
}
