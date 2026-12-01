// ============================================================================
// LAB FISIKA — GELOMBANG & OPTIK
// Gelombang tali (berjalan & stasioner) · Efek Doppler · Lensa & cermin ·
// Pembiasan cahaya (Hukum Snellius, pemantulan total)
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'physics_lab_core.dart';

// ============================================================================
// 9. GELOMBANG TALI
// ============================================================================
class GelombangExp extends PhysExperiment {
  @override
  String get id => 'gelombang';
  @override
  String get title => 'Gelombang pada Tali';
  @override
  String get category => 'Gelombang & Optik';
  @override
  String get subtitle => 'Gelombang berjalan & stasioner, simpul & perut';
  @override
  IconData get icon => Icons.ssid_chart_rounded;

  static const double L = 4.0;
  static const double markX = 1.0;
  final PhysSeries sy = PhysSeries('y titik merah (cm)', PD.red);

  GelombangExp() {
    addParam(PhysParam('A', 'Amplitudo A', unit: 'm', min: 0.02, max: 0.2, step: 0.01, value: 0.08, decimals: 2));
    addParam(PhysParam('f', 'Frekuensi f', unit: 'Hz', min: 0.2, max: 3, step: 0.05, value: 1, decimals: 2));
    addParam(PhysParam('v', 'Cepat rambat v', unit: 'm/s', min: 0.5, max: 5, step: 0.1, value: 2));
    addParam(PhysParam('mode', 'Jenis gelombang', value: 0, choices: const ['Berjalan', 'Stasioner ujung terikat', 'Stasioner ujung bebas']));
    reset();
  }

  double get lambda => v('v') / v('f');
  double get k => 2 * math.pi / lambda;
  double get omega => 2 * math.pi * v('f');

  @override
  List<PhysSeries> get series => [sy];
  @override
  String get graphY => 'simpangan (cm)';

  @override
  void reset() => resetClock();

  double y(double x) {
    final double amp = v('A');
    switch (choice('mode')) {
      case 1:
        return 2 * amp * math.sin(k * (L - x)) * math.cos(omega * t);
      case 2:
        return 2 * amp * math.cos(k * (L - x)) * math.cos(omega * t);
      default:
        if (x > v('v') * t) return 0;
        return amp * math.sin(omega * t - k * x);
    }
  }

  @override
  void step(double dt) {
    t += dt;
    sampleEvery(dt, 0.02, () => sy.add(t, y(markX) * 100));
  }

  List<double> get _nodes {
    final List<double> out = <double>[];
    final int mode = choice('mode');
    if (mode == 0) return out;
    for (int n = 0; n < 40; n++) {
      final double xp = mode == 1 ? n * lambda / 2 : (2 * n + 1) * lambda / 4;
      if (xp > L + 1e-9) break;
      out.add(L - xp);
    }
    return out;
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Panjang gelombang λ', fmt(lambda, 2), 'm', PD.amber),
    PhysReadout('Periode T', fmt(1 / v('f'), 2), 's'),
    PhysReadout('Bilangan gelombang k', fmt(k, 2), 'rad/m'),
    PhysReadout('Frekuensi sudut ω', fmt(omega, 2), 'rad/s'),
    PhysReadout('Gelombang pada tali', fmt(L / lambda, 2), 'λ'),
    if (choice('mode') > 0) PhysReadout('Jumlah simpul', '${_nodes.length}', '', PD.violet),
    PhysReadout('Simpangan titik merah', fmt(y(markX) * 100, 1), 'cm', PD.red),
  ];

  @override
  List<String> formulas() {
    final String aS = fmt(v('A')), w = fmt(omega), kk = fmt(k);
    final int mode = choice('mode');
    return [
      'λ = v/f = ${fmt(v('v'))}/${fmt(v('f'))} = ${fmt(lambda)} m',
      if (mode == 0) 'y = A·sin(ωt − kx) = $aS·sin($w·t − $kk·x)',
      if (mode == 1) 'y = 2A·sin(kx)·cos(ωt) — simpul tiap λ/2 = ${fmt(lambda / 2)} m dari ujung terikat',
      if (mode == 2) 'y = 2A·cos(kx)·cos(ωt) — perut di ujung bebas, simpul pertama λ/4 = ${fmt(lambda / 4)} m',
      'v = λ·f = ω/k',
    ];
  }

  @override
  String get theory =>
      'Gelombang berjalan memindahkan energi (bentuk gelombang bergerak), sedangkan setiap titik tali hanya naik-turun di tempat — perhatikan titik merah. '
      'Bila gelombang datang dipantulkan ujung tali, gelombang datang dan pantul berinterferensi membentuk gelombang stasioner dengan simpul (diam) dan perut (simpangan terbesar). '
      'Ujung terikat menjadi simpul dan memantulkan gelombang terbalik; ujung bebas menjadi perut.';

  @override
  void paint(Canvas c, Size s) {
    PD.lab(c, s, bench: 0.9);
    final double x0 = 70, x1 = s.width - 50;
    final double ppm = (x1 - x0) / L;
    final double cy = s.height * 0.45;
    final double ppy = s.height * 0.32 / 0.4;
    // penggetar
    final double yDrive = y(0);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x0 - 30, cy), width: 40, height: 70), const Radius.circular(6)), Paint()..color = const Color(0xFF334155));
    c.drawRect(Rect.fromCenter(center: Offset(x0 - 6, cy - yDrive * ppy), width: 14, height: 8), Paint()..color = const Color(0xFFCBD5E1));
    PD.text(c, 'Penggetar\n${fmt(v('f'), 2)} Hz', Offset(x0 - 30, cy + 54), size: 9.5, color: PD.dim, center: true);
    // ujung kanan
    if (choice('mode') == 2) {
      c.drawLine(
        Offset(x1 + 6, cy - 0.45 * ppy),
        Offset(x1 + 6, cy + 0.45 * ppy),
        Paint()
          ..color = const Color(0xFF94A3B8)
          ..strokeWidth = 3,
      );
      c.drawCircle(
        Offset(x1 + 6, cy - y(L) * ppy),
        6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = PD.amber,
      );
    } else {
      c.drawRect(Rect.fromLTWH(x1, cy - 60, 12, 120), Paint()..color = const Color(0xFF64748B));
    }
    // garis setimbang
    PD.dashLine(
      c,
      Offset(x0, cy),
      Offset(x1, cy),
      Paint()
        ..color = Colors.white24
        ..strokeWidth = 1,
    );
    // amplop stasioner
    if (choice('mode') > 0) {
      final Path env = Path(), env2 = Path();
      for (int i = 0; i <= 160; i++) {
        final double x = L * i / 160;
        final double amp = choice('mode') == 1 ? 2 * v('A') * math.sin(k * (L - x)).abs() : 2 * v('A') * math.cos(k * (L - x)).abs();
        final Offset p1 = Offset(x0 + x * ppm, cy - amp * ppy), p2 = Offset(x0 + x * ppm, cy + amp * ppy);
        if (i == 0) {
          env.moveTo(p1.dx, p1.dy);
          env2.moveTo(p2.dx, p2.dy);
        } else {
          env.lineTo(p1.dx, p1.dy);
          env2.lineTo(p2.dx, p2.dy);
        }
      }
      final Paint ep = Paint()
        ..style = PaintingStyle.stroke
        ..color = PD.violet.withOpacity(0.35)
        ..strokeWidth = 1.2;
      c.drawPath(env, ep);
      c.drawPath(env2, ep);
      for (final double nx in _nodes) {
        final Offset o = Offset(x0 + nx * ppm, cy);
        c.drawCircle(o, 5, Paint()..color = PD.violet);
        PD.text(c, 'S', o + const Offset(0, 14), size: 9.5, color: PD.violet, center: true, bold: true);
      }
    }
    // tali (manik-manik)
    final Path rope = Path();
    const int n = 200;
    for (int i = 0; i <= n; i++) {
      final double x = L * i / n;
      final Offset p = Offset(x0 + x * ppm, cy - y(x) * ppy);
      if (i == 0) {
        rope.moveTo(p.dx, p.dy);
      } else {
        rope.lineTo(p.dx, p.dy);
      }
    }
    c.drawPath(
      rope,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFDE68A),
    );
    for (int i = 0; i <= 40; i++) {
      final double x = L * i / 40;
      c.drawCircle(Offset(x0 + x * ppm, cy - y(x) * ppy), 2.4, Paint()..color = const Color(0xFFF59E0B));
    }
    final Offset mk = Offset(x0 + markX * ppm, cy - y(markX) * ppy);
    PD.ball(c, mk, 7, PD.red);
    PD.dashLine(
      c,
      Offset(mk.dx, cy - 0.42 * ppy),
      Offset(mk.dx, cy + 0.42 * ppy),
      Paint()
        ..color = PD.red.withOpacity(0.4)
        ..strokeWidth = 1,
    );
    // braket λ
    if (lambda < L) {
      final double by2 = cy + 0.46 * ppy;
      final double a = x0 + 0.2 * ppm, b = a + lambda * ppm;
      final Paint bp = Paint()
        ..color = PD.amber
        ..strokeWidth = 1.5;
      c.drawLine(Offset(a, by2), Offset(b, by2), bp);
      c.drawLine(Offset(a, by2 - 6), Offset(a, by2 + 6), bp);
      c.drawLine(Offset(b, by2 - 6), Offset(b, by2 + 6), bp);
      PD.pill(c, 'λ = ${fmt(lambda, 2)} m', Offset((a + b) / 2, by2 + 16), color: PD.amber);
    }
    PD.ruler(c, x0, s.height * 0.9 - 26, ppm, L, every: 0.5, labelEvery: 2);
  }
}

// ============================================================================
// 10. EFEK DOPPLER
// ============================================================================
class DopplerExp extends PhysExperiment {
  @override
  String get id => 'doppler';
  @override
  String get title => 'Efek Doppler';
  @override
  String get category => 'Gelombang & Optik';
  @override
  String get subtitle => 'Sirene bergerak, muka gelombang, gelombang kejut';
  @override
  IconData get icon => Icons.campaign_rounded;

  static const double world = 420; // lebar dunia (m)
  static const double obsA = 165, obsB = -165;
  double xs = -150;
  double _emitAcc = 0;
  final List<Offset> fronts = <Offset>[]; // (x emisi, waktu emisi)
  final PhysSeries sA = PhysSeries('f di A (Hz)', PD.green);
  final PhysSeries sB = PhysSeries('f di B (Hz)', PD.pink);

  DopplerExp() {
    addParam(PhysParam('f', 'Frekuensi sumber f', unit: 'Hz', min: 100, max: 1000, step: 10, value: 440, decimals: 0));
    addParam(PhysParam('vs', 'Kecepatan sumber vs', unit: 'm/s', min: 0, max: 500, step: 5, value: 80, decimals: 0));
    addParam(PhysParam('c', 'Cepat rambat bunyi', unit: 'm/s', min: 300, max: 360, step: 1, value: 340, decimals: 0));
    reset();
  }

  double get mach => v('vs') / v('c');

  @override
  List<PhysSeries> get series => [sA, sB];
  @override
  String get graphY => 'frekuensi terdengar (Hz)';

  @override
  void reset() {
    resetClock();
    xs = -150;
    fronts.clear();
    _emitAcc = 1;
  }

  double heard(double obsX) {
    final double c0 = v('c'), vs = v('vs'), f = v('f');
    final bool approaching = xs < obsX;
    if (approaching) {
      if (vs >= c0) return double.nan;
      return f * c0 / (c0 - vs);
    }
    return f * c0 / (c0 + vs);
  }

  @override
  void step(double dt) {
    const double slow = 0.5; // gerak lambat agar muka gelombang terlihat
    final double dw = dt * slow;
    t += dw;
    xs += v('vs') * dw;
    if (xs > world / 2 + 20) {
      xs = -world / 2 - 20;
      fronts.clear();
    }
    _emitAcc += dw;
    if (_emitAcc >= 0.06) {
      _emitAcc = 0;
      fronts.add(Offset(xs, t));
    }
    fronts.removeWhere((e) => (t - e.dy) * v('c') > world * 1.2);
    sampleEvery(dw, 0.03, () {
      final double fa = heard(obsA), fb = heard(obsB);
      if (fa.isFinite) sA.add(t, fa);
      sB.add(t, fb);
    });
  }

  @override
  List<PhysReadout> readouts() {
    final double c0 = v('c'), vs = v('vs'), f = v('f');
    final double fa = heard(obsA);
    return [
      PhysReadout('Frekuensi sumber', fmt(f, 0), 'Hz'),
      PhysReadout('Di A (${xs < obsA ? 'didekati' : 'dijauhi'})', fa.isFinite ? fmt(fa, 0) : 'gelombang kejut', fa.isFinite ? 'Hz' : '', PD.green),
      PhysReadout('Di B (${xs < obsB ? 'didekati' : 'dijauhi'})', fmt(heard(obsB), 0), 'Hz', PD.pink),
      PhysReadout('λ di depan sumber', vs < c0 ? fmt((c0 - vs) / f, 3) : '—', 'm'),
      PhysReadout('λ di belakang sumber', fmt((c0 + vs) / f, 3), 'm'),
      PhysReadout('Bilangan Mach', fmt(mach, 2), '', mach >= 1 ? PD.red : null),
    ];
  }

  @override
  List<String> formulas() {
    final double c0 = v('c'), vs = v('vs'), f = v('f');
    return [
      'f_p = f_s · (v ± v_p)/(v ∓ v_s)   (pendengar diam: v_p = 0)',
      'Didekati: f\' = ${fmt(f, 0)} × ${fmt(c0, 0)}/(${fmt(c0, 0)} − ${fmt(vs, 0)}) = ${vs < c0 ? fmt(f * c0 / (c0 - vs), 0) : '∞'} Hz',
      'Dijauhi: f\' = ${fmt(f, 0)} × ${fmt(c0, 0)}/(${fmt(c0, 0)} + ${fmt(vs, 0)}) = ${fmt(f * c0 / (c0 + vs), 0)} Hz',
      if (mach >= 1) 'sin α = v/v_s = ${fmt(1 / mach, 2)} → sudut kerucut Mach α = ${fmt(deg(math.asin(1 / mach)), 1)}°',
    ];
  }

  @override
  String get theory =>
      'Sumber bunyi yang bergerak "mengejar" gelombang yang dipancarkannya sendiri: muka gelombang di depannya merapat (panjang gelombang pendek → frekuensi lebih tinggi), di belakangnya merenggang (frekuensi lebih rendah). '
      'Inilah sebabnya sirene ambulans terdengar tinggi saat mendekat lalu tiba-tiba rendah setelah lewat (lihat grafik). '
      'Bila kecepatan sumber ≥ cepat rambat bunyi, muka gelombang menumpuk membentuk kerucut gelombang kejut (sonic boom). '
      'Catatan: jarak antar-lingkaran digambar diperlambat agar terlihat; nilai frekuensi tetap dihitung dengan rumus.';

  @override
  void paint(Canvas c, Size s) {
    final double gy = PD.outdoor(c, s, ground: 0.78);
    final double ppm = s.width / world;
    final double roadY = gy - 2;
    Offset w2s(double x, double yUp) => Offset(s.width / 2 + x * ppm, roadY - 40 - yUp * ppm);
    // muka gelombang
    for (final Offset fr in fronts) {
      final double r = (t - fr.dy) * v('c') * ppm;
      final double age = ((t - fr.dy) * v('c') / (world * 1.2)).clamp(0.0, 1.0);
      c.drawCircle(
        w2s(fr.dx, 0),
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = PD.cyan.withOpacity(0.75 * (1 - age)),
      );
    }
    // kerucut Mach
    if (mach >= 1 && fronts.isNotEmpty) {
      final double a = math.asin(1 / mach);
      final Offset tip = w2s(xs, 0);
      final double len = s.width;
      final Paint mp = Paint()
        ..color = PD.red.withOpacity(0.8)
        ..strokeWidth = 2;
      c.drawLine(tip, tip + Offset(-math.cos(a), -math.sin(a)) * len, mp);
      c.drawLine(tip, tip + Offset(-math.cos(a), math.sin(a)) * len, mp);
      PD.pill(c, 'Gelombang kejut (Mach ${fmt(mach, 2)})', Offset(s.width / 2, 26), color: PD.red, border: PD.red);
    }
    // jalan
    c.drawRect(Rect.fromLTWH(0, gy, s.width, s.height - gy), Paint()..color = const Color(0xFF1F2937));
    // sumber (ambulans)
    final Offset src = w2s(xs, 0);
    final Rect body = Rect.fromCenter(center: src + const Offset(0, 22), width: 58, height: 26);
    c.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(6)), Paint()..color = Colors.white);
    c.drawRect(Rect.fromLTWH(body.left + 6, body.top + 9, body.width - 12, 5), Paint()..color = PD.red);
    final bool blink = (t * 6).floor().isEven;
    c.drawCircle(Offset(body.center.dx, body.top - 3), 5, Paint()..color = blink ? PD.red : PD.blue);
    c.drawCircle(Offset(body.left + 12, body.bottom), 6, Paint()..color = const Color(0xFF111827));
    c.drawCircle(Offset(body.right - 12, body.bottom), 6, Paint()..color = const Color(0xFF111827));
    if (v('vs') > 0) PD.arrow(c, Offset(body.center.dx, body.top - 18), Offset(body.center.dx + 30 + v('vs') * 0.15, body.top - 18), PD.amber, width: 2.5, label: 'vs');
    // pendengar
    void listener(double x, String name, Color col) {
      final Offset o = w2s(x, 0) + const Offset(0, 14);
      c.drawCircle(o + const Offset(0, -16), 8, Paint()..color = const Color(0xFFFCD34D));
      c.drawLine(
        o + const Offset(0, -8),
        o + const Offset(0, 16),
        Paint()
          ..color = col
          ..strokeWidth = 4,
      );
      final double fh = heard(x);
      PD.pill(c, '$name: ${fh.isFinite ? '${fmt(fh, 0)} Hz' : 'BOOM!'}', o + const Offset(0, -40), color: col, border: col);
    }

    listener(obsA, 'A', PD.green);
    listener(obsB, 'B', PD.pink);
  }
}

// ============================================================================
// 11. LENSA & CERMIN
// ============================================================================
class OptikExp extends PhysExperiment {
  @override
  String get id => 'optik';
  @override
  String get title => 'Lensa & Cermin';
  @override
  String get category => 'Gelombang & Optik';
  @override
  String get subtitle => 'Sinar istimewa, sifat bayangan, perbesaran';
  @override
  IconData get icon => Icons.center_focus_strong_rounded;

  final PhysSeries curve1 = PhysSeries('s\' terhadap s', PD.cyan, maxPoints: 400);
  final PhysSeries curve2 = PhysSeries('', PD.cyan, maxPoints: 400);
  final PhysSeries now = PhysSeries('posisi sekarang', PD.amber, dots: true);
  bool _dragging = false;

  OptikExp() {
    addParam(PhysParam('type', 'Alat optik', value: 0, choices: const ['Lensa cembung', 'Lensa cekung', 'Cermin cekung', 'Cermin cembung']));
    addParam(PhysParam('f', 'Jarak fokus |f|', unit: 'cm', min: 5, max: 40, step: 1, value: 15, decimals: 0));
    addParam(PhysParam('s', 'Jarak benda s', unit: 'cm', min: 2, max: 90, step: 0.5, value: 30));
    addParam(PhysParam('h', 'Tinggi benda h', unit: 'cm', min: 2, max: 10, step: 0.5, value: 5));
    reset();
  }

  bool get isMirror => choice('type') >= 2;
  double get fs => (choice('type') == 0 || choice('type') == 2) ? v('f') : -v('f');
  double get si {
    final double s = v('s');
    final double inv = 1 / fs - 1 / s;
    if (inv.abs() < 1e-9) return double.infinity;
    return 1 / inv;
  }

  double get mag => si.isFinite ? -si / v('s') : double.infinity;

  @override
  String? get hint => 'Seret benda (panah oranye) ke kiri/kanan';

  @override
  List<PhysSeries> get series => [curve1, curve2, now];
  @override
  String get graphX => 's (cm)';
  @override
  String get graphY => 's\' (cm)';

  @override
  void reset() {
    resetClock();
    curve1.clear();
    curve2.clear();
    for (double s = 2; s <= 90; s += 0.5) {
      final double inv = 1 / fs - 1 / s;
      if (inv.abs() < 1e-6) continue;
      final double sp = 1 / inv;
      if (sp.abs() > 200) continue;
      (s < fs.abs() || fs < 0 ? curve1 : curve2).add(s, sp);
    }
    now.clear();
    if (si.isFinite && si.abs() < 200) now.add(v('s'), si);
  }

  @override
  void onParamChanged(PhysParam x) => reset();

  @override
  void step(double dt) {
    t += dt;
  }

  String get sifat {
    final double sp = si;
    if (!sp.isFinite) return 'Tidak terbentuk bayangan (benda di titik fokus, sinar sejajar)';
    final bool real = sp > 0;
    final double m = mag.abs();
    final String size = (m - 1).abs() < 0.02 ? 'sama besar' : (m > 1 ? 'diperbesar' : 'diperkecil');
    return '${real ? 'Nyata' : 'Maya'}, ${mag < 0 ? 'terbalik' : 'tegak'}, $size';
  }

  @override
  List<PhysReadout> readouts() {
    final double sp = si;
    return [
      PhysReadout('Jarak bayangan s\'', sp.isFinite ? fmt(sp, 1) : '∞', 'cm', PD.violet),
      PhysReadout('Perbesaran M', mag.isFinite ? fmt(mag, 2) : '∞', '×'),
      PhysReadout('Tinggi bayangan h\'', mag.isFinite ? fmt(mag * v('h'), 1) : '∞', 'cm'),
      PhysReadout('Sifat bayangan', sifat, '', PD.amber),
      if (!isMirror) PhysReadout('Kekuatan lensa P', fmt(100 / fs, 2), 'dioptri'),
      PhysReadout('Jari-jari kelengkungan', fmt(2 * fs.abs(), 0), 'cm'),
    ];
  }

  @override
  List<String> formulas() {
    final double sp = si;
    return [
      '1/f = 1/s + 1/s\' → 1/${fmt(fs, 0)} = 1/${fmt(v('s'), 1)} + 1/s\'',
      's\' = s·f/(s − f) = ${sp.isFinite ? fmt(sp, 1) : '∞'} cm',
      'M = −s\'/s = ${mag.isFinite ? fmt(mag, 2) : '∞'};  h\' = M·h = ${mag.isFinite ? fmt(mag * v('h'), 1) : '∞'} cm',
      if (!isMirror) 'P = 100/f(cm) = ${fmt(100 / fs, 2)} dioptri',
      'Tanda: f positif untuk lensa cembung & cermin cekung; s\' positif = bayangan nyata.',
    ];
  }

  @override
  String get theory =>
      'Tiga sinar istimewa cukup untuk melukis bayangan: (1) sinar sejajar sumbu utama dibiaskan/dipantulkan melalui titik fokus, (2) sinar melalui pusat optik (lensa) atau titik pusat kelengkungan (cermin) diteruskan/dipantulkan balik, '
      '(3) sinar melalui titik fokus keluar sejajar sumbu utama. Bayangan nyata terbentuk dari perpotongan sinar sebenarnya (dapat ditangkap layar), bayangan maya dari perpanjangan sinar (garis putus-putus). '
      'Lensa cekung dan cermin cembung selalu menghasilkan bayangan maya, tegak, diperkecil.';

  // --- geometri layar
  double _cx = 0, _ay = 0, _ppc = 1;
  double _xOfD(double d) => isMirror ? _cx - d * _ppc : _cx + d * _ppc;

  @override
  bool hitTest(Offset pos, Size size) {
    final double ox = _cx - v('s') * _ppc;
    _dragging = (pos.dx - ox).abs() < 30 && (pos.dy - _ay).abs() < v('h') * _ppc + 30;
    return _dragging;
  }

  @override
  void drag(Offset pos, Size size) {
    if (!_dragging) return;
    p['s']!.value = ((_cx - pos.dx) / _ppc).clamp(2.0, 90.0);
    p['s']!.value = (p['s']!.value * 2).roundToDouble() / 2;
    reset();
  }

  @override
  void endDrag() => _dragging = false;

  @override
  void paint(Canvas c, Size sz) {
    PD.lab(c, sz, bench: 0.97);
    _cx = sz.width * (isMirror ? 0.62 : 0.5);
    _ay = sz.height * 0.52;
    _ppc = (sz.width * (isMirror ? 0.6 : 0.5) - 30) / 95;
    final double f = fs, sObj = v('s'), h = v('h');
    // sumbu utama
    c.drawLine(
      Offset(0, _ay),
      Offset(sz.width, _ay),
      Paint()
        ..color = Colors.white38
        ..strokeWidth = 1,
    );
    // titik F & 2F
    void mark(double d, String lab) {
      final double x = _xOfD(d);
      if (x < 0 || x > sz.width) return;
      c.drawCircle(Offset(x, _ay), 4, Paint()..color = PD.amber);
      PD.text(c, lab, Offset(x, _ay + 14), size: 11, color: PD.amber, center: true, bold: true);
    }

    if (isMirror) {
      mark(f, 'F');
      mark(2 * f, f > 0 ? 'M (2F)' : 'M');
    } else {
      mark(f.abs(), f > 0 ? 'F₂' : 'F₁');
      mark(-f.abs(), f > 0 ? 'F₁' : 'F₂');
      mark(2 * f.abs(), '2F');
      mark(-2 * f.abs(), '2F');
    }
    // alat optik
    const double halfH = 16; // cm
    final double hp = halfH * _ppc;
    if (!isMirror) {
      final double bulge = 12.0 * (f > 0 ? 1 : -1);
      final Path lens = Path()
        ..moveTo(_cx, _ay - hp)
        ..quadraticBezierTo(_cx + bulge + (f > 0 ? 0 : 10), _ay, _cx, _ay + hp)
        ..quadraticBezierTo(_cx - bulge - (f > 0 ? 0 : 10), _ay, _cx, _ay - hp)
        ..close();
      if (f < 0) {
        final Path cc = Path()
          ..moveTo(_cx - 10, _ay - hp)
          ..lineTo(_cx + 10, _ay - hp)
          ..quadraticBezierTo(_cx + 2, _ay, _cx + 10, _ay + hp)
          ..lineTo(_cx - 10, _ay + hp)
          ..quadraticBezierTo(_cx - 2, _ay, _cx - 10, _ay - hp)
          ..close();
        c.drawPath(cc, Paint()..color = PD.cyan.withOpacity(0.25));
        c.drawPath(
          cc,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = PD.cyan,
        );
      } else {
        c.drawPath(lens, Paint()..color = PD.cyan.withOpacity(0.25));
        c.drawPath(
          lens,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = PD.cyan,
        );
      }
    } else {
      final double sag = 14.0 * (f > 0 ? 1 : -1);
      final Path m = Path()
        ..moveTo(_cx + sag, _ay - hp)
        ..quadraticBezierTo(_cx - sag, _ay, _cx + sag, _ay + hp);
      c.drawPath(
        m,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = const Color(0xFFE2E8F0),
      );
      for (double yy = -hp; yy <= hp; yy += 10) {
        final double frac = yy / hp;
        final double xm = _cx + sag * (2 * frac * frac - 1) + sag;
        c.drawLine(
          Offset(xm + 2, _ay + yy),
          Offset(xm + 10, _ay + yy - 6),
          Paint()
            ..color = Colors.white38
            ..strokeWidth = 1,
        );
      }
    }
    // benda
    final double ox = _cx - sObj * _ppc;
    final Offset objTop = Offset(ox, _ay - h * _ppc);
    PD.arrow(c, Offset(ox, _ay), objTop, const Color(0xFFF97316), width: 4);
    PD.text(c, 'benda', Offset(ox, _ay + 26), size: 10, color: const Color(0xFFF97316), center: true);
    // sinar istimewa (pendekatan paraksial)
    final List<List<double>> rays = <List<double>>[]; // [yl, mOut]
    rays.add([h, -h / f]); // sejajar → melalui F
    final double m2 = -h / sObj;
    rays.add([0, m2]); // melalui pusat
    if ((f - sObj).abs() > 1e-3) {
      final double yl3 = h * f / (f - sObj);
      if (yl3.abs() < halfH) rays.add([yl3, 0]);
    }
    final double sp = si;
    final List<Color> rc = [const Color(0xFFFDE047), const Color(0xFF4ADE80), const Color(0xFFF472B6)];
    for (int i = 0; i < rays.length; i++) {
      final double yl = rays[i][0], mOut = rays[i][1];
      final Offset hit = Offset(_cx, _ay - yl * _ppc);
      final Paint rp = Paint()
        ..color = rc[i]
        ..strokeWidth = 2;
      c.drawLine(objTop, hit, rp);
      const double dFar = 120;
      final Offset far = Offset(_xOfD(dFar), _ay - (yl + mOut * dFar) * _ppc);
      c.drawLine(hit, far, rp);
      // perpanjangan maya
      if (sp.isFinite && sp < 0) {
        final Offset virt = Offset(_xOfD(sp), _ay - (yl + mOut * sp) * _ppc);
        PD.dashLine(
          c,
          hit,
          virt,
          Paint()
            ..color = rc[i].withOpacity(0.6)
            ..strokeWidth = 1.4,
        );
      }
      // pulsa cahaya
      final double ph = (t * 0.6 + i * 0.33) % 1.0;
      final Offset pp = ph < 0.45 ? Offset.lerp(objTop, hit, ph / 0.45)! : Offset.lerp(hit, far, (ph - 0.45) / 0.55)!;
      c.drawCircle(pp, 4, Paint()..color = rc[i]);
      c.drawCircle(pp, 9, Paint()..color = rc[i].withOpacity(0.25));
    }
    // bayangan
    if (sp.isFinite && sp.abs() < 400) {
      final double ix = _xOfD(sp);
      final double ih = mag * h;
      final Offset top = Offset(ix, _ay - ih * _ppc);
      if (sp > 0) {
        PD.arrow(c, Offset(ix, _ay), top, PD.violet, width: 4);
      } else {
        PD.arrow(c, Offset(ix, _ay), top, PD.violet, width: 3, dashed: true);
      }
      PD.text(c, sp > 0 ? 'bayangan nyata' : 'bayangan maya', Offset(ix, _ay + (ih > 0 ? 26 : -26)), size: 10, color: PD.violet, center: true, bold: true);
    }
    PD.pill(c, sifat, Offset(sz.width / 2, 24), color: PD.amber, border: Colors.white24);
  }
}

// ============================================================================
// 12. PEMBIASAN CAHAYA (SNELLIUS)
// ============================================================================
class SnelliusExp extends PhysExperiment {
  @override
  String get id => 'snellius';
  @override
  String get title => 'Pembiasan Cahaya (Snellius)';
  @override
  String get category => 'Gelombang & Optik';
  @override
  String get subtitle => 'Indeks bias, sudut kritis, pemantulan total';
  @override
  IconData get icon => Icons.flare_rounded;

  static const List<String> media = ['Udara (1,00)', 'Air (1,33)', 'Minyak (1,47)', 'Kaca (1,50)', 'Intan (2,42)'];
  static const List<double> nVals = [1.0, 1.33, 1.47, 1.5, 2.42];
  static const List<int> mediaColor = [0x000F172A, 0x553B82F6, 0x55D97706, 0x5594A3B8, 0x66A5F3FC];
  final PhysSeries curve = PhysSeries('θ₂ terhadap θ₁', PD.cyan, maxPoints: 200);
  final PhysSeries now = PhysSeries('sekarang', PD.amber, dots: true);
  bool _drag = false;
  Offset _o = Offset.zero;

  SnelliusExp() {
    addParam(PhysParam('m1', 'Medium 1 (atas)', value: 3, choices: media));
    addParam(PhysParam('m2', 'Medium 2 (bawah)', value: 0, choices: media));
    addParam(PhysParam('th', 'Sudut datang θ₁', unit: '°', min: 0, max: 89, step: 0.5, value: 35));
    reset();
  }

  double get n1 => nVals[choice('m1')];
  double get n2 => nVals[choice('m2')];
  double get sin2 => n1 * math.sin(rad(v('th'))) / n2;
  bool get tir => sin2 > 1;
  double get th2 => tir ? double.nan : deg(math.asin(sin2));
  double? get critical => n1 > n2 ? deg(math.asin(n2 / n1)) : null;

  double get reflectance {
    if (tir) return 1;
    final double c1 = math.cos(rad(v('th'))), c2 = math.cos(rad(th2));
    final double rs = (n1 * c1 - n2 * c2) / (n1 * c1 + n2 * c2);
    final double rp = (n2 * c1 - n1 * c2) / (n2 * c1 + n1 * c2);
    return ((rs * rs + rp * rp) / 2).clamp(0.0, 1.0);
  }

  @override
  String? get hint => 'Seret laser untuk mengubah sudut datang';

  @override
  List<PhysSeries> get series => [curve, now];
  @override
  String get graphX => 'θ₁ (°)';
  @override
  String get graphY => 'θ₂ (°)';

  @override
  void reset() {
    resetClock();
    curve.clear();
    for (double a = 0; a <= 89; a += 1) {
      final double s2 = n1 * math.sin(rad(a)) / n2;
      if (s2 > 1) break;
      curve.add(a, deg(math.asin(s2)));
    }
    now.clear();
    if (!tir) now.add(v('th'), th2);
  }

  @override
  void onParamChanged(PhysParam x) => reset();

  @override
  void step(double dt) {
    t += dt;
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('n₁ → n₂', '${fmt(n1)} → ${fmt(n2)}'),
    PhysReadout('Sudut datang θ₁', fmt(v('th'), 1), '°', PD.amber),
    PhysReadout('Sudut bias θ₂', tir ? 'pemantulan total' : fmt(th2, 1), tir ? '' : '°', PD.green),
    PhysReadout('Sudut kritis', critical == null ? 'tidak ada (n₁ < n₂)' : fmt(critical!, 1), critical == null ? '' : '°', PD.red),
    PhysReadout('Cahaya dipantulkan', fmt(reflectance * 100, 1), '%'),
    PhysReadout('Cepat rambat di medium 2', fmtA(3e8 / n2), 'm/s'),
  ];

  @override
  List<String> formulas() => [
    'n₁·sin θ₁ = n₂·sin θ₂ → ${fmt(n1)}·sin ${fmt(v('th'), 1)}° = ${fmt(n2)}·sin θ₂',
    tir ? 'sin θ₂ = ${fmt(sin2, 3)} > 1 → tidak ada sinar bias (pemantulan total)' : 'θ₂ = arcsin(${fmt(sin2, 3)}) = ${fmt(th2, 1)}°',
    if (critical != null) 'sin θ_k = n₂/n₁ = ${fmt(n2 / n1, 3)} → θ_k = ${fmt(critical!, 1)}°',
    'v = c/n;  λ₂ = λ₁·n₁/n₂ (frekuensi tetap)',
  ];

  @override
  String get theory =>
      'Cahaya membelok (dibiaskan) saat melewati batas dua medium karena cepat rambatnya berubah. Dari medium renggang ke rapat (n₁ < n₂) sinar mendekati garis normal; dari rapat ke renggang menjauhi normal. '
      'Bila cahaya dari medium rapat datang dengan sudut lebih besar dari sudut kritis, tidak ada sinar yang keluar — seluruhnya dipantulkan (pemantulan internal total), prinsip kerja serat optik dan kilau intan.';

  @override
  bool hitTest(Offset pos, Size size) {
    _drag = pos.dy < _o.dy;
    if (_drag) drag(pos, size);
    return _drag;
  }

  @override
  void drag(Offset pos, Size size) {
    if (!_drag) return;
    final Offset d = _o - pos;
    final double a = deg(math.atan2(d.dx.abs(), d.dy.abs()));
    p['th']!.value = (a * 2).roundToDouble() / 2;
    p['th']!.value = p['th']!.value.clamp(0.0, 89.0);
    reset();
  }

  @override
  void endDrag() => _drag = false;

  @override
  void paint(Canvas c, Size s) {
    _o = Offset(s.width / 2, s.height * 0.52);
    final Rect top = Rect.fromLTRB(0, 0, s.width, _o.dy), bot = Rect.fromLTRB(0, _o.dy, s.width, s.height);
    c.drawRect(top, Paint()..color = const Color(0xFF0F172A));
    c.drawRect(top, Paint()..color = Color(mediaColor[choice('m1')]));
    c.drawRect(bot, Paint()..color = const Color(0xFF0F172A));
    c.drawRect(bot, Paint()..color = Color(mediaColor[choice('m2')]));
    c.drawLine(
      Offset(0, _o.dy),
      Offset(s.width, _o.dy),
      Paint()
        ..color = Colors.white54
        ..strokeWidth = 1.5,
    );
    PD.text(c, media[choice('m1')], const Offset(16, 14), size: 12, bold: true);
    PD.text(c, media[choice('m2')], Offset(16, _o.dy + 12), size: 12, bold: true);
    PD.dashLine(
      c,
      Offset(_o.dx, 10),
      Offset(_o.dx, s.height - 10),
      Paint()
        ..color = Colors.white38
        ..strokeWidth = 1,
    );
    PD.text(c, 'garis normal', Offset(_o.dx + 6, 12), size: 10, color: PD.dim);
    final double R = math.min(s.width, s.height) * 0.45;
    final double a1 = rad(v('th'));
    final Offset src = _o + Offset(-math.sin(a1), -math.cos(a1)) * R;
    final Offset refl = _o + Offset(math.sin(a1), -math.cos(a1)) * R;
    const Color beam = Color(0xFFEF4444);
    final double rf = reflectance;
    c.drawLine(
      src,
      _o,
      Paint()
        ..color = beam
        ..strokeWidth = 4,
    );
    c.drawLine(
      _o,
      refl,
      Paint()
        ..color = beam.withOpacity(0.15 + 0.85 * rf)
        ..strokeWidth = 1.5 + 2.5 * rf,
    );
    Offset? out;
    if (!tir) {
      final double a2 = rad(th2);
      out = _o + Offset(math.sin(a2), math.cos(a2)) * R;
      c.drawLine(
        _o,
        out,
        Paint()
          ..color = beam.withOpacity(0.25 + 0.75 * (1 - rf))
          ..strokeWidth = 1.5 + 2.5 * (1 - rf),
      );
      c.drawArc(
        Rect.fromCircle(center: _o, radius: 54),
        math.pi / 2 - a2,
        a2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = PD.green
          ..strokeWidth = 2,
      );
      PD.pill(c, 'θ₂ = ${fmt(th2, 1)}°', _o + Offset(math.sin(a2 / 2), math.cos(a2 / 2)) * 80, color: PD.green);
    } else {
      PD.pill(c, 'PEMANTULAN INTERNAL TOTAL', Offset(s.width / 2, _o.dy + 40), color: PD.red, border: PD.red);
    }
    c.drawArc(
      Rect.fromCircle(center: _o, radius: 60),
      -math.pi / 2 - a1,
      a1,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = PD.amber
        ..strokeWidth = 2,
    );
    PD.pill(c, 'θ₁ = ${fmt(v('th'), 1)}°', _o + Offset(-math.sin(a1 / 2), -math.cos(a1 / 2)) * 88, color: PD.amber);
    if (critical != null) PD.pill(c, 'θ kritis = ${fmt(critical!, 1)}°', Offset(s.width - 90, 24), color: PD.red);
    // laser
    c.save();
    c.translate(src.dx, src.dy);
    c.rotate(math.atan2(_o.dy - src.dy, _o.dx - src.dx));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-46, -9, 50, 18), const Radius.circular(4)), Paint()..shader = ui.Gradient.linear(const Offset(0, -9), const Offset(0, 9), const [Color(0xFF64748B), Color(0xFF1F2937)]));
    c.drawCircle(const Offset(4, 0), 4, Paint()..color = beam);
    c.restore();
    // foton
    for (int i = 0; i < 6; i++) {
      final double ph = (t * 0.5 + i / 6) % 1.0;
      if (ph < 0.5) {
        c.drawCircle(Offset.lerp(src, _o, ph / 0.5)!, 3.5, Paint()..color = Colors.white);
      } else {
        final double q = (ph - 0.5) / 0.5;
        if (rf > 0.3 || tir) c.drawCircle(Offset.lerp(_o, refl, q)!, 3, Paint()..color = Colors.white.withOpacity(rf));
        if (out != null) c.drawCircle(Offset.lerp(_o, out, q)!, 3.5, Paint()..color = Colors.white.withOpacity(1 - rf));
      }
    }
  }
}
