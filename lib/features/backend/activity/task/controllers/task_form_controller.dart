import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class TaskFormController extends GetxController {
  final Activity? activity;
  final BuildContext context;
  final FirestoreReferences dbRefs = FirestoreReferences.instance;
  final formKey = GlobalKey<FormBuilderState>();

  final TextEditingController titleController = TextEditingController();
  final QuillController quillController = QuillController.basic();
  final TextEditingController passingGradeController = TextEditingController();
  final TextEditingController groupCountController = TextEditingController();
  final RxString priority = 'Medium'.obs;
  final Rxn<UserModel> selectedTeacher = Rxn<UserModel>();
  final RxString selectedClassId = ''.obs;
  final RxList<Map<String, dynamic>> rubricItems = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> taskContent = <Map<String, dynamic>>[].obs;
  final RxMap<String, Map<String, Timestamp>> classSchedules = <String, Map<String, Timestamp>>{}.obs;
  final RxMap<String, List<String>> taskGroups = <String, List<String>>{}.obs;
  final RxList<Map<String, dynamic>> groups = <Map<String, dynamic>>[].obs;
  final RxInt groupCount = 0.obs;
  final RxBool isGroupTask = false.obs;
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxList<ClassroomModel> classes = <ClassroomModel>[].obs;
  final RxList<SubjectModel> subjects = <SubjectModel>[].obs;
  final RxList<UserModel> classMembers = <UserModel>[].obs;
  final Rxn<XFile> fileImage = Rxn<XFile>();
  final RxString imageUrl = ''.obs;

  TaskFormController({this.activity, required this.context});

  @override
  void onInit() {
    super.onInit();
    loadInitialData();
  }

  Future<void> loadInitialData() async {
    firstLoading.value = true;
    await dbRefs.waitForInitialization();
    await Future.wait([
      loadClasses(),
      loadSubjects(),
      if (activity != null) loadActivity(),
    ]);
    if (rubricItems.isEmpty) {
      addRubricItem();
    }
    firstLoading.value = false;
  }

  Future<void> loadClasses() async {
    final classDocs = await dbRefs.classroomRef.get();
    classes.value = classDocs.docs.map((doc) => ClassroomModel.fromFirestore(doc)).toList();
  }

  Future<void> loadSubjects() async {
    final subjectDocs = await dbRefs.subjectRef.get();
    subjects.value = subjectDocs.docs.map((doc) => SubjectModel.fromFirestore(doc)).toList();
  }

  Future<void> loadClassMembers(String classId) async {
    if (classId.isNotEmpty) {
      classMembers.value = await UserService.getStudentByClass(classId);
    } else {
      classMembers.value = [];
    }
  }

  Future<List<UserModel>> fetchTeachers() async {
    final userDocs = await dbRefs.userRef.where('role', isEqualTo: 'teacher').get();
    return userDocs.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
  }

  void addRubricItem() {
    rubricItems.add({
      'criterion': TextEditingController(),
      'points': TextEditingController(),
    });
  }

  void removeRubricItem(Map<String, dynamic> item) {
    rubricItems.remove(item);
  }

  void addContent() {
    if (quillController.document.toPlainText().isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('text_must_not_empty'));
      return;
    }
    taskContent.add({
      'type': 'text',
      'data': AppHelper.jsonEncodeHelper(quillController.document.toDelta().toJson()),
    });
    quillController.document = Document();
  }

  Future<void> addImageContent() async {
    if (fileImage.value == null) {
      AppSnackbar.error(context, AppHelper.translate('image_not_selected'));
      return;
    }
    isLoading.value = true;
    final imageUrl = await uploadImage();
    if (imageUrl.isNotEmpty) {
      taskContent.add({'type': 'image', 'data': imageUrl});
      fileImage.value = null;
    }
    isLoading.value = false;
  }

  void removeContent(Map<String, dynamic> content) {
    taskContent.remove(content);
  }

  Future<String> uploadImage() async {
    final fileName = DateTime.now().millisecondsSinceEpoch.toString();
    final uploadPath = 'tasks/$fileName.jpg';
    final uploadTask = await StorageService.uploadFile(
      file: fileImage.value!,
      path: uploadPath,
      contentType: 'image/jpeg',
    );
    if (uploadTask != null) {
      return await uploadTask.ref.getDownloadURL();
    }
    return '';
  }

  void setClassSchedule(String classId, {Timestamp? startTime, Timestamp? endTime}) {
    classSchedules.update(
      classId,
      (value) => {
        if (startTime != null) 'startTime': startTime,
        if (endTime != null) 'endTime': endTime,
        ...value,
      }..removeWhere((k, v) => v == null),
      ifAbsent: () => {
        if (startTime != null) 'startTime': startTime,
        if (endTime != null) 'endTime': endTime,
      }..removeWhere((k, v) => v == null),
    );
    if (classSchedules[classId]!.isEmpty) {
      classSchedules.remove(classId);
    }
  }

  void updateGroups() {
    final newCount = groupCount.value;
    while (groups.length < newCount) {
      groups.add({
        'studentIds': <String>[],
        'leaderId': '',
      });
    }
    while (groups.length > newCount) {
      groups.removeLast();
    }
  }

  void addStudentToGroup(String classId, int groupIndex, String studentId) {
    if (groupIndex < groups.length) {
      final studentIds = List<String>.from(groups[groupIndex]['studentIds']);
      if (!studentIds.contains(studentId)) {
        studentIds.add(studentId);
        groups[groupIndex]['studentIds'] = studentIds;
        if (groups[groupIndex]['leaderId'].isEmpty && studentIds.isNotEmpty) {
          groups[groupIndex]['leaderId'] = studentIds.first;
        }
        taskGroups.update(classId, (value) => studentIds, ifAbsent: () => studentIds);
        groups.refresh();
      }
    }
  }

  void removeStudentFromGroup(String classId, int groupIndex, String studentId) {
    if (groupIndex < groups.length) {
      final studentIds = List<String>.from(groups[groupIndex]['studentIds'])..remove(studentId);
      groups[groupIndex]['studentIds'] = studentIds;
      if (groups[groupIndex]['leaderId'] == studentId) {
        groups[groupIndex]['leaderId'] = studentIds.isNotEmpty ? studentIds.first : '';
      }
      taskGroups.update(classId, (value) => studentIds, ifAbsent: () => []);
      if (taskGroups[classId]!.isEmpty) {
        taskGroups.remove(classId);
      }
      groups.refresh();
    }
  }

  void setGroupLeader(String classId, int groupIndex, String leaderId) {
    if (groupIndex < groups.length) {
      groups[groupIndex]['leaderId'] = leaderId;
      taskGroups[classId] = List<String>.from(groups[groupIndex]['studentIds']);
      groups.refresh();
    }
  }

  Future<void> loadActivity() async {
    if (activity != null) {
      titleController.text = activity!.title;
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
      classSchedules.value = activity!.classSchedules ?? {};
      taskGroups.value = activity!.taskGroups ?? {};
      isGroupTask.value = activity!.taskIsGroupTask ?? false;
      groupCount.value = activity!.taskGroups != null && activity!.taskGroups!.isNotEmpty ? activity!.taskGroups!.values.first.length : 0;
      groupCountController.text = groupCount.value.toString();
      groups.value =
          activity!.taskGroups?.entries.first.value
              .map(
                (studentId) => {
                  'studentIds': [studentId],
                  'leaderId': studentId,
                },
              )
              .toList() ??
          [];
      selectedTeacher.value = await UserService.getUserById(activity!.userId);
      if (activity!.assignedClassId != null) {
        await loadClassMembers(activity!.assignedClassId!);
      }
    }
  }

  Future<void> saveData(BuildContext context) async {
    if (!formKey.currentState!.saveAndValidate()) {
      AppSnackbar.error(context, AppHelper.translate('form_validation_failed'));
      return;
    }
    if (isGroupTask.value && taskGroups.entries.any((entry) => entry.value.isEmpty)) {
      AppSnackbar.error(context, AppHelper.translate('all_groups_must_have_students'));
      return;
    }
    isLoading.value = true;
    try {
      await dbRefs.waitForInitialization();
      final rubric = rubricItems
          .map(
            (item) => {
              'description': item['criterion'].text,
              'score': int.parse(item['points'].text),
            },
          )
          .toList();
      final activityData = Activity(
        id: activity?.id ?? dbRefs.activityRef.doc().id,
        userId: selectedTeacher.value?.id ?? dbRefs.auth.currentUser!.uid,
        studyProgramId: 'default_study_program', // Adjust based on your schema
        type: ActivityType.task,
        title: titleController.text,
        order: 0, // Adjust if needed
        lockSettingsByClass: {}, // Adjust if needed
        assignedClassId: classSchedules.isNotEmpty ? classSchedules.keys.first : null,
        classSchedules: classSchedules.isNotEmpty ? classSchedules : null,
        taskContent: taskContent.isNotEmpty ? taskContent : null,
        taskRubric: rubric.isNotEmpty ? rubric : null,
        taskPriority: priority.value,
        taskIsGroupTask: isGroupTask.value,
        taskGroups: taskGroups.isNotEmpty ? taskGroups : null,
        taskPassingGrade: int.tryParse(passingGradeController.text),
      );
      await dbRefs.activityRef.doc(activityData.id).set(activityData.toFirebase(), SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('task_saved').toSentenceCase());
      Navigator.pop(context, activityData);
    } catch (e) {
      AppSnackbar.error(context, 'Error: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
