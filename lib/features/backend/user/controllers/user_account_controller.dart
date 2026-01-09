import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart'; // Import Cloud Functions
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class UserAccountController extends GetxController {
  InstitutionSettingController setting = Get.find();
  final userController = Get.find<UserController>();

  UserModel? get userData => userController.userData.value;

  final dbRefs = Get.find<FirestoreReferences>();

  // Profile Form Key
  GlobalKey<FormState> formKey = GlobalKey<FormState>();

  // Password Form Key
  GlobalKey<FormState> passwordFormKey = GlobalKey<FormState>();

  // Profile Controllers
  TextEditingController nameController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController descriptionController = TextEditingController();
  TextEditingController phoneController = TextEditingController();
  TextEditingController addressController = TextEditingController();

  // Password Controllers
  TextEditingController newPasswordController = TextEditingController();
  TextEditingController confirmPasswordController = TextEditingController();

  // Observables
  final birthdate = Rxn<Timestamp>();
  final gender = Rxn<String>();
  final imageUrl = Rx<String>('');
  final fileImage = Rxn<XFile>();
  final isLoading = RxBool(false);
  final isUpdatingPassword = RxBool(false);
  final isPasswordVisible = RxBool(false); // Toggle for password visibility

  // Cloud Function Definition

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  @override
  void onClose() {
    // Clean up controllers
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.onClose();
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

  // --- Profile Save Logic ---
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

      if (fileImage.value != null) {
        await uploadImage();
      }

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

      await ref.set(dataUser.toMap(), SetOptions(merge: true));

      userController.userData.value = dataUser;
      userController.userData.refresh();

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
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(file: fileImage.value!, path: uploadPath, contentType: 'image/jpeg');
    if (uploadTasks != null) {
      imageUrl.value = await uploadTasks.ref.getDownloadURL();
    }
  }

  // --- Password Update Logic ---
  Future<void> updatePassword({required BuildContext context}) async {
    if (isUpdatingPassword.value) return;
    if (userData == null) return;

    // 1. Check if fields are empty
    if (newPasswordController.text.isEmpty || confirmPasswordController.text.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, "Please enter and confirm your new password");
      }
      return;
    }

    // 2. Strict Confirmation Check
    if (newPasswordController.text != confirmPasswordController.text) {
      if (context.mounted) {
        AppSnackbar.error(context, "Passwords do not match");
      }
      return;
    }

    // 3. Length Validation (Optional but recommended)
    if (newPasswordController.text.length < 6) {
      if (context.mounted) {
        AppSnackbar.error(context, "Password must be at least 6 characters");
      }
      return;
    }

    isUpdatingPassword.value = true;
    try {
      // Call Cloud Function
      var updatePasswordResult = await updateAuthUserPassword({
        'uid': userData!.id,
        'password': newPasswordController.text,
      });

      if (updatePasswordResult.data != true) {
        throw Exception("Failed to update password");
      }

      if (context.mounted) {
        AppSnackbar.success(context, "Password updated successfully");
        // Clear fields on success
        newPasswordController.clear();
        confirmPasswordController.clear();
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isUpdatingPassword.value = false;
    }
  }
}
