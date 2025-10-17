import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class SectionListController extends GetxController {
  final BuildContext context;
  SectionListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<SectionModel>([]);
  final displayItems = RxList<SectionModel>([]);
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

      // Fetch sections
      QuerySnapshot querySnapshot = await dbRefs.sectionRef.where('institutionId', isEqualTo: institutionId).get();
      items.assignAll(querySnapshot.docs.map((doc) => SectionModel.fromFirestore(doc)).toList());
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
        items.where((section) => (section.name ?? '').toLowerCase().contains(searchQuery)).toList(),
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

  Future<bool> deleteData({required SectionModel data, required BuildContext context}) async {
    // Check for dependent classrooms
    QuerySnapshot classroomSnapshot = await dbRefs.classroomRef.where('sectionId', isEqualTo: data.id).get();

    if (classroomSnapshot.size > 0) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('section_has_classrooms').toSentenceCase());
      }
      return false;
    }

    try {
      await dbRefs.sectionRef.doc(data.id).delete();
      return true;
    } catch (e) {
      debugPrint('Error deleting section: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_section').toSentenceCase());
      }
      return false;
    }
  }
}
