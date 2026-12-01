import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class TrackMajorFormController extends GetxController {
  final TrackMajorModel? trackMajorData;
  TrackMajorFormController({this.trackMajorData});

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController nameController = TextEditingController();
  final selectedFaculty = Rx<FacultyModel?>(null);
  final selectedDepartment = Rx<DepartmentModel?>(null);
  final selectedLearningMode = Rx<String?>(null);
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);

  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  Future<void> initData() async {
    if (trackMajorData != null) {
      nameController.text = trackMajorData!.name;
      selectedLearningMode.value = trackMajorData!.learningMode;
      if (institutionController.schoolSetting.value?.type == 'university') {
        if (trackMajorData!.facultyId != null && trackMajorData!.facultyId != '') {
          selectedFaculty.value = await fetchFacultyById(trackMajorData!.facultyId!);
        }
        if (trackMajorData!.departmentId != null && trackMajorData!.departmentId != '') {
          selectedDepartment.value = await fetchDepartmentById(trackMajorData!.departmentId!);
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

  void clearData() {
    nameController.clear();
    selectedFaculty.value = null;
    selectedDepartment.value = null;
    selectedLearningMode.value = null;
  }

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('fill_required_field').toSentenceCase());
      }
      return;
    }
    if (selectedFaculty.value == null && institutionController.schoolSetting.value?.type == 'university') {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_faculty').toSentenceCase());
      }
      return;
    }
    if (selectedDepartment.value == null && institutionController.schoolSetting.value?.type == 'university') {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_department').toSentenceCase());
      }
      return;
    }
    if (selectedLearningMode.value == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('select_learning_mode').toSentenceCase());
      }
      return;
    }

    isLoading.value = true;
    DocumentReference ref = dbRefs.trackMajorRef.doc(trackMajorData?.id);

    TrackMajorModel trackMajor = TrackMajorModel(
      id: ref.id,
      name: nameController.text,
      departmentId: selectedDepartment.value?.id,
      facultyId: selectedFaculty.value?.id,
      learningMode: selectedLearningMode.value ?? 'inPerson',
      adminIds: [],
    );

    try {
      if (trackMajorData == null) {
        await ref.set(trackMajor.toFirestore());
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('track_major_added_successfully').toSentenceCase());
        }
        clearData();
      } else {
        await ref.set(trackMajor.toFirestore(), SetOptions(merge: true));
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('track_major_updated_successfully').toSentenceCase());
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
