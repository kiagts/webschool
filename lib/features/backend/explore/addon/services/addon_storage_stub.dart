import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

import 'addon_storage.dart';

AddonStorage createAddonStorage() => _MemoryStorage();

/// Cadangan (platform tanpa dart:io maupun web) — hanya di memori.
class _MemoryStorage implements AddonStorage {
  final Map<String, Uint8List> _m = <String, Uint8List>{};
  @override
  Future<void> write(String id, Uint8List bytes) async => _m[id] = bytes;
  @override
  Future<Uint8List?> read(String id) async => _m[id];
  @override
  Future<void> delete(String id) async => _m.remove(id);
  @override
  Future<Uint8List> download(Reference ref, {required int maxSize, void Function(double p)? onProgress}) async {
    onProgress?.call(0.01);
    final Uint8List? b = await ref.getData(maxSize);
    if (b == null) throw Exception('File paket kosong');
    onProgress?.call(1.0);
    return b;
  }
}
