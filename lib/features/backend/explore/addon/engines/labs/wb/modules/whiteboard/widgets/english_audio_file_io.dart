// Android/iOS/desktop: simpan MP3 ke folder sementara agar bisa diputar dari berkas
// (tanpa server lokal → tidak perlu izin cleartext / ATS tambahan).
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<String?> enTempAudioFile(String name, Uint8List bytes) async {
  try {
    final Directory dir = await getTemporaryDirectory();
    final File f = File('${dir.path}/skulhub_en_$name');
    if (!await f.exists() || await f.length() != bytes.length) await f.writeAsBytes(bytes, flush: true);
    return f.path;
  } catch (_) {
    return null;
  }
}
