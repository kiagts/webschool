// ============================================================================
// MESIN SIMULASI LAB DINAMIS
// Menjalankan resep (LabRecipe): parameter, variabel state (RK4), variabel
// turunan, kejadian, aksi, seret, partikel, jejak, dan cuplikan grafik.
// Murni Dart (tanpa Flutter) → bisa diuji dengan unit test.
// ============================================================================

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:skulhub/models/marketplace/addon/lab_scene_format.dart';

class LabParticle {
  double x, y, vx, vy, age, life, seed;
  LabParticle(this.x, this.y, this.vx, this.vy, this.life, this.seed)
      : age = 0;
}

class LabSim {
  final LabRecipe r;
  final Float64List s;

  /// Indeks pilihan parameter (untuk parameter "choices").
  final Map<String, int> _choice = <String, int>{};

  /// Pesan kejadian yang belum ditampilkan.
  final List<String> messages = <String>[];

  /// Partikel per objek (id objek gambar).
  final Map<int, List<LabParticle>> particles = <int, List<LabParticle>>{};
  final Map<int, double> _emitAcc = <int, double>{};
  final List<LabDraw> _emitters = <LabDraw>[];

  /// Jejak per objek: daftar x, y bergantian (koordinat dunia).
  final Map<int, List<double>> trails = <int, List<double>>{};
  final List<LabDraw> _trails = <LabDraw>[];

  /// Cuplikan grafik.
  final List<double> gx = <double>[];
  final List<List<double>> gy = <List<double>>[];
  double _lastSample = -1e9;

  late final List<bool> _lastWhen = List<bool>.filled(r.events.length, false);
  late final List<double> _lastCross = List<double>.filled(r.events.length, 0);
  late final List<bool> _fired = List<bool>.filled(r.events.length, false);

  final List<LabStateVar> _ode;
  bool finished = false;
  bool unstable = false;
  int _rng = 0x2545F491;

  LabSim(this.r)
      : s = Float64List(math.max(1, r.slots)),
        _ode = r.state.where((v) => v.rate != null).toList() {
    for (final LabParam p in r.params) {
      if (p.isChoice) {
        _choice[p.key] = p.initial.round().clamp(0, p.choices.length - 1);
        s[p.slot] = p.valueOfChoice(_choice[p.key]!);
      } else {
        s[p.slot] = p.initial;
      }
    }
    void walk(List<LabDraw> l) {
      for (final LabDraw d in l) {
        if (d.kind == 'particles' && d.emitter != null) _emitters.add(d);
        if (d.kind == 'trail') _trails.add(d);
        walk(d.children);
      }
    }

    walk(r.draw);
    if (r.graph != null) {
      for (int i = 0; i < r.graph!.series.length; i++) {
        gy.add(<double>[]);
      }
    }
    setViewport(360, 360);
    reset();
  }

  double get t => s[r.slotT];
  double get scale => 1 / math.max(1e-9, s[r.slotPX]);
  double read(LabFn f) => f(s);

  // ------------------------------------------------------------------ parameter
  double paramValue(LabParam p) => p.isChoice ? (_choice[p.key] ?? 0).toDouble() : s[p.slot];

  String choiceLabel(String key) {
    final LabParam? p = r.param(key);
    if (p == null || !p.isChoice) return '';
    final int i = _choice[key] ?? 0;
    return i < p.choices.length ? p.choices[i] : '';
  }

  /// Ubah parameter. true = simulasi diulang dari awal.
  bool setParam(LabParam p, double v) {
    if (p.isChoice) {
      final int i = v.round().clamp(0, p.choices.length - 1);
      _choice[p.key] = i;
      s[p.slot] = p.valueOfChoice(i);
    } else {
      double x = v.clamp(math.min(p.min, p.max), math.max(p.min, p.max));
      if (p.step > 0) x = (p.min + ((x - p.min) / p.step).round() * p.step).clamp(math.min(p.min, p.max), math.max(p.min, p.max));
      s[p.slot] = x;
    }
    // belum berjalan atau parameter penentu awal → ulang supaya nilai awal ikut berubah
    if (p.restart || t == 0) {
      reset();
      return true;
    }
    _evalVars();
    return false;
  }

  // ------------------------------------------------------------------ ukuran kanvas
  /// true = ukuran berubah (rumus awal yang memakai W/H/VW/VH perlu dihitung ulang).
  bool setViewport(double w, double h) {
    final bool changed = (s[r.slotW] - w).abs() > 0.5 || (s[r.slotH] - h).abs() > 0.5;
    s[r.slotW] = w;
    s[r.slotH] = h;
    double sc = r.view.scale(s);
    if (!sc.isFinite || sc <= 0) sc = math.min(w, h) / 10;
    s[r.slotPX] = 1 / sc;
    s[r.slotVW] = w / sc;
    s[r.slotVH] = h / sc;
    return changed;
  }

  // ------------------------------------------------------------------ ulang
  void reset() {
    r.consts.forEach((slot, v) => s[slot] = v);
    // nilai parameter pilihan disegarkan (bila diubah lewat seret/aksi)
    s[r.slotT] = 0;
    for (final LabStateVar v in r.state) {
      s[v.slot] = 0;
    }
    _evalVars();
    for (final LabStateVar v in r.state) {
      s[v.slot] = _finite(v.init(s));
    }
    _evalVars();
    for (int i = 0; i < r.events.length; i++) {
      final LabEvent e = r.events[i];
      _fired[i] = false;
      _lastWhen[i] = e.when != null && e.when!(s) != 0;
      _lastCross[i] = e.cross != null ? e.cross!(s) : 0;
    }
    finished = false;
    unstable = false;
    messages.clear();
    particles.clear();
    _emitAcc.clear();
    trails.clear();
    gx.clear();
    for (final List<double> l in gy) {
      l.clear();
    }
    _lastSample = -1e9;
    _sample();
    _recordTrails();
  }

  static double _finite(double v) => v.isFinite ? v : 0;

  void _evalVars() {
    for (final LabAssign v in r.vars) {
      s[v.slot] = v.f(s);
    }
  }

  // ------------------------------------------------------------------ langkah
  /// Maju [dt] detik waktu simulasi (sudah dikali kecepatan).
  void step(double dt) {
    if (finished || dt <= 0) return;
    int n = (dt / (1 / 240)).ceil();
    if (n < 1) n = 1;
    if (n > 160) n = 160;
    final double h = dt / n;
    for (int k = 0; k < n; k++) {
      if (_ode.isNotEmpty) _rk4(h);
      s[r.slotT] += h;
      _evalVars();
      _events();
      if (r.stopWhen != null && r.stopWhen!(s) != 0) finished = true;
      if (finished) break;
    }
    _particles(dt);
    _recordTrails();
    _sample();
  }

  late final Float64List _y0 = Float64List(_ode.length);
  late final Float64List _k1 = Float64List(_ode.length);
  late final Float64List _k2 = Float64List(_ode.length);
  late final Float64List _k3 = Float64List(_ode.length);
  late final Float64List _k4 = Float64List(_ode.length);

  void _rates(Float64List k) {
    for (int i = 0; i < _ode.length; i++) {
      k[i] = _ode[i].rate!(s);
    }
  }

  void _rk4(double h) {
    final int n = _ode.length;
    final double t0 = s[r.slotT];
    for (int i = 0; i < n; i++) {
      _y0[i] = s[_ode[i].slot];
    }
    _rates(_k1);
    for (int i = 0; i < n; i++) {
      s[_ode[i].slot] = _y0[i] + h / 2 * _k1[i];
    }
    s[r.slotT] = t0 + h / 2;
    _evalVars();
    _rates(_k2);
    for (int i = 0; i < n; i++) {
      s[_ode[i].slot] = _y0[i] + h / 2 * _k2[i];
    }
    _evalVars();
    _rates(_k3);
    for (int i = 0; i < n; i++) {
      s[_ode[i].slot] = _y0[i] + h * _k3[i];
    }
    s[r.slotT] = t0 + h;
    _evalVars();
    _rates(_k4);
    bool bad = false;
    for (int i = 0; i < n; i++) {
      final double v = _y0[i] + h / 6 * (_k1[i] + 2 * _k2[i] + 2 * _k3[i] + _k4[i]);
      if (!v.isFinite) bad = true;
      s[_ode[i].slot] = v.isFinite ? v : _y0[i];
    }
    s[r.slotT] = t0;
    if (bad) {
      unstable = true;
      finished = true;
      messages.add('Perhitungan tidak stabil — coba kecilkan nilai parameter');
    }
  }

  // ------------------------------------------------------------------ kejadian
  void _events() {
    for (int i = 0; i < r.events.length; i++) {
      final LabEvent e = r.events[i];
      if (e.once && _fired[i]) continue;
      bool trig;
      if (e.cross != null) {
        final double v = e.cross!(s);
        final double p = _lastCross[i];
        trig = (p < 0 && v >= 0 && e.dir >= 0) || (p > 0 && v <= 0 && e.dir <= 0);
        if (v != 0) _lastCross[i] = v;
        if (trig && e.when != null) trig = e.when!(s) != 0;
      } else {
        final bool cur = e.when!(s) != 0;
        trig = cur && !_lastWhen[i];
        _lastWhen[i] = cur;
      }
      if (!trig) continue;
      _fired[i] = true;
      _apply(e.assigns);
      if (e.when != null) _lastWhen[i] = e.when!(s) != 0;
      if (e.message != null) messages.add(e.message!.eval(s, choiceLabel));
      if (e.stop) finished = true;
    }
  }

  /// Penugasan serentak (semua dihitung dulu, baru diisi).
  final List<double> _tmp = <double>[];
  void _apply(List<LabAssign> a) {
    if (a.isEmpty) return;
    _tmp
      ..clear()
      ..addAll(a.map((x) => x.f(s)));
    for (int i = 0; i < a.length; i++) {
      final double v = _tmp[i];
      if (v.isFinite) s[a[i].slot] = v;
    }
    _syncChoices();
    _evalVars();
  }

  /// Parameter pilihan yang diubah lewat aksi/seret → indeks ikut menyesuaikan.
  void _syncChoices() {
    for (final LabParam p in r.params) {
      if (!p.isChoice) continue;
      final double v = s[p.slot];
      int best = 0;
      double bd = double.infinity;
      for (int i = 0; i < p.choices.length; i++) {
        final double d = (p.valueOfChoice(i) - v).abs();
        if (d < bd) {
          bd = d;
          best = i;
        }
      }
      _choice[p.key] = best;
    }
  }

  // ------------------------------------------------------------------ aksi & seret
  void action(LabAction a) {
    if (a.reset) reset();
    finished = false;
    _apply(a.assigns);
    _sample();
  }

  /// Seret ke titik dunia (x, y).
  void drag(LabDrag d, double x, double y) {
    s[r.slotPx] = x;
    s[r.slotPy] = y;
    _apply(d.set);
    _recordTrails();
  }

  void release(LabDrag d) {
    _apply(d.release);
    finished = false;
    // syarat kejadian disegarkan agar tidak langsung terpicu
    for (int i = 0; i < r.events.length; i++) {
      final LabEvent e = r.events[i];
      if (e.when != null) _lastWhen[i] = e.when!(s) != 0;
      if (e.cross != null) {
        final double v = e.cross!(s);
        if (v != 0) _lastCross[i] = v;
      }
    }
  }

  // ------------------------------------------------------------------ partikel
  double _rand() {
    _rng ^= _rng << 13;
    _rng &= 0xFFFFFFFF;
    _rng ^= _rng >> 17;
    _rng ^= _rng << 5;
    _rng &= 0xFFFFFFFF;
    return (_rng & 0xFFFFFF) / 0x1000000;
  }

  void _particles(double dt) {
    for (final LabDraw d in _emitters) {
      final LabEmitter e = d.emitter!;
      final List<LabParticle> list = particles.putIfAbsent(d.id, () => <LabParticle>[]);
      final double gxv = e.gravity.x(s), gyv = e.gravity.y(s);
      for (int i = list.length - 1; i >= 0; i--) {
        final LabParticle q = list[i];
        q.age += dt;
        if (q.age >= q.life) {
          list.removeAt(i);
          continue;
        }
        q.vx += gxv * dt;
        q.vy += gyv * dt;
        q.x += q.vx * dt;
        q.y += q.vy * dt;
      }
      if (e.show(s) == 0) {
        _emitAcc[d.id] = 0;
        continue;
      }
      double acc = (_emitAcc[d.id] ?? 0.0) + math.max(0.0, e.rate(s)) * dt;
      final double ax = e.at.x(s), ay = e.at.y(s);
      final double life = math.max(0.05, e.life(s));
      final double sp = e.speed(s);
      final double ang = e.angle(s), spr = e.spread(s);
      while (acc >= 1) {
        acc -= 1;
        if (list.length >= e.max) continue;
        final double a = (ang + (_rand() - 0.5) * spr) * math.pi / 180;
        final double v = sp * (0.6 + 0.8 * _rand());
        list.add(LabParticle(ax, ay, math.cos(a) * v, math.sin(a) * v, life * (0.7 + 0.6 * _rand()), _rand()));
      }
      _emitAcc[d.id] = acc;
    }
  }

  // ------------------------------------------------------------------ jejak & grafik
  void _recordTrails() {
    for (final LabDraw d in _trails) {
      final LabPoint? at = d.p['at'];
      if (at == null) continue;
      final List<double> l = trails.putIfAbsent(d.id, () => <double>[]);
      final double x = at.x(s), y = at.y(s);
      if (!x.isFinite || !y.isFinite) continue;
      if (l.length >= 2 && (l[l.length - 2] - x).abs() < 1e-9 && (l[l.length - 1] - y).abs() < 1e-9) continue;
      l
        ..add(x)
        ..add(y);
      final int maxLen = (d.val('length', s, 60)).round().clamp(2, 600) * 2;
      if (l.length > maxLen) l.removeRange(0, l.length - maxLen);
    }
  }

  void _sample() {
    final LabGraph? g = r.graph;
    if (g == null) return;
    if (t - _lastSample < g.sample && gx.isNotEmpty) return;
    _lastSample = t;
    final double x = g.x(s);
    if (!x.isFinite) return;
    gx.add(x);
    for (int i = 0; i < g.series.length; i++) {
      final double y = g.series[i].y(s);
      gy[i].add(y.isFinite ? y : double.nan);
    }
    const int cap = 1500;
    if (gx.length > cap) {
      gx.removeRange(0, gx.length - cap);
      for (final List<double> l in gy) {
        l.removeRange(0, l.length - cap);
      }
    }
  }
}
