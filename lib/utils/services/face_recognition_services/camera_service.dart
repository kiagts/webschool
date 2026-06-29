import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart' show InputImageRotation;

class CameraService {
  CameraController? _cameraController;
  CameraController? get cameraController => _cameraController;

  InputImageRotation? _cameraRotation;
  InputImageRotation? get cameraRotation => _cameraRotation;

  String? _imagePath;
  String? get imagePath => _imagePath;

  Future<void> initialize({bool front = true}) async {
    // Jika controller sudah ada, cek apakah arah lensanya sama dengan yang diminta
    if (_cameraController != null) {
      final currentDirection = _cameraController!.description.lensDirection;
      final requestedDirection = front ? CameraLensDirection.front : CameraLensDirection.back;

      if (currentDirection == requestedDirection) {
        return; // Kamera yang diminta sudah aktif, tidak perlu re-initialize
      } else {
        // Jika arah lensa berbeda, bersihkan kamera lama sebelum membuat yang baru
        await stopImageStreamIfActive();
        await _cameraController?.dispose();
        _cameraController = null;
      }
    }

    CameraDescription description = await _getCameraDescription(front: front);
    await _setupCameraController(description: description);
    _cameraRotation = rotationIntToImageRotation(description.sensorOrientation);
  }

  bool get isStreamingImages => _cameraController?.value.isStreamingImages ?? false;

  Future<void> stopImageStreamIfActive() async {
    if (_cameraController != null && _cameraController!.value.isStreamingImages) {
      await _cameraController!.stopImageStream();
    }
  }

  Future<CameraDescription> _getCameraDescription({required bool front}) async {
    List<CameraDescription> cameras = await availableCameras();
    final targetDirection = front ? CameraLensDirection.front : CameraLensDirection.back;

    return cameras.firstWhere(
      (CameraDescription camera) => camera.lensDirection == targetDirection,
      // Fallback: Jika kamera belakang/depan yang dicari tidak ada,
      // gunakan kamera pertama yang tersedia agar aplikasi tidak crash.
      orElse: () => cameras.first,
    );
  }

  Future _setupCameraController({
    required CameraDescription description,
  }) async {
    _cameraController = CameraController(
      description,
      ResolutionPreset.high,
      enableAudio: false,
    );
    await _cameraController?.initialize();
  }

  InputImageRotation rotationIntToImageRotation(int rotation) {
    switch (rotation) {
      case 90:
        return InputImageRotation.rotation90deg;
      case 180:
        return InputImageRotation.rotation180deg;
      case 270:
        return InputImageRotation.rotation270deg;
      default:
        return InputImageRotation.rotation0deg;
    }
  }

  Future<XFile?> takePicture() async {
    assert(_cameraController != null, 'Camera controller not initialized');
    if (_cameraController!.value.isStreamingImages) {
      await _cameraController!.stopImageStream();
    }
    XFile? file = await _cameraController?.takePicture();
    _imagePath = file?.path;
    return file;
  }

  Size getImageSize() {
    assert(_cameraController != null, 'Camera controller not initialized');
    assert(
      _cameraController!.value.previewSize != null,
      'Preview size is null',
    );
    return Size(
      _cameraController!.value.previewSize!.height,
      _cameraController!.value.previewSize!.width,
    );
  }

  // Catatan: Fungsi ini tetap dipertahankan jika Anda ingin mem-passing CameraDescription
  // secara eksplisit dari UI (misalnya untuk fitur toggle camera button).
  Future<void> switchCamera(CameraDescription newCamera) async {
    // 1. Hentikan stream dan buang controller lama
    await stopImageStreamIfActive();
    await _cameraController?.dispose();

    // 2. Buat controller baru untuk lensa yang baru
    _cameraController = CameraController(
      newCamera,
      ResolutionPreset.high,
      enableAudio: false,
    );

    // 3. Inisialisasi ulang
    await _cameraController?.initialize();

    // 4. SANGAT PENTING: Perbarui rotasi gambar agar ML Kit bisa membaca wajah dengan benar
    _cameraRotation = rotationIntToImageRotation(newCamera.sensorOrientation);
  }

  Future<void> dispose() async {
    await stopImageStreamIfActive(); // Aman untuk ditambahkan agar stream pasti berhenti
    await _cameraController?.dispose();
    _cameraController = null;
  }
}
