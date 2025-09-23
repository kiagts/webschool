import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/learning_unit.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:file_picker/file_picker.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class LearningUnitFormController extends GetxController {
  final String studyProgramId;
  final String? learningUnitId;
  final FirestoreReferences firestoreRefs = FirestoreReferences.instance;

  final RxString selectedModuleId = ''.obs;
  final TextEditingController titleController = TextEditingController();
  final TextEditingController lessonPlanUrlController = TextEditingController();
  final TextEditingController lessonPlanContentController = TextEditingController();
  final TextEditingController orderController = TextEditingController();
  final RxList<String> selectedClassIds = <String>[].obs;
  final Rx<PlatformFile?> lessonPlanFile = Rx<PlatformFile?>(null);
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxList<Map<String, dynamic>> classes = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> modules = <Map<String, dynamic>>[].obs;

  LearningUnitFormController({required this.studyProgramId, this.learningUnitId});

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  initData() async {
    await loadClasses();
    await loadModules();
    if (learningUnitId != null) {
      await loadLearningUnitData();
    }

    firstLoading.value = false;
  }

  Future<void> loadClasses() async {
    try {
      isLoading.value = true;
      final snapshot = await firestoreRefs.classroomRef.get();
      classes.assignAll(
        snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          return {
            'id': doc.id,
            'name': data['name'] as String? ?? 'Unknown Class',
          };
        }).toList(),
      );
    } catch (e) {
      print('Error loading classes: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadModules() async {
    try {
      isLoading.value = true;
      final snapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      modules.assignAll(
        snapshot.docs.map((doc) {
          final module = Module.fromFirestore(doc);
          return {
            'id': module.id,
            'title': module.title,
          };
        }).toList(),
      );
    } catch (e) {
      print('Error loading modules: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadLearningUnitData() async {
    if (learningUnitId == null) return;
    try {
      isLoading.value = true;
      final doc = await firestoreRefs.learningUnitRef.doc(learningUnitId).get();
      if (doc.exists) {
        final unit = LearningUnit.fromFirestore(doc);
        selectedModuleId.value = unit.moduleId ?? '';
        titleController.text = unit.title;
        lessonPlanUrlController.text = unit.lessonPlanUrl ?? '';
        lessonPlanContentController.text = unit.lessonPlanContent ?? '';
        orderController.text = unit.order.toString();
        selectedClassIds.assignAll(unit.assignedClassIds ?? []);
      }
    } catch (e) {
      print('Error loading learning unit data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> saveData(BuildContext context) async {
    if (titleController.text.isEmpty || orderController.text.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('required_fields_missing'));
      return;
    }
    isLoading.value = true;
    try {
      final lessonPlanUrl = await uploadLessonPlan(lessonPlanFile.value, lessonPlanUrlController.text);
      final learningUnit = LearningUnit(
        id: learningUnitId ?? firestoreRefs.learningUnitRef.doc().id,
        userId: firestoreRefs.auth.currentUser?.uid ?? '',
        studyProgramId: studyProgramId,
        moduleId: selectedModuleId.value.isEmpty ? null : selectedModuleId.value,
        title: titleController.text,
        lessonPlanUrl: lessonPlanUrl,
        lessonPlanContent: lessonPlanContentController.text.isEmpty ? null : lessonPlanContentController.text,
        order: int.parse(orderController.text),
        assignedClassIds: selectedClassIds,
      );
      await firestoreRefs.learningUnitRef.doc(learningUnit.id).set(learningUnit.toFirestore());
      AppSnackbar.success(context, AppHelper.translate('saved_successfully'));
    } catch (e) {
      AppSnackbar.error(context, 'Failed to save: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<String?> uploadLessonPlan(PlatformFile? file, String url) async {
    if (file == null) return url.isNotEmpty ? url : null;
    final path = 'lesson_plans/$studyProgramId/${DateTime.now().millisecondsSinceEpoch}_${file.name}';
    final taskSnapshot = await StorageService.uploadDocumentFile(path: path, file: file);
    if (taskSnapshot == null) {
      print('Error uploading lesson plan');
      return null;
    }
    return await taskSnapshot.ref.getDownloadURL();
  }

  void resetForm() {
    selectedModuleId.value = '';
    titleController.clear();
    lessonPlanUrlController.clear();
    lessonPlanContentController.clear();
    orderController.clear();
    selectedClassIds.clear();
    lessonPlanFile.value = null;
  }

  @override
  void onClose() {
    // titleController.dispose();
    // lessonPlanUrlController.dispose();
    // lessonPlanContentController.dispose();
    // orderController.dispose();
    super.onClose();
  }
}
