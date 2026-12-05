// ============================================================================
// LAB BIOLOGI — GENETIKA, EVOLUSI & EKOLOGI
// Persilangan Mendel · Seleksi alam (Biston betularia) ·
// Predator–mangsa (Lotka–Volterra) · Pertumbuhan populasi bakteri
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'physics_lab_core.dart';

// ============================================================================
// 9. PERSILANGAN MENDEL
// ============================================================================
class _Trait {
  final String name;
  final String dom, rec; // nama fenotipe
  final String a, b; // huruf alel dominan/resesif
  final Color cDom, cRec;
  const _Trait(this.name, this.dom, this.rec, this.a, this.b, this.cDom, this.cRec);
}

class MendelExp extends PhysExperiment {
  @override
  String get id => 'mendel';
  @override
  String get title => 'Persilangan Mendel';
  @override
  String get category => 'Genetika & Evolusi';
  @override
  String get subtitle => 'Monohibrid, dihibrid, kodominan; papan Punnett & uji χ²';
  @override
  IconData get icon => Icons.grid_on_rounded;
  @override
  String get clock => '${offspring.length} keturunan';

  static const _Trait tColor = _Trait('Warna biji', 'Kuning', 'Hijau', 'K', 'k', Color(0xFFFACC15), Color(0xFF84CC16));
  static const _Trait tShape = _Trait('Bentuk biji', 'Bulat', 'Keriput', 'B', 'b', Color(0xFFFACC15), Color(0xFFFACC15));
  static const List<String> crosses = ['Monohibrid: Kk × Kk', 'Monohibrid: Kk × kk (uji silang)', 'Monohibrid: KK × kk', 'Dihibrid: KkBb × KkBb', 'Dihibrid: KkBb × kkbb (uji silang)', 'Intermediet (bunga pukul empat): Mm × Mm'];

  final math.Random _rnd = math.Random(21);
  final List<String> offspring = <String>[];
  double _acc = 0;
  int _firstCount = 0;
  final PhysSeries sDom = PhysSeries('% fenotipe dominan penuh', PD.amber);
  final PhysSeries sExp = PhysSeries('harapan', const Color(0x88FFFFFF));

  MendelExp() {
    addParam(PhysParam('cross', 'Persilangan', value: 0, choices: crosses));
    addParam(PhysParam('n', 'Jumlah keturunan target', min: 16, max: 1600, step: 16, value: 400, decimals: 0));
    addParam(PhysParam('rate', 'Kecepatan', unit: 'ind/s', min: 5, max: 200, step: 5, value: 40, decimals: 0, resets: false));
    reset();
  }

  int get cross => choice('cross');
  bool get dihybrid => cross == 3 || cross == 4;
  bool get intermediate => cross == 5;

  List<String> get p1 {
    switch (cross) {
      case 1:
        return ['Kk'];
      case 2:
        return ['KK'];
      case 3:
      case 4:
        return ['KkBb'];
      case 5:
        return ['Mm'];
      default:
        return ['Kk'];
    }
  }

  String get g1 => p1.first;
  String get g2 => const ['Kk', 'kk', 'kk', 'KkBb', 'kkbb', 'Mm'][cross];

  List<String> gametes(String g) {
    if (g.length == 2) return [g[0], g[1]];
    return [g[0] + g[2], g[0] + g[3], g[1] + g[2], g[1] + g[3]];
  }

  static String _norm(String a, String b) {
    // gabungkan gamet → genotipe terurut (huruf besar dulu per gen)
    String pair(String x, String y) => (x.toUpperCase() == x) ? x + y : y + x;
    if (a.length == 1) return pair(a, b);
    return pair(a[0], b[0]) + pair(a[1], b[1]);
  }

  String phenotype(String g) {
    if (intermediate) {
      if (g == 'MM') return 'Merah';
      if (g == 'mm') return 'Putih';
      return 'Merah muda';
    }
    final bool k = g[0] == 'K';
    if (g.length == 2) return k ? tColor.dom : tColor.rec;
    final bool b = g[2] == 'B';
    return '${k ? tColor.dom : tColor.rec} ${b ? tShape.dom : tShape.rec}';
  }

  Map<String, double> get expected {
    final Map<String, double> m = <String, double>{};
    final List<String> ga = gametes(g1), gb = gametes(g2);
    for (final String x in ga) {
      for (final String y in gb) {
        final String ph = phenotype(_norm(x, y));
        m[ph] = (m[ph] ?? 0) + 1 / (ga.length * gb.length);
      }
    }
    return m;
  }

  Map<String, int> get observed {
    final Map<String, int> m = {for (final String k in expected.keys) k: 0};
    for (final String g in offspring) {
      final String ph = phenotype(g);
      m[ph] = (m[ph] ?? 0) + 1;
    }
    return m;
  }

  double get chi2 {
    if (offspring.isEmpty) return 0;
    double x = 0;
    final Map<String, int> o = observed;
    expected.forEach((k, p) {
      final double e = p * offspring.length;
      if (e > 0) x += math.pow((o[k] ?? 0) - e, 2) / e;
    });
    return x;
  }

  double get chiCrit => const <double>[0, 3.84, 5.99, 7.81][math.min(3, expected.length - 1)];

  @override
  List<PhysSeries> get series => [sExp, sDom];
  @override
  String get graphX => 'jumlah keturunan';
  @override
  String get graphY => '% fenotipe pertama';

  @override
  List<PhysAction> actions() => [
        PhysAction('Tambah 1', Icons.add_rounded, () => _breed(1)),
        PhysAction('Tambah 100', Icons.fast_forward_rounded, () => _breed(100)),
      ];

  @override
  void reset() {
    resetClock();
    offspring.clear();
    _acc = 0;
    _firstCount = 0;
  }

  void _breed(int n) {
    if (n <= 0) return;
    final List<String> ga = gametes(g1), gb = gametes(g2);
    final Map<String, double> e = expected;
    final String first = e.keys.first;
    for (int i = 0; i < n; i++) {
      final String g = _norm(ga[_rnd.nextInt(ga.length)], gb[_rnd.nextInt(gb.length)]);
      offspring.add(g);
      if (phenotype(g) == first) _firstCount++;
      if (offspring.length % 4 == 0 || offspring.length < 40) {
        sDom.add(offspring.length.toDouble(), _firstCount / offspring.length * 100);
        sExp.add(offspring.length.toDouble(), (e[first] ?? 0) * 100);
      }
    }
  }

  @override
  void step(double dt) {
    if (finished) return;
    t += dt;
    _acc += dt * v('rate');
    final int n = _acc.floor();
    if (n > 0) {
      _acc -= n;
      _breed(math.min(n, v('n').round() - offspring.length));
    }
    if (offspring.length >= v('n')) finished = true;
  }

  String _ratio(Map<String, double> e) {
    final double minP = e.values.reduce(math.min);
    return e.values.map((p) => fmt(p / minP, 0)).join(' : ');
  }

  @override
  List<PhysReadout> readouts() {
    final Map<String, double> e = expected;
    final Map<String, int> o = observed;
    final int n = offspring.length;
    return [
      PhysReadout('Persilangan', '$g1 × $g2', '', PD.amber),
      PhysReadout('Rasio fenotipe harapan', _ratio(e)),
      PhysReadout('Keturunan', '$n'),
      for (final String k in e.keys) PhysReadout(k, '${o[k]} (${n == 0 ? 0.0 : fmt(o[k]! / n * 100, 1)} %)', 'harapan ${fmt(e[k]! * 100, 1)} %', PD.green),
      PhysReadout('χ² hitung', fmt(chi2, 2), 'kritis ${fmt(chiCrit, 2)} (α=5 %)', chi2 <= chiCrit ? PD.green : PD.red),
      PhysReadout('Kesimpulan', n < 16 ? '—' : (chi2 <= chiCrit ? 'Sesuai hukum Mendel' : 'Menyimpang dari harapan')),
    ];
  }

  @override
  List<String> formulas() => [
        'Hukum Mendel I (segregasi): pasangan alel memisah saat pembentukan gamet.',
        'Hukum Mendel II (berpasangan bebas): alel gen berbeda bergabung bebas (dihibrid).',
        'Monohibrid F2 dominan penuh → fenotipe 3:1, genotipe 1:2:1. Intermediet → 1:2:1.',
        'Dihibrid F2 → 9:3:3:1. Uji silang (× resesif) → 1:1 atau 1:1:1:1.',
        'χ² = Σ (O − E)² / E ; diterima bila χ² ≤ χ² tabel (db = jumlah kelas − 1)',
      ];

  @override
  String get theory => 'Gregor Mendel menyilangkan kacang ercis (Pisum sativum). Pilih jenis persilangan, lalu jalankan untuk menghasilkan keturunan secara acak sesuai peluang gamet. '
      'Semakin banyak keturunan, perbandingan hasil makin mendekati rasio teori (hukum bilangan besar). Uji χ² menilai apakah penyimpangan masih wajar.';

  Color _phColor(String g) {
    if (intermediate) return g == 'MM' ? const Color(0xFFDC2626) : (g == 'mm' ? const Color(0xFFF8FAFC) : const Color(0xFFF9A8D4));
    return g[0] == 'K' ? tColor.cDom : tColor.cRec;
  }

  bool _wrinkled(String g) => g.length == 4 && g[2] == 'b';

  void _seed(Canvas c, Offset o, double r, String g) {
    if (intermediate) {
      for (int i = 0; i < 5; i++) {
        final double a = i / 5 * 2 * math.pi;
        c.drawCircle(o + Offset(math.cos(a), math.sin(a)) * r * 0.55, r * 0.55, Paint()..color = _phColor(g));
      }
      c.drawCircle(o, r * 0.3, Paint()..color = const Color(0xFFFDE047));
      return;
    }
    final Color col = _phColor(g);
    if (_wrinkled(g)) {
      final Path p = Path();
      for (int i = 0; i <= 24; i++) {
        final double a = i / 24 * 2 * math.pi;
        final double rr = r * (0.82 + 0.18 * math.sin(a * 7));
        final Offset q = o + Offset(math.cos(a), math.sin(a)) * rr;
        if (i == 0) {
          p.moveTo(q.dx, q.dy);
        } else {
          p.lineTo(q.dx, q.dy);
        }
      }
      c.drawPath(p, Paint()..color = col);
    } else {
      c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o - Offset(r * 0.3, r * 0.3), r * 1.3, [Color.lerp(col, Colors.white, 0.5)!, col]));
    }
  }

  @override
  void paint(Canvas c, Size s) {
    final Rect bg = Offset.zero & s;
    c.drawRect(bg, Paint()..shader = ui.Gradient.linear(bg.topCenter, bg.bottomCenter, const [Color(0xFF172033), Color(0xFF0E1422)]));
    final List<String> ga = gametes(g1), gb = gametes(g2);
    // dedup gamet untuk papan
    final List<String> ua = ga.toSet().toList(), ub = gb.toSet().toList();
    final double gridW = math.min(s.width * 0.5, s.height * 0.8);
    final double cell = gridW / (math.max(ua.length, ub.length) + 1);
    final Offset g0 = Offset(24, 60);
    PD.text(c, 'Papan Punnett · P: $g1 × $g2', Offset(g0.dx, 14), size: 12, color: PD.ink);
    for (int i = 0; i < ub.length; i++) {
      final Rect r = Rect.fromLTWH(g0.dx + (i + 1) * cell, g0.dy, cell, cell);
      c.drawRRect(RRect.fromRectAndRadius(r.deflate(2), const Radius.circular(8)), Paint()..color = const Color(0xFF233C7A));
      PD.text(c, ub[i], r.center, size: 13, center: true, color: const Color(0xFFB9CDF7));
    }
    for (int j = 0; j < ua.length; j++) {
      final Rect r = Rect.fromLTWH(g0.dx, g0.dy + (j + 1) * cell, cell, cell);
      c.drawRRect(RRect.fromRectAndRadius(r.deflate(2), const Radius.circular(8)), Paint()..color = const Color(0xFF6E2348));
      PD.text(c, ua[j], r.center, size: 13, center: true, color: const Color(0xFFF7C1DA));
      for (int i = 0; i < ub.length; i++) {
        final String g = _norm(ua[j], ub[i]);
        final Rect cr = Rect.fromLTWH(g0.dx + (i + 1) * cell, g0.dy + (j + 1) * cell, cell, cell);
        c.drawRRect(RRect.fromRectAndRadius(cr.deflate(2), const Radius.circular(8)), Paint()..shader = ui.Gradient.linear(cr.topCenter, cr.bottomCenter, const [Color(0xFF263247), Color(0xFF1B2434)]));
        _seed(c, cr.center - Offset(0, cell * 0.12), cell * 0.18, g);
        PD.text(c, g, cr.center + Offset(0, cell * 0.24), size: math.min(12.0, cell * 0.19), center: true);
      }
    }
    // kebun keturunan
    final double gx = g0.dx + gridW + 40, gy = 62;
    final double gw = s.width - gx - 20, gh = s.height - gy - 70;
    PD.text(c, 'Keturunan F (${offspring.length})', Offset(gx, gx > s.width - 260 ? 40 : 14), size: 12, color: PD.ink);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(gx, gy, gw, gh), const Radius.circular(12)), Paint()..color = const Color(0xFF14532D).withOpacity(0.5));
    final int maxShow = 400;
    final int show = math.min(offspring.length, maxShow);
    final int cols = math.max(1, math.sqrt(math.max(1.0, maxShow * gw / math.max(1.0, gh))).floor());
    final double sz = gw / cols;
    for (int i = 0; i < (gw > 4 ? show : 0); i++) {
      final String g = offspring[offspring.length - show + i];
      final Offset o = Offset(gx + (i % cols + 0.5) * sz, gy + (i ~/ cols + 0.5) * sz);
      if (o.dy > gy + gh) break;
      _seed(c, o, sz * 0.38, g);
    }
    // batang rasio
    final Map<String, double> e = expected;
    final Map<String, int> o = observed;
    final int n = math.max(1, offspring.length);
    double bx = gx;
    final double by = s.height - 44;
    final List<Color> pal = [PD.amber, PD.green, PD.cyan, PD.pink];
    int k = 0;
    for (final String key in e.keys) {
      final double w = gw * (o[key] ?? 0) / n;
      c.drawRect(Rect.fromLTWH(bx, by, w, 14), Paint()..color = pal[k % 4]);
      c.drawRect(Rect.fromLTWH(gx + gw * e.entries.take(k).fold<double>(0, (a, x) => a + x.value), by + 18, gw * e[key]!, 4), Paint()..color = pal[k % 4].withOpacity(0.6));
      bx += w;
      k++;
    }
    PD.text(c, 'atas: hasil pengamatan · bawah: harapan', Offset(gx, by + 24), size: 10, color: PD.dim);
  }
}

// ============================================================================
// 10. SELEKSI ALAM (BISTON BETULARIA)
// ============================================================================
class SeleksiAlamExp extends PhysExperiment {
  @override
  String get id => 'seleksi_alam';
  @override
  String get title => 'Seleksi Alam (Ngengat Biston)';
  @override
  String get category => 'Genetika & Evolusi';
  @override
  String get subtitle => 'Melanisme industri: hutan bersih vs tercemar';
  @override
  IconData get icon => Icons.forest_rounded;
  @override
  String get clock => 'Generasi ${fmt(gen, 0)}';

  double gen = 0;
  double pDark = 0.1; // frekuensi fenotipe gelap
  final List<List<double>> moths = <List<double>>[]; // x, y, dark(0/1), eaten anim
  final List<List<double>> birds = <List<double>>[];
  final math.Random _rnd = math.Random(4);
  final PhysSeries sDark = PhysSeries('% ngengat gelap', const Color(0xFF94A3B8));
  final PhysSeries sLight = PhysSeries('% ngengat terang', const Color(0xFFFDE68A));

  SeleksiAlamExp() {
    addParam(PhysParam('env', 'Lingkungan', value: 1, choices: const ['Hutan bersih (kulit pohon berlumut terang)', 'Hutan tercemar jelaga (kulit pohon gelap)']));
    addParam(PhysParam('p0', 'Frekuensi awal ngengat gelap', unit: '%', min: 1, max: 99, step: 1, value: 5, decimals: 0));
    addParam(PhysParam('pred', 'Tekanan pemangsaan burung', unit: '%', min: 0, max: 60, step: 5, value: 30, decimals: 0));
    reset();
  }

  bool get polluted => choice('env') == 1;
  double get wDark => 1 - v('pred') / 100 * (polluted ? 0.25 : 1.0);
  double get wLight => 1 - v('pred') / 100 * (polluted ? 1.0 : 0.25);

  @override
  List<PhysSeries> get series => [sDark, sLight];
  @override
  String get graphX => 'generasi';
  @override
  String get graphY => 'frekuensi (%)';

  @override
  void reset() {
    resetClock();
    gen = 0;
    pDark = v('p0') / 100;
    _populate();
  }

  void _populate() {
    moths.clear();
    for (int i = 0; i < 60; i++) {
      moths.add(<double>[_rnd.nextDouble(), _rnd.nextDouble(), _rnd.nextDouble() < pDark ? 1.0 : 0.0, 0.0]);
    }
  }

  @override
  void step(double dt) {
    if (finished) return;
    t += dt;
    final double before = gen.floorToDouble();
    gen += dt * 1.0; // 1 s = 1 generasi
    // burung memangsa ngengat yang paling mencolok
    if (_rnd.nextDouble() < dt * v('pred') / 10) {
      final List<List<double>> alive = moths.where((m) => m[3] == 0).toList();
      if (alive.isNotEmpty) {
        final List<double> target = alive[_rnd.nextInt(alive.length)];
        final bool visible = (target[2] == 1) != polluted;
        if (_rnd.nextDouble() < (visible ? 0.9 : 0.2)) {
          target[3] = 0.001;
          birds.add(<double>[target[0], target[1], 0.0]);
        }
      }
    }
    for (final List<double> m in moths) {
      if (m[3] > 0) m[3] += dt * 2;
    }
    for (final List<double> b in birds) {
      b[2] += dt * 1.5;
    }
    birds.removeWhere((b) => b[2] > 1);
    if (gen.floorToDouble() > before) {
      // generasi baru: p' = p·wD / (p·wD + q·wL)
      final double num0 = pDark * wDark;
      pDark = (num0 / (num0 + (1 - pDark) * wLight)).clamp(0.0005, 0.9995);
      _populate();
    }
    sampleEvery(dt, 0.5, () {
      sDark.add(gen, pDark * 100);
      sLight.add(gen, (1 - pDark) * 100);
    });
    if (gen >= 60) finished = true;
  }

  @override
  List<PhysReadout> readouts() => [
        PhysReadout('Generasi', fmt(gen, 0)),
        PhysReadout('Ngengat gelap (karbonaria)', fmt(pDark * 100, 1), '%', const Color(0xFF94A3B8)),
        PhysReadout('Ngengat terang (tipika)', fmt((1 - pDark) * 100, 1), '%', const Color(0xFFFDE68A)),
        PhysReadout('Kebugaran gelap : terang', '${fmt(wDark, 2)} : ${fmt(wLight, 2)}', '', PD.green),
        PhysReadout('Yang diuntungkan', polluted ? 'Ngengat gelap (tersamar di pohon hitam)' : 'Ngengat terang (tersamar di lumut)', '', PD.amber),
      ];

  @override
  List<String> formulas() => [
        'Seleksi alam (Darwin): individu dengan sifat paling sesuai lingkungan lebih banyak bertahan & bereproduksi.',
        "Frekuensi generasi berikut: p' = p·w₁ / (p·w₁ + q·w₂)",
        'Variasi sudah ada sebelumnya (mutasi), lingkungan yang "memilih".',
        'Revolusi industri Inggris: jelaga menghitamkan pohon → ngengat gelap meningkat; setelah udara bersih → menurun lagi.',
      ];

  @override
  String get theory => 'Ngengat Biston betularia memiliki dua bentuk: terang (tipika) dan gelap (karbonaria). Burung pemangsa lebih mudah melihat ngengat yang kontras dengan kulit pohon. '
      'Ubah lingkungan dan amati frekuensi fenotipe bergeser dari generasi ke generasi — contoh nyata evolusi melalui seleksi alam.';

  @override
  void paint(Canvas c, Size s) {
    final Color bark = polluted ? const Color(0xFF2E2A27) : const Color(0xFFCFCAC2);
    final Rect bg = Offset.zero & s;
    c.drawRect(bg, Paint()..shader = ui.Gradient.linear(bg.topCenter, bg.bottomCenter, polluted ? const [Color(0xFF3D3935), Color(0xFF26231F)] : const [Color(0xFF6E9A72), Color(0xFF3F6B48)]));
    // batang pohon: bayangan sisi, alur kulit kayu, lumut kerak
    final double tw = s.width / 3;
    for (int i = 0; i < 3; i++) {
      final Rect tr = Rect.fromLTWH(i * tw + tw * 0.12, 0, tw * 0.76, s.height);
      c.drawRect(tr, Paint()..shader = ui.Gradient.linear(tr.centerLeft, tr.centerRight, [Color.alphaBlend(Colors.black.withOpacity(0.35), bark), bark, Color.alphaBlend(Colors.white.withOpacity(0.08), bark), Color.alphaBlend(Colors.black.withOpacity(0.4), bark)], const [0, 0.35, 0.6, 1]));
      final math.Random rr = math.Random(i + 7);
      final Paint groove = Paint()
        ..color = Colors.black.withOpacity(polluted ? 0.3 : 0.12)
        ..strokeWidth = 1.2;
      for (int k = 0; k < 14; k++) {
        final double x = tr.left + rr.nextDouble() * tr.width;
        final double y0 = rr.nextDouble() * s.height;
        c.drawLine(Offset(x, y0), Offset(x + (rr.nextDouble() - 0.5) * 6, y0 + 30 + rr.nextDouble() * 60), groove);
      }
      for (int k = 0; k < 34; k++) {
        final Offset q = Offset(tr.left + rr.nextDouble() * tr.width, rr.nextDouble() * s.height);
        c.drawOval(Rect.fromCenter(center: q, width: 8 + rr.nextDouble() * 18, height: 4 + rr.nextDouble() * 6), Paint()..color = polluted ? const Color(0xFF1C1917).withOpacity(0.8) : const Color(0xFFB7D982).withOpacity(0.45));
      }
    }
    // ngengat
    for (final List<double> m in moths) {
      if (m[3] >= 1) continue;
      final Offset o = Offset(20 + m[0] * (s.width - 40), 30 + m[1] * (s.height - 80));
      final double a = 1 - m[3];
      final Color body = m[2] == 1 ? const Color(0xFF1F2937) : const Color(0xFFF5F5F4);
      final Paint wing = Paint()..color = body.withOpacity(a);
      for (final double dir in const [-1.0, 1.0]) {
        final Path w = Path()
          ..moveTo(o.dx, o.dy - 4)
          ..quadraticBezierTo(o.dx + dir * 10, o.dy - 9, o.dx + dir * 17, o.dy - 3)
          ..quadraticBezierTo(o.dx + dir * 13, o.dy + 6, o.dx + dir * 3, o.dy + 7)
          ..close();
        c.drawPath(w.shift(const Offset(1, 2)), Paint()..color = Colors.black.withOpacity(0.18 * a));
        c.drawPath(w, wing);
      }
      if (m[2] == 0) {
        for (int k = 0; k < 4; k++) {
          c.drawCircle(o + Offset(k.isEven ? -9 : 9, k < 2 ? -2 : 2), 1, Paint()..color = const Color(0xFF57534E).withOpacity(a));
        }
      }
      c.drawLine(o - const Offset(0, 6), o + const Offset(0, 6), Paint()
        ..color = const Color(0xFF57534E).withOpacity(a)
        ..strokeWidth = 2);
    }
    // burung menyambar
    for (final List<double> b in birds) {
      final Offset target = Offset(20 + b[0] * (s.width - 40), 30 + b[1] * (s.height - 80));
      final double ph = b[2];
      final Offset pos = Offset.lerp(Offset(-40, -20), target, math.min(1.0, ph * 2))! + Offset(ph > 0.5 ? (ph - 0.5) * 400 : 0, ph > 0.5 ? -(ph - 0.5) * 300 : 0);
      final Path bird = Path()
        ..moveTo(pos.dx - 18, pos.dy - 6)
        ..quadraticBezierTo(pos.dx - 8, pos.dy - 14 * math.sin(t * 20).abs(), pos.dx, pos.dy)
        ..quadraticBezierTo(pos.dx + 8, pos.dy - 14 * math.sin(t * 20).abs(), pos.dx + 18, pos.dy - 6);
      c.drawPath(
          bird,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.4
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFF4A2A1A));
      c.drawCircle(pos + const Offset(0, 1), 3.2, Paint()..color = const Color(0xFF4A2A1A));
    }
    // diagram batang frekuensi
    final double bwid = math.min(200.0, s.width * 0.5);
    final Rect bar = Rect.fromLTWH(s.width - bwid - 14, s.height - 32, bwid, 12);
    c.drawRRect(RRect.fromRectAndRadius(bar.inflate(8).translate(0, -8), const Radius.circular(12)), Paint()..color = const Color(0xFF0B1120).withOpacity(0.6));
    c.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(6)), Paint()..color = const Color(0xFFF1E4C0));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bar.left, bar.top, math.max(0.0, bar.width * pDark), bar.height), const Radius.circular(6)), Paint()..color = const Color(0xFF2B2F36));
    PD.text(c, 'Generasi ${fmt(gen, 0)} · gelap ${fmt(pDark * 100, 0)} %', Offset(bar.left, bar.top - 17), size: 10, color: Colors.white);
    PD.pillLeft(c, polluted ? 'Hutan tercemar jelaga' : 'Hutan bersih', const Offset(12, 12), color: PD.amber);
  }
}

// ============================================================================
// 11. PREDATOR–MANGSA (LOTKA–VOLTERRA)
// ============================================================================
class PredatorMangsaExp extends PhysExperiment {
  @override
  String get id => 'predator_mangsa';
  @override
  String get title => 'Interaksi Predator–Mangsa';
  @override
  String get category => 'Ekologi';
  @override
  String get subtitle => 'Kelinci & rubah, model Lotka–Volterra';
  @override
  IconData get icon => Icons.pets_rounded;
  @override
  String get clock => 'Tahun ${fmt(t, 1)}';

  double prey = 40, pred = 9;
  final PhysSeries sPrey = PhysSeries('kelinci', const Color(0xFFE5E7EB));
  final PhysSeries sPred = PhysSeries('rubah', const Color(0xFFF97316));
  final List<Offset> _pos = <Offset>[];
  final math.Random _rnd = math.Random(17);

  PredatorMangsaExp() {
    addParam(PhysParam('a', 'Laju lahir kelinci', unit: '/thn', min: 0.2, max: 2, step: 0.1, value: 1.0));
    addParam(PhysParam('b', 'Efisiensi berburu', min: 0.005, max: 0.06, step: 0.005, value: 0.025, decimals: 3));
    addParam(PhysParam('d', 'Laju kematian rubah', unit: '/thn', min: 0.1, max: 1.5, step: 0.05, value: 0.5));
    addParam(PhysParam('K', 'Daya dukung rumput (kelinci maks)', min: 100, max: 2000, step: 50, value: 600, decimals: 0));
    addParam(PhysParam('prey0', 'Kelinci awal', min: 5, max: 200, step: 5, value: 40, decimals: 0));
    addParam(PhysParam('pred0', 'Rubah awal', min: 1, max: 60, step: 1, value: 9, decimals: 0));
    reset();
  }

  double get conv => 0.3; // efisiensi konversi mangsa → predator

  @override
  List<PhysSeries> get series => [sPrey, sPred];
  @override
  String get graphX => 'waktu (tahun)';
  @override
  String get graphY => 'populasi';

  @override
  void reset() {
    resetClock();
    prey = v('prey0');
    pred = v('pred0');
    _pos.clear();
    for (int i = 0; i < 260; i++) {
      _pos.add(Offset(_rnd.nextDouble(), _rnd.nextDouble()));
    }
  }

  (double, double) _f(double x, double y) {
    final double dx = v('a') * x * (1 - x / v('K')) - v('b') * x * y;
    final double dy = conv * v('b') * x * y - v('d') * y;
    return (dx, dy);
  }

  @override
  void step(double dt) {
    final double h = dt * 0.8; // 1 s ≈ 0,8 tahun
    t += h;
    final (double, double) k1 = _f(prey, pred);
    final (double, double) k2 = _f(prey + h / 2 * k1.$1, pred + h / 2 * k1.$2);
    final (double, double) k3 = _f(prey + h / 2 * k2.$1, pred + h / 2 * k2.$2);
    final (double, double) k4 = _f(prey + h * k3.$1, pred + h * k3.$2);
    prey += h / 6 * (k1.$1 + 2 * k2.$1 + 2 * k3.$1 + k4.$1);
    pred += h / 6 * (k1.$2 + 2 * k2.$2 + 2 * k3.$2 + k4.$2);
    if (prey < 0.5) prey = 0;
    if (pred < 0.5) pred = 0;
    sampleEvery(dt, 0.08, () {
      sPrey.add(t, prey);
      sPred.add(t, pred);
    });
  }

  @override
  List<PhysReadout> readouts() => [
        PhysReadout('Waktu', fmt(t, 1), 'tahun'),
        PhysReadout('Kelinci (mangsa)', fmt(prey, 0), 'ekor', const Color(0xFFE5E7EB)),
        PhysReadout('Rubah (predator)', fmt(pred, 0), 'ekor', const Color(0xFFF97316)),
        PhysReadout('Titik seimbang', 'kelinci ${fmt(v('d') / (conv * v('b')), 0)} · rubah ${fmt(v('a') / v('b') * (1 - v('d') / (conv * v('b')) / v('K')), 0)}', '', PD.green),
        PhysReadout('Keadaan', prey == 0 ? 'Mangsa punah → predator ikut punah' : (pred == 0 ? 'Predator punah → mangsa naik hingga daya dukung' : 'Populasi berosilasi'), '', PD.amber),
      ];

  @override
  List<String> formulas() => [
        'dN/dt = a·N·(1 − N/K) − b·N·P   (mangsa)',
        'dP/dt = c·b·N·P − d·P   (predator), c = ${fmt(conv, 1)}',
        'Puncak populasi predator terjadi SETELAH puncak mangsa (ada jeda waktu).',
        'Daya dukung lingkungan (K) membatasi pertumbuhan mangsa dan meredam osilasi.',
      ];

  @override
  String get theory => 'Dalam ekosistem, jumlah predator dan mangsa saling mengendalikan: mangsa banyak → predator berkembang → mangsa berkurang → predator kelaparan → mangsa pulih lagi. '
      'Ubah parameter untuk melihat osilasi, keseimbangan, atau kepunahan. Ini contoh pengendalian populasi alami dalam rantai makanan.';

  @override
  void paint(Canvas c, Size s) {
    final double gy = PD.outdoor(c, s, ground: 0.3);
    final Rect field = Rect.fromLTRB(10, gy + 10, s.width - 10, s.height - 10);
    final double grass = 1 - (prey / v('K')).clamp(0.0, 1.0) * 0.6;
    final Color gc = Color.alphaBlend(const Color(0xFF3E9A4E).withOpacity(grass.clamp(0.0, 1.0)), const Color(0xFFA9853D));
    c.drawRRect(RRect.fromRectAndRadius(field, const Radius.circular(16)), Paint()..shader = ui.Gradient.linear(field.topCenter, field.bottomCenter, [Color.alphaBlend(Colors.white.withOpacity(0.08), gc), Color.alphaBlend(Colors.black.withOpacity(0.15), gc)]));
    final math.Random gr = math.Random(4);
    final Paint blade = Paint()
      ..color = Color.alphaBlend(Colors.black.withOpacity(0.18), gc)
      ..strokeWidth = 1.2;
    for (int i = 0; i < 90; i++) {
      final Offset q = Offset(field.left + 8 + gr.nextDouble() * (field.width - 16), field.top + 8 + gr.nextDouble() * (field.height - 16));
      c.drawLine(q, q + Offset(-2 + gr.nextDouble() * 4, -5 - gr.nextDouble() * 4), blade);
    }
    final int nPrey = math.min(200, (prey / 3).round());
    final int nPred = math.min(60, pred.round());
    for (int i = 0; i < nPrey; i++) {
      final Offset base = _pos[i];
      final Offset o = Offset(field.left + 14 + base.dx * (field.width - 28), field.top + 14 + base.dy * (field.height - 28)) + Offset(math.sin(t * 6 + i) * 3, (math.sin(t * 9 + i * 2) * 4).abs() * -1);
      c.drawOval(Rect.fromCenter(center: o + const Offset(1, 5), width: 12, height: 3), Paint()..color = Colors.black.withOpacity(0.18));
      c.drawOval(Rect.fromCenter(center: o, width: 12, height: 9), Paint()..color = const Color(0xFFF1EEE8));
      c.drawCircle(o + const Offset(5, -2), 3.4, Paint()..color = const Color(0xFFF1EEE8));
      c.drawOval(Rect.fromCenter(center: o + const Offset(5, -7), width: 2.6, height: 7), Paint()..color = const Color(0xFFE9E3DA));
      c.drawCircle(o + const Offset(-6, 0), 1.8, Paint()..color = Colors.white);
    }
    for (int i = 0; i < nPred; i++) {
      final Offset base = _pos[259 - i];
      final Offset o = Offset(field.left + 14 + base.dx * (field.width - 28), field.top + 14 + base.dy * (field.height - 28)) + Offset(math.cos(t * 2 + i) * 14, math.sin(t * 1.6 + i) * 10);
      final Path fox = Path()
        ..moveTo(o.dx - 12, o.dy)
        ..lineTo(o.dx + 8, o.dy - 5)
        ..lineTo(o.dx + 14, o.dy - 12)
        ..lineTo(o.dx + 14, o.dy - 2)
        ..lineTo(o.dx + 8, o.dy + 5)
        ..close();
      c.drawOval(Rect.fromCenter(center: o + const Offset(0, 7), width: 22, height: 4), Paint()..color = Colors.black.withOpacity(0.18));
      c.drawPath(fox, Paint()..shader = ui.Gradient.linear(o - const Offset(0, 10), o + const Offset(0, 6), const [Color(0xFFF08A3E), Color(0xFFC2531A)]));
      c.drawCircle(o + const Offset(11, -6), 1.2, Paint()..color = const Color(0xFF1F2937));
      c.drawLine(o - const Offset(12, 0), o - const Offset(22, 6), Paint()
        ..color = const Color(0xFFFDBA74)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round);
    }
    PD.pillLeft(c, 'Kelinci ${fmt(prey, 0)} · rubah ${fmt(pred, 0)} · tahun ${fmt(t, 1)}', const Offset(12, 12), color: Colors.white);
    // diagram fase mini (di bawah penunjuk waktu)
    final Rect ph = Rect.fromLTWH(s.width - 160 * PD.k(s) - 10, PD.safeTop, 160 * PD.k(s), gy - PD.safeTop - 6);
    if (ph.height > 40) {
      c.drawRRect(RRect.fromRectAndRadius(ph, const Radius.circular(8)), Paint()..color = const Color(0xFF0B1120).withOpacity(0.55));
      final List<Offset> a = sPrey.pts, b = sPred.pts;
      final int n = math.min(a.length, b.length);
      double mx = 1, my = 1;
      for (int i = 0; i < n; i++) {
        mx = math.max(mx, a[i].dy);
        my = math.max(my, b[i].dy);
      }
      final Path p = Path();
      for (int i = 0; i < n; i++) {
        final Offset q = Offset(ph.left + a[i].dy / mx * ph.width, ph.bottom - b[i].dy / my * ph.height);
        if (i == 0) {
          p.moveTo(q.dx, q.dy);
        } else {
          p.lineTo(q.dx, q.dy);
        }
      }
      c.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = PD.amber);
      PD.text(c, 'fase: kelinci → / rubah ↑', Offset(ph.left + 4, ph.top + 2), size: 9, color: PD.dim);
    }
  }
}

// ============================================================================
// 12. PERTUMBUHAN POPULASI BAKTERI
// ============================================================================
class BakteriExp extends PhysExperiment {
  @override
  String get id => 'bakteri';
  @override
  String get title => 'Pertumbuhan Populasi Bakteri';
  @override
  String get category => 'Ekologi';
  @override
  String get subtitle => 'Fase lag, log, stasioner, kematian; antibiotik & resistensi';
  @override
  IconData get icon => Icons.coronavirus_rounded;
  @override
  String get clock => '${fmt(t, 1)} jam';

  double n = 0, nRes = 0, food = 1, tox = 0, abx = 0;
  final PhysSeries sN = PhysSeries('log₁₀ jumlah sel', PD.green);
  final PhysSeries sR = PhysSeries('log₁₀ sel resisten', PD.red);

  BakteriExp() {
    addParam(PhysParam('T', 'Suhu', unit: '°C', min: 4, max: 55, step: 1, value: 37, decimals: 0));
    addParam(PhysParam('food', 'Nutrien awal', unit: '%', min: 10, max: 100, step: 5, value: 60, decimals: 0));
    addParam(PhysParam('res', 'Mutan resisten awal', unit: '%', min: 0, max: 5, step: 0.1, value: 0.1, decimals: 1));
    reset();
  }

  double get gTime {
    final double tt = v('T');
    if (tt < 8 || tt > 48) return double.infinity;
    final double f = math.exp(-math.pow((tt - 37) / 8, 2).toDouble());
    return 20 / math.max(0.05, f); // menit per pembelahan
  }

  @override
  List<PhysSeries> get series => [sN, sR];
  @override
  String get graphX => 'waktu (jam)';
  @override
  String get graphY => 'log₁₀ N';

  @override
  List<PhysAction> actions() => [
        PhysAction('Beri antibiotik', Icons.medication_rounded, () => abx = 1),
      ];

  @override
  void reset() {
    resetClock();
    final double r = v('res') / 100;
    n = 1000 * (1 - r);
    nRes = 1000 * r;
    food = v('food') / 100;
    tox = 0;
    abx = 0;
  }

  @override
  void step(double dt) {
    final double hours = dt * 0.6; // 1 s = 0,6 jam
    t += hours;
    final double total = n + nRes;
    final double cap = 1e9 * (v('food') / 100);
    final double lag = 1 - math.exp(-t / 1.2); // fase lag
    final double mu = gTime.isFinite ? math.ln2 / (gTime / 60) * lag : 0; // /jam
    final double limit = (food > 0.02 ? 1 - total / cap : -0.2).clamp(-0.4, 1.0);
    double growth = mu * limit;
    if (!gTime.isFinite) growth = v('T') > 48 ? -1.5 : 0;
    final double death = tox * 0.6;
    final double gS = growth - death - abx * 4.0;
    final double gR = growth - death;
    n = math.max(0.0, n * math.exp(gS * hours));
    nRes = math.max(0.0, nRes * math.exp(gR * hours));
    // nutrien habis & racun menumpuk
    food = math.max(0.0, food - (n + nRes) / 1e9 * (0.025 + 0.1 * math.max(0.0, growth)) * hours);
    if (food < 0.05) tox = math.min(1.0, tox + hours * 0.08);
    sampleEvery(dt, 0.05, () {
      sN.add(t, math.log(math.max(1.0, n + nRes)) / math.ln10);
      sR.add(t, math.log(math.max(1.0, nRes)) / math.ln10);
    });
    if (t > 72) finished = true;
  }

  String get phase {
    final double total = n + nRes;
    if (total < 1) return 'Populasi mati';
    if (t < 1.5 && gTime.isFinite) return 'Fase lag (adaptasi)';
    if (tox > 0.1) return 'Fase kematian (nutrien habis, racun menumpuk)';
    if (food < 0.08 || total > 0.85e9 * v('food') / 100) return 'Fase stasioner';
    if (!gTime.isFinite) return v('T') > 48 ? 'Suhu terlalu panas: sel mati' : 'Suhu dingin: pertumbuhan terhenti (bakteriostatik)';
    return 'Fase log / eksponensial';
  }

  @override
  List<PhysReadout> readouts() => [
        PhysReadout('Waktu', fmt(t, 1), 'jam'),
        PhysReadout('Jumlah sel', (n + nRes).toStringAsExponential(2).replaceAll('.', ','), '/mL', PD.green),
        PhysReadout('Sel resisten', '${fmt((n + nRes) < 1 ? 0.0 : nRes / (n + nRes) * 100, 1)} %', '', PD.red),
        PhysReadout('Waktu generasi', gTime.isFinite ? fmt(gTime, 0) : '∞', 'menit', PD.cyan),
        PhysReadout('Nutrien tersisa', fmt(food * 100, 0), '%'),
        PhysReadout('Fase', phase, '', PD.amber),
      ];

  @override
  List<String> formulas() => [
        'N = N₀ · 2^(t/g)  (g = waktu generasi; E. coli ±20 menit pada 37 °C)',
        'Kurva pertumbuhan: lag → log (eksponensial) → stasioner → kematian',
        'Antibiotik membunuh sel peka; mutan resisten yang tersisa berkembang → seleksi resistensi.',
        'Habiskan antibiotik sesuai resep agar mutan resisten tidak sempat mendominasi.',
      ];

  @override
  String get theory => 'Bakteri berkembang biak dengan pembelahan biner. Grafik memakai skala logaritma sehingga fase eksponensial tampak sebagai garis lurus. '
      'Tekan "Beri antibiotik" saat fase log: populasi turun tajam, tetapi garis merah (resisten) terus naik — inilah dasar munculnya resistensi antibiotik.';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    final Offset o = Offset(s.width * 0.42, (by + 40) / 2);
    final double r = math.min(s.width * 0.3, (by - 60) / 2);
    // cawan petri
    c.drawOval(Rect.fromCenter(center: o + Offset(4, r * 0.1 + 10), width: (r + 10) * 2, height: (r + 10) * 1.9), Paint()
      ..color = Colors.black.withOpacity(0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    c.drawCircle(o, r + 8, Paint()..shader = ui.Gradient.radial(o, r + 8, const [Color(0x22E2E8F0), Color(0x55E2E8F0)], const [0.9, 1]));
    final Color agar = Color.alphaBlend(const Color(0xFFF2DFA0).withOpacity(food.clamp(0.0, 1.0)), const Color(0xFF8A5A2A));
    c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o - Offset(r * 0.3, r * 0.3), r * 1.4, [Color.alphaBlend(Colors.white.withOpacity(0.15), agar).withOpacity(0.75), agar.withOpacity(0.6)]));
    final double total = n + nRes;
    final double lg = total < 1 ? 0.0 : math.log(total) / math.ln10;
    final int dots = ((lg - 2) * 60).clamp(0, 420).round();
    final double resFrac = total < 1 ? 0.0 : nRes / total;
    final math.Random rnd = math.Random(12);
    for (int i = 0; i < dots; i++) {
      final double a = rnd.nextDouble() * 2 * math.pi, rr = math.sqrt(rnd.nextDouble()) * (r - 8);
      final Offset q = o + Offset(math.cos(a), math.sin(a)) * rr;
      final bool res = i < dots * resFrac;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: q, width: 7, height: 3.5), const Radius.circular(2)), Paint()..color = (res ? PD.red : (tox > 0.3 ? const Color(0xFF6B7280) : const Color(0xFFF0FDF4))).withOpacity(0.9));
    }
    if (abx > 0) {
      c.drawCircle(o + Offset(r * 0.35, -r * 0.3), 14, Paint()..color = Colors.white);
      c.drawCircle(o + Offset(r * 0.35, -r * 0.3), r * 0.45, Paint()..color = const Color(0x2238BDF8));
      PD.text(c, 'antibiotik', o + Offset(r * 0.35, -r * 0.3 + 18), size: 10, color: PD.cyan, center: true);
    }
    c.drawCircle(
        o,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white.withOpacity(0.6));
    c.drawCircle(
        o,
        r + 8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white.withOpacity(0.35));
    c.drawArc(Rect.fromCircle(center: o, radius: r + 4), math.pi * 1.1, math.pi * 0.45, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withOpacity(0.35));
    // inkubator
    final double dr = 28 * PD.k(s) + 10;
    PD.dial(c, Offset(math.min(s.width * 0.84, s.width - dr - 12), by - dr - 40), dr, v('T'), 0, 60, label: 'inkubator', unit: '°C', color: v('T') > 45 ? PD.red : PD.cyan);
    PD.pillLeft(c, phase, const Offset(12, 12), color: PD.amber, maxWidth: s.width * 0.6);
    PD.pill(c, 'N ≈ 10^${fmt(lg, 1)} sel/mL', Offset(o.dx, by + (s.height - by) / 2), color: PD.green);
  }
}
