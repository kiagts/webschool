// ============================================================================
// LAB BIOLOGI — TUMBUHAN
// Pertumbuhan berbagai tanaman · Fotosintesis (Ingenhousz) ·
// Jaringan & anatomi tumbuhan (akar, batang, daun; transpirasi & stomata)
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'physics_lab_core.dart';

double _sm(double a, double b, double x) {
  final double t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

// ============================================================================
// 1. PERTUMBUHAN TANAMAN
// ============================================================================
class _PlantSpecies {
  final String name;
  final String latin;
  final bool dicot;
  final double hMax; // cm
  final double r; // laju intrinsik (/hari)
  final int flowerDay;
  final int fruitDay;
  final Color leaf;
  final Color flower;
  final String fruitName;
  const _PlantSpecies(this.name, this.latin, this.dicot, this.hMax, this.r, this.flowerDay, this.fruitDay, this.leaf, this.flower, this.fruitName);
}

class PertumbuhanTanamanExp extends PhysExperiment {
  @override
  String get id => 'pertumbuhan';
  @override
  String get title => 'Pertumbuhan Tanaman';
  @override
  String get category => 'Tumbuhan';
  @override
  String get subtitle => 'Kacang hijau, jagung, padi, bunga matahari, cabai';
  @override
  IconData get icon => Icons.eco_rounded;
  @override
  String get clock => 'Hari ke-${fmt(day, 0)}';

  static const List<_PlantSpecies> species = [
    _PlantSpecies('Kacang hijau', 'Vigna radiata', true, 45, 0.42, 32, 42, Color(0xFF16A34A), Color(0xFFFACC15), 'polong'),
    _PlantSpecies('Jagung', 'Zea mays', false, 210, 0.16, 45, 52, Color(0xFF22C55E), Color(0xFFFDE68A), 'tongkol'),
    _PlantSpecies('Padi', 'Oryza sativa', false, 100, 0.17, 42, 52, Color(0xFF4ADE80), Color(0xFFFDE68A), 'gabah'),
    _PlantSpecies('Bunga matahari', 'Helianthus annuus', true, 170, 0.15, 44, 55, Color(0xFF15803D), Color(0xFFFACC15), 'biji'),
    _PlantSpecies('Cabai', 'Capsicum annuum', true, 75, 0.15, 38, 48, Color(0xFF166534), Color(0xFFF8FAFC), 'buah cabai'),
  ];
  static const double days = 60;

  double day = 0, h = 0, hIdeal = 0, germAt = 0;
  double _wall = 0; // jam animasi (goyang angin)
  bool germinated = false, dead = false;
  final PhysSeries sH = PhysSeries('tinggi (cm)', PD.green);
  final PhysSeries sIdeal = PhysSeries('kondisi ideal', const Color(0x88FFFFFF));

  PertumbuhanTanamanExp() {
    addParam(PhysParam('sp', 'Jenis tanaman', value: 0, choices: species.map((e) => e.name).toList()));
    addParam(PhysParam('light', 'Cahaya', value: 0, choices: const ['Terang dari atas', 'Dari samping (kanan)', 'Gelap total']));
    addParam(PhysParam('water', 'Penyiraman (kelembapan tanah)', unit: '%', min: 0, max: 100, step: 5, value: 60, decimals: 0));
    addParam(PhysParam('temp', 'Suhu', unit: '°C', min: 5, max: 45, step: 1, value: 27, decimals: 0));
    addParam(PhysParam('n', 'Pupuk nitrogen', unit: '%', min: 0, max: 100, step: 5, value: 50, decimals: 0));
    reset();
  }

  _PlantSpecies get sp => species[choice('sp')];
  bool get dark => choice('light') == 2;
  bool get side => choice('light') == 1;

  double get fWater {
    final double w = v('water');
    if (w < 15) return 0.05;
    if (w < 40) return 0.3 + 0.7 * (w - 15) / 25;
    if (w <= 85) return 1;
    return 1 - (w - 85) / 15 * 0.6; // akar busuk / kekurangan oksigen
  }

  double get fTemp => math.exp(-math.pow((v('temp') - 28) / 9, 2).toDouble());
  double get fN => 0.45 + 0.55 * math.min(1.0, v('n') / 50);
  bool get canGerminate => v('water') >= 15 && v('temp') >= 8 && v('temp') <= 40;

  @override
  List<PhysSeries> get series => [sIdeal, sH];
  @override
  String get graphX => 'hari';
  @override
  String get graphY => 'tinggi (cm)';

  @override
  void reset() {
    resetClock();
    day = 0;
    h = 0;
    hIdeal = 0;
    germAt = 0;
    germinated = false;
    dead = false;
  }

  @override
  void step(double dt) {
    _wall += dt;
    if (finished) return;
    final double dd = dt; // 1 detik = 1 hari
    day += dd;
    t = day;
    final _PlantSpecies s = sp;
    // kondisi ideal (pembanding)
    if (day > 3) {
      if (hIdeal <= 0) hIdeal = 1;
      hIdeal += s.r * hIdeal * (1 - hIdeal / s.hMax) * dd;
    }
    if (!germinated) {
      if (day > 3 && canGerminate) {
        germinated = true;
        germAt = day;
        h = 1;
      }
    } else if (!dead) {
      double r = s.r * fWater * fTemp * fN;
      double hMax = s.hMax;
      if (dark) {
        r *= 1.35; // etiolasi: memanjang cepat
        hMax *= 1.25;
        if (day > 18) dead = true; // cadangan makanan di biji habis
      }
      if (v('water') < 15 && day > 20) dead = true;
      h += r * h * (1 - h / hMax) * dd;
    }
    if (day >= days) {
      day = days;
      finished = true;
    }
    sampleEvery(dd, 0.5, () {
      sH.add(day, h);
      sIdeal.add(day, hIdeal);
    });
  }

  int get leafCount {
    if (!germinated || h <= _firstNode) return 0;
    final int n = ((h - _firstNode) / _internode).floor() + 1;
    return dark ? math.min(n, 2) : math.min(n, sp.dicot ? 18 : 12);
  }

  bool get flowering => !dark && !dead && day >= sp.flowerDay && h > sp.hMax * 0.55;
  bool get fruiting => flowering && day >= sp.fruitDay;

  String get status {
    if (!germinated) return canGerminate ? (day < 3 ? 'Imbibisi: biji menyerap air' : 'Berkecambah…') : 'Biji TIDAK berkecambah (air/suhu tidak sesuai)';
    if (dead) return dark ? 'Mati: cadangan makanan habis (tidak bisa fotosintesis)' : 'Layu & mati kekeringan';
    if (dark) return 'Etiolasi: tumbuh cepat, pucat, kurus';
    if (fruiting) return 'Berbuah (${sp.fruitName})';
    if (flowering) return 'Berbunga (fase generatif)';
    if (v('water') < 30) return 'Layu (kekurangan air)';
    if (v('n') < 15) return 'Klorosis: daun menguning (kurang N)';
    return 'Fase vegetatif';
  }

  Color get leafColor {
    Color c = sp.leaf;
    if (v('n') < 15) c = _mix(c, const Color(0xFFD9F99D), 0.6);
    if (dark) c = _mix(c, const Color(0xFFFEF9C3), 0.85);
    if (dead) c = const Color(0xFF92400E);
    return c;
  }

  @override
  List<PhysReadout> readouts() => [
        PhysReadout('Hari ke-', fmt(day, 0)),
        PhysReadout('Tinggi tanaman', fmt(h, 1), 'cm', PD.green),
        PhysReadout('Jumlah daun', '$leafCount'),
        PhysReadout('Status', status, '', dead ? PD.red : PD.amber),
        PhysReadout('Kelas', sp.dicot ? 'Dikotil (biji berkeping dua)' : 'Monokotil (biji berkeping satu)'),
        PhysReadout('Akar', sp.dicot ? 'Tunggang' : 'Serabut'),
        PhysReadout('Faktor air · suhu · N', '${fmt(fWater * 100, 0)} · ${fmt(fTemp * 100, 0)} · ${fmt(fN * 100, 0)} %'),
      ];

  @override
  List<String> formulas() => [
        '${sp.name} (${sp.latin}) — ${sp.dicot ? 'dikotil' : 'monokotil'}',
        sp.dicot ? 'Dikotil: akar tunggang, daun menyirip/menjari, berkas pembuluh melingkar & berkambium, bagian bunga kelipatan 4/5.' : 'Monokotil: akar serabut, daun sejajar/melengkung, berkas pembuluh tersebar tanpa kambium, bagian bunga kelipatan 3.',
        'Kurva pertumbuhan berbentuk sigmoid: lambat → cepat (eksponensial) → melambat → berhenti.',
        if (dark) 'Etiolasi: tanpa cahaya auksin tidak terurai, batang memanjang cepat tetapi pucat (tanpa klorofil).',
        if (side) 'Fototropisme: auksin berpindah ke sisi gelap sehingga sisi itu tumbuh lebih cepat → batang membengkok ke arah cahaya.',
        'Faktor luar: air, cahaya, suhu (optimum ±28 °C), unsur hara (N untuk klorofil & daun). Faktor dalam: gen & hormon (auksin, giberelin, sitokinin).',
      ];

  @override
  String get theory => 'Pertumbuhan adalah pertambahan ukuran yang tidak dapat kembali (irreversibel), sedangkan perkembangan adalah menuju kedewasaan (berbunga, berbuah). '
      'Bandingkan tanaman monokotil (jagung, padi) dan dikotil (kacang hijau, bunga matahari, cabai). '
      'Ubah faktor lingkungan dan amati grafiknya terhadap garis putus "kondisi ideal": di tempat gelap tanaman mengalami etiolasi, '
      'dari samping batang membengkok (fototropisme), kurang air tanaman layu, kurang nitrogen daun menguning (klorosis).';

  // ------------------------------------------------------------------ gambar
  // Tampilan realistis: pot tanah liat terpotong (akar terlihat di tanah),
  // perkecambahan bertahap (biji menyerap air → akar lembaga → kait hipokotil /
  // koleoptil → kotiledon membuka), batang meruncing dengan ruas, daun tumbuh
  // dan membuka satu per satu, goyang angin halus, bunga & buah per jenis.

  static double _hh(int i, int k) {
    final double x = math.sin(i * 127.1 + k * 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  static Color _mix(Color a, Color b, double t) => Color.alphaBlend(b.withOpacity(t.clamp(0.0, 1.0)), a);

  /// Ukuran daun dewasa (cm).
  double get _leafCm => const {'Kacang hijau': 7.0, 'Jagung': 62.0, 'Padi': 34.0, 'Bunga matahari': 19.0, 'Cabai': 7.5}[sp.name] ?? 8.0;

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s, bench: 0.9);
    final _PlantSpecies p0 = sp;
    final double potW = math.min(s.width * 0.30, 230.0), potH = math.min(s.height * 0.22, 150.0);
    final double cx = s.width * 0.46;
    final double soilY = by - potH;
    final double scaleMax = math.max(p0.hMax * 1.3, 60.0);
    final double ppc = (soilY - 46) / scaleMax;

    _paintLight(c, s, cx, soilY, scaleMax * ppc);
    _paintRuler(c, cx - potW * 0.78, soilY, scaleMax, ppc);
    _paintPotBack(c, cx, soilY, potW, potH, by);

    final Offset base = Offset(cx, soilY);
    final Rect soilRect = Rect.fromLTRB(cx - potW / 2 + 7, soilY, cx + potW / 2 - 7, by - 7);
    c.save();
    c.clipPath(_potInner(cx, soilY, potW, potH, by));
    _paintSoil(c, soilRect);
    _paintRoots(c, base, soilRect);
    _paintSeed(c, base);
    c.restore();
    _paintPotFront(c, cx, soilY, potW, potH, by);

    if (germinated) _paintShoot(c, base, ppc);

    if (dark) {
      c.drawRect(Rect.fromLTRB(cx - potW * 0.85, 16, cx + potW * 0.85, soilY - 2), Paint()..color = Colors.black.withOpacity(0.5));
      PD.pillLeft(c, 'Kotak gelap (tanpa cahaya)', const Offset(12, 12), color: Colors.white70);
    }
    PD.pill(c, status, Offset(cx, soilY + potH * 0.62), color: dead ? PD.red : PD.amber, size: 10.5);
    PD.pill(c, '${p0.name} · hari ke-${fmt(day, 0)} · ${fmt(h, 1)} cm', Offset(cx, by + (s.height - by) / 2), color: Colors.white, size: 11);
  }

  void _paintLight(Canvas c, Size s, double cx, double soilY, double plantPx) {
    if (dark) return;
    if (side) {
      final Offset src = Offset(s.width + 10, soilY - plantPx * 0.55);
      c.drawCircle(src, s.width * 0.55, Paint()..shader = ui.Gradient.radial(src, s.width * 0.55, const [Color(0x40FDE68A), Color(0x14FDE68A), Color(0x00FDE68A)], const [0, 0.5, 1]));
      final Offset sun = Offset(s.width - 34, soilY - plantPx * 0.55);
      c.drawCircle(sun, 30, Paint()..shader = ui.Gradient.radial(sun, 30, const [Color(0xFFFFF7D6), Color(0xFFFDE047), Color(0x00FDE047)], const [0, 0.45, 1]));
    } else {
      final Offset src = Offset(cx, -10);
      final Path cone = Path()
        ..moveTo(cx - 30, 0)
        ..lineTo(cx + 30, 0)
        ..lineTo(cx + s.width * 0.32, soilY)
        ..lineTo(cx - s.width * 0.32, soilY)
        ..close();
      c.drawPath(cone, Paint()..shader = ui.Gradient.linear(Offset(cx, 0), Offset(cx, soilY), const [Color(0x2EFDE68A), Color(0x0AFDE68A)]));
      c.drawCircle(src, 70, Paint()..shader = ui.Gradient.radial(src, 70, const [Color(0xCCFFF7D6), Color(0x55FDE047), Color(0x00FDE047)], const [0, 0.4, 1]));
    }
  }

  void _paintRuler(Canvas c, double rx, double soilY, double scaleMax, double ppc) {
    final Paint tick = Paint()
      ..color = Colors.white.withOpacity(0.22)
      ..strokeWidth = 1;
    final double step = scaleMax > 120 ? 20 : 10;
    for (double cm = 0; cm <= scaleMax; cm += step) {
      final double yy = soilY - cm * ppc;
      c.drawLine(Offset(rx, yy), Offset(rx + 6, yy), tick);
      PD.text(c, fmt(cm, 0), Offset(rx - 24, yy - 6), size: 9, color: PD.dim.withOpacity(0.8));
    }
    c.drawLine(Offset(rx, soilY), Offset(rx, soilY - scaleMax * ppc), Paint()..color = Colors.white.withOpacity(0.12));
    PD.text(c, 'cm', Offset(rx - 4, soilY - scaleMax * ppc - 16), size: 9, color: PD.dim);
  }

  Path _potOuter(double cx, double soilY, double potW, double potH, double by) {
    final double bw = potW * 0.76;
    return Path()
      ..moveTo(cx - potW / 2, soilY)
      ..lineTo(cx + potW / 2, soilY)
      ..lineTo(cx + bw / 2, by - 4)
      ..quadraticBezierTo(cx, by + 6, cx - bw / 2, by - 4)
      ..close();
  }

  Path _potInner(double cx, double soilY, double potW, double potH, double by) {
    final double bw = potW * 0.76 - 14;
    return Path()
      ..moveTo(cx - potW / 2 + 7, soilY)
      ..lineTo(cx + potW / 2 - 7, soilY)
      ..lineTo(cx + bw / 2, by - 10)
      ..quadraticBezierTo(cx, by - 2, cx - bw / 2, by - 10)
      ..close();
  }

  void _paintPotBack(Canvas c, double cx, double soilY, double potW, double potH, double by) {
    // bayangan di meja
    c.drawOval(Rect.fromCenter(center: Offset(cx + 6, by + 2), width: potW * 1.05, height: 16), Paint()
      ..color = Colors.black.withOpacity(0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    final Path outer = _potOuter(cx, soilY, potW, potH, by);
    c.drawPath(outer, Paint()..shader = ui.Gradient.linear(Offset(cx - potW / 2, 0), Offset(cx + potW / 2, 0), const [Color(0xFF5B1F0A), Color(0xFF9A3412), Color(0xFFD9763A), Color(0xFFB4501E), Color(0xFF6B2410)], const [0, 0.22, 0.42, 0.7, 1]));
  }

  void _paintPotFront(Canvas c, double cx, double soilY, double potW, double potH, double by) {
    // bibir pot
    final Rect rim = Rect.fromLTRB(cx - potW / 2 - 5, soilY - 9, cx + potW / 2 + 5, soilY + 7);
    c.drawRRect(RRect.fromRectAndRadius(rim, const Radius.circular(5)), Paint()..shader = ui.Gradient.linear(rim.centerLeft, rim.centerRight, const [Color(0xFF6B2410), Color(0xFFC2581F), Color(0xFFE8914F), Color(0xFFB4501E), Color(0xFF6B2410)], const [0, 0.25, 0.45, 0.75, 1]));
    c.drawLine(Offset(rim.left + 4, rim.top + 2), Offset(rim.right - 4, rim.top + 2), Paint()
      ..color = Colors.white.withOpacity(0.18)
      ..strokeWidth = 1.2);
    // garis potong (penampang)
    c.drawPath(
        _potInner(cx, soilY, potW, potH, by),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.black.withOpacity(0.25));
  }

  void _paintSoil(Canvas c, Rect r) {
    final double wet = (v('water') / 100).clamp(0.0, 1.0);
    final Color top = _mix(const Color(0xFF6B4A2F), const Color(0xFF2A1A10), wet * 0.6);
    final Color bot = _mix(const Color(0xFF4A3220), const Color(0xFF1C120A), wet * 0.6);
    c.drawRect(r.inflate(10), Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [top, bot]));
    // butiran tanah & kerikil kecil (tetap, tidak berkedip)
    for (int i = 0; i < 90; i++) {
      final Offset o = Offset(r.left + _hh(i, 1) * r.width, r.top + 4 + _hh(i, 2) * (r.height - 4));
      final double rr = 0.6 + _hh(i, 3) * (i % 9 == 0 ? 2.6 : 1.2);
      final bool light = _hh(i, 4) > 0.55;
      c.drawCircle(o, rr, Paint()..color = (light ? const Color(0xFF9C7B5B) : const Color(0xFF24160C)).withOpacity(0.55));
    }
    // permukaan tanah
    c.drawRect(Rect.fromLTWH(r.left - 10, r.top, r.width + 20, 3), Paint()..color = Colors.black.withOpacity(0.25));
    if (wet > 0.85) {
      c.drawRect(Rect.fromLTWH(r.left, r.top + 2, r.width, 5), Paint()..color = const Color(0xFF60A5FA).withOpacity(0.18 * (wet - 0.85) / 0.15));
    }
  }

  void _paintSeed(Canvas c, Offset base) {
    final _PlantSpecies p0 = sp;
    final Offset o = base + const Offset(0, 16);
    final double swell = 1 + 0.35 * _sm(0, 3, day);
    final double w = (p0.name == 'Jagung' ? 13.0 : (p0.name == 'Padi' ? 6.0 : (p0.name == 'Bunga matahari' ? 7.0 : 9.0))) * swell;
    final double hgt = (p0.name == 'Padi' ? 13.0 : (p0.name == 'Bunga matahari' ? 14.0 : 8.0)) * swell;
    final Color seedC = const {'Kacang hijau': Color(0xFF4D7C0F), 'Jagung': Color(0xFFEAB308), 'Padi': Color(0xFFD6B36A), 'Bunga matahari': Color(0xFF3F3F46), 'Cabai': Color(0xFFF5DEB3)}[p0.name] ?? const Color(0xFF65A30D);
    final double shrink = germinated ? (1 - 0.6 * _sm(germAt, germAt + 10, day)) : 1;
    if (germinated && p0.dicot) return; // epigeal: biji ikut terangkat menjadi kotiledon
    final Rect rr = Rect.fromCenter(center: o, width: w * shrink, height: hgt * shrink);
    c.drawOval(rr, Paint()..shader = ui.Gradient.radial(rr.center - Offset(rr.width * 0.2, rr.height * 0.25), rr.longestSide, [_mix(seedC, Colors.white, 0.35), seedC, _mix(seedC, Colors.black, 0.4)], const [0, 0.5, 1]));
    if (p0.name == 'Bunga matahari') {
      for (int i = -1; i <= 1; i++) {
        c.drawLine(rr.topCenter + Offset(i * 1.8, 2), rr.bottomCenter + Offset(i * 1.8, -2), Paint()
          ..color = Colors.white.withOpacity(0.35)
          ..strokeWidth = 0.6);
      }
    }
    // akar lembaga muncul sebelum tunas
    if (!germinated && day > 1.6 && canGerminate) {
      final double l = 14 * _sm(1.6, 3, day);
      c.drawLine(o + Offset(0, hgt * 0.4), o + Offset(1.5, hgt * 0.4 + l), Paint()
        ..color = const Color(0xFFF5EBDD)
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round);
    }
  }

  void _paintRoots(Canvas c, Offset base, Rect soil) {
    if (!germinated) return;
    final _PlantSpecies p0 = sp;
    final double g = _sm(germAt, germAt + 30, day); // pertumbuhan akar
    final double maxLen = soil.height * 0.9;
    final double len = (14 + (maxLen - 14) * g) * (dead && !dark ? 0.9 : 1);
    final Color rc = dead ? const Color(0xFF8B6B4A) : const Color(0xFFEDE0CC);
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = rc;
    final Offset o = base + const Offset(0, 6);

    void root(Offset from, double ang, double l, double w, int depth, int seed) {
      if (l < 3 || w < 0.3) return;
      const int segs = 6;
      Offset q = from;
      double a = ang;
      final List<Offset> pts = <Offset>[from];
      for (int i = 1; i <= segs; i++) {
        a += (_hh(seed, i) - 0.5) * 0.35;
        q = q + Offset(math.cos(a), math.sin(a)) * (l / segs);
        pts.add(q);
      }
      for (int i = 1; i < pts.length; i++) {
        p.strokeWidth = math.max(0.4, w * (1 - (i - 1) / segs * 0.7));
        c.drawLine(pts[i - 1], pts[i], p);
      }
      // rambut akar di dekat ujung
      if (depth >= 1) {
        final Paint hair = Paint()
          ..color = rc.withOpacity(0.45)
          ..strokeWidth = 0.5;
        for (int k = 0; k < 4; k++) {
          final Offset at = Offset.lerp(pts[segs - 2], pts[segs], k / 4)!;
          final double ha = a + (k.isEven ? 1.3 : -1.3);
          c.drawLine(at, at + Offset(math.cos(ha), math.sin(ha)) * 2.5, hair);
        }
      }
      if (depth >= 2) return;
      final int kids = depth == 0 ? (p0.dicot ? 7 : 0) : 3;
      for (int k = 1; k <= kids; k++) {
        final double f = 0.12 + 0.8 * k / (kids + 1);
        final Offset at = pts[(f * segs).round().clamp(1, segs)];
        final double side = (k + seed).isEven ? 1 : -1;
        final double ca = a + side * (0.9 + _hh(seed, k + 20) * 0.5);
        root(at, ca, l * (0.55 - f * 0.35) * (depth == 0 ? 1 : 0.6), w * 0.5, depth + 1, seed * 7 + k);
      }
    }

    if (p0.dicot) {
      root(o, math.pi / 2, len, 3.2, 0, 3);
    } else {
      final int n = 7 + (g * 9).round();
      for (int i = 0; i < n; i++) {
        final double a = math.pi / 2 + (i / math.max(1, n - 1) - 0.5) * 2.1 + (_hh(i, 9) - 0.5) * 0.3;
        root(o, a, len * (0.55 + 0.45 * _hh(i, 10)), 1.6, 1, 50 + i);
      }
    }
  }

  // ---------------------------------------------------------------- tunas & batang
  double get _internode => (const {'Kacang hijau': 4.5, 'Jagung': 13.0, 'Padi': 7.0, 'Bunga matahari': 8.0, 'Cabai': 5.0}[sp.name] ?? 6.0) * (dark ? 2.2 : 1.0);
  double get _firstNode => sp.dicot ? (dark ? 9.0 : 5.0) : 1.5;

  void _paintShoot(Canvas c, Offset base, double ppc) {
    final _PlantSpecies p0 = sp;
    final double droop = ((v('water') < 30 ? (30 - v('water')) / 30 : 0.0) + (dead ? 0.9 : 0.0)).clamp(0.0, 1.2).toDouble();
    final double bend = side && !dead ? _sm(5, 25, day) * 0.55 : 0;
    final double sway = dead ? 0 : math.sin(_wall * 1.7) * 0.035 + math.sin(_wall * 2.9 + 1) * 0.015;
    if (p0.dicot) {
      _paintDicot(c, base, ppc, bend, droop, sway);
    } else {
      final int tillers = p0.name == 'Padi' ? math.min(5, 1 + (day / 11).floor()) : 1;
      for (int k = tillers - 1; k >= 0; k--) {
        final double spread = tillers == 1 ? 0.0 : (k - (tillers - 1) / 2) * 0.12;
        _paintMonocot(c, base + Offset(spread * 30, 0), ppc * (1 - 0.06 * k), bend + spread, droop, sway * (1 + k * 0.2), k == (tillers - 1) ~/ 2, k);
      }
    }
  }

  /// Titik garis tengah batang dari pangkal ke pucuk.
  List<Offset> _stemLine(Offset base, double hp, double lean, double bend, double droop, double sway, {double hook = 0}) {
    const int segs = 28;
    final List<Offset> pts = <Offset>[base];
    for (int i = 1; i <= segs; i++) {
      final double f = i / segs;
      double ang = lean + bend * f * f + sway * f * f * 2;
      // pucuk terkulai saat layu
      ang += droop * 0.9 * _sm(0.6, 1, f);
      // kait hipokotil (kecambah dikotil): pucuk membengkok ke bawah
      if (hook > 0) ang += hook * math.pi * _sm(0.55, 1.0, f);
      pts.add(pts.last + Offset(math.sin(ang), -math.cos(ang)) * (hp / segs));
    }
    return pts;
  }

  void _drawStem(Canvas c, List<Offset> pts, double w0, double w1, Color col) {
    final int n = pts.length;
    final List<Offset> left = <Offset>[], right = <Offset>[];
    for (int i = 0; i < n; i++) {
      final Offset d = (i < n - 1 ? pts[i + 1] : pts[i]) - (i > 0 ? pts[i - 1] : pts[i]);
      final double len = math.max(1e-6, d.distance);
      final Offset nrm = Offset(-d.dy / len, d.dx / len);
      final double w = (w0 + (w1 - w0) * i / (n - 1)) / 2;
      left.add(pts[i] + nrm * w);
      right.add(pts[i] - nrm * w);
    }
    final Path body = Path()..moveTo(left.first.dx, left.first.dy);
    for (final Offset q in left.skip(1)) {
      body.lineTo(q.dx, q.dy);
    }
    for (final Offset q in right.reversed) {
      body.lineTo(q.dx, q.dy);
    }
    body.close();
    c.drawPath(body, Paint()..color = col);
    // sisi terang (cahaya dari kiri atas) & sisi gelap
    final Path hi = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < n; i++) {
      final Offset q = Offset.lerp(pts[i], left[i], 0.55)!;
      hi.lineTo(q.dx, q.dy);
    }
    c.drawPath(
        hi,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.6, w0 * 0.22)
          ..color = Colors.white.withOpacity(0.22));
    final Path sh = Path()..moveTo(right.first.dx, right.first.dy);
    for (final Offset q in right.skip(1)) {
      sh.lineTo(q.dx, q.dy);
    }
    c.drawPath(
        sh,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.6, w0 * 0.25)
          ..color = Colors.black.withOpacity(0.25));
  }

  Color get _stemColor {
    if (dead) return const Color(0xFF7C4A1E);
    if (dark) return const Color(0xFFF3EBC4);
    return _mix(sp.leaf, const Color(0xFF3F6212), 0.35);
  }

  Color _leafTone(int i, int n, double age) {
    Color col = leafColor;
    // daun muda lebih terang & kekuningan
    col = _mix(col, const Color(0xFFBEF264), (1 - age) * 0.45);
    // kurang N: daun tua (bawah) menguning lebih dulu
    if (!dead && !dark && v('n') < 25 && i < math.max(1, n ~/ 3)) col = _mix(col, const Color(0xFFE9D66B), 0.55);
    // kurang air: daun bawah mengering di tepi
    if (!dead && v('water') < 20 && i == 0) col = _mix(col, const Color(0xFFB08B4A), 0.5);
    return col;
  }

  void _paintDicot(Canvas c, Offset base, double ppc, double bend, double droop, double sway) {
    final _PlantSpecies p0 = sp;
    final double hp = h * ppc;
    // kait hipokotil: tertutup saat muncul, membuka setelah ±4 cm (di gelap tetap tertutup)
    final double hookOpen = dark ? 0.25 : _sm(2.5, 5.5, h);
    final double hook = (1 - hookOpen) * 0.85;
    final List<Offset> pts = _stemLine(base, hp, 0, bend, droop, sway, hook: hook);
    final double thick = (p0.name == 'Bunga matahari' ? 2.2 : 1.4) + math.min(1.0, h / (p0.hMax * 0.6)) * (p0.name == 'Bunga matahari' ? 7.0 : 3.4);
    final double wBase = dark ? thick * 0.55 : thick;
    _drawStem(c, pts, wBase, math.max(1.0, wBase * 0.4), _stemColor);

    // kotiledon (dua daun lembaga) di ujung hipokotil, layu setelah ±3 minggu
    final double cotAge = _sm(germAt, germAt + 5, day);
    final double cotFade = _sm(germAt + 16, germAt + 26, day);
    final int cotIdx = math.min(pts.length - 1, (pts.length * math.min(1.0, (_firstNode * 0.9) / math.max(h, 0.1))).round());
    final Offset cotAt = pts[h < _firstNode ? pts.length - 1 : cotIdx.clamp(1, pts.length - 1)];
    if (cotFade < 1) {
      final double open = hookOpen;
      final Color cc = dark ? const Color(0xFFFDE68A) : _mix(const Color(0xFF84CC16), const Color(0xFFCA8A04), cotFade * 0.8);
      final double size = (5 + 6 * cotAge) * (1 - cotFade * 0.4) * math.max(0.8, ppc / 3.5).clamp(0.8, 1.6);
      for (final double sg in const [-1.0, 1.0]) {
        // tertutup (menggantung) → membuka mendatar
        final double ang = (1 - open) * (math.pi / 2 + sg * 0.25) + open * (sg > 0 ? -0.15 : math.pi + 0.15);
        _blade(c, cotAt, ang, size * 1.5, size * 0.75, cc, _Shape.cotyledon, droop: droop * 0.3);
      }
    }

    // daun sejati: muncul di ruas, tumbuh & membuka bertahap
    final int n = leafCount;
    for (int i = 0; i < n; i++) {
      final double nodeCm = _firstNode + i * _internode;
      final double age = ((h - nodeCm) / (_internode * 2.2)).clamp(0.0, 1.0);
      final double f = (nodeCm / math.max(h, 0.1)).clamp(0.0, 1.0);
      final int idx = (f * (pts.length - 1)).round().clamp(1, pts.length - 1);
      final Offset at = pts[idx];
      final double sgn = i.isEven ? 1 : -1;
      final double grow = _sm(0, 1, age);
      final double lenPx = _leafCm * ppc * 1.25 * (0.18 + 0.82 * grow) * (dark ? 0.35 : 1) * (1 - 0.25 * (i / math.max(1, n)));
      final Color col = _leafTone(i, n, age);
      // tangkai daun mengarah ke atas, terkulai bila layu
      final double petAng = sgn > 0 ? -0.75 + droop * 1.1 + sway * 3 : math.pi + 0.75 - droop * 1.1 + sway * 3;
      final double petLen = lenPx * (p0.name == 'Bunga matahari' ? 0.55 : 0.32);
      final Offset petEnd = at + Offset(math.cos(petAng), math.sin(petAng)) * petLen;
      c.drawLine(at, petEnd, Paint()
        ..color = _mix(col, Colors.black, 0.15)
        ..strokeWidth = math.max(0.8, wBase * 0.35)
        ..strokeCap = StrokeCap.round);
      // node: sedikit menebal
      c.drawCircle(at, wBase * 0.45, Paint()..color = _mix(_stemColor, Colors.black, 0.12));
      final double bladeAng = petAng + (sgn > 0 ? 0.25 : -0.25) + droop * 0.5 * sgn;
      final double unfold = 0.3 + 0.7 * _sm(0.1, 0.8, age);
      switch (p0.name) {
        case 'Kacang hijau':
          // daun majemuk beranak daun tiga
          _blade(c, petEnd, bladeAng, lenPx, lenPx * 0.36 * unfold, col, _Shape.ovate, droop: droop);
          _blade(c, petEnd, bladeAng - 0.95 * sgn, lenPx * 0.82, lenPx * 0.32 * unfold, col, _Shape.ovate, droop: droop);
          _blade(c, petEnd, bladeAng + 0.95 * sgn, lenPx * 0.82, lenPx * 0.32 * unfold, col, _Shape.ovate, droop: droop);
          break;
        case 'Bunga matahari':
          _blade(c, petEnd, bladeAng, lenPx, lenPx * 0.48 * unfold, col, _Shape.cordate, droop: droop);
          break;
        default: // cabai
          _blade(c, petEnd, bladeAng, lenPx, lenPx * 0.3 * unfold, col, _Shape.lanceolate, droop: droop);
      }
    }

    // bunga & buah
    if (flowering || fruiting) {
      final Offset top = pts.last;
      switch (p0.name) {
        case 'Bunga matahari':
          _sunflowerHead(c, top, pts[pts.length - 3], ppc);
          break;
        case 'Cabai':
          _chiliFlowers(c, pts, n, ppc);
          break;
        default:
          _mungFlowers(c, pts, n, ppc);
      }
    }
  }

  void _paintMonocot(Canvas c, Offset base, double ppc, double lean, double droop, double sway, bool main, int k) {
    final _PlantSpecies p0 = sp;
    final bool corn = p0.name == 'Jagung';
    final double hp = h * ppc;
    final List<Offset> pts = _stemLine(base, hp, lean, 0, droop * 0.3, sway);
    final double thick = corn ? 2.5 + math.min(1.0, h / 120) * 9 : 1.4 + math.min(1.0, h / 60) * 2.2;
    // koleoptil (selubung runcing) pada kecambah muda
    if (h < 6) {
      final Offset tip = pts.last;
      final Color cc = dark ? const Color(0xFFF5EEC8) : const Color(0xFFD9F99D);
      final Path cole = Path()
        ..moveTo(base.dx - 2.2, base.dy)
        ..quadraticBezierTo(tip.dx - 2, (base.dy + tip.dy) / 2, tip.dx, tip.dy)
        ..quadraticBezierTo(tip.dx + 2, (base.dy + tip.dy) / 2, base.dx + 2.2, base.dy)
        ..close();
      c.drawPath(cole, Paint()..color = cc);
    }
    if (h > 3) _drawStem(c, pts, thick, math.max(1.0, thick * 0.55), _stemColor);

    final int n = math.max(h >= 3 ? 1 : 0, leafCount - (main ? 0 : 1));
    for (int i = 0; i < n; i++) {
      final double nodeCm = _firstNode + i * _internode;
      final double age = ((h - nodeCm) / (_internode * 2.4)).clamp(0.0, 1.0);
      final double f = (nodeCm / math.max(h, 0.1)).clamp(0.0, 0.92);
      final int idx = (f * (pts.length - 1)).round().clamp(0, pts.length - 1);
      final Offset at = pts[idx];
      final double sgn = (i + k).isEven ? 1 : -1;
      final double lenPx = _leafCm * ppc * (corn ? 1.05 : 1.1) * (0.15 + 0.85 * _sm(0, 1, age)) * (dark ? 0.35 : 1) * (i == 0 ? 0.6 : 1);
      _ribbon(c, at, sgn, lenPx, (corn ? 0.075 : 0.045) * lenPx + 1.2, _leafTone(i, n, age), droop, sway * 3 + i * 0.03, age);
    }
    if (!main) {
      if (p0.name == 'Padi' && flowering) _ricePanicle(c, pts.last, ppc, k);
      return;
    }
    if (corn && flowering) _cornParts(c, pts, ppc);
    if (p0.name == 'Padi' && flowering) _ricePanicle(c, pts.last, ppc, k);
  }

  // ---------------------------------------------------------------- bentuk daun
  void _blade(Canvas c, Offset o, double ang, double len, double wid, Color col, _Shape shape, {double droop = 0}) {
    if (len < 1.2) return;
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(ang);
    final double l = len, w = math.max(0.8, wid);
    // lengkung daun: ujung sedikit melengkung ke bawah (gravitasi), lebih bila layu
    final double curl = (0.08 + droop * 0.25) * l;
    late Path top, bot;
    switch (shape) {
      case _Shape.cordate:
        top = Path()
          ..moveTo(0.05 * l, 0)
          ..cubicTo(-0.12 * l, -0.75 * w, 0.55 * l, -1.25 * w, l, curl)
          ..quadraticBezierTo(0.5 * l, curl * 0.4, 0.05 * l, 0);
        bot = Path()
          ..moveTo(0.05 * l, 0)
          ..cubicTo(-0.12 * l, 0.75 * w, 0.55 * l, 1.2 * w + curl * 0.3, l, curl)
          ..quadraticBezierTo(0.5 * l, curl * 0.4, 0.05 * l, 0);
        break;
      case _Shape.lanceolate:
        top = Path()
          ..moveTo(0, 0)
          ..cubicTo(0.2 * l, -0.95 * w, 0.62 * l, -0.7 * w, l, curl)
          ..quadraticBezierTo(0.5 * l, curl * 0.4, 0, 0);
        bot = Path()
          ..moveTo(0, 0)
          ..cubicTo(0.2 * l, 0.95 * w, 0.62 * l, 0.7 * w + curl * 0.3, l, curl)
          ..quadraticBezierTo(0.5 * l, curl * 0.4, 0, 0);
        break;
      case _Shape.cotyledon:
        top = Path()
          ..moveTo(0, 0)
          ..cubicTo(0.1 * l, -1.1 * w, 0.85 * l, -1.0 * w, l, 0)
          ..lineTo(0, 0);
        bot = Path()
          ..moveTo(0, 0)
          ..cubicTo(0.1 * l, 1.1 * w, 0.85 * l, 1.0 * w, l, 0)
          ..lineTo(0, 0);
        break;
      case _Shape.ovate:
        top = Path()
          ..moveTo(0, 0)
          ..cubicTo(0.12 * l, -1.05 * w, 0.72 * l, -0.95 * w, l, curl)
          ..quadraticBezierTo(0.5 * l, curl * 0.4, 0, 0);
        bot = Path()
          ..moveTo(0, 0)
          ..cubicTo(0.12 * l, 1.05 * w, 0.72 * l, 0.95 * w + curl * 0.3, l, curl)
          ..quadraticBezierTo(0.5 * l, curl * 0.4, 0, 0);
    }
    // dua sisi daun: sisi atas lebih terang (kena cahaya), sisi bawah lebih gelap
    c.drawPath(top, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(l, 0), [_mix(col, Colors.white, 0.18), col]));
    c.drawPath(bot, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(l, 0), [_mix(col, Colors.black, 0.12), _mix(col, Colors.black, 0.28)]));
    if (shape != _Shape.cotyledon && l > 10) {
      // ibu tulang daun & tulang daun menyirip
      final Path mid = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(0.5 * l, curl * 0.4, l * 0.96, curl * 0.95);
      c.drawPath(
          mid,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(0.5, w * 0.08)
            ..color = Colors.white.withOpacity(0.28));
      final Paint vein = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5
        ..color = Colors.white.withOpacity(0.16);
      final int nv = l > 40 ? 6 : 4;
      for (int i = 1; i < nv; i++) {
        final double x = l * i / nv;
        final double y = curl * 0.4 * (x / l) * 2 * (1 - x / l) + curl * (x / l) * (x / l) * 0.6;
        final double reach = w * 0.75 * math.sin(math.pi * (x / l)).clamp(0.3, 1.0);
        c.drawPath(Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + l * 0.06, y - reach * 0.5, x + l * 0.14, y - reach), vein);
        c.drawPath(Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + l * 0.06, y + reach * 0.5, x + l * 0.14, y + reach), vein);
      }
    }
    c.restore();
  }

  /// Daun pita monokotil (jagung/padi): pelepah memeluk batang lalu helai melengkung.
  void _ribbon(Canvas c, Offset at, double sgn, double len, double wid, Color col, double droop, double sway, double age) {
    if (len < 2) return;
    final double rise = (0.95 - droop * 0.7) * (0.6 + 0.4 * (1 - age));
    final Offset p1 = at + Offset(sgn * len * 0.18, -len * 0.45 * rise);
    final Offset p2 = at + Offset(sgn * len * (0.62 + sway), -len * (0.38 * rise - 0.22 - droop * 0.3));
    final Offset tip = at + Offset(sgn * len * (0.88 + sway), len * (0.05 + droop * 0.45 + (1 - rise) * 0.2));
    const int segs = 18;
    final List<Offset> left = <Offset>[], right = <Offset>[], mid = <Offset>[];
    for (int i = 0; i <= segs; i++) {
      final double t = i / segs;
      final double u = 1 - t;
      final Offset q = at * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + tip * (t * t * t);
      final Offset d = (at * (-3 * u * u) + p1 * (3 * u * u - 6 * u * t) + p2 * (6 * u * t - 3 * t * t) + tip * (3 * t * t));
      final double dl = math.max(1e-6, d.distance);
      final Offset nrm = Offset(-d.dy / dl, d.dx / dl);
      // lebar: sempit di pelepah, lebar di tengah, runcing di ujung
      final double ww = wid * (t < 0.12 ? 0.45 + 0.55 * t / 0.12 : math.pow(1 - (t - 0.12) / 0.88, 0.7).toDouble()) / 2;
      left.add(q + nrm * ww);
      right.add(q - nrm * ww);
      mid.add(q);
    }
    final Path a = Path()..moveTo(mid.first.dx, mid.first.dy);
    for (final Offset q in left) {
      a.lineTo(q.dx, q.dy);
    }
    for (final Offset q in mid.reversed) {
      a.lineTo(q.dx, q.dy);
    }
    final Path b = Path()..moveTo(mid.first.dx, mid.first.dy);
    for (final Offset q in right) {
      b.lineTo(q.dx, q.dy);
    }
    for (final Offset q in mid.reversed) {
      b.lineTo(q.dx, q.dy);
    }
    c.drawPath(a, Paint()..color = _mix(col, Colors.white, 0.12));
    c.drawPath(b, Paint()..color = _mix(col, Colors.black, 0.2));
    final Path rib = Path()..moveTo(mid.first.dx, mid.first.dy);
    for (final Offset q in mid.skip(1)) {
      rib.lineTo(q.dx, q.dy);
    }
    c.drawPath(
        rib,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.5, wid * 0.1)
          ..color = Colors.white.withOpacity(0.3));
  }

  // ---------------------------------------------------------------- bunga & buah
  void _sunflowerHead(Canvas c, Offset top, Offset below, double ppc) {
    final _PlantSpecies p0 = sp;
    final double bloom = _sm(p0.flowerDay.toDouble(), p0.flowerDay + 7.0, day);
    final double ripe = fruiting ? _sm(p0.fruitDay.toDouble(), p0.fruitDay + 8.0, day) : 0;
    final double r = (7 + 9 * bloom) * (ppc / 1.4).clamp(0.9, 2.2);
    // kepala menghadap cahaya; menunduk saat biji masak
    final double tilt = side ? 0.5 : 0.0;
    final Offset ctr = top + Offset(r * 0.25 + tilt * r * 0.6, r * 0.35 * ripe);
    c.drawLine(top, ctr, Paint()
      ..color = _stemColor
      ..strokeWidth = 3);
    // daun pelindung (braktea)
    for (int i = 0; i < 14; i++) {
      final double a = i / 14 * math.pi * 2;
      c.save();
      c.translate(ctr.dx, ctr.dy);
      c.rotate(a);
      c.drawOval(Rect.fromCenter(center: Offset(r * 0.95, 0), width: r * 0.55, height: r * 0.26), Paint()..color = _mix(sp.leaf, Colors.black, 0.25));
      c.restore();
    }
    // mahkota (bunga pita) dua lapis
    final double petal = r * (0.4 + 0.6 * bloom) * (1 - ripe * 0.5);
    for (int layer = 0; layer < 2; layer++) {
      final int n = 21;
      for (int i = 0; i < n; i++) {
        final double a = (i + layer * 0.5) / n * math.pi * 2;
        c.save();
        c.translate(ctr.dx + math.cos(a) * r * 0.78, ctr.dy + math.sin(a) * r * 0.78 * 0.92);
        c.rotate(a);
        final Rect pr = Rect.fromCenter(center: Offset(petal * 0.55, 0), width: petal * 1.1, height: r * 0.26);
        c.drawOval(pr, Paint()..shader = ui.Gradient.linear(pr.centerLeft, pr.centerRight, [layer == 0 ? const Color(0xFFF59E0B) : const Color(0xFFFBBF24), const Color(0xFFFDE047)]));
        c.restore();
      }
    }
    // cakram dengan susunan spiral sudut emas (seperti aslinya)
    c.drawCircle(ctr, r * 0.72, Paint()..shader = ui.Gradient.radial(ctr, r * 0.72, [ripe > 0.5 ? const Color(0xFF292524) : const Color(0xFF713F12), const Color(0xFF3B1F0B)]));
    const double golden = 2.39996323;
    final int dots = (60 + 120 * bloom).round();
    for (int i = 0; i < dots; i++) {
      final double rr = r * 0.68 * math.sqrt(i / dots);
      final double a = i * golden;
      c.drawCircle(ctr + Offset(math.cos(a) * rr, math.sin(a) * rr), r * 0.035 + 0.3, Paint()..color = ripe > 0.3 ? const Color(0xFF57534E) : const Color(0xFFA16207));
    }
  }

  void _chiliFlowers(Canvas c, List<Offset> pts, int n, double ppc) {
    final _PlantSpecies p0 = sp;
    final double bloom = _sm(p0.flowerDay.toDouble(), p0.flowerDay + 5.0, day);
    final double ripe = fruiting ? _sm(p0.fruitDay.toDouble(), p0.fruitDay + 10.0, day) : 0;
    final double k = (ppc / 3).clamp(0.8, 1.8);
    for (int i = 0; i < 6; i++) {
      final double f = 0.45 + i * 0.09;
      final Offset at = pts[(f * (pts.length - 1)).round().clamp(1, pts.length - 1)];
      final double sg = i.isEven ? 1 : -1;
      final Offset hang = at + Offset(sg * 6 * k, 4 * k);
      c.drawLine(at, hang, Paint()
        ..color = _stemColor
        ..strokeWidth = 1);
      if (fruiting && i < 5) {
        // buah cabai menggantung, hijau → merah mengilap
        final double len = (10 + 16 * _sm(p0.fruitDay.toDouble(), p0.fruitDay + 6.0, day)) * k;
        final Color fc = _mix(const Color(0xFF15803D), const Color(0xFFDC2626), _sm(0.2, 1, ripe + (i % 3) * 0.08));
        final Path fruit = Path()
          ..moveTo(hang.dx - 2.4 * k, hang.dy + 2)
          ..quadraticBezierTo(hang.dx - 3 * k, hang.dy + len * 0.6, hang.dx + sg * 2 * k, hang.dy + len)
          ..quadraticBezierTo(hang.dx + 3 * k, hang.dy + len * 0.5, hang.dx + 2.4 * k, hang.dy + 2)
          ..close();
        c.drawPath(fruit, Paint()..color = fc);
        c.drawLine(hang + Offset(-0.8 * k, 4), hang + Offset(-1.2 * k, len * 0.6), Paint()
          ..color = Colors.white.withOpacity(0.4)
          ..strokeWidth = 0.9);
        c.drawOval(Rect.fromCenter(center: hang + const Offset(0, 1.5), width: 6 * k, height: 3.2 * k), Paint()..color = const Color(0xFF166534));
      } else if (bloom > 0) {
        // bunga putih berkelopak lima, menunduk
        final Offset o = hang + Offset(0, 3 * k);
        for (int j = 0; j < 5; j++) {
          final double a = j / 5 * math.pi * 2 + math.pi / 2;
          c.drawOval(Rect.fromCenter(center: o + Offset(math.cos(a), math.sin(a) * 0.6) * 3 * k * bloom, width: 3.6 * k * bloom + 0.5, height: 2.4 * k * bloom + 0.5), Paint()..color = const Color(0xFFF8FAFC));
        }
        c.drawCircle(o, 1.1 * k, Paint()..color = const Color(0xFFA3E635));
      }
    }
  }

  void _mungFlowers(Canvas c, List<Offset> pts, int n, double ppc) {
    final _PlantSpecies p0 = sp;
    final double bloom = _sm(p0.flowerDay.toDouble(), p0.flowerDay + 5.0, day);
    final double ripe = fruiting ? _sm(p0.fruitDay.toDouble(), p0.fruitDay + 12.0, day) : 0;
    final double k = (ppc / 4).clamp(0.8, 1.8);
    for (int i = 0; i < 4; i++) {
      final double f = 0.55 + i * 0.1;
      final Offset at = pts[(f * (pts.length - 1)).round().clamp(1, pts.length - 1)];
      final double sg = i.isEven ? -1 : 1;
      if (fruiting) {
        // polong ramping menggantung, hijau → hitam kecokelatan saat masak
        for (int j = 0; j < 2; j++) {
          final Offset o = at + Offset(sg * (4 + j * 4) * k, 2);
          final double len = (12 + 14 * _sm(p0.fruitDay.toDouble(), p0.fruitDay + 6.0, day)) * k;
          final Offset end = o + Offset(sg * (3 + j * 2) * k, len);
          final Color pc = _mix(const Color(0xFF4D7C0F), const Color(0xFF1C1917), ripe);
          c.drawLine(o, end, Paint()
            ..color = pc
            ..strokeWidth = 2.6 * k
            ..strokeCap = StrokeCap.round);
          for (int b = 1; b < 6; b++) {
            c.drawCircle(Offset.lerp(o, end, b / 6)!, 1.2 * k, Paint()..color = _mix(pc, Colors.white, 0.12));
          }
        }
      } else {
        // bunga kupu-kupu kuning kecil
        final Offset o = at + Offset(sg * 5 * k, -2 * k);
        c.drawOval(Rect.fromCenter(center: o, width: 6 * k * bloom + 1, height: 5 * k * bloom + 1), Paint()..color = const Color(0xFFFACC15));
        c.drawOval(Rect.fromCenter(center: o + Offset(sg * 1.5 * k, 1.5 * k), width: 3.5 * k * bloom + 0.5, height: 3 * k * bloom + 0.5), Paint()..color = const Color(0xFFEAB308));
      }
    }
  }

  void _cornParts(Canvas c, List<Offset> pts, double ppc) {
    final _PlantSpecies p0 = sp;
    final double bloom = _sm(p0.flowerDay.toDouble(), p0.flowerDay + 6.0, day);
    final double ripe = fruiting ? _sm(p0.fruitDay.toDouble(), p0.fruitDay + 8.0, day) : 0;
    final double k = (ppc / 1.1).clamp(0.8, 2.0);
    // malai jantan (tassel) bercabang di pucuk
    final Offset top = pts.last;
    final Paint tp = Paint()
      ..color = _mix(const Color(0xFFD9F99D), const Color(0xFFD4A35A), bloom)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    c.drawLine(top, top + Offset(0, -22 * k * bloom), tp);
    for (int i = 0; i < 6; i++) {
      final double sg = i.isEven ? 1 : -1;
      final Offset o = top + Offset(0, -(5 + i * 3) * k * bloom);
      final Offset e = o + Offset(sg * (9 - i) * k * bloom, (5 - i * 0.4) * k * bloom);
      c.drawLine(o, e, tp);
    }
    // tongkol di ketiak daun tengah: kelobot + rambut jagung
    final Offset at = pts[(pts.length * 0.5).round()];
    final Offset ear = at + Offset(5 * k, -8 * k);
    final double eh = (16 + 14 * _sm(p0.flowerDay.toDouble(), p0.fruitDay + 4.0, day)) * k, ew = 7 * k;
    c.save();
    c.translate(ear.dx, ear.dy);
    c.rotate(0.35);
    final Rect r = Rect.fromCenter(center: Offset.zero, width: ew, height: eh);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(ew / 2)), Paint()..shader = ui.Gradient.linear(r.centerLeft, r.centerRight, [const Color(0xFF65A30D), const Color(0xFFA3E635), const Color(0xFF4D7C0F)], const [0, 0.5, 1]));
    if (ripe > 0) {
      final Rect kr = Rect.fromLTWH(-ew * 0.28, -eh / 2 + 1, ew * 0.56, eh * 0.35 * ripe);
      c.drawRRect(RRect.fromRectAndRadius(kr, Radius.circular(ew * 0.25)), Paint()..color = const Color(0xFFFACC15));
    }
    final Paint silk = Paint()
      ..color = _mix(const Color(0xFFFDE68A), const Color(0xFF92400E), ripe)
      ..strokeWidth = 0.8;
    for (int i = -2; i <= 2; i++) {
      c.drawLine(Offset(i * 0.8, -eh / 2), Offset(i * 2.5 + 2, -eh / 2 - 8 * k), silk);
    }
    c.restore();
  }

  void _ricePanicle(Canvas c, Offset top, double ppc, int k) {
    final _PlantSpecies p0 = sp;
    final double bloom = _sm(p0.flowerDay.toDouble(), p0.flowerDay + 6.0, day);
    final double ripe = fruiting ? _sm(p0.fruitDay.toDouble(), p0.fruitDay + 8.0, day) : 0;
    final double s = (ppc / 2).clamp(0.8, 2.0);
    final double sg = k.isEven ? 1 : -1;
    final Color grain = _mix(const Color(0xFF84CC16), const Color(0xFFE2B33C), ripe);
    // malai melengkung menunduk makin berat saat bulir terisi
    final double len = 26 * s * bloom;
    final Offset c1 = top + Offset(sg * len * 0.35, -len * 0.4);
    final Offset end = top + Offset(sg * len * 0.8, -len * 0.2 + len * (0.35 + 0.5 * ripe));
    final Path stalk = Path()
      ..moveTo(top.dx, top.dy)
      ..quadraticBezierTo(c1.dx, c1.dy, end.dx, end.dy);
    c.drawPath(
        stalk,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = _mix(grain, Colors.black, 0.2));
    for (int i = 2; i <= 14; i++) {
      final double t = i / 14;
      final double u = 1 - t;
      final Offset q = top * (u * u) + c1 * (2 * u * t) + end * (t * t);
      for (final double side in const [-1.0, 1.0]) {
        final Offset g = q + Offset(side * 2.2 * s, 2.4 * s + ripe * 1.5);
        c.save();
        c.translate(g.dx, g.dy);
        c.rotate(side * 0.5 + 0.3 * ripe);
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: 2.2 * s, height: 4.4 * s), Paint()..color = grain);
        c.restore();
      }
    }
  }
}

enum _Shape { ovate, lanceolate, cordate, cotyledon }

// ============================================================================
// 2. FOTOSINTESIS (INGENHOUSZ)
// ============================================================================
class FotosintesisExp extends PhysExperiment {
  @override
  String get id => 'fotosintesis';
  @override
  String get title => 'Fotosintesis (Percobaan Ingenhousz)';
  @override
  String get category => 'Tumbuhan';
  @override
  String get subtitle => 'Hydrilla, gelembung O₂, faktor pembatas';
  @override
  IconData get icon => Icons.wb_sunny_rounded;
  @override
  String get clock => '${fmt(t, 1)} menit';

  static const List<String> colors = ['Putih', 'Merah', 'Biru', 'Hijau'];
  static const List<double> colorEff = [1.0, 0.85, 0.95, 0.2];
  static const List<int> colorVal = [0xFFFFFBEB, 0xFFEF4444, 0xFF3B82F6, 0xFF22C55E];
  double volume = 0; // mL O2
  double _bubAcc = 0;
  final List<List<double>> bubbles = <List<double>>[];
  final math.Random _rnd = math.Random(5);
  final PhysSeries sV = PhysSeries('O₂ terkumpul (mL)', PD.cyan);

  FotosintesisExp() {
    addParam(PhysParam('I', 'Intensitas cahaya', unit: '%', min: 0, max: 100, step: 5, value: 70, decimals: 0));
    addParam(PhysParam('col', 'Warna cahaya', value: 0, choices: colors));
    addParam(PhysParam('co2', 'CO₂ (NaHCO₃)', unit: '%', min: 0, max: 2, step: 0.1, value: 0.5));
    addParam(PhysParam('T', 'Suhu air', unit: '°C', min: 5, max: 50, step: 1, value: 28, decimals: 0));
    reset();
  }

  double get fLight {
    final double i = v('I') / 100;
    return i / (i + 0.25) * 1.25 * colorEff[choice('col')];
  }

  double get fCO2 {
    final double c0 = v('co2') + 0.03; // CO2 terlarut alami
    return (c0 / (c0 + 0.3)) / (2.03 / 2.33);
  }

  double get fTemp {
    final double tt = v('T');
    if (tt >= 47) return 0;
    return math.exp(-math.pow((tt - 30) / 11, 2).toDouble()) * (tt > 40 ? 1 - (tt - 40) / 7 : 1);
  }

  /// gelembung per menit
  double get rate => 60 * math.min(fLight, math.min(fCO2, fTemp)) * (0.6 + 0.4 * fLight * fCO2 * fTemp);

  String get limiting {
    final Map<String, double> f = {'cahaya': fLight, 'CO₂': fCO2, 'suhu': fTemp};
    final MapEntry<String, double> m = f.entries.reduce((a, b) => a.value <= b.value ? a : b);
    if (m.value > 0.85) return 'tidak ada (mendekati maksimum)';
    return m.key;
  }

  @override
  List<PhysSeries> get series => [sV];
  @override
  String get graphX => 'waktu (menit)';
  @override
  String get graphY => 'volume O₂ (mL)';

  @override
  void reset() {
    resetClock();
    volume = 0;
    bubbles.clear();
  }

  @override
  void step(double dt) {
    t += dt; // 1 detik = 1 menit
    volume += rate * 0.02 * dt;
    _bubAcc += dt * rate / 6;
    while (_bubAcc >= 1) {
      _bubAcc -= 1;
      bubbles.add(<double>[_rnd.nextDouble(), 0.0, 1.5 + _rnd.nextDouble() * 2]);
    }
    for (final List<double> b in bubbles) {
      b[1] += dt * 0.55;
    }
    bubbles.removeWhere((b) => b[1] >= 1);
    sampleEvery(dt, 0.25, () => sV.add(t, volume));
  }

  @override
  List<PhysReadout> readouts() => [
        PhysReadout('Laju fotosintesis', fmt(rate, 1), 'gelembung/menit', PD.green),
        PhysReadout('O₂ terkumpul', fmt(volume, 2), 'mL', PD.cyan),
        PhysReadout('Faktor pembatas', limiting, '', PD.amber),
        PhysReadout('Cahaya · CO₂ · suhu', '${fmt(fLight * 100, 0)} · ${fmt(fCO2 * 100, 0)} · ${fmt(fTemp * 100, 0)} %'),
        PhysReadout('Waktu', fmt(t, 1), 'menit'),
      ];

  @override
  List<String> formulas() => [
        '6CO₂ + 6H₂O —(cahaya, klorofil)→ C₆H₁₂O₆ + 6O₂',
        'Reaksi terang (tilakoid): fotolisis air → O₂ (gelembung yang teramati), ATP, NADPH',
        'Reaksi gelap / siklus Calvin (stroma): CO₂ diikat RuBisCO → glukosa',
        'Hukum faktor pembatas (Blackman): laju ditentukan faktor yang paling kurang → sekarang: $limiting',
        'Klorofil menyerap cahaya merah & biru, memantulkan hijau → cahaya hijau paling tidak efektif',
      ];

  @override
  String get theory => 'Percobaan Ingenhousz membuktikan fotosintesis menghasilkan oksigen: tanaman air Hydrilla di bawah corong mengeluarkan gelembung yang terkumpul di tabung reaksi (bara lidi menyala bila didekatkan). '
      'NaHCO₃ menambah CO₂ terlarut. Naikkan intensitas cahaya: laju naik lalu mendatar karena faktor lain menjadi pembatas. '
      'Suhu terlalu tinggi merusak enzim sehingga laju turun drastis.';

  @override
  void paint(Canvas c, Size s) {
    final double k = PD.k(s);
    final double by = PD.lab(c, s);
    final double bw = math.min(s.width * 0.34, 260.0), bh = math.min(by - PD.safeTop - 30 * k - 30, 300.0);
    final double cx = s.width * 0.52;
    final Rect beaker = Rect.fromLTWH(cx - bw / 2, by - bh - 4, bw, bh);
    final Rect water = Rect.fromLTRB(beaker.left + 3, beaker.top + bh * 0.12, beaker.right - 3, beaker.bottom - 3);
    final Color wc = Color.alphaBlend(const Color(0x5560A5FA).withOpacity((v('co2') / 2).clamp(0.0, 1.0)), const Color(0x553B82F6));
    c.drawRect(water, Paint()..shader = ui.Gradient.linear(water.topCenter, water.bottomCenter, [wc.withOpacity(wc.opacity * 0.7), wc]));
    c.drawLine(water.topLeft, water.topRight, Paint()
      ..color = Colors.white.withOpacity(0.45)
      ..strokeWidth = 1.2);
    // lampu meja
    final Color lc = Color(colorVal[choice('col')]);
    final double li = v('I') / 100;
    final Offset lamp = Offset(math.max(beaker.left - 70 * k - 20, 26 + 14 * k), beaker.top + bh * 0.4);
    if (li > 0) {
      final Path beam = Path()
        ..moveTo(lamp.dx + 14 * k, lamp.dy - 18 * k)
        ..lineTo(beaker.right, beaker.top + 10)
        ..lineTo(beaker.right, beaker.bottom - 10)
        ..lineTo(lamp.dx + 14 * k, lamp.dy + 18 * k)
        ..close();
      c.drawPath(beam, Paint()..shader = ui.Gradient.linear(lamp, Offset(beaker.right, lamp.dy), [lc.withOpacity(0.28 * li), lc.withOpacity(0.06 * li)]));
      c.drawCircle(lamp + Offset(16 * k, 0), 34 * k, Paint()..shader = ui.Gradient.radial(lamp + Offset(16 * k, 0), 34 * k, [lc.withOpacity(0.5 * li), lc.withOpacity(0)]));
    }
    final Paint arm = Paint()
      ..color = const Color(0xFF64748B)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final Offset elbow = Offset(lamp.dx - 18 * k, lamp.dy + (by - lamp.dy) * 0.45);
    c.drawLine(lamp + Offset(-6 * k, 12 * k), elbow, arm);
    c.drawLine(elbow, Offset(lamp.dx - 6 * k, by - 6), arm);
    c.drawCircle(elbow, 3.5, Paint()..color = const Color(0xFF94A3B8));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(lamp.dx - 6 * k, by - 4), width: 44 * k + 6, height: 8), const Radius.circular(4)), Paint()..color = const Color(0xFF334155));
    final Path shade = Path()
      ..moveTo(lamp.dx - 22 * k, lamp.dy - 12 * k)
      ..lineTo(lamp.dx + 12 * k, lamp.dy - 24 * k)
      ..lineTo(lamp.dx + 12 * k, lamp.dy + 24 * k)
      ..lineTo(lamp.dx - 22 * k, lamp.dy + 12 * k)
      ..close();
    c.drawPath(shade, Paint()..shader = ui.Gradient.linear(lamp - Offset(0, 24 * k), lamp + Offset(0, 24 * k), const [Color(0xFF7C8898), Color(0xFF3A414D)]));
    c.drawCircle(lamp + Offset(14 * k, 0), 12 * k, Paint()..color = Color.alphaBlend(lc.withOpacity(li), const Color(0xFF475569)));
    // corong kaca terbalik & tabung reaksi
    final double fy = beaker.bottom - bh * 0.45;
    final Path funnelFill = Path()
      ..moveTo(cx - bw * 0.35, beaker.bottom - 14)
      ..lineTo(cx - 12, fy)
      ..lineTo(cx + 12, fy)
      ..lineTo(cx + bw * 0.35, beaker.bottom - 14)
      ..close();
    c.drawPath(funnelFill, Paint()..color = Colors.white.withOpacity(0.06));
    final Path funnel = Path()
      ..moveTo(cx - bw * 0.35, beaker.bottom - 14)
      ..lineTo(cx - 12, fy)
      ..lineTo(cx - 12, water.top + 10)
      ..moveTo(cx + 12, water.top + 10)
      ..lineTo(cx + 12, fy)
      ..lineTo(cx + bw * 0.35, beaker.bottom - 14);
    c.drawPath(funnel, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withOpacity(0.55));
    final Rect tube = Rect.fromLTWH(cx - 14, beaker.top - bh * 0.22, 28, fy - (beaker.top - bh * 0.22) + 20);
    final double gasFrac = (volume / 8).clamp(0.0, 1.0);
    c.drawRect(Rect.fromLTRB(tube.left + 2, tube.top + 2, tube.right - 2, tube.bottom - 2), Paint()..color = wc.withOpacity(0.5));
    c.drawRect(Rect.fromLTRB(tube.left + 2, tube.top + 2, tube.right - 2, tube.top + 2 + (tube.height - 4) * gasFrac), Paint()..color = const Color(0xFF1B2230));
    c.drawLine(Offset(tube.left + 2, tube.top + 2 + (tube.height - 4) * gasFrac), Offset(tube.right - 2, tube.top + 2 + (tube.height - 4) * gasFrac), Paint()
      ..color = Colors.white.withOpacity(0.5)
      ..strokeWidth = 1);
    c.drawRRect(RRect.fromRectAndRadius(tube, const Radius.circular(12)), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = Colors.white.withOpacity(0.65));
    c.drawLine(Offset(tube.left + 6, tube.top + 10), Offset(tube.left + 6, tube.bottom - 10), Paint()
      ..color = Colors.white.withOpacity(0.15)
      ..strokeWidth = 2.5);
    final double pillX = math.min(tube.right + 56, s.width - 60);
    PD.pill(c, 'O₂: ${fmt(volume, 2)} mL', Offset(pillX, tube.top + 18), color: PD.cyan, border: PD.cyan, size: 10.5);
    // Hydrilla: batang melengkung dengan daun berkarang
    final double vigor = (rate / 60).clamp(0.2, 1.0);
    final Color hc = Color.alphaBlend(const Color(0xFF1F8A4C).withOpacity(vigor), const Color(0xFF7FAF3A));
    for (int st = -1; st <= 1; st++) {
      final Offset b0 = Offset(cx + st * 18.0, beaker.bottom - 8);
      final Offset b1 = Offset(cx + st * 4.0, fy + 20);
      final double sway = math.sin(t * 1.5 + st) * 3;
      final Offset mid = Offset.lerp(b0, b1, 0.5)! + Offset(st * 8 + sway, 0);
      final Path stem = Path()
        ..moveTo(b0.dx, b0.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, b1.dx + sway * 0.5, b1.dy);
      c.drawPath(stem, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = Color.alphaBlend(Colors.black.withOpacity(0.2), hc));
      for (int kk = 1; kk < 10; kk++) {
        final double f = kk / 10;
        final Offset o = Offset((1 - f) * (1 - f) * b0.dx + 2 * (1 - f) * f * mid.dx + f * f * (b1.dx + sway * 0.5), (1 - f) * (1 - f) * b0.dy + 2 * (1 - f) * f * mid.dy + f * f * b1.dy);
        for (int w = 0; w < 4; w++) {
          final double a = w * math.pi / 2 + kk * 0.5 + math.sin(t * 2 + kk) * 0.06;
          final Offset tip = o + Offset(math.cos(a) * 9, math.sin(a) * 3.5 - 2);
          c.drawLine(o, tip, Paint()
            ..color = w.isEven ? hc : Color.alphaBlend(Colors.white.withOpacity(0.15), hc)
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round);
        }
      }
    }
    // gelembung oksigen
    for (final List<double> b in bubbles) {
      final double x = cx + (b[0] - 0.5) * 14;
      final double y = ui.lerpDouble(fy + 30, tube.top + 6 + (tube.height - 4) * gasFrac, b[1])!;
      c.drawCircle(Offset(x, y), b[2], Paint()..color = Colors.white.withOpacity(0.2));
      c.drawCircle(Offset(x, y), b[2], Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withOpacity(0.85));
    }
    // dinding gelas kimia
    c.drawPath(
        Path()
          ..moveTo(beaker.left - 5, beaker.top)
          ..lineTo(beaker.left, beaker.top + 5)
          ..lineTo(beaker.left, beaker.bottom - 8)
          ..quadraticBezierTo(beaker.left, beaker.bottom, beaker.left + 8, beaker.bottom)
          ..lineTo(beaker.right - 8, beaker.bottom)
          ..quadraticBezierTo(beaker.right, beaker.bottom, beaker.right, beaker.bottom - 8)
          ..lineTo(beaker.right, beaker.top),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white.withOpacity(0.55));
    c.drawRect(Rect.fromLTWH(beaker.right - 10, beaker.top + 12, 3, bh * 0.7), Paint()..color = Colors.white.withOpacity(0.1));
    PD.text(c, 'Hydrilla', Offset(beaker.left + 8, beaker.bottom - 22), size: 10.5, color: Colors.white70);
    final double dr = 22 * k + 10;
    PD.dial(c, Offset(math.min(beaker.right + dr + 18, s.width - dr - 10), by - dr - 20), dr, rate, 0, 60, label: 'gel./mnt', color: PD.green);
    PD.pillLeft(c, 'Faktor pembatas: $limiting', const Offset(12, 12), color: PD.amber, maxWidth: s.width * 0.6);
  }
}

// ============================================================================
// 3. JARINGAN & ANATOMI TUMBUHAN
// ============================================================================
class JaringanTumbuhanExp extends PhysExperiment {
  @override
  String get id => 'jaringan_tumbuhan';
  @override
  String get title => 'Jaringan & Anatomi Tumbuhan';
  @override
  String get category => 'Tumbuhan';
  @override
  String get subtitle => 'Penampang akar, batang, daun; stomata & transpirasi';
  @override
  IconData get icon => Icons.grass_rounded;

  static const Map<String, String> info = {
    'Epidermis': 'Lapisan terluar pelindung; pada akar membentuk rambut akar penyerap air, pada daun berkutikula & bermulut daun (stomata).',
    'Korteks': 'Jaringan dasar (parenkim) penyimpan cadangan makanan & air, di antara epidermis dan stele.',
    'Endodermis': 'Lapisan dengan pita Kaspari yang mengatur air & mineral masuk ke pembuluh.',
    'Xilem': 'Pembuluh kayu: mengangkut air & mineral dari akar ke daun (satu arah, ke atas).',
    'Floem': 'Pembuluh tapis: mengangkut hasil fotosintesis (gula) ke seluruh tubuh tumbuhan.',
    'Kambium': 'Jaringan meristem lateral (hanya dikotil): membelah ke dalam (xilem) & ke luar (floem) → batang membesar, lingkaran tahun.',
    'Empulur': 'Parenkim di pusat batang/akar monokotil untuk menyimpan cadangan makanan.',
    'Palisade': 'Jaringan tiang: sel memanjang rapat, paling banyak kloroplas → tempat utama fotosintesis.',
    'Bunga karang': 'Jaringan spons: sel longgar dengan ruang antarsel untuk pertukaran gas.',
    'Stomata': 'Mulut daun diapit dua sel penjaga; membuka saat terang (sel penjaga turgid) untuk pertukaran CO₂/O₂ dan penguapan air.',
    'Berkas pembuluh': 'Kumpulan xilem & floem. Dikotil: kolateral terbuka (ada kambium) melingkar; monokotil: kolateral tertutup, tersebar.',
  };

  String selected = 'Xilem';
  final List<MapEntry<Path, String>> _regions = <MapEntry<Path, String>>[];
  final PhysSeries sTr = PhysSeries('aliran air (relatif)', PD.cyan);

  JaringanTumbuhanExp() {
    addParam(PhysParam('organ', 'Organ', value: 2, choices: const ['Akar', 'Batang', 'Daun']));
    addParam(PhysParam('kelas', 'Kelas', value: 0, choices: const ['Dikotil', 'Monokotil']));
    addParam(PhysParam('light', 'Cahaya', unit: '%', min: 0, max: 100, step: 5, value: 80, decimals: 0, resets: false));
    addParam(PhysParam('hum', 'Kelembapan udara', unit: '%', min: 10, max: 100, step: 5, value: 50, decimals: 0, resets: false));
    addParam(PhysParam('wind', 'Angin', unit: '%', min: 0, max: 100, step: 5, value: 20, decimals: 0, resets: false));
    reset();
  }

  bool get dicot => choice('kelas') == 0;
  int get organ => choice('organ');
  double get stomata => (0.1 + 0.9 * v('light') / 100) * (v('hum') > 90 ? 0.7 : 1);
  double get transpiration => stomata * (1.2 - v('hum') / 100) * (1 + v('wind') / 100) * 0.9;

  @override
  String? get hint => 'Ketuk bagian jaringan untuk melihat fungsinya';

  @override
  List<PhysSeries> get series => [sTr];
  @override
  String get graphY => 'laju transpirasi (relatif)';

  @override
  void reset() {
    resetClock();
    selected = organ == 2 ? 'Stomata' : 'Xilem';
  }

  @override
  void step(double dt) {
    t += dt;
    sampleEvery(dt, 0.1, () => sTr.add(t, transpiration));
  }

  @override
  List<PhysReadout> readouts() => [
        PhysReadout('Jaringan dipilih', selected, '', PD.amber),
        PhysReadout('Fungsi', info[selected] ?? ''),
        PhysReadout('Bukaan stomata', fmt(stomata * 100, 0), '%', PD.green),
        PhysReadout('Laju transpirasi', fmt(transpiration, 2), '(relatif)', PD.cyan),
        PhysReadout('Berkas pembuluh', organ == 0 ? 'radial (xilem & floem berselang)' : (dicot ? 'kolateral terbuka, melingkar' : 'kolateral tertutup, tersebar')),
      ];

  @override
  List<String> formulas() => [
        if (organ == 0) dicot ? 'Akar dikotil: xilem berbentuk bintang di pusat, tanpa empulur; ada kambium.' : 'Akar monokotil: xilem & floem melingkar berselang-seling mengelilingi empulur.',
        if (organ == 1) dicot ? 'Batang dikotil: berkas pembuluh tersusun melingkar, ada kambium → dapat membesar (lingkaran tahun).' : 'Batang monokotil: berkas pembuluh tersebar, tanpa kambium → tidak membesar.',
        if (organ == 2) 'Daun: epidermis atas (kutikula) → palisade → bunga karang → epidermis bawah (stomata).',
        'Transpirasi naik bila cahaya terang, udara kering, suhu tinggi, berangin; turun bila lembap.',
        'Aliran air: tanah → rambut akar → korteks → endodermis → xilem → daun → stomata (daya tarik transpirasi, kohesi-adhesi, tekanan akar).',
      ];

  @override
  String get theory => 'Tumbuhan tersusun atas jaringan meristem (membelah) dan jaringan dewasa: pelindung (epidermis), dasar (parenkim), penguat (kolenkim, sklerenkim), dan pengangkut (xilem, floem). '
      'Amati perbedaan susunan berkas pembuluh dikotil dan monokotil pada akar dan batang. Pada daun, ubah cahaya, kelembapan, dan angin untuk melihat stomata membuka/menutup dan uap air keluar.';

  @override
  bool hitTest(Offset pos, Size size) {
    for (final MapEntry<Path, String> r in _regions.reversed) {
      if (r.key.contains(pos)) {
        selected = r.value;
        return true;
      }
    }
    return false;
  }

  Path _reg(Path p, String name) {
    _regions.add(MapEntry(p, name));
    return p;
  }

  Paint _hl(String name, Color base) => Paint()..color = name == selected ? Color.lerp(base, Colors.white, 0.35)! : base;

  @override
  void paint(Canvas c, Size s) {
    _regions.clear();
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF0B1120));
    // bingkai mikroskop
    final Offset o = Offset(s.width * 0.45, s.height * 0.5);
    final double rr0 = math.min(s.width * 0.4, s.height * 0.46);
    c.drawCircle(o, rr0 + 10, Paint()..color = const Color(0xFF1F2937));
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: o, radius: rr0)));
    c.drawCircle(o, rr0, Paint()..color = const Color(0xFFF7F3E8));
    if (organ == 2) {
      _leaf(c, o, rr0);
    } else {
      _round(c, o, rr0 * 0.92);
    }
    // vinyet lensa mikroskop
    c.drawCircle(o, rr0, Paint()..shader = ui.Gradient.radial(o, rr0, [Colors.black.withOpacity(0), Colors.black.withOpacity(0), Colors.black.withOpacity(0.45)], const [0, 0.78, 1]));
    c.restore();
    c.drawCircle(
        o,
        rr0 + 4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..shader = ui.Gradient.linear(o - Offset(0, rr0), o + Offset(0, rr0), const [Color(0xFF3A414D), Color(0xFF0F131A)]));
    PD.text(c, 'Penampang melintang ${['akar', 'batang', 'daun'][organ]} ${dicot ? 'dikotil' : 'monokotil'} (100×)', const Offset(14, 12), size: 11.5, color: PD.ink, maxWidth: s.width - 150);
    PD.pillLeft(c, selected, Offset(12, s.width < 480 ? 46 : 32), color: PD.amber, size: 10.5);
    // legenda
    final List<MapEntry<String, Color>> leg = organ == 2
        ? const [MapEntry('Epidermis', Color(0xFFE5E7EB)), MapEntry('Palisade', Color(0xFF4ADE80)), MapEntry('Bunga karang', Color(0xFF86EFAC)), MapEntry('Xilem', Color(0xFF60A5FA)), MapEntry('Floem', Color(0xFFF59E0B)), MapEntry('Stomata', Color(0xFF16A34A))]
        : const [MapEntry('Epidermis', Color(0xFFE5E7EB)), MapEntry('Korteks', Color(0xFFFDE68A)), MapEntry('Endodermis', Color(0xFFB45309)), MapEntry('Xilem', Color(0xFF60A5FA)), MapEntry('Floem', Color(0xFFF59E0B)), MapEntry('Kambium', Color(0xFFEF4444)), MapEntry('Empulur', Color(0xFFFEF3C7))];
    double ly = s.height * 0.2;
    for (final MapEntry<String, Color> e in leg) {
      c.drawRect(Rect.fromLTWH(s.width * 0.82, ly, 14, 14), Paint()..color = e.value);
      PD.text(c, e.key, Offset(s.width * 0.82 + 20, ly), size: 11, color: e.key == selected ? PD.amber : PD.ink, bold: e.key == selected);
      ly += 22;
    }
  }

  void _cells(Canvas c, Offset o, double r0, double r1, double cellR, Color col, String name) {
    final Path ring = Path()
      ..addOval(Rect.fromCircle(center: o, radius: r1))
      ..addOval(Rect.fromCircle(center: o, radius: r0))
      ..fillType = PathFillType.evenOdd;
    _reg(ring, name);
    final Paint fill = _hl(name, col);
    final Paint wall = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0xFF78716C);
    for (double rr = r0 + cellR; rr < r1; rr += cellR * 1.8) {
      final int n = (2 * math.pi * rr / (cellR * 1.9)).floor();
      for (int i = 0; i < n; i++) {
        final double a = i / n * 2 * math.pi + rr * 0.05;
        final Offset q = o + Offset(math.cos(a), math.sin(a)) * rr;
        c.drawCircle(q, cellR * 0.92, fill);
        c.drawCircle(q, cellR * 0.92, wall);
      }
    }
  }

  void _bundle(Canvas c, Offset at, double size, double angle, bool cambium) {
    final Offset u = Offset(math.cos(angle), math.sin(angle));
    final Offset xyl = at - u * size * 0.35, flo = at + u * size * 0.45;
    final Path xp = Path()..addOval(Rect.fromCircle(center: xyl, radius: size * 0.5));
    final Path fp = Path()..addOval(Rect.fromCircle(center: flo, radius: size * 0.38));
    _reg(xp, 'Xilem');
    _reg(fp, 'Floem');
    c.drawPath(fp, _hl('Floem', const Color(0xFFF59E0B)));
    c.drawPath(xp, _hl('Xilem', const Color(0xFF60A5FA)));
    for (int i = 0; i < 4; i++) {
      c.drawCircle(xyl + Offset((i - 1.5) * size * 0.2, (i.isEven ? -1 : 1) * size * 0.12), size * 0.12, Paint()..color = const Color(0xFF1E3A8A));
    }
    if (cambium) {
      c.drawLine(at + u * size * 0.05 + Offset(-u.dy, u.dx) * size * 0.45, at + u * size * 0.05 - Offset(-u.dy, u.dx) * size * 0.45, _hl('Kambium', const Color(0xFFEF4444))..strokeWidth = 2.5);
    }
    // aliran air (titik biru) & gula (oranye) — tampak berdenyut
    final double ph = (t * 1.5 + at.dx * 0.01) % 1.0;
    c.drawCircle(xyl, size * 0.18 * (0.6 + 0.4 * math.sin(ph * math.pi * 2)), Paint()..color = const Color(0xCCBFDBFE));
    c.drawCircle(flo, size * 0.12 * (0.6 + 0.4 * math.cos(ph * math.pi * 2)), Paint()..color = const Color(0xCCFEF3C7));
  }

  void _round(Canvas c, Offset o, double rr0) {
    final bool root = organ == 0;
    _cells(c, o, rr0 * 0.9, rr0, rr0 * 0.035, const Color(0xFFE5E7EB), 'Epidermis');
    if (root) {
      for (int i = 0; i < 26; i++) {
        final double a = i / 26 * 2 * math.pi;
        c.drawLine(o + Offset(math.cos(a), math.sin(a)) * rr0 * 0.98, o + Offset(math.cos(a), math.sin(a)) * rr0 * 1.2, Paint()
          ..color = const Color(0xFFD6D3D1)
          ..strokeWidth = 2);
      }
    }
    final double stele = root ? rr0 * 0.42 : rr0 * 0.82;
    _cells(c, o, stele, rr0 * 0.9, rr0 * 0.05, const Color(0xFFFDE68A), 'Korteks');
    if (root) {
      _cells(c, o, stele * 0.92, stele, rr0 * 0.025, const Color(0xFFB45309), 'Endodermis');
      if (dicot) {
        final Path pith = Path()..addOval(Rect.fromCircle(center: o, radius: stele * 0.9));
        c.drawPath(pith, Paint()..color = const Color(0xFFFEF9C3));
        // xilem bintang (4 lengan) & floem di antaranya
        final Path star = Path();
        for (int i = 0; i < 8; i++) {
          final double a = i / 8 * 2 * math.pi;
          final double rr = i.isEven ? stele * 0.8 : stele * 0.22;
          final Offset q = o + Offset(math.cos(a), math.sin(a)) * rr;
          if (i == 0) {
            star.moveTo(q.dx, q.dy);
          } else {
            star.lineTo(q.dx, q.dy);
          }
        }
        star.close();
        _reg(star, 'Xilem');
        c.drawPath(star, _hl('Xilem', const Color(0xFF60A5FA)));
        for (int i = 0; i < 4; i++) {
          final double a = (i + 0.5) / 4 * 2 * math.pi;
          final Path f = Path()..addOval(Rect.fromCircle(center: o + Offset(math.cos(a), math.sin(a)) * stele * 0.6, radius: stele * 0.16));
          _reg(f, 'Floem');
          c.drawPath(f, _hl('Floem', const Color(0xFFF59E0B)));
        }
      } else {
        final Path pith = Path()..addOval(Rect.fromCircle(center: o, radius: stele * 0.55));
        _reg(pith, 'Empulur');
        c.drawPath(pith, _hl('Empulur', const Color(0xFFFEF3C7)));
        for (int i = 0; i < 14; i++) {
          final double a = i / 14 * 2 * math.pi;
          final bool x = i.isEven;
          final Path q = Path()..addOval(Rect.fromCircle(center: o + Offset(math.cos(a), math.sin(a)) * stele * 0.74, radius: stele * 0.1));
          _reg(q, x ? 'Xilem' : 'Floem');
          c.drawPath(q, _hl(x ? 'Xilem' : 'Floem', x ? const Color(0xFF60A5FA) : const Color(0xFFF59E0B)));
        }
      }
    } else {
      if (dicot) {
        final Path pith = Path()..addOval(Rect.fromCircle(center: o, radius: rr0 * 0.62));
        _reg(pith, 'Empulur');
        c.drawPath(pith, _hl('Empulur', const Color(0xFFFEF9C3)));
        c.drawCircle(
            o,
            rr0 * 0.68,
            _hl('Kambium', const Color(0xFFEF4444))
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2);
        for (int i = 0; i < 12; i++) {
          final double a = i / 12 * 2 * math.pi;
          _bundle(c, o + Offset(math.cos(a), math.sin(a)) * rr0 * 0.68, rr0 * 0.11, a, true);
        }
      } else {
        final Path ground = Path()..addOval(Rect.fromCircle(center: o, radius: stele));
        _reg(ground, 'Korteks');
        final math.Random rnd = math.Random(11);
        for (int i = 0; i < 30; i++) {
          final double a = rnd.nextDouble() * 2 * math.pi, rr = math.sqrt(rnd.nextDouble()) * stele * 0.85;
          _bundle(c, o + Offset(math.cos(a), math.sin(a)) * rr, rr0 * 0.075, a, false);
        }
      }
    }
  }

  void _leaf(Canvas c, Offset o, double rr0) {
    final double l = o.dx - rr0, r = o.dx + rr0;
    final double top = o.dy - rr0 * 0.55, bottom = o.dy + rr0 * 0.55;
    final double h = bottom - top;
    // kutikula + epidermis atas
    final Rect epiU = Rect.fromLTRB(l, top, r, top + h * 0.1);
    _reg(Path()..addRect(epiU), 'Epidermis');
    c.drawRect(epiU, _hl('Epidermis', const Color(0xFFE5E7EB)));
    c.drawRect(Rect.fromLTRB(l, top - 4, r, top), Paint()..color = const Color(0xFFFDE68A));
    // palisade
    final Rect pal = Rect.fromLTRB(l, epiU.bottom, r, epiU.bottom + h * 0.32);
    _reg(Path()..addRect(pal), 'Palisade');
    final double cw = rr0 * 0.07;
    for (double x = l; x < r; x += cw) {
      final RRect cell = RRect.fromRectAndRadius(Rect.fromLTWH(x + 1, pal.top + 2, cw - 2, pal.height - 4), const Radius.circular(6));
      c.drawRRect(cell, _hl('Palisade', const Color(0xFF4ADE80)));
      for (int k = 0; k < 4; k++) {
        c.drawCircle(Offset(x + cw / 2, pal.top + 8 + k * (pal.height - 16) / 3), cw * 0.18, Paint()..color = const Color(0xFF15803D));
      }
    }
    // bunga karang
    final Rect spg = Rect.fromLTRB(l, pal.bottom, r, bottom - h * 0.1);
    _reg(Path()..addRect(spg), 'Bunga karang');
    final math.Random rnd = math.Random(4);
    for (int i = 0; i < 70; i++) {
      final Offset q = Offset(l + rnd.nextDouble() * (r - l), spg.top + 6 + rnd.nextDouble() * (spg.height - 12));
      c.drawOval(Rect.fromCenter(center: q, width: cw * 1.1, height: cw * 0.75), _hl('Bunga karang', const Color(0xFF86EFAC)));
    }
    // berkas pengangkut (tulang daun)
    _bundle(c, Offset(o.dx - rr0 * 0.35, spg.center.dy), rr0 * 0.12, math.pi / 2, dicot);
    // epidermis bawah + stomata
    final Rect epiL = Rect.fromLTRB(l, spg.bottom, r, bottom);
    _reg(Path()..addRect(epiL), 'Epidermis');
    c.drawRect(epiL, _hl('Epidermis', const Color(0xFFE5E7EB)));
    final double open = stomata;
    for (final double sx in [o.dx + rr0 * 0.15, o.dx + rr0 * 0.55]) {
      final Offset so = Offset(sx, epiL.center.dy);
      final Path st = Path()..addOval(Rect.fromCenter(center: so, width: 44, height: 26));
      _reg(st, 'Stomata');
      final double gap = 3 + 9 * open;
      c.drawOval(Rect.fromCenter(center: so - Offset(gap / 2 + 7, 0), width: 16, height: 24), _hl('Stomata', const Color(0xFF16A34A)));
      c.drawOval(Rect.fromCenter(center: so + Offset(gap / 2 + 7, 0), width: 16, height: 24), _hl('Stomata', const Color(0xFF16A34A)));
      // uap air keluar
      for (int k = 0; k < 6; k++) {
        final double ph = (t * (0.4 + transpiration * 0.8) + k / 6) % 1.0;
        if (k / 6 > open) continue;
        final Offset q = so + Offset(math.sin(k * 2.1 + t) * 8 * ph + v('wind') / 100 * 30 * ph, 10 + ph * 70);
        c.drawCircle(q, 3, Paint()..color = const Color(0xFF60A5FA).withOpacity(0.8 * (1 - ph)));
      }
      PD.text(c, 'H₂O ↓  CO₂ ↑', so + const Offset(0, 50), size: 10, color: const Color(0xFF1E3A8A), center: true);
    }
  }
}
