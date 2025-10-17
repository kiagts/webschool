import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class ClassroomListController extends GetxController {
  final BuildContext context;
  ClassroomListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<ClassroomModel>([]);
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
      // Fetch departments
      QuerySnapshot querySnapshot = await dbRefs.classroomRef.where('running_year', isEqualTo: selectedRunningYear.value).orderBy('name').get();
      items.assignAll(querySnapshot.docs.map((doc) => ClassroomModel.fromFirestore(doc)).toList());
      documents.assignAll(querySnapshot.docs);

      // Update display items
      updateDisplayItems();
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
        items.where((classroom) => (classroom.name ?? '').toLowerCase().contains(searchQuery)).toList(),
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

  Future<bool> deleteData({required ClassroomModel data, required BuildContext context}) async {
    QuerySnapshot admissionSnapshot = await dbRefs.studentAdmissionRef.where('classroomId', isEqualTo: data.id).get();
    QuerySnapshot teachingAssignmentSnapshot = await dbRefs.teachingAssignmentRef.where('classroomId', isEqualTo: data.id).get();

    if (admissionSnapshot.size > 0 || teachingAssignmentSnapshot.size > 0) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('classroom_has_teaching_assignment').toSentenceCase());
        return false;
      }
    }

    await dbRefs.classroomRef.doc(data.id).delete();
    if ((data.image ?? '') != '') {
      await FirebaseStorage.instance.refFromURL(data.image!).delete();
    }
    return true;
  }
}
