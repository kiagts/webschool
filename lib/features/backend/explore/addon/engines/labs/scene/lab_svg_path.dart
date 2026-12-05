// ============================================================================
// PENGURAI DATA PATH SVG ("d") → Path Flutter
// Mendukung M L H V C S Q T A Z (huruf besar = mutlak, kecil = relatif).
// Dipakai objek "path" di resep lab dinamis — tanpa paket tambahan.
// ============================================================================

import 'dart:ui' as ui;

class LabSvgPath {
  LabSvgPath._();

  static final Map<String, ui.Path> _cache = <String, ui.Path>{};

  /// Path (disimpan agar tidak diurai ulang tiap frame). null bila kosong / rusak.
  static ui.Path? of(String d) {
    if (d.isEmpty) return null;
    final ui.Path? c = _cache[d];
    if (c != null) return c;
    try {
      final ui.Path p = parse(d);
      if (_cache.length > 200) _cache.clear();
      _cache[d] = p;
      return p;
    } catch (_) {
      return null;
    }
  }

  static final RegExp _tok = RegExp(r'[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?');

  static ui.Path parse(String d) {
    final List<String> t = _tok.allMatches(d).map((m) => m.group(0)!).toList();
    final ui.Path path = ui.Path();
    int i = 0;
    String cmd = '';
    double x = 0, y = 0, sx = 0, sy = 0; // posisi & awal sub-path
    double cx = 0, cy = 0; // titik kendali terakhir (untuk S/T)
    String last = '';
    bool isCmd(String s) => RegExp(r'^[A-Za-z]$').hasMatch(s);
    double n() {
      if (i >= t.length || isCmd(t[i])) throw const FormatException('angka path kurang');
      return double.parse(t[i++]);
    }

    bool flag() {
      // flag busur boleh ditulis rapat: "a1 1 0 01 5 5"
      if (i >= t.length) throw const FormatException('flag busur kurang');
      final String s = t[i];
      if (s.length > 1 && (s.startsWith('0') || s.startsWith('1')) && !s.contains('.')) {
        t[i] = s.substring(1);
        return s[0] == '1';
      }
      i++;
      return double.parse(s) != 0;
    }

    while (i < t.length) {
      if (isCmd(t[i])) {
        cmd = t[i++];
      } else if (cmd.isEmpty) {
        throw const FormatException('path harus diawali perintah, mis. M');
      }
      final bool rel = cmd == cmd.toLowerCase();
      switch (cmd.toUpperCase()) {
        case 'M':
          x = (rel ? x : 0) + n();
          y = (rel ? y : 0) + n();
          path.moveTo(x, y);
          sx = x;
          sy = y;
          cmd = rel ? 'l' : 'L'; // koordinat berikutnya = garis
          break;
        case 'L':
          x = (rel ? x : 0) + n();
          y = (rel ? y : 0) + n();
          path.lineTo(x, y);
          break;
        case 'H':
          x = (rel ? x : 0) + n();
          path.lineTo(x, y);
          break;
        case 'V':
          y = (rel ? y : 0) + n();
          path.lineTo(x, y);
          break;
        case 'C':
          final double x1 = (rel ? x : 0) + n(), y1 = (rel ? y : 0) + n();
          final double x2 = (rel ? x : 0) + n(), y2 = (rel ? y : 0) + n();
          final double ex = (rel ? x : 0) + n(), ey = (rel ? y : 0) + n();
          path.cubicTo(x1, y1, x2, y2, ex, ey);
          cx = x2;
          cy = y2;
          x = ex;
          y = ey;
          break;
        case 'S':
          final bool prevC = last == 'C' || last == 'S';
          final double x1 = prevC ? 2 * x - cx : x, y1 = prevC ? 2 * y - cy : y;
          final double x2 = (rel ? x : 0) + n(), y2 = (rel ? y : 0) + n();
          final double ex = (rel ? x : 0) + n(), ey = (rel ? y : 0) + n();
          path.cubicTo(x1, y1, x2, y2, ex, ey);
          cx = x2;
          cy = y2;
          x = ex;
          y = ey;
          break;
        case 'Q':
          final double x1 = (rel ? x : 0) + n(), y1 = (rel ? y : 0) + n();
          final double ex = (rel ? x : 0) + n(), ey = (rel ? y : 0) + n();
          path.quadraticBezierTo(x1, y1, ex, ey);
          cx = x1;
          cy = y1;
          x = ex;
          y = ey;
          break;
        case 'T':
          final bool prevQ = last == 'Q' || last == 'T';
          final double x1 = prevQ ? 2 * x - cx : x, y1 = prevQ ? 2 * y - cy : y;
          final double ex = (rel ? x : 0) + n(), ey = (rel ? y : 0) + n();
          path.quadraticBezierTo(x1, y1, ex, ey);
          cx = x1;
          cy = y1;
          x = ex;
          y = ey;
          break;
        case 'A':
          final double rx = n().abs(), ry = n().abs(), rot = n();
          final bool large = flag(), sweep = flag();
          final double ex = (rel ? x : 0) + n(), ey = (rel ? y : 0) + n();
          if (rx == 0 || ry == 0) {
            path.lineTo(ex, ey);
          } else {
            path.arcToPoint(ui.Offset(ex, ey), radius: ui.Radius.elliptical(rx, ry), rotation: rot, largeArc: large, clockwise: sweep);
          }
          x = ex;
          y = ey;
          break;
        case 'Z':
          path.close();
          x = sx;
          y = sy;
          last = 'Z';
          cmd = ''; // angka setelah Z tanpa perintah = salah tulis
          continue;
        default:
          throw FormatException('perintah path "$cmd" tidak dikenal');
      }
      last = cmd.toUpperCase();
    }
    return path;
  }
}
