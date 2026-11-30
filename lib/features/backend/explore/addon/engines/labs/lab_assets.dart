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

/// Penyebab gagal mengambil aset (untuk pesan & tombol "Coba lagi").
enum LabAssetError { offline, timeout, missing, other }

class LabAssets {
  static const String root = 'lab_assets';
  static const int maxBytes = 300 * 1024 * 1024;

  /// Batas waktu: cek berkas, macet tanpa progres (HP), dan total unduhan.
  static const Duration metaTimeout = Duration(seconds: 8);
  static const Duration stallTimeout = Duration(seconds: 25);
  static const Duration totalTimeout = Duration(seconds: 120);

  static final AddonStorage _store = AddonStorage.create();
  // hanya hasil BERHASIL yang diingat — kegagalan selalu bisa dicoba lagi
  static final Map<String, Uint8List> _mem = <String, Uint8List>{};
  static final Map<String, Future<Uint8List?>> _pending = <String, Future<Uint8List?>>{};

  /// Progres unduhan per file (0..1, −1 = tanpa info) untuk ditampilkan di UI.
  static final ValueNotifier<Map<String, double>> progress = ValueNotifier<Map<String, double>>(<String, double>{});

  /// Penyebab gagal terakhir per file (kosong = tidak ada masalah).
  static final ValueNotifier<Map<String, LabAssetError>> errors = ValueNotifier<Map<String, LabAssetError>>(<String, LabAssetError>{});

  static LabAssetError? errorOf(String rel) => errors.value[rel];

  /// Pesan singkat yang ramah untuk pengguna.
  static String messageOf(LabAssetError e) => switch (e) {
        LabAssetError.offline => 'Tidak ada koneksi internet. Periksa jaringan lalu coba lagi.',
        LabAssetError.timeout => 'Unduhan terlalu lama. Coba lagi.',
        LabAssetError.missing => 'Data belum tersedia di server.',
        LabAssetError.other => 'Gagal memuat data. Coba lagi.',
      };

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
  /// null bila gagal & belum pernah tersimpan — lihat [errorOf] untuk penyebabnya.
  static Future<Uint8List?> get(String rel) {
    final Uint8List? hit = _mem[rel];
    if (hit != null) return Future<Uint8List?>.value(hit);
    return _pending.putIfAbsent(rel, () async {
      try {
        final Uint8List? b = await _fetch(rel);
        if (b != null) _mem[rel] = b;
        return b;
      } finally {
        _pending.remove(rel);
      }
    });
  }

  /// Coba ambil ulang dari awal (dipakai tombol "Coba lagi").
  static Future<Uint8List?> retry(String rel) {
    _mem.remove(rel);
    _setError(rel, null);
    return get(rel);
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
      final FullMetadata meta = await ref.getMetadata().timeout(metaTimeout);
      final String stamp = '${meta.updated?.millisecondsSinceEpoch ?? ''}_${meta.size ?? ''}';
      if (local != null && prefs?.getString(stampKey) == stamp) {
        _setError(rel, null);
        return local;
      }
      _setProgress(rel, 0);
      final Uint8List bytes = await _download(ref, rel);
      await _store.write(key, bytes);
      await prefs?.setString(stampKey, stamp);
      _setError(rel, null);
      return bytes;
    } on TimeoutException {
      debugPrint('[LabAssets] $rel: waktu habis');
      return _fail(rel, local, LabAssetError.timeout);
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') debugPrint('[LabAssets] $rel: ${e.code} ${e.message}');
      return _fail(rel, local, _classify(e.code, e.message));
    } catch (e) {
      debugPrint('[LabAssets] $rel: $e');
      return _fail(rel, local, _classify('', e.toString()));
    } finally {
      _clearProgress(rel);
    }
  }

  /// Unduh dengan pengawas: gagal bila progres macet terlalu lama / total terlalu lama.
  static Future<Uint8List> _download(Reference ref, String rel) {
    final Completer<Uint8List> done = Completer<Uint8List>();
    DateTime last = DateTime.now();
    bool reports = false; // web tidak memberi progres → hanya batas total
    final DateTime start = DateTime.now();
    final Timer watch = Timer.periodic(const Duration(seconds: 2), (_) {
      if (done.isCompleted) return;
      final DateTime now = DateTime.now();
      if ((reports && now.difference(last) > stallTimeout) || now.difference(start) > totalTimeout) {
        done.completeError(TimeoutException('unduhan macet'));
      }
    });
    _store.download(ref, maxSize: maxBytes, onProgress: (p) {
      if (p >= 0) {
        reports = true;
        last = DateTime.now();
      }
      _setProgress(rel, p);
    }).then((b) {
      if (!done.isCompleted) done.complete(b);
    }, onError: (Object e, StackTrace st) {
      if (!done.isCompleted) done.completeError(e, st);
    });
    return done.future.whenComplete(watch.cancel);
  }

  static Uint8List? _fail(String rel, Uint8List? local, LabAssetError e) {
    // ada salinan lama di perangkat → tetap pakai, tanpa pesan gagal
    if (local != null) {
      _setError(rel, null);
      return local;
    }
    _setError(rel, e);
    return null;
  }

  static LabAssetError _classify(String code, String? message) {
    if (code == 'object-not-found') return LabAssetError.missing;
    if (code == 'retry-limit-exceeded') return LabAssetError.timeout;
    final String m = '${code.toLowerCase()} ${(message ?? '').toLowerCase()}';
    const List<String> net = ['network', 'socket', 'host lookup', 'connection', 'offline', 'unreachable', 'internet', 'failed to fetch', 'xmlhttprequest'];
    if (net.any(m.contains)) return LabAssetError.offline;
    return LabAssetError.other;
  }

  static void _setError(String rel, LabAssetError? e) {
    final Map<String, LabAssetError> cur = errors.value;
    if (cur[rel] == e) return;
    final Map<String, LabAssetError> next = Map<String, LabAssetError>.from(cur);
    if (e == null) {
      next.remove(rel);
    } else {
      next[rel] = e;
    }
    errors.value = next;
  }

  static void _setProgress(String rel, double p) => progress.value = {...progress.value, rel: p};
  static void _clearProgress(String rel) {
    if (!progress.value.containsKey(rel)) return;
    progress.value = Map<String, double>.from(progress.value)..remove(rel);
  }

  /// Hapus salinan memori (mis. setelah admin mengganti file) — dibaca ulang saat dibutuhkan.
  static void forget(String rel) => _mem.remove(rel);
}
