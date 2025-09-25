import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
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
import 'package:file_picker/file_picker.dart';

class TaskFormController extends GetxController {
  final String studyProgramId;
  final Activity? activity;
  final BuildContext context;
  final FirestoreReferences dbRefs = FirestoreReferences.instance;
  final formKey = GlobalKey<FormBuilderState>();

  final titleController = TextEditingController();
  final attachmentController = TextEditingController();
  final passingGradeController = TextEditingController();
  final priority = RxString('Medium');
  final selectedTeacher = Rxn<UserModel>();
  final selectedModule = Rxn<Module>();
  final selectedLearningUnit = Rxn<LearningUnit>();
  final rubricItems = RxList<Map<String, dynamic>>();
  final taskContent = RxList<Map<String, dynamic>>();
  final classSchedules = RxMap<String, Map<String, dynamic>>();
  final classMembers = RxList<UserModel>();
  final attachmentFile = Rxn<PlatformFile>();
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final classes = RxList<ClassroomModel>();
  final modules = RxList<Module>();
  final learningUnits = RxList<LearningUnit>();
  final subjects = RxList<SubjectModel>();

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

  void removeContent(Map<String, dynamic> content) {
    taskContent.remove(content);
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
    loadClassMembers(classId);
  }

  Future<String?> uploadAttachment(PlatformFile? file, String url) async {
    if (file == null) return url.isNotEmpty ? url : null;
    final path = 'task_attachments/$studyProgramId/${DateTime.now().millisecondsSinceEpoch}_${file.name}';
    final taskSnapshot = await StorageService.uploadDocumentFile(path: path, file: file);
    if (taskSnapshot == null) {
      AppSnackbar.error(context, 'Error uploading attachment');
      return null;
    }
    return await taskSnapshot.ref.getDownloadURL();
  }

  Future<void> loadActivity() async {
    if (activity != null) {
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
      if (activity!.assignedClassIds != null && activity!.assignedClassIds!.isNotEmpty) {
        await loadClassMembers(activity!.assignedClassIds!.first);
      }
    }
  }

  Future<void> saveData(BuildContext context) async {
    if (!formKey.currentState!.saveAndValidate()) {
      AppSnackbar.error(context, AppHelper.translate('form_validation_failed'));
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
        assignedClassIds: classSchedules.keys.toList(),
        classSchedules: classSchedules.isNotEmpty
            ? classSchedules.map(
                (key, value) => MapEntry(key, {
                  'startTime': value['startTime'],
                  'endTime': value['endTime'],
                }),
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
