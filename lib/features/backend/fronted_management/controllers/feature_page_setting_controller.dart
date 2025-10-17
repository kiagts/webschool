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

class FeaturePageSettingController extends GetxController {
  final BuildContext context;
  FeaturePageSettingController({required this.context});

  final formKey = GlobalKey<FormBuilderState>();
  final isLoading = true.obs;
  final isSaving = false.obs;

  final mainFeatureTitleController = TextEditingController(text: 'Feature');
  final mainFeatureSubtitleController = TextEditingController(text: 'Hardware . Software . We Care');
  final mainFeatureDescriptionController = TextEditingController();
  final teamExperienceTextController = TextEditingController();
  final headerImageController = TextEditingController();
  final teamExperienceImageController = TextEditingController();
  final technologyBeliefs = <Map<String, dynamic>>[].obs;
  final List<TextEditingController> beliefTitleControllers = [];
  final List<TextEditingController> beliefSubtitleControllers = [];
  final List<TextEditingController> beliefDescriptionControllers = [];
  final List<TextEditingController> beliefImageControllers = [];
  final List<Rx<XFile?>> beliefImages = [];
  final List<Rx<Color>> beliefColors = [];
  final Rx<XFile?> headerImage = Rxn<XFile>();
  final Rx<XFile?> teamExperienceImage = Rxn<XFile>();

  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  final dbRefs = Get.find<FirestoreReferences>();
  StreamSubscription? _settingSubscription;

  @override
  void onReady() {
    super.onReady();
    _loadDataFromSchoolSetting();
  }

  void _loadDataFromSchoolSetting() {
    final settings = institutionSettingController.featurePageSettings.value;
    if (settings != null) {
      mainFeatureTitleController.text = settings['main_feature_title'] ?? 'Feature';
      mainFeatureSubtitleController.text = settings['main_feature_subtitle'] ?? 'Hardware . Software . We Care';
      mainFeatureDescriptionController.text = settings['main_feature_description'] ?? '';
      teamExperienceTextController.text = settings['team_experience_text'] ?? '';
      headerImageController.text = settings['header_image'] ?? '';
      teamExperienceImageController.text = settings['team_experience_image'] ?? '';

      if (settings['technology_beliefs'] != null) {
        technologyBeliefs.value = List<Map<String, dynamic>>.from(settings['technology_beliefs']);
        technologyBeliefs.sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
        technologyBeliefs.asMap().forEach((i, belief) {
          while (beliefTitleControllers.length <= i) {
            beliefTitleControllers.add(TextEditingController());
            beliefSubtitleControllers.add(TextEditingController());
            beliefDescriptionControllers.add(TextEditingController());
            beliefImageControllers.add(TextEditingController());
            beliefImages.add(Rxn<XFile>());
            beliefColors.add(Rx<Color>(Colors.blue));
          }
          beliefTitleControllers[i].text = belief['title'] ?? '';
          beliefSubtitleControllers[i].text = belief['subtitle'] ?? '';
          beliefDescriptionControllers[i].text = belief['description'] ?? '';
          beliefImageControllers[i].text = belief['image'] ?? '';
          beliefColors[i].value = Color(belief['color'] ?? Colors.blue.value);
        });
      } else {
        technologyBeliefs.value = [
          {
            'id': '1',
            'title': 'Biometric',
            'subtitle': 'Abensi Kehadiran',
            'description': 'Default biometric belief description',
            'image': '',
            'color': Colors.blue.value,
          },
        ];
        beliefTitleControllers.add(TextEditingController(text: 'Biometric'));
        beliefSubtitleControllers.add(TextEditingController(text: 'Abensi Kehadiran'));
        beliefDescriptionControllers.add(TextEditingController(text: 'Default biometric belief description'));
        beliefImageControllers.add(TextEditingController());
        beliefImages.add(Rxn<XFile>());
        beliefColors.add(Rx<Color>(Colors.blue));
      }
    } else {
      _settingSubscription?.cancel();
      _settingSubscription = institutionSettingController.featurePageSettings.listen((newSetting) {
        if (newSetting == null) return;
        mainFeatureTitleController.text = newSetting['main_feature_title'] ?? 'Feature';
        mainFeatureSubtitleController.text = newSetting['main_feature_subtitle'] ?? 'Hardware . Software . We Care';
        mainFeatureDescriptionController.text = newSetting['main_feature_description'] ?? '';
        teamExperienceTextController.text = newSetting['team_experience_text'] ?? '';
        headerImageController.text = newSetting['header_image'] ?? '';
        teamExperienceImageController.text = newSetting['team_experience_image'] ?? '';

        if (newSetting['technology_beliefs'] != null) {
          technologyBeliefs.value = List<Map<String, dynamic>>.from(newSetting['technology_beliefs']);
          technologyBeliefs.sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
          technologyBeliefs.asMap().forEach((i, belief) {
            while (beliefTitleControllers.length <= i) {
              beliefTitleControllers.add(TextEditingController());
              beliefSubtitleControllers.add(TextEditingController());
              beliefDescriptionControllers.add(TextEditingController());
              beliefImageControllers.add(TextEditingController());
              beliefImages.add(Rxn<XFile>());
              beliefColors.add(Rx<Color>(Colors.blue));
            }
            beliefTitleControllers[i].text = belief['title'] ?? '';
            beliefSubtitleControllers[i].text = belief['subtitle'] ?? '';
            beliefDescriptionControllers[i].text = belief['description'] ?? '';
            beliefImageControllers[i].text = belief['image'] ?? '';
            beliefColors[i].value = Color(belief['color'] ?? Colors.blue.value);
          });
        }
      });
    }
    isLoading.value = false;
  }

  void addTechnologyBelief() {
    if (technologyBeliefs.length >= 3) return;
    final newId = (technologyBeliefs.length + 1).toString();
    technologyBeliefs.add({
      'id': newId,
      'title': 'Belief $newId',
      'subtitle': 'Default subtitle $newId',
      'description': 'Default description $newId',
      'image': '',
      'color': Colors.blue.value,
    });
    beliefTitleControllers.add(TextEditingController(text: 'Belief $newId'));
    beliefSubtitleControllers.add(TextEditingController(text: 'Default subtitle $newId'));
    beliefDescriptionControllers.add(TextEditingController(text: 'Default description $newId'));
    beliefImageControllers.add(TextEditingController());
    beliefImages.add(Rxn<XFile>());
    beliefColors.add(Rx<Color>(Colors.blue));
  }

  void removeTechnologyBelief(int index) {
    if (technologyBeliefs.length <= 1) {
      AppSnackbar.error(context, AppHelper.translate('at_least_one_belief_required'));
      return;
    }
    technologyBeliefs.removeAt(index);
    beliefTitleControllers[index].dispose();
    beliefSubtitleControllers[index].dispose();
    beliefDescriptionControllers[index].dispose();
    beliefImageControllers[index].dispose();
    beliefTitleControllers.removeAt(index);
    beliefSubtitleControllers.removeAt(index);
    beliefDescriptionControllers.removeAt(index);
    beliefImageControllers.removeAt(index);
    beliefImages.removeAt(index);
    beliefColors.removeAt(index);
  }

  Future<void> save({required BuildContext context}) async {
    if (!formKey.currentState!.validate()) return;
    if (isSaving.value) return;

    isSaving.value = true;
    try {
      String headerImageUrl = headerImageController.text;
      if (headerImage.value != null) {
        headerImageUrl = await _uploadImage(headerImage.value!, 'header');
      }

      String teamExperienceImageUrl = teamExperienceImageController.text;
      if (teamExperienceImage.value != null) {
        teamExperienceImageUrl = await _uploadImage(teamExperienceImage.value!, 'team_experience');
      }

      for (int i = 0; i < technologyBeliefs.length; i++) {
        technologyBeliefs[i]['title'] = beliefTitleControllers[i].text;
        technologyBeliefs[i]['subtitle'] = beliefSubtitleControllers[i].text;
        technologyBeliefs[i]['description'] = beliefDescriptionControllers[i].text;
        if (beliefImages[i].value != null) {
          technologyBeliefs[i]['image'] = await _uploadImage(beliefImages[i].value!, 'belief_$i');
        } else {
          technologyBeliefs[i]['image'] = beliefImageControllers[i].text;
        }
        technologyBeliefs[i]['color'] = beliefColors[i].value.value;
      }

      final settings = {
        'main_feature_title': mainFeatureTitleController.text,
        'main_feature_subtitle': mainFeatureSubtitleController.text,
        'main_feature_description': mainFeatureDescriptionController.text,
        'header_image': headerImageUrl,
        'team_experience_text': teamExperienceTextController.text,
        'team_experience_image': teamExperienceImageUrl,
        'technology_beliefs': technologyBeliefs
            .map(
              (belief) => {
                'id': belief['id'],
                'title': belief['title'],
                'subtitle': belief['subtitle'],
                'description': belief['description'],
                'image': belief['image'],
                'color': belief['color'],
              },
            )
            .toList(),
      };

      await dbRefs.frontendSettingsRef.doc('feature_page').set(settings, SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('settings_saved'));
    } catch (e) {
      debugPrint('Error saving feature page settings: $e');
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
    // mainFeatureTitleController.dispose();
    // mainFeatureSubtitleController.dispose();
    // mainFeatureDescriptionController.dispose();
    // teamExperienceTextController.dispose();
    // headerImageController.dispose();
    // teamExperienceImageController.dispose();
    // for (var controller in beliefTitleControllers) {
    //   controller.dispose();
    // }
    // for (var controller in beliefSubtitleControllers) {
    //   controller.dispose();
    // }
    // for (var controller in beliefDescriptionControllers) {
    //   controller.dispose();
    // }
    // for (var controller in beliefImageControllers) {
    //   controller.dispose();
    // }
    super.onClose();
  }
}
