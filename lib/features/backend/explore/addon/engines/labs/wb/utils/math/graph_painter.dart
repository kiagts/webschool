// ============================================================================
// GRAPH PAINTER — penggambar grafik matematika profesional (Flutter)
// ----------------------------------------------------------------------------
// Mendukung: y=f(x), x=f(y), garis tegak, kurva implisit, daerah pertidaksamaan
// (arsiran), polar, parametrik, titik; grid adaptif, sumbu berpanah & berangka,
// serta penanda titik penting (akar, ekstrem, titik belok, potong-y, perpotongan).
// Dipakai untuk pratinjau di panel dan untuk mengekspor gambar ke papan.
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'math_engine.dart';

class GraphLayer {
  final GraphDefinition def;
  final Color color;
  final bool visible;
  const GraphLayer(this.def, this.color, {this.visible = true});
}

class GraphView {
  double xMin, xMax, yMin, yMax;
  GraphView({this.xMin = -10, this.xMax = 10, this.yMin = -7, this.yMax = 7});
  GraphView copy() => GraphView(xMin: xMin, xMax: xMax, yMin: yMin, yMax: yMax);

  /// Samakan skala sumbu x & y sesuai rasio aspek kotak gambar.
  void equalizeAspect(Size size) {
    final double cx = (xMin + xMax) / 2, cy = (yMin + yMax) / 2;
    final double xr = (xMax - xMin);
    final double yr = xr * size.height / size.width;
    yMin = cy - yr / 2;
    yMax = cy + yr / 2;
    xMin = cx - xr / 2;
    xMax = cx + xr / 2;
  }
}

class GraphStyle {
  final Color background;
  final Color grid;
  final Color gridMajor;
  final Color axis;
  final Color text;
  final bool transparent;
  const GraphStyle({required this.background, required this.grid, required this.gridMajor, required this.axis, required this.text, this.transparent = false});

  static const GraphStyle dark = GraphStyle(background: Color(0xFF0B1220), grid: Color(0x14FFFFFF), gridMajor: Color(0x2EFFFFFF), axis: Color(0xCCE2E8F0), text: Color(0xFFCBD5E1));
  static const GraphStyle light = GraphStyle(background: Color(0xFFFFFFFF), grid: Color(0x140F172A), gridMajor: Color(0x290F172A), axis: Color(0xCC0F172A), text: Color(0xFF334155));
  static const GraphStyle chalk = GraphStyle(background: Color(0x00000000), grid: Color(0x14FFFFFF), gridMajor: Color(0x29FFFFFF), axis: Color(0xE6FFFFFF), text: Color(0xFFF1F5F9), transparent: true);
}

class ProGraphRenderer {
  static const List<Color> palette = [Color(0xFF38BDF8), Color(0xFFF87171), Color(0xFF4ADE80), Color(0xFFFBBF24), Color(0xFFC084FC), Color(0xFFF472B6), Color(0xFF2DD4BF), Color(0xFFFB923C)];

  static void paint(Canvas canvas, Size size, List<GraphLayer> layers, GraphView view, {GraphStyle style = GraphStyle.dark, bool keyPoints = true, bool labels = true, MathEnv? env, double lineWidth = 2.4}) {
    final Rect rect = Offset.zero & size;
    if (!style.transparent) {
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12)), Paint()..color = style.background);
    }
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12)));

    final double sx = size.width / (view.xMax - view.xMin);
    final double sy = size.height / (view.yMax - view.yMin);
    Offset toPx(double x, double y) => Offset((x - view.xMin) * sx, (view.yMax - y) * sy);

    _drawGrid(canvas, size, view, style, toPx);

    final MathEnv e = env ?? MathEnv();
    final List<_LabelBox> placed = <_LabelBox>[];
    final List<double Function(double)> explicitFns = <double Function(double)>[];

    for (final GraphLayer layer in layers) {
      if (!layer.visible || !layer.def.isValid) continue;
      final GraphDefinition d = layer.def;
      final Paint stroke = Paint()
        ..color = layer.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = lineWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;

      switch (d.kind) {
        case GraphKind.explicitY:
        case GraphKind.constant:
          final double Function(double) f = d.f!.asFunctionOf('x', e);
          explicitFns.add(f);
          final List<List<MPoint>> segsY = GraphSampler.sampleExplicit(f, view.xMin, view.xMax, view.yMin, view.yMax, samples: (size.width * 1.2).round().clamp(300, 2400).toInt());
          _drawPolylines(canvas, segsY, toPx, stroke);
          if (keyPoints && d.kind == GraphKind.explicitY) {
            final List<KeyPoint> kps = MathNumeric.keyPoints(d.f!, view.xMin, view.xMax, env: e);
            for (final KeyPoint kp in kps.take(14)) {
              if (kp.p.y < view.yMin || kp.p.y > view.yMax) continue;
              _drawKeyPoint(canvas, toPx(kp.p.x, kp.p.y), kp, layer.color, style, placed, labels);
            }
          }
          break;
        case GraphKind.explicitX:
          final double Function(double) g = d.f!.asFunctionOf('y', e);
          final List<List<MPoint>> segsX = GraphSampler.sampleExplicit(g, view.yMin, view.yMax, view.xMin, view.xMax, samples: (size.height * 1.2).round().clamp(300, 2400).toInt());
          _drawPolylines(canvas, segsX.map((sg) => sg.map((p) => MPoint(p.y, p.x)).toList()).toList(), toPx, stroke);
          break;
        case GraphKind.verticalLine:
          final double x0 = d.f!.eval(e);
          if (x0.isFinite) canvas.drawLine(toPx(x0, view.yMin), toPx(x0, view.yMax), stroke);
          break;
        case GraphKind.implicit:
          final MathEnv e2 = e.copy();
          double fxy(double x, double y) {
            e2.x = x;
            e2.y = y;
            return d.f!.root.eval(e2);
          }

          final List<MPoint> segsI = GraphSampler.sampleImplicit(fxy, view.xMin, view.xMax, view.yMin, view.yMax, res: 220);
          for (int i = 0; i + 1 < segsI.length; i += 2) {
            canvas.drawLine(toPx(segsI[i].x, segsI[i].y), toPx(segsI[i + 1].x, segsI[i + 1].y), stroke);
          }
          break;
        case GraphKind.inequality:
          _drawInequality(canvas, size, d, layer.color, view, toPx, e, lineWidth);
          break;
        case GraphKind.polar:
          final double Function(double) r = d.f!.asFunctionOf('theta', e);
          _drawPolylines(canvas, GraphSampler.samplePolar(r, d.tMin, d.tMax), toPx, stroke);
          break;
        case GraphKind.parametric:
          final bool periodic = RegExp(r'sin|cos|tan').hasMatch('${d.fx} ${d.fy}');
          final double t0 = periodic ? 0 : -10, t1 = periodic ? 2 * math.pi : 10;
          _drawPolylines(canvas, GraphSampler.sampleParametric(d.fx!.asFunctionOf('t', e), d.fy!.asFunctionOf('t', e), t0, t1), toPx, stroke);
          break;
        case GraphKind.point:
          final double px = d.fx!.eval(e), py = d.fy!.eval(e);
          if (px.isFinite && py.isFinite) {
            final Offset o = toPx(px, py);
            canvas.drawCircle(o, 5.5, Paint()..color = layer.color);
            canvas.drawCircle(o, 5.5, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = style.transparent ? Colors.white : style.background);
            _labelAt(canvas, '(${MathFormat.smart(px)}, ${MathFormat.smart(py)})', o + const Offset(9, -14), layer.color, style, placed);
          }
          break;
      }
    }

    // perpotongan antar fungsi eksplisit
    if (keyPoints && explicitFns.length >= 2) {
      for (int i = 0; i < explicitFns.length; i++) {
        for (int j = i + 1; j < explicitFns.length; j++) {
          for (final MPoint p in MathNumeric.intersections(explicitFns[i], explicitFns[j], view.xMin, view.xMax).take(8)) {
            if (p.y < view.yMin || p.y > view.yMax) continue;
            _drawKeyPoint(canvas, toPx(p.x, p.y), KeyPoint(p, 'perpotongan'), const Color(0xFFFDE047), style, placed, labels);
          }
        }
      }
    }
    canvas.restore();
  }

  static void _drawPolylines(Canvas canvas, List<List<MPoint>> segs, Offset Function(double, double) toPx, Paint p) {
    for (final List<MPoint> seg in segs) {
      if (seg.length < 2) continue;
      final Path path = Path();
      final Offset first = toPx(seg.first.x, seg.first.y);
      path.moveTo(first.dx, first.dy);
      for (int i = 1; i < seg.length; i++) {
        final Offset o = toPx(seg[i].x, seg[i].y);
        path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(path, p);
    }
  }

  static void _drawInequality(Canvas canvas, Size size, GraphDefinition d, Color color, GraphView view, Offset Function(double, double) toPx, MathEnv e, double lineWidth) {
    final MathEnv e2 = e.copy();
    double F(double x, double y) {
      e2.x = x;
      e2.y = y;
      return d.f!.root.eval(e2);
    }

    final bool greater = d.inequalityOp == '>' || d.inequalityOp == '>=';
    final bool strict = d.inequalityOp == '>' || d.inequalityOp == '<';
    const int cols = 160, rows = 110;
    final double cw = size.width / cols, ch = size.height / rows;
    final Paint fill = Paint()..color = color.withOpacity(0.20);
    final Path region = Path();
    for (int j = 0; j < rows; j++) {
      int runStart = -1;
      for (int i = 0; i <= cols; i++) {
        bool inside = false;
        if (i < cols) {
          final double x = view.xMin + (i + 0.5) / cols * (view.xMax - view.xMin);
          final double y = view.yMax - (j + 0.5) / rows * (view.yMax - view.yMin);
          final double v = F(x, y);
          inside = v.isFinite && (greater ? v > 0 : v < 0);
        }
        if (inside && runStart < 0) runStart = i;
        if (!inside && runStart >= 0) {
          region.addRect(Rect.fromLTWH(runStart * cw, j * ch, (i - runStart) * cw + 0.6, ch + 0.6));
          runStart = -1;
        }
      }
    }
    canvas.drawPath(region, fill);
    final List<MPoint> segs = GraphSampler.sampleImplicit(F, view.xMin, view.xMax, view.yMin, view.yMax, res: 200);
    final Paint edge = Paint()
      ..color = color
      ..strokeWidth = lineWidth
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i + 1 < segs.length; i += 2) {
      final Offset a = toPx(segs[i].x, segs[i].y), b = toPx(segs[i + 1].x, segs[i + 1].y);
      if (strict) {
        // garis putus-putus untuk < dan > (batas tidak termasuk)
        final int k = (a.dx * 0.13 + a.dy * 0.07).floor();
        if (k.isEven) canvas.drawLine(a, b, edge);
      } else {
        canvas.drawLine(a, b, edge);
      }
    }
  }

  static void _drawGrid(Canvas canvas, Size size, GraphView v, GraphStyle style, Offset Function(double, double) toPx) {
    final double stepX = GraphSampler.niceStep(v.xMax - v.xMin, targetTicks: (size.width / 70).round().clamp(4, 20).toInt());
    final double stepY = GraphSampler.niceStep(v.yMax - v.yMin, targetTicks: (size.height / 60).round().clamp(4, 16).toInt());
    final Paint minor = Paint()
      ..color = style.grid
      ..strokeWidth = 1;
    final Paint major = Paint()
      ..color = style.gridMajor
      ..strokeWidth = 1;
    // grid halus (1/5 langkah)
    for (double x = (v.xMin / (stepX / 5)).floorToDouble() * (stepX / 5); x <= v.xMax; x += stepX / 5) {
      final double px = toPx(x, 0).dx;
      canvas.drawLine(Offset(px, 0), Offset(px, size.height), minor);
    }
    for (double y = (v.yMin / (stepY / 5)).floorToDouble() * (stepY / 5); y <= v.yMax; y += stepY / 5) {
      final double py = toPx(0, y).dy;
      canvas.drawLine(Offset(0, py), Offset(size.width, py), minor);
    }
    final int ix0 = (v.xMin / stepX).floor(), ix1 = (v.xMax / stepX).ceil();
    final int iy0 = (v.yMin / stepY).floor(), iy1 = (v.yMax / stepY).ceil();
    for (int i = ix0; i <= ix1; i++) {
      final double px = toPx(i * stepX, 0).dx;
      canvas.drawLine(Offset(px, 0), Offset(px, size.height), major);
    }
    for (int i = iy0; i <= iy1; i++) {
      final double py = toPx(0, i * stepY).dy;
      canvas.drawLine(Offset(0, py), Offset(size.width, py), major);
    }

    // sumbu
    final Paint axis = Paint()
      ..color = style.axis
      ..strokeWidth = 1.6;
    final Offset o = toPx(0, 0);
    final double ax = o.dx.clamp(0.0, size.width).toDouble();
    final double ay = o.dy.clamp(0.0, size.height).toDouble();
    canvas.drawLine(Offset(0, ay), Offset(size.width, ay), axis);
    canvas.drawLine(Offset(ax, 0), Offset(ax, size.height), axis);
    _arrow(canvas, Offset(size.width - 2, ay), const Offset(1, 0), style.axis);
    _arrow(canvas, Offset(ax, 2), const Offset(0, -1), style.axis);
    _text(canvas, 'x', Offset(size.width - 12, ay - 16), style.text, 13, bold: true);
    _text(canvas, 'y', Offset(ax + 8, 4), style.text, 13, bold: true);

    // angka
    for (int i = ix0; i <= ix1; i++) {
      if (i == 0) continue;
      final double x = i * stepX;
      final Offset p = toPx(x, 0);
      if (p.dx < 14 || p.dx > size.width - 14) continue;
      canvas.drawLine(Offset(p.dx, ay - 4), Offset(p.dx, ay + 4), axis);
      final bool below = ay < size.height - 22;
      _text(canvas, MathFormat.num(x, digits: 4), Offset(p.dx, below ? ay + 6 : ay - 20), style.text, 11, center: true);
    }
    for (int i = iy0; i <= iy1; i++) {
      if (i == 0) continue;
      final double y = i * stepY;
      final Offset p = toPx(0, y);
      if (p.dy < 12 || p.dy > size.height - 12) continue;
      canvas.drawLine(Offset(ax - 4, p.dy), Offset(ax + 4, p.dy), axis);
      final bool left = ax > 34;
      _text(canvas, MathFormat.num(y, digits: 4), Offset(left ? ax - 8 : ax + 8, p.dy - 7), style.text, 11, right: left);
    }
    if (o.dx > 0 && o.dx < size.width && o.dy > 0 && o.dy < size.height) {
      _text(canvas, '0', Offset(o.dx - 10, o.dy + 4), style.text, 11);
    }
  }

  static void _arrow(Canvas canvas, Offset tip, Offset dir, Color c) {
    final Offset perp = Offset(-dir.dy, dir.dx);
    final Path p = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - dir.dx * 10 + perp.dx * 4.5, tip.dy - dir.dy * 10 + perp.dy * 4.5)
      ..lineTo(tip.dx - dir.dx * 10 - perp.dx * 4.5, tip.dy - dir.dy * 10 - perp.dy * 4.5)
      ..close();
    canvas.drawPath(p, Paint()..color = c);
  }

  static void _drawKeyPoint(Canvas canvas, Offset o, KeyPoint kp, Color color, GraphStyle style, List<_LabelBox> placed, bool labels) {
    final Color dotFill = kp.type == 'akar' || kp.type == 'potong-y' ? (style.transparent ? const Color(0xFF0B1220) : style.background) : color;
    canvas.drawCircle(o, 5, Paint()..color = dotFill);
    canvas.drawCircle(o, 5, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = color);
    if (!labels) return;
    final String t = '(${MathFormat.smart(kp.p.x, digits: 3)}, ${MathFormat.smart(kp.p.y, digits: 3)})';
    _labelAt(canvas, t, o + Offset(8, kp.type == 'min' ? 8 : -22), color, style, placed);
  }

  static void _labelAt(Canvas canvas, String t, Offset at, Color color, GraphStyle style, List<_LabelBox> placed) {
    final TextPainter tp = TextPainter(text: TextSpan(text: t, style: TextStyle(color: style.text, fontSize: 11, fontWeight: FontWeight.w600)), textDirection: TextDirection.ltr)..layout();
    Rect r = Rect.fromLTWH(at.dx - 4, at.dy - 2, tp.width + 8, tp.height + 4);
    for (int k = 0; k < 4 && placed.any((p) => p.rect.overlaps(r)); k++) {
      r = r.shift(const Offset(0, 16));
    }
    if (placed.any((p) => p.rect.overlaps(r))) return;
    placed.add(_LabelBox(r));
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), Paint()..color = (style.transparent ? const Color(0xCC0B1220) : style.background.withOpacity(0.88)));
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = color.withOpacity(0.7));
    tp.paint(canvas, Offset(r.left + 4, r.top + 2));
  }

  static void _text(Canvas canvas, String t, Offset at, Color c, double size, {bool center = false, bool right = false, bool bold = false}) {
    final TextPainter tp = TextPainter(text: TextSpan(text: t, style: TextStyle(color: c, fontSize: size, fontWeight: bold ? FontWeight.w700 : FontWeight.w500, fontFeatures: const [ui.FontFeature.tabularFigures()])), textDirection: TextDirection.ltr)..layout();
    double x = at.dx;
    if (center) x -= tp.width / 2;
    if (right) x -= tp.width;
    tp.paint(canvas, Offset(x, at.dy));
  }

  /// Render grafik ke gambar (untuk disisipkan ke papan).
  static Future<ui.Image> renderImage(List<GraphLayer> layers, GraphView view, {double width = 900, double height = 600, GraphStyle style = GraphStyle.dark, double pixelRatio = 2.0}) async {
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Canvas c = Canvas(rec);
    c.scale(pixelRatio);
    paint(c, Size(width, height), layers, view, style: style);
    // legenda rumus
    double y = 10;
    for (final GraphLayer l in layers) {
      if (!l.visible) continue;
      final TextPainter tp = TextPainter(text: TextSpan(text: l.def.source, style: TextStyle(color: l.color, fontSize: 13, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)..layout(maxWidth: width * 0.6);
      final Rect r = Rect.fromLTWH(width - tp.width - 26, y, tp.width + 16, tp.height + 8);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)), Paint()..color = (style.transparent ? const Color(0xB30B1220) : style.background.withOpacity(0.9)));
      tp.paint(c, Offset(r.left + 8, r.top + 4));
      y += tp.height + 12;
    }
    return rec.endRecording().toImage((width * pixelRatio).round(), (height * pixelRatio).round());
  }
}

class _LabelBox {
  final Rect rect;
  _LabelBox(this.rect);
}

class ProGraphPainter extends CustomPainter {
  final List<GraphLayer> layers;
  final GraphView view;
  final GraphStyle style;
  final bool keyPoints;
  ProGraphPainter(this.layers, this.view, {this.style = GraphStyle.dark, this.keyPoints = true});

  @override
  void paint(Canvas canvas, Size size) => ProGraphRenderer.paint(canvas, size, layers, view, style: style, keyPoints: keyPoints);

  @override
  bool shouldRepaint(covariant ProGraphPainter old) => true;
}
