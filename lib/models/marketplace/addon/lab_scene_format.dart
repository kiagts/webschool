// ============================================================================
// FORMAT LAB DINAMIS (modul "lab_scene")
// ----------------------------------------------------------------------------
// Satu percobaan lengkap ditulis sebagai resep JSON di dalam paket (json/zip).
// Aplikasi menyusun resep ini SEKALI (rumus → fungsi Dart), lalu mesin lab
// menghitung gerak (RK4), kejadian, partikel, grafik, dan menggambarnya.
// Gambar SVG/PNG/WebP diambil dari folder assets/ di zip paket.
//
// Ringkas (lengkapnya di README_LAB_DINAMIS.md):
// {
//   "type": "lab_scene", "id": "bandul", "title": "Bandul Sederhana",
//   "params":  [ {"key": "L", "label": "Panjang tali", "unit": "m", "min": 0.2, "max": 2, "value": 1} ],
//   "consts":  { "g": 9.8 },
//   "state":   { "th": {"init": "rad(a0)", "rate": "w"}, "w": {"init": 0, "rate": "-g/L*sin(th)"} },
//   "vars":    { "x": "L*sin(th)", "y": "-L*cos(th)" },
//   "events":  [ {"cross": "w", "do": {"n": "n + 0.5"}} ],
//   "view":    { "origin": [0.5, 0.15], "scale": "0.7*H/2" },
//   "draw":    [ {"line": {"from": [0, 0], "to": ["x", "y"], "stroke": "#CBD5E1", "width": 2}},
//                {"circle": {"at": ["x", "y"], "r": 0.08, "fill": "#94A3B8", "shade": "sphere"}} ],
//   "readouts":[ {"label": "Periode", "value": "2*pi*sqrt(L/g)", "unit": "s"} ],
//   "graph":   { "x": "t", "series": [ {"y": "deg(th)", "label": "sudut"} ] }
// }
// Tanpa Flutter → dipakai aplikasi, validator teraschool, dan unit test.
// ============================================================================

import 'dart:typed_data';

import 'addon_pack.dart';
import 'lab_expr.dart';

export 'lab_expr.dart' show LabFn, LabScope, LabExpr, LabExprError;

// ---------------------------------------------------------------------------
// Warna & cat
// ---------------------------------------------------------------------------
class LabColor {
  final int? argb; // warna tetap
  final List<int> stops; // {"mix": [...], "t": rumus}
  final LabFn? t;
  final List<LabFn>? hsl; // {"hsl": [h°, s 0..1, l 0..1]}
  final LabFn? alpha;
  const LabColor._({this.argb, this.stops = const [], this.t, this.hsl, this.alpha});

  factory LabColor.fixed(int argb) => LabColor._(argb: argb);

  bool get isFixed => argb != null && alpha == null;

  int eval(Float64List s) {
    int c;
    if (argb != null) {
      c = argb!;
    } else if (hsl != null) {
      c = _hsl(hsl![0](s), hsl![1](s), hsl![2](s));
    } else if (stops.isNotEmpty) {
      final double x = (t?.call(s) ?? 0).clamp(0.0, 1.0) * (stops.length - 1);
      final int k = x.floor().clamp(0, stops.length - 1);
      final int k2 = (k + 1).clamp(0, stops.length - 1);
      c = _lerp(stops[k], stops[k2], x - k);
    } else {
      c = 0xFF000000;
    }
    if (alpha != null) {
      final int a = ((alpha!(s)).clamp(0.0, 1.0) * ((c >> 24) & 0xFF)).round();
      c = (a << 24) | (c & 0x00FFFFFF);
    }
    return c;
  }

  static int _lerp(int a, int b, double t) {
    int ch(int sh) {
      final int x = (a >> sh) & 0xFF, y = (b >> sh) & 0xFF;
      return (x + (y - x) * t).round().clamp(0, 255);
    }

    return (ch(24) << 24) | (ch(16) << 16) | (ch(8) << 8) | ch(0);
  }

  static int _hsl(double h, double s, double l) {
    h = ((h % 360) + 360) % 360;
    s = s.clamp(0.0, 1.0);
    l = l.clamp(0.0, 1.0);
    final double c = (1 - (2 * l - 1).abs()) * s;
    final double x = c * (1 - ((h / 60) % 2 - 1).abs());
    final double m = l - c / 2;
    double r = 0, g = 0, b = 0;
    if (h < 60) {
      r = c;
      g = x;
    } else if (h < 120) {
      r = x;
      g = c;
    } else if (h < 180) {
      g = c;
      b = x;
    } else if (h < 240) {
      g = x;
      b = c;
    } else if (h < 300) {
      r = x;
      b = c;
    } else {
      r = c;
      b = x;
    }
    int to(double v) => ((v + m) * 255).round().clamp(0, 255);
    return 0xFF000000 | (to(r) << 16) | (to(g) << 8) | to(b);
  }

  static const Map<String, int> named = {
    'white': 0xFFFFFFFF, 'black': 0xFF000000, 'transparent': 0x00000000, 'red': 0xFFEF4444, 'orange': 0xFFF97316, 'amber': 0xFFF59E0B, //
    'yellow': 0xFFEAB308, 'lime': 0xFF84CC16, 'green': 0xFF22C55E, 'teal': 0xFF14B8A6, 'cyan': 0xFF06B6D4, 'sky': 0xFF0EA5E9,
    'blue': 0xFF3B82F6, 'indigo': 0xFF6366F1, 'violet': 0xFF8B5CF6, 'purple': 0xFFA855F7, 'pink': 0xFFEC4899, 'rose': 0xFFF43F5E,
    'gray': 0xFF94A3B8, 'grey': 0xFF94A3B8, 'slate': 0xFF64748B, 'brown': 0xFF92400E, 'gold': 0xFFD4A017, 'silver': 0xFFC0C7D0,
    'copper': 0xFFB87333, 'water': 0xFF60A5FA, 'glass': 0x55E0F2FE,
  };

  /// "#RGB", "#RRGGBB", "#RRGGBBAA" (gaya CSS), nama warna, {"mix":[..],"t":".."}, {"hsl":[..]}; opsional "alpha".
  static int? hex(String v) {
    String s = v.trim();
    if (named.containsKey(s.toLowerCase())) return named[s.toLowerCase()];
    if (!s.startsWith('#')) return null;
    s = s.substring(1);
    if (s.length == 3 || s.length == 4) s = s.split('').map((c) => '$c$c').join();
    if (s.length == 6) s = '${s}FF';
    if (s.length != 8) return null;
    // gaya CSS: #RRGGBBAA → ARGB
    final int? rgba = int.tryParse(s, radix: 16);
    if (rgba == null) return null;
    return ((rgba & 0xFF) << 24) | ((rgba >> 8) & 0x00FFFFFF);
  }

  static LabColor? parse(dynamic v, LabScope sc, String path, List<AddonIssue> out) {
    if (v == null) return null;
    if (v is String) {
      final int? c = hex(v);
      if (c == null) {
        out.add(AddonIssue(path, 'warna "$v" tidak dikenal (pakai "#RRGGBB" atau nama seperti "blue")'));
        return null;
      }
      return LabColor.fixed(c);
    }
    if (v is Map) {
      final LabFn? a = v['alpha'] == null ? null : LabScene.fn(v['alpha'], sc, '$path.alpha', out);
      if (v['mix'] is List) {
        final List<int> st = <int>[];
        final List<dynamic> l = v['mix'] as List;
        for (int i = 0; i < l.length; i++) {
          final int? c = hex('${l[i]}');
          if (c == null) {
            out.add(AddonIssue('$path.mix[$i]', 'warna "${l[i]}" tidak dikenal'));
          } else {
            st.add(c);
          }
        }
        if (st.isEmpty) return null;
        return LabColor._(stops: st, t: LabScene.fn(v['t'], sc, '$path.t', out), alpha: a);
      }
      if (v['hsl'] is List && (v['hsl'] as List).length == 3) {
        final List<dynamic> l = v['hsl'] as List;
        return LabColor._(hsl: [for (int i = 0; i < 3; i++) LabScene.fn(l[i], sc, '$path.hsl[$i]', out)], alpha: a);
      }
      if (v['color'] != null) {
        final LabColor? base = parse(v['color'], sc, '$path.color', out);
        if (base == null) return null;
        return LabColor._(argb: base.argb, stops: base.stops, t: base.t, hsl: base.hsl, alpha: a);
      }
    }
    out.add(AddonIssue(path, 'warna harus "#RRGGBB", nama warna, {"mix": [...], "t": ...} atau {"hsl": [h, s, l]}'));
    return null;
  }
}

/// Cat isian: warna polos, gradasi linear, atau radial.
class LabPaint {
  final String kind; // solid | linear | radial
  final LabColor? color;
  final List<LabColor> stops;
  final double angle; // derajat, 90 = atas → bawah
  const LabPaint(this.kind, {this.color, this.stops = const [], this.angle = 90});

  static LabPaint? parse(dynamic v, LabScope sc, String path, List<AddonIssue> out) {
    if (v == null) return null;
    if (v is Map && (v['linear'] is List || v['radial'] is List)) {
      final bool lin = v['linear'] is List;
      final List<dynamic> l = (lin ? v['linear'] : v['radial']) as List;
      final List<LabColor> st = [
        for (int i = 0; i < l.length; i++) LabColor.parse(l[i], sc, '$path.${lin ? 'linear' : 'radial'}[$i]', out) ?? LabColor.fixed(0xFF000000),
      ];
      if (st.length < 2) out.add(AddonIssue(path, 'gradasi butuh minimal 2 warna'));
      return LabPaint(lin ? 'linear' : 'radial', stops: st, angle: v['angle'] is num ? (v['angle'] as num).toDouble() : 90);
    }
    final LabColor? c = LabColor.parse(v, sc, path, out);
    return c == null ? null : LabPaint('solid', color: c);
  }
}

class LabPoint {
  final LabFn x, y;
  const LabPoint(this.x, this.y);
}

/// Teks dengan sisipan rumus: "Sudut {deg(th):1}°", "Planet: {@g}" (label pilihan parameter g).
class LabText {
  final List<Object> parts; // String | _TextExpr | _TextChoice
  const LabText(this.parts);

  bool get isStatic => parts.every((p) => p is String);

  static LabText parse(String src, LabScope sc, String path, List<AddonIssue> out) {
    final List<Object> parts = <Object>[];
    final StringBuffer lit = StringBuffer();
    int i = 0;
    while (i < src.length) {
      final String ch = src[i];
      if (ch == '{') {
        final int end = src.indexOf('}', i + 1);
        if (end < 0) {
          lit.write(src.substring(i));
          break;
        }
        if (lit.isNotEmpty) {
          parts.add(lit.toString());
          lit.clear();
        }
        String body = src.substring(i + 1, end).trim();
        if (body.startsWith('@')) {
          parts.add(LabTextChoice(body.substring(1).trim()));
        } else {
          int dec = 2;
          final int colon = body.lastIndexOf(':');
          if (colon > 0 && int.tryParse(body.substring(colon + 1).trim()) != null && !body.contains('?')) {
            dec = int.parse(body.substring(colon + 1).trim()).clamp(0, 6);
            body = body.substring(0, colon);
          }
          parts.add(LabTextExpr(LabScene.fn(body, sc, path, out), dec));
        }
        i = end + 1;
        continue;
      }
      lit.write(ch);
      i++;
    }
    if (lit.isNotEmpty) parts.add(lit.toString());
    return LabText(parts);
  }

  String eval(Float64List s, String Function(String key)? choiceLabel) {
    if (parts.length == 1 && parts.first is String) return parts.first as String;
    final StringBuffer b = StringBuffer();
    for (final Object p in parts) {
      if (p is String) {
        b.write(p);
      } else if (p is LabTextExpr) {
        b.write(LabScene.format(p.f(s), p.decimals));
      } else if (p is LabTextChoice) {
        b.write(choiceLabel?.call(p.key) ?? '');
      }
    }
    return b.toString();
  }
}

class LabTextExpr {
  final LabFn f;
  final int decimals;
  const LabTextExpr(this.f, this.decimals);
}

class LabTextChoice {
  final String key;
  const LabTextChoice(this.key);
}

// ---------------------------------------------------------------------------
// Bagian resep
// ---------------------------------------------------------------------------
class LabParam {
  final String key, label, unit;
  final double min, max, step, initial;
  final int decimals;
  final List<String> choices; // pilihan (nilai = indeks atau [values])
  final List<double> values;
  final bool toggle, restart;
  final int slot;
  const LabParam({required this.key, required this.label, required this.unit, required this.min, required this.max, required this.step, required this.initial, required this.decimals, required this.choices, required this.values, required this.toggle, required this.restart, required this.slot});

  bool get isChoice => choices.isNotEmpty;

  /// Nilai yang dipakai rumus untuk pilihan ke-[i].
  double valueOfChoice(int i) => i < values.length ? values[i] : i.toDouble();

  String display(double v) {
    if (toggle) return v != 0 ? 'Ya' : 'Tidak';
    final String n = LabScene.format(v, decimals);
    return unit.isEmpty ? n : '$n $unit';
  }
}

class LabStateVar {
  final String name;
  final int slot;
  final LabFn init;
  final LabFn? rate;
  const LabStateVar(this.name, this.slot, this.init, this.rate);
}

class LabAssign {
  final int slot;
  final LabFn f;
  const LabAssign(this.slot, this.f);
}

class LabEvent {
  final LabFn? when; // naik dari salah → benar
  final LabFn? cross; // tanda berubah
  final int dir; // 1 naik, -1 turun, 0 keduanya
  final List<LabAssign> assigns;
  final bool once, stop;
  final LabText? message;
  const LabEvent({this.when, this.cross, this.dir = 0, this.assigns = const [], this.once = false, this.stop = false, this.message});
}

class LabAction {
  final String label, icon;
  final List<LabAssign> assigns;
  final bool play, reset;
  final LabFn? show;
  const LabAction({required this.label, required this.icon, required this.assigns, required this.play, required this.reset, this.show});
}

class LabReadout {
  final String label, unit;
  final LabFn value;
  final int decimals;
  final LabColor? color;
  final LabFn? show;
  final LabText? text; // bila "text" diisi → ditampilkan apa adanya
  const LabReadout({required this.label, required this.unit, required this.value, required this.decimals, this.color, this.show, this.text});
}

class LabSeries {
  final String label;
  final LabFn y;
  final LabColor? color;
  const LabSeries(this.label, this.y, this.color);
}

class LabGraph {
  final String title, xLabel, yLabel;
  final LabFn x;
  final List<LabSeries> series;
  final double window; // detik terakhir yang ditampilkan (0 = semua)
  final double sample; // jarak cuplikan (detik)
  final double? yMin, yMax;
  final bool xy; // true = grafik y terhadap x bebas (bukan waktu)
  const LabGraph({required this.title, required this.xLabel, required this.yLabel, required this.x, required this.series, required this.window, required this.sample, this.yMin, this.yMax, this.xy = false});
}

class LabView {
  final double ox, oy; // titik (0,0) dunia, pecahan lebar/tinggi kanvas
  final LabFn scale; // piksel per satuan
  final bool yUp;
  const LabView(this.ox, this.oy, this.scale, this.yUp);
}

class LabBackground {
  final String kind; // lab | dark | light | sky | color | gradient | image
  final List<int> colors;
  final String src;
  const LabBackground(this.kind, {this.colors = const [], this.src = ''});
}

class LabDrag {
  final List<LabAssign> set, release;
  final LabPoint? handle;
  final double hit; // px
  final bool pause;
  const LabDrag({required this.set, required this.release, this.handle, this.hit = 30, this.pause = true});
}

class LabEmitter {
  final LabPoint at;
  final LabFn rate, life, speed, angle, spread, size, sizeEnd, show;
  final LabPoint gravity;
  final LabColor? color, colorEnd;
  final int max;
  final String shape; // circle | square | bubble | spark | smoke
  final String src; // gambar partikel (opsional)
  const LabEmitter({required this.at, required this.rate, required this.life, required this.speed, required this.angle, required this.spread, required this.size, required this.sizeEnd, required this.show, required this.gravity, this.color, this.colorEnd, required this.max, required this.shape, required this.src});
}

/// Satu objek gambar. Angka & titik sudah disusun menjadi rumus.
class LabDraw {
  final int id;
  final String kind;
  final Map<String, LabFn> n;
  final Map<String, LabPoint> p;
  final List<LabPoint> points;
  final LabPaint? fill;
  final LabColor? stroke;
  final LabText? text;
  final String src, d, shade, align, cap, name;
  final bool screen, shadow, bold, closed, flipX;
  final List<double> dash;
  final List<LabDraw> children;
  final LabFn? show, opacity;
  final LabFn? repeat;
  final int repeatSlot;
  final LabDrag? drag;
  final LabEmitter? emitter;
  final Map<String, Object> props; // komponen: LabFn | LabColor | String
  final List<double> anchor;
  final int curveSlot;
  const LabDraw({
    required this.id,
    required this.kind,
    this.n = const {},
    this.p = const {},
    this.points = const [],
    this.fill,
    this.stroke,
    this.text,
    this.src = '',
    this.d = '',
    this.shade = '',
    this.align = 'center',
    this.cap = 'round',
    this.name = '',
    this.screen = false,
    this.shadow = false,
    this.bold = false,
    this.closed = true,
    this.flipX = false,
    this.dash = const [],
    this.children = const [],
    this.show,
    this.opacity,
    this.repeat,
    this.repeatSlot = -1,
    this.drag,
    this.emitter,
    this.props = const {},
    this.anchor = const [0.5, 0.5],
    this.curveSlot = -1,
  });

  double val(String k, Float64List s, double d) {
    final LabFn? f = n[k];
    return f == null ? d : f(s);
  }
}

// ---------------------------------------------------------------------------
// RESEP
// ---------------------------------------------------------------------------
class LabScene {
  LabScene._();

  /// Nama bawaan yang selalu ada.
  static const List<String> builtins = ['t', 'W', 'H', 'PX', 'VW', 'VH', 'px', 'py', 'u'];

  static const Set<String> kinds = {'line', 'arrow', 'circle', 'rect', 'polygon', 'curve', 'spring', 'arc', 'text', 'path', 'image', 'svg', 'component', 'group', 'particles', 'trail', 'grid', 'axes'};

  /// Komponen realistis bawaan aplikasi (versi ini).
  static const Set<String> components = {'beaker', 'flask', 'test_tube', 'flame', 'thermometer', 'bulb', 'battery', 'ball', 'block', 'ruler', 'sun', 'cart', 'resistor', 'switch', 'magnet', 'spring_scale'};

  static const Set<String> _colorKeys = {'fill', 'stroke', 'color', 'bg', 'glow', 'color_end'};
  static const Set<String> _textKeys = {'text', 'label'};
  static const Set<String> _stringKeys = {'src', 'd', 'shade', 'align', 'cap', 'space', 'component', 'name', 'shape', 'kind', 'font', 'id', 'note'};
  static const Set<String> _objKeys = {'repeat', 'drag', 'props', 'points', 'items', 'dash', 'anchor', 'clip', 'frames', 'u', 'show', 'opacity', 'shadow', 'bold', 'closed', 'flip_x', 'max', 'gravity'};

  static const int maxDraw = 400;
  static const int maxRepeat = 400;
  static const int maxParticles = 400;

  static String format(double v, int decimals) {
    if (v.isNaN) return '–';
    if (v.isInfinite) return v > 0 ? '∞' : '−∞';
    final double a = v.abs();
    if (a != 0 && (a >= 1e7 || a < 1e-4)) {
      final String e = v.toStringAsExponential(2);
      final int k = e.indexOf('e');
      final String man = e.substring(0, k).replaceAll('.', ',');
      final int ex = int.parse(e.substring(k + 1));
      return '$man×10${_sup(ex)}';
    }
    String s = v.toStringAsFixed(decimals);
    if (s.startsWith('-') && double.parse(s) == 0) s = s.substring(1);
    return s.replaceAll('.', ',');
  }

  static String _sup(int n) {
    const String d = '⁰¹²³⁴⁵⁶⁷⁸⁹';
    final String s = n.abs().toString().split('').map((c) => d[int.parse(c)]).join();
    return n < 0 ? '⁻$s' : s;
  }

  /// Susun satu rumus; salah tulis → dicatat, diganti 0.
  static LabFn fn(dynamic v, LabScope sc, String path, List<AddonIssue> out, {double fallback = 0}) {
    try {
      return LabExpr.of(v, sc, fallback: fallback);
    } on LabExprError catch (e) {
      out.add(AddonIssue(path, 'rumus "$v": ${e.message}'));
      return (_) => fallback;
    }
  }

  static LabPoint? point(dynamic v, LabScope sc, String path, List<AddonIssue> out) {
    if (v is List && v.length == 2) return LabPoint(fn(v[0], sc, '$path[0]', out), fn(v[1], sc, '$path[1]', out));
    if (v is Map && v.containsKey('x')) return LabPoint(fn(v['x'], sc, '$path.x', out), fn(v['y'], sc, '$path.y', out));
    out.add(AddonIssue(path, 'titik harus berupa [x, y]'));
    return null;
  }
}

/// Resep yang sudah disusun dan siap dijalankan.
LabFn _k(double v) => (_) => v;

class LabRecipe {
  final Map<String, dynamic> raw;
  final String id, title, category, description, objective, theory;
  final List<String> formulas, steps;
  final int accent;
  final LabScope scope;
  final int slotT, slotW, slotH, slotPX, slotVW, slotVH, slotPx, slotPy, slotU;
  final List<LabParam> params;
  final Map<int, double> consts;
  final List<LabStateVar> state;
  final List<LabAssign> vars;
  final List<LabEvent> events;
  final List<LabAction> actions;
  final List<LabReadout> readouts;
  final LabGraph? graph;
  final LabView view;
  final LabBackground background;
  final List<LabDraw> draw;
  final LabFn? stopWhen;
  final bool autoplay;
  final List<AddonIssue> issues;
  final Set<String> assets;

  LabRecipe._({
    required this.raw,
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.objective,
    required this.theory,
    required this.formulas,
    required this.steps,
    required this.accent,
    required this.scope,
    required this.slotT,
    required this.slotW,
    required this.slotH,
    required this.slotPX,
    required this.slotVW,
    required this.slotVH,
    required this.slotPx,
    required this.slotPy,
    required this.slotU,
    required this.params,
    required this.consts,
    required this.state,
    required this.vars,
    required this.events,
    required this.actions,
    required this.readouts,
    required this.graph,
    required this.view,
    required this.background,
    required this.draw,
    required this.stopWhen,
    required this.autoplay,
    required this.issues,
    required this.assets,
  });

  bool get hasErrors => issues.any((i) => i.error);
  int get slots => scope.size;
  LabParam? param(String key) => params.where((p) => p.key == key).firstOrNull;

  /// Susun resep [m]. Kesalahan dicatat di [issues] (diawali [path]).
  static LabRecipe build(Map<String, dynamic> m, {String path = 'modul'}) {
    final List<AddonIssue> out = <AddonIssue>[];
    final LabScope sc = LabScope();
    final Set<String> assets = <String>{};
    for (final String b in LabScene.builtins) {
      sc.add(b);
    }
    String s(dynamic v, [String d = '']) => v == null ? d : '$v'.trim();
    double d(dynamic v, double def) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? def);
    List<String> strs(dynamic v) => v is List ? [for (final dynamic x in v) if ('${x ?? ''}'.trim().isNotEmpty) '$x'.trim()] : (v is String && v.trim().isNotEmpty ? [v.trim()] : const []);
    Map<String, dynamic> obj(dynamic v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
    List<Map<String, dynamic>> maps(dynamic v) => v is List ? [for (final dynamic x in v) if (x is Map) x.cast<String, dynamic>()] : const [];

    final Set<String> names = <String>{...LabScene.builtins};
    bool declare(String n, String p) {
      if (!LabExpr.identifier.hasMatch(n)) {
        out.add(AddonIssue(p, 'nama "$n" hanya boleh huruf, angka, garis bawah, dan tidak diawali angka'));
        return false;
      }
      if (LabExpr.reserved(n)) {
        out.add(AddonIssue(p, 'nama "$n" sudah dipakai sebagai fungsi/konstanta, pilih nama lain'));
        return false;
      }
      if (!names.add(n)) {
        out.add(AddonIssue(p, LabScene.builtins.contains(n) ? 'nama "$n" adalah nama bawaan (${LabScene.builtins.join(', ')})' : 'nama "$n" dipakai lebih dari sekali'));
        return false;
      }
      sc.add(n);
      return true;
    }

    // ---- 1. daftarkan semua nama dulu (boleh saling merujuk)
    final Map<String, dynamic> consts = obj(m['consts']);
    consts.forEach((k, _) => declare(k, '$path.consts.$k'));
    final List<Map<String, dynamic>> paramMaps = maps(m['params']);
    for (int i = 0; i < paramMaps.length; i++) {
      declare(s(paramMaps[i]['key']), '$path.params[$i].key');
    }
    final Map<String, dynamic> stateMap = obj(m['state']);
    stateMap.forEach((k, _) => declare(k, '$path.state.$k'));
    final Map<String, dynamic> varMap = obj(m['vars']);
    varMap.forEach((k, _) => declare(k, '$path.vars.$k'));

    // ---- 2. susun (konstanta boleh merujuk konstanta lain)
    final Map<int, double> constVals = <int, double>{};
    final List<MapEntry<String, int>> pendingConsts = <MapEntry<String, int>>[
      for (final String k in consts.keys)
        if (sc[k] != null) MapEntry<String, int>(k, sc[k]!),
    ];
    while (pendingConsts.isNotEmpty) {
      bool progress = false;
      pendingConsts.removeWhere((e) {
        final double? c = LabExpr.constantOf(consts[e.key], sc, known: constVals);
        if (c == null) return false;
        constVals[e.value] = c;
        progress = true;
        return true;
      });
      if (!progress) break;
    }
    for (final MapEntry<String, int> e in pendingConsts) {
      out.add(AddonIssue('$path.consts.${e.key}', 'konstanta harus berupa angka atau rumus tanpa variabel'));
    }

    final List<LabParam> params = <LabParam>[];
    for (int i = 0; i < paramMaps.length; i++) {
      final Map<String, dynamic> pm = paramMaps[i];
      final String key = s(pm['key']);
      final int? slot = sc[key];
      if (slot == null) continue;
      final String pp = '$path.params[$i]';
      final List<String> ch = strs(pm['choices']);
      final List<double> vals = pm['values'] is List ? [for (final dynamic x in pm['values'] as List) d(x, 0)] : const [];
      final bool tog = pm['toggle'] == true;
      double mn = d(pm['min'], 0), mx = d(pm['max'], tog ? 1 : (ch.isEmpty ? 10 : (ch.length - 1).toDouble()));
      if (ch.isNotEmpty) {
        mn = 0;
        mx = (ch.length - 1).toDouble();
        if (vals.isNotEmpty && vals.length != ch.length) out.add(AddonIssue('$pp.values', 'jumlah "values" harus sama dengan "choices"'));
      }
      if (tog) {
        mn = 0;
        mx = 1;
      }
      if (mx <= mn) out.add(AddonIssue('$pp.max', 'max harus lebih besar dari min'));
      final double st = ch.isNotEmpty || tog ? 1 : d(pm['step'], 0);
      double init = d(pm['value'], mn);
      if (init < mn || init > mx) {
        out.add(AddonIssue('$pp.value', 'nilai awal $init di luar rentang $mn–$mx', error: false));
        init = init.clamp(mn, mx);
      }
      if (s(pm['label']).isEmpty) out.add(AddonIssue('$pp.label', 'isi nama parameter yang tampil ke siswa', error: false));
      final double span = (mx - mn).abs();
      final int dec = pm['decimals'] is num ? (pm['decimals'] as num).toInt().clamp(0, 6) : (st >= 1 || span >= 50 ? 0 : (st >= 0.1 || span >= 5 ? 1 : 2));
      params.add(LabParam(key: key, label: s(pm['label'], key), unit: s(pm['unit']), min: mn, max: mx, step: st, initial: init, decimals: dec, choices: ch, values: vals, toggle: tog, restart: pm['restart'] == true, slot: slot));
    }

    final List<LabStateVar> state = <LabStateVar>[];
    stateMap.forEach((k, v) {
      final int? slot = sc[k];
      if (slot == null) return;
      final String pp = '$path.state.$k';
      if (v is Map) {
        state.add(LabStateVar(k, slot, LabScene.fn(v['init'], sc, '$pp.init', out), v['rate'] == null ? null : LabScene.fn(v['rate'], sc, '$pp.rate', out)));
      } else {
        state.add(LabStateVar(k, slot, LabScene.fn(v, sc, pp, out), null)); // "n": 0 → variabel kejadian
      }
    });

    final List<LabAssign> vars = <LabAssign>[];
    varMap.forEach((k, v) {
      final int? slot = sc[k];
      if (slot != null) vars.add(LabAssign(slot, LabScene.fn(v, sc, '$path.vars.$k', out)));
    });

    List<LabAssign> assigns(dynamic v, String pp, {bool paramsOk = true}) {
      final List<LabAssign> l = <LabAssign>[];
      obj(v).forEach((k, e) {
        final int? slot = sc[k];
        final bool ok = stateMap.containsKey(k) || (paramsOk && paramMaps.any((p) => s(p['key']) == k));
        if (slot == null || !ok) {
          out.add(AddonIssue('$pp.$k', '"$k" bukan variabel "state"${paramsOk ? ' / parameter' : ''} — hanya itu yang boleh diubah'));
          return;
        }
        l.add(LabAssign(slot, LabScene.fn(e, sc, '$pp.$k', out)));
      });
      return l;
    }

    final List<LabEvent> events = <LabEvent>[];
    final List<Map<String, dynamic>> evs = maps(m['events']);
    for (int i = 0; i < evs.length; i++) {
      final Map<String, dynamic> e = evs[i];
      final String pp = '$path.events[$i]';
      if (e['when'] == null && e['cross'] == null) out.add(AddonIssue(pp, 'isi "when" (syarat) atau "cross" (rumus yang berganti tanda)'));
      final String dir = s(e['dir'], 'any');
      events.add(LabEvent(
        when: e['when'] == null ? null : LabScene.fn(e['when'], sc, '$pp.when', out),
        cross: e['cross'] == null ? null : LabScene.fn(e['cross'], sc, '$pp.cross', out),
        dir: dir == 'up' ? 1 : (dir == 'down' ? -1 : 0),
        assigns: assigns(e['do'], '$pp.do'),
        once: e['once'] == true,
        stop: e['stop'] == true,
        message: e['message'] == null ? null : LabText.parse(s(e['message']), sc, '$pp.message', out),
      ));
    }

    final List<LabAction> actions = <LabAction>[];
    final List<Map<String, dynamic>> acts = maps(m['actions']);
    for (int i = 0; i < acts.length; i++) {
      final Map<String, dynamic> a = acts[i];
      final String pp = '$path.actions[$i]';
      if (s(a['label']).isEmpty) out.add(AddonIssue('$pp.label', 'wajib diisi'));
      actions.add(LabAction(label: s(a['label'], 'Aksi'), icon: s(a['icon'], 'play'), assigns: assigns(a['do'], '$pp.do'), play: a['play'] != false, reset: a['reset'] == true, show: a['show'] == null ? null : LabScene.fn(a['show'], sc, '$pp.show', out)));
    }

    final List<LabReadout> readouts = <LabReadout>[];
    final List<Map<String, dynamic>> rds = maps(m['readouts']);
    for (int i = 0; i < rds.length; i++) {
      final Map<String, dynamic> r = rds[i];
      final String pp = '$path.readouts[$i]';
      if (r['value'] == null && r['text'] == null) out.add(AddonIssue('$pp.value', 'isi "value" (rumus) atau "text"'));
      readouts.add(LabReadout(
        label: s(r['label']),
        unit: s(r['unit']),
        value: LabScene.fn(r['value'] ?? 0, sc, '$pp.value', out),
        decimals: r['decimals'] is num ? (r['decimals'] as num).toInt().clamp(0, 6) : 2,
        color: r['color'] == null ? null : LabColor.parse(r['color'], sc, '$pp.color', out),
        show: r['show'] == null ? null : LabScene.fn(r['show'], sc, '$pp.show', out),
        text: r['text'] == null ? null : LabText.parse(s(r['text']), sc, '$pp.text', out),
      ));
    }

    LabGraph? graph;
    final Map<String, dynamic> gm = obj(m['graph']);
    if (gm.isNotEmpty) {
      final List<LabSeries> ser = <LabSeries>[];
      final List<Map<String, dynamic>> sl = [...maps(gm['series'])];
      if (sl.isEmpty && gm['y'] != null) sl.add({'y': gm['y'], 'label': gm['y_label'] ?? ''});
      for (int i = 0; i < sl.length; i++) {
        ser.add(LabSeries(s(sl[i]['label']), LabScene.fn(sl[i]['y'], sc, '$path.graph.series[$i].y', out), sl[i]['color'] == null ? null : LabColor.parse(sl[i]['color'], sc, '$path.graph.series[$i].color', out)));
      }
      if (ser.isEmpty) out.add(AddonIssue('$path.graph.series', 'grafik butuh minimal satu "series" berisi "y"'));
      if (ser.length > 4) out.add(AddonIssue('$path.graph.series', 'maksimal 4 garis per grafik agar tetap terbaca', error: false));
      graph = LabGraph(
        title: s(gm['title']),
        xLabel: s(gm['x_label'], gm['x'] == null || s(gm['x']) == 't' ? 't (s)' : s(gm['x'])),
        yLabel: s(gm['y_label']),
        x: LabScene.fn(gm['x'] ?? 't', sc, '$path.graph.x', out),
        series: ser.take(4).toList(),
        window: d(gm['window'], 0),
        sample: d(gm['sample'], 1 / 30).clamp(1 / 120, 5.0),
        yMin: gm['y_min'] is num ? (gm['y_min'] as num).toDouble() : null,
        yMax: gm['y_max'] is num ? (gm['y_max'] as num).toDouble() : null,
        xy: gm['x'] != null && s(gm['x']) != 't',
      );
    }

    final Map<String, dynamic> vm = obj(m['view']);
    final List<dynamic> org = vm['origin'] is List ? vm['origin'] as List : const [0.5, 0.5];
    final LabView view = LabView(
      org.isNotEmpty ? d(org[0], 0.5) : 0.5,
      org.length > 1 ? d(org[1], 0.5) : 0.5,
      LabScene.fn(vm['scale'] ?? 'min(W,H)/10', sc, '$path.view.scale', out, fallback: 40),
      vm['y_up'] != false,
    );

    LabBackground bg = const LabBackground('lab');
    final dynamic bgv = m['background'];
    if (bgv is String) {
      final int? c = LabColor.hex(bgv);
      bg = c != null ? LabBackground('color', colors: [c]) : LabBackground(const {'lab', 'dark', 'light', 'sky', 'paper'}.contains(bgv) ? bgv : 'lab');
    } else if (bgv is Map) {
      if (bgv['image'] is String) {
        bg = LabBackground('image', src: AddonPack.norm('${bgv['image']}'));
        assets.add(bg.src);
      } else if (bgv['gradient'] is List) {
        bg = LabBackground('gradient', colors: [for (final dynamic c in bgv['gradient'] as List) LabColor.hex('$c') ?? 0xFF0F172A]);
      }
    }

    // ---- gambar
    int nextId = 0;
    int count = 0;
    List<LabDraw> items(dynamic list, String pp) {
      final List<LabDraw> outList = <LabDraw>[];
      final List<dynamic> l = list is List ? list : const [];
      for (int i = 0; i < l.length; i++) {
        final dynamic it = l[i];
        if (it is! Map) {
          out.add(AddonIssue('$pp[$i]', 'objek gambar harus berupa { ... }'));
          continue;
        }
        final LabDraw? dr = _drawItem(it.cast<String, dynamic>(), sc, '$pp[$i]', out, assets, () => nextId++, items);
        if (dr != null) {
          outList.add(dr);
          count++;
        }
      }
      return outList;
    }

    final List<LabDraw> draw = items(m['draw'], '$path.draw');
    if (draw.isEmpty) out.add(AddonIssue('$path.draw', 'belum ada objek yang digambar'));
    if (count > LabScene.maxDraw) out.add(AddonIssue('$path.draw', 'terlalu banyak objek ($count, maks ${LabScene.maxDraw}) — pakai "repeat" untuk objek berulang'));

    if (s(m['id']).isEmpty) out.add(AddonIssue('$path.id', 'wajib diisi'));
    if (s(m['title']).isEmpty) out.add(AddonIssue('$path.title', 'wajib diisi'));

    return LabRecipe._(
      raw: m,
      id: s(m['id']),
      title: s(m['title'], 'Percobaan'),
      category: s(m['category']),
      description: s(m['description']),
      objective: s(m['objective']),
      theory: s(m['theory_md'] ?? m['theory']),
      formulas: strs(m['formulas'] ?? m['formula']),
      steps: strs(m['steps']),
      accent: LabColor.hex(s(m['accent'])) ?? 0xFF3B82F6,
      scope: sc,
      slotT: sc['t']!,
      slotW: sc['W']!,
      slotH: sc['H']!,
      slotPX: sc['PX']!,
      slotVW: sc['VW']!,
      slotVH: sc['VH']!,
      slotPx: sc['px']!,
      slotPy: sc['py']!,
      slotU: sc['u']!,
      params: params,
      consts: constVals,
      state: state,
      vars: vars,
      events: events,
      actions: actions,
      readouts: readouts,
      graph: graph,
      view: view,
      background: bg,
      draw: draw,
      stopWhen: m['stop_when'] == null ? null : LabScene.fn(m['stop_when'], sc, '$path.stop_when', out),
      autoplay: m['autoplay'] != false,
      issues: out,
      assets: assets,
    );
  }

  /// Satu objek gambar → [LabDraw].
  static LabDraw? _drawItem(
    Map<String, dynamic> raw,
    LabScope sc,
    String pp,
    List<AddonIssue> out,
    Set<String> assets,
    int Function() newId,
    List<LabDraw> Function(dynamic list, String pp) children,
  ) {
    // bentuk: {"kind": "line", ...} | {"line": {...}, "show": ...} | {"svg": "assets/x.svg", "at": [...]}
    String kind = '${raw['kind'] ?? ''}';
    Map<String, dynamic> m = Map<String, dynamic>.from(raw);
    if (kind.isEmpty) {
      for (final String k in LabScene.kinds) {
        if (!raw.containsKey(k)) continue;
        kind = k;
        final dynamic v = raw[k];
        m.remove(k);
        if (v is Map) {
          m = <String, dynamic>{...v.cast<String, dynamic>(), ...m};
        } else if (v is String) {
          switch (k) {
            case 'image':
            case 'svg':
              m['src'] = v;
              break;
            case 'path':
              m['d'] = v;
              break;
            case 'component':
              m['name'] = v;
              break;
            case 'text':
              m['text'] = v;
              break;
          }
        } else if (v is List && k == 'polygon') {
          m['points'] = v;
        } else if (v is List && k == 'group') {
          m['items'] = v;
        }
        break;
      }
    }
    if (!LabScene.kinds.contains(kind)) {
      out.add(AddonIssue(pp, 'jenis objek tidak dikenal — pakai salah satu: ${LabScene.kinds.join(', ')}'));
      return null;
    }
    String s(dynamic v, [String d = '']) => v == null ? d : '$v'.trim();

    // pengulangan: "repeat": 10 | {"n": 10, "as": "i"}
    LabFn? repeat;
    int repeatSlot = -1;
    final dynamic rp = m['repeat'];
    if (rp != null) {
      final String as = rp is Map ? s(rp['as'], 'i') : 'i';
      if (!LabExpr.identifier.hasMatch(as) || LabExpr.reserved(as)) {
        out.add(AddonIssue('$pp.repeat.as', 'nama "$as" tidak boleh dipakai'));
      } else {
        repeatSlot = sc.add(as);
      }
      repeat = LabScene.fn(rp is Map ? rp['n'] : rp, sc, '$pp.repeat', out);
    }

    final Map<String, LabFn> n = <String, LabFn>{};
    final Map<String, LabPoint> p = <String, LabPoint>{};
    LabPaint? fill;
    LabColor? stroke;
    LabText? text;
    final Map<String, Object> props = <String, Object>{};
    int curveSlot = -1;
    if (kind == 'curve') {
      curveSlot = sc['u']!;
      final dynamic uv = m['u'];
      if (uv is List && uv.length == 2) {
        n['u0'] = LabScene.fn(uv[0], sc, '$pp.u[0]', out);
        n['u1'] = LabScene.fn(uv[1], sc, '$pp.u[1]', out);
      } else {
        n['u0'] = (_) => 0;
        n['u1'] = (_) => 1;
      }
    }

    m.forEach((k, v) {
      final String kp = '$pp.$k';
      if (LabScene._colorKeys.contains(k)) {
        if (k == 'fill') {
          fill = LabPaint.parse(v, sc, kp, out);
        } else if (k == 'stroke' || k == 'color') {
          if (k == 'color' && (kind == 'circle' || kind == 'rect' || kind == 'polygon' || kind == 'path') && m['fill'] == null) {
            fill = LabPaint.parse(v, sc, kp, out);
          } else {
            stroke = LabColor.parse(v, sc, kp, out);
          }
        } else {
          final LabColor? c = LabColor.parse(v, sc, kp, out);
          if (c != null) props[k] = c;
        }
        return;
      }
      if (LabScene._textKeys.contains(k)) {
        text = LabText.parse(s(v), sc, kp, out);
        return;
      }
      if (LabScene._stringKeys.contains(k) || LabScene._objKeys.contains(k)) return;
      if (v is List && v.length == 2) {
        final LabPoint? pt = LabScene.point(v, sc, kp, out);
        if (pt != null) p[k] = pt;
        return;
      }
      if (v is num || v is String || v is bool) {
        n[k] = LabScene.fn(v, sc, kp, out);
        return;
      }
      if (v is Map && v.containsKey('x')) {
        final LabPoint? pt = LabScene.point(v, sc, kp, out);
        if (pt != null) p[k] = pt;
      }
    });

    // titik daftar (polygon)
    final List<LabPoint> pts = <LabPoint>[];
    if (m['points'] is List) {
      final List<dynamic> l = m['points'] as List;
      for (int i = 0; i < l.length; i++) {
        final LabPoint? pt = LabScene.point(l[i], sc, '$pp.points[$i]', out);
        if (pt != null) pts.add(pt);
      }
    }

    // klip gambar [x0, y0, x1, y1] (pecahan 0..1)
    if (m['clip'] is List && (m['clip'] as List).length == 4) {
      final List<dynamic> c = m['clip'] as List;
      for (int i = 0; i < 4; i++) {
        n['clip$i'] = LabScene.fn(c[i], sc, '$pp.clip[$i]', out);
      }
    }
    // sprite sheet {"cols": 4, "rows": 2, "count": 8, "fps": 12} atau "frame": rumus
    if (m['frames'] is Map) {
      final Map<dynamic, dynamic> f = m['frames'] as Map;
      n['f_cols'] = LabScene.fn(f['cols'] ?? 1, sc, '$pp.frames.cols', out);
      n['f_rows'] = LabScene.fn(f['rows'] ?? 1, sc, '$pp.frames.rows', out);
      n['f_count'] = LabScene.fn(f['count'] ?? ((f['cols'] ?? 1) is num && (f['rows'] ?? 1) is num ? ((f['cols'] ?? 1) as num) * ((f['rows'] ?? 1) as num) : 1), sc, '$pp.frames.count', out);
      n['f_index'] = LabScene.fn(f['frame'] ?? 't*${f['fps'] ?? 12}', sc, '$pp.frames.frame', out);
    }

    // komponen: semua isi "props" → rumus / warna / teks
    if (kind == 'component') {
      final String name = s(m['name']);
      if (!LabScene.components.contains(name)) {
        out.add(AddonIssue('$pp.name', 'komponen "$name" belum ada di aplikasi versi ini (tersedia: ${LabScene.components.join(', ')})', error: false));
      }
      if (m['props'] is Map) {
        (m['props'] as Map).forEach((k, v) {
          final String kp = '$pp.props.$k';
          if (v is String && (v.startsWith('#') || LabColor.named.containsKey(v.toLowerCase()))) {
            final LabColor? c = LabColor.parse(v, sc, kp, out);
            if (c != null) props['$k'] = c;
          } else if (v is Map && (v['mix'] != null || v['hsl'] != null)) {
            final LabColor? c = LabColor.parse(v, sc, kp, out);
            if (c != null) props['$k'] = c;
          } else if (v is String && v.startsWith('"')) {
            props['$k'] = v.replaceAll('"', '');
          } else if (v is num || v is String || v is bool) {
            props['$k'] = LabScene.fn(v, sc, kp, out);
          }
        });
      }
    }

    // partikel
    LabEmitter? emitter;
    if (kind == 'particles') {
      final LabPoint at = p['at'] ?? LabPoint((_) => 0, (_) => 0);
      final dynamic g = m['gravity'];
      LabPoint grav = LabPoint((_) => 0, (_) => 0);
      if (g is List && g.length == 2) grav = LabScene.point(g, sc, '$pp.gravity', out) ?? grav;
      final String psrc = s(m['src']);
      if (psrc.isNotEmpty) assets.add(AddonPack.norm(psrc));
      emitter = LabEmitter(
        at: at,
        rate: n['rate'] ?? _k(20.0),
        life: n['life'] ?? _k(1.5),
        speed: n['speed'] ?? _k(1.0),
        angle: n['angle'] ?? _k(90.0),
        spread: n['spread'] ?? _k(30.0),
        size: n['size'] ?? _k(4.0),
        sizeEnd: n['size_end'] ?? n['size'] ?? _k(4.0),
        show: n['on'] ?? _k(1.0),
        gravity: grav,
        color: stroke ?? fill?.color,
        colorEnd: props['color_end'] is LabColor ? props['color_end'] as LabColor : null,
        max: (m['max'] is num ? (m['max'] as num).toInt() : 120).clamp(1, LabScene.maxParticles),
        shape: s(m['shape'], 'circle'),
        src: AddonPack.norm(psrc),
      );
    }

    // seret
    LabDrag? drag;
    if (m['drag'] is Map) {
      final Map<String, dynamic> dm = (m['drag'] as Map).cast<String, dynamic>();
      List<LabAssign> asg(dynamic v, String path) {
        final List<LabAssign> l = <LabAssign>[];
        if (v is Map) {
          v.forEach((k, e) {
            final int? slot = sc['$k'];
            if (slot == null || LabScene.builtins.contains('$k')) {
              out.add(AddonIssue('$path.$k', '"$k" bukan variabel state/parameter'));
              return;
            }
            l.add(LabAssign(slot, LabScene.fn(e, sc, '$path.$k', out)));
          });
        }
        return l;
      }

      drag = LabDrag(
        set: asg(dm['set'], '$pp.drag.set'),
        release: asg(dm['release'], '$pp.drag.release'),
        handle: dm['handle'] == null ? null : LabScene.point(dm['handle'], sc, '$pp.drag.handle', out),
        hit: dm['hit'] is num ? (dm['hit'] as num).toDouble() : 30,
        pause: dm['pause'] != false,
      );
      if (drag.set.isEmpty) out.add(AddonIssue('$pp.drag.set', 'isi variabel yang diubah saat diseret, mis. {"x": "px", "y": "py"}'));
    }

    // aset
    final String src = s(m['src']);
    if ((kind == 'image' || kind == 'svg') && src.isEmpty) out.add(AddonIssue('$pp.src', 'isi path gambar, mis. "assets/bola.svg"'));
    if (src.isNotEmpty) assets.add(AddonPack.norm(src));
    if (kind == 'svg' && src.isNotEmpty && !src.toLowerCase().endsWith('.svg')) out.add(AddonIssue('$pp.src', 'objek "svg" harus memakai file .svg', error: false));
    if (kind == 'path' && s(m['d']).isEmpty) out.add(AddonIssue('$pp.d', 'isi data path SVG, mis. "M0 0 L10 0 L5 8 Z"'));

    // syarat minimum tiap jenis
    void need(List<String> keys, String why) {
      for (final String k in keys) {
        if (!p.containsKey(k) && !n.containsKey(k)) out.add(AddonIssue('$pp.$k', why));
      }
    }

    switch (kind) {
      case 'line':
      case 'spring':
        need(['from', 'to'], 'garis butuh "from" dan "to" berupa [x, y]');
        break;
      case 'arrow':
        if (!p.containsKey('to') && !p.containsKey('vec')) out.add(AddonIssue(pp, 'panah butuh "from" + "to" atau "at" + "vec"'));
        break;
      case 'circle':
        need(['r'], 'lingkaran butuh "r" (jari-jari)');
        break;
      case 'arc':
        need(['r'], 'busur butuh "r"');
        break;
      case 'rect':
        if (!(n.containsKey('w') && n.containsKey('h')) && !(p.containsKey('from') && p.containsKey('to'))) out.add(AddonIssue(pp, 'persegi butuh "w" + "h" atau "from" + "to"'));
        break;
      case 'polygon':
        if (pts.length < 2) out.add(AddonIssue('$pp.points', 'butuh minimal 2 titik'));
        break;
      case 'curve':
        need(['y'], 'kurva butuh "y" (rumus terhadap u), dan "x" (bawaan: u)');
        break;
      case 'text':
        if (text == null) out.add(AddonIssue('$pp.text', 'isi teks'));
        break;
      case 'trail':
        need(['at'], 'jejak butuh "at" (titik yang diikuti)');
        break;
    }

    final List<dynamic> anc = m['anchor'] is List ? m['anchor'] as List : const [0.5, 0.5];
    final List<double> anchor = [anc.isNotEmpty && anc[0] is num ? (anc[0] as num).toDouble() : 0.5, anc.length > 1 && anc[1] is num ? (anc[1] as num).toDouble() : 0.5];
    return LabDraw(
      id: newId(),
      kind: kind,
      n: n,
      p: p,
      points: pts,
      fill: fill,
      stroke: stroke,
      text: text,
      src: AddonPack.norm(src),
      d: s(m['d']),
      shade: s(m['shade']),
      align: s(m['align'], 'center'),
      cap: s(m['cap'], 'round'),
      name: s(m['name']),
      screen: s(m['space']) == 'screen',
      shadow: m['shadow'] == true,
      bold: m['bold'] == true,
      closed: m['closed'] != false,
      flipX: m['flip_x'] == true,
      dash: m['dash'] is List ? [for (final dynamic x in m['dash'] as List) if (x is num) x.toDouble()] : const [],
      children: kind == 'group' ? children(m['items'], '$pp.items') : const [],
      show: m['show'] == null ? null : LabScene.fn(m['show'], sc, '$pp.show', out),
      opacity: m['opacity'] == null ? null : LabScene.fn(m['opacity'], sc, '$pp.opacity', out),
      repeat: repeat,
      repeatSlot: repeatSlot,
      drag: drag,
      emitter: emitter,
      props: props,
      anchor: anchor,
      curveSlot: curveSlot,
    );
  }

  // ------------------------------------------------------------------ validasi paket
  /// Periksa satu modul lab_scene (dipakai AddonPackValidator & teraschool).
  static void check(Map<String, dynamic> module, String path, List<AddonIssue> out, {AddonPack? pack}) {
    final LabRecipe r = build(module, path: path);
    out.addAll(r.issues);
    if (pack != null) {
      for (final String a in r.assets) {
        if (!pack.hasAsset(a)) out.add(AddonIssue(path, 'gambar "$a" tidak ada di dalam paket'));
      }
    }
  }
}
