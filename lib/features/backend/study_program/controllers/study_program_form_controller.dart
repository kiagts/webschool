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
import 'package:flutter_form_builder/flutter_form_builder.dart';

class StudyProgramFormController extends GetxController {
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();
  final UserController userController = Get.find<UserController>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final String? spId;
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxBool fetchingSubjects = false.obs;
  final RxBool fetchingClasses = false.obs;
  final GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();

  // Form fields
  final TextEditingController titleController = TextEditingController();
  final TextEditingController briefDescriptionController = TextEditingController();
  final TextEditingController syllabusUrlController = TextEditingController();
  final Rx<PlatformFile?> syllabusFile = Rx<PlatformFile?>(null);
  final RxList<String> objectives = <String>[].obs;
  final RxList<String> selectedClassIds = <String>[].obs;
  final selectedSubject = Rxn<SubjectModel>();
  final RxString imageUrl = ''.obs;
  final Rxn<XFile> imageFile = Rxn<XFile>();
  final RxList<String> runningYears = <String>[].obs;
  final Rx<String?> selectedRunningYear = Rx<String?>(null);
  final Rxn<UserModel> selectedTeacher = Rxn<UserModel>();

  // Stored StudyProgram data for edits
  Timestamp? existingCreatedAt;

  // Data lists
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
      loadStudyProgram();
    } else {
      firstLoading.value = false;
      loadSubjects();
    }
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -4; i <= 4; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      runningYears.add('$startYear-$endYear');
    }
  }

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  Future<void> loadSubjects() async {
    try {
      fetchingSubjects.value = true;
      final runningYear = selectedRunningYear.value ?? settingController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();

      if (selectedTeacher.value == null) {
        // Fetch all subjects for the running year when no teacher is selected
        // final subjectList = await AcademyService.getSubject('');
        // subjects.assignAll(subjectList.where((s) => s.runningYear == runningYear).toList());
      } else {
        // Fetch subjects based on teaching assignments
        final teachingAssignments = await firestoreRefs.teachingAssignmentRef.where('teacher_id', isEqualTo: selectedTeacher.value?.id ?? 'xxx').where('running_year', isEqualTo: runningYear).get();
        final subjectIds = teachingAssignments.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc).subjectId).where((id) => id != null).cast<String>().toSet().toList();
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
    try {
      fetchingClasses.value = true;
      final runningYear = selectedRunningYear.value ?? settingController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();

      if (selectedTeacher.value == null || selectedSubject.value?.id == null) {
        classes.clear();
        return;
      }
      final teachingAssignments = await firestoreRefs.teachingAssignmentRef.where('teacher_id', isEqualTo: selectedTeacher.value?.id ?? 'xxx').where('subject_id', isEqualTo: selectedSubject.value?.id).where('running_year', isEqualTo: runningYear).get();
      final classIds = teachingAssignments.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc).classroomId).where((id) => id != null).cast<String>().toSet().toList();
      final classList = await AcademyService.getClassroomByListId(classIds);
      classes.assignAll(classList);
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
        syllabusUrlController.text = studyProgram.syllabusUrl ?? '';
        imageUrl.value = studyProgram.image ?? '';
        objectives.assignAll(studyProgram.objectives);
        selectedClassIds.assignAll(studyProgram.assignedClassIds);
        if (studyProgram.subjectId.isNotEmpty) {
          final subjectDoc = await firestoreRefs.subjectRef.doc(studyProgram.subjectId).get();
          if (subjectDoc.exists) {
            selectedSubject.value = SubjectModel.fromFirestore(subjectDoc);
          }
        }
        existingCreatedAt = studyProgram.createdAt;
        if (studyProgram.userId.isNotEmpty) {
          final teacherDoc = await firestoreRefs.userRef.doc(studyProgram.userId).get();
          if (teacherDoc.exists) {
            selectedTeacher.value = UserModel.fromFirestore(teacherDoc);
          }
        }
        await loadSubjects();
        await loadClasses();
      } else {
        debugPrint('Study program not found');
      }
    } catch (e) {
      debugPrint('Error loading study program: $e');
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  Future<String?> uploadSyllabus() async {
    if (syllabusFile.value == null) return syllabusUrlController.text.isNotEmpty ? syllabusUrlController.text : null;
    final path = 'syllabus/${spId ?? firestoreRefs.studyProgramRef.doc().id}/${DateTime.now().millisecondsSinceEpoch}_${syllabusFile.value!.name}';
    final taskSnapshot = await StorageService.uploadDocumentFile(path: path, file: syllabusFile.value!);
    if (taskSnapshot == null) {
      debugPrint('Error uploading syllabus');
      return null;
    }
    return await taskSnapshot.ref.getDownloadURL();
  }

  Future<String?> uploadImage() async {
    if (imageFile.value == null) return imageUrl.value.isNotEmpty ? imageUrl.value : null;
    final fileName = DateTime.now().millisecondsSinceEpoch.toString();
    final extension = '.jpg';
    final path = 'study_program/${spId ?? firestoreRefs.studyProgramRef.doc().id}/$fileName$extension';
    final taskSnapshot = await StorageService.uploadFile(file: imageFile.value!, path: path, contentType: 'image/jpeg');
    if (taskSnapshot == null) {
      debugPrint('Error uploading image');
      return null;
    }
    return await taskSnapshot.ref.getDownloadURL();
  }

  Future<void> saveData(BuildContext context) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }

    if (selectedTeacher.value == null) {
      AppSnackbar.error(context, AppHelper.translate('teacher_required'));
      return;
    }

    if (selectedSubject.value == null) {
      AppSnackbar.error(context, AppHelper.translate('subject_required'));
      return;
    }

    if (selectedClassIds.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('none_of_class_selected'));
      return;
    }

    isLoading.value = true;
    try {
      final syllabusUrl = await uploadSyllabus();
      final imageUrl = await uploadImage();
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
        academicYear: selectedRunningYear.value ?? settingController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear(),
        syllabusUrl: syllabusUrl,
        image: imageUrl,
        objectives: objectives,
        assignedClassIds: selectedClassIds,
        createdAt: spId == null ? now : existingCreatedAt ?? now,
        updatedAt: now,
      );
      await firestoreRefs.studyProgramRef.doc(studyProgram.id).set(studyProgram.toFirestore(), SetOptions(merge: true));
      context.pop(true);
      AppSnackbar.success(context, AppHelper.translate(spId == null ? 'study_program_added' : 'study_program_updated'));
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate('$e'));
    } finally {
      isLoading.value = false;
    }
  }

  void addObjective() {
    objectives.add('');
  }

  void removeObjective(int index) {
    if (index >= 0 && index < objectives.length) {
      objectives.removeAt(index);
    }
  }

  void resetForm() {
    titleController.clear();
    briefDescriptionController.clear();
    syllabusUrlController.clear();
    syllabusFile.value = null;
    imageUrl.value = '';
    imageFile.value = null;
    objectives.clear();
    selectedClassIds.clear();
    selectedSubject.value = null;
    selectedRunningYear.value = settingController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
    selectedTeacher.value = null;
    classes.clear();
    subjects.clear();
    fetchingSubjects.value = false;
    fetchingClasses.value = false;
    existingCreatedAt = null;
  }

  Future<void> _initializeOpenAI() async {
    try {
      // Ensure you have access to InstitutionSettingController as in your existing code
      final apiKey = settingController.schoolSetting.value?.gptApiKey ?? '';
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

  Future<void> generateAiContent(BuildContext context) async {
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
        linguisticInstruction = "Use formal academic Indonesian. Use Active sentences (Kalimat Aktif).";
      }

      // Prompt specifically for Study Program fields
      final prompt =
          '''
    Generate a study program curriculum outline in $language for: "$topic".
    Return JSON with:
    - title: catchy academic title
    - brief_description: overview (50-100 words)
    - objectives: list of 3-5 learning objectives
    ''';

      final completion = await openAIClient!.createChatCompletion(
        request: CreateChatCompletionRequest(
          model: ChatCompletionModel.modelId('gpt-4o-mini'),
          messages: [
            ChatCompletionMessage.system(
              content: 'You are a curriculum expert. $linguisticInstruction',
            ),
            ChatCompletionMessage.user(
              content: ChatCompletionUserMessageContent.string(prompt),
            ),
          ],
          temperature: 0.7,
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

      final responseContent = completion.choices.first.message.content;
      if (responseContent != null) {
        final data = AppHelper.jsonDecodeHelper(responseContent);

        // Map response to your existing controllers
        titleController.text = data['title'] ?? '';
        briefDescriptionController.text = data['brief_description'] ?? '';

        final List<dynamic> newObjectives = data['objectives'] ?? [];
        if (newObjectives.isNotEmpty) {
          objectives.assignAll(newObjectives.map((e) => e.toString()).toList());
        }

        AppSnackbar.success(context, AppHelper.translate('content_generated_successfully'));
      }
    } catch (e) {
      debugPrint('Error generating content: $e');
      AppSnackbar.error(context, '${AppHelper.translate('error_generating_content')}: $e');
    } finally {
      isGeneratingAi.value = false;
    }
  }

  @override
  void onClose() {
    // titleController.dispose();
    // briefDescriptionController.dispose();
    // syllabusUrlController.dispose();
    super.onClose();
  }
}
