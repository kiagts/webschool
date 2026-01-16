import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class SubjectListController extends GetxController {
  final BuildContext context;
  final String? classroomId;
  SubjectListController({required this.context, this.classroomId});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<SubjectModel>([]);
  final displayItems = RxList<SubjectModel>([]);
  final documents = RxList<DocumentSnapshot>([]);
  final runningYears = RxList<String>([]);
  final selectedRunningYear = Rx<String?>(null);
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final searchText = TextEditingController();
  Rxn<UserModel> user = Get.find<UserController>().userData;

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    InstitutionSettingController setting = Get.find();
    selectedRunningYear.value = setting.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
    getData();
  }

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    runningYears.clear();
    for (int i = -2; i <= 2; i++) {
      final year = currentYear + i;
      runningYears.add('$year-${year + 1}');
    }
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.subjectRef.where('running_year', isEqualTo: selectedRunningYear.value).orderBy('name');
      if (classroomId != null && classroomId!.isNotEmpty) {
        query = query.where('classroomId', isEqualTo: classroomId);
      }

      QuerySnapshot querySnapshot = await query.get();
      items.assignAll(querySnapshot.docs.map((doc) => SubjectModel.fromFirestore(doc)).toList());
      documents.assignAll(querySnapshot.docs);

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
    List<SubjectModel> tempItems;

    // 1. Filter based on search text
    if (searchQuery.isEmpty) {
      tempItems = List.from(items);
    } else {
      tempItems = items.where((subject) => (subject.name ?? '').toLowerCase().contains(searchQuery)).toList();
    }

    // 2. Sort by Subject Code (Client-side)
    // We use toLowerCase() to ensure case-insensitive sorting (e.g., 'A' and 'a' stay together)
    tempItems.sort((a, b) {
      final codeA = (a.code ?? '').toLowerCase();
      final codeB = (b.code ?? '').toLowerCase();
      return codeA.compareTo(codeB);
    });

    // 3. Update the observable list
    displayItems.assignAll(tempItems);
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    isLoading.value = false;
    documents.clear();
    searchText.clear();
    await getData();
  }

  Future<bool> deleteData({required SubjectModel data, required BuildContext context}) async {
    try {
      QuerySnapshot teachingAssignmentSnapshot = await dbRefs.teachingAssignmentRef.where('subjectId', isEqualTo: data.id).get();

      if (teachingAssignmentSnapshot.size > 0) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('subject_has_teaching_assignment_active').toSentenceCase());
        }
        return false;
      }

      await dbRefs.subjectRef.doc(data.id).delete();
      if ((data.image ?? '') != '') {
        await FirebaseStorage.instance.refFromURL(data.image!).delete();
      }
      return true;
    } catch (e) {
      debugPrint('Error deleting subject: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_subject').toSentenceCase());
      }
      return false;
    }
  }
}
