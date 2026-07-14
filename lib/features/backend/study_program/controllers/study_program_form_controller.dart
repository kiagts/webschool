// study_program_form_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:openai_dart/openai_dart.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:file_picker/file_picker.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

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

  // Syllabus state for upload only
  final RxString syllabusFileName = ''.obs;
  final Rx<PlatformFile?> syllabusFile = Rx<PlatformFile?>(null);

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

  final TextEditingController aiPromptController = TextEditingController();
  final RxBool isGeneratingAi = false.obs;
  final RxString selectedAiLanguage = 'English'.obs;
  OpenAIClient? openAIClient;

  StudyProgramFormController({this.spId});

  @override
  void onInit() {
    super.onInit();
    initData();
    _initializeOpenAI();
  }

  initData() async {
    _generateRunningYears();
    selectedRunningYear.value = settingController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();

    if (userController.userData.value?.role == 'teacher') {
      selectedTeacher.value = await UserService.getUserById(userController.userData.value?.id ?? 'xxx');
    }

    if (spId != null) {
      await loadStudyProgram();
    } else {
      firstLoading.value = false;
      await loadSubjects();
    }
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -4; i <= 4; i++) {
      runningYears.add('$currentYear-${currentYear + 1}');
    }
  }

  String _getDefaultRunningYear() => '${DateTime.now().year}-${DateTime.now().year + 1}';

  // --- MENGAMBIL SUBJECT SESUAI TEACHER TERPILIH ---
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

  // --- MENGAMBIL KELAS BERDASARKAN DUET TEACHER & SUBJECT ---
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
        selectedRunningYear.value = studyProgram.academicYear;
        syllabusFileName.value = studyProgram.syllabusUrl ?? '';
        imageUrl.value = studyProgram.image ?? '';
        objectives.assignAll(studyProgram.objectives);
        selectedClassIds.assignAll(studyProgram.assignedClassIds);

        if (studyProgram.userId.isNotEmpty) {
          final teacherDoc = await firestoreRefs.userRef.doc(studyProgram.userId).get();
          if (teacherDoc.exists) selectedTeacher.value = UserModel.fromFirestore(teacherDoc);
        }

        await loadSubjects();

        if (studyProgram.subjectId.isNotEmpty) {
          final subjectDoc = await firestoreRefs.subjectRef.doc(studyProgram.subjectId).get();
          if (subjectDoc.exists) selectedSubject.value = SubjectModel.fromFirestore(subjectDoc);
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

  Future<String?> uploadSyllabus() async {
    if (syllabusFile.value == null) return syllabusFileName.value.isNotEmpty ? syllabusFileName.value : null;
    final path = 'syllabus/${spId ?? firestoreRefs.studyProgramRef.doc().id}/${DateTime.now().millisecondsSinceEpoch}_${syllabusFile.value!.name}';
    final taskSnapshot = await StorageService.uploadDocumentFile(path: path, file: syllabusFile.value!);
    return taskSnapshot != null ? await taskSnapshot.ref.getDownloadURL() : null;
  }

  Future<String?> uploadImage() async {
    if (imageFile.value == null) return imageUrl.value.isNotEmpty ? imageUrl.value : null;
    final path = 'study_program/${spId ?? firestoreRefs.studyProgramRef.doc().id}/${DateTime.now().millisecondsSinceEpoch}.jpg';
    final taskSnapshot = await StorageService.uploadFile(file: imageFile.value!, path: path, contentType: 'image/jpeg');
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
        objectives: objectives,
        assignedClassIds: selectedClassIds,
        createdAt: spId == null ? now : existingCreatedAt ?? now,
        updatedAt: now,
      );

      await firestoreRefs.studyProgramRef.doc(studyProgram.id).set(studyProgram.toFirestore(), SetOptions(merge: true));
      context.pop(true);
      AppSnackbar.success(context, AppHelper.translate(spId == null ? 'study_program_added' : 'study_program_updated'));
    } catch (e) {
      AppSnackbar.error(context, '$e');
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
    if (apiKey.isNotEmpty) openAIClient = OpenAIClient(apiKey: apiKey);
  }

  Future<void> generateAiContent(BuildContext context) async {
    if (openAIClient == null || aiPromptController.text.trim().isEmpty) return;
    isGeneratingAi.value = true;
    try {
      final prompt = 'Generate a study program curriculum outline in ${selectedAiLanguage.value} for: "${aiPromptController.text.trim()}". Return JSON with fields title, brief_description, objectives array.';
      final completion = await openAIClient!.createChatCompletion(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId('gpt-4o-mini'),
          messages: [ChatCompletionMessage.user(content: ChatCompletionUserMessageContent.string(prompt))],
          responseFormat: ResponseFormat.jsonSchema(
            jsonSchema: JsonSchemaObject(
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
        ),
      );
      final res = completion.choices.first.message.content;
      if (res != null) {
        final data = AppHelper.jsonDecodeHelper(res);
        titleController.text = data['title'] ?? '';
        briefDescriptionController.text = data['brief_description'] ?? '';
        objectives.assignAll((data['objectives'] as List).map((e) => e.toString()).toList());
      }
    } catch (e) {
      debugPrint('$e');
    } finally {
      isGeneratingAi.value = false;
    }
  }
}
