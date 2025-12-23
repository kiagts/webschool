import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:universal_platform/universal_platform.dart';

class StorageService {
  static Future<PlatformFile?> pickFile({List<String>? allowedType}) async {
    FilePickerResult? result;

    if ((allowedType ?? []).isEmpty) {
      result = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
    } else {
      result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: allowedType, withData: true);
    }

    if (result != null) {
      PlatformFile? file = result.files.isNotEmpty ? result.files.first : null;
      return file;
    } else {
      return null;
    }
  }

  static Future<XFile?> getImage({required ImageSource source, required BuildContext context, bool disableCrop = false}) async {
    XFile? pickImage = await StorageService.pickImage(source: source);

    print('getting Image $pickImage');

    if (pickImage == null) {
      return null;
    }

    if (disableCrop) {
      print('disable crop $disableCrop');
      return pickImage;
    }

    print(context.mounted);

    //if (context.mounted) {
    CroppedFile? croppedImage = await cropImage(image: pickImage, context: context);
    if (croppedImage == null) return null;
    return XFile(croppedImage.path);
    //}
    return null;
  }

  static Future<XFile?> pickImage({required ImageSource source}) async {
    ImagePicker imagePicker = ImagePicker();
    XFile? pickedFile = await imagePicker.pickImage(source: source);

    print('picked Image $pickedFile');

    if (pickedFile == null) return null;
    return pickedFile;
  }

  static Future<CroppedFile?> cropImage({required XFile image, List<CropAspectRatioPreset>? listCropAR, required BuildContext context}) async {
    CroppedFile? croppedFile = await ImageCropper().cropImage(
      sourcePath: image.path,
      compressQuality: 80,
      maxWidth: 1024,
      maxHeight: 1024,
      compressFormat: ImageCompressFormat.png,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: AppHelper.translate('crop_image').toSentenceCase(),
          toolbarColor: Theme.of(context).colorScheme.primary,
          toolbarWidgetColor: Theme.of(context).cardColor,
          initAspectRatio: CropAspectRatioPreset.original,
          activeControlsWidgetColor: Theme.of(context).colorScheme.primary,
          //lockAspectRatio: true,
          aspectRatioPresets:
              listCropAR ??
              [
                CropAspectRatioPreset.original,
                CropAspectRatioPreset.square,
                CropAspectRatioPreset.ratio3x2,
                CropAspectRatioPreset.ratio4x3,
                CropAspectRatioPreset.ratio5x3,
                CropAspectRatioPreset.ratio5x4,
                CropAspectRatioPreset.ratio7x5,
                CropAspectRatioPreset.ratio16x9,
              ],
        ),
        IOSUiSettings(
          title: AppHelper.translate('crop_image').toSentenceCase(),
          aspectRatioPresets:
              listCropAR ??
              [
                CropAspectRatioPreset.original,
                CropAspectRatioPreset.square,
                CropAspectRatioPreset.ratio3x2,
                CropAspectRatioPreset.ratio4x3,
                CropAspectRatioPreset.ratio5x3,
                CropAspectRatioPreset.ratio5x4,
                CropAspectRatioPreset.ratio7x5,
                CropAspectRatioPreset.ratio16x9,
              ],
        ),
        WebUiSettings(
          context: context,
          background: true,
          size: const CropperSize(height: 300, width: 300),
          viewwMode: WebViewMode.mode_0,
          zoomable: true,
          zoomOnTouch: true,
          zoomOnWheel: true,
          initialAspectRatio: 1 / 1,
        ),
      ],
    );

    if (croppedFile == null) return null;
    return croppedFile;
  }

  static Future<TaskSnapshot?> uploadFile({required String path, required XFile file, String contentType = 'image/jpeg'}) async {
    try {
      final ref = FirebaseStorage.instance.ref(path);
      Uint8List data = await file.readAsBytes();
      return ref.putData(data, SettableMetadata(contentType: contentType));
    } on FirebaseException catch (_) {
      return null;
    }
  }

  static Future<TaskSnapshot?> uploadDocumentFile({required String path, required PlatformFile file, String contentType = 'application/pdf'}) async {
    String extension = file.extension ?? '';

    try {
      final ref = FirebaseStorage.instance.ref(path);
      if (UniversalPlatform.isWeb) {
        Uint8List data = file.bytes!;
        return ref.putData(data, SettableMetadata(contentType: AppHelper.getContentTypeFromExtension(extension)));
      } else {
        return ref.putFile(File(file.path!));
      }
    } on FirebaseException catch (_) {
      return null;
    }
  }

  static Future<TaskSnapshot?> uploadFileData({required String path, required File file}) async {
    try {
      final ref = FirebaseStorage.instance.ref(path);
      return ref.putFile(file);
    } on FirebaseException catch (_) {
      return null;
    }
  }
}
