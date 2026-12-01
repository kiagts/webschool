import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/models/notification_item.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/fcm_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class QuizFormController extends GetxController {
  final String studyProgramId;
  final Activity? activity;
  final BuildContext context;
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final formKey = GlobalKey<FormBuilderState>();

  final titleController = TextEditingController();
  final instructionController = TextEditingController();
  final numberOfQuestionsController = TextEditingController();
  final durationController = TextEditingController();
  final numberOfAttemptsController = TextEditingController();
  final passingGradeController = TextEditingController();
  final suspiciousToleranceController = TextEditingController();
  final randomQuestion = RxBool(false);
  final suspiciousProtection = RxBool(false);
  final questionTimer = RxBool(false);
  final selectedModule = Rxn<Module>();
  final selectedLearningUnit = Rxn<LearningUnit>();
  final quizQuestions = RxList();
  final classSchedules = RxMap<String, Map<String, dynamic>>();
  final classes = RxList<ClassroomModel>();
  final modules = RxList<Module>();
  final learningUnits = RxList<LearningUnit>();
  final isLoading = RxBool(false);
  final classLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final studyProgram = Rxn<StudyProgram>();

  QuizFormController({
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
      if (classLoading.value) return;
      classLoading.value = true;
      final classIds = <String>{};
      final unitClassIds = selectedLearningUnit.value?.assignedClassIds ?? [];
      final moduleClassIds = selectedModule.value?.assignedClassIds ?? [];
      final programClassIds = studyProgram.value?.assignedClassIds ?? [];

      if (unitClassIds.isNotEmpty) {
        classIds.addAll(
          unitClassIds.where(
            (id) => moduleClassIds.contains(id) && programClassIds.contains(id),
          ),
        );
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

  void setClassSchedule(
    String classId, {
    Timestamp? startTime,
    Timestamp? endTime,
  }) {
    classSchedules[classId] = {
      'startTime': startTime,
      'endTime': endTime,
    };
    classSchedules.refresh();
  }

  void updateQuizQuestions(List<Map<String, dynamic>> updatedQuestions) {
    quizQuestions.assignAll(updatedQuestions);
  }

  Future<void> loadActivity() async {
    if (activity != null) {
      isLoading.value = true;
      try {
        Activity currentActivity = activity!;
        if (activity!.id.isNotEmpty) {
          final latestDoc = await dbRefs.activityRef.doc(activity!.id).get();
          if (latestDoc.exists) {
            currentActivity = Activity.fromFirebase(latestDoc);
          }
        }

        if (currentActivity.classSchedules != null) {
          classSchedules.assignAll(
            currentActivity.classSchedules!.map(
              (key, value) => MapEntry(
                key,
                {
                  'startTime': value['startTime'],
                  'endTime': value['endTime'],
                },
              ),
            ),
          );
        }
        titleController.text = currentActivity.title;
        instructionController.text = currentActivity.quizInstruction ?? '';
        numberOfQuestionsController.text = currentActivity.quizNumberOfQuestion?.toString() ?? '';
        durationController.text = currentActivity.quizDuration?.toString() ?? '';
        numberOfAttemptsController.text = currentActivity.quizNumberOfAttempt?.toString() ?? '';
        passingGradeController.text = currentActivity.quizPassingGrade?.toString() ?? '';
        suspiciousToleranceController.text = currentActivity.quizSuspiciousTolerance?.toString() ?? '';
        randomQuestion.value = currentActivity.quizRandomQuestion ?? false;
        suspiciousProtection.value = currentActivity.quizSuspiciousProtection ?? false;
        questionTimer.value = currentActivity.quizQuestionTimer ?? false;
        quizQuestions.value = currentActivity.quizQuestions ?? [];

        if (currentActivity.moduleId != null) {
          final moduleDoc = await dbRefs.learningModuleRef.doc(currentActivity.moduleId).get();
          if (moduleDoc.exists) {
            selectedModule.value = Module.fromFirestore(moduleDoc);
            await loadLearningUnits(isUserTriggered: false);
          } else {
            AppSnackbar.warning(context, 'Module not found for this quiz. Please select a new module.');
          }
        }
        if (currentActivity.unitId != null) {
          final unitDoc = await dbRefs.learningUnitRef.doc(currentActivity.unitId).get();
          if (unitDoc.exists) {
            selectedLearningUnit.value = LearningUnit.fromFirestore(unitDoc);
          } else {
            AppSnackbar.warning(context, 'Learning unit not found for this quiz. Please select a new learning unit.');
          }
        }
        await loadClasses();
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
    isLoading.value = true;
    try {
      final validClassIds = classSchedules.keys
          .where(
            (e) => (selectedModule.value?.assignedClassIds ?? []).contains(e) && (studyProgram.value?.assignedClassIds ?? []).contains(e) && (selectedLearningUnit.value?.assignedClassIds ?? []).contains(e),
          )
          .toList();

      final updatedSettingsByClass = <String, ClassActivitySettings>{};
      for (final classId in validClassIds) {
        final schedule = classSchedules[classId];
        final rawStart = schedule?['startTime'];
        final rawEnd = schedule?['endTime'];
        final startTs = rawStart is Timestamp ? rawStart : (rawStart is DateTime ? Timestamp.fromDate(rawStart) : null);
        final endTs = rawEnd is Timestamp ? rawEnd : (rawEnd is DateTime ? Timestamp.fromDate(rawEnd) : null);
        final existingSetting = activity?.settingsByClass[classId];
        if (existingSetting != null) {
          updatedSettingsByClass[classId] = existingSetting.copyWith(
            startTime: startTs ?? existingSetting.startTime,
            endTime: endTs ?? existingSetting.endTime,
          );
        } else {
          updatedSettingsByClass[classId] = ClassActivitySettings(
            startTime: startTs,
            endTime: endTs,
          );
        }
      }

      final activityData = Activity(
        id: activity?.id ?? dbRefs.activityRef.doc().id,
        code: (activity?.code ?? '') == '' ? AppHelper.generateRandomUppercaseString(4) : activity?.code,
        userId: studyProgram.value?.userId ?? dbRefs.auth.currentUser!.uid,
        studyProgramId: studyProgramId,
        moduleId: selectedModule.value!.id,
        unitId: selectedLearningUnit.value!.id,
        type: ActivityType.quiz,
        title: titleController.text,
        order: activity?.order ?? 0,
        settingsByClass: updatedSettingsByClass,
        assignedClassIds: validClassIds,
        classSchedules: classSchedules.isNotEmpty
            ? Map.fromEntries(
                classSchedules.entries.where((entry) => validClassIds.contains(entry.key)).map(
                  (entry) {
                    final rawStart = entry.value['startTime'];
                    final rawEnd = entry.value['endTime'];
                    return MapEntry(
                      entry.key,
                      <String, Timestamp?>{
                        'startTime': rawStart is Timestamp ? rawStart : (rawStart is DateTime ? Timestamp.fromDate(rawStart) : null),
                        'endTime': rawEnd is Timestamp ? rawEnd : (rawEnd is DateTime ? Timestamp.fromDate(rawEnd) : null),
                      },
                    );
                  },
                ),
              )
            : null,
        quizInstruction: instructionController.text,
        quizNumberOfQuestion: int.tryParse(numberOfQuestionsController.text),
        quizQuestions: quizQuestions.isNotEmpty ? quizQuestions.value : null,
        quizRandomQuestion: randomQuestion.value,
        quizSuspiciousProtection: suspiciousProtection.value,
        quizDuration: int.tryParse(durationController.text),
        quizQuestionTimer: questionTimer.value,
        quizNumberOfAttempt: int.tryParse(numberOfAttemptsController.text),
        quizPassingGrade: int.tryParse(passingGradeController.text),
        quizSuspiciousTolerance: suspiciousProtection.value ? int.tryParse(suspiciousToleranceController.text) : null,
      );

      // Save activity directly
      await dbRefs.activityRef.doc(activityData.id).set(activityData.toFirebase());

      final author = await UserService.getUserById(studyProgram.value?.userId ?? dbRefs.auth.currentUser!.uid);

      final batch = FirebaseFirestore.instance.batch();
      bool hasNotifications = false;
      for (var classId in validClassIds) {
        final students = await UserService.getStudentByClass(classId);
        final studentIds = students.map((student) => student.id ?? '').where((id) => id.isNotEmpty).toList();
        if (studentIds.isEmpty) continue;

        final classSchedule = classSchedules[classId];
        if (classSchedule != null) {
          final rawStart = classSchedule['startTime'];
          final rawEnd = classSchedule['endTime'];
          final startTime = rawStart is Timestamp ? rawStart.toDate() : (rawStart is DateTime ? rawStart : null);
          final endTime = rawEnd is Timestamp ? rawEnd.toDate() : (rawEnd is DateTime ? rawEnd : null);
          final startTimestamp = rawStart is Timestamp ? rawStart : (rawStart is DateTime ? Timestamp.fromDate(rawStart) : null);
          final endTimestamp = rawEnd is Timestamp ? rawEnd : (rawEnd is DateTime ? Timestamp.fromDate(rawEnd) : null);

          String title = '${activity == null ? 'New' : 'Modified'} Quiz: ${activityData.title}';
          String message = '${author?.name} ${activity == null ? 'add' : 'update'} quiz from ${AppHelper.dateFormat(timestamp: startTimestamp, format: 'dd MMM yyyy, hh:mm a')} to ${AppHelper.dateFormat(timestamp: endTimestamp, format: 'dd MMM yyyy, hh:mm a')}.';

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
              userIds: studentIds,
              readByIds: [],
              classroomId: classId,
            );
            batch.set(dbRefs.notificationRef.doc(notification.id), notification.toFirebase());
            hasNotifications = true;

            final fcmTokens = await FcmService.getTokensByUsers(studentIds);
            final tokenStrings = fcmTokens.map((fcmToken) => fcmToken.token ?? '').where((t) => t.isNotEmpty).toList();

            if (tokenStrings.isNotEmpty) {
              FcmService.sendMultipleNotifications(
                title: title,
                message: message,
                tokens: tokenStrings,
                routes: '${AppUrl.classroom}/$classId/study-program/$studyProgramId?activity=${notification.referenceId}',
                bigPictureUrl: '',
                largeIconUrl: 'https://example.com/image.png',
              );
            }
          }
        }
      }

      if (hasNotifications) {
        await batch.commit();
      }

      AppSnackbar.success(context, AppHelper.translate('quiz_saved').toSentenceCase());
      Navigator.pop(context, activityData);
    } catch (e) {
      AppSnackbar.error(context, 'Error: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
