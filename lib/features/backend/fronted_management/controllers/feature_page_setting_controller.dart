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

class FeaturePageSettingController extends GetxController {
  final BuildContext context;
  FeaturePageSettingController({required this.context});

  final formKey = GlobalKey<FormBuilderState>();
  final isLoading = true.obs;
  final isSaving = false.obs;

  final headerImageController = TextEditingController();
  final headerImage = Rxn<XFile>();
  final sections = <FeatureBlockModel>[].obs;
  final List<TextEditingController> sectionTitleControllers = [];
  final List<TextEditingController> sectionSubtitleControllers = [];
  final List<TextEditingController> sectionDescriptionControllers = [];
  final List<TextEditingController> sectionBackgroundColorControllers = [];
  final List<TextEditingController> sectionTypeControllers = [];
  final List<TextEditingController> sectionStrokeColorControllers = [];
  final List<TextEditingController> sectionStrokeWidthControllers = [];
  final List<List<TextEditingController>> blockTitleControllers = [];
  final List<List<TextEditingController>> blockDescriptionControllers = [];
  final List<List<TextEditingController>> blockImageControllers = [];
  final List<List<TextEditingController>> blockImageShapeControllers = [];
  final List<List<Rx<XFile?>>> blockImages = [];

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
      headerImageController.text = settings['header_image'] ?? '';

      if (settings['sections'] != null) {
        sections.value = (settings['sections'] as List<dynamic>).map((data) => FeatureBlockModel.fromMap(data as Map<String, dynamic>)).toList();
        sections.sort((a, b) => (a.id ?? '').compareTo(b.id ?? ''));
        sections.asMap().forEach((i, section) {
          while (sectionTitleControllers.length <= i) {
            sectionTitleControllers.add(TextEditingController());
            sectionSubtitleControllers.add(TextEditingController());
            sectionDescriptionControllers.add(TextEditingController());
            sectionBackgroundColorControllers.add(TextEditingController());
            sectionTypeControllers.add(TextEditingController());
            sectionStrokeColorControllers.add(TextEditingController());
            sectionStrokeWidthControllers.add(TextEditingController());
            blockTitleControllers.add([]);
            blockDescriptionControllers.add([]);
            blockImageControllers.add([]);
            blockImageShapeControllers.add([]);
            blockImages.add([]);
          }
          sectionTitleControllers[i].text = section.sectionTitle ?? '';
          sectionSubtitleControllers[i].text = section.sectionSubtitle ?? '';
          sectionDescriptionControllers[i].text = section.sectionDescription ?? '';
          sectionBackgroundColorControllers[i].text = section.sectionBackgroundColor ?? '#0000FF';
          sectionTypeControllers[i].text = section.sectionType ?? 'flyer';
          sectionStrokeColorControllers[i].text = section.sectionStrokeColor ?? '#000000';
          sectionStrokeWidthControllers[i].text = (section.sectionStrokeWidth ?? 0).toString();

          section.blocks?.asMap().forEach((j, block) {
            while (blockTitleControllers[i].length <= j) {
              blockTitleControllers[i].add(TextEditingController());
              blockDescriptionControllers[i].add(TextEditingController());
              blockImageControllers[i].add(TextEditingController());
              blockImageShapeControllers[i].add(TextEditingController());
              blockImages[i].add(Rxn<XFile>());
            }
            blockTitleControllers[i][j].text = block.title ?? '';
            blockDescriptionControllers[i][j].text = block.description ?? '';
            blockImageControllers[i][j].text = block.image ?? '';
            blockImageShapeControllers[i][j].text = block.imageShape ?? BlockItem.imageShapeString(ImageShape.none)!;
          });
        });
      } else {
        sections.value = [
          FeatureBlockModel(
            id: '1',
            sectionTitle: 'Biometric',
            sectionSubtitle: 'Abensi Kehadiran',
            sectionDescription: 'Default biometric section description',
            sectionBackgroundColor: '#0000FF',
            sectionType: 'flyer',
            sectionStrokeColor: '#000000',
            sectionStrokeWidth: 0,
            blocks: [],
          ),
        ];
        sectionTitleControllers.add(TextEditingController(text: 'Biometric'));
        sectionSubtitleControllers.add(TextEditingController(text: 'Abensi Kehadiran'));
        sectionDescriptionControllers.add(TextEditingController(text: 'Default biometric section description'));
        sectionBackgroundColorControllers.add(TextEditingController(text: '#0000FF'));
        sectionTypeControllers.add(TextEditingController(text: 'flyer'));
        sectionStrokeColorControllers.add(TextEditingController(text: '#000000'));
        sectionStrokeWidthControllers.add(TextEditingController(text: '0'));
        blockTitleControllers.add([]);
        blockDescriptionControllers.add([]);
        blockImageControllers.add([]);
        blockImageShapeControllers.add([]);
        blockImages.add([]);
      }
    } else {
      _settingSubscription?.cancel();
      _settingSubscription = institutionSettingController.featurePageSettings.listen((newSetting) {
        if (newSetting == null) return;
        headerImageController.text = newSetting['header_image'] ?? '';

        if (newSetting['sections'] != null) {
          sections.value = (newSetting['sections'] as List<dynamic>).map((data) => FeatureBlockModel.fromMap(data as Map<String, dynamic>)).toList();
          sections.sort((a, b) => (a.id ?? '').compareTo(b.id ?? ''));
          sections.asMap().forEach((i, section) {
            while (sectionTitleControllers.length <= i) {
              sectionTitleControllers.add(TextEditingController());
              sectionSubtitleControllers.add(TextEditingController());
              sectionDescriptionControllers.add(TextEditingController());
              sectionBackgroundColorControllers.add(TextEditingController());
              sectionTypeControllers.add(TextEditingController());
              sectionStrokeColorControllers.add(TextEditingController());
              sectionStrokeWidthControllers.add(TextEditingController());
              blockTitleControllers.add([]);
              blockDescriptionControllers.add([]);
              blockImageControllers.add([]);
              blockImageShapeControllers.add([]);
              blockImages.add([]);
            }
            sectionTitleControllers[i].text = section.sectionTitle ?? '';
            sectionSubtitleControllers[i].text = section.sectionSubtitle ?? '';
            sectionDescriptionControllers[i].text = section.sectionDescription ?? '';
            sectionBackgroundColorControllers[i].text = section.sectionBackgroundColor ?? '#0000FF';
            sectionTypeControllers[i].text = section.sectionType ?? 'flyer';
            sectionStrokeColorControllers[i].text = section.sectionStrokeColor ?? '#000000';
            sectionStrokeWidthControllers[i].text = (section.sectionStrokeWidth ?? 0).toString();

            section.blocks?.asMap().forEach((j, block) {
              while (blockTitleControllers[i].length <= j) {
                blockTitleControllers[i].add(TextEditingController());
                blockDescriptionControllers[i].add(TextEditingController());
                blockImageControllers[i].add(TextEditingController());
                blockImageShapeControllers[i].add(TextEditingController());
                blockImages[i].add(Rxn<XFile>());
              }
              blockTitleControllers[i][j].text = block.title ?? '';
              blockDescriptionControllers[i][j].text = block.description ?? '';
              blockImageControllers[i][j].text = block.image ?? '';
              blockImageShapeControllers[i][j].text = block.imageShape ?? BlockItem.imageShapeString(ImageShape.none)!;
            });
          });
        }
        isLoading.value = false;
      });
    }
    isLoading.value = false;
  }

  void addSection() {
    if (sections.length >= 3) {
      AppSnackbar.error(context, AppHelper.translate('max_sections_reached'));
      return;
    }
    final newId = (sections.length + 1).toString();
    sections.add(
      FeatureBlockModel(
        id: newId,
        sectionTitle: 'Section $newId',
        sectionSubtitle: 'Subtitle $newId',
        sectionDescription: 'Description $newId',
        sectionBackgroundColor: '#0000FF',
        sectionType: 'flyer',
        sectionStrokeColor: '#000000',
        sectionStrokeWidth: 0,
        blocks: [],
      ),
    );
    sectionTitleControllers.add(TextEditingController(text: 'Section $newId'));
    sectionSubtitleControllers.add(TextEditingController(text: 'Subtitle $newId'));
    sectionDescriptionControllers.add(TextEditingController(text: 'Description $newId'));
    sectionBackgroundColorControllers.add(TextEditingController(text: '#0000FF'));
    sectionTypeControllers.add(TextEditingController(text: 'flyer'));
    sectionStrokeColorControllers.add(TextEditingController(text: '#000000'));
    sectionStrokeWidthControllers.add(TextEditingController(text: '0'));
    blockTitleControllers.add([]);
    blockDescriptionControllers.add([]);
    blockImageControllers.add([]);
    blockImageShapeControllers.add([]);
    blockImages.add([]);
  }

  void removeSection(int index) {
    if (sections.length <= 1) {
      AppSnackbar.error(context, AppHelper.translate('at_least_one_section_required'));
      return;
    }
    sectionTitleControllers[index].dispose();
    sectionSubtitleControllers[index].dispose();
    sectionDescriptionControllers[index].dispose();
    sectionBackgroundColorControllers[index].dispose();
    sectionTypeControllers[index].dispose();
    sectionStrokeColorControllers[index].dispose();
    sectionStrokeWidthControllers[index].dispose();
    for (var controller in blockTitleControllers[index]) {
      controller.dispose();
    }
    for (var controller in blockDescriptionControllers[index]) {
      controller.dispose();
    }
    for (var controller in blockImageControllers[index]) {
      controller.dispose();
    }
    for (var controller in blockImageShapeControllers[index]) {
      controller.dispose();
    }
    sections.removeAt(index);
    sectionTitleControllers.removeAt(index);
    sectionSubtitleControllers.removeAt(index);
    sectionDescriptionControllers.removeAt(index);
    sectionBackgroundColorControllers.removeAt(index);
    sectionTypeControllers.removeAt(index);
    sectionStrokeColorControllers.removeAt(index);
    sectionStrokeWidthControllers.removeAt(index);
    blockTitleControllers.removeAt(index);
    blockDescriptionControllers.removeAt(index);
    blockImageControllers.removeAt(index);
    blockImageShapeControllers.removeAt(index);
    blockImages.removeAt(index);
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
      blockImages[sectionIndex].add(Rxn<XFile>());
    }
  }

  void removeBlock(int sectionIndex, int blockIndex) {
    if (sectionIndex < 0 || sectionIndex >= sections.length) return;
    final blocks = sections[sectionIndex].blocks ?? [];
    if (blockIndex < 0 || blockIndex >= blocks.length) return;

    blockTitleControllers[sectionIndex][blockIndex].dispose();
    blockDescriptionControllers[sectionIndex][blockIndex].dispose();
    blockImageControllers[sectionIndex][blockIndex].dispose();
    blockImageShapeControllers[sectionIndex][blockIndex].dispose();

    blocks.removeAt(blockIndex);
    sections[sectionIndex].blocks = blocks;
    blockTitleControllers[sectionIndex].removeAt(blockIndex);
    blockDescriptionControllers[sectionIndex].removeAt(blockIndex);
    blockImageControllers[sectionIndex].removeAt(blockIndex);
    blockImageShapeControllers[sectionIndex].removeAt(blockIndex);
    blockImages[sectionIndex].removeAt(blockIndex);

    sections.refresh();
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

      for (int i = 0; i < sections.length; i++) {
        sections[i].sectionTitle = sectionTitleControllers[i].text;
        sections[i].sectionSubtitle = sectionSubtitleControllers[i].text;
        sections[i].sectionDescription = sectionDescriptionControllers[i].text;
        sections[i].sectionBackgroundColor = sectionBackgroundColorControllers[i].text;
        sections[i].sectionType = sectionTypeControllers[i].text;
        sections[i].sectionStrokeColor = sectionStrokeColorControllers[i].text;
        sections[i].sectionStrokeWidth = double.tryParse(sectionStrokeWidthControllers[i].text);
        final blocks = sections[i].blocks ?? [];
        for (int j = 0; j < blocks.length; j++) {
          blocks[j].title = blockTitleControllers[i][j].text;
          blocks[j].description = blockDescriptionControllers[i][j].text;
          blocks[j].imageShape = blockImageShapeControllers[i][j].text;
          if (blockImages[i][j].value != null) {
            blocks[j].image = await _uploadImage(blockImages[i][j].value!, 'section_${i}_block_$j');
          } else {
            blocks[j].image = blockImageControllers[i][j].text;
          }
        }
        sections[i].blocks = blocks;
      }

      final settings = {
        'header_image': headerImageUrl,
        'sections': sections.map((section) => section.toFirestore()).toList(),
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
    headerImageController.dispose();
    for (var controller in sectionTitleControllers) {
      controller.dispose();
    }
    for (var controller in sectionSubtitleControllers) {
      controller.dispose();
    }
    for (var controller in sectionDescriptionControllers) {
      controller.dispose();
    }
    for (var controller in sectionBackgroundColorControllers) {
      controller.dispose();
    }
    for (var controller in sectionTypeControllers) {
      controller.dispose();
    }
    for (var controller in sectionStrokeColorControllers) {
      controller.dispose();
    }
    for (var controller in sectionStrokeWidthControllers) {
      controller.dispose();
    }
    for (var list in blockTitleControllers) {
      for (var controller in list) {
        controller.dispose();
      }
    }
    for (var list in blockDescriptionControllers) {
      for (var controller in list) {
        controller.dispose();
      }
    }
    for (var list in blockImageControllers) {
      for (var controller in list) {
        controller.dispose();
      }
    }
    for (var list in blockImageShapeControllers) {
      for (var controller in list) {
        controller.dispose();
      }
    }
    super.onClose();
  }
}
