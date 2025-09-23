import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/module.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:file_picker/file_picker.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ModuleFormController extends GetxController {
  final String studyProgramId;
  final String? moduleId;
  final FirestoreReferences firestoreRefs = FirestoreReferences.instance;

  final GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  final TextEditingController titleController = TextEditingController();
  final TextEditingController lessonPlanUrlController = TextEditingController();
  final TextEditingController lessonPlanContentController = TextEditingController();
  final TextEditingController orderController = TextEditingController();
  final RxList<String> selectedClassIds = <String>[].obs;
  final Rx<PlatformFile?> lessonPlanFile = Rx<PlatformFile?>(null);
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxList<Map<String, dynamic>> classes = <Map<String, dynamic>>[].obs;

  ModuleFormController({required this.studyProgramId, this.moduleId});

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  initData() async {
    await loadClasses();
    if (moduleId != null) {
      await loadModuleData();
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

  Future<void> loadModuleData() async {
    if (moduleId == null) return;
    try {
      isLoading.value = true;
      final doc = await firestoreRefs.learningModuleRef.doc(moduleId).get();
      if (doc.exists) {
        final module = Module.fromFirestore(doc);
        titleController.text = module.title;
        lessonPlanUrlController.text = module.lessonPlanUrl ?? '';
        lessonPlanContentController.text = module.lessonPlanContent ?? '';
        orderController.text = module.order.toString();
        selectedClassIds.assignAll(module.assignedClassIds);
      }
    } catch (e) {
      print('Error loading module data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> saveData(BuildContext context) async {
    if (!formKey.currentState!.saveAndValidate()) {
      AppSnackbar.error(context, AppHelper.translate('required_fields_missing'));
      return;
    }
    isLoading.value = true;
    try {
      final lessonPlanUrl = await uploadLessonPlan(lessonPlanFile.value, lessonPlanUrlController.text);
      final module = Module(
        id: moduleId ?? firestoreRefs.learningModuleRef.doc().id,
        userId: firestoreRefs.auth.currentUser?.uid ?? '',
        studyProgramId: studyProgramId,
        title: titleController.text,
        lessonPlanUrl: lessonPlanUrl,
        lessonPlanContent: lessonPlanContentController.text.isEmpty ? null : lessonPlanContentController.text,
        order: int.parse(orderController.text),
        assignedClassIds: selectedClassIds,
      );
      await firestoreRefs.learningModuleRef.doc(module.id).set(module.toFirestore());
      AppRoutes.goBack(context: context);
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
    titleController.clear();
    lessonPlanUrlController.clear();
    lessonPlanContentController.clear();
    orderController.clear();
    selectedClassIds.clear();
    lessonPlanFile.value = null;
    formKey.currentState?.reset();
  }

  @override
  void onClose() {
    titleController.dispose();
    lessonPlanUrlController.dispose();
    lessonPlanContentController.dispose();
    orderController.dispose();
    super.onClose();
  }
}
