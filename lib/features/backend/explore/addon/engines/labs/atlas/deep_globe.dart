// ============================================================================
// BUMI PURBA — penggambar langsung di GPU (tanpa membuat ulang tekstur saat
// slider digeser).
//
// Kunci kelancaran: setiap lempeng benua punya tekstur KECIL sendiri yang dibuat
// SEKALI. Saat menggambar, tiap titik bola dipetakan balik (rotasi transpos) ke
// posisi kininya untuk mencari koordinat teksturnya — jadi benua bergeser mulus
// 60 fps hanya dengan menghitung ulang koordinat tekstur (±5 ribu titik).
// Warna daratan (iklim per lintang purba, tandus/hijau) diberikan lewat warna
// verteks, sehingga juga tidak perlu tekstur baru.
// ============================================================================

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../wb/utils/geo/geo_data.dart';
import 'deep_earth.dart';

class _PlateTex {
  final ui.Image img;
  final bool polar; // Antartika: proyeksi kutub selatan (tanpa sambungan)
  final double lonC, minLon, maxLon, minLat, maxLat;
  _PlateTex(this.img, this.polar, this.lonC, this.minLon, this.maxLon, this.minLat, this.maxLat);
}

class DeepGlobe {
  // ------------------------------------------------------------------ mesh
  static const int _cols = 96, _rows = 48;
  static Float32List? _g; // xyz konvensi globe (untuk proyeksi layar)
  static Float32List? _p; // xyz konvensi lempeng (untuk rotasi)
  static Float32List? _uv; // 0..1 peta datar standar
  static Float32List? _lat; // lintang tiap titik
  static Uint16List? _tri;
  static Float32List? _live, _bare; // warna iklim per lintang (rgb 0..1)

  static void _mesh() {
    if (_g != null) return;
    final int n = (_cols + 1) * (_rows + 1);
    final Float32List g = Float32List(n * 3), p = Float32List(n * 3), uv = Float32List(n * 2), la = Float32List(n);
    int k = 0;
    for (int r = 0; r <= _rows; r++) {
      final double lat = 90 - 180 * r / _rows;
      for (int c = 0; c <= _cols; c++) {
        final double lon = -180 + 360 * c / _cols;
        final double th = (90 - lat) * math.pi / 180, ph = lon * math.pi / 180;
        g[k * 3] = math.sin(th) * math.sin(ph);
        g[k * 3 + 1] = -math.cos(th);
        g[k * 3 + 2] = math.sin(th) * math.cos(ph);
        final double fl = lat * math.pi / 180;
        p[k * 3] = math.cos(fl) * math.cos(ph);
        p[k * 3 + 1] = math.cos(fl) * math.sin(ph);
        p[k * 3 + 2] = math.sin(fl);
        uv[k * 2] = c / _cols;
        uv[k * 2 + 1] = r / _rows;
        la[k] = lat;
        k++;
      }
    }
    final List<int> idx = <int>[];
    for (int r = 0; r < _rows; r++) {
      for (int c = 0; c < _cols; c++) {
        final int a = r * (_cols + 1) + c, b = a + 1, d = a + _cols + 1, e = d + 1;
        idx.addAll([a, d, b, b, d, e]);
      }
    }
    // palet iklim menurut lintang (kutub salju → hutan → gurun → tropis)
    const List<double> ls = [0.0, 0.14, 0.26, 0.36, 0.5, 0.64, 0.80, 1.0];
    const List<int> lc = [0xFFE8EEF2, 0xFFB9C9A0, 0xFF8DB36B, 0xFFD2B47C, 0xFF7FB069, 0xFFD2B47C, 0xFF8DB36B, 0xFFE8EEF2];
    const List<double> bs = [0.0, 0.16, 0.34, 0.5, 0.66, 0.84, 1.0];
    const List<int> bc = [0xFFD8D2C8, 0xFFA08B74, 0xFFB4875A, 0xFF9A7B5F, 0xFFB4875A, 0xFFA08B74, 0xFFD8D2C8];
    final Float32List live = Float32List(n * 3), bare = Float32List(n * 3);
    for (int i = 0; i < n; i++) {
      final double t = (90 - la[i]) / 180;
      _grad(t, ls, lc, live, i);
      _grad(t, bs, bc, bare, i);
    }
    _g = g;
    _p = p;
    _uv = uv;
    _lat = la;
    _tri = Uint16List.fromList(idx);
    _live = live;
    _bare = bare;
  }

  static void _grad(double t, List<double> st, List<int> col, Float32List out, int i) {
    int k = 0;
    while (k < st.length - 2 && t > st[k + 1]) {
      k++;
    }
    final double f = ((t - st[k]) / (st[k + 1] - st[k])).clamp(0.0, 1.0);
    final int a = col[k], b = col[k + 1];
    for (int ch = 0; ch < 3; ch++) {
      final int sh = 16 - ch * 8;
      out[i * 3 + ch] = (((a >> sh) & 255) * (1 - f) + ((b >> sh) & 255) * f) / 255;
    }
  }

  // ------------------------------------------------------------------ keadaan
  DeepLook look = const DeepLook(0, 0, 0, 0, 0, 0, 0);
  final ValueNotifier<int> version = ValueNotifier<int>(0);
  final Stopwatch _clock = Stopwatch()..start();
  int get clockMs => _clock.elapsedMilliseconds;

  final List<_PlateTex?> _plates = List<_PlateTex?>.filled(10, null);
  ui.Image? _shelf, _ice, _craton;
  int _cratonKey = -1;
  bool _cratonBusy = false, _disposed = false, _landBuilt = false;

  static ui.Image? _lavaS, _cloudS;
  static Future<void>? _fxJob;
  ui.Image? get lava => _lavaS;
  ui.Image? get clouds => _cloudS;
  bool get ready => _lavaS != null && _cloudS != null;

  Future<void> ensureFx() async {
    if (!ready) await (_fxJob ??= _makeFx());
    if (!_disposed) version.value++;
  }

  static Future<void> _makeFx() async {
    final int lw = kIsWeb ? 768 : 1024, cw = kIsWeb ? 640 : 1024;
    final Uint8List lp = await compute(deepLavaPixels, [lw, lw ~/ 2, 11]);
    _lavaS = await deepImageFrom(lp, lw, lw ~/ 2);
    final Uint8List cp = await compute(deepCloudPixels, [cw, cw ~/ 2, 5]);
    _cloudS = await deepImageFrom(cp, cw, cw ~/ 2);
  }

  /// Bangun tekstur tiap lempeng + paparan & es (sekali, saat peta dunia tersedia).
  Future<void> setLand(GeoDataset? ds) async {
    if (ds == null || _landBuilt) return;
    _landBuilt = true;
    final DeepLand land = DeepLand.from(ds);
    final double ppd = kIsWeb ? 5.0 : 7.0; // piksel per derajat
    for (int p = 0; p < 10; p++) {
      final List<DeepPoly> polys = [for (final DeepPoly q in land.polys) if (q.plate == p) q];
      if (polys.isEmpty) continue;
      final _PlateTex? t = await _plateTex(polys, p == DeepPlates.order.indexOf('ANT'), ppd);
      if (_disposed) {
        t?.img.dispose();
        return;
      }
      _plates[p] = t;
      await Future<void>.delayed(Duration.zero); // beri napas ke UI di antara lempeng
    }
    _shelf = await _maskTex(DeepStatic.shelfPolys, blur: 0);
    _ice = await _maskTex(DeepStatic.icePolys, blur: 4);
    if (!_disposed) version.value++;
  }

  static Future<_PlateTex?> _plateTex(List<DeepPoly> polys, bool polar, double ppd) async {
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Paint white = Paint()..color = Colors.white;
    if (polar) {
      const int n = 900; // lintang ≤ −50°
      final Canvas c = Canvas(rec, const Rect.fromLTWH(0, 0, n * 1.0, n * 1.0));
      final Path path = Path();
      for (final DeepPoly q in polys) {
        for (final Float32List r in q.ll) {
          for (int i = 0; i + 1 < r.length; i += 2) {
            final Offset o = _polarXY(r[i], r[i + 1], n.toDouble());
            if (i == 0) {
              path.moveTo(o.dx, o.dy);
            } else {
              path.lineTo(o.dx, o.dy);
            }
          }
          path.close();
        }
      }
      c.drawPath(path, white);
      final ui.Image img = await rec.endRecording().toImage(n, n);
      return _PlateTex(img, true, 0, 0, 0, -90, -50);
    }
    // jendela bujur berpusat di rata-rata lempeng (agar tidak terpotong garis 180°)
    double sx = 0, sy = 0;
    for (final DeepPoly q in polys) {
      for (final Float32List r in q.ll) {
        for (int i = 0; i + 1 < r.length; i += 2) {
          sx += math.cos(r[i] * math.pi / 180);
          sy += math.sin(r[i] * math.pi / 180);
        }
      }
    }
    final double lonC = math.atan2(sy, sx) * 180 / math.pi;
    double nl(double lon) {
      double l = lon;
      while (l < lonC - 180) {
        l += 360;
      }
      while (l >= lonC + 180) {
        l -= 360;
      }
      return l;
    }

    double x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
    for (final DeepPoly q in polys) {
      for (final Float32List r in q.ll) {
        for (int i = 0; i + 1 < r.length; i += 2) {
          final double l = nl(r[i]);
          x0 = math.min(x0, l);
          x1 = math.max(x1, l);
          y0 = math.min(y0, r[i + 1]);
          y1 = math.max(y1, r[i + 1]);
        }
      }
    }
    x0 -= 1.5;
    x1 += 1.5;
    y0 = math.max(-90, y0 - 1.5);
    y1 = math.min(90, y1 + 1.5);
    final int w = ((x1 - x0) * ppd).round().clamp(8, 2048), h = ((y1 - y0) * ppd).round().clamp(8, 2048);
    final double kx = w / (x1 - x0), ky = h / (y1 - y0);
    final Canvas c = Canvas(rec, Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()));
    final Path path = Path();
    for (final DeepPoly q in polys) {
      for (final Float32List r in q.ll) {
        double prev = nl(r[0]);
        for (int i = 0; i + 1 < r.length; i += 2) {
          double l = nl(r[i]);
          // cincin yang melintasi tepi jendela: jaga tetap bersambung
          while (l - prev > 180) {
            l -= 360;
          }
          while (l - prev < -180) {
            l += 360;
          }
          prev = l;
          final Offset o = Offset((l - x0) * kx, (y1 - r[i + 1]) * ky);
          if (i == 0) {
            path.moveTo(o.dx, o.dy);
          } else {
            path.lineTo(o.dx, o.dy);
          }
        }
        path.close();
      }
    }
    c.drawPath(path, white);
    final ui.Image img = await rec.endRecording().toImage(w, h);
    return _PlateTex(img, false, lonC, x0, x1, y0, y1);
  }

  static Offset _polarXY(double lon, double lat, double n) {
    final double r = ((lat + 90) / 40).clamp(0.0, 1.2);
    final double a = lon * math.pi / 180;
    return Offset((0.5 + 0.5 * r * math.cos(a)) * n, (0.5 + 0.5 * r * math.sin(a)) * n);
  }

  static Future<ui.Image> _maskTex(List<List<double>> polys, {required double blur}) async {
    const int w = 1024, h = 512;
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Canvas c = Canvas(rec, const Rect.fromLTWH(0, 0, w * 1.0, h * 1.0));
    final Path p = Path();
    for (final List<double> s in polys) {
      for (int i = 0; i + 1 < s.length; i += 2) {
        final Offset o = Offset((s[i] + 180) / 360 * w, (90 - s[i + 1]) / 180 * h);
        if (i == 0) {
          p.moveTo(o.dx, o.dy);
        } else {
          p.lineTo(o.dx, o.dy);
        }
      }
      p.close();
    }
    final Paint paint = Paint()..color = Colors.white;
    if (blur > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    c.drawPath(p, paint);
    return rec.endRecording().toImage(w, h);
  }

  /// Dipanggil tiap gerakan slider — MURAH: hanya menyimpan keadaan; tekstur kraton
  /// (zaman Arkean) dibuat ulang jarang sekali.
  void update(double year) {
    look = DeepLook.of(year);
    if (look.ma > 1100) {
      final int key = (look.archean * 24).round() * 100 + (look.ma < 2500 ? ((2500 - look.ma) / 120).round() : 0);
      if (key != _cratonKey && !_cratonBusy) unawaited(_renderCratons(key));
    }
  }

  Future<void> _renderCratons(int key) async {
    _cratonBusy = true;
    try {
      const int w = 1024, h = 512;
      final ui.PictureRecorder rec = ui.PictureRecorder();
      final Canvas c = Canvas(rec, const Rect.fromLTWH(0, 0, w * 1.0, h * 1.0));
      c.drawPath(DeepStatic.cratons(look, w * 1.0, h * 1.0), Paint()..color = Colors.white);
      final ui.Image img = await rec.endRecording().toImage(w, h);
      if (_disposed) {
        img.dispose();
        return;
      }
      final ui.Image? old = _craton;
      _craton = img;
      _cratonKey = key;
      version.value++;
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    } finally {
      _cratonBusy = false;
    }
  }

  Color get atmosphere {
    final DeepLook l = look;
    if (l.lava > 0.3) return const Color(0xFFFF5A1F);
    if (l.archean > 0.15) return Color.lerp(const Color(0xFF3B82F6), const Color(0xFFF59E0B), l.archean)!;
    if (l.snowball > 0.3) return const Color(0xFFBAE6FD);
    return const Color(0xFF3B82F6);
  }

  // ------------------------------------------------------------------ menggambar
  Float32List _pos = Float32List(0), _z = Float32List(0), _sh = Float32List(0), _tex = Float32List(0);
  Int32List _col = Int32List(0);
  // buffer indeks tetap (tanpa membuat list baru tiap frame)
  Uint16List _frontBuf = Uint16List(0), _plateBuf = Uint16List(0);
  Uint16List _front = Uint16List(0);

  /// [st]: matriks globe (skala R · rotX · rotY), kolom-mayor. [mats]: rotasi lempeng.
  void paint(Canvas canvas, Offset c, double R, Float64List st, Float64List mats, {double pulse = 0}) {
    _mesh();
    final Float32List g = _g!;
    final int n = g.length ~/ 3;
    if (_pos.length != n * 2) {
      _pos = Float32List(n * 2);
      _z = Float32List(n);
      _sh = Float32List(n);
      _tex = Float32List(n * 2);
      _col = Int32List(n);
    }
    final DeepLook l = look;
    final double lava = l.lava.clamp(0.0, 1.0);
    final double night = 0.42 + 0.45 * lava;
    for (int i = 0; i < n; i++) {
      final double x = g[i * 3], y = g[i * 3 + 1], z = g[i * 3 + 2];
      final double wx = st[0] * x + st[4] * y + st[8] * z;
      final double wy = st[1] * x + st[5] * y + st[9] * z;
      final double wz = st[2] * x + st[6] * y + st[10] * z;
      _pos[i * 2] = c.dx + wx;
      _pos[i * 2 + 1] = c.dy + wy;
      _z[i] = wz / R;
      _sh[i] = (night + (1.1 - night) * math.max(0.0, (wx * -0.42 + wy * -0.48 + wz * 0.77) / R)).clamp(0.0, 1.0);
    }
    final Uint16List tri = _tri!;
    if (_frontBuf.length != tri.length) {
      _frontBuf = Uint16List(tri.length);
      _plateBuf = Uint16List(tri.length);
    }
    int nf = 0;
    for (int t = 0; t + 2 < tri.length; t += 3) {
      final int a = tri[t], b = tri[t + 1], d = tri[t + 2];
      if (_z[a] + _z[b] + _z[d] > -0.05) {
        _frontBuf[nf++] = a;
        _frontBuf[nf++] = b;
        _frontBuf[nf++] = d;
      }
    }
    _front = Uint16List.sublistView(_frontBuf, 0, nf);

    // 1) laut
    if (lava < 0.995) {
      final Color oc = Color.lerp(const Color(0xFF0B2A57), const Color(0xFF214A3E), l.archean)!;
      _solid(oc, 1);
      _drawColors(canvas, _front);
    }
    // 2) kraton purba
    final ui.Image? cr = _craton;
    if (l.ma > 1100 && cr != null && lava < 0.995) {
      final double a = l.ma > 1300 ? 1.0 : (l.ma - 1100) / 200;
      final double dark = 0.35 + 0.4 * l.archean;
      _landColors(1, a, dark: dark);
      _stdTex(cr);
      _drawTex(canvas, cr, _front);
    }
    // 3) benua bergeser (per lempeng)
    if (l.ma < 1300 && lava < 0.995) {
      final double a = l.ma > 1100 ? 1 - (l.ma - 1100) / 200 : 1.0;
      _landColors(l.barren, a);
      for (int p = 0; p < 10; p++) {
        final _PlateTex? pt = _plates[p];
        if (pt == null) continue;
        final Uint16List idx = _plateUv(pt, mats, p);
        if (idx.isNotEmpty) _drawTex(canvas, pt.img, idx);
      }
    }
    // 4) zaman es: paparan tersingkap & lapisan es (posisi kini)
    if (l.ma < 3) {
      final double ex = (-l.sea / 90).clamp(0.0, 1.0);
      final ui.Image? sh = _shelf, ic = _ice;
      if (ex > 0.02 && sh != null) {
        _landColors(0, ex);
        _stdTex(sh);
        _drawTex(canvas, sh, _front);
      }
      if (l.ice > 0.02 && ic != null) {
        _solid(const Color(0xFFF3F8FC), (0.25 + 0.7 * l.ice).clamp(0.0, 0.95));
        _stdTex(ic);
        _drawTex(canvas, ic, _front);
      }
    }
    // 5) Bumi Bola Salju
    if (l.snowball > 0.01 && lava < 0.995) {
      _solid(const Color(0xFFDCEFF8), 0.93 * l.snowball);
      _drawColors(canvas, _front);
    }
    // 6) lautan magma
    final ui.Image? lv = _lavaS;
    if (lava > 0.005 && lv != null) {
      final double gain = 1 - 0.08 + 0.12 * pulse;
      for (int i = 0; i < n; i++) {
        final int v = (_sh[i] * gain * 255).round().clamp(0, 255);
        _col[i] = ((lava * 255).round() << 24) | (v << 16) | (v << 8) | v;
      }
      _stdTex(lv);
      _drawTex(canvas, lv, _front);
    }
  }

  void _solid(Color col, double alpha) {
    final int a = (alpha.clamp(0.0, 1.0) * 255).round();
    final double r = col.red.toDouble(), gg = col.green.toDouble(), b = col.blue.toDouble();
    for (int i = 0; i < _col.length; i++) {
      final double s = _sh[i];
      _col[i] = (a << 24) | ((r * s).round() << 16) | ((gg * s).round() << 8) | (b * s).round();
    }
  }

  /// Warna daratan per titik: iklim menurut lintang purba (titik bola = posisi purba).
  void _landColors(double barren, double alpha, {double dark = 0}) {
    final Float32List lv = _live!, br = _bare!;
    final int a = (alpha.clamp(0.0, 1.0) * 255).round();
    final double b = barren.clamp(0.0, 1.0), k = 1 - dark;
    for (int i = 0; i < _col.length; i++) {
      final double s = _sh[i] * 255 * k;
      final int r = ((lv[i * 3] * (1 - b) + br[i * 3] * b) * s).round().clamp(0, 255);
      final int gg = ((lv[i * 3 + 1] * (1 - b) + br[i * 3 + 1] * b) * s).round().clamp(0, 255);
      final int bb = ((lv[i * 3 + 2] * (1 - b) + br[i * 3 + 2] * b) * s).round().clamp(0, 255);
      _col[i] = (a << 24) | (r << 16) | (gg << 8) | bb;
    }
  }

  void _stdTex(ui.Image img) {
    final Float32List uv = _uv!;
    final double w = img.width - 1.0, h = img.height - 1.0;
    for (int i = 0; i < uv.length ~/ 2; i++) {
      _tex[i * 2] = uv[i * 2] * w;
      _tex[i * 2 + 1] = uv[i * 2 + 1] * h;
    }
  }

  // koordinat tekstur lempeng: titik bola (posisi purba) → posisi kini (Mᵀ)
  final Float32List _lonW = Float32List((_cols + 1) * (_rows + 1));
  final Uint8List _in = Uint8List((_cols + 1) * (_rows + 1));

  Uint16List _plateUv(_PlateTex pt, Float64List m, int plate) {
    final Float32List p = _p!;
    final int o = plate * 9;
    final int n = p.length ~/ 3;
    final double w = pt.img.width - 1.0, h = pt.img.height - 1.0;
    for (int i = 0; i < n; i++) {
      _in[i] = 0;
      if (_z[i] < -0.25) continue;
      final double x = p[i * 3], y = p[i * 3 + 1], z = p[i * 3 + 2];
      final double X = m[o] * x + m[o + 3] * y + m[o + 6] * z;
      final double Y = m[o + 1] * x + m[o + 4] * y + m[o + 7] * z;
      final double Z = m[o + 2] * x + m[o + 5] * y + m[o + 8] * z;
      final double lat = math.asin(Z.clamp(-1.0, 1.0)) * 180 / math.pi;
      if (pt.polar) {
        if (lat > -48) continue;
        final double r = (lat + 90) / 40;
        final double cl = math.sqrt(math.max(1e-9, X * X + Y * Y));
        _tex[i * 2] = (0.5 + 0.5 * r * X / cl) * w;
        _tex[i * 2 + 1] = (0.5 + 0.5 * r * Y / cl) * h;
        _in[i] = 1;
        continue;
      }
      // toleransi > jarak grid (3,75°) agar tepi benua tak terpotong; di luar gambar = tepi transparan
      if (lat < pt.minLat - 8 || lat > pt.maxLat + 8) continue;
      double lon = math.atan2(Y, X) * 180 / math.pi;
      while (lon < pt.lonC - 180) {
        lon += 360;
      }
      while (lon >= pt.lonC + 180) {
        lon -= 360;
      }
      if (lon < pt.minLon - 10 || lon > pt.maxLon + 10) continue;
      _lonW[i] = lon;
      _tex[i * 2] = (lon - pt.minLon) / (pt.maxLon - pt.minLon) * w;
      _tex[i * 2 + 1] = (pt.maxLat - lat) / (pt.maxLat - pt.minLat) * h;
      _in[i] = 1;
    }
    int k = 0;
    final Uint16List f = _front;
    for (int t = 0; t + 2 < f.length; t += 3) {
      final int a = f[t], b = f[t + 1], d = f[t + 2];
      if (_in[a] == 0 || _in[b] == 0 || _in[d] == 0) continue;
      if (!pt.polar && ((_lonW[a] - _lonW[b]).abs() > 60 || (_lonW[a] - _lonW[d]).abs() > 60)) continue;
      _plateBuf[k++] = a;
      _plateBuf[k++] = b;
      _plateBuf[k++] = d;
    }
    return Uint16List.sublistView(_plateBuf, 0, k);
  }

  void _drawTex(Canvas canvas, ui.Image img, Uint16List idx) {
    if (idx.isEmpty) return;
    final ui.Vertices vx = ui.Vertices.raw(VertexMode.triangles, _pos, colors: _col, textureCoordinates: _tex, indices: idx);
    final Paint p = Paint()
      ..isAntiAlias = true
      ..shader = ui.ImageShader(img, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage, filterQuality: FilterQuality.medium);
    canvas.drawVertices(vx, BlendMode.modulate, p);
    vx.dispose();
  }

  void _drawColors(Canvas canvas, Uint16List idx) {
    if (idx.isEmpty) return;
    final ui.Vertices vx = ui.Vertices.raw(VertexMode.triangles, _pos, colors: _col, indices: idx);
    canvas.drawVertices(vx, BlendMode.dst, Paint()..isAntiAlias = true);
    vx.dispose();
  }

  void dispose() {
    _disposed = true;
    for (final _PlateTex? p in _plates) {
      p?.img.dispose();
    }
    _shelf?.dispose();
    _ice?.dispose();
    _craton?.dispose();
    version.dispose();
  }
}

/// Bentuk statis zaman purba (kraton, paparan dangkal, lapisan es).
class DeepStatic {
  static final List<List<double>> _seeds = () {
    final math.Random r = math.Random(23);
    return [for (int i = 0; i < 20; i++) [r.nextDouble() * 110 - 55, r.nextDouble() * 320 - 160, 3 + r.nextDouble() * 6, r.nextDouble() * 6]];
  }();

  static Path cratons(DeepLook l, double w, double h) {
    final Path p = Path();
    final int count = (5 + 15 * (1 - l.archean)).round();
    final double grow = 0.45 + 1.0 * (1 - l.archean) + (l.ma < 2500 ? 0.5 * ((2500 - l.ma) / 1200).clamp(0.0, 1.0) : 0);
    for (int i = 0; i < count && i < _seeds.length; i++) {
      final List<double> s = _seeds[i];
      final double lat0 = s[0], lon0 = s[1], r0 = s[2] * grow, ph = s[3];
      final double kc = 1 / math.max(0.25, math.cos(lat0 * math.pi / 180));
      for (int j = 0; j < 3; j++) {
        final double cl = lat0 + r0 * 0.6 * math.sin(ph + j * 2.1);
        final double co = lon0 + r0 * 0.8 * math.cos(ph * 1.3 + j * 2.4) * kc;
        final double rj = r0 * (0.5 + 0.3 * ((ph * 7 + j * 3) % 1));
        for (int k = 0; k <= 36; k++) {
          final double a = k / 36 * math.pi * 2;
          final double rr = rj * (1 + 0.18 * math.sin(2 * a + ph + j) + 0.12 * math.sin(5 * a + ph * 2.3 + j) + 0.06 * math.sin(11 * a + ph * 3.1));
          final double lat = (cl + rr * math.sin(a)).clamp(-89.0, 89.0);
          final double lon = co + rr * math.cos(a) * kc;
          final Offset o = Offset((lon + 180) / 360 * w, (90 - lat) / 180 * h);
          if (k == 0) {
            p.moveTo(o.dx, o.dy);
          } else {
            p.lineTo(o.dx, o.dy);
          }
        }
        p.close();
      }
    }
    return p;
  }

  // Paparan Sunda, Sahul, Beringia, Doggerland (perkiraan garis −120 m)
  static const List<List<double>> shelfPolys = [
    [98, 8, 101, 13.5, 105, 12, 109.5, 11, 110.5, 5.5, 115, 7.5, 118.5, 6.5, 119, 2, 117.5, -3.5, 116, -8.5, 111, -8.8, 105.5, -7.5, 101, -3.5, 96, 2, 95, 5.5],
    [130, -9, 132, -5.5, 138, -6.8, 141, -9, 143, -10.5, 142, -16, 137, -15.5, 135.5, -12, 131.5, -12.5, 129, -11],
    [-180, 72, -168, 71, -160, 66, -162, 59, -170, 57, -180, 60],
    [162, 60, 168, 66, 175, 70, 180, 72, 180, 60, 172, 58],
    [-2, 51, 2.5, 51.5, 8, 54, 8.5, 57, 4, 58.5, -1, 57, -3, 54],
  ];

  // lapisan es zaman es (Laurentide, Skandinavia, Patagonia, tepi Antartika)
  static const List<List<double>> icePolys = [
    [-140, 62, -130, 52, -120, 47, -100, 45, -85, 38.5, -72, 40.5, -60, 46, -55, 52, -62, 60, -70, 68, -80, 76, -100, 80, -125, 76, -140, 70],
    [-10, 54, -5, 51, 2, 52.5, 10, 52, 20, 51.5, 32, 54, 45, 60, 60, 66, 65, 72, 50, 76, 30, 79, 10, 78, -5, 70, -12, 62],
    [-75, -40, -71, -38, -70, -46, -71, -54, -76, -53],
    [-180, -62, -90, -64, 0, -62, 90, -60, 180, -62, 180, -90, -180, -90],
  ];
}
