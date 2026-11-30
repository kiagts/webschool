import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/shared_components/web_image_cropper_dialog.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:universal_platform/universal_platform.dart';

class StorageService {
  static Future<PlatformFile?> pickFile({List<String>? allowedType}) async {
    FilePickerResult? result;

    if ((allowedType ?? []).isEmpty) {
      result = await FilePicker.pickFiles(type: FileType.any, withData: true);
    } else {
      result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowedType,
        withData: true,
      );
    }

    if (result != null) {
      PlatformFile? file = result.files.isNotEmpty ? result.files.first : null;
      return file;
    } else {
      return null;
    }
  }

  static Future<XFile?> getImage({
    required ImageSource source,
    required BuildContext context,
    bool disableCrop = false,
  }) async {
    XFile? pickImage = await StorageService.pickImage(source: source);

    if (pickImage == null) return null;
    if (disableCrop) return pickImage;

    // Khusus Web: gunakan pure-Dart WebImageCropperDialog
    if (kIsWeb) {
      final BuildContext? cropContext = context.mounted ? context : AppRoutes.rootNavigatorKey.currentContext;
      if (cropContext == null || !cropContext.mounted) return null;

      final Uint8List rawBytes = await pickImage.readAsBytes();
      // Resize dulu pakai native browser decoder agar crop instan
      final Uint8List optimizedBytes = await _resizeImageForWeb(rawBytes, maxDimension: 1080);

      if (!cropContext.mounted) return null;
      final Uint8List? croppedBytes = await WebImageCropperDialog.show(
        cropContext,
        imageBytes: optimizedBytes,
      );

      if (croppedBytes == null) return null;
      return XFile.fromData(
        croppedBytes,
        name: 'cropped_${DateTime.now().millisecondsSinceEpoch}.png',
        mimeType: 'image/png',
      );
    }

    // Android & iOS: tetap gunakan image_cropper native
    if (!context.mounted) return null;
    CroppedFile? croppedImage = await cropImage(image: pickImage, context: context);
    if (croppedImage == null) return null;
    return XFile(croppedImage.path);
  }

  static Future<XFile?> pickImage({required ImageSource source}) async {
    ImagePicker imagePicker = ImagePicker();
    XFile? pickedFile = await imagePicker.pickImage(source: source);

    debugPrint('picked Image $pickedFile');

    if (pickedFile == null) return null;
    return pickedFile;
  }

  static Future<CroppedFile?> cropImage({
    required XFile image,
    List<CropAspectRatioPreset>? listCropAR,
    required BuildContext context,
  }) async {
    // Prioritaskan appMaterialContext dari dalam MaterialApp.router
    final BuildContext effectiveContext = context;

    CroppedFile? croppedFile = await ImageCropper().cropImage(
      sourcePath: image.path,
      compressQuality: 80,
      maxWidth: 1024,
      maxHeight: 1024,
      compressFormat: ImageCompressFormat.png,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: AppHelper.translate('crop_image').toSentenceCase(),
          toolbarColor: Theme.of(effectiveContext).colorScheme.primary,
          toolbarWidgetColor: Theme.of(effectiveContext).cardColor,
          initAspectRatio: CropAspectRatioPreset.original,
          activeControlsWidgetColor: Theme.of(effectiveContext).colorScheme.primary,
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
          context: effectiveContext,
          presentStyle: WebPresentStyle.dialog,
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

  static Future<Uint8List> _resizeImageForWeb(
    Uint8List bytes, {
    int maxDimension = 1080,
  }) async {
    try {
      final ui.Codec codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: maxDimension,
      );
      final ui.FrameInfo frame = await codec.getNextFrame();
      final ByteData? byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      frame.image.dispose();
      codec.dispose();
      return byteData?.buffer.asUint8List() ?? bytes;
    } catch (e) {
      debugPrint('Resize for web skipped: $e');
      return bytes;
    }
  }

  static Future<TaskSnapshot?> uploadFile({
    required String path,
    required XFile file,
    String contentType = 'image/jpeg',
  }) async {
    try {
      final ref = FirebaseStorage.instance.ref(path);
      Uint8List data = await file.readAsBytes();
      return ref.putData(data, SettableMetadata(contentType: contentType));
    } on FirebaseException catch (_) {
      return null;
    }
  }

  static Future<TaskSnapshot?> uploadDocumentFile({
    required String path,
    required PlatformFile file,
    String contentType = 'application/pdf',
  }) async {
    String extension = file.extension ?? '';

    try {
      final ref = FirebaseStorage.instance.ref(path);
      if (UniversalPlatform.isWeb) {
        Uint8List data = file.bytes!;
        return ref.putData(
          data,
          SettableMetadata(contentType: AppHelper.getContentTypeFromExtension(extension)),
        );
      } else {
        return ref.putFile(File(file.path!));
      }
    } on FirebaseException catch (_) {
      return null;
    }
  }

  static Future<TaskSnapshot?> uploadFileData({
    required String path,
    required File file,
  }) async {
    try {
      final ref = FirebaseStorage.instance.ref(path);
      return ref.putFile(file);
    } on FirebaseException catch (_) {
      return null;
    }
  }

  // --- NEW: Generate perfectly square PWA icons with transparent padding ---
  static Future<Uint8List?> generateSquareIcon(XFile file, int size) async {
    try {
      final bytes = await file.readAsBytes();
      final originalImage = img.decodeImage(bytes);
      if (originalImage == null) return null;

      // Create a blank square canvas with a transparent background
      final squareCanvas = img.Image(width: size, height: size, numChannels: 4);

      // Resize original image to fit inside the square while maintaining aspect ratio
      final fittedImage = img.copyResize(
        originalImage,
        width: originalImage.width >= originalImage.height ? size : 0,
        height: originalImage.height > originalImage.width ? size : 0,
      );

      // Paste the resized image directly into the center of the square canvas
      int dstX = (size - fittedImage.width) ~/ 2;
      int dstY = (size - fittedImage.height) ~/ 2;
      img.compositeImage(squareCanvas, fittedImage, dstX: dstX, dstY: dstY);

      // Return as PNG to preserve transparency
      return img.encodePng(squareCanvas);
    } catch (e) {
      debugPrint("Error generating square icon: $e");
      return null;
    }
  }

  // --- NEW: Upload raw bytes to Firebase Storage ---
  static Future<TaskSnapshot?> uploadBytes({
    required String path,
    required Uint8List bytes,
    String contentType = 'image/png',
  }) async {
    try {
      final ref = FirebaseStorage.instance.ref(path);
      return ref.putData(bytes, SettableMetadata(contentType: contentType));
    } on FirebaseException catch (_) {
      return null;
    }
  }

  // --- NEW: Delete file by its download URL ---
  static Future<void> deleteFileByUrl(String? url) async {
    if (url == null || url.isEmpty || !url.startsWith('http')) return;
    try {
      await FirebaseStorage.instance.refFromURL(url).delete();
      debugPrint('Successfully deleted old file from storage.');
    } catch (e) {
      debugPrint('Skipped deleting old file (it might not exist): $e');
    }
  }
}
