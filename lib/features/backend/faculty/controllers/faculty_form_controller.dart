import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class FacultyFormController extends GetxController {
  final FacultyModel? facultyData;
  FacultyFormController({this.facultyData});

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  TextEditingController nameController = TextEditingController();
  final selectedAdmins = <UserModel>[].obs;
  final isLoading = RxBool(false);

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  Future<void> initData() async {
    if (facultyData != null) {
      nameController.text = facultyData!.name;
      if (facultyData!.adminIds.isNotEmpty) {
        List<UserModel> users = await UserService.getUserByListId(facultyData!.adminIds);
        selectedAdmins.assignAll(users);
      }
    }
  }

  void clearData() {
    nameController.clear();
    selectedAdmins.clear();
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
    DocumentReference ref = dbRefs.facultyRef.doc(facultyData?.id);

    FacultyModel faculty = FacultyModel(
      id: ref.id,
      name: nameController.text,
      adminIds: selectedAdmins.map((admin) => admin.id!).toList(),
    );

    try {
      if (facultyData == null) {
        await ref.set(faculty.toFirestore());
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('faculty_added_successfully').toSentenceCase());
        }
        clearData();
      } else {
        await ref.set(faculty.toFirestore(), SetOptions(merge: true));
        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate('faculty_updated_successfully').toSentenceCase());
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
    QuerySnapshot snapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: UserModel.userTypeString(UserType.teacher)).get();
    return snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
  }
}
