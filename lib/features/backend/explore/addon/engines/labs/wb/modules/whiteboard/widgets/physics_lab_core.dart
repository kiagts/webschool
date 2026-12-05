// ============================================================================
// LAB FISIKA VIRTUAL — kerangka umum
// ----------------------------------------------------------------------------
// Setiap percobaan (PhysExperiment) punya:
//   • parameter yang bisa diatur (slider / pilihan)
//   • simulasi berbasis waktu (step) dengan integrasi numerik
//   • gambar meja lab (paint) yang dianimasikan
//   • pembacaan alat ukur (readouts), grafik langsung (series)
//   • teori singkat & rumus yang diisi nilai saat ini (formulas)
// Panel (physics_lab_panel.dart) hanya mengatur waktu, UI, dan papan.
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

// ----------------------------------------------------------------------------
// FORMAT ANGKA (gaya Indonesia: koma desimal)
// ----------------------------------------------------------------------------
String fmt(double x, [int d = 2]) {
  if (!x.isFinite) return x.isNaN ? '—' : (x > 0 ? '∞' : '−∞');
  String s = x.toStringAsFixed(d);
  if (RegExp(r'^-0[.,]?0*$').hasMatch(s)) s = s.substring(1);
  return s.replaceAll('.', ',').replaceAll('-', '−');
}

/// Format ringkas: jumlah desimal menyesuaikan besar angka.
String fmtA(double x) {
  final double a = x.abs();
  if (a >= 1000) return fmt(x, 0);
  if (a >= 100) return fmt(x, 1);
  if (a >= 1) return fmt(x, 2);
  if (a >= 0.01) return fmt(x, 3);
  if (a == 0) return '0';
  final int e = (math.log(a) / math.ln10).floor();
  return '${fmt(x / math.pow(10, e), 2)}×10${_sup(e)}';
}

String _sup(int e) {
  const String d = '⁰¹²³⁴⁵⁶⁷⁸⁹';
  final String s = e.abs().toString().split('').map((c) => d[int.parse(c)]).join();
  return e < 0 ? '⁻$s' : s;
}

double deg(double r) => r * 180 / math.pi;
double rad(double d) => d * math.pi / 180;

// ----------------------------------------------------------------------------
// MODEL UMUM
// ----------------------------------------------------------------------------
class PhysParam {
  final String key;
  final String label;
  final String unit;
  final double min;
  final double max;
  final double step; // 0 = halus
  final int decimals;
  final List<String>? choices; // bila diisi: value = indeks pilihan
  final bool resets; // mengubahnya me-reset simulasi
  double value;

  PhysParam(this.key, this.label, {this.unit = '', this.min = 0, this.max = 1, this.step = 0, required this.value, this.decimals = 1, this.choices, this.resets = true});

  bool get isChoice => choices != null;
  int get index => value.round().clamp(0, (choices?.length ?? 1) - 1);
  String get display => isChoice ? choices![index] : '${fmt(value, decimals)} $unit'.trim();
}

class PhysReadout {
  final String label;
  final String value;
  final String unit;
  final Color? color;
  const PhysReadout(this.label, this.value, [this.unit = '', this.color]);
}

class PhysSeries {
  final String name;
  final Color color;
  final List<Offset> pts = <Offset>[];
  final int maxPoints;
  final bool dots; // tampilkan sebagai titik (bukan garis)
  PhysSeries(this.name, this.color, {this.maxPoints = 700, this.dots = false});

  void add(double x, double y) {
    if (!x.isFinite || !y.isFinite) return;
    pts.add(Offset(x, y));
    if (pts.length > maxPoints) pts.removeRange(0, pts.length - maxPoints);
  }

  void clear() => pts.clear();
}

class PhysAction {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const PhysAction(this.label, this.icon, this.onTap);
}

abstract class PhysExperiment {
  String get id;
  String get title;
  String get category;
  String get subtitle;
  IconData get icon;

  /// Teori singkat (ditampilkan di panel kanan).
  String get theory;

  /// Rumus dengan nilai saat ini.
  List<String> formulas();

  /// Pembacaan alat ukur saat ini.
  List<PhysReadout> readouts();

  /// Data grafik.
  List<PhysSeries> get series;
  String get graphX => 't (s)';
  String get graphY;

  /// Tombol khusus percobaan (mis. "Tembak", "Putus tali").
  List<PhysAction> actions() => const <PhysAction>[];

  /// Petunjuk interaksi di panggung (mis. "Seret benda").
  String? get hint => null;

  /// Label jam simulasi di panggung (bisa diganti: hari, generasi, jam…).
  String get clock => 't = ${fmt(t, 2)} s';

  final Map<String, PhysParam> p = <String, PhysParam>{};
  double t = 0; // waktu simulasi (s)
  bool finished = false;
  double _sampleAcc = 0;

  void addParam(PhysParam x) => p[x.key] = x;
  List<PhysParam> get params => p.values.toList();
  double v(String k) => p[k]!.value;
  int choice(String k) => p[k]!.index;

  void reset();
  void step(double dt);
  void paint(Canvas c, Size size);

  /// Dipanggil setelah parameter diubah pengguna.
  void onParamChanged(PhysParam x) {
    if (x.resets) reset();
  }

  /// Panggil [f] tiap [every] detik waktu simulasi (untuk merekam grafik).
  void sampleEvery(double dt, double every, void Function() f) {
    _sampleAcc += dt;
    if (_sampleAcc >= every) {
      _sampleAcc = 0;
      f();
    }
  }

  void resetClock() {
    t = 0;
    finished = false;
    _sampleAcc = 1e9; // langsung ambil sampel pertama
    for (final PhysSeries s in series) {
      s.clear();
    }
  }

  // interaksi seret di panggung
  bool hitTest(Offset pos, Size size) => false;
  void drag(Offset pos, Size size) {}
  void endDrag() {}
}

// ----------------------------------------------------------------------------
// ALAT GAMBAR
// ----------------------------------------------------------------------------
class PD {
  static const Color ink = Color(0xFFE2E8F0);
  static const Color dim = Color(0xFF94A3B8);
  static const Color red = Color(0xFFEF4444);
  static const Color green = Color(0xFF22C55E);
  static const Color blue = Color(0xFF3B82F6);
  static const Color cyan = Color(0xFF22D3EE);
  static const Color amber = Color(0xFFF59E0B);
  static const Color violet = Color(0xFFA78BFA);
  static const Color pink = Color(0xFFF472B6);

  /// Skala elemen berukuran tetap (balok, panah, panel) menurut ukuran panggung:
  /// 1 di layar lebar, mengecil sampai 0,62 di HP agar tidak saling menumpuk.
  static double k(Size s) => (math.min(s.width / 640, s.height / 400)).clamp(0.62, 1.0).toDouble();

  /// Batas atas yang aman (di bawah penunjuk waktu di pojok kanan atas).
  static const double safeTop = 46;

  static Paint _soft(Color c, double blur) => Paint()
    ..color = c
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);

  static Color _mix(Color a, Color b, double t) => Color.alphaBlend(b.withOpacity(t.clamp(0.0, 1.0)), a);

  /// Latar laboratorium (dinding + meja). Mengembalikan y permukaan meja.
  static double lab(Canvas c, Size s, {double bench = 0.84}) {
    final double by = s.height * bench;
    final Rect wall = Rect.fromLTWH(0, 0, s.width, by);
    c.drawRect(wall, Paint()..shader = ui.Gradient.linear(wall.topCenter, wall.bottomCenter, const [Color(0xFF1C2433), Color(0xFF151B27)]));
    // cahaya lampu lembut dari atas
    final Offset spot = Offset(s.width * 0.45, -s.height * 0.1);
    c.drawCircle(spot, s.width * 0.75, Paint()..shader = ui.Gradient.radial(spot, s.width * 0.75, const [Color(0x1AFFFFFF), Color(0x00FFFFFF)]));
    // panel dinding samar
    final Paint seam = Paint()
      ..color = Colors.white.withOpacity(0.025)
      ..strokeWidth = 1;
    final double g = math.max(90.0, s.width / 7);
    for (double x = g; x < s.width; x += g) {
      c.drawLine(Offset(x, 0), Offset(x, by), seam);
    }
    if (bench < 0.995) {
      // meja: tepi terang + permukaan + bayangan ke dinding
      c.drawRect(Rect.fromLTWH(0, by - 10, s.width, 10), Paint()..shader = ui.Gradient.linear(Offset(0, by - 10), Offset(0, by), const [Color(0x00000000), Color(0x33000000)]));
      final Rect top = Rect.fromLTWH(0, by, s.width, s.height - by);
      c.drawRect(top, Paint()..shader = ui.Gradient.linear(top.topCenter, top.bottomCenter, const [Color(0xFF3A4152), Color(0xFF232836)]));
      c.drawRect(Rect.fromLTWH(0, by, s.width, 2), Paint()..color = Colors.white.withOpacity(0.18));
      c.drawRect(Rect.fromLTWH(0, by + 2, s.width, 1), Paint()..color = Colors.black.withOpacity(0.25));
    }
    return by;
  }

  /// Langit + tanah (percobaan luar ruang). Mengembalikan y tanah.
  static double outdoor(Canvas c, Size s, {double ground = 0.86}) {
    final double gy = s.height * ground;
    final Rect sky = Rect.fromLTWH(0, 0, s.width, gy);
    c.drawRect(sky, Paint()..shader = ui.Gradient.linear(sky.topCenter, sky.bottomCenter, const [Color(0xFF14233A), Color(0xFF26405E), Color(0xFF4A6A86)], const [0, 0.6, 1]));
    // matahari redup
    final Offset sun = Offset(s.width * 0.82, gy * 0.28);
    c.drawCircle(sun, gy * 0.5, Paint()..shader = ui.Gradient.radial(sun, gy * 0.5, const [Color(0x33FDE68A), Color(0x00FDE68A)]));
    // bukit jauh (dua lapis)
    for (int layer = 0; layer < 2; layer++) {
      final double base = gy - (layer == 0 ? gy * 0.16 : gy * 0.08);
      final double amp = gy * (layer == 0 ? 0.08 : 0.05);
      final Path hill = Path()..moveTo(0, gy);
      for (double x = 0; x <= s.width + 8; x += 8) {
        final double y = base - amp * (0.6 + 0.4 * math.sin(x / s.width * math.pi * (layer == 0 ? 2.2 : 3.4) + layer * 1.3)) * (0.7 + 0.3 * math.sin(x * 0.013 + layer));
        hill.lineTo(x, y);
      }
      hill
        ..lineTo(s.width, gy)
        ..close();
      c.drawPath(hill, Paint()..color = layer == 0 ? const Color(0xFF2E4A57) : const Color(0xFF2F5245));
    }
    final Rect gr = Rect.fromLTWH(0, gy, s.width, s.height - gy);
    c.drawRect(gr, Paint()..shader = ui.Gradient.linear(gr.topCenter, gr.bottomCenter, const [Color(0xFF4D7A3A), Color(0xFF223A1C)]));
    c.drawRect(Rect.fromLTWH(0, gy, s.width, 2), Paint()..color = const Color(0xFF9BC27A).withOpacity(0.55));
    return gy;
  }

  static void text(Canvas c, String s, Offset at, {double size = 12, Color color = ink, bool bold = false, TextAlign align = TextAlign.left, double? maxWidth, bool center = false}) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontSize: size, color: color, fontWeight: bold ? FontWeight.w600 : FontWeight.w500, height: 1.2),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
    );
    if (maxWidth != null && align != TextAlign.left) {
      tp.layout(minWidth: maxWidth, maxWidth: maxWidth);
    } else {
      tp.layout(maxWidth: maxWidth ?? double.infinity);
    }
    tp.paint(c, center ? at - Offset(tp.width / 2, tp.height / 2) : at);
  }

  /// Label berlatar (pill).
  static void pill(Canvas c, String s, Offset center, {Color color = ink, Color? border, double size = 11, double alpha = 1}) {
    final TextPainter tp = TextPainter(text: TextSpan(text: s, style: TextStyle(fontSize: size, color: color.withOpacity(color.opacity * alpha), fontWeight: FontWeight.w600)), textDirection: TextDirection.ltr)..layout();
    final Rect r = Rect.fromCenter(center: center, width: tp.width + 14, height: tp.height + 7);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(20)), Paint()..color = const Color(0xFF0B1120).withOpacity(0.72 * alpha));
    if (border != null) {
      c.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(20)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = border.withOpacity(0.6 * alpha));
    }
    tp.paint(c, Offset(r.left + 7, r.top + 3.5));
  }

  /// Label berlatar yang ditambatkan di kiri (tidak keluar layar).
  static void pillLeft(Canvas c, String s, Offset topLeft, {Color color = ink, double size = 11, double? maxWidth}) {
    final TextPainter tp = TextPainter(text: TextSpan(text: s, style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.w600)), textDirection: TextDirection.ltr, maxLines: 2, ellipsis: '…')..layout(maxWidth: maxWidth ?? double.infinity);
    final Rect r = Rect.fromLTWH(topLeft.dx, topLeft.dy, tp.width + 16, tp.height + 9);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(12)), Paint()..color = const Color(0xFF0B1120).withOpacity(0.72));
    tp.paint(c, Offset(r.left + 8, r.top + 4.5));
  }

  /// Panah vektor dengan label opsional.
  static void arrow(Canvas c, Offset from, Offset to, Color color, {double width = 3, String? label, bool dashed = false}) {
    final Offset d = to - from;
    final double len = d.distance;
    if (len < 2) return;
    final Offset u = d / len;
    final Offset n = Offset(-u.dy, u.dx);
    final double head = math.min(11.0, len * 0.45) + width;
    final Offset base = to - u * head * 0.85;
    final Path h = Path()
      ..moveTo(to.dx, to.dy)
      ..lineTo(base.dx + n.dx * head * 0.5 - u.dx * head * 0.15, base.dy + n.dy * head * 0.5 - u.dy * head * 0.15)
      ..lineTo(base.dx, base.dy)
      ..lineTo(base.dx - n.dx * head * 0.5 - u.dx * head * 0.15, base.dy - n.dy * head * 0.5 - u.dy * head * 0.15)
      ..close();
    // garis tepi gelap tipis supaya terbaca di latar apa pun
    final Paint edge = Paint()
      ..color = Colors.black.withOpacity(0.35)
      ..strokeWidth = width + 2
      ..strokeCap = StrokeCap.round;
    final Paint p = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    if (dashed) {
      dashLine(c, from, base, p, dash: 7, gap: 5);
    } else {
      c.drawLine(from, base, edge);
      c.drawLine(from, base, p);
    }
    c.drawPath(
        h,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.black.withOpacity(0.3));
    c.drawPath(h, Paint()..color = color);
    if (label != null) {
      pill(c, label, to + u * 14 + n * 4, color: color, size: 10.5);
    }
  }

  static void dashLine(Canvas c, Offset a, Offset b, Paint p, {double dash = 6, double gap = 4}) {
    final double len = (b - a).distance;
    if (len < 0.5) return;
    final Offset u = (b - a) / len;
    double s = 0;
    while (s < len) {
      final double e = math.min(len, s + dash);
      c.drawLine(a + u * s, a + u * e, p);
      s = e + gap;
    }
  }

  /// Bola mengilap dengan bayangan lembut.
  static void ball(Canvas c, Offset o, double r, Color col) {
    c.drawCircle(o + Offset(r * 0.18, r * 0.28), r * 0.98, _soft(Colors.black.withOpacity(0.35), r * 0.25));
    c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o + Offset(-r * 0.35, -r * 0.4), r * 1.55, [_mix(col, Colors.white, 0.55), col, _mix(col, Colors.black, 0.6)], const [0, 0.42, 1]));
    // pantulan tepi bawah + titik kilap
    c.drawArc(
        Rect.fromCircle(center: o, radius: r * 0.86),
        0.35,
        2.2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.1
          ..color = Colors.white.withOpacity(0.12));
    c.drawCircle(o + Offset(-r * 0.38, -r * 0.42), r * 0.2, _soft(Colors.white.withOpacity(0.75), r * 0.08));
  }

  /// Balok logam / kayu.
  static void block(Canvas c, Rect r, Color col, {String? label, double radius = 4}) {
    final RRect rr = RRect.fromRectAndRadius(r, Radius.circular(radius));
    c.drawRRect(rr.shift(const Offset(2, 4)), _soft(Colors.black.withOpacity(0.35), 4));
    c.drawRRect(rr, Paint()..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, [_mix(col, Colors.white, 0.28), col, _mix(col, Colors.black, 0.32)], const [0, 0.55, 1]));
    // sisi atas memantulkan cahaya
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(r.left + 2, r.top + 2, r.width - 4, math.min(5.0, r.height * 0.18)), topLeft: Radius.circular(radius), topRight: Radius.circular(radius)), Paint()..color = Colors.white.withOpacity(0.16));
    c.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black.withOpacity(0.25),
    );
    if (label != null) text(c, label, r.center, size: math.min(12.5, math.max(8.5, r.height * 0.3)), color: Colors.white, center: true, align: TextAlign.center);
  }

  /// Pegas heliks (lilitan depan terang, belakang gelap) dari a ke b.
  static void spring(Canvas c, Offset a, Offset b, {int coils = 12, double width = 14, Color color = const Color(0xFFCBD5E1), double stroke = 2.2}) {
    final Offset d = b - a;
    final double len = d.distance;
    if (len < 1) return;
    final Offset u = d / len;
    final Offset n = Offset(-u.dy, u.dx);
    final double lead = math.min(10.0, len * 0.1);
    final int segs = coils * 18;
    final List<Offset> pts = <Offset>[];
    final List<double> depth = <double>[];
    for (int i = 0; i <= segs; i++) {
      final double f = i / segs;
      final double ph = f * coils * 2 * math.pi;
      pts.add(a + u * (lead + (len - 2 * lead) * f) + n * (width / 2 * math.sin(ph)));
      depth.add(math.cos(ph));
    }
    final Paint back = Paint()
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = _mix(color, Colors.black, 0.45);
    final Paint front = Paint()
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    c.drawLine(a, pts.first, front..color = color);
    c.drawLine(pts.last, b, front..color = color);
    for (int i = 0; i < segs; i++) {
      if (depth[i] < 0) c.drawLine(pts[i], pts[i + 1], back);
    }
    for (int i = 0; i < segs; i++) {
      if (depth[i] >= 0) {
        front.color = _mix(color, Colors.white, 0.35 * depth[i]);
        c.drawLine(pts[i], pts[i + 1], front);
      }
    }
  }

  /// Penggaris horizontal (skala meter).
  static void ruler(Canvas c, double x0, double y, double pxPerUnit, double maxUnit, {double every = 1, String unit = 'm', int labelEvery = 1}) {
    final Paint p = Paint()
      ..color = Colors.white.withOpacity(0.45)
      ..strokeWidth = 1;
    c.drawLine(Offset(x0, y), Offset(x0 + maxUnit * pxPerUnit, y), p);
    int i = 0;
    for (double u = 0; u <= maxUnit + 1e-9; u += every) {
      final double x = x0 + u * pxPerUnit;
      final bool major = i % labelEvery == 0;
      c.drawLine(Offset(x, y), Offset(x, y + (major ? 6 : 3)), p);
      if (major) text(c, '${fmt(u, every < 1 ? 1 : 0)}${u == 0 ? ' $unit' : ''}', Offset(x, y + 13), size: 9, color: dim, center: true);
      i++;
    }
  }

  /// Batang energi (Ep, Ek, total) — panel kecil berlatar gelap.
  static void energyBars(Canvas c, Rect area, List<MapEntry<String, double>> items, List<Color> colors, double maxValue) {
    c.drawRRect(RRect.fromRectAndRadius(area, const Radius.circular(12)), Paint()..color = const Color(0xFF0B1120).withOpacity(0.62));
    final double small = (area.height / 170).clamp(0.6, 1.0);
    text(c, 'Energi', Offset(area.left + 10, area.top + 7), size: 10 * small + 0.5, color: dim);
    final double top = area.top + 26 * small, bottom = area.bottom - 20 * small;
    final double bw = (area.width - 16) / items.length;
    for (int i = 0; i < items.length; i++) {
      final double v = items[i].value.isFinite ? items[i].value : 0;
      final double full = bottom - top;
      final double h = maxValue <= 0 ? 0 : (v / maxValue).clamp(0.0, 1.0) * full;
      final double x = area.left + 8 + i * bw + bw * 0.2;
      final double w = bw * 0.6;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, top, w, full), const Radius.circular(4)), Paint()..color = Colors.white.withOpacity(0.05));
      if (h > 0.5) {
        final Rect r = Rect.fromLTWH(x, bottom - h, w, h);
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [_mix(colors[i], Colors.white, 0.25), colors[i]]));
      }
      text(c, items[i].key, Offset(x + w / 2, area.bottom - 10 * small), size: 9.5 * small + 0.5, color: dim, center: true);
    }
  }

  /// Jam ukur bundar (dial) dengan jarum.
  static void dial(Canvas c, Offset o, double r, double value, double minV, double maxV, {String label = '', String unit = '', Color color = const Color(0xFF22D3EE), bool centerZero = false}) {
    c.drawCircle(o + const Offset(0, 3), r, _soft(Colors.black.withOpacity(0.4), 5));
    c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o + Offset(0, -r * 0.3), r * 1.3, const [Color(0xFF1E293B), Color(0xFF0B1120)]));
    c.drawCircle(
      o,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, r * 0.06)
        ..shader = ui.Gradient.linear(o - Offset(0, r), o + Offset(0, r), const [Color(0xFF94A3B8), Color(0xFF475569)]),
    );
    const double a0 = math.pi * 0.8, sweep = math.pi * 1.4;
    final double f = ((value - minV) / (maxV - minV)).clamp(0.0, 1.0);
    // pita nilai
    c.drawArc(
        Rect.fromCircle(center: o, radius: r * 0.8),
        a0,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.07
          ..color = Colors.white.withOpacity(0.07));
    c.drawArc(
        Rect.fromCircle(center: o, radius: r * 0.8),
        a0,
        sweep * f,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.07
          ..strokeCap = StrokeCap.round
          ..color = color.withOpacity(0.55));
    for (int i = 0; i <= 10; i++) {
      final double a = a0 + sweep * i / 10;
      final Offset uu = Offset(math.cos(a), math.sin(a));
      c.drawLine(
        o + uu * r * 0.7,
        o + uu * r * (i % 5 == 0 ? 0.56 : 0.63),
        Paint()
          ..color = Colors.white.withOpacity(i % 5 == 0 ? 0.6 : 0.35)
          ..strokeWidth = 1.1,
      );
    }
    final double a = a0 + sweep * f;
    final Offset tip = o + Offset(math.cos(a), math.sin(a)) * r * 0.74;
    c.drawLine(
      o + const Offset(1, 2),
      tip + const Offset(1, 2),
      Paint()
        ..color = Colors.black.withOpacity(0.35)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    c.drawLine(
      o,
      tip,
      Paint()
        ..color = color
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    c.drawCircle(o, math.max(3.0, r * 0.08), Paint()..color = const Color(0xFFE2E8F0));
    if (label.isNotEmpty) text(c, label, o + Offset(0, r * 0.4), size: math.max(8.0, r * 0.19), color: dim, center: true);
    text(c, '${fmtA(value)} $unit', o + Offset(0, r + 10), size: math.max(9.0, r * 0.22), color: color, center: true, bold: true);
  }

  /// Warna cahaya tampak dari panjang gelombang (nm).
  static Color wavelengthColor(double nm) {
    double r = 0, g = 0, b = 0;
    if (nm < 380) {
      return const Color(0xFF8B5CF6);
    } else if (nm < 440) {
      r = -(nm - 440) / 60;
      b = 1;
    } else if (nm < 490) {
      g = (nm - 440) / 50;
      b = 1;
    } else if (nm < 510) {
      g = 1;
      b = -(nm - 510) / 20;
    } else if (nm < 580) {
      r = (nm - 510) / 70;
      g = 1;
    } else if (nm < 645) {
      r = 1;
      g = -(nm - 645) / 65;
    } else if (nm <= 780) {
      r = 1;
    } else {
      return const Color(0xFF7F1D1D);
    }
    return Color.fromARGB(255, (r * 255).round(), (g * 255).round(), (b * 255).round());
  }
}

// ----------------------------------------------------------------------------
// GRAFIK LANGSUNG
// ----------------------------------------------------------------------------
class PhysGraphPainter extends CustomPainter {
  final List<PhysSeries> series;
  final String xLabel;
  final String yLabel;
  final bool dark;
  final int version;
  PhysGraphPainter({required this.series, required this.xLabel, required this.yLabel, this.dark = true, this.version = 0});

  static double _niceStep(double span) {
    if (span <= 0 || !span.isFinite) return 1;
    final double raw = span / 5;
    final double mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final double n = raw / mag;
    return (n < 1.5 ? 1 : (n < 3 ? 2 : (n < 7 ? 5 : 10))) * mag;
  }

  @override
  void paint(Canvas canvas, Size size) {
    try {
      _paint(canvas, size);
    } catch (e) {
      debugPrint('PhysGraphPainter: $e');
    }
  }

  void _paint(Canvas c, Size size) {
    final Color axis = dark ? Colors.white54 : Colors.black54;
    final Color gridC = dark ? Colors.white10 : Colors.black12;
    final Color lab = dark ? Colors.white70 : Colors.black87;
    double minX = double.infinity, maxX = -double.infinity, minY = double.infinity, maxY = -double.infinity;
    for (final PhysSeries s in series) {
      for (final Offset p in s.pts) {
        if (p.dx < minX) minX = p.dx;
        if (p.dx > maxX) maxX = p.dx;
        if (p.dy < minY) minY = p.dy;
        if (p.dy > maxY) maxY = p.dy;
      }
    }
    const double l = 44, r = 10, top = 22, bottom = 28;
    final Rect plot = Rect.fromLTRB(l, top, size.width - r, size.height - bottom);
    if (!minX.isFinite) {
      PD.text(c, 'Grafik muncul saat simulasi berjalan', plot.center, size: 11, color: axis, center: true);
      return;
    }
    if (maxX - minX < 1e-9) maxX = minX + 1;
    if (minY > 0 && minY < (maxY - minY) * 0.6) minY = 0;
    if (maxY < 0 && -maxY < (maxY - minY) * 0.6) maxY = 0;
    if (maxY - minY < 1e-9) {
      maxY += 1;
      minY -= 1;
    }
    final double padY = (maxY - minY) * 0.08;
    minY -= padY;
    maxY += padY;
    Offset map(Offset p) => Offset(plot.left + (p.dx - minX) / (maxX - minX) * plot.width, plot.bottom - (p.dy - minY) / (maxY - minY) * plot.height);

    final Paint gp = Paint()
      ..color = gridC
      ..strokeWidth = 1;
    final double sx = _niceStep(maxX - minX), sy = _niceStep(maxY - minY);
    for (double x = (minX / sx).ceil() * sx; x <= maxX + 1e-9; x += sx) {
      final double px = map(Offset(x, 0)).dx;
      c.drawLine(Offset(px, plot.top), Offset(px, plot.bottom), gp);
      PD.text(c, fmtA(x), Offset(px, plot.bottom + 9), size: 9, color: axis, center: true);
    }
    for (double y = (minY / sy).ceil() * sy; y <= maxY + 1e-9; y += sy) {
      final double py = map(Offset(0, y)).dy;
      c.drawLine(Offset(plot.left, py), Offset(plot.right, py), gp);
      PD.text(c, fmtA(y), Offset(plot.left - 44, py - 6), size: 9, color: axis, align: TextAlign.right, maxWidth: 40);
    }
    // sumbu nol
    final Paint ap = Paint()
      ..color = axis
      ..strokeWidth = 1.2;
    if (minY < 0 && maxY > 0) c.drawLine(Offset(plot.left, map(const Offset(0, 0)).dy), Offset(plot.right, map(const Offset(0, 0)).dy), ap);
    c.drawLine(plot.bottomLeft, plot.bottomRight, ap);
    c.drawLine(plot.bottomLeft, plot.topLeft, ap);
    PD.text(c, xLabel, Offset(plot.left, size.height - 13), size: 9.5, color: lab, align: TextAlign.right, bold: true, maxWidth: plot.width);
    PD.text(c, yLabel, const Offset(4, 4), size: 9.5, color: lab, bold: true);

    c.save();
    c.clipRect(plot.inflate(2));
    for (final PhysSeries s in series) {
      if (s.pts.isEmpty) continue;
      if (s.dots || s.pts.length <= 3) {
        for (final Offset p in s.pts) {
          c.drawCircle(map(p), 4.5, Paint()..color = s.color);
          c.drawCircle(
            map(p),
            4.5,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = Colors.white70,
          );
        }
        continue;
      }
      final Path path = Path();
      for (int i = 0; i < s.pts.length; i++) {
        final Offset q = map(s.pts[i]);
        if (i == 0) {
          path.moveTo(q.dx, q.dy);
        } else {
          path.lineTo(q.dx, q.dy);
        }
      }
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..color = s.color,
      );
      c.drawCircle(map(s.pts.last), 3.5, Paint()..color = s.color);
    }
    c.restore();
    // legenda
    double lx = plot.left + 6;
    for (final PhysSeries s in series) {
      if (s.name.isEmpty) continue;
      c.drawRect(Rect.fromLTWH(lx, plot.top + 4, 10, 3), Paint()..color = s.color);
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: s.name,
          style: TextStyle(fontSize: 9.5, color: lab, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(lx + 13, plot.top - 1));
      lx += tp.width + 24;
    }
  }

  @override
  bool shouldRepaint(covariant PhysGraphPainter old) => true;
}
