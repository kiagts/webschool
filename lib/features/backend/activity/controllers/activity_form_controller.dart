// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:flutter/material.dart';
// import 'package:get/Get.dart';
// import 'package:skulhub/models/activity/activity.dart';
// import 'package:skulhub/models/learning_unit.dart';
// import 'package:skulhub/models/module.dart';
// import 'package:skulhub/reference/firebase_reference.dart';
// import 'package:skulhub/utils/helpers/app_helper.dart';
// import 'package:skulhub/utils/ui/app_snackbar.dart';
//
// class ActivityFormController extends GetxController {
//   final String studyProgramId;
//   final String? activityId;
//   final FirestoreReferences firestoreRefs = FirestoreReferences.instance;
//
//   final typeController = ''.obs;
//   final RxString selectedModuleId = ''.obs;
//   final RxString selectedUnitId = ''.obs;
//   final RxString selectedClassId = ''.obs;
//   final TextEditingController titleController = TextEditingController();
//   final TextEditingController orderController = TextEditingController();
//   final RxList<String> contentController = <String>[].obs;
//   final RxMap<String, LockSettings> lockSettingsByClass = <String, LockSettings>{}.obs;
//   final Rx<Timestamp?> quizStartTime = Rx<Timestamp?>(null);
//   final Rx<Timestamp?> quizDueTime = Rx<Timestamp?>(null);
//   final TextEditingController quizDurationController = TextEditingController();
//   final TextEditingController quizQuestionsToShowController = TextEditingController();
//   final RxBool quizIsRandom = false.obs;
//   final RxString quizTimerMode = 'quiz'.obs;
//   final Rx<Timestamp?> taskStartTime = Rx<Timestamp?>(null);
//   final Rx<Timestamp?> taskDueTime = Rx<Timestamp?>(null);
//   final RxBool taskIsGroupTask = false.obs;
//   final TextEditingController taskSubmissionTypeController = TextEditingController();
//   final TextEditingController taskMaxFileSizeController = TextEditingController();
//   final RxList<String> taskAllowedFileTypes = <String>[].obs;
//   final RxBool isLoading = false.obs;
//   final RxBool firstLoading = true.obs;
//   final RxList<Map<String, dynamic>> classes = <Map<String, dynamic>>[].obs;
//   final RxList<Map<String, dynamic>> modules = <Map<String, dynamic>>[].obs;
//   final RxList<Map<String, dynamic>> units = <Map<String, dynamic>>[].obs;
//
//   ActivityFormController({required this.studyProgramId, this.activityId});
//
//   @override
//   void onInit() {
//     super.onInit();
//     // Load data concurrently and handle activity data after dependencies
//     Future.wait([
//       loadClasses(),
//       loadModules(),
//     ]).then((_) async {
//       if (activityId != null) {
//         await loadActivityData();
//       } else {
//         await loadUnits(); // Load units for new activity
//       }
//
//       firstLoading.value = false;
//     });
//   }
//
//   Future<void> loadClasses() async {
//     try {
//       isLoading.value = true;
//       final snapshot = await firestoreRefs.classroomRef.get();
//       classes.assignAll(
//         snapshot.docs.map((doc) {
//           final data = doc.data() as Map<String, dynamic>? ?? {};
//           return {
//             'id': doc.id,
//             'name': data['name'] as String? ?? 'Unknown Class',
//           };
//         }).toList(),
//       );
//     } catch (e) {
//       print('Error loading classes: $e');
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//   Future<void> loadModules() async {
//     try {
//       isLoading.value = true;
//       final snapshot = await firestoreRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
//       modules.assignAll(
//         snapshot.docs.map((doc) {
//           final module = Module.fromFirestore(doc);
//           return {
//             'id': module.id,
//             'title': module.title,
//           };
//         }).toList(),
//       );
//     } catch (e) {
//       print('Error loading modules: $e');
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//   Future<void> loadUnits() async {
//     try {
//       isLoading.value = true;
//       final query = selectedModuleId.value.isEmpty ? firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId) : firestoreRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).where('moduleId', isEqualTo: selectedModuleId.value);
//       final snapshot = await query.get();
//       units.assignAll(
//         snapshot.docs.map((doc) {
//           final unit = LearningUnit.fromFirestore(doc);
//           return {
//             'id': unit.id,
//             'title': unit.title,
//             'moduleId': unit.moduleId,
//           };
//         }).toList(),
//       );
//       // Reset selectedUnitId if it doesn't exist in the loaded units
//       if (selectedUnitId.value.isNotEmpty && !units.any((unit) => unit['id'] == selectedUnitId.value)) {
//         // Add dummy unit if not found to preserve the original value
//         units.add({
//           'id': selectedUnitId.value,
//           'title': 'Unknown Unit (ID: ${selectedUnitId.value})',
//           'moduleId': selectedModuleId.value,
//         });
//       }
//     } catch (e) {
//       print('Error loading units: $e');
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//   Future<void> loadActivityData() async {
//     if (activityId == null) return;
//     try {
//       isLoading.value = true;
//       final doc = await firestoreRefs.activityRef.doc(activityId).get();
//       if (doc.exists) {
//         final activity = Activity.fromFirebase(doc);
//         typeController.value = activity.type;
//         selectedModuleId.value = activity.moduleId ?? '';
//         selectedUnitId.value = activity.unitId ?? '';
//         selectedClassId.value = activity.assignedClassId ?? '';
//         titleController.text = activity.title;
//         orderController.text = activity.order.toString();
//         contentController.assignAll(activity.content.map((map) => map['text'] as String? ?? '').toList());
//         lockSettingsByClass.assignAll(activity.lockSettingsByClass);
//         if (activity.type.contains('quiz')) {
//           final quizSettings = activity.quizSettings;
//           quizStartTime.value = quizSettings?.startTime;
//           quizDueTime.value = quizSettings?.dueTime;
//           quizDurationController.text = quizSettings?.duration?.toString() ?? '';
//           quizQuestionsToShowController.text = quizSettings?.questionsToShow?.toString() ?? '';
//           quizIsRandom.value = quizSettings?.isRandom ?? false;
//           quizTimerMode.value = quizSettings?.timerMode ?? 'quiz';
//         }
//         if (activity.type.contains('task')) {
//           final taskSettings = activity.taskSettings;
//           taskStartTime.value = taskSettings?.startTime;
//           taskDueTime.value = taskSettings?.dueTime;
//           taskIsGroupTask.value = taskSettings?.isGroupTask ?? false;
//           taskSubmissionTypeController.text = taskSettings?.submissionType ?? '';
//           //taskMaxFileSizeController.text = taskSettings?.maxFileSize?.toString() ?? '';
//           taskAllowedFileTypes.assignAll(taskSettings?.allowedFileTypes ?? []);
//         }
//         // Ensure selected IDs are preserved by adding dummy if not found
//         if (selectedModuleId.value.isNotEmpty && !modules.any((module) => module['id'] == selectedModuleId.value)) {
//           modules.add({
//             'id': selectedModuleId.value,
//             'title': 'Unknown Module (ID: ${selectedModuleId.value})',
//           });
//         }
//         if (selectedClassId.value.isNotEmpty && !classes.any((c) => c['id'] == selectedClassId.value)) {
//           classes.add({
//             'id': selectedClassId.value,
//             'name': 'Unknown Class (ID: ${selectedClassId.value})',
//           });
//         }
//         // Load units after setting moduleId
//         await loadUnits();
//       }
//     } catch (e) {
//       print('Error loading activity data: $e');
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//   Future<void> saveData(BuildContext context) async {
//     if (titleController.text.isEmpty || typeController.value.isEmpty || orderController.text.isEmpty) {
//       AppSnackbar.error(context, AppHelper.translate('required_fields_missing'));
//       return;
//     }
//     isLoading.value = true;
//     try {
//       final settings = <String, dynamic>{};
//       if (typeController.value.contains('quiz')) {
//         settings.addAll({
//           'startTime': quizStartTime.value,
//           'dueTime': quizDueTime.value,
//           'duration': quizDurationController.text.isEmpty ? null : int.parse(quizDurationController.text),
//           'questionsToShow': quizQuestionsToShowController.text.isEmpty ? null : int.parse(quizQuestionsToShowController.text),
//           'isRandom': quizIsRandom.value,
//           'timerMode': quizTimerMode.value,
//         });
//       }
//       if (typeController.value.contains('task')) {
//         settings.addAll({
//           'startTime': taskStartTime.value,
//           'dueTime': taskDueTime.value,
//           'isGroupTask': taskIsGroupTask.value,
//           'submissionType': taskSubmissionTypeController.text.isEmpty ? null : taskSubmissionTypeController.text,
//           'maxFileSize': taskMaxFileSizeController.text.isEmpty ? null : int.parse(taskMaxFileSizeController.text),
//           'allowedFileTypes': taskAllowedFileTypes,
//         });
//       }
//       final contentList = contentController.map((str) => <String, dynamic>{'text': str}).toList();
//       final activity = Activity(
//         id: activityId ?? firestoreRefs.activityRef.doc().id,
//         userId: firestoreRefs.auth.currentUser?.uid ?? '',
//         studyProgramId: studyProgramId,
//         moduleId: selectedModuleId.value.isEmpty ? null : selectedModuleId.value,
//         unitId: selectedUnitId.value.isEmpty ? null : selectedUnitId.value,
//         type: typeController.value,
//         title: titleController.text,
//         content: contentList,
//         order: int.parse(orderController.text),
//         lockSettingsByClass: lockSettingsByClass,
//         settings: settings,
//         assignedClassId: selectedClassId.value.isEmpty ? null : selectedClassId.value,
//       );
//       await firestoreRefs.activityRef.doc(activity.id).set(activity.toFirebase());
//       AppSnackbar.success(context, AppHelper.translate('saved_successfully'));
//     } catch (e) {
//       AppSnackbar.error(context, 'Failed to save: $e');
//     } finally {
//       isLoading.value = false;
//     }
//   }
//
//   void addContent() {
//     contentController.add('');
//   }
//
//   void removeContent(int index) {
//     if (index >= 0 && index < contentController.length) {
//       contentController.removeAt(index);
//     }
//   }
//
//   void resetForm() {
//     typeController.value = '';
//     selectedModuleId.value = '';
//     selectedUnitId.value = '';
//     selectedClassId.value = '';
//     titleController.clear();
//     orderController.clear();
//     contentController.clear();
//     lockSettingsByClass.clear();
//     quizStartTime.value = null;
//     quizDueTime.value = null;
//     quizDurationController.clear();
//     quizQuestionsToShowController.clear();
//     quizIsRandom.value = false;
//     quizTimerMode.value = 'quiz';
//     taskStartTime.value = null;
//     taskDueTime.value = null;
//     taskIsGroupTask.value = false;
//     taskSubmissionTypeController.clear();
//     taskMaxFileSizeController.clear();
//     taskAllowedFileTypes.clear();
//   }
//
//   @override
//   void onClose() {
//     titleController.dispose();
//     orderController.dispose();
//     quizDurationController.dispose();
//     quizQuestionsToShowController.dispose();
//     taskSubmissionTypeController.dispose();
//     taskMaxFileSizeController.dispose();
//     super.onClose();
//   }
// }
