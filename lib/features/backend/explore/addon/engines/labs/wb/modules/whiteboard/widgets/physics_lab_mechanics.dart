// ============================================================================
// LAB FISIKA — MEKANIKA
// GLB/GLBB · Gerak parabola · Hukum Newton (bidang miring) · Gerak melingkar ·
// Bandul sederhana · Getaran pegas · Tumbukan · Hukum Archimedes
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'physics_lab_core.dart';

const List<String> kGravityNames = ['Bumi (9,8)', 'Bulan (1,62)', 'Mars (3,71)', 'Jupiter (24,8)'];
const List<double> kGravityValues = [9.8, 1.62, 3.71, 24.8];

// ============================================================================
// 1. GERAK LURUS
// ============================================================================
class GerakLurusExp extends PhysExperiment {
  @override
  String get id => 'glbb';
  @override
  String get title => 'Gerak Lurus (GLB & GLBB)';
  @override
  String get category => 'Mekanika';
  @override
  String get subtitle => 'Mobil, pita ketik, grafik v–t & s–t';
  @override
  IconData get icon => Icons.directions_car_rounded;

  double x = 0, vel = 0;
  final List<double> marks = <double>[];
  double _markAcc = 0;
  final PhysSeries sv = PhysSeries('v (m/s)', PD.cyan);
  final PhysSeries ss = PhysSeries('s (m)', PD.amber);

  GerakLurusExp() {
    addParam(PhysParam('v0', 'Kecepatan awal v₀', unit: 'm/s', min: 0, max: 25, step: 0.5, value: 4));
    addParam(PhysParam('a', 'Percepatan a', unit: 'm/s²', min: -4, max: 4, step: 0.1, value: 1.5));
    addParam(PhysParam('L', 'Panjang lintasan', unit: 'm', min: 20, max: 200, step: 10, value: 100, decimals: 0));
    reset();
  }

  @override
  List<PhysSeries> get series => [sv, ss];
  @override
  String get graphY => 'v (m/s) · s (m)';

  @override
  void reset() {
    resetClock();
    x = 0;
    vel = v('v0');
    marks
      ..clear()
      ..add(0);
    _markAcc = 0;
  }

  @override
  void step(double dt) {
    if (finished) return;
    final double a = v('a');
    if (vel == 0 && a <= 0) {
      finished = true;
      return;
    }
    x += vel * dt + 0.5 * a * dt * dt;
    vel += a * dt;
    t += dt;
    if (vel <= 0 && a < 0) {
      vel = 0;
      finished = true;
    }
    if (x >= v('L')) {
      x = v('L');
      finished = true;
    }
    _markAcc += dt;
    if (_markAcc >= 0.5) {
      _markAcc -= 0.5;
      marks.add(x);
    }
    sampleEvery(dt, 0.05, () {
      sv.add(t, vel);
      ss.add(t, x);
    });
  }

  String get _kind {
    final double a = v('a');
    if (a.abs() < 1e-9) return 'GLB (kecepatan tetap)';
    return a > 0 ? 'GLBB dipercepat' : 'GLBB diperlambat';
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Waktu', fmt(t, 2), 's'),
    PhysReadout('Jarak s', fmt(x, 2), 'm', PD.amber),
    PhysReadout('Kecepatan v', fmt(vel, 2), 'm/s', PD.cyan),
    PhysReadout('Kecepatan', fmt(vel * 3.6, 1), 'km/jam'),
    PhysReadout('Percepatan', fmt(v('a'), 2), 'm/s²'),
    PhysReadout('Jenis gerak', _kind),
  ];

  @override
  List<String> formulas() {
    final double v0 = v('v0'), a = v('a');
    return [
      'v = v₀ + a·t = ${fmt(v0)} + (${fmt(a)})(${fmt(t)}) = ${fmt(v0 + a * t)} m/s',
      's = v₀·t + ½·a·t² = ${fmt(v0)}(${fmt(t)}) + ½(${fmt(a)})(${fmt(t)})² = ${fmt(v0 * t + 0.5 * a * t * t)} m',
      'v² = v₀² + 2·a·s → ${fmt(vel * vel)} = ${fmt(v0 * v0)} + 2(${fmt(a)})(${fmt(x)})',
    ];
  }

  @override
  String get theory =>
      'Gerak Lurus Beraturan (GLB): kecepatan tetap, grafik v–t mendatar, jarak bertambah sama setiap selang waktu (titik pita ketik berjarak sama). '
      'Gerak Lurus Berubah Beraturan (GLBB): percepatan tetap, grafik v–t berupa garis miring dan s–t berupa parabola; jarak antartitik pita ketik makin lebar (dipercepat) atau makin rapat (diperlambat). '
      'Luas di bawah grafik v–t sama dengan jarak tempuh.';

  @override
  void paint(Canvas c, Size s) {
    final double gy = PD.outdoor(c, s, ground: 0.56);
    final double roadTop = gy + 4, roadH = s.height * 0.16;
    final Rect road = Rect.fromLTWH(0, roadTop, s.width, roadH);
    c.drawRect(road, Paint()..color = const Color(0xFF1F2937));
    final Paint lane = Paint()
      ..color = Colors.white70
      ..strokeWidth = 2;
    for (double xx = 0; xx < s.width; xx += 34) {
      c.drawLine(Offset(xx, roadTop + roadH / 2), Offset(xx + 18, roadTop + roadH / 2), lane);
    }
    final double x0 = 46, x1 = s.width - 46;
    final double L = v('L');
    final double ppm = (x1 - x0) / L;
    // tiang penanda jarak
    for (int i = 0; i <= 10; i++) {
      final double px = x0 + L * i / 10 * ppm;
      c.drawLine(
        Offset(px, gy - 18),
        Offset(px, gy + 2),
        Paint()
          ..color = Colors.white54
          ..strokeWidth = 2,
      );
      PD.text(c, '${fmt(L * i / 10, 0)} m', Offset(px, gy - 26), size: 9.5, color: PD.dim, center: true);
    }
    c.drawRect(Rect.fromLTWH(x1 - 3, gy - 40, 6, 42), Paint()..color = Colors.white);
    PD.text(c, 'FINIS', Offset(x1, gy - 48), size: 10, bold: true, center: true);
    // mobil
    final double cx = x0 + x * ppm;
    final double carW = 74, carH = 24, wheelR = 9;
    final double carY = roadTop + roadH * 0.42;
    final Rect body = Rect.fromLTWH(cx - carW / 2, carY - carH, carW, carH);
    c.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(8)), Paint()..shader = ui.Gradient.linear(body.topCenter, body.bottomCenter, const [Color(0xFFF87171), Color(0xFFB91C1C)]));
    final Path cabin = Path()
      ..moveTo(cx - carW * 0.28, carY - carH)
      ..lineTo(cx - carW * 0.16, carY - carH - 14)
      ..lineTo(cx + carW * 0.18, carY - carH - 14)
      ..lineTo(cx + carW * 0.32, carY - carH)
      ..close();
    c.drawPath(cabin, Paint()..color = const Color(0xFFDC2626));
    c.drawRect(Rect.fromLTWH(cx - carW * 0.13, carY - carH - 11, carW * 0.13, 10), Paint()..color = const Color(0xFFBAE6FD));
    c.drawRect(Rect.fromLTWH(cx + carW * 0.03, carY - carH - 11, carW * 0.13, 10), Paint()..color = const Color(0xFFBAE6FD));
    c.drawCircle(Offset(cx + carW / 2 - 4, carY - carH * 0.6), 3, Paint()..color = const Color(0xFFFDE68A));
    for (final double wx in [cx - carW * 0.3, cx + carW * 0.3]) {
      final Offset wo = Offset(wx, carY);
      c.drawCircle(wo, wheelR, Paint()..color = const Color(0xFF111827));
      c.drawCircle(wo, wheelR * 0.45, Paint()..color = const Color(0xFF9CA3AF));
      final double ang = x / 0.3;
      for (int k = 0; k < 3; k++) {
        final double a = ang + k * math.pi * 2 / 3;
        c.drawLine(
          wo,
          wo + Offset(math.cos(a), math.sin(a)) * wheelR * 0.8,
          Paint()
            ..color = Colors.white54
            ..strokeWidth = 1.5,
        );
      }
    }
    // vektor
    if (vel > 0.01) PD.arrow(c, Offset(cx, carY - carH - 24), Offset(cx + math.min(vel * 6, 160), carY - carH - 24), PD.cyan, label: 'v = ${fmt(vel, 1)} m/s');
    final double a = v('a');
    if (a.abs() > 0.01 && !finished) PD.arrow(c, Offset(cx, carY - carH - 50), Offset(cx + a * 18, carY - carH - 50), PD.amber, width: 2.5, label: 'a');
    // pita ketik
    final double tapeY = roadTop + roadH + 18;
    final Rect tape = Rect.fromLTWH(x0, tapeY, x1 - x0, 22);
    c.drawRect(tape, Paint()..color = const Color(0xFFF5F5DC));
    for (final double m in marks) {
      c.drawCircle(Offset(x0 + m * ppm, tapeY + 11), 3, Paint()..color = const Color(0xFF111827));
    }
    PD.text(c, 'Pita ketik: satu titik tiap 0,5 s — jarak antartitik = jarak tempuh per 0,5 s', Offset(x0, tapeY + 28), size: 10, color: PD.dim);
    PD.dial(c, Offset(s.width - 64, 64), 42, vel * 3.6, 0, math.max(60.0, (v('v0') + v('a').abs() * 10) * 3.6), label: 'km/jam', color: PD.cyan);
  }
}

// ============================================================================
// 2. GERAK PARABOLA
// ============================================================================
class ParabolaExp extends PhysExperiment {
  @override
  String get id => 'parabola';
  @override
  String get title => 'Gerak Parabola';
  @override
  String get category => 'Mekanika';
  @override
  String get subtitle => 'Meriam, sudut elevasi, jarak & tinggi maksimum';
  @override
  IconData get icon => Icons.sports_baseball_rounded;

  double x = 0, y = 0, vx = 0, vy = 0;
  bool flying = false;
  double peak = 0;
  final List<Offset> trail = <Offset>[];
  final List<List<Offset>> ghosts = <List<Offset>>[];
  final PhysSeries traj = PhysSeries('lintasan', PD.amber, maxPoints: 2000);

  ParabolaExp() {
    addParam(PhysParam('v0', 'Kecepatan awal v₀', unit: 'm/s', min: 5, max: 40, step: 0.5, value: 20));
    addParam(PhysParam('th', 'Sudut elevasi θ', unit: '°', min: 5, max: 85, step: 1, value: 45, decimals: 0));
    addParam(PhysParam('h0', 'Tinggi awal h₀', unit: 'm', min: 0, max: 30, step: 1, value: 0, decimals: 0));
    addParam(PhysParam('g', 'Gravitasi', value: 0, choices: kGravityNames));
    addParam(PhysParam('air', 'Udara', value: 0, choices: const ['Tanpa hambatan udara', 'Dengan hambatan udara']));
    reset();
  }

  double get g => kGravityValues[choice('g')];

  @override
  List<PhysSeries> get series => [traj];
  @override
  String get graphX => 'x (m)';
  @override
  String get graphY => 'y (m)';

  @override
  void reset() {
    if (trail.length > 2) {
      ghosts.add(List<Offset>.from(trail));
      if (ghosts.length > 3) ghosts.removeAt(0);
    }
    resetClock();
    final double th = rad(v('th'));
    x = 0;
    y = v('h0');
    vx = v('v0') * math.cos(th);
    vy = v('v0') * math.sin(th);
    peak = y;
    flying = true;
    trail
      ..clear()
      ..add(Offset(x, y));
  }

  @override
  List<PhysAction> actions() => [
    PhysAction('Tembak lagi', Icons.rocket_launch_rounded, reset),
    PhysAction('Hapus jejak', Icons.layers_clear_rounded, () {
      ghosts.clear();
      trail.clear();
      reset();
    }),
  ];

  @override
  void step(double dt) {
    if (!flying) return;
    double ax = 0, ay = -g;
    if (choice('air') == 1) {
      const double k = 0.012;
      final double sp = math.sqrt(vx * vx + vy * vy);
      ax -= k * sp * vx;
      ay -= k * sp * vy;
    }
    vx += ax * dt;
    vy += ay * dt;
    final double px = x, py = y;
    x += vx * dt;
    y += vy * dt;
    t += dt;
    if (y > peak) peak = y;
    if (y <= 0 && t > 0.02) {
      final double f = py / (py - y);
      x = px + (x - px) * f;
      y = 0;
      flying = false;
      finished = true;
      trail.add(Offset(x, y));
      traj.add(x, y);
      return;
    }
    sampleEvery(dt, 0.04, () {
      trail.add(Offset(x, y));
      traj.add(x, y);
    });
  }

  // prediksi tanpa hambatan udara
  double get _vx0 => v('v0') * math.cos(rad(v('th')));
  double get _vy0 => v('v0') * math.sin(rad(v('th')));
  double get _tFlight => (_vy0 + math.sqrt(_vy0 * _vy0 + 2 * g * v('h0'))) / g;
  double get _range => _vx0 * _tFlight;
  double get _hMax => v('h0') + _vy0 * _vy0 / (2 * g);

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Waktu', fmt(t, 2), 's'),
    PhysReadout('x', fmt(x, 2), 'm', PD.amber),
    PhysReadout('y', fmt(y, 2), 'm', PD.amber),
    PhysReadout('vₓ', fmt(vx, 2), 'm/s', PD.cyan),
    PhysReadout('v_y', fmt(vy, 2), 'm/s', PD.green),
    PhysReadout('|v|', fmt(math.sqrt(vx * vx + vy * vy), 2), 'm/s'),
    PhysReadout('Jarak maks (teori)', fmt(_range, 2), 'm'),
    PhysReadout('Tinggi maks (teori)', fmt(_hMax, 2), 'm'),
    PhysReadout('Waktu terbang (teori)', fmt(_tFlight, 2), 's'),
  ];

  @override
  List<String> formulas() => [
    'vₓ = v₀·cos θ = ${fmt(v('v0'))}·cos ${fmt(v('th'), 0)}° = ${fmt(_vx0)} m/s (tetap)',
    'v_y = v₀·sin θ − g·t = ${fmt(_vy0)} − ${fmt(g)}·t',
    'y_maks = h₀ + v₀²·sin²θ / 2g = ${fmt(_hMax)} m',
    'x_maks = vₓ · t_total = ${fmt(_vx0)} × ${fmt(_tFlight)} = ${fmt(_range)} m',
    if (v('h0') == 0) 'Untuk h₀ = 0: x_maks = v₀²·sin 2θ / g (terjauh pada θ = 45°)',
  ];

  @override
  String get theory =>
      'Gerak parabola adalah gabungan dua gerak: GLB pada arah mendatar (vₓ tetap, tidak ada gaya mendatar) dan GLBB pada arah vertikal (dipercepat gravitasi ke bawah). '
      'Di titik tertinggi v_y = 0 tetapi vₓ tidak nol. Tanpa hambatan udara, sudut 45° memberi jarak terjauh dan pasangan sudut komplementer (mis. 30° & 60°) memberi jarak yang sama. '
      'Hambatan udara memperpendek jarak dan membuat lintasan tidak simetris.';

  @override
  void paint(Canvas c, Size s) {
    final double gy = PD.outdoor(c, s, ground: 0.86);
    final double worldW = math.max(_range * 1.12, 10), worldH = math.max(_hMax * 1.2, 5);
    final double ppm = math.min((s.width - 100) / worldW, (gy - 50) / worldH);
    final double ox = 60;
    Offset w2s(double wx, double wy) => Offset(ox + wx * ppm, gy - wy * ppm);
    // menara
    final double h0 = v('h0');
    if (h0 > 0) PD.block(c, Rect.fromLTRB(ox - 22, gy - h0 * ppm, ox + 18, gy), const Color(0xFF78716C), radius: 2);
    // penggaris tanah
    final double every = PhysGraphPainterHelper.niceStep(worldW);
    PD.ruler(c, ox, gy + 6, ppm, (worldW / every).floor() * every, every: every);
    // prediksi
    final Paint dash = Paint()
      ..color = Colors.white38
      ..strokeWidth = 1.2;
    final Offset land = w2s(_range, 0);
    PD.dashLine(c, Offset(land.dx, gy), Offset(land.dx, gy - 30), dash);
    PD.pill(c, 'x_maks ${fmt(_range, 1)} m', Offset(land.dx, gy - 40), color: PD.amber);
    final double xPeak = _vx0 * _vy0 / g;
    final Offset pk = w2s(xPeak, _hMax);
    PD.dashLine(c, Offset(pk.dx, gy), pk, dash);
    PD.pill(c, 'y_maks ${fmt(_hMax, 1)} m', pk + const Offset(0, -16), color: PD.green);
    // jejak lama
    for (int gi = 0; gi < ghosts.length; gi++) {
      final Paint gp = Paint()..color = Colors.white.withOpacity(0.12 + 0.08 * gi);
      for (final Offset q in ghosts[gi]) {
        c.drawCircle(w2s(q.dx, q.dy), 2, gp);
      }
    }
    // jejak sekarang
    for (int i = 0; i < trail.length; i++) {
      c.drawCircle(w2s(trail[i].dx, trail[i].dy), 2.6, Paint()..color = PD.amber.withOpacity(0.35 + 0.65 * i / math.max(1, trail.length)));
    }
    // meriam
    final Offset base = w2s(0, h0);
    final double th = rad(v('th'));
    c.save();
    c.translate(base.dx, base.dy - 8);
    c.rotate(-th);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-6, -7, 46, 14), const Radius.circular(5)), Paint()..shader = ui.Gradient.linear(const Offset(0, -7), const Offset(0, 7), const [Color(0xFF9CA3AF), Color(0xFF374151)]));
    c.restore();
    c.drawCircle(base + const Offset(0, -6), 10, Paint()..color = const Color(0xFF78350F));
    c.drawCircle(base + const Offset(0, -6), 4, Paint()..color = const Color(0xFFD6D3D1));
    // busur sudut
    c.drawArc(
      Rect.fromCircle(center: base + const Offset(0, -8), radius: 30),
      -th,
      th,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white60,
    );
    PD.text(c, 'θ = ${fmt(v('th'), 0)}°', base + Offset(36, -14 - 12 * math.sin(th / 2)), size: 11, color: Colors.white, bold: true);
    // bola & vektor
    final Offset b = w2s(x, y);
    PD.ball(c, b, 8, const Color(0xFF1F2937));
    if (flying) {
      const double k = 3.2;
      PD.arrow(c, b, b + Offset(vx * k, 0), PD.cyan, width: 2.5, label: 'vₓ');
      PD.arrow(c, b, b + Offset(0, -vy * k), PD.green, width: 2.5, label: 'v_y');
      PD.arrow(c, b, b + Offset(vx * k, -vy * k), Colors.white, width: 1.5);
    }
  }
}

/// Akses langkah "rapi" untuk penggaris.
class PhysGraphPainterHelper {
  static double niceStep(double span) {
    if (span <= 0 || !span.isFinite) return 1;
    final double raw = span / 8;
    final double mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final double n = raw / mag;
    return (n < 1.5 ? 1 : (n < 3 ? 2 : (n < 7 ? 5 : 10))) * mag;
  }
}

// ============================================================================
// 3. HUKUM NEWTON — BIDANG MIRING
// ============================================================================
class BidangMiringExp extends PhysExperiment {
  @override
  String get id => 'newton';
  @override
  String get title => 'Hukum Newton: Bidang Miring';
  @override
  String get category => 'Mekanika';
  @override
  String get subtitle => 'Diagram gaya bebas, gesek statis & kinetis';
  @override
  IconData get icon => Icons.change_history_rounded;

  static const double L = 6.0; // panjang bidang (m)
  double s = 0.4, vel = 0, acc = 0, fr = 0, normal = 0;
  String status = '';
  double _still = 0;
  final PhysSeries sv = PhysSeries('v (m/s)', PD.cyan);
  final PhysSeries ss = PhysSeries('s (m)', PD.amber);

  BidangMiringExp() {
    addParam(PhysParam('th', 'Sudut kemiringan θ', unit: '°', min: 0, max: 60, step: 1, value: 30, decimals: 0));
    addParam(PhysParam('m', 'Massa balok m', unit: 'kg', min: 1, max: 20, step: 0.5, value: 5));
    addParam(PhysParam('mus', 'Koefisien gesek statis μs', min: 0, max: 1, step: 0.01, value: 0.4, decimals: 2));
    addParam(PhysParam('muk', 'Koefisien gesek kinetis μk', min: 0, max: 1, step: 0.01, value: 0.25, decimals: 2));
    addParam(PhysParam('F', 'Gaya tarik ke atas bidang F', unit: 'N', min: 0, max: 300, step: 1, value: 0, decimals: 0));
    reset();
  }

  @override
  List<PhysSeries> get series => [sv, ss];
  @override
  String get graphY => 'v (m/s) · s (m)';

  @override
  void reset() {
    resetClock();
    s = 0.4;
    vel = 0;
    acc = 0;
    _still = 0;
    _forces();
  }

  double get _w => v('m') * 9.8;

  /// Hitung gaya; sumbu positif = menuruni bidang.
  void _forces() {
    final double th = rad(v('th'));
    normal = _w * math.cos(th);
    final double drive = _w * math.sin(th) - v('F');
    if (vel.abs() < 1e-9) {
      if (drive.abs() <= v('mus') * normal) {
        fr = -drive;
        acc = 0;
        status = drive.abs() < 1e-6 ? 'Diam (tidak ada gaya penggerak)' : 'Diam — gesek statis menahan';
      } else {
        fr = -drive.sign * v('muk') * normal;
        acc = (drive + fr) / v('m');
        status = drive > 0 ? 'Meluncur turun' : 'Tertarik naik';
      }
    } else {
      fr = -vel.sign * v('muk') * normal;
      acc = (drive + fr) / v('m');
      status = vel > 0 ? 'Meluncur turun' : 'Tertarik naik';
    }
  }

  @override
  void onParamChanged(PhysParam x) {
    // gaya tarik boleh diubah saat berjalan (tanpa reset)
    if (x.key == 'F' && !finished) {
      _forces();
      return;
    }
    reset();
  }

  @override
  void step(double dt) {
    if (finished) return;
    _forces();
    final double nv = vel + acc * dt;
    if (vel != 0 && nv * vel < 0) {
      vel = 0; // gesekan menghentikan, tidak membalik arah
    } else {
      vel = nv;
    }
    s += vel * dt;
    t += dt;
    if (s >= L) {
      s = L;
      vel = 0;
      finished = true;
      status = 'Sampai di dasar bidang';
    } else if (s <= 0 && vel < 0) {
      s = 0;
      vel = 0;
      finished = true;
      status = 'Sampai di puncak bidang';
    }
    if (vel == 0 && acc == 0) {
      _still += dt;
      if (_still > 3) finished = true;
    } else {
      _still = 0;
    }
    sampleEvery(dt, 0.05, () {
      sv.add(t, vel);
      ss.add(t, s);
    });
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Status', status),
    PhysReadout('Percepatan a', fmt(acc, 2), 'm/s²', PD.amber),
    PhysReadout('Kecepatan v', fmt(vel, 2), 'm/s', PD.cyan),
    PhysReadout('Jarak s', fmt(s, 2), 'm'),
    PhysReadout('Berat W', fmt(_w, 1), 'N', PD.red),
    PhysReadout('Gaya normal N', fmt(normal, 1), 'N', PD.green),
    PhysReadout(vel == 0 && acc == 0 ? 'Gesek statis fs' : 'Gesek kinetis fk', fmt(fr.abs(), 1), 'N', PD.violet),
    PhysReadout('fs maks = μs·N', fmt(v('mus') * normal, 1), 'N'),
  ];

  @override
  List<String> formulas() {
    final double th = v('th');
    return [
      'W = m·g = ${fmt(v('m'))} × 9,8 = ${fmt(_w)} N',
      'N = W·cos θ = ${fmt(_w)} × cos ${fmt(th, 0)}° = ${fmt(normal)} N',
      'W·sin θ = ${fmt(_w * math.sin(rad(th)))} N (gaya penggerak menuruni bidang)',
      'fs,maks = μs·N = ${fmt(v('mus'))} × ${fmt(normal)} = ${fmt(v('mus') * normal)} N',
      'ΣF = m·a → W·sin θ − F − f = m·a → a = ${fmt(acc)} m/s²',
    ];
  }

  @override
  String get theory =>
      'Hukum I Newton: benda diam tetap diam bila resultan gaya nol — di sini gaya gesek statis menyesuaikan diri sampai batas fs,maks = μs·N. '
      'Hukum II Newton: bila gaya penggerak melebihi fs,maks, balok bergerak dengan a = ΣF/m dan gesekan berubah menjadi gesek kinetis fk = μk·N (biasanya lebih kecil). '
      'Hukum III Newton: bidang mendorong balok dengan gaya normal N yang sama besar dengan komponen berat yang menekan bidang (W·cos θ).';

  @override
  void paint(Canvas c, Size sz) {
    final double by = PD.lab(c, sz);
    final double th = rad(v('th'));
    final double cosT = math.cos(th), sinT = math.sin(th);
    final double lpx = math.min(sz.width * 0.66 / math.max(cosT, 0.2), (by - 70) / math.max(sinT, 0.05));
    final double x0 = sz.width * 0.12;
    final Offset top = Offset(x0, by - lpx * sinT), bottom = Offset(x0 + lpx * cosT, by), corner = Offset(x0, by);
    final Path ramp = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(corner.dx, corner.dy)
      ..close();
    c.drawPath(ramp, Paint()..shader = ui.Gradient.linear(top, corner, const [Color(0xFFB45309), Color(0xFF78350F)]));
    c.drawLine(
      top,
      bottom,
      Paint()
        ..color = const Color(0xFFFCD34D)
        ..strokeWidth = 2.5,
    );
    // busur sudut
    c.drawArc(
      Rect.fromCircle(center: bottom, radius: 46),
      math.pi,
      th,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white70
        ..strokeWidth = 1.5,
    );
    PD.text(c, 'θ = ${fmt(v('th'), 0)}°', bottom + Offset(-80, -10 - 20 * sinT), size: 12, bold: true);
    // balok
    final Offset u = Offset(cosT, sinT); // menuruni bidang
    final Offset n = Offset(sinT, -cosT); // tegak lurus keluar bidang
    const double bw = 64, bh = 40;
    final Offset pOnSurf = top + u * (s / L * lpx * 0.92 + lpx * 0.04);
    final Offset center = pOnSurf + n * (bh / 2);
    // tali gaya tarik
    if (v('F') > 0) {
      c.drawLine(
        center - u * (bw / 2),
        top + n * (bh / 2) - u * 6,
        Paint()
          ..color = Colors.white70
          ..strokeWidth = 2,
      );
      c.drawCircle(top + n * (bh / 2) - u * 6, 7, Paint()..color = const Color(0xFF64748B));
    }
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(th);
    PD.block(
      c,
      Rect.fromCenter(center: Offset.zero, width: bw, height: bh),
      const Color(0xFF2563EB),
      label: '${fmt(v('m'), 1)} kg',
    );
    c.restore();
    // diagram gaya bebas
    final double k = 70 / math.max(_w, 1);
    PD.arrow(c, center, center + Offset(0, _w * k), PD.red, label: 'W');
    PD.arrow(c, center, center + n * (normal * k), PD.green, label: 'N');
    if (fr.abs() > 0.05) PD.arrow(c, center - n * 6, center - n * 6 + u * (fr * k), PD.violet, label: vel == 0 && acc == 0 ? 'fs' : 'fk');
    if (v('F') > 0) PD.arrow(c, center + n * 6, center + n * 6 - u * (v('F') * k), PD.amber, label: 'F');
    if (acc.abs() > 0.01) PD.arrow(c, center + n * 34, center + n * 34 + u * (acc.sign * math.min(60.0, 12 + acc.abs() * 6)), PD.cyan, width: 2, label: 'a');
    PD.pill(c, status, Offset(sz.width * 0.72, 30), color: vel == 0 && acc == 0 ? PD.violet : PD.cyan, border: Colors.white24);
  }
}

// ============================================================================
// 4. GERAK MELINGKAR
// ============================================================================
class MelingkarExp extends PhysExperiment {
  @override
  String get id => 'melingkar';
  @override
  String get title => 'Gerak Melingkar Beraturan';
  @override
  String get category => 'Mekanika';
  @override
  String get subtitle => 'Gaya sentripetal & inersia saat tali putus';
  @override
  IconData get icon => Icons.loop_rounded;

  double phi = 0;
  bool broken = false;
  Offset bp = Offset.zero, bv = Offset.zero;
  final PhysSeries sx = PhysSeries('x (m)', PD.cyan);
  final PhysSeries sy = PhysSeries('y (m)', PD.pink);

  MelingkarExp() {
    addParam(PhysParam('r', 'Jari-jari r', unit: 'm', min: 0.5, max: 3, step: 0.1, value: 1.5));
    addParam(PhysParam('f', 'Frekuensi f', unit: 'Hz', min: 0.1, max: 2, step: 0.05, value: 0.4, decimals: 2));
    addParam(PhysParam('m', 'Massa bola m', unit: 'kg', min: 0.1, max: 5, step: 0.1, value: 1));
    reset();
  }

  double get omega => 2 * math.pi * v('f');
  double get speed => omega * v('r');

  @override
  List<PhysSeries> get series => [sx, sy];
  @override
  String get graphY => 'posisi (m)';

  @override
  void reset() {
    resetClock();
    phi = 0;
    broken = false;
  }

  @override
  void onParamChanged(PhysParam x) {
    if (broken) reset();
  }

  @override
  List<PhysAction> actions() => [
    PhysAction(broken ? 'Sambung tali' : 'Putus tali', broken ? Icons.link_rounded : Icons.content_cut_rounded, () {
      if (broken) {
        reset();
      } else {
        broken = true;
        final double r = v('r');
        bp = Offset(r * math.cos(phi), r * math.sin(phi));
        bv = Offset(-math.sin(phi), math.cos(phi)) * speed;
      }
    }),
  ];

  @override
  void step(double dt) {
    t += dt;
    if (!broken) {
      phi = (phi + omega * dt) % (2 * math.pi * 1000);
      sampleEvery(dt, 0.04, () {
        sx.add(t, v('r') * math.cos(phi));
        sy.add(t, v('r') * math.sin(phi));
      });
    } else {
      bp += bv * dt;
      if (bp.distance > 6) finished = true;
    }
  }

  @override
  List<PhysReadout> readouts() {
    final double r = v('r'), m = v('m');
    return [
      PhysReadout('Kecepatan sudut ω', fmt(omega, 2), 'rad/s'),
      PhysReadout('Periode T', fmt(1 / v('f'), 2), 's'),
      PhysReadout('Kelajuan linear v', fmt(speed, 2), 'm/s', PD.green),
      PhysReadout('Percepatan sentripetal', fmt(speed * speed / r, 2), 'm/s²', PD.red),
      PhysReadout('Gaya sentripetal Fs', fmt(m * speed * speed / r, 2), 'N', PD.red),
      PhysReadout('Putaran', fmt(phi / (2 * math.pi), 1), 'kali'),
      PhysReadout('Tali', broken ? 'PUTUS' : 'utuh'),
    ];
  }

  @override
  List<String> formulas() {
    final double r = v('r'), m = v('m');
    return [
      'ω = 2π·f = 2π × ${fmt(v('f'))} = ${fmt(omega)} rad/s',
      'v = ω·r = ${fmt(omega)} × ${fmt(r)} = ${fmt(speed)} m/s',
      'a_s = v²/r = ${fmt(speed * speed / r)} m/s²  (selalu menuju pusat)',
      'F_s = m·v²/r = ${fmt(m)} × ${fmt(speed * speed / r)} = ${fmt(m * speed * speed / r)} N',
    ];
  }

  @override
  String get theory =>
      'Pada gerak melingkar beraturan kelajuan tetap, tetapi arah kecepatan terus berubah (selalu menyinggung lingkaran). '
      'Perubahan arah ini membutuhkan percepatan sentripetal yang mengarah ke pusat, disediakan oleh tegangan tali. '
      'Saat tali putus, gaya sentripetal hilang dan bola bergerak LURUS menyinggung lingkaran (Hukum I Newton), bukan terlempar menjauhi pusat. '
      'Proyeksi posisi bola pada sumbu x berupa gerak harmonik (grafik sinus).';

  @override
  void paint(Canvas c, Size s) {
    PD.lab(c, s, bench: 0.97);
    final Offset o = Offset(s.width * 0.45, s.height * 0.5);
    final double ppm = math.min(s.width, s.height) * 0.42 / 3.2;
    final double r = v('r');
    c.drawCircle(o, 3.3 * ppm, Paint()..shader = ui.Gradient.radial(o, 3.3 * ppm, const [Color(0xFF3F2E1E), Color(0xFF241A12)]));
    final Paint orbit = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white30
      ..strokeWidth = 1.2;
    for (int i = 0; i < 64; i += 2) {
      c.drawArc(Rect.fromCircle(center: o, radius: r * ppm), i * math.pi / 32, math.pi / 32, false, orbit);
    }
    Offset w2s(Offset p) => Offset(o.dx + p.dx * ppm, o.dy - p.dy * ppm);
    c.drawCircle(o, 6, Paint()..color = const Color(0xFF94A3B8));
    if (!broken) {
      final Offset bpos = w2s(Offset(r * math.cos(phi), r * math.sin(phi)));
      // sapuan sudut
      c.drawArc(Rect.fromCircle(center: o, radius: 26), 0, -(phi % (2 * math.pi)), true, Paint()..color = PD.amber.withOpacity(0.25));
      c.drawLine(
        o,
        bpos,
        Paint()
          ..color = Colors.white70
          ..strokeWidth = 2,
      );
      PD.ball(c, bpos, 9 + 4 * math.pow(v('m'), 1 / 3).toDouble(), const Color(0xFFEF4444));
      final Offset tang = Offset(-math.sin(phi), -math.cos(phi));
      final Offset inward = (o - bpos) / (o - bpos).distance;
      PD.arrow(c, bpos, bpos + tang * math.min(140.0, 18 + speed * 14), PD.green, label: 'v');
      PD.arrow(c, bpos, bpos + inward * math.min(110.0, 16 + speed * speed / r * 3), PD.red, label: 'Fs');
    } else {
      final Offset bpos = w2s(bp);
      final Offset tang = Offset(bv.dx, -bv.dy) / bv.distance;
      PD.dashLine(
        c,
        bpos - tang * 400,
        bpos,
        Paint()
          ..color = PD.green.withOpacity(0.5)
          ..strokeWidth = 1.5,
      );
      PD.ball(c, bpos, 9 + 4 * math.pow(v('m'), 1 / 3).toDouble(), const Color(0xFFEF4444));
      PD.arrow(c, bpos, bpos + tang * 60, PD.green, label: 'v');
      PD.pill(c, 'Tali putus → bola bergerak lurus (inersia)', Offset(s.width * 0.5, 26), color: PD.green, border: Colors.white24);
    }
    PD.text(c, 'Tampak atas', Offset(14, 12), size: 11, color: PD.dim, bold: true);
  }
}

// ============================================================================
// 5. BANDUL SEDERHANA
// ============================================================================
class BandulExp extends PhysExperiment {
  @override
  String get id => 'bandul';
  @override
  String get title => 'Bandul Sederhana';
  @override
  String get category => 'Mekanika';
  @override
  String get subtitle => 'Periode, gravitasi planet, energi mekanik';
  @override
  IconData get icon => Icons.av_timer_rounded;

  double th = 0, om = 0, lastCross = -1, tMeas = 0;
  final List<Offset> trail = <Offset>[];
  final PhysSeries sth = PhysSeries('θ (°)', PD.amber);

  BandulExp() {
    addParam(PhysParam('L', 'Panjang tali L', unit: 'm', min: 0.2, max: 3, step: 0.05, value: 1, decimals: 2));
    addParam(PhysParam('m', 'Massa beban m', unit: 'kg', min: 0.1, max: 5, step: 0.1, value: 0.5));
    addParam(PhysParam('th0', 'Simpangan awal θ₀', unit: '°', min: 5, max: 80, step: 1, value: 20, decimals: 0));
    addParam(PhysParam('g', 'Gravitasi', value: 0, choices: kGravityNames));
    addParam(PhysParam('b', 'Redaman udara', unit: '/s', min: 0, max: 0.5, step: 0.01, value: 0.02, decimals: 2));
    reset();
  }

  double get g => kGravityValues[choice('g')];
  double get tTheory => 2 * math.pi * math.sqrt(v('L') / g);

  @override
  List<PhysSeries> get series => [sth];
  @override
  String get graphY => 'θ (°)';

  @override
  void reset() {
    resetClock();
    th = rad(v('th0'));
    om = 0;
    lastCross = -1;
    tMeas = 0;
    trail.clear();
  }

  @override
  void step(double dt) {
    final double gl = g / v('L'), b = v('b');
    double f(double a, double w) => -gl * math.sin(a) - b * w;
    // Runge–Kutta orde 4
    final double k1t = om, k1w = f(th, om);
    final double k2t = om + 0.5 * dt * k1w, k2w = f(th + 0.5 * dt * k1t, om + 0.5 * dt * k1w);
    final double k3t = om + 0.5 * dt * k2w, k3w = f(th + 0.5 * dt * k2t, om + 0.5 * dt * k2w);
    final double k4t = om + dt * k3w, k4w = f(th + dt * k3t, om + dt * k3w);
    final double prev = th;
    th += dt / 6 * (k1t + 2 * k2t + 2 * k3t + k4t);
    om += dt / 6 * (k1w + 2 * k2w + 2 * k3w + k4w);
    t += dt;
    if (prev < 0 && th >= 0) {
      if (lastCross >= 0) tMeas = t - lastCross;
      lastCross = t;
    }
    sampleEvery(dt, 0.03, () {
      sth.add(t, deg(th));
      trail.add(Offset(math.sin(th), math.cos(th)));
      if (trail.length > 26) trail.removeAt(0);
    });
  }

  double get ep => v('m') * g * v('L') * (1 - math.cos(th));
  double get ek => 0.5 * v('m') * math.pow(v('L') * om, 2).toDouble();

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Simpangan θ', fmt(deg(th), 1), '°', PD.amber),
    PhysReadout('Kelajuan v', fmt((v('L') * om).abs(), 2), 'm/s', PD.cyan),
    PhysReadout('Periode teori', fmt(tTheory, 3), 's'),
    PhysReadout('Periode terukur', tMeas > 0 ? fmt(tMeas, 3) : '…', 's', PD.green),
    PhysReadout('Energi potensial', fmt(ep, 3), 'J', PD.violet),
    PhysReadout('Energi kinetik', fmt(ek, 3), 'J', PD.cyan),
    PhysReadout('Energi mekanik', fmt(ep + ek, 3), 'J'),
  ];

  @override
  List<String> formulas() => [
    'T = 2π·√(L/g) = 2π·√(${fmt(v('L'))}/${fmt(g)}) = ${fmt(tTheory, 3)} s',
    'f = 1/T = ${fmt(1 / tTheory, 3)} Hz',
    'Ep = m·g·L(1 − cos θ) = ${fmt(ep, 3)} J;  Ek = ½·m·v² = ${fmt(ek, 3)} J',
    'Massa beban tidak memengaruhi periode.',
  ];

  @override
  String get theory =>
      'Untuk simpangan kecil (< ±15°), bandul bergetar harmonik dengan periode T = 2π√(L/g) — hanya bergantung pada panjang tali dan gravitasi, tidak pada massa beban maupun simpangan. '
      'Pada simpangan besar periode sedikit lebih lama (bandingkan periode teori dan terukur). '
      'Energi berubah bolak-balik antara potensial (titik tertinggi) dan kinetik (titik terendah); tanpa redaman energi mekanik tetap. '
      'Coba ganti gravitasi ke Bulan: bandul berayun jauh lebih lambat.';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    final Offset pivot = Offset(s.width * 0.4, 46);
    final double ppm = math.min((by - 90) / 3.1, s.width * 0.13);
    final double L = v('L') * ppm;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: pivot + const Offset(0, -8), width: 220, height: 14), const Radius.circular(4)), Paint()..color = const Color(0xFF64748B));
    // busur derajat
    final Paint tick = Paint()
      ..color = Colors.white38
      ..strokeWidth = 1;
    for (int dgr = -80; dgr <= 80; dgr += 10) {
      final double a = rad(dgr.toDouble());
      final Offset u = Offset(math.sin(a), math.cos(a));
      c.drawLine(pivot + u * 44, pivot + u * (dgr % 30 == 0 ? 56 : 51), tick);
    }
    PD.dashLine(
      c,
      pivot,
      pivot + Offset(0, L + 30),
      Paint()
        ..color = Colors.white24
        ..strokeWidth = 1,
    );
    // jejak
    for (int i = 0; i < trail.length; i++) {
      c.drawCircle(pivot + trail[i] * L, 4, Paint()..color = PD.amber.withOpacity(0.05 + 0.25 * i / trail.length));
    }
    final Offset bob = pivot + Offset(math.sin(th), math.cos(th)) * L;
    c.drawLine(
      pivot,
      bob,
      Paint()
        ..color = Colors.white70
        ..strokeWidth = 1.6,
    );
    c.drawCircle(pivot, 5, Paint()..color = const Color(0xFFCBD5E1));
    final double br = 9 + 7 * math.pow(v('m'), 1 / 3).toDouble();
    PD.ball(c, bob, br, const Color(0xFFF59E0B));
    final Offset tang = Offset(math.cos(th), -math.sin(th));
    final double vv = v('L') * om;
    if (vv.abs() > 0.02) PD.arrow(c, bob, bob + tang * (vv * 26).clamp(-120.0, 120.0), PD.cyan, width: 2.5, label: 'v');
    PD.text(c, 'θ = ${fmt(deg(th), 1)}°', pivot + const Offset(14, 18), size: 12, bold: true, color: PD.amber);
    // batang energi
    final double e0 = v('m') * g * v('L') * (1 - math.cos(rad(v('th0'))));
    PD.energyBars(c, Rect.fromLTWH(s.width - 170, 30, 150, 170), [MapEntry('Ep', ep), MapEntry('Ek', ek), MapEntry('Total', ep + ek)], const [PD.violet, PD.cyan, PD.green], e0 * 1.05);
    PD.pill(c, 'g = ${fmt(g, 2)} m/s² · ${kGravityNames[choice('g')].split(' ').first}', Offset(s.width - 95, 222), color: Colors.white70);
  }
}

// ============================================================================
// 6. GETARAN PEGAS
// ============================================================================
class PegasExp extends PhysExperiment {
  @override
  String get id => 'pegas';
  @override
  String get title => 'Getaran Pegas (Hukum Hooke)';
  @override
  String get category => 'Mekanika';
  @override
  String get subtitle => 'Gerak harmonik sederhana, periode, energi';
  @override
  IconData get icon => Icons.waves_rounded;

  double x = 0, vel = 0;
  final PhysSeries sx = PhysSeries('y (cm)', PD.cyan);

  PegasExp() {
    addParam(PhysParam('k', 'Konstanta pegas k', unit: 'N/m', min: 5, max: 200, step: 1, value: 40, decimals: 0));
    addParam(PhysParam('m', 'Massa beban m', unit: 'kg', min: 0.1, max: 5, step: 0.1, value: 1));
    addParam(PhysParam('A', 'Simpangan awal A', unit: 'm', min: 0.02, max: 0.3, step: 0.01, value: 0.15, decimals: 2));
    addParam(PhysParam('b', 'Redaman b', unit: 'kg/s', min: 0, max: 3, step: 0.05, value: 0.1, decimals: 2));
    reset();
  }

  double get tTheory => 2 * math.pi * math.sqrt(v('m') / v('k'));

  @override
  List<PhysSeries> get series => [sx];
  @override
  String get graphY => 'simpangan y (cm)';

  @override
  void reset() {
    resetClock();
    x = v('A');
    vel = 0;
  }

  @override
  void step(double dt) {
    final double a = -(v('k') * x + v('b') * vel) / v('m');
    vel += a * dt;
    x += vel * dt;
    t += dt;
    sampleEvery(dt, 0.02, () => sx.add(t, -x * 100));
  }

  @override
  List<PhysReadout> readouts() {
    final double k = v('k'), m = v('m');
    return [
      PhysReadout('Simpangan y', fmt(-x * 100, 1), 'cm', PD.cyan),
      PhysReadout('Kecepatan v', fmt(-vel, 2), 'm/s'),
      PhysReadout('Percepatan a', fmt(k * x / m, 2), 'm/s²'),
      PhysReadout('Gaya pemulih F', fmt(-k * x, 2), 'N', PD.red),
      PhysReadout('Periode T', fmt(tTheory, 3), 's', PD.green),
      PhysReadout('Frekuensi f', fmt(1 / tTheory, 3), 'Hz'),
      PhysReadout('Ep pegas', fmt(0.5 * k * x * x, 3), 'J', PD.violet),
      PhysReadout('Ek', fmt(0.5 * m * vel * vel, 3), 'J', PD.cyan),
    ];
  }

  @override
  List<String> formulas() {
    final double k = v('k'), m = v('m');
    return [
      'F = −k·Δy = −${fmt(k, 0)} × ${fmt(x)} = ${fmt(-k * x)} N (Hukum Hooke)',
      'T = 2π·√(m/k) = 2π·√(${fmt(m)}/${fmt(k, 0)}) = ${fmt(tTheory, 3)} s',
      'Pertambahan panjang saat setimbang: Δx = m·g/k = ${fmt(m * 9.8 / k * 100, 1)} cm',
      'E = ½·k·A² = ${fmt(0.5 * k * v('A') * v('A'), 3)} J',
    ];
  }

  @override
  String get theory =>
      'Hukum Hooke: gaya pegas sebanding dengan pertambahan panjangnya, F = −k·Δx (tanda minus: gaya selalu berlawanan arah simpangan, menarik kembali ke titik setimbang). '
      'Akibatnya beban bergetar harmonik dengan periode T = 2π√(m/k): beban lebih berat → lebih lambat, pegas lebih kaku → lebih cepat. Amplitudo tidak memengaruhi periode. '
      'Redaman membuat amplitudo mengecil secara eksponensial.';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    final double cx = s.width * 0.42;
    const double topY = 40;
    final double ppm = (by - 150) / 1.1;
    final double e = v('m') * 9.8 / v('k');
    const double l0 = 0.3;
    final double springLen = ((l0 + math.min(e, 0.6) + x) * ppm).clamp(24.0, by - 120);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, topY - 8), width: 200, height: 14), const Radius.circular(4)), Paint()..color = const Color(0xFF64748B));
    PD.spring(c, Offset(cx, topY), Offset(cx, topY + springLen), coils: 14, width: 24, color: const Color(0xFFCBD5E1));
    final double bh = 34 + 10 * math.pow(v('m'), 1 / 3).toDouble();
    final Rect blk = Rect.fromLTWH(cx - 34, topY + springLen, 68, bh);
    PD.block(c, blk, const Color(0xFF7C3AED), label: '${fmt(v('m'), 1)} kg');
    // garis acuan
    final double eqY = topY + (l0 + math.min(e, 0.6)) * ppm + bh / 2;
    PD.dashLine(
      c,
      Offset(cx - 120, eqY),
      Offset(cx + 120, eqY),
      Paint()
        ..color = PD.green.withOpacity(0.7)
        ..strokeWidth = 1.2,
    );
    PD.text(c, 'setimbang', Offset(cx + 124, eqY - 7), size: 10, color: PD.green);
    final double natY = topY + l0 * ppm + bh / 2;
    PD.dashLine(
      c,
      Offset(cx - 120, natY),
      Offset(cx - 50, natY),
      Paint()
        ..color = Colors.white30
        ..strokeWidth = 1,
    );
    PD.text(c, 'panjang awal', Offset(cx - 200, natY - 7), size: 10, color: PD.dim);
    // penggaris vertikal (cm)
    final double rx = cx - 150;
    c.drawLine(
      Offset(rx, topY),
      Offset(rx, by - 20),
      Paint()
        ..color = Colors.white30
        ..strokeWidth = 1,
    );
    for (int cm = 0; cm <= 110; cm += 10) {
      final double yy = topY + cm / 100 * ppm;
      if (yy > by - 20) break;
      c.drawLine(Offset(rx, yy), Offset(rx + 8, yy), Paint()..color = Colors.white38);
      PD.text(c, '$cm', Offset(rx - 22, yy - 6), size: 9, color: PD.dim);
    }
    final Offset bc = blk.center;
    final double fk = -v('k') * x;
    if (fk.abs() > 0.05) PD.arrow(c, bc + const Offset(48, 0), bc + Offset(48, -fk.sign * math.min(90.0, 10 + fk.abs() * 3)), PD.red, label: 'F pemulih');
    PD.energyBars(c, Rect.fromLTWH(s.width - 170, 30, 150, 170), [MapEntry('Ep', 0.5 * v('k') * x * x), MapEntry('Ek', 0.5 * v('m') * vel * vel), MapEntry('Total', 0.5 * v('k') * x * x + 0.5 * v('m') * vel * vel)], const [PD.violet, PD.cyan, PD.green], 0.5 * v('k') * v('A') * v('A') * 1.05);
  }
}

// ============================================================================
// 7. TUMBUKAN
// ============================================================================
class TumbukanExp extends PhysExperiment {
  @override
  String get id => 'tumbukan';
  @override
  String get title => 'Momentum & Tumbukan';
  @override
  String get category => 'Mekanika';
  @override
  String get subtitle => 'Lenting sempurna, sebagian, tidak lenting';
  @override
  IconData get icon => Icons.compare_arrows_rounded;

  static const double track = 10, cw = 0.9;
  double x1 = 0, x2 = 0, u1 = 0, u2 = 0;
  bool collided = false;
  double flash = 0;
  final PhysSeries s1 = PhysSeries('v₁ (m/s)', PD.blue);
  final PhysSeries s2 = PhysSeries('v₂ (m/s)', PD.amber);

  TumbukanExp() {
    addParam(PhysParam('m1', 'Massa troli 1', unit: 'kg', min: 0.5, max: 5, step: 0.1, value: 1));
    addParam(PhysParam('m2', 'Massa troli 2', unit: 'kg', min: 0.5, max: 5, step: 0.1, value: 2));
    addParam(PhysParam('v1', 'Kecepatan awal v₁', unit: 'm/s', min: -5, max: 5, step: 0.1, value: 3));
    addParam(PhysParam('v2', 'Kecepatan awal v₂', unit: 'm/s', min: -5, max: 5, step: 0.1, value: -1));
    addParam(PhysParam('e', 'Koefisien restitusi e', min: 0, max: 1, step: 0.05, value: 1, decimals: 2));
    reset();
  }

  @override
  List<PhysSeries> get series => [s1, s2];
  @override
  String get graphY => 'v (m/s)';

  double get p0 => v('m1') * v('v1') + v('m2') * v('v2');
  double get k0 => 0.5 * v('m1') * v('v1') * v('v1') + 0.5 * v('m2') * v('v2') * v('v2');
  double get pNow => v('m1') * u1 + v('m2') * u2;
  double get kNow => 0.5 * v('m1') * u1 * u1 + 0.5 * v('m2') * u2 * u2;

  @override
  void reset() {
    resetClock();
    x1 = 2.5;
    x2 = 7.0;
    u1 = v('v1');
    u2 = v('v2');
    collided = false;
    flash = 0;
  }

  @override
  void step(double dt) {
    if (finished) return;
    x1 += u1 * dt;
    x2 += u2 * dt;
    t += dt;
    if (flash > 0) flash -= dt;
    if (x2 - x1 <= cw && u1 > u2) {
      final double m1 = v('m1'), m2 = v('m2'), e = v('e');
      final double p = m1 * u1 + m2 * u2;
      final double n1 = (p - m2 * e * (u1 - u2)) / (m1 + m2);
      final double n2 = (p + m1 * e * (u1 - u2)) / (m1 + m2);
      u1 = n1;
      u2 = n2;
      final double mid = (x1 + x2) / 2;
      x1 = mid - cw / 2;
      x2 = mid + cw / 2;
      collided = true;
      flash = 0.25;
    }
    // penahan di ujung lintasan
    if (x1 < cw / 2) {
      x1 = cw / 2;
      u1 = 0;
    }
    if (x2 > track - cw / 2) {
      x2 = track - cw / 2;
      u2 = 0;
    }
    if (x1 > track - cw * 1.5) {
      x1 = track - cw * 1.5;
      u1 = 0;
    }
    if (x2 < cw * 1.5) {
      x2 = cw * 1.5;
      u2 = 0;
    }
    if (t > 12 || (collided && u1.abs() < 1e-6 && u2.abs() < 1e-6)) finished = true;
    sampleEvery(dt, 0.04, () {
      s1.add(t, u1);
      s2.add(t, u2);
    });
  }

  String get _kind {
    final double e = v('e');
    if (e >= 0.999) return 'Lenting sempurna (e = 1)';
    if (e <= 0.001) return 'Tidak lenting sama sekali (e = 0)';
    return 'Lenting sebagian (0 < e < 1)';
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Jenis tumbukan', _kind),
    PhysReadout('v₁ sekarang', fmt(u1, 2), 'm/s', PD.blue),
    PhysReadout('v₂ sekarang', fmt(u2, 2), 'm/s', PD.amber),
    PhysReadout('Momentum awal', fmt(p0, 2), 'kg·m/s'),
    PhysReadout('Momentum sekarang', fmt(pNow, 2), 'kg·m/s', PD.green),
    PhysReadout('Ek awal', fmt(k0, 2), 'J'),
    PhysReadout('Ek sekarang', fmt(kNow, 2), 'J', PD.violet),
    PhysReadout('Ek hilang', k0 > 0 ? fmt((1 - kNow / k0) * 100, 1) : '0', '%'),
  ];

  @override
  List<String> formulas() => [
    'm₁v₁ + m₂v₂ = m₁v₁\' + m₂v₂\' → ${fmt(p0)} = ${fmt(pNow)} kg·m/s',
    'e = −(v₂\' − v₁\') / (v₂ − v₁) = ${fmt(v('e'))}',
    'Ek awal = ${fmt(k0)} J;  Ek akhir = ${fmt(kNow)} J',
  ];

  @override
  String get theory =>
      'Pada setiap tumbukan tanpa gaya luar, MOMENTUM TOTAL SELALU KEKAL. Yang membedakan jenis tumbukan adalah energi kinetiknya: '
      'lenting sempurna (e = 1) energi kinetik kekal; lenting sebagian (0 < e < 1) sebagian energi berubah menjadi panas/bunyi/deformasi; '
      'tidak lenting sama sekali (e = 0) kedua benda menempel dan bergerak bersama, kehilangan energi terbesar. '
      'Coba m₁ = m₂ dengan e = 1: kedua troli bertukar kecepatan.';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s, bench: 0.6);
    final double x0 = 40, ppm = (s.width - 80) / track;
    final Rect rail = Rect.fromLTWH(x0, by - 14, track * ppm, 14);
    c.drawRRect(RRect.fromRectAndRadius(rail, const Radius.circular(4)), Paint()..shader = ui.Gradient.linear(rail.topCenter, rail.bottomCenter, const [Color(0xFF94A3B8), Color(0xFF475569)]));
    for (double xx = x0 + 8; xx < rail.right - 4; xx += 14) {
      c.drawCircle(Offset(xx, by - 7), 1.6, Paint()..color = const Color(0xFF1E293B));
    }
    c.drawRect(Rect.fromLTWH(x0 - 6, by - 44, 6, 44), Paint()..color = const Color(0xFF64748B));
    c.drawRect(Rect.fromLTWH(rail.right, by - 44, 6, 44), Paint()..color = const Color(0xFF64748B));
    void cart(double xm, double m, double u, Color col, String name, bool left) {
      final double hgt = 30 + 9 * math.pow(m, 1 / 3).toDouble();
      final Rect r = Rect.fromLTWH(x0 + (xm - cw / 2) * ppm, by - 14 - hgt - 2, cw * ppm, hgt);
      PD.block(c, r, col, label: '$name\n${fmt(m, 1)} kg');
      // bumper
      final double bx = left ? r.right : r.left - 6;
      if (v('e') > 0.05) {
        c.drawRect(Rect.fromLTWH(bx, r.center.dy - 8, 6, 16), Paint()..color = const Color(0xFF111827));
      } else {
        c.drawRect(Rect.fromLTWH(bx, r.center.dy - 10, 6, 20), Paint()..color = const Color(0xFF65A30D));
      }
      if (u.abs() > 0.02) PD.arrow(c, Offset(r.center.dx, r.top - 14), Offset(r.center.dx + u * 22, r.top - 14), col, label: '${fmt(u, 1)} m/s');
    }

    cart(x1, v('m1'), u1, PD.blue, 'm₁', true);
    cart(x2, v('m2'), u2, PD.amber, 'm₂', false);
    if (flash > 0) {
      final Offset o = Offset(x0 + (x1 + x2) / 2 * ppm, by - 40);
      c.drawCircle(o, 40 * flash / 0.25 + 10, Paint()..color = Colors.white.withOpacity(0.5 * flash / 0.25));
    }
    // diagram batang momentum
    final Rect area = Rect.fromLTWH(30, by + 18, s.width - 60, s.height - by - 30);
    c.drawRRect(RRect.fromRectAndRadius(area, const Radius.circular(10)), Paint()..color = const Color(0xFF0B1120).withOpacity(0.6));
    final double maxP = [v('m1') * v('v1'), v('m2') * v('v2'), p0, v('m1') * u1, v('m2') * u2].map((e) => e.abs()).reduce(math.max).clamp(0.5, 1e9).toDouble();
    final double mid = area.center.dy + 6;
    c.drawLine(Offset(area.left + 10, mid), Offset(area.right - 10, mid), Paint()..color = Colors.white24);
    void bar(double xFrac, double val, Color col, String lab) {
      final double hh = val / maxP * (area.height / 2 - 18);
      final double bx = area.left + area.width * xFrac;
      c.drawRect(Rect.fromLTRB(bx - 14, math.min(mid, mid - hh), bx + 14, math.max(mid, mid - hh)), Paint()..color = col);
      PD.text(c, lab, Offset(bx, area.bottom - 9), size: 9.5, color: PD.dim, center: true);
    }

    PD.text(c, 'Momentum SEBELUM', Offset(area.left + area.width * 0.22, area.top + 9), size: 10, color: PD.dim, center: true, bold: true);
    PD.text(c, 'Momentum SEKARANG', Offset(area.left + area.width * 0.72, area.top + 9), size: 10, color: PD.dim, center: true, bold: true);
    bar(0.12, v('m1') * v('v1'), PD.blue, 'p₁');
    bar(0.22, v('m2') * v('v2'), PD.amber, 'p₂');
    bar(0.32, p0, PD.green, 'total');
    bar(0.62, v('m1') * u1, PD.blue, 'p₁\'');
    bar(0.72, v('m2') * u2, PD.amber, 'p₂\'');
    bar(0.82, pNow, PD.green, 'total');
  }
}

// ============================================================================
// 8. HUKUM ARCHIMEDES
// ============================================================================
class ArchimedesExp extends PhysExperiment {
  @override
  String get id => 'archimedes';
  @override
  String get title => 'Hukum Archimedes';
  @override
  String get category => 'Mekanika';
  @override
  String get subtitle => 'Gaya apung: terapung, melayang, tenggelam';
  @override
  IconData get icon => Icons.water_rounded;

  static const List<String> fluidNames = ['Air (1000)', 'Air laut (1025)', 'Minyak (800)', 'Gliserin (1260)', 'Raksa (13600)'];
  static const List<double> fluidRho = [1000, 1025, 800, 1260, 13600];
  static const List<int> fluidColor = [0x803B82F6, 0x800D9488, 0x99D97706, 0x66E0F2FE, 0xEE9CA3AF];
  static const double tankDepth = 0.5, tankArea = 0.12;
  double d = -0.15, vel = 0; // kedalaman dasar benda di bawah permukaan (m)
  final PhysSeries sFa = PhysSeries('F apung (N)', PD.blue);
  final PhysSeries sW = PhysSeries('Berat (N)', PD.red);

  ArchimedesExp() {
    addParam(PhysParam('rb', 'Massa jenis benda ρ', unit: 'kg/m³', min: 100, max: 12000, step: 50, value: 600, decimals: 0));
    addParam(PhysParam('fl', 'Zat cair', value: 0, choices: fluidNames));
    addParam(PhysParam('a', 'Sisi kubus', unit: 'cm', min: 5, max: 20, step: 1, value: 10, decimals: 0));
    addParam(PhysParam('mode', 'Cara percobaan', value: 0, choices: const ['Dilepas ke zat cair', 'Digantung pada neraca pegas']));
    reset();
  }

  double get a => v('a') / 100;
  double get vol => a * a * a;
  double get rf => fluidRho[choice('fl')];
  double get weight => v('rb') * vol * 9.8;
  double get hSub => d.clamp(0.0, a);
  double get fa => rf * 9.8 * a * a * hSub;
  bool get hanging => choice('mode') == 1;

  @override
  List<PhysSeries> get series => [sW, sFa];
  @override
  String get graphY => 'gaya (N)';

  @override
  void reset() {
    resetClock();
    d = hanging ? -0.08 : -0.12;
    vel = 0;
  }

  @override
  void step(double dt) {
    t += dt;
    if (hanging) {
      if (d < a + 0.05) {
        d += 0.05 * dt;
      } else {
        finished = true;
      }
    } else {
      final double m = v('rb') * vol;
      final double frac = hSub / a;
      final double w0 = math.sqrt(9.8 * rf / (v('rb') * a));
      final double damp = frac > 0 ? 2 * 0.35 * w0 * m * vel : 0;
      final double acc = (weight - fa - damp) / m;
      vel += acc * dt;
      d += vel * dt;
      final double floor = tankDepth - 0.002;
      if (d > floor) {
        d = floor;
        vel = 0;
      }
      if (t > 10) finished = true;
    }
    sampleEvery(dt, 0.05, () {
      sW.add(t, weight);
      sFa.add(t, fa);
    });
  }

  String get status {
    final double ratio = v('rb') / rf;
    if ((ratio - 1).abs() < 0.02) return 'MELAYANG (ρ benda ≈ ρ zat cair)';
    if (ratio < 1) return 'TERAPUNG — ${fmt(ratio * 100, 0)}% volume tercelup';
    return 'TENGGELAM (ρ benda > ρ zat cair)';
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Keadaan akhir', status),
    PhysReadout('Berat benda W', fmt(weight, 2), 'N', PD.red),
    PhysReadout('Gaya apung Fa', fmt(fa, 2), 'N', PD.blue),
    PhysReadout('Volume tercelup', fmt(hSub / a * 100, 0), '%'),
    if (hanging) PhysReadout('Neraca (berat semu)', fmt(math.max(0.0, weight - fa), 2), 'N', PD.amber),
    PhysReadout('ρ benda / ρ zat cair', fmt(v('rb') / rf, 2)),
    PhysReadout('Kenaikan permukaan', fmt(a * a * hSub / tankArea * 1000, 1), 'mm'),
  ];

  @override
  List<String> formulas() => [
    'W = ρ_b·V·g = ${fmt(v('rb'), 0)} × ${fmtA(vol)} × 9,8 = ${fmt(weight)} N',
    'Fa = ρ_f·g·V_celup = ${fmt(rf, 0)} × 9,8 × ${fmtA(a * a * hSub)} = ${fmt(fa)} N',
    if (hanging) 'Berat semu = W − Fa = ${fmt(math.max(0.0, weight - fa))} N',
    'Terapung bila ρ_b < ρ_f; bagian tercelup = ρ_b/ρ_f = ${fmt(math.min(1.0, v('rb') / rf) * 100, 0)}%',
  ];

  @override
  String get theory =>
      'Hukum Archimedes: benda yang dicelupkan ke zat cair mendapat gaya ke atas (gaya apung) sebesar berat zat cair yang dipindahkannya, Fa = ρ_f·g·V_celup. '
      'Benda terapung bila massa jenisnya lebih kecil dari zat cair, melayang bila sama, dan tenggelam bila lebih besar. '
      'Pada neraca pegas, angka yang terbaca berkurang tepat sebesar gaya apung (berat semu). Coba besi (≈7900) di dalam raksa: besi justru terapung!';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    final double tankH = math.min(by - 130, s.width * 0.36);
    final double ppm = tankH / tankDepth;
    final double tankW = math.sqrt(tankArea) * 1.15 * ppm;
    final double cx = s.width * 0.42;
    final Rect tank = Rect.fromLTWH(cx - tankW / 2, by - tankH - 6, tankW, tankH);
    final double rise = a * a * hSub / tankArea * ppm;
    final double surfY = tank.top + tankH * 0.18 - rise;
    final Color fc = Color(fluidColor[choice('fl')]);
    c.drawRect(Rect.fromLTRB(tank.left, surfY, tank.right, tank.bottom), Paint()..shader = ui.Gradient.linear(Offset(0, surfY), tank.bottomCenter, [Color.lerp(fc, Colors.white, 0.15)!, fc]));
    c.drawLine(
      Offset(tank.left, surfY),
      Offset(tank.right, surfY),
      Paint()
        ..color = Colors.white54
        ..strokeWidth = 1.2,
    );
    // benda
    final double side = a * ppm;
    final double topY = surfY + d * ppm - side;
    final Rect cube = Rect.fromLTWH(cx - side / 2, topY, side, side);
    final double dens = (math.log(v('rb')) - math.log(100)) / (math.log(12000) - math.log(100));
    final Color bc = Color.lerp(const Color(0xFFD9B98A), const Color(0xFF475569), dens.clamp(0.0, 1.0))!;
    if (hanging) {
      // statif + neraca pegas
      final double sy = 30;
      c.drawLine(
        Offset(tank.right + 40, by),
        Offset(tank.right + 40, sy - 10),
        Paint()
          ..color = const Color(0xFF64748B)
          ..strokeWidth = 6,
      );
      c.drawLine(
        Offset(tank.right + 40, sy - 10),
        Offset(cx, sy - 10),
        Paint()
          ..color = const Color(0xFF64748B)
          ..strokeWidth = 6,
      );
      final Rect scale = Rect.fromCenter(center: Offset(cx, sy + 28), width: 30, height: 64);
      c.drawRRect(RRect.fromRectAndRadius(scale, const Radius.circular(6)), Paint()..color = const Color(0xFFE5E7EB));
      final double reading = math.max(0.0, weight - fa);
      final double frac = (reading / math.max(weight, 0.01)).clamp(0.0, 1.0);
      c.drawRect(Rect.fromLTWH(scale.left + 6, scale.top + 6, scale.width - 12, (scale.height - 12) * frac), Paint()..color = PD.amber);
      c.drawLine(
        Offset(cx, scale.bottom),
        Offset(cx, topY),
        Paint()
          ..color = Colors.white70
          ..strokeWidth = 1.5,
      );
      PD.pill(c, 'Neraca: ${fmt(reading, 2)} N', Offset(cx + 90, sy + 28), color: PD.amber, border: PD.amber);
    }
    PD.block(c, cube, bc, label: '${fmt(v('rb'), 0)}', radius: 3);
    // gaya
    final double k = 70 / math.max(math.max(weight, fa), 0.01);
    PD.arrow(c, cube.center + const Offset(-14, 0), cube.center + Offset(-14, weight * k), PD.red, label: 'W');
    if (fa > 0.001) PD.arrow(c, cube.center + const Offset(14, 0), cube.center + Offset(14, -fa * k), PD.blue, label: 'Fa');
    // kaca tangki
    c.drawRect(
      tank,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white.withOpacity(0.6),
    );
    PD.text(c, fluidNames[choice('fl')], Offset(tank.left + 8, tank.bottom - 22), size: 11, bold: true, color: Colors.white);
    if (!hanging && t > 3) PD.pill(c, status, Offset(cx, 24), color: PD.cyan, border: Colors.white24);
  }
}
