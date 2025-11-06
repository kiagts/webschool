import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ClassroomFormController extends GetxController {
  final ClassroomModel? classroomData;
  ClassroomFormController({this.classroomData});
  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController nameController = TextEditingController();
  TextEditingController codeController = TextEditingController();

  final imageUrl = Rx<String>('');
  final fileImage = Rxn<XFile>();
  final runningYears = RxList<String>([]);
  final selectedRunningYear = Rx<String?>(null);
  final selectedFaculty = Rx<FacultyModel?>(null);
  final selectedDepartment = Rx<DepartmentModel?>(null);
  final selectedTrackMajor = Rx<TrackMajorModel?>(null);
  final selectedSection = Rx<SectionModel?>(null);
  final selectedStudyYear = Rx<StudyYearModel?>(null);
  final isLoading = RxBool(false);

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    initData();
  }

  Future<void> initData() async {
    if (classroomData != null) {
      nameController.text = classroomData!.name ?? '';
      codeController.text = classroomData!.code ?? '';
      imageUrl.value = classroomData!.image ?? '';
      selectedRunningYear.value = classroomData!.runningYear;
      if (institutionController.schoolSetting.value?.type == 'university') {
        if (classroomData!.facultyId != null && classroomData!.facultyId != '') {
          selectedFaculty.value = await fetchFacultyById(classroomData!.facultyId!);
        }
        if (classroomData!.departmentId != null && classroomData!.departmentId != '') {
          selectedDepartment.value = await fetchDepartmentById(classroomData!.departmentId!);
        }
      }
      if (classroomData!.trackMajorId != null && classroomData!.trackMajorId != '') {
        selectedTrackMajor.value = await fetchTrackMajorById(classroomData!.trackMajorId!);
      }
      if (classroomData!.sectionId != null && classroomData!.sectionId != '') {
        selectedSection.value = await fetchSectionById(classroomData!.sectionId!);
      }
      if (classroomData!.studyYearId != null && classroomData!.studyYearId != '') {
        selectedStudyYear.value = await fetchStudyYearById(classroomData!.studyYearId!);
      }
    }
    selectedRunningYear.value ??= institutionController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -4; i <= 4; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      runningYears.add('$startYear-$endYear');
    }
  }

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  Future<List<FacultyModel>> fetchFaculties() async {
    QuerySnapshot snapshot = await dbRefs.facultyRef.get();
    return snapshot.docs.map((doc) => FacultyModel.fromFirestore(doc)).toList();
  }

  Future<FacultyModel?> fetchFacultyById(String id) async {
    DocumentSnapshot doc = await dbRefs.facultyRef.doc(id).get();
    return doc.exists ? FacultyModel.fromFirestore(doc) : null;
  }

  Future<List<DepartmentModel>> fetchDepartments() async {
    if (institutionController.schoolSetting.value?.type != 'university' || selectedFaculty.value == null) return [];
    QuerySnapshot snapshot = await dbRefs.departmentsRef.where('faculty_id', isEqualTo: selectedFaculty.value!.id).get();
    return snapshot.docs.map((doc) => DepartmentModel.fromFirestore(doc)).toList();
  }

  Future<DepartmentModel?> fetchDepartmentById(String id) async {
    DocumentSnapshot doc = await dbRefs.departmentsRef.doc(id).get();
    return doc.exists ? DepartmentModel.fromFirestore(doc) : null;
  }

  Future<List<TrackMajorModel>> fetchTrackMajors() async {
    if (institutionController.schoolSetting.value?.type == 'university') {
      if (selectedDepartment.value == null) return [];
      QuerySnapshot snapshot = await dbRefs.trackMajorRef.where('faculty_id', isEqualTo: selectedFaculty.value!.id).where('department_id', isEqualTo: selectedDepartment.value!.id).get();
      return snapshot.docs.map((doc) => TrackMajorModel.fromFirestore(doc)).toList();
    } else {
      QuerySnapshot snapshot = await dbRefs.trackMajorRef.get();
      return snapshot.docs.map((doc) => TrackMajorModel.fromFirestore(doc)).toList();
    }
  }

  Future<TrackMajorModel?> fetchTrackMajorById(String id) async {
    DocumentSnapshot doc = await dbRefs.trackMajorRef.doc(id).get();
    return doc.exists ? TrackMajorModel.fromFirestore(doc) : null;
  }

  Future<List<SectionModel>> fetchSections() async {
    Query query = dbRefs.sectionRef;
    if (institutionController.schoolSetting.value?.type == 'university') {
      if (selectedFaculty.value != null) {
        query = query.where('faculty_id', isEqualTo: selectedFaculty.value!.id);
      }
      if (selectedDepartment.value != null) {
        query = query.where('department_id', isEqualTo: selectedDepartment.value!.id);
      }
    }
    //if (selectedTrackMajor.value != null) {
    query = query.where('track_major_id', isEqualTo: selectedTrackMajor.value?.id ?? 'xxx');
    //}

    //query = query.where('study_year_id', isEqualTo: selectedStudyYear.value?.id ?? 'xxx');
    QuerySnapshot snapshot = await query.get();
    return snapshot.docs.map((doc) => SectionModel.fromFirestore(doc)).toList();
  }

  Future<SectionModel?> fetchSectionById(String id) async {
    DocumentSnapshot doc = await dbRefs.sectionRef.doc(id).get();
    return doc.exists ? SectionModel.fromFirestore(doc) : null;
  }

  Future<List<StudyYearModel>> fetchStudyYears() async {
    QuerySnapshot snapshot = await dbRefs.studyYearRef.get();
    return snapshot.docs.map((doc) => StudyYearModel.fromFirestore(doc)).toList();
  }

  Future<StudyYearModel?> fetchStudyYearById(String id) async {
    DocumentSnapshot doc = await dbRefs.studyYearRef.doc(id).get();
    return doc.exists ? StudyYearModel.fromFirestore(doc) : null;
  }

  void clearData() {
    nameController.clear();
    codeController.clear();
    imageUrl.value = '';
    fileImage.value = null;
    selectedRunningYear.value = institutionController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
    selectedFaculty.value = null;
    selectedDepartment.value = null;
    selectedTrackMajor.value = null;
    selectedSection.value = null;
    selectedStudyYear.value = null;
  }

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('fill_required_field').toSentenceCase());
      }
      return;
    }
    if (selectedRunningYear.value == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_running_year').toSentenceCase());
      }
      return;
    }
    if (institutionController.schoolSetting.value?.type == 'university') {
      if (selectedFaculty.value == null) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('select_faculty').toSentenceCase());
        }
        return;
      }
      if (selectedDepartment.value == null) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('select_department').toSentenceCase());
        }
        return;
      }
    }
    if (selectedTrackMajor.value == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_track_major').toSentenceCase());
      }
      return;
    }
    if (selectedSection.value == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_section').toSentenceCase());
      }
      return;
    }
    if (selectedStudyYear.value == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_study_year').toSentenceCase());
      }
      return;
    }

    isLoading.value = true;
    DocumentReference ref = dbRefs.classroomRef.doc(classroomData?.id);

    if (fileImage.value != null) {
      await uploadImage();
    }

    ClassroomModel dataClassroom = ClassroomModel(
      id: ref.id,
      name: nameController.text,
      code: codeController.text,
      searchIndex: AppHelper.searchIndexGenerator(nameController.text),
      image: imageUrl.value,
      runningYear: selectedRunningYear.value,
      status: 'active',
      facultyId: selectedFaculty.value?.id,
      departmentId: selectedDepartment.value?.id,
      trackMajorId: selectedTrackMajor.value!.id,
      sectionId: selectedSection.value!.id,
      studyYearId: selectedStudyYear.value!.id,
    );

    try {
      if (classroomData == null) {
        await ref.set(dataClassroom.toFirestore());
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('classroom_added_successfully').toSentenceCase());
        }
        clearData();
      } else {
        await ref.set(dataClassroom.toFirestore(exceptNull: true), SetOptions(merge: true));
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('classroom_updated_successfully').toSentenceCase());
          AppRoutes.goBack(context: context);
        }
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = '${dbRefs.schoolId}/classroom/$fileName$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(file: fileImage.value!, path: uploadPath, contentType: 'image/jpeg');
    if (uploadTasks != null) {
      imageUrl.value = await uploadTasks.ref.getDownloadURL();
    }
  }
}
