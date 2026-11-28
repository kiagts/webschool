// ============================================================================
// PENYIMPANAN OFFLINE PAKET ADDON (pilih otomatis sesuai platform)
//   • Android / iOS / desktop : file di folder data aplikasi (path_provider)
//   • Web                     : IndexedDB browser (idb_shim)
// ============================================================================

import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

import 'addon_storage_stub.dart'
    if (dart.library.io) 'addon_storage_io.dart'
    if (dart.library.js_interop) 'addon_storage_web.dart' as impl;

abstract class AddonStorage {
  /// Simpan byte paket (json / zip) untuk addon [id].
  Future<void> write(String id, Uint8List bytes);

  /// Baca byte paket; null bila belum terpasang di perangkat ini.
  Future<Uint8List?> read(String id);

  Future<void> delete(String id);

  /// Unduh dari Firebase Storage. [onProgress] menerima 0..1, atau -1 bila
  /// platform tidak memberi info progres (web).
  Future<Uint8List> download(Reference ref, {required int maxSize, void Function(double p)? onProgress});

  static AddonStorage create() => impl.createAddonStorage();
}
