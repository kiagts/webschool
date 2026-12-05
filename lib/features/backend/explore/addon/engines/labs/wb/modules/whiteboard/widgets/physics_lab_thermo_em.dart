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

  static const List<String> _phase = ['', 'Es (padat) dipanaskan', 'Es melebur (suhu tetap 0 °C)', 'Air (cair) dipanaskan', 'Air mendidih (suhu tetap 100 °C)', 'Uap dipanaskan'];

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
    final double k = PD.k(s);
    final double by = PD.lab(c, s);
    final st = state;
    final double cx = s.width * 0.42;
    // kompor listrik
    final double heat = (v('P') / 3000).clamp(0.15, 1.0);
    final double pw = 190 * k, ph = 24 * k + 4;
    final Rect plate = Rect.fromCenter(center: Offset(cx, by - ph / 2), width: pw, height: ph);
    PD.block(c, plate, const Color(0xFF3A414D), radius: 6);
    final Rect coil = Rect.fromCenter(center: Offset(cx, plate.top - 3), width: pw * 0.82, height: 6);
    final Color hot = Color.alphaBlend(const Color(0xFFFF8A3D).withOpacity(heat), const Color(0xFF5A1F1F));
    c.drawRRect(RRect.fromRectAndRadius(coil.inflate(6), const Radius.circular(8)), Paint()
      ..color = hot.withOpacity(0.35 * heat)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawRRect(RRect.fromRectAndRadius(coil, const Radius.circular(3)), Paint()..color = hot);
    c.drawCircle(Offset(plate.right - 16, plate.center.dy), 4, Paint()..color = Color.alphaBlend(const Color(0xFFEF4444).withOpacity(heat), const Color(0xFF3F1D1D)));
    // gelas kimia
    final double bh = math.min(by - PD.safeTop - ph - 34, 240 * k), bw = bh * 0.78;
    final Rect beaker = Rect.fromLTWH(cx - bw / 2, plate.top - 6 - bh, bw, bh);
    c.drawRect(beaker, Paint()..color = Colors.white.withOpacity(0.04));
    final double liquidFrac = 0.15 + 0.5 * (st.water + st.ice * 0.9);
    final double surf = beaker.bottom - bh * liquidFrac * (1 - st.steam * 0.9);
    if (st.water > 0.01) {
      final Rect liq = Rect.fromLTRB(beaker.left + 3, surf, beaker.right - 3, beaker.bottom - 3);
      final Color wc = Color.alphaBlend(const Color(0xFFF59E0B).withOpacity((st.temp / 100).clamp(0.0, 1.0) * 0.12), const Color(0xFF4F8FD8));
      c.drawRect(liq, Paint()..shader = ui.Gradient.linear(liq.topCenter, liq.bottomCenter, [wc.withOpacity(0.45), wc.withOpacity(0.7)]));
      c.drawLine(Offset(liq.left, surf), Offset(liq.right, surf), Paint()
        ..color = Colors.white.withOpacity(0.5)
        ..strokeWidth = 1.2);
    }
    // es batu bening
    final int cubes = (st.ice * 9).ceil();
    for (int i = 0; i < cubes; i++) {
      final double sz = (24 + 6 * math.sin(i * 1.7)) * k + 4;
      final double shrink = i == cubes - 1 ? ((st.ice * 9) - (cubes - 1)).clamp(0.3, 1.0) : 1.0;
      final double cxx = beaker.left + 16 + (i % 3) * (bw - 32) / 2.4 + 8 * math.sin(i * 2.3);
      final double cyy = beaker.bottom - 18 * k - 4 - (i ~/ 3) * 28 * k;
      final Rect r = Rect.fromCenter(center: Offset(cxx, cyy), width: sz * shrink, height: sz * shrink);
      final RRect rr = RRect.fromRectAndRadius(r, Radius.circular(4 + 4 * (1 - shrink)));
      c.drawRRect(rr, Paint()..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, const [Color(0xEEF0F9FF), Color(0xAAB9DDF5)]));
      c.drawRRect(rr, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withOpacity(0.8));
      c.drawLine(r.topLeft + Offset(r.width * 0.25, r.height * 0.2), r.topLeft + Offset(r.width * 0.55, r.height * 0.2), Paint()
        ..color = Colors.white
        ..strokeWidth = 1.4);
    }
    // gelembung mendidih
    if (st.stage == 4 || (st.stage == 3 && st.temp > 85)) {
      final double inten = st.stage == 4 ? 1 : (st.temp - 85) / 15;
      for (int i = 0; i < 40; i++) {
        if ((i % 10) / 10 > inten) continue;
        final double phs = (t * (0.6 + (i % 5) * 0.15) + i * 0.37) % 1.0;
        final double x = beaker.left + 12 + ((i * 37) % 100) / 100 * (bw - 24);
        final double y = ui.lerpDouble(beaker.bottom - 6, surf + 4, phs)!;
        c.drawCircle(Offset(x, y), (1.6 + (i % 3) * 1.2) * (0.6 + phs * 0.6), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withOpacity(0.75));
      }
    }
    // uap
    final double steamI = st.stage >= 4 ? (0.25 + 0.6 * st.steam) : (st.stage == 3 ? (st.temp / 100) * 0.15 : 0);
    if (steamI > 0.01) {
      for (int i = 0; i < 14; i++) {
        final double phs = (t * 0.25 + i / 14) % 1.0;
        final Offset o = Offset(cx + math.sin(i * 1.9 + t) * bw * 0.3, beaker.top - phs * 100 * k);
        final double r = (16 + phs * 26) * k;
        c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o, r, [Colors.white.withOpacity(steamI * (1 - phs) * 0.55), Colors.white.withOpacity(0)]));
      }
    }
    // kaca: dinding, bibir, skala, kilap
    final Paint glass = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withOpacity(0.55);
    c.drawPath(
        Path()
          ..moveTo(beaker.left - 4, beaker.top)
          ..lineTo(beaker.left, beaker.top + 4)
          ..lineTo(beaker.left, beaker.bottom - 6)
          ..quadraticBezierTo(beaker.left, beaker.bottom, beaker.left + 6, beaker.bottom)
          ..lineTo(beaker.right - 6, beaker.bottom)
          ..quadraticBezierTo(beaker.right, beaker.bottom, beaker.right, beaker.bottom - 6)
          ..lineTo(beaker.right, beaker.top),
        glass);
    for (int i = 1; i <= 4; i++) {
      final double yy = beaker.bottom - bh * i / 5;
      c.drawLine(Offset(beaker.right - 14, yy), Offset(beaker.right - 4, yy), Paint()
        ..color = Colors.white.withOpacity(0.4)
        ..strokeWidth = 1);
    }
    c.drawRect(Rect.fromLTWH(beaker.left + 5, beaker.top + 10, 3, bh * 0.7), Paint()..color = Colors.white.withOpacity(0.12));
    // termometer di samping
    final double tx = math.min(beaker.right + 46 * k, s.width - 40);
    final Rect tube = Rect.fromLTWH(tx - 5, beaker.top - 10, 10, bh - 6);
    c.drawRRect(RRect.fromRectAndRadius(tube, const Radius.circular(5)), Paint()..color = Colors.white.withOpacity(0.85));
    final Offset bulb = Offset(tx, tube.bottom + 7);
    c.drawCircle(bulb, 10, Paint()..shader = ui.Gradient.radial(bulb - const Offset(3, 3), 12, const [Color(0xFFFCA5A5), Color(0xFFDC2626)]));
    final double frac = ((st.temp + 40) / 170).clamp(0.0, 1.0);
    c.drawRect(Rect.fromLTRB(tx - 2, tube.bottom - (tube.height - 8) * frac, tx + 2, tube.bottom + 3), Paint()..color = const Color(0xFFDC2626));
    for (int tc = -40; tc <= 130; tc += 20) {
      final double yy = tube.bottom - (tube.height - 8) * ((tc + 40) / 170);
      c.drawLine(Offset(tx + 6, yy), Offset(tx + 11, yy), Paint()..color = Colors.white60);
      PD.text(c, '$tc', Offset(tx + 14, yy - 6), size: 8.5, color: tc == 0 || tc == 100 ? PD.amber : PD.dim);
    }
    PD.pillLeft(c, '${fmt(st.temp, 1)} °C · ${_phase[st.stage]}', const Offset(12, 12), color: PD.amber, maxWidth: s.width * 0.55);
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
    final double k = PD.k(s);
    final double by = PD.lab(c, s);
    // manometer & termometer di kiri atas
    final double dr = 24 * k + 6;
    PD.dial(c, Offset(12 + dr, 12 + dr), dr, pressure, 0, 12000, label: 'kPa', color: PD.amber);
    PD.dial(c, Offset(12 + 3 * dr + 14, 12 + dr), dr, v('T'), 0, 1000, label: 'K', color: PD.red);
    final double top = 12 + 2 * dr + 30;
    final double h = math.max(60.0, math.min(by - 40 * k - 16 - top, 220.0));
    final double fullW = math.min(s.width * 0.62, 520.0);
    final double x0 = s.width * 0.08;
    final double w = fullW * v('V') / 10;
    // pemanas / pendingin di bawah silinder
    final double hot = ((v('T') - 100) / 900).clamp(0.0, 1.0);
    final Color hc = Color.alphaBlend(const Color(0xFFF97316).withOpacity(hot), const Color(0xFF2F6FD6));
    final Rect heater = Rect.fromLTWH(x0, top + h + 8, fullW, 12 * k + 4);
    c.drawRRect(RRect.fromRectAndRadius(heater.inflate(4), const Radius.circular(10)), Paint()
      ..color = hc.withOpacity(0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawRRect(RRect.fromRectAndRadius(heater, const Radius.circular(6)), Paint()..color = hc);
    // silinder logam berdinding kaca
    final Rect cyl = Rect.fromLTWH(x0, top, fullW + 24, h);
    c.drawRRect(RRect.fromRectAndRadius(cyl, const Radius.circular(10)), Paint()..color = Colors.white.withOpacity(0.04));
    final Rect gas = Rect.fromLTWH(x0 + 3, top + 3, w - 3, h - 6);
    c.drawRect(gas, Paint()..shader = ui.Gradient.linear(gas.topCenter, gas.bottomCenter, [Color.alphaBlend(const Color(0x30F97316).withOpacity(hot), const Color(0x223B82F6)), Color.alphaBlend(const Color(0x44F97316).withOpacity(hot), const Color(0x333B82F6))]));
    // partikel
    final double sp0 = _speedScale;
    final double pr = 3.2 * k + 1.2;
    for (int i = 0; i < pos.length; i++) {
      final Offset q = Offset(gas.left + pos[i].dx / (v('V') / 10) * gas.width, gas.top + pos[i].dy * gas.height);
      final double spd = (vel[i].distance / (sp0 * 1.4)).clamp(0.0, 1.0);
      final Color pc = Color.alphaBlend(const Color(0xFFF87171).withOpacity(spd), const Color(0xFF60A5FA));
      c.drawCircle(q, pr, Paint()..shader = ui.Gradient.radial(q - Offset(pr * 0.35, pr * 0.35), pr * 1.3, [Color.alphaBlend(Colors.white.withOpacity(0.5), pc), pc]));
    }
    c.drawRRect(RRect.fromRectAndRadius(cyl, const Radius.circular(10)), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..shader = ui.Gradient.linear(cyl.topCenter, cyl.bottomCenter, const [Color(0xFFCBD5E1), Color(0xFF64748B)]));
    c.drawLine(Offset(cyl.left + 10, cyl.top + 5), Offset(cyl.right - 10, cyl.top + 5), Paint()
      ..color = Colors.white.withOpacity(0.18)
      ..strokeWidth = 2);
    // piston + batang + pegangan
    final Rect piston = Rect.fromLTWH(gas.right, top + 2, 14 * k + 4, h - 4);
    PD.block(c, piston, Color.alphaBlend(Colors.white.withOpacity(hitFlash.clamp(0.0, 1.0) * 0.3), const Color(0xFF7C8898)), radius: 3);
    final double rodEnd = s.width - 26;
    c.drawRect(Rect.fromLTWH(piston.right, top + h / 2 - 4, rodEnd - piston.right, 8), Paint()..shader = ui.Gradient.linear(Offset(0, top + h / 2 - 4), Offset(0, top + h / 2 + 4), const [Color(0xFFE2E8F0), Color(0xFF7C8898)]));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(rodEnd, top + h / 2), width: 10, height: 34 * k + 6), const Radius.circular(4)), Paint()..color = const Color(0xFF334155));
    PD.pillLeft(c, ['Proses bebas', 'Isotermal: T dikunci', 'Isobarik: P dikunci', 'Isokhorik: V dikunci'][choice('proc')], Offset(12, math.min(heater.bottom + 8, s.height - 30)), color: PD.cyan);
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
      'Hukum Ohm: V = I·R. Pada rangkaian seri arus sama di setiap lampu dan tegangan terbagi; bila satu lampu putus semua padam. '
      'Pada rangkaian paralel tegangan setiap cabang sama dan arus terbagi (cabang berhambatan kecil mendapat arus besar); hambatan total lebih kecil dari hambatan terkecil. '
      'Kecerahan lampu sebanding dengan dayanya, P = I²R. Titik biru menggambarkan elektron yang bergerak dari kutub negatif ke kutub positif (berlawanan dengan arah arus konvensional).';

  // ------------------------------------------------------------ gambar
  void _wire(Canvas c, List<Offset> pts, double current) {
    final Path path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final Offset q in pts.skip(1)) {
      path.lineTo(q.dx, q.dy);
    }
    Paint st(double w, Color col) => Paint()
      ..color = col
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    c.drawPath(path, st(5.5, const Color(0xFF3B2410)));
    c.drawPath(path, st(3.6, const Color(0xFFC2782F)));
    c.drawPath(path.shift(const Offset(-0.6, -0.8)), st(1.1, const Color(0xFFF2B77A).withOpacity(0.7)));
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
          c.drawCircle(q, 2.6, Paint()..color = const Color(0xFF7DB8FF));
          break;
        }
        rem -= seg;
      }
    }
  }

  void _lamp(Canvas c, Offset o, double power, String label, String meter, double k) {
    final double glow = (power / 8).clamp(0.0, 1.0);
    final double r = 13 * k + 4;
    if (glow > 0.01) c.drawCircle(o, 58 * k * glow + r, Paint()..shader = ui.Gradient.radial(o, 58 * k * glow + r, [const Color(0xFFFDE68A).withOpacity(0.7 * glow), const Color(0x00FDE68A)]));
    // fiting logam
    c.drawCircle(o, r + 2.5, Paint()..shader = ui.Gradient.linear(o - Offset(0, r), o + Offset(0, r), const [Color(0xFFD1D5DB), Color(0xFF6B7280)]));
    // bola kaca
    final Color gl = Color.alphaBlend(const Color(0xFFFFF4CC).withOpacity(glow), const Color(0xFF2B3442));
    c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o - Offset(r * 0.3, r * 0.35), r * 1.3, [Color.alphaBlend(Colors.white.withOpacity(0.35), gl), gl]));
    // filamen spiral
    final Path fil = Path()..moveTo(o.dx - r * 0.5, o.dy + r * 0.2);
    for (int i = 0; i <= 12; i++) {
      final double f = i / 12;
      fil.lineTo(o.dx - r * 0.5 + r * f, o.dy + r * 0.2 - r * 0.25 * math.sin(f * math.pi * 6).abs());
    }
    c.drawPath(fil, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = Color.alphaBlend(const Color(0xFFFFB020).withOpacity(glow), const Color(0xFF8A8178)));
    c.drawCircle(o - Offset(r * 0.35, r * 0.4), r * 0.18, Paint()..color = Colors.white.withOpacity(0.5));
    PD.text(c, label, o + Offset(0, -r - 12), size: 10.5, center: true);
    PD.pill(c, meter, o + Offset(0, r + 20), color: PD.cyan, size: 9.5);
  }

  @override
  void paint(Canvas c, Size s) {
    final double k = PD.k(s);
    PD.lab(c, s, bench: 1.0);
    final double l = s.width * 0.11, r = s.width * 0.9, tp = math.max(PD.safeTop + 14, s.height * 0.2), bt = s.height * 0.8;
    final double my = (tp + bt) / 2;
    final List<double> ii = currents;
    final List<double> rs = [r1, r2, r3];
    final double it = iTot;
    String meter(int j) => '${fmt(ii[j], 2)} A\n${fmt(ii[j] * rs[j], 1)} V';
    // baterai: kutub + di atas
    final double bh = 52 * k + 8, bwid = 24 * k + 6;
    final Offset bTop = Offset(l, my - bh / 2 - 4), bBot = Offset(l, my + bh / 2);
    final int mode = choice('mode');
    if (mode == 0) {
      _wire(c, [bTop, Offset(l, tp), Offset(r, tp), Offset(r, bt), Offset(l, bt), bBot], it);
      _lamp(c, Offset((l + r) / 2, tp), it * it * r1, 'L₁', meter(0), k);
      _lamp(c, Offset(r, my), it * it * r2, 'L₂', meter(1), k);
      _lamp(c, Offset((l + r) / 2, bt), it * it * r3, 'L₃', meter(2), k);
    } else if (mode == 1) {
      final List<double> xs = [s.width * 0.42, s.width * 0.64, s.width * 0.86];
      _wire(c, [bTop, Offset(l, tp), Offset(xs[0], tp)], it);
      _wire(c, [Offset(xs[0], tp), Offset(xs[1], tp)], ii[1] + ii[2]);
      _wire(c, [Offset(xs[1], tp), Offset(xs[2], tp)], ii[2]);
      for (int j = 0; j < 3; j++) {
        _wire(c, [Offset(xs[j], tp), Offset(xs[j], bt)], ii[j]);
      }
      _wire(c, [Offset(xs[2], bt), Offset(xs[1], bt)], ii[2]);
      _wire(c, [Offset(xs[1], bt), Offset(xs[0], bt)], ii[1] + ii[2]);
      _wire(c, [Offset(xs[0], bt), Offset(l, bt), bBot], it);
      for (int j = 0; j < 3; j++) {
        _lamp(c, Offset(xs[j], my), ii[j] * ii[j] * rs[j], 'L${j + 1}', meter(j), k);
      }
    } else {
      final double xa = s.width * 0.6, xb = s.width * 0.84;
      _wire(c, [bTop, Offset(l, tp), Offset(xa, tp)], it);
      _wire(c, [Offset(xa, tp), Offset(xb, tp)], ii[2]);
      _wire(c, [Offset(xa, tp), Offset(xa, bt)], ii[1]);
      _wire(c, [Offset(xb, tp), Offset(xb, bt)], ii[2]);
      _wire(c, [Offset(xb, bt), Offset(xa, bt)], ii[2]);
      _wire(c, [Offset(xa, bt), Offset(l, bt), bBot], it);
      _lamp(c, Offset((l + xa) / 2, tp), it * it * r1, 'L₁', meter(0), k);
      _lamp(c, Offset(xa, my), ii[1] * ii[1] * r2, 'L₂', meter(1), k);
      _lamp(c, Offset(xb, my), ii[2] * ii[2] * r3, 'L₃', meter(2), k);
    }
    // baterai tabung
    final Rect cell = Rect.fromCenter(center: Offset(l, my), width: bwid, height: bh);
    c.drawRRect(RRect.fromRectAndRadius(cell.shift(const Offset(2, 3)), const Radius.circular(5)), Paint()
      ..color = Colors.black.withOpacity(0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    c.drawRRect(RRect.fromRectAndRadius(cell, const Radius.circular(5)), Paint()..shader = ui.Gradient.linear(cell.centerLeft, cell.centerRight, const [Color(0xFF2B2F36), Color(0xFF5B6270), Color(0xFF1C1F24)], const [0, 0.35, 1]));
    final Rect band = Rect.fromLTWH(cell.left, cell.top, cell.width, cell.height * 0.32);
    c.drawRRect(RRect.fromRectAndCorners(band, topLeft: const Radius.circular(5), topRight: const Radius.circular(5)), Paint()..shader = ui.Gradient.linear(band.centerLeft, band.centerRight, const [Color(0xFFB7791F), Color(0xFFF2C46D), Color(0xFF8A5A12)], const [0, 0.35, 1]));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(l, cell.top - 2.5), width: bwid * 0.4, height: 5), const Radius.circular(2)), Paint()..color = const Color(0xFFCBD5E1));
    PD.text(c, '+', Offset(l + bwid / 2 + 8, cell.top + 4), size: 13, color: const Color(0xFFF87171), center: true);
    PD.text(c, '−', Offset(l + bwid / 2 + 8, cell.bottom - 6), size: 13, color: const Color(0xFF60A5FA), center: true);
    PD.text(c, '${fmt(v('E'), 1)} V', Offset(l, cell.center.dy + 4), size: 9, color: Colors.white70, center: true);
    PD.pillLeft(c, 'A  I = ${fmt(it, 3)} A', const Offset(12, 12), color: PD.amber);
    PD.pill(c, 'V jepit = ${fmt(vTerm, 2)} V · r = ${fmt(v('r'), 1)} Ω', Offset(math.max(l + 80, s.width * 0.3), math.min(bt + 26, s.height - 14)), color: PD.cyan, size: 10);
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
      'Hukum Faraday: GGL induksi muncul bila fluks magnet yang menembus kumparan berubah, besarnya sebanding dengan jumlah lilitan dan laju perubahan fluks. '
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
    final double k = PD.k(s);
    final double by = PD.lab(c, s);
    _cx = s.width * 0.5;
    _ppm = s.width * 0.55 / 0.8;
    final double cy = s.height * 0.45;
    final double gr = 30 * k + 6;
    final double coilH = math.max(40.0, math.min(108 * k, 2 * (by - 2 * gr - 18 - cy)));
    final double coilW = 0.12 * _ppm;
    final int loops = (v('N') / 50).clamp(5, 18).round();
    final double rel = (emf / emfMax).clamp(-1.0, 1.0);
    // lilitan belakang (gelap)
    final Paint copper = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < loops; i++) {
      final double xx = _cx - coilW / 2 + coilW * i / (loops - 1);
      c.drawArc(Rect.fromCenter(center: Offset(xx, cy), width: 20 * k + 4, height: coilH), -math.pi / 2, math.pi, false, copper..color = const Color(0xFF6B3410));
    }
    // garis medan magnet
    final double mx = _cx + x * _ppm;
    final double mw = 130 * k + 10, mh = 28 * k + 6;
    final Paint fl = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = PD.cyan.withOpacity(0.28);
    for (int j = 1; j <= 4; j++) {
      c.drawOval(Rect.fromCenter(center: Offset(mx, cy), width: mw + j * 44 * k, height: mh + j * 30 * k), fl);
    }
    // magnet batang (S biru, U merah)
    final Rect mag = Rect.fromCenter(center: Offset(mx, cy), width: mw, height: mh);
    c.drawRRect(RRect.fromRectAndRadius(mag.shift(const Offset(2, 4)), const Radius.circular(5)), Paint()
      ..color = Colors.black.withOpacity(0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    final Rect sHalf = Rect.fromLTRB(mag.left, mag.top, mag.center.dx, mag.bottom);
    final Rect nHalf = Rect.fromLTRB(mag.center.dx, mag.top, mag.right, mag.bottom);
    c.drawRRect(RRect.fromRectAndCorners(sHalf, topLeft: const Radius.circular(5), bottomLeft: const Radius.circular(5)), Paint()..shader = ui.Gradient.linear(sHalf.topCenter, sHalf.bottomCenter, const [Color(0xFF7FA6F0), Color(0xFF2F5FC4), Color(0xFF1E3F86)], const [0, 0.5, 1]));
    c.drawRRect(RRect.fromRectAndCorners(nHalf, topRight: const Radius.circular(5), bottomRight: const Radius.circular(5)), Paint()..shader = ui.Gradient.linear(nHalf.topCenter, nHalf.bottomCenter, const [Color(0xFFF28C8C), Color(0xFFD03A3A), Color(0xFF8E2424)], const [0, 0.5, 1]));
    PD.text(c, 'S', Offset(mag.left + 14 * k + 4, cy), size: 13, center: true, color: Colors.white);
    PD.text(c, 'U', Offset(mag.right - 14 * k - 4, cy), size: 13, center: true, color: Colors.white);
    // lilitan depan (tembaga terang, berpendar saat ada arus)
    final Color front = Color.alphaBlend(const Color(0xFFFFD27A).withOpacity(rel.abs() * 0.6), const Color(0xFFD08A3A));
    for (int i = 0; i < loops; i++) {
      final double xx = _cx - coilW / 2 + coilW * i / (loops - 1);
      c.drawArc(Rect.fromCenter(center: Offset(xx, cy), width: 20 * k + 4, height: coilH), math.pi / 2, math.pi, false, copper..color = front);
    }
    if (rel.abs() > 0.03) {
      PD.arrow(c, Offset(_cx, cy - coilH / 2 - 12), Offset(_cx + rel.sign * (18 + 36 * rel.abs()) * k, cy - coilH / 2 - 12), PD.amber, width: 2.2, label: 'I');
    }
    // kabel ke galvanometer
    final Offset g = Offset(_cx, by - gr - 6);
    final Paint wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0xFFC2782F);
    c.drawPath(Path()
      ..moveTo(_cx - coilW / 2, cy + coilH / 2)
      ..lineTo(_cx - coilW / 2, g.dy)
      ..lineTo(g.dx - gr, g.dy), wire);
    c.drawPath(Path()
      ..moveTo(_cx + coilW / 2, cy + coilH / 2)
      ..lineTo(_cx + coilW / 2, g.dy)
      ..lineTo(g.dx + gr, g.dy), wire);
    // galvanometer (nol di tengah)
    final Rect gcase = Rect.fromCenter(center: g, width: gr * 2.3, height: gr * 2.1);
    PD.block(c, gcase, const Color(0xFF3A414D), radius: 10);
    final Rect face = Rect.fromCenter(center: g + Offset(0, -gr * 0.1), width: gr * 1.9, height: gr * 1.4);
    c.drawRRect(RRect.fromRectAndRadius(face, const Radius.circular(8)), Paint()..color = const Color(0xFFF4F1E8));
    final Offset pivot = Offset(g.dx, face.bottom - 4);
    for (int i = -5; i <= 5; i++) {
      final double a = -math.pi / 2 + i * 0.13;
      final Offset dir = Offset(math.cos(a), math.sin(a));
      c.drawLine(pivot + dir * gr * 0.9, pivot + dir * gr * (i == 0 ? 1.12 : 1.02), Paint()
        ..color = i == 0 ? const Color(0xFF111827) : Colors.black45
        ..strokeWidth = i == 0 ? 1.4 : 1);
    }
    final double na = -math.pi / 2 + rel * 0.65;
    c.drawLine(pivot, pivot + Offset(math.cos(na), math.sin(na)) * gr * 1.05, Paint()
      ..color = const Color(0xFFDC2626)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round);
    c.drawCircle(pivot, 3, Paint()..color = const Color(0xFF1F2937));
    PD.text(c, 'G', Offset(g.dx + gr * 0.7, face.bottom - 10), size: 9, color: const Color(0xFF334155), center: true);
    // LED
    final Offset led = Offset(math.min(g.dx + gr * 2.6, s.width - 24), g.dy);
    final double on = rel.abs();
    if (on > 0.05) c.drawCircle(led, 30 * on * k + 8, Paint()..shader = ui.Gradient.radial(led, 30 * on * k + 8, [PD.green.withOpacity(0.7 * on), PD.green.withOpacity(0)]));
    c.drawLine(led, Offset(led.dx, g.dy + gr * 0.8), Paint()
      ..color = const Color(0xFF9CA3AF)
      ..strokeWidth = 1.5);
    c.drawCircle(led, 7 * k + 2, Paint()..shader = ui.Gradient.radial(led - const Offset(2, 2), 10, [Color.alphaBlend(const Color(0xFFBBF7D0).withOpacity(on), const Color(0xFF2E5A3C)), Color.alphaBlend(const Color(0xFF22C55E).withOpacity(on), const Color(0xFF14361F))]));
    PD.pillLeft(c, 'ε = ${fmt(emf, 2)} V', const Offset(12, 12), color: PD.amber);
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
      'Intensitas menentukan jumlah elektron (besar arus), sedangkan frekuensi menentukan energi kinetik elektron. Tegangan negatif yang cukup besar (potensial henti) menghentikan elektron tercepat sehingga arus menjadi nol.';

  @override
  void paint(Canvas c, Size s) {
    final double k = PD.k(s);
    final double by = PD.lab(c, s);
    final Color light = PD.wavelengthColor(v('lam'));
    final double inten = v('I') / 100;
    final Rect tube = Rect.fromLTWH(s.width * 0.3, math.max(PD.safeTop, s.height * 0.16), s.width * 0.5, s.height * 0.4);
    // lampu dengan lensa
    final Offset lampO = Offset(16 + 34 * k, tube.top + 6);
    final Rect housing = Rect.fromCenter(center: lampO, width: 62 * k + 6, height: 38 * k + 6);
    PD.block(c, housing, const Color(0xFF3A414D), radius: 8);
    final Offset lens = Offset(housing.right, lampO.dy);
    c.drawOval(Rect.fromCenter(center: lens, width: 8, height: housing.height * 0.8), Paint()..color = Color.alphaBlend(light.withOpacity(0.3 + 0.6 * inten), const Color(0xFF1F2937)));
    final Offset cathTop = Offset(tube.left + 28, tube.top + 18), cathBot = Offset(tube.left + 28, tube.bottom - 18);
    final Path beam = Path()
      ..moveTo(lens.dx, lens.dy - housing.height * 0.3)
      ..lineTo(cathTop.dx, cathTop.dy)
      ..lineTo(cathBot.dx, cathBot.dy)
      ..lineTo(lens.dx, lens.dy + housing.height * 0.3)
      ..close();
    c.drawPath(beam, Paint()..shader = ui.Gradient.linear(lens, Offset(cathTop.dx, lens.dy), [light.withOpacity(0.1 + 0.35 * inten), light.withOpacity(0.04 + 0.15 * inten)]));
    PD.text(c, v('lam') < 380 ? 'UV (tak terlihat)' : '${fmt(v('lam'), 0)} nm', Offset(lampO.dx, housing.bottom + 10), size: 10, color: light, center: true);
    // foton
    for (final List<double> phn in photons) {
      final Offset a = lens, b = Offset.lerp(cathTop, cathBot, phn[1])!;
      final Offset q = Offset.lerp(a, b, phn[0])!;
      c.drawCircle(q, 6, Paint()..color = light.withOpacity(0.22));
      c.drawCircle(q, 2.6, Paint()..color = light);
    }
    // tabung hampa (kaca)
    final RRect glass = RRect.fromRectAndRadius(tube, Radius.circular(tube.height * 0.45));
    c.drawRRect(glass, Paint()..shader = ui.Gradient.linear(tube.topCenter, tube.bottomCenter, [Colors.white.withOpacity(0.07), Colors.white.withOpacity(0.02)]));
    c.drawRRect(glass, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = Colors.white.withOpacity(0.5));
    c.drawLine(Offset(tube.left + tube.height * 0.4, tube.top + 6), Offset(tube.right - tube.height * 0.4, tube.top + 6), Paint()
      ..color = Colors.white.withOpacity(0.22)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round);
    // katode melengkung & anode
    final Path cathP = Path()
      ..moveTo(cathTop.dx + 4, cathTop.dy)
      ..quadraticBezierTo(cathTop.dx - 10, (cathTop.dy + cathBot.dy) / 2, cathBot.dx + 4, cathBot.dy)
      ..lineTo(cathBot.dx - 4, cathBot.dy)
      ..quadraticBezierTo(cathTop.dx - 18, (cathTop.dy + cathBot.dy) / 2, cathTop.dx - 4, cathTop.dy)
      ..close();
    c.drawPath(cathP, Paint()..shader = ui.Gradient.linear(Offset(cathTop.dx - 14, 0), Offset(cathTop.dx + 4, 0), const [Color(0xFF8E8A84), Color(0xFFD6D3D1)]));
    final Rect cath = Rect.fromLTRB(cathTop.dx - 6, cathTop.dy, cathTop.dx + 4, cathBot.dy);
    final Rect anode = Rect.fromLTRB(tube.right - 38, cathTop.dy + 6, tube.right - 30, cathBot.dy - 6);
    PD.block(c, anode, const Color(0xFF94A3B8), radius: 2);
    PD.text(c, 'katode · ${metals[choice('metal')].split(' ').first}', Offset(cath.center.dx + 30, tube.bottom + 10), size: 9.5, color: PD.dim, center: true);
    PD.text(c, 'anode', Offset(anode.center.dx, tube.bottom + 10), size: 9.5, color: PD.dim, center: true);
    // elektron
    for (final List<double> e in electrons) {
      final Offset q = Offset(cath.right + (anode.left - cath.right) * e[0], cath.top + cath.height * e[2]);
      c.drawCircle(q, 6, Paint()..color = const Color(0x3360A5FA));
      c.drawCircle(q, 2.8, Paint()..color = const Color(0xFF8CC4FF));
    }
    // rangkaian luar: amperemeter + catu daya
    final double wy = math.min(by - 26 * k - 8, tube.bottom + 70 * k + 20);
    final Paint wp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFC2782F);
    c.drawPath(Path()
      ..moveTo(cath.center.dx, cath.bottom)
      ..lineTo(cath.center.dx, wy)
      ..lineTo(anode.center.dx, wy)
      ..lineTo(anode.center.dx, anode.bottom), wp);
    final double mid = (cath.center.dx + anode.center.dx) / 2;
    final double dr = 22 * k + 6;
    PD.dial(c, Offset(mid - dr - 26 * k, wy), dr, current, 0, 10, label: 'µA', color: PD.amber);
    final Rect psu = Rect.fromCenter(center: Offset(mid + 44 * k + 12, wy), width: 66 * k + 12, height: 30 * k + 6);
    PD.block(c, psu, const Color(0xFF334155), radius: 6);
    final Rect lcd = psu.deflate(5);
    c.drawRRect(RRect.fromRectAndRadius(lcd, const Radius.circular(3)), Paint()..color = const Color(0xFF0F2A1C));
    PD.text(c, '${v('V') >= 0 ? '+' : ''}${fmt(v('V'), 1)} V', lcd.center, size: 11, color: const Color(0xFF86EFAC), center: true);
    if (ekMax <= 0) PD.pillLeft(c, 'Energi foton kurang: tidak ada elektron yang lepas', const Offset(12, 12), color: const Color(0xFFF87171), maxWidth: s.width * 0.6);
  }
}
