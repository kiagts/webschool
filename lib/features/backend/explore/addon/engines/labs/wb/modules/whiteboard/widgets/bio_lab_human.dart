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
    final Rect bg = Offset.zero & s;
    c.drawRect(bg, Paint()..shader = ui.Gradient.linear(bg.topCenter, bg.bottomCenter, const [Color(0xFF1B1620), Color(0xFF131017)]));
    if (choice('view') == 1) {
      _circulation(c, s);
    } else {
      _heart(c, s);
    }
    // monitor EKG kecil di kanan bawah
    final double kk = PD.k(s);
    final double mw = 190 * kk + 30, mh = 64 * kk + 24;
    final Rect mon = Rect.fromLTWH(s.width - mw - 10, s.height - mh - 10, mw, mh);
    c.drawRRect(RRect.fromRectAndRadius(mon, const Radius.circular(10)), Paint()..color = const Color(0xFF06120B).withOpacity(0.92));
    c.drawRRect(
      RRect.fromRectAndRadius(mon, const Radius.circular(10)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF4ADE80).withOpacity(0.25),
    );
    final Paint grid = Paint()
      ..color = const Color(0xFF4ADE80).withOpacity(0.07)
      ..strokeWidth = 1;
    for (double gx = mon.left + 12; gx < mon.right; gx += 12) {
      c.drawLine(Offset(gx, mon.top + 4), Offset(gx, mon.bottom - 4), grid);
    }
    final List<Offset> pts = sEcg.pts;
    if (pts.length > 2) {
      final double tEnd = pts.last.dx, span = 3;
      final Path p = Path();
      bool started = false;
      for (final Offset q in pts) {
        if (q.dx < tEnd - span) continue;
        final Offset sp = Offset(mon.left + 6 + (q.dx - (tEnd - span)) / span * (mon.width - 12), mon.center.dy + mh * 0.18 - q.dy * mh * 0.42);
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
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFF4ADE80),
      );
    }
    PD.text(c, '♥ ${fmt(hr, 0)} bpm', Offset(mon.left + 8, mon.top + 5), size: 10.5, color: const Color(0xFF4ADE80));
  }

  static Paint _st(double w, Color col) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = col;

  static void _vessel(Canvas c, Path p, double w, Color col) {
    c.drawPath(p, _st(w + 3, Color.alphaBlend(Colors.black.withOpacity(0.35), col)));
    c.drawPath(p, _st(w, col));
    c.drawPath(p.shift(Offset(-w * 0.16, -w * 0.1)), _st(w * 0.24, Colors.white.withOpacity(0.28)));
  }

  void _heart(Canvas c, Size s) {
    final double k = math.min(s.width / 420, (s.height - 30) / 480);
    final Offset o = Offset(s.width * 0.45, s.height / 2 + 46 * k);
    Offset tr(Offset p) => o + p * k;
    const Color deox = Color(0xFF5B7FD6), ox = Color(0xFFDE5F62);
    final double ra = 1 + 0.07 * (1 - aSys), va = 1 + 0.09 * (1 - vSys);
    c.save();
    c.translate(o.dx, o.dy);
    c.scale(k);
    final double sq = 1 - 0.035 * vSys;
    c.translate(0, 40);
    c.scale(sq, 1 - 0.02 * vSys);
    c.translate(0, -40);
    // pembuluh di belakang jantung
    _vessel(
      c,
      Path()
        ..moveTo(118, -150)
        ..lineTo(126, -30),
      28,
      const Color(0xFFB8474C),
    );
    _vessel(
      c,
      Path()
        ..moveTo(122, -70)
        ..lineTo(180, -84),
      13,
      const Color(0xFFCF5A5E),
    );
    _vessel(
      c,
      Path()
        ..moveTo(124, -38)
        ..lineTo(182, -30),
      13,
      const Color(0xFFCF5A5E),
    );
    _vessel(
      c,
      Path()
        ..moveTo(-88, -220)
        ..lineTo(-88, -70),
      34,
      deox,
    );
    _vessel(
      c,
      Path()
        ..moveTo(-100, 40)
        ..lineTo(-110, 190),
      30,
      deox,
    );
    // otot jantung (miokardium)
    final Path body = Path()
      ..moveTo(-55, -95)
      ..cubicTo(-130, -110, -168, -40, -150, 10)
      ..cubicTo(-135, 70, -60, 140, 35, 175)
      ..cubicTo(95, 150, 165, 70, 155, -15)
      ..cubicTo(150, -75, 115, -105, 60, -98)
      ..cubicTo(30, -94, -20, -92, -55, -95)
      ..close();
    c.drawPath(body.shift(const Offset(4, 8)), Paint()..color = Colors.black.withOpacity(0.35));
    c.drawPath(body, Paint()..shader = ui.Gradient.radial(const Offset(-40, -40), 260, const [Color(0xFFE08A8F), Color(0xFFB4525C), Color(0xFF7A3040)], const [0, 0.5, 1]));
    c.drawPath(body, _st(2, Colors.black.withOpacity(0.25)));
    // ruang jantung (darah)
    void chamber(Path p, Offset pivot, double sc, Color col) {
      c.save();
      c.translate(pivot.dx, pivot.dy);
      c.scale(sc);
      c.translate(-pivot.dx, -pivot.dy);
      final Rect b = p.getBounds();
      c.drawPath(p, Paint()..shader = ui.Gradient.radial(b.center - Offset(b.width * 0.2, b.height * 0.25), b.longestSide * 0.8, [Color.alphaBlend(Colors.white.withOpacity(0.25), col), col, Color.alphaBlend(Colors.black.withOpacity(0.3), col)], const [0, 0.55, 1]));
      c.drawPath(p, _st(2.5, Colors.black.withOpacity(0.22)));
      c.restore();
    }

    chamber(Path()..addOval(Rect.fromCenter(center: const Offset(-88, -42), width: 96, height: 84)), const Offset(-88, -42), ra, deox);
    chamber(Path()..addOval(Rect.fromCenter(center: const Offset(88, -52), width: 92, height: 70)), const Offset(88, -52), ra, ox);
    chamber(
      Path()
        ..moveTo(-128, 10)
        ..cubicTo(-122, 70, -60, 118, -10, 128)
        ..cubicTo(-22, 90, -24, 40, -20, 12)
        ..close(),
      const Offset(-70, 60),
      va,
      deox,
    );
    chamber(
      Path()
        ..moveTo(22, 12)
        ..lineTo(136, 8)
        ..cubicTo(140, 70, 100, 132, 38, 152)
        ..cubicTo(18, 108, 14, 60, 22, 12)
        ..close(),
      const Offset(75, 70),
      va,
      ox,
    );
    // katup AV: terbuka saat diastol (ujung menunjuk ke bilik)
    final bool avOpen = vSys == 0;
    final Paint leaf = _st(4, const Color(0xFFF7E9E1));
    void av(Offset l, Offset r) {
      final Offset mid = (l + r) / 2;
      if (avOpen) {
        c.drawLine(l, mid + Offset(-8, 24), leaf);
        c.drawLine(r, mid + Offset(8, 24), leaf);
      } else {
        c.drawLine(l, mid + const Offset(-1, 2), leaf);
        c.drawLine(r, mid + const Offset(1, 2), leaf);
      }
    }

    av(const Offset(-124, 8), const Offset(-24, 8));
    av(const Offset(26, 8), const Offset(132, 6));
    // aorta (dari bilik kiri) + cabang lengkung
    final Path aorta = Path()
      ..moveTo(32, -6)
      ..lineTo(20, -150)
      ..cubicTo(20, -238, 118, -238, 118, -150);
    for (final List<Offset> br in const [
      [Offset(42, -208), Offset(36, -256)],
      [Offset(68, -214), Offset(68, -262)],
      [Offset(94, -208), Offset(100, -255)],
    ]) {
      _vessel(
        c,
        Path()
          ..moveTo(br[0].dx, br[0].dy)
          ..lineTo(br[1].dx, br[1].dy),
        9,
        const Color(0xFFCF5A5E),
      );
    }
    _vessel(c, aorta, 32, const Color(0xFFD5585C));
    // arteri pulmonalis (dari bilik kanan), di depan aorta
    final Path pulm = Path()
      ..moveTo(-24, 6)
      ..cubicTo(-32, -50, -12, -95, 8, -122);
    _vessel(c, pulm, 28, const Color(0xFF5F86DE));
    _vessel(
      c,
      Path()
        ..moveTo(8, -122)
        ..lineTo(-62, -150),
      16,
      const Color(0xFF5F86DE),
    );
    _vessel(
      c,
      Path()
        ..moveTo(8, -122)
        ..lineTo(84, -138),
      16,
      const Color(0xFF5F86DE),
    );
    // katup semilunar: terbuka saat sistol bilik
    final double sl = vSys > 0 ? 9 : 1;
    for (final Offset v0 in const [Offset(-26, -2), Offset(30, -14)]) {
      c.drawLine(v0 + const Offset(-11, 0), v0 + Offset(-sl * 0.5, -sl), _st(3, const Color(0xFFF7E9E1)));
      c.drawLine(v0 + const Offset(11, 0), v0 + Offset(sl * 0.5, -sl), _st(3, const Color(0xFFF7E9E1)));
    }
    // aliran darah
    void flow(List<Offset> path, Color col) {
      for (int i = 0; i < 9; i++) {
        final double f = (t * 0.45 * hr / 72 + i / 9) % 1.0;
        final double seg = f * (path.length - 1);
        final int si = seg.floor().clamp(0, path.length - 2);
        final Offset q = Offset.lerp(path[si], path[si + 1], seg - si)!;
        c.drawCircle(q, 5, Paint()..color = Colors.black.withOpacity(0.2));
        c.drawCircle(q, 4, Paint()..color = col);
      }
    }

    flow(const [Offset(-88, -205), Offset(-88, -70), Offset(-88, -30), Offset(-78, 40), Offset(-46, 92), Offset(-26, 30), Offset(-26, -30), Offset(0, -112), Offset(70, -136)], const Color(0xFFB9CCF5));
    flow(const [Offset(178, -82), Offset(112, -56), Offset(84, -40), Offset(80, 40), Offset(70, 108), Offset(40, 60), Offset(30, -20), Offset(21, -140), Offset(60, -214), Offset(116, -164), Offset(124, -50)], const Color(0xFFF6B5B5));
    c.restore();
    // label (teks tetap tajam: digambar di luar skala)
    final double ls = (11 * math.max(k, 0.75)).clamp(9.0, 11.5).toDouble();
    void inside(String txt, Offset p) => PD.text(c, txt, tr(p), size: ls, color: Colors.white, center: true, align: TextAlign.center);
    inside('Serambi\nkanan', const Offset(-88, -42));
    inside('Serambi\nkiri', const Offset(88, -52));
    inside('Bilik\nkanan', const Offset(-62, 70));
    inside('Bilik\nkiri', const Offset(80, 80));
    PD.text(c, 'Aorta', tr(const Offset(68, -280)), size: ls - 0.5, color: const Color(0xFFF6B5B5), center: true);
    PD.text(c, 'Vena kava atas', tr(const Offset(-88, -236)), size: ls - 0.5, color: const Color(0xFFB9CCF5), center: true);
    PD.text(c, 'Vena kava bawah', tr(const Offset(-110, 206)), size: ls - 0.5, color: const Color(0xFFB9CCF5), center: true);
    PD.text(c, 'Arteri pulmonalis', tr(const Offset(-64, -168)), size: ls - 0.5, color: const Color(0xFFB9CCF5), center: true);
    PD.text(c, 'Vena pulmonalis', tr(const Offset(150, -108)), size: ls - 0.5, color: const Color(0xFFF6B5B5), center: true);
    PD.pillLeft(c, vSys > 0 ? 'Sistol bilik: katup AV menutup ("lub")' : (aSys > 0 ? 'Sistol serambi: darah didorong ke bilik' : 'Diastol: bilik terisi, katup semilunar menutup ("dub")'), const Offset(12, 12), color: PD.amber, maxWidth: s.width * 0.62);
  }

  static Path _heartIcon(Offset o, double r) => Path()
    ..moveTo(o.dx, o.dy + r * 0.95)
    ..cubicTo(o.dx - r * 1.35, o.dy + r * 0.1, o.dx - r * 0.95, o.dy - r * 0.95, o.dx, o.dy - r * 0.35)
    ..cubicTo(o.dx + r * 0.95, o.dy - r * 0.95, o.dx + r * 1.35, o.dy + r * 0.1, o.dx, o.dy + r * 0.95)
    ..close();

  void _circulation(Canvas c, Size s) {
    final double kk = PD.k(s);
    final double cx = s.width * 0.44;
    final Offset heart = Offset(cx, s.height * 0.5);
    final double lw = math.min(230 * kk + 20, s.width * 0.6);
    final Rect lungs = Rect.fromCenter(center: Offset(cx, PD.safeTop + 26 * kk + 6), width: lw, height: 54 * kk + 14);
    final Rect body = Rect.fromCenter(center: Offset(cx, s.height - 46 * kk - 20), width: math.min(290 * kk + 30, s.width * 0.62), height: 52 * kk + 14);
    // paru-paru: dua lobus + trakea
    c.drawLine(lungs.topCenter - const Offset(0, 10), lungs.center, _st(5, const Color(0xFFE5D3D6)));
    for (final double dir in <double>[-1, 1]) {
      final Rect lobe = Rect.fromCenter(center: lungs.center + Offset(dir * lungs.width * 0.25, 2), width: lungs.width * 0.44, height: lungs.height);
      c.drawOval(lobe, Paint()..shader = ui.Gradient.radial(lobe.center - Offset(lobe.width * 0.15, lobe.height * 0.25), lobe.longestSide * 0.7, const [Color(0xFFF6C6CF), Color(0xFFD98292)]));
    }
    PD.text(c, 'Paru-paru: O₂ masuk, CO₂ keluar', Offset(cx, lungs.bottom + 10), size: 10, color: const Color(0xFFF6C6CF), center: true);
    // jaringan kapiler tubuh
    c.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(16)), Paint()..color = const Color(0xFFFDE68A).withOpacity(0.12));
    for (int i = 0; i < 3; i++) {
      final Path cap = Path();
      final double yy = body.top + body.height * (0.3 + 0.2 * i);
      for (double xx = body.left + 12; xx <= body.right - 12; xx += 4) {
        final double yv = yy + math.sin(xx * 0.09 + i * 1.7) * 4;
        if (xx == body.left + 12) {
          cap.moveTo(xx, yv);
        } else {
          cap.lineTo(xx, yv);
        }
      }
      c.drawPath(
        cap,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..shader = ui.Gradient.linear(body.centerRight, body.centerLeft, const [Color(0xFFDE5F62), Color(0xFF5B7FD6)]),
      );
    }
    PD.text(c, 'Kapiler tubuh: O₂ ke sel', Offset(cx, body.top - 10), size: 10, color: const Color(0xFFFDE68A), center: true);
    // pembuluh + darah mengalir
    final double w = 110 * kk + 20;
    final Offset hu = Offset(18 * kk + 4, 34 * kk + 8);
    final List<(List<Offset>, Color, String)> loops = [
      ([heart + Offset(-hu.dx, -hu.dy), Offset(cx - w, heart.dy - 60 * kk), Offset(lungs.left + lungs.width * 0.2, lungs.bottom - 4)], const Color(0xFF5B7FD6), 'arteri pulmonalis'),
      ([Offset(lungs.right - lungs.width * 0.2, lungs.bottom - 4), Offset(cx + w, heart.dy - 60 * kk), heart + Offset(hu.dx, -hu.dy)], const Color(0xFFDE5F62), 'vena pulmonalis'),
      ([heart + Offset(hu.dx, hu.dy), Offset(cx + w * 1.35, heart.dy + 70 * kk), Offset(body.right - 24, body.top + 4)], const Color(0xFFDE5F62), 'aorta'),
      ([Offset(body.left + 24, body.top + 4), Offset(cx - w * 1.35, heart.dy + 70 * kk), heart + Offset(-hu.dx, hu.dy)], const Color(0xFF5B7FD6), 'vena kava'),
    ];
    for (final l in loops) {
      final List<Offset> p = l.$1;
      final Path path = Path()
        ..moveTo(p[0].dx, p[0].dy)
        ..quadraticBezierTo(p[1].dx, p[1].dy, p[2].dx, p[2].dy);
      _vessel(c, path, 7 * kk + 2, l.$2.withOpacity(0.85));
      for (int i = 0; i < 5; i++) {
        final double f = (t * hr / 72 * 0.4 + i / 5) % 1.0;
        final Offset q = Offset(
          (1 - f) * (1 - f) * p[0].dx + 2 * (1 - f) * f * p[1].dx + f * f * p[2].dx,
          (1 - f) * (1 - f) * p[0].dy + 2 * (1 - f) * f * p[1].dy + f * f * p[2].dy,
        );
        c.drawCircle(q, 3.2 * kk + 1, Paint()..color = Color.alphaBlend(Colors.white.withOpacity(0.45), l.$2));
      }
      final Offset mid = Offset(0.25 * p[0].dx + 0.5 * p[1].dx + 0.25 * p[2].dx, 0.25 * p[0].dy + 0.5 * p[1].dy + 0.25 * p[2].dy);
      PD.text(c, l.$3, mid + Offset(mid.dx < cx ? -6 : 6, -12), size: 9.5, color: Color.alphaBlend(Colors.white.withOpacity(0.35), l.$2), center: true);
    }
    // jantung
    final double hr0 = (34 * kk + 10) * (1 - 0.08 * vSys);
    final Path hp = _heartIcon(heart, hr0);
    c.drawPath(hp.shift(const Offset(2, 4)), Paint()..color = Colors.black.withOpacity(0.35));
    c.drawPath(hp, Paint()..shader = ui.Gradient.radial(heart - Offset(hr0 * 0.4, hr0 * 0.4), hr0 * 1.6, const [Color(0xFFE08A8F), Color(0xFFB4525C), Color(0xFF7A3040)], const [0, 0.5, 1]));
    PD.text(c, 'Jantung', heart + Offset(0, -hr0 * 0.05), size: 10, color: Colors.white, center: true);
    PD.pillLeft(c, 'Peredaran ganda: kecil + besar', const Offset(12, 12), color: PD.amber);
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

  static Paint _sp(double w, Color col) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = col;

  /// Pohon bronkus sederhana (rekursif) di dalam paru.
  static void _bronchi(Canvas c, Offset a, double ang, double len, int depth, Paint p) {
    if (depth == 0 || len < 4) return;
    final Offset b = a + Offset(math.cos(ang), math.sin(ang)) * len;
    c.drawLine(a, b, p..strokeWidth = math.max(1.0, depth * 1.3));
    _bronchi(c, b, ang - 0.45, len * 0.68, depth - 1, p);
    _bronchi(c, b, ang + 0.4, len * 0.68, depth - 1, p);
  }

  @override
  void paint(Canvas c, Size s) {
    final Rect bg = Offset.zero & s;
    c.drawRect(bg, Paint()..shader = ui.Gradient.linear(bg.topCenter, bg.bottomCenter, const [Color(0xFF181C26), Color(0xFF11141B)]));
    final bool wide = s.width >= 560;
    final double chestW = wide ? s.width * 0.56 : s.width * 0.62;
    final double k = math.min(chestW / 300, (s.height - 24) / 420);
    final Offset o = Offset(chestW / 2 + 4, s.height / 2 + 14 * k);
    final bool chest = choice('type') == 1;
    final double f = fill;
    c.save();
    c.translate(o.dx, o.dy);
    c.scale(k);
    // rongga dada
    final double ex = chest ? 1 + 0.07 * f : 1.0;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(0, -10), width: 260 * ex, height: 300), const Radius.circular(70)), Paint()..color = const Color(0xFF2A2533));
    // trakea + cincin tulang rawan
    c.drawLine(const Offset(0, -205), const Offset(0, -92), _sp(15, const Color(0xFFE9D9D3)));
    for (double yy = -198; yy < -96; yy += 9) {
      c.drawLine(Offset(-7, yy), Offset(7, yy), _sp(1.4, const Color(0xFFBFA9A2)));
    }
    // paru-paru (mengembang sesuai volume)
    final double sx = (chest ? 0.92 + 0.12 * f : 0.94 + 0.06 * f), sy = chest ? 0.95 + 0.06 * f : 0.9 + 0.16 * f;
    for (final double dir in <double>[-1, 1]) {
      c.save();
      c.translate(dir * 62, -40);
      c.scale(sx, sy);
      c.translate(-dir * 62, 40);
      final Path lung = Path()
        ..moveTo(dir * 18, -112)
        ..cubicTo(dir * 62, -124, dir * 112, -72, dir * 114, 0)
        ..cubicTo(dir * 116, 60, dir * 102, 98, dir * 62, 104);
      if (dir < 0) {
        lung
          ..cubicTo(-40, 104, -22, 84, -18, 40)
          ..lineTo(-14, -60);
      } else {
        lung
          ..cubicTo(40, 104, 30, 88, 36, 62)
          ..cubicTo(42, 40, 22, 32, 16, 12)
          ..lineTo(14, -60);
      }
      lung.close();
      final Rect b = lung.getBounds();
      c.drawPath(lung.shift(const Offset(3, 5)), Paint()..color = Colors.black.withOpacity(0.3));
      c.drawPath(lung, Paint()..shader = ui.Gradient.radial(b.center - Offset(dir * b.width * 0.1, b.height * 0.25), b.longestSide * 0.75, const [Color(0xFFF7C9D0), Color(0xFFE08A98), Color(0xFFA9505F)], const [0, 0.55, 1]));
      c.save();
      c.clipPath(lung);
      _bronchi(c, Offset(dir * 22, -66), dir < 0 ? math.pi * 0.62 : math.pi * 0.38, 46, 5, _sp(2, const Color(0xFFF9E4E6).withOpacity(0.55)));
      c.restore();
      c.drawPath(lung, _sp(1.5, Colors.black.withOpacity(0.2)));
      c.restore();
    }
    // bronkus utama
    c.drawLine(const Offset(0, -92), const Offset(-30, -66), _sp(10, const Color(0xFFE9D9D3)));
    c.drawLine(const Offset(0, -92), const Offset(30, -66), _sp(10, const Color(0xFFE9D9D3)));
    // tulang rusuk (di depan, transparan)
    for (int i = 0; i < 6; i++) {
      final double yy = -112 + i * 36 - (chest ? 10 * f * (1 - i / 6) : 0);
      for (final double dir in <double>[-1, 1]) {
        final Path rib = Path()
          ..moveTo(dir * 10, yy)
          ..quadraticBezierTo(dir * 128 * ex, yy - 12, dir * 118 * ex, yy + 30);
        c.drawPath(rib, _sp(6, const Color(0xFFEDE6D8).withOpacity(0.32)));
      }
    }
    c.drawLine(const Offset(0, -118), const Offset(0, 80), _sp(9, const Color(0xFFEDE6D8).withOpacity(0.28)));
    // diafragma: kubah, mendatar saat inspirasi
    final double dome = chest ? 64 : 72 - 54 * f;
    final Path dia = Path()
      ..moveTo(-124, 118)
      ..quadraticBezierTo(0, 118 - dome * 1.6, 124, 118);
    c.drawPath(dia, _sp(10, const Color(0xFFD9826A)));
    c.drawPath(dia.shift(const Offset(0, -3)), _sp(2, const Color(0xFFF3B9A6).withOpacity(0.6)));
    // aliran udara di trakea
    for (int i = 0; i < 4; i++) {
      final double ph = (t * 1.1 + i / 4) % 1.0;
      final double yy = inhaling ? -230 + ph * 130 : -100 - ph * 130;
      c.drawCircle(Offset(0, yy), 3.2, Paint()..color = (inhaling ? const Color(0xFFBFDBFE) : const Color(0xFFD1D5DB)).withOpacity(0.9 * (1 - (ph - 0.5).abs())));
    }
    c.restore();
    PD.text(c, 'diafragma', o + Offset(0, 132 * k), size: 10, color: const Color(0xFFF3B9A6), center: true);
    PD.text(c, 'trakea', o + Offset(26 * k + 8, -190 * k), size: 10, color: PD.dim);
    PD.pillLeft(c, inhaling ? 'Inspirasi: udara masuk' : 'Ekspirasi: udara keluar', const Offset(12, 12), color: inhaling ? PD.cyan : PD.dim);
    // kartu perbesaran alveolus
    final double cw = s.width - chestW - 22;
    final Rect card = Rect.fromLTWH(chestW + 10, PD.safeTop, cw, math.min(s.height * 0.5, cw * 1.05));
    c.drawRRect(RRect.fromRectAndRadius(card, const Radius.circular(14)), Paint()..color = const Color(0xFF0B1120).withOpacity(0.6));
    PD.text(c, 'Alveolus', Offset(card.left + 10, card.top + 8), size: 10.5, color: PD.dim);
    final Offset al = card.center + Offset(0, card.height * 0.02);
    final double ar = math.min(card.width, card.height) * 0.17;
    final List<Offset> sacs = [al + Offset(-ar * 0.9, -ar * 0.4), al + Offset(ar * 0.9, -ar * 0.4), al + Offset(0, -ar * 1.1), al + Offset(-ar * 0.5, ar * 0.6), al + Offset(ar * 0.5, ar * 0.6)];
    // kapiler melingkupi kantong udara
    final Path cap = Path()
      ..moveTo(card.left + 10, al.dy + ar * 1.6)
      ..cubicTo(al.dx - ar * 2.2, al.dy - ar * 0.4, al.dx + ar * 2.2, al.dy - ar * 0.4, card.right - 10, al.dy + ar * 1.6);
    c.drawPath(
      cap,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ar * 0.45
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(Offset(card.left, 0), Offset(card.right, 0), const [Color(0xFF5B7FD6), Color(0xFFDE5F62)]),
    );
    final double breathe = 1 + 0.08 * f;
    for (final Offset sc in sacs) {
      c.drawCircle(sc, ar * 0.62 * breathe, Paint()..shader = ui.Gradient.radial(sc - Offset(ar * 0.2, ar * 0.2), ar * 0.8, const [Color(0xFFFCE4E8), Color(0xFFE9A3AF)]));
      c.drawCircle(sc, ar * 0.62 * breathe, _sp(1, Colors.black.withOpacity(0.15)));
    }
    for (int i = 0; i < 4; i++) {
      final double ph = (t * 0.7 + i / 4) % 1.0;
      c.drawCircle(Offset.lerp(sacs[i % 5], al + Offset(-ar * 0.6 + i * ar * 0.4, ar * 1.35), ph)!, 3, Paint()..color = const Color(0xFF93C5FD));
      c.drawCircle(Offset.lerp(al + Offset(ar * 0.6 - i * ar * 0.3, ar * 1.35), sacs[(i + 2) % 5], ph)!, 3, Paint()..color = const Color(0xFFC7CDD6));
    }
    PD.text(c, 'O₂ → darah', Offset(card.left + 10, card.bottom - 32), size: 9.5, color: const Color(0xFF93C5FD));
    PD.text(c, 'CO₂ → udara', Offset(card.left + 10, card.bottom - 18), size: 9.5, color: const Color(0xFFC7CDD6));
    final double dr = 26 * PD.k(s) + 8;
    PD.dial(c, Offset(card.center.dx, math.min(card.bottom + dr + 14, s.height - dr - 16)), dr, vol, 0, 6.5, label: 'volume', unit: 'L', color: PD.cyan);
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
    final Rect bg = Offset.zero & s;
    c.drawRect(bg, Paint()..shader = ui.Gradient.linear(bg.topCenter, bg.bottomCenter, const [Color(0xFF141826), Color(0xFF0C0F18)]));
    final double kk = PD.k(s);
    final double y = s.height * 0.36;
    final double sr = 26 * kk + 8;
    final Offset soma = Offset(math.max(sr + 60 * kk + 20, s.width * 0.13), y);
    final double x0 = soma.dx + sr + 18 * kk + 6, x1 = s.width * 0.8;
    Paint st(double w, Color col) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..color = col;
    // dendrit bercabang
    for (int i = 0; i < 7; i++) {
      final double a = math.pi * 0.6 + i / 6 * math.pi * 0.8;
      final Offset e1 = soma + Offset(math.cos(a), math.sin(a)) * (sr + 34 * kk + 8);
      final Offset ctrl = soma + Offset(math.cos(a + 0.25), math.sin(a + 0.25)) * (sr + 14);
      c.drawPath(
        Path()
          ..moveTo(soma.dx, soma.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, e1.dx, e1.dy),
        st(4 * kk + 1, const Color(0xFFA592E8)),
      );
      for (final double da in <double>[-0.45, 0.4]) {
        final Offset e2 = e1 + Offset(math.cos(a + da), math.sin(a + da)) * (16 * kk + 6);
        c.drawLine(e1, e2, st(2, const Color(0xFFA592E8)));
      }
    }
    // badan sel (bentuk organik) + inti
    final Path cell = Path();
    for (int i = 0; i <= 60; i++) {
      final double a = i / 60 * math.pi * 2;
      final double r = sr * (1 + 0.12 * math.sin(a * 5 + 0.6));
      final Offset q = soma + Offset(math.cos(a), math.sin(a)) * r;
      if (i == 0) {
        cell.moveTo(q.dx, q.dy);
      } else {
        cell.lineTo(q.dx, q.dy);
      }
    }
    cell.close();
    c.drawPath(cell, Paint()..shader = ui.Gradient.radial(soma - Offset(sr * 0.3, sr * 0.3), sr * 1.4, const [Color(0xFFB8A6F2), Color(0xFF7A62D0)]));
    c.drawCircle(soma, sr * 0.4, Paint()..color = const Color(0xFF4A3592));
    c.drawCircle(soma + Offset(sr * 0.1, -sr * 0.08), sr * 0.12, Paint()..color = const Color(0xFF2B1D63));
    PD.text(c, 'badan sel', soma + Offset(0, sr + 16), size: 9.5, center: true, color: PD.dim);
    // bukit akson + akson
    c.drawPath(
      Path()
        ..moveTo(soma.dx + sr * 0.8, y - sr * 0.35)
        ..quadraticBezierTo(x0 - 6, y - 4, x0, y - 3)
        ..lineTo(x0, y + 3)
        ..quadraticBezierTo(x0 - 6, y + 4, soma.dx + sr * 0.8, y + sr * 0.35)
        ..close(),
      Paint()..color = const Color(0xFF9C87E6),
    );
    c.drawLine(Offset(x0, y), Offset(x1, y), st(6, const Color(0xFFC3B6F5)));
    c.drawLine(Offset(x0, y - 1.5), Offset(x1, y - 1.5), st(1.2, Colors.white.withOpacity(0.35)));
    const int nSeg = 8;
    final double segW = (x1 - x0) / nSeg;
    if (myelinated) {
      for (int i = 0; i < nSeg; i++) {
        final Rect r = Rect.fromLTWH(x0 + i * segW + 4, y - 11 * kk - 3, segW - 8, 22 * kk + 6);
        c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.height / 2)), Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, const [Color(0xFFFFF6DD), Color(0xFFF0D9A0), Color(0xFFC9A766)], const [0, 0.5, 1]));
        c.drawCircle(Offset(r.center.dx, r.bottom - r.height * 0.28), 2, Paint()..color = const Color(0xFF9C7A3C));
      }
      PD.text(c, 'selubung mielin', Offset((x0 + x1) / 2, y - 22 * kk - 14), size: 9.5, center: true, color: const Color(0xFFF0D9A0));
      PD.text(c, 'nodus Ranvier', Offset(x0 + segW, y + 14 * kk + 12), size: 9, center: true, color: PD.dim);
    }
    // impuls
    for (final double sp in spikes) {
      double xx = x0 + sp * (x1 - x0);
      if (myelinated) xx = x0 + ((xx - x0) / segW).round() * segW;
      final double gr = 16 * kk + 6;
      c.drawCircle(Offset(xx, y), gr, Paint()..shader = ui.Gradient.radial(Offset(xx, y), gr, const [Color(0xCCFDE047), Color(0x00FDE047)]));
      PD.text(c, '+ +', Offset(xx, y - gr - 6), size: 9.5, center: true, color: const Color(0xFFFDE68A));
    }
    // elektroda kaca
    final double rx = (x0 + x1) / 2;
    c.drawPath(
      Path()
        ..moveTo(rx - 4, y - 50 * kk - 16)
        ..lineTo(rx + 4, y - 50 * kk - 16)
        ..lineTo(rx + 0.6, y - 6)
        ..lineTo(rx - 0.6, y - 6)
        ..close(),
      Paint()..color = Colors.white.withOpacity(0.55),
    );
    PD.text(c, 'elektroda', Offset(rx + 8, y - 50 * kk - 20), size: 9, color: PD.dim);
    // ujung akson bercabang + sinapsis
    final Offset term = Offset(x1 + 10, y);
    final List<Offset> boutons = [term + Offset(18 * kk + 6, -14 * kk - 4), term + Offset(22 * kk + 8, 0), term + Offset(18 * kk + 6, 14 * kk + 4)];
    for (final Offset b in boutons) {
      c.drawLine(Offset(x1, y), b, st(3, const Color(0xFFC3B6F5)));
    }
    final double brad = 7 * kk + 3;
    for (final Offset b in boutons) {
      c.drawCircle(b, brad, Paint()..shader = ui.Gradient.radial(b - Offset(brad * 0.3, brad * 0.3), brad * 1.3, const [Color(0xFFB8A6F2), Color(0xFF7A62D0)]));
      for (int i = 0; i < 3; i++) {
        final double f = _syn > 0 ? 1 - _syn : 0;
        c.drawCircle(b + Offset(brad * 0.3 + f * (brad + 8), (i - 1) * brad * 0.45), 1.6, Paint()..color = const Color(0xFFFDE047).withOpacity(_syn > 0 ? 1 : 0.5));
      }
    }
    // membran pascasinapsis
    final double px = term.dx + 22 * kk + 8 + brad + 7;
    final Rect post = Rect.fromLTWH(px, y - 34 * kk - 8, math.min(22.0, s.width - px - 4), 68 * kk + 16);
    c.drawRRect(RRect.fromRectAndCorners(post, topRight: const Radius.circular(10), bottomRight: const Radius.circular(10)), Paint()..shader = ui.Gradient.linear(post.centerLeft, post.centerRight, const [Color(0xFF3FC1B0), Color(0xFF1C7F75)]));
    PD.text(c, 'sinapsis', Offset(term.dx + 14, post.bottom + 10), size: 9.5, center: true, color: PD.dim);
    // osiloskop
    final Rect osc = Rect.fromLTWH(s.width * 0.05, s.height * 0.6, s.width * 0.9, s.height * 0.36);
    c.drawRRect(RRect.fromRectAndRadius(osc, const Radius.circular(12)), Paint()..color = const Color(0xFF06120B).withOpacity(0.92));
    final Paint grid = Paint()
      ..color = const Color(0xFF4ADE80).withOpacity(0.06)
      ..strokeWidth = 1;
    for (double gx = osc.left + 50; gx < osc.right; gx += 24) {
      c.drawLine(Offset(gx, osc.top + 4), Offset(gx, osc.bottom - 4), grid);
    }
    double yOf(double mv) => osc.bottom - 6 - (mv + 90) / 140 * (osc.height - 12);
    for (final double mv in [-70.0, -55.0, 0.0, 40.0]) {
      PD.dashLine(
        c,
        Offset(osc.left + 46, yOf(mv)),
        Offset(osc.right - 6, yOf(mv)),
        Paint()
          ..color = mv == -55 ? const Color(0xFFF87171).withOpacity(0.6) : Colors.white.withOpacity(0.12)
          ..strokeWidth = 1,
      );
      PD.text(c, '${fmt(mv, 0)}', Offset(osc.left + 8, yOf(mv) - 6), size: 9, color: mv == -55 ? const Color(0xFFF87171) : PD.dim);
    }
    PD.text(c, 'mV', Offset(osc.left + 8, osc.top + 6), size: 9, color: PD.dim);
    final List<Offset> pts = sV.pts;
    if (pts.length > 2) {
      final double tEnd = pts.last.dx;
      const double span = 3;
      final Path p = Path();
      bool started = false;
      for (final Offset q in pts) {
        if (q.dx < tEnd - span) continue;
        final Offset sp = Offset(osc.left + 50 + (q.dx - (tEnd - span)) / span * (osc.width - 56), yOf(q.dy));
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
          ..strokeWidth = 4
          ..color = const Color(0xFF4ADE80).withOpacity(0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFF4ADE80),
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

  // ------------------------------------------------------------------ gambar
  // Koordinat desain (y ke bawah): tubuh ±110 × −254…212, label di tepi ±200.
  static const List<Offset> _mouth = [Offset(0, -196), Offset(0, -184)];
  static const List<Offset> _eso = [Offset(0, -184), Offset(3, -150), Offset(8, -112), Offset(16, -80)];
  static const List<Offset> _stomach = [Offset(16, -80), Offset(40, -86), Offset(62, -68), Offset(64, -40), Offset(46, -18), Offset(18, -12), Offset(-2, -16)];
  static const List<Offset> _small = [
    Offset(-2, -16), Offset(-18, -6), Offset(-22, 12), Offset(-10, 30), Offset(26, 38), Offset(40, 48), Offset(28, 58), Offset(-28, 58), Offset(-40, 69), //
    Offset(-28, 80), Offset(28, 80), Offset(40, 91), Offset(28, 102), Offset(-28, 102), Offset(-40, 113), Offset(-28, 124), Offset(-46, 132), Offset(-58, 134),
  ];
  static const List<Offset> _colon = [
    Offset(-58, 134), Offset(-67, 120), Offset(-69, 70), Offset(-67, 30), Offset(-56, 18), Offset(-20, 22), Offset(20, 22), Offset(54, 14), //
    Offset(68, 26), Offset(70, 70), Offset(68, 120), Offset(56, 142), Offset(30, 150), Offset(8, 152), Offset(2, 162),
  ];
  static const List<Offset> _anus = [Offset(2, 162), Offset(0, 184)];
  static const List<Offset> _liver = [Offset(-100, -86), Offset(-52, -100), Offset(-6, -98), Offset(16, -92), Offset(0, -74), Offset(-34, -52), Offset(-74, -40), Offset(-102, -50)];
  static const List<Offset> _pancreas = [Offset(-6, 4), Offset(20, 2), Offset(44, -2), Offset(64, -8)];

  List<List<Offset>>? _lines;

  /// Garis tengah tiap organ (halus) — juga dipakai untuk jalur bolus.
  List<List<Offset>> get _organLines => _lines ??= [
    _spline(_mouth, per: 4),
    _spline(_eso),
    _spline(_stomach),
    _spline(_small, per: 8),
    _spline(_colon, per: 8),
    _spline(_anus, per: 4),
  ];

  static List<Offset> _spline(List<Offset> p, {int per = 10}) {
    final List<Offset> out = <Offset>[];
    for (int i = 0; i < p.length - 1; i++) {
      final Offset p0 = p[math.max(i - 1, 0)], p1 = p[i], p2 = p[i + 1], p3 = p[math.min(i + 2, p.length - 1)];
      for (int j = 0; j < per; j++) {
        final double t = j / per, t2 = t * t, t3 = t2 * t;
        out.add((p1 * 2.0 + (p2 - p0) * t + (p0 * 2.0 - p1 * 5.0 + p2 * 4.0 - p3) * t2 + (p1 * 3.0 - p0 - p2 * 3.0 + p3) * t3) * 0.5);
      }
    }
    out.add(p.last);
    return out;
  }

  static Offset _along(List<Offset> pts, double f) {
    if (pts.length < 2) return pts.first;
    double total = 0;
    for (int i = 1; i < pts.length; i++) {
      total += (pts[i] - pts[i - 1]).distance;
    }
    double want = f.clamp(0.0, 1.0) * total;
    for (int i = 1; i < pts.length; i++) {
      final double d = (pts[i] - pts[i - 1]).distance;
      if (want <= d || i == pts.length - 1) return Offset.lerp(pts[i - 1], pts[i], d == 0 ? 0 : (want / d).clamp(0.0, 1.0))!;
      want -= d;
    }
    return pts.last;
  }

  static Path _open(List<Offset> pts, Offset Function(Offset) tr) {
    final Path p = Path();
    for (int i = 0; i < pts.length; i++) {
      final Offset q = tr(pts[i]);
      if (i == 0) {
        p.moveTo(q.dx, q.dy);
      } else {
        p.lineTo(q.dx, q.dy);
      }
    }
    return p;
  }

  static Path _closed(List<Offset> pts, Offset Function(Offset) tr) {
    final List<Offset> loop = _spline([...pts, pts.first, pts[1]], per: 8);
    return _open(loop.sublist(0, loop.length - 8), tr)..close();
  }

  /// Kantong dengan lebar berubah sepanjang garis tengah (lambung).
  static Path _bag(List<Offset> c, double Function(double t) w, Offset Function(Offset) tr, double k) {
    final List<Offset> l = <Offset>[], r = <Offset>[];
    for (int i = 0; i < c.length; i++) {
      Offset d = c[math.min(i + 1, c.length - 1)] - c[math.max(i - 1, 0)];
      final double len = d.distance;
      d = len == 0 ? const Offset(1, 0) : d / len;
      final Offset n = Offset(-d.dy, d.dx);
      final double h = w(i / (c.length - 1)) / 2;
      l.add(tr(c[i] + n * h));
      r.add(tr(c[i] - n * h));
    }
    final Path p = Path()..moveTo(l.first.dx, l.first.dy);
    for (final Offset q in l.skip(1)) {
      p.lineTo(q.dx, q.dy);
    }
    for (final Offset q in r.reversed) {
      p.lineTo(q.dx, q.dy);
    }
    return p..close();
  }

  /// Saluran bulat: tepi gelap, isi, kilau.
  static void _tube(Canvas c, Path p, double w, Color base, double k, {bool hot = false}) {
    final Color edge = Color.alphaBlend(Colors.black.withOpacity(0.35), base);
    final Color light = Color.alphaBlend(Colors.white.withOpacity(0.45), base);
    Paint st(double width, Color col) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = col;
    if (hot) c.drawPath(p, st(w + 9 * k, PD.amber.withOpacity(0.18)));
    c.drawPath(p, st(w + 2.2 * k, edge));
    c.drawPath(p, st(w, base));
    c.drawPath(p.shift(Offset(-w * 0.14, -w * 0.16)), st(w * 0.28, light.withOpacity(0.45)));
  }

  static void _label(Canvas c, String text, Offset at, {required bool right, required Color color, double size = 10.5}) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.w500),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(right ? at.dx : at.dx - tp.width, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas c, Size s) {
    final Rect bg = Offset.zero & s;
    c.drawRect(bg, Paint()..shader = ui.Gradient.linear(bg.topCenter, bg.bottomCenter, const [Color(0xFF1B1622), Color(0xFF141019)]));

    final bool wide = s.width >= 560;
    final double fw = wide ? s.width * 0.58 : s.width;
    final double k = math.min(fw / 460, (s.height - 24) / 480);
    final Offset o = Offset(fw / 2, s.height / 2 + 21 * k);
    Offset tr(Offset p) => o + p * k;
    final int act = finished ? -1 : organ;
    final List<List<Offset>> lines = _organLines;
    Color dimIf(int i, Color col) => act < 0 || i == act ? col : Color.alphaBlend(const Color(0xFF1B1622).withOpacity(0.28), col);

    // --- siluet tubuh
    final Path body = Path()
      ..moveTo(-16 * k + o.dx, -178 * k + o.dy)
      ..lineTo(-16 * k + o.dx, -158 * k + o.dy)
      ..cubicTo(-62 * k + o.dx, -156 * k + o.dy, -104 * k + o.dx, -150 * k + o.dy, -110 * k + o.dx, -116 * k + o.dy)
      ..cubicTo(-114 * k + o.dx, -60 * k + o.dy, -96 * k + o.dx, -6 * k + o.dy, -94 * k + o.dx, 40 * k + o.dy)
      ..cubicTo(-92 * k + o.dx, 96 * k + o.dy, -112 * k + o.dx, 140 * k + o.dy, -100 * k + o.dx, 192 * k + o.dy)
      ..quadraticBezierTo(-56 * k + o.dx, 212 * k + o.dy, o.dx, 212 * k + o.dy)
      ..quadraticBezierTo(56 * k + o.dx, 212 * k + o.dy, 100 * k + o.dx, 192 * k + o.dy)
      ..cubicTo(112 * k + o.dx, 140 * k + o.dy, 92 * k + o.dx, 96 * k + o.dy, 94 * k + o.dx, 40 * k + o.dy)
      ..cubicTo(96 * k + o.dx, -6 * k + o.dy, 114 * k + o.dx, -60 * k + o.dy, 110 * k + o.dx, -116 * k + o.dy)
      ..cubicTo(104 * k + o.dx, -150 * k + o.dy, 62 * k + o.dx, -156 * k + o.dy, 16 * k + o.dx, -158 * k + o.dy)
      ..lineTo(16 * k + o.dx, -178 * k + o.dy)
      ..close();
    final Paint skin = Paint()..shader = ui.Gradient.linear(tr(const Offset(-110, 0)), tr(const Offset(110, 0)), const [Color(0xFF3A2C36), Color(0xFF4A3743), Color(0xFF3A2C36)], const [0, 0.5, 1]);
    c.drawPath(body, skin);
    c.drawCircle(tr(const Offset(0, -214)), 40 * k, skin);
    final Paint outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFF6B5262).withOpacity(0.6);
    c.drawPath(body, outline);
    c.drawCircle(tr(const Offset(0, -214)), 40 * k, outline);
    // rongga mulut
    c.drawOval(Rect.fromCenter(center: tr(const Offset(0, -192)), width: 18 * k, height: 7 * k), Paint()..color = dimIf(0, const Color(0xFFE38B98)));

    // --- usus halus (di belakang usus besar melintang)
    _tube(c, _open(lines[3], tr), 9 * k, dimIf(3, const Color(0xFFF4B38E)), k, hot: act == 3);
    // --- usus besar + haustra
    final Path colon = _open(lines[4], tr);
    _tube(c, colon, 16 * k, dimIf(4, const Color(0xFFC08A5E)), k, hot: act == 4);
    final List<Offset> cl = lines[4];
    final Paint hau = Paint()
      ..strokeWidth = 1.1
      ..color = Colors.black.withOpacity(0.22);
    for (int i = 4; i < cl.length - 6; i += 4) {
      Offset d = cl[i + 1] - cl[i - 1];
      d = d / math.max(0.001, d.distance);
      final Offset n = Offset(-d.dy, d.dx) * 7.0;
      c.drawLine(tr(cl[i] + n), tr(cl[i] - n), hau);
    }
    // usus buntu
    c.drawLine(
      tr(const Offset(-60, 140)),
      tr(const Offset(-54, 156)),
      Paint()
        ..strokeWidth = 4 * k
        ..strokeCap = StrokeCap.round
        ..color = dimIf(4, const Color(0xFFB07A50)),
    );
    // --- pankreas
    _tube(c, _open(_spline(_pancreas), tr), 9 * k, dimIf(3, const Color(0xFFEBC77E)), k);
    // --- lambung (bergolak saat aktif)
    final double ph = t * 18;
    final Path stomach = _bag(
      lines[2],
      (u) {
        final double base = 10 + 30 * math.pow(math.sin(math.pi * (u * 1.12).clamp(0.0, 1.0)), 0.8).toDouble();
        return act == 2 ? base * (1 + 0.06 * math.sin(ph - u * 9)) : base;
      },
      tr,
      k,
    );
    final Color stc = dimIf(2, const Color(0xFFE58FA6));
    if (act == 2) {
      c.drawPath(
        stomach,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9 * k
          ..strokeJoin = StrokeJoin.round
          ..color = PD.amber.withOpacity(0.18),
      );
    }
    final Rect sb = stomach.getBounds();
    c.drawPath(stomach, Paint()..shader = ui.Gradient.radial(sb.center - Offset(sb.width * 0.15, sb.height * 0.2), sb.longestSide * 0.7, [Color.alphaBlend(Colors.white.withOpacity(0.25), stc), stc, Color.alphaBlend(Colors.black.withOpacity(0.25), stc)], const [0, 0.55, 1]));
    c.drawPath(
      stomach,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * k
        ..color = Colors.black.withOpacity(0.3),
    );
    // lipatan dinding lambung (rugae)
    final Paint rug = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = Colors.black.withOpacity(0.16);
    for (int i = 0; i < 4; i++) {
      final Offset a = _along(lines[2], 0.25 + i * 0.12);
      c.drawArc(Rect.fromCenter(center: tr(a), width: 16 * k, height: 9 * k), 0.3, 2.4, false, rug);
    }
    // --- hati + kantong empedu
    final Path liver = _closed(_liver, tr);
    final Rect lb = liver.getBounds();
    c.drawPath(liver, Paint()..shader = ui.Gradient.radial(lb.center - Offset(lb.width * 0.2, lb.height * 0.3), lb.longestSide * 0.75, const [Color(0xFFB2525C), Color(0xFF8A3442), Color(0xFF5F2230)], const [0, 0.55, 1]));
    c.drawPath(
      liver,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * k
        ..color = Colors.black.withOpacity(0.3),
    );
    c.drawLine(
      tr(const Offset(-20, -96)),
      tr(const Offset(-30, -60)),
      Paint()
        ..color = Colors.black.withOpacity(0.18)
        ..strokeWidth = 1,
    ); // ligamen
    c.save();
    c.translate(tr(const Offset(-26, -50)).dx, tr(const Offset(-26, -50)).dy);
    c.rotate(0.5);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: 10 * k, height: 18 * k), Paint()..color = const Color(0xFF7FA65A));
    c.restore();
    // --- kerongkongan + anus (di depan)
    _tube(c, _open(lines[1], tr), 8 * k, dimIf(1, const Color(0xFFE89AAB)), k, hot: act == 1);
    _tube(c, _open(lines[5], tr), 9 * k, dimIf(5, const Color(0xFF9A6644)), k, hot: act == 5);
    if (act == 0) c.drawCircle(tr(const Offset(0, -192)), 14 * k, Paint()..color = PD.amber.withOpacity(0.18));

    // --- bolus + gelombang peristaltik
    if (!finished) {
      final List<Offset> pts = lines[organ];
      final double f = (pos - organ).clamp(0.0, 1.0);
      final Offset q = tr(_along(pts, f));
      if (organ == 1 || organ >= 3) {
        for (int i = 1; i <= 3; i++) {
          final double back = f - i * (organ == 1 ? 0.12 : 0.025);
          if (back < 0) break;
          c.drawCircle(tr(_along(pts, back)), (organ == 4 ? 9.5 : 6.0) * k, Paint()..color = Colors.white.withOpacity(0.10 / i));
        }
      }
      final double rem = (carb + prot + fat) / math.max(0.01, c0 + p0 + f0);
      final double r = (3.2 + 3.2 * rem) * k + 1.5;
      final Color food = Color.alphaBlend(const Color(0xFF7A5230).withOpacity((organ / 5).clamp(0.0, 1.0)), const Color(0xFFFFF1C9));
      c.drawCircle(q, r + 5 * k, Paint()..color = PD.amber.withOpacity(0.22));
      c.drawCircle(q, r, Paint()..shader = ui.Gradient.radial(q - Offset(r * 0.35, r * 0.35), r * 1.2, [Color.alphaBlend(Colors.white.withOpacity(0.5), food), food]));
    }

    // --- label dengan garis penunjuk
    const double lx = 124;
    final List<(String, int, Offset, Offset, bool)> labels = [
      ('Mulut', 0, const Offset(6, -192), const Offset(lx, -192), true),
      ('Kerongkongan', 1, const Offset(5, -140), const Offset(lx, -140), true),
      ('Lambung', 2, const Offset(58, -60), const Offset(lx, -72), true),
      ('Pankreas', 3, const Offset(60, -6), const Offset(lx, -14), true),
      ('Usus halus', 3, const Offset(36, 72), const Offset(lx, 60), true),
      ('Anus', 5, const Offset(4, 180), const Offset(lx, 184), true),
      ('Hati', -1, const Offset(-70, -70), const Offset(-lx, -80), false),
      ('Empedu', -1, const Offset(-28, -48), const Offset(-lx, -40), false),
      ('Usus besar', 4, const Offset(-68, 80), const Offset(-lx, 80), false),
    ];
    final Paint lead = Paint()..strokeWidth = 0.8;
    for (final (String name, int idx, Offset at, Offset to, bool right) in labels) {
      final bool on = idx >= 0 && idx == act;
      final Color col = on ? PD.amber : const Color(0xFF9C8F9E);
      lead.color = col.withOpacity(on ? 0.8 : 0.35);
      final Offset a = tr(at), b = tr(to);
      final Offset knee = Offset(b.dx + (right ? -10 : 10) * k, b.dy);
      c.drawLine(a, knee, lead);
      c.drawLine(knee, b, lead);
      c.drawCircle(a, 1.6, Paint()..color = col.withOpacity(on ? 1 : 0.6));
      _label(c, name, b + Offset(right ? 4 : -4, 0), right: right, color: col, size: wide ? 11.0 : 10.0);
    }

    // --- panel info
    final String og = finished ? 'Selesai dicerna' : organs[organ];
    final List<(String, double, double, Color)> nut = [
      ('Karbohidrat', carb, c0, const Color(0xFFF6CF5B)),
      ('Protein', prot, p0, const Color(0xFFF08DBA)),
      ('Lemak', fat, f0, const Color(0xFF6DB8F2)),
    ];
    if (wide) {
      final double x = fw + 4, w = s.width - fw - 22;
      double y = 52;
      PD.text(c, og, Offset(x, y), size: 14, color: PD.amber);
      y += 24;
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: finished ? 'Zat makanan sudah diserap; sisanya dikeluarkan sebagai feses.' : (enzymes[og] ?? ''),
          style: const TextStyle(fontSize: 11.5, color: Color(0xFFD9D0DC), height: 1.35),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: w);
      tp.paint(c, Offset(x, y));
      y = math.max(y + tp.height + 22, s.height * 0.5);
      for (final (String name, double v, double v0, Color col) in nut) {
        if (v0 <= 0) continue;
        final double frac = (v / v0).clamp(0.0, 1.0);
        PD.text(c, '$name · ${fmt(frac * 100, 0)}% belum tercerna', Offset(x, y), size: 10.5, color: const Color(0xFFBFB4C2));
        final Rect tr0 = Rect.fromLTWH(x, y + 17, w, 7);
        c.drawRRect(RRect.fromRectAndRadius(tr0, const Radius.circular(4)), Paint()..color = Colors.white.withOpacity(0.07));
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y + 17, w * frac, 7), const Radius.circular(4)), Paint()..color = col);
        y += 38;
      }
    } else {
      // HP: nama organ + batang mini di kiri atas (rincian ada di panel bawah)
      PD.text(c, og, const Offset(12, 12), size: 12.5, color: PD.amber);
      double y = 34;
      for (final (String name, double v, double v0, Color col) in nut) {
        if (v0 <= 0) continue;
        final double frac = (v / v0).clamp(0.0, 1.0);
        PD.text(c, name, Offset(12, y), size: 9.5, color: const Color(0xFFBFB4C2));
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(12, y + 13, 64, 4), const Radius.circular(2)), Paint()..color = Colors.white.withOpacity(0.08));
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(12, y + 13, 64 * frac, 4), const Radius.circular(2)), Paint()..color = col);
        y += 24;
      }
    }
  }
}
