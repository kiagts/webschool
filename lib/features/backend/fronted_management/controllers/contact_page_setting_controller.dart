import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ContactPageSettingController extends GetxController {
  final formKey = GlobalKey<FormState>();
  final isLoading = true.obs;
  final isSaving = false.obs;
  final headerImageController = TextEditingController();
  final headerImage = Rxn<XFile>();
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();

  ContactPageSettingController() {
    fetchSettings();
  }

  Future<void> fetchSettings() async {
    try {
      final settings = institutionSettingController.contactPageSettings.value;
      if (settings != null) {
        headerImageController.text = settings['header_image'] ?? '';
      }
    } catch (e) {
      debugPrint('Error fetching contact page settings: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> save({required BuildContext context}) async {
    if (!formKey.currentState!.validate()) return;
    if (isSaving.value) return;

    isSaving.value = true;
    try {
      String? headerImageUrl = headerImageController.text;
      if (headerImage.value != null) {
        headerImageUrl = await _uploadImage(headerImage.value!, 'header_image');
      }

      final updatedSettings = {
        'header_image': headerImageUrl,
      };

      await dbRefs.frontendSettingsRef.doc('contact_page').set(updatedSettings, SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('settings_saved'));
    } catch (e) {
      debugPrint('Error saving contact page settings: $e');
      AppSnackbar.error(context, AppHelper.translate('error_saving_settings'));
    } finally {
      isSaving.value = false;
    }
  }

  Future<String> _uploadImage(XFile image, String type) async {
    String fileName = '${DateTime.now().millisecondsSinceEpoch}_$type.jpg';
    String uploadPath = 'contact_page_settings/$fileName';
    final task = await StorageService.uploadFile(file: image, path: uploadPath, contentType: 'image/jpeg');
    return task != null ? await task.ref.getDownloadURL() : '';
  }
}
