import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class SectionFormController extends GetxController {
  final SectionModel? sectionData;
  SectionFormController({this.sectionData});

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController nameController = TextEditingController();
  TextEditingController studyDurationController = TextEditingController();
  final selectedFaculty = Rx<FacultyModel?>(null);
  final selectedDepartment = Rx<DepartmentModel?>(null);
  final selectedTrackMajor = Rx<TrackMajorModel?>(null);
  //final selectedStudyYear = Rx<StudyYearModel?>(null);
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);

  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  Future<void> initData() async {
    if (sectionData != null) {
      nameController.text = sectionData!.name;
      studyDurationController.text = sectionData!.studyDuration?.toString() ?? '';
      //selectedStudyYear.value = await fetchStudyYearById(sectionData!.studyYearId);
      if (institutionController.schoolSetting.value?.type == 'university') {
        if (sectionData!.facultyId != null && sectionData!.facultyId != '') {
          selectedFaculty.value = await fetchFacultyById(sectionData!.facultyId!);
        }
        if (sectionData!.departmentId != null && sectionData!.departmentId != '') {
          selectedDepartment.value = await fetchDepartmentById(sectionData!.departmentId!);
        }
        if (sectionData!.trackMajorId != null && sectionData!.trackMajorId != '') {
          selectedTrackMajor.value = await fetchTrackMajorById(sectionData!.trackMajorId!);
        }
      } else {
        if (sectionData!.trackMajorId != null && sectionData!.trackMajorId != '') {
          selectedTrackMajor.value = await fetchTrackMajorById(sectionData!.trackMajorId!);
        }
      }
    }
    firstLoading.value = false;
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
    if (selectedFaculty.value == null) return [];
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
    studyDurationController.clear();
    selectedFaculty.value = null;
    selectedDepartment.value = null;
    selectedTrackMajor.value = null;
    //selectedStudyYear.value = null;
  }

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('fill_required_field').toSentenceCase());
      }
      return;
    }
    // if (selectedStudyYear.value == null) {
    //   if (context.mounted) {
    //     AppSnackbar.error(context, AppHelper.translate('select_study_year').toSentenceCase());
    //   }
    //   return;
    // }
    if (selectedTrackMajor.value == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_track_major').toSentenceCase());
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

    isLoading.value = true;
    DocumentReference ref = dbRefs.sectionRef.doc(sectionData?.id);

    SectionModel section = SectionModel(
      id: ref.id,
      name: nameController.text,
      //studyYearId: selectedStudyYear.value!.id!,
      studyDuration: studyDurationController.text.isNotEmpty ? int.parse(studyDurationController.text) : null,
      adminIds: sectionData?.adminIds ?? [],
      facultyId: selectedFaculty.value?.id,
      departmentId: selectedDepartment.value?.id,
      trackMajorId: selectedTrackMajor.value!.id,
    );

    try {
      if (sectionData == null) {
        await ref.set(section.toFirestore());
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('section_added_successfully').toSentenceCase());
        }
        clearData();
      } else {
        await ref.set(section.toFirestore(), SetOptions(merge: true));
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('section_updated_successfully').toSentenceCase());
          Navigator.pop(context);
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
}
