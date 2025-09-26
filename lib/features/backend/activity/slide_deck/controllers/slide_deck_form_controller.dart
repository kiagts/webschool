import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/slide_deck_item.dart';
import 'package:skulhub/models/activity/slide_deck_theme.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/models/learning_unit.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class SlideDeckFormController extends GetxController {
  final String studyProgramId;
  final Activity? activity;
  final BuildContext context;
  final FirestoreReferences dbRefs = FirestoreReferences.instance;
  final formKey = GlobalKey<FormBuilderState>();

  final titleController = TextEditingController();
  final topicController = TextEditingController();
  final instructionsController = TextEditingController();
  final slideCountRange = RxString('Below 10');
  final outputLanguage = RxString('en');
  final selectedTheme = RxnString();
  final themes = RxList<SlideDeckTheme>();
  final slides = RxList<SlideItem>();
  final slideTitleControllers = RxList<TextEditingController>();
  final slideDescriptionControllers = RxList<TextEditingController>();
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
  final isThemesLoading = RxBool(false);

  final List<String> slideCountRanges = ['Below 10', '10 to 15', '16 to 20'];
  final List<Map<String, String>> languages = [
    {'code': 'id', 'name': 'Indonesia'},
    {'code': 'en', 'name': 'English'},
    {'code': 'ar', 'name': 'Arabic'},
  ];

  SlideDeckFormController({
    required this.studyProgramId,
    this.activity,
    required this.context,
  });

  @override
  void onInit() {
    super.onInit();
    if (activity == null) {
      addSlide();
    }
    loadInitialData();
  }

  Future<void> loadInitialData() async {
    firstLoading.value = true;
    try {
      await dbRefs.waitForInitialization();
      await Future.wait([
        loadModules(),
        loadThemes(),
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

  Future<void> loadThemes() async {
    isThemesLoading.value = true;
    try {
      final querySnapshot = await dbRefs.slideDeckRef.get();
      themes.value = querySnapshot.docs.map((doc) => SlideDeckTheme.fromFirestore(doc)).toList();
      if (themes.isNotEmpty) {
        selectedTheme.value = themes.first.id;
      }
    } catch (e) {
      AppSnackbar.error(context, 'Error loading themes: $e');
    } finally {
      isThemesLoading.value = false;
    }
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
        topicController.text = activity!.slideDeckTopic ?? '';
        instructionsController.text = activity!.slideDeckInstructions ?? '';
        slideCountRange.value = activity!.slideCountRange ?? 'Below 10';
        outputLanguage.value = activity!.aiLanguage ?? 'en';
        selectedTheme.value = activity!.slideDeckTheme ?? (themes.isNotEmpty ? themes.first.id : '');
        if (activity!.aiSlides != null && activity!.aiSlides!.isNotEmpty) {
          slides.assignAll(activity!.aiSlides!);
          slideTitleControllers.assignAll(
            activity!.aiSlides!.map((slide) => TextEditingController(text: slide.title)).toList(),
          );
          slideDescriptionControllers.assignAll(
            activity!.aiSlides!.map((slide) => TextEditingController(text: slide.description ?? '')).toList(),
          );
        } else {
          addSlide();
        }

        if (activity!.moduleId != null) {
          final moduleDoc = await dbRefs.learningModuleRef.doc(activity!.moduleId).get();
          if (moduleDoc.exists) {
            selectedModule.value = Module.fromFirestore(moduleDoc);
            await loadLearningUnits(isUserTriggered: false);
          } else {
            AppSnackbar.warning(context, 'Module not found for this slide deck. Please select a new module.');
          }
        }
        if (activity!.unitId != null) {
          final unitDoc = await dbRefs.learningUnitRef.doc(activity!.unitId).get();
          if (unitDoc.exists) {
            selectedLearningUnit.value = LearningUnit.fromFirestore(unitDoc);
            await loadClasses();
          } else {
            AppSnackbar.warning(context, 'Learning unit not found for this slide deck. Please select a new learning unit.');
          }
        }
      } catch (e) {
        AppSnackbar.error(context, 'Error loading activity: $e');
      } finally {
        isLoading.value = false;
      }
    }
  }

  void addSlide() {
    final slide = SlideItem(title: '');
    slides.add(slide);
    slideTitleControllers.add(TextEditingController());
    slideDescriptionControllers.add(TextEditingController());
    slides.refresh();
    slideTitleControllers.refresh();
    slideDescriptionControllers.refresh();
  }

  void removeSlide(int index) {
    if (slides.length > 1) {
      slides.removeAt(index);
      slideTitleControllers[index].dispose();
      slideDescriptionControllers[index].dispose();
      slideTitleControllers.removeAt(index);
      slideDescriptionControllers.removeAt(index);
      slides.refresh();
      slideTitleControllers.refresh();
      slideDescriptionControllers.refresh();
    } else {
      AppSnackbar.warning(context, 'At least one slide is required.');
    }
  }

  void updateSlide(int index, {String? title, String? description}) {
    slides[index] = slides[index].copyWith(
      title: title ?? slides[index].title,
      description: description ?? slides[index].description,
    );
    slides.refresh();
  }

  void setClassSchedule(String classId, {Timestamp? startTime, Timestamp? endTime}) {
    classSchedules[classId] = {
      'startTime': startTime ?? classSchedules[classId]?['startTime'] ?? Timestamp.now(),
      'endTime': endTime ?? classSchedules[classId]?['endTime'] ?? Timestamp.now(),
    };
    classSchedules.refresh();
  }

  void setSlideCountRange(String? value) {
    if (value != null) {
      slideCountRange.value = value;
    }
  }

  void setOutputLanguage(String? value) {
    if (value != null) {
      outputLanguage.value = value;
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
    if (slides.isEmpty || slides.any((slide) => slide.title.isEmpty)) {
      AppSnackbar.error(context, 'At least one slide with a title is required.');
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
      await dbRefs.waitForInitialization();
      final activityData = Activity(
        id: activity?.id ?? dbRefs.activityRef.doc().id,
        userId: dbRefs.auth.currentUser!.uid,
        studyProgramId: studyProgramId,
        moduleId: selectedModule.value!.id,
        unitId: selectedLearningUnit.value!.id,
        type: ActivityType.slideDeck,
        title: titleController.text,
        order: 0,
        lockSettingsByClass: {},
        assignedClassIds: selectedClassIds.toList(),
        classSchedules: classSchedules.isNotEmpty
            ? classSchedules.map(
                (key, value) => MapEntry(key, {
                  'startTime': value['startTime'],
                  'endTime': value['endTime'],
                }),
              )
            : null,
        aiSlides: slides.isNotEmpty ? slides.toList() : null,
        aiLanguage: outputLanguage.value,
        slideDeckTopic: topicController.text.isNotEmpty ? topicController.text : null,
        slideDeckInstructions: instructionsController.text.isNotEmpty ? instructionsController.text : null,
        slideCountRange: slideCountRange.value,
        slideDeckTheme: selectedTheme.value,
      );
      await dbRefs.activityRef.doc(activityData.id).set(activityData.toFirebase(), SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('slide_deck_saved').toSentenceCase());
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
    topicController.dispose();
    instructionsController.dispose();
    for (var controller in slideTitleControllers) {
      controller.dispose();
    }
    for (var controller in slideDescriptionControllers) {
      controller.dispose();
    }
    super.onClose();
  }
}
