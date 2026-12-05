// ============================================================================
// CHEM LAB SCENE — gambar meja laboratorium & animasi tingkat partikel
// ----------------------------------------------------------------------------
//  • ChemBenchPainter   : labu Erlenmeyer, gelas kimia yang menuang, tabung
//                         gas, pembakar Bunsen, elektrode, lampu UV, sensor
//                         suhu/pH, gelembung, endapan, nyala api, kilatan.
//  • ParticleScene +
//    MoleculeMorphPainter: model bola-dan-batang 3D; atom reaktan bergerak dan
//                         menyusun ulang ikatannya menjadi molekul produk.
// Semua digambar dengan Canvas (tanpa aset), ringan untuk 60 fps.
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../utils/chem/chem_lab_engine.dart';
import '../../../utils/chem/molecule_geometry.dart';
import '../../../utils/math/subject_data.dart';

double _hash(int i, int k) {
  final double v = math.sin(i * 12.9898 + k * 78.233) * 43758.5453;
  return v - v.floorToDouble();
}

double _smooth(double a, double b, double x) {
  final double t = ((x - a) / (b - a)).clamp(0.0, 1.0).toDouble();
  return t * t * (3 - 2 * t);
}

double _bell(double x, double c, double s) => math.exp(-((x - c) / s) * ((x - c) / s));

Color _withMinAlpha(Color c, double a) => c.opacity >= a ? c : c.withOpacity(a);

Color _lighten(Color c, double k) => Color.lerp(c, Colors.white, k)!;
Color _darken(Color c, double k) => Color.lerp(c, Colors.black, k)!;

// ============================================================================
// MEJA LAB
// ============================================================================
class ChemBenchPainter extends CustomPainter {
  final LabSpecies? specA;
  final LabSpecies? specB;
  final Set<LabCondition> cond;
  final LabResult? result;
  final double t; // progres reaksi 0..1 (0 bila belum dijalankan)
  final double time; // detik, untuk animasi ambien
  final double temperature; // °C, diatur pengguna
  final bool dropHover; // sedang menyeret zat di atas labu

  ChemBenchPainter({required LabSpecies? a, required LabSpecies? b, required this.cond, required this.result, required this.t, required this.time, this.temperature = 25, this.dropHover = false}) : specA = a, specB = b;

  // a = isi labu, b = zat yang ditambahkan (dinormalisasi di paint: gas & padatan dimasukkan ke cairan)
  LabSpecies? a;
  LabSpecies? b;

  // geometri (dihitung di paint)
  late double _w, _h, _benchY, _cx, _fh, _fw, _baseY, _topY, _neckW, _neckH;
  late Path _flask;
  LabPhase? _liquidPhase;

  bool get _running => result != null;
  double get _pour => _running ? _smooth(0.0, 0.34, t) : 0.0;
  double get _flow => _smooth(0.42, 0.82, _pour);
  double get _react => _running ? _smooth(0.36, 0.9, t) : 0.0;

  bool get _burner => temperature >= 40 || cond.contains(LabCondition.panas);
  bool get _iceBath => temperature <= 5;
  bool get _electric => cond.contains(LabCondition.listrik);
  bool get _light => cond.contains(LabCondition.cahaya);
  bool get _spark => cond.contains(LabCondition.percikan);
  bool get _catalystPowder => cond.contains(LabCondition.katalis) && specA?.id != 'MnO2' && specB?.id != 'MnO2';
  bool get _frozen => _liquidPhase?.frozen ?? false;
  bool get _boiling => _liquidPhase?.boiling ?? false;
  double get _speed => (1 + (temperature - 25) / 140).clamp(0.45, 2.6).toDouble();

  @override
  void paint(Canvas canvas, Size size) {
    try {
      _paintAll(canvas, size);
    } catch (e, st) {
      debugPrint('ChemBenchPainter: $e\n$st');
      canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0F172A));
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: 'Gagal menggambar labu: $e',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width - 40);
      tp.paint(canvas, Offset(20, size.height / 2 - tp.height / 2));
    }
  }

  void _paintAll(Canvas canvas, Size size) {
    // peran wadah: cairan selalu di labu; gas dialirkan, padatan dijatuhkan ke dalamnya
    a = specA;
    b = specB;
    if (a != null && b != null) {
      final bool swap = (a!.state == 'g' && b!.state != 'g') || (a!.state == 's' && b!.isSolution);
      if (swap) {
        final LabSpecies? x = a;
        a = b;
        b = x;
      }
    }
    _liquidPhase = null;
    for (final LabSpecies? s in [a, b]) {
      if (s != null && s.isSolution) {
        _liquidPhase = LabPhysics.of(s, temperature);
        break;
      }
    }

    _w = size.width;
    _h = size.height;
    _benchY = _h * 0.83;
    // ukuran labu dibatasi agar labu, gelas penuang, dan spanduk atas selalu muat di layar
    _fh = math.max(40.0, math.min((_benchY - 60) / 1.62, _w * 0.30));
    _fw = _fh * 0.86;
    _cx = _w * 0.5;
    _baseY = _burner ? _benchY - _fh * 0.34 : _benchY - 2;
    _topY = _baseY - _fh;
    _neckW = _fw * 0.30;
    _neckH = _fh * 0.30;
    _flask = _flaskPath();

    _paintRoom(canvas);
    if (_light) _paintLamp(canvas);
    _paintSensor(canvas);
    if (_electric) _paintBattery(canvas);
    if (_burner) _paintBurner(canvas);
    if (_iceBath) _paintIceBath(canvas, front: false);
    if (b != null && b!.state == 'g') _paintGasCylinder(canvas);
    canvas.drawPath(_flask, Paint()..color = Colors.white.withOpacity(0.05));
    canvas.save();
    canvas.clipPath(_flask);
    _paintContents(canvas);
    canvas.restore();
    _paintFlaskGlass(canvas);
    if (_iceBath) _paintIceBath(canvas, front: true);
    _paintProbe(canvas);
    if (_electric) _paintElectrodes(canvas);
    _paintCloud(canvas);
    _paintFlame(canvas);
    if (_spark) _paintSpark(canvas);
    if (b != null && b!.state != 'g') _paintSecondContainer(canvas);
    if (dropHover) _paintDropHint(canvas);
    _paintFlash(canvas);
  }

  // --------------------------------------------------------------------------
  void _paintRoom(Canvas c) {
    final Rect wall = Rect.fromLTWH(0, 0, _w, _benchY);
    c.drawRect(wall, Paint()..shader = ui.Gradient.linear(wall.topCenter, wall.bottomCenter, const [Color(0xFF1C2433), Color(0xFF151B27)]));
    final Paint seam = Paint()
      ..color = Colors.white.withOpacity(0.025)
      ..strokeWidth = 1;
    final double g = math.max(90.0, _w / 7);
    for (double x = g; x < _w; x += g) {
      c.drawLine(Offset(x, 0), Offset(x, _benchY), seam);
    }
    final Offset spot = Offset(_cx, -_h * 0.1);
    c.drawCircle(spot, _w * 0.8, Paint()..shader = ui.Gradient.radial(spot, _w * 0.8, const [Color(0x1FFFFFFF), Color(0x00FFFFFF)]));
    c.drawRect(Rect.fromLTWH(0, _benchY - 10, _w, 10), Paint()..shader = ui.Gradient.linear(Offset(0, _benchY - 10), Offset(0, _benchY), const [Color(0x00000000), Color(0x33000000)]));
    final Rect bench = Rect.fromLTWH(0, _benchY, _w, _h - _benchY);
    c.drawRect(bench, Paint()..shader = ui.Gradient.linear(bench.topCenter, bench.bottomCenter, const [Color(0xFF3A4152), Color(0xFF232836)]));
    c.drawRect(Rect.fromLTWH(0, _benchY, _w, 2), Paint()..color = Colors.white.withOpacity(0.18));
    c.drawRect(Rect.fromLTWH(0, _benchY + 2, _w, 1), Paint()..color = Colors.black.withOpacity(0.25));
    // bayangan labu + pantulan warna cairan di meja
    c.drawOval(Rect.fromCenter(center: Offset(_cx, _benchY + 6), width: _fw * 1.25, height: 14), Paint()..shader = ui.Gradient.radial(Offset(_cx, _benchY + 6), _fw * 0.62, const [Color(0x66000000), Color(0x00000000)]));
    if (_levelFrac > 0.001 && !_burner) {
      final Color lc = _liquidColor;
      c.drawOval(Rect.fromCenter(center: Offset(_cx, _benchY + 5), width: _fw * 0.8, height: 8), Paint()
        ..color = lc.withOpacity((lc.opacity * 0.45).clamp(0.0, 0.4))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    }
  }

  Path _flaskPath() {
    final double cx = _cx, fw = _fw, fh = _fh, by = _baseY, ty = _topY;
    return Path()
      ..moveTo(cx - _neckW / 2, ty)
      ..lineTo(cx - _neckW / 2, ty + _neckH)
      ..lineTo(cx - fw / 2 + fw * 0.05, by - fh * 0.08)
      ..quadraticBezierTo(cx - fw / 2, by, cx - fw / 2 + fw * 0.13, by)
      ..lineTo(cx + fw / 2 - fw * 0.13, by)
      ..quadraticBezierTo(cx + fw / 2, by, cx + fw / 2 - fw * 0.05, by - fh * 0.08)
      ..lineTo(cx + _neckW / 2, ty + _neckH)
      ..lineTo(cx + _neckW / 2, ty)
      ..close();
  }

  double _halfWidthAt(double y) {
    final double neckBottom = _topY + _neckH;
    if (y <= neckBottom) return _neckW / 2;
    final double f = ((y - neckBottom) / (_baseY - _fh * 0.08 - neckBottom)).clamp(0.0, 1.0).toDouble();
    return _neckW / 2 + (_fw / 2 - _fw * 0.05 - _neckW / 2) * f;
  }

  void _paintFlaskGlass(Canvas c) {
    final Rect fb = _flask.getBounds();
    // tepi kaca sedikit gelap (ketebalan kaca terlihat dari samping)
    c.save();
    c.clipPath(_flask);
    c.drawRect(fb, Paint()..shader = ui.Gradient.linear(fb.centerLeft, fb.centerRight, [Colors.white.withOpacity(0.10), Colors.white.withOpacity(0.0), Colors.white.withOpacity(0.0), Colors.white.withOpacity(0.08)], const [0, 0.18, 0.82, 1]));
    c.drawRect(Rect.fromLTRB(fb.left, _baseY - math.max(3.0, _fh * 0.025), fb.right, _baseY), Paint()..color = Colors.white.withOpacity(0.10));
    c.restore();
    final double sw = math.max(1.6, _fw * 0.012);
    c.drawPath(
      _flask,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw + 2
        ..color = Colors.black.withOpacity(0.18),
    );
    c.drawPath(
      _flask,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw
        ..strokeJoin = StrokeJoin.round
        ..shader = ui.Gradient.linear(Offset(0, _topY), Offset(0, _baseY), [const Color(0xFFF1F5F9).withOpacity(0.75), const Color(0xFFCBD5E1).withOpacity(0.55)]),
    );
    final Rect lip = Rect.fromCenter(center: Offset(_cx, _topY), width: _neckW * 1.22, height: _fh * 0.035);
    c.drawRRect(RRect.fromRectAndRadius(lip, Radius.circular(lip.height / 2)), Paint()..color = const Color(0xFFE2E8F0).withOpacity(0.32));
    c.drawRRect(
      RRect.fromRectAndRadius(lip, Radius.circular(lip.height / 2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withOpacity(0.65),
    );
    // kilap kiri (panjang) dan kanan (pendek)
    final Path hl = Path()
      ..moveTo(_cx - _neckW * 0.32, _topY + _fh * 0.05)
      ..lineTo(_cx - _neckW * 0.32, _topY + _neckH * 0.95)
      ..lineTo(_cx - _fw * 0.36, _baseY - _fh * 0.16);
    c.drawPath(
      hl,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = math.max(2.0, _fw * 0.03)
        ..color = Colors.white.withOpacity(0.24),
    );
    final double yA = _topY + _neckH + _fh * 0.12, yB = _baseY - _fh * 0.3;
    c.drawLine(Offset(_cx + _halfWidthAt(yA) - _fw * 0.05, yA), Offset(_cx + _halfWidthAt(yB) - _fw * 0.05, yB), Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.2, _fw * 0.014)
      ..color = Colors.white.withOpacity(0.14));
    final Paint tick = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..strokeWidth = 1;
    for (int i = 1; i <= 4; i++) {
      final double y = _baseY - _fh * (0.1 + i * 0.1);
      final double hw = _halfWidthAt(y);
      c.drawLine(Offset(_cx + hw - _fw * 0.12, y), Offset(_cx + hw - _fw * 0.04, y), tick);
    }
  }

  // --------------------------------------------------------------------------
  // isi labu
  double get _levelFrac {
    double l = 0;
    if (a != null && a!.isSolution) l += 0.27;
    if (b != null && b!.isSolution) l += 0.21 * _flow;
    if (a != null && b == null && !a!.isSolution && result?.reactantFormulas.contains('H2O') == true) l = 0.27;
    return l;
  }

  Color get _liquidColor {
    final Color colA = a != null && a!.isSolution ? Color(a!.color) : (b != null && b!.isSolution ? Color(b!.color) : const Color(0x26BAE6FD));
    final Color before = result != null ? Color(result!.solutionBefore) : colA;
    final Color mixed = (b != null && b!.isSolution) ? Color.lerp(colA, before, _flow)! : before;
    final Color after = result != null ? Color(result!.solutionAfter) : mixed;
    Color out = _withMinAlpha(Color.lerp(mixed, after, _react)!, 0.32);
    if (_frozen) out = Color.lerp(out, const Color(0xFFE0F2FE), 0.6)!.withOpacity(0.92);
    return out;
  }

  void _paintContents(Canvas c) {
    final double level = _levelFrac;
    final double surfaceY = _baseY - _fh * level;
    // gas berwarna (mis. Cl2)
    for (final LabSpecies? s in [a, b]) {
      if (s != null && s.state == 'g' && (s.color >> 24) > 0x10) {
        final double fade = result != null && result!.reacts ? (1 - _react) : 1.0;
        final double appear = identical(s, b) ? _flow : 1.0;
        c.drawRect(Rect.fromLTRB(0, _topY, _w, surfaceY), Paint()..color = Color(s.color).withOpacity((0.35 * fade * appear).clamp(0.0, 1.0)));
      }
    }
    if (level > 0.001) {
      final Color lc = _liquidColor;
      final Path liquid = Path()..moveTo(0, surfaceY);
      double amp = _fh * 0.006 * (1 + 2 * _bell(_flow, 0.5, 0.3) + 1.5 * _react * (result?.gas != null ? 1 : 0));
      if (_boiling) amp *= 2.4;
      if (_frozen) amp = 0;
      for (double x = 0; x <= _w; x += 6) {
        liquid.lineTo(x, surfaceY + math.sin(x * 0.05 + time * 3.2 * _speed) * amp);
      }
      liquid
        ..lineTo(_w, _baseY + 4)
        ..lineTo(0, _baseY + 4)
        ..close();
      c.drawPath(liquid, Paint()..shader = ui.Gradient.linear(Offset(0, surfaceY - 1), Offset(0, _baseY + 1), [_lighten(lc, 0.18), lc, _darken(lc, 0.15)], const [0, 0.35, 1]));
      c.drawLine(
        Offset(_cx - _halfWidthAt(surfaceY), surfaceY),
        Offset(_cx + _halfWidthAt(surfaceY), surfaceY),
        Paint()
          ..color = Colors.white.withOpacity(_frozen ? 0.7 : 0.35)
          ..strokeWidth = 1.4,
      );
      if (!_frozen) {
        // meniskus: cairan sedikit naik di dinding kaca
        final double hw = _halfWidthAt(surfaceY);
        final double mr = math.max(3.0, _fw * 0.035);
        final Paint men = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withOpacity(0.45);
        c.drawArc(Rect.fromCircle(center: Offset(_cx - hw + mr, surfaceY - mr), radius: mr), math.pi * 0.5, math.pi * 0.5, false, men);
        c.drawArc(Rect.fromCircle(center: Offset(_cx + hw - mr, surfaceY - mr), radius: mr), 0, math.pi * 0.5, false, men);
        // pita cahaya di dalam cairan
        c.drawRect(Rect.fromLTRB(_cx - hw, surfaceY + 2, _cx + hw, surfaceY + math.max(4.0, _fh * 0.03)), Paint()..color = Colors.white.withOpacity(0.08));
      }
      if (_frozen) _paintIceCracks(c, surfaceY);
      if (result != null && result!.precipitate != null && !_isMetalDeposit) {
        final double turb = (_react * (1 - _smooth(0.55, 1.0, t)) * 0.55 + _react * 0.08).clamp(0.0, 1.0);
        c.drawRect(Rect.fromLTRB(0, surfaceY, _w, _baseY), Paint()..color = Color(result!.precipitateColor).withOpacity(turb));
      }
    } else if (result != null && result!.reacts && result!.products.any((p) => p.formula == 'H2O') && result!.lightFlash) {
      final Paint drop = Paint()..color = const Color(0xFFBAE6FD).withOpacity(0.55 * _react);
      for (int i = 0; i < 70; i++) {
        final double y = _topY + _neckH + (_baseY - _topY - _neckH) * _hash(i, 4);
        final double hw = _halfWidthAt(y);
        final double side = _hash(i, 5) < 0.5 ? -1 : 1;
        c.drawCircle(Offset(_cx + side * (hw - 3 - _hash(i, 6) * 6), y), 1.2 + _hash(i, 7) * 2.2, drop);
      }
      c.drawRect(Rect.fromLTRB(0, _baseY - _fh * 0.035 * _react, _w, _baseY), Paint()..color = const Color(0xFFBAE6FD).withOpacity(0.3 * _react));
    }
    _paintSolids(c, surfaceY, level);
    _paintPrecipitate(c, surfaceY, level);
    _paintBubbles(c, surfaceY, level);
  }

  void _paintIceCracks(Canvas c, double surfaceY) {
    final Paint crack = Paint()
      ..color = Colors.white.withOpacity(0.55)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    for (int i = 0; i < 9; i++) {
      final double x0 = _cx + (_hash(i, 61) - 0.5) * _fw * 0.7;
      final double y0 = surfaceY + (_baseY - surfaceY) * _hash(i, 62);
      final Path p = Path()..moveTo(x0, y0);
      double x = x0, y = y0;
      for (int k = 0; k < 4; k++) {
        x += (_hash(i * 7 + k, 63) - 0.5) * _fw * 0.12;
        y += (_hash(i * 7 + k, 64) - 0.3) * _fh * 0.05;
        p.lineTo(x, y);
      }
      c.drawPath(p, crack);
    }
    c.drawRect(Rect.fromLTRB(_cx - _fw * 0.3, surfaceY + 2, _cx - _fw * 0.22, _baseY - 4), Paint()..color = Colors.white.withOpacity(0.18));
  }

  bool get _isMetalDeposit => result?.precipitate == 'Cu' || result?.precipitate == 'Ag';

  LabSpecies? get _solid {
    if (a != null && a!.state == 's') return a;
    if (b != null && b!.state == 's') return b;
    return null;
  }

  void _paintSolids(Canvas c, double surfaceY, double level) {
    final LabSpecies? s = _solid;
    final bool catalyst = _catalystPowder;
    if (s == null && !catalyst) return;
    final bool fromB = s != null && identical(s, b);
    final LabPhase? ph = s == null ? null : LabPhysics.of(s, temperature);
    final int n = s != null && s.kind == 'metal' ? 14 : 46;
    double amount = fromB ? _flow : 1.0;
    if (result != null && result!.reacts && result!.consumesSolid && !_isMetalDeposit) {
      amount *= 1 - 0.82 * _react;
    }
    Color col = Color(ph?.color ?? s?.color ?? 0xFF1C1917);
    if (result != null && result!.reacts) {
      if (_isMetalDeposit) col = Color.lerp(col, Color(result!.precipitateColor), 0.85 * _react)!;
      final Iterable<LabProduct> solidProds = result!.products.where((p) => p.isPrecipitate && p.formula != 'Cu' && p.formula != 'Ag');
      if (b == null && solidProds.isNotEmpty) {
        col = Color.lerp(col, Color(solidProds.first.color), _react)!;
        amount = math.max(amount, 0.55);
      }
    }
    final double glow = ph?.glow ?? 0;
    if (glow > 0) col = Color.lerp(col, Color(LabPhysics.glowColor(temperature)), (glow * 0.9).clamp(0.0, 1.0))!;
    final double bottom = _baseY - 2;
    final double span = _fw * 0.62;
    if (s != null && (ph?.melted ?? false)) {
      // logam/zat meleleh → genangan cair di dasar labu
      final double hgt = _fh * 0.05 * math.sqrt(amount.clamp(0.0, 1.0));
      final Rect puddle = Rect.fromCenter(center: Offset(_cx, bottom - hgt / 2), width: span * 0.9, height: math.max(2.0, hgt));
      c.drawOval(puddle, Paint()..shader = ui.Gradient.linear(puddle.topCenter, puddle.bottomCenter, [_lighten(col, 0.35), col]));
    } else if (s != null) {
      final Paint p = Paint();
      for (int i = 0; i < n; i++) {
        final double appear = fromB ? _smooth(_hash(i, 9) * 0.6, _hash(i, 9) * 0.6 + 0.4, _flow) : 1.0;
        if (appear <= 0) continue;
        final double fx = (_hash(i, 1) - 0.5) * span * (s.kind == 'metal' ? 0.8 : 0.9);
        final double size = (s.kind == 'metal' ? _fw * 0.05 : _fw * 0.022) * (0.6 + _hash(i, 2) * 0.7) * math.sqrt(amount.clamp(0.0, 1.0));
        if (size < 0.6) continue;
        final double startY = _topY + _neckH * 0.4;
        final double restY = bottom - size - (_hash(i, 3) * _fh * (s.kind == 'metal' ? 0.03 : 0.06));
        final double y = ui.lerpDouble(startY, restY, appear)!;
        final double x = _cx + ui.lerpDouble((_hash(i, 1) - 0.5) * _neckW * 0.6, fx, appear)!;
        p.color = Color.lerp(col, _darken(col, 0.35), _hash(i, 8) * 0.6 * (1 - glow))!;
        if (s.kind == 'metal') {
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: size * 2.2, height: size * 1.1), Radius.circular(size * 0.35)), p);
          c.drawLine(
            Offset(x - size * 0.8, y - size * 0.35),
            Offset(x + size * 0.6, y - size * 0.35),
            Paint()
              ..color = Colors.white.withOpacity(0.35)
              ..strokeWidth = 1,
          );
        } else {
          c.drawCircle(Offset(x, y), size, p);
        }
      }
    }
    if (glow > 0.02) {
      final Offset o = Offset(_cx, bottom - _fh * 0.04);
      final double r = _fw * 0.5;
      c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o, r, [Color(LabPhysics.glowColor(temperature)).withOpacity(0.45 * glow), Color(LabPhysics.glowColor(temperature)).withOpacity(0)]));
    }
    if (catalyst) {
      final Paint cp = Paint()..color = const Color(0xFF1C1917);
      for (int i = 0; i < 30; i++) {
        c.drawCircle(Offset(_cx + (_hash(i, 21) - 0.5) * span * 0.6, bottom - 2 - _hash(i, 22) * 5), 1.5 + _hash(i, 23) * 2, cp);
      }
    }
  }

  void _paintPrecipitate(Canvas c, double surfaceY, double level) {
    if (result == null || result!.precipitate == null || _isMetalDeposit || level <= 0) return;
    final Color pc = Color(result!.precipitateColor);
    final Paint p = Paint();
    final double bottom = _baseY - 2;
    final double r = _react;
    for (int i = 0; i < 160; i++) {
      final double born = 0.05 + _hash(i, 11) * 0.35;
      if (r < born) continue;
      final double f = _smooth(born, born + 0.35 + _hash(i, 12) * 0.35, r) * _smooth(0.36, 1.0, t);
      final double y0 = surfaceY + (bottom - surfaceY) * _hash(i, 13);
      final double y = ui.lerpDouble(y0, bottom - _fh * 0.045 * r * _hash(i, 14), f)!;
      final double hw = _halfWidthAt(y) - 4;
      final double x = _cx + (_hash(i, 15) * 2 - 1) * hw + math.sin(time * 1.5 + i) * 2 * (1 - f);
      c.drawCircle(Offset(x, y), 1.1 + _hash(i, 16) * 1.6, p..color = pc.withOpacity(0.55 + 0.45 * _hash(i, 17)));
    }
    final double layer = _fh * 0.055 * _smooth(0.3, 1.0, r);
    if (layer > 0.5) {
      final Path lp = Path()..moveTo(0, bottom - layer);
      for (double x = 0; x <= _w; x += 5) {
        lp.lineTo(x, bottom - layer + math.sin(x * 0.21) * layer * 0.18 + math.sin(x * 0.07) * layer * 0.2);
      }
      lp
        ..lineTo(_w, _baseY + 4)
        ..lineTo(0, _baseY + 4)
        ..close();
      c.drawPath(lp, Paint()..shader = ui.Gradient.linear(Offset(0, bottom - layer - 1), Offset(0, bottom + 1), [_lighten(pc, 0.12), _darken(pc, 0.12)]));
    }
  }

  void _paintBubbles(Canvas c, double surfaceY, double level) {
    if (level <= 0.001 || _frozen) return;
    final double bottom = _baseY - 4;
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = Colors.white.withOpacity(0.7);
    final Paint fill = Paint()..color = Colors.white.withOpacity(0.18);

    void field({required int count, required double intensity, required double Function(int i) originX, required double originY, double speed = 0.55, double sizeK = 1}) {
      if (intensity <= 0.01) return;
      for (int i = 0; i < count; i++) {
        if (_hash(i, 31) > intensity) continue;
        final double ph = (time * speed * _speed * (0.7 + _hash(i, 32) * 0.8) + _hash(i, 33)) % 1.0;
        final double y = ui.lerpDouble(originY, surfaceY + 2, ph)!;
        final double hw = _halfWidthAt(y) - 3;
        double x = originX(i) + math.sin(time * 4 + i * 1.7) * 2.2 * ph;
        x = x.clamp(_cx - hw, _cx + hw).toDouble();
        final double r = (1.4 + _hash(i, 34) * 3.2) * sizeK * (0.7 + ph * 0.5);
        c.drawCircle(Offset(x, y), r, fill);
        c.drawCircle(Offset(x, y), r, ring);
        if (r > 2.2) c.drawCircle(Offset(x - r * 0.35, y - r * 0.35), r * 0.22, Paint()..color = Colors.white.withOpacity(0.8));
      }
    }

    if (result != null && result!.reacts && result!.gas != null) {
      final LabSpecies? s = _solid;
      final double inten = (_react * (1 - 0.45 * _smooth(0.9, 1.0, t)) * (0.6 + 0.4 * _speed)).clamp(0.0, 1.0);
      if (_electric) {
        for (final double side in const [-1.0, 1.0]) {
          field(count: 50, intensity: inten, originX: (i) => _cx + side * _neckW * 0.25 + (_hash(i, 35) - 0.5) * 6, originY: bottom - _fh * 0.1, speed: 0.8, sizeK: side < 0 ? 0.8 : 0.6);
        }
      } else {
        field(count: 90, intensity: inten, originX: (i) => _cx + (_hash(i, 36) - 0.5) * (s != null ? _fw * 0.5 : _fw * 0.7), originY: bottom, speed: result!.heat > 0 ? 0.8 : 0.55);
      }
    }
    if (b != null && b!.state == 'g' && _flow > 0.02) {
      final double inten = (result == null || !result!.reacts) ? 0.9 : 0.9 * (1 - _react * 0.5);
      field(count: 40, intensity: inten * _smooth(0.0, 0.3, _flow), originX: (i) => _cx + _neckW * 0.18 + (_hash(i, 37) - 0.5) * 8, originY: bottom - _fh * 0.06, speed: 0.9, sizeK: 1.1);
    }
    // mendidih: gelembung uap besar dari dasar (bergantung suhu, bukan hanya reaksi)
    if (_boiling) {
      field(count: 60, intensity: 0.85, originX: (i) => _cx + (_hash(i, 38) - 0.5) * _fw * 0.65, originY: bottom, speed: 0.75, sizeK: 1.6);
    } else if (temperature >= 70) {
      field(count: 24, intensity: _smooth(70, 100, temperature) * 0.6, originX: (i) => _cx + (_hash(i, 39) - 0.5) * _fw * 0.6, originY: bottom, speed: 0.4, sizeK: 0.6);
    }
  }

  // --------------------------------------------------------------------------
  void _paintCloud(Canvas c) {
    Color? gc;
    double inten = 0;
    if (result != null && result!.reacts) {
      if (result!.gas == 'NO' || result!.gas == 'NO2') gc = const Color(0xFFA0522D);
      if ((result!.gasColor >> 24) > 0x10) gc = Color(result!.gasColor);
      final bool steam = result!.heat > 0 && (result!.gas != null || _levelFrac > 0) || result!.products.any((p) => p.formula == 'H2O' && p.state == 'g');
      if (gc != null) {
        inten = _react * 0.55;
      } else if (steam) {
        inten = _react * 0.22;
      }
    }
    // uap karena mendidih
    if (_boiling && _levelFrac > 0) {
      gc ??= Colors.white;
      inten = math.max(inten, 0.32);
    }
    if (inten <= 0.01) return;
    final Color col = gc ?? Colors.white;
    for (int i = 0; i < 12; i++) {
      final double ph = (time * 0.18 * _speed + _hash(i, 41)) % 1.0;
      final Offset o = Offset(_cx + (_hash(i, 42) - 0.5) * _neckW * 1.6 + math.sin(time + i) * 6 * ph, _topY - _fh * 0.05 - ph * _fh * 0.55);
      final double r = _neckW * (0.35 + ph * 0.9);
      c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o, r, [col.withOpacity((inten * (1 - ph)).clamp(0.0, 1.0)), col.withOpacity(0)]));
    }
  }

  void _paintFlame(Canvas c) {
    if (result == null || !result!.reacts || result!.flameColor == null) return;
    final double inten = _smooth(0.38, 0.5, t) * (1 - 0.55 * _smooth(0.82, 1.0, t));
    if (inten <= 0.01) return;
    final Color fc = Color(result!.flameColor!);
    final bool onSurface = _levelFrac > 0 && result!.reactants.any((r) => r.kind == 'metal');
    final double baseYf = onSurface ? _baseY - _fh * _levelFrac - 2 : _topY - 2;
    final double fx = onSurface ? _cx + math.sin(time * 1.3) * _halfWidthAt(baseYf) * 0.6 : _cx;
    final double fh = _fh * (onSurface ? 0.22 : 0.42) * inten * (0.9 + 0.1 * math.sin(time * 17));
    final double fw = (onSurface ? _fw * 0.12 : _neckW * 0.85) * (0.9 + 0.1 * math.sin(time * 13 + 1));
    for (int layer = 0; layer < 3; layer++) {
      final double k = 1 - layer * 0.3;
      final Path flame = Path()
        ..moveTo(fx - fw / 2 * k, baseYf)
        ..quadraticBezierTo(fx - fw * 0.6 * k, baseYf - fh * 0.45 * k, fx + math.sin(time * 9 + layer) * fw * 0.12, baseYf - fh * k)
        ..quadraticBezierTo(fx + fw * 0.6 * k, baseYf - fh * 0.45 * k, fx + fw / 2 * k, baseYf)
        ..close();
      final Color col = layer == 0 ? fc.withOpacity(0.55) : (layer == 1 ? _lighten(fc, 0.35).withOpacity(0.75) : Colors.white.withOpacity(0.85));
      c.drawPath(flame, Paint()..color = col);
    }
    final Offset glow = Offset(fx, baseYf - fh * 0.4);
    final double gr = math.max(1.0, fh * 1.4);
    c.drawCircle(glow, gr, Paint()..shader = ui.Gradient.radial(glow, gr, [fc.withOpacity(0.35 * inten), fc.withOpacity(0)]));
  }

  void _paintFlash(Canvas c) {
    if (result == null || !result!.reacts || !result!.lightFlash) return;
    final double k = _bell(t, 0.45, 0.045);
    if (k < 0.01) return;
    // kilatan lokal di sekitar labu (tidak menutupi seluruh layar)
    final Offset o = Offset(_cx, _baseY - _fh * 0.5);
    final double r = _fh * 1.1;
    c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o, r, [Colors.white.withOpacity(0.75 * k), const Color(0xFFFFF7D6).withOpacity(0.35 * k), Colors.white.withOpacity(0)], const [0, 0.4, 1]));
  }

  void _paintDropHint(Canvas c) {
    final Rect r = Rect.fromLTRB(_cx - _fw * 0.75, _topY - _fh * 0.25, _cx + _fw * 0.75, _baseY + 10);
    final double pulse = 0.6 + 0.4 * math.sin(time * 6);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(18)), Paint()..color = const Color(0xFF10B981).withOpacity(0.10 * pulse));
    c.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(18)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = const Color(0xFF34D399).withOpacity(0.5 + 0.4 * pulse),
    );
  }

  // --------------------------------------------------------------------------
  // peralatan
  void _paintBurner(Canvas c) {
    final double bx = _cx, gauzeY = _baseY + 2;
    final Paint leg = Paint()
      ..color = const Color(0xFF475569)
      ..strokeWidth = math.max(2.5, _fw * 0.025)
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(bx - _fw * 0.5, gauzeY), Offset(bx - _fw * 0.62, _benchY), leg);
    c.drawLine(Offset(bx + _fw * 0.5, gauzeY), Offset(bx + _fw * 0.62, _benchY), leg);
    final double hot = _smooth(40, 900, temperature);
    c.drawRect(Rect.fromLTRB(bx - _fw * 0.56, gauzeY, bx + _fw * 0.56, gauzeY + 4), Paint()..color = const Color(0xFF94A3B8));
    c.drawRect(Rect.fromLTRB(bx - _fw * 0.2, gauzeY, bx + _fw * 0.2, gauzeY + 4), Paint()..color = Color.lerp(const Color(0xFFE5E7EB), const Color(0xFFF97316), hot)!.withOpacity(0.85));
    final double tubeTop = gauzeY + (_benchY - gauzeY) * 0.42;
    final double tw = _fw * 0.09;
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(bx - tw / 2, tubeTop, bx + tw / 2, _benchY - 6), const Radius.circular(2)),
      Paint()..shader = ui.Gradient.linear(Offset(bx - tw / 2, 0), Offset(bx + tw / 2, 0), const [Color(0xFF94A3B8), Color(0xFFE2E8F0), Color(0xFF64748B)], const [0.0, 0.5, 1.0]),
    );
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(bx, _benchY - 4), width: _fw * 0.34, height: 9), const Radius.circular(4)), Paint()..color = const Color(0xFF64748B));
    // nyala biru: makin besar sesuai suhu yang diatur
    final double fl = (gauzeY - tubeTop).abs() * (0.5 + 0.5 * hot) * (0.92 + 0.08 * math.sin(time * 21));
    final Path outer = Path()
      ..moveTo(bx - tw * 0.55, tubeTop)
      ..quadraticBezierTo(bx - tw * 0.8, tubeTop - fl * 0.5, bx, tubeTop - fl)
      ..quadraticBezierTo(bx + tw * 0.8, tubeTop - fl * 0.5, bx + tw * 0.55, tubeTop)
      ..close();
    c.drawPath(outer, Paint()
      ..color = const Color(0xFF60A5FA).withOpacity(0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawPath(outer, Paint()..color = const Color(0xFF60A5FA).withOpacity(0.55));
    final Path inner = Path()
      ..moveTo(bx - tw * 0.3, tubeTop)
      ..quadraticBezierTo(bx - tw * 0.35, tubeTop - fl * 0.3, bx, tubeTop - fl * 0.55)
      ..quadraticBezierTo(bx + tw * 0.35, tubeTop - fl * 0.3, bx + tw * 0.3, tubeTop)
      ..close();
    c.drawPath(inner, Paint()..color = const Color(0xFF93C5FD).withOpacity(0.9));
  }

  void _paintIceBath(Canvas c, {required bool front}) {
    final double top = _baseY - _fh * 0.24;
    final Rect tray = Rect.fromLTRB(_cx - _fw * 0.78, top, _cx + _fw * 0.78, _benchY);
    final double cold = _smooth(5, -30, temperature);
    if (!front) {
      c.drawRRect(RRect.fromRectAndRadius(tray, const Radius.circular(10)), Paint()..color = const Color(0xFF7DD3FC).withOpacity(0.18 + 0.1 * cold));
      return;
    }
    c.drawRRect(RRect.fromRectAndRadius(tray, const Radius.circular(10)), Paint()..color = const Color(0xFFBAE6FD).withOpacity(0.16));
    c.drawRRect(
      RRect.fromRectAndRadius(tray, const Radius.circular(10)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withOpacity(0.5),
    );
    final Paint ice = Paint()..color = Colors.white.withOpacity(0.55);
    final Paint edge = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFE0F2FE).withOpacity(0.9);
    for (int i = 0; i < 12; i++) {
      final double x = tray.left + 8 + (tray.width - 16) * _hash(i, 71);
      if ((x - _cx).abs() < _fw * 0.42) continue;
      final double y = tray.top + 6 + (tray.height - 14) * _hash(i, 72);
      final double s = _fw * (0.07 + 0.05 * _hash(i, 73));
      final RRect cube = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: s, height: s), Radius.circular(s * 0.2));
      c.drawRRect(cube, ice);
      c.drawRRect(cube, edge);
    }
  }

  void _paintLamp(Canvas c) {
    final Offset head = Offset(math.max(_fw * 0.3, _cx - _fw * 1.15), _topY - _fh * 0.05);
    final double pulse = 0.75 + 0.25 * math.sin(time * 3);
    final Paint ray = Paint()..shader = ui.Gradient.linear(head, Offset(_cx, _baseY - _fh * 0.4), [const Color(0xFFFDE68A).withOpacity(0.55 * pulse), const Color(0x00FDE68A)]);
    final Path beam = Path()
      ..moveTo(head.dx, head.dy)
      ..lineTo(_cx - _fw * 0.1, _topY + _neckH)
      ..lineTo(_cx + _fw * 0.35, _baseY - _fh * 0.05)
      ..close();
    c.drawPath(beam, ray);
    c.drawLine(
      Offset(head.dx, head.dy),
      Offset(head.dx - _fw * 0.2, _benchY),
      Paint()
        ..color = const Color(0xFF475569)
        ..strokeWidth = 4,
    );
    c.save();
    c.translate(head.dx, head.dy);
    c.rotate(0.6);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: _fw * 0.36, height: _fw * 0.2), Radius.circular(_fw * 0.05)), Paint()..color = const Color(0xFF334155));
    c.drawOval(Rect.fromCenter(center: Offset(_fw * 0.17, 0), width: _fw * 0.08, height: _fw * 0.18), Paint()..color = const Color(0xFFFEF3C7));
    c.restore();
  }

  double get _displayTemp {
    double t0 = temperature;
    if (result != null && result!.reacts) t0 += (result!.heat > 0 ? 34 : (result!.heat < 0 ? -9 : 0)) * _react;
    return t0;
  }

  void _paintSensor(Canvas c) {
    final double bw = math.min(_w * 0.2, 150.0), bh = bw * 0.62;
    final Rect box = Rect.fromLTWH(_w * 0.04, _benchY - bh - 4, bw, bh);
    c.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), Paint()..color = const Color(0xFF1F2937));
    c.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(8)),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white.withOpacity(0.15),
    );
    final Rect screen = box.deflate(bw * 0.07);
    c.drawRRect(RRect.fromRectAndRadius(screen, const Radius.circular(4)), Paint()..color = const Color(0xFF052E16));
    String ph = '—';
    if (result != null) {
      final double p0 = result!.phBefore, p1 = result!.phAfter;
      if (!p0.isNaN && !p1.isNaN) ph = ui.lerpDouble(p0, p1, _react)!.toStringAsFixed(1);
    } else {
      final LabSpecies? s = specA != null && !specA!.ph.isNaN ? specA : (specB != null && !specB!.ph.isNaN ? specB : null);
      if (s != null) ph = s.ph.toStringAsFixed(1);
    }
    final double fs = screen.height * 0.3;
    final double tv = _displayTemp;
    final Color tc = tv >= 100 ? const Color(0xFFFCA5A5) : (tv <= 0 ? const Color(0xFF93C5FD) : const Color(0xFF4ADE80));
    _text(c, 'SUHU  ${tv.toStringAsFixed(tv.abs() >= 100 ? 0 : 1)} °C', Offset(screen.left + 6, screen.top + screen.height * 0.12), fs, tc);
    _text(c, 'pH     $ph', Offset(screen.left + 6, screen.top + screen.height * 0.55), fs, const Color(0xFF4ADE80));
    final Path cable = Path()
      ..moveTo(box.right - 6, box.top + 8)
      ..cubicTo(box.right + bw * 0.4, box.top - bh * 1.6, _cx - _neckW * 0.9, _topY - _fh * 0.32, _cx - _neckW * 0.22, _topY - _fh * 0.12);
    c.drawPath(
      cable,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF0F172A),
    );
  }

  void _paintProbe(Canvas c) {
    final double x = _cx - _neckW * 0.22;
    final double y1 = _topY - _fh * 0.12, y2 = _baseY - _fh * 0.12;
    c.drawLine(
      Offset(x, y1),
      Offset(x, y2),
      Paint()
        ..color = const Color(0xFFCBD5E1).withOpacity(0.85)
        ..strokeWidth = math.max(2.0, _fw * 0.018)
        ..strokeCap = StrokeCap.round,
    );
    c.drawCircle(Offset(x, y2), math.max(2.5, _fw * 0.016), Paint()..color = const Color(0xFF94A3B8));
  }

  void _paintBattery(Canvas c) {
    final double bw = math.min(_w * 0.13, 100.0), bh = bw * 0.55;
    final Rect box = Rect.fromLTWH(_w * 0.84 - bw, _benchY - bh - 2, bw, bh);
    c.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(6)), Paint()..color = const Color(0xFF1D4ED8));
    c.drawRect(Rect.fromLTWH(box.left, box.top, bw * 0.3, bh), Paint()..color = const Color(0xFF111827));
    _text(c, '−   +', Offset(box.left + bw * 0.35, box.top + bh * 0.25), bh * 0.42, Colors.white);
    final double lx = _cx - _neckW * 0.05, rx = _cx + _neckW * 0.3;
    final double ty = _topY - _fh * 0.16;
    final Paint wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    c.drawPath(
      Path()
        ..moveTo(box.left + bw * 0.15, box.top)
        ..cubicTo(box.left, box.top - bh * 2.5, lx + 40, ty - 50, lx, ty),
      wire..color = const Color(0xFF111827),
    );
    c.drawPath(
      Path()
        ..moveTo(box.right - bw * 0.15, box.top)
        ..cubicTo(box.right, box.top - bh * 2, rx + 30, ty - 30, rx, ty),
      wire..color = const Color(0xFFDC2626),
    );
  }

  void _paintElectrodes(Canvas c) {
    final double ty = _topY - _fh * 0.16, by = _baseY - _fh * 0.1;
    final Paint rod = Paint()
      ..color = const Color(0xFF1F2937)
      ..strokeWidth = math.max(3.0, _fw * 0.03)
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(_cx - _neckW * 0.05, ty), Offset(_cx - _neckW * 0.05 - _fw * 0.08, by), rod);
    c.drawLine(Offset(_cx + _neckW * 0.3, ty), Offset(_cx + _neckW * 0.3 + _fw * 0.08, by), rod);
    _text(c, '−', Offset(_cx - _neckW * 0.05 - 14, ty - 18), 13, Colors.white70);
    _text(c, '+', Offset(_cx + _neckW * 0.3 + 4, ty - 18), 13, Colors.white70);
  }

  void _paintSpark(Canvas c) {
    final Paint e = Paint()
      ..color = const Color(0xFF94A3B8)
      ..strokeWidth = 3;
    final double y = _topY - _fh * 0.05;
    c.drawLine(Offset(_cx - _neckW * 1.1, y), Offset(_cx - _neckW * 0.25, y), e);
    c.drawLine(Offset(_cx + _neckW * 1.1, y), Offset(_cx + _neckW * 0.25, y), e);
    final bool active = !_running || (t > 0.3 && t < 0.5);
    if (!active) return;
    if (((time * 12).floor() % 3) == 0 && !_running) return;
    final math.Random r = math.Random((time * 30).floor() & 0x7fffffff);
    final Path z = Path()..moveTo(_cx - _neckW * 0.25, y);
    for (int i = 1; i < 6; i++) {
      z.lineTo(_cx - _neckW * 0.25 + _neckW * 0.5 * i / 6, y + (r.nextDouble() - 0.5) * 10);
    }
    z.lineTo(_cx + _neckW * 0.25, y);
    c.drawPath(
      z,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFFBFDBFE),
    );
    c.drawCircle(Offset(_cx, y), 12, Paint()..shader = ui.Gradient.radial(Offset(_cx, y), 12, [const Color(0x99BFDBFE), const Color(0x00BFDBFE)]));
  }

  void _paintGasCylinder(Canvas c) {
    final LabSpecies s = b!;
    final double cw = _fw * 0.3, ch = _fh * 0.95;
    final Rect body = Rect.fromLTWH(_cx + _fw * 0.85, _benchY - ch, cw, ch);
    c.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(cw * 0.45)), Paint()..shader = ui.Gradient.linear(body.centerLeft, body.centerRight, const [Color(0xFF475569), Color(0xFF94A3B8), Color(0xFF334155)], const [0.0, 0.5, 1.0]));
    c.drawRect(Rect.fromLTWH(body.left, body.top + ch * 0.18, cw, ch * 0.16), Paint()..color = _gasBand(s.id));
    c.drawRect(Rect.fromCenter(center: Offset(body.center.dx, body.top - 6), width: cw * 0.35, height: 14), Paint()..color = const Color(0xFF1F2937));
    final Path tube = Path()
      ..moveTo(body.center.dx, body.top - 12)
      ..cubicTo(body.center.dx, _topY - _fh * 0.35, _cx + _neckW * 0.18, _topY - _fh * 0.3, _cx + _neckW * 0.18, _topY);
    c.drawPath(
      tube,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(3.0, _fw * 0.03)
        ..color = const Color(0xFFF59E0B).withOpacity(0.85),
    );
    final double tubeEnd = _levelFrac > 0 ? _baseY - _fh * 0.06 : _topY + _neckH;
    c.drawLine(
      Offset(_cx + _neckW * 0.18, _topY),
      Offset(_cx + _neckW * 0.18, tubeEnd),
      Paint()
        ..color = Colors.white.withOpacity(0.55)
        ..strokeWidth = math.max(2.5, _fw * 0.022),
    );
    _text(c, s.pretty, Offset(body.left + cw * 0.12, body.top + ch * 0.45), cw * 0.32, Colors.white);
  }

  Color _gasBand(String id) {
    const Map<String, int> m = {'H2': 0xFFDC2626, 'O2': 0xFF2563EB, 'N2': 0xFF111827, 'Cl2': 0xFFEAB308, 'CO2': 0xFF6B7280, 'CH4': 0xFFB45309, 'C3H8': 0xFFB45309, 'Ar': 0xFF059669, 'SO2': 0xFF7C3AED};
    return Color(m[id] ?? 0xFF64748B);
  }

  void _paintSecondContainer(Canvas c) {
    final LabSpecies s = b!;
    final double bw = _fw * 0.42, bh = _fh * 0.46;
    final Offset rest = Offset(math.min(_w - bw * 0.7, _cx + _fw * 1.0), _benchY - bh / 2 - 1);
    if (s.isSolution) {
      final double k1 = _smooth(0.0, 0.3, _pour), k2 = _smooth(0.25, 0.45, _pour), k3 = _smooth(0.86, 1.0, _pour);
      // posisi menuang selalu di dalam layar (tidak "menghilang" ke atas)
      final double pourY = math.max(_topY - bh * 0.42, bh * 0.62 + 6);
      final Offset pourPos = Offset(_cx + _neckW * 0.5 + bw * 0.55, pourY);
      final double move = k1 * (1 - k3);
      final Offset pos = Offset.lerp(rest, pourPos, move)!;
      final double ang = -1.45 * k2 * (1 - k3);
      final double fill = 0.62 * (1 - _flow);
      final Color lc = _withMinAlpha(Color(s.color), 0.4);
      if (_flow > 0.01 && _flow < 0.99 && k2 > 0.8) {
        final Offset lip = pos + Offset(-bw * 0.5 * math.cos(ang) + bh * 0.5 * math.sin(ang), -bh * 0.5 * math.cos(ang) - bw * 0.5 * math.sin(ang));
        final double surf = _baseY - _fh * _levelFrac;
        final double thick = math.max(2.0, _fw * 0.03) * (0.5 + 0.5 * math.sin(math.pi * _flow));
        final Path stream = Path()
          ..moveTo(lip.dx, lip.dy)
          ..quadraticBezierTo(lip.dx - 6, (lip.dy + surf) / 2, _cx + math.sin(time * 9) * 1.5, surf);
        c.drawPath(
          stream,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = thick
            ..strokeCap = StrokeCap.round
            ..color = lc,
        );
      }
      c.save();
      c.translate(pos.dx, pos.dy);
      c.rotate(ang);
      final Rect body = Rect.fromCenter(center: Offset.zero, width: bw, height: bh);
      final Path glass = Path()
        ..moveTo(body.left - bw * 0.06, body.top)
        ..lineTo(body.left, body.top + bh * 0.06)
        ..lineTo(body.left, body.bottom - 6)
        ..quadraticBezierTo(body.left, body.bottom, body.left + 6, body.bottom)
        ..lineTo(body.right - 6, body.bottom)
        ..quadraticBezierTo(body.right, body.bottom, body.right, body.bottom - 6)
        ..lineTo(body.right, body.top)
        ..close();
      c.drawPath(glass, Paint()..color = Colors.white.withOpacity(0.07));
      if (fill > 0.01) {
        c.save();
        c.clipPath(glass);
        c.rotate(-ang); // permukaan cairan tetap mendatar
        final double ext = (bw / 2) * math.sin(ang).abs() + (bh / 2) * math.cos(ang).abs();
        final double lv = ext - 2 * ext * fill * 0.92;
        c.drawRect(Rect.fromLTRB(-bw * 2, lv, bw * 2, bh * 2), Paint()..color = lc);
        c.restore();
      }
      c.drawPath(
        glass,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white.withOpacity(0.6),
      );
      c.drawLine(
        Offset(body.left + bw * 0.14, body.top + bh * 0.15),
        Offset(body.left + bw * 0.14, body.bottom - bh * 0.15),
        Paint()
          ..color = Colors.white.withOpacity(0.18)
          ..strokeWidth = 3,
      );
      c.restore();
    } else {
      final double left = 1 - _flow;
      final Rect dish = Rect.fromCenter(center: Offset(rest.dx, _benchY - 6), width: bw * 1.2, height: 12);
      c.drawOval(dish, Paint()..color = Colors.white.withOpacity(0.16));
      c.drawOval(
        dish,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white.withOpacity(0.45),
      );
      if (left > 0.02) {
        final Paint g = Paint();
        for (int i = 0; i < 26; i++) {
          if (_hash(i, 51) > left) continue;
          final double x = rest.dx + (_hash(i, 52) - 0.5) * bw * 0.7;
          final double y = _benchY - 10 - _hash(i, 53) * 8 * (1 - ((x - rest.dx).abs() / (bw * 0.4)).clamp(0.0, 1.0));
          c.drawCircle(Offset(x, y), 2 + _hash(i, 54) * 2.5, g..color = Color.lerp(Color(s.color), _darken(Color(s.color), 0.3), _hash(i, 55))!);
        }
      }
      if (_pour > 0.05 && _pour < 0.95) {
        final double k = _bell(_pour, 0.6, 0.22);
        final Offset tip = Offset.lerp(Offset(rest.dx, _benchY - 20), Offset(_cx + _neckW * 0.1, _topY - 6), k)!;
        c.drawLine(
          tip,
          tip + Offset(bw * 0.9, -bh * 0.35),
          Paint()
            ..color = const Color(0xFFCBD5E1)
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  void _text(Canvas c, String s, Offset o, double size, Color color) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.w600, fontFamily: 'monospace'),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, o);
  }

  @override
  bool shouldRepaint(covariant ChemBenchPainter old) => true;
}

// ============================================================================
// TINGKAT PARTIKEL
// ============================================================================
class _V3 {
  final double x, y, z;
  const _V3(this.x, this.y, this.z);
  _V3 operator +(_V3 o) => _V3(x + o.x, y + o.y, z + o.z);
  _V3 operator -(_V3 o) => _V3(x - o.x, y - o.y, z - o.z);
  _V3 scale(double k) => _V3(x * k, y * k, z * k);
  double get length => math.sqrt(x * x + y * y + z * z);
  static _V3 lerp(_V3 a, _V3 b, double t) => _V3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t);
}

class _Inst {
  final MolModel mol;
  final _V3 center;
  final String label;
  final int seed;
  _Inst(this.mol, this.center, this.label, this.seed);

  /// posisi dunia atom ke-i (dengan rotasi lambat per molekul)
  _V3 atomPos(int i, double time, {double jiggle = 0}) {
    final MolAtom a = mol.atoms[i];
    final double ay = time * 0.45 + seed * 1.3;
    final double ax = 0.35 * math.sin(time * 0.3 + seed);
    final double cy = math.cos(ay), sy = math.sin(ay);
    double x = a.x * cy + a.z * sy;
    double z = -a.x * sy + a.z * cy;
    double y = a.y;
    final double cx = math.cos(ax), sx = math.sin(ax);
    final double y2 = y * cx - z * sx;
    z = y * sx + z * cx;
    y = y2;
    if (jiggle > 0) {
      x += math.sin(time * 1.7 + seed * 2.1) * jiggle;
      y += math.cos(time * 1.3 + seed * 1.7) * jiggle;
    }
    return _V3(center.x + x, center.y + y, center.z + z);
  }
}

class _GAtom {
  final String el;
  final String charge;
  final int rInst, rIdx;
  int pInst = -1, pIdx = -1;
  _GAtom(this.el, this.charge, this.rInst, this.rIdx);
}

class _GBond {
  final int a, b, order;
  const _GBond(this.a, this.b, this.order);
}

class ParticleScene {
  final List<_Inst> reactants;
  final List<_Inst> products;
  final bool morph;
  final List<_GAtom> atoms = <_GAtom>[];
  final List<_GBond> rBonds = <_GBond>[];
  final List<_GBond> pBonds = <_GBond>[];
  final double extent; // jari-jari pembungkus pemandangan (Å)
  final bool reacts;

  ParticleScene._(this.reactants, this.products, this.morph, this.extent, this.reacts);

  static String _clean(String f) => f.contains('·') ? f.split('·').first : f;

  static List<_Inst>? _layout(List<MapEntry<String, int>> items, int seedBase) {
    final List<MapEntry<MolModel, String>> mols = <MapEntry<MolModel, String>>[];
    for (final MapEntry<String, int> e in items) {
      final int n = e.value.clamp(1, 12);
      for (int k = 0; k < n; k++) {
        final MolModel? m = MoleculeGeometry.build(_clean(e.key));
        if (m == null) return null;
        mols.add(MapEntry(m, ChemistryData.prettyFormula(_clean(e.key))));
      }
    }
    if (mols.isEmpty || mols.length > 24) return null;
    double area = 0;
    for (final MapEntry<MolModel, String> m in mols) {
      area += math.pow(m.key.radius * 2 + 0.9, 2).toDouble();
    }
    final double rowW = math.max(9.0, math.sqrt(area) * 1.7);
    final List<_Inst> out = <_Inst>[];
    double x = 0, y = 0, rowH = 0;
    final List<List<int>> rows = <List<int>>[<int>[]];
    final List<double> xs = <double>[], ys = <double>[];
    for (int i = 0; i < mols.length; i++) {
      final double d = mols[i].key.radius * 2 + 0.9;
      if (x + d > rowW && x > 0) {
        y -= rowH;
        x = 0;
        rowH = 0;
        rows.add(<int>[]);
      }
      xs.add(x + d / 2);
      ys.add(y - d / 2);
      rows.last.add(i);
      x += d;
      rowH = math.max(rowH, d);
    }
    // pusatkan tiap baris & seluruh tata letak
    double minY = 1e9, maxY = -1e9;
    for (final List<int> r in rows) {
      if (r.isEmpty) continue;
      final double rw = xs[r.last] + (mols[r.last].key.radius + 0.45) - (xs[r.first] - (mols[r.first].key.radius + 0.45));
      final double shift = -rw / 2 - (xs[r.first] - (mols[r.first].key.radius + 0.45));
      for (final int i in r) {
        xs[i] += shift;
      }
    }
    for (int i = 0; i < mols.length; i++) {
      minY = math.min(minY, ys[i] - mols[i].key.radius);
      maxY = math.max(maxY, ys[i] + mols[i].key.radius);
    }
    final double cy = (minY + maxY) / 2;
    for (int i = 0; i < mols.length; i++) {
      out.add(_Inst(mols[i].key, _V3(xs[i], ys[i] - cy, 0), mols[i].value, seedBase + i));
    }
    return out;
  }

  static double _extentOf(List<_Inst> l) {
    double e = 2;
    for (final _Inst i in l) {
      e = math.max(e, math.max(i.center.x.abs(), i.center.y.abs()) + i.mol.radius);
    }
    return e;
  }

  /// Bangun pemandangan dari hasil (atau dari zat terpilih bila belum direaksikan).
  static ParticleScene? build(LabResult? r, LabSpecies? a, LabSpecies? b) {
    List<MapEntry<String, int>> reac;
    if (r != null) {
      reac = r.reactantMolecules;
    } else {
      reac = <MapEntry<String, int>>[if (a != null) MapEntry(a.formula, 1), if (b != null) MapEntry(b.formula, 1)];
    }
    if (reac.isEmpty) return null;
    final List<_Inst>? rl = _layout(reac, 0);
    if (rl == null) return null;
    List<_Inst> pl = const <_Inst>[];
    bool morph = false;
    final bool reacts = r != null && r.reacts && r.products.isNotEmpty;
    if (reacts) {
      final List<_Inst>? p = _layout(r.productMolecules, 100);
      if (p != null) {
        pl = p;
        morph = true;
      }
    }
    final ParticleScene s = ParticleScene._(rl, pl, morph, math.max(_extentOf(rl), _extentOf(pl)), reacts);
    // atom global dari reaktan
    for (int ii = 0; ii < rl.length; ii++) {
      final int base = s.atoms.length;
      for (int k = 0; k < rl[ii].mol.atoms.length; k++) {
        s.atoms.add(_GAtom(rl[ii].mol.atoms[k].el, rl[ii].mol.atoms[k].charge, ii, k));
      }
      for (final MolBond bd in rl[ii].mol.bonds) {
        s.rBonds.add(_GBond(base + bd.a, base + bd.b, bd.order));
      }
    }
    if (morph) {
      // pasangkan atom produk dengan atom reaktan terdekat dari unsur yang sama
      final Map<String, int> need = <String, int>{}, have = <String, int>{};
      for (final _Inst i in pl) {
        for (final MolAtom a in i.mol.atoms) {
          need[a.el] = (need[a.el] ?? 0) + 1;
        }
      }
      for (final _GAtom g in s.atoms) {
        have[g.el] = (have[g.el] ?? 0) + 1;
      }
      bool same = need.length == have.length;
      need.forEach((k, v) {
        if (have[k] != v) same = false;
      });
      if (!same) {
        return ParticleScene._(rl, pl, false, s.extent, reacts)
          ..atoms.addAll(s.atoms)
          ..rBonds.addAll(s.rBonds);
      }
      for (int pi = 0; pi < pl.length; pi++) {
        final List<int> local = <int>[];
        for (int k = 0; k < pl[pi].mol.atoms.length; k++) {
          final MolAtom pa = pl[pi].mol.atoms[k];
          final _V3 pp = pl[pi].atomPos(k, 0);
          int best = -1;
          double bd = 1e9;
          for (int gi = 0; gi < s.atoms.length; gi++) {
            final _GAtom g = s.atoms[gi];
            if (g.el != pa.el || g.pInst >= 0) continue;
            final double d = (rl[g.rInst].atomPos(g.rIdx, 0) - pp).length;
            if (d < bd) {
              bd = d;
              best = gi;
            }
          }
          if (best < 0) return null;
          s.atoms[best].pInst = pi;
          s.atoms[best].pIdx = k;
          local.add(best);
        }
        for (final MolBond bd in pl[pi].mol.bonds) {
          s.pBonds.add(_GBond(local[bd.a], local[bd.b], bd.order));
        }
      }
    }
    return s;
  }
}

class MoleculeMorphPainter extends CustomPainter {
  final ParticleScene scene;
  final double t; // 0..1 progres reaksi
  final double time;
  final bool showLabels;
  MoleculeMorphPainter({required this.scene, required this.t, required this.time, this.showLabels = true});

  static final Map<String, TextPainter> _tpCache = <String, TextPainter>{};

  TextPainter _tp(String s, double size, Color c, {FontWeight w = FontWeight.w600}) {
    final String key = '$s|${size.toStringAsFixed(0)}|${c.value}|${w.index}';
    final TextPainter? hit = _tpCache[key];
    if (hit != null) return hit;
    if (_tpCache.length > 400) _tpCache.clear();
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontSize: size, color: c, fontWeight: w),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _tpCache[key] = tp;
    return tp;
  }

  @override
  void paint(Canvas canvas, Size size) {
    try {
      _paintAll(canvas, size);
    } catch (e, st) {
      debugPrint('MoleculeMorphPainter: $e\n$st');
      canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0F172A));
    }
  }

  void _paintAll(Canvas canvas, Size size) {
    final Offset c0 = size.center(Offset.zero);
    // latar
    canvas.drawRect(Offset.zero & size, Paint()..shader = ui.Gradient.radial(c0, size.longestSide * 0.7, const [Color(0xFF1E293B), Color(0xFF0B1120)]));
    final double s = math.min(size.width, size.height * 1.25) / (scene.extent * 2 + 2.2) * 0.92;
    final double e = scene.morph ? _smooth(0.12, 0.88, t) : 0.0;
    final double jig = scene.reacts ? 0.0 : 0.18;

    // glow energi saat ikatan putus
    if (scene.morph) {
      final double g = _bell(t, 0.5, 0.18);
      if (g > 0.02) canvas.drawCircle(c0, size.shortestSide * 0.45, Paint()..shader = ui.Gradient.radial(c0, size.shortestSide * 0.45, [const Color(0xFFFDE68A).withOpacity(0.22 * g), const Color(0x00FDE68A)]));
    }

    final List<_Item> items = <_Item>[];
    final List<_V3> pos = List<_V3>.filled(scene.atoms.length, const _V3(0, 0, 0));
    for (int gi = 0; gi < scene.atoms.length; gi++) {
      final _GAtom g = scene.atoms[gi];
      final _V3 pr = scene.reactants[g.rInst].atomPos(g.rIdx, time, jiggle: jig);
      if (scene.morph && g.pInst >= 0) {
        final _V3 pp = scene.products[g.pInst].atomPos(g.pIdx, time);
        _V3 p = _V3.lerp(pr, pp, e);
        // atom "terlepas" dan sedikit menjauh di tengah reaksi
        final double l = p.length;
        if (l > 0.01) p = p + p.scale(math.sin(math.pi * e) * 0.22);
        pos[gi] = p;
      } else {
        pos[gi] = pr;
      }
    }

    Offset proj(_V3 p) => Offset(c0.dx + p.x * s, c0.dy - p.y * s);

    final double rbA = scene.morph ? 1 - _smooth(0.14, 0.36, t) : 1.0;
    final double pbA = scene.morph ? _smooth(0.64, 0.86, t) : 0.0;
    double globalR = 1.0;
    if (!scene.morph && scene.reacts) globalR = 1 - _smooth(0.3, 0.6, t);
    if (rbA > 0.01) {
      for (final _GBond b in scene.rBonds) {
        items.add(_Item.ofBond(b, (pos[b.a].z + pos[b.b].z) / 2, rbA * globalR));
      }
    }
    if (pbA > 0.01) {
      for (final _GBond b in scene.pBonds) {
        items.add(_Item.ofBond(b, (pos[b.a].z + pos[b.b].z) / 2, pbA));
      }
    }
    for (int gi = 0; gi < scene.atoms.length; gi++) {
      items.add(_Item.ofAtom(gi, pos[gi].z, globalR));
    }
    items.sort((x, y) => x.z.compareTo(y.z));

    for (final _Item it in items) {
      if (it.bond != null) {
        final _GBond b = it.bond!;
        _drawBond(canvas, proj(pos[b.a]), proj(pos[b.b]), scene.atoms[b.a].el, scene.atoms[b.b].el, b.order, s, it.alpha, pos[b.a], pos[b.b]);
      } else {
        final _GAtom g = scene.atoms[it.atom];
        final double persp = 1 + pos[it.atom].z * 0.035;
        _drawAtom(canvas, proj(pos[it.atom]), AtomStyle.radius(g.el) * s * 0.92 * persp, g.el, g.charge, it.alpha);
      }
    }

    // produk tanpa morph (crossfade)
    if (!scene.morph && scene.reacts && scene.products.isNotEmpty) {
      final double pa = _smooth(0.5, 0.8, t);
      if (pa > 0.01) _drawStatic(canvas, scene.products, proj, s, pa);
    }

    if (showLabels) {
      final double la = scene.morph ? 1 - _smooth(0.05, 0.3, t) : (scene.reacts ? 1 - _smooth(0.3, 0.5, t) : 1.0);
      final double lb = scene.reacts ? _smooth(0.78, 0.96, t) : 0.0;
      if (la > 0.01) _labels(canvas, scene.reactants, proj, s, la);
      if (lb > 0.01) _labels(canvas, scene.products, proj, s, lb);
    }
  }

  void _labels(Canvas c, List<_Inst> l, Offset Function(_V3) proj, double s, double alpha) {
    for (final _Inst i in l) {
      final Offset o = proj(i.center + _V3(0, -i.mol.radius - 0.25, 0));
      final TextPainter tp = _tp(i.label, math.max(11.0, s * 0.42), Colors.white);
      final Rect r = Rect.fromCenter(center: o + Offset(0, tp.height / 2 + 2), width: tp.width + 14, height: tp.height + 6);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(20)), Paint()..color = const Color(0xFF0F172A).withOpacity(0.72 * alpha));
      c.saveLayer(r.inflate(2), Paint()..color = Colors.white.withOpacity(alpha));
      tp.paint(c, Offset(r.center.dx - tp.width / 2, r.center.dy - tp.height / 2));
      c.restore();
    }
  }

  void _drawStatic(Canvas c, List<_Inst> l, Offset Function(_V3) proj, double s, double alpha) {
    final List<_Item> items = <_Item>[];
    final List<_V3> pos = <_V3>[];
    final List<MapEntry<_Inst, int>> idx = <MapEntry<_Inst, int>>[];
    for (final _Inst i in l) {
      final int base = pos.length;
      for (int k = 0; k < i.mol.atoms.length; k++) {
        pos.add(i.atomPos(k, time));
        idx.add(MapEntry(i, k));
        items.add(_Item.ofAtom(pos.length - 1, pos.last.z, alpha));
      }
      for (final MolBond b in i.mol.bonds) {
        items.add(_Item.ofBond(_GBond(base + b.a, base + b.b, b.order), (pos[base + b.a].z + pos[base + b.b].z) / 2, alpha));
      }
    }
    items.sort((x, y) => x.z.compareTo(y.z));
    for (final _Item it in items) {
      if (it.bond != null) {
        final _GBond b = it.bond!;
        final MolAtom a1 = idx[b.a].key.mol.atoms[idx[b.a].value], a2 = idx[b.b].key.mol.atoms[idx[b.b].value];
        _drawBond(c, proj(pos[b.a]), proj(pos[b.b]), a1.el, a2.el, b.order, s, it.alpha, pos[b.a], pos[b.b]);
      } else {
        final MolAtom a = idx[it.atom].key.mol.atoms[idx[it.atom].value];
        _drawAtom(c, proj(pos[it.atom]), AtomStyle.radius(a.el) * s * 0.92 * (1 + pos[it.atom].z * 0.035), a.el, a.charge, it.alpha);
      }
    }
  }

  void _drawAtom(Canvas c, Offset o, double r, String el, String charge, double alpha) {
    if (r < 0.8 || alpha <= 0.01) return;
    final Color base = Color(AtomStyle.color(el));
    final Offset hl = o + Offset(-r * 0.38, -r * 0.42);
    c.drawCircle(o + Offset(r * 0.08, r * 0.12), r, Paint()..color = Colors.black.withOpacity(0.28 * alpha));
    c.drawCircle(
      o,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          hl,
          r * 1.45,
          [
            _lighten(base, 0.7).withOpacity(alpha),
            base.withOpacity(alpha),
            _darken(base, 0.55).withOpacity(alpha),
          ],
          const [0, 0.45, 1],
        ),
    );
    c.drawCircle(o + Offset(-r * 0.36, -r * 0.4), r * 0.22, Paint()..color = Colors.white.withOpacity(0.55 * alpha));
    if (r >= 9) {
      final bool darkText = base.computeLuminance() > 0.45;
      final TextPainter tp = _tp(el, r * 0.72, darkText ? const Color(0xFF0F172A) : Colors.white);
      if (alpha < 0.98) {
        c.saveLayer(Rect.fromCircle(center: o, radius: r), Paint()..color = Colors.white.withOpacity(alpha));
        tp.paint(c, o - Offset(tp.width / 2, tp.height / 2));
        c.restore();
      } else {
        tp.paint(c, o - Offset(tp.width / 2, tp.height / 2));
      }
    }
    if (charge.isNotEmpty && r >= 5) {
      final Offset co = o + Offset(r * 0.72, -r * 0.78);
      final TextPainter tp = _tp(charge, math.max(9.0, r * 0.55), Colors.white);
      final Rect rr = Rect.fromCenter(center: co, width: tp.width + 8, height: tp.height + 2);
      c.drawRRect(RRect.fromRectAndRadius(rr, const Radius.circular(10)), Paint()..color = (charge.contains('+') ? const Color(0xFFDC2626) : const Color(0xFF2563EB)).withOpacity(0.9 * alpha));
      tp.paint(c, co - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _drawBond(Canvas c, Offset p1, Offset p2, String e1, String e2, int order, double s, double alpha, _V3 w1, _V3 w2) {
    final Offset d = p2 - p1;
    final double len = d.distance;
    if (len < 1 || alpha <= 0.01) return;
    final Offset n = Offset(-d.dy / len, d.dx / len);
    final double width = math.max(2.0, s * (order == 1 ? 0.2 : 0.12));
    final double gap = s * 0.16;
    final Offset mid = (p1 + p2) / 2;
    final Color c1 = _darken(Color(AtomStyle.color(e1)), 0.15).withOpacity(alpha);
    final Color c2 = _darken(Color(AtomStyle.color(e2)), 0.15).withOpacity(alpha);
    final Paint p = Paint()
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    for (int k = 0; k < order; k++) {
      final double off = (k - (order - 1) / 2) * gap;
      final Offset o = n * off;
      c.drawLine(p1 + o, mid + o, p..color = c1);
      c.drawLine(mid + o, p2 + o, p..color = c2);
      c.drawLine(
        p1 + o - n * width * 0.22,
        p2 + o - n * width * 0.22,
        Paint()
          ..strokeWidth = width * 0.28
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withOpacity(0.25 * alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant MoleculeMorphPainter old) => true;
}

class _Item {
  final double z;
  final double alpha;
  final _GBond? bond;
  final int atom;
  _Item.ofBond(this.bond, this.z, this.alpha) : atom = -1;
  _Item.ofAtom(this.atom, this.z, this.alpha) : bond = null;
}
