// ============================================================================
// GAMBAR LAB DINAMIS (PNG / WebP / JPG / SVG dari zip paket)
// Gambar diurai sekali saat lab dibuka. SVG diubah menjadi gambar raster
// sekali (bukan tiap frame) → menggeser/memutar tetap ringan di HP lambat.
// ============================================================================

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';

class LabSceneImages {
  final Map<String, ui.Image> images = <String, ui.Image>{};
  final Set<String> failed = <String>{};

  ui.Image? operator [](String path) => images[AddonPack.norm(path)];

  /// Muat semua gambar [paths] dari [pack]. Gagal satu → dicatat, sisanya jalan.
  Future<void> load(AddonPack pack, Iterable<String> paths) async {
    for (final String raw in paths) {
      final String p = AddonPack.norm(raw);
      if (images.containsKey(p) || failed.contains(p)) continue;
      final Uint8List? b = pack.asset(p);
      if (b == null) {
        failed.add(p);
        continue;
      }
      try {
        images[p] = p.toLowerCase().endsWith('.svg') ? await _svg(b) : await _raster(b);
      } catch (_) {
        failed.add(p);
      }
    }
  }

  static Future<ui.Image> _raster(Uint8List b) async {
    final ui.Codec c = await ui.instantiateImageCodec(b);
    final ui.FrameInfo f = await c.getNextFrame();
    c.dispose();
    return f.image;
  }

  /// SVG → gambar raster (sisi terpanjang ±1024 px agar tetap tajam saat diperbesar).
  static Future<ui.Image> _svg(Uint8List b) async {
    final PictureInfo info = await vg.loadPicture(SvgBytesLoader(b), null);
    try {
      final double w = math.max(1, info.size.width), h = math.max(1, info.size.height);
      final double k = 1024 / math.max(w, h);
      final int iw = math.max(1, (w * k).round()), ih = math.max(1, (h * k).round());
      final ui.PictureRecorder rec = ui.PictureRecorder();
      final ui.Canvas c = ui.Canvas(rec);
      c.scale(k);
      c.drawPicture(info.picture);
      final ui.Picture pic = rec.endRecording();
      final ui.Image img = await pic.toImage(iw, ih);
      pic.dispose();
      return img;
    } finally {
      info.picture.dispose();
    }
  }

  void dispose() {
    for (final ui.Image i in images.values) {
      i.dispose();
    }
    images.clear();
  }
}
