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

class AboutPageSettingController extends GetxController {
  final BuildContext context;
  AboutPageSettingController({required this.context});

  final formKey = GlobalKey<FormBuilderState>();
  final isLoading = true.obs;
  final isSaving = false.obs;
  final dbRefs = Get.find<FirestoreReferences>();

  final mainAboutTitleController = TextEditingController(text: 'About');
  final mainAboutSubtitleController = TextEditingController(text: 'Hardware . Software . We Care');
  final mainAboutDescriptionController = TextEditingController();
  final teamExperienceTextController = TextEditingController();
  final headerImageController = TextEditingController();
  final teamExperienceImageController = TextEditingController();
  final aboutItems = <Map<String, dynamic>>[].obs;
  final List<TextEditingController> aboutItemTitleControllers = [];
  final List<TextEditingController> aboutItemSubtitleControllers = [];
  final List<TextEditingController> aboutItemDescriptionControllers = [];
  final List<TextEditingController> aboutItemImageControllers = [];
  final List<Rx<XFile?>> aboutItemImages = [];
  final List<Rx<Color>> aboutItemColors = [];
  final Rx<XFile?> headerImage = Rxn<XFile>();
  final Rx<XFile?> teamExperienceImage = Rxn<XFile>();

  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();

  @override
  void onReady() {
    super.onReady();
    _loadDataFromSchoolSetting();
  }

  void _loadDataFromSchoolSetting() {
    final settings = institutionSettingController.aboutPageSettings.value;
    if (settings != null) {
      mainAboutTitleController.text = settings['main_about_title'] ?? 'About';
      mainAboutSubtitleController.text = settings['main_about_subtitle'] ?? 'Hardware . Software . We Care';
      mainAboutDescriptionController.text = settings['main_about_description'] ?? '';
      teamExperienceTextController.text = settings['team_experience_text'] ?? '';
      headerImageController.text = settings['header_image'] ?? '';
      teamExperienceImageController.text = settings['team_experience_image'] ?? '';

      if (settings['about_items'] != null) {
        aboutItems.value = List<Map<String, dynamic>>.from(settings['about_items']);
        aboutItems.asMap().forEach((i, item) {
          while (aboutItemTitleControllers.length <= i) {
            aboutItemTitleControllers.add(TextEditingController());
            aboutItemSubtitleControllers.add(TextEditingController());
            aboutItemDescriptionControllers.add(TextEditingController());
            aboutItemImageControllers.add(TextEditingController());
            aboutItemImages.add(Rxn<XFile>());
            aboutItemColors.add(Rx<Color>(Colors.blue));
          }
          aboutItemTitleControllers[i].text = item['title'] ?? '';
          aboutItemSubtitleControllers[i].text = item['subtitle'] ?? '';
          aboutItemDescriptionControllers[i].text = item['description'] ?? '';
          aboutItemImageControllers[i].text = item['image'] ?? '';
          aboutItemColors[i].value = Color(int.parse(item['color'] ?? '0xFF0000FF'));
        });
      }
    }
    isLoading.value = false;
  }

  void addAboutItem() {
    aboutItems.add({
      'id': '${aboutItems.length + 1}',
      'title': 'Item ${aboutItems.length + 1}',
      'subtitle': '',
      'description': 'Default description ${aboutItems.length + 1}',
      'image': '',
      'color': '0xFF0000FF',
    });
    aboutItemTitleControllers.add(TextEditingController(text: 'Item ${aboutItems.length}'));
    aboutItemSubtitleControllers.add(TextEditingController());
    aboutItemDescriptionControllers.add(TextEditingController(text: 'Default description ${aboutItems.length}'));
    aboutItemImageControllers.add(TextEditingController());
    aboutItemImages.add(Rxn<XFile>());
    aboutItemColors.add(Rx<Color>(Colors.blue));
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

      for (int i = 0; i < aboutItems.length; i++) {
        aboutItems[i]['title'] = aboutItemTitleControllers[i].text;
        aboutItems[i]['subtitle'] = aboutItemSubtitleControllers[i].text;
        aboutItems[i]['description'] = aboutItemDescriptionControllers[i].text;
        aboutItems[i]['color'] = '0x${aboutItemColors[i].value.value.toRadixString(16).padLeft(8, '0')}';
        if (aboutItemImages[i].value != null) {
          aboutItems[i]['image'] = await _uploadImage(aboutItemImages[i].value!, 'about_item_$i');
        } else {
          aboutItems[i]['image'] = aboutItemImageControllers[i].text;
        }
      }

      final settings = {
        'main_about_title': mainAboutTitleController.text,
        'main_about_subtitle': mainAboutSubtitleController.text,
        'main_about_description': mainAboutDescriptionController.text,
        'header_image': headerImageUrl,
        'about_items': aboutItems
            .map(
              (item) => {
                'id': item['id'],
                'title': item['title'],
                'subtitle': item['subtitle'],
                'description': item['description'],
                'image': item['image'],
                'color': item['color'],
              },
            )
            .toList(),
        'team_experience_text': teamExperienceTextController.text,
        'team_experience_image': teamExperienceImageUrl,
      };

      await dbRefs.frontendSettingsRef.doc('about_page').set(settings, SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('settings_saved'));
    } catch (e) {
      debugPrint('Error saving about page settings: $e');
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
    // mainAboutTitleController.dispose();
    // mainAboutSubtitleController.dispose();
    // mainAboutDescriptionController.dispose();
    // teamExperienceTextController.dispose();
    // headerImageController.dispose();
    // teamExperienceImageController.dispose();
    // for (var controller in aboutItemTitleControllers) controller.dispose();
    // for (var controller in aboutItemSubtitleControllers) controller.dispose();
    // for (var controller in aboutItemDescriptionControllers) controller.dispose();
    // for (var controller in aboutItemImageControllers) controller.dispose();
    super.onClose();
  }
}
