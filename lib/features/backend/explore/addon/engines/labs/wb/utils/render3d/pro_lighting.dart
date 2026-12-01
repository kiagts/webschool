// ============================================================================
// PRO LIGHTING — pencahayaan 3D kelas studio untuk renderer per-verteks
// ----------------------------------------------------------------------------
//  • Ruang warna linear (sRGB ↔ linear lewat tabel), hasil lebih natural
//  • Tiga sumber cahaya: key (hangat), fill (sejuk), dan rim/Fresnel (tepi)
//  • Ambien hemisfer (langit vs tanah) + diffuse "wrap" agar bayangan lembut
//  • Spekular Blinn-Phong ternormalisasi + Fresnel Schlick
//  • Tone-mapping ACES (filmic) agar sorotan tidak "gosong"
//  • Bayangan kontak lembut di bawah objek & atmosfer untuk bola bumi
// Semua dihitung dengan tabel & pangkat bilangan bulat: aman untuk 60 FPS.
// ============================================================================

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

class ProLightingPreset {
  final String id;
  final String name;
  final double keyX, keyY, keyZ; // arah ke cahaya (ruang pandang: x kanan, y bawah, z ke penonton)
  final double keyR, keyG, keyB, keyIntensity;
  final double fillX, fillY, fillZ;
  final double fillR, fillG, fillB, fillIntensity;
  final double skyR, skyG, skyB;
  final double groundR, groundG, groundB;
  final double ambient;
  final double wrap; // 0 = Lambert keras, 0.5 = sangat lembut
  final double specular;
  final int shininess; // pangkat 2^n: 16, 32, 64
  final double rim;
  final double exposure;

  const ProLightingPreset({
    required this.id,
    required this.name,
    this.keyX = 0.45,
    this.keyY = -0.62,
    this.keyZ = 0.64,
    this.keyR = 1.0,
    this.keyG = 0.96,
    this.keyB = 0.90,
    this.keyIntensity = 2.1,
    this.fillX = -0.62,
    this.fillY = 0.10,
    this.fillZ = 0.78,
    this.fillR = 0.72,
    this.fillG = 0.82,
    this.fillB = 1.0,
    this.fillIntensity = 0.55,
    this.skyR = 0.62,
    this.skyG = 0.70,
    this.skyB = 0.85,
    this.groundR = 0.34,
    this.groundG = 0.30,
    this.groundB = 0.27,
    this.ambient = 0.42,
    this.wrap = 0.22,
    this.specular = 0.55,
    this.shininess = 32,
    this.rim = 0.35,
    this.exposure = 1.0,
  });
}

class ProLightingPresets {
  // [PRO] Energi cahaya diturunkan: permukaan yang menghadap lampu ≈ 1,3× warna dasar
  // (dulu ≈ 2,9×), sehingga warna tidak pudar/keputihan. Cahaya netral (tidak kekuningan).
  static const ProLightingPreset natural = ProLightingPreset(
    id: 'natural',
    name: 'Natural (warna akurat)',
    keyR: 1.0, keyG: 0.985, keyB: 0.96, keyIntensity: 0.95,
    fillR: 0.92, fillG: 0.95, fillB: 1.0, fillIntensity: 0.30,
    skyR: 0.80, skyG: 0.83, skyB: 0.88, groundR: 0.52, groundG: 0.50, groundB: 0.48,
    ambient: 0.40, wrap: 0.28, specular: 0.22, rim: 0.10, exposure: 1.0,
  );
  static const ProLightingPreset studio = ProLightingPreset(id: 'studio', name: 'Studio', keyIntensity: 1.15, fillIntensity: 0.34, ambient: 0.34, specular: 0.38, rim: 0.18);
  static const ProLightingPreset soft = ProLightingPreset(id: 'soft', name: 'Lembut (kelas terang)', keyIntensity: 0.85, fillIntensity: 0.45, ambient: 0.5, wrap: 0.45, specular: 0.14, rim: 0.1);
  static const ProLightingPreset dramatic = ProLightingPreset(id: 'dramatic', name: 'Dramatis', keyIntensity: 1.5, fillIntensity: 0.12, ambient: 0.14, wrap: 0.08, specular: 0.6, shininess: 64, rim: 0.35);
  static const ProLightingPreset clay = ProLightingPreset(id: 'clay', name: 'Tanah Liat (tanpa kilap)', keyIntensity: 1.0, fillIntensity: 0.35, ambient: 0.38, wrap: 0.3, specular: 0.0, rim: 0.12);
  static const ProLightingPreset anatomy = ProLightingPreset(id: 'anatomy', name: 'Anatomi (basah/mengilap)', keyIntensity: 1.05, fillIntensity: 0.34, specular: 0.55, shininess: 64, rim: 0.2, ambient: 0.34);

  static const List<ProLightingPreset> all = [natural, studio, soft, dramatic, clay, anatomy];
}

class Pro3DRenderSettings {
  /// Naikkan untuk memaksa cache GPU/raster model 3D dibangun ulang.
  static int epoch = 0;
  static ProLightingPreset preset = ProLightingPresets.natural;

  /// Pengali kecerahan global (0,6 – 1,4). 1,0 = sesuai preset.
  static double brightness = 1.0;

  static void setBrightness(double v) {
    brightness = v.clamp(0.6, 1.4).toDouble();
    epoch++;
  }
  static bool contactShadow = true;
  static bool atmosphere = true;

  /// Supersampling snapshot raster saat model diam (lebih tinggi = lebih tajam).
  static double rasterSupersample = 2.0;
  static int rasterMaxPx = 2048;

  static void setPreset(ProLightingPreset p) {
    preset = p;
    ProLighting._prepare();
    epoch++;
  }

  static void bump() => epoch++;
}

class ProLighting {
  static final Float32List _toLinear = Float32List.fromList(List<double>.generate(256, (i) {
    final double c = i / 255.0;
    return c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }));

  static const int _lutSize = 4096;
  static final Uint8List _toSrgb = Uint8List.fromList(List<int>.generate(_lutSize, (i) {
    final double l = i / (_lutSize - 1);
    final double c = l <= 0.0031308 ? l * 12.92 : 1.055 * math.pow(l, 1 / 2.4).toDouble() - 0.055;
    return (c * 255).round().clamp(0, 255).toInt();
  }));

  // arah cahaya ternormalisasi (dihitung ulang saat preset berubah)
  static double _kx = 0, _ky = 0, _kz = 1, _fx = 0, _fy = 0, _fz = 1, _hx = 0, _hy = 0, _hz = 1;
  static bool _ready = false;

  static void _prepare() {
    final ProLightingPreset p = Pro3DRenderSettings.preset;
    double l = math.sqrt(p.keyX * p.keyX + p.keyY * p.keyY + p.keyZ * p.keyZ);
    _kx = p.keyX / l;
    _ky = p.keyY / l;
    _kz = p.keyZ / l;
    l = math.sqrt(p.fillX * p.fillX + p.fillY * p.fillY + p.fillZ * p.fillZ);
    _fx = p.fillX / l;
    _fy = p.fillY / l;
    _fz = p.fillZ / l;
    // half-vector key + view(0,0,1)
    final double hx = _kx, hy = _ky, hz = _kz + 1;
    l = math.sqrt(hx * hx + hy * hy + hz * hz);
    _hx = hx / l;
    _hy = hy / l;
    _hz = hz / l;
    _ready = true;
  }

  /// Kompresi sorotan yang menjaga rona & saturasi: hanya kanal terbesar yang dipakai
  /// menentukan faktor, lalu ketiga kanal diskalakan sama. Di bawah 0,8 linear tidak diubah.
  static double _knee(double m) {
    const double k = 0.8;
    if (m <= k) return m;
    return k + (1 - k) * (1 - math.exp(-(m - k) / (1 - k)));
  }

  static int _encode(double linear) {
    final int i = (linear * (_lutSize - 1)).round();
    return _toSrgb[i < 0 ? 0 : (i >= _lutSize ? _lutSize - 1 : i)];
  }

  /// Menghitung warna RGB (tanpa alfa) untuk satu verteks.
  /// [nx, ny, nz]: normal di ruang pandang (tidak harus ternormalisasi; dua sisi otomatis).
  /// [r, g, b]: warna dasar sRGB 0..255. Untuk mesh bertekstur kirim 255,255,255 dan [textured] = true.
  static int shade(double nx, double ny, double nz, int r, int g, int b, {bool textured = false, int selBoost = 0}) {
    if (!_ready) _prepare();
    final ProLightingPreset p = Pro3DRenderSettings.preset;
    final double len = math.sqrt(nx * nx + ny * ny + nz * nz);
    if (len > 1e-9) {
      nx /= len;
      ny /= len;
      nz /= len;
    }
    if (nz < 0) {
      nx = -nx;
      ny = -ny;
      nz = -nz;
    }

    // diffuse terbungkus (wrap) untuk key & fill
    final double w = p.wrap;
    double dk = (nx * _kx + ny * _ky + nz * _kz + w) / (1 + w);
    if (dk < 0) dk = 0;
    double df = (nx * _fx + ny * _fy + nz * _fz + w) / (1 + w);
    if (df < 0) df = 0;

    // ambien hemisfer: ny < 0 menghadap ke atas (langit)
    final double t = 0.5 - 0.5 * ny;
    final double ar = (p.groundR + (p.skyR - p.groundR) * t) * p.ambient;
    final double ag = (p.groundG + (p.skyG - p.groundG) * t) * p.ambient;
    final double ab = (p.groundB + (p.skyB - p.groundB) * t) * p.ambient;

    final double kI = dk * p.keyIntensity, fI = df * p.fillIntensity;
    final double lr = ar + kI * p.keyR + fI * p.fillR;
    final double lg = ag + kI * p.keyG + fI * p.fillG;
    final double lb = ab + kI * p.keyB + fI * p.fillB;

    // Fresnel (Schlick) & spekular Blinn-Phong
    final double ndv = nz; // view = (0,0,1)
    final double f1 = 1 - ndv;
    final double f2 = f1 * f1;
    final double fres = 0.04 + 0.96 * f2 * f2 * f1;
    double spec = 0;
    if (p.specular > 0 && dk > 0) {
      double nh = nx * _hx + ny * _hy + nz * _hz;
      if (nh > 0) {
        // Shading per-verteks (Gouraud) tidak bisa menampilkan sorotan yang sangat tajam tanpa
        // terlihat "pecah" per segitiga → eksponen efektif dibatasi (8–16) dan dinormalisasi.
        double s = nh * nh; // ^2
        s *= s; // ^4
        s *= s; // ^8
        double nEff = 8;
        if (p.shininess >= 64) {
          s *= s; // ^16
          nEff = 16;
        }
        spec = s * p.specular * 0.72 * (0.3 + fres * 1.6) * (nEff + 8) / 24.0;
        if (textured) spec *= 0.45;
      }
    }
    final double rim = p.rim * f2 * f1 * (0.55 + 0.45 * t);

    final double alr = textured ? 1.0 : _toLinear[r];
    final double alg = textured ? 1.0 : _toLinear[g];
    final double alb = textured ? 1.0 : _toLinear[b];
    final double ex = p.exposure * Pro3DRenderSettings.brightness;
    double orr = (alr * lr + spec * p.keyR + rim * 0.75) * ex;
    double org = (alg * lg + spec * p.keyG + rim * 0.85) * ex;
    double orb = (alb * lb + spec * p.keyB + rim * 1.0) * ex;
    if (textured) {
      // untuk tekstur: hasil = faktor cahaya yang dikalikan GPU dengan warna tekstur
      orr *= 0.9;
      org *= 0.9;
      orb *= 0.9;
    }
    if (orr < 0) orr = 0;
    if (org < 0) org = 0;
    if (orb < 0) orb = 0;
    final double mx = math.max(orr, math.max(org, orb));
    if (mx > 0.8) {
      final double f = _knee(mx) / mx;
      orr *= f;
      org *= f;
      orb *= f;
    }
    int rr = _encode(orr) + selBoost;
    int gg = _encode(org) + selBoost;
    int bb = _encode(orb) + selBoost;
    if (rr > 255) rr = 255;
    if (gg > 255) gg = 255;
    if (bb > 255) bb = 255;
    return (rr << 16) | (gg << 8) | bb;
  }

  /// Bayangan kontak lembut (elips) di bawah objek 3D.
  static void paintContactShadow(Canvas canvas, Offset center, double radius, {double opacity = 0.34}) {
    if (!Pro3DRenderSettings.contactShadow || radius <= 4) return;
    final Offset c = center + Offset(0, radius * 0.86);
    final Rect oval = Rect.fromCenter(center: c, width: radius * 1.7, height: radius * 0.34);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(1.0, oval.height / oval.width);
    canvas.drawCircle(
      Offset.zero,
      oval.width / 2,
      Paint()..shader = ui.Gradient.radial(Offset.zero, oval.width / 2, [Colors.black.withOpacity(opacity), Colors.black.withOpacity(opacity * 0.45), Colors.black.withOpacity(0)], const [0.0, 0.45, 1.0]),
    );
    canvas.restore();
  }

  /// Pendar atmosfer di belakang bola bumi.
  static void paintAtmosphereBack(Canvas canvas, Offset center, double r) {
    if (!Pro3DRenderSettings.atmosphere || r <= 4) return;
    canvas.drawCircle(
      center,
      r * 1.16,
      Paint()..shader = ui.Gradient.radial(center, r * 1.16, [const Color(0x0038BDF8), const Color(0x0038BDF8), const Color(0x8C7DD3FC), const Color(0x2238BDF8), const Color(0x0038BDF8)], const [0.0, 0.84, 0.88, 0.95, 1.0]),
    );
  }

  /// Garis tepi atmosfer tipis di depan bola bumi (efek "limb").
  static void paintAtmosphereFront(Canvas canvas, Offset center, double r) {
    if (!Pro3DRenderSettings.atmosphere || r <= 4) return;
    canvas.drawCircle(
      center,
      r * 1.005,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.03
        ..shader = ui.Gradient.radial(center - Offset(r * 0.35, r * 0.35), r * 1.6, [const Color(0x66E0F2FE), const Color(0x3338BDF8), const Color(0x080EA5E9)], const [0.0, 0.5, 1.0]),
    );
  }
}
