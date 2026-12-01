// ============================================================================
// LAB BIOLOGI — SISTEM ORGAN MANUSIA
// Jantung & peredaran darah · Pernapasan · Impuls saraf · Pencernaan
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'physics_lab_core.dart';

// ============================================================================
// 13. JANTUNG & PEREDARAN DARAH
// ============================================================================
class JantungExp extends PhysExperiment {
  @override
  String get id => 'jantung';
  @override
  String get title => 'Jantung & Peredaran Darah';
  @override
  String get category => 'Tubuh Manusia';
  @override
  String get subtitle => 'Siklus jantung, EKG, peredaran kecil & besar';
  @override
  IconData get icon => Icons.favorite_rounded;

  double phase = 0; // 0..1 per denyut
  final PhysSeries sEcg = PhysSeries('EKG (mV)', const Color(0xFF4ADE80), maxPoints: 600);
  final PhysSeries sBp = PhysSeries('tekanan aorta (mmHg)', const Color(0xFFF87171), maxPoints: 600);

  JantungExp() {
    addParam(PhysParam('act', 'Aktivitas', value: 0, choices: const ['Istirahat', 'Jalan santai', 'Berlari', 'Tidur']));
    addParam(PhysParam('age', 'Usia', unit: 'tahun', min: 5, max: 80, step: 1, value: 16, decimals: 0, resets: false));
    addParam(PhysParam('view', 'Tampilan', value: 0, choices: const ['Jantung (bilik & katup)', 'Sirkulasi seluruh tubuh'], resets: false));
    reset();
  }

  double get hr {
    final double base = [72.0, 95.0, 150.0, 58.0][choice('act')];
    final double maxHr = 220 - v('age');
    return math.min(base * (v('age') < 12 ? 1.15 : 1.0), maxHr);
  }

  double get sv => [70.0, 85.0, 110.0, 65.0][choice('act')]; // mL/denyut
  double get co => hr * sv / 1000; // L/menit
  double get sys => [118.0, 128.0, 160.0, 108.0][choice('act')] + (v('age') - 20).clamp(0.0, 60.0) * 0.4;
  double get dia => [78.0, 80.0, 82.0, 70.0][choice('act')] + (v('age') - 20).clamp(0.0, 60.0) * 0.15;

  // sistol ventrikel ≈ 0.15..0.45 dari siklus
  double get vSys => phase > 0.15 && phase < 0.45 ? math.sin((phase - 0.15) / 0.3 * math.pi) : 0;
  double get aSys => phase < 0.12 ? math.sin(phase / 0.12 * math.pi) : 0;

  double ecg(double ph) {
    double g(double c0, double w, double a) => a * math.exp(-math.pow((ph - c0) / w, 2).toDouble());
    return g(0.05, 0.025, 0.15) - g(0.13, 0.008, 0.12) + g(0.15, 0.01, 1.2) - g(0.17, 0.01, 0.25) + g(0.4, 0.045, 0.3);
  }

  @override
  List<PhysSeries> get series => [sEcg];
  @override
  String get graphX => 't (s)';
  @override
  String get graphY => 'EKG (mV)';

  @override
  void reset() {
    resetClock();
    phase = 0;
  }

  @override
  void step(double dt) {
    t += dt;
    phase = (phase + dt * hr / 60) % 1.0;
    sampleEvery(dt, 1 / 120, () {
      sEcg.add(t, ecg(phase));
      sBp.add(t, dia + (sys - dia) * vSys);
    });
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Denyut jantung', fmt(hr, 0), 'kali/menit', const Color(0xFFF87171)),
    PhysReadout('Volume sekuncup', fmt(sv, 0), 'mL'),
    PhysReadout('Curah jantung', fmt(co, 1), 'L/menit', PD.green),
    PhysReadout('Tekanan darah', '${fmt(sys, 0)}/${fmt(dia, 0)}', 'mmHg', PD.amber),
    PhysReadout('Fase', phase < 0.12 ? 'Sistol atrium' : (phase < 0.45 ? 'Sistol ventrikel (katup semilunar terbuka)' : 'Diastol (pengisian)')),
    PhysReadout('Denyut maksimum', fmt(220 - v('age'), 0), 'kali/menit'),
  ];

  @override
  List<String> formulas() => [
    'Curah jantung = denyut × volume sekuncup = ${fmt(hr, 0)} × ${fmt(sv, 0)} mL = ${fmt(co, 1)} L/menit',
    'Peredaran kecil (paru): bilik kanan → arteri pulmonalis → paru-paru → vena pulmonalis → serambi kiri',
    'Peredaran besar (tubuh): bilik kiri → aorta → seluruh tubuh → vena kava → serambi kanan',
    'EKG: gelombang P (depolarisasi atrium), QRS (ventrikel), T (repolarisasi ventrikel)',
    'Denyut maksimum ≈ 220 − usia',
  ];

  @override
  String get theory =>
      'Jantung manusia memiliki 4 ruang (2 serambi, 2 bilik) dan katup yang mencegah darah berbalik arah (trikuspidalis, bikuspidalis/mitral, semilunar). '
      'Ubah aktivitas untuk melihat denyut dan curah jantung naik saat berolahraga. Darah merah = kaya O₂, biru = kaya CO₂. Peredaran darah manusia disebut ganda dan tertutup.';

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF140A10));
    if (choice('view') == 1) {
      _circulation(c, s);
    } else {
      _heart(c, s);
    }
    // monitor EKG mini
    final Rect mon = Rect.fromLTWH(s.width - 250, s.height - 110, 236, 96);
    c.drawRRect(RRect.fromRectAndRadius(mon, const Radius.circular(10)), Paint()..color = Colors.black);
    final List<Offset> pts = sEcg.pts;
    if (pts.length > 2) {
      final double tEnd = pts.last.dx, span = 3;
      final Path p = Path();
      bool started = false;
      for (final Offset q in pts) {
        if (q.dx < tEnd - span) continue;
        final Offset sp = Offset(mon.left + 6 + (q.dx - (tEnd - span)) / span * (mon.width - 12), mon.center.dy + 14 - q.dy * 40);
        if (!started) {
          p.moveTo(sp.dx, sp.dy);
          started = true;
        } else {
          p.lineTo(sp.dx, sp.dy);
        }
      }
      c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFF4ADE80),
      );
    }
    PD.text(c, '♥ ${fmt(hr, 0)} bpm', Offset(mon.left + 8, mon.top + 6), size: 12, bold: true, color: const Color(0xFF4ADE80));
  }

  void _heart(Canvas c, Size s) {
    final Offset o = Offset(s.width * 0.42, s.height * 0.5);
    final double k = math.min(s.width, s.height) / 520;
    final double squeeze = 1 - 0.08 * vSys;
    c.save();
    c.translate(o.dx, o.dy);
    c.scale(k * squeeze, k * (1 - 0.04 * vSys));
    // pembuluh besar
    final Paint red = Paint()..color = const Color(0xFFDC2626);
    final Paint blue = Paint()..color = const Color(0xFF2563EB);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-30, -230, 50, 120), const Radius.circular(20)), red); // aorta
    c.drawArc(
      const Rect.fromLTWH(-30, -260, 140, 90),
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 40
        ..color = const Color(0xFFDC2626),
    );
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-150, -220, 46, 140), const Radius.circular(20)), blue); // vena kava superior
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-140, 90, 46, 110), const Radius.circular(20)), blue); // vena kava inferior
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(20, -200, 40, 100), const Radius.circular(18)), Paint()..color = const Color(0xFF3B82F6)); // a. pulmonalis
    // ruang jantung
    final double ra = 1 + 0.08 * (1 - aSys), va = 1 + 0.1 * (1 - vSys);
    void chamber(Rect r, Color col, String label) {
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(40)), Paint()..color = col);
      PD.text(c, label, r.center - const Offset(0, 8), size: 13, bold: true, center: true);
    }

    chamber(Rect.fromCenter(center: const Offset(-75, -60), width: 110 * ra, height: 100 * ra), const Color(0xFF1D4ED8), 'Serambi kanan');
    chamber(Rect.fromCenter(center: const Offset(85, -60), width: 110 * ra, height: 100 * ra), const Color(0xFFB91C1C), 'Serambi kiri');
    chamber(Rect.fromCenter(center: const Offset(-65, 70), width: 120 * va, height: 140 * va), const Color(0xFF1E40AF), 'Bilik kanan');
    chamber(Rect.fromCenter(center: const Offset(80, 75), width: 140 * va, height: 160 * va), const Color(0xFF991B1B), 'Bilik kiri');
    // sekat
    c.drawLine(
      const Offset(5, -110),
      const Offset(5, 150),
      Paint()
        ..color = const Color(0xFFFCA5A5)
        ..strokeWidth = 8,
    );
    // katup AV (terbuka saat diastol)
    final bool avOpen = vSys == 0;
    for (final Offset v0 in const [Offset(-70, 2), Offset(80, 4)]) {
      final double gap = avOpen ? 18 : 2;
      c.drawLine(
        v0 - Offset(30, 0),
        v0 - Offset(gap, avOpen ? -14.0 : 0.0),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 4,
      );
      c.drawLine(
        v0 + Offset(30, 0),
        v0 + Offset(gap, avOpen ? 14.0 : 0.0),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 4,
      );
    }
    // aliran darah (partikel)
    void flow(List<Offset> path, Color col, double speed) {
      for (int i = 0; i < 6; i++) {
        final double f = (t * speed * hr / 72 + i / 6) % 1.0;
        final double seg = f * (path.length - 1);
        final int si = seg.floor().clamp(0, path.length - 2);
        final Offset q = Offset.lerp(path[si], path[si + 1], seg - si)!;
        c.drawCircle(q, 6, Paint()..color = col);
      }
    }

    flow(const [Offset(-127, -210), Offset(-90, -70), Offset(-70, 60), Offset(-30, 40), Offset(40, -150)], const Color(0xFF93C5FD), 0.5);
    flow(const [Offset(170, -60), Offset(85, -60), Offset(80, 70), Offset(10, -100), Offset(-5, -220)], const Color(0xFFFCA5A5), 0.5);
    c.restore();
    PD.text(c, 'Aorta', o + Offset(-10 * k, -250 * k), size: 11, color: PD.ink, center: true);
    PD.text(c, 'Vena kava', o + Offset(-127 * k, -245 * k), size: 11, color: const Color(0xFF93C5FD), center: true);
    PD.text(c, 'Arteri pulmonalis', o + Offset(90 * k, -215 * k), size: 11, color: const Color(0xFF93C5FD), center: true);
    PD.pill(c, vSys > 0 ? 'SISTOL: bilik berkontraksi, katup AV menutup ("lub")' : (aSys > 0 ? 'Sistol atrium' : 'DIASTOL: bilik terisi darah, katup semilunar menutup ("dub")'), Offset(s.width / 2, 22), color: PD.amber, border: Colors.white24);
  }

  void _circulation(Canvas c, Size s) {
    final double cx = s.width * 0.42;
    final Offset heart = Offset(cx, s.height * 0.5);
    final Rect lungs = Rect.fromCenter(center: Offset(cx, s.height * 0.16), width: 220, height: 70);
    final Rect body = Rect.fromCenter(center: Offset(cx, s.height * 0.84), width: 300, height: 70);
    c.drawRRect(RRect.fromRectAndRadius(lungs, const Radius.circular(30)), Paint()..color = const Color(0xFFF9A8D4).withOpacity(0.5));
    PD.text(c, 'Paru-paru (O₂ masuk, CO₂ keluar)', lungs.center - const Offset(0, 8), size: 12, bold: true, center: true);
    c.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(20)), Paint()..color = const Color(0xFFFDE68A).withOpacity(0.35));
    PD.text(c, 'Kapiler seluruh tubuh (O₂ ke sel)', body.center - const Offset(0, 8), size: 12, bold: true, center: true);
    c.drawCircle(heart, 50 * (1 - 0.08 * vSys), Paint()..color = const Color(0xFF991B1B));
    PD.text(c, 'Jantung', heart - const Offset(0, 7), size: 12, bold: true, center: true);
    final double w = 120;
    final List<(List<Offset>, Color, String)> loops = [
      ([heart + const Offset(-20, -40), Offset(cx - w, heart.dy - 60), Offset(lungs.left + 30, lungs.bottom)], const Color(0xFF3B82F6), 'arteri pulmonalis'),
      ([Offset(lungs.right - 30, lungs.bottom), Offset(cx + w, heart.dy - 60), heart + const Offset(20, -40)], const Color(0xFFEF4444), 'vena pulmonalis'),
      ([heart + const Offset(20, 40), Offset(cx + w * 1.4, heart.dy + 80), Offset(body.right - 30, body.top)], const Color(0xFFEF4444), 'aorta'),
      ([Offset(body.left + 30, body.top), Offset(cx - w * 1.4, heart.dy + 80), heart + const Offset(-20, 40)], const Color(0xFF3B82F6), 'vena kava'),
    ];
    for (final l in loops) {
      final List<Offset> p = l.$1;
      final Path path = Path()
        ..moveTo(p[0].dx, p[0].dy)
        ..quadraticBezierTo(p[1].dx, p[1].dy, p[2].dx, p[2].dy);
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = l.$2.withOpacity(0.6),
      );
      for (int i = 0; i < 5; i++) {
        final double f = (t * hr / 72 * 0.4 + i / 5) % 1.0;
        final Offset q = Offset(
          (1 - f) * (1 - f) * p[0].dx + 2 * (1 - f) * f * p[1].dx + f * f * p[2].dx,
          (1 - f) * (1 - f) * p[0].dy + 2 * (1 - f) * f * p[1].dy + f * f * p[2].dy,
        );
        c.drawCircle(q, 5, Paint()..color = l.$2);
      }
      PD.text(c, l.$3, p[1] + const Offset(0, -16), size: 10.5, color: l.$2, center: true, bold: true);
    }
    PD.pill(c, 'Peredaran ganda: kecil (jantung–paru) + besar (jantung–tubuh)', Offset(s.width / 2, s.height - 16), color: PD.amber);
  }
}

// ============================================================================
// 14. PERNAPASAN
// ============================================================================
class PernapasanExp extends PhysExperiment {
  @override
  String get id => 'pernapasan';
  @override
  String get title => 'Sistem Pernapasan';
  @override
  String get category => 'Tubuh Manusia';
  @override
  String get subtitle => 'Model paru-paru (bell jar), spirogram, pertukaran gas';
  @override
  IconData get icon => Icons.air_rounded;

  double phase = 0, vol = 2.5;
  bool deep = false;
  double deepT = 0;
  final PhysSeries sVol = PhysSeries('volume paru (L)', PD.cyan);

  PernapasanExp() {
    addParam(PhysParam('act', 'Aktivitas', value: 0, choices: const ['Istirahat', 'Olahraga ringan', 'Olahraga berat']));
    addParam(PhysParam('type', 'Jenis pernapasan', value: 0, choices: const ['Diafragma (perut)', 'Dada (tulang rusuk)']));
    addParam(PhysParam('alt', 'Ketinggian tempat', unit: 'm', min: 0, max: 5000, step: 250, value: 0, decimals: 0));
    reset();
  }

  double get rr => [14.0, 24.0, 40.0][choice('act')] * (1 + v('alt') / 5000 * 0.4); // kali/menit
  double get tv => [0.5, 1.2, 2.2][choice('act')]; // volume tidal (L)
  double get frc => 2.4; // kapasitas residu fungsional
  double get o2Sat => (98.0 - math.pow(v('alt') / 1000, 1.6).toDouble() * 2.2).clamp(70.0, 99.0);

  @override
  List<PhysAction> actions() => [
    PhysAction('Tarik napas maksimal', Icons.open_in_full_rounded, () {
      deep = true;
      deepT = 0;
    }),
  ];

  @override
  List<PhysSeries> get series => [sVol];
  @override
  String get graphY => 'volume paru (L)';

  @override
  void reset() {
    resetClock();
    phase = 0;
    deep = false;
    vol = frc;
  }

  @override
  void step(double dt) {
    t += dt;
    if (deep) {
      deepT += dt;
      // inspirasi maks (2 s), tahan, ekspirasi maks (2 s), kembali
      if (deepT < 2) {
        vol = frc + (6.0 - frc) * math.sin(deepT / 2 * math.pi / 2);
      } else if (deepT < 3) {
        vol = 6.0;
      } else if (deepT < 6) {
        vol = 6.0 - (6.0 - 1.2) * math.sin((deepT - 3) / 3 * math.pi / 2);
      } else if (deepT < 7.5) {
        vol = 1.2 + (frc - 1.2) * (deepT - 6) / 1.5;
      } else {
        deep = false;
        phase = 0;
      }
    } else {
      phase = (phase + dt * rr / 60) % 1.0;
      vol = frc + tv * (0.5 - 0.5 * math.cos(phase * 2 * math.pi));
    }
    sampleEvery(dt, 0.05, () => sVol.add(t, vol));
  }

  bool get inhaling => deep ? deepT < 2 : phase < 0.5;
  double get fill => ((vol - 1.2) / (6.0 - 1.2)).clamp(0.0, 1.0);

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Frekuensi napas', fmt(rr, 0), 'kali/menit'),
    PhysReadout('Volume tidal', fmt(tv, 1), 'L', PD.cyan),
    PhysReadout('Ventilasi per menit', fmt(rr * tv, 1), 'L/menit', PD.green),
    PhysReadout('Volume paru saat ini', fmt(vol, 2), 'L'),
    PhysReadout('Saturasi O₂ darah', fmt(o2Sat, 0), '%', o2Sat < 90 ? PD.red : PD.green),
    PhysReadout('Fase', inhaling ? 'Inspirasi: diafragma kontraksi (mendatar), tekanan paru < udara luar' : 'Ekspirasi: diafragma relaksasi (melengkung), tekanan paru > udara luar', '', PD.amber),
  ];

  @override
  List<String> formulas() => [
    'Ventilasi = frekuensi × volume tidal = ${fmt(rr, 0)} × ${fmt(tv, 1)} L',
    'Kapasitas vital ≈ 4,5–4,8 L ; volume residu ≈ 1,2 L ; kapasitas total ≈ 6 L',
    'Hukum Boyle: volume rongga dada naik → tekanan turun → udara masuk',
    'Pertukaran gas di alveolus secara difusi: O₂ alveolus → darah, CO₂ darah → alveolus',
    'Hb + O₂ ⇌ HbO₂ (oksihemoglobin)',
  ];

  @override
  String get theory =>
      'Model "bell jar": balon = paru-paru, karet di bawah = diafragma. Saat diafragma ditarik ke bawah, volume rongga dada membesar sehingga tekanan turun dan udara masuk. '
      'Tekan "Tarik napas maksimal" untuk merekam spirogram (kapasitas vital). Di dataran tinggi kadar O₂ udara lebih rendah sehingga napas lebih cepat.';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    final double cx = s.width * 0.3;
    final double jarW = math.min(s.width * 0.3, 260.0), jarH = math.min(by - 80, 320.0);
    final Rect jar = Rect.fromLTWH(cx - jarW / 2, by - jarH - 30, jarW, jarH);
    final bool chest = choice('type') == 1;
    // stoples (rongga dada)
    final double ribs = chest ? fill * 14 : 0;
    final Rect cav = jar.inflate(ribs);
    c.drawRRect(RRect.fromRectAndRadius(cav, const Radius.circular(30)), Paint()..color = Colors.white.withOpacity(0.06));
    c.drawRRect(
      RRect.fromRectAndRadius(cav, const Radius.circular(30)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white60,
    );
    if (chest) {
      for (int i = 0; i < 5; i++) {
        final double y = cav.top + 40 + i * (cav.height - 80) / 4;
        c.drawArc(
          Rect.fromCenter(center: Offset(cx, y + 20), width: cav.width + 10, height: 50),
          math.pi * 1.1,
          math.pi * 0.8,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..color = const Color(0xFFE7E5E4).withOpacity(0.6),
        );
      }
    }
    // trakea & bronkus
    final Offset top = Offset(cx, jar.top - 40);
    final Offset fork = Offset(cx, jar.top + jarH * 0.25);
    final Paint tube = Paint()
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFE2E8F0);
    c.drawLine(top, fork, tube);
    final double lr = jarW * (0.17 + 0.1 * fill);
    for (final double dir in [-1.0, 1.0]) {
      final Offset lc = fork + Offset(dir * jarW * 0.22, jarH * 0.2);
      c.drawLine(fork, lc - Offset(0, lr * 0.6), tube..strokeWidth = 7);
      c.drawOval(Rect.fromCenter(center: lc, width: lr * 1.6, height: lr * 2.1), Paint()..shader = ui.Gradient.radial(lc, lr * 1.2, const [Color(0xFFFDA4AF), Color(0xFFE11D48)]));
    }
    // diafragma
    final double dy = chest ? 0.0 : fill * 40;
    final Path dia = Path()
      ..moveTo(jar.left, jar.bottom)
      ..quadraticBezierTo(cx, jar.bottom - 40 + dy * 1.5, jar.right, jar.bottom);
    c.drawPath(
      dia,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = const Color(0xFFF97316),
    );
    PD.text(c, 'diafragma', Offset(cx, jar.bottom + 10), size: 11, color: const Color(0xFFFDBA74), center: true, bold: true);
    // panah udara
    final double ph = (t * 1.2) % 1.0;
    final Offset a0 = top - const Offset(0, 50), a1 = top;
    final Offset ap = inhaling ? Offset.lerp(a0, a1, ph)! : Offset.lerp(a1, a0, ph)!;
    c.drawCircle(ap, 5, Paint()..color = inhaling ? const Color(0xFF93C5FD) : const Color(0xFFD1D5DB));
    PD.pill(c, inhaling ? 'Udara masuk (inspirasi)' : 'Udara keluar (ekspirasi)', Offset(cx, jar.top - 110), color: inhaling ? PD.cyan : PD.dim);
    // alveolus zoom
    final Offset al = Offset(s.width * 0.74, s.height * 0.34);
    final double ar = math.min(s.width * 0.14, s.height * 0.22);
    c.drawCircle(al, ar, Paint()..color = const Color(0xFFFECDD3).withOpacity(0.25));
    c.drawCircle(
      al,
      ar,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFFDA4AF),
    );
    PD.text(c, 'Alveolus', al - Offset(0, ar + 20), size: 12, bold: true, center: true);
    // kapiler
    final Path cap = Path()
      ..moveTo(al.dx - ar * 1.3, al.dy + ar * 0.8)
      ..quadraticBezierTo(al.dx, al.dy + ar * 1.5, al.dx + ar * 1.3, al.dy + ar * 0.8);
    c.drawPath(
      cap,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..shader = ui.Gradient.linear(Offset(al.dx - ar, 0), Offset(al.dx + ar, 0), const [Color(0xFF3B82F6), Color(0xFFEF4444)]),
    );
    for (int i = 0; i < 4; i++) {
      final double f = (t * 0.7 + i / 4) % 1.0;
      c.drawCircle(Offset.lerp(al + Offset(-ar * 0.3, -ar * 0.3), al + Offset(-ar * 0.1, ar * 1.1), f)!, 4, Paint()..color = const Color(0xFF60A5FA));
      c.drawCircle(Offset.lerp(al + Offset(ar * 0.2, ar * 1.1), al + Offset(ar * 0.35, -ar * 0.2), f)!, 4, Paint()..color = const Color(0xFF9CA3AF));
    }
    PD.text(c, 'O₂ →', al + Offset(-ar * 0.6, ar * 0.3), size: 11, color: const Color(0xFF93C5FD), bold: true);
    PD.text(c, '← CO₂', al + Offset(ar * 0.35, ar * 0.3), size: 11, color: const Color(0xFFD1D5DB), bold: true);
    PD.dial(c, Offset(s.width * 0.74, by - 70), 40, vol, 0, 6.5, label: 'volume paru', unit: 'L', color: PD.cyan);
  }
}

// ============================================================================
// 15. IMPULS SARAF
// ============================================================================
class ImpulsSarafExp extends PhysExperiment {
  @override
  String get id => 'impuls_saraf';
  @override
  String get title => 'Impuls Saraf & Potensial Aksi';
  @override
  String get category => 'Tubuh Manusia';
  @override
  String get subtitle => 'Neuron, mielin, ambang rangsang, sinapsis';
  @override
  IconData get icon => Icons.bolt_rounded;

  final List<double> spikes = <double>[]; // posisi impuls 0..1 sepanjang akson
  final PhysSeries sV = PhysSeries('potensial membran (mV)', PD.amber, maxPoints: 900);
  double vm = -70, _ref = 0, _syn = 0;

  ImpulsSarafExp() {
    addParam(PhysParam('stim', 'Kuat rangsang', unit: 'mV', min: 0, max: 40, step: 1, value: 25, decimals: 0, resets: false));
    addParam(PhysParam('myelin', 'Akson', value: 0, choices: const ['Bermielin (saltatori)', 'Tidak bermielin']));
    addParam(PhysParam('freq', 'Rangsang otomatis', unit: 'Hz', min: 0, max: 5, step: 0.5, value: 1, decimals: 1, resets: false));
    reset();
  }

  bool get myelinated => choice('myelin') == 0;
  double get speed => myelinated ? 100 : 2; // m/s
  double _auto = 0;

  @override
  List<PhysAction> actions() => [PhysAction('Beri rangsang', Icons.touch_app_rounded, _stimulate)];

  void _stimulate() {
    if (_ref > 0) return;
    if (-70 + v('stim') >= -55) {
      spikes.add(0);
      _ref = 0.6;
    } else {
      vm = -70 + v('stim'); // potensial lokal, tidak menjalar
    }
  }

  @override
  List<PhysSeries> get series => [sV];
  @override
  String get graphX => 't (detik simulasi)';
  @override
  String get graphY => 'Vm (mV)';

  @override
  void reset() {
    resetClock();
    spikes.clear();
    vm = -70;
    _ref = 0;
    _syn = 0;
    _auto = 0;
  }

  @override
  void step(double dt) {
    t += dt;
    if (v('freq') > 0) {
      _auto += dt * v('freq');
      if (_auto >= 1) {
        _auto = 0;
        _stimulate();
      }
    }
    _ref = math.max(0.0, _ref - dt);
    // kecepatan animasi relatif (bermielin jauh lebih cepat)
    final double vis = myelinated ? 0.9 : 0.18;
    for (int i = 0; i < spikes.length; i++) {
      spikes[i] += dt * vis;
    }
    if (spikes.any((x) => x >= 1)) _syn = 1;
    spikes.removeWhere((x) => x >= 1);
    _syn = math.max(0.0, _syn - dt * 1.2);
    // potensial di titik rekam (tengah akson)
    double target = -70;
    for (final double x in spikes) {
      final double d = (x - 0.5) / (myelinated ? 0.05 : 0.03);
      if (d > -1 && d < 3) {
        // naik cepat (Na⁺ masuk) lalu turun & hiperpolarisasi (K⁺ keluar)
        if (d < 0) {
          target = math.max(target, -70 + 110 * (1 + d));
        } else if (d < 1.2) {
          target = 40 - 120 * d / 1.2;
        } else {
          target = -80 + 10 * (d - 1.2) / 1.8;
        }
      }
    }
    vm += (target - vm) * math.min(1.0, dt * 80);
    sampleEvery(dt, 1 / 200, () => sV.add(t, vm));
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Potensial membran', fmt(vm, 0), 'mV', vm > -55 ? PD.amber : PD.cyan),
    PhysReadout('Status', vm > 0 ? 'Depolarisasi (Na⁺ masuk)' : (vm < -72 ? 'Hiperpolarisasi (K⁺ keluar)' : (_ref > 0 ? 'Repolarisasi / periode refrakter' : 'Potensial istirahat'))),
    PhysReadout('Rangsang', -70 + v('stim') >= -55 ? 'Di atas ambang → potensial aksi' : 'Di bawah ambang (−55 mV) → tidak ada impuls', '', -70 + v('stim') >= -55 ? PD.green : PD.red),
    PhysReadout('Kecepatan hantar', fmt(speed, 0), 'm/s', PD.green),
    PhysReadout('Hukum', 'Semua atau tidak sama sekali (all-or-none)'),
  ];

  @override
  List<String> formulas() => [
    'Potensial istirahat ≈ −70 mV (pompa Na⁺/K⁺: 3 Na⁺ keluar, 2 K⁺ masuk)',
    'Ambang ≈ −55 mV → kanal Na⁺ terbuka → puncak ≈ +40 mV',
    'Akson bermielin: impuls meloncat antar nodus Ranvier (saltatori) ≈ 100 m/s; tanpa mielin ≈ 1–2 m/s',
    'Sinapsis: impuls → Ca²⁺ masuk → neurotransmiter (asetilkolin) dilepas → reseptor neuron berikutnya',
    'Lengkung refleks: reseptor → saraf sensorik → sumsum tulang belakang → saraf motorik → efektor',
  ];

  @override
  String get theory =>
      'Neuron menghantarkan impuls listrik berupa potensial aksi. Rangsang di bawah ambang tidak menghasilkan impuls; di atas ambang, besar impuls selalu sama (all-or-none). '
      'Bandingkan akson bermielin dan tidak bermielin, lalu amati grafik potensial membran (depolarisasi, repolarisasi, hiperpolarisasi).';

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF0B1120));
    final double y = s.height * 0.42;
    final double x0 = s.width * 0.16, x1 = s.width * 0.82;
    // badan sel & dendrit
    final Offset soma = Offset(x0 - 40, y);
    for (int i = 0; i < 7; i++) {
      final double a = math.pi * 0.55 + i / 6 * math.pi * 0.9;
      final Offset e = soma + Offset(math.cos(a), math.sin(a)) * 80;
      c.drawLine(
        soma,
        e,
        Paint()
          ..color = const Color(0xFFA78BFA)
          ..strokeWidth = 4,
      );
      c.drawLine(
        e,
        e + Offset(math.cos(a + 0.5), math.sin(a + 0.5)) * 24,
        Paint()
          ..color = const Color(0xFFA78BFA)
          ..strokeWidth = 2,
      );
    }
    c.drawCircle(soma, 38, Paint()..color = const Color(0xFF8B5CF6));
    c.drawCircle(soma, 14, Paint()..color = const Color(0xFF4C1D95));
    PD.text(c, 'badan sel', soma + const Offset(0, 44), size: 10, center: true, color: PD.dim);
    // akson
    c.drawLine(
      Offset(x0, y),
      Offset(x1, y),
      Paint()
        ..color = const Color(0xFFC4B5FD)
        ..strokeWidth = 6,
    );
    if (myelinated) {
      final int nSeg = 8;
      final double segW = (x1 - x0) / nSeg;
      for (int i = 0; i < nSeg; i++) {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x0 + i * segW + 5, y - 14, segW - 10, 28), const Radius.circular(14)), Paint()..color = const Color(0xFFFEF3C7));
      }
      PD.text(c, 'selubung mielin (sel Schwann)', Offset((x0 + x1) / 2, y - 34), size: 10, center: true, color: const Color(0xFFFDE68A));
      PD.text(c, 'nodus Ranvier', Offset(x0 + segW, y + 18), size: 9, center: true, color: PD.dim);
    }
    // impuls
    for (final double sp in spikes) {
      double xx = x0 + sp * (x1 - x0);
      if (myelinated) {
        final double segW = (x1 - x0) / 8;
        xx = x0 + ((xx - x0) / segW).round() * segW; // meloncat ke nodus
      }
      c.drawCircle(Offset(xx, y), 16, Paint()..shader = ui.Gradient.radial(Offset(xx, y), 18, const [Color(0xFFFDE047), Color(0x00FDE047)]));
      PD.text(c, '+ + +', Offset(xx, y - 8), size: 10, bold: true, center: true, color: const Color(0xFF713F12));
    }
    // titik rekam
    final double rx = (x0 + x1) / 2;
    c.drawLine(
      Offset(rx, y - 60),
      Offset(rx, y - 6),
      Paint()
        ..color = Colors.white70
        ..strokeWidth = 1.5,
    );
    PD.text(c, 'elektroda', Offset(rx, y - 76), size: 10, center: true, color: PD.dim);
    // sinapsis
    final Offset term = Offset(x1 + 14, y);
    c.drawCircle(term, 20, Paint()..color = const Color(0xFF8B5CF6));
    c.drawRect(Rect.fromLTWH(term.dx + 30, y - 40, 24, 80), Paint()..color = const Color(0xFF14B8A6));
    PD.text(c, 'sinapsis', term + const Offset(20, 46), size: 10, center: true, color: PD.dim);
    for (int i = 0; i < 6; i++) {
      final double f = _syn > 0 ? 1 - _syn : 0;
      final Offset q = term + Offset(6 + f * 22, (i - 2.5) * 6.0);
      c.drawCircle(q, 2.6, Paint()..color = const Color(0xFFFDE047).withOpacity(_syn > 0 ? 1 : 0.4));
    }
    // osiloskop
    final Rect osc = Rect.fromLTWH(s.width * 0.08, s.height * 0.64, s.width * 0.84, s.height * 0.3);
    c.drawRRect(RRect.fromRectAndRadius(osc, const Radius.circular(10)), Paint()..color = Colors.black);
    double yOf(double mv) => osc.bottom - (mv + 90) / 140 * osc.height;
    for (final double mv in [-70.0, -55.0, 0.0, 40.0]) {
      PD.dashLine(
        c,
        Offset(osc.left, yOf(mv)),
        Offset(osc.right, yOf(mv)),
        Paint()
          ..color = mv == -55 ? PD.red.withOpacity(0.6) : Colors.white24
          ..strokeWidth = 1,
      );
      PD.text(c, '${fmt(mv, 0)} mV', Offset(osc.left + 4, yOf(mv) - 13), size: 9, color: mv == -55 ? PD.red : PD.dim);
    }
    final List<Offset> pts = sV.pts;
    if (pts.length > 2) {
      final double tEnd = pts.last.dx;
      const double span = 3;
      final Path p = Path();
      bool st = false;
      for (final Offset q in pts) {
        if (q.dx < tEnd - span) continue;
        final Offset sp = Offset(osc.left + 50 + (q.dx - (tEnd - span)) / span * (osc.width - 56), yOf(q.dy));
        if (!st) {
          p.moveTo(sp.dx, sp.dy);
          st = true;
        } else {
          p.lineTo(sp.dx, sp.dy);
        }
      }
      c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = PD.amber,
      );
    }
  }
}

// ============================================================================
// 16. PENCERNAAN
// ============================================================================
class PencernaanExp extends PhysExperiment {
  @override
  String get id => 'pencernaan';
  @override
  String get title => 'Sistem Pencernaan';
  @override
  String get category => 'Tubuh Manusia';
  @override
  String get subtitle => 'Perjalanan makanan, enzim, dan hasil pencernaan';
  @override
  IconData get icon => Icons.restaurant_rounded;
  @override
  String get clock => '${fmt(t, 1)} jam';

  static const List<String> foods = ['Nasi (karbohidrat)', 'Telur (protein)', 'Mentega (lemak)', 'Nasi + telur + sayur'];
  static const List<String> organs = ['Mulut', 'Kerongkongan', 'Lambung', 'Usus halus', 'Usus besar', 'Anus'];
  static const List<double> durations = [0.6, 0.3, 3, 4, 3, 0.5]; // jam (disederhanakan)

  double pos = 0; // 0..6 (indeks organ + kemajuan)
  double carb = 1, prot = 0, fat = 0;

  PencernaanExp() {
    addParam(PhysParam('food', 'Makanan', value: 3, choices: foods));
    reset();
  }

  @override
  List<PhysSeries> get series => [sC, sP, sF];
  final PhysSeries sC = PhysSeries('karbohidrat tersisa (%)', const Color(0xFFFACC15));
  final PhysSeries sP = PhysSeries('protein tersisa (%)', const Color(0xFFF472B6));
  final PhysSeries sF = PhysSeries('lemak tersisa (%)', const Color(0xFF38BDF8));
  @override
  String get graphX => 'waktu (jam)';
  @override
  String get graphY => 'belum tercerna (%)';

  double c0 = 0, p0 = 0, f0 = 0;

  @override
  void reset() {
    resetClock();
    pos = 0;
    switch (choice('food')) {
      case 0:
        c0 = 1;
        p0 = 0.05;
        f0 = 0.02;
        break;
      case 1:
        c0 = 0.02;
        p0 = 1;
        f0 = 0.4;
        break;
      case 2:
        c0 = 0;
        p0 = 0.02;
        f0 = 1;
        break;
      default:
        c0 = 0.8;
        p0 = 0.6;
        f0 = 0.3;
    }
    carb = c0;
    prot = p0;
    fat = f0;
  }

  int get organ => pos.floor().clamp(0, organs.length - 1);

  @override
  void step(double dt) {
    if (finished) return;
    final int o = organ;
    final double hrs = dt * 0.5; // 1 s = 0,5 jam
    t += hrs;
    pos += hrs / durations[o];
    // enzim per organ
    switch (o) {
      case 0:
        carb -= carb * 0.6 * hrs; // ptialin/amilase ludah
        break;
      case 2:
        prot -= prot * 0.45 * hrs; // pepsin + HCl
        break;
      case 3:
        carb -= carb * 1.2 * hrs; // amilase pankreas, maltase, dll
        prot -= prot * 1.0 * hrs; // tripsin, erepsin
        fat -= fat * 1.1 * hrs; // empedu + lipase
        break;
      default:
        break;
    }
    if (pos >= organs.length) {
      pos = organs.length.toDouble();
      finished = true;
    }
    sampleEvery(dt, 0.1, () {
      sC.add(t, c0 == 0 ? 0.0 : carb / c0 * 100);
      sP.add(t, p0 == 0 ? 0.0 : prot / p0 * 100);
      sF.add(t, f0 == 0 ? 0.0 : fat / f0 * 100);
    });
  }

  static const Map<String, String> enzymes = {
    'Mulut': 'Pencernaan mekanik (gigi) & kimiawi: ptialin (amilase ludah) mengubah amilum → maltosa.',
    'Kerongkongan': 'Gerak peristaltik mendorong bolus ke lambung; tidak ada pencernaan kimiawi.',
    'Lambung': 'HCl membunuh kuman & mengaktifkan pepsinogen → pepsin (protein → pepton); renin menggumpalkan susu.',
    'Usus halus': 'Pankreas: amilase, tripsin, lipase; empedu mengemulsi lemak. Hasil akhir diserap vili: glukosa, asam amino, asam lemak & gliserol.',
    'Usus besar': 'Penyerapan air & mineral; bakteri E. coli membusukkan sisa makanan & membentuk vitamin K.',
    'Anus': 'Pengeluaran feses (defekasi).',
  };

  @override
  List<PhysReadout> readouts() {
    final String og = organs[organ];
    return [
      PhysReadout('Posisi makanan', finished ? 'Selesai dicerna' : og, '', PD.amber),
      PhysReadout('Proses', enzymes[og] ?? ''),
      PhysReadout('Waktu', fmt(t, 1), 'jam'),
      PhysReadout('Karbohidrat → glukosa', c0 == 0 ? '—' : fmt((1 - carb / c0) * 100, 0), '% tercerna', const Color(0xFFFACC15)),
      PhysReadout('Protein → asam amino', p0 == 0 ? '—' : fmt((1 - prot / p0) * 100, 0), '% tercerna', const Color(0xFFF472B6)),
      PhysReadout('Lemak → asam lemak + gliserol', f0 == 0 ? '—' : fmt((1 - fat / f0) * 100, 0), '% tercerna', const Color(0xFF38BDF8)),
    ];
  }

  @override
  List<String> formulas() => [
    'Amilum —(amilase)→ maltosa —(maltase)→ glukosa',
    'Protein —(pepsin)→ pepton —(tripsin)→ asam amino',
    'Lemak —(empedu: emulsi)→ —(lipase)→ asam lemak + gliserol',
    'Uji makanan: Lugol (amilum → biru kehitaman), Benedict (gula reduksi → merah bata), Biuret (protein → ungu), Sudan III (lemak → merah)',
  ];

  @override
  String get theory =>
      'Pencernaan mengubah makanan berukuran besar menjadi zat sederhana yang dapat diserap. Pilih jenis makanan lalu ikuti perjalanannya dari mulut hingga anus; '
      'grafik menunjukkan bagian yang belum tercerna. Perhatikan bahwa sebagian besar pencernaan kimiawi dan penyerapan terjadi di usus halus.';

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF1C1017));
    final double k = math.min(s.width / 700, s.height / 520);
    final Offset o = Offset(s.width * 0.38, s.height * 0.5);
    Offset pt(double x, double y) => o + Offset(x, y) * k;
    // siluet tubuh
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: pt(0, 20), width: 300 * k, height: 470 * k), Radius.circular(120 * k)), Paint()..color = const Color(0xFF3F2A33));
    c.drawCircle(pt(0, -230), 60 * k, Paint()..color = const Color(0xFF3F2A33));
    // jalur saluran pencernaan (titik kontrol untuk tiap organ)
    final List<List<Offset>> path = [
      [pt(0, -215), pt(0, -195)], // mulut
      [pt(0, -195), pt(0, -80)], // kerongkongan
      [pt(0, -80), pt(60, -70), pt(70, -20), pt(20, 0)], // lambung
      [pt(20, 0), pt(-60, 20), pt(60, 50), pt(-60, 80), pt(60, 110), pt(-20, 130)], // usus halus
      [pt(-20, 130), pt(-100, 120), pt(-100, 0), pt(100, 0), pt(100, 150), pt(10, 170)], // usus besar
      [pt(10, 170), pt(0, 200)], // anus
    ];
    final List<Color> col = [const Color(0xFFFCA5A5), const Color(0xFFFDA4AF), const Color(0xFFF472B6), const Color(0xFFFB923C), const Color(0xFFA16207), const Color(0xFF78350F)];
    for (int i = 0; i < path.length; i++) {
      final List<Offset> pts = path[i];
      final Path p = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (int j = 1; j < pts.length; j++) {
        p.lineTo(pts[j].dx, pts[j].dy);
      }
      final bool active = i == organ && !finished;
      c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (i == 2 ? 34.0 : (i == 4 ? 22.0 : (i == 3 ? 12.0 : 10.0))) * k
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = active ? Color.lerp(col[i], Colors.white, 0.3)! : col[i].withOpacity(0.75),
      );
    }
    // hati, pankreas, kantong empedu
    c.drawOval(Rect.fromCenter(center: pt(-60, -60), width: 120 * k, height: 60 * k), Paint()..color = const Color(0xFF7F1D1D));
    PD.text(c, 'hati', pt(-75, -68), size: 10, color: Colors.white70, center: true);
    c.drawCircle(pt(-35, -35), 8 * k, Paint()..color = const Color(0xFF65A30D));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: pt(30, -5), width: 70 * k, height: 14 * k), Radius.circular(7 * k)), Paint()..color = const Color(0xFFFDE68A));
    // bolus makanan
    if (!finished) {
      final List<Offset> pts = path[organ];
      final double f = (pos - organ).clamp(0.0, 1.0);
      final double seg = f * (pts.length - 1);
      final int si = seg.floor().clamp(0, pts.length - 2);
      final Offset q = Offset.lerp(pts[si], pts[si + 1], seg - si)!;
      final double size = (6 + 6 * (carb + prot + fat) / math.max(0.01, c0 + p0 + f0)) * k + 2;
      c.drawCircle(q, size + 4, Paint()..color = Colors.white.withOpacity(0.25));
      c.drawCircle(q, size, Paint()..color = const Color(0xFFFEF3C7));
    }
    // label organ
    final List<Offset> labels = [pt(60, -215), pt(40, -140), pt(110, -60), pt(110, 80), pt(-150, 60), pt(50, 205)];
    for (int i = 0; i < organs.length; i++) {
      PD.text(c, organs[i], labels[i], size: 11, bold: i == organ, color: i == organ ? PD.amber : PD.dim, center: true);
    }
    // panel kanan: enzim aktif
    final String og = organs[organ];
    PD.text(c, finished ? 'Selesai' : og, Offset(s.width * 0.66, 20), size: 16, bold: true, color: PD.amber);
    PD.text(c, enzymes[og] ?? '', Offset(s.width * 0.66, 46), size: 11.5, maxWidth: s.width * 0.32);
    // batang nutrien
    final double bx = s.width * 0.66, bw = s.width * 0.3;
    double y = s.height * 0.52;
    for (final e in <(String, double, double, Color)>[
      ('Karbohidrat', carb, c0, const Color(0xFFFACC15)),
      ('Protein', prot, p0, const Color(0xFFF472B6)),
      ('Lemak', fat, f0, const Color(0xFF38BDF8)),
    ]) {
      if (e.$3 > 0) {
        PD.text(c, '${e.$1}: ${fmt(e.$2 / e.$3 * 100, 0)} % belum tercerna', Offset(bx, y - 16), size: 10.5, color: PD.ink);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bx, y, bw, 10), const Radius.circular(5)), Paint()..color = Colors.white12);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bx, y, bw * (e.$2 / e.$3).clamp(0.0, 1.0), 10), const Radius.circular(5)), Paint()..color = e.$4);
        y += 40;
      }
    }
  }
}
