// ============================================================================
// ATLAS SEJARAH — tekstur peta datar (equirectangular) untuk dibungkus ke globe.
//  • base   : laut + paparan dangkal + daratan (sekali)
//  • year   : base + wilayah kerajaan aktif (hanya saat DAFTAR kerajaan berubah)
//  • region : detail halus untuk area yang di-zoom (setelah layar diam)
// Antrean: permintaan beruntun (slider/putar) hanya merender yang TERAKHIR.
// ============================================================================

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../wb/utils/geo/geo_data.dart';
import 'atlas_data.dart';

class AtlasRegion {
  final ui.Image image;
  final double minLon, minLat, maxLon, maxLat;
  final int yearKey;
  AtlasRegion(this.image, this.minLon, this.minLat, this.maxLon, this.maxLat, this.yearKey);
}

class AtlasTextures {
  static const int W = 2048, H = 1024;
  static const Color ocean = Color(0xFF0B2A57);
  static const Color shelf = Color(0xFF1E5AA8);

  ui.Image? base, year;
  AtlasRegion? region;
  List<int> active = const <int>[];
  int yearKey = 0;

  /// Naik setiap ada tekstur baru → painter menggambar ulang.
  final ValueNotifier<int> version = ValueNotifier<int>(0);

  GeoDataset? _land;
  AtlasData? _data;
  bool _busy = false, _rBusy = false, _disposed = false, _baseStale = false;
  double? _pendingYear;
  List<double>? _pendingRegion, _lastRegion;
  int _renderedKey = -1;

  // ------------------------------------------------------------------ dasar
  void setLand(GeoDataset? land) {
    if (land == null || identical(land, _land)) return;
    _land = land;
    _baseStale = true; // dibuat ulang pada render berikutnya (aman walau sedang merender)
    _renderedKey = -1;
    if (_data != null) requestYear(_data!, _pendingYear ?? _lastYear);
  }

  double _lastYear = 1000;

  Future<ui.Image> _renderBase() async {
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Canvas c = Canvas(rec, Rect.fromLTWH(0, 0, W.toDouble(), H.toDouble()));
    _paintLand(c, W.toDouble(), H.toDouble(), -180, 90, 360, 180, fine: false);
    return rec.endRecording().toImage(W, H);
  }

  /// laut + paparan dangkal (pendar di sekitar pantai) + daratan bergradasi lintang
  void _paintLand(Canvas c, double w, double h, double lon0, double lat0, double spanLon, double spanLat, {required bool fine}) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = ocean);
    final GeoDataset? land = _land;
    if (land == null) return;
    final double sx = w / spanLon, sy = h / spanLat;
    final Path p = Path()..fillType = PathFillType.evenOdd;
    for (final GeoFeature f in land.features) {
      if (f.maxLon < lon0 || f.minLon > lon0 + spanLon || f.maxLat < lat0 - spanLat || f.minLat > lat0) continue;
      for (final List<Float32List> poly in f.polygons) {
        for (final Float32List r in poly) {
          _addRing(p, r, (x) => (x - lon0) * sx, (y) => (lat0 - y) * sy);
        }
      }
    }
    final double k = w / 2048;
    c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 * k
        ..color = shelf.withOpacity(0.55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * k),
    );
    // daratan: salju di kutub, hijau di lintang sedang & tropis, cokelat di sabuk gurun
    final double yOf90 = (lat0 - 90) * sy, yOfM90 = (lat0 + 90) * sy;
    c.drawPath(
      p,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, yOf90),
          Offset(0, yOfM90),
          const [
            Color(0xFFE8EEF2),
            Color(0xFFB9C9A0),
            Color(0xFF8DB36B),
            Color(0xFFD2B47C),
            Color(0xFF7FB069),
            Color(0xFFD2B47C),
            Color(0xFF8DB36B),
            Color(0xFFE8EEF2),
          ],
          const [
            0.0,
            0.14,
            0.26,
            0.36,
            0.5,
            0.64,
            0.80,
            1.0,
          ],
        ),
    );
  }

  static void _addRing(Path p, Float32List r, double Function(double) fx, double Function(double) fy) {
    final int n = r.length ~/ 2;
    if (n < 3) return;
    p.moveTo(fx(r[0]), fy(r[1]));
    for (int i = 1; i < n; i++) {
      p.lineTo(fx(r[i * 2]), fy(r[i * 2 + 1]));
    }
    p.close();
  }

  // ---- bentuk wilayah tersimpan (koordinat peta 2048×1024)
  final Map<int, Path> _paths = <int, Path>{};
  Path _worldPath(AtlasShape s, int i) {
    final Path? hit = _paths[i];
    if (hit != null) return hit;
    if (_paths.length > 5000) _paths.clear();
    const double sx = W / 360, sy = H / 180;
    final Path p = Path()..fillType = PathFillType.evenOdd;
    for (final Float32List r in s.coarse) {
      _addRing(p, r, (x) => (x + 180) * sx, (y) => (90 - y) * sy);
    }
    return _paths[i] = p;
  }

  void _paintPolities(Canvas c, AtlasData d, List<int> idx, double w, double h, double lon0, double lat0, double spanLon, double spanLat, {required bool fine, double? clipMinLon, double? clipMaxLon, double? clipMinLat, double? clipMaxLat}) {
    final double sx = w / spanLon, sy = h / spanLat;
    final bool cached = !fine && clipMinLon == null;
    // bentuk tersimpan berukuran 2048 → kanvas diskalakan sekali (tanpa menyalin bentuk)
    final double k = cached ? 1 : w / 2048 * (fine ? 0.6 : 1);
    if (cached) {
      c.save();
      c.scale(w / W);
    }
    // besar dulu, kecil di atas → wilayah kecil tidak tertutup
    final List<int> order = List<int>.from(idx)..sort((a, b) => d.shapes[b].area.compareTo(d.shapes[a].area));
    for (final int i in order) {
      final AtlasShape s = d.shapes[i];
      if (clipMinLon != null && (s.maxLon < clipMinLon || s.minLon > clipMaxLon! || s.maxLat < clipMinLat! || s.minLat > clipMaxLat!)) continue;
      final Path p;
      if (cached) {
        // peta dunia penuh: pakai bentuk tersimpan (dibangun sekali per wilayah) lalu diskalakan
        p = _worldPath(s, i);
      } else {
        p = Path()..fillType = PathFillType.evenOdd;
        for (final Float32List r in fine ? s.fine : s.coarse) {
          _addRing(p, r, (x) => (x - lon0) * sx, (y) => (lat0 - y) * sy);
        }
      }
      final Color col = Color(d.polities[s.polity].color);
      c.drawPath(p, Paint()..color = col.withOpacity(0.86));
      c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (fine ? 1.4 : 1.0) * k
          ..color = Color.lerp(col, Colors.black, 0.45)!.withOpacity(0.85),
      );
    }
    if (cached) c.restore();
  }

  // ------------------------------------------------------------------ tahun
  /// Minta tekstur untuk [y]. Aman dipanggil tiap frame: hanya merender bila
  /// daftar kerajaan berubah, dan hanya permintaan terakhir yang dikerjakan.
  void requestYear(AtlasData d, double y) {
    _data = d;
    _lastYear = y;
    active = d.activeAt(y);
    yearKey = Object.hashAll(active);
    // setelah slider diam ±0,3 dtk → versi tajam 2048 px
    _hqTimer?.cancel();
    _hqTimer = Timer(const Duration(milliseconds: 300), () {
      if (_disposed || _yearHq || _data == null || Object.hashAll(_data!.activeAt(_lastYear)) != _renderedKey) return;
      if (_busy) {
        _wantHq = true;
      } else {
        unawaited(_renderYear(_data!, _lastYear, hq: true));
      }
    });
    if (yearKey == _renderedKey && year != null) return;
    if (_busy) {
      _pendingYear = y;
      return;
    }
    unawaited(_renderYear(d, y, hq: year == null));
  }

  Timer? _hqTimer;
  bool _yearHq = false, _wantHq = false;

  /// [hq] false = draf 1024×512 (cepat, dipakai selama slider digeser).
  Future<void> _renderYear(AtlasData d, double y, {bool hq = false}) async {
    _busy = true;
    _pendingYear = null;
    try {
      if (base == null || _baseStale) {
        _baseStale = false;
        final ui.Image? oldBase = base;
        base = await _renderBase();
        oldBase?.dispose();
      }
      final List<int> idx = d.activeAt(y);
      final int key = Object.hashAll(idx);
      final int iw = hq ? W : W ~/ 2, ih = hq ? H : H ~/ 2;
      final ui.PictureRecorder rec = ui.PictureRecorder();
      final Canvas c = Canvas(rec, Rect.fromLTWH(0, 0, iw.toDouble(), ih.toDouble()));
      c.drawImageRect(base!, Rect.fromLTWH(0, 0, W.toDouble(), H.toDouble()), Rect.fromLTWH(0, 0, iw.toDouble(), ih.toDouble()), Paint()..filterQuality = FilterQuality.medium);
      _paintPolities(c, d, idx, iw.toDouble(), ih.toDouble(), -180, 90, 360, 180, fine: false);
      final ui.Image img = await rec.endRecording().toImage(iw, ih);
      if (_disposed) {
        img.dispose();
        return;
      }
      final ui.Image? old = year;
      year = img;
      _yearHq = hq;
      _renderedKey = _baseStale ? -1 : key; // daratan berubah di tengah jalan → render lagi
      version.value++;
      // biarkan frame berikutnya selesai memakai gambar lama sebelum dibuang
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
      // tekstur detail ikut diperbarui untuk tahun baru
      if (_lastRegion != null && region != null && region!.yearKey != key) {
        final List<double> r = _lastRegion!;
        requestRegion(d, y, r[0], r[1], r[2], r[3]);
      }
    } finally {
      _busy = false;
    }
    final double? next = _pendingYear;
    if (next != null && !_disposed) {
      final List<int> nIdx = d.activeAt(next);
      if (Object.hashAll(nIdx) != _renderedKey) {
        unawaited(_renderYear(d, next));
        return;
      }
      _pendingYear = null;
    }
    if (_wantHq && !_disposed && !_yearHq) {
      _wantHq = false;
      unawaited(_renderYear(d, _lastYear, hq: true));
    }
  }

  // ------------------------------------------------------------------ detail zoom
  void clearRegion() {
    _lastRegion = null;
    if (region != null) {
      final ui.Image old = region!.image;
      region = null;
      version.value++;
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  void requestRegion(AtlasData d, double y, double minLon, double minLat, double maxLon, double maxLat) {
    _lastRegion = [minLon, minLat, maxLon, maxLat];
    if (_rBusy) {
      _pendingRegion = _lastRegion;
      return;
    }
    _renderRegion(d, y, minLon, minLat, maxLon, maxLat);
  }

  Future<void> _renderRegion(AtlasData d, double y, double minLon, double minLat, double maxLon, double maxLat) async {
    _rBusy = true;
    _pendingRegion = null;
    try {
      final double spanLon = maxLon - minLon, spanLat = maxLat - minLat;
      const int rw = 1280;
      final int rh = (rw * spanLat / spanLon).clamp(256, 1280).round();
      final List<int> idx = d.activeAt(y);
      final ui.PictureRecorder rec = ui.PictureRecorder();
      final Canvas c = Canvas(rec, Rect.fromLTWH(0, 0, rw.toDouble(), rh.toDouble()));
      _paintLand(c, rw.toDouble(), rh.toDouble(), minLon, maxLat, spanLon, spanLat, fine: true);
      _paintPolities(c, d, idx, rw.toDouble(), rh.toDouble(), minLon, maxLat, spanLon, spanLat, fine: true, clipMinLon: minLon, clipMaxLon: maxLon, clipMinLat: minLat, clipMaxLat: maxLat);
      final ui.Image img = await rec.endRecording().toImage(rw, rh);
      if (_disposed || _lastRegion == null) {
        img.dispose();
        return;
      }
      final ui.Image? old = region?.image;
      region = AtlasRegion(img, minLon, minLat, maxLon, maxLat, Object.hashAll(idx));
      version.value++;
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    } finally {
      _rBusy = false;
    }
    final List<double>? n = _pendingRegion;
    if (n != null && !_disposed) unawaited(_renderRegion(d, _lastYear, n[0], n[1], n[2], n[3]));
  }

  void dispose() {
    _disposed = true;
    _hqTimer?.cancel();
    base?.dispose();
    year?.dispose();
    region?.image.dispose();
    version.dispose();
  }
}
