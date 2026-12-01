// ============================================================================
// ATLAS SEJARAH — penggambar globe bertekstur + label + sorotan + ketuk.
// Konvensi sama dengan globe sejarah: unit(lat,lon) = (sinθ·sinφ, −cosθ, sinθ·cosφ),
// matriks = scale(R) · rotX(pitch) · rotY(yaw); titik terlihat bila wz > 0.
// ============================================================================

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import 'atlas_data.dart';
import 'atlas_texture.dart';

/// Proyeksi terakhir yang digambar (untuk ketuk & area zoom).
class AtlasView {
  Offset c = Offset.zero;
  double R = 1;
  Float64List st = Float64List(16);
  Rect visible = Rect.zero;
  bool valid = false;

  /// layar → (lon, lat); null bila di luar bola
  (double, double)? lonLatAt(Offset p) {
    if (!valid) return null;
    final double dx = p.dx - c.dx, dy = p.dy - c.dy;
    final double r2 = R * R - dx * dx - dy * dy;
    if (r2 <= 0) return null;
    final double wz = math.sqrt(r2);
    // M = R·Rot → model = Rotᵀ·w / R  (st kolom-mayor: w_i = Σ st[j*4+i]·m_j)
    final double k = 1 / (R * R);
    final double x = (st[0] * dx + st[1] * dy + st[2] * wz) * k;
    final double y = (st[4] * dx + st[5] * dy + st[6] * wz) * k;
    final double z = (st[8] * dx + st[9] * dy + st[10] * wz) * k;
    final double th = math.acos((-y).clamp(-1.0, 1.0));
    final double lat = 90 - th * 180 / math.pi;
    final double lon = math.atan2(x, z) * 180 / math.pi;
    return (lon, lat);
  }

  /// Kotak lon/lat yang tampak di layar (null bila melintasi garis tanggal / kutub).
  List<double>? visibleBox() {
    if (!valid) return null;
    double x0 = 999, y0 = 999, x1 = -999, y1 = -999;
    int hits = 0;
    for (int i = 0; i <= 8; i++) {
      for (int j = 0; j <= 8; j++) {
        final (double, double)? ll = lonLatAt(Offset(visible.left + visible.width * i / 8, visible.top + visible.height * j / 8));
        if (ll == null) continue;
        hits++;
        x0 = math.min(x0, ll.$1);
        x1 = math.max(x1, ll.$1);
        y0 = math.min(y0, ll.$2);
        y1 = math.max(y1, ll.$2);
      }
    }
    if (hits < 20 || x1 - x0 > 150 || y1 - y0 > 80) return null;
    final double mx = (x1 - x0) * 0.12 + 1, my = (y1 - y0) * 0.12 + 1;
    return [math.max(-180, x0 - mx), math.max(-90, y0 - my), math.min(180, x1 + mx), math.min(90, y1 + my)];
  }
}

class AtlasGlobe {
  // ------------------------------------------------------------------ mesh bola
  static const int _cols = 96, _rows = 48;
  static Float32List? _unit; // xyz satuan
  static Float32List? _uv; // 0..1
  static Uint16List? _tri;

  static vm.Vector3 unit(double lat, double lon) {
    final double th = (90.0 - lat) * math.pi / 180.0, ph = lon * math.pi / 180.0;
    return vm.Vector3(math.sin(th) * math.sin(ph), -math.cos(th), math.sin(th) * math.cos(ph));
  }

  static void _buildMesh() {
    if (_unit != null) return;
    final int n = (_cols + 1) * (_rows + 1);
    final Float32List u = Float32List(n * 3), t = Float32List(n * 2);
    int k = 0;
    for (int r = 0; r <= _rows; r++) {
      final double lat = 90 - 180 * r / _rows;
      for (int col = 0; col <= _cols; col++) {
        final double lon = -180 + 360 * col / _cols;
        final vm.Vector3 p = unit(lat, lon);
        u[k * 3] = p.x;
        u[k * 3 + 1] = p.y;
        u[k * 3 + 2] = p.z;
        t[k * 2] = col / _cols;
        t[k * 2 + 1] = r / _rows;
        k++;
      }
    }
    final List<int> idx = <int>[];
    for (int r = 0; r < _rows; r++) {
      for (int col = 0; col < _cols; col++) {
        final int a = r * (_cols + 1) + col, b = a + 1, c = a + _cols + 1, d = c + 1;
        idx.addAll([a, c, b, b, c, d]);
      }
    }
    _unit = u;
    _uv = t;
    _tri = Uint16List.fromList(idx);
  }

  // buffer kerja (dipakai ulang antar frame)
  Float32List _pos = Float32List(0), _tex = Float32List(0), _z = Float32List(0);
  Int32List _col = Int32List(0);
  final Map<String, TextPainter> _tp = <String, TextPainter>{};

  static const double _lx = -0.42, _ly = -0.48, _lz = 0.77;

  /// Gambar permukaan bertekstur [img] (peta datar penuh).
  /// [gain] mengali terang verteks, [night] = terang sisi malam (lava: tinggi),
  /// [blend] = cara menempel ke kanvas (awan: screen).
  void drawSurface(Canvas canvas, Offset c, double R, Float64List st, ui.Image img, {double gain = 1, double night = 0.42, BlendMode blend = BlendMode.srcOver}) {
    _buildMesh();
    final Float32List u = _unit!, uv = _uv!;
    final int n = u.length ~/ 3;
    if (_pos.length != n * 2) {
      _pos = Float32List(n * 2);
      _tex = Float32List(n * 2);
      _z = Float32List(n);
      _col = Int32List(n);
    }
    final double W = img.width.toDouble(), H = img.height.toDouble();
    for (int i = 0; i < n; i++) {
      final double x = u[i * 3], y = u[i * 3 + 1], z = u[i * 3 + 2];
      final double wx = st[0] * x + st[4] * y + st[8] * z;
      final double wy = st[1] * x + st[5] * y + st[9] * z;
      final double wz = st[2] * x + st[6] * y + st[10] * z;
      _pos[i * 2] = c.dx + wx;
      _pos[i * 2 + 1] = c.dy + wy;
      _z[i] = wz / R;
      final int g = ((night + (1.1 - night) * math.max(0.0, (wx * _lx + wy * _ly + wz * _lz) / R)).clamp(0.0, 1.0) * gain * 255).round().clamp(0, 255);
      _col[i] = 0xFF000000 | (g << 16) | (g << 8) | g;
      _tex[i * 2] = uv[i * 2] * (W - 1);
      _tex[i * 2 + 1] = uv[i * 2 + 1] * (H - 1);
    }
    final Uint16List tri = _tri!;
    if (_visBuf.length != tri.length) _visBuf = Uint16List(tri.length);
    int nv = 0;
    for (int t = 0; t + 2 < tri.length; t += 3) {
      final int a = tri[t], b = tri[t + 1], d = tri[t + 2];
      if (_z[a] + _z[b] + _z[d] > -0.05) {
        _visBuf[nv++] = a;
        _visBuf[nv++] = b;
        _visBuf[nv++] = d;
      }
    }
    _draw(canvas, img, Uint16List.sublistView(_visBuf, 0, nv), blend);
  }

  /// Tekstur detail untuk area zoom digambar di atas permukaan.
  void drawRegion(Canvas canvas, Offset c, double R, Float64List st, AtlasRegion rg) {
    const int gc = 28, gr = 28;
    final int n = (gc + 1) * (gr + 1);
    final Float32List pos = Float32List(n * 2), tex = Float32List(n * 2), zz = Float32List(n);
    final Int32List col = Int32List(n);
    final double W = rg.image.width - 1.0, H = rg.image.height - 1.0;
    int k = 0;
    for (int r = 0; r <= gr; r++) {
      final double lat = rg.maxLat - (rg.maxLat - rg.minLat) * r / gr;
      for (int q = 0; q <= gc; q++) {
        final double lon = rg.minLon + (rg.maxLon - rg.minLon) * q / gc;
        final vm.Vector3 p = unit(lat, lon) * 1.0004;
        final double wx = st[0] * p.x + st[4] * p.y + st[8] * p.z;
        final double wy = st[1] * p.x + st[5] * p.y + st[9] * p.z;
        final double wz = st[2] * p.x + st[6] * p.y + st[10] * p.z;
        pos[k * 2] = c.dx + wx;
        pos[k * 2 + 1] = c.dy + wy;
        zz[k] = wz / R;
        final int g = ((0.42 + 0.68 * math.max(0.0, (wx * _lx + wy * _ly + wz * _lz) / R)).clamp(0.0, 1.0) * 255).round();
        col[k] = 0xFF000000 | (g << 16) | (g << 8) | g;
        tex[k * 2] = W * q / gc;
        tex[k * 2 + 1] = H * r / gr;
        k++;
      }
    }
    final List<int> idx = <int>[];
    for (int r = 0; r < gr; r++) {
      for (int q = 0; q < gc; q++) {
        final int a = r * (gc + 1) + q, b = a + 1, cc = a + gc + 1, d = cc + 1;
        if (zz[a] > 0 && zz[b] > 0 && zz[cc] > 0) idx.addAll([a, cc, b]);
        if (zz[b] > 0 && zz[cc] > 0 && zz[d] > 0) idx.addAll([b, cc, d]);
      }
    }
    if (idx.isEmpty) return;
    final ui.Vertices vx = ui.Vertices.raw(VertexMode.triangles, pos, colors: col, textureCoordinates: tex, indices: Uint16List.fromList(idx));
    final Paint p = Paint()
      ..isAntiAlias = true
      ..shader = ui.ImageShader(rg.image, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage, filterQuality: FilterQuality.medium);
    canvas.drawVertices(vx, BlendMode.modulate, p);
    vx.dispose();
  }

  Uint16List _visBuf = Uint16List(0);

  void _draw(Canvas canvas, ui.Image img, Uint16List idx, [BlendMode blend = BlendMode.srcOver]) {
    final ui.Vertices vx = ui.Vertices.raw(VertexMode.triangles, _pos, colors: _col, textureCoordinates: _tex, indices: idx);
    final Paint p = Paint()
      ..isAntiAlias = true
      ..blendMode = blend
      ..shader = ui.ImageShader(img, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage, filterQuality: FilterQuality.medium);
    canvas.drawVertices(vx, BlendMode.modulate, p);
    vx.dispose();
  }

  /// Pinggiran bola: bayangan halus + pendar atmosfer.
  static void drawRim(Canvas canvas, Offset c, double R) {
    canvas.drawCircle(c, R, Paint()..shader = const RadialGradient(colors: [Color(0x00000000), Color(0x00000000), Color(0x55000000)], stops: [0, 0.84, 1]).createShader(Rect.fromCircle(center: c, radius: R)));
    canvas.drawCircle(
      c,
      R + 0.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x5593C5FD),
    );
  }

  // ------------------------------------------------------------------ sorotan
  void drawOutline(Canvas canvas, Offset c, Float64List st, AtlasShape s, Color col, double R) {
    final Path p = Path();
    final List<Float32List> rings = R > 900 ? s.fine : s.coarse;
    for (final Float32List r in rings) {
      bool pen = false;
      final int n = r.length ~/ 2;
      for (int i = 0; i <= n; i++) {
        final int j = i % n;
        final vm.Vector3 u = unit(r[j * 2 + 1], r[j * 2]) * 1.001;
        final double wz = st[2] * u.x + st[6] * u.y + st[10] * u.z;
        if (wz <= 0) {
          pen = false;
          continue;
        }
        final double x = c.dx + st[0] * u.x + st[4] * u.y + st[8] * u.z, y = c.dy + st[1] * u.x + st[5] * u.y + st[9] * u.z;
        if (pen) {
          p.lineTo(x, y);
        } else {
          p.moveTo(x, y);
          pen = true;
        }
      }
    }
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withOpacity(0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  // ------------------------------------------------------------------ label
  /// Nama kerajaan: besar dulu, yang bertabrakan dilewati.
  void drawLabels(Canvas canvas, Offset c, double R, Float64List st, AtlasData d, List<int> active, Rect clip, {int? selected}) {
    const double earthKm = 6371;
    final List<int> order = List<int>.from(active)..sort((a, b) => d.shapes[b].area.compareTo(d.shapes[a].area));
    final List<Rect> used = <Rect>[];
    final Set<int> named = <int>{};
    int drawn = 0;
    for (final int i in order) {
      if (drawn >= 44) break;
      final AtlasShape s = d.shapes[i];
      if (named.contains(s.polity)) continue;
      final double pxR = math.sqrt(s.area / math.pi) / earthKm * R; // jari-jari wilayah di layar
      if (pxR < 16 && i != selected) continue;
      final vm.Vector3 u = unit(s.labelLat, s.labelLon);
      final double wz = (st[2] * u.x + st[6] * u.y + st[10] * u.z) / R;
      if (wz < 0.18) continue;
      final Offset o = c + Offset(st[0] * u.x + st[4] * u.y + st[8] * u.z, st[1] * u.x + st[5] * u.y + st[9] * u.z);
      if (!clip.contains(o)) continue;
      final double fs = (pxR * 0.16).clamp(9.0, 14.0);
      final String name = d.polities[s.polity].name;
      final String key = '$name|${fs.round()}';
      final TextPainter tp = _tp[key] ??= TextPainter(
        text: TextSpan(
          text: fs >= 12 ? name.toUpperCase() : name,
          style: TextStyle(
            color: Colors.white,
            fontSize: fs.roundToDouble(),
            fontWeight: FontWeight.w600,
            letterSpacing: fs >= 12 ? 0.8 : 0.2,
            shadows: const [
              Shadow(color: Color(0xCC000000), blurRadius: 3),
              Shadow(color: Color(0x99000000), blurRadius: 1),
            ],
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: 2,
      )..layout(maxWidth: math.max(70, math.min(160, pxR * 2.2)));
      final double a = (0.35 + wz).clamp(0.0, 1.0); // memudar di tepi bola
      final Rect rect = Rect.fromCenter(center: o, width: tp.width + 6, height: tp.height + 2);
      if (used.any((r) => r.overlaps(rect))) continue;
      used.add(rect);
      named.add(s.polity);
      drawn++;
      if (a < 0.98) {
        canvas.saveLayer(rect.inflate(4), Paint()..color = Colors.white.withOpacity(a));
        tp.paint(canvas, Offset(o.dx - tp.width / 2, o.dy - tp.height / 2));
        canvas.restore();
      } else {
        tp.paint(canvas, Offset(o.dx - tp.width / 2, o.dy - tp.height / 2));
      }
    }
    if (_tp.length > 400) {
      for (final TextPainter t in _tp.values) {
        t.dispose();
      }
      _tp.clear();
    }
  }

  void dispose() {
    for (final TextPainter t in _tp.values) {
      t.dispose();
    }
    _tp.clear();
  }
}
