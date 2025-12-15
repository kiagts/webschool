import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class UserAccountController extends GetxController {
  InstitutionSettingController setting = Get.find();
  // Ensure we get the reactive variable correctly
  final userController = Get.find<UserController>();

  UserModel? get userData => userController.userData.value;

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormState> formKey = GlobalKey<FormState>();

  TextEditingController nameController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController descriptionController = TextEditingController();
  TextEditingController phoneController = TextEditingController();
  TextEditingController addressController = TextEditingController();

  final birthdate = Rxn<Timestamp>();
  final gender = Rxn<String>();
  final imageUrl = Rx<String>('');
  final fileImage = Rxn<XFile>();
  final isLoading = RxBool(false);

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  Future<void> initData() async {
    if (userData != null) {
      nameController.text = userData!.name ?? '';
      descriptionController.text = userData!.description ?? '';
      addressController.text = userData!.address ?? '';
      phoneController.text = userData!.phone ?? '';
      imageUrl.value = userData!.image ?? '';
      birthdate.value = userData!.birthdate;
      emailController.text = userData!.email ?? '';
      gender.value = userData!.gender;
    }
  }

  void save({required BuildContext context}) async {
    if (isLoading.value || userData == null) return;

    if (!formKey.currentState!.validate()) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      }
      return;
    }

    try {
      isLoading.value = true;
      DocumentReference ref = dbRefs.userRef.doc(userData?.id);

      // Upload image if selected
      if (fileImage.value != null) {
        await uploadImage();
      }

      // Create updated model
      UserModel dataUser = userData!.copyWith(
        name: nameController.text,
        gender: gender.value,
        birthdate: birthdate.value,
        searchIndex: AppHelper.searchIndexGenerator(nameController.text.trim()),
        description: descriptionController.text,
        image: imageUrl.value,
        phone: phoneController.text.trim(),
        address: addressController.text,
      );

      // 1. Update Firestore
      await ref.set(dataUser.toMap(), SetOptions(merge: true));

      // 2. Immediate Local Update (Reflects in app immediately)
      userController.userData.value = dataUser;
      userController.userData.refresh();

      // 3. Show Success Snackbar
      if (context.mounted) {
        AppSnackbar.success(context, "Profile updated successfully");
      }

    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, "Error updating profile: $e");
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = 'user/$fileName$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(
        file: fileImage.value!,
        path: uploadPath,
        contentType: 'image/jpeg'
    );
    if (uploadTasks != null) {
      imageUrl.value = await uploadTasks.ref.getDownloadURL();
    }
  }
}