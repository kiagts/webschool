// ============================================================================
// LAB BAHASA INGGRIS — PANGGUNG PREPOSISI (CustomPainter, tanpa gambar)
// • Kucing vektor bertulang: jalan, lompat (ancang-ancang, melengkung, memantul),
//   merangkak, berdiri mengintip, melayang; diam: ekor bergoyang, berkedip, napas.
// • Tempat: perencana gerak antar posisi (keluar dari posisi lama → menuju baru).
// • Gerak: naskah berulang (terowongan, jembatan, pohon, pagar, tangga, rumah …).
// • Waktu: jam, kalender & garis waktu beranimasi.  • Lainnya: mini-adegan.
// Satu Ticker; painter hanya menggambar ulang lewat ValueNotifier (tanpa setState).
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import 'english_fx.dart';

double _lerp(double a, double b, double k) => a + (b - a) * k;
double _ease(double k) => k < 0.5 ? 2 * k * k : 1 - math.pow(-2 * k + 2, 2) / 2;
double _clamp(double v, double a, double b) => v < a ? a : (v > b ? b : v);

class _Cat {
  double x = 400, y = 292, face = -1, s = 1, crouch = 0, rear = 0, stretch = 0, gait = 0, hover = 0, surf = 292, alpha = 1;
  bool air = false;
  String z = 'front'; // front | in | behind | tunnel
  void reset() {
    crouch = 0;
    rear = 0;
    stretch = 0;
    hover = 0;
    s = 1;
    air = false;
    alpha = 1;
    z = 'front';
  }
}

class _Step {
  final double Function() dur;
  final void Function(_Step s)? init;
  final void Function(_Step s, double k) upd;
  final void Function(_Step s)? done;
  double t = 0, d = 0;
  final Map<String, double> v = <String, double>{};
  _Step(this.dur, this.upd, {this.init, this.done});
}

/// Mesin adegan: menyimpan keadaan & antrean gerak; [repaint] memicu painter.
class PrepEngine {
  static const double W = 640, H = 340, G = 292;
  static const double BX = 250, BW = 60, BH = 96, DX = 32, DY = -19;
  static const double CX = 505, CS = G - 78;
  static double get top => G - BH - 9;

  final ValueNotifier<int> repaint = ValueNotifier<int>(0);
  final _Cat cat = _Cat();
  double time = 0, blink = 2, lid = 0, balls = 0, house = 0, phase = 0;
  String mode = 'place';
  String scene = 'next';
  String _loc = 'next';
  final List<_Step> _queue = <_Step>[];
  _Step? _step;
  String? _pending;
  bool _looping = false;
  double _loopWait = 0;
  void Function(String scene)? onArrive;

  bool get busy => _step != null || _queue.isNotEmpty;

  // ------------------------------------------------------------------ waktu
  void tick(double dt) {
    time += dt;
    phase = (phase + dt / 3.6) % 1.0;
    blink -= dt;
    if (blink < 0) blink = 2.2 + math.Random().nextDouble() * 2.5;
    cat.stretch *= math.exp(-dt * 9);
    if (_step == null && _queue.isNotEmpty) {
      _step = _queue.removeAt(0);
      _step!.t = 0;
      _step!.d = _step!.dur();
      _step!.init?.call(_step!);
    }
    final _Step? st = _step;
    if (st != null) {
      st.t += dt;
      final double k = st.d <= 0 ? 1 : _clamp(st.t / st.d, 0, 1);
      st.upd(st, k);
      if (k >= 1) {
        st.done?.call(st);
        _step = null;
        if (_queue.isEmpty && _pending != null) {
          final String p = _pending!;
          _pending = null;
          go(p);
        }
      }
    } else if (_looping && mode == 'move') {
      _loopWait -= dt;
      if (_loopWait <= 0) _startMove(scene);
    }
    repaint.value++;
  }

  // ------------------------------------------------------------------ langkah
  _Step _walk(double Function() x, {bool slow = false}) => _Step(
    () => (x() - cat.x).abs() / (slow ? 80 : 160) + 0.05,
    (s, k) {
      final double e = _ease(k);
      cat.x = _lerp(s.v['x0']!, s.v['x1']!, e);
      cat.gait = s.v['g0']! + (cat.x - s.v['x0']!).abs() / (slow ? 8 : 12);
    },
    init: (s) {
      s.v['x0'] = cat.x;
      s.v['x1'] = x();
      s.v['g0'] = cat.gait;
      if ((s.v['x1']! - cat.x).abs() > 2) cat.face = s.v['x1']! > cat.x ? 1.0 : -1.0;
    },
  );
  _Step _walkTo(double x, {bool slow = false}) => _walk(() => x, slow: slow);

  List<_Step> _jump(double x, double y, {double peak = 60, String? z, double? surf, double dur = 0.56}) => [
    _Step(
      () => 0.15,
      (s, k) => cat.crouch = _lerp(s.v['c0']!, 0.55, _ease(k)),
      init: (s) {
        s.v['c0'] = cat.crouch;
        if ((x - cat.x).abs() > 2) cat.face = x > cat.x ? 1.0 : -1.0;
      },
    ),
    _Step(
      () => dur,
      (s, k) {
        final double y0 = s.v['y0']!, x0 = s.v['x0']!;
        final double pk = math.min(y0, y) - peak;
        cat.x = _lerp(x0, x, k);
        cat.y = (1 - k) * (1 - k) * y0 + 2 * (1 - k) * k * pk + k * k * y;
        cat.crouch = k < 0.2 ? _lerp(0.55, 0, k / 0.2) : 0;
        cat.stretch = k < 0.3 ? -0.16 * (1 - k / 0.3) : 0;
        if (s.v['ap'] == 0 && k > 0.5) {
          s.v['ap'] = 1;
          if (z != null) cat.z = z;
          if (surf != null) cat.surf = surf;
        }
      },
      init: (s) {
        s.v['x0'] = cat.x;
        s.v['y0'] = cat.y;
        s.v['ap'] = 0;
        cat.air = true;
      },
      done: (s) {
        cat.air = false;
        cat.y = y;
        cat.stretch = 0.22;
        if (surf != null) cat.surf = surf;
      },
    ),
    _Step(() => 0.2, (s, k) => cat.crouch = k < 0.4 ? _lerp(0, 0.35, k / 0.4) : _lerp(0.35, 0, (k - 0.4) / 0.6)),
  ];

  _Step _tween(String key, double to, [double d = 0.3]) => _Step(() => d, (s, k) => _set(key, _lerp(s.v['v0']!, to, _ease(k))), init: (s) => s.v['v0'] = _get(key));
  _Step _call(void Function() f) => _Step(() => 0, (s, k) {}, init: (_) => f());
  _Step _wait(double d) => _Step(() => d, (s, k) {});
  _Step _layer(String z, {double y = G, double sc = 1}) => _Step(
    () => 0.28,
    (s, k) {
      final double e = _ease(k);
      cat.y = _lerp(s.v['y0']!, y, e);
      cat.s = _lerp(s.v['s0']!, sc, e);
      cat.surf = cat.y;
      if (k > 0.5) cat.z = z;
    },
    init: (s) {
      s.v['y0'] = cat.y;
      s.v['s0'] = cat.s;
    },
  );

  double _get(String k) => switch (k) {
    'lid' => lid,
    'balls' => balls,
    'house' => house,
    'crouch' => cat.crouch,
    'rear' => cat.rear,
    'hover' => cat.hover,
    'alpha' => cat.alpha,
    _ => 0,
  };
  void _set(String k, double v) {
    switch (k) {
      case 'lid':
        lid = v;
      case 'balls':
        balls = v;
      case 'house':
        house = v;
      case 'crouch':
        cat.crouch = v;
      case 'rear':
        cat.rear = v;
      case 'hover':
        cat.hover = v;
      case 'alpha':
        cat.alpha = v;
    }
  }

  // ------------------------------------------------------------------ tempat
  static double get _side => BX + BW + 46;
  static double get _between => (BX + BW + DX + CX - 64) / 2;

  void _placePlan(String from, String to) {
    final List<_Step> L = <_Step>[];
    // properti adegan
    L.add(
      _Step(
        () => 0.3,
        (s, k) {
          balls = _lerp(s.v['b']!, to == 'among' ? 1 : 0, k);
          house = _lerp(s.v['h']!, to == 'at' ? 1 : 0, k);
        },
        init: (s) {
          s.v['b'] = balls;
          s.v['h'] = house;
        },
      ),
    );
    // keluar dari posisi lama → lantai depan
    switch (from) {
      case 'above':
        L.add(_tween('hover', 0, 0.35));
        L.addAll(_jump(_side, G, peak: 40, surf: G));
      case 'on':
        L.addAll(_jump(_side, G, peak: 40, surf: G));
      case 'in':
        L.addAll(_jump(_side, G, peak: 30, z: 'front', surf: G));
        L.add(_tween('lid', 0, 0.3));
      case 'under':
        L.add(_walkTo(CX - 118, slow: true));
        L.add(_tween('crouch', 0, 0.25));
      case 'behind':
        L.add(_tween('rear', 0, 0.3));
        L.add(_walkTo(_side + 10));
        L.add(_layer('front'));
      case 'front':
        L.add(_walkTo(_side));
        L.add(_layer('front'));
      case 'against':
        L.add(_tween('rear', 0, 0.3));
      case 'opposite':
      case 'among':
        L.add(_tween('crouch', 0, 0.2));
      case 'outside':
        L.add(_tween('lid', 0, 0.3));
    }
    // menuju posisi baru
    switch (to) {
      case 'next':
        L.add(_walkTo(_side - 6));
        L.add(_call(() => cat.face = -1.0));
      case 'on':
      case 'above':
        L.add(_walkTo(_side + 4));
        L.addAll(_jump(to == 'above' ? BX + 30 : BX + 16, top, peak: 55, surf: top));
        if (to == 'above') L.add(_tween('hover', 1, 0.6));
      case 'in':
        L.add(_walkTo(_side + 4));
        L.add(_tween('lid', 1, 0.4));
        L.addAll(_jump(BX + 14, G - 58, peak: 80, z: 'in', surf: G - 58));
      case 'under':
        L.add(_walkTo(CX - 118));
        L.add(_tween('crouch', 1, 0.3));
        L.add(_walkTo(CX + 4, slow: true));
        L.add(_call(() => cat.face = 1.0));
      case 'behind':
        L.add(_walkTo(_side + 10));
        L.add(_layer('behind', y: G - 18, sc: 0.9));
        L.add(_walkTo(BX + 44));
        L.add(_call(() => cat.face = -1.0));
        L.add(_tween('rear', 1, 0.45));
      case 'front':
        L.add(_walkTo(_side));
        L.add(_layer('front', y: G + 22, sc: 1.08));
        L.add(_walkTo(BX + 8));
        L.add(_call(() => cat.face = -1.0));
      case 'between':
        L.add(_walkTo(_between));
        L.add(_call(() => cat.face = 1.0));
      case 'near':
        L.add(_walkTo(CX - 112));
        L.add(_call(() => cat.face = 1.0));
      case 'far':
        L.add(_walkTo(48));
        L.add(_call(() => cat.face = 1.0));
      case 'among':
        L.add(_walkTo(104));
        L.add(_call(() => cat.face = 1.0));
        L.add(_tween('crouch', 0.3, 0.2));
      case 'opposite':
        L.add(_walkTo(70));
        L.add(_call(() => cat.face = 1.0));
        L.add(_tween('crouch', 0.45, 0.25));
      case 'outside':
        L.add(_tween('lid', 1, 0.35));
        L.add(_walkTo(_side - 6));
        L.add(_call(() => cat.face = -1.0));
      case 'against':
        L.add(_walkTo(BX + BW + DX + 18));
        L.add(_call(() => cat.face = -1.0));
        L.add(_tween('rear', 1, 0.4));
      case 'at':
        L.add(_walkTo(112));
        L.add(_call(() => cat.face = -1.0));
    }
    L.add(_call(() => onArrive?.call(to)));
    _queue
      ..clear()
      ..addAll(L);
  }

  /// Pindah ke adegan [id] (bisa dari mode lain). Bila sedang bergerak di mode
  /// tempat, permintaan disimpan lalu dijalankan setelah langkah selesai.
  void go(String id) {
    final String m = id.startsWith('t_')
        ? 'time'
        : id.startsWith('o_')
        ? 'other'
        : _moveScenes.contains(id)
        ? 'move'
        : 'place';
    if (m == 'place' && mode == 'place' && busy) {
      _pending = id;
      return;
    }
    if (m != mode || m != 'place') {
      _queue.clear();
      _step = null;
      _pending = null;
    }
    final String prev = mode;
    mode = m;
    scene = id;
    phase = 0;
    if (m == 'place') {
      if (prev != 'place') _resetPlace();
      if (id == _loc && !busy) {
        onArrive?.call(id);
        return;
      }
      _placePlan(_loc, id);
      _loc = id;
    } else if (m == 'move') {
      _startMove(id);
    } else {
      cat.reset();
      cat.x = m == 'other' ? 250 : 400;
      cat.y = G;
      cat.surf = G;
      cat.face = 1.0;
      onArrive?.call(id);
    }
  }

  void replay() {
    if (mode == 'move') {
      _startMove(scene);
    } else if (mode == 'place') {
      final String s = scene;
      _resetPlace();
      _loc = 'next';
      if (s != 'next') {
        _placePlan('next', s);
        _loc = s;
      } else {
        onArrive?.call(s);
      }
    } else {
      phase = 0;
      onArrive?.call(scene);
    }
  }

  void _resetPlace() {
    cat.reset();
    cat
      ..x = _side - 6
      ..y = G
      ..surf = G
      ..face = -1.0;
    lid = 0;
    balls = 0;
    house = 0;
    _loc = 'next';
  }

  // ------------------------------------------------------------------ gerak
  static const Set<String> _moveScenes = {'to', 'from', 'into', 'out_of', 'onto', 'off', 'through', 'across', 'along', 'around', 'over', 'under_move', 'up', 'down', 'past', 'towards', 'away', 'via'};

  /// Properti panggung gerak.
  String get moveProp => switch (scene) {
    'through' => 'tunnel',
    'across' || 'via' => 'bridge',
    'along' => 'river',
    'around' => 'tree',
    'over' => 'fence',
    'under_move' => 'bar',
    'into' || 'out_of' || 'onto' || 'off' || 'away' => 'box',
    'up' || 'down' => 'stairs',
    'past' || 'to' || 'from' => 'house',
    'towards' => 'ball',
    _ => '',
  };

  static const double houseX = 330, treeX = 330, stairX = 270;

  void _startMove(String id) {
    _queue.clear();
    _step = null;
    cat.reset();
    cat
      ..y = G
      ..surf = G
      ..face = 1.0;
    lid = id == 'out_of' ? 1 : 0;
    final List<_Step> L = <_Step>[];
    switch (id) {
      case 'to':
        cat.x = 70;
        L.add(_walkTo(houseX - 30));
      case 'from':
        cat.x = houseX - 30;
        cat.face = -1.0;
        L.add(_wait(0.4));
        L.add(_walkTo(60));
      case 'past':
        cat.x = 40;
        L.add(_walkTo(600));
      case 'towards':
        cat.x = 60;
        L.add(_walkTo(450));
      case 'away':
        cat.x = BX + BW + 30;
        L.add(_wait(0.3));
        L.add(_walkTo(40));
      case 'into':
        cat.x = _side + 60;
        L.add(_walkTo(_side + 4));
        L.add(_tween('lid', 1, 0.35));
        L.addAll(_jump(BX + 14, G - 58, peak: 80, z: 'in', surf: G - 58));
      case 'out_of':
        cat.x = BX + 14;
        cat.y = G - 58;
        cat.surf = G - 58;
        cat.z = 'in';
        L.add(_wait(0.5));
        L.addAll(_jump(_side + 30, G, peak: 30, z: 'front', surf: G));
        L.add(_walkTo(_side + 90));
      case 'onto':
        cat.x = _side + 60;
        L.add(_walkTo(_side + 4));
        L.addAll(_jump(BX + 16, top, peak: 55, surf: top));
      case 'off':
        cat.x = BX + 16;
        cat.y = top;
        cat.surf = top;
        L.add(_wait(0.5));
        L.addAll(_jump(_side + 30, G, peak: 40, surf: G));
      case 'through':
        cat.x = 50;
        L.add(_walkTo(150));
        L.add(_call(() => cat.z = 'tunnel'));
        L.add(_walkTo(500));
        L.add(_call(() => cat.z = 'front'));
        L.add(_walkTo(600));
      case 'across':
      case 'via':
        cat.x = 40;
        L.add(_walkTo(150));
        L.add(
          _Step(() => 2.2, (s, k) {
            cat.x = _lerp(150, 490, k);
            final double u = (cat.x - 150) / 340;
            cat.y = G - math.sin(u * math.pi) * 62;
            cat.surf = cat.y;
            cat.gait = s.v['g0']! + (cat.x - 150) / 12;
          }, init: (s) => s.v['g0'] = cat.gait),
        );
        L.add(_walkTo(600));
      case 'along':
        cat.x = 40;
        L.add(_walkTo(600, slow: true));
      case 'around':
        cat.x = treeX - 110;
        L.add(
          _Step(() => 3.2, (s, k) {
            final double a = math.pi + k * 2 * math.pi;
            cat.x = treeX + math.cos(a) * 110;
            final double depth = math.sin(a); // >0 = depan
            cat.y = G - 10 + depth * 18;
            cat.surf = cat.y;
            cat.s = 0.92 + 0.08 * depth;
            cat.z = depth < 0 ? 'behind' : 'front';
            cat.face = -math.sin(a) >= 0 ? 1.0 : -1.0;
            cat.gait = k * 40;
          }),
        );
      case 'over':
        cat.x = 70;
        L.add(_walkTo(250));
        L.addAll(_jump(410, G, peak: 95, dur: 0.7));
        L.add(_walkTo(560));
      case 'under_move':
        cat.x = 70;
        L.add(_walkTo(240));
        L.add(_tween('crouch', 1, 0.25));
        L.add(_walkTo(420, slow: true));
        L.add(_tween('crouch', 0, 0.25));
        L.add(_walkTo(560));
      case 'up':
        cat.x = stairX - 70;
        L.add(_walkTo(stairX - 30));
        for (int i = 1; i <= 4; i++) {
          L.addAll(_jump(stairX - 30 + i * 46, G - i * 34, peak: 26, surf: G - i * 34, dur: 0.36));
        }
      case 'down':
        cat.x = stairX - 30 + 4 * 46;
        cat.y = G - 4 * 34;
        cat.surf = cat.y;
        cat.face = -1.0;
        L.add(_wait(0.4));
        for (int i = 3; i >= 0; i--) {
          L.addAll(_jump(stairX - 30 + i * 46, G - i * 34, peak: 18, surf: G - i * 34, dur: 0.32));
        }
        L.add(_walkTo(stairX - 90));
    }
    L.add(
      _call(() {
        onArrive?.call(id);
        _looping = true;
        _loopWait = 1.8;
      }),
    );
    _queue.addAll(L);
    _looping = false;
  }

  void dispose() => repaint.dispose();
}

// ============================================================================
// PAINTER
// ============================================================================
class PrepScenePainter extends CustomPainter {
  final PrepEngine e;
  final bool dark;
  PrepScenePainter(this.e, this.dark) : super(repaint: e.repaint);

  static const Color _base = Color(0xFFF2A253), _dark = Color(0xFFD27F35);

  @override
  void paint(Canvas canvas, Size size) {
    final double k = math.min(size.width / PrepEngine.W, size.height / PrepEngine.H);
    canvas.save();
    canvas.translate((size.width - PrepEngine.W * k) / 2, (size.height - PrepEngine.H * k) / 2);
    canvas.scale(k);
    switch (e.mode) {
      case 'time':
        _time(canvas);
      case 'other':
        _floor(canvas);
        _other(canvas);
      case 'move':
        _floor(canvas, water: e.moveProp == 'bridge' || e.moveProp == 'river');
        _move(canvas);
      default:
        _floor(canvas);
        _place(canvas);
    }
    canvas.restore();
  }

  // ------------------------------------------------------------------ dasar
  void _floor(Canvas c, {bool water = false}) {
    const double G = PrepEngine.G;
    c.drawRect(const Rect.fromLTWH(-200, G - 4, PrepEngine.W + 400, 200), Paint()..color = dark ? const Color(0xFF101A30) : const Color(0xFFE1E8F3));
    c.drawRect(const Rect.fromLTWH(-200, G - 4, PrepEngine.W + 400, 1.2), Paint()..color = dark ? EnFx.cyan.withOpacity(0.35) : const Color(0xFFC9D4E6));
    if (water) {
      final Rect r = e.moveProp == 'river' ? const Rect.fromLTWH(-200, G + 10, PrepEngine.W + 400, 30) : const Rect.fromLTWH(170, G - 4, 300, 60);
      c.drawRect(r, Paint()..color = dark ? const Color(0xFF14406E) : const Color(0xFF93C5FD));
      final Paint w = Paint()
        ..color = Colors.white.withOpacity(0.35)
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke;
      for (int i = 0; i < 6; i++) {
        final double x = r.left + ((i * 70 + e.time * 30) % (r.width + 40)) - 20;
        c.drawLine(Offset(x, r.top + 10 + (i % 2) * 12), Offset(x + 18, r.top + 10 + (i % 2) * 12), w);
      }
    }
  }

  void _shadow(Canvas c, double x, double y, double w, double a) {
    c.save();
    c.translate(x, y);
    c.scale(1, 0.22);
    c.drawCircle(Offset.zero, w, Paint()..shader = ui.Gradient.radial(Offset.zero, w, [Colors.black.withOpacity(a), Colors.black.withOpacity(0)]));
    c.restore();
  }

  void _poly(Canvas c, List<Offset> p, Color fill, [Color? stroke]) {
    final Path path = Path()..addPolygon(p, true);
    c.drawPath(path, Paint()..color = fill);
    if (stroke != null) {
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = stroke,
      );
    }
  }

  // ------------------------------------------------------------------ kotak & kursi
  static const double _L0 = PrepEngine.BX - PrepEngine.BW, _R0 = PrepEngine.BX + PrepEngine.BW, _T0 = PrepEngine.G - PrepEngine.BH;

  void _boxBack(Canvas c) {
    const double dx = PrepEngine.DX, dy = PrepEngine.DY;
    _poly(c, const [Offset(_L0, _T0), Offset(_R0, _T0), Offset(_R0 + dx, _T0 + dy), Offset(_L0 + dx, _T0 + dy)], const Color(0xFF5B3A22));
  }

  void _boxFront(Canvas c, double lid) {
    const double dx = PrepEngine.DX, dy = PrepEngine.DY, G = PrepEngine.G;
    const Color edge = Color(0x59784626);
    c.drawPath(Path()..addPolygon(const [Offset(_L0, _T0), Offset(_R0, _T0), Offset(_R0, G), Offset(_L0, G)], true), Paint()..shader = ui.Gradient.linear(const Offset(_L0, _T0), const Offset(_R0, G), const [Color(0xFFE2AD72), Color(0xFFC98A4E)]));
    _poly(c, const [Offset(_R0, _T0), Offset(_R0 + dx, _T0 + dy), Offset(_R0 + dx, G + dy), Offset(_R0, G)], const Color(0xFFAA6F3B), edge);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(_L0 + 14, G - 30, 26, 17), const Radius.circular(3)), Paint()..color = Colors.white.withOpacity(0.75));
    final bool inside = lid > 0.5;
    final Offset lf = Offset(_lerp(60, -32, lid), _lerp(0, -52, lid)), rf = Offset(_lerp(-60, 32, lid), _lerp(0, -52, lid));
    const Offset a = Offset(_L0, _T0), b = Offset(_L0 + dx, _T0 + dy), cc = Offset(_R0, _T0), d = Offset(_R0 + dx, _T0 + dy);
    _poly(c, [a, b, b + lf, a + lf], inside ? const Color(0xFFB07A45) : const Color(0xFFECBD84), edge);
    _poly(c, [cc, d, d + rf, cc + rf], inside ? const Color(0xFFA46F3E) : const Color(0xFFE6B47A), edge);
    if (lid < 0.04) {
      const double bx = PrepEngine.BX;
      _poly(c, const [Offset(bx - 9, _T0), Offset(bx + 9, _T0), Offset(bx + 9 + dx, _T0 + dy), Offset(bx - 9 + dx, _T0 + dy)], const Color(0xD9965F2D));
      c.drawRect(const Rect.fromLTWH(bx - 9, _T0, 18, 20), Paint()..color = const Color(0xD9965F2D));
    }
  }

  void _chairBack(Canvas c) {
    const double cx = PrepEngine.CX, cs = PrepEngine.CS, G = PrepEngine.G;
    final Paint w = Paint()..color = const Color(0xFF7A4B2F);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(cx - 26, cs - 96, 11, 98), const Radius.circular(5)), w);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(cx + 62, cs - 96, 11, 98), const Radius.circular(5)), w);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(cx - 24, cs - 100, 96, 38), const Radius.circular(10)), Paint()..shader = ui.Gradient.linear(const Offset(0, cs - 100), const Offset(0, cs - 62), const [Color(0xFFA4683F), Color(0xFF8A5434)]));
    final Paint l = Paint()..color = const Color(0xFF6B412A);
    c.drawRect(const Rect.fromLTWH(cx - 22, cs + 2, 10, G - cs - 14), l);
    c.drawRect(const Rect.fromLTWH(cx + 58, cs + 2, 10, G - cs - 14), l);
  }

  void _chairFront(Canvas c) {
    const double cx = PrepEngine.CX, cs = PrepEngine.CS, G = PrepEngine.G;
    _poly(c, const [Offset(cx - 64, cs), Offset(cx + 64, cs), Offset(cx + 86, cs - 15), Offset(cx - 42, cs - 15)], const Color(0xFFC48A5C));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(cx - 66, cs - 2, 132, 13), const Radius.circular(5)), Paint()..shader = ui.Gradient.linear(const Offset(0, cs - 2), const Offset(0, cs + 11), const [Color(0xFFB87A4F), Color(0xFF8F5636)]));
    final Paint l = Paint()..color = const Color(0xFF7D4A2E);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(cx - 61, cs + 8, 11, G - cs - 8), const Radius.circular(4)), l);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(cx + 50, cs + 8, 11, G - cs - 8), const Radius.circular(4)), l);
  }

  void _ball(Canvas c, Offset p, double r, Color col) {
    c.drawCircle(p, r, Paint()..shader = ui.Gradient.radial(p + Offset(-r * 0.35, -r * 0.35), r * 1.3, [Color.lerp(col, Colors.white, 0.45)!, col, Color.lerp(col, Colors.black, 0.3)!], const [0, 0.55, 1]));
    c.drawArc(
      Rect.fromCircle(center: p, radius: r * 0.75),
      -0.4,
      2.2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.16
        ..color = Colors.white.withOpacity(0.55),
    );
  }

  void _house(Canvas c, double x, double a) {
    if (a <= 0.01) return;
    const double G = PrepEngine.G;
    c.saveLayer(Rect.fromLTWH(x - 120, G - 220, 240, 240), Paint()..color = Colors.white.withOpacity(a));
    c.drawRect(Rect.fromLTWH(x - 80, G - 120, 160, 120), Paint()..shader = ui.Gradient.linear(Offset(0, G - 120), Offset(0, G), const [Color(0xFFF1E2C4), Color(0xFFDCC59C)]));
    _poly(c, [Offset(x - 96, G - 118), Offset(x, G - 190), Offset(x + 96, G - 118)], const Color(0xFFD9534F));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 22, G - 70, 44, 70), const Radius.circular(6)), Paint()..color = const Color(0xFF7A4B2F));
    c.drawCircle(Offset(x + 12, G - 34), 3, Paint()..color = const Color(0xFFF5C451));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 64, G - 96, 30, 26), const Radius.circular(4)), Paint()..color = const Color(0xFF7DD3FC));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 34, G - 96, 30, 26), const Radius.circular(4)), Paint()..color = const Color(0xFF7DD3FC));
    c.restore();
  }

  // ------------------------------------------------------------------ kucing
  void _leg(Canvas c, double x, double y, double a, double len, Color col) {
    final double fx = x + math.sin(a) * len, fy = y + math.cos(a) * len;
    c.drawLine(
      Offset(x, y),
      Offset(fx, fy),
      Paint()
        ..color = col
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
    c.drawOval(Rect.fromCenter(center: Offset(fx + 2, fy - 1), width: 14, height: 9), Paint()..color = col);
  }

  void _cat(Canvas c) {
    final _Cat k = e.cat;
    if (k.alpha <= 0.01) return;
    final double t = e.time, cr = k.crouch;
    final double hov = k.hover * (52 + math.sin(t * 2.4) * 5);
    final bool layer = k.alpha < 0.99;
    if (layer) c.saveLayer(null, Paint()..color = Colors.white.withOpacity(k.alpha));
    c.save();
    c.translate(k.x, k.y - hov);
    c.scale(k.face * k.s * 0.86, k.s * 0.86);
    c.scale(1 + k.stretch * 0.6, 1 - k.stretch);
    final double lift = 24 * k.rear;
    final double legL = 30 * (1 - cr * 0.5);
    final double bodyY = -(legL + 19) - lift + math.sin(t * 2.2) * 0.8;
    final Offset hip = Offset(-30, bodyY + 8), sh = Offset(26, bodyY + 8);
    final bool air = k.air || k.hover > 0.05;
    final double amp = 0.55, g = k.gait;
    final double fa = air ? 0.75 : math.sin(g) * amp, fb = air ? 0.75 : -math.sin(g) * amp, ba = air ? -0.7 : -math.sin(g) * amp, bb = air ? -0.7 : math.sin(g) * amp;
    // ekor
    final double sway = math.sin(t * 2.6) * 10 - (k.rear > 0 ? 8 : 0);
    final Path tail = Path()
      ..moveTo(hip.dx - 12, bodyY - 2)
      ..cubicTo(hip.dx - 44, bodyY - 6, hip.dx - 46 + sway * 0.3, bodyY - 40, hip.dx - 30 + sway, bodyY - 58);
    c.drawPath(
      tail,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..color = _base,
    );
    c.drawLine(
      Offset(hip.dx - 36 + sway * 0.8, bodyY - 50),
      Offset(hip.dx - 30 + sway, bodyY - 58),
      Paint()
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..color = _dark,
    );
    _leg(c, hip.dx + 4, hip.dy, ba, legL + lift, _dark);
    _leg(c, sh.dx - 2, sh.dy, fa, legL * (1 - k.rear * 0.3), _dark);
    c.save();
    if (k.rear > 0) {
      c.translate(hip.dx, hip.dy);
      c.rotate(-1.05 * k.rear);
      c.translate(-hip.dx, -hip.dy);
    }
    c.drawOval(Rect.fromCenter(center: Offset(-2, bodyY), width: 92, height: 42 * (1 - cr * 0.12)), Paint()..shader = ui.Gradient.linear(Offset(0, bodyY - 21), Offset(0, bodyY + 21), const [Color(0xFFF7B56A), Color(0xFFE48B3C)]));
    c.drawOval(Rect.fromCenter(center: Offset(4, bodyY + 9), width: 60, height: 20), Paint()..color = const Color(0xFFFDE4C3));
    final Paint stripe = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = _dark;
    for (final double sx in const [-24.0, -10.0, 4.0]) {
      c.drawPath(
        Path()
          ..moveTo(sx, bodyY - 20)
          ..quadraticBezierTo(sx + 5, bodyY - 10, sx + 1, bodyY - 2),
        stripe,
      );
    }
    _leg(c, sh.dx + 6, sh.dy, fb, legL * (1 - k.rear * 0.3), _base);
    // kepala
    final double hx = sh.dx + 22, hy = bodyY - 20 + cr * 6 + math.sin(t * 2.2 + 1) * 0.8;
    _poly(c, [Offset(hx - 18, hy - 12), Offset(hx - 12, hy - 38), Offset(hx - 1, hy - 18)], _base);
    _poly(c, [Offset(hx + 4, hy - 19), Offset(hx + 16, hy - 38), Offset(hx + 20, hy - 10)], _base);
    _poly(c, [Offset(hx - 14, hy - 15), Offset(hx - 11, hy - 30), Offset(hx - 5, hy - 18)], const Color(0xFFF6B7B0));
    _poly(c, [Offset(hx + 7, hy - 19), Offset(hx + 15, hy - 30), Offset(hx + 16, hy - 14)], const Color(0xFFF6B7B0));
    c.drawOval(Rect.fromCenter(center: Offset(hx, hy), width: 50, height: 44), Paint()..shader = ui.Gradient.radial(Offset(hx - 6, hy - 8), 28, const [Color(0xFFF8BB73), Color(0xFFE8923F)]));
    final Paint mark = Paint()
      ..color = _dark
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(hx - 6, hy - 21), Offset(hx - 4, hy - 13), mark);
    c.drawLine(Offset(hx + 2, hy - 22), Offset(hx + 2, hy - 14), mark);
    c.drawOval(Rect.fromCenter(center: Offset(hx + 8, hy + 9), width: 26, height: 18), Paint()..color = const Color(0xFFFFF3E2));
    final double bl = e.blink < 0.13 ? 0.12 : 1;
    for (final double ex in [hx - 3, hx + 13]) {
      c.drawOval(Rect.fromCenter(center: Offset(ex, hy - 2), width: 8.4, height: 11.2 * bl), Paint()..color = const Color(0xFF2B2118));
      if (bl > 0.5) c.drawCircle(Offset(ex + 1.4, hy - 4), 1.5, Paint()..color = Colors.white);
    }
    _poly(c, [Offset(hx + 6, hy + 4), Offset(hx + 12, hy + 4), Offset(hx + 9, hy + 8)], const Color(0xFFE7787A));
    final Paint mouth = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xFF5B3A2A);
    c.drawPath(
      Path()
        ..moveTo(hx + 9, hy + 8)
        ..quadraticBezierTo(hx + 6, hy + 12, hx + 3, hy + 10)
        ..moveTo(hx + 9, hy + 8)
        ..quadraticBezierTo(hx + 12, hy + 12, hx + 15, hy + 10),
      mouth,
    );
    final Paint wh = Paint()
      ..strokeWidth = 1.1
      ..color = const Color(0x8C5A3C28);
    for (final double s in const [-1.0, 1.0]) {
      c.drawLine(Offset(hx + 16, hy + 7 + s * 2), Offset(hx + 34, hy + 4 + s * 6), wh);
      c.drawLine(Offset(hx + 1, hy + 7 + s * 2), Offset(hx - 14, hy + 4 + s * 6), wh);
    }
    c.drawCircle(Offset(hx - 9, hy + 6), 4, Paint()..color = const Color(0x59F08080));
    c.drawCircle(Offset(hx + 21, hy + 6), 4, Paint()..color = const Color(0x59F08080));
    _headExtra?.call(c, hx, hy);
    c.restore();
    _leg(c, hip.dx - 4, hip.dy, bb, legL + lift, _base);
    c.restore();
    if (layer) c.restore();
  }

  void Function(Canvas c, double hx, double hy)? _headExtra;

  void _catShadow(Canvas c) {
    final _Cat k = e.cat;
    if (k.alpha <= 0.01 || k.z == 'in' || k.z == 'tunnel') return;
    final double hov = k.hover * 52, airH = math.max(0, k.surf - k.y) + hov;
    _shadow(c, k.x, k.surf + 3, 44 * k.s * _clamp(1 - airH / 220, 0.45, 1), 0.28 * _clamp(1 - airH / 200, 0.35, 1));
  }

  // ------------------------------------------------------------------ tempat
  void _place(Canvas c) {
    const double G = PrepEngine.G;
    _shadow(c, PrepEngine.BX + 18, G + 2, 100, 0.22);
    _shadow(c, PrepEngine.CX + 10, G + 2, 92, 0.18);
    _house(c, 60, e.house);
    if (e.balls > 0.01) _balls(c, e.balls, back: true);
    _catShadow(c);
    final String z = e.cat.z;
    if (z == 'behind') _cat(c);
    _boxBack(c);
    if (z == 'in') _cat(c);
    _boxFront(c, e.lid);
    _chairBack(c);
    if (z == 'front') _cat(c);
    _chairFront(c);
    if (e.balls > 0.01) _balls(c, e.balls, back: false);
  }

  static const List<Offset> _ballPos = [Offset(44, -10), Offset(150, -8), Offset(78, 18), Offset(172, 22), Offset(30, 26)];
  static const List<Color> _ballCol = [Color(0xFF60A5FA), Color(0xFFF472B6), Color(0xFF34D399), Color(0xFFFBBF24), Color(0xFFA78BFA)];

  void _balls(Canvas c, double a, {required bool back}) {
    for (int i = 0; i < _ballPos.length; i++) {
      final Offset b = _ballPos[i];
      if ((b.dy < 0) != back) continue;
      _ball(c, Offset(b.dx, PrepEngine.G + b.dy - 14 * a), 14 * a, _ballCol[i]);
    }
  }

  // ------------------------------------------------------------------ gerak
  void _move(Canvas c) {
    const double G = PrepEngine.G;
    final String p = e.moveProp;
    final String z = e.cat.z;
    switch (p) {
      case 'box':
        _shadow(c, PrepEngine.BX + 18, G + 2, 100, 0.22);
        _catShadow(c);
        _boxBack(c);
        if (z == 'in') _cat(c);
        _boxFront(c, e.lid);
        if (z != 'in') _cat(c);
      case 'house':
        _house(c, PrepEngine.houseX, 1);
        _catShadow(c);
        _cat(c);
      case 'ball':
        _shadow(c, 480, G + 2, 26, 0.25);
        _ball(c, Offset(480, G - 16), 16, const Color(0xFFF472B6));
        _catShadow(c);
        _cat(c);
      case 'tunnel':
        _tunnel(c, back: true);
        _catShadow(c);
        if (z == 'tunnel') _cat(c);
        _tunnel(c, back: false);
        if (z != 'tunnel') _cat(c);
      case 'bridge':
        _bridge(c);
        _catShadow(c);
        _cat(c);
      case 'river':
        _catShadow(c);
        _cat(c);
      case 'tree':
        if (z == 'behind') {
          _catShadow(c);
          _cat(c);
        }
        _tree(c);
        if (z != 'behind') {
          _catShadow(c);
          _cat(c);
        }
      case 'fence':
        _catShadow(c);
        _fence(c);
        _cat(c);
      case 'bar':
        _bar(c, back: true);
        _catShadow(c);
        _cat(c);
        _bar(c, back: false);
      case 'stairs':
        _stairs(c);
        _catShadow(c);
        _cat(c);
    }
  }

  void _tunnel(Canvas c, {required bool back}) {
    const double G = PrepEngine.G, x0 = 180, x1 = 470, h = 110;
    if (back) {
      c.drawRect(const Rect.fromLTRB(x0, G - h, x1, G), Paint()..color = const Color(0xFF3B2A4A));
      return;
    }
    final Path body = Path()
      ..moveTo(x0, G)
      ..lineTo(x0, G - h + 40)
      ..quadraticBezierTo(x0, G - h, x0 + 40, G - h)
      ..lineTo(x1 - 40, G - h)
      ..quadraticBezierTo(x1, G - h, x1, G - h + 40)
      ..lineTo(x1, G)
      ..close();
    // dinding depan menutupi bagian dalam, kecuali kedua mulut terowongan
    c.save();
    c.clipRect(const Rect.fromLTRB(x0 + 34, G - h - 4, x1 - 34, G + 2));
    c.drawPath(body, Paint()..shader = ui.Gradient.linear(const Offset(0, G - h), const Offset(0, G), const [Color(0xFF8B5CF6), Color(0xFF6D28D9)]));
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withOpacity(0.18);
    for (double x = x0 + 60; x < x1 - 40; x += 36) {
      c.drawLine(Offset(x, G - h + 4), Offset(x, G - 2), ring);
    }
    c.restore();
    for (final double ex in const [x0, x1]) {
      c.drawOval(
        Rect.fromCenter(center: Offset(ex, G - h / 2), width: 70, height: h),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..color = const Color(0xFFA78BFA),
      );
    }
  }

  void _bridge(Canvas c) {
    const double G = PrepEngine.G;
    final Path deck = Path();
    for (int i = 0; i <= 40; i++) {
      final double u = i / 40, x = 150 + 340 * u, y = G - math.sin(u * math.pi) * 62;
      if (i == 0) {
        deck.moveTo(x, y);
      } else {
        deck.lineTo(x, y);
      }
    }
    c.drawPath(
      deck,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF9A6B45),
    );
    final Paint rail = Paint()
      ..strokeWidth = 3
      ..color = const Color(0xFF7A4B2F);
    for (int i = 1; i < 10; i++) {
      final double u = i / 10, x = 150 + 340 * u, y = G - math.sin(u * math.pi) * 62;
      c.drawLine(Offset(x, y), Offset(x, y - 26), rail);
    }
    final Path top = Path();
    for (int i = 0; i <= 40; i++) {
      final double u = i / 40, x = 150 + 340 * u, y = G - math.sin(u * math.pi) * 62 - 26;
      if (i == 0) {
        top.moveTo(x, y + 18);
      } else {
        top.lineTo(x, y);
      }
    }
    c.drawPath(
      top,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFF7A4B2F),
    );
  }

  void _tree(Canvas c) {
    const double G = PrepEngine.G, x = PrepEngine.treeX;
    _shadow(c, x, G + 2, 70, 0.25);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(x - 13, G - 110, 26, 112), const Radius.circular(8)), Paint()..shader = ui.Gradient.linear(const Offset(x - 13, 0), const Offset(x + 13, 0), const [Color(0xFF8B5A3C), Color(0xFF6B412A)]));
    for (final List<double> b in const [
      [x - 40, G - 140, 46.0],
      [x + 38, G - 146, 44.0],
      [x, G - 182, 54.0],
      [x - 8, G - 130, 40.0],
    ]) {
      c.drawCircle(Offset(b[0], b[1]), b[2], Paint()..shader = ui.Gradient.radial(Offset(b[0] - b[2] * 0.3, b[1] - b[2] * 0.3), b[2] * 1.3, const [Color(0xFF86EFAC), Color(0xFF16A34A)]));
    }
  }

  void _fence(Canvas c) {
    const double G = PrepEngine.G, x = 330;
    final Paint w = Paint()..color = const Color(0xFFE7C9A0);
    for (int i = -2; i <= 2; i++) {
      final double px = x + i * 22;
      c.drawPath(
        Path()
          ..moveTo(px - 8, G)
          ..lineTo(px - 8, G - 62)
          ..lineTo(px, G - 72)
          ..lineTo(px + 8, G - 62)
          ..lineTo(px + 8, G)
          ..close(),
        w,
      );
    }
    c.drawRect(const Rect.fromLTWH(x - 58, G - 50, 116, 8), Paint()..color = const Color(0xFFC9A57A));
    c.drawRect(const Rect.fromLTWH(x - 58, G - 22, 116, 8), Paint()..color = const Color(0xFFC9A57A));
  }

  void _bar(Canvas c, {required bool back}) {
    const double G = PrepEngine.G, x = 330;
    final Paint post = Paint()..color = back ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
    if (back) {
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(x + 50, G - 80, 10, 74), const Radius.circular(4)), post);
      return;
    }
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(x - 70, G - 74, 10, 76), const Radius.circular(4)), post);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(x - 72, G - 60, 140, 10), const Radius.circular(5)), Paint()..shader = ui.Gradient.linear(const Offset(x - 72, 0), const Offset(x + 68, 0), const [Color(0xFFF43F5E), Color(0xFFFB7185)]));
  }

  void _stairs(Canvas c) {
    const double G = PrepEngine.G, x0 = PrepEngine.stairX - 30 + 23;
    for (int i = 1; i <= 4; i++) {
      final double x = x0 + (i - 1) * 46;
      c.drawRect(Rect.fromLTWH(x, G - i * 34, 46 * (5 - i) + 30, 34), Paint()..color = Color.lerp(const Color(0xFF94A3B8), const Color(0xFFCBD5E1), i / 4)!);
      c.drawRect(Rect.fromLTWH(x, G - i * 34, 46 * (5 - i) + 30, 3), Paint()..color = Colors.white.withOpacity(0.5));
    }
  }

  // ------------------------------------------------------------------ lainnya
  void _other(Canvas c) {
    const double G = PrepEngine.G;
    final double t = e.time, p = e.phase;
    final String s = e.scene;
    _headExtra = null;
    if (s == 'o_like') {
      _headExtra = (c, hx, hy) {
        final double pulse = 1 + 0.06 * math.sin(t * 6);
        for (int i = 0; i < 14; i++) {
          final double a = i / 14 * math.pi * 2;
          c.drawCircle(Offset(hx + math.cos(a) * 26 * pulse, hy + math.sin(a) * 24 * pulse), 9, Paint()..color = const Color(0xFFB45309));
        }
      };
    }
    if (s == 'o_as') {
      _headExtra = (c, hx, hy) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(hx - 20, hy - 40, 40, 16), const Radius.circular(4)), Paint()..color = const Color(0xFF1E3A8A));
        c.drawRect(Rect.fromLTWH(hx - 24, hy - 26, 48, 5), Paint()..color = const Color(0xFF0F172A));
        c.drawCircle(Offset(hx, hy - 32), 4, Paint()..color = const Color(0xFFFACC15));
      };
    }
    // hujan di belakang
    if (s == 'o_despite' || s == 'o_because') _rain(c, t);
    _shadow(c, e.cat.x, G + 3, 44, 0.28);
    switch (s) {
      case 'o_with':
        final double bx = 360 + math.sin(t * 2.4) * 26;
        _shadow(c, bx, G + 2, 20, 0.25);
        _ball(c, Offset(bx, G - 15), 15, const Color(0xFF60A5FA));
      case 'o_without':
        _shadow(c, 380, G + 2, 20, 0.2);
        _ball(c, Offset(380, G - 15), 15, const Color(0xFF60A5FA).withOpacity(0.35));
        _cross(c, const Offset(380, G - 15), 22, p);
      case 'o_by':
        _bus(c, -160 + (p * 1.2 % 1) * 960);
      case 'o_about':
        _book(c, const Offset(400, G - 40), withCat: true);
      case 'o_for':
        _gift(c, Offset(380, G - 30 - math.max(0, math.sin(t * 4)) * 8));
      case 'o_of':
        _cup(c, const Offset(380, G - 30), const Color(0xFFFFFFFF), steam: t);
      case 'o_except':
        for (int i = 0; i < 5; i++) {
          final bool odd = i == 3;
          final Offset bp = Offset(330.0 + i * 46, G - 15);
          _ball(c, bp, 15, odd ? const Color(0xFFF43F5E) : const Color(0xFF60A5FA));
          if (odd) {
            c.drawCircle(
              bp,
              21 + 3 * math.sin(t * 5),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2
                ..color = EnFx.cyan,
            );
          }
        }
      case 'o_despite':
        final double bx = 380 + math.sin(t * 2.4) * 30;
        _ball(c, Offset(bx, G - 15), 15, const Color(0xFFFBBF24));
      case 'o_because':
        for (int i = 0; i < 4; i++) {
          final double yy = (G - 60 + ((t * 40 + i * 13) % 40));
          c.drawCircle(Offset(e.cat.x - 20 + i * 14, yy), 2.4, Paint()..color = const Color(0xFF7DD3FC));
        }
      case 'o_instead':
        _cup(c, const Offset(360, G - 30), Colors.white, steam: t);
        _check(c, const Offset(360, G - 82), p);
        _cup(c, const Offset(450, G - 30), const Color(0xFF93C5FD));
        _cross(c, const Offset(450, G - 30), 26, p);
      case 'o_according':
        _book(c, const Offset(400, G - 40));
        _bubble(c, const Offset(300, G - 150), 'cats sleep a lot');
      case 'o_addition':
        _ball(c, const Offset(360, G - 15), 15, const Color(0xFF60A5FA));
        _plus(c, const Offset(400, G - 18));
        _yarn(c, Offset(445, G - 16), t);
      case 'o_behalf':
        _sign(c, Offset(e.cat.x + 60, G - 120));
    }
    _cat(c);
    _headExtra = null;
  }

  void _rain(Canvas c, double t) {
    c.drawOval(const Rect.fromLTWH(170, 30, 180, 60), Paint()..color = const Color(0xFF94A3B8));
    c.drawOval(const Rect.fromLTWH(220, 14, 120, 60), Paint()..color = const Color(0xFFA8B4C6));
    final Paint d = Paint()
      ..color = const Color(0xFF60A5FA)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 14; i++) {
      final double x = 180 + (i * 37) % 170, y = 90 + ((t * 160 + i * 41) % 190);
      c.drawLine(Offset(x, y), Offset(x - 3, y + 10), d);
    }
  }

  void _cross(Canvas c, Offset p, double r, double ph) {
    final double k = _clamp(ph * 3, 0, 1);
    final Paint x = Paint()
      ..color = EnFx.bad
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    c.drawLine(p + Offset(-r, -r), p + Offset(-r + 2 * r * k, -r + 2 * r * k), x);
    if (k >= 1) c.drawLine(p + Offset(r, -r), p + Offset(-r, r), x);
  }

  void _check(Canvas c, Offset p, double ph) {
    final Paint x = Paint()
      ..color = EnFx.good
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    c.drawPath(
      Path()
        ..moveTo(p.dx - 12, p.dy)
        ..lineTo(p.dx - 3, p.dy + 9)
        ..lineTo(p.dx + 14, p.dy - 10),
      x,
    );
  }

  void _plus(Canvas c, Offset p) {
    final Paint x = Paint()
      ..color = EnFx.cyan
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    c.drawLine(p + const Offset(-9, 0), p + const Offset(9, 0), x);
    c.drawLine(p + const Offset(0, -9), p + const Offset(0, 9), x);
  }

  void _yarn(Canvas c, Offset p, double t) {
    c.drawCircle(p, 17, Paint()..color = const Color(0xFFF472B6));
    final Paint l = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xFFBE185D);
    for (int i = 0; i < 4; i++) {
      c.drawArc(Rect.fromCircle(center: p, radius: 14 - i * 3.0), i * 0.8, 3.2, false, l);
    }
    c.drawPath(
      Path()
        ..moveTo(p.dx + 15, p.dy + 8)
        ..quadraticBezierTo(p.dx + 40, p.dy + 20 + math.sin(t * 3) * 4, p.dx + 60, p.dy + 14),
      l,
    );
  }

  void _bus(Canvas c, double x) {
    const double G = PrepEngine.G;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, G - 96, 170, 80), const Radius.circular(14)), Paint()..shader = ui.Gradient.linear(Offset(0, G - 96), Offset(0, G - 16), const [Color(0xFFFACC15), Color(0xFFEAB308)]));
    for (int i = 0; i < 4; i++) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 12 + i * 38, G - 84, 30, 26), const Radius.circular(5)), Paint()..color = const Color(0xFF7DD3FC));
    }
    for (final double wx in [x + 36, x + 134]) {
      c.drawCircle(Offset(wx, G - 14), 15, Paint()..color = const Color(0xFF1F2937));
      c.drawCircle(Offset(wx, G - 14), 6, Paint()..color = const Color(0xFF9CA3AF));
    }
  }

  void _book(Canvas c, Offset p, {bool withCat = false}) {
    final Path l = Path()
      ..moveTo(p.dx, p.dy - 34)
      ..quadraticBezierTo(p.dx - 30, p.dy - 44, p.dx - 62, p.dy - 36)
      ..lineTo(p.dx - 62, p.dy + 26)
      ..quadraticBezierTo(p.dx - 30, p.dy + 18, p.dx, p.dy + 30)
      ..close();
    final Path r = Path()
      ..moveTo(p.dx, p.dy - 34)
      ..quadraticBezierTo(p.dx + 30, p.dy - 44, p.dx + 62, p.dy - 36)
      ..lineTo(p.dx + 62, p.dy + 26)
      ..quadraticBezierTo(p.dx + 30, p.dy + 18, p.dx, p.dy + 30)
      ..close();
    c.drawPath(l, Paint()..color = const Color(0xFFF8FAFC));
    c.drawPath(r, Paint()..color = const Color(0xFFE2E8F0));
    c.drawLine(
      Offset(p.dx, p.dy - 34),
      Offset(p.dx, p.dy + 30),
      Paint()
        ..color = const Color(0xFF94A3B8)
        ..strokeWidth = 1.5,
    );
    final Paint ln = Paint()
      ..color = const Color(0xFF94A3B8)
      ..strokeWidth = 2;
    for (int i = 0; i < 4; i++) {
      c.drawLine(Offset(p.dx + 10, p.dy - 20 + i * 11.0), Offset(p.dx + 52, p.dy - 22 + i * 11.0), ln);
    }
    if (withCat) {
      c.drawCircle(Offset(p.dx - 31, p.dy - 4), 14, Paint()..color = _base);
      _poly(c, [Offset(p.dx - 43, p.dy - 10), Offset(p.dx - 40, p.dy - 26), Offset(p.dx - 32, p.dy - 16)], _base);
      _poly(c, [Offset(p.dx - 30, p.dy - 16), Offset(p.dx - 22, p.dy - 26), Offset(p.dx - 19, p.dy - 10)], _base);
    } else {
      for (int i = 0; i < 4; i++) {
        c.drawLine(Offset(p.dx - 52, p.dy - 22 + i * 11.0), Offset(p.dx - 10, p.dy - 20 + i * 11.0), ln);
      }
    }
  }

  void _gift(Canvas c, Offset p) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: p, width: 60, height: 50), const Radius.circular(6)), Paint()..color = const Color(0xFFF43F5E));
    c.drawRect(Rect.fromCenter(center: p + const Offset(0, -27), width: 68, height: 12), Paint()..color = const Color(0xFFFB7185));
    c.drawRect(Rect.fromCenter(center: p + const Offset(0, -2), width: 11, height: 62), Paint()..color = const Color(0xFFFACC15));
    c.drawOval(Rect.fromCenter(center: p + const Offset(-12, -40), width: 24, height: 14), Paint()..color = const Color(0xFFFACC15));
    c.drawOval(Rect.fromCenter(center: p + const Offset(12, -40), width: 24, height: 14), Paint()..color = const Color(0xFFFACC15));
  }

  void _cup(Canvas c, Offset p, Color drink, {double? steam}) {
    final Path cup = Path()
      ..moveTo(p.dx - 24, p.dy - 26)
      ..lineTo(p.dx + 24, p.dy - 26)
      ..lineTo(p.dx + 18, p.dy + 26)
      ..lineTo(p.dx - 18, p.dy + 26)
      ..close();
    c.drawPath(cup, Paint()..color = Colors.white.withOpacity(0.85));
    c.drawRect(Rect.fromLTWH(p.dx - 21, p.dy - 18, 42, 8), Paint()..color = drink);
    c.drawPath(
      cup,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF94A3B8),
    );
    c.drawArc(
      Rect.fromCenter(center: p + const Offset(26, 0), width: 18, height: 24),
      -1.4,
      2.8,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFF94A3B8),
    );
    if (steam != null) {
      final Paint st = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x6694A3B8);
      for (int i = -1; i <= 1; i++) {
        final double x = p.dx + i * 10.0, ph = steam * 2 + i;
        c.drawPath(
          Path()
            ..moveTo(x, p.dy - 32)
            ..quadraticBezierTo(x + 6 * math.sin(ph), p.dy - 42, x, p.dy - 52),
          st,
        );
      }
    }
  }

  void _bubble(Canvas c, Offset p, String text) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(p.dx, p.dy, 170, 44), const Radius.circular(14)), Paint()..color = EnFx.dark ? const Color(0xFF1B2440) : Colors.white);
    _poly(c, [Offset(p.dx + 120, p.dy + 44), Offset(p.dx + 140, p.dy + 44), Offset(p.dx + 136, p.dy + 60)], EnFx.dark ? const Color(0xFF1B2440) : Colors.white);
    _label(c, '"$text"', Offset(p.dx + 85, p.dy + 13), EnFx.ink, 13, italic: true);
  }

  void _sign(Canvas c, Offset p) {
    c.drawRect(Rect.fromLTWH(p.dx - 3, p.dy + 30, 6, 90), Paint()..color = const Color(0xFF7A4B2F));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(p.dx - 60, p.dy - 10, 120, 50), const Radius.circular(8)), Paint()..color = EnFx.dark ? const Color(0xFF1B2440) : Colors.white);
    _label(c, 'For my friends!', Offset(p.dx, p.dy + 6), EnFx.ink, 12, bold: true);
    for (int i = 0; i < 3; i++) {
      c.drawCircle(Offset(p.dx + 80 + i * 26, PrepEngine.G - 16), 13, Paint()..color = [const Color(0xFF9CA3AF), const Color(0xFFFDE68A), const Color(0xFF1F2937)][i]);
    }
  }

  // ------------------------------------------------------------------ waktu
  final Map<String, TextPainter> _tp = <String, TextPainter>{};
  void _label(Canvas c, String s, Offset at, Color col, double size, {bool bold = false, bool mono = false, bool italic = false}) {
    final String key = '$s|$size|$bold|$mono|$italic|${col.value}';
    final TextPainter tp = _tp[key] ??= (TextPainter(
      text: TextSpan(
        text: s,
        style: mono ? EnFx.mono(size, col) : TextStyle(fontSize: size, color: col, fontWeight: bold ? FontWeight.w600 : FontWeight.w400, fontStyle: italic ? FontStyle.italic : FontStyle.normal),
      ),
      textDirection: TextDirection.ltr,
    )..layout());
    if (_tp.length > 200) _tp.clear();
    tp.paint(c, at - Offset(tp.width / 2, 0));
  }

  void _time(Canvas c) {
    final double p = e.phase;
    final String s = e.scene;
    final Color ink = EnFx.ink, sub = EnFx.sub;
    final Color cy = EnFx.dark ? EnFx.cyan : const Color(0xFF0891B2);
    switch (s) {
      case 't_at':
      case 't_past':
        _clock(c, const Offset(320, 160), 112, s == 't_at' ? 7.0 : 7.5, s == 't_past', p);
        _label(c, s == 't_at' ? 'at 7 o\'clock' : 'half past seven = 7.30', const Offset(320, 288), cy, 15, mono: true);
      case 't_on':
        const List<String> days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        for (int i = 0; i < 7; i++) {
          final Rect r = Rect.fromLTWH(46.0 + i * 80, 96, 68, 96);
          final bool on = i == 0;
          final double pulse = on ? 1 + 0.04 * math.sin(e.time * 4) : 1;
          c.save();
          c.translate(r.center.dx, r.center.dy);
          c.scale(pulse);
          c.translate(-r.center.dx, -r.center.dy);
          c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(12)), Paint()..color = on ? cy.withOpacity(0.16) : EnFx.surface);
          c.drawRRect(
            RRect.fromRectAndRadius(r, const Radius.circular(12)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = on ? 2 : 1
              ..color = on ? cy : EnFx.line,
          );
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left, r.top, r.width, 26), const Radius.circular(12)), Paint()..color = on ? cy : EnFx.surface2);
          _label(c, days[i], Offset(r.center.dx, r.top + 5), on ? EnFx.onGrad : sub, 12, bold: true);
          _label(c, '${15 + i}', Offset(r.center.dx, r.top + 40), on ? ink : sub, 24, bold: true);
          c.restore();
        }
        _label(c, 'on Monday · on 17 August · on my birthday', const Offset(320, 230), cy, 14, mono: true);
      case 't_in':
        const List<String> m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
        const int hi = 6;
        for (int i = 0; i < 12; i++) {
          final Rect r = Rect.fromLTWH(28.0 + i * 49, 110, 44, 64);
          final bool on = i == hi;
          c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(10)), Paint()..color = on ? cy.withOpacity(0.18) : EnFx.surface);
          c.drawRRect(
            RRect.fromRectAndRadius(r, const Radius.circular(10)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = on ? 2 : 1
              ..color = on ? cy : EnFx.line,
          );
          _label(c, m[i], Offset(r.center.dx, r.top + 22), on ? ink : sub, 12, bold: on);
        }
        final double sx = 28.0 + 6 * 49 + 22;
        c.drawCircle(Offset(sx, 84 + math.sin(e.time * 3) * 4), 7, Paint()..color = cy);
        _label(c, 'in July · in 2025 · in the morning', const Offset(320, 210), cy, 14, mono: true);
      default:
        _timeline(c, s, p, cy);
    }
  }

  void _clock(Canvas c, Offset o, double r, double hour, bool half, double p) {
    final Color ink = EnFx.ink;
    final Color cy = EnFx.dark ? EnFx.cyan : const Color(0xFF0891B2);
    c.drawCircle(o, r + 8, Paint()..color = cy.withOpacity(0.10));
    c.drawCircle(o, r, Paint()..color = EnFx.surface);
    c.drawCircle(
      o,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = cy.withOpacity(0.6),
    );
    for (int i = 0; i < 12; i++) {
      final double a = i / 12 * 2 * math.pi - math.pi / 2;
      c.drawLine(
        o + Offset(math.cos(a), math.sin(a)) * (r - 6),
        o + Offset(math.cos(a), math.sin(a)) * (r - (i % 3 == 0 ? 20 : 12)),
        Paint()
          ..strokeWidth = i % 3 == 0 ? 3 : 1.5
          ..color = EnFx.sub,
      );
    }
    if (half) {
      final double sweep = math.pi * _clamp(p * 1.5, 0, 1);
      c.drawArc(Rect.fromCircle(center: o, radius: r - 30), -math.pi / 2, sweep, true, Paint()..color = cy.withOpacity(0.18));
    }
    // jarum menit berputar menuju posisinya lalu berhenti
    final double settle = _clamp(p * 1.6, 0, 1);
    final double minute = half ? 30 : 0;
    final double mAng = (minute / 60) * 2 * math.pi - math.pi / 2 + (1 - _ease(settle)) * -math.pi * 2;
    final double hAng = ((hour % 12) / 12) * 2 * math.pi - math.pi / 2;
    c.drawLine(
      o,
      o + Offset(math.cos(hAng), math.sin(hAng)) * (r * 0.5),
      Paint()
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..color = ink,
    );
    c.drawLine(
      o,
      o + Offset(math.cos(mAng), math.sin(mAng)) * (r * 0.78),
      Paint()
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = cy,
    );
    c.drawCircle(o, 7, Paint()..color = cy);
  }

  /// Garis waktu umum untuk since, for, during, before, after, until, by, from…to,
  /// between, within, throughout, ago.
  void _timeline(Canvas c, String s, double p, Color cy) {
    const double y = 190, x0 = 50, x1 = 590;
    final Color sub = EnFx.sub, ink = EnFx.ink;
    final Paint axis = Paint()
      ..color = sub
      ..strokeWidth = 2;
    c.drawLine(const Offset(x0, y), const Offset(x1, y), axis);
    _poly(c, const [Offset(x1, y), Offset(x1 - 10, y - 6), Offset(x1 - 10, y + 6)], sub);
    final double grow = _ease(_clamp(p * 1.4, 0, 1));
    void bar(double a, double b, {Color? col, double h = 16}) {
      final double bb = _lerp(a, b, grow);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(a, y - h / 2, bb, y + h / 2), const Radius.circular(8)), Paint()..shader = ui.Gradient.linear(Offset(a, 0), Offset(math.max(a + 1, bb), 0), [col ?? EnFx.indigo, (col ?? EnFx.cyan).withOpacity(0.9)]));
    }

    void mark(double x, String top, {String? bottom, Color? col, bool flag = false}) {
      final Color cc = col ?? ink;
      c.drawLine(
        Offset(x, y - 46),
        Offset(x, y + 10),
        Paint()
          ..strokeWidth = 2
          ..color = cc,
      );
      if (flag) _poly(c, [Offset(x, y - 46), Offset(x + 22, y - 39), Offset(x, y - 32)], EnFx.bad);
      _label(c, top, Offset(x, y - 70), cc, 12, bold: true);
      if (bottom != null) _label(c, bottom, Offset(x, y + 16), sub, 11, mono: true);
    }

    void now(double x) => mark(x, 'NOW', col: const Color(0xFFF59E0B));
    switch (s) {
      case 't_since':
        bar(140, 470);
        mark(140, 'since 2020', bottom: 'titik awal', col: cy);
        now(470);
        _label(c, 'I have lived here since 2020.', const Offset(320, 260), ink, 14);
      case 't_for':
        bar(250, 470);
        c.drawLine(
          const Offset(250, y - 30),
          const Offset(470, y - 30),
          Paint()
            ..strokeWidth = 1.5
            ..color = cy,
        );
        _label(c, 'for two hours', const Offset(360, y - 54), cy, 13, mono: true);
        now(470);
        _label(c, 'lamanya → for · titik awal → since', const Offset(320, 260), sub, 13);
      case 't_during':
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(220, y - 26, 420, y + 26), const Radius.circular(12)), Paint()..color = cy.withOpacity(0.16));
        _label(c, 'THE TEST', const Offset(320, y - 8), cy, 13, mono: true);
        _label(c, 'during the test → sepanjang ujian berlangsung', const Offset(320, 260), sub, 13);
      case 't_before':
      case 't_after':
        mark(320, 'lunch', bottom: '12.00', col: cy);
        final double ax = s == 't_before' ? 220 : 420;
        final double pop = _clamp(p * 2, 0, 1);
        c.drawCircle(Offset(ax, y), 10 * pop, Paint()..color = const Color(0xFFF472B6));
        _label(c, s == 't_before' ? 'wash hands' : 'play football', Offset(ax, y + 18), ink, 12, bold: true);
        _label(c, s == 't_before' ? 'before lunch ←' : '→ after lunch', const Offset(320, 260), cy, 14, mono: true);
      case 't_until':
        now(150);
        bar(150, 470);
        mark(470, 'until 9 p.m.', bottom: 'toko tutup', col: cy);
        _label(c, 'terus buka sampai pukul 9', const Offset(320, 260), sub, 13);
      case 't_by':
        now(150);
        mark(470, 'by Friday', bottom: 'batas akhir', col: EnFx.bad, flag: true);
        final double dx = _lerp(150, 360, grow);
        c.drawCircle(Offset(dx, y), 9, Paint()..color = EnFx.good);
        if (grow > 0.95) _check(c, Offset(dx, y - 30), 1);
        _label(c, 'selesai kapan saja SEBELUM Jumat', const Offset(320, 260), sub, 13);
      case 't_from_to':
        bar(200, 440);
        mark(200, 'from 7', col: cy);
        mark(440, 'to 9', col: cy);
      case 't_between':
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(240, y - 22, 400, y + 22), const Radius.circular(12)), Paint()..color = cy.withOpacity(0.16));
        mark(240, '6', col: cy);
        mark(400, '7', col: cy);
        final double ph = 320 + math.sin(e.time * 2) * 50;
        c.drawCircle(Offset(ph, y), 8, Paint()..color = const Color(0xFFF472B6));
        _label(c, 'between six and seven', const Offset(320, 260), cy, 14, mono: true);
      case 't_within':
        now(180);
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(180, y - 22, 420, y + 22), const Radius.circular(12)), Paint()..color = cy.withOpacity(0.14));
        mark(420, '+1 hour', col: cy);
        final double rx = _lerp(180, 330, grow);
        c.drawCircle(Offset(rx, y), 9, Paint()..color = EnFx.good);
        _label(c, 'tidak lebih dari satu jam', const Offset(320, 260), sub, 13);
      case 't_throughout':
        bar(70, 570);
        for (int i = 0; i < 8; i++) {
          final double x = 90 + i * 64.0, dy = (e.time * 60 + i * 17) % 40;
          c.drawLine(
            Offset(x, y - 70 + dy),
            Offset(x - 3, y - 60 + dy),
            Paint()
              ..strokeWidth = 2
              ..color = const Color(0xFF60A5FA),
          );
        }
        _label(c, 'throughout the day → sepanjang hari', const Offset(320, 260), cy, 14, mono: true);
      case 't_ago':
        now(470);
        final double ax = _lerp(470, 200, grow);
        c.drawLine(
          Offset(470, y - 24),
          Offset(ax, y - 24),
          Paint()
            ..strokeWidth = 2
            ..color = cy,
        );
        _poly(c, [Offset(ax, y - 24), Offset(ax + 10, y - 30), Offset(ax + 10, y - 18)], cy);
        if (grow > 0.95) mark(200, 'two days ago', col: cy);
        _label(c, 'hitung mundur dari sekarang', const Offset(320, 260), sub, 13);
    }
  }

  @override
  bool shouldRepaint(covariant PrepScenePainter o) => o.e != e || o.dark != dark;
}

/// Widget panggung: Ticker sendiri, tanpa setState. [scene] diganti dari luar.
class PrepStage extends StatefulWidget {
  final PrepEngine engine;
  final double height;
  const PrepStage({super.key, required this.engine, this.height = 236});
  @override
  State<PrepStage> createState() => _PrepStageState();
}

class _PrepStageState extends State<PrepStage> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _acc = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration el) {
    final double dt = ((el - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = el;
    // saat diam (tidak ada gerak) cukup ±30 fps
    _acc += dt;
    if (!widget.engine.busy && widget.engine.mode == 'place' && _acc < 1 / 30) return;
    widget.engine.tick(_acc);
    _acc = 0;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: EnFx.stage,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: EnFx.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: EnFxDots(EnFx.dots)),
            CustomPaint(painter: PrepScenePainter(widget.engine, EnFx.dark)),
          ],
        ),
      ),
    );
  }
}
