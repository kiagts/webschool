// ============================================================================
// PELUKIS LAB DINAMIS
// Menggambar objek resep (garis, bentuk, kurva, pegas, teks, path SVG, gambar,
// komponen realistis, partikel, jejak, grid, sumbu) dari keadaan simulasi.
// Koordinat dunia: titik (0,0) di view.origin, satuan → piksel = view.scale,
// sumbu y ke atas (bawaan). "space": "screen" = pecahan layar (0..1) & piksel.
// ============================================================================

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/lab_scene_format.dart';

import 'lab_scene_assets.dart';
import 'lab_scene_components.dart';
import 'lab_scene_sim.dart';
import 'lab_svg_path.dart';

/// Pegangan seret yang terlihat di layar (diisi saat menggambar).
class LabHandle {
  final LabDrag drag;
  final Offset pos;
  final int repeatSlot;
  final double repeatValue;
  const LabHandle(this.drag, this.pos, this.repeatSlot, this.repeatValue);
}

class _Ctx {
  final double ox, oy, sc;
  final bool yUp;
  const _Ctx(this.ox, this.oy, this.sc, this.yUp);
  double x(double v) => ox + v * sc;
  double y(double v) => yUp ? oy - v * sc : oy + v * sc;
  double rot(double a) => yUp ? -a : a;
}

class LabScenePainter extends CustomPainter {
  final LabSim sim;
  final LabSceneImages images;
  final List<LabHandle> handles;
  final LabHandle? Function()? activeOf;
  final bool hint;

  LabScenePainter({required this.sim, required this.images, required this.handles, required Listenable repaint, this.activeOf, this.hint = true}) : super(repaint: repaint);

  Float64List get s => sim.s;
  LabRecipe get r => sim.r;

  late bool _bgDark;
  late Size _size;

  static bool backgroundIsDark(LabBackground b) {
    switch (b.kind) {
      case 'light':
      case 'paper':
      case 'sky':
        return false;
      case 'color':
      case 'gradient':
        return b.colors.isEmpty || Color(b.colors.first).computeLuminance() < 0.45;
      default:
        return true;
    }
  }

  /// ui.Gradient butuh posisi warna bila warnanya lebih dari 2.
  static List<double>? _even(int n) => n <= 2 ? null : [for (int i = 0; i < n; i++) i / (n - 1)];

  Color get _ink => _bgDark ? const Color(0xFFE5E9F0) : const Color(0xFF1F2937);

  @override
  void paint(Canvas canvas, Size size) {
    _size = size;
    // ukuran panggung baru & belum berjalan → nilai awal dihitung ulang dengan ukuran sebenarnya
    if (sim.setViewport(size.width, size.height) && sim.t == 0) sim.reset();
    _bgDark = backgroundIsDark(r.background);
    handles.clear();
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _background(canvas, size);
    final _Ctx ctx = _Ctx(size.width * r.view.ox, size.height * r.view.oy, sim.scale, r.view.yUp);
    _errors.clear();
    _items(canvas, r.draw, ctx);
    if (hint) _handles(canvas);
    if (_errors.isNotEmpty) _paintErrors(canvas, size);
    canvas.restore();
  }

  // ------------------------------------------------------------------ objek gagal digambar
  /// Satu objek gagal → dilewati (objek lain tetap tampil) dan pesannya ditampilkan di panggung.
  final List<String> _errors = <String>[];
  static final Set<String> _logged = <String>{};

  void _fail(LabDraw d, Object e) {
    final String msg = 'objek #${d.id} (${d.kind}${d.name.isNotEmpty ? ' ${d.name}' : ''}): $e';
    if (_errors.length < 4 && !_errors.contains(msg)) _errors.add(msg);
    if (_logged.add(msg)) debugPrint('LabScene gagal menggambar $msg');
  }

  void _paintErrors(Canvas c, Size size) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: _errors.join('\n'), style: const TextStyle(fontSize: 10.5, color: Color(0xFFFECACA), height: 1.3)),
      textDirection: TextDirection.ltr,
      maxLines: 8,
      ellipsis: '…',
    )..layout(maxWidth: size.width - 24);
    final Rect box = Rect.fromLTWH(8, size.height - tp.height - 18, tp.width + 16, tp.height + 10);
    c.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), Paint()..color = const Color(0xD97F1D1D));
    tp.paint(c, Offset(box.left + 8, box.top + 5));
  }

  // ------------------------------------------------------------------ latar
  void _background(Canvas c, Size sz) {
    final Rect all = Offset.zero & sz;
    final LabBackground b = r.background;
    switch (b.kind) {
      case 'light':
        c.drawRect(all, Paint()..shader = ui.Gradient.linear(all.topCenter, all.bottomCenter, const [Color(0xFFF8FAFC), Color(0xFFEEF2F7)]));
        break;
      case 'paper':
        c.drawRect(all, Paint()..color = const Color(0xFFFFFDF7));
        final Paint g = Paint()
          ..color = const Color(0x140EA5E9)
          ..strokeWidth = 1;
        for (double x = 0; x < sz.width; x += 20) {
          c.drawLine(Offset(x, 0), Offset(x, sz.height), g);
        }
        for (double y = 0; y < sz.height; y += 20) {
          c.drawLine(Offset(0, y), Offset(sz.width, y), g);
        }
        break;
      case 'sky':
        c.drawRect(all, Paint()..shader = ui.Gradient.linear(all.topCenter, all.bottomCenter, const [Color(0xFF7DD3FC), Color(0xFFE0F2FE)]));
        break;
      case 'dark':
        c.drawRect(all, Paint()..shader = ui.Gradient.linear(all.topCenter, all.bottomCenter, const [Color(0xFF111827), Color(0xFF0B1120)]));
        break;
      case 'color':
        c.drawRect(all, Paint()..color = Color(b.colors.first));
        break;
      case 'gradient':
        if (b.colors.length < 2) {
          c.drawRect(all, Paint()..color = Color(b.colors.isEmpty ? 0xFF0F172A : b.colors.first));
        } else {
          c.drawRect(all, Paint()..shader = ui.Gradient.linear(all.topCenter, all.bottomCenter, [for (final int x in b.colors) Color(x)], _even(b.colors.length)));
        }
        break;
      case 'image':
        c.drawRect(all, Paint()..color = const Color(0xFF0F172A));
        final ui.Image? img = images[b.src];
        if (img != null) {
          final Size isz = Size(img.width.toDouble(), img.height.toDouble());
          final FittedSizes fs = applyBoxFit(BoxFit.cover, isz, sz);
          final Rect src = Alignment.center.inscribe(fs.source, Offset.zero & isz);
          c.drawImageRect(img, src, all, Paint()..filterQuality = FilterQuality.medium);
        }
        break;
      default: // lab: ruang gelap lembut dengan cahaya dari atas
        c.drawRect(all, Paint()..shader = ui.Gradient.linear(all.topCenter, all.bottomCenter, const [Color(0xFF1E293B), Color(0xFF111827)]));
        c.drawCircle(Offset(sz.width * 0.5, -sz.height * 0.2), sz.longestSide * 0.8, Paint()..shader = ui.Gradient.radial(Offset(sz.width * 0.5, -sz.height * 0.2), sz.longestSide * 0.8, const [Color(0x1A93C5FD), Color(0x0093C5FD)]));
    }
  }

  // ------------------------------------------------------------------ objek
  void _items(Canvas c, List<LabDraw> list, _Ctx ctx) {
    for (final LabDraw d in list) {
      if (d.repeat != null && d.repeatSlot >= 0) {
        final double rn = d.repeat!(s);
        final int n = rn.isFinite ? rn.round().clamp(0, LabScene.maxRepeat) : 0;
        final double saved = s[d.repeatSlot];
        for (int i = 0; i < n; i++) {
          s[d.repeatSlot] = i.toDouble();
          _safe(c, d, ctx);
        }
        s[d.repeatSlot] = saved;
      } else {
        _safe(c, d, ctx);
      }
    }
  }

  void _safe(Canvas c, LabDraw d, _Ctx ctx) {
    final int depth = c.getSaveCount();
    try {
      _one(c, d, ctx);
    } catch (e) {
      c.restoreToCount(depth);
      _fail(d, e);
    }
  }

  Offset _pt(LabPoint p, _Ctx ctx, bool screen) => screen ? Offset(p.x(s) * _size.width, p.y(s) * _size.height) : Offset(ctx.x(p.x(s)), ctx.y(p.y(s)));
  double _len(double v, _Ctx ctx, bool screen) => screen ? v : v * ctx.sc;

  Color _color(LabColor? c, Color d) => c == null ? d : Color(c.eval(s));

  Paint? _fillPaint(LabDraw d, Rect bounds) {
    final LabPaint? f = d.fill;
    if (f == null) return null;
    final Paint p = Paint();
    if (f.kind == 'solid') {
      p.color = _color(f.color, _ink);
    } else if (f.kind == 'linear') {
      final double a = f.angle * math.pi / 180;
      final Offset dir = Offset(math.cos(a), math.sin(a));
      final double half = (bounds.width * dir.dx.abs() + bounds.height * dir.dy.abs()) / 2;
      if (f.stops.length < 2) {
        p.color = f.stops.isEmpty ? _ink : Color(f.stops.first.eval(s));
        return p;
      }
      p.shader = ui.Gradient.linear(bounds.center - dir * half, bounds.center + dir * half, [for (final LabColor x in f.stops) Color(x.eval(s))], _even(f.stops.length));
    } else {
      if (f.stops.length < 2) {
        p.color = f.stops.isEmpty ? _ink : Color(f.stops.first.eval(s));
        return p;
      }
      p.shader = ui.Gradient.radial(bounds.center, math.max(1, bounds.longestSide / 2), [for (final LabColor x in f.stops) Color(x.eval(s))], _even(f.stops.length));
    }
    return p;
  }

  Paint _strokePaint(LabDraw d, {Color? fallback}) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = d.val('width', s, 2)
    ..strokeCap = d.cap == 'butt' ? StrokeCap.butt : (d.cap == 'square' ? StrokeCap.square : StrokeCap.round)
    ..strokeJoin = StrokeJoin.round
    ..color = _color(d.stroke, fallback ?? _ink);

  void _draw(Canvas c, Path path, Paint p, List<double> dash) {
    if (dash.length < 2 || p.style != PaintingStyle.stroke) {
      c.drawPath(path, p);
      return;
    }
    for (final ui.PathMetric m in path.computeMetrics()) {
      double dd = 0;
      int k = 0;
      while (dd < m.length) {
        final double len = math.max(0.5, dash[k % dash.length]);
        if (k.isEven) c.drawPath(m.extractPath(dd, math.min(m.length, dd + len)), p);
        dd += len;
        k++;
      }
    }
  }

  /// Bayangan & bahan (sphere, metal, glass, wood, soft).
  void _shaded(Canvas c, LabDraw d, Path shape, Rect b, Paint? fill) {
    if (d.shadow) {
      c.drawPath(
          shape.shift(const Offset(2, 3)),
          Paint()
            ..color = const Color(0x55000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    }
    if (fill != null) {
      final Color base = fill.shader == null ? fill.color : _ink;
      switch (d.shade) {
        case 'sphere':
          c.drawPath(shape, Paint()..shader = ui.Gradient.radial(b.center - Offset(b.width * 0.18, b.height * 0.2), math.max(1, b.longestSide * 0.7), [Color.alphaBlend(const Color(0xFFFFFFFF).withOpacity(0.55), base), base, Color.alphaBlend(const Color(0xFF000000).withOpacity(0.45), base)], const [0, 0.5, 1]));
          break;
        case 'metal':
          c.drawPath(shape, Paint()..shader = ui.Gradient.linear(b.topLeft, b.bottomRight, [Color.alphaBlend(const Color(0xFF000000).withOpacity(0.25), base), Color.alphaBlend(const Color(0xFFFFFFFF).withOpacity(0.55), base), base, Color.alphaBlend(const Color(0xFF000000).withOpacity(0.35), base)], const [0, 0.3, 0.6, 1]));
          break;
        case 'glass':
          c.drawPath(shape, Paint()..color = base.withOpacity(base.opacity * 0.35));
          c.drawPath(
              shape,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.4
                ..color = const Color(0xAAE2E8F0));
          c.save();
          c.clipPath(shape);
          c.drawRect(Rect.fromLTWH(b.left + b.width * 0.12, b.top, b.width * 0.08, b.height), Paint()..color = const Color(0x33FFFFFF));
          c.restore();
          break;
        case 'wood':
          c.drawPath(shape, Paint()..shader = ui.Gradient.linear(b.topCenter, b.bottomCenter, [Color.alphaBlend(const Color(0xFFFFFFFF).withOpacity(0.15), base), base, Color.alphaBlend(const Color(0xFF000000).withOpacity(0.25), base)], const [0, 0.5, 1]));
          c.save();
          c.clipPath(shape);
          final Paint grain = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..color = const Color(0x33000000);
          for (double y = b.top + 5; y < b.bottom; y += 6) {
            c.drawPath(Path()
              ..moveTo(b.left, y)
              ..cubicTo(b.left + b.width * 0.3, y - 2, b.left + b.width * 0.6, y + 2, b.right, y - 1), grain);
          }
          c.restore();
          break;
        case 'soft':
          c.drawPath(shape, Paint()..shader = ui.Gradient.linear(b.topCenter, b.bottomCenter, [Color.alphaBlend(const Color(0xFFFFFFFF).withOpacity(0.22), base), Color.alphaBlend(const Color(0xFF000000).withOpacity(0.12), base)]));
          break;
        default:
          c.drawPath(shape, fill);
      }
    }
    if (d.stroke != null) _draw(c, shape, _strokePaint(d), d.dash);
  }

  void _one(Canvas c, LabDraw d, _Ctx ctx) {
    if (d.show != null && d.show!(s) == 0) return;
    final double op = d.opacity == null ? 1 : d.opacity!(s).clamp(0.0, 1.0);
    if (op <= 0.003) return;
    final bool layer = op < 0.995;
    if (layer) c.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, op));
    final bool sc = d.screen;
    switch (d.kind) {
      case 'group':
        final Offset at = d.p['at'] != null ? _pt(d.p['at']!, ctx, sc) : Offset(ctx.ox, ctx.oy);
        c.save();
        c.translate(at.dx, at.dy);
        c.rotate(ctx.rot(d.val('rotate', s, 0)));
        final double k = d.val('scale', s, 1);
        c.scale(k);
        _items(c, d.children, _Ctx(0, 0, ctx.sc, ctx.yUp));
        c.restore();
        break;
      case 'line':
        final LabPoint? a = d.p['from'], b = d.p['to'];
        if (a == null || b == null) break;
        final Offset p1 = _pt(a, ctx, sc), p2 = _pt(b, ctx, sc);
        _draw(c, Path()
          ..moveTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy), _strokePaint(d), d.dash);
        _hit(d, p2, ctx, sc);
        break;
      case 'arrow':
        _arrow(c, d, ctx, sc);
        break;
      case 'circle':
        final Offset at = d.p['at'] != null ? _pt(d.p['at']!, ctx, sc) : Offset(ctx.ox, ctx.oy);
        final double rr = math.max(0.0, _len(d.val('r', s, 0.1), ctx, sc));
        final Rect b = Rect.fromCircle(center: at, radius: rr);
        _shaded(c, d, Path()..addOval(b), b, _fillPaint(d, b) ?? (d.stroke == null ? (Paint()..color = _ink) : null));
        _hit(d, at, ctx, sc);
        break;
      case 'rect':
        _rect(c, d, ctx, sc);
        break;
      case 'polygon':
        if (d.points.length < 2) break;
        final Path path = Path();
        for (int i = 0; i < d.points.length; i++) {
          final Offset q = _pt(d.points[i], ctx, sc);
          if (i == 0) {
            path.moveTo(q.dx, q.dy);
          } else {
            path.lineTo(q.dx, q.dy);
          }
        }
        if (d.closed) path.close();
        final Rect b = path.getBounds();
        _shaded(c, d, path, b, d.closed ? _fillPaint(d, b) : null);
        if (!d.closed && d.stroke == null) _draw(c, path, _strokePaint(d), d.dash);
        break;
      case 'curve':
        _curve(c, d, ctx, sc);
        break;
      case 'spring':
        _spring(c, d, ctx, sc);
        break;
      case 'arc':
        final Offset at = d.p['at'] != null ? _pt(d.p['at']!, ctx, sc) : Offset(ctx.ox, ctx.oy);
        final double rr = _len(d.val('r', s, 0.2), ctx, sc);
        final double a0 = d.val('from', s, 0), a1 = d.val('to', s, math.pi / 2);
        final Rect b = Rect.fromCircle(center: at, radius: rr);
        final double st = sc ? a0 : ctx.rot(a0), sw = sc ? (a1 - a0) : ctx.rot(a1 - a0);
        final Paint? fp = _fillPaint(d, b);
        if (fp != null) c.drawArc(b, st, sw, true, fp);
        if (d.stroke != null || fp == null) c.drawArc(b, st, sw, false, _strokePaint(d));
        break;
      case 'text':
        _text(c, d, ctx, sc);
        break;
      case 'path':
        _path(c, d, ctx, sc);
        break;
      case 'image':
      case 'svg':
        _image(c, d, ctx, sc);
        break;
      case 'component':
        final Offset at = d.p['at'] != null ? _pt(d.p['at']!, ctx, sc) : Offset(ctx.ox, ctx.oy);
        final double w = _len(d.val('size', s, 0.5), ctx, sc);
        final double rot = d.val('rotate', s, 0);
        if (rot != 0) {
          c.save();
          c.translate(at.dx, at.dy);
          c.rotate(sc ? rot : ctx.rot(rot));
          LabComponents.paint(d.name, c, Offset.zero, w, LabCompProps(d.props, s), sim.t);
          c.restore();
        } else {
          LabComponents.paint(d.name, c, at, w, LabCompProps(d.props, s), sim.t);
        }
        _hit(d, at, ctx, sc);
        break;
      case 'particles':
        _particles(c, d, ctx, sc);
        break;
      case 'trail':
        _trail(c, d, ctx, sc);
        break;
      case 'grid':
        _grid(c, d, ctx, false);
        break;
      case 'axes':
        _grid(c, d, ctx, true);
        break;
    }
    if (layer) c.restore();
  }

  void _hit(LabDraw d, Offset pos, _Ctx ctx, bool sc) {
    final LabDrag? dr = d.drag;
    if (dr == null) return;
    final Offset p = dr.handle != null ? _pt(dr.handle!, ctx, sc) : pos;
    handles.add(LabHandle(dr, p, d.repeatSlot, d.repeatSlot >= 0 ? s[d.repeatSlot] : 0));
  }

  void _handles(Canvas c) {
    final LabHandle? active = activeOf?.call();
    for (final LabHandle h in handles) {
      final bool on = identical(active?.drag, h.drag) && active?.repeatValue == h.repeatValue;
      c.drawCircle(h.pos, on ? 22 : 15, Paint()..color = const Color(0xFFFFFFFF).withOpacity(on ? 0.18 : 0.08));
      c.drawCircle(
          h.pos,
          on ? 22 : 15,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = const Color(0xFFFFFFFF).withOpacity(on ? 0.6 : 0.25));
    }
  }

  void _arrow(Canvas c, LabDraw d, _Ctx ctx, bool sc) {
    Offset p1, p2;
    if (d.p['vec'] != null) {
      p1 = d.p['at'] != null ? _pt(d.p['at']!, ctx, sc) : Offset(ctx.ox, ctx.oy);
      final LabPoint vec = d.p['vec']!;
      final double k = d.val('k', s, 1); // pengali panjang vektor
      p2 = p1 + Offset(_len(vec.x(s) * k, ctx, sc), sc || !ctx.yUp ? _len(vec.y(s) * k, ctx, sc) : -_len(vec.y(s) * k, ctx, sc));
    } else {
      final LabPoint? to = d.p['to'];
      if (to == null) return;
      p1 = d.p['from'] != null ? _pt(d.p['from']!, ctx, sc) : Offset(ctx.ox, ctx.oy);
      p2 = _pt(to, ctx, sc);
    }
    final Offset v = p2 - p1;
    final double len = v.distance;
    if (len < 0.5) return;
    final Paint sp = _strokePaint(d, fallback: const Color(0xFFF59E0B));
    final double head = math.min(d.val('head', s, 10), len * 0.6);
    final Offset u = v / len;
    final Offset base = p2 - u * head * 0.85;
    _draw(c, Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(base.dx, base.dy), sp, d.dash);
    final Offset nrm = Offset(-u.dy, u.dx);
    c.drawPath(
        Path()
          ..moveTo(p2.dx, p2.dy)
          ..lineTo(p2.dx - u.dx * head + nrm.dx * head * 0.5, p2.dy - u.dy * head + nrm.dy * head * 0.5)
          ..lineTo(p2.dx - u.dx * head - nrm.dx * head * 0.5, p2.dy - u.dy * head - nrm.dy * head * 0.5)
          ..close(),
        Paint()..color = sp.color);
    if (d.text != null) {
      final String txt = d.text!.eval(s, sim.choiceLabel);
      _label(c, txt, p2 + u * 12 + nrm * 2, d.val('size', s, 11.5), sp.color, d.bold, TextAlign.center, null);
    }
    _hit(d, p2, ctx, sc);
  }

  void _rect(Canvas c, LabDraw d, _Ctx ctx, bool sc) {
    Rect b;
    Offset center;
    if (d.p['from'] != null && d.p['to'] != null) {
      b = Rect.fromPoints(_pt(d.p['from']!, ctx, sc), _pt(d.p['to']!, ctx, sc));
      center = b.center;
    } else {
      center = d.p['at'] != null ? _pt(d.p['at']!, ctx, sc) : Offset(ctx.ox, ctx.oy);
      final double w = _len(d.val('w', s, 0.5), ctx, sc).abs(), h = _len(d.val('h', s, 0.3), ctx, sc).abs();
      // jangkar (arah layar): [0.5, 0.5] = tengah di "at", [0.5, 1] = sisi bawah di "at"
      b = Rect.fromLTWH(center.dx - w * d.anchor[0], center.dy - h * d.anchor[1], w, h);
      center = b.center;
    }
    final double rr = _len(d.val('r', s, 0), ctx, sc);
    final double rot = d.val('rotate', s, 0);
    if (rot != 0) {
      c.save();
      c.translate(center.dx, center.dy);
      c.rotate(sc ? rot : ctx.rot(rot));
      c.translate(-center.dx, -center.dy);
    }
    final Path shape = Path()..addRRect(RRect.fromRectAndRadius(b, Radius.circular(rr)));
    _shaded(c, d, shape, b, _fillPaint(d, b) ?? (d.stroke == null ? (Paint()..color = _ink) : null));
    if (rot != 0) c.restore();
    _hit(d, center, ctx, sc);
  }

  void _curve(Canvas c, LabDraw d, _Ctx ctx, bool sc) {
    final int slot = d.curveSlot;
    if (slot < 0) return;
    final double u0 = d.val('u0', s, 0), u1 = d.val('u1', s, 1);
    final int n = d.val('n', s, 120).round().clamp(2, 800);
    final double saved = s[slot];
    final LabFn? fx = d.n['x'], fy = d.n['y'];
    final Path path = Path();
    bool pen = false;
    for (int i = 0; i <= n; i++) {
      final double u = u0 + (u1 - u0) * i / n;
      s[slot] = u;
      final double x = fx == null ? u : fx(s);
      final double y = fy == null ? 0 : fy(s);
      if (!x.isFinite || !y.isFinite || y.abs() > 1e6) {
        pen = false;
        continue;
      }
      final Offset q = sc ? Offset(x * _size.width, y * _size.height) : Offset(ctx.x(x), ctx.y(y));
      if (!pen) {
        path.moveTo(q.dx, q.dy);
        pen = true;
      } else {
        path.lineTo(q.dx, q.dy);
      }
    }
    s[slot] = saved;
    final Paint? fp = _fillPaint(d, path.getBounds());
    if (fp != null) c.drawPath(path, fp);
    if (d.stroke != null || fp == null) _draw(c, path, _strokePaint(d, fallback: const Color(0xFF38BDF8)), d.dash);
  }

  void _spring(Canvas c, LabDraw d, _Ctx ctx, bool sc) {
    final Offset a = _pt(d.p['from']!, ctx, sc), b = _pt(d.p['to']!, ctx, sc);
    final Offset v = b - a;
    final double len = v.distance;
    if (len < 1) return;
    final Offset u = v / len, nrm = Offset(-u.dy, u.dx);
    final int coils = d.val('coils', s, 10).round().clamp(2, 60);
    final double amp = _len(d.val('amp', s, 0.08), ctx, sc);
    final double lead = math.min(len * 0.1, 14);
    final Path path = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(a.dx + u.dx * lead, a.dy + u.dy * lead);
    final double body = len - lead * 2;
    final int pts = coils * 2;
    for (int i = 1; i < pts; i++) {
      final Offset q = a + u * (lead + body * i / pts) + nrm * (i.isEven ? -amp : amp);
      path.lineTo(q.dx, q.dy);
    }
    path
      ..lineTo(b.dx - u.dx * lead, b.dy - u.dy * lead)
      ..lineTo(b.dx, b.dy);
    final Paint sp = _strokePaint(d, fallback: const Color(0xFFCBD5E1));
    // kilau logam: garis gelap lalu garis terang tipis di atasnya
    c.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = sp.strokeWidth + 1.2
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0x66000000));
    c.drawPath(path, sp);
    _hit(d, b, ctx, sc);
  }

  void _text(Canvas c, LabDraw d, _Ctx ctx, bool sc) {
    final LabText? t = d.text;
    if (t == null) return;
    final Offset at = d.p['at'] != null ? _pt(d.p['at']!, ctx, sc) : Offset(ctx.ox, ctx.oy);
    final String txt = t.eval(s, sim.choiceLabel);
    if (txt.isEmpty) return;
    final TextAlign al = d.align == 'left' ? TextAlign.left : (d.align == 'right' ? TextAlign.right : TextAlign.center);
    final Object? bg = d.props['bg'];
    final double rot = d.val('rotate', s, 0);
    if (rot != 0) {
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(sc ? rot : ctx.rot(rot));
      _label(c, txt, Offset.zero, d.val('size', s, 13), _color(d.stroke, _ink), d.bold, al, bg is LabColor ? Color(bg.eval(s)) : null);
      c.restore();
    } else {
      _label(c, txt, at, d.val('size', s, 13), _color(d.stroke, _ink), d.bold, al, bg is LabColor ? Color(bg.eval(s)) : null);
    }
    _hit(d, at, ctx, sc);
  }

  void _label(Canvas c, String txt, Offset at, double size, Color color, bool bold, TextAlign al, Color? bg) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: txt, style: TextStyle(fontSize: size.clamp(6.0, 64.0), color: color, fontWeight: bold ? FontWeight.w600 : FontWeight.w400, height: 1.2)),
      textDirection: TextDirection.ltr,
      textAlign: al,
      maxLines: 4,
    )..layout(maxWidth: math.max(40, _size.width * 0.6));
    final double x = al == TextAlign.left ? at.dx : (al == TextAlign.right ? at.dx - tp.width : at.dx - tp.width / 2);
    final Offset o = Offset(x, at.dy - tp.height / 2);
    if (bg != null) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 7, o.dy - 3, tp.width + 14, tp.height + 6), const Radius.circular(8)), Paint()..color = bg);
    }
    tp.paint(c, o);
  }

  void _path(Canvas c, LabDraw d, _Ctx ctx, bool sc) {
    final Path? raw = LabSvgPath.of(d.d);
    if (raw == null) return;
    final Rect bb = raw.getBounds();
    if (bb.width <= 0 && bb.height <= 0) return;
    final Offset at = d.p['at'] != null ? _pt(d.p['at']!, ctx, sc) : Offset(ctx.ox, ctx.oy);
    final double w = _len(d.val('size', s, 1), ctx, sc);
    final double k = w / math.max(1e-6, bb.width > 0 ? bb.width : bb.height);
    final double rot = d.val('rotate', s, 0);
    c.save();
    c.translate(at.dx, at.dy);
    if (rot != 0) c.rotate(sc ? rot : ctx.rot(rot));
    if (d.flipX) c.scale(-1, 1);
    c.scale(k);
    c.translate(-(bb.left + bb.width * d.anchor[0]), -(bb.top + bb.height * d.anchor[1]));
    final Paint? fp = _fillPaint(d, bb);
    if (d.shadow) {
      c.drawPath(
          raw.shift(Offset(2 / k, 3 / k)),
          Paint()
            ..color = const Color(0x55000000)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 / k));
    }
    if (fp != null) c.drawPath(raw, fp);
    if (d.stroke != null || fp == null) {
      final Paint sp = _strokePaint(d);
      sp.strokeWidth = sp.strokeWidth / k;
      c.drawPath(raw, sp);
    }
    c.restore();
    _hit(d, at, ctx, sc);
  }

  void _image(Canvas c, LabDraw d, _Ctx ctx, bool sc) {
    final ui.Image? img = images[d.src];
    final Offset at = d.p['at'] != null ? _pt(d.p['at']!, ctx, sc) : Offset(ctx.ox, ctx.oy);
    _hit(d, at, ctx, sc);
    if (img == null) return;
    // sprite sheet
    double sx = 0, sy = 0, sw = img.width.toDouble(), sh = img.height.toDouble();
    if (d.n.containsKey('f_cols')) {
      final int cols = d.val('f_cols', s, 1).round().clamp(1, 64), rows = d.val('f_rows', s, 1).round().clamp(1, 64);
      final int count = d.val('f_count', s, (cols * rows).toDouble()).round().clamp(1, cols * rows);
      int f = d.val('f_index', s, 0).floor() % count;
      if (f < 0) f += count;
      sw = img.width / cols;
      sh = img.height / rows;
      sx = (f % cols) * sw;
      sy = (f ~/ cols) * sh;
    }
    final double w = _len(d.val('size', s, 1), ctx, sc);
    final double h = d.n.containsKey('h') ? _len(d.val('h', s, 1), ctx, sc) : w * sh / math.max(1, sw);
    Rect src = Rect.fromLTWH(sx, sy, sw, sh);
    Rect dst = Rect.fromLTWH(-w * d.anchor[0], -h * d.anchor[1], w, h);
    if (d.n.containsKey('clip0')) {
      final double x0 = d.val('clip0', s, 0).clamp(0.0, 1.0), y0 = d.val('clip1', s, 0).clamp(0.0, 1.0);
      final double x1 = d.val('clip2', s, 1).clamp(0.0, 1.0), y1 = d.val('clip3', s, 1).clamp(0.0, 1.0);
      if (x1 <= x0 || y1 <= y0) return;
      src = Rect.fromLTRB(sx + sw * x0, sy + sh * y0, sx + sw * x1, sy + sh * y1);
      dst = Rect.fromLTRB(dst.left + w * x0, dst.top + h * y0, dst.left + w * x1, dst.top + h * y1);
    }
    final double rot = d.val('rotate', s, 0);
    c.save();
    c.translate(at.dx, at.dy);
    if (rot != 0) c.rotate(sc ? rot : ctx.rot(rot));
    if (d.flipX) c.scale(-1, 1);
    if (d.shadow) {
      c.drawRRect(
          RRect.fromRectAndRadius(dst.shift(const Offset(2, 4)).deflate(w * 0.04), Radius.circular(w * 0.1)),
          Paint()
            ..color = const Color(0x44000000)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    }
    final Paint ip = Paint()..filterQuality = FilterQuality.medium;
    if (d.stroke != null) ip.colorFilter = ColorFilter.mode(_color(d.stroke, const Color(0xFFFFFFFF)), BlendMode.modulate);
    c.drawImageRect(img, src, dst, ip);
    c.restore();
  }

  void _particles(Canvas c, LabDraw d, _Ctx ctx, bool sc) {
    final LabEmitter? e = d.emitter;
    final List<LabParticle>? list = sim.particles[d.id];
    if (e == null || list == null || list.isEmpty) return;
    final double s0 = e.size(s), s1 = e.sizeEnd(s);
    final Color c0 = _color(e.color, const Color(0xCCFFFFFF));
    final Color c1 = e.colorEnd == null ? c0 : _color(e.colorEnd, c0);
    final ui.Image? img = e.src.isEmpty ? null : images[e.src];
    final Paint p = Paint();
    for (final LabParticle q in list) {
      final double f = (q.age / q.life).clamp(0.0, 1.0);
      final double fade = f < 0.1 ? f / 0.1 : 1 - (f - 0.1) / 0.9;
      final Color col = Color.alphaBlend(c1.withOpacity(c1.opacity * f), c0.withOpacity(c0.opacity * (1 - f)));
      final double size = (s0 + (s1 - s0) * f) * (0.75 + 0.5 * q.seed);
      final Offset o = sc ? Offset(q.x * _size.width, q.y * _size.height) : Offset(ctx.x(q.x), ctx.y(q.y));
      final double a = (col.opacity * fade).clamp(0.0, 1.0);
      if (img != null) {
        c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), Rect.fromCenter(center: o, width: size * 2, height: size * 2), Paint()..color = Color.fromRGBO(255, 255, 255, a));
        continue;
      }
      switch (e.shape) {
        case 'square':
          p
            ..style = PaintingStyle.fill
            ..maskFilter = null
            ..color = col.withOpacity(a);
          c.drawRect(Rect.fromCenter(center: o, width: size, height: size), p);
          break;
        case 'bubble':
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..maskFilter = null
            ..color = col.withOpacity(a);
          c.drawCircle(o, size, p);
          c.drawCircle(o - Offset(size * 0.35, size * 0.35), size * 0.25, Paint()..color = const Color(0xFFFFFFFF).withOpacity(a * 0.7));
          break;
        case 'spark':
          final Offset v = Offset(q.vx, ctx.yUp && !sc ? -q.vy : q.vy);
          final double vl = math.max(1e-6, v.distance);
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1, size * 0.4)
            ..strokeCap = StrokeCap.round
            ..maskFilter = null
            ..color = col.withOpacity(a);
          c.drawLine(o, o - v / vl * size * 2.5, p);
          break;
        case 'smoke':
          p
            ..style = PaintingStyle.fill
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.6)
            ..color = col.withOpacity(a * 0.6);
          c.drawCircle(o, size, p);
          break;
        default:
          p
            ..style = PaintingStyle.fill
            ..maskFilter = null
            ..color = col.withOpacity(a);
          c.drawCircle(o, size, p);
      }
    }
  }

  void _trail(Canvas c, LabDraw d, _Ctx ctx, bool sc) {
    final List<double>? l = sim.trails[d.id];
    if (l == null || l.length < 4) return;
    final Color col = _color(d.stroke, const Color(0xFF38BDF8));
    final double w = d.val('width', s, 2);
    final int n = l.length ~/ 2;
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    Offset prev = sc ? Offset(l[0] * _size.width, l[1] * _size.height) : Offset(ctx.x(l[0]), ctx.y(l[1]));
    for (int i = 1; i < n; i++) {
      final Offset q = sc ? Offset(l[i * 2] * _size.width, l[i * 2 + 1] * _size.height) : Offset(ctx.x(l[i * 2]), ctx.y(l[i * 2 + 1]));
      final double f = i / n;
      p
        ..strokeWidth = w * (0.3 + 0.7 * f)
        ..color = col.withOpacity(col.opacity * f);
      c.drawLine(prev, q, p);
      prev = q;
    }
  }

  void _grid(Canvas c, LabDraw d, _Ctx ctx, bool axes) {
    final double step = d.val('step', s, 1);
    if (step <= 0 || ctx.sc * step < 4) return;
    final Color col = _color(d.stroke, _bgDark ? const Color(0x1FFFFFFF) : const Color(0x1A0F172A));
    final double x0 = (0 - ctx.ox) / ctx.sc, x1 = (_size.width - ctx.ox) / ctx.sc;
    double ya = (ctx.oy - 0) / ctx.sc, yb = (ctx.oy - _size.height) / ctx.sc;
    if (!ctx.yUp) {
      ya = -ya;
      yb = -yb;
    }
    final double y0 = math.min(ya, yb), y1 = math.max(ya, yb);
    final Paint p = Paint()
      ..color = col
      ..strokeWidth = 1;
    if (!axes) {
      final int major = d.val('major', s, 0).round();
      final Paint pm = Paint()
        ..color = col.withOpacity(math.min(1.0, col.opacity * 2.2))
        ..strokeWidth = 1;
      for (double x = (x0 / step).floor() * step; x <= x1; x += step) {
        final bool mj = major > 0 && ((x / step).round() % major == 0);
        c.drawLine(Offset(ctx.x(x), 0), Offset(ctx.x(x), _size.height), mj ? pm : p);
      }
      for (double y = (y0 / step).floor() * step; y <= y1; y += step) {
        final bool mj = major > 0 && ((y / step).round() % major == 0);
        c.drawLine(Offset(0, ctx.y(y)), Offset(_size.width, ctx.y(y)), mj ? pm : p);
      }
      return;
    }
    // sumbu x & y lewat (0,0) dengan angka
    final Paint ax = Paint()
      ..color = _color(d.stroke, _bgDark ? const Color(0x99E2E8F0) : const Color(0x991F2937))
      ..strokeWidth = 1.2;
    c.drawLine(Offset(0, ctx.y(0)), Offset(_size.width, ctx.y(0)), ax);
    c.drawLine(Offset(ctx.x(0), 0), Offset(ctx.x(0), _size.height), ax);
    final bool labels = d.val('labels', s, 1) != 0;
    final double fs = d.val('size', s, 10);
    final int dec = step >= 1 ? 0 : (step >= 0.1 ? 1 : 2);
    for (double x = (x0 / step).floor() * step; x <= x1; x += step) {
      if (x.abs() < step * 0.01) continue;
      c.drawLine(Offset(ctx.x(x), ctx.y(0) - 3), Offset(ctx.x(x), ctx.y(0) + 3), ax);
      if (labels) _label(c, LabScene.format(x, dec), Offset(ctx.x(x), ctx.y(0) + fs + 2), fs, ax.color, false, TextAlign.center, null);
    }
    for (double y = (y0 / step).floor() * step; y <= y1; y += step) {
      if (y.abs() < step * 0.01) continue;
      c.drawLine(Offset(ctx.x(0) - 3, ctx.y(y)), Offset(ctx.x(0) + 3, ctx.y(y)), ax);
      if (labels) _label(c, LabScene.format(y, dec), Offset(ctx.x(0) - 6, ctx.y(y)), fs, ax.color, false, TextAlign.right, null);
    }
  }

  @override
  bool shouldRepaint(covariant LabScenePainter old) => true;
}
