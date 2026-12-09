// ============================================================================
// PEMUAT ASET PER LEVEL  (aset bertanda "lazy": true di paket)
// ----------------------------------------------------------------------------
// • Saat "Pasang", aset lazy TIDAK ikut diunduh → pemasangan cepat.
// • Saat game/level dibuka: [prepare] mengunduh aset yang belum ada, lalu
//   menyimpannya di perangkat (AddonStorage) → berikutnya bisa offline.
// • Byte aset ditempel ke AddonPack ([AddonPack.attach]) sehingga game
//   membacanya seperti aset biasa (pack.asset(path)).
// • Cache memori dibatasi agar HP dengan RAM kecil tetap lancar.
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';

import 'addon_storage.dart';
import 'package:skulhub/features/backend/explore/addon/services/net_bytes.dart';

class AddonAssets {
  AddonAssets._();
  static final AddonAssets instance = AddonAssets._();

  static const int maxAssetBytes = 40 * 1024 * 1024;

  final AddonStorage _storage = AddonStorage.create();
  final Map<String, Future<Uint8List?>> _inflight = <String, Future<Uint8List?>>{};
  final Map<String, List<void Function(double)>> _inflightListeners = <String, List<void Function(double)>>{};
  final Map<String, double> _inflightProg = <String, double>{};

  static String _key(String packId, String path) => '${packId}__a_${sha1.convert(utf8.encode(path)).toString().substring(0, 20)}';
  static String _indexKey(String packId) => '${packId}__aidx';

  /// Siapkan [paths] untuk [pack]. [onProgress] menerima 0..1.
  /// Mengembalikan daftar aset yang gagal (kosong = semua siap).
  Future<List<String>> prepare(AddonPack pack, Iterable<String> paths, {void Function(double p)? onProgress}) async {
    final List<String> need = [for (final String p in paths.toSet()) if (!pack.isReady(p) && pack.assetUrl(p) != null) AddonPack.norm(p)];
    if (need.isEmpty) {
      onProgress?.call(1);
      return const [];
    }
    final List<String> failed = <String>[];
    final List<String> fresh = <String>[];
    final Map<String, double> part = <String, double>{for (final String p in need) p: 0.0};
    void emitTotal() {
      if (onProgress == null) return;
      double sum = 0;
      for (final double v in part.values) {
        sum += v;
      }
      onProgress((sum / need.length).clamp(0.01, 1.0));
    }

    onProgress?.call(0.01);
    // 3 unduhan sekaligus: cukup cepat tanpa membebani jaringan HP
    final List<String> queue = List<String>.from(need);
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final String p = queue.removeAt(0);
        final (Uint8List?, bool) r = await _get(
          pack,
          p,
          onProgress: (fp) {
            final double next = fp.clamp(0.0, 1.0);
            if (next > (part[p] ?? 0)) {
              part[p] = next;
              emitTotal();
            }
          },
        );
        if (r.$1 == null) {
          failed.add(p);
        } else {
          pack.attach(p, r.$1!);
          if (r.$2) fresh.add(p);
        }
        part[p] = 1.0;
        emitTotal();
      }
    }

    await Future.wait([for (int i = 0; i < 3; i++) worker()]);
    onProgress?.call(1.0);
    if (fresh.isNotEmpty) unawaited(_remember(pack.id, fresh));
    return failed;
  }

  /// Satu aset: cache perangkat → unduh. (byte, baru diunduh?)
  Future<(Uint8List?, bool)> _get(AddonPack pack, String path, {void Function(double p)? onProgress}) async {
    final String k = _key(pack.id, path);
    try {
      final Uint8List? local = await _storage.read(k).timeout(const Duration(seconds: 6));
      if (local != null && local.isNotEmpty) {
        onProgress?.call(1.0);
        return (local, false);
      }
    } catch (_) {}
    if (onProgress != null) {
      (_inflightListeners[k] ??= <void Function(double)>[]).add(onProgress);
      final double? cur = _inflightProg[k];
      if (cur != null) onProgress(cur);
    }
    // PENTING: callback whenComplete memakai blok { } — bila berupa panah
    // "() => _inflight.remove(k)", ia mengembalikan future ini sendiri sehingga
    // whenComplete menunggu dirinya sendiri dan unduhan macet di 0% selamanya.
    final Future<Uint8List?> f = _inflight[k] ??= _download(
      pack.assetUrl(path)!,
      onProgress: (p) {
        final double np = p < 0 ? 0.02 : p.clamp(0.0, 1.0);
        _inflightProg[k] = np;
        final List<void Function(double)>? ls = _inflightListeners[k];
        if (ls != null) {
          for (final void Function(double) cb in List<void Function(double)>.from(ls)) {
            cb(np);
          }
        }
      },
    ).whenComplete(() {
      _inflight.remove(k);
      _inflightListeners.remove(k);
      _inflightProg.remove(k);
    });
    final Uint8List? b = await f;
    onProgress?.call(1.0);
    if (b != null) {
      try {
        await _storage.write(k, b).timeout(const Duration(seconds: 15));
      } catch (e) {
        debugPrint('aset $path tidak tersimpan: $e'); // tetap dipakai dari memori
      }
    }
    return (b, true);
  }

  Future<Uint8List?> _download(String url, {void Function(double p)? onProgress}) async {
    try {
      // batas waktu: SDK Storage bisa mencoba ulang lama sekali saat jaringan buruk
      return await _storage.download(FirebaseStorage.instance.refFromURL(url), maxSize: maxAssetBytes, onProgress: onProgress).timeout(const Duration(seconds: 45));
    } catch (e) {
      debugPrint('aset gagal lewat Storage ($e), mencoba langsung…');
      try {
        return await netBytes(url, timeout: const Duration(seconds: 30), maxSize: maxAssetBytes, onProgress: onProgress);
      } catch (e) {
        debugPrint('aset gagal diunduh: $e');
        return null;
      }
    }
  }

  /// Berapa aset dari [paths] yang belum tersedia (untuk label "perlu unduh").
  int missingCount(AddonPack pack, Iterable<String> paths) => paths.where((p) => !pack.isReady(p) && pack.assetUrl(p) != null).length;

  /// Perkiraan byte yang perlu diunduh (0 bila ukuran tidak diisi admin).
  int missingBytes(AddonPack pack, Iterable<String> paths) => paths.where((p) => !pack.isReady(p)).fold<int>(0, (s, p) => s + (pack.assetSizes[AddonPack.norm(p)] ?? 0));

  // ------------------------------------------------------------------ indeks & hapus
  Future<void> _remember(String packId, List<String> paths) async {
    try {
      final Set<String> keys = await _index(packId);
      keys.addAll(paths.map((p) => _key(packId, p)));
      await _storage.write(_indexKey(packId), Uint8List.fromList(utf8.encode(jsonEncode(keys.toList()))));
    } catch (_) {}
  }

  Future<Set<String>> _index(String packId) async {
    final Uint8List? b = await _storage.read(_indexKey(packId));
    if (b == null) return <String>{};
    final dynamic j = jsonDecode(utf8.decode(b, allowMalformed: true));
    return j is List ? j.map((e) => '$e').toSet() : <String>{};
  }

  /// Hapus semua aset level milik paket (dipanggil saat addon dihapus).
  Future<void> clear(String packId) async {
    try {
      for (final String k in await _index(packId)) {
        await _storage.delete(k);
      }
      await _storage.delete(_indexKey(packId));
    } catch (_) {}
  }
}
