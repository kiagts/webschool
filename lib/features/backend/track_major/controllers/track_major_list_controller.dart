import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class TrackMajorListController extends GetxController {
  final BuildContext context;
  TrackMajorListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<TrackMajorModel>([]);
  final faculties = RxList<FacultyModel>([]);
  final departments = RxList<DepartmentModel>([]);
  final displayItems = RxList<TrackMajorModel>([]);
  final documents = RxList<DocumentSnapshot>([]);
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final searchText = TextEditingController();
  Rxn<UserModel> user = Get.find<UserController>().userData;

  @override
  void onInit() {
    super.onInit();
    getData();
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      final institutionId = Get.find<InstitutionSettingController>().schoolSetting.value?.id;
      if (institutionId == null) {
        debugPrint('No institutionId available');
        if (context.mounted) {
          AppSnackbar.error(context, tr('no_institution_selected').toSentenceCase());
        }
        return;
      }

      // Fetch track/majors
      QuerySnapshot querySnapshot = await dbRefs.trackMajorRef.get();
      items.assignAll(querySnapshot.docs.map((doc) => TrackMajorModel.fromFirestore(doc)).toList());
      documents.assignAll(querySnapshot.docs);
      // Update display items
      updateDisplayItems();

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
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) {
        AppSnackbar.error(context, tr('error_fetching_data').toSentenceCase());
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  void updateDisplayItems() {
    final searchQuery = searchText.text.toLowerCase().trim();
    if (searchQuery.isEmpty) {
      displayItems.assignAll(items);
    } else {
      displayItems.assignAll(
        items.where((trackMajor) => (trackMajor.name ?? '').toLowerCase().contains(searchQuery)).toList(),
      );
    }
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    isLoading.value = false;
    documents.clear();
    searchText.clear();
    await getData();
  }

  Future<bool> deleteData({required TrackMajorModel data, required BuildContext context}) async {
    // Check for dependent study years
    QuerySnapshot studyYearSnapshot = await dbRefs.studyYearRef.where('trackMajorId', isEqualTo: data.id).get();

    if (studyYearSnapshot.size > 0) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('track_major_has_study_years').toSentenceCase());
      }
      return false;
    }

    try {
      await dbRefs.trackMajorRef.doc(data.id).delete();
      return true;
    } catch (e) {
      debugPrint('Error deleting track/major: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_track_major').toSentenceCase());
      }
      return false;
    }
  }
}
