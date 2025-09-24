import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/models/learning_unit.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class TaskFormController extends GetxController {
  final String studyProgramId;
  final Activity? activity;
  final BuildContext context;
  final FirestoreReferences dbRefs = FirestoreReferences.instance;
  final formKey = GlobalKey<FormBuilderState>();

  final titleController = TextEditingController();
  final quillController = QuillController.basic();
  final passingGradeController = TextEditingController();
  final groupCountController = TextEditingController();
  final priority = RxString('Medium');
  final selectedTeacher = Rxn<UserModel>();
  final selectedModule = Rxn<Module>();
  final selectedLearningUnit = Rxn<LearningUnit>();
  final rubricItems = RxList<Map<String, dynamic>>();
  final taskContent = RxList<Map<String, dynamic>>();
  final classSchedules = RxMap<String, Map<String, Timestamp>>();
  final taskGroups = RxList<Map<String, dynamic>>([]);
  final groupCount = RxInt(0);
  final isGroupTask = RxBool(false);
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final classes = RxList<ClassroomModel>();
  final modules = RxList<Module>();
  final learningUnits = RxList<LearningUnit>();
  final subjects = RxList<SubjectModel>();
  final classMembers = RxList<UserModel>();
  final fileImage = Rxn<XFile>();
  final imageUrl = RxString('');

  TaskFormController({
    required this.studyProgramId,
    this.activity,
    required this.context,
  });

  @override
  void onInit() {
    super.onInit();
    loadInitialData();
  }

  Future<void> loadInitialData() async {
    firstLoading.value = true;
    await dbRefs.waitForInitialization();
    await Future.wait([
      loadModules(),
      loadClasses(),
      loadSubjects(),
      if (activity != null) loadActivity(),
    ]);
    if (rubricItems.isEmpty) {
      addRubricItem();
    }
    firstLoading.value = false;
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

  Future<void> loadLearningUnits() async {
    try {
      isLoading.value = true;
      learningUnits.clear();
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
      isLoading.value = true;
      classes.clear();
      if (selectedModule.value == null) {
        final snapshot = await dbRefs.classroomRef.get();
        classes.value = snapshot.docs.map((doc) => ClassroomModel.fromFirestore(doc)).toList();
        return;
      }
      final assignedClassIds = selectedModule.value!.assignedClassIds;
      if (assignedClassIds.isNotEmpty) {
        final classroomList = await Future.wait(
          assignedClassIds.map((id) async {
            final doc = await dbRefs.classroomRef.doc(id).get();
            return doc.exists ? ClassroomModel.fromFirestore(doc) : null;
          }),
        );
        classes.value = classroomList.where((c) => c != null).cast<ClassroomModel>().toList();
      }
    } catch (e) {
      AppSnackbar.error(context, 'Error loading classes: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadSubjects() async {
    final subjectDocs = await dbRefs.subjectRef.get();
    subjects.value = subjectDocs.docs.map((doc) => SubjectModel.fromFirestore(doc)).toList();
  }

  Future<void> loadClassMembers(String classId) async {
    if (classId.isNotEmpty) {
      classMembers.value = await UserService.getStudentByClass(classId);
      classMembers.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      if (isGroupTask.value && groupCount.value > 0) {
        initializeGroups(classId);
      }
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
    if (startTime != null && endTime != null) {
      classSchedules[classId] = {
        'startTime': startTime,
        'endTime': endTime,
      };
      classSchedules.refresh();
    } else if (classSchedules.containsKey(classId)) {
      classSchedules.remove(classId);
      classSchedules.refresh();
    }
  }

  void initializeGroups(String classId) {
    taskGroups.clear();
    if (isGroupTask.value && classMembers.isNotEmpty && groupCount.value > 0) {
      for (int i = 0; i < groupCount.value; i++) {
        taskGroups.add({
          'studentIds': <String>[],
          'leaderId': '',
        });
      }
    }
  }

  void autoArrangeGroups(String classId) {
    if (!isGroupTask.value || groupCount.value <= 0 || classMembers.isEmpty) return;
    taskGroups.clear();
    initializeGroups(classId);

    List<UserModel> shuffledStudents = List.from(classMembers)..shuffle();
    int studentsPerGroup = (classMembers.length / groupCount.value).ceil();

    for (int i = 0; i < groupCount.value; i++) {
      int startIndex = i * studentsPerGroup;
      int endIndex = (i + 1) * studentsPerGroup;
      if (endIndex > shuffledStudents.length) endIndex = shuffledStudents.length;

      List<String> groupStudentIds = shuffledStudents.sublist(startIndex, endIndex).map((s) => s.id!).toList();
      taskGroups[i]['studentIds'] = groupStudentIds;
      taskGroups[i]['leaderId'] = groupStudentIds.isNotEmpty ? groupStudentIds.first : '';
    }
    taskGroups.refresh();
  }

  void assignStudentToGroup(String classId, int groupIndex, String studentId) {
    if (taskGroups[groupIndex]['studentIds'].contains(studentId) || taskGroups.any((g) => g['studentIds'].contains(studentId))) return;
    taskGroups[groupIndex]['studentIds'].add(studentId);
    if (taskGroups[groupIndex]['leaderId'].isEmpty && taskGroups[groupIndex]['studentIds'].isNotEmpty) {
      taskGroups[groupIndex]['leaderId'] = studentId;
    }
    taskGroups.refresh();
  }

  void removeStudentFromGroup(String classId, int groupIndex, String studentId) {
    if (groupIndex < taskGroups.length) {
      taskGroups[groupIndex]['studentIds'].remove(studentId);
      if (taskGroups[groupIndex]['leaderId'] == studentId) {
        taskGroups[groupIndex]['leaderId'] = taskGroups[groupIndex]['studentIds'].isNotEmpty ? taskGroups[groupIndex]['studentIds'].first : '';
      }
      taskGroups.refresh();
    }
  }

  void setGroupLeader(String classId, int groupIndex, String leaderId) {
    if (groupIndex < taskGroups.length) {
      taskGroups[groupIndex]['leaderId'] = leaderId;
      taskGroups.refresh();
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
      isGroupTask.value = activity!.taskIsGroupTask ?? false;
      groupCount.value = activity!.taskGroups != null && activity!.taskGroups!.isNotEmpty ? activity!.taskGroups!.values.first.length : 0;
      groupCountController.text = groupCount.value.toString();
      if (activity!.taskGroups != null && activity!.taskGroups!.isNotEmpty) {
        taskGroups.assignAll(
          activity!.taskGroups!.values.first
              .map(
                (g) => {
                  'studentIds': g.memberIds,
                  'leaderId': g.leaderId,
                },
              )
              .toList(),
        );
      }
      selectedTeacher.value = await UserService.getUserById(activity!.userId);
      if (activity!.moduleId != null) {
        final moduleDoc = await dbRefs.learningModuleRef.doc(activity!.moduleId).get();
        if (moduleDoc.exists) {
          selectedModule.value = Module.fromFirestore(moduleDoc);
          await loadLearningUnits();
        }
      }
      if (activity!.unitId != null) {
        final unitDoc = await dbRefs.learningUnitRef.doc(activity!.unitId).get();
        if (unitDoc.exists) {
          selectedLearningUnit.value = LearningUnit.fromFirestore(unitDoc);
        }
      }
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
    if (isGroupTask.value && taskGroups.any((g) => g['studentIds'].isEmpty)) {
      AppSnackbar.error(context, AppHelper.translate('all_groups_must_have_students'));
      return;
    }
    if (selectedModule.value == null || selectedLearningUnit.value == null) {
      AppSnackbar.error(context, AppHelper.translate('required_fields_missing'));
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
        studyProgramId: studyProgramId,
        moduleId: selectedModule.value!.id,
        unitId: selectedLearningUnit.value!.id,
        type: ActivityType.task,
        title: titleController.text,
        order: 0,
        lockSettingsByClass: {},
        assignedClassId: classSchedules.isNotEmpty ? classSchedules.keys.first : null,
        classSchedules: classSchedules.isNotEmpty ? classSchedules.value : null,
        taskContent: taskContent.isNotEmpty ? taskContent.value : null,
        taskRubric: rubric.isNotEmpty ? rubric : null,
        taskPriority: priority.value,
        taskIsGroupTask: isGroupTask.value,
        taskGroups: isGroupTask.value && taskGroups.isNotEmpty
            ? {
                classSchedules.keys.first: taskGroups
                    .map(
                      (g) => GroupAssignment(
                        groupId: 'group_${taskGroups.indexOf(g) + 1}',
                        memberIds: List<String>.from(g['studentIds']),
                        leaderId: g['leaderId'],
                      ),
                    )
                    .toList(),
              }
            : null,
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
