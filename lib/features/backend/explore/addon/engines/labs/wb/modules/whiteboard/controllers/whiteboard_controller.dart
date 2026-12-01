// ============================================================================
// [SKULHUB] PENGGANTI WhiteboardController UNTUK LAB ADDON
// Kode lab dipindahkan utuh dari aplikasi papan tulis. File ini menggantikan
// controller papan (±11 ribu baris) dengan API kecil yang benar-benar dipakai lab:
//   • labPauseDepth             — dipertahankan (tidak ada loop papan di Skulhub)
//   • labItemVisible(id)        — materi bawaan yang disembunyikan superadmin
//   • proInsertImage            — "Simpan gambar" (PNG → bagikan/unduh)
//   • proInsertText / kartu     — teks disalin ke clipboard
//   • proLoadModelForPreview    — model 3D dari paket addon (aset) / URL / bawaan
//   • showCustomNotification    — toast di atas lab
// Fungsi khusus papan (menaruh objek 3D di papan) tidak tersedia → tombolnya disembunyikan.
// ============================================================================

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_notify.dart';

import '../../../models/anatomy_models.dart';
import '../../../models/object_3d_models.dart';

class WhiteboardController {
  WhiteboardController({this.visibleIds = const <String>{}, this.assetBytes, this.assetUrl, this.initialSub});

  /// Id materi bawaan yang aktif (kosong = semua tampil).
  final Set<String> visibleIds;

  /// Aset paket addon: "assets/models/anatomy/heart.glb" → byte (zip) atau URL (paket terbitan).
  final Uint8List? Function(String path)? assetBytes;
  final String? Function(String path)? assetUrl;

  /// Sub-tab awal (mis. tab grammar Lab Bahasa Inggris).
  int? initialSub;

  /// Nilai awal parameter percobaan (materi tambahan experiment_preset).
  Map<String, double> initialParams = const <String, double>{};

  int labPauseDepth = 0;

  /// Aset bawaan lab di luar bundle (Firebase Storage `lab_assets/`), diisi oleh engine lab.
  static Future<Uint8List?> Function(String appPath)? externalAsset;

  /// Skulhub tidak punya papan: tombol "taruh di papan" model 3D disembunyikan.
  bool get canInsertToBoard => false;
  bool get canPickFiles => false;

  bool labItemVisible(String id) => visibleIds.isEmpty || visibleIds.contains(id);

  /// Context terakhir untuk toast (dipakai notifikasi modern).
  BuildContext? context;

  // ---------------------------------------------------------------- notifikasi
  void showCustomNotification(String message, {bool isError = false}) => LabToast.show(context, message, isError: isError);

  // ---------------------------------------------------------------- simpan / salin
  Future<void> proInsertImage(ui.Image img, Size screen, {double displayScale = 0.5, String? message}) async {
    final ByteData? data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw Exception('gambar kosong');
    final Uint8List bytes = data.buffer.asUint8List();
    final String name = 'skulhub_lab_${DateTime.now().millisecondsSinceEpoch}.png';
    await Share.shareXFiles([XFile.fromData(bytes, mimeType: 'image/png', name: name)], subject: 'Hasil Lab Skulhub');
    showCustomNotification((message ?? 'Gambar disimpan.').replaceAll('ditambahkan ke papan', 'siap disimpan / dibagikan'));
  }

  void proInsertText(String text, Size screen, {Offset? at, Color? color}) {
    Clipboard.setData(ClipboardData(text: text));
    showCustomNotification('Teks disalin — tempel di catatan atau dokumen.');
  }

  // ---------------------------------------------------------------- 3D
  Future<Object3DElement> proLoadModelForPreview(Remote3DModelEntry entry) async {
    if (entry.url.startsWith('builtin://')) {
      final Object3DElement? builtin = Dynamic3DLoader.createBuiltinInteractiveModel(entry.id, position: Offset.zero);
      if (builtin != null) return builtin;
    }
    final Uint8List bytes = await _fetch(entry.url, mirrorUrl: entry.mirrorUrl, catalogId: entry.id);
    final Object3DElement m = await Dynamic3DLoader.parseBytesAsync(fileName: '${entry.id}.${entry.format}', bytes: bytes, position: Offset.zero, sourceUrlOrPath: entry.url);
    await Dynamic3DLoader.decodeModelTextures(m);
    AnatomyModels.localize(m);
    m.name.value = entry.title.toUpperCase();
    m.subtitle.value = entry.subtitle;
    m.category.value = entry.category;
    return m;
  }

  Future<Object3DElement?> proPickModelForPreview() async {
    showCustomNotification('Membuka file 3D dari perangkat tersedia di aplikasi papan tulis.');
    return null;
  }

  void proInsertPreviewModel(Object3DElement m, {Size? screenSize}) {}
  void add3DModelFromCatalogEntry(Remote3DModelEntry entry, {Size? screenSize}) {}
  void pick3DModelFromComputer({Size? screenSize}) {}
  void spawnPlantGrowthMorph({Offset? position, double initialTimeline = 0.78}) {}
  void spawnParamecium3D({Offset? position}) {}

  Future<Uint8List> _fetch(String url, {String mirrorUrl = '', String catalogId = ''}) async {
    // aset paket: "asset://assets/models/anatomy/heart.glb" atau "assets/..."
    final String rel = url.startsWith('asset://') ? url.substring('asset://'.length) : (url.startsWith('assets/') ? url : '');
    if (rel.isNotEmpty) {
      final Uint8List? b = assetBytes?.call(rel);
      if (b != null && Dynamic3DLoader.isValidModelBytes(b)) return b;
      final String? u = assetUrl?.call(rel);
      if (u != null) {
        try {
          final Uint8List d = await _download(u);
          if (Dynamic3DLoader.isValidModelBytes(d)) return d;
        } catch (_) {}
      }
      try {
        final Uint8List? ext = await WhiteboardController.externalAsset?.call(rel);
        if (ext != null && Dynamic3DLoader.isValidModelBytes(ext)) return ext;
      } catch (_) {}
      try {
        final ByteData data = await rootBundle.load(rel);
        final Uint8List local = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        if (Dynamic3DLoader.isValidModelBytes(local)) return local;
      } catch (_) {}
      if (mirrorUrl.isEmpty) throw Exception('Model belum diunggah di paket addon ($rel)');
      url = mirrorUrl;
      mirrorUrl = '';
    }
    Object? last;
    for (final String c in Dynamic3DLoader.buildCandidateUrls(url, mirrorUrl: mirrorUrl, catalogId: catalogId, isWeb: kIsWeb)) {
      try {
        final Uint8List d = await _download(c);
        if (Dynamic3DLoader.isValidModelBytes(d)) return d;
        last = Exception('bukan file 3D');
      } catch (e) {
        last = e;
      }
    }
    if (catalogId.isNotEmpty) {
      final Uint8List? fb = Dynamic3DLoader.generateFallbackCatalogGlbBytes(catalogId);
      if (fb != null && fb.isNotEmpty) return fb;
    }
    throw last ?? Exception('Gagal mengunduh model 3D');
  }

  static Future<Uint8List> _download(String url) async {
    final ByteData data = await NetworkAssetBundle(Uri.parse(url)).load(url).timeout(const Duration(seconds: 25));
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
}

/// Toast ringan di atas semua route (lab dibuka sebagai dialog layar penuh).
class LabToast {
  /// Diteruskan ke notifikasi modern Skulhub (tanpa GetX / ScaffoldMessenger).
  static void show(BuildContext? context, String message, {bool isError = false}) => isError ? AddonNotify.error(context, message) : AddonNotify.show(context, message, type: AddonNotifyType.success);
}
