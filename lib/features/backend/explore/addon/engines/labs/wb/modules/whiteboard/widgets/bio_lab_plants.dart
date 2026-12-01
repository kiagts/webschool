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

  double day = 0, h = 0, hIdeal = 0;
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
    germinated = false;
    dead = false;
  }

  @override
  void step(double dt) {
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
    if (!germinated || h < 2) return 0;
    final double internode = sp.dicot ? 6 : 12;
    final int n = (h / internode).floor() + (sp.dicot ? 2 : 1);
    return dark ? math.min(n, 3) : math.min(n, sp.dicot ? 16 : 12);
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
    if (v('n') < 15) c = Color.lerp(c, const Color(0xFFD9F99D), 0.6)!;
    if (dark) c = Color.lerp(c, const Color(0xFFFEF9C3), 0.85)!;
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
  String get theory =>
      'Pertumbuhan adalah pertambahan ukuran yang tidak dapat kembali (irreversibel), sedangkan perkembangan adalah menuju kedewasaan (berbunga, berbuah). '
      'Bandingkan tanaman monokotil (jagung, padi) dan dikotil (kacang hijau, bunga matahari, cabai). '
      'Ubah faktor lingkungan dan amati grafiknya terhadap garis putus "kondisi ideal": di tempat gelap tanaman mengalami etiolasi, '
      'dari samping batang membengkok (fototropisme), kurang air tanaman layu, kurang nitrogen daun menguning (klorosis).';

  // ------------------------------------------------------------------ gambar
  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s, bench: 0.9);
    final _PlantSpecies p0 = sp;
    // pot terpotong
    final double potW = math.min(s.width * 0.34, 260.0), potH = s.height * 0.22;
    final double cx = s.width * 0.42;
    final double soilY = by - potH;
    final Path pot = Path()
      ..moveTo(cx - potW / 2, soilY)
      ..lineTo(cx + potW / 2, soilY)
      ..lineTo(cx + potW * 0.4, by)
      ..lineTo(cx - potW * 0.4, by)
      ..close();
    c.drawPath(pot, Paint()..shader = ui.Gradient.linear(Offset(0, soilY), Offset(0, by), const [Color(0xFF4A3220), Color(0xFF2B1D13)]));
    c.drawPath(
      pot,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFFC2410C),
    );
    // kelembapan tanah
    final double wet = v('water') / 100;
    c.drawPath(pot, Paint()..color = const Color(0xFF1E3A8A).withOpacity(0.25 * wet));
    // kotak gelap / cahaya
    final double scaleMax = math.max(p0.hMax * 1.3, 60.0);
    final double ppc = (soilY - 50) / scaleMax;
    if (dark) {
      c.drawRect(Rect.fromLTRB(cx - potW * 0.8, 20, cx + potW * 0.8, soilY), Paint()..color = Colors.black.withOpacity(0.55));
      PD.pill(c, 'Kotak gelap (tanpa cahaya)', Offset(cx, 36), color: Colors.white70);
    } else {
      final Offset sun = side ? Offset(s.width - 60, soilY - scaleMax * ppc * 0.45) : Offset(cx, 34);
      c.drawCircle(sun, 22, Paint()..color = const Color(0xFFFDE047));
      c.drawCircle(sun, 46, Paint()..shader = ui.Gradient.radial(sun, 46, [const Color(0x88FDE047), const Color(0x00FDE047)]));
      for (int i = 0; i < 6; i++) {
        final double a = side ? math.pi + (i - 2.5) * 0.12 : math.pi / 2 + (i - 2.5) * 0.18;
        c.drawLine(
          sun + Offset(math.cos(a), math.sin(a)) * 30,
          sun + Offset(math.cos(a), math.sin(a)) * 90,
          Paint()
            ..color = const Color(0x66FDE047)
            ..strokeWidth = 2,
        );
      }
    }
    // penggaris
    final double rx = cx - potW * 0.75;
    for (double cm = 0; cm <= scaleMax; cm += scaleMax > 120 ? 20 : 10) {
      final double yy = soilY - cm * ppc;
      c.drawLine(Offset(rx, yy), Offset(rx + 8, yy), Paint()..color = Colors.white38);
      PD.text(c, fmt(cm, 0), Offset(rx - 26, yy - 6), size: 9, color: PD.dim);
    }
    c.drawLine(Offset(rx, soilY), Offset(rx, soilY - scaleMax * ppc), Paint()..color = Colors.white24);
    PD.text(c, 'cm', Offset(rx - 4, soilY - scaleMax * ppc - 16), size: 9, color: PD.dim);

    final Offset base = Offset(cx, soilY);
    // biji & kecambah awal
    if (!germinated) {
      final double swell = 1 + 0.3 * _sm(0, 3, day);
      c.drawOval(Rect.fromCenter(center: base + const Offset(0, 14), width: 18 * swell, height: 12 * swell), Paint()..color = p0.dicot ? const Color(0xFF65A30D) : const Color(0xFFEAB308));
      PD.pill(c, status, Offset(cx, soilY + potH * 0.55), color: PD.amber, size: 10.5);
      return;
    }
    // akar
    final double rootLen = math.min(potH * 0.85, 10 + day * 3.0) * (dead && !dark ? 0.8 : 1);
    final Paint rootP = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFE7D3B0);
    if (p0.dicot) {
      c.drawLine(base, base + Offset(0, rootLen), rootP..strokeWidth = 3.5);
      for (int i = 1; i <= 7; i++) {
        final double yy = rootLen * i / 8;
        final double l = (rootLen - yy) * 0.5 + 6;
        final double dir = i.isEven ? 1 : -1;
        c.drawLine(base + Offset(0, yy), base + Offset(dir * l, yy + l * 0.45), rootP..strokeWidth = 1.4);
      }
    } else {
      for (int i = 0; i < 14; i++) {
        final double a = math.pi / 2 + (i - 6.5) * 0.12;
        final double l = rootLen * (0.65 + 0.35 * math.sin(i * 1.7).abs());
        final Path rp = Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(base.dx + math.cos(a) * l * 0.5 + math.sin(i * 2.0) * 6, base.dy + math.sin(a) * l * 0.5, base.dx + math.cos(a) * l, base.dy + math.sin(a) * l);
        c.drawPath(rp, rootP..strokeWidth = 1.3);
      }
    }
    // batang (tunas samping untuk padi)
    final int tillers = p0.name == 'Padi' ? math.min(5, 1 + (day / 12).floor()) : 1;
    final double bend = side && !dead ? _sm(5, 25, day) * 0.45 : 0;
    final double droop = (v('water') < 30 ? (30 - v('water')) / 30 : 0) + (dead ? 0.8 : 0);
    for (int k = 0; k < tillers; k++) {
      final double spread = tillers == 1 ? 0.0 : (k - (tillers - 1) / 2) * 0.14;
      _paintStem(c, base + Offset(spread * 20, 0), h * ppc * (1 - 0.08 * k.toDouble().abs()), spread, bend, droop, ppc, k == 0);
    }
    PD.pill(c, status, Offset(cx, soilY + potH * 0.55), color: dead ? PD.red : PD.amber, size: 10.5);
    PD.pill(c, '${p0.name} · hari ke-${fmt(day, 0)} · ${fmt(h, 1)} cm', Offset(cx, by + (s.height - by) / 2), color: Colors.white, size: 11);
  }

  void _paintStem(Canvas c, Offset base, double hp, double spread, double bend, double droop, double ppc, bool main) {
    final _PlantSpecies p0 = sp;
    final double thick = (dark ? 2.2 : (p0.dicot ? 3.2 : 5)) * (0.6 + 0.4 * math.min(1.0, hp / 120)) + (p0.name == 'Jagung' ? 3 : 0);
    const int segs = 24;
    final List<Offset> pts = <Offset>[];
    for (int i = 0; i <= segs; i++) {
      final double f = i / segs;
      final double ang = spread * 1.6 + bend * f * f; // radian dari vertikal (positif = ke kanan)
      final Offset prev = pts.isEmpty ? base : pts.last;
      pts.add(i == 0 ? base : prev + Offset(math.sin(ang), -math.cos(ang)) * (hp / segs));
    }
    final Color stemC = dark ? const Color(0xFFFEF3C7) : (dead ? const Color(0xFF78350F) : Color.lerp(p0.leaf, const Color(0xFF365314), 0.3)!);
    final Path path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final Offset q in pts.skip(1)) {
      path.lineTo(q.dx, q.dy);
    }
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thick
        ..strokeCap = StrokeCap.round
        ..color = stemC,
    );
    if (!main && p0.name != 'Padi') return;
    // daun
    final int n = main ? leafCount : math.max(1, leafCount - 2);
    final double leafScale = (dark ? 0.35 : 1.0) * (0.6 + 0.4 * math.min(1.0, h / (p0.hMax * 0.4)));
    for (int i = 0; i < n; i++) {
      final double f = p0.dicot ? (0.18 + 0.78 * (i + 1) / (n + 1)) : (0.1 + 0.85 * i / math.max(1, n));
      final int idx = (f * segs).round().clamp(1, segs);
      final Offset at = pts[idx];
      final double sideSign = i.isEven ? 1 : -1;
      final double young = 1 - 0.5 * (i / math.max(1, n)); // daun atas lebih kecil/muda
      if (p0.dicot) {
        _dicotLeaf(c, at, sideSign, leafScale * young * (main ? 1 : 0.8), droop);
      } else {
        _monocotLeaf(c, at, sideSign, leafScale * (0.7 + 0.3 * young), droop, p0.name == 'Jagung' ? 1.0 : 0.65);
      }
    }
    // bunga & buah
    final Offset top = pts.last;
    if (flowering && main) _flower(c, top, pts[(segs * 0.6).round()]);
    if (p0.name == 'Padi' && flowering) _panicle(c, top);
  }

  void _dicotLeaf(Canvas c, Offset at, double sgn, double k, double droop) {
    final _PlantSpecies p0 = sp;
    final Color col = leafColor;
    final double ang = -0.6 * sgn + sgn * droop * 1.1; // condong ke atas, terkulai bila layu
    final Offset dir = Offset(math.sin(math.pi / 2 * sgn + ang * 0.5), -math.cos(math.pi / 2 * sgn + ang * 0.5) * 0.4 + droop * 0.5);
    final Offset petEnd = at + Offset(sgn * 14 * k, (-8 + droop * 14) * k);
    c.drawLine(
      at,
      petEnd,
      Paint()
        ..color = Color.lerp(col, Colors.black, 0.2)!
        ..strokeWidth = 1.5,
    );
    void blade(Offset o, double length, double width, double rot) {
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(rot);
      final Path leaf = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(length * 0.45, -width, length, 0)
        ..quadraticBezierTo(length * 0.45, width, 0, 0)
        ..close();
      c.drawPath(leaf, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(length, 0), [Color.lerp(col, Colors.white, 0.15)!, col]));
      final Paint vein = Paint()
        ..color = Colors.white.withOpacity(0.35)
        ..strokeWidth = 0.9;
      c.drawLine(Offset.zero, Offset(length * 0.95, 0), vein);
      for (int i = 1; i < 5; i++) {
        final double x = length * i / 5;
        c.drawLine(Offset(x, 0), Offset(x + length * 0.12, -width * 0.55), vein);
        c.drawLine(Offset(x, 0), Offset(x + length * 0.12, width * 0.55), vein);
      }
      c.restore();
    }

    final double baseRot = math.atan2(dir.dy, dir.dx);
    if (p0.name == 'Kacang hijau') {
      // daun majemuk beranak daun tiga
      blade(petEnd, 24 * k, 9 * k, baseRot);
      blade(petEnd, 20 * k, 8 * k, baseRot - 0.9 * sgn);
      blade(petEnd, 20 * k, 8 * k, baseRot + 0.9 * sgn);
    } else if (p0.name == 'Bunga matahari') {
      blade(petEnd, 44 * k, 20 * k, baseRot);
    } else {
      blade(petEnd, 26 * k, 8 * k, baseRot);
    }
  }

  void _monocotLeaf(Canvas c, Offset at, double sgn, double k, double droop, double width) {
    final Color col = leafColor;
    final double len = 95 * k;
    final Offset tip = at + Offset(sgn * len * 0.85, -len * (0.25 - droop * 0.6));
    final Offset ctrl = at + Offset(sgn * len * 0.35, -len * (0.55 - droop * 0.4));
    final double w = 7 * width * k + 2;
    final Path leaf = Path()
      ..moveTo(at.dx, at.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy - w, tip.dx, tip.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy + w, at.dx, at.dy + 2)
      ..close();
    c.drawPath(leaf, Paint()..color = col);
    // tulang daun sejajar
    for (int i = -1; i <= 1; i++) {
      final Path vein = Path()
        ..moveTo(at.dx, at.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy + i * w * 0.45, tip.dx, tip.dy);
      c.drawPath(
        vein,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7
          ..color = Colors.white.withOpacity(0.3),
      );
    }
  }

  void _flower(Canvas c, Offset top, Offset mid) {
    final _PlantSpecies p0 = sp;
    final double bloom = _sm(p0.flowerDay.toDouble(), p0.flowerDay + 6.0, day);
    switch (p0.name) {
      case 'Bunga matahari':
        final double r = 14 + 16 * bloom;
        for (int i = 0; i < 20; i++) {
          final double a = i / 20 * math.pi * 2;
          c.save();
          c.translate(top.dx + math.cos(a) * r * 0.8, top.dy + math.sin(a) * r * 0.8);
          c.rotate(a);
          c.drawOval(Rect.fromCenter(center: Offset.zero, width: r * 0.9, height: r * 0.3), Paint()..color = p0.flower);
          c.restore();
        }
        c.drawCircle(top, r * 0.65, Paint()..color = fruiting ? const Color(0xFF292524) : const Color(0xFF78350F));
        break;
      case 'Jagung':
        // malai jantan di pucuk + tongkol di tengah batang
        for (int i = -3; i <= 3; i++) {
          c.drawLine(
            top,
            top + Offset(i * 6.0, -18 - (3 - i.abs()) * 4.0),
            Paint()
              ..color = p0.flower
              ..strokeWidth = 2,
          );
        }
        if (fruiting || bloom > 0.5) {
          final Rect cob = Rect.fromCenter(center: mid + const Offset(10, 0), width: 14, height: 38);
          c.drawRRect(RRect.fromRectAndRadius(cob, const Radius.circular(7)), Paint()..color = const Color(0xFF65A30D));
          if (fruiting) c.drawRRect(RRect.fromRectAndRadius(cob.deflate(3), const Radius.circular(5)), Paint()..color = const Color(0xFFFACC15));
          c.drawLine(
            cob.topCenter,
            cob.topCenter + const Offset(6, -12),
            Paint()
              ..color = const Color(0xFFD97706)
              ..strokeWidth = 1.5,
          );
        }
        break;
      case 'Cabai':
        for (int i = 0; i < 5; i++) {
          final Offset o = top + Offset((i - 2) * 12.0, 18 + (i % 2) * 14.0);
          if (fruiting) {
            final Path fruit = Path()
              ..moveTo(o.dx, o.dy)
              ..quadraticBezierTo(o.dx + 6, o.dy + 14, o.dx + 2, o.dy + 28)
              ..quadraticBezierTo(o.dx - 3, o.dy + 14, o.dx, o.dy)
              ..close();
            c.drawPath(fruit, Paint()..color = Color.lerp(const Color(0xFF16A34A), const Color(0xFFDC2626), _sm(p0.fruitDay.toDouble(), p0.fruitDay + 8.0, day))!);
          } else {
            for (int k = 0; k < 5; k++) {
              final double a = k / 5 * math.pi * 2;
              c.drawCircle(o + Offset(math.cos(a), math.sin(a)) * 3.5 * bloom, 2.6 * bloom + 0.5, Paint()..color = p0.flower);
            }
          }
        }
        break;
      case 'Padi':
        break;
      default: // kacang hijau
        for (int i = 0; i < 3; i++) {
          final Offset o = top + Offset((i - 1) * 10.0, 6.0 + i * 6);
          if (fruiting) {
            c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o + const Offset(0, 12), width: 5, height: 28), const Radius.circular(3)), Paint()..color = Color.lerp(const Color(0xFF4D7C0F), const Color(0xFF1C1917), _sm(p0.fruitDay.toDouble(), p0.fruitDay + 10.0, day))!);
          } else {
            c.drawCircle(o, 4 * bloom + 1, Paint()..color = p0.flower);
          }
        }
    }
  }

  void _panicle(Canvas c, Offset top) {
    final double ripe = _sm(sp.fruitDay.toDouble(), sp.fruitDay + 8.0, day);
    final Color grain = Color.lerp(const Color(0xFF84CC16), const Color(0xFFEAB308), ripe)!;
    final Path stalk = Path()
      ..moveTo(top.dx, top.dy)
      ..quadraticBezierTo(top.dx + 18, top.dy - 10, top.dx + 30, top.dy + 6 + 14 * ripe);
    c.drawPath(
      stalk,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = grain,
    );
    for (int i = 0; i < 10; i++) {
      final double f = i / 10;
      final Offset o = Offset(top.dx + 30 * f, top.dy - 10 * math.sin(math.pi * f) + (6 + 14 * ripe) * f * f);
      c.drawOval(Rect.fromCenter(center: o + const Offset(0, 4), width: 3.5, height: 6), Paint()..color = grain);
    }
  }
}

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
  String get theory =>
      'Percobaan Ingenhousz membuktikan fotosintesis menghasilkan oksigen: tanaman air Hydrilla di bawah corong mengeluarkan gelembung yang terkumpul di tabung reaksi (bara lidi menyala bila didekatkan). '
      'NaHCO₃ menambah CO₂ terlarut. Naikkan intensitas cahaya: laju naik lalu mendatar karena faktor lain menjadi pembatas. '
      'Suhu terlalu tinggi merusak enzim sehingga laju turun drastis.';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    final double bw = math.min(s.width * 0.34, 260.0), bh = math.min(by - 70, 300.0);
    final double cx = s.width * 0.52;
    final Rect beaker = Rect.fromLTWH(cx - bw / 2, by - bh - 4, bw, bh);
    final Rect water = Rect.fromLTRB(beaker.left + 3, beaker.top + bh * 0.12, beaker.right - 3, beaker.bottom - 3);
    c.drawRect(water, Paint()..color = Color.lerp(const Color(0x553B82F6), const Color(0x5560A5FA), v('co2') / 2)!);
    // lampu
    final Color lc = Color(colorVal[choice('col')]);
    final double li = v('I') / 100;
    final Offset lamp = Offset(beaker.left - 90, beaker.top + bh * 0.4);
    if (li > 0) {
      final Path beam = Path()
        ..moveTo(lamp.dx + 20, lamp.dy - 20)
        ..lineTo(beaker.right, beaker.top + 10)
        ..lineTo(beaker.right, beaker.bottom - 10)
        ..lineTo(lamp.dx + 20, lamp.dy + 20)
        ..close();
      c.drawPath(beam, Paint()..color = lc.withOpacity(0.18 * li));
    }
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: lamp, width: 54, height: 60), const Radius.circular(10)), Paint()..color = const Color(0xFF334155));
    c.drawCircle(lamp + const Offset(18, 0), 16, Paint()..color = Color.lerp(const Color(0xFF475569), lc, li)!);
    c.drawLine(
      lamp + const Offset(0, 30),
      Offset(lamp.dx, by),
      Paint()
        ..color = const Color(0xFF64748B)
        ..strokeWidth = 5,
    );
    // corong & tabung reaksi
    final double fy = beaker.bottom - bh * 0.45;
    final Path funnel = Path()
      ..moveTo(cx - bw * 0.35, beaker.bottom - 14)
      ..lineTo(cx - 12, fy)
      ..lineTo(cx - 12, water.top + 10)
      ..moveTo(cx + 12, water.top + 10)
      ..lineTo(cx + 12, fy)
      ..lineTo(cx + bw * 0.35, beaker.bottom - 14);
    c.drawPath(
      funnel,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white60,
    );
    final Rect tube = Rect.fromLTWH(cx - 14, beaker.top - bh * 0.25, 28, fy - (beaker.top - bh * 0.25) + 20);
    final double gasFrac = (volume / 8).clamp(0.0, 1.0);
    c.drawRect(Rect.fromLTRB(tube.left + 2, tube.top + 2, tube.right - 2, tube.top + 2 + (tube.height - 4) * gasFrac), Paint()..color = Colors.white.withOpacity(0.35));
    c.drawRRect(
      RRect.fromRectAndRadius(tube, const Radius.circular(12)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white70,
    );
    PD.pill(c, 'O₂: ${fmt(volume, 2)} mL', Offset(tube.right + 60, tube.top + 30), color: PD.cyan, border: PD.cyan);
    // Hydrilla
    final double vigor = (rate / 60).clamp(0.2, 1.0);
    final Color hc = Color.lerp(const Color(0xFF65A30D), const Color(0xFF15803D), vigor)!;
    for (int st = -1; st <= 1; st++) {
      final Offset b0 = Offset(cx + st * 18.0, beaker.bottom - 8);
      final Offset b1 = Offset(cx + st * 4.0, fy + 20);
      c.drawLine(
        b0,
        b1,
        Paint()
          ..color = hc
          ..strokeWidth = 2.5,
      );
      for (int k = 1; k < 9; k++) {
        final Offset o = Offset.lerp(b0, b1, k / 9)!;
        for (int w = 0; w < 4; w++) {
          final double a = w * math.pi / 2 + k * 0.4 + math.sin(t * 2 + k) * 0.05;
          c.drawLine(
            o,
            o + Offset(math.cos(a) * 10, math.sin(a) * 4),
            Paint()
              ..color = hc
              ..strokeWidth = 2,
          );
        }
      }
    }
    // gelembung
    for (final List<double> b in bubbles) {
      final double x = cx + (b[0] - 0.5) * 14;
      final double y = ui.lerpDouble(fy + 30, tube.top + 6 + (tube.height - 4) * gasFrac, b[1])!;
      c.drawCircle(
        Offset(x, y),
        b[2],
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.white,
      );
    }
    c.drawRect(
      beaker,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white60,
    );
    PD.text(c, 'Hydrilla', Offset(cx - bw * 0.3, beaker.bottom - 26), size: 11, color: Colors.white70, bold: true);
    PD.dial(c, Offset(beaker.right + 70, by - 70), 34, rate, 0, 60, label: 'gel./mnt', color: PD.green);
    PD.pill(c, 'Faktor pembatas: $limiting', Offset(s.width / 2, 22), color: PD.amber, border: Colors.white24);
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
  String get theory =>
      'Tumbuhan tersusun atas jaringan meristem (membelah) dan jaringan dewasa: pelindung (epidermis), dasar (parenkim), penguat (kolenkim, sklerenkim), dan pengangkut (xilem, floem). '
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
    c.restore();
    c.drawCircle(
      o,
      rr0,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = const Color(0xFF111827),
    );
    PD.text(c, 'Penampang melintang ${['akar', 'batang', 'daun'][organ]} ${dicot ? 'dikotil' : 'monokotil'} (perbesaran 100×)', const Offset(14, 12), size: 12, bold: true);
    PD.pill(c, selected, Offset(s.width * 0.86, 30), color: PD.amber, border: PD.amber);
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
        c.drawLine(
          o + Offset(math.cos(a), math.sin(a)) * rr0 * 0.98,
          o + Offset(math.cos(a), math.sin(a)) * rr0 * 1.2,
          Paint()
            ..color = const Color(0xFFD6D3D1)
            ..strokeWidth = 2,
        );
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
            ..strokeWidth = 2,
        );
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
      PD.text(c, 'H₂O ↓  CO₂ ↑', so + const Offset(0, 50), size: 10, color: const Color(0xFF1E3A8A), center: true, bold: true);
    }
  }
}
