import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class GeneralSettingController extends GetxController {
  final BuildContext context;
  GeneralSettingController({required this.context});

  final formKey = GlobalKey<FormBuilderState>();
  final isLoading = true.obs;
  final isSaving = false.obs;
  final nameController = TextEditingController();
  final logoController = TextEditingController();
  final textLogoController = TextEditingController();
  final backgroundImageController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final addressController = TextEditingController();
  final descriptionController = TextEditingController();
  final gptApiKeyController = TextEditingController();
  final whatsappUrlController = TextEditingController();
  final facebookUrlController = TextEditingController();
  final instagramUrlController = TextEditingController();
  final youtubeUrlController = TextEditingController();
  final institutionIdController = TextEditingController();
  final logoImage = Rxn<XFile>();
  final textLogoImage = Rxn<XFile>();
  final backgroundImage = Rxn<XFile>();

  final runningYears = <String>[].obs;
  final selectedRunningYear = Rxn<String>();
  final selectedSemester = Rxn<String>(); // [ADDED]
  final semestersList = ['Odd', 'Even'].obs; // [ADDED]
  final selectedType = Rxn<String>();

  final supportsDualPaths = false.obs;
  final allowStudentViewMark = false.obs; // [ADDED]

  final firstLoading = RxBool(true);

  final dbRefs = Get.find<FirestoreReferences>();
  StreamSubscription? _settingSubscription;

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    _fetchSettings();
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -4; i <= 4; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      runningYears.add('$startYear-$endYear');
    }
  }

  void _fetchSettings() {
    _settingSubscription?.cancel();
    _settingSubscription = dbRefs.settingRef.snapshots().listen(
      (snapshot) {
        if (snapshot.exists) {
          final settings = InstitutionSettingModel.fromFirestore(snapshot);
          nameController.text = settings.name ?? '';
          logoController.text = settings.logo ?? '';
          textLogoController.text = settings.textLogo ?? '';
          backgroundImageController.text = settings.backgroundImage ?? '';
          emailController.text = settings.email ?? '';
          phoneController.text = settings.phone ?? '';
          addressController.text = settings.address ?? '';
          descriptionController.text = settings.description ?? '';
          institutionIdController.text = settings.institutionCode ?? '';
          gptApiKeyController.text = settings.gptApiKey ?? '';
          whatsappUrlController.text = settings.whatsappUrl ?? '';
          facebookUrlController.text = settings.facebookUrl ?? '';
          instagramUrlController.text = settings.instagramUrl ?? '';
          youtubeUrlController.text = settings.youtubeUrl ?? '';

          selectedRunningYear.value = settings.runningYear;
          selectedSemester.value = settings.semester; // [ADDED]
          selectedType.value = settings.type;
          supportsDualPaths.value = settings.supportsDualPaths ?? false;
          allowStudentViewMark.value = settings.allowStudentViewMark ?? false; // [ADDED]
        }
        firstLoading.value = false;
        isLoading.value = false;
      },
      onError: (e) {
        debugPrint('Error fetching school settings: $e');
        AppSnackbar.error(context, AppHelper.translate('error_fetching_settings'));
        isLoading.value = false;
      },
    );
  }

  Future<void> save({required BuildContext context}) async {
    if (!formKey.currentState!.validate()) return;
    if (isSaving.value) return;

    isSaving.value = true;
    try {
      String? logoUrl = logoController.text;
      String? textLogoUrl = textLogoController.text;
      String? backgroundImageUrl = backgroundImageController.text;

      if (logoImage.value != null) {
        logoUrl = await _uploadImage(logoImage.value!, 'logo');
      }
      if (textLogoImage.value != null) {
        textLogoUrl = await _uploadImage(textLogoImage.value!, 'text_logo');
      }
      if (backgroundImage.value != null) {
        backgroundImageUrl = await _uploadImage(backgroundImage.value!, 'background');
      }

      final settings = InstitutionSettingModel(
        id: dbRefs.settingRef.id,
        name: nameController.text,
        logo: logoUrl,
        textLogo: textLogoUrl,
        backgroundImage: backgroundImageUrl,
        email: emailController.text,
        phone: phoneController.text,
        address: addressController.text,
        description: descriptionController.text,
        runningYear: selectedRunningYear.value,
        semester: selectedSemester.value, // [ADDED]
        gptApiKey: gptApiKeyController.text,
        type: selectedType.value,
        supportsDualPaths: supportsDualPaths.value,
        allowStudentViewMark: allowStudentViewMark.value, // [ADDED]
        whatsappUrl: whatsappUrlController.text,
        facebookUrl: facebookUrlController.text,
        instagramUrl: instagramUrlController.text,
        youtubeUrl: youtubeUrlController.text,
      );

      await dbRefs.settingRef.set(settings.toFirestore(exceptNull: true), SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('settings_saved'));
    } catch (e) {
      debugPrint('Error saving settings: $e');
      AppSnackbar.error(context, AppHelper.translate('error_saving_settings'));
    } finally {
      isSaving.value = false;
    }
  }

  Future<String> _uploadImage(XFile image, String type) async {
    String fileName = '${DateTime.now().millisecondsSinceEpoch}_$type.jpg';
    String uploadPath = '${dbRefs.schoolId}/school_settings/$fileName';
    final task = await StorageService.uploadFile(file: image, path: uploadPath, contentType: 'image/jpeg');
    return task != null ? await task.ref.getDownloadURL() : '';
  }

  @override
  void onClose() {
    _settingSubscription?.cancel();
    super.onClose();
  }
}
