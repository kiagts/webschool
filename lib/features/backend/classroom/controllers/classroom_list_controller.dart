import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class ClassroomListController extends GetxController {
  final BuildContext context;
  ClassroomListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<ClassroomModel>([]);
  final faculties = RxList<FacultyModel>([]);
  final departments = RxList<DepartmentModel>([]);
  final trackMajors = RxList<TrackMajorModel>([]);
  final sections = RxList<SectionModel>([]);
  final studyYears = RxList<StudyYearModel>([]);
  final displayItems = RxList<ClassroomModel>([]);
  final documents = RxList<DocumentSnapshot>([]);
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final searchText = TextEditingController();
  Rxn<UserModel> user = Get.find<UserController>().userData;
  final selectedRunningYear = Rx<String?>(null);

  @override
  void onInit() {
    super.onInit();
    InstitutionSettingController setting = Get.find();
    selectedRunningYear.value = setting.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
    getData();
  }

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      final institutionId = Get.find<InstitutionSettingController>().schoolSetting.value?.id;
      if (institutionId == null) {
        debugPrint('No institutionId available');
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('no_institution_selected').toSentenceCase());
        }
        return;
      }

      // Fetch classrooms
      QuerySnapshot querySnapshot = await dbRefs.classroomRef.where('running_year', isEqualTo: selectedRunningYear.value).get();
      items.assignAll(querySnapshot.docs.map((doc) => ClassroomModel.fromFirestore(doc)).toList());
      documents.assignAll(querySnapshot.docs);

      // Fetch track/majors, sections, and study years for all institutions
      List trackMajorIds = items.map((e) => e.trackMajorId).toList();
      List sectionIds = items.map((e) => e.sectionId).toList();
      List studyYearIds = items.map((e) => e.studyYearId).toList();

      trackMajorIds.removeWhere((e) => e == null || e == '');
      sectionIds.removeWhere((e) => e == null || e == '');
      studyYearIds.removeWhere((e) => e == null || e == '');

      if (trackMajorIds.isNotEmpty) {
        trackMajors.assignAll(
          await FirebaseService.getItemsByListId<TrackMajorModel>(
            collectionRef: dbRefs.trackMajorRef,
            listIds: trackMajorIds,
            fromFirestore: (doc) => TrackMajorModel.fromFirestore(doc),
          ),
        );
      }

      if (sectionIds.isNotEmpty) {
        sections.assignAll(
          await FirebaseService.getItemsByListId<SectionModel>(
            collectionRef: dbRefs.sectionRef,
            listIds: sectionIds,
            fromFirestore: (doc) => SectionModel.fromFirestore(doc),
          ),
        );
      }

      if (studyYearIds.isNotEmpty) {
        studyYears.assignAll(
          await FirebaseService.getItemsByListId<StudyYearModel>(
            collectionRef: dbRefs.studyYearRef,
            listIds: studyYearIds,
            fromFirestore: (doc) => StudyYearModel.fromFirestore(doc),
          ),
        );
      }

      // Fetch faculty and department only for universities
      if (Get.find<InstitutionSettingController>().schoolSetting.value?.type == 'university') {
        List facultyIds = items.map((e) => e.facultyId).toList();
        List departmentIds = items.map((e) => e.departmentId).toList();

        facultyIds.removeWhere((e) => e == null || e == '');
        departmentIds.removeWhere((e) => e == null || e == '');

        if (facultyIds.isNotEmpty) {
          faculties.assignAll(
            await FirebaseService.getItemsByListId<FacultyModel>(
              collectionRef: dbRefs.facultyRef,
              listIds: facultyIds,
              fromFirestore: (doc) => FacultyModel.fromFirestore(doc),
            ),
          );
        }

        if (departmentIds.isNotEmpty) {
          departments.assignAll(
            await FirebaseService.getItemsByListId<DepartmentModel>(
              collectionRef: dbRefs.departmentsRef,
              listIds: departmentIds,
              fromFirestore: (doc) => DepartmentModel.fromFirestore(doc),
            ),
          );
        }
      }

      // Update display items
      updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  void updateDisplayItems() {
    final searchQuery = searchText.text.toLowerCase().trim();
    List<ClassroomModel> tempItems = [];

    if (searchQuery.isEmpty) {
      tempItems = List.from(items);
    } else {
      tempItems = items.where((classroom) => (classroom.name ?? '').toLowerCase().contains(searchQuery)).toList();
    }

    // Sort ascending by classroom name
    tempItems.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

    displayItems.assignAll(tempItems);
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    isLoading.value = false;
    documents.clear();
    searchText.clear();
    await getData();
  }

  Future<bool> deleteData({required ClassroomModel data, required BuildContext context}) async {
    // Check for dependent student admissions and teaching assignments
    QuerySnapshot admissionSnapshot = await dbRefs.studentAdmissionRef.where('classroom_id', isEqualTo: data.id).get();
    QuerySnapshot teachingAssignmentSnapshot = await dbRefs.teachingAssignmentRef.where('classroom_id', isEqualTo: data.id).get();

    if (admissionSnapshot.size > 0 || teachingAssignmentSnapshot.size > 0) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('classroom_has_teaching_assignment').toSentenceCase());
        return false;
      }
    }

    try {
      await dbRefs.classroomRef.doc(data.id).delete();
      if ((data.image ?? '') != '') {
        await FirebaseStorage.instance.refFromURL(data.image!).delete();
      }
      return true;
    } catch (e) {
      debugPrint('Error deleting classroom: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_classroom').toSentenceCase());
      }
      return false;
    }
  }
}
