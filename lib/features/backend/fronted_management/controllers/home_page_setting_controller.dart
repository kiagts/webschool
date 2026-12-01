import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/fronted/feature_block_model.dart';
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

  final sections = <FeatureBlockModel>[].obs;
  final List<TextEditingController> sectionTitleControllers = [];
  final List<TextEditingController> sectionSubtitleControllers = [];
  final List<TextEditingController> sectionDescriptionControllers = [];
  final List<TextEditingController> sectionBackgroundColorControllers = [];
  final List<TextEditingController> sectionStrokeColorControllers = [];
  final List<TextEditingController> sectionStrokeWidthControllers = [];
  final List<TextEditingController> sectionTypeControllers = [];
  final List<List<TextEditingController>> blockTitleControllers = [];
  final List<List<TextEditingController>> blockDescriptionControllers = [];
  final List<List<TextEditingController>> blockImageControllers = [];
  final List<List<TextEditingController>> blockImageShapeControllers = [];
  final List<List<TextEditingController>> blockImageStrokeWidthControllers = [];
  final List<List<TextEditingController>> blockImageStrokeColorControllers = [];
  final List<List<Rx<XFile?>>> blockImages = [];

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

      if (settings['sections'] != null) {
        sections.value = (settings['sections'] as List<dynamic>)
            .map(
              (data) => FeatureBlockModel(
                id: data['id'] as String? ?? '',
                sectionTitle: data['section_title'] as String? ?? '',
                sectionSubtitle: data['section_subtitle'] as String? ?? '',
                sectionDescription: data['section_description'] as String?,
                sectionBackgroundColor: data['section_background_color'] as String?,
                sectionStrokeColor: data['section_stroke_color'] as String?,
                sectionStrokeWidth: (data['section_stroke_width'] as num?)?.toDouble(),
                sectionType: data['section_type'] as String? ?? 'flyer',
                blocks: data['blocks'] != null ? (data['blocks'] as List<dynamic>).map((block) => BlockItem.fromMap(block as Map<String, dynamic>)).toList() : [],
              ),
            )
            .toList();
        sections.asMap().forEach((i, section) {
          while (sectionTitleControllers.length <= i) {
            sectionTitleControllers.add(TextEditingController());
            sectionSubtitleControllers.add(TextEditingController());
            sectionDescriptionControllers.add(TextEditingController());
            sectionBackgroundColorControllers.add(TextEditingController());
            sectionStrokeColorControllers.add(TextEditingController());
            sectionStrokeWidthControllers.add(TextEditingController());
            sectionTypeControllers.add(TextEditingController());
            blockTitleControllers.add([]);
            blockDescriptionControllers.add([]);
            blockImageControllers.add([]);
            blockImageShapeControllers.add([]);
            blockImageStrokeWidthControllers.add([]);
            blockImageStrokeColorControllers.add([]);
            blockImages.add([]);
          }
          sectionTitleControllers[i].text = section.sectionTitle ?? '';
          sectionSubtitleControllers[i].text = section.sectionSubtitle ?? '';
          sectionDescriptionControllers[i].text = section.sectionDescription ?? '';
          sectionBackgroundColorControllers[i].text = section.sectionBackgroundColor ?? '';
          sectionStrokeColorControllers[i].text = section.sectionStrokeColor ?? '';
          sectionStrokeWidthControllers[i].text = section.sectionStrokeWidth?.toString() ?? '';
          sectionTypeControllers[i].text = section.sectionType.toString().split('.').last;

          section.blocks?.asMap().forEach((j, block) {
            while (blockTitleControllers[i].length <= j) {
              blockTitleControllers[i].add(TextEditingController());
              blockDescriptionControllers[i].add(TextEditingController());
              blockImageControllers[i].add(TextEditingController());
              blockImageShapeControllers[i].add(TextEditingController());
              blockImageStrokeWidthControllers[i].add(TextEditingController());
              blockImageStrokeColorControllers[i].add(TextEditingController());
              blockImages[i].add(Rxn<XFile>());
            }
            blockTitleControllers[i][j].text = block.title ?? '';
            blockDescriptionControllers[i][j].text = block.description ?? '';
            blockImageControllers[i][j].text = block.image ?? '';
            blockImageShapeControllers[i][j].text = block.imageShape ?? BlockItem.imageShapeString(ImageShape.none)!;
            blockImageStrokeWidthControllers[i][j].text = block.imageStrokeWidth?.toString() ?? '';
            blockImageStrokeColorControllers[i][j].text = block.imageStrokeColor ?? '';
          });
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

        if (newSetting['sections'] != null) {
          sections.value = (newSetting['sections'] as List<dynamic>)
              .map(
                (data) => FeatureBlockModel(
                  id: data['id'] as String? ?? '',
                  sectionTitle: data['section_title'] as String? ?? '',
                  sectionSubtitle: data['section_subtitle'] as String? ?? '',
                  sectionDescription: data['section_description'] as String?,
                  sectionBackgroundColor: data['section_background_color'] as String?,
                  sectionStrokeColor: data['section_stroke_color'] as String?,
                  sectionStrokeWidth: (data['section_stroke_width'] as num?)?.toDouble(),
                  sectionType: data['section_type'] ?? 'flyer',
                  blocks: data['blocks'] != null ? (data['blocks'] as List<dynamic>).map((block) => BlockItem.fromMap(block as Map<String, dynamic>)).toList() : [],
                ),
              )
              .toList();
          sections.asMap().forEach((i, section) {
            while (sectionTitleControllers.length <= i) {
              sectionTitleControllers.add(TextEditingController());
              sectionSubtitleControllers.add(TextEditingController());
              sectionDescriptionControllers.add(TextEditingController());
              sectionBackgroundColorControllers.add(TextEditingController());
              sectionStrokeColorControllers.add(TextEditingController());
              sectionStrokeWidthControllers.add(TextEditingController());
              sectionTypeControllers.add(TextEditingController());
              blockTitleControllers.add([]);
              blockDescriptionControllers.add([]);
              blockImageControllers.add([]);
              blockImageShapeControllers.add([]);
              blockImageStrokeWidthControllers.add([]);
              blockImageStrokeColorControllers.add([]);
              blockImages.add([]);
            }
            sectionTitleControllers[i].text = section.sectionTitle ?? '';
            sectionSubtitleControllers[i].text = section.sectionSubtitle ?? '';
            sectionDescriptionControllers[i].text = section.sectionDescription ?? '';
            sectionBackgroundColorControllers[i].text = section.sectionBackgroundColor ?? '';
            sectionStrokeColorControllers[i].text = section.sectionStrokeColor ?? '';
            sectionStrokeWidthControllers[i].text = section.sectionStrokeWidth?.toString() ?? '';
            sectionTypeControllers[i].text = section.sectionType.toString().split('.').last;

            section.blocks?.asMap().forEach((j, block) {
              while (blockTitleControllers[i].length <= j) {
                blockTitleControllers[i].add(TextEditingController());
                blockDescriptionControllers[i].add(TextEditingController());
                blockImageControllers[i].add(TextEditingController());
                blockImageShapeControllers[i].add(TextEditingController());
                blockImageStrokeWidthControllers[i].add(TextEditingController());
                blockImageStrokeColorControllers[i].add(TextEditingController());
                blockImages[i].add(Rxn<XFile>());
              }
              blockTitleControllers[i][j].text = block.title ?? '';
              blockDescriptionControllers[i][j].text = block.description ?? '';
              blockImageControllers[i][j].text = block.image ?? '';
              blockImageShapeControllers[i][j].text = block.imageShape ?? BlockItem.imageShapeString(ImageShape.none)!;
              blockImageStrokeWidthControllers[i][j].text = block.imageStrokeWidth?.toString() ?? '';
              blockImageStrokeColorControllers[i][j].text = block.imageStrokeColor ?? '';
            });
          });
        }
        isLoading.value = false;
      });
    }
    isLoading.value = false;
  }

  void addSection() {
    final newSectionIndex = sections.length + 1;
    sections.add(
      FeatureBlockModel(
        id: '$newSectionIndex',
        sectionTitle: 'Section $newSectionIndex',
        sectionSubtitle: 'Subtitle $newSectionIndex',
        sectionType: 'flyer',
        blocks: [],
      ),
    );
    sectionTitleControllers.add(TextEditingController(text: 'Section $newSectionIndex'));
    sectionSubtitleControllers.add(TextEditingController(text: 'Subtitle $newSectionIndex'));
    sectionDescriptionControllers.add(TextEditingController());
    sectionBackgroundColorControllers.add(TextEditingController());
    sectionStrokeColorControllers.add(TextEditingController());
    sectionStrokeWidthControllers.add(TextEditingController());
    sectionTypeControllers.add(TextEditingController(text: 'flyer'));
    blockTitleControllers.add([]);
    blockDescriptionControllers.add([]);
    blockImageControllers.add([]);
    blockImageShapeControllers.add([]);
    blockImageStrokeWidthControllers.add([]);
    blockImageStrokeColorControllers.add([]);
    blockImages.add([]);
  }

  void deleteSection(int sectionIndex) {
    if (sectionIndex < 0 || sectionIndex >= sections.length) return;

    sectionTitleControllers[sectionIndex].dispose();
    sectionSubtitleControllers[sectionIndex].dispose();
    sectionDescriptionControllers[sectionIndex].dispose();
    sectionBackgroundColorControllers[sectionIndex].dispose();
    sectionStrokeColorControllers[sectionIndex].dispose();
    sectionStrokeWidthControllers[sectionIndex].dispose();
    sectionTypeControllers[sectionIndex].dispose();

    for (var controller in blockTitleControllers[sectionIndex]) {
      controller.dispose();
    }
    for (var controller in blockDescriptionControllers[sectionIndex]) {
      controller.dispose();
    }
    for (var controller in blockImageControllers[sectionIndex]) {
      controller.dispose();
    }
    for (var controller in blockImageShapeControllers[sectionIndex]) {
      controller.dispose();
    }
    for (var controller in blockImageStrokeWidthControllers[sectionIndex]) {
      controller.dispose();
    }
    for (var controller in blockImageStrokeColorControllers[sectionIndex]) {
      controller.dispose();
    }

    sections.removeAt(sectionIndex);
    sectionTitleControllers.removeAt(sectionIndex);
    sectionSubtitleControllers.removeAt(sectionIndex);
    sectionDescriptionControllers.removeAt(sectionIndex);
    sectionBackgroundColorControllers.removeAt(sectionIndex);
    sectionStrokeColorControllers.removeAt(sectionIndex);
    sectionStrokeWidthControllers.removeAt(sectionIndex);
    sectionTypeControllers.removeAt(sectionIndex);
    blockTitleControllers.removeAt(sectionIndex);
    blockDescriptionControllers.removeAt(sectionIndex);
    blockImageControllers.removeAt(sectionIndex);
    blockImageShapeControllers.removeAt(sectionIndex);
    blockImageStrokeWidthControllers.removeAt(sectionIndex);
    blockImageStrokeColorControllers.removeAt(sectionIndex);
    blockImages.removeAt(sectionIndex);

    sections.refresh();
  }

  void addBlock(int sectionIndex) {
    final blocks = sections[sectionIndex].blocks ?? [];
    final newBlockIndex = blocks.length + 1;
    blocks.add(
      BlockItem(
        id: '$newBlockIndex',
        title: 'Block $newBlockIndex',
        description: 'Description $newBlockIndex',
        imageShape: BlockItem.imageShapeString(ImageShape.none),
      ),
    );
    sections[sectionIndex].blocks = blocks;
    sections.refresh();

    while (blockTitleControllers[sectionIndex].length <= blocks.length - 1) {
      blockTitleControllers[sectionIndex].add(TextEditingController(text: 'Block $newBlockIndex'));
      blockDescriptionControllers[sectionIndex].add(TextEditingController(text: 'Description $newBlockIndex'));
      blockImageControllers[sectionIndex].add(TextEditingController());
      blockImageShapeControllers[sectionIndex].add(TextEditingController(text: BlockItem.imageShapeString(ImageShape.none)));
      blockImageStrokeWidthControllers[sectionIndex].add(TextEditingController());
      blockImageStrokeColorControllers[sectionIndex].add(TextEditingController());
      blockImages[sectionIndex].add(Rxn<XFile>());
    }
  }

  void deleteBlock(int sectionIndex, int blockIndex) {
    if (sectionIndex < 0 || sectionIndex >= sections.length) return;
    final blocks = sections[sectionIndex].blocks ?? [];
    if (blockIndex < 0 || blockIndex >= blocks.length) return;

    blockTitleControllers[sectionIndex][blockIndex].dispose();
    blockDescriptionControllers[sectionIndex][blockIndex].dispose();
    blockImageControllers[sectionIndex][blockIndex].dispose();
    blockImageShapeControllers[sectionIndex][blockIndex].dispose();
    blockImageStrokeWidthControllers[sectionIndex][blockIndex].dispose();
    blockImageStrokeColorControllers[sectionIndex][blockIndex].dispose();

    blocks.removeAt(blockIndex);
    sections[sectionIndex].blocks = blocks;
    blockTitleControllers[sectionIndex].removeAt(blockIndex);
    blockDescriptionControllers[sectionIndex].removeAt(blockIndex);
    blockImageControllers[sectionIndex].removeAt(blockIndex);
    blockImageShapeControllers[sectionIndex].removeAt(blockIndex);
    blockImageStrokeWidthControllers[sectionIndex].removeAt(blockIndex);
    blockImageStrokeColorControllers[sectionIndex].removeAt(blockIndex);
    blockImages[sectionIndex].removeAt(blockIndex);

    sections.refresh();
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

      for (int i = 0; i < sections.length; i++) {
        sections[i].sectionTitle = sectionTitleControllers[i].text;
        sections[i].sectionSubtitle = sectionSubtitleControllers[i].text;
        sections[i].sectionDescription = sectionDescriptionControllers[i].text;
        sections[i].sectionBackgroundColor = sectionBackgroundColorControllers[i].text;
        sections[i].sectionStrokeColor = sectionStrokeColorControllers[i].text;
        sections[i].sectionStrokeWidth = double.tryParse(sectionStrokeWidthControllers[i].text);
        sections[i].sectionType = sectionTypeControllers[i].text;
        final blocks = sections[i].blocks ?? [];
        for (int j = 0; j < blocks.length; j++) {
          blocks[j].title = blockTitleControllers[i][j].text;
          blocks[j].description = blockDescriptionControllers[i][j].text;
          blocks[j].imageShape = blockImageShapeControllers[i][j].text;
          blocks[j].imageStrokeWidth = double.tryParse(blockImageStrokeWidthControllers[i][j].text);
          blocks[j].imageStrokeColor = blockImageStrokeColorControllers[i][j].text;
          if (blockImages[i][j].value != null) {
            blocks[j].image = await _uploadImage(blockImages[i][j].value!, 'section_${i}_block_$j');
          } else {
            blocks[j].image = blockImageControllers[i][j].text;
          }
        }
        sections[i].blocks = blocks;
      }

      final settings = {
        'banner_title': titleController.text,
        'banner_subtitle': subtitleController.text,
        'banner_subtitle2': subtitle2Controller.text,
        'banner_image': bannerImageUrl,
        'sections': sections.map((section) => section.toFirestore()).toList(),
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
    super.onClose();
  }
}
