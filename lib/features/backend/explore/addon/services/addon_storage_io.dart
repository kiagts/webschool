import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'addon_storage.dart';

AddonStorage createAddonStorage() => _IoStorage();

class _IoStorage implements AddonStorage {
  Directory? _dir;

  Future<Directory> _root() async {
    if (_dir != null) return _dir!;
    final Directory base = await getApplicationSupportDirectory();
    final Directory d = Directory('${base.path}${Platform.pathSeparator}addons');
    if (!await d.exists()) await d.create(recursive: true);
    return _dir = d;
  }

  Future<File> _file(String id) async => File('${(await _root()).path}${Platform.pathSeparator}$id.skpack');

  @override
  Future<void> write(String id, Uint8List bytes) async {
    final File f = await _file(id);
    final File tmp = File('${f.path}.part');
    await tmp.writeAsBytes(bytes, flush: true);
    if (await f.exists()) await f.delete();
    await tmp.rename(f.path); // tulis atomik: paket lama tetap utuh bila gagal di tengah
  }

  @override
  Future<Uint8List?> read(String id) async {
    final File f = await _file(id);
    if (!await f.exists()) return null;
    return f.readAsBytes();
  }

  @override
  Future<void> delete(String id) async {
    final File f = await _file(id);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<Uint8List> download(Reference ref, {required int maxSize, void Function(double p)? onProgress}) async {
    final Directory tmpDir = await getTemporaryDirectory();
    final File tmp = File('${tmpDir.path}${Platform.pathSeparator}addon_${DateTime.now().microsecondsSinceEpoch}.tmp');
    final DownloadTask task = ref.writeToFile(tmp);
    onProgress?.call(0.01);
    final StreamSubscription<TaskSnapshot> sub = task.snapshotEvents.listen((TaskSnapshot s) {
      if (s.totalBytes > 0) {
        onProgress?.call((s.bytesTransferred / s.totalBytes).clamp(0.01, 0.99));
      } else if (s.bytesTransferred > 0) {
        onProgress?.call((1 - math.exp(-s.bytesTransferred / (2 * 1024 * 1024))).clamp(0.01, 0.92));
      }
    });
    try {
      await task;
      final Uint8List b = await tmp.readAsBytes();
      if (b.length > maxSize) throw Exception('Ukuran paket melebihi batas');
      onProgress?.call(1.0);
      return b;
    } finally {
      await sub.cancel();
      if (await tmp.exists()) await tmp.delete();
    }
  }
}
