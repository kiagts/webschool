// ============================================================================
// ASET BAWAAN LAB DI FIREBASE STORAGE  (folder `lab_assets/`, diunggah admin)
//
//   lab_assets/sejarah/world_countries.geojson      ← wajib Lab Sejarah
//   lab_assets/sejarah/indonesia_provinces.geojson  ← opsional
//   lab_assets/sejarah/earth_daymap.jpg             ← opsional (tekstur bumi)
//   lab_assets/sejarah/history/...                  ← opsional (peta sejarah per tahun)
//   lab_assets/anatomi/heart.glb, lungs.glb, brain.glb,
//                      digestive.glb, urinary.glb, skeleton.glb ← opsional Lab Biologi
//
// • Diunduh saat pertama dibutuhkan lalu disimpan di perangkat (offline).
// • Mengganti file = unggah ulang dengan nama sama → tanggal "updated" di Storage
//   berubah → diunduh ulang otomatis.
// • Path di kode lab papan tulis ("assets/maps/…", "assets/models/anatomy/…")
//   dipetakan otomatis ke folder di atas.
// ============================================================================

import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/addon_storage.dart';
import 'wb/modules/whiteboard/controllers/whiteboard_controller.dart';
import 'wb/utils/geo/geo_data.dart';

class LabAssets {
  static const String root = 'lab_assets';
  static const int maxBytes = 300 * 1024 * 1024;

  static final AddonStorage _store = AddonStorage.create();
  static final Map<String, Uint8List?> _mem = <String, Uint8List?>{};
  static final Map<String, Future<Uint8List?>> _pending = <String, Future<Uint8List?>>{};

  /// Progres unduhan per file (0..1, −1 = tanpa info) untuk ditampilkan di UI.
  static final ValueNotifier<Map<String, double>> progress = ValueNotifier<Map<String, double>>(<String, double>{});

  /// Pasang pengait ke kode lab (dipanggil sekali saat engine lab dimuat).
  static void install() {
    GeoRepository.externalBytes = forAppPath;
    WhiteboardController.externalAsset = forAppPath;
  }

  /// "assets/maps/x" → "sejarah/x", "assets/models/anatomy/x" → "anatomi/x".
  static String? map(String appPath) {
    final String p = appPath.replaceFirst(RegExp(r'^asset://'), '');
    if (p.startsWith('assets/maps/')) return 'sejarah/${p.substring('assets/maps/'.length)}';
    if (p.startsWith('assets/models/anatomy/')) return 'anatomi/${p.substring('assets/models/anatomy/'.length)}';
    return null;
  }

  static Future<Uint8List?> forAppPath(String appPath) async {
    final String? rel = map(appPath);
    return rel == null ? null : get(rel);
  }

  static String _key(String rel) => 'labasset__${rel.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}';

  /// Ambil file `lab_assets/<rel>`: cache memori → cache perangkat (bila masih sama) → unduh.
  /// null bila file belum diunggah admin dan belum pernah tersimpan.
  static Future<Uint8List?> get(String rel) {
    if (_mem.containsKey(rel)) return Future<Uint8List?>.value(_mem[rel]);
    return _pending.putIfAbsent(rel, () async {
      try {
        final Uint8List? b = await _fetch(rel);
        _mem[rel] = b;
        return b;
      } finally {
        _pending.remove(rel);
      }
    });
  }

  static Future<Uint8List?> _fetch(String rel) async {
    final String key = _key(rel);
    Uint8List? local;
    try {
      local = await _store.read(key);
    } catch (_) {}
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    final String stampKey = '${key}_updated';
    try {
      final Reference ref = FirebaseStorage.instance.ref('$root/$rel');
      final FullMetadata meta = await ref.getMetadata().timeout(const Duration(seconds: 8));
      final String stamp = '${meta.updated?.millisecondsSinceEpoch ?? ''}_${meta.size ?? ''}';
      if (local != null && prefs?.getString(stampKey) == stamp) return local;
      _setProgress(rel, 0);
      final Uint8List bytes = await _store.download(ref, maxSize: maxBytes, onProgress: (p) => _setProgress(rel, p));
      await _store.write(key, bytes);
      await prefs?.setString(stampKey, stamp);
      return bytes;
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') debugPrint('[LabAssets] $rel: ${e.code}');
      return local; // belum diunggah / offline → pakai salinan lama bila ada
    } catch (e) {
      debugPrint('[LabAssets] $rel: $e');
      return local;
    } finally {
      _clearProgress(rel);
    }
  }

  static void _setProgress(String rel, double p) => progress.value = {...progress.value, rel: p};
  static void _clearProgress(String rel) {
    if (!progress.value.containsKey(rel)) return;
    progress.value = Map<String, double>.from(progress.value)..remove(rel);
  }

  /// Hapus salinan memori (mis. setelah admin mengganti file) — dibaca ulang saat dibutuhkan.
  static void forget(String rel) => _mem.remove(rel);
}
