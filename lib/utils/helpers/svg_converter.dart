// lib/utils/svg_converter.dart
// Converts between your PaintContent objects and a compact SVG string.
// - toSVG(List<PaintContent>)  => String (SVG)
// - fromSVG(String svg)       => List<PaintContent>
// NOTE: fromSVG supports the subset of SVG produced by toSVG:
//       - <path d="M... L... ..." stroke="#RRGGBB" stroke-width="..." stroke-opacity="..."/>
//       - <line x1="..." y1="..." x2="..." y2="..." stroke="#RRGGBB" stroke-width="..." stroke-opacity="..."/>
// Other shapes are ignored (you can extend if you need).

import 'dart:ui' as ui;

import 'package:skulhub/models/activity/whiteboard/image_content.dart';
import 'package:skulhub/models/activity/whiteboard/text_content.dart';
import 'package:skulhub/models/activity/whiteboard/triangle.dart';

import 'package:skulhub/package/drawing_board/paint_contents.dart';
import 'package:skulhub/package/drawing_board/src/draw_path/draw_path.dart';

class SVGConverter {
  static const double canvasWidth = 720;
  static const double canvasHeight = 720;

  // ----------------------
  // 1) PaintContent -> SVG (string)
  // ----------------------
  static String toSVG(List<PaintContent> contents) {
    final sb = StringBuffer()
      ..write(
        '<svg width="$canvasWidth" height="$canvasHeight" viewBox="0 0 $canvasWidth $canvasHeight" '
        'xmlns="http://www.w3.org/2000/svg" version="1.1">\n',
      );

    for (final c in contents) {
      _writeContent(sb, c);
    }

    sb.write('</svg>');
    return sb.toString();
  }

  static void _writeContent(StringBuffer sb, PaintContent c) {
    final paint = c.paint;
    final hex = (paint.color.value & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
    final opacity = paint.color.opacity;

    // --- Path (SimpleLine / Eraser) ---
    if (c is SimpleLine || c is Eraser) {
      final drawPath = c is SimpleLine ? c.path : (c as Eraser).drawPath;
      final d = _pathToSvgD(drawPath.path);
      final strokeColor = c is Eraser ? '#FFFFFF' : '#$hex';
      sb.write('<path d="$d" fill="none" stroke="$strokeColor" stroke-opacity="$opacity" stroke-width="${paint.strokeWidth}" stroke-linecap="round" stroke-linejoin="round" />\n');
      return;
    }

    // --- SmoothLine -> many <line> segments (keeps thickness variable) ---
    if (c is SmoothLine && c.points.isNotEmpty) {
      for (int i = 1; i < c.points.length; i++) {
        final p1 = c.points[i - 1];
        final p2 = c.points[i];
        final w = (i < c.strokeWidthList.length) ? c.strokeWidthList[i] : paint.strokeWidth;
        sb.write(
          '<line x1="${p1.dx.toStringAsFixed(2)}" y1="${p1.dy.toStringAsFixed(2)}" x2="${p2.dx.toStringAsFixed(2)}" y2="${p2.dy.toStringAsFixed(2)}" '
          'stroke="#$hex" stroke-opacity="$opacity" stroke-width="$w" stroke-linecap="round" />\n',
        );
      }
      return;
    }

    // --- StraightLine ---
    if (c is StraightLine && c.startPoint != null && c.endPoint != null) {
      final s = c.startPoint!;
      final e = c.endPoint!;
      sb.write(
        '<line x1="${s.dx.toStringAsFixed(2)}" y1="${s.dy.toStringAsFixed(2)}" x2="${e.dx.toStringAsFixed(2)}" y2="${e.dy.toStringAsFixed(2)}" '
        'stroke="#$hex" stroke-opacity="$opacity" stroke-width="${paint.strokeWidth}" stroke-linecap="round" />\n',
      );
      return;
    }

    // --- Rectangle ---
    if (c is Rectangle && c.startPoint != null && c.endPoint != null) {
      final r = ui.Rect.fromPoints(c.startPoint!, c.endPoint!);
      final fill = paint.style == ui.PaintingStyle.fill ? '#$hex' : 'none';
      sb.write(
        '<rect x="${r.left.toStringAsFixed(2)}" y="${r.top.toStringAsFixed(2)}" width="${r.width.toStringAsFixed(2)}" height="${r.height.toStringAsFixed(2)}" '
        'fill="$fill" stroke="#$hex" stroke-width="${paint.strokeWidth}" stroke-opacity="${paint.color.opacity}" />\n',
      );
      return;
    }

    // --- Circle / Ellipse ---
    if (c is Circle) {
      final fill = paint.style == ui.PaintingStyle.fill ? '#$hex' : 'none';
      if (c.isEllipse) {
        final r = ui.Rect.fromPoints(c.startPoint, c.endPoint);
        sb.write(
          '<ellipse cx="${r.center.dx.toStringAsFixed(2)}" cy="${r.center.dy.toStringAsFixed(2)}" rx="${(r.width / 2).toStringAsFixed(2)}" ry="${(r.height / 2).toStringAsFixed(2)}" '
          'fill="$fill" stroke="#$hex" stroke-width="${paint.strokeWidth}" stroke-opacity="${paint.color.opacity}" />\n',
        );
      } else {
        sb.write(
          '<circle cx="${c.center.dx.toStringAsFixed(2)}" cy="${c.center.dy.toStringAsFixed(2)}" r="${c.radius.toStringAsFixed(2)}" '
          'fill="$fill" stroke="#$hex" stroke-width="${paint.strokeWidth}" stroke-opacity="${paint.color.opacity}" />\n',
        );
      }
      return;
    }

    // --- Text ---
    if (c is TextContent) {
      final textColor = (c.color.value & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
      sb.write(
        '<text x="${c.position.dx.toStringAsFixed(2)}" y="${c.position.dy.toStringAsFixed(2)}" font-size="${c.fontSize.toStringAsFixed(2)}" fill="#$textColor" fill-opacity="${c.color.opacity}">'
        '${_escape(c.text)}'
        '</text>\n',
      );
      return;
    }

    // --- Image (we keep href URL) ---
    if (c is ImageContent && c.imageUrl.isNotEmpty) {
      sb.write('<image x="${c.startPoint.dx.toStringAsFixed(2)}" y="${c.startPoint.dy.toStringAsFixed(2)}" width="${c.size.dx.toStringAsFixed(2)}" height="${c.size.dy.toStringAsFixed(2)}" href="${c.imageUrl}" preserveAspectRatio="none" />\n');
      return;
    }

    // --- Triangle ---
    if (c is Triangle) {
      final pts = '${c.A.dx.toStringAsFixed(2)},${c.A.dy.toStringAsFixed(2)} ${c.B.dx.toStringAsFixed(2)},${c.B.dy.toStringAsFixed(2)} ${c.C.dx.toStringAsFixed(2)},${c.C.dy.toStringAsFixed(2)}';
      sb.write('<polygon points="$pts" fill="none" stroke="#$hex" stroke-width="${c.paint.strokeWidth}" />\n');
      return;
    }
  }

  // Convert a ui.Path to a compact "M x,y L x,y ..." string.
  // Uses path.computeMetrics() and samples points (8 px step) — accurate enough for vector saving and very compact.
  static String _pathToSvgD(ui.Path path) {
    final metrics = path.computeMetrics();
    final buffer = StringBuffer();
    for (final metric in metrics) {
      bool started = false;
      for (double d = 0.0; d <= metric.length; d += 8.0) {
        final tangent = metric.getTangentForOffset(d);
        if (tangent == null) continue;
        final pos = tangent.position;
        final x = pos.dx.toStringAsFixed(2);
        final y = pos.dy.toStringAsFixed(2);
        if (!started) {
          buffer.write('M$x,$y ');
          started = true;
        } else {
          buffer.write('L$x,$y ');
        }
      }
      // ensure the last point is included
      final lastT = metric.getTangentForOffset(metric.length);
      if (lastT != null) {
        final p = lastT.position;
        buffer.write('L${p.dx.toStringAsFixed(2)},${p.dy.toStringAsFixed(2)} ');
      }
    }
    return buffer.toString().trim();
  }

  // ----------------------
  // 2) SVG -> PaintContent (basic parser for our SVG subset)
  // ----------------------
  static List<PaintContent> fromSVG(String svg) {
    final result = <PaintContent>[];

    if (svg.trim().isEmpty) return result;

    // extract <path .../> tags
    final pathExp = RegExp(r'<path\s+([^>]*?)\/?>', multiLine: true, caseSensitive: false);
    final lineExp = RegExp(r'<line\s+([^>]*?)\/?>', multiLine: true, caseSensitive: false);
    final imageExp = RegExp(r'<image\s+([^>]*?)\/?>', multiLine: true, caseSensitive: false);
    final textExp = RegExp(r'<text\s+([^>]*?)>(.*?)<\/text>', multiLine: true, caseSensitive: false);

    for (final m in pathExp.allMatches(svg)) {
      final attrs = _parseAttrs(m.group(1) ?? '');
      final d = attrs['d'] ?? '';
      final stroke = _parseColor(attrs['stroke'] ?? '#000000');
      final strokeOpacity = double.tryParse(attrs['stroke-opacity'] ?? '') ?? 1.0;
      final strokeWidth = double.tryParse(attrs['stroke-width'] ?? '') ?? 2.0;

      final path = _pathFromD(d);
      final paint = ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeCap = ui.StrokeCap.round
        ..strokeJoin = ui.StrokeJoin.round
        ..strokeWidth = strokeWidth
        ..color = stroke.withOpacity(strokeOpacity);

      final drawPath = DrawPath()..path = path;
      // If stroke is white (eraser), create Eraser, else SimpleLine
      if (_isWhiteColor(stroke)) {
        result.add(Eraser.data(drawPath: drawPath, paint: paint));
      } else {
        result.add(SimpleLine.data(path: drawPath, paint: paint));
      }
    }

    for (final m in lineExp.allMatches(svg)) {
      final attrs = _parseAttrs(m.group(1) ?? '');
      final x1 = double.tryParse(attrs['x1'] ?? '') ?? 0.0;
      final y1 = double.tryParse(attrs['y1'] ?? '') ?? 0.0;
      final x2 = double.tryParse(attrs['x2'] ?? '') ?? 0.0;
      final y2 = double.tryParse(attrs['y2'] ?? '') ?? 0.0;
      final stroke = _parseColor(attrs['stroke'] ?? '#000000');
      final strokeOpacity = double.tryParse(attrs['stroke-opacity'] ?? '') ?? 1.0;
      final strokeWidth = double.tryParse(attrs['stroke-width'] ?? '') ?? 2.0;

      final paint = ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeCap = ui.StrokeCap.round
        ..strokeWidth = strokeWidth
        ..color = stroke.withOpacity(strokeOpacity);

      result.add(
        StraightLine.data(
          startPoint: ui.Offset(x1, y1),
          endPoint: ui.Offset(x2, y2),
          paint: paint,
        ),
      );
    }

    for (final m in imageExp.allMatches(svg)) {
      final attrs = _parseAttrs(m.group(1) ?? '');
      final x = double.tryParse(attrs['x'] ?? '') ?? 0.0;
      final y = double.tryParse(attrs['y'] ?? '') ?? 0.0;
      final w = double.tryParse(attrs['width'] ?? '') ?? 0.0;
      final h = double.tryParse(attrs['height'] ?? '') ?? 0.0;
      final href = attrs['href'] ?? attrs['xlink:href'] ?? '';
      result.add(
        ImageContent.data(
          startPoint: ui.Offset(x, y),
          size: ui.Offset(w, h),
          image: null,
          imageUrl: href,
          paint: ui.Paint(),
        ),
      );
    }

    for (final m in textExp.allMatches(svg)) {
      final attrs = _parseAttrs(m.group(1) ?? '');
      final rawText = m.group(2) ?? '';
      final x = double.tryParse(attrs['x'] ?? '') ?? 0.0;
      final y = double.tryParse(attrs['y'] ?? '') ?? 0.0;
      final fontSize = double.tryParse(attrs['font-size'] ?? '') ?? 14.0;
      final fill = _parseColor(attrs['fill'] ?? '#000000');
      final fillOpacity = double.tryParse(attrs['fill-opacity'] ?? '') ?? 1.0;

      result.add(
        TextContent(
          text: _unescape(rawText),
          position: ui.Offset(x, y),
          color: fill.withOpacity(fillOpacity),
          fontSize: fontSize,
        ),
      );
    }

    return result;
  }

  // helper: parse "d" that is expected to be Mx,y Lx,y Lx,y ...
  static ui.Path _pathFromD(String d) {
    final path = ui.Path();
    final tokenExp = RegExp(r'([ML])\s*([-\d\.]+),([-\d\.]+)', caseSensitive: false);
    bool started = false;
    for (final m in tokenExp.allMatches(d)) {
      final cmd = m.group(1)?.toUpperCase();
      final x = double.tryParse(m.group(2) ?? '') ?? 0.0;
      final y = double.tryParse(m.group(3) ?? '') ?? 0.0;
      if (cmd == 'M') {
        path.moveTo(x, y);
        started = true;
      } else if (cmd == 'L') {
        if (!started)
          path.moveTo(x, y);
        else
          path.lineTo(x, y);
      }
    }
    return path;
  }

  // parse attributes like key="value"
  static Map<String, String> _parseAttrs(String input) {
    final Map<String, String> out = {};
    final attrExp = RegExp(r'([a-zA-Z:-]+)\s*=\s*"([^"]*?)"', caseSensitive: false);
    for (final m in attrExp.allMatches(input)) {
      out[m.group(1)!.toLowerCase()] = m.group(2) ?? '';
    }
    return out;
  }

  static ui.Color _parseColor(String s) {
    var hex = s.trim();
    if (hex.startsWith('#')) hex = hex.substring(1);
    if (hex.length == 3) {
      // e.g. "fff" -> "ffffff"
      hex = hex.split('').map((c) => '$c$c').join();
    }
    if (hex.length == 6) {
      final v = int.tryParse(hex, radix: 16) ?? 0;
      return ui.Color(0xFF000000 | v);
    }
    if (hex.length == 8) {
      final v = int.tryParse(hex, radix: 16) ?? 0;
      return ui.Color(v);
    }
    return const ui.Color(0xFF000000);
  }

  static bool _isWhiteColor(ui.Color c) {
    return (c.value & 0xFFFFFF) == 0xFFFFFF;
  }

  static String _escape(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&apos;');
  static String _unescape(String s) => s.replaceAll('&amp;', '&').replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&quot;', '"').replaceAll('&apos;', "'");
}
