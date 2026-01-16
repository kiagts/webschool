import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class LessonPlanFormController extends GetxController {
  final String studyProgramId;
  final Activity? activity;
  final BuildContext context;
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final formKey = GlobalKey<FormBuilderState>();

  final titleController = TextEditingController();
  final overviewController = TextEditingController();
  final objectivesController = TextEditingController();
  final materialsController = TextEditingController();
  final assessmentController = TextEditingController();
  final homeworkController = TextEditingController();
  final procedureSteps = RxList<ProcedureStep>();
  final procedureTitleControllers = RxList<TextEditingController>();
  final procedureDescriptionControllers = RxList<TextEditingController>();
  final procedureDurationControllers = RxList<TextEditingController>();
  final selectedModule = Rxn<Module>();
  final selectedLearningUnit = Rxn<LearningUnit>();
  final selectedClassIds = RxList<String>();
  final classSchedules = RxMap<String, Map<String, Timestamp?>>();
  final classes = RxList<ClassroomModel>();
  final modules = RxList<Module>();
  final learningUnits = RxList<LearningUnit>();
  final isLoading = RxBool(false);
  final classLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final studyProgram = Rxn<StudyProgram>();

  LessonPlanFormController({
    required this.studyProgramId,
    this.activity,
    required this.context,
  });

  @override
  void onInit() {
    super.onInit();
    // Initialize with at least one procedure step
    if (activity == null) {
      addProcedureStep();
    }
    loadInitialData();
  }

  void addProcedureStep() {
    procedureSteps.add(ProcedureStep(title: '', description: ''));
    procedureTitleControllers.add(TextEditingController());
    procedureDescriptionControllers.add(TextEditingController());
    procedureDurationControllers.add(TextEditingController());
    procedureSteps.refresh();
    procedureTitleControllers.refresh();
    procedureDescriptionControllers.refresh();
    procedureDurationControllers.refresh();
  }

  void removeProcedureStep(int index) {
    if (procedureSteps.length > 1) {
      procedureSteps.removeAt(index);
      procedureTitleControllers[index].dispose();
      procedureDescriptionControllers[index].dispose();
      procedureDurationControllers[index].dispose();
      procedureTitleControllers.removeAt(index);
      procedureDescriptionControllers.removeAt(index);
      procedureDurationControllers.removeAt(index);
      procedureSteps.refresh();
      procedureTitleControllers.refresh();
      procedureDescriptionControllers.refresh();
      procedureDurationControllers.refresh();
    } else {
      AppSnackbar.warning(context, 'At least one procedure step is required.');
    }
  }

  void updateProcedureStep(int index, {String? title, String? description, String? duration}) {
    procedureSteps[index] = ProcedureStep(
      title: title ?? procedureSteps[index].title,
      description: description ?? procedureSteps[index].description,
      duration: duration ?? procedureSteps[index].duration,
    );
    procedureSteps.refresh();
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
      selectedClassIds.clear();
      classSchedules.clear();
      if (isUserTriggered) {
        classes.clear();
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
      classes.clear();
      selectedClassIds.clear();
      classSchedules.clear();

      if (selectedLearningUnit.value != null && selectedLearningUnit.value!.assignedClassIds != null && selectedLearningUnit.value!.assignedClassIds!.isNotEmpty) {
        final classIds = selectedLearningUnit.value!.assignedClassIds!;
        final loadedClasses = await AcademyService.getClassroomByListId(classIds);
        classes.assignAll(loadedClasses);

        // Auto-select all classes by default
        selectedClassIds.addAll(classIds);

        // Initialize class schedules with default timestamps
        final now = Timestamp.now();
        for (var classId in classIds) {
          classSchedules[classId] = {
            'startTime': now,
            'endTime': now,
          };
        }
        classSchedules.refresh();
      }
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
      'startTime': startTime ?? classSchedules[classId]?['startTime'] ?? Timestamp.now(),
      'endTime': endTime ?? classSchedules[classId]?['endTime'] ?? Timestamp.now(),
    };
    classSchedules.refresh();
  }

  Future<void> loadActivity() async {
    if (activity != null) {
      isLoading.value = true;
      try {
        if (activity!.classSchedules != null) {
          classSchedules.value = activity!.classSchedules!.map(
            (key, value) => MapEntry(
              key,
              {
                'startTime': value['startTime'],
                'endTime': value['endTime'],
              },
            ),
          );
          selectedClassIds.addAll(activity!.assignedClassIds ?? []);
        }
        titleController.text = activity!.title;
        overviewController.text = activity!.lessonPlanOverview ?? '';
        objectivesController.text = activity!.lessonPlanObjectives ?? '';
        materialsController.text = activity!.lessonPlanMaterials ?? '';
        assessmentController.text = activity!.lessonPlanAssessment ?? '';
        homeworkController.text = activity!.lessonPlanHomework ?? '';
        // Load procedure steps
        if (activity!.lessonPlanProcedure != null && activity!.lessonPlanProcedure!.isNotEmpty) {
          procedureSteps.assignAll(activity!.lessonPlanProcedure!);
          procedureTitleControllers.assignAll(
            activity!.lessonPlanProcedure!.map((step) => TextEditingController(text: step.title)).toList(),
          );
          procedureDescriptionControllers.assignAll(
            activity!.lessonPlanProcedure!.map((step) => TextEditingController(text: step.description)).toList(),
          );
          procedureDurationControllers.assignAll(
            activity!.lessonPlanProcedure!.map((step) => TextEditingController(text: step.duration ?? '')).toList(),
          );
        } else {
          addProcedureStep();
        }

        if (activity!.moduleId != null) {
          final moduleDoc = await dbRefs.learningModuleRef.doc(activity!.moduleId).get();
          if (moduleDoc.exists) {
            selectedModule.value = Module.fromFirestore(moduleDoc);
            await loadLearningUnits(isUserTriggered: false);
          } else {
            AppSnackbar.warning(context, 'Module not found for this lesson plan. Please select a new module.');
          }
        }
        if (activity!.unitId != null) {
          final unitDoc = await dbRefs.learningUnitRef.doc(activity!.unitId).get();
          if (unitDoc.exists) {
            selectedLearningUnit.value = LearningUnit.fromFirestore(unitDoc);
            await loadClasses();
          } else {
            AppSnackbar.warning(context, 'Learning unit not found for this lesson plan. Please select a new learning unit.');
          }
        }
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
    if (procedureSteps.isEmpty || procedureSteps.any((step) => step.title.isEmpty || step.description.isEmpty)) {
      AppSnackbar.error(context, 'At least one procedure step with a title and description is required.');
      return;
    }
    if (overviewController.text.isEmpty) {
      AppSnackbar.error(context, 'Overview is required.');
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
      final validClassIds = selectedClassIds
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
        type: ActivityType.lessonPlan,
        title: titleController.text,
        order: activity?.order ?? 0,
        lockSettingsByClass: {},
        assignedClassIds: validClassIds,
        classSchedules: classSchedules.isNotEmpty
            ? Map.fromEntries(
                classSchedules.entries.where((entry) => validClassIds.contains(entry.key)).map((entry) => MapEntry(entry.key, {'startTime': entry.value['startTime'], 'endTime': entry.value['endTime']})),
              )
            : null,
        lessonPlanOverview: overviewController.text.isNotEmpty ? overviewController.text : null,
        lessonPlanObjectives: objectivesController.text.isNotEmpty ? objectivesController.text : null,
        lessonPlanMaterials: materialsController.text.isNotEmpty ? materialsController.text : null,
        lessonPlanProcedure: procedureSteps.isNotEmpty ? procedureSteps.toList() : null,
        lessonPlanAssessment: assessmentController.text.isNotEmpty ? assessmentController.text : null,
        lessonPlanHomework: homeworkController.text.isNotEmpty ? homeworkController.text : null,
      );
      await dbRefs.activityRef.doc(activityData.id).set(activityData.toFirebase(), SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('lesson_plan_saved').toSentenceCase());
      Navigator.pop(context, activityData);
    } catch (e) {
      AppSnackbar.error(context, 'Error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    titleController.dispose();
    overviewController.dispose();
    objectivesController.dispose();
    materialsController.dispose();
    assessmentController.dispose();
    homeworkController.dispose();
    for (var controller in procedureTitleControllers) {
      controller.dispose();
    }
    for (var controller in procedureDescriptionControllers) {
      controller.dispose();
    }
    for (var controller in procedureDurationControllers) {
      controller.dispose();
    }
    super.onClose();
  }
}
