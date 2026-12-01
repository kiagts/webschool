import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:file_picker/file_picker.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class LearningUnitFormController extends GetxController {
  final String studyProgramId;
  final String? learningUnitId;
  final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();

  final Rxn<Module> selectedModule = Rxn<Module>();
  final TextEditingController titleController = TextEditingController();
  final TextEditingController briefDescriptionController = TextEditingController();
  final TextEditingController lessonPlanUrlController = TextEditingController();
  final TextEditingController lessonPlanContentController = TextEditingController();
  final TextEditingController orderController = TextEditingController();
  final RxList<String> selectedClassIds = <String>[].obs;
  final Rx<PlatformFile?> lessonPlanFile = Rx<PlatformFile?>(null);
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxList<ClassroomModel> classes = RxList<ClassroomModel>([]);
  final RxList<Module> modules = RxList<Module>([]);
  final studyProgram = Rxn<StudyProgram>();

  LearningUnitFormController({required this.studyProgramId, this.learningUnitId});

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  Future<void> initData() async {
    await loadModules();
    if (learningUnitId != null) {
      await loadLearningUnitData();
    } else if (modules.isNotEmpty) {
      selectedModule.value = modules.first;
      await loadClasses();
    }
    firstLoading.value = false;
  }

  Future<void> loadModules() async {
    try {
      studyProgram.value = await FirebaseService.getItemById<StudyProgram>(
        collectionRef: Get.find<FirestoreReferences>().studyProgramRef,
        id: studyProgramId,
        fromFirestore: (doc) => StudyProgram.fromFirestore(doc),
      );

      final snapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      modules.assignAll(
        snapshot.docs.map((doc) => Module.fromFirestore(doc)).toList(),
      );
    } catch (e) {
      debugPrint('Error loading modules: $e');
    }
  }

  Future<void> loadClasses() async {
    try {
      isLoading.value = true;
      classes.clear();

      final assignedClassIds = selectedModule.value!.assignedClassIds;
      if (assignedClassIds.isNotEmpty) {
        final classroomList = await AcademyService.getClassroomByListId(assignedClassIds);
        classes.assignAll(classroomList);
      }
    } catch (e) {
      debugPrint('Error loading classes: $e');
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
        selectedModule.value = modules.firstWhereOrNull((module) => module.id == unit.moduleId);
        titleController.text = unit.title;
        briefDescriptionController.text = unit.briefDescription ?? '';
        lessonPlanUrlController.text = unit.lessonPlanUrl ?? '';
        lessonPlanContentController.text = unit.lessonPlanContent ?? '';
        orderController.text = unit.order.toString();
        selectedClassIds.assignAll(unit.assignedClassIds ?? []);
        await loadClasses();
      }
    } catch (e) {
      debugPrint('Error loading learning unit data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> saveData(BuildContext context) async {
    if (titleController.text.isEmpty || orderController.text.isEmpty || selectedModule.value == null || briefDescriptionController.text.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('required_fields_missing'));
      return;
    }
    isLoading.value = true;
    try {
      final lessonPlanUrl = await uploadLessonPlan(lessonPlanFile.value, lessonPlanUrlController.text);
      final learningUnit = LearningUnit(
        id: learningUnitId ?? firestoreRefs.learningUnitRef.doc().id,
        userId: studyProgram.value?.userId ?? '',
        studyProgramId: studyProgramId,
        moduleId: selectedModule.value!.id,
        title: titleController.text,
        briefDescription: briefDescriptionController.text.isEmpty ? null : briefDescriptionController.text,
        lessonPlanUrl: lessonPlanUrl,
        lessonPlanContent: lessonPlanContentController.text.isEmpty ? null : lessonPlanContentController.text,
        order: int.parse(orderController.text),
        assignedClassIds: selectedClassIds.where((e) => (selectedModule.value?.assignedClassIds ?? []).contains(e) && (studyProgram.value?.assignedClassIds ?? []).contains(e)).toList(),
      );
      await firestoreRefs.learningUnitRef.doc(learningUnit.id).set(learningUnit.toFirestore());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          AppRoutes.goBack(context: context);
          AppSnackbar.success(context, AppHelper.translate('saved_successfully'));
        }
      });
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
    selectedModule.value = null;
    titleController.clear();
    briefDescriptionController.clear();
    lessonPlanUrlController.clear();
    lessonPlanContentController.clear();
    orderController.clear();
    selectedClassIds.clear();
    lessonPlanFile.value = null;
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
