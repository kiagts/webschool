import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_url.dart';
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

  TaskFormController({
    required this.studyProgramId,
    this.activity,
    required this.context,
  });

  @override
  void onInit() {
    super.onInit();
    // Debug: Log controller initialization
    // Debounce selectedLearningUnit changes to prevent multiple loadClasses calls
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
      // Log final state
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
      } else {}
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

      // Collect unique class IDs from learning unit and classSchedules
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
        // Set classSchedules early to preserve existing assignments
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

        // Load module
        if (activity!.moduleId != null) {
          final moduleDoc = await dbRefs.learningModuleRef.doc(activity!.moduleId).get();
          if (moduleDoc.exists) {
            selectedModule.value = Module.fromFirestore(moduleDoc);
            await loadLearningUnits(isUserTriggered: false);
          } else {
            AppSnackbar.warning(context, 'Module not found for this task. Please select a new module.');
          }
        }

        // Load learning unit
        if (activity!.unitId != null) {
          final unitDoc = await dbRefs.learningUnitRef.doc(activity!.unitId).get();
          if (unitDoc.exists) {
            selectedLearningUnit.value = LearningUnit.fromFirestore(unitDoc);
          } else {
            AppSnackbar.warning(context, 'Learning unit not found for this task. Please select a new learning unit.');
          }
        }

        // Load classes after setting module and learning unit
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
    // Check for invalid class IDs in classSchedules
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
        lockSettingsByClass: {},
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

      // Send notifications only for new quiz creation (not updates)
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
        // Commit the batch for notifications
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
}
