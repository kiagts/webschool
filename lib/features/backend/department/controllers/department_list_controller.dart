import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class DepartmentListController extends GetxController {
  final BuildContext context;
  DepartmentListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<DepartmentModel>([]);
  final faculties = RxList<FacultyModel>([]);
  final displayItems = RxList<DepartmentModel>([]);
  final admins = RxList<UserModel>([]);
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
      // Fetch departments
      QuerySnapshot querySnapshot = await dbRefs.departmentsRef.orderBy('name').get();
      items.assignAll(querySnapshot.docs.map((doc) => DepartmentModel.fromFirestore(doc)).toList());
      documents.assignAll(querySnapshot.docs);

      // Collect all unique admin IDs from departments
      final List<String> allAdminIds = items.expand((department) => department.adminIds).toSet().toList();

      // Fetch admin details using UserService
      if (allAdminIds.isNotEmpty) {
        admins.assignAll(await UserService.getUserByListId(allAdminIds));
      } else {
        admins.clear();
      }

      List facultyIds = items.map((e) => e.facultyId).toList();
      facultyIds.removeWhere((e) => e == null || e == '');

      if (facultyIds.isNotEmpty) {
        faculties.assignAll(
          await FirebaseService.getItemsByListId<FacultyModel>(
            collectionRef: dbRefs.facultyRef,
            listIds: facultyIds,
            fromFirestore: (doc) => FacultyModel.fromFirestore(doc),
          ),
        );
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
        items.where((department) => department.name.toLowerCase().contains(searchQuery)).toList(),
      );
    }
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    isLoading.value = false;
    documents.clear();
    admins.clear();
    searchText.clear();
    await getData();
  }

  Future<bool> deleteData({required DepartmentModel data, required BuildContext context}) async {
    try {
      // Check for dependencies (e.g., classrooms assigned to this department)
      // Add any dependency checks here if needed
      await dbRefs.departmentsRef.doc(data.id).delete();
      return true;
    } catch (e) {
      debugPrint('Error deleting department: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_department').toSentenceCase());
      }
      return false;
    }
  }
}
