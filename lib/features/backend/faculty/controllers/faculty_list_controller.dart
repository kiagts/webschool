import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class FacultyListController extends GetxController {
  final BuildContext context;
  FacultyListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<FacultyModel>([]);
  final admins = RxList<UserModel>([]);
  final displayItems = RxList<FacultyModel>([]);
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
          AppSnackbar.error(context, AppHelper.translate('no_institution_selected').toSentenceCase());
        }
        return;
      }

      // Fetch faculties
      QuerySnapshot querySnapshot = await dbRefs.facultyRef.get();
      items.assignAll(querySnapshot.docs.map((doc) => FacultyModel.fromFirestore(doc)).toList());
      documents.assignAll(querySnapshot.docs);

      // Collect all unique admin IDs from departments
      final List<String> allAdminIds = items.expand((department) => department.adminIds).toSet().toList();

      // Fetch admin details using UserService
      if (allAdminIds.isNotEmpty) {
        admins.assignAll(await UserService.getUserByListId(allAdminIds));
      } else {
        admins.clear();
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
    if (searchQuery.isEmpty) {
      displayItems.assignAll(items);
    } else {
      displayItems.assignAll(
        items.where((faculty) => (faculty.name ?? '').toLowerCase().contains(searchQuery)).toList(),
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

  Future<bool> deleteData({required FacultyModel data, required BuildContext context}) async {
    // Check for dependent departments
    QuerySnapshot departmentSnapshot = await dbRefs.departmentsRef.where('faculty_id', isEqualTo: data.id).get();

    if (departmentSnapshot.size > 0) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('faculty_has_departments').toSentenceCase());
      }
      return false;
    }

    try {
      await dbRefs.facultyRef.doc(data.id).delete();
      return true;
    } catch (e) {
      debugPrint('Error deleting faculty: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_faculty').toSentenceCase());
      }
      return false;
    }
  }
}
