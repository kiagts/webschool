import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/whiteboard/whiteboard_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/models/learning_unit.dart';
import 'package:skulhub/models/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class WhiteboardFormController extends GetxController {
  final String studyProgramId;
  final Activity? activity;
  final BuildContext context;
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final formKey = GlobalKey<FormBuilderState>();

  final titleController = TextEditingController();
  final lessonNoteController = TextEditingController();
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

  WhiteboardFormController({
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
        lessonNoteController.text = activity!.lessonNote ?? '';

        if (activity!.moduleId != null) {
          final moduleDoc = await dbRefs.learningModuleRef.doc(activity!.moduleId).get();
          if (moduleDoc.exists) {
            selectedModule.value = Module.fromFirestore(moduleDoc);
            await loadLearningUnits(isUserTriggered: false);
          } else {
            AppSnackbar.warning(context, 'Module not found for this whiteboard. Please select a new module.');
          }
        }
        if (activity!.unitId != null) {
          final unitDoc = await dbRefs.learningUnitRef.doc(activity!.unitId).get();
          if (unitDoc.exists) {
            selectedLearningUnit.value = LearningUnit.fromFirestore(unitDoc);
            await loadClasses();
          } else {
            AppSnackbar.warning(context, 'Learning unit not found for this whiteboard. Please select a new learning unit.');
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
      final activityId = activity?.id ?? dbRefs.activityRef.doc().id;
      final userId = dbRefs.auth.currentUser!.uid;
      final userName = dbRefs.auth.currentUser!.displayName ?? 'Unknown User';

      final activityData = Activity(
        id: activityId,
        userId: studyProgram.value?.userId ?? userId,
        studyProgramId: studyProgramId,
        moduleId: selectedModule.value!.id,
        unitId: selectedLearningUnit.value!.id,
        type: ActivityType.whiteboard,
        title: titleController.text,
        order: activity?.order ?? 0,
        lockSettingsByClass: {},
        assignedClassIds: validClassIds,
        classSchedules: classSchedules.isNotEmpty
            ? Map.fromEntries(
                classSchedules.entries.where((entry) => validClassIds.contains(entry.key)).map((entry) => MapEntry(entry.key, {'startTime': entry.value['startTime'], 'endTime': entry.value['endTime']})),
              )
            : null,
        lessonNote: lessonNoteController.text,
      );

      // Save to Firestore
      await dbRefs.activityRef.doc(activityData.id).set(activityData.toFirebase(), SetOptions(merge: true));

      // Save to Realtime Database only when adding (activity is null)
      if (activity == null) {
        final whiteboard = Whiteboard(
          id: activityData.id, // Use activity ID as whiteboard ID
          title: titleController.text,
          slides: [Slide(drawingJson: null)],
          adminUserId: studyProgram.value?.userId ?? userId,
          adminName: userName,
          currentSlideIndex: 0,
          userDrawingAccess: [
            studyProgram.value?.userId ?? userId,
          ],
          timestamp: Timestamp.now(),
          lastUpdatedBy: LastUpdatedBy(userId: studyProgram.value?.userId ?? userId, name: userName),
          accessedBy: [],
        );

        final databaseRef = FirebaseDatabase.instance.ref().child('presentations').child(activityData.id);
        await databaseRef.set(whiteboard.toMap());
      }

      AppSnackbar.success(context, AppHelper.translate('whiteboard_saved').toSentenceCase());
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
    lessonNoteController.dispose();
    super.onClose();
  }
}
