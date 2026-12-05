// ============================================================================
// LAB BIOLOGI — SEL & MOLEKULER
// Struktur sel · Osmosis · Enzim katalase · Pembelahan sel · Sintesis protein
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'physics_lab_core.dart';

// ============================================================================
// 4. STRUKTUR SEL
// ============================================================================
class StrukturSelExp extends PhysExperiment {
  @override
  String get id => 'struktur_sel';
  @override
  String get title => 'Struktur Sel';
  @override
  String get category => 'Sel & Molekuler';
  @override
  String get subtitle => 'Sel hewan, tumbuhan, bakteri; fungsi organel';
  @override
  IconData get icon => Icons.bubble_chart_rounded;

  static const Map<String, String> fn = {
    'Membran sel': 'Pembatas sel yang selektif permeabel (lapisan ganda fosfolipid + protein); mengatur keluar-masuk zat.',
    'Dinding sel': 'Lapisan kaku di luar membran (selulosa pada tumbuhan, peptidoglikan pada bakteri); memberi bentuk & perlindungan.',
    'Nukleus': 'Inti sel berisi DNA (kromatin); pusat pengendali kegiatan sel & pewarisan sifat. Dibungkus membran inti berpori.',
    'Nukleolus': 'Anak inti: tempat pembentukan RNA ribosom (rRNA) dan subunit ribosom.',
    'Mitokondria': 'Tempat respirasi seluler (siklus Krebs & transpor elektron) → menghasilkan ATP. "Pembangkit energi sel".',
    'Kloroplas': 'Plastida berklorofil tempat fotosintesis (tilakoid/grana: reaksi terang; stroma: siklus Calvin).',
    'Vakuola': 'Pada tumbuhan berukuran besar (tonoplas); menyimpan air, zat warna, sisa metabolisme, menjaga tekanan turgor.',
    'Retikulum endoplasma kasar': 'RE berribosom: sintesis & pengangkutan protein.',
    'Retikulum endoplasma halus': 'RE tanpa ribosom: sintesis lipid & steroid, detoksifikasi.',
    'Badan Golgi': 'Memodifikasi, mengemas, dan mengirim protein/lipid dalam vesikel; membentuk lisosom.',
    'Ribosom': 'Tempat sintesis protein (translasi mRNA). Ada pada semua sel, termasuk bakteri (70S).',
    'Lisosom': 'Kantong enzim hidrolitik untuk pencernaan intrasel & autofagi (umumnya pada sel hewan).',
    'Sentriol': 'Sepasang silinder mikrotubulus pada sel hewan; membentuk benang spindel saat pembelahan.',
    'Sitoplasma': 'Cairan sel (sitosol) tempat organel berada dan banyak reaksi metabolisme berlangsung.',
    'Nukleoid': 'Daerah DNA sirkuler bakteri tanpa membran inti (prokariot).',
    'Plasmid': 'DNA sirkuler kecil tambahan pada bakteri; sering membawa gen resistensi antibiotik.',
    'Flagela': 'Alat gerak berbentuk cambuk.',
    'Kapsul': 'Lapisan lendir pelindung di luar dinding sel bakteri.',
    'Pili': 'Rambut halus untuk menempel & konjugasi (pertukaran DNA).',
  };

  String selected = 'Nukleus';
  final List<MapEntry<Path, String>> _regions = <MapEntry<Path, String>>[];
  Size _sz = Size.zero;

  /// Kilap lembut + tepi gelap agar organel tampak bervolume.
  void _shade(Canvas c, Path p) {
    final Rect b = p.getBounds();
    c.save();
    c.clipPath(p);
    c.drawRect(b, Paint()..shader = ui.Gradient.radial(b.topLeft + Offset(b.width * 0.32, b.height * 0.28), b.longestSide * 0.75, [Colors.white.withOpacity(0.28), Colors.white.withOpacity(0.0), Colors.black.withOpacity(0.22)], const [0, 0.55, 1]));
    c.restore();
  }

  StrukturSelExp() {
    addParam(PhysParam('type', 'Jenis sel', value: 0, choices: const ['Sel hewan', 'Sel tumbuhan', 'Sel bakteri']));
    addParam(PhysParam('labels', 'Label', value: 0, choices: const ['Tampilkan', 'Sembunyikan (kuis)'], resets: false));
    reset();
  }

  int get type => choice('type');

  @override
  String? get hint => 'Ketuk organel untuk melihat fungsinya';
  @override
  List<PhysSeries> get series => const <PhysSeries>[];
  @override
  String get graphY => '';

  @override
  void reset() {
    resetClock();
    selected = type == 2 ? 'Nukleoid' : 'Nukleus';
  }

  @override
  void step(double dt) => t += dt;

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Organel', selected, '', PD.amber),
    PhysReadout('Fungsi', fn[selected] ?? ''),
    PhysReadout('Tipe', type == 2 ? 'Prokariot (tanpa membran inti)' : 'Eukariot (bermembran inti)'),
    PhysReadout('Ukuran khas', ['10–30 µm', '10–100 µm', '1–5 µm'][type]),
  ];

  @override
  List<String> formulas() => [
    'Sel hewan vs tumbuhan: tumbuhan punya dinding sel, kloroplas, vakuola besar; hewan punya sentriol & lisosom, bentuk tidak tetap.',
    'Prokariot (bakteri): tanpa membran inti & organel bermembran; DNA di nukleoid, ribosom 70S.',
    'Teori sel: semua makhluk hidup tersusun atas sel; sel berasal dari sel sebelumnya (omnis cellula e cellula).',
    'Jalur protein sekretori: ribosom → RE kasar → vesikel → Golgi → membran sel (eksositosis).',
  ];

  @override
  String get theory =>
      'Sel adalah unit struktural dan fungsional terkecil makhluk hidup. Pilih jenis sel lalu ketuk organel untuk mempelajari fungsinya. '
      'Mode kuis menyembunyikan label: tunjuk organel dan minta siswa menebak namanya.';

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

  Path _reg(Path p, String n) {
    _regions.add(MapEntry(p, n));
    return p;
  }

  Paint _fill(String n, Color c0) => Paint()..color = n == selected ? Color.lerp(c0, Colors.white, 0.4)! : c0;

  void _label(Canvas c, String n, Offset at, Offset txt0) {
    if (choice('labels') == 1 && n != selected) return;
    // jaga agar label tetap di dalam layar & tidak tertutup penunjuk waktu
    final double half = (choice('labels') == 1 ? 1 : n.length) * 3.1 + 9;
    double tx = txt0.dx.clamp(half + 4, math.max(half + 4, _sz.width - half - 4)).toDouble();
    double ty = txt0.dy.clamp(14.0, math.max(14.0, _sz.height - 14)).toDouble();
    if (ty < PD.safeTop && tx > _sz.width - 140 - half) ty = PD.safeTop + 2;
    final Offset txt = Offset(tx, ty);
    c.drawLine(
      at,
      txt,
      Paint()
        ..color = n == selected ? PD.amber : Colors.white54
        ..strokeWidth = 1,
    );
    c.drawCircle(at, 2.5, Paint()..color = n == selected ? PD.amber : Colors.white70);
    PD.pill(c, choice('labels') == 1 ? '?' : n, txt, color: n == selected ? PD.amber : PD.ink, size: 10.5);
  }

  @override
  void paint(Canvas c, Size s) {
    _regions.clear();
    _sz = s;
    c.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.radial(s.center(Offset.zero), s.longestSide * 0.6, const [Color(0xFF0F2A2E), Color(0xFF06121A)]));
    if (type == 2) {
      _bacteria(c, s);
    } else {
      _eukaryote(c, s, type == 1);
    }
  }

  void _eukaryote(Canvas c, Size s, bool plant) {
    final Offset o = Offset(s.width * 0.5, s.height * 0.52);
    final double w = math.min(s.width * 0.56, s.height * 1.15), h = math.min(s.height * 0.78, w * 0.7);
    final Rect r = Rect.fromCenter(center: o, width: w, height: h);
    final double wob = math.sin(t * 1.2) * 3;
    Path outline;
    if (plant) {
      outline = Path()..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(18)));
      final Path wall = Path()..addRRect(RRect.fromRectAndRadius(r.inflate(10), const Radius.circular(24)));
      _reg(wall, 'Dinding sel');
      c.drawPath(wall, _fill('Dinding sel', const Color(0xFF65A30D)));
    } else {
      outline = Path()
        ..moveTo(r.left + w * 0.1, r.top + 10 + wob)
        ..cubicTo(r.left + w * 0.45, r.top - 18, r.right - w * 0.15, r.top + 6 - wob, r.right - 6, r.top + h * 0.35)
        ..cubicTo(r.right + 10, r.bottom - h * 0.3, r.right - w * 0.2, r.bottom + 10 + wob, r.left + w * 0.45, r.bottom - 4)
        ..cubicTo(r.left + w * 0.1, r.bottom + 6, r.left - 14, r.top + h * 0.6, r.left + w * 0.1, r.top + 10 + wob)
        ..close();
    }
    _reg(outline, 'Sitoplasma');
    c.drawPath(outline, _fill('Sitoplasma', plant ? const Color(0xFFD9F99D).withOpacity(0.35) : const Color(0xFFFBCFE8).withOpacity(0.3)));
    _shade(c, outline);
    final Path mem = Path.from(outline);
    c.drawPath(
      mem,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = selected == 'Membran sel' ? PD.amber : const Color(0xFFF9A8D4),
    );
    // ring tipis untuk tap membran
    final Path memHit = Path()
      ..addPath(outline, Offset.zero)
      ..fillType = PathFillType.evenOdd;
    final Rect inner = r.deflate(10);
    memHit.addRRect(RRect.fromRectAndRadius(inner, const Radius.circular(18)));
    _reg(memHit, 'Membran sel');

    // vakuola
    if (plant) {
      final Rect vr = Rect.fromLTWH(r.left + w * 0.38, r.top + h * 0.12, w * 0.48, h * 0.62);
      final Path vac = Path()..addRRect(RRect.fromRectAndRadius(vr, Radius.circular(h * 0.2)));
      _reg(vac, 'Vakuola');
      c.drawPath(vac, _fill('Vakuola', const Color(0xFF7DD3FC).withOpacity(0.45)));
    _shade(c, vac);
      _label(c, 'Vakuola', vr.center, Offset(r.right + 90, vr.center.dy - 20));
    }
    // nukleus
    final Offset nc = plant ? Offset(r.left + w * 0.2, r.top + h * 0.32) : o + Offset(-w * 0.04, -h * 0.02);
    final double nr = h * (plant ? 0.15 : 0.18);
    final Path nuc = Path()..addOval(Rect.fromCircle(center: nc, radius: nr));
    _reg(nuc, 'Nukleus');
    c.drawPath(nuc, _fill('Nukleus', const Color(0xFF8B5CF6)));
    _shade(c, nuc);
    for (int i = 0; i < 10; i++) {
      final double a = i * 0.63;
      c.drawCircle(nc + Offset(math.cos(a), math.sin(a)) * nr * 0.55, 2, Paint()..color = const Color(0xFFDDD6FE));
    }
    final Path nucl = Path()..addOval(Rect.fromCircle(center: nc + Offset(nr * 0.25, -nr * 0.15), radius: nr * 0.32));
    _reg(nucl, 'Nukleolus');
    c.drawPath(nucl, _fill('Nukleolus', const Color(0xFF4C1D95)));
    _shade(c, nucl);
    _label(c, 'Nukleus', nc + Offset(-nr * 0.7, nr * 0.5), Offset(r.left - 70, nc.dy + 30));
    _label(c, 'Nukleolus', nc + Offset(nr * 0.25, -nr * 0.15), Offset(nc.dx, r.top - 26));
    // RE kasar & halus
    final Path rer = Path();
    for (int k = 0; k < 3; k++) {
      final double rr = nr + 10 + k * 9;
      rer.addArc(Rect.fromCircle(center: nc, radius: rr), 0.3, 1.6);
    }
    final Paint erP = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = selected == 'Retikulum endoplasma kasar' ? PD.amber : const Color(0xFF38BDF8);
    c.drawPath(rer, erP);
    final Path rerHit = Path()..addOval(Rect.fromCircle(center: nc + Offset.fromDirection(1.1, nr + 19), radius: 22));
    _reg(rerHit, 'Retikulum endoplasma kasar');
    for (int k = 0; k < 3; k++) {
      final double rr = nr + 10 + k * 9;
      for (int j = 0; j < 8; j++) {
        final double a = 0.3 + 1.6 * j / 8;
        c.drawCircle(nc + Offset(math.cos(a), math.sin(a)) * (rr + 3), 1.6, Paint()..color = const Color(0xFF1E3A8A));
      }
    }
    _label(c, 'Retikulum endoplasma kasar', nc + Offset.fromDirection(1.1, nr + 19), Offset(nc.dx - 40, r.bottom + 22));
    final Offset serC = nc + Offset.fromDirection(-0.9, nr + 38);
    final Path ser = Path()
      ..moveTo(serC.dx - 20, serC.dy)
      ..cubicTo(serC.dx - 10, serC.dy - 14, serC.dx + 2, serC.dy + 14, serC.dx + 12, serC.dy)
      ..cubicTo(serC.dx + 18, serC.dy - 10, serC.dx + 24, serC.dy + 6, serC.dx + 30, serC.dy - 4);
    c.drawPath(
      ser,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = selected == 'Retikulum endoplasma halus' ? PD.amber : const Color(0xFF67E8F9),
    );
    _reg(Path()..addOval(Rect.fromCircle(center: serC + const Offset(5, 0), radius: 20)), 'Retikulum endoplasma halus');
    // Golgi
    final Offset gc = plant ? Offset(r.left + w * 0.22, r.bottom - h * 0.25) : o + Offset(w * 0.22, h * 0.12);
    for (int k = 0; k < 4; k++) {
      final Rect gr = Rect.fromCenter(center: gc + Offset(0, k * 7.0), width: 46 - k * 4.0, height: 14);
      c.drawArc(
        gr,
        math.pi * 1.1,
        math.pi * 0.8,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = selected == 'Badan Golgi' ? PD.amber : const Color(0xFFFB923C),
      );
    }
    c.drawCircle(gc + const Offset(30, 2), 4, Paint()..color = const Color(0xFFFB923C));
    _reg(Path()..addOval(Rect.fromCircle(center: gc + const Offset(0, 8), radius: 26)), 'Badan Golgi');
    _label(c, 'Badan Golgi', gc + const Offset(0, 4), Offset(gc.dx + 30, r.bottom + 22));
    // mitokondria
    final List<Offset> mitos = plant ? [Offset(r.left + w * 0.12, r.bottom - h * 0.45), Offset(r.left + w * 0.3, r.bottom - h * 0.12)] : [o + Offset(-w * 0.3, h * 0.18), o + Offset(w * 0.28, -h * 0.2), o + Offset(-w * 0.12, h * 0.3)];
    for (int i = 0; i < mitos.length; i++) {
      final Offset mc = mitos[i];
      c.save();
      c.translate(mc.dx, mc.dy);
      c.rotate(i * 0.9 + 0.3);
      final Rect mr = Rect.fromCenter(center: Offset.zero, width: 46, height: 22);
      c.drawRRect(RRect.fromRectAndRadius(mr, const Radius.circular(11)), _fill('Mitokondria', const Color(0xFFF97316)));
      final Path cr = Path()..moveTo(-18, 0);
      for (int k = 0; k < 6; k++) {
        cr.lineTo(-15 + k * 6.0, k.isEven ? -7 : 7);
      }
      c.drawPath(
        cr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFFFEDD5),
      );
      c.restore();
      _reg(Path()..addOval(Rect.fromCircle(center: mc, radius: 24)), 'Mitokondria');
    }
    _label(c, 'Mitokondria', mitos.first, Offset(r.left - 80, mitos.first.dy + 10));
    // kloroplas
    if (plant) {
      final List<Offset> chl = [Offset(r.left + w * 0.33, r.top + h * 0.12), Offset(r.right - w * 0.08, r.bottom - h * 0.12), Offset(r.left + w * 0.52, r.bottom - h * 0.1), Offset(r.right - w * 0.06, r.top + h * 0.12)];
      for (final Offset q in chl) {
        final Rect cr = Rect.fromCenter(center: q, width: 40, height: 22);
        c.drawOval(cr, _fill('Kloroplas', const Color(0xFF16A34A)));
        for (int k = -1; k <= 1; k++) {
          c.drawRect(Rect.fromCenter(center: q + Offset(k * 10.0, 0), width: 6, height: 10), Paint()..color = const Color(0xFF14532D));
        }
        _reg(Path()..addOval(cr.inflate(4)), 'Kloroplas');
      }
      _label(c, 'Kloroplas', chl[3], Offset(r.right + 80, chl[3].dy - 24));
      _label(c, 'Dinding sel', Offset(r.right + 5, r.center.dy + 40), Offset(r.right + 80, r.center.dy + 60));
    } else {
      // lisosom, sentriol
      final List<Offset> lys = [o + Offset(w * 0.32, h * 0.05), o + Offset(-w * 0.28, -h * 0.22)];
      for (final Offset q in lys) {
        c.drawCircle(q, 10, _fill('Lisosom', const Color(0xFFEAB308)));
        for (int k = 0; k < 4; k++) {
          c.drawCircle(q + Offset.fromDirection(k * 1.6, 4), 1.4, Paint()..color = const Color(0xFF713F12));
        }
        _reg(Path()..addOval(Rect.fromCircle(center: q, radius: 13)), 'Lisosom');
      }
      _label(c, 'Lisosom', lys.first, Offset(r.right + 70, lys.first.dy));
      final Offset ce = o + Offset(w * 0.12, -h * 0.28);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: ce, width: 22, height: 9), const Radius.circular(3)), _fill('Sentriol', const Color(0xFF14B8A6)));
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: ce + const Offset(14, 6), width: 9, height: 22), const Radius.circular(3)), _fill('Sentriol', const Color(0xFF14B8A6)));
      _reg(Path()..addOval(Rect.fromCircle(center: ce + const Offset(6, 3), radius: 18)), 'Sentriol');
      _label(c, 'Sentriol', ce, Offset(ce.dx + 20, r.top - 26));
      _label(c, 'Membran sel', Offset(r.left + w * 0.1, r.top + 10), Offset(r.left - 60, r.top - 10));
    }
    // ribosom bebas
    final math.Random rnd = math.Random(3);
    for (int i = 0; i < 40; i++) {
      final Offset q = Offset(r.left + 20 + rnd.nextDouble() * (w - 40), r.top + 16 + rnd.nextDouble() * (h - 32));
      c.drawCircle(q, 1.8, Paint()..color = selected == 'Ribosom' ? PD.amber : const Color(0xFF1E40AF));
    }
    final Offset ribo = Offset(r.left + w * 0.6, r.bottom - h * 0.15);
    c.drawCircle(ribo, 3, Paint()..color = const Color(0xFF1E40AF));
    _reg(Path()..addOval(Rect.fromCircle(center: ribo, radius: 12)), 'Ribosom');
    _label(c, 'Ribosom', ribo, Offset(ribo.dx + 50, r.bottom + 22));
  }

  void _bacteria(Canvas c, Size s) {
    final Offset o = Offset(s.width * 0.47, s.height * 0.52);
    final double w = math.min(s.width * 0.55, 520.0), h = w * 0.36;
    final Rect r = Rect.fromCenter(center: o, width: w, height: h);
    // flagela
    final Path fl = Path()..moveTo(r.right - 4, o.dy);
    for (int i = 1; i <= 30; i++) {
      final double x = r.right + i * 5.0;
      fl.lineTo(x, o.dy + math.sin(i * 0.6 - t * 8) * 10);
    }
    c.drawPath(
      fl,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = selected == 'Flagela' ? PD.amber : const Color(0xFFCBD5E1),
    );
    _reg(Path()..addRect(Rect.fromLTWH(r.right, o.dy - 16, 150, 32)), 'Flagela');
    // pili
    for (int i = 0; i < 18; i++) {
      final double a = i / 18 * 2 * math.pi;
      final Offset q = o + Offset(math.cos(a) * w * 0.52, math.sin(a) * h * 0.58);
      c.drawLine(
        q,
        q + Offset(math.cos(a), math.sin(a)) * 14,
        Paint()
          ..color = selected == 'Pili' ? PD.amber : const Color(0xFF94A3B8)
          ..strokeWidth = 1.2,
      );
    }
    final Offset piliAt = o + Offset(0, -h * 0.58 - 8);
    _reg(Path()..addOval(Rect.fromCircle(center: piliAt, radius: 12)), 'Pili');
    final Path cap = Path()..addRRect(RRect.fromRectAndRadius(r.inflate(14), Radius.circular(h / 2 + 14)));
    _reg(cap, 'Kapsul');
    c.drawPath(cap, _fill('Kapsul', const Color(0x3394A3B8)));
    final Path wall = Path()..addRRect(RRect.fromRectAndRadius(r.inflate(6), Radius.circular(h / 2 + 6)));
    _reg(wall, 'Dinding sel');
    c.drawPath(wall, _fill('Dinding sel', const Color(0xFF65A30D)));
    final Path cell = Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(h / 2)));
    _reg(cell, 'Sitoplasma');
    c.drawPath(cell, _fill('Sitoplasma', const Color(0xFF134E4A)));
    _shade(c, cell);
    c.drawPath(
      cell,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = selected == 'Membran sel' ? PD.amber : const Color(0xFFF9A8D4),
    );
    // nukleoid
    final Path nuc = Path()..moveTo(o.dx - w * 0.2, o.dy);
    for (int i = 0; i <= 60; i++) {
      final double a = i / 60 * 2 * math.pi;
      nuc.lineTo(o.dx + math.cos(a) * w * 0.18 + math.sin(a * 7) * 8, o.dy + math.sin(a) * h * 0.25 + math.cos(a * 5) * 6);
    }
    c.drawPath(
      nuc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = selected == 'Nukleoid' ? PD.amber : const Color(0xFFC4B5FD),
    );
    _reg(Path()..addOval(Rect.fromCenter(center: o, width: w * 0.4, height: h * 0.55)), 'Nukleoid');
    // plasmid
    final Offset pl = o + Offset(w * 0.32, -h * 0.12);
    c.drawCircle(
      pl,
      12,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = selected == 'Plasmid' ? PD.amber : const Color(0xFFF472B6),
    );
    _reg(Path()..addOval(Rect.fromCircle(center: pl, radius: 16)), 'Plasmid');
    // ribosom
    final math.Random rnd = math.Random(8);
    for (int i = 0; i < 40; i++) {
      final Offset q = Offset(r.left + h * 0.4 + rnd.nextDouble() * (w - h * 0.8), r.top + 10 + rnd.nextDouble() * (h - 20));
      c.drawCircle(q, 2, Paint()..color = selected == 'Ribosom' ? PD.amber : const Color(0xFF93C5FD));
    }
    final Offset ribo = o + Offset(-w * 0.36, h * 0.15);
    _reg(Path()..addOval(Rect.fromCircle(center: ribo, radius: 14)), 'Ribosom');
    _label(c, 'Nukleoid', o + Offset(w * 0.1, h * 0.05), Offset(o.dx, r.bottom + 50));
    _label(c, 'Plasmid', pl, Offset(pl.dx + 40, r.top - 40));
    _label(c, 'Ribosom', ribo, Offset(r.left - 30, r.bottom + 40));
    _label(c, 'Flagela', Offset(r.right + 70, o.dy), Offset(r.right + 90, o.dy + 50));
    _label(c, 'Pili', piliAt, Offset(piliAt.dx - 60, r.top - 50));
    _label(c, 'Kapsul', Offset(r.left - 10, o.dy), Offset(r.left - 50, r.top - 30));
    _label(c, 'Dinding sel', Offset(r.left + w * 0.2, r.bottom + 4), Offset(r.left + w * 0.2 - 40, r.bottom + 60));
  }
}

// ============================================================================
// 5. OSMOSIS
// ============================================================================
class OsmosisExp extends PhysExperiment {
  @override
  String get id => 'osmosis';
  @override
  String get title => 'Osmosis & Plasmolisis';
  @override
  String get category => 'Sel & Molekuler';
  @override
  String get subtitle => 'Sel darah merah, sel bawang, kentang dalam larutan garam';
  @override
  IconData get icon => Icons.water_drop_rounded;
  @override
  String get clock => '${fmt(t, 1)} menit';

  double vol = 1; // volume relatif sel
  static const double mass = 10; // massa awal kentang (g)
  final PhysSeries sV = PhysSeries('volume/massa relatif (%)', PD.cyan);

  OsmosisExp() {
    addParam(PhysParam('cell', 'Bahan', value: 0, choices: const ['Sel darah merah', 'Sel epidermis bawang', 'Potongan kentang']));
    addParam(PhysParam('nacl', 'Konsentrasi NaCl', unit: '%', min: 0, max: 5, step: 0.1, value: 0.9, decimals: 1));
    reset();
  }

  int get cell => choice('cell');
  double get inside => cell == 0 ? 0.9 : (cell == 1 ? 0.75 : 0.85); // isotonik setara %NaCl
  double get diff => inside - v('nacl'); // >0 → air masuk

  double get eqVol {
    final double target = inside / math.max(0.05, v('nacl')); // Boyle–van 't Hoff
    if (cell == 0) return target.clamp(0.45, 1.75);
    if (cell == 1) return target.clamp(0.35, 1.06); // dinding sel membatasi
    return (1 + 0.12 * diff).clamp(0.6, 1.15);
  }

  String get tonicity {
    if (diff.abs() < 0.08) return 'Isotonis';
    return diff > 0 ? 'Hipotonis (air masuk ke sel)' : 'Hipertonis (air keluar dari sel)';
  }

  String get outcome {
    if (cell == 0) {
      if (vol >= 1.7) return 'Hemolisis: sel pecah!';
      if (vol > 1.15) return 'Sel menggembung';
      if (vol < 0.85) return 'Krenasi: sel mengkerut berduri';
      return 'Bentuk normal (cakram bikonkaf)';
    }
    if (cell == 1) {
      if (vol < 0.6) return 'Plasmolisis sempurna (membran lepas dari dinding)';
      if (vol < 0.92) return 'Plasmolisis awal';
      if (vol > 1.0) return 'Turgid (sel tegang, tidak pecah karena dinding sel)';
      return 'Normal';
    }
    if (vol > 1.02) return 'Kentang bertambah massa & keras';
    if (vol < 0.98) return 'Kentang berkurang massa & lembek';
    return 'Massa hampir tetap';
  }

  @override
  List<PhysSeries> get series => [sV];
  @override
  String get graphX => 'waktu (menit)';
  @override
  String get graphY => 'volume/massa (%)';

  @override
  void reset() {
    resetClock();
    vol = 1;
  }

  @override
  void step(double dt) {
    t += dt * 2;
    final double k = cell == 2 ? 0.08 : 0.6;
    if (!(cell == 0 && vol >= 1.7)) vol += (eqVol - vol) * (1 - math.exp(-k * dt));
    sampleEvery(dt, 0.1, () => sV.add(t, vol * 100));
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Larutan', tonicity, '', PD.cyan),
    PhysReadout(cell == 2 ? 'Massa kentang' : 'Volume sel', cell == 2 ? fmt(mass * vol, 2) : fmt(vol * 100, 0), cell == 2 ? 'g' : '%', PD.green),
    PhysReadout('Hasil', outcome, '', PD.amber),
    PhysReadout('Isotonis untuk bahan ini', '±${fmt(inside, 2)} % NaCl'),
  ];

  @override
  List<String> formulas() => [
    'Osmosis: perpindahan air melalui membran selektif permeabel dari larutan hipotonis (encer) ke hipertonis (pekat).',
    'Tekanan osmotik π = M·R·T·i  (NaCl: i ≈ 2)',
    'Sel hewan di hipotonis → lisis (hemolisis); di hipertonis → krenasi.',
    'Sel tumbuhan di hipotonis → turgid; di hipertonis → plasmolisis.',
    'Infus/cairan fisiologis = NaCl 0,9 % (isotonis dengan darah).',
  ];

  @override
  String get theory =>
      'Geser konsentrasi NaCl dan amati air bergerak menembus membran (panah biru). '
      'Sel darah merah tidak berdinding sehingga bisa pecah, sedangkan sel tumbuhan dilindungi dinding sel. Potongan kentang menunjukkan perubahan massa yang dapat ditimbang.';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    final double cx = s.width * 0.46;
    final double conc = v('nacl');
    // gelas kimia larutan
    final double bw = math.min(s.width * 0.5, 420.0), bh = math.min(by - 60, 330.0);
    final Rect beaker = Rect.fromLTWH(cx - bw / 2, by - bh - 4, bw, bh);
    final Rect liq = Rect.fromLTRB(beaker.left + 3, beaker.top + bh * 0.08, beaker.right - 3, beaker.bottom - 3);
    final Color lq = Color.alphaBlend(const Color(0x66E2E8F0).withOpacity((conc / 5).clamp(0.0, 1.0) * 0.6), const Color(0x553B82F6));
    c.drawRect(liq, Paint()..shader = ui.Gradient.linear(liq.topCenter, liq.bottomCenter, [lq.withOpacity(lq.opacity * 0.7), lq]));
    c.drawLine(liq.topLeft, liq.topRight, Paint()
      ..color = Colors.white.withOpacity(0.45)
      ..strokeWidth = 1.2);
    // partikel garam
    final math.Random rnd = math.Random(2);
    final int nSalt = (conc * 30).round();
    for (int i = 0; i < nSalt; i++) {
      final Offset q = Offset(liq.left + rnd.nextDouble() * liq.width, liq.top + rnd.nextDouble() * liq.height);
      c.drawCircle(q + Offset(math.sin(t * 3 + i) * 2, math.cos(t * 2 + i) * 2), 2.2, Paint()..color = const Color(0xFFF8FAFC));
    }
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
        ..color = Colors.white.withOpacity(0.55),
    );
    c.drawRect(Rect.fromLTWH(beaker.left + 6, beaker.top + 12, 4, bh * 0.72), Paint()..color = Colors.white.withOpacity(0.1));
    final Offset o = liq.center;
    final double base = math.min(liq.width, liq.height) * 0.24;
    if (cell == 0) {
      _rbc(c, o, base, vol);
    } else if (cell == 1) {
      _onion(c, o, base * 1.5, vol);
    } else {
      final double sz = base * 1.3 * math.pow(vol, 1 / 3).toDouble();
      PD.block(c, Rect.fromCenter(center: o, width: sz * 1.6, height: sz), Color.alphaBlend(const Color(0xFFFEF9C3).withOpacity(((1 - vol) * 2).clamp(0.0, 1.0)), const Color(0xFFEAD08A)), radius: 6);
      // timbangan digital
      final double scw = 96;
      final Rect sc = Rect.fromLTWH(math.min(beaker.right + 14, s.width - scw - 8), by - 40, scw, 34);
      PD.block(c, sc, const Color(0xFF334155), radius: 8);
      final Rect lcd = sc.deflate(5);
      c.drawRRect(RRect.fromRectAndRadius(lcd, const Radius.circular(4)), Paint()..color = const Color(0xFF0F2A1C));
      PD.text(c, '${fmt(mass * vol, 2)} g', lcd.center, size: 12, color: const Color(0xFF86EFAC), center: true);
      PD.text(c, 'awal 10,00 g', Offset(sc.center.dx, sc.top - 10), size: 9, color: PD.dim, center: true);
    }
    // panah air
    final double d = diff;
    if (d.abs() > 0.08 && !(cell == 0 && vol >= 1.7)) {
      final double rate = (eqVol - vol).abs();
      if (rate > 0.01) {
        for (int i = 0; i < 6; i++) {
          final double a = i / 6 * 2 * math.pi + 0.3;
          final double ph = (t * 0.6 + i * 0.17) % 1.0;
          final Offset outP = o + Offset(math.cos(a), math.sin(a)) * base * 2.1;
          final Offset inP = o + Offset(math.cos(a), math.sin(a)) * base * 1.25;
          final Offset from = d > 0 ? outP : inP, to = d > 0 ? inP : outP;
          final Offset pos = Offset.lerp(from, to, ph)!;
          c.drawCircle(pos, 3, Paint()..color = const Color(0xFF60A5FA).withOpacity(1 - ph * 0.6));
        }
        PD.pill(c, d > 0 ? 'H₂O masuk ke sel →' : '← H₂O keluar dari sel', Offset(o.dx, beaker.top - 20), color: const Color(0xFF93C5FD));
      }
    }
    PD.pill(c, '${fmt(conc, 1)} % NaCl · $tonicity', Offset(o.dx, liq.bottom - 18), color: PD.cyan);
    PD.pillLeft(c, outcome, const Offset(12, 12), color: PD.amber, maxWidth: s.width * 0.6);
  }

  void _rbc(Canvas c, Offset o, double base, double v0) {
    if (v0 >= 1.7) {
      // pecah: membran sobek + hemoglobin menyebar
      for (int i = 0; i < 8; i++) {
        final double a = i / 8 * 2 * math.pi;
        c.drawArc(
          Rect.fromCircle(center: o + Offset(math.cos(a), math.sin(a)) * base * 0.5, radius: base * 0.7),
          a,
          0.6,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0xAAFCA5A5),
        );
      }
      c.drawCircle(o, base * 2.4, Paint()..shader = ui.Gradient.radial(o, base * 2.4, const [Color(0x66DC2626), Color(0x00DC2626)]));
      return;
    }
    final double r = base * math.sqrt(v0);
    if (v0 < 0.85) {
      // krenasi: tepi berduri
      final Path p = Path();
      const int n = 22;
      for (int i = 0; i <= n * 2; i++) {
        final double a = i / (n * 2) * 2 * math.pi;
        final double rr = r * (i.isEven ? 1.0 : 0.82);
        final Offset q = o + Offset(math.cos(a), math.sin(a)) * rr;
        if (i == 0) {
          p.moveTo(q.dx, q.dy);
        } else {
          p.lineTo(q.dx, q.dy);
        }
      }
      c.drawPath(p, Paint()..shader = ui.Gradient.radial(o - Offset(r * 0.3, r * 0.3), r * 1.4, const [Color(0xFFE0605C), Color(0xFF9A2424)]));
    } else {
      // bikonkaf: tepi tebal terang, tengah cekung gelap (memudar saat menggembung)
      final double dimple = (1.25 - v0).clamp(0.0, 0.4) / 0.4;
      c.drawCircle(o + Offset(r * 0.08, r * 0.12), r, Paint()..color = Colors.black.withOpacity(0.3));
      c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o, r, [Color.alphaBlend(const Color(0xFF8E1F22).withOpacity(dimple), const Color(0xFFD94A47)), const Color(0xFFD94A47), const Color(0xFFEF7B74), const Color(0xFFB02E2E)], const [0, 0.45, 0.78, 1]));
      c.drawArc(Rect.fromCircle(center: o, radius: r * 0.8), math.pi * 1.1, math.pi * 0.5, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.08
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withOpacity(0.25));
    }
  }

  void _onion(Canvas c, Offset o, double base, double v0) {
    final Rect wall = Rect.fromCenter(center: o, width: base * 2.2, height: base * 1.3);
    c.drawRect(wall, Paint()..shader = ui.Gradient.linear(wall.topLeft, wall.bottomRight, const [Color(0x3316A34A), Color(0x1116A34A)]));
    c.drawRect(
      wall,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = const Color(0xFF65A30D),
    );
    final double f = math.sqrt(v0.clamp(0.3, 1.0));
    final Rect proto = Rect.fromCenter(center: o, width: (wall.width - 10) * f, height: (wall.height - 10) * f);
    c.drawRRect(RRect.fromRectAndRadius(proto, Radius.circular(v0 < 0.92 ? proto.shortestSide * 0.4 : 4)), Paint()..shader = ui.Gradient.radial(proto.center - Offset(proto.width * 0.2, proto.height * 0.2), proto.longestSide * 0.7, const [Color(0xDDE58BEA), Color(0xCCA21CAF)]));
    c.drawCircle(proto.centerLeft + Offset(proto.width * 0.2, 0), 8, Paint()..color = const Color(0xFF581C87));
    if (v0 < 0.92) PD.text(c, 'ruang antara dinding & membran (berisi larutan luar)', Offset(o.dx, wall.bottom + 10), size: 10, color: PD.dim, center: true);
  }
}

// ============================================================================
// 6. ENZIM KATALASE
// ============================================================================
class EnzimExp extends PhysExperiment {
  @override
  String get id => 'enzim';
  @override
  String get title => 'Kerja Enzim Katalase';
  @override
  String get category => 'Sel & Molekuler';
  @override
  String get subtitle => 'Hati ayam + H₂O₂: suhu, pH, konsentrasi substrat';
  @override
  IconData get icon => Icons.science_rounded;

  double o2 = 0, denat = 0;
  final List<List<double>> bubbles = <List<double>>[];
  final math.Random _rnd = math.Random(9);
  double _acc = 0;
  final PhysSeries sO2 = PhysSeries('O₂ (mL)', PD.cyan);

  EnzimExp() {
    addParam(PhysParam('T', 'Suhu', unit: '°C', min: 0, max: 80, step: 1, value: 37, decimals: 0));
    addParam(PhysParam('pH', 'pH', min: 1, max: 13, step: 0.5, value: 7, decimals: 1));
    addParam(PhysParam('S', 'Konsentrasi H₂O₂', unit: '%', min: 0, max: 10, step: 0.5, value: 3, decimals: 1));
    addParam(PhysParam('src', 'Sumber enzim', value: 0, choices: const ['Hati ayam (segar)', 'Kentang', 'Hati ayam direbus']));
    reset();
  }

  double get tempF {
    final double tt = v('T');
    final double act = math.pow(2.0, (tt - 37) / 10).toDouble();
    return act * (1 - denat);
  }

  double get pHF => math.exp(-math.pow((v('pH') - 7) / 2.2, 2).toDouble());
  double get srcF => [1.0, 0.35, 0.0][choice('src')];
  double get rate {
    final double s0 = v('S');
    return 10 * tempF.clamp(0.0, 2.0) * pHF * srcF * (s0 / (s0 + 1.5));
  }

  @override
  List<PhysSeries> get series => [sO2];
  @override
  String get graphX => 'waktu (s)';
  @override
  String get graphY => 'O₂ (mL)';

  @override
  void reset() {
    resetClock();
    o2 = 0;
    bubbles.clear();
    denat = 0;
  }

  @override
  void onParamChanged(PhysParam x) {
    if (x.key == 'T') {
      // denaturasi permanen sudah terjadi bila pernah panas; ulangi untuk enzim baru
      reset();
    } else {
      super.onParamChanged(x);
    }
  }

  @override
  void step(double dt) {
    t += dt;
    final double tt = v('T');
    if (tt > 45) denat = math.min(1.0, denat + dt * (tt - 45) / 25);
    final double substrateLeft = math.max(0.0, 1 - o2 / (v('S') * 6 + 0.001));
    final double r = rate * substrateLeft;
    o2 += r * dt * 0.5;
    _acc += r * dt * 3;
    while (_acc >= 1) {
      _acc -= 1;
      bubbles.add(<double>[_rnd.nextDouble(), 0.0, 2 + _rnd.nextDouble() * 4]);
    }
    for (final List<double> b in bubbles) {
      b[1] += dt * 0.5;
    }
    bubbles.removeWhere((b) => b[1] >= 1);
    sampleEvery(dt, 0.1, () => sO2.add(t, o2));
  }

  String get state {
    if (srcF == 0) return 'Tidak ada reaksi: enzim sudah rusak karena direbus';
    if (denat > 0.6) return 'Enzim terdenaturasi (suhu terlalu tinggi)';
    if (v('T') < 10) return 'Enzim inaktif sementara (suhu rendah)';
    if (pHF < 0.3) return 'pH jauh dari optimum → aktivitas rendah';
    if (v('S') == 0) return 'Tidak ada substrat';
    if (rate > 6) return 'Reaksi cepat, banyak gelembung';
    return 'Reaksi berlangsung';
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Laju reaksi', fmt(rate * math.max(0.0, 1 - o2 / (v('S') * 6 + 0.001)), 2), 'mL/s', PD.green),
    PhysReadout('O₂ terkumpul', fmt(o2, 2), 'mL', PD.cyan),
    PhysReadout('Enzim rusak', fmt(denat * 100, 0), '%', denat > 0.5 ? PD.red : PD.dim),
    PhysReadout('Keadaan', state, '', PD.amber),
    PhysReadout('Uji bara api', o2 > 3 ? 'Bara lidi menyala → O₂' : '—'),
  ];

  @override
  List<String> formulas() => [
    '2H₂O₂ —(katalase)→ 2H₂O + O₂',
    'Enzim = biokatalisator protein; bekerja spesifik (model gembok–kunci / induced fit).',
    'Suhu optimum ±37 °C; suhu tinggi → denaturasi (tidak kembali), suhu rendah → inaktif (bisa kembali).',
    'pH optimum katalase ±7; pepsin ±2; tripsin ±8.',
    'Laju naik dengan konsentrasi substrat hingga jenuh (Vmaks) — kinetika Michaelis–Menten.',
  ];

  @override
  String get theory =>
      'Katalase pada hati dan kentang menguraikan hidrogen peroksida (racun hasil metabolisme) menjadi air dan oksigen. '
      'Banyaknya gelembung menunjukkan kecepatan reaksi. Ubah suhu, pH, dan konsentrasi H₂O₂ untuk menemukan kondisi optimum, lalu bandingkan hati segar dengan hati yang direbus.';

  @override
  void paint(Canvas c, Size s) {
    final double by = PD.lab(c, s);
    final double cx = s.width * 0.42;
    // tabung reaksi besar
    final double tw = 90, th = math.min(by - 60, 300.0);
    final Rect tube = Rect.fromLTWH(cx - tw / 2, by - th - 30, tw, th);
    final Rect liq = Rect.fromLTRB(tube.left + 4, tube.bottom - th * 0.45, tube.right - 4, tube.bottom - 4);
    final Color lqc = Color.alphaBlend(const Color(0x66FCA5A5).withOpacity(((7 - v('pH')).abs() / 6).clamp(0.0, 1.0)), const Color(0x5593C5FD));
    c.drawRRect(RRect.fromRectAndCorners(liq, bottomLeft: const Radius.circular(40), bottomRight: const Radius.circular(40)), Paint()..shader = ui.Gradient.linear(liq.topCenter, liq.bottomCenter, [lqc.withOpacity(lqc.opacity * 0.7), lqc]));
    // busa (kumpulan gelembung kecil)
    final double foam = (o2 / 8).clamp(0.0, 1.0) * th * 0.4;
    if (foam > 1) {
      final math.Random fr = math.Random(5);
      for (int i = 0; i < (foam * 1.6).round().clamp(0, 160); i++) {
        final Offset q = Offset(liq.left + 4 + fr.nextDouble() * (liq.width - 8), liq.top - fr.nextDouble() * foam);
        final double rr = 2.5 + fr.nextDouble() * 4;
        c.drawCircle(q, rr, Paint()..color = Colors.white.withOpacity(0.55));
        c.drawCircle(q, rr, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.white);
      }
    }
    // potongan hati/kentang
    final Color piece = [const Color(0xFF8E2A2E), const Color(0xFFEAD08A), const Color(0xFF8A847E)][choice('src')];
    PD.block(c, Rect.fromCenter(center: Offset(cx, liq.bottom - 22), width: 46, height: 26), piece, radius: 9);
    for (final List<double> b in bubbles) {
      final Offset q = Offset(liq.left + 8 + b[0] * (liq.width - 16), ui.lerpDouble(liq.bottom - 30, liq.top - foam, b[1])!);
      c.drawCircle(
        q,
        b[2],
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = Colors.white,
      );
    }
    c.drawRRect(
      RRect.fromRectAndCorners(tube, bottomLeft: const Radius.circular(44), bottomRight: const Radius.circular(44)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withOpacity(0.6),
    );
    c.drawRect(Rect.fromLTWH(tube.left + 8, tube.top + 10, 4, th * 0.68), Paint()..color = Colors.white.withOpacity(0.12));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: tube.topCenter, width: tw + 10, height: 6), const Radius.circular(3)), Paint()..color = Colors.white.withOpacity(0.3));
    // bara lidi
    if (o2 > 3) {
      final Offset tip = Offset(cx + 10, tube.top - 6);
      c.drawLine(
        tip,
        tip + const Offset(60, -70),
        Paint()
          ..color = const Color(0xFFA16207)
          ..strokeWidth = 4,
      );
      c.drawCircle(tip, 7 + math.sin(t * 20) * 1.5, Paint()..color = const Color(0xFFFB923C));
      c.drawCircle(tip, 14, Paint()..shader = ui.Gradient.radial(tip, 14, const [Color(0xAAFDE047), Color(0x00FDE047)]));
    }
    // termometer + pH
    final double dr = 26 * PD.k(s) + 10;
    PD.dial(c, Offset(s.width * 0.72, by - 96 - dr), dr, v('T'), 0, 80, label: 'suhu', unit: '°C', color: v('T') > 45 ? PD.red : PD.cyan);
    // skala pH
    final double px = s.width * 0.62, py = by - 70, pw = s.width * 0.26;
    for (int i = 0; i < 14; i++) {
      final Color col = HSVColor.fromAHSV(1, (i / 13) * 270, 0.8, 0.9).toColor();
      c.drawRect(Rect.fromLTWH(px + pw * i / 14, py, pw / 14, 14), Paint()..color = col);
    }
    final double mx = px + pw * (v('pH') - 0.5) / 14;
    c.drawPath(
      Path()
        ..moveTo(mx, py - 2)
        ..lineTo(mx - 6, py - 12)
        ..lineTo(mx + 6, py - 12)
        ..close(),
      Paint()..color = Colors.white,
    );
    PD.text(c, 'pH ${fmt(v('pH'), 1)}', Offset(px, py + 18), size: 11, color: PD.ink);
    // diagram enzim–substrat
    final Offset e0 = Offset(s.width * 0.72, math.max(PD.safeTop + 46, s.height * 0.22));
    final double wob = denat * 12;
    final Path enz = Path()
      ..moveTo(e0.dx - 40, e0.dy + 20)
      ..lineTo(e0.dx - 40, e0.dy - 20 + wob * math.sin(t * 5))
      ..lineTo(e0.dx - 10, e0.dy - 20)
      ..lineTo(e0.dx - 10 + wob, e0.dy - 4)
      ..lineTo(e0.dx + 10 - wob, e0.dy - 4)
      ..lineTo(e0.dx + 10, e0.dy - 20)
      ..lineTo(e0.dx + 40, e0.dy - 20 - wob)
      ..lineTo(e0.dx + 40, e0.dy + 20)
      ..close();
    final Color ec = denat > 0.6 || srcF == 0 ? const Color(0xFF7B8290) : const Color(0xFF8E74E0);
    c.drawPath(enz, Paint()..shader = ui.Gradient.linear(e0 - const Offset(0, 22), e0 + const Offset(0, 22), [Color.alphaBlend(Colors.white.withOpacity(0.3), ec), ec, Color.alphaBlend(Colors.black.withOpacity(0.25), ec)], const [0, 0.5, 1]));
    final double fit = (rate / 10).clamp(0.0, 1.0);
    final double sy = e0.dy - 40 + 26 * ((t * (0.5 + fit)) % 1.0) * fit;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(e0.dx, sy), width: 18, height: 16), const Radius.circular(3)), Paint()..color = const Color(0xFFF2B84B));
    PD.text(c, 'enzim + substrat (sisi aktif)', e0 + const Offset(0, 30), size: 10, color: PD.dim, center: true);
    PD.pill(c, state, Offset(s.width / 2, s.height - 18), color: PD.amber, border: Colors.white24);
  }
}

// ============================================================================
// 7. PEMBELAHAN SEL
// ============================================================================
class PembelahanSelExp extends PhysExperiment {
  @override
  String get id => 'pembelahan';
  @override
  String get title => 'Pembelahan Sel (Mitosis & Meiosis)';
  @override
  String get category => 'Sel & Molekuler';
  @override
  String get subtitle => 'Profase → telofase, 2n = 4, pindah silang';
  @override
  IconData get icon => Icons.blur_circular_rounded;
  @override
  String get clock => 'Fase ${phase + 1}/${phases.length}';

  static const List<String> mitPh = ['Interfase', 'Profase', 'Metafase', 'Anafase', 'Telofase & sitokinesis'];
  static const List<String> meiPh = ['Interfase', 'Profase I (sinapsis, pindah silang)', 'Metafase I', 'Anafase I', 'Telofase I', 'Profase II', 'Metafase II', 'Anafase II', 'Telofase II'];
  static const List<Color> chrCol = [Color(0xFFEF4444), Color(0xFF3B82F6)];

  PembelahanSelExp() {
    addParam(PhysParam('mode', 'Jenis', value: 0, choices: const ['Mitosis (sel tubuh)', 'Meiosis (sel kelamin)']));
    addParam(PhysParam('dur', 'Durasi tiap fase', unit: 's', min: 1, max: 6, step: 0.5, value: 3, decimals: 1, resets: false));
    reset();
  }

  bool get meiosis => choice('mode') == 1;
  List<String> get phases => meiosis ? meiPh : mitPh;
  double get phaseF => t / v('dur');
  int get phase => phaseF.floor().clamp(0, phases.length - 1);
  double get local => finished ? 1 : (phaseF - phase).clamp(0.0, 1.0);

  @override
  List<PhysSeries> get series => const <PhysSeries>[];
  @override
  String get graphY => '';

  @override
  List<PhysAction> actions() => [
    PhysAction('Fase sebelumnya', Icons.skip_previous_rounded, () {
      t = math.max(0.0, (phase - 1) * v('dur'));
      finished = false;
    }),
    PhysAction('Fase berikutnya', Icons.skip_next_rounded, () {
      t = math.min(phases.length * v('dur') - 0.001, (phase + 1) * v('dur'));
    }),
  ];

  @override
  void reset() => resetClock();

  @override
  void step(double dt) {
    if (finished) return;
    t += dt;
    if (t >= phases.length * v('dur')) {
      t = phases.length * v('dur') - 0.0001;
      finished = true;
    }
  }

  static const Map<String, String> desc = {
    'Interfase': 'Sel tumbuh & DNA bereplikasi (fase G1, S, G2). Kromosom masih berupa benang kromatin.',
    'Profase': 'Kromatin memadat menjadi kromosom (2 kromatid), membran inti & nukleolus hilang, benang spindel terbentuk.',
    'Metafase': 'Kromosom berjajar di bidang ekuator; sentromer terikat benang spindel. Saat terbaik menghitung kromosom.',
    'Anafase': 'Sentromer membelah, kromatid saudara ditarik ke kutub berlawanan.',
    'Telofase & sitokinesis': 'Membran inti terbentuk kembali, sitoplasma membelah → 2 sel anak identik (2n).',
    'Profase I (sinapsis, pindah silang)': 'Kromosom homolog berpasangan (bivalen/tetrad) dan bertukar segmen (pindah silang) → variasi genetik.',
    'Metafase I': 'Pasangan homolog berjajar di ekuator (pemilihan bebas arah).',
    'Anafase I': 'Kromosom homolog berpisah ke kutub (kromatid belum berpisah) → reduksi jumlah kromosom.',
    'Telofase I': 'Terbentuk 2 sel haploid (n), tiap kromosom masih 2 kromatid.',
    'Profase II': 'Tanpa replikasi DNA, spindel terbentuk lagi di kedua sel.',
    'Metafase II': 'Kromosom berjajar di ekuator masing-masing sel.',
    'Anafase II': 'Kromatid saudara berpisah ke kutub.',
    'Telofase II': 'Terbentuk 4 sel anak haploid (n) yang berbeda secara genetik (gamet).',
  };

  @override
  List<PhysReadout> readouts() {
    final String ph = phases[phase];
    final int cells = meiosis ? (phase >= 8 && local > 0.6 ? 4 : (phase >= 4 && (phase > 4 || local > 0.6) ? 2 : 1)) : (phase == 4 && local > 0.6 ? 2 : 1);
    final String ploidy = meiosis && (phase > 4 || (phase == 4 && local > 0.6)) ? 'n = 2 (haploid)' : '2n = 4 (diploid)';
    return [
      PhysReadout('Fase', '${phase + 1}/${phases.length}: $ph', '', PD.amber),
      PhysReadout('Peristiwa', desc[ph] ?? ''),
      PhysReadout('Jumlah sel', '$cells', '', PD.green),
      PhysReadout('Kromosom per sel', ploidy, '', PD.cyan),
    ];
  }

  @override
  List<String> formulas() => [
    'Mitosis: 1 sel 2n → 2 sel 2n identik (pertumbuhan, regenerasi, perkembangbiakan aseksual).',
    'Meiosis: 1 sel 2n → 4 sel n berbeda (pembentukan gamet; terjadi pindah silang).',
    'Urutan fase: P-M-A-T (Profase, Metafase, Anafase, Telofase).',
    'Manusia: 2n = 46 → gamet n = 23.',
  ];

  @override
  String get theory =>
      'Model sel ini memiliki 2n = 4 (dua pasang kromosom homolog: merah dari ayah, biru dari ibu). '
      'Putar animasi atau loncat per fase dengan tombol fase. Pada meiosis perhatikan pindah silang di profase I sehingga kromosom menjadi berwarna campuran.';

  // gambar satu kromosom (dua kromatid jika dup)
  void _chr(Canvas c, Offset at, double len, double ang, Color a, Color b, {bool dup = true, double split = 0, double cross = 0}) {
    final Offset u = Offset(math.cos(ang), math.sin(ang)) * (len / 2);
    final Offset n = Offset(-math.sin(ang), math.cos(ang));
    void chromatid(Offset off, Color col, bool crossed) {
      final Paint p = Paint()
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..color = col;
      c.drawLine(at + off - u, at + off + u * 0.4, p);
      c.drawLine(at + off + u * 0.4, at + off + u, p..color = crossed ? b : col);
    }

    if (dup) {
      final double gap = 4 + split;
      chromatid(n * gap, a, false);
      chromatid(-n * gap, a, cross > 0.5);
      c.drawCircle(at, 4.5, Paint()..color = Colors.white);
    } else {
      chromatid(Offset.zero, a, false);
    }
  }

  @override
  void paint(Canvas c, Size s) {
    final Rect bg = Offset.zero & s;
    c.drawRect(bg, Paint()..shader = ui.Gradient.radial(s.center(Offset.zero), s.longestSide * 0.6, const [Color(0xFF14202A), Color(0xFF0A1018)]));
    final double l = local;
    if (meiosis) {
      _meiosis(c, s, l);
    } else {
      _mitosis(c, s, l);
    }
    // garis waktu fase
    final double y = s.height - 30;
    final double w = s.width - 40;
    for (int i = 0; i < phases.length; i++) {
      final Rect r = Rect.fromLTWH(20 + w * i / phases.length + 2, y, w / phases.length - 4, 8);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), Paint()..color = i < phase ? PD.green : (i == phase ? PD.amber : Colors.white12));
    }
    PD.pillLeft(c, phases[phase], const Offset(12, 12), color: PD.amber, maxWidth: s.width * 0.6);
  }

  void _cellOutline(Canvas c, Offset o, double rx, double ry, double pinch, {bool nucleus = false, double nucA = 1}) {
    final Path p = Path();
    for (int i = 0; i <= 80; i++) {
      final double a = i / 80 * 2 * math.pi;
      final double squeeze = 1 - pinch * math.pow(math.cos(a).abs() < 0.3 ? 1 - math.cos(a).abs() / 0.3 : 0, 1).toDouble() * 0.9;
      final Offset q = o + Offset(math.cos(a) * rx, math.sin(a) * ry * (math.cos(a).abs() < 0.3 ? squeeze : 1));
      if (i == 0) {
        p.moveTo(q.dx, q.dy);
      } else {
        p.lineTo(q.dx, q.dy);
      }
    }
    p.close();
    c.drawPath(p, Paint()..shader = ui.Gradient.radial(o - Offset(rx * 0.3, ry * 0.3), math.max(rx, ry) * 1.3, const [Color(0x3359E3CF), Color(0x1814B8A6)]));
    c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = const Color(0xFF5EDBC8),
    );
    if (nucleus) {
      c.drawCircle(
        o,
        math.min(rx, ry) * 0.55,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFA78BFA).withOpacity(nucA),
      );
    }
  }

  void _spindle(Canvas c, Offset left, Offset right, double spread, double a) {
    if (a <= 0) return;
    final Paint p = Paint()
      ..strokeWidth = 1
      ..color = Colors.white.withOpacity(0.25 * a);
    for (int i = -3; i <= 3; i++) {
      final Offset mid = Offset((left.dx + right.dx) / 2, (left.dy + right.dy) / 2 + i * spread);
      c.drawLine(left, mid, p);
      c.drawLine(right, mid, p);
    }
    for (final Offset q in [left, right]) {
      c.drawCircle(q, 5, Paint()..color = const Color(0xFF14B8A6).withOpacity(a));
    }
  }

  void _mitosis(Canvas c, Size s, double l) {
    final Offset o = Offset(s.width / 2, s.height * 0.48);
    final double big = math.min(s.width * 0.3, s.height * 0.34);
    final int ph = phase;
    final double len = big * 0.42;
    // posisi kromosom (2 pasang homolog → 4 kromosom)
    const List<double> ys = [-1.5, -0.5, 0.5, 1.5];
    switch (ph) {
      case 0:
        _cellOutline(c, o, big, big * 0.8, 0, nucleus: true);
        final math.Random rnd = math.Random(1);
        for (int k = 0; k < 4; k++) {
          final Path p = Path()..moveTo(o.dx + (rnd.nextDouble() - 0.5) * big * 0.6, o.dy + (rnd.nextDouble() - 0.5) * big * 0.6);
          for (int i = 0; i < 6; i++) {
            p.relativeLineTo((rnd.nextDouble() - 0.5) * 22, (rnd.nextDouble() - 0.5) * 22);
          }
          c.drawPath(
            p,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = chrCol[k % 2].withOpacity(0.6),
          );
        }
        break;
      case 1:
        _cellOutline(c, o, big, big * 0.8, 0, nucleus: true, nucA: 1 - l);
        _spindle(c, o - Offset(big * 0.85 * l, 0), o + Offset(big * 0.85 * l, 0), 14, l);
        for (int k = 0; k < 4; k++) {
          final Offset at = o + Offset(math.cos(k * 1.7) * big * 0.3, math.sin(k * 2.3) * big * 0.3);
          _chr(c, at, len * (0.5 + 0.5 * l), k * 0.8, chrCol[k % 2], chrCol[k % 2]);
        }
        break;
      case 2:
        _cellOutline(c, o, big, big * 0.8, 0);
        _spindle(c, o - Offset(big * 0.85, 0), o + Offset(big * 0.85, 0), 14, 1);
        for (int k = 0; k < 4; k++) {
          final Offset from = o + Offset(math.cos(k * 1.7) * big * 0.3, math.sin(k * 2.3) * big * 0.3);
          final Offset to = o + Offset(0, ys[k] * len * 0.6);
          _chr(c, Offset.lerp(from, to, l)!, len, ui.lerpDouble(k * 0.8, math.pi / 2, l)!, chrCol[k % 2], chrCol[k % 2]);
        }
        c.drawLine(
          o - Offset(0, big * 0.75),
          o + Offset(0, big * 0.75),
          Paint()
            ..color = Colors.white24
            ..strokeWidth = 1,
        );
        break;
      case 3:
        _cellOutline(c, o, big * (1 + 0.15 * l), big * 0.8, 0);
        _spindle(c, o - Offset(big * 0.95, 0), o + Offset(big * 0.95, 0), 14, 1);
        for (int k = 0; k < 4; k++) {
          for (final double dir in [-1.0, 1.0]) {
            final Offset at = o + Offset(dir * big * 0.7 * l, ys[k] * len * 0.6);
            final Path v0 = Path()
              ..moveTo(at.dx - dir * len * 0.35 * (0.3 + l), at.dy - len * 0.4)
              ..lineTo(at.dx, at.dy)
              ..lineTo(at.dx - dir * len * 0.35 * (0.3 + l), at.dy + len * 0.4);
            c.drawPath(
              v0,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 7
                ..strokeCap = StrokeCap.round
                ..strokeJoin = StrokeJoin.round
                ..color = chrCol[k % 2],
            );
          }
        }
        break;
      default:
        final double pinch = l;
        final double sep = big * 0.6 * (1 + 0.3 * l);
        if (pinch < 0.6) {
          _cellOutline(c, o, big * 1.15, big * 0.8, pinch);
        } else {
          _cellOutline(c, o - Offset(sep, 0), big * 0.6, big * 0.7, 0, nucleus: true, nucA: l);
          _cellOutline(c, o + Offset(sep, 0), big * 0.6, big * 0.7, 0, nucleus: true, nucA: l);
        }
        for (final double dir in [-1.0, 1.0]) {
          for (int k = 0; k < 4; k++) {
            _chr(c, o + Offset(dir * sep, ys[k] * len * 0.35), len * (1 - 0.4 * l), math.pi / 2 + k * 0.4 * l, chrCol[k % 2], chrCol[k % 2], dup: false);
          }
        }
    }
  }

  void _meiosis(Canvas c, Size s, double l) {
    final Offset o = Offset(s.width / 2, s.height * 0.48);
    final double big = math.min(s.width * 0.26, s.height * 0.32);
    final double len = big * 0.42;
    final int ph = phase;
    // 2 pasang homolog: pasangan A (panjang) & B (pendek); merah = ayah, biru = ibu
    Color crossCol(int k) => chrCol[(k + 1) % 2];
    final double cross = ph >= 1 ? (ph == 1 ? l : 1) : 0;
    if (ph == 0) {
      _cellOutline(c, o, big, big * 0.8, 0, nucleus: true);
      for (int k = 0; k < 4; k++) {
        c.drawArc(
          Rect.fromCircle(center: o + Offset((k - 1.5) * 12, 0), radius: 18),
          k.toDouble(),
          3,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = chrCol[k % 2].withOpacity(0.6),
        );
      }
      return;
    }
    if (ph <= 3) {
      _cellOutline(c, o, big * (ph == 3 ? 1 + 0.15 * l : 1), big * 0.8, 0, nucleus: ph == 1, nucA: 1 - l);
      _spindle(c, o - Offset(big * 0.9, 0), o + Offset(big * 0.9, 0), 14, ph == 1 ? l : 1);
      for (int pair = 0; pair < 2; pair++) {
        final double plen = pair == 0 ? len : len * 0.65;
        final double y = (pair == 0 ? -0.6 : 0.6) * len;
        for (int h = 0; h < 2; h++) {
          double x;
          if (ph == 1) {
            x = ui.lerpDouble((h == 0 ? -1.0 : 1.0) * big * 0.35, (h == 0 ? -10.0 : 10.0), l)!;
          } else if (ph == 2) {
            x = h == 0 ? -12.0 : 12.0;
          } else {
            x = (h == 0 ? -1.0 : 1.0) * (12 + big * 0.6 * l);
          }
          // pemilihan bebas: pasangan kedua terbalik
          final int src = pair == 1 ? 1 - h : h;
          _chr(c, o + Offset(x, y), plen, math.pi / 2, chrCol[src], crossCol(src), cross: cross);
        }
      }
      if (ph == 1 && l > 0.5) PD.pill(c, 'Pindah silang (kiasma)', o + Offset(0, big * 0.85), color: PD.pink);
      return;
    }
    // setelah meiosis I: dua sel
    final double sep = big * 0.75;
    final List<Offset> centers = [o - Offset(sep, 0), o + Offset(sep, 0)];
    for (int ci = 0; ci < 2; ci++) {
      final Offset cc = centers[ci];
      final double r2 = big * 0.62;
      if (ph == 4) {
        _cellOutline(c, cc, r2, r2 * 0.95, 0, nucleus: true, nucA: l);
      } else if (ph < 8 || l < 0.6) {
        _cellOutline(c, cc, r2 * (ph == 7 ? 1 + 0.15 * l : 1), r2 * 0.95, ph == 8 ? l : 0);
        if (ph >= 5) _spindle(c, cc - Offset(0, r2 * 0.85), cc + Offset(0, r2 * 0.85), 10, ph == 5 ? l : 1);
      } else {
        _cellOutline(c, cc - Offset(0, r2 * 0.55), r2 * 0.55, r2 * 0.45, 0, nucleus: true);
        _cellOutline(c, cc + Offset(0, r2 * 0.55), r2 * 0.55, r2 * 0.45, 0, nucleus: true);
      }
      for (int pair = 0; pair < 2; pair++) {
        final int src = pair == 1 ? 1 - ci : ci;
        final double plen = pair == 0 ? len * 0.8 : len * 0.55;
        if (ph <= 6) {
          final double xOff = (pair == 0 ? -1 : 1) * 14.0;
          _chr(c, cc + Offset(xOff, 0), plen, 0, chrCol[src], crossCol(src), cross: 1);
        } else {
          final double d = ph == 7 ? r2 * 0.55 * l : r2 * 0.55;
          for (final double dir in [-1.0, 1.0]) {
            final Color col = dir < 0 ? chrCol[src] : (pair == 0 ? crossCol(src) : chrCol[src]);
            _chr(c, cc + Offset((pair == 0 ? -1 : 1) * 14.0, dir * d), plen * 0.9, 0, col, col, dup: false);
          }
        }
      }
    }
    if (ph == 8 && l > 0.6) PD.pill(c, '4 sel haploid (gamet) — semuanya berbeda', o + Offset(0, big * 0.95), color: PD.green);
  }
}

// ============================================================================
// 8. SINTESIS PROTEIN
// ============================================================================
class SintesisProteinExp extends PhysExperiment {
  @override
  String get id => 'sintesis_protein';
  @override
  String get title => 'Sintesis Protein';
  @override
  String get category => 'Sel & Molekuler';
  @override
  String get subtitle => 'DNA → mRNA → protein; mutasi titik';
  @override
  IconData get icon => Icons.linear_scale_rounded;

  static const String baseDna = 'TACAAACCGTTTGGAATT'; // template 3'→5'
  static const Map<String, String> codon = {
    'UUU': 'Phe',
    'UUC': 'Phe',
    'UUA': 'Leu',
    'UUG': 'Leu',
    'CUU': 'Leu',
    'CUC': 'Leu',
    'CUA': 'Leu',
    'CUG': 'Leu',
    'AUU': 'Ile',
    'AUC': 'Ile',
    'AUA': 'Ile',
    'AUG': 'Met',
    'GUU': 'Val',
    'GUC': 'Val',
    'GUA': 'Val',
    'GUG': 'Val',
    'UCU': 'Ser',
    'UCC': 'Ser',
    'UCA': 'Ser',
    'UCG': 'Ser',
    'CCU': 'Pro',
    'CCC': 'Pro',
    'CCA': 'Pro',
    'CCG': 'Pro',
    'ACU': 'Thr',
    'ACC': 'Thr',
    'ACA': 'Thr',
    'ACG': 'Thr',
    'GCU': 'Ala',
    'GCC': 'Ala',
    'GCA': 'Ala',
    'GCG': 'Ala',
    'UAU': 'Tyr',
    'UAC': 'Tyr',
    'UAA': 'STOP',
    'UAG': 'STOP',
    'CAU': 'His',
    'CAC': 'His',
    'CAA': 'Gln',
    'CAG': 'Gln',
    'AAU': 'Asn',
    'AAC': 'Asn',
    'AAA': 'Lys',
    'AAG': 'Lys',
    'GAU': 'Asp',
    'GAC': 'Asp',
    'GAA': 'Glu',
    'GAG': 'Glu',
    'UGU': 'Cys',
    'UGC': 'Cys',
    'UGA': 'STOP',
    'UGG': 'Trp',
    'CGU': 'Arg',
    'CGC': 'Arg',
    'CGA': 'Arg',
    'CGG': 'Arg',
    'AGU': 'Ser',
    'AGC': 'Ser',
    'AGA': 'Arg',
    'AGG': 'Arg',
    'GGU': 'Gly',
    'GGC': 'Gly',
    'GGA': 'Gly',
    'GGG': 'Gly',
  };
  static const Map<String, Color> baseCol = {
    'A': Color(0xFFEF4444),
    'T': Color(0xFFFACC15),
    'U': Color(0xFFF97316),
    'G': Color(0xFF22C55E),
    'C': Color(0xFF3B82F6),
  };

  SintesisProteinExp() {
    addParam(PhysParam('mut', 'Mutasi', value: 0, choices: const ['Tanpa mutasi', 'Substitusi (silent)', 'Substitusi (missense)', 'Substitusi (nonsense)', 'Delesi (frameshift)', 'Insersi (frameshift)']));
    addParam(PhysParam('speed', 'Kecepatan', unit: '×', min: 0.5, max: 3, step: 0.5, value: 1, decimals: 1, resets: false));
    reset();
  }

  String get dna {
    switch (choice('mut')) {
      case 1:
        return 'TACAAGCCGTTTGGAATT'; // templat AAA→AAG: mRNA UUU→UUC, tetap Phe (silent)
      case 2:
        return 'TACAAACCGTGTGGAATT'; // TTT→TGT: mRNA AAA→ACA (Lys→Thr)
      case 3:
        return 'TACAAACCGATTGGAATT'; // TTT→ATT: mRNA AAA→UAA STOP
      case 4:
        return 'TACAACCGTTTGGAATT'; // hapus satu A
      case 5:
        return 'TACAAACCCGTTTGGAATT'; // sisip C
      default:
        return baseDna;
    }
  }

  static String comp(String b) => const {'A': 'U', 'T': 'A', 'G': 'C', 'C': 'G'}[b] ?? '?';
  String get mrna => dna.split('').map(comp).join();

  List<String> translate(String m) {
    final List<String> out = <String>[];
    for (int i = 0; i + 3 <= m.length; i += 3) {
      final String aa = codon[m.substring(i, i + 3)] ?? '?';
      if (aa == 'STOP') {
        out.add('STOP');
        break;
      }
      out.add(aa);
    }
    return out;
  }

  List<String> get protein => translate(mrna);
  List<String> get normalProtein => translate(baseDna.split('').map(comp).join());

  // fase: 0..1 transkripsi, 1..2 transpor, 2..3 translasi
  double get stage => (t * v('speed') / 6).clamp(0.0, 3.0);

  @override
  List<PhysSeries> get series => const <PhysSeries>[];
  @override
  String get graphY => '';

  @override
  void reset() => resetClock();

  @override
  void step(double dt) {
    if (finished) return;
    t += dt;
    if (stage >= 3) finished = true;
  }

  String get effect {
    switch (choice('mut')) {
      case 1:
        return 'Mutasi diam: kodon berubah tetapi asam amino sama (kode genetik redundan).';
      case 2:
        return 'Mutasi salah arti: satu asam amino berganti (seperti pada anemia sel sabit Glu→Val).';
      case 3:
        return 'Mutasi tanpa arti: muncul kodon STOP lebih awal → protein terpotong.';
      case 4:
      case 5:
        return 'Pergeseran kerangka baca: semua kodon setelah titik mutasi berubah.';
      default:
        return 'Normal';
    }
  }

  @override
  List<PhysReadout> readouts() => [
    PhysReadout('Tahap', stage < 1 ? 'Transkripsi (di nukleus)' : (stage < 2 ? 'mRNA keluar dari nukleus' : 'Translasi (di ribosom)'), '', PD.amber),
    PhysReadout('DNA templat', dna),
    PhysReadout('mRNA', mrna, '', PD.cyan),
    PhysReadout('Protein', protein.join('–'), '', PD.green),
    PhysReadout('Protein normal', normalProtein.join('–')),
    PhysReadout('Efek mutasi', effect, '', choice('mut') == 0 ? PD.dim : PD.red),
  ];

  @override
  List<String> formulas() => [
    'Dogma sentral: DNA —(transkripsi)→ mRNA —(translasi)→ protein',
    'Pasangan basa: DNA A–T, G–C; RNA A–U, G–C',
    'Kodon = 3 basa mRNA → 1 asam amino. Kodon start AUG (Met); stop UAA, UAG, UGA.',
    'tRNA membawa asam amino dengan antikodon yang komplementer dengan kodon.',
  ];

  @override
  String get theory =>
      'Ikuti tahapan sintesis protein: RNA polimerase menyalin DNA templat menjadi mRNA di nukleus, mRNA keluar lewat pori inti menuju ribosom, lalu tRNA membawa asam amino sesuai kodon hingga kodon stop. '
      'Pilih jenis mutasi untuk melihat pengaruhnya terhadap protein.';

  void _base(Canvas c, Offset at, String b, {double w = 22, bool up = true}) {
    final Color col = baseCol[b] ?? Colors.grey;
    final Rect r = Rect.fromLTWH(at.dx - w / 2 + 1, up ? at.dy - 22 : at.dy, w - 2, 22);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), Paint()..color = col);
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(r.left, r.top, r.width, r.height * 0.4), topLeft: const Radius.circular(4), topRight: const Radius.circular(4)), Paint()..color = Colors.white.withOpacity(0.22));
    PD.text(c, b, r.center, size: 10.5, color: const Color(0xFF111827), center: true);
  }

  @override
  void paint(Canvas c, Size s) {
    final Rect bg = Offset.zero & s;
    c.drawRect(bg, Paint()..shader = ui.Gradient.radial(s.center(Offset.zero), s.longestSide * 0.6, const [Color(0xFF161A2A), Color(0xFF0A0D16)]));
    final String d = dna, m = mrna;
    final double bw = math.min(26.0, (s.width - 60) / (d.length + 1));
    final double x0 = 30;
    final double st = stage;
    // nukleus
    final Rect nuc = Rect.fromLTWH(10, 40, s.width - 20, s.height * 0.38);
    c.drawRRect(RRect.fromRectAndRadius(nuc, const Radius.circular(30)), Paint()..color = const Color(0x228B5CF6));
    c.drawRRect(
      RRect.fromRectAndRadius(nuc, const Radius.circular(30)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFFA78BFA),
    );
    PD.text(c, 'Nukleus', Offset(nuc.right - 70, nuc.top + 8), size: 10, color: const Color(0xFFC4B5FD));
    // DNA templat
    final double dy = nuc.top + 60;
    PD.text(c, "DNA templat 3'", Offset(x0, dy - 42), size: 10, color: PD.dim);
    for (int i = 0; i < d.length; i++) {
      _base(c, Offset(x0 + (i + 0.5) * bw, dy), d[i], w: bw, up: false);
    }
    c.drawLine(
      Offset(x0, dy),
      Offset(x0 + d.length * bw, dy),
      Paint()
        ..color = Colors.white54
        ..strokeWidth = 3,
    );
    // transkripsi
    final int shown = st < 1 ? (st * m.length).floor() : m.length;
    final double mOffY = st < 1 ? 0.0 : (st < 2 ? (st - 1) : 1.0) * (s.height * 0.5 - (dy + 30));
    final double my = dy + 30 + mOffY;
    if (st < 1) {
      final double px = x0 + shown * bw;
      c.drawOval(Rect.fromCenter(center: Offset(px, dy + 10), width: 70, height: 60), Paint()..color = const Color(0x5534D399));
      PD.text(c, 'RNA polimerase', Offset(px, dy + 44), size: 10, color: const Color(0xFF6EE7B7), center: true);
    }
    for (int i = 0; i < shown; i++) {
      _base(c, Offset(x0 + (i + 0.5) * bw, my), m[i], w: bw, up: false);
    }
    if (shown > 0) {
      c.drawLine(
        Offset(x0, my + 22),
        Offset(x0 + shown * bw, my + 22),
        Paint()
          ..color = const Color(0xFFFDBA74)
          ..strokeWidth = 3,
      );
      PD.text(c, "mRNA 5'", Offset(x0, my + 26), size: 10, color: const Color(0xFFFDBA74));
    }
    // translasi
    if (st >= 2) {
      final double tl = st - 2;
      final int nCodon = protein.length;
      final int done = (tl * nCodon).floor().clamp(0, nCodon);
      final double rx = x0 + (math.min(done, nCodon - 1) * 3 + 1.5) * bw;
      // ribosom
      final Rect big = Rect.fromCenter(center: Offset(rx, my + 34), width: bw * 4.2, height: 46);
      final Rect small = Rect.fromCenter(center: Offset(rx, my - 18), width: bw * 3.6, height: 40);
      c.drawOval(big, Paint()..shader = ui.Gradient.radial(big.center - Offset(big.width * 0.2, big.height * 0.25), big.width * 0.7, const [Color(0xCC9AA6B8), Color(0xAA4B5565)]));
      c.drawOval(small, Paint()..shader = ui.Gradient.radial(small.center - Offset(small.width * 0.2, small.height * 0.25), small.width * 0.7, const [Color(0xCCC5CEDB), Color(0xAA6B7688)]));
      // tRNA masuk
      if (done < nCodon) {
        final String cod = m.substring(done * 3, math.min(m.length, done * 3 + 3));
        final String anti = cod.split('').map((b) => const {'A': 'U', 'U': 'A', 'G': 'C', 'C': 'G'}[b] ?? '?').join();
        final double drop = ((tl * nCodon) % 1.0);
        final double ty = my - 70 + 40 * math.min(1.0, drop * 2);
        c.drawLine(
          Offset(rx, ty - 30),
          Offset(rx, ty - 4),
          Paint()
            ..color = const Color(0xFFF472B6)
            ..strokeWidth = 3,
        );
        PD.pill(c, protein[done], Offset(rx, ty - 40), color: PD.green, border: PD.green, size: 10);
        for (int k = 0; k < anti.length; k++) {
          _base(c, Offset(rx + (k - 1) * bw, ty + 18), anti[k], w: bw);
        }
      }
      // rantai polipeptida
      double px = x0 + 10;
      final double py = s.height - 60;
      PD.text(c, 'Polipeptida', Offset(px, py - 26), size: 10.5, color: PD.dim);
      for (int i = 0; i < done; i++) {
        final String aa = protein[i];
        final bool diff = i >= normalProtein.length || normalProtein[i] != aa;
        final Color col = aa == 'STOP' ? PD.red : (diff ? PD.pink : PD.green);
        final Offset ac = Offset(px + 22, py + 6);
        c.drawCircle(ac, 20, Paint()..shader = ui.Gradient.radial(ac - const Offset(6, 6), 26, [Color.alphaBlend(Colors.white.withOpacity(0.4), col), col.withOpacity(0.9)]));
        PD.text(c, aa, ac, size: 10, color: const Color(0xFF111827), center: true);
        if (i > 0) {
          c.drawLine(
            Offset(px - 6, py + 6),
            Offset(px + 2, py + 6),
            Paint()
              ..color = Colors.white
              ..strokeWidth = 2,
          );
        }
        px += 48;
      }
    }
    // pembatas kodon
    if (st >= 1) {
      for (int i = 0; i <= m.length; i += 3) {
        c.drawLine(
          Offset(x0 + i * bw, my - 4),
          Offset(x0 + i * bw, my + 26),
          Paint()
            ..color = Colors.white30
            ..strokeWidth = 1,
        );
      }
    }
    PD.pillLeft(c, st < 1 ? '1. Transkripsi' : (st < 2 ? '2. mRNA keluar lewat pori inti' : '3. Translasi di ribosom'), const Offset(12, 10), color: PD.amber);
  }
}
