// ============================================================================
// KOMPONEN REALISTIS BAWAAN (dipanggil resep: {"component": "beaker", ...})
// Gambar 2D dengan gradasi, pantulan, dan bayangan — ringan untuk HP lambat.
// Setiap komponen digambar di titik tengah [at] dengan lebar [w] piksel.
// Isi "props" boleh berupa rumus, jadi tinggi cairan, nyala, dll. bisa bergerak.
// ============================================================================

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:skulhub/models/marketplace/addon/lab_scene_format.dart';

/// Pembaca "props" komponen.
class LabCompProps {
  final Map<String, Object> props;
  final Float64List s;
  const LabCompProps(this.props, this.s);

  double n(String k, double d) {
    final Object? v = props[k];
    if (v is LabFn) {
      final double x = v(s);
      return x.isFinite ? x : d;
    }
    return d;
  }

  Color c(String k, Color d) {
    final Object? v = props[k];
    if (v is LabColor) return Color(v.eval(s));
    return d;
  }

  String str(String k, String d) {
    final Object? v = props[k];
    return v is String ? v : d;
  }

  bool has(String k) => props.containsKey(k);
}

class LabComponents {
  LabComponents._();

  static Color _mix(Color a, Color b, double t) => Color.alphaBlend(b.withOpacity(t.clamp(0.0, 1.0)), a);

  /// Gambar komponen [name]. false = nama tidak dikenal.
  static bool paint(String name, Canvas c, Offset at, double w, LabCompProps p, double t) {
    switch (name) {
      case 'beaker':
        _beaker(c, at, w, p, t);
        return true;
      case 'flask':
        _flask(c, at, w, p, t);
        return true;
      case 'test_tube':
        _tube(c, at, w, p, t);
        return true;
      case 'flame':
        _flame(c, at, w, p, t);
        return true;
      case 'thermometer':
        _thermo(c, at, w, p);
        return true;
      case 'bulb':
        _bulb(c, at, w, p, t);
        return true;
      case 'battery':
        _battery(c, at, w, p);
        return true;
      case 'ball':
        _ball(c, at, w, p);
        return true;
      case 'block':
        _block(c, at, w, p);
        return true;
      case 'ruler':
        _ruler(c, at, w, p);
        return true;
      case 'sun':
        _sun(c, at, w, p, t);
        return true;
      case 'cart':
        _cart(c, at, w, p);
        return true;
      case 'resistor':
        _resistor(c, at, w, p);
        return true;
      case 'switch':
        _switch(c, at, w, p);
        return true;
      case 'magnet':
        _magnet(c, at, w, p);
        return true;
      case 'spring_scale':
        _springScale(c, at, w, p);
        return true;
    }
    return false;
  }

  static void _shadow(Canvas c, Rect r, {double opacity = 0.28}) {
    c.drawOval(
        r,
        Paint()
          ..color = const Color(0xFF000000).withOpacity(opacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
  }

  // ------------------------------------------------------------------ alat kaca
  /// Isi cairan + gelembung + endapan di dalam [inner] (sudah di-klip oleh pemanggil).
  static void _liquid(Canvas c, Rect inner, Path clip, LabCompProps p, double t) {
    final double level = p.n('level', 0.5).clamp(0.0, 1.0);
    final Color liq = p.c('liquid', const Color(0xAA60A5FA));
    final double top = inner.bottom - inner.height * level;
    c.save();
    c.clipPath(clip);
    if (level > 0.001) {
      // permukaan sedikit bergelombang
      final double wob = p.n('wave', 1) * 1.2;
      final Path surf = Path()..moveTo(inner.left - 2, top);
      for (double x = inner.left - 2; x <= inner.right + 2; x += 4) {
        surf.lineTo(x, top + math.sin(x * 0.12 + t * 3) * wob);
      }
      surf
        ..lineTo(inner.right + 2, inner.bottom + 2)
        ..lineTo(inner.left - 2, inner.bottom + 2)
        ..close();
      c.drawPath(surf, Paint()..shader = ui.Gradient.linear(Offset(0, top), Offset(0, inner.bottom), [_mix(liq, const Color(0xFFFFFFFF), 0.18), liq, _mix(liq, const Color(0xFF000000), 0.22)], const [0, 0.35, 1]));
      c.drawLine(Offset(inner.left, top + 1), Offset(inner.right, top + 1), Paint()
        ..color = const Color(0x66FFFFFF)
        ..strokeWidth = 1.2);
      // endapan
      final double pr = p.n('precipitate', 0).clamp(0.0, 1.0);
      if (pr > 0) {
        final Color sc = p.c('solid', const Color(0xFFF8FAFC));
        final double ph = inner.height * 0.18 * pr;
        final Path heap = Path()
          ..moveTo(inner.left, inner.bottom)
          ..quadraticBezierTo(inner.center.dx, inner.bottom - ph * 2, inner.right, inner.bottom)
          ..close();
        c.drawPath(heap, Paint()..color = sc.withOpacity(0.92));
        // butiran turun
        for (int i = 0; i < 14; i++) {
          final double fx = (math.sin(i * 12.9898) * 43758.5453) % 1;
          final double sp = 0.25 + ((i * 7) % 5) * 0.08;
          final double y = top + ((t * sp + fx) % 1) * (inner.bottom - top);
          c.drawCircle(Offset(inner.left + inner.width * (0.15 + 0.7 * fx.abs()), y), 1.2, Paint()..color = sc.withOpacity(0.7 * pr));
        }
      }
      // gelembung
      final double bub = p.n('bubbles', 0).clamp(0.0, 1.0);
      if (bub > 0) {
        final Paint ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = const Color(0xCCFFFFFF);
        final int nb = (6 + 22 * bub).round();
        for (int i = 0; i < nb; i++) {
          final double fx = ((math.sin(i * 78.233) * 43758.5453) % 1).abs();
          final double sp = 0.4 + (i % 4) * 0.18;
          final double ph = (t * sp * (0.6 + bub) + fx) % 1;
          final double y = inner.bottom - ph * (inner.bottom - top);
          final double x = inner.left + inner.width * (0.12 + 0.76 * fx) + math.sin(t * 4 + i) * 1.5;
          final double r = 1.2 + 2.2 * ph * (0.5 + (i % 3) * 0.3);
          c.drawCircle(Offset(x, y), r, ring);
        }
      }
    }
    c.restore();
  }

  static void _glass(Canvas c, Path body, Rect bounds) {
    // kaca bening: isi tipis, tepi terang, pantulan memanjang
    c.drawPath(body, Paint()..color = const Color(0x22E0F2FE));
    c.drawPath(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xB3E2E8F0));
    final Rect hl = Rect.fromLTWH(bounds.left + bounds.width * 0.12, bounds.top + bounds.height * 0.15, bounds.width * 0.07, bounds.height * 0.62);
    c.drawRRect(RRect.fromRectAndRadius(hl, Radius.circular(hl.width)), Paint()..color = const Color(0x40FFFFFF));
  }

  static void _beaker(Canvas c, Offset at, double w, LabCompProps p, double t) {
    final double h = w * 1.2;
    final Rect r = Rect.fromCenter(center: at, width: w, height: h);
    _shadow(c, Rect.fromCenter(center: Offset(at.dx, r.bottom), width: w * 1.05, height: 8));
    final Path body = Path()
      ..moveTo(r.left, r.top)
      ..lineTo(r.left + 1, r.bottom - 6)
      ..quadraticBezierTo(r.left + 1, r.bottom, r.left + 7, r.bottom)
      ..lineTo(r.right - 7, r.bottom)
      ..quadraticBezierTo(r.right - 1, r.bottom, r.right - 1, r.bottom - 6)
      ..lineTo(r.right, r.top)
      ..lineTo(r.right - w * 0.12, r.top)
      ..lineTo(r.right - w * 0.12, r.top + 2)
      ..close();
    final Rect inner = r.deflate(2.5);
    _liquid(c, Rect.fromLTRB(inner.left, r.top + h * 0.06, inner.right, inner.bottom), body, p, t);
    _glass(c, body, r);
    // skala ukur
    final Paint tick = Paint()
      ..color = const Color(0x99E2E8F0)
      ..strokeWidth = 1;
    for (int i = 1; i <= 5; i++) {
      final double y = r.bottom - h * 0.15 * i;
      c.drawLine(Offset(r.right - w * 0.22, y), Offset(r.right - w * 0.08, y), tick);
    }
    // bibir tuang
    c.drawLine(Offset(r.left - 3, r.top), Offset(r.left + w * 0.12, r.top), Paint()
      ..color = const Color(0xCCE2E8F0)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round);
  }

  static void _flask(Canvas c, Offset at, double w, LabCompProps p, double t) {
    final double h = w * 1.3;
    final Rect r = Rect.fromCenter(center: at, width: w, height: h);
    _shadow(c, Rect.fromCenter(center: Offset(at.dx, r.bottom), width: w * 1.05, height: 8));
    final double neck = w * 0.26;
    final double neckH = h * 0.32;
    final Path body = Path()
      ..moveTo(at.dx - neck / 2, r.top)
      ..lineTo(at.dx - neck / 2, r.top + neckH)
      ..lineTo(r.left + 3, r.bottom - 8)
      ..quadraticBezierTo(r.left, r.bottom, r.left + 9, r.bottom)
      ..lineTo(r.right - 9, r.bottom)
      ..quadraticBezierTo(r.right, r.bottom, r.right - 3, r.bottom - 8)
      ..lineTo(at.dx + neck / 2, r.top + neckH)
      ..lineTo(at.dx + neck / 2, r.top)
      ..close();
    _liquid(c, Rect.fromLTRB(r.left + 2, r.top + neckH * 0.6, r.right - 2, r.bottom - 2), body, p, t);
    _glass(c, body, r);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(at.dx, r.top + 1), width: neck + 6, height: 4), const Radius.circular(2)), Paint()..color = const Color(0xCCE2E8F0));
  }

  static void _tube(Canvas c, Offset at, double w, LabCompProps p, double t) {
    final double h = w * 3.4;
    final Rect r = Rect.fromCenter(center: at, width: w, height: h);
    final Path body = Path()
      ..moveTo(r.left, r.top)
      ..lineTo(r.left, r.bottom - w / 2)
      ..arcToPoint(Offset(r.right, r.bottom - w / 2), radius: Radius.circular(w / 2), clockwise: false)
      ..lineTo(r.right, r.top)
      ..close();
    _liquid(c, Rect.fromLTRB(r.left + 1.5, r.top + 4, r.right - 1.5, r.bottom - 1.5), body, p, t);
    _glass(c, body, r);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(at.dx, r.top), width: w + 4, height: 3.5), const Radius.circular(2)), Paint()..color = const Color(0xCCE2E8F0));
  }

  // ------------------------------------------------------------------ api
  static void _flame(Canvas c, Offset at, double w, LabCompProps p, double t) {
    final double power = p.n('power', 1).clamp(0.0, 1.5);
    final double hot = p.n('hot', 0.6).clamp(0.0, 1.0); // 0 kuning menjilat, 1 biru (sempurna)
    // pembakar bunsen (bagian bawah titik at)
    final Rect base = Rect.fromCenter(center: at + Offset(0, w * 0.55), width: w * 0.36, height: w * 0.9);
    c.drawRRect(RRect.fromRectAndRadius(base, const Radius.circular(3)), Paint()..shader = ui.Gradient.linear(base.centerLeft, base.centerRight, const [Color(0xFF475569), Color(0xFFCBD5E1), Color(0xFF64748B)], const [0, 0.4, 1]));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(at.dx, base.bottom), width: w * 0.9, height: w * 0.12), const Radius.circular(3)), Paint()..color = const Color(0xFF334155));
    if (power <= 0.01) return;
    final double fh = w * 1.5 * power;
    for (int layer = 0; layer < 3; layer++) {
      final double k = 1 - layer * 0.3;
      final double flick = math.sin(t * 13 + layer * 2) * 0.06 + math.sin(t * 7.3 + layer) * 0.05;
      final double hh = fh * k * (1 + flick);
      final double ww = w * 0.34 * k;
      final Offset b = Offset(at.dx, base.top);
      final Path f = Path()
        ..moveTo(b.dx - ww / 2, b.dy)
        ..cubicTo(b.dx - ww * 0.9, b.dy - hh * 0.4, b.dx - ww * 0.15 + flick * 20, b.dy - hh * 0.75, b.dx + flick * 14, b.dy - hh)
        ..cubicTo(b.dx + ww * 0.15 + flick * 20, b.dy - hh * 0.75, b.dx + ww * 0.9, b.dy - hh * 0.4, b.dx + ww / 2, b.dy)
        ..close();
      final List<Color> cols = layer == 0
          ? [_mix(const Color(0xFFF59E0B), const Color(0xFF60A5FA), hot * 0.8).withOpacity(0.55), const Color(0x00F97316)]
          : (layer == 1 ? [_mix(const Color(0xFFFDE047), const Color(0xFF3B82F6), hot), _mix(const Color(0xFFF97316), const Color(0xFF93C5FD), hot).withOpacity(0.2)] : [const Color(0xFFFFFFFF), _mix(const Color(0xFFFDE68A), const Color(0xFF1D4ED8), hot)]);
      c.drawPath(f, Paint()..shader = ui.Gradient.linear(b, b - Offset(0, hh), cols));
    }
    // cahaya
    c.drawCircle(Offset(at.dx, base.top - fh * 0.4), fh * 0.9, Paint()..shader = ui.Gradient.radial(Offset(at.dx, base.top - fh * 0.4), fh * 0.9, [const Color(0xFFFDE68A).withOpacity(0.22 * power * (1 - hot * 0.6)), const Color(0x00FDE68A)]));
  }

  // ------------------------------------------------------------------ ukur
  static void _thermo(Canvas c, Offset at, double w, LabCompProps p) {
    final double h = w * 5;
    final double mn = p.n('min', -10), mx = p.n('max', 110), v = p.n('value', 25);
    final double f = ((v - mn) / (mx - mn == 0 ? 1 : mx - mn)).clamp(0.0, 1.0);
    final Rect tube = Rect.fromCenter(center: at - Offset(0, w * 0.4), width: w * 0.42, height: h * 0.86);
    final Color red = p.c('color', const Color(0xFFEF4444));
    c.drawRRect(RRect.fromRectAndRadius(tube.inflate(3), Radius.circular(w)), Paint()..color = const Color(0x33FFFFFF));
    final Offset bulb = Offset(at.dx, tube.bottom + w * 0.32);
    c.drawCircle(bulb, w * 0.5, Paint()..shader = ui.Gradient.radial(bulb - Offset(w * 0.15, w * 0.15), w * 0.6, [_mix(red, const Color(0xFFFFFFFF), 0.4), red, _mix(red, const Color(0xFF000000), 0.3)], const [0, 0.5, 1]));
    final double top = tube.bottom - tube.height * f;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(tube.left + w * 0.08, top, tube.right - w * 0.08, bulb.dy), Radius.circular(w)), Paint()..color = red);
    final Paint tk = Paint()
      ..color = const Color(0xCCE2E8F0)
      ..strokeWidth = 1;
    for (int i = 0; i <= 10; i++) {
      final double y = tube.bottom - tube.height * i / 10;
      c.drawLine(Offset(tube.right + 2, y), Offset(tube.right + (i % 5 == 0 ? 8 : 5), y), tk);
    }
    c.drawRRect(RRect.fromRectAndRadius(tube.inflate(3), Radius.circular(w)), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x99E2E8F0));
  }

  static void _ruler(Canvas c, Offset at, double w, LabCompProps p) {
    final double h = w * 0.09;
    final Rect r = Rect.fromCenter(center: at, width: w, height: h);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, const [Color(0xFFFDE68A), Color(0xFFF5C451), Color(0xFFD9A33A)], const [0, 0.5, 1]));
    final int units = p.n('units', 10).round().clamp(1, 100);
    final Paint tk = Paint()
      ..color = const Color(0xCC3F2D12)
      ..strokeWidth = 1;
    for (int i = 0; i <= units * 10; i++) {
      final double x = r.left + 4 + (r.width - 8) * i / (units * 10);
      final double len = i % 10 == 0 ? h * 0.55 : (i % 5 == 0 ? h * 0.38 : h * 0.22);
      c.drawLine(Offset(x, r.top), Offset(x, r.top + len), tk);
    }
  }

  static void _springScale(Canvas c, Offset at, double w, LabCompProps p) {
    final double h = w * 3.2;
    final Rect body = Rect.fromCenter(center: at, width: w, height: h);
    c.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(w * 0.3)), Paint()..shader = ui.Gradient.linear(body.centerLeft, body.centerRight, const [Color(0xFF94A3B8), Color(0xFFE2E8F0), Color(0xFF64748B)], const [0, 0.45, 1]));
    final Rect win = body.deflate(w * 0.22);
    c.drawRect(win, Paint()..color = const Color(0xFFF8FAFC));
    final double v = p.n('value', 0.3).clamp(0.0, 1.0);
    final Paint tk = Paint()
      ..color = const Color(0xFF334155)
      ..strokeWidth = 1;
    for (int i = 0; i <= 10; i++) {
      final double y = win.top + win.height * i / 10;
      c.drawLine(Offset(win.left, y), Offset(win.left + (i % 5 == 0 ? win.width * 0.5 : win.width * 0.3), y), tk);
    }
    final double py = win.top + win.height * v;
    c.drawLine(Offset(win.left, py), Offset(win.right, py), Paint()
      ..color = const Color(0xFFEF4444)
      ..strokeWidth = 2);
    c.drawCircle(Offset(at.dx, body.top - w * 0.15), w * 0.14, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF64748B));
    c.drawLine(Offset(at.dx, body.bottom), Offset(at.dx, body.bottom + w * 0.45), Paint()
      ..strokeWidth = 2
      ..color = const Color(0xFF64748B));
  }

  // ------------------------------------------------------------------ listrik
  static void _bulb(Canvas c, Offset at, double w, LabCompProps p, double t) {
    final double on = p.n('brightness', p.n('on', 1)).clamp(0.0, 1.0);
    final Color col = p.c('color', const Color(0xFFFDE68A));
    final Offset g = at - Offset(0, w * 0.1);
    if (on > 0.01) {
      c.drawCircle(g, w * 1.6, Paint()..shader = ui.Gradient.radial(g, w * 1.6, [col.withOpacity(0.55 * on), col.withOpacity(0.0)]));
    }
    final Color glass = _mix(const Color(0x33E2E8F0), col, on * 0.85);
    c.drawCircle(g, w * 0.45, Paint()..shader = ui.Gradient.radial(g - Offset(w * 0.12, w * 0.12), w * 0.55, [_mix(glass, const Color(0xFFFFFFFF), 0.5 * on + 0.2), glass]));
    // filamen
    final Paint fil = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = _mix(const Color(0xFF78716C), const Color(0xFFFFFBEB), on);
    final Path fp = Path()..moveTo(g.dx - w * 0.12, g.dy + w * 0.2);
    for (int i = 0; i <= 6; i++) {
      fp.lineTo(g.dx - w * 0.12 + w * 0.24 * i / 6, g.dy - w * 0.02 + (i.isEven ? -1 : 1) * w * 0.05);
    }
    fp.lineTo(g.dx + w * 0.12, g.dy + w * 0.2);
    c.drawPath(fp, fil);
    // ulir
    final Rect sc = Rect.fromCenter(center: g + Offset(0, w * 0.52), width: w * 0.42, height: w * 0.34);
    c.drawRRect(RRect.fromRectAndRadius(sc, const Radius.circular(3)), Paint()..shader = ui.Gradient.linear(sc.centerLeft, sc.centerRight, const [Color(0xFF6B7280), Color(0xFFE5E7EB), Color(0xFF4B5563)], const [0, 0.45, 1]));
    for (int i = 1; i < 4; i++) {
      c.drawLine(Offset(sc.left, sc.top + sc.height * i / 4), Offset(sc.right, sc.top + sc.height * i / 4), Paint()
        ..color = const Color(0x55000000)
        ..strokeWidth = 1);
    }
    c.drawCircle(g, w * 0.45, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x88E2E8F0));
  }

  static void _battery(Canvas c, Offset at, double w, LabCompProps p) {
    final double h = w * 0.46;
    final Rect r = Rect.fromCenter(center: at, width: w, height: h);
    _shadow(c, Rect.fromCenter(center: Offset(at.dx, r.bottom + 2), width: w, height: 6), opacity: 0.2);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(h * 0.2)), Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, const [Color(0xFF475569), Color(0xFF1E293B), Color(0xFF0F172A)], const [0, 0.5, 1]));
    final Rect cap = Rect.fromLTWH(r.left, r.top, w * 0.28, h);
    c.drawRRect(RRect.fromRectAndCorners(cap, topLeft: Radius.circular(h * 0.2), bottomLeft: Radius.circular(h * 0.2)), Paint()..shader = ui.Gradient.linear(cap.topCenter, cap.bottomCenter, const [Color(0xFFFCD34D), Color(0xFFD97706)]));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(r.right + w * 0.04, at.dy), width: w * 0.08, height: h * 0.36), const Radius.circular(2)), Paint()..color = const Color(0xFFCBD5E1));
    c.drawLine(Offset(r.left + 4, r.top + h * 0.22), Offset(r.right - 4, r.top + h * 0.22), Paint()
      ..color = const Color(0x33FFFFFF)
      ..strokeWidth = h * 0.12);
    _label(c, '+', Offset(r.right - w * 0.12, at.dy), h * 0.5, const Color(0xFFE2E8F0));
    _label(c, '−', Offset(r.left + w * 0.14, at.dy), h * 0.5, const Color(0xFF1F2937));
  }

  static void _resistor(Canvas c, Offset at, double w, LabCompProps p) {
    final double h = w * 0.3;
    final Rect r = Rect.fromCenter(center: at, width: w * 0.62, height: h);
    final Paint wire = Paint()
      ..color = const Color(0xFF94A3B8)
      ..strokeWidth = 2;
    c.drawLine(Offset(at.dx - w / 2, at.dy), Offset(r.left, at.dy), wire);
    c.drawLine(Offset(r.right, at.dy), Offset(at.dx + w / 2, at.dy), wire);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(h / 2)), Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, const [Color(0xFFF5E1C0), Color(0xFFD9B98A), Color(0xFFB08B5A)], const [0, 0.5, 1]));
    const List<Color> bands = [Color(0xFF92400E), Color(0xFF111827), Color(0xFFEF4444), Color(0xFFD4A017)];
    for (int i = 0; i < 4; i++) {
      final double x = r.left + r.width * (0.2 + i * (i == 3 ? 0.19 : 0.14));
      c.drawRect(Rect.fromLTWH(x, r.top, r.width * 0.06, r.height), Paint()..color = bands[i]);
    }
  }

  static void _switch(Canvas c, Offset at, double w, LabCompProps p) {
    final bool on = p.n('on', 0) != 0;
    final Paint wire = Paint()
      ..color = const Color(0xFF94A3B8)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final Offset a = at - Offset(w * 0.35, 0), b = at + Offset(w * 0.35, 0);
    c.drawCircle(a, 3.5, Paint()..color = const Color(0xFFE2E8F0));
    c.drawCircle(b, 3.5, Paint()..color = const Color(0xFFE2E8F0));
    final double ang = on ? 0 : -0.55;
    c.drawLine(a, a + Offset(math.cos(ang), math.sin(ang)) * w * 0.7, wire..color = on ? const Color(0xFF22C55E) : const Color(0xFFCBD5E1));
  }

  static void _magnet(Canvas c, Offset at, double w, LabCompProps p) {
    final double h = w * 0.3;
    final Rect r = Rect.fromCenter(center: at, width: w, height: h);
    final bool flip = p.n('flip', 0) != 0;
    final Rect l = Rect.fromLTWH(r.left, r.top, w / 2, h), rr = Rect.fromLTWH(at.dx, r.top, w / 2, h);
    const Color red = Color(0xFFEF4444), blue = Color(0xFF3B82F6);
    void part(Rect x, Color col) => c.drawRect(x, Paint()..shader = ui.Gradient.linear(x.topCenter, x.bottomCenter, [_mix(col, const Color(0xFFFFFFFF), 0.3), col, _mix(col, const Color(0xFF000000), 0.3)], const [0, 0.5, 1]));
    part(l, flip ? blue : red);
    part(rr, flip ? red : blue);
    _label(c, flip ? 'S' : 'U', l.center, h * 0.6, const Color(0xFFFFFFFF));
    _label(c, flip ? 'U' : 'S', rr.center, h * 0.6, const Color(0xFFFFFFFF));
  }

  // ------------------------------------------------------------------ mekanika
  static void _ball(Canvas c, Offset at, double w, LabCompProps p) {
    final double r = w / 2;
    final Color col = p.c('color', const Color(0xFF94A3B8));
    final bool metal = p.n('metal', 1) != 0;
    if (p.n('shadow', 1) != 0) _shadow(c, Rect.fromCenter(center: at + Offset(r * 0.25, r * 1.05), width: w * 0.9, height: r * 0.35), opacity: 0.25);
    c.drawCircle(
        at,
        r,
        Paint()
          ..shader = ui.Gradient.radial(at - Offset(r * 0.35, r * 0.4), r * 1.45, metal ? [const Color(0xFFFFFFFF), _mix(col, const Color(0xFFFFFFFF), 0.35), col, _mix(col, const Color(0xFF000000), 0.55)] : [_mix(col, const Color(0xFFFFFFFF), 0.55), col, _mix(col, const Color(0xFF000000), 0.4)], metal ? const [0, 0.18, 0.55, 1] : const [0, 0.5, 1]));
    if (metal) {
      c.drawOval(Rect.fromCenter(center: at + Offset(-r * 0.05, r * 0.55), width: r * 1.1, height: r * 0.3), Paint()..color = const Color(0x22FFFFFF));
    }
  }

  static void _block(Canvas c, Offset at, double w, LabCompProps p) {
    final double h = w * p.n('aspect', 0.7);
    final Rect r = Rect.fromCenter(center: at, width: w, height: h);
    final Color col = p.c('color', const Color(0xFFB45309));
    final double mat = p.n('wood', 1); // 1 = kayu, 0 = polos
    _shadow(c, Rect.fromCenter(center: Offset(at.dx + 3, r.bottom), width: w * 1.05, height: 7), opacity: 0.22);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), Paint()..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, [_mix(col, const Color(0xFFFFFFFF), 0.18), col, _mix(col, const Color(0xFF000000), 0.25)], const [0, 0.5, 1]));
    if (mat > 0) {
      final Paint grain = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = _mix(col, const Color(0xFF000000), 0.35).withOpacity(0.5 * mat);
      for (int i = 1; i < 6; i++) {
        final double y = r.top + r.height * i / 6;
        final Path g = Path()..moveTo(r.left + 2, y);
        g.cubicTo(r.left + w * 0.3, y - 2, r.left + w * 0.6, y + 2.5, r.right - 2, y - 1);
        c.drawPath(g, grain);
      }
    }
    c.drawLine(r.topLeft + const Offset(2, 1.5), r.topRight + const Offset(-2, 1.5), Paint()
      ..color = const Color(0x40FFFFFF)
      ..strokeWidth = 1.5);
    final String label = p.str('text', '');
    if (label.isNotEmpty) _label(c, label, at, math.min(14, h * 0.4), const Color(0xFFFFFFFF));
  }

  static void _cart(Canvas c, Offset at, double w, LabCompProps p) {
    final double h = w * 0.36;
    final Color col = p.c('color', const Color(0xFF3B82F6));
    final Rect body = Rect.fromCenter(center: at - Offset(0, h * 0.15), width: w, height: h * 0.7);
    final double wr = h * 0.28;
    final double roll = p.n('roll', 0);
    _shadow(c, Rect.fromCenter(center: Offset(at.dx, body.bottom + wr * 2), width: w, height: 6), opacity: 0.22);
    c.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(5)), Paint()..shader = ui.Gradient.linear(body.topCenter, body.bottomCenter, [_mix(col, const Color(0xFFFFFFFF), 0.25), col, _mix(col, const Color(0xFF000000), 0.3)], const [0, 0.5, 1]));
    for (final double fx in const [-0.3, 0.3]) {
      final Offset wc = Offset(at.dx + w * fx, body.bottom + wr * 0.6);
      c.drawCircle(wc, wr, Paint()..shader = ui.Gradient.radial(wc, wr, const [Color(0xFF64748B), Color(0xFF1F2937)]));
      c.drawCircle(wc, wr * 0.35, Paint()..color = const Color(0xFFCBD5E1));
      c.drawLine(wc, wc + Offset(math.cos(roll), math.sin(roll)) * wr * 0.85, Paint()
        ..color = const Color(0xFFCBD5E1)
        ..strokeWidth = 1.4);
    }
  }

  static void _sun(Canvas c, Offset at, double w, LabCompProps p, double t) {
    final double r = w / 2;
    final double glow = p.n('glow', 1).clamp(0.0, 2.0);
    c.drawCircle(at, r * 2.4, Paint()..shader = ui.Gradient.radial(at, r * 2.4, [const Color(0xFFFDE68A).withOpacity(0.45 * glow), const Color(0x00FDE68A)]));
    final Paint ray = Paint()
      ..color = const Color(0x99FDE047)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 12; i++) {
      final double a = i / 12 * math.pi * 2 + t * 0.2;
      c.drawLine(at + Offset(math.cos(a), math.sin(a)) * r * 1.25, at + Offset(math.cos(a), math.sin(a)) * r * (1.6 + 0.12 * math.sin(t * 3 + i)), ray);
    }
    c.drawCircle(at, r, Paint()..shader = ui.Gradient.radial(at - Offset(r * 0.3, r * 0.3), r * 1.3, const [Color(0xFFFFFBEB), Color(0xFFFDE047), Color(0xFFF59E0B)], const [0, 0.45, 1]));
  }

  static void _label(Canvas c, String s, Offset center, double size, Color color) {
    final TextPainter tp = TextPainter(text: TextSpan(text: s, style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.w600)), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }
}
