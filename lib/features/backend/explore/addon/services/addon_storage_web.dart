import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:idb_shim/idb_browser.dart';

import 'addon_storage.dart';
import 'net_bytes.dart';

AddonStorage createAddonStorage() => _WebStorage();

/// Paket disimpan di IndexedDB (kuota besar, bertahan setelah browser ditutup).
/// Disimpan sebagai base64 agar aman lintas browser.
class _WebStorage implements AddonStorage {
  static const String _dbName = 'skulhub_addons';
  static const String _store = 'packs';
  Database? _db;

  Future<Database> _open() async {
    if (_db != null) return _db!;
    _db = await idbFactoryBrowser.open(_dbName, version: 1, onUpgradeNeeded: (VersionChangeEvent e) {
      if (!e.database.objectStoreNames.contains(_store)) e.database.createObjectStore(_store);
    });
    return _db!;
  }

  @override
  Future<void> write(String id, Uint8List bytes) async {
    final Database db = await _open();
    final Transaction tx = db.transaction(_store, idbModeReadWrite);
    await tx.objectStore(_store).put(base64Encode(bytes), id);
    await tx.completed;
  }

  @override
  Future<Uint8List?> read(String id) async {
    final Database db = await _open();
    final Transaction tx = db.transaction(_store, idbModeReadOnly);
    final Object? v = await tx.objectStore(_store).getObject(id);
    await tx.completed;
    if (v is String) return base64Decode(v);
    return null;
  }

  @override
  Future<void> delete(String id) async {
    final Database db = await _open();
    final Transaction tx = db.transaction(_store, idbModeReadWrite);
    await tx.objectStore(_store).delete(id);
    await tx.completed;
  }

  @override
  Future<Uint8List> download(Reference ref, {required int maxSize, void Function(double p)? onProgress}) async {
    onProgress?.call(0.01);
    try {
      final String url = await ref.getDownloadURL();
      return await netBytes(
        url,
        timeout: const Duration(minutes: 4),
        maxSize: maxSize,
        onProgress: onProgress == null ? null : (p) => onProgress(p.clamp(0.01, 1.0)),
      );
    } catch (_) {
      final Uint8List? b = await ref.getData(maxSize);
      if (b == null) throw Exception('File paket kosong');
      onProgress?.call(1.0);
      return b;
    }
  }
}
