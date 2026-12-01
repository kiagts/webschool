import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:file_picker/file_picker.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ModuleFormController extends GetxController {
  final String studyProgramId;
  final String? moduleId;
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();

  final GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  final TextEditingController titleController = TextEditingController();
  final TextEditingController briefDescriptionController = TextEditingController();
  final TextEditingController lessonPlanUrlController = TextEditingController();
  final TextEditingController lessonPlanContentController = TextEditingController();
  final TextEditingController orderController = TextEditingController();
  final RxList<String> selectedClassIds = <String>[].obs;
  final Rx<PlatformFile?> lessonPlanFile = Rx<PlatformFile?>(null);
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final classes = RxList<ClassroomModel>([]);
  final studyProgram = Rxn<StudyProgram>();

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
    } else {
      selectedClassIds.assignAll(classes.map((e) => e.id ?? 'xxx').toList());
    }

    firstLoading.value = false;
  }

  Future<void> loadClasses() async {
    try {
      isLoading.value = true;

      studyProgram.value = await FirebaseService.getItemById<StudyProgram>(
        collectionRef: Get.find<FirestoreReferences>().studyProgramRef,
        id: studyProgramId,
        fromFirestore: (doc) => StudyProgram.fromFirestore(doc),
      );

      if (studyProgram.value == null) {
        isLoading.value = false;
        return;
      }

      classes.assignAll(await AcademyService.getClassroomByListId(studyProgram.value!.assignedClassIds));
    } catch (e) {
      debugPrint('Error loading classes: $e');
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
        briefDescriptionController.text = module.briefDescription ?? '';
        lessonPlanUrlController.text = module.lessonPlanUrl ?? '';
        lessonPlanContentController.text = module.lessonPlanContent ?? '';
        orderController.text = module.order.toString();
        selectedClassIds.assignAll(module.assignedClassIds);
      }
    } catch (e) {
      debugPrint('Error loading module data: $e');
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
        userId: studyProgram.value?.userId ?? '',
        studyProgramId: studyProgramId,
        title: titleController.text,
        briefDescription: briefDescriptionController.text.isEmpty ? null : briefDescriptionController.text,
        lessonPlanUrl: lessonPlanUrl,
        lessonPlanContent: lessonPlanContentController.text.isEmpty ? null : lessonPlanContentController.text,
        order: int.parse(orderController.text),
        assignedClassIds: selectedClassIds.where((e) => ((studyProgram.value?.assignedClassIds ?? [])).contains(e)).toList(),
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
      debugPrint('Error uploading lesson plan');
      return null;
    }
    return await taskSnapshot.ref.getDownloadURL();
  }

  void resetForm() {
    titleController.clear();
    briefDescriptionController.clear();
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
    briefDescriptionController.dispose();
    lessonPlanUrlController.dispose();
    lessonPlanContentController.dispose();
    orderController.dispose();
    super.onClose();
  }
}
