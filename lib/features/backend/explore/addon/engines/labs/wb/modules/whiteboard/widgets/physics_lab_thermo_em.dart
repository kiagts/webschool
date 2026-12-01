// ============================================================================
// LAB FISIKA — TERMODINAMIKA, LISTRIK-MAGNET & FISIKA MODERN
// Kalor & perubahan wujud · Gas ideal · Rangkaian listrik ·
// Induksi elektromagnetik · Efek fotolistrik
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'physics_lab_core.dart';

// ============================================================================
// 13. KALOR & PERUBAHAN WUJUD
// ============================================================================
class KalorExp extends PhysExperiment {
  @override
  String get id => 'kalor';
  @override
  String get title => 'Kalor & Perubahan Wujud';
  @override
  String get category => 'Termodinamika';
  @override
  String get subtitle => 'Es → air → uap, kurva pemanasan';
  @override
  IconData get icon => Icons.local_fire_department_rounded;

  static const double cIce = 2100, cWater = 4200, cSteam = 2010, lf = 334000, lv = 2260000, tEnd = 120;
  double q = 0, tReal = 0;
  final PhysSeries sT = PhysSeries('suhu (°C)', PD.red, maxPoints: 1200);

  KalorExp() {
    addParam(PhysParam('m', 'Massa es m', unit: 'kg', min: 0.1, max: 2, step: 0.05, value: 0.5, decimals: 2));
    addParam(PhysParam('P', 'Daya pemanas P', unit: 'W', min: 100, max: 3000, step: 50, value: 1000, decimals: 0));
    addParam(PhysParam('T0', 'Suhu awal es', unit: '°C', min: -40, max: 0, step: 1, value: -20, decimals: 0));
    reset();
  }

  double get m => v('m');
  double get q1 => m * cIce * (0 - v('T0'));
  double get q2 => m * lf;
  double get q3 => m * cWater * 100;
  double get q4 => m * lv;
  double get q5 => m * cSteam * (tEnd - 100);
  double get qTotal => q1 + q2 + q3 + q4 + q5;
  double get speedup => qTotal / (v('P') * 30); // seluruh proses ±30 detik layar

  @override
  List<PhysSeries> get series => [sT];
  @override
  String get graphX => 'waktu nyata (menit)';
  @override
  String get graphY => 'T (°C)';

  @override
  void reset() {
    resetClock();
    q = 0;
    tReal = 0;
  }

  /// Suhu & fraksi wujud dari kalor yang sudah diserap.
  ({double temp, double ice, double water, double steam, int stage}) get state {
    double r = q;
    if (r < q1) return (temp: v('T0') + r / (m * cIce), ice: 1.0, water: 0.0, steam: 0.0, stage: 1);
    r -= q1;
    if (r < q2) return (temp: 0.0, ice: 1 - r / q2, water: r / q2, steam: 0.0, stage: 2);
    r -= q2;
    if (r < q3) return (temp: r / (m * cWater), ice: 0.0, water: 1.0, steam: 0.0, stage: 3);
    r -= q3;
    if (r < q4) return (temp: 100.0, ice: 0.0, water: 1 - r / q4, steam: r / q4, stage: 4);
    r -= q4;
    return (temp: 100 + r / (m * cSteam), ice: 0.0, water: 0.0, steam: 1.0, stage: 5);
  }

  @override
  void step(double dt) {
    if (finished) return;
    final double dr = dt * speedup;
    q += v('P') * dr;
    tReal += dr;
    t += dt;
    if (q >= qTotal) {
      q = qTotal;
      finished = true;
    }
    sampleEvery(dt, 0.05, () => sT.add(tReal / 60, state.temp));
  }

  static const List<String> _phase = ['', 'Es (padat) dipanaskan', 'Es MELEBUR (suhu tetap 0 °C)', 'Air (cair) dipanaskan', 'Air MENDIDIH (suhu tetap 100 °C)', 'Uap dipanaskan'];

  @override
  List<PhysReadout> readouts() {
    final st = state;
    return [
      PhysReadout('Suhu', fmt(st.temp, 1), '°C', PD.red),
      PhysReadout('Tahap', _phase[st.stage], '', PD.amber),
      PhysReadout('Kalor diserap Q', fmt(q / 1000, 1), 'kJ'),
      PhysReadout('Waktu nyata', fmt(tReal / 60, 1), 'menit'),
      PhysReadout('Es / air / uap', '${fmt(st.ice * 100, 0)} / ${fmt(st.water * 100, 0)} / ${fmt(st.steam * 100, 0)}', '%'),
    ];
  }

  @override
  List<String> formulas() => [
    'Q₁ = m·c_es·ΔT = ${fmt(m)} × 2100 × ${fmt(-v('T0'), 0)} = ${fmt(q1 / 1000, 1)} kJ',
    'Q₂ = m·L_lebur = ${fmt(m)} × 334 000 = ${fmt(q2 / 1000, 1)} kJ',
    'Q₃ = m·c_air·ΔT = ${fmt(m)} × 4200 × 100 = ${fmt(q3 / 1000, 1)} kJ',
    'Q₄ = m·L_uap = ${fmt(m)} × 2 260 000 = ${fmt(q4 / 1000, 1)} kJ',
    't = Q/P → seluruh proses ±${fmt(qTotal / v('P') / 60, 1)} menit dengan pemanas ${fmt(v('P'), 0)} W',
  ];

  @override
  String get theory =>
      'Kalor yang diserap zat dapat menaikkan suhu (Q = m·c·ΔT) atau mengubah wujud tanpa menaikkan suhu (Q = m·L). '
      'Itulah sebabnya kurva pemanasan memiliki dua "dataran": saat es melebur (0 °C) dan saat air mendidih (100 °C), seluruh kalor dipakai untuk memutus ikatan antarpartikel. '
      'Penguapan membutuhkan kalor jauh lebih besar daripada peleburan, sehingga dataran 100 °C paling panjang. (Animasi dipercepat; waktu nyata tertulis di grafik.)';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    final st = state;
    final double cx = s.width * 0.42;
    // pemanas
    final double heat = (v('P') / 3000).clamp(0.15, 1.0);
    final Rect plate = Rect.fromCenter(center: Offset(cx, by - 14), width: 200, height: 28);
    c.drawRRect(RRect.fromRectAndRadius(plate, const Radius.circular(6)), Paint()..color = const Color(0xFF374151));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: plate.center - const Offset(0, 12), width: 170, height: 6), const Radius.circular(3)), Paint()..color = Color.lerp(const Color(0xFF7F1D1D), const Color(0xFFF97316), heat)!);
    // gelas kimia
    final double bh = math.min(by - 120, 260.0), bw = bh * 0.8;
    final Rect beaker = Rect.fromLTWH(cx - bw / 2, by - 28 - bh, bw, bh);
    final double liquidFrac = 0.15 + 0.5 * (st.water + st.ice * 0.9);
    final double surf = beaker.bottom - bh * liquidFrac * (1 - st.steam * 0.9);
    if (st.water > 0.01) {
      c.drawRect(Rect.fromLTRB(beaker.left + 3, surf, beaker.right - 3, beaker.bottom - 3), Paint()..color = const Color(0x803B82F6));
    }
    // es batu
    final int cubes = (st.ice * 9).ceil();
    for (int i = 0; i < cubes; i++) {
      final double sz = 26 + 6 * math.sin(i * 1.7);
      final double shrink = i == cubes - 1 ? ((st.ice * 9) - (cubes - 1)).clamp(0.3, 1.0) : 1.0;
      final double cxx = beaker.left + 18 + (i % 3) * (bw - 36) / 2.4 + 10 * math.sin(i * 2.3);
      final double cyy = beaker.bottom - 22 - (i ~/ 3) * 30;
      final Rect r = Rect.fromCenter(center: Offset(cxx, cyy), width: sz * shrink, height: sz * shrink);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), Paint()..color = const Color(0xDDE0F2FE));
      c.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(5)),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white,
      );
    }
    // gelembung mendidih
    if (st.stage == 4 || (st.stage == 3 && st.temp > 85)) {
      final double inten = st.stage == 4 ? 1 : (st.temp - 85) / 15;
      for (int i = 0; i < 40; i++) {
        if ((i % 10) / 10 > inten) continue;
        final double ph = (t * (0.6 + (i % 5) * 0.15) + i * 0.37) % 1.0;
        final double x = beaker.left + 14 + ((i * 37) % 100) / 100 * (bw - 28);
        final double y = ui.lerpDouble(beaker.bottom - 6, surf + 4, ph)!;
        c.drawCircle(
          Offset(x, y),
          2 + (i % 3) * 1.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.white70,
        );
      }
    }
    // uap
    final double steamI = st.stage >= 4 ? (0.25 + 0.6 * st.steam) : (st.stage == 3 ? (st.temp / 100) * 0.15 : 0);
    if (steamI > 0.01) {
      for (int i = 0; i < 14; i++) {
        final double ph = (t * 0.25 + i / 14) % 1.0;
        final Offset o = Offset(cx + math.sin(i * 1.9 + t) * bw * 0.3, beaker.top - ph * 120);
        final double r = 18 + ph * 30;
        c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o, r, [Colors.white.withOpacity(steamI * (1 - ph) * 0.6), Colors.white.withOpacity(0)]));
      }
    }
    // kaca
    c.drawRect(
      beaker,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white60,
    );
    // termometer
    final double tx = beaker.right + 60;
    final Rect tube = Rect.fromLTWH(tx - 7, beaker.top - 30, 14, bh + 10);
    c.drawRRect(RRect.fromRectAndRadius(tube, const Radius.circular(7)), Paint()..color = Colors.white.withOpacity(0.85));
    c.drawCircle(Offset(tx, tube.bottom + 6), 13, Paint()..color = PD.red);
    final double frac = ((st.temp + 40) / 170).clamp(0.0, 1.0);
    c.drawRect(Rect.fromLTRB(tx - 3, tube.bottom - (tube.height - 10) * frac, tx + 3, tube.bottom + 4), Paint()..color = PD.red);
    for (int tc = -40; tc <= 130; tc += 20) {
      final double yy = tube.bottom - (tube.height - 10) * ((tc + 40) / 170);
      c.drawLine(Offset(tx + 8, yy), Offset(tx + 14, yy), Paint()..color = Colors.white70);
      PD.text(c, '$tc', Offset(tx + 18, yy - 6), size: 9, color: tc == 0 || tc == 100 ? PD.amber : PD.dim, bold: tc == 0 || tc == 100);
    }
    PD.pill(c, '${fmt(st.temp, 1)} °C · ${_phase[st.stage]}', Offset(cx, 24), color: PD.amber, border: Colors.white24);
  }
}

// ============================================================================
// 14. GAS IDEAL
// ============================================================================
class GasExp extends PhysExperiment {
  @override
  String get id => 'gas';
  @override
  String get title => 'Gas Ideal (PV = nRT)';
  @override
  String get category => 'Termodinamika';
  @override
  String get subtitle => 'Isotermal, isobarik, isokhorik + teori kinetik';
  @override
  IconData get icon => Icons.bubble_chart_rounded;

  static const double R = 8.314;
  static const int nP = 70;
  final List<Offset> pos = <Offset>[];
  final List<Offset> vel = <Offset>[];
  double _lastT = 300, _lockP = 0, _lockV = 5;
  double hitFlash = 0;
  final PhysSeries pv = PhysSeries('keadaan gas', PD.amber, maxPoints: 400);

  GasExp() {
    addParam(PhysParam('proc', 'Proses', value: 0, choices: const ['Bebas', 'Isotermal (T tetap)', 'Isobarik (P tetap)', 'Isokhorik (V tetap)'], resets: false));
    addParam(PhysParam('T', 'Suhu T', unit: 'K', min: 100, max: 1000, step: 10, value: 300, decimals: 0, resets: false));
    addParam(PhysParam('V', 'Volume V', unit: 'L', min: 1, max: 10, step: 0.1, value: 5, resets: false));
    addParam(PhysParam('n', 'Jumlah zat n', unit: 'mol', min: 0.2, max: 3, step: 0.1, value: 1, resets: false));
    reset();
  }

  double get pressure => v('n') * R * v('T') / (v('V') / 1000) / 1000; // kPa

  @override
  List<PhysSeries> get series => [pv];
  @override
  String get graphX => 'V (L)';
  @override
  String get graphY => 'P (kPa)';

  @override
  void reset() {
    resetClock();
    final math.Random rnd = math.Random(7);
    pos.clear();
    vel.clear();
    final double sp = _speedScale;
    for (int i = 0; i < nP; i++) {
      pos.add(Offset(rnd.nextDouble(), rnd.nextDouble()));
      final double a = rnd.nextDouble() * math.pi * 2;
      final double mag = sp * (0.6 + rnd.nextDouble() * 0.8);
      vel.add(Offset(math.cos(a), math.sin(a)) * mag);
    }
    _lastT = v('T');
    _lockP = pressure;
    _lockV = v('V');
    pv.add(v('V'), pressure);
  }

  double get _speedScale => 0.35 * math.sqrt(v('T') / 300);

  @override
  void onParamChanged(PhysParam x) {
    final int proc = choice('proc');
    if (x.key == 'proc') {
      _lockP = pressure;
      _lockV = v('V');
      _lastT = v('T');
      pv.clear();
      pv.add(v('V'), pressure);
      return;
    }
    if (proc == 1 && x.key == 'T') {
      x.value = _lastT; // isotermal: suhu dikunci
    } else if (proc == 3 && x.key == 'V') {
      x.value = _lockV; // isokhorik: volume dikunci
    } else if (proc == 2) {
      // isobarik: P tetap → V/T tetap
      if (x.key == 'T') {
        p['V']!.value = (v('n') * R * v('T') / (_lockP * 1000) * 1000).clamp(1.0, 10.0);
      } else if (x.key == 'V') {
        p['T']!.value = (_lockP * 1000 * (v('V') / 1000) / (v('n') * R)).clamp(100.0, 1000.0);
      }
    }
    // kecepatan partikel sebanding √T
    final double k = math.sqrt(v('T') / _lastT);
    for (int i = 0; i < vel.length; i++) {
      vel[i] = vel[i] * k;
    }
    _lastT = v('T');
    pv.add(v('V'), pressure);
  }

  @override
  void step(double dt) {
    t += dt;
    if (hitFlash > 0) hitFlash -= dt * 3;
    // kotak ternormalisasi: lebar sebanding volume (dinding kanan = piston)
    final double wNorm = v('V') / 10;
    for (int i = 0; i < pos.length; i++) {
      Offset q = pos[i] + vel[i] * dt;
      Offset u = vel[i];
      if (q.dx < 0) {
        q = Offset(-q.dx, q.dy);
        u = Offset(-u.dx, u.dy);
      }
      if (q.dx > wNorm) {
        q = Offset(2 * wNorm - q.dx, q.dy);
        u = Offset(-u.dx, u.dy);
        hitFlash = 1;
      }
      if (q.dy < 0) {
        q = Offset(q.dx, -q.dy);
        u = Offset(u.dx, -u.dy);
      }
      if (q.dy > 1) {
        q = Offset(q.dx, 2 - q.dy);
        u = Offset(u.dx, -u.dy);
      }
      pos[i] = Offset(q.dx.clamp(0.0, wNorm), q.dy.clamp(0.0, 1.0));
      vel[i] = u;
    }
  }

  @override
  List<PhysReadout> readouts() {
    final double vrms = math.sqrt(3 * R * v('T') / 0.029);
    return [
      PhysReadout('Tekanan P', fmt(pressure, 1), 'kPa', PD.amber),
      PhysReadout('Volume V', fmt(v('V'), 2), 'L'),
      PhysReadout('Suhu T', '${fmt(v('T'), 0)} K (${fmt(v('T') - 273, 0)} °C)', '', PD.red),
      PhysReadout('Jumlah zat n', fmt(v('n'), 2), 'mol'),
      PhysReadout('PV/T', fmt(pressure * v('V') / v('T'), 3), 'kPa·L/K'),
      PhysReadout('v_rms (udara)', fmt(vrms, 0), 'm/s', PD.cyan),
      PhysReadout('Ek rata-rata partikel', fmtA(1.5 * 1.38e-23 * v('T')), 'J'),
    ];
  }

  @override
  List<String> formulas() => [
    'P = nRT/V = ${fmt(v('n'))} × 8,314 × ${fmt(v('T'), 0)} / ${fmt(v('V') / 1000, 4)} m³ = ${fmt(pressure, 1)} kPa',
    'Isotermal: P₁V₁ = P₂V₂ (Boyle) · Isobarik: V₁/T₁ = V₂/T₂ (Charles) · Isokhorik: P₁/T₁ = P₂/T₂ (Gay-Lussac)',
    'v_rms = √(3RT/M) = ${fmt(math.sqrt(3 * R * v('T') / 0.029), 0)} m/s;  Ek = 3/2·k·T',
  ];

  @override
  String get theory =>
      'Tekanan gas berasal dari tumbukan partikel-partikel gas dengan dinding wadah. Bila suhu naik, partikel bergerak lebih cepat (v ∝ √T) sehingga tumbukan lebih sering dan lebih keras → tekanan naik. '
      'Bila volume diperkecil, partikel lebih sering menumbuk dinding → tekanan naik. Pilih "Proses" untuk mengunci salah satu besaran dan amati garis pada diagram P–V: isotermal berbentuk hiperbola, isobarik mendatar, isokhorik tegak.';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    final double h = math.min(by - 110, 230.0);
    final double fullW = math.min(s.width * 0.62, 520.0);
    final double x0 = s.width * 0.1, top = by - 60 - h;
    final double w = fullW * v('V') / 10;
    // pemanas/pendingin
    final double hot = ((v('T') - 100) / 900).clamp(0.0, 1.0);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x0, by - 50, fullW, 16), const Radius.circular(6)), Paint()..color = Color.lerp(const Color(0xFF1D4ED8), const Color(0xFFF97316), hot)!);
    PD.text(c, hot > 0.25 ? 'pemanas' : 'pendingin', Offset(x0 + 8, by - 30), size: 10, color: PD.dim);
    // silinder
    final Rect cyl = Rect.fromLTWH(x0, top, fullW + 30, h);
    c.drawRRect(RRect.fromRectAndRadius(cyl, const Radius.circular(10)), Paint()..color = Colors.white.withOpacity(0.05));
    c.drawRRect(
      RRect.fromRectAndRadius(cyl, const Radius.circular(10)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white54,
    );
    final Rect gas = Rect.fromLTWH(x0 + 3, top + 3, w - 3, h - 6);
    c.drawRect(gas, Paint()..color = Color.lerp(const Color(0x223B82F6), const Color(0x33F97316), hot)!);
    // partikel
    final double sp0 = _speedScale;
    for (int i = 0; i < pos.length; i++) {
      final Offset q = Offset(gas.left + pos[i].dx / (v('V') / 10) * gas.width, gas.top + pos[i].dy * gas.height);
      final double spd = vel[i].distance / (sp0 * 1.4);
      c.drawCircle(q, 4.5, Paint()..color = Color.lerp(const Color(0xFF60A5FA), const Color(0xFFF87171), spd.clamp(0.0, 1.0))!);
    }
    // piston
    final Rect piston = Rect.fromLTWH(gas.right, top + 2, 16, h - 4);
    PD.block(c, piston, Color.lerp(const Color(0xFF64748B), Colors.white, hitFlash.clamp(0.0, 1.0) * 0.3)!, radius: 3);
    c.drawRect(Rect.fromLTWH(piston.right, top + h / 2 - 5, s.width - piston.right - 20, 10), Paint()..color = const Color(0xFF94A3B8));
    // manometer & termometer
    PD.dial(c, Offset(x0 + 40, top - 46), 34, pressure, 0, 12000, label: 'kPa', color: PD.amber);
    PD.dial(c, Offset(x0 + 130, top - 46), 34, v('T'), 0, 1000, label: 'K', color: PD.red);
    PD.pill(c, ['Bebas', 'Isotermal: T dikunci', 'Isobarik: P dikunci', 'Isokhorik: V dikunci'][choice('proc')], Offset(s.width * 0.7, 28), color: PD.cyan, border: Colors.white24);
  }
}

// ============================================================================
// 15. RANGKAIAN LISTRIK
// ============================================================================
class RangkaianExp extends PhysExperiment {
  @override
  String get id => 'rangkaian';
  @override
  String get title => 'Rangkaian Listrik (Hukum Ohm)';
  @override
  String get category => 'Listrik & Magnet';
  @override
  String get subtitle => 'Seri, paralel, campuran, nyala lampu';
  @override
  IconData get icon => Icons.electrical_services_rounded;

  final PhysSeries l1 = PhysSeries('R₁', PD.amber);
  final PhysSeries l2 = PhysSeries('R₂', PD.cyan);
  final PhysSeries l3 = PhysSeries('R₃', PD.pink);

  RangkaianExp() {
    addParam(PhysParam('mode', 'Susunan', value: 0, choices: const ['Seri', 'Paralel', 'Campuran: R₁ seri (R₂ ∥ R₃)']));
    addParam(PhysParam('E', 'GGL baterai ε', unit: 'V', min: 1.5, max: 24, step: 0.5, value: 12));
    addParam(PhysParam('r', 'Hambatan dalam r', unit: 'Ω', min: 0, max: 2, step: 0.1, value: 0.5));
    addParam(PhysParam('R1', 'Lampu 1 (R₁)', unit: 'Ω', min: 1, max: 50, step: 1, value: 10, decimals: 0));
    addParam(PhysParam('R2', 'Lampu 2 (R₂)', unit: 'Ω', min: 1, max: 50, step: 1, value: 20, decimals: 0));
    addParam(PhysParam('R3', 'Lampu 3 (R₃)', unit: 'Ω', min: 1, max: 50, step: 1, value: 30, decimals: 0));
    reset();
  }

  @override
  List<PhysSeries> get series => [l1, l2, l3];
  @override
  String get graphX => 'V (volt)';
  @override
  String get graphY => 'I (A)';

  double get r1 => v('R1');
  double get r2 => v('R2');
  double get r3 => v('R3');

  /// Hambatan luar total.
  double get rLoad {
    switch (choice('mode')) {
      case 1:
        return 1 / (1 / r1 + 1 / r2 + 1 / r3);
      case 2:
        return r1 + r2 * r3 / (r2 + r3);
      default:
        return r1 + r2 + r3;
    }
  }

  double get iTot => v('E') / (rLoad + v('r'));
  double get vTerm => v('E') - iTot * v('r');

  /// Arus tiap lampu.
  List<double> get currents {
    final double i = iTot;
    switch (choice('mode')) {
      case 1:
        return [vTerm / r1, vTerm / r2, vTerm / r3];
      case 2:
        final double v23 = i * r2 * r3 / (r2 + r3);
        return [i, v23 / r2, v23 / r3];
      default:
        return [i, i, i];
    }
  }

  @override
  void reset() {
    resetClock();
    for (final PhysSeries s in series) {
      s.clear();
    }
    final List<double> rs = [r1, r2, r3];
    final List<PhysSeries> ss = [l1, l2, l3];
    for (int k = 0; k < 3; k++) {
      ss[k].add(0, 0);
      ss[k].add(v('E'), v('E') / rs[k]);
    }
  }

  @override
  void step(double dt) {
    t += dt;
  }

  @override
  List<PhysReadout> readouts() {
    final List<double> ii = currents;
    final List<double> rs = [r1, r2, r3];
    return [
      PhysReadout('Hambatan total', fmt(rLoad + v('r'), 2), 'Ω'),
      PhysReadout('Arus total I', fmt(iTot, 3), 'A', PD.amber),
      PhysReadout('Tegangan jepit', fmt(vTerm, 2), 'V', PD.cyan),
      for (int k = 0; k < 3; k++) PhysReadout('Lampu ${k + 1}: I · V · P', '${fmt(ii[k], 3)} A · ${fmt(ii[k] * rs[k], 2)} V · ${fmt(ii[k] * ii[k] * rs[k], 2)} W'),
      PhysReadout('Daya total', fmt(iTot * vTerm, 2), 'W', PD.green),
    ];
  }

  @override
  List<String> formulas() {
    final int mode = choice('mode');
    return [
      if (mode == 0) 'R_s = R₁ + R₂ + R₃ = ${fmt(rLoad, 2)} Ω',
      if (mode == 1) '1/R_p = 1/R₁ + 1/R₂ + 1/R₃ → R_p = ${fmt(rLoad, 2)} Ω',
      if (mode == 2) 'R = R₁ + R₂R₃/(R₂ + R₃) = ${fmt(rLoad, 2)} Ω',
      'I = ε/(R + r) = ${fmt(v('E'))}/(${fmt(rLoad, 2)} + ${fmt(v('r'))}) = ${fmt(iTot, 3)} A',
      'V_jepit = ε − I·r = ${fmt(vTerm, 2)} V',
      'P = I²·R (lampu dengan daya terbesar menyala paling terang)',
    ];
  }

  @override
  String get theory =>
      'Hukum Ohm: V = I·R. Pada rangkaian SERI arus sama di setiap lampu dan tegangan terbagi; bila satu lampu putus semua padam. '
      'Pada rangkaian PARALEL tegangan setiap cabang sama dan arus terbagi (cabang berhambatan kecil mendapat arus besar); hambatan total lebih kecil dari hambatan terkecil. '
      'Kecerahan lampu sebanding dengan dayanya, P = I²R. Titik biru menggambarkan elektron yang bergerak dari kutub negatif ke kutub positif (berlawanan dengan arah arus konvensional).';

  // ------------------------------------------------------------ gambar
  void _wire(Canvas c, List<Offset> pts, double current) {
    final Paint wp = Paint()
      ..color = const Color(0xFFB45309)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final Path path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final Offset q in pts.skip(1)) {
      path.lineTo(q.dx, q.dy);
    }
    c.drawPath(path, wp);
    // elektron bergerak berlawanan arah arus (pts disusun searah arus konvensional)
    double total = 0;
    for (int i = 1; i < pts.length; i++) {
      total += (pts[i] - pts[i - 1]).distance;
    }
    const double gap = 20;
    final double shift = (t * math.min(220.0, current * 60)) % gap;
    for (double d = gap - shift; d < total; d += gap) {
      double rem = d;
      for (int i = 1; i < pts.length; i++) {
        final double seg = (pts[i] - pts[i - 1]).distance;
        if (rem <= seg) {
          final Offset q = Offset.lerp(pts[i], pts[i - 1], rem / seg)!;
          c.drawCircle(q, 3, Paint()..color = const Color(0xFF60A5FA));
          break;
        }
        rem -= seg;
      }
    }
  }

  void _lamp(Canvas c, Offset o, double power, String label, String meter) {
    final double glow = (power / 8).clamp(0.0, 1.0);
    if (glow > 0.01) c.drawCircle(o, 60 * glow + 14, Paint()..shader = ui.Gradient.radial(o, 60 * glow + 14, [const Color(0xFFFDE68A).withOpacity(0.75 * glow), const Color(0x00FDE68A)]));
    c.drawCircle(o, 17, Paint()..color = Color.lerp(const Color(0xFF334155), const Color(0xFFFEF3C7), glow)!);
    c.drawCircle(
      o,
      17,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white70,
    );
    final Path fil = Path()
      ..moveTo(o.dx - 8, o.dy + 4)
      ..lineTo(o.dx - 4, o.dy - 4)
      ..lineTo(o.dx, o.dy + 4)
      ..lineTo(o.dx + 4, o.dy - 4)
      ..lineTo(o.dx + 8, o.dy + 4);
    c.drawPath(
      fil,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Color.lerp(const Color(0xFF78716C), const Color(0xFFF59E0B), glow)!,
    );
    PD.text(c, label, o + const Offset(0, -30), size: 11, bold: true, center: true);
    PD.pill(c, meter, o + const Offset(0, 32), color: PD.cyan, size: 10);
  }

  @override
  void paint(Canvas c, Size s) {
    PD.lab(c, s, bench: 0.97);
    final double l = s.width * 0.12, r = s.width * 0.9, tp = s.height * 0.2, bt = s.height * 0.8;
    final double my = (tp + bt) / 2;
    final List<double> ii = currents;
    final List<double> rs = [r1, r2, r3];
    final double it = iTot;
    String meter(int k) => '${fmt(ii[k], 2)} A · ${fmt(ii[k] * rs[k], 1)} V';
    // baterai (kutub + di atas)
    final Offset bTop = Offset(l, my - 22), bBot = Offset(l, my + 22);
    final int mode = choice('mode');
    if (mode == 0) {
      _wire(c, [bTop, Offset(l, tp), Offset(r, tp), Offset(r, bt), Offset(l, bt), bBot], it);
      _lamp(c, Offset((l + r) / 2, tp), it * it * r1, 'L₁', meter(0));
      _lamp(c, Offset(r, my), it * it * r2, 'L₂', meter(1));
      _lamp(c, Offset((l + r) / 2, bt), it * it * r3, 'L₃', meter(2));
    } else if (mode == 1) {
      final List<double> xs = [s.width * 0.4, s.width * 0.62, s.width * 0.84];
      _wire(c, [bTop, Offset(l, tp), Offset(xs[0], tp)], it);
      _wire(c, [Offset(xs[0], tp), Offset(xs[1], tp)], ii[1] + ii[2]);
      _wire(c, [Offset(xs[1], tp), Offset(xs[2], tp)], ii[2]);
      for (int k = 0; k < 3; k++) {
        _wire(c, [Offset(xs[k], tp), Offset(xs[k], bt)], ii[k]);
      }
      _wire(c, [Offset(xs[2], bt), Offset(xs[1], bt)], ii[2]);
      _wire(c, [Offset(xs[1], bt), Offset(xs[0], bt)], ii[1] + ii[2]);
      _wire(c, [Offset(xs[0], bt), Offset(l, bt), bBot], it);
      for (int k = 0; k < 3; k++) {
        _lamp(c, Offset(xs[k], my), ii[k] * ii[k] * rs[k], 'L${k + 1}', meter(k));
      }
    } else {
      final double xa = s.width * 0.6, xb = s.width * 0.84;
      _wire(c, [bTop, Offset(l, tp), Offset(xa, tp)], it);
      _wire(c, [Offset(xa, tp), Offset(xb, tp)], ii[2]);
      _wire(c, [Offset(xa, tp), Offset(xa, bt)], ii[1]);
      _wire(c, [Offset(xb, tp), Offset(xb, bt)], ii[2]);
      _wire(c, [Offset(xb, bt), Offset(xa, bt)], ii[2]);
      _wire(c, [Offset(xa, bt), Offset(l, bt), bBot], it);
      _lamp(c, Offset((l + xa) / 2, tp), it * it * r1, 'L₁', meter(0));
      _lamp(c, Offset(xa, my), ii[1] * ii[1] * r2, 'L₂', meter(1));
      _lamp(c, Offset(xb, my), ii[2] * ii[2] * r3, 'L₃', meter(2));
    }
    // simbol baterai
    c.drawRect(Rect.fromCenter(center: Offset(l, my), width: 46, height: 44), Paint()..color = const Color(0xFF0F172A));
    c.drawLine(
      Offset(l - 20, my - 6),
      Offset(l + 20, my - 6),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 3,
    );
    c.drawLine(
      Offset(l - 11, my + 6),
      Offset(l + 11, my + 6),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 6,
    );
    PD.text(c, '+', Offset(l + 26, my - 14), size: 14, bold: true, color: PD.red);
    PD.text(c, '−', Offset(l + 26, my + 2), size: 14, bold: true, color: PD.blue);
    PD.pill(c, 'ε = ${fmt(v('E'), 1)} V · r = ${fmt(v('r'), 1)} Ω', Offset(l + 10, my + 52), color: Colors.white70, size: 10);
    PD.pill(c, 'Ⓐ I = ${fmt(it, 3)} A', Offset(l + 70, tp - 26), color: PD.amber, border: PD.amber);
    PD.pill(c, 'Ⓥ V jepit = ${fmt(vTerm, 2)} V', Offset(l + 90, bt + 28), color: PD.cyan, border: PD.cyan);
  }
}

// ============================================================================
// 16. INDUKSI ELEKTROMAGNETIK
// ============================================================================
class InduksiExp extends PhysExperiment {
  @override
  String get id => 'induksi';
  @override
  String get title => 'Induksi Elektromagnetik (Faraday)';
  @override
  String get category => 'Listrik & Magnet';
  @override
  String get subtitle => 'Magnet keluar-masuk kumparan, galvanometer, Lenz';
  @override
  IconData get icon => Icons.cable_rounded;

  static const double area = 0.0015, scale = 0.04, amp = 0.2, rCoil = 20;
  double x = -amp, vx = 0, emf = 0, flux = 0;
  double? _dragX;
  bool _dragging = false;
  double _ppm = 1, _cx = 0;
  final PhysSeries sE = PhysSeries('ε (V)', PD.amber);
  final PhysSeries sF = PhysSeries('Φ (×10⁻⁴ Wb)', PD.cyan);

  InduksiExp() {
    addParam(PhysParam('N', 'Jumlah lilitan N', min: 50, max: 1000, step: 10, value: 200, decimals: 0));
    addParam(PhysParam('B', 'Kuat magnet B', unit: 'T', min: 0.05, max: 1, step: 0.05, value: 0.4, decimals: 2));
    addParam(PhysParam('v', 'Kecepatan magnet', unit: 'm/s', min: 0.2, max: 3, step: 0.1, value: 1));
    addParam(PhysParam('mode', 'Gerak magnet', value: 0, choices: const ['Bolak-balik otomatis', 'Seret magnet sendiri']));
    reset();
  }

  @override
  String? get hint => choice('mode') == 1 ? 'Seret magnet masuk-keluar kumparan' : null;

  @override
  List<PhysSeries> get series => [sE, sF];
  @override
  String get graphY => 'ε (V) · Φ';

  double phi(double xx) {
    final double u = xx / scale;
    return v('B') * area / math.pow(1 + u * u, 1.5);
  }

  double dphi(double xx) {
    final double u = xx / scale;
    return -3 * v('B') * area * u / (scale * math.pow(1 + u * u, 2.5));
  }

  @override
  void reset() {
    resetClock();
    x = -amp;
    vx = 0;
    emf = 0;
    _dragX = null;
  }

  @override
  void step(double dt) {
    t += dt;
    if (choice('mode') == 0) {
      final double w = v('v') / amp;
      x = -amp * math.cos(w * t);
      vx = amp * w * math.sin(w * t);
    } else {
      if (_dragX != null) {
        final double nv = (_dragX! - x) / dt;
        vx = vx * 0.6 + nv * 0.4;
        x = _dragX!;
      } else {
        vx *= 0.8;
      }
    }
    flux = phi(x);
    emf = -v('N') * dphi(x) * vx;
    sampleEvery(dt, 0.02, () {
      sE.add(t, emf);
      sF.add(t, flux * 1e4);
    });
  }

  double get emfMax => v('N') * v('B') * area * 21.5 * math.max(v('v'), 1);

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Fluks Φ', fmtA(flux), 'Wb', PD.cyan),
    PhysReadout('Laju fluks dΦ/dt', fmtA(dphi(x) * vx), 'Wb/s'),
    PhysReadout('GGL induksi ε', fmt(emf, 3), 'V', PD.amber),
    PhysReadout('Arus induksi I', fmt(emf / rCoil * 1000, 1), 'mA'),
    PhysReadout('Magnet', vx.abs() < 0.02 ? 'diam → tidak ada GGL' : (x * vx < 0 ? 'mendekati/masuk kumparan' : 'menjauhi/keluar kumparan')),
  ];

  @override
  List<String> formulas() => [
    'ε = −N·dΦ/dt = −${fmt(v('N'), 0)} × ${fmtA(dphi(x) * vx)} = ${fmt(emf, 3)} V',
    'Φ = B·A·cos θ (maksimum saat magnet tepat di tengah kumparan: ${fmtA(v('B') * area)} Wb)',
    'I = ε/R = ${fmt(emf, 3)}/${fmt(rCoil, 0)} Ω = ${fmt(emf / rCoil * 1000, 1)} mA',
  ];

  @override
  String get theory =>
      'Hukum Faraday: GGL induksi muncul bila fluks magnet yang menembus kumparan BERUBAH, besarnya sebanding dengan jumlah lilitan dan laju perubahan fluks. '
      'Magnet yang diam di dalam kumparan tidak menghasilkan arus — yang penting adalah geraknya. '
      'Hukum Lenz: arah arus induksi selalu melawan perubahan penyebabnya — saat magnet didekatkan kumparan menolak, saat dijauhkan kumparan menarik (jarum galvanometer berbalik arah).';

  @override
  bool hitTest(Offset pos, Size size) {
    if (choice('mode') != 1) return false;
    final double mx = _cx + x * _ppm;
    _dragging = (pos.dx - mx).abs() < 80 && (pos.dy - size.height * 0.45).abs() < 40;
    if (_dragging) _dragX = x;
    return _dragging;
  }

  @override
  void drag(Offset pos, Size size) {
    if (!_dragging) return;
    _dragX = ((pos.dx - _cx) / _ppm).clamp(-0.35, 0.35);
  }

  @override
  void endDrag() {
    _dragging = false;
    _dragX = null;
  }

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    _cx = s.width * 0.5;
    _ppm = s.width * 0.55 / 0.8;
    final double cy = s.height * 0.45;
    final double coilW = 0.12 * _ppm, coilH = 110;
    // kumparan bagian belakang
    final int loops = (v('N') / 50).clamp(5, 18).round();
    final Paint copper = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFFB45309);
    for (int i = 0; i < loops; i++) {
      final double xx = _cx - coilW / 2 + coilW * i / (loops - 1);
      c.drawArc(Rect.fromCenter(center: Offset(xx, cy), width: 22, height: coilH), -math.pi / 2, math.pi, false, copper..color = const Color(0xFF7C2D12));
    }
    // garis medan
    final double mx = _cx + x * _ppm;
    final Paint fl = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = PD.cyan.withOpacity(0.35);
    for (int k = 1; k <= 4; k++) {
      c.drawOval(Rect.fromCenter(center: Offset(mx, cy), width: 150 + k * 50, height: 30 + k * 34), fl);
    }
    // magnet batang
    final Rect mag = Rect.fromCenter(center: Offset(mx, cy), width: 150, height: 34);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(mag.left, mag.top, mag.center.dx, mag.bottom), const Radius.circular(4)), Paint()..color = const Color(0xFF2563EB));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(mag.center.dx, mag.top, mag.right, mag.bottom), const Radius.circular(4)), Paint()..color = const Color(0xFFDC2626));
    PD.text(c, 'S', Offset(mag.left + 18, cy), size: 16, bold: true, center: true, color: Colors.white);
    PD.text(c, 'U', Offset(mag.right - 18, cy), size: 16, bold: true, center: true, color: Colors.white);
    // kumparan bagian depan + arah arus
    for (int i = 0; i < loops; i++) {
      final double xx = _cx - coilW / 2 + coilW * i / (loops - 1);
      c.drawArc(Rect.fromCenter(center: Offset(xx, cy), width: 22, height: coilH), math.pi / 2, math.pi, false, copper..color = const Color(0xFFF59E0B));
    }
    final double rel = (emf / emfMax).clamp(-1.0, 1.0);
    if (rel.abs() > 0.03) {
      PD.arrow(c, Offset(_cx, cy - coilH / 2 - 12), Offset(_cx + rel.sign * (20 + 40 * rel.abs()), cy - coilH / 2 - 12), PD.amber, width: 2.5, label: 'I induksi');
    }
    // kabel ke galvanometer
    final Offset g = Offset(_cx, by - 70);
    final Paint wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0xFFB45309);
    c.drawPath(
      Path()
        ..moveTo(_cx - coilW / 2, cy + coilH / 2)
        ..lineTo(_cx - coilW / 2, g.dy)
        ..lineTo(g.dx - 40, g.dy),
      wire,
    );
    c.drawPath(
      Path()
        ..moveTo(_cx + coilW / 2, cy + coilH / 2)
        ..lineTo(_cx + coilW / 2, g.dy)
        ..lineTo(g.dx + 40, g.dy),
      wire,
    );
    // galvanometer (nol di tengah)
    c.drawCircle(g, 42, Paint()..color = const Color(0xFFF8FAFC));
    c.drawCircle(
      g,
      42,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFF334155),
    );
    for (int i = -5; i <= 5; i++) {
      final double a = -math.pi / 2 + i * 0.13;
      c.drawLine(g + Offset(math.cos(a), math.sin(a)) * 30, g + Offset(math.cos(a), math.sin(a)) * 36, Paint()..color = Colors.black54);
    }
    final double na = -math.pi / 2 + rel * 0.65;
    c.drawLine(
      g,
      g + Offset(math.cos(na), math.sin(na)) * 34,
      Paint()
        ..color = PD.red
        ..strokeWidth = 2.5,
    );
    PD.text(c, 'G', g + const Offset(0, 16), size: 13, bold: true, color: const Color(0xFF334155), center: true);
    // lampu LED
    final Offset led = Offset(g.dx + 110, g.dy);
    final double on = rel.abs();
    if (on > 0.05) c.drawCircle(led, 34 * on + 8, Paint()..shader = ui.Gradient.radial(led, 34 * on + 8, [PD.green.withOpacity(0.7 * on), PD.green.withOpacity(0)]));
    c.drawCircle(led, 9, Paint()..color = Color.lerp(const Color(0xFF14532D), const Color(0xFF86EFAC), on)!);
    PD.pill(c, 'ε = ${fmt(emf, 2)} V', Offset(g.dx, g.dy + 58), color: PD.amber, border: PD.amber);
  }
}

// ============================================================================
// 17. EFEK FOTOLISTRIK
// ============================================================================
class FotolistrikExp extends PhysExperiment {
  @override
  String get id => 'fotolistrik';
  @override
  String get title => 'Efek Fotolistrik';
  @override
  String get category => 'Fisika Modern';
  @override
  String get subtitle => 'Foton, fungsi kerja, potensial henti';
  @override
  IconData get icon => Icons.lightbulb_rounded;

  static const List<String> metals = ['Sesium (2,14 eV)', 'Kalium (2,30 eV)', 'Natrium (2,28 eV)', 'Seng (4,33 eV)', 'Tembaga (4,70 eV)'];
  static const List<double> work = [2.14, 2.30, 2.28, 4.33, 4.70];
  final List<List<double>> electrons = <List<double>>[]; // [x 0..1, v, y]
  final List<List<double>> photons = <List<double>>[]; // [progress, y]
  double _eAcc = 0, _pAcc = 0;
  final math.Random _rnd = math.Random(3);
  final PhysSeries line = PhysSeries('Ek maks = h·f − W', PD.cyan);
  final PhysSeries now = PhysSeries('sekarang', PD.amber, dots: true);

  FotolistrikExp() {
    addParam(PhysParam('lam', 'Panjang gelombang λ', unit: 'nm', min: 200, max: 700, step: 5, value: 400, decimals: 0));
    addParam(PhysParam('I', 'Intensitas cahaya', unit: '%', min: 0, max: 100, step: 5, value: 60, decimals: 0, resets: false));
    addParam(PhysParam('metal', 'Logam katode', value: 0, choices: metals));
    addParam(PhysParam('V', 'Tegangan anode V', unit: 'V', min: -3, max: 5, step: 0.1, value: 0, resets: false));
    reset();
  }

  double get eph => 1240 / v('lam');
  double get w0 => work[choice('metal')];
  double get ekMax => eph - w0;
  double get freq => 3e8 / (v('lam') * 1e-9);
  double get current {
    if (ekMax <= 0) return 0;
    final double imax = v('I') / 100 * 10;
    if (v('V') >= 0) return imax;
    return imax * (1 - (-v('V')) / ekMax).clamp(0.0, 1.0);
  }

  @override
  List<PhysSeries> get series => [line, now];
  @override
  String get graphX => 'f (×10¹⁴ Hz)';
  @override
  String get graphY => 'Ek maks (eV)';

  @override
  void reset() {
    resetClock();
    electrons.clear();
    photons.clear();
    line.clear();
    now.clear();
    final double f0 = w0 / 4.136e-15 / 1e14;
    line.add(f0, 0);
    line.add(15, 4.136e-15 * 15e14 - w0);
    now.add(freq / 1e14, math.max(0.0, ekMax));
  }

  @override
  void step(double dt) {
    t += dt;
    final double inten = v('I') / 100;
    _pAcc += dt * inten * 30;
    while (_pAcc >= 1) {
      _pAcc -= 1;
      photons.add([0, _rnd.nextDouble()]);
    }
    for (final List<double> ph in photons) {
      ph[0] += dt * 1.6;
    }
    photons.removeWhere((ph) => ph[0] >= 1);
    if (ekMax > 0) {
      _eAcc += dt * inten * 18;
      while (_eAcc >= 1) {
        _eAcc -= 1;
        final double ke = _rnd.nextDouble() * ekMax;
        electrons.add([0.0, 0.35 * math.sqrt(ke) + 0.02, 0.15 + 0.7 * _rnd.nextDouble()]);
      }
    }
    final double acc = v('V') * 0.12;
    for (final List<double> e in electrons) {
      e[1] += acc * dt;
      e[0] += e[1] * dt;
    }
    electrons.removeWhere((e) => e[0] >= 1 || e[0] < 0);
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Energi foton E = h·f', fmt(eph, 2), 'eV', PD.violet),
    PhysReadout('Fungsi kerja W₀', fmt(w0, 2), 'eV'),
    PhysReadout('Ek maks elektron', ekMax > 0 ? fmt(ekMax, 2) : '0 (tidak terlepas)', ekMax > 0 ? 'eV' : '', PD.cyan),
    PhysReadout('Potensial henti V₀', ekMax > 0 ? fmt(ekMax, 2) : '—', 'V'),
    PhysReadout('Frekuensi cahaya', fmt(freq / 1e14, 2), '×10¹⁴ Hz'),
    PhysReadout('Frekuensi ambang', fmt(w0 / 4.136e-15 / 1e14, 2), '×10¹⁴ Hz'),
    PhysReadout('λ ambang', fmt(1240 / w0, 0), 'nm'),
    PhysReadout('Arus fotolistrik', fmt(current, 2), 'µA', PD.amber),
  ];

  @override
  List<String> formulas() => [
    'E = h·f = h·c/λ = 1240/${fmt(v('lam'), 0)} nm = ${fmt(eph, 2)} eV',
    'Ek maks = E − W₀ = ${fmt(eph, 2)} − ${fmt(w0, 2)} = ${fmt(ekMax, 2)} eV',
    'e·V₀ = Ek maks → V₀ = ${ekMax > 0 ? fmt(ekMax, 2) : '—'} V',
    'f₀ = W₀/h = ${fmt(w0 / 4.136e-15 / 1e14, 2)} ×10¹⁴ Hz',
  ];

  @override
  String get theory =>
      'Cahaya terdiri atas paket energi (foton) bernilai E = h·f. Satu foton hanya dapat melepaskan satu elektron, dan itu terjadi hanya bila E lebih besar dari fungsi kerja logam. '
      'Karena itu cahaya merah seterang apa pun tidak melepaskan elektron dari seng, sedangkan sinar UV yang redup bisa. '
      'Intensitas menentukan JUMLAH elektron (besar arus), sedangkan frekuensi menentukan ENERGI KINETIK elektron. Tegangan negatif yang cukup besar (potensial henti) menghentikan elektron tercepat sehingga arus menjadi nol.';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    final Color light = PD.wavelengthColor(v('lam'));
    final Rect tube = Rect.fromLTWH(s.width * 0.3, s.height * 0.18, s.width * 0.48, s.height * 0.42);
    // lampu
    final Offset lampO = Offset(s.width * 0.1, s.height * 0.12);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: lampO, width: 70, height: 44), const Radius.circular(8)), Paint()..color = const Color(0xFF334155));
    final double inten = v('I') / 100;
    final Offset cathTop = Offset(tube.left + 30, tube.top + 20), cathBot = Offset(tube.left + 30, tube.bottom - 20);
    final Path beam = Path()
      ..moveTo(lampO.dx + 30, lampO.dy - 10)
      ..lineTo(cathTop.dx, cathTop.dy)
      ..lineTo(cathBot.dx, cathBot.dy)
      ..lineTo(lampO.dx + 30, lampO.dy + 14)
      ..close();
    c.drawPath(beam, Paint()..color = light.withOpacity(0.08 + 0.3 * inten));
    PD.text(c, v('lam') < 380 ? 'UV (tak terlihat)' : '${fmt(v('lam'), 0)} nm', lampO + const Offset(0, 36), size: 10.5, color: light, center: true, bold: true);
    // foton
    for (final List<double> ph in photons) {
      final Offset a = Offset(lampO.dx + 30, lampO.dy), b = Offset.lerp(cathTop, cathBot, ph[1])!;
      final Offset q = Offset.lerp(a, b, ph[0])!;
      c.drawCircle(q, 3.2, Paint()..color = light);
      c.drawCircle(q, 7, Paint()..color = light.withOpacity(0.25));
    }
    // tabung hampa
    c.drawRRect(RRect.fromRectAndRadius(tube, const Radius.circular(60)), Paint()..color = Colors.white.withOpacity(0.05));
    c.drawRRect(
      RRect.fromRectAndRadius(tube, const Radius.circular(60)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white54,
    );
    final Rect cath = Rect.fromLTRB(cathTop.dx - 6, cathTop.dy, cathTop.dx + 4, cathBot.dy);
    final Rect anode = Rect.fromLTRB(tube.right - 40, cathTop.dy, tube.right - 30, cathBot.dy);
    PD.block(c, cath, const Color(0xFFA8A29E), radius: 2);
    PD.block(c, anode, const Color(0xFF94A3B8), radius: 2);
    PD.text(c, 'katode\n${metals[choice('metal')].split(' ').first}', Offset(cath.center.dx, cath.bottom + 20), size: 10, color: PD.dim, center: true);
    PD.text(c, 'anode', Offset(anode.center.dx, anode.bottom + 14), size: 10, color: PD.dim, center: true);
    // elektron
    for (final List<double> e in electrons) {
      final Offset q = Offset(cath.right + (anode.left - cath.right) * e[0], cath.top + (cath.height) * e[2]);
      c.drawCircle(q, 4, Paint()..color = const Color(0xFF60A5FA));
      c.drawCircle(q, 8, Paint()..color = const Color(0x3360A5FA));
    }
    if (ekMax <= 0) PD.pill(c, 'Foton kurang berenergi: tidak ada elektron terlepas', Offset(tube.center.dx, tube.top - 14), color: PD.red, border: PD.red);
    // rangkaian luar
    final double wy = by - 40;
    final Paint wp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0xFFB45309);
    c.drawPath(
      Path()
        ..moveTo(cath.center.dx, cath.bottom)
        ..lineTo(cath.center.dx, wy)
        ..lineTo(anode.center.dx, wy)
        ..lineTo(anode.center.dx, anode.bottom),
      wp,
    );
    PD.dial(c, Offset((cath.center.dx + anode.center.dx) / 2 - 70, wy), 30, current, 0, 10, label: 'µA', color: PD.amber);
    c.drawRect(Rect.fromCenter(center: Offset((cath.center.dx + anode.center.dx) / 2 + 60, wy), width: 70, height: 30), Paint()..color = const Color(0xFF1D4ED8));
    PD.text(c, '${v('V') >= 0 ? '+' : ''}${fmt(v('V'), 1)} V', Offset((cath.center.dx + anode.center.dx) / 2 + 60, wy), size: 12, bold: true, center: true);
  }
}
