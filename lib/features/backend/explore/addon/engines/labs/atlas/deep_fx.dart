// ============================================================================
// BUMI PURBA — peristiwa besar (pin), tabrakan Theia, hantaman Chicxulub.
// Semua digambar di CustomPainter; waktu animasi dari AnimationController
// milik halaman (tanpa setState).
// ============================================================================

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import 'atlas_globe.dart';
import 'deep_earth.dart';

enum DeepFx { none, theia, impact, eruption }

class DeepEvent {
  final String id, title, short, when, desc;
  final double from, to, year; // rentang tampil (tahun, negatif = lalu) & tahun peristiwa
  final double lat, lon; // posisi KINI; ikut bergeser bersama lempengnya
  final int color;
  final IconData icon;
  final DeepFx fx;
  const DeepEvent(this.id, this.title, this.short, this.when, this.year, this.from, this.to, this.lat, this.lon, this.color, this.icon, this.desc, [this.fx = DeepFx.none]);

  int get plate => DeepPlates.plateOf(lat, lon);
  bool activeAt(double y) => y >= from && y <= to;

  static const List<DeepEvent> all = [
    DeepEvent(
      'permian',
      'Kepunahan Massal Permian',
      'Kepunahan Permian',
      '252 juta tahun lalu',
      -252e6,
      -262e6,
      -244e6,
      62,
      95,
      0xFFEF4444,
      Icons.local_fire_department_rounded,
      'Letusan raksasa Perangkap Siberia memanaskan Bumi dan mengasamkan laut. Sekitar 90% spesies laut punah — kepunahan terbesar sepanjang sejarah Bumi.',
      DeepFx.eruption,
    ),
    DeepEvent(
      'dino',
      'Dinosaurus Pertama',
      'Dinosaurus pertama',
      '±231 juta tahun lalu',
      -231e6,
      -238e6,
      -222e6,
      -30,
      -67.8,
      0xFF22C55E,
      Icons.pets_rounded,
      'Fosil dinosaurus tertua, seperti Eoraptor dan Herrerasaurus, ditemukan di Formasi Ischigualasto, Argentina — saat itu bagian dari superbenua Pangea.',
    ),
    DeepEvent(
      'atlantik',
      'Samudra Atlantik Mulai Terbuka',
      'Atlantik terbuka',
      '±180 juta tahun lalu',
      -180e6,
      -195e6,
      -165e6,
      28,
      -40,
      0xFF3B82F6,
      Icons.waves_rounded,
      'Pangea retak: Amerika Utara memisah dari Afrika. Celah ini terus melebar beberapa sentimeter per tahun hingga menjadi Samudra Atlantik.',
    ),
    DeepEvent(
      'chicxulub',
      'Asteroid Chicxulub',
      'Asteroid Chicxulub',
      '66 juta tahun lalu',
      -66e6,
      -68e6,
      -64.5e6,
      21.4,
      -89.5,
      0xFFF97316,
      Icons.flare_rounded,
      'Asteroid selebar ±10 km menghantam Semenanjung Yukatan, Meksiko. Debu dan jelaga menutup sinar Matahari — dinosaurus non-unggas punah, era mamalia dimulai.',
      DeepFx.impact,
    ),
    DeepEvent(
      'himalaya',
      'India Menabrak Asia',
      'Himalaya terbentuk',
      '±50 juta tahun lalu',
      -50e6,
      -56e6,
      -40e6,
      28.6,
      84,
      0xFFA855F7,
      Icons.landscape_rounded,
      'Lempeng India yang bergerak cepat ke utara menabrak Asia. Kerak terlipat dan terangkat membentuk Pegunungan Himalaya — sampai sekarang masih naik beberapa milimeter per tahun.',
    ),
    DeepEvent('lucy', 'Lucy — Australopithecus', 'Lucy', '3,2 juta tahun lalu', -3.2e6, -3.6e6, -2.9e6, 11.1, 40.6, 0xFFEAB308, Icons.directions_walk_rounded, 'Kerangka Australopithecus afarensis di Hadar, Etiopia: leluhur manusia yang sudah berjalan tegak dengan dua kaki.'),
    DeepEvent(
      'sangiran',
      'Homo erectus di Sangiran',
      'Sangiran',
      '±1,5 juta tahun lalu',
      -1.5e6,
      -1.7e6,
      -0.25e6,
      -7.45,
      110.83,
      0xFFF59E0B,
      Icons.museum_rounded,
      'Situs Sangiran (Jawa Tengah) menyimpan fosil Homo erectus (Pithecanthropus erectus) terlengkap di dunia. Saat zaman es, Jawa menyatu dengan Asia lewat Paparan Sunda. Situs Warisan Dunia UNESCO.',
    ),
    DeepEvent('sapiens', 'Homo sapiens Muncul', 'Homo sapiens', '±300 ribu tahun lalu', -300000, -330000, -150000, 31.9, -8.9, 0xFF14B8A6, Icons.person_rounded, 'Fosil Homo sapiens tertua ditemukan di Jebel Irhoud, Maroko. Manusia modern kemudian menyebar keluar Afrika ke seluruh dunia.'),
    DeepEvent(
      'toba',
      'Letusan Supervulkan Toba',
      'Letusan Toba',
      '±74 ribu tahun lalu',
      -74000,
      -80000,
      -68000,
      2.6,
      98.8,
      0xFFEF4444,
      Icons.whatshot_rounded,
      'Letusan terbesar dalam 2 juta tahun terakhir di Sumatra Utara. Abunya tersebar sampai India dan kalderanya kini menjadi Danau Toba.',
      DeepFx.eruption,
    ),
    DeepEvent('flores', 'Manusia Flores', 'Homo floresiensis', '±100–50 ribu tahun lalu', -75000, -100000, -50000, -8.53, 120.44, 0xFF84CC16, Icons.emoji_people_rounded, 'Homo floresiensis, manusia bertubuh kecil (±1 m), ditemukan di Liang Bua, Flores, pada 2003.'),
    DeepEvent('maros', 'Lukisan Gua Sulawesi', 'Lukisan gua Maros', '≥45.500 tahun lalu', -45500, -52000, -30000, -5.0, 119.6, 0xFFE11D48, Icons.brush_rounded, 'Lukisan babi kutil di gua karst Maros-Pangkep, Sulawesi Selatan, termasuk seni figuratif tertua yang diketahui di dunia.'),
    DeepEvent(
      'lgm',
      'Puncak Zaman Es Terakhir',
      'Puncak zaman es',
      '±21 ribu tahun lalu',
      -21000,
      -26000,
      -16000,
      60,
      -95,
      0xFF38BDF8,
      Icons.ac_unit_rounded,
      'Lapisan es setebal 3 km menutup Kanada dan Eropa Utara. Muka laut ±120 m lebih rendah: Sumatra, Jawa, dan Kalimantan menyatu dengan Asia (Paparan Sunda), Papua dengan Australia (Sahul).',
    ),
  ];

  /// Peristiwa yang tampil di rentang zaman [from]..[to] (untuk daftar cerita).
  static List<DeepEvent> within(double from, double to) => [
    for (final DeepEvent e in all)
      if (e.year >= from && e.year <= to) e,
  ];
}

/// Titik pin di layar (untuk ketuk).
class DeepPinHit {
  final Offset at;
  final DeepEvent event;
  const DeepPinHit(this.at, this.event);
}

class DeepFxPainter {
  static Offset? project(Offset c, Float64List st, double lat, double lon, {double r = 1.0, double minZ = 0.05}) {
    final vm.Vector3 u = AtlasGlobe.unit(lat, lon) * r;
    final double wz = st[2] * u.x + st[6] * u.y + st[10] * u.z;
    final double R = math.sqrt(st[0] * st[0] + st[1] * st[1] + st[2] * st[2]);
    if (wz < R * minZ) return null;
    return c + Offset(st[0] * u.x + st[4] * u.y + st[8] * u.z, st[1] * u.x + st[5] * u.y + st[9] * u.z);
  }

  // ------------------------------------------------------------------ pin
  static final Map<String, TextPainter> _tp = <String, TextPainter>{};

  static List<DeepPinHit> paintPins(Canvas canvas, Offset c, Float64List st, double year, Float64List mats, {required bool labels, required int clockMs, String? selected}) {
    final List<DeepPinHit> hits = <DeepPinHit>[];
    final double ma = year < 0 ? -year / 1e6 : 0;
    for (final DeepEvent e in DeepEvent.all) {
      if (!e.activeAt(year)) continue;
      final (double, double) ll = ma > 0.5 ? DeepPlates.move(mats, e.plate, e.lat, e.lon) : (e.lat, e.lon);
      final Offset? o = project(c, st, ll.$1, ll.$2, minZ: 0.12);
      if (o == null) continue;
      final Color col = Color(e.color);
      final double pulse = (clockMs % 1600) / 1600;
      final bool sel = e.id == selected;
      canvas.drawCircle(o, 8 + 12 * pulse, Paint()..color = col.withOpacity(0.35 * (1 - pulse)));
      canvas.drawCircle(o, sel ? 8 : 6.5, Paint()..color = col);
      canvas.drawCircle(
        o,
        sel ? 8 : 6.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white,
      );
      if (labels || sel) {
        final TextPainter tp = _tp[e.id] ??= (TextPainter(
          text: TextSpan(
            text: e.short,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              shadows: [Shadow(color: Color(0xCC000000), blurRadius: 4)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: 160));
        tp.paint(canvas, o + Offset(11, -tp.height / 2));
      }
      hits.add(DeepPinHit(o, e));
    }
    return hits;
  }

  // ------------------------------------------------------------------ Theia
  // Koreografi (t = 0..1, ±11 detik). Kamera ikut bergerak (lihat [theiaCam]):
  //  0,00–0,31  kamera mundur; Theia (seukuran Mars) datang dari atas, makin cepat
  //  0,31–0,50  tabrakan menyerempet: Theia remuk & gepeng, kilat, gelombang kejut,
  //             Bumi terdorong, bergoyang, berputar lebih cepat, permukaan meleleh
  //  0,33–0,90  semburan magma & pecahan Theia terlempar searah gerak → mengorbit
  //             menjadi cincin (bagian belakang tertutup bola); sebagian jatuh kembali
  //  0,62–1,00  puing menyatu menjadi Bulan; kamera kembali normal
  static const double _hitA = -2.30; // titik tabrakan di layar (kiri atas)
  static const double _tilt = -0.32; // kemiringan bidang cincin
  static const double _flat = 0.30; // perbandingan sumbu cincin
  static const double _tHit = 0.31;

  static Offset get _dir => Offset(math.cos(_hitA), math.sin(_hitA));
  static Offset get _perp => Offset(-math.sin(_hitA), math.cos(_hitA));
  // lintasan Theia (satuan R, relatif pusat Bumi): kurva Bezier kuadrat
  static Offset get _p0 => _dir * 2.7 + _perp * 1.1;
  static Offset get _p1 => _dir * 1.95 + _perp * 0.8;
  static Offset get _p2 => _dir * 1.16;
  static Offset _bez(double u) => _p0 * ((1 - u) * (1 - u)) + _p1 * (2 * (1 - u) * u) + _p2 * (u * u);

  /// arah gerak Theia saat menyentuh Bumi (dipakai semburan & pecahan)
  static Offset get _vdir {
    final Offset d = _p2 - _p1;
    return d / d.distance;
  }

  /// Kamera & reaksi Bumi: zoom, geser (×R awal), dorongan (×R), gepeng, putaran.
  static ({double zoom, Offset offset, Offset recoil, double squash, double spin}) theiaCam(double t) {
    double zoom;
    if (t < _tHit) {
      zoom = _lerp(0.56, 0.74, Curves.easeInOut.transform(t / _tHit));
    } else if (t < 0.48) {
      zoom = _lerp(0.74, 0.82, Curves.easeOut.transform((t - _tHit) / (0.48 - _tHit)));
    } else if (t < 0.80) {
      zoom = _lerp(0.82, 0.60, Curves.easeInOut.transform((t - 0.48) / 0.32));
    } else if (t < 0.91) {
      zoom = 0.60;
    } else {
      zoom = _lerp(0.60, 1.0, Curves.easeInOut.transform((t - 0.91) / 0.09));
    }
    // bingkai: awalnya beri ruang untuk Theia; akhirnya beri ruang untuk Bulan (kanan)
    final double inA = Curves.easeOut.transform((t / 0.12).clamp(0.0, 1.0)) * (1 - Curves.easeInOut.transform(((t - 0.36) / 0.22).clamp(0.0, 1.0)));
    final double inB = Curves.easeInOut.transform(((t - 0.58) / 0.16).clamp(0.0, 1.0)) * (1 - Curves.easeInOut.transform(((t - 0.91) / 0.09).clamp(0.0, 1.0)));
    final Offset offset = -_dir * (0.55 * inA) + const Offset(-0.45, 0.05) * inB;
    Offset recoil = Offset.zero;
    double squash = 0, spin = 0;
    if (t > _tHit) {
      final double tau = (t - _tHit) / (1 - _tHit);
      // terdorong menjauhi titik tabrakan lalu berayun teredam
      recoil = -_dir * (0.14 * math.exp(-4.5 * tau) * math.sin(tau * 26)) + _vdir * (0.06 * math.exp(-3 * tau) * math.sin(math.min(math.pi, tau * 14)));
      squash = 0.13 * math.exp(-7 * tau) * math.cos(tau * 34);
      spin = 1.9 * (1 - math.exp(-2.4 * tau));
    }
    return (zoom: zoom, offset: offset, recoil: recoil, squash: squash, spin: spin);
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t.clamp(0.0, 1.0);

  static final List<List<double>> _parts = () {
    final math.Random r = math.Random(7);
    return [
      for (int i = 0; i < 560; i++)
        [
          1.18 + math.pow(r.nextDouble(), 1.6) * 1.5, // radius orbit akhir (×R)
          (r.nextDouble() - 0.5) * 1.4, // sebaran fase
          r.nextDouble(), // variasi suhu
          0.8 + r.nextDouble() * 1.8, // ukuran
          r.nextDouble(), // nasib: jatuh / cincin / Bulan
          (r.nextDouble() - 0.5) * 1.1, // sebaran arah semburan
          0.5 + r.nextDouble(), // kecepatan semburan
        ],
    ];
  }();

  static final List<List<double>> _chunks = () {
    final math.Random r = math.Random(31);
    return [
      for (int i = 0; i < 16; i++)
        [
          1.3 + r.nextDouble() * 1.0, // orbit
          (r.nextDouble() - 0.5) * 0.9, // fase
          0.05 + r.nextDouble() * 0.07, // ukuran (×R)
          r.nextDouble() * 6.28, // rotasi awal
          (r.nextDouble() - 0.5) * 8, // laju rotasi
          r.nextDouble(), // bentuk
        ],
    ];
  }();

  static double _phaseOf(double ang) {
    final double x = math.cos(ang - _tilt), y = math.sin(ang - _tilt);
    return math.atan2(y / _flat, x);
  }

  static Offset _ring(Offset c, double r, double ph) {
    final double x = r * math.cos(ph), y = r * _flat * math.sin(ph);
    return c + Offset(x * math.cos(_tilt) - y * math.sin(_tilt), x * math.sin(_tilt) + y * math.cos(_tilt));
  }

  /// Guncangan layar sesaat setelah tabrakan.
  static Offset theiaShake(double t) {
    if (t < _tHit || t > _tHit + 0.14) return Offset.zero;
    final double k = 9 * math.pow(1 - (t - _tHit) / 0.14, 2).toDouble();
    return Offset(math.sin(t * 990) * k, math.cos(t * 830) * k);
  }

  static double _fadeEnd(double t) => t > 0.93 ? ((1 - t) / 0.07).clamp(0.0, 1.0) : 1.0;
  // fase Bulan: bergerak searah puing, berakhir di sisi kanan
  static double _moonPhase(double tau) => 0.35 + (1 - tau) * 1.5;

  /// Bagian di BELAKANG bola (digambar sebelum permukaan Bumi).
  static void paintTheiaBack(Canvas canvas, Offset c, double R, double t) {
    if (t <= 0 || t >= 1) return;
    _disk(canvas, c, R, t, back: true);
    _debris(canvas, c, R, t, back: true);
    _fragments(canvas, c, R, t, back: true);
    _moon(canvas, c, R, t, back: true);
  }

  /// Bagian DEPAN + kilat + keterangan (digambar setelah permukaan Bumi).
  static void paintTheia(Canvas canvas, Offset c, double R, double t, {Rect? caption}) {
    if (t <= 0 || t >= 1) return;
    final Offset dir = _dir;
    final double fe = _fadeEnd(t);
    final Offset hit = c + dir * R;
    // luka tabrakan & Bumi meleleh
    if (t > _tHit) {
      final double k = ((t - _tHit) / 0.6).clamp(0.0, 1.0);
      final double a = (1 - k) * 0.8 * fe;
      final double rad = R * (0.5 + 1.7 * math.min(1.0, k * 2.5));
      final Offset hot = c + dir * R * 0.78;
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: R)));
      canvas.drawCircle(hot, rad, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFF4CC).withOpacity(a), const Color(0xFFF97316).withOpacity(a * 0.75), const Color(0x00B91C1C)], stops: const [0, 0.3, 1]).createShader(Rect.fromCircle(center: hot, radius: rad)));
      canvas.restore();
    }
    // Theia: datang → menyentuh → gepeng & remuk ke dalam Bumi
    if (t < _tHit + 0.07) {
      final double u0 = (t / _tHit).clamp(0.0, 1.0);
      final double k = 0.45 * u0 + 0.55 * u0 * u0; // makin cepat (gravitasi)
      final double crush = ((t - _tHit) / 0.07).clamp(0.0, 1.0);
      final double rt = R * 0.5 * (0.85 + 0.15 * k);
      final Offset p = c + (_bez(k) + _vdir * (0.35 * crush) - dir * (0.25 * crush)) * R;
      // jejak gerak halus
      for (int i = 3; i >= 1; i--) {
        final Offset q = c + _bez((k - i * 0.035).clamp(0.0, 1.0)) * R;
        canvas.drawCircle(q, rt * (1 - i * 0.1), Paint()..color = const Color(0xFF8B5A2B).withOpacity(0.06 * (4 - i)));
      }
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(math.atan2(_vdir.dy, _vdir.dx));
      canvas.scale(1 + 0.6 * crush, 1 - 0.55 * crush); // gepeng di sepanjang arah gerak
      _planet(canvas, Offset.zero, rt * (1 - 0.35 * crush), Color.lerp(const Color(0xFFB08455), const Color(0xFFFF9A4D), crush)!, Color.lerp(const Color(0xFF2E1F12), const Color(0xFF7C2D12), crush)!, seed: 3);
      canvas.restore();
    }
    // semburan magma searah gerak Theia (menyerempet, melengkung mengikuti orbit)
    if (t > _tHit && t < 0.62) {
      final double k = ((t - _tHit) / (0.62 - _tHit)).clamp(0.0, 1.0);
      final double len = Curves.easeOut.transform((k / 0.5).clamp(0.0, 1.0));
      final double phc = _phaseOf(_hitA);
      final Path jet = Path();
      for (int i = 0; i <= 24; i++) {
        final double u = i / 24 * len;
        final Offset q = _ring(c, R * (1.02 + 0.5 * u), phc - u * 1.6);
        if (i == 0) {
          jet.moveTo(q.dx, q.dy);
        } else {
          jet.lineTo(q.dx, q.dy);
        }
      }
      final double a = (1 - k) * fe;
      canvas.drawPath(
        jet,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = R * 0.22 * (1 - 0.6 * k)
          ..color = const Color(0xFFF97316).withOpacity(0.55 * a)
          ..blendMode = BlendMode.plus
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, R * 0.08),
      );
      canvas.drawPath(
        jet,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = R * 0.06 * (1 - 0.6 * k)
          ..color = const Color(0xFFFFF1C2).withOpacity(0.8 * a)
          ..blendMode = BlendMode.plus
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, R * 0.015),
      );
    }
    // kilat & gelombang kejut
    if (t > _tHit - 0.01 && t < 0.6) {
      final double k = ((t - _tHit + 0.01) / (0.6 - _tHit)).clamp(0.0, 1.0);
      for (int w = 0; w < 2; w++) {
        final double f = (k - w * 0.12).clamp(0.0, 1.0);
        if (f <= 0) continue;
        canvas.drawCircle(
          hit,
          R * 0.1 + R * 0.9 * Curves.easeOutCubic.transform(f),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = R * 0.08 * (1 - f) + 1
            ..color = Color.lerp(Colors.white, const Color(0xFFF97316), f)!.withOpacity(0.55 * (1 - f) * (1 - f))
            ..blendMode = BlendMode.plus
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, R * 0.025),
        );
      }
      final double fr = R * (0.3 + 1.1 * Curves.easeOutCubic.transform(k));
      canvas.drawCircle(hit, fr, Paint()..shader = RadialGradient(colors: [Colors.white.withOpacity(0.95 * (1 - k)), const Color(0xFFFDE68A).withOpacity(0.55 * (1 - k)), const Color(0x00F97316)], stops: const [0, 0.3, 1]).createShader(Rect.fromCircle(center: hit, radius: fr)));
    }
    _disk(canvas, c, R, t, back: false);
    _debris(canvas, c, R, t, back: false);
    _fragments(canvas, c, R, t, back: false);
    _moon(canvas, c, R, t, back: false);
    // kilat memutihkan layar sesaat
    if (t > _tHit - 0.01 && t < _tHit + 0.07) {
      final double k = (t - _tHit + 0.01) / 0.08;
      canvas.drawPaint(Paint()..color = const Color(0xFFFFF3D6).withOpacity(0.5 * math.pow(1 - k, 2).toDouble()));
    }
    if (caption != null) _caption(canvas, caption, t);
  }

  static void _disk(Canvas canvas, Offset c, double R, double t, {required bool back}) {
    if (t < 0.38) return;
    final double k = ((t - 0.38) / 0.52).clamp(0.0, 1.0);
    final double a = math.sin(k * math.pi).clamp(0.0, 1.0) * 0.3 * _fadeEnd(t);
    if (a < 0.01) return;
    canvas.save();
    if (back) {
      canvas.clipPath(Path.combine(PathOperation.difference, Path()..addRect(Rect.fromCircle(center: c, radius: R * 4)), Path()..addOval(Rect.fromCircle(center: c, radius: R))));
    }
    canvas.translate(c.dx, c.dy);
    canvas.rotate(_tilt);
    canvas.scale(1, _flat);
    final double rr = R * (1.75 - 0.25 * k);
    final Color col = Color.lerp(const Color(0xFFFB923C), const Color(0xFF9CA3AF), k)!;
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: rr),
      back ? math.pi : 0,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = R * (0.75 - 0.35 * k)
        ..color = col.withOpacity(a)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, R * 0.12),
    );
    canvas.restore();
  }

  static void _debris(Canvas canvas, Offset c, double R, double t, {required bool back}) {
    if (t < _tHit) return;
    final double tau = ((t - _tHit) / (1 - _tHit)).clamp(0.0, 1.0);
    final double fe = _fadeEnd(t);
    final double phc = _phaseOf(_hitA);
    final Offset moon = _ring(c, R * 2.0, _moonPhase(tau));
    final Offset vd = _vdir;
    final Paint hotP = Paint()
      ..strokeCap = StrokeCap.round
      ..blendMode = BlendMode.plus;
    final Paint coolP = Paint()..strokeCap = StrokeCap.round;
    for (final List<double> q in _parts) {
      final double rf = q[0] * R, size = q[3];
      final bool fallsBack = q[4] < 0.28, toMoon = q[4] > 0.45;
      double phAt(double u) => phc + q[1] - 9.6 * math.pow(R / rf, 1.5).toDouble() * u; // searah gerak Theia
      Offset pos(double u) {
        final double out = Curves.easeOutCubic.transform((u / 0.3).clamp(0.0, 1.0));
        final double fall = fallsBack ? Curves.easeIn.transform(((u - 0.25) / 0.35).clamp(0.0, 1.0)) : 0.0;
        final double radius = (R * 1.02 + (rf - R * 1.02) * out) * (1 - fall) + R * 0.98 * fall;
        Offset p = _ring(c, radius, phAt(u));
        // semburan awal: searah gerak Theia (menyerempet), sedikit keluar
        final double spray = math.sin(math.pi * (u / 0.35).clamp(0.0, 1.0));
        final double sa = math.atan2(vd.dy, vd.dx) + q[5];
        p += (Offset(math.cos(sa), math.sin(sa)) * q[6] - _dir * 0.3) * R * 0.35 * spray;
        if (toMoon) p = Offset.lerp(p, moon, Curves.easeIn.transform(((u - 0.5) / 0.4).clamp(0.0, 1.0)))!;
        return p;
      }

      final bool isBack = math.sin(phAt(tau)) < 0;
      if (isBack != back) continue;
      final Offset p1 = pos(tau);
      if (back && (p1 - c).distance < R) continue; // tertutup bola
      final Offset p0 = pos(math.max(0, tau - 0.02));
      final double heat = (1 - tau * 1.25 + q[2] * 0.25).clamp(0.0, 1.0);
      double alpha = fe;
      if (fallsBack) alpha *= 1 - ((tau - 0.45) / 0.15).clamp(0.0, 1.0);
      if (toMoon) alpha *= 1 - 0.85 * ((tau - 0.78) / 0.2).clamp(0.0, 1.0);
      if (alpha <= 0.02) continue;
      final Color col = heat > 0.66
          ? Color.lerp(const Color(0xFFFFD27A), Colors.white, (heat - 0.66) / 0.34)!
          : heat > 0.33
          ? Color.lerp(const Color(0xFFEA580C), const Color(0xFFFFD27A), (heat - 0.33) / 0.33)!
          : Color.lerp(const Color(0xFF78716C), const Color(0xFFEA580C), heat / 0.33)!;
      final Paint p = heat > 0.3 ? hotP : coolP;
      p
        ..color = col.withOpacity(alpha)
        ..strokeWidth = size;
      canvas.drawLine(p0, p1, p);
    }
  }

  /// Pecahan besar Theia: bongkah berbatu yang berputar, membara lalu mendingin.
  static void _fragments(Canvas canvas, Offset c, double R, double t, {required bool back}) {
    if (t < _tHit + 0.02) return;
    final double tau = ((t - _tHit) / (1 - _tHit)).clamp(0.0, 1.0);
    final double phc = _phaseOf(_hitA);
    final Offset moon = _ring(c, R * 2.0, _moonPhase(tau));
    final Offset vd = _vdir;
    for (final List<double> q in _chunks) {
      final double rf = q[0] * R;
      final double ph = phc + q[1] - 7.5 * math.pow(R / rf, 1.5).toDouble() * tau;
      if ((math.sin(ph) < 0) != back) continue;
      final double out = Curves.easeOutCubic.transform((tau / 0.32).clamp(0.0, 1.0));
      Offset p = _ring(c, R * 1.05 + (rf - R * 1.05) * out, ph) + vd * (R * 0.4 * math.sin(math.pi * (tau / 0.4).clamp(0.0, 1.0)));
      final double pull = Curves.easeIn.transform(((tau - 0.45) / 0.4).clamp(0.0, 1.0));
      p = Offset.lerp(p, moon, pull)!;
      if (back && (p - c).distance < R) continue;
      final double sz = R * q[2] * (1 - 0.7 * pull);
      final double heat = (1 - tau * 1.6).clamp(0.0, 1.0);
      final double alpha = _fadeEnd(t) * (1 - ((tau - 0.8) / 0.15).clamp(0.0, 1.0));
      if (alpha <= 0.02 || sz < 0.6) continue;
      final Path rock = Path();
      final int nv = 6 + (q[5] * 3).floor();
      for (int i = 0; i < nv; i++) {
        final double a = q[3] + q[4] * tau + i / nv * math.pi * 2;
        final double rr = sz * (0.7 + 0.3 * math.sin(i * 2.3 + q[5] * 9));
        final Offset o = p + Offset(math.cos(a), math.sin(a)) * rr;
        if (i == 0) {
          rock.moveTo(o.dx, o.dy);
        } else {
          rock.lineTo(o.dx, o.dy);
        }
      }
      rock.close();
      if (heat > 0.05) {
        canvas.drawCircle(p, sz * 2.2, Paint()..shader = RadialGradient(colors: [const Color(0xFFF97316).withOpacity(0.5 * heat * alpha), const Color(0x00F97316)]).createShader(Rect.fromCircle(center: p, radius: sz * 2.2)));
      }
      canvas.drawPath(rock, Paint()..color = Color.lerp(const Color(0xFF57534E), const Color(0xFFFF8A3D), heat)!.withOpacity(alpha));
      canvas.drawPath(
        rock,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Color.lerp(const Color(0xFF292524), const Color(0xFFFFE08A), heat)!.withOpacity(alpha),
      );
    }
  }

  static void _moon(Canvas canvas, Offset c, double R, double t, {required bool back}) {
    if (t < 0.62) return;
    final double tau = ((t - _tHit) / (1 - _tHit)).clamp(0.0, 1.0);
    final double mph = _moonPhase(tau);
    if ((math.sin(mph) < 0) != back) return;
    final Offset p = _ring(c, R * 2.0, mph);
    final double k = ((t - 0.62) / 0.3).clamp(0.0, 1.0);
    final double mr = R * 0.27 * Curves.easeOutBack.transform(k);
    if (mr < 0.5) return;
    final double cool = ((t - 0.7) / 0.28).clamp(0.0, 1.0);
    final double fe = _fadeEnd(t);
    canvas.drawCircle(p, mr * 2.2, Paint()..shader = RadialGradient(colors: [const Color(0xFFF97316).withOpacity(0.45 * (1 - cool) * fe), const Color(0x00F97316)]).createShader(Rect.fromCircle(center: p, radius: mr * 2.2)));
    canvas.saveLayer(Rect.fromCircle(center: p, radius: mr * 1.1), Paint()..color = Colors.white.withOpacity(fe));
    _planet(canvas, p, mr, Color.lerp(const Color(0xFFFF9A4D), const Color(0xFFD6D3D1), cool)!, Color.lerp(const Color(0xFF7C2D12), const Color(0xFF3F3F46), cool)!, seed: 9);
    canvas.restore();
  }

  /// Bola berbatu dengan sisi terang/gelap dan kawah.
  static void _planet(Canvas canvas, Offset p, double r, Color lit, Color dark, {required int seed}) {
    if (r <= 0.5) return;
    final Rect b = Rect.fromCircle(center: p, radius: r);
    canvas.drawCircle(p, r, Paint()..shader = RadialGradient(center: const Alignment(-0.45, -0.45), radius: 1.15, colors: [lit, Color.lerp(lit, dark, 0.55)!, dark], stops: const [0, 0.55, 1]).createShader(b));
    canvas.save();
    canvas.clipPath(Path()..addOval(b));
    final math.Random rnd = math.Random(seed);
    for (int i = 0; i < 9; i++) {
      final Offset q = p + Offset(rnd.nextDouble() * 2 - 1, rnd.nextDouble() * 2 - 1) * r * 0.8;
      final double cr = r * (0.08 + rnd.nextDouble() * 0.16);
      canvas.drawCircle(q, cr, Paint()..color = dark.withOpacity(0.28));
      canvas.drawCircle(q + Offset(-cr * 0.2, -cr * 0.2), cr * 0.75, Paint()..color = lit.withOpacity(0.12));
    }
    canvas.restore();
  }

  static final Map<int, TextPainter> _cap = <int, TextPainter>{};
  static const List<String> _captions = [
    'Theia, planet seukuran Mars, mendekati Bumi muda',
    'Tabrakan raksasa! Bumi terguncang dan permukaannya meleleh',
    'Semburan magma & pecahan Theia mengorbit membentuk cincin',
    'Puing menyatu menjadi Bulan — ±4,5 miliar tahun lalu',
  ];

  static void _caption(Canvas canvas, Rect area, double t) {
    final int i = t < _tHit ? 0 : (t < 0.48 ? 1 : (t < 0.68 ? 2 : 3));
    const List<double> starts = [0, _tHit, 0.48, 0.68], ends = [_tHit, 0.48, 0.68, 1.0];
    final double a = math.min(((t - starts[i]) / 0.04).clamp(0.0, 1.0), ((ends[i] - t) / 0.04).clamp(0.0, 1.0)) * _fadeEnd(t).clamp(0.4, 1.0);
    final TextPainter tp = _cap[i] ??= (TextPainter(
      text: TextSpan(
        text: _captions[i],
        style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 2,
    )..layout(maxWidth: math.min(320, area.width - 40)));
    final Rect box = Rect.fromCenter(center: Offset(area.center.dx, area.bottom - 34), width: tp.width + 26, height: tp.height + 14);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(20)), Paint()..color = Colors.black.withOpacity(0.55 * a));
    canvas.saveLayer(box, Paint()..color = Colors.white.withOpacity(a));
    tp.paint(canvas, Offset(box.center.dx - tp.width / 2, box.center.dy - tp.height / 2));
    canvas.restore();
  }

  // ------------------------------------------------------------------ hantaman / letusan
  /// t: 0..1. [ll] = lat/lon titik (sudah digeser lempeng). [eruption] = gaya letusan.
  static void paintImpact(Canvas canvas, Offset c, Float64List st, double R, (double, double) ll, double t, {bool eruption = false}) {
    if (t <= 0 || t >= 1) return;
    final Offset? p = project(c, st, ll.$1, ll.$2, minZ: 0.0);
    if (p == null) return;
    final double t0 = eruption ? 0.0 : 0.28; // letusan tanpa meteor
    if (!eruption && t < t0) {
      final double k = Curves.easeIn.transform(t / t0);
      final Offset from = p + Offset(-R * 1.3, -R * 1.1);
      final Offset head = Offset.lerp(from, p, k)!;
      canvas.drawLine(
        Offset.lerp(from, p, (k - 0.25).clamp(0.0, 1.0))!,
        head,
        Paint()
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(colors: [const Color(0x00FDE68A), Colors.white]).createShader(Rect.fromPoints(from, head)),
      );
      canvas.drawCircle(head, 14, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFF7D6).withOpacity(0.9), const Color(0x00F97316)]).createShader(Rect.fromCircle(center: head, radius: 14)));
      canvas.drawCircle(head, 4.5, Paint()..color = Colors.white);
      return;
    }
    final double k = ((t - t0) / (1 - t0)).clamp(0.0, 1.0);
    // kilatan
    if (k < 0.3) {
      final double f = k / 0.3;
      final double rad = R * (eruption ? 0.15 : 0.35) * (0.3 + f);
      canvas.drawCircle(p, rad, Paint()..shader = RadialGradient(colors: [Colors.white.withOpacity(1 - f), const Color(0xFFFDBA74).withOpacity(0.7 * (1 - f)), const Color(0x00F97316)]).createShader(Rect.fromCircle(center: p, radius: rad)));
    }
    // gelombang kejut / sebaran abu di permukaan (lingkaran di bola)
    for (int ring = 0; ring < 3; ring++) {
      final double f = (k - ring * 0.12).clamp(0.0, 1.0);
      if (f <= 0) continue;
      final double ang = (eruption ? 14 : 24) * Curves.easeOut.transform(f) * math.pi / 180;
      final Path path = Path();
      bool pen = false;
      final vm.Vector3 ctr = AtlasGlobe.unit(ll.$1, ll.$2);
      // basis ortonormal di sekitar titik
      final vm.Vector3 up = ctr.y.abs() > 0.9 ? vm.Vector3(1, 0, 0) : vm.Vector3(0, 1, 0);
      final vm.Vector3 e1 = ctr.cross(up)..normalize();
      final vm.Vector3 e2 = ctr.cross(e1)..normalize();
      for (int i = 0; i <= 48; i++) {
        final double a = i / 48 * math.pi * 2;
        final vm.Vector3 v = ctr * math.cos(ang) + (e1 * math.cos(a) + e2 * math.sin(a)) * math.sin(ang);
        final double wz = st[2] * v.x + st[6] * v.y + st[10] * v.z;
        if (wz <= 0) {
          pen = false;
          continue;
        }
        final Offset o = c + Offset(st[0] * v.x + st[4] * v.y + st[8] * v.z, st[1] * v.x + st[5] * v.y + st[9] * v.z);
        if (pen) {
          path.lineTo(o.dx, o.dy);
        } else {
          path.moveTo(o.dx, o.dy);
          pen = true;
        }
      }
      final Color col = eruption ? const Color(0xFF78716C) : const Color(0xFFFB923C);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = eruption ? 6 : 3
          ..color = col.withOpacity(0.8 * (1 - f))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, eruption ? 4 : 1.5),
      );
    }
    // puing lontaran
    final math.Random rnd = math.Random(eruption ? 4 : 8);
    final Paint pp = Paint()
      ..strokeCap = StrokeCap.round
      ..blendMode = eruption ? BlendMode.srcOver : BlendMode.plus;
    for (int i = 0; i < 90; i++) {
      final double a = rnd.nextDouble() * math.pi * 2, sp = 0.25 + rnd.nextDouble() * 0.6, sz = 1 + rnd.nextDouble() * 2.2;
      final double e = Curves.easeOutCubic.transform(k);
      final Offset d = Offset(math.cos(a), math.sin(a) * 0.6 - (eruption ? 0.9 : 0.35)) * R * sp * (eruption ? 0.45 : 0.6);
      final Offset q1 = p + d * e + Offset(0, R * 0.25 * k * k), q0 = p + d * math.max(0, e - 0.06) + Offset(0, R * 0.25 * math.max(0, k - 0.05) * math.max(0, k - 0.05));
      final double heat = (1 - k * 1.3).clamp(0.0, 1.0);
      pp
        ..strokeWidth = sz
        ..color = (eruption ? Color.lerp(const Color(0xFF57534E), const Color(0xFFF97316), heat * 0.6)! : Color.lerp(const Color(0xFF78716C), const Color(0xFFFFD27A), heat)!).withOpacity((1 - k) * 0.9);
      canvas.drawLine(q0, q1, pp);
    }
    // cahaya api / kepulan abu
    final double glow = R * (eruption ? 0.09 : 0.12) * (1 + k);
    canvas.drawCircle(p, glow, Paint()..shader = RadialGradient(colors: [(eruption ? const Color(0xFFDC2626) : const Color(0xFFF97316)).withOpacity(0.8 * (1 - k)), const Color(0x00F97316)]).createShader(Rect.fromCircle(center: p, radius: glow)));
  }

  /// Pendar tepi bola sesuai zaman (lava merah, Arkean jingga, biasa biru).
  static void paintAtmosphere(Canvas canvas, Offset c, double R, Color col, {double lavaPulse = 0}) {
    canvas.drawCircle(c, R * 1.1, Paint()..shader = RadialGradient(colors: [col.withOpacity(0.45 + 0.25 * lavaPulse), col.withOpacity(0)], stops: const [0.88, 1]).createShader(Rect.fromCircle(center: c, radius: R * 1.1)));
  }
}
