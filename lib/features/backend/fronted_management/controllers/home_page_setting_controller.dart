import 'dart:async';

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

class HomePageSettingController extends GetxController {
  final BuildContext context;
  HomePageSettingController({required this.context});

  final formKey = GlobalKey<FormBuilderState>();
  final isLoading = true.obs;
  final isSaving = false.obs;

  final titleController = TextEditingController();
  final subtitleController = TextEditingController();
  final subtitle2Controller = TextEditingController();
  final bannerImageController = TextEditingController();
  final bannerImage = Rxn<XFile>();
  final dbRefs = Get.find<FirestoreReferences>();

  final featureBlocks = <Map<String, dynamic>>[].obs;
  final List<TextEditingController> featureTitleControllers = [];
  final List<TextEditingController> featureDescriptionControllers = [];
  final List<TextEditingController> featureImageControllers = [];
  final List<Rx<XFile?>> featureImages = [Rxn<XFile>(), Rxn<XFile>(), Rxn<XFile>()];

  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  StreamSubscription? _settingSubscription;

  @override
  void onReady() {
    super.onReady();
    _loadDataFromSchoolSetting();
  }

  void _loadDataFromSchoolSetting() {
    final settings = institutionSettingController.homePageSettings.value;
    if (settings != null) {
      titleController.text = settings['banner_title'] ?? '';
      subtitleController.text = settings['banner_subtitle'] ?? '';
      subtitle2Controller.text = settings['banner_subtitle2'] ?? '';
      bannerImageController.text = settings['banner_image'] ?? '';

      if (settings['feature_blocks'] != null) {
        featureBlocks.value = (List<Map<String, dynamic>>.from(settings['feature_blocks'])).take(3).toList();
        featureBlocks.sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));
        featureBlocks.asMap().forEach((i, block) {
          while (featureTitleControllers.length <= i) {
            featureTitleControllers.add(TextEditingController());
            featureDescriptionControllers.add(TextEditingController());
            featureImageControllers.add(TextEditingController());
          }
          featureTitleControllers[i].text = block['title'] ?? '';
          featureDescriptionControllers[i].text = block['description'] ?? '';
          featureImageControllers[i].text = block['image'] ?? '';
        });
      }
    } else {
      _settingSubscription?.cancel();
      _settingSubscription = institutionSettingController.homePageSettings.listen((newSetting) {
        if (newSetting == null) return;
        titleController.text = newSetting['banner_title'] ?? '';
        subtitleController.text = newSetting['banner_subtitle'] ?? '';
        subtitle2Controller.text = newSetting['banner_subtitle2'] ?? '';
        bannerImageController.text = newSetting['banner_image'] ?? '';

        if (newSetting['feature_blocks'] != null) {
          featureBlocks.value = (List<Map<String, dynamic>>.from(newSetting['feature_blocks'])).take(3).toList();
          featureBlocks.sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));
          featureBlocks.asMap().forEach((i, block) {
            while (featureTitleControllers.length <= i) {
              featureTitleControllers.add(TextEditingController());
              featureDescriptionControllers.add(TextEditingController());
              featureImageControllers.add(TextEditingController());
            }
            featureTitleControllers[i].text = block['title'] ?? '';
            featureDescriptionControllers[i].text = block['description'] ?? '';
            featureImageControllers[i].text = block['image'] ?? '';
          });
        }
      });
    }
    isLoading.value = false;
  }

  void addFeatureBlock() {
    if (featureBlocks.length >= 3) return;
    featureBlocks.add({
      'id': '${featureBlocks.length + 1}',
      'title': 'Feature ${featureBlocks.length + 1}',
      'description': 'Default description ${featureBlocks.length + 1}',
      'order': featureBlocks.length + 1,
      'image': '',
    });
    featureTitleControllers.add(TextEditingController(text: 'Feature ${featureBlocks.length}'));
    featureDescriptionControllers.add(TextEditingController(text: 'Default description ${featureBlocks.length}'));
    featureImageControllers.add(TextEditingController());
    featureImages.add(Rxn<XFile>());
  }

  Future<void> save({required BuildContext context}) async {
    if (!formKey.currentState!.validate()) return;
    if (isSaving.value) return;

    isSaving.value = true;
    try {
      String bannerImageUrl = bannerImageController.text;
      if (bannerImage.value != null) {
        bannerImageUrl = await _uploadImage(bannerImage.value!, 'banner');
      }

      for (int i = 0; i < featureBlocks.length; i++) {
        featureBlocks[i]['title'] = featureTitleControllers[i].text;
        featureBlocks[i]['description'] = featureDescriptionControllers[i].text;
        if (featureImages[i].value != null) {
          featureBlocks[i]['image'] = await _uploadImage(featureImages[i].value!, 'feature_$i');
        } else {
          featureBlocks[i]['image'] = featureImageControllers[i].text;
        }
      }

      final settings = {
        'banner_title': titleController.text,
        'banner_subtitle': subtitleController.text,
        'banner_subtitle2': subtitle2Controller.text,
        'banner_image': bannerImageUrl,
        'feature_blocks': featureBlocks
            .map(
              (block) => {
                'id': block['id'],
                'title': block['title'],
                'description': block['description'],
                'order': block['order'],
                'image': block['image'],
              },
            )
            .toList(),
      };

      await dbRefs.frontendSettingsRef.doc('home_page').set(settings, SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('settings_saved'));
    } catch (e) {
      debugPrint('Error saving home page settings: $e');
      AppSnackbar.error(context, AppHelper.translate('error_saving_settings'));
    } finally {
      isSaving.value = false;
    }
  }

  Future<String> _uploadImage(XFile image, String type) async {
    String fileName = '${DateTime.now().millisecondsSinceEpoch}_$type.jpg';
    String uploadPath = 'frontend_settings/$fileName';
    final task = await StorageService.uploadFile(file: image, path: uploadPath, contentType: 'image/jpeg');
    return task != null ? await task.ref.getDownloadURL() : '';
  }

  @override
  void onClose() {
    _settingSubscription?.cancel();
    // WidgetsBinding.instance.addPostFrameCallback((_) {
    //   titleController.dispose();
    //   subtitleController.dispose();
    //   subtitle2Controller.dispose();
    //   bannerImageController.dispose();
    //   for (var controller in featureTitleControllers) {
    //     controller.dispose();
    //   }
    //   for (var controller in featureDescriptionControllers) {
    //     controller.dispose();
    //   }
    //   for (var controller in featureImageControllers) {
    //     controller.dispose();
    //   }
    // });

    super.onClose();
  }
}
