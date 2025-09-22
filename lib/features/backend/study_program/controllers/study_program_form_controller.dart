import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/models/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:file_picker/file_picker.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';

class StudyProgramFormController extends GetxController {
  final FirestoreReferences firestoreRefs = FirestoreReferences.instance;
  final String? spId;
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();

  // Form fields
  final TextEditingController titleController = TextEditingController();
  final TextEditingController academicYearController = TextEditingController();
  final TextEditingController syllabusUrlController = TextEditingController();
  final Rx<PlatformFile?> syllabusFile = Rx<PlatformFile?>(null);
  final RxList<String> objectives = <String>[].obs;
  final RxList<String> selectedClassIds = <String>[].obs;
  final RxString selectedSubjectId = ''.obs;
  final RxString imageUrl = ''.obs;
  final Rxn<XFile> imageFile = Rxn<XFile>();

  // Stored StudyProgram data for edits
  Timestamp? existingCreatedAt;

  // Data lists
  final RxList<Map<String, dynamic>> classes = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> subjects = <Map<String, dynamic>>[].obs;

  StudyProgramFormController({this.spId});

  @override
  void onInit() {
    super.onInit();
    firestoreRefs.init().then((_) {
      loadClasses();
      loadSubjects();
      if (spId != null) {
        loadStudyProgram();
      } else {
        firstLoading.value = false;
      }
    });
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

  Future<void> loadSubjects() async {
    try {
      isLoading.value = true;
      final snapshot = await firestoreRefs.subjectRef.get();
      subjects.assignAll(
        snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final subjectName = data['name'] as String? ?? data['title'] as String? ?? 'Unknown Subject';
          print('Subject doc ${doc.id}: $data');
          return {
            'id': doc.id,
            'title': subjectName,
          };
        }).toList(),
      );
    } catch (e) {
      print('Error loading subjects: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadStudyProgram() async {
    if (spId == null) return;
    try {
      isLoading.value = true;
      final doc = await firestoreRefs.studyProgramRef.doc(spId).get();
      if (doc.exists) {
        final studyProgram = StudyProgram.fromFirestore(doc);
        titleController.text = studyProgram.name;
        academicYearController.text = studyProgram.academicYear;
        syllabusUrlController.text = studyProgram.syllabusUrl ?? '';
        imageUrl.value = studyProgram.image ?? '';
        objectives.assignAll(studyProgram.objectives);
        selectedClassIds.assignAll(studyProgram.assignedClassIds);
        selectedSubjectId.value = studyProgram.subjectId;
        existingCreatedAt = studyProgram.createdAt;
      } else {
        print('Study program not found');
      }
    } catch (e) {
      print('Error loading study program: $e');
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  Future<String?> uploadSyllabus() async {
    if (syllabusFile.value == null) return syllabusUrlController.text.isNotEmpty ? syllabusUrlController.text : null;
    final path = 'syllabus/${spId ?? firestoreRefs.studyProgramRef.doc().id}/${DateTime.now().millisecondsSinceEpoch}_${syllabusFile.value!.name}';
    final taskSnapshot = await StorageService.uploadDocumentFile(path: path, file: syllabusFile.value!);
    if (taskSnapshot == null) {
      print('Error uploading syllabus');
      return null;
    }
    return await taskSnapshot.ref.getDownloadURL();
  }

  Future<String?> uploadImage() async {
    if (imageFile.value == null) return imageUrl.value.isNotEmpty ? imageUrl.value : null;
    final fileName = DateTime.now().millisecondsSinceEpoch.toString();
    final extension = '.jpg';
    final path = 'study_program/${spId ?? firestoreRefs.studyProgramRef.doc().id}/$fileName$extension';
    final taskSnapshot = await StorageService.uploadFile(file: imageFile.value!, path: path, contentType: 'image/jpeg');
    if (taskSnapshot == null) {
      print('Error uploading image');
      return null;
    }
    return await taskSnapshot.ref.getDownloadURL();
  }

  Future<void> saveData(BuildContext context) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }
    if (selectedSubjectId.value.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('subject_required'));
      return;
    }
    isLoading.value = true;
    try {
      final syllabusUrl = await uploadSyllabus();
      final imageUrl = await uploadImage();
      final now = Timestamp.now();
      final studyProgram = StudyProgram(
        id: spId ?? firestoreRefs.studyProgramRef.doc().id,
        userId: firestoreRefs.auth.currentUser?.uid ?? '',
        subjectId: selectedSubjectId.value,
        name: titleController.text,
        academicYear: academicYearController.text,
        syllabusUrl: syllabusUrl,
        image: imageUrl,
        objectives: objectives,
        assignedClassIds: selectedClassIds,
        createdAt: spId == null ? now : existingCreatedAt ?? now,
        updatedAt: now,
      );
      await firestoreRefs.studyProgramRef.doc(studyProgram.id).set(studyProgram.toFirestore());
      context.pop();
      AppSnackbar.success(context, AppHelper.translate(spId == null ? 'study_program_added' : 'study_program_updated'));
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate('Failed to save study program: $e'));
    } finally {
      isLoading.value = false;
    }
  }

  void addObjective() {
    objectives.add('');
  }

  void removeObjective(int index) {
    if (index >= 0 && index < objectives.length) {
      objectives.removeAt(index);
    }
  }

  void resetForm() {
    titleController.clear();
    academicYearController.clear();
    syllabusUrlController.clear();
    syllabusFile.value = null;
    imageUrl.value = '';
    imageFile.value = null;
    objectives.clear();
    selectedClassIds.clear();
    selectedSubjectId.value = '';
    existingCreatedAt = null;
  }

  // @override
  // void onClose() {
  //   titleController.dispose();
  //   academicYearController.dispose();
  //   syllabusUrlController.dispose();
  //   super.onClose();
  // }
}
