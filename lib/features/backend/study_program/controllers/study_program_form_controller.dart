// study_program_form_controller.dart
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:openai_dart/openai_dart.dart' hide Container;
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

class StudyProgramFormController extends GetxController {
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();
  final UserController userController = Get.find<UserController>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final String? spId;
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxBool fetchingSubjects = false.obs;
  final RxBool fetchingClasses = false.obs;
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  final TextEditingController titleController = TextEditingController();
  final TextEditingController briefDescriptionController = TextEditingController();

  // Live reactive mirrors for 3D Holo-Preview Card
  final RxString liveTitle = ''.obs;
  final RxString liveDescription = ''.obs;

  // Syllabus state for upload & AI
  final RxString syllabusFileName = ''.obs;
  final Rx<PlatformFile?> syllabusFile = Rx<PlatformFile?>(null);

  // PDF Extraction State
  final RxString aiPdfContextText = ''.obs;
  final RxBool isExtractingPdf = false.obs;

  final RxList<String> objectives = <String>[].obs;
  final RxList<String> selectedClassIds = <String>[].obs;

  // Reaktif State untuk Relasi
  final selectedSubject = Rxn<SubjectModel>();
  final selectedTeacher = Rxn<UserModel>();

  final RxString imageUrl = ''.obs;
  final Rxn<XFile> imageFile = Rxn<XFile>();
  final RxList<String> runningYears = <String>[].obs;
  final Rx<String?> selectedRunningYear = Rx<String?>(null);

  Timestamp? existingCreatedAt;

  final RxList<ClassroomModel> classes = <ClassroomModel>[].obs;
  final RxList<SubjectModel> subjects = <SubjectModel>[].obs;

  // AI Generation State
  final TextEditingController aiPromptController = TextEditingController();
  final RxBool isGeneratingAi = false.obs;
  final RxString selectedAiLanguage = 'Indonesian'.obs;
  final RxString activeAiPreset = ''.obs;
  OpenAIClient? openAIClient;

  StudyProgramFormController({this.spId});

  @override
  void onInit() {
    super.onInit();
    titleController.addListener(() {
      liveTitle.value = titleController.text;
    });
    briefDescriptionController.addListener(() {
      liveDescription.value = briefDescriptionController.text;
    });
    initData();
    _initializeOpenAI();
  }

  @override
  void onClose() {
    titleController.dispose();
    briefDescriptionController.dispose();
    aiPromptController.dispose();
    super.onClose();
  }

  Future<void> initData() async {
    _generateRunningYears();
    selectedRunningYear.value = settingController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();

    if (userController.userData.value?.role == 'teacher') {
      selectedTeacher.value = await UserService.getUserById(userController.userData.value?.id ?? 'xxx');
    }

    if (spId != null) {
      await loadStudyProgram();
    } else {
      firstLoading.value = false;
      if (objectives.isEmpty) {
        objectives.add('');
      }
      await loadSubjects();
    }
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -4; i <= 4; i++) {
      final y = currentYear + i;
      runningYears.add('$y-${y + 1}');
    }
  }

  String _getDefaultRunningYear() => '${DateTime.now().year}-${DateTime.now().year + 1}';

  // --- ONE-CLICK CLASS HELPERS ---
  bool get areAllClassesSelected => classes.isNotEmpty && classes.every((c) => c.id != null && selectedClassIds.contains(c.id));

  void toggleSelectAllClasses() {
    if (areAllClassesSelected) {
      selectedClassIds.clear();
    } else {
      final allIds = classes.map((c) => c.id).where((id) => id != null && id.isNotEmpty).cast<String>().toList();
      selectedClassIds.assignAll(allIds);
    }
  }

  // --- ONE-CLICK AI PRESET HELPER ---
  void applyAiPreset(String presetKey, String promptTemplate) {
    activeAiPreset.value = presetKey;
    final subjectTitle = selectedSubject.value?.name ?? '';
    final fullPrompt = subjectTitle.isNotEmpty ? '$promptTemplate (${AppHelper.translate('subject')}: $subjectTitle)' : promptTemplate;
    aiPromptController.text = fullPrompt;
  }

  double get formCompletionProgress {
    int completed = 0;
    const int total = 5;
    if (liveTitle.value.trim().isNotEmpty) completed++;
    if (selectedTeacher.value != null) completed++;
    if (selectedSubject.value != null) completed++;
    if (selectedClassIds.isNotEmpty) completed++;
    if (objectives.any((o) => o.trim().isNotEmpty) || liveDescription.value.trim().isNotEmpty) {
      completed++;
    }
    return completed / total;
  }

  Future<void> loadSubjects() async {
    if (selectedTeacher.value == null) {
      subjects.clear();
      return;
    }
    try {
      fetchingSubjects.value = true;
      final runningYear = selectedRunningYear.value ?? _getDefaultRunningYear();

      final teachingAssignments = await firestoreRefs.teachingAssignmentRef.where('teacher_id', isEqualTo: selectedTeacher.value?.id ?? 'xxx').where('running_year', isEqualTo: runningYear).get();

      final subjectIds = teachingAssignments.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc).subjectId).where((id) => id != null).cast<String>().toSet().toList();

      if (subjectIds.isEmpty) {
        subjects.clear();
      } else {
        final subjectList = await AcademyService.getSubjectByListId(subjectIds);
        subjects.assignAll(subjectList);
      }
    } catch (e) {
      debugPrint('Error loading subjects: $e');
    } finally {
      fetchingSubjects.value = false;
    }
  }

  Future<void> loadClasses() async {
    if (selectedTeacher.value == null || selectedSubject.value == null) {
      classes.clear();
      return;
    }
    try {
      fetchingClasses.value = true;
      final runningYear = selectedRunningYear.value ?? _getDefaultRunningYear();

      final teachingAssignments = await firestoreRefs.teachingAssignmentRef.where('teacher_id', isEqualTo: selectedTeacher.value?.id ?? 'xxx').where('subject_id', isEqualTo: selectedSubject.value?.id ?? 'xxx').where('running_year', isEqualTo: runningYear).get();

      final classIds = teachingAssignments.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc).classroomId).where((id) => id != null).cast<String>().toSet().toList();

      if (classIds.isEmpty) {
        classes.clear();
      } else {
        final classList = await AcademyService.getClassroomByListId(classIds);
        classes.assignAll(classList);
      }
    } catch (e) {
      debugPrint('Error loading classes: $e');
    } finally {
      fetchingClasses.value = false;
    }
  }

  Future<void> loadStudyProgram() async {
    if (spId == null) return;
    try {
      isLoading.value = true;
      final doc = await firestoreRefs.studyProgramRef.doc(spId).get();
      if (doc.exists) {
        final studyProgram = StudyProgram.fromFirestore(doc);
        titleController.text = studyProgram.name;
        briefDescriptionController.text = studyProgram.briefDescription ?? '';
        liveTitle.value = studyProgram.name;
        liveDescription.value = studyProgram.briefDescription ?? '';
        selectedRunningYear.value = studyProgram.academicYear;
        if (!runningYears.contains(studyProgram.academicYear) && studyProgram.academicYear.isNotEmpty) {
          runningYears.add(studyProgram.academicYear);
        }
        syllabusFileName.value = studyProgram.syllabusUrl ?? '';
        imageUrl.value = studyProgram.image ?? '';
        objectives.assignAll(studyProgram.objectives);
        selectedClassIds.assignAll(studyProgram.assignedClassIds);

        if (studyProgram.userId.isNotEmpty) {
          final teacherDoc = await firestoreRefs.userRef.doc(studyProgram.userId).get();
          if (teacherDoc.exists) {
            selectedTeacher.value = UserModel.fromFirestore(teacherDoc);
          }
        }

        await loadSubjects();

        if (studyProgram.subjectId.isNotEmpty) {
          final subjectDoc = await firestoreRefs.subjectRef.doc(studyProgram.subjectId).get();
          if (subjectDoc.exists) {
            selectedSubject.value = SubjectModel.fromFirestore(subjectDoc);
          }
        }

        existingCreatedAt = studyProgram.createdAt;
        await loadClasses();
      }
    } catch (e) {
      debugPrint('Error loading study program: $e');
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  Future<void> pickSyllabusAndExtractText(BuildContext context) async {
    try {
      isExtractingPdf.value = true;
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx'],
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        final pickedFile = result.files.single;
        syllabusFile.value = pickedFile;
        syllabusFileName.value = pickedFile.name;

        if (pickedFile.extension?.toLowerCase() == 'pdf') {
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

          if (fileBytes != null) {
            final document = PdfDocument(inputBytes: fileBytes);
            final extractor = PdfTextExtractor(document);
            String extractedText = extractor.extractText();
            document.dispose();

            if (extractedText.length > 15000) {
              extractedText = extractedText.substring(0, 15000);
            }
            aiPdfContextText.value = extractedText;
          }
        } else {
          aiPdfContextText.value = '';
        }
      }
    } catch (e) {
      debugPrint('Error extracting PDF: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_read_file'));
      }
    } finally {
      isExtractingPdf.value = false;
    }
  }

  Future<String?> uploadSyllabus() async {
    if (syllabusFile.value == null) {
      return syllabusFileName.value.isNotEmpty ? syllabusFileName.value : null;
    }
    final path = 'syllabus/${spId ?? firestoreRefs.studyProgramRef.doc().id}/${DateTime.now().millisecondsSinceEpoch}_${syllabusFile.value!.name}';
    final taskSnapshot = await StorageService.uploadDocumentFile(
      path: path,
      file: syllabusFile.value!,
    );
    return taskSnapshot != null ? await taskSnapshot.ref.getDownloadURL() : null;
  }

  Future<String?> uploadImage() async {
    if (imageFile.value == null) {
      return imageUrl.value.isNotEmpty ? imageUrl.value : null;
    }
    final path = 'study_program/${spId ?? firestoreRefs.studyProgramRef.doc().id}/${DateTime.now().millisecondsSinceEpoch}.jpg';
    final taskSnapshot = await StorageService.uploadFile(
      file: imageFile.value!,
      path: path,
      contentType: 'image/jpeg',
    );
    return taskSnapshot != null ? await taskSnapshot.ref.getDownloadURL() : null;
  }

  Future<void> saveData(BuildContext context) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }
    if (selectedTeacher.value == null || selectedSubject.value == null || selectedClassIds.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('please_complete_selection'));
      return;
    }

    isLoading.value = true;
    try {
      final syllabusUrl = await uploadSyllabus();
      final imgUrl = await uploadImage();
      final now = Timestamp.now();

      final cleanedObjectives = objectives.where((o) => o.trim().isNotEmpty).toList();

      final studyProgram = StudyProgram(
        id: spId ?? firestoreRefs.studyProgramRef.doc().id,
        userId: selectedTeacher.value?.id ?? '',
        authorName: selectedTeacher.value?.name,
        subjectId: selectedSubject.value?.id ?? '',
        subjectName: selectedSubject.value?.name,
        searchIndex: AppHelper.searchIndexGenerator(titleController.text),
        name: titleController.text,
        briefDescription: briefDescriptionController.text,
        academicYear: selectedRunningYear.value ?? _getDefaultRunningYear(),
        syllabusUrl: syllabusUrl,
        image: imgUrl,
        objectives: cleanedObjectives,
        assignedClassIds: selectedClassIds,
        createdAt: spId == null ? now : existingCreatedAt ?? now,
        updatedAt: now,
      );

      await firestoreRefs.studyProgramRef.doc(studyProgram.id).set(studyProgram.toFirestore(), SetOptions(merge: true));
      if (!context.mounted) return;
      context.pop(true);
      AppSnackbar.success(
        context,
        AppHelper.translate(
          spId == null ? 'study_program_added' : 'study_program_updated',
        ),
      );
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, '$e');
      }
    } finally {
      isLoading.value = false;
    }
  }

  void addObjective() => objectives.add('');
  void removeObjective(int index) => objectives.removeAt(index);

  void setAiLanguage(String language) {
    selectedAiLanguage.value = language;
  }

  Future<void> _initializeOpenAI() async {
    final apiKey = settingController.schoolSetting.value?.gptApiKey ?? '';
    if (apiKey.isNotEmpty) openAIClient = OpenAIClient.withApiKey(apiKey);
  }

  // --- GENERATE AI CONTENT ---
  Future<void> generateAiContent(BuildContext context) async {
    if (openAIClient == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('openai_api_key_not_configured'),
      );
      return;
    }

    if (aiPromptController.text.trim().isEmpty && aiPdfContextText.value.isEmpty && selectedSubject.value == null) {
      AppSnackbar.error(
        context,
        AppHelper.translate('enter_prompt_or_upload_syllabus'),
      );
      return;
    }

    isGeneratingAi.value = true;
    try {
      final topic = aiPromptController.text.trim();
      final subjectName = selectedSubject.value?.name ?? '';
      final language = selectedAiLanguage.value;

      String pdfContextPrompt = '';
      if (aiPdfContextText.value.isNotEmpty) {
        pdfContextPrompt =
            '''
        Berdasarkan konteks dokumen silabus berikut, hasilkan detail program studi. 
        Ekstrak konsep, deskripsi, dan tujuan yang paling relevan dari teks ini:
        """
        ${aiPdfContextText.value}
        """
        ''';
      }

      final prompt =
          '''
      Buatkan outline kurikulum program studi dalam bahasa $language.
      ${subjectName.isNotEmpty ? 'Mata Pelajaran: "$subjectName"' : ''}
      ${topic.isNotEmpty ? 'Instruksi Tambahan (Jadikan Pelengkap): "$topic"' : ''}
      $pdfContextPrompt
      ''';

      final completion = await openAIClient!.chat.completions.create(
        ChatCompletionCreateRequest(
          model: gptModel,
          messages: [
            ChatMessage.system(
              'Anda adalah seorang ahli pengembang kurikulum. Prioritaskan konten dari silabus jika disediakan. Hasil akhir harus menggunakan bahasa $language yang baik dan benar.',
            ),
            ChatMessage.user(prompt),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            name: 'StudyProgram',
            strict: true,
            schema: {
              'type': 'object',
              'properties': {
                'title': {'type': 'string'},
                'brief_description': {'type': 'string'},
                'objectives': {
                  'type': 'array',
                  'items': {'type': 'string'},
                },
              },
              'required': ['title', 'brief_description', 'objectives'],
              'additionalProperties': false,
            },
          ),
        ),
      );

      final res = completion.choices.first.message.content;
      if (res != null) {
        final data = AppHelper.jsonDecodeHelper(res);
        titleController.text = data['title'] ?? '';
        briefDescriptionController.text = data['brief_description'] ?? '';
        liveTitle.value = titleController.text;
        liveDescription.value = briefDescriptionController.text;
        objectives.assignAll(
          (data['objectives'] as List).map((e) => e.toString()).toList(),
        );
        if (context.mounted) {
          AppSnackbar.success(
            context,
            AppHelper.translate('successfully_generated_ai_content'),
          );
        }
      }
    } catch (e) {
      debugPrint('$e');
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
