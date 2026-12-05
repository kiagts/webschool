import 'dart:typed_data';

import 'package:flutter/services.dart';

Future<Uint8List> netBytes(String url, {Duration timeout = const Duration(seconds: 60)}) async {
  final ByteData d = await NetworkAssetBundle(Uri.parse(url)).load(url).timeout(timeout);
  return d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
}
