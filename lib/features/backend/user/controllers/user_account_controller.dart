import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/user/user_face_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../face_recognition/views/face_registration_view.dart';
import '../../face_recognition/views/face_verification_view.dart'; // 🔹 Import halaman verifikasi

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
  final isPasswordVisible = RxBool(false);

  // Observables Wajah Biometrik
  final isUploadingFace = RxBool(false);
  final faceLoaded = RxBool(false);
  final userFaceData = Rxn<UserFaceModel>();

  @override
  void onReady() {
    super.onReady();
    initData();
  }

  @override
  void onClose() {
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

      await fetchUserFace();
    }
  }

  // Mengambil data wajah user dari Firestore
  Future<void> fetchUserFace() async {
    if (userData?.id == null || isUploadingFace.value) return;
    isUploadingFace.value = true;

    try {
      final doc = await dbRefs.userFacesRef.doc(userData!.id).get();
      if (doc.exists) {
        userFaceData.value = UserFaceModel.fromFirestore(doc);
      }

      faceLoaded.value = true;
    } catch (e) {
      debugPrint("Gagal mengambil data wajah: $e");
    } finally {
      isUploadingFace.value = false;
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
        //name: nameController.text,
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

    if (newPasswordController.text.isEmpty || confirmPasswordController.text.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, "Please enter and confirm your new password");
      }
      return;
    }

    if (newPasswordController.text != confirmPasswordController.text) {
      if (context.mounted) {
        AppSnackbar.error(context, "Passwords do not match");
      }
      return;
    }

    if (newPasswordController.text.length < 6) {
      if (context.mounted) {
        AppSnackbar.error(context, "Password must be at least 6 characters");
      }
      return;
    }

    isUpdatingPassword.value = true;
    try {
      var updatePasswordResult = await updateAuthUserPassword({
        'uid': userData!.id,
        'password': newPasswordController.text,
      });

      if (updatePasswordResult.data != true) {
        throw Exception("Failed to update password");
      }

      if (context.mounted) {
        AppSnackbar.success(context, "Password updated successfully");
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

  // ===========================================================================
  // 🔹 LOGIKA REGISTRASI WAJAH BARU
  // ===========================================================================
  Future<void> registerFace(BuildContext context) async {
    if (isUploadingFace.value || userData == null) return;

    final result = await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (context) => const FaceRegistrationView(),
      ),
    );

    if (result != null && result is Map && result['success'] == true) {
      isUploadingFace.value = true;

      try {
        List<double> embedding = result['embedding'];
        Uint8List imageBytes = result['imageBytes'];

        String userId = userData!.id!;
        String schoolId = userData!.schoolId ?? 'unknown';
        String role = userData!.role ?? 'student';

        // 1. Upload Gambar ke Firebase Storage
        Reference storageRef = FirebaseStorage.instance.ref().child('user_faces').child(schoolId).child(role).child('$userId.jpg');
        UploadTask uploadTask = storageRef.putData(imageBytes, SettableMetadata(contentType: 'image/jpeg'));
        String downloadUrl = await (await uploadTask).ref.getDownloadURL();

        // 2. 🔹 Ambil Running Year yang sedang aktif dari InstitutionSettingController
        String? currentRunningYear = setting.schoolSetting.value?.runningYear;

        // 3. 🔹 Susun Model Baru dengan field tambahan
        UserFaceModel newFace = UserFaceModel(
          userId: userId,
          schoolId: schoolId,
          name: userData!.name,
          role: role,
          embedding: embedding,
          faceImageUrl: downloadUrl,
          status: FaceStatus.pending,
          runningYear: currentRunningYear,
          searchIndex: userData!.searchIndex,
        );

        // 4. Simpan ke Firestore
        await dbRefs.userFacesRef.doc(userId).set(newFace.toFirestore());

        // 5. Update State Observable
        userFaceData.value = newFace;

        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate("biometric_face_data_updated"));
        }
      } catch (e) {
        if (context.mounted) {
          AppSnackbar.error(context, "Gagal mengunggah data wajah: $e");
        }
      } finally {
        isUploadingFace.value = false;
      }
    }
  }

  // ===========================================================================
  // 🔹 FUNGSI BARU: UJI COBA VERIFIKASI WAJAH
  // ===========================================================================
  Future<void> testFaceVerification(BuildContext context) async {
    final faceData = userFaceData.value;

    // Pastikan data vektor (embedding) sudah ada sebelum mengetes
    if (faceData == null || faceData.embedding == null) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("face_data_not_found"));
      return;
    }

    final result = await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (context) => FaceVerificationView(referenceEmbedding: faceData.embedding!),
      ),
    );

    if (result != null && result is Map) {
      if (result['isMatch'] == true) {
        double similarity = result['score'];
        if (context.mounted) {
          AppSnackbar.success(context, "Verifikasi Berhasil! Tingkat kecocokan ${similarity.toStringAsFixed(1)}%");
        }
      } else {
        if (context.mounted) {
          AppSnackbar.error(context, "Verifikasi Gagal! Wajah tidak cocok dengan data pendaftaran.");
        }
      }
    }
  }
}
