import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class DepartmentFormController extends GetxController {
  final DepartmentModel? departmentData;
  DepartmentFormController({this.departmentData});

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController nameController = TextEditingController();
  final selectedAdmins = <UserModel>[].obs;
  final selectedFaculty = Rx<FacultyModel?>(null);
  final isLoading = RxBool(false);

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  Future<void> initData() async {
    if (departmentData != null) {
      nameController.text = departmentData!.name;
      if (departmentData!.adminIds.isNotEmpty) {
        List<UserModel> users = await UserService.getUserByListId(departmentData!.adminIds);
        selectedAdmins.assignAll(users);
      }
      if (departmentData!.facultyId != null) {
        selectedFaculty.value = await fetchFacultyById(departmentData!.facultyId!);
      }
    }
  }

  Future<List<FacultyModel>> fetchFaculties() async {
    QuerySnapshot snapshot = await dbRefs.facultyRef.get();
    return snapshot.docs.map((doc) => FacultyModel.fromFirestore(doc)).toList();
  }

  Future<FacultyModel?> fetchFacultyById(String id) async {
    DocumentSnapshot doc = await dbRefs.facultyRef.doc(id).get();
    return doc.exists ? FacultyModel.fromFirestore(doc) : null;
  }

  void clearData() {
    nameController.clear();
    selectedAdmins.clear();
    selectedFaculty.value = null;
  }

  void save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('fill_required_field').toSentenceCase());
      }
      return;
    }

    isLoading.value = true;
    DocumentReference ref = dbRefs.departmentsRef.doc(departmentData?.id);

    DepartmentModel department = DepartmentModel(
      id: ref.id,
      name: nameController.text,
      adminIds: selectedAdmins.map((admin) => admin.id!).toList(),
      facultyId: selectedFaculty.value?.id,
    );

    try {
      if (departmentData == null) {
        await ref.set(department.toFirestore());
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('department_added_successfully').toSentenceCase());
        }
        clearData();
      } else {
        await ref.set(department.toFirestore(), SetOptions(merge: true));
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('department_updated_successfully').toSentenceCase());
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

  Future<List<UserModel>> getAdmins() async {
    QuerySnapshot snapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: UserModel.userTypeString(UserType.adminDepartment)).get();
    return snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
  }
}
