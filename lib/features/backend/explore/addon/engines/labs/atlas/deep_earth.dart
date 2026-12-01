// ============================================================================
// BUMI PURBA — tekstur zaman geologi untuk globe sejarah.
//  • Lempeng benua: rotasi kuaternion per titik kunci (rekonstruksi PERKIRAAN,
//    dirancang dari kecocokan klasik Bullard dkk. + Rodinia/Gondwana skematis).
//  • Zaman: lautan magma (Hadean), kraton purba (Arkean), Rodinia, Bumi Bola
//    Salju, Gondwana → Pangea → benua kini, zaman es & Paparan Sunda/Sahul.
//  • Lava & awan dibuat prosedural sekali (isolate) lalu disimpan sebagai gambar.
// ============================================================================

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../wb/utils/geo/earth_timeline.dart';
import '../wb/utils/geo/geo_data.dart';

// ---------------------------------------------------------------------------
// LEMPENG
// ---------------------------------------------------------------------------
class DeepPlates {
  // Koordinat lempeng: x = cos φ·cos λ, y = cos φ·sin λ, z = sin φ.
  // Kuaternion [w, x, y, z]: rotasi dari posisi kini ke posisi pada `times` (juta tahun lalu).
  static const List<double> times = [0, 10, 20, 25, 30, 40, 50, 55, 66, 80, 100, 120, 130, 150, 165, 185, 200, 250, 330, 540, 750, 1100];
  static const Map<String, List<List<double>>> quats = {
    'AFR': [
      [1.00000, 0.00000, 0.00000, 0.00000],
      [0.99992, -0.01159, 0.00223, -0.00408],
      [0.99969, -0.02317, 0.00446, -0.00817],
      [0.99951, -0.02897, 0.00557, -0.01021],
      [0.99930, -0.03476, 0.00668, -0.01225],
      [0.99868, -0.04762, 0.00916, -0.01678],
      [0.99787, -0.06047, 0.01163, -0.02131],
      [0.99740, -0.06690, 0.01286, -0.02358],
      [0.99618, -0.08102, 0.01558, -0.02855],
      [0.99418, -0.10001, 0.01923, -0.03525],
      [0.99058, -0.12707, 0.02443, -0.04478],
      [0.98685, -0.14999, 0.02884, -0.05286],
      [0.98476, -0.16141, 0.03103, -0.05689],
      [0.98011, -0.18418, 0.03541, -0.06491],
      [0.97702, -0.19779, 0.03803, -0.06971],
      [0.97257, -0.21587, 0.04150, -0.07608],
      [0.96897, -0.22937, 0.04410, -0.08083],
      [0.95347, -0.27936, 0.07091, -0.08843],
      [0.95347, -0.27936, 0.07091, -0.08843],
      [0.82016, -0.55013, 0.14791, 0.05316],
      [0.81962, 0.37218, 0.43320, -0.04508],
      [0.81962, 0.37218, 0.43320, -0.04508],
    ],
    'NAM': [
      [1.00000, 0.00000, 0.00000, 0.00000],
      [0.99948, 0.00306, -0.00080, 0.03222],
      [0.99790, 0.00628, -0.00089, 0.06440],
      [0.99673, 0.00795, -0.00067, 0.08046],
      [0.99529, 0.00968, -0.00027, 0.09649],
      [0.99116, 0.01371, 0.00125, 0.13197],
      [0.98575, 0.01803, 0.00361, 0.16719],
      [0.98257, 0.02031, 0.00510, 0.18469],
      [0.97447, 0.02563, 0.00909, 0.22285],
      [0.96532, 0.02712, 0.01617, 0.25916],
      [0.94988, 0.03046, 0.02843, 0.30983],
      [0.93242, 0.03725, 0.04082, 0.35713],
      [0.92278, 0.04115, 0.04767, 0.38016],
      [0.90171, 0.05001, 0.06257, 0.42485],
      [0.88676, 0.05726, 0.07232, 0.45293],
      [0.86537, 0.06785, 0.08610, 0.48901],
      [0.86838, 0.05753, 0.09487, 0.48333],
      [0.87306, 0.02906, 0.14337, 0.46515],
      [0.87306, 0.02906, 0.14337, 0.46515],
      [0.89330, 0.01767, 0.42854, 0.13435],
      [0.57493, -0.34949, 0.71906, -0.17401],
      [0.57493, -0.34949, 0.71906, -0.17401],
    ],
    'SAM': [
      [1.00000, 0.00000, 0.00000, 0.00000],
      [0.99973, 0.00895, -0.00973, 0.01904],
      [0.99893, 0.01791, -0.01908, 0.03825],
      [0.99832, 0.02239, -0.02361, 0.04791],
      [0.99758, 0.02688, -0.02805, 0.05761],
      [0.99567, 0.03546, -0.03676, 0.07764],
      [0.99321, 0.04409, -0.04501, 0.09779],
      [0.99177, 0.04842, -0.04895, 0.10790],
      [0.98813, 0.05800, -0.05721, 0.13021],
      [0.98144, 0.07359, -0.06869, 0.16321],
      [0.96935, 0.09619, -0.08304, 0.21027],
      [0.94927, 0.13162, -0.10040, 0.26737],
      [0.93739, 0.14943, -0.10809, 0.29545],
      [0.94345, 0.12810, -0.09825, 0.28954],
      [0.94681, 0.11525, -0.09232, 0.28591],
      [0.95095, 0.09809, -0.08438, 0.28097],
      [0.95381, 0.08520, -0.07840, 0.27719],
      [0.96216, 0.04424, -0.03781, 0.26619],
      [0.96216, 0.04424, -0.03781, 0.26619],
      [0.89152, -0.18284, 0.18474, 0.37099],
      [0.54386, 0.59095, -0.56072, -0.20147],
      [0.54386, 0.59095, -0.56072, -0.20147],
    ],
    'EUR': [
      [1.00000, 0.00000, 0.00000, 0.00000],
      [0.99959, 0.00172, -0.00140, -0.02855],
      [0.99836, 0.00363, -0.00178, -0.05708],
      [0.99744, 0.00461, -0.00157, -0.07134],
      [0.99631, 0.00560, -0.00111, -0.08559],
      [0.99396, 0.00789, 0.00087, -0.10943],
      [0.99102, 0.00996, 0.00408, -0.13327],
      [0.98932, 0.01086, 0.00614, -0.14520],
      [0.99414, 0.01480, 0.01139, -0.10647],
      [0.99734, 0.01412, 0.01834, -0.06911],
      [0.99931, 0.01361, 0.03069, -0.01610],
      [0.99829, 0.01631, 0.04433, 0.03437],
      [0.99673, 0.01794, 0.05194, 0.05932],
      [0.99148, 0.02180, 0.06866, 0.10851],
      [0.98658, 0.02571, 0.08009, 0.13997],
      [0.97822, 0.03154, 0.09637, 0.18111],
      [0.97918, 0.01889, 0.10134, 0.17487],
      [0.97767, -0.02393, 0.13805, 0.15663],
      [0.97767, -0.02393, 0.13805, 0.15663],
      [0.74298, -0.37856, 0.19617, 0.51594],
      [0.88578, 0.18521, 0.40787, 0.12141],
      [0.88578, 0.18521, 0.40787, 0.12141],
    ],
    'ARA': [
      [1.00000, 0.00000, 0.00000, 0.00000],
      [0.99940, -0.03000, -0.00563, -0.01617],
      [0.99761, -0.06007, -0.01139, -0.03206],
      [0.99627, -0.07513, -0.01431, -0.03989],
      [0.99575, -0.08097, -0.01328, -0.04176],
      [0.99446, -0.09395, -0.01099, -0.04590],
      [0.99297, -0.10691, -0.00869, -0.05003],
      [0.99216, -0.11338, -0.00754, -0.05210],
      [0.99020, -0.12760, -0.00501, -0.05663],
      [0.98719, -0.14671, -0.00160, -0.06271],
      [0.98217, -0.17390, 0.00328, -0.07136],
      [0.97723, -0.19690, 0.00742, -0.07866],
      [0.97454, -0.20836, 0.00949, -0.08229],
      [0.96869, -0.23116, 0.01362, -0.08951],
      [0.96489, -0.24478, 0.01610, -0.09382],
      [0.95949, -0.26285, 0.01940, -0.09954],
      [0.95519, -0.27634, 0.02186, -0.10379],
      [0.93771, -0.32650, 0.04775, -0.10870],
      [0.93771, -0.32650, 0.04775, -0.10870],
      [0.79803, -0.59028, 0.11246, 0.04552],
      [0.95898, -0.18461, 0.20801, -0.05491],
      [0.95898, -0.18461, 0.20801, -0.05491],
    ],
    'MAD': [
      [1.00000, 0.00000, 0.00000, 0.00000],
      [0.99992, -0.01159, 0.00223, -0.00408],
      [0.99969, -0.02317, 0.00446, -0.00817],
      [0.99951, -0.02897, 0.00557, -0.01021],
      [0.99930, -0.03476, 0.00668, -0.01225],
      [0.99868, -0.04762, 0.00916, -0.01678],
      [0.99787, -0.06047, 0.01163, -0.02131],
      [0.99740, -0.06690, 0.01286, -0.02358],
      [0.99618, -0.08102, 0.01558, -0.02855],
      [0.99418, -0.10001, 0.01923, -0.03525],
      [0.99058, -0.12707, 0.02443, -0.04478],
      [0.98685, -0.14999, 0.02884, -0.05286],
      [0.98919, -0.12348, 0.03623, -0.07030],
      [0.99071, -0.07010, 0.04900, -0.10570],
      [0.98872, -0.00719, 0.05843, -0.13771],
      [0.98728, -0.02563, 0.05944, -0.14520],
      [0.98594, -0.03945, 0.06018, -0.15078],
      [0.97860, -0.09245, 0.08155, -0.16478],
      [0.97860, -0.09245, 0.08155, -0.16478],
      [0.90355, -0.39362, 0.16294, -0.04601],
      [0.99866, 0.03682, -0.02316, 0.02787],
      [0.99866, 0.03682, -0.02316, 0.02787],
    ],
    'IND': [
      [1.00000, 0.00000, 0.00000, 0.00000],
      [0.99975, -0.02142, -0.00022, -0.00707],
      [0.99898, -0.04286, -0.00042, -0.01405],
      [0.99841, -0.05359, -0.00052, -0.01749],
      [0.99771, -0.06431, -0.00062, -0.02091],
      [0.99581, -0.08705, -0.00055, -0.02809],
      [0.99333, -0.10978, -0.00048, -0.03514],
      [0.98402, -0.16979, -0.01244, -0.05210],
      [0.94936, -0.29931, -0.03849, -0.08746],
      [0.91076, -0.39386, -0.05404, -0.11163],
      [0.83801, -0.52155, -0.07549, -0.14150],
      [0.79404, -0.58245, -0.08191, -0.15341],
      [0.77032, -0.61173, -0.08504, -0.15864],
      [0.75499, -0.63079, -0.08026, -0.16019],
      [0.74556, -0.64204, -0.07737, -0.16107],
      [0.73273, -0.65681, -0.07349, -0.16219],
      [0.72292, -0.66772, -0.07056, -0.16298],
      [0.68814, -0.70842, -0.04929, -0.14890],
      [0.68814, -0.70842, -0.04929, -0.14890],
      [0.47574, -0.87448, -0.07280, 0.06044],
      [-0.56176, -0.77090, -0.20881, 0.21574],
      [-0.56176, -0.77090, -0.20881, 0.21574],
    ],
    'ANT': [
      [1.00000, 0.00000, 0.00000, 0.00000],
      [0.99995, -0.00897, -0.00094, -0.00406],
      [0.99980, -0.01797, -0.00189, -0.00806],
      [0.99969, -0.02247, -0.00238, -0.01003],
      [0.99956, -0.02698, -0.00287, -0.01199],
      [0.99927, -0.03345, -0.00841, -0.01612],
      [0.99890, -0.03998, -0.01400, -0.02007],
      [0.99868, -0.04327, -0.01682, -0.02198],
      [0.99812, -0.05056, -0.02304, -0.02602],
      [0.99725, -0.05738, -0.03548, -0.03078],
      [0.99562, -0.06740, -0.05339, -0.03665],
      [0.99349, -0.06121, -0.08814, -0.03826],
      [0.99196, -0.05825, -0.10552, -0.03844],
      [0.98801, -0.05254, -0.14022, -0.03753],
      [0.98551, -0.05222, -0.15711, -0.03686],
      [0.98467, -0.07164, -0.15391, -0.04019],
      [0.98377, -0.08618, -0.15147, -0.04268],
      [0.98157, -0.13852, -0.12377, -0.04487],
      [0.98157, -0.13852, -0.12377, -0.04487],
      [0.90907, -0.39544, -0.00209, 0.13118],
      [0.72568, -0.47837, -0.47839, -0.12524],
      [0.72568, -0.47837, -0.47839, -0.12524],
    ],
    'AUS': [
      [1.00000, 0.00000, 0.00000, 0.00000],
      [0.99829, -0.04247, -0.02177, -0.03371],
      [0.99317, -0.08492, -0.04376, -0.06693],
      [0.98934, -0.10609, -0.05482, -0.08333],
      [0.98466, -0.12718, -0.06592, -0.09957],
      [0.96290, -0.19197, -0.10876, -0.15541],
      [0.93188, -0.25466, -0.15076, -0.20982],
      [0.91299, -0.28503, -0.17133, -0.23634],
      [0.90885, -0.29094, -0.17764, -0.24040],
      [0.90344, -0.29508, -0.18943, -0.24667],
      [0.89546, -0.30100, -0.20663, -0.25466],
      [0.88937, -0.28736, -0.23696, -0.26515],
      [0.88599, -0.28045, -0.25224, -0.26970],
      [0.87864, -0.26644, -0.28296, -0.27737],
      [0.87397, -0.26173, -0.29841, -0.28039],
      [0.86818, -0.28083, -0.29873, -0.27958],
      [0.86360, -0.29508, -0.29889, -0.27890],
      [0.85243, -0.34972, -0.28364, -0.26571],
      [0.85243, -0.34972, -0.28364, -0.26571],
      [0.77876, -0.57130, -0.25856, -0.01690],
      [0.15241, -0.22555, 0.26025, 0.92638],
      [0.15241, -0.22555, 0.26025, 0.92638],
    ],
  };

  static const List<String> order = ['AFR', 'NAM', 'SAM', 'EUR', 'ARA', 'MAD', 'IND', 'ANT', 'AUS'];
  static const int pac = 9; // pulau Pasifik: tetap

  /// Lempeng dari titik pusat sebuah daratan (aturan geografis sederhana).
  static int plateOf(double lat, double lon) {
    int i(String k) => order.indexOf(k);
    if (lat < -60) return i('ANT');
    if (lon < -100 && lon > -170 && lat < 12) return pac;
    if (lon > -170 && lon < -30) return (lat > 12.5 || (lon < -77.5 && lat > 7)) ? i('NAM') : i('SAM');
    if (lat > 12 && lat < 32 && lon > 34.8 && lon < 60 && (lon > 41 || (lat > 19 && lon > 36.5) || lat > 27.5)) return i('ARA');
    if (lon > -26 && lon < 52 && lat > -37 && lat < 37.6 && (lat < 33.5 || (lon < 12 && lat < 36.5))) {
      if (lon > 43 && lon < 51 && lat > -26.5 && lat < -11) return i('MAD');
      return i('AFR');
    }
    if (lon > 66 && lon < 93 && lat > 5 && lat < 30.5) return i('IND');
    if (lat > 5 && lat < 10.5 && lon > 79 && lon < 82.5) return i('IND');
    if (lon > 110 && lat < -9) return i('AUS');
    if (lon > 130.5 && lat > -11 && lat < 0) return i('AUS');
    return i('EUR');
  }

  /// Matriks rotasi 3×3 (baris-mayor) tiap lempeng pada [ma]; indeks 9 = identitas.
  static Float64List matricesAt(double ma) {
    final Float64List out = Float64List(10 * 9);
    final double t = ma.clamp(0.0, times.last);
    int k = 0;
    while (k < times.length - 2 && times[k + 1] < t) {
      k++;
    }
    final double span = times[k + 1] - times[k];
    final double f = span <= 0 ? 0 : ((t - times[k]) / span).clamp(0.0, 1.0);
    for (int p = 0; p < 10; p++) {
      List<double> q;
      if (p == pac) {
        q = const [1, 0, 0, 0];
      } else {
        final List<List<double>> qs = quats[order[p]]!;
        q = _slerp(qs[k], qs[k + 1], f);
      }
      _toMat(q, out, p * 9);
    }
    return out;
  }

  static List<double> _slerp(List<double> a, List<double> b, double t) {
    double d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3];
    List<double> bb = b;
    if (d < 0) {
      bb = [-b[0], -b[1], -b[2], -b[3]];
      d = -d;
    }
    List<double> q;
    if (d > 0.9995) {
      q = [for (int i = 0; i < 4; i++) a[i] + (bb[i] - a[i]) * t];
    } else {
      final double th = math.acos(d), s = math.sin(th);
      final double wa = math.sin((1 - t) * th) / s, wb = math.sin(t * th) / s;
      q = [for (int i = 0; i < 4; i++) a[i] * wa + bb[i] * wb];
    }
    final double n = math.sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]);
    return [for (final double v in q) v / n];
  }

  static void _toMat(List<double> q, Float64List m, int o) {
    final double w = q[0], x = q[1], y = q[2], z = q[3];
    m[o] = 1 - 2 * (y * y + z * z);
    m[o + 1] = 2 * (x * y - z * w);
    m[o + 2] = 2 * (x * z + y * w);
    m[o + 3] = 2 * (x * y + z * w);
    m[o + 4] = 1 - 2 * (x * x + z * z);
    m[o + 5] = 2 * (y * z - x * w);
    m[o + 6] = 2 * (x * z - y * w);
    m[o + 7] = 2 * (y * z + x * w);
    m[o + 8] = 1 - 2 * (x * x + y * y);
  }

  /// Posisi titik kini (lat, lon) pada lempeng [plate] menurut matriks [m].
  static (double, double) move(Float64List m, int plate, double lat, double lon) {
    final double la = lat * math.pi / 180, lo = lon * math.pi / 180;
    final double x = math.cos(la) * math.cos(lo), y = math.cos(la) * math.sin(lo), z = math.sin(la);
    final int o = plate * 9;
    final double X = m[o] * x + m[o + 1] * y + m[o + 2] * z;
    final double Y = m[o + 3] * x + m[o + 4] * y + m[o + 5] * z;
    final double Z = m[o + 6] * x + m[o + 7] * y + m[o + 8] * z;
    return (math.asin(Z.clamp(-1.0, 1.0)) * 180 / math.pi, math.atan2(Y, X) * 180 / math.pi);
  }
}

// ---------------------------------------------------------------------------
// DARATAN (dari peta negara kini) → siap diputar per lempeng
// ---------------------------------------------------------------------------
class DeepPoly {
  final int plate;
  final List<Float32List> rings; // xyz satuan
  final List<Float32List> ll; // [lon, lat, …] (posisi kini)
  DeepPoly(this.plate, this.rings, this.ll);
}

class DeepLand {
  final List<DeepPoly> polys;
  DeepLand._(this.polys);

  factory DeepLand.from(GeoDataset ds) {
    final List<DeepPoly> out = <DeepPoly>[];
    for (final GeoFeature f in ds.features) {
      for (final List<Float32List> poly in f.polygons) {
        if (poly.isEmpty || poly.first.length < 6) continue;
        // pusat cincin luar → lempeng
        double sx = 0, sy = 0, sz = 0;
        final Float32List o = poly.first;
        for (int i = 0; i + 1 < o.length; i += 2) {
          final double la = o[i + 1] * math.pi / 180, lo = o[i] * math.pi / 180;
          sx += math.cos(la) * math.cos(lo);
          sy += math.cos(la) * math.sin(lo);
          sz += math.sin(la);
        }
        final double clat = math.atan2(sz, math.sqrt(sx * sx + sy * sy)) * 180 / math.pi, clon = math.atan2(sy, sx) * 180 / math.pi;
        final List<Float32List> rings = <Float32List>[], lls = <Float32List>[];
        for (final Float32List r in poly) {
          final List<double> v = <double>[], ll = <double>[];
          double pLat = 1e9, pLon = 1e9;
          for (int i = 0; i + 1 < r.length; i += 2) {
            final double lat = r[i + 1];
            if (lat.abs() > 89.9) continue; // tepi kutub buatan → ditutup ulang setelah diputar
            // buang titik yang terlalu rapat (±0,15°) → 5–10× lebih sedikit titik
            if ((lat - pLat).abs() + (r[i] - pLon).abs() * math.cos(lat * math.pi / 180) < 0.15 && i + 3 < r.length) continue;
            pLat = lat;
            pLon = r[i];
            ll
              ..add(r[i])
              ..add(lat);
            final double la = lat * math.pi / 180, lo = r[i] * math.pi / 180;
            v
              ..add(math.cos(la) * math.cos(lo))
              ..add(math.cos(la) * math.sin(lo))
              ..add(math.sin(la));
          }
          if (v.length >= 9) {
            rings.add(Float32List.fromList(v));
            lls.add(Float32List.fromList(ll));
          }
        }
        if (rings.isNotEmpty) out.add(DeepPoly(DeepPlates.plateOf(clat, clon), rings, lls));
      }
    }
    return DeepLand._(out);
  }

  /// Jalur daratan pada peta datar w×h setelah diputar menurut [m].
  Path path(Float64List m, double w, double h) {
    final Path p = Path(); // nonZero: tumpang-tindih antar-lempeng tetap terisi
    final double sx = w / 360, sy = h / 180;
    for (final DeepPoly poly in polys) {
      final int o = poly.plate * 9;
      for (final Float32List r in poly.rings) {
        final int n = r.length ~/ 3;
        final Float64List lon = Float64List(n), lat = Float64List(n);
        for (int i = 0; i < n; i++) {
          final double x = r[i * 3], y = r[i * 3 + 1], z = r[i * 3 + 2];
          final double X = m[o] * x + m[o + 1] * y + m[o + 2] * z;
          final double Y = m[o + 3] * x + m[o + 4] * y + m[o + 5] * z;
          final double Z = m[o + 6] * x + m[o + 7] * y + m[o + 8] * z;
          lat[i] = math.asin(Z.clamp(-1.0, 1.0)) * 180 / math.pi;
          double L = math.atan2(Y, X) * 180 / math.pi;
          if (i > 0) {
            while (L - lon[i - 1] > 180) {
              L -= 360;
            }
            while (L - lon[i - 1] < -180) {
              L += 360;
            }
          }
          lon[i] = L;
        }
        // cincin yang mengelilingi kutub → tutup lewat kutub
        final double lo0 = lon[0], lo1 = lon[n - 1];
        final bool polar = (lo1 - lo0).abs() > 300;
        double mn = 1e9, mx = -1e9, sLat = 0;
        for (int i = 0; i < n; i++) {
          mn = math.min(mn, lon[i]);
          mx = math.max(mx, lon[i]);
          sLat += lat[i];
        }
        final double pole = sLat < 0 ? -90 : 90;
        void add(double shift) {
          p.moveTo((lon[0] + shift + 180) * sx, (90 - lat[0]) * sy);
          for (int i = 1; i < n; i++) {
            p.lineTo((lon[i] + shift + 180) * sx, (90 - lat[i]) * sy);
          }
          if (polar) {
            p.lineTo((lo1 + shift + 180) * sx, (90 - pole) * sy);
            p.lineTo((lo0 + shift + 180) * sx, (90 - pole) * sy);
          }
          p.close();
        }

        add(0);
        if (mn < -180) add(360);
        if (mx > 180) add(-360);
        if (polar) {
          // pita kutub bisa melebar 2×360 → isi sisi lainnya juga
          if (mn > -180) add(-360);
          if (mx < 180) add(360);
        }
      }
    }
    return p;
  }
}

// ---------------------------------------------------------------------------
// KEADAAN ZAMAN
// ---------------------------------------------------------------------------
class DeepLook {
  final double ma, lava, archean, snowball, barren, ice, sea;
  const DeepLook(this.ma, this.lava, this.archean, this.snowball, this.barren, this.ice, this.sea);

  static DeepLook of(double year) {
    final EarthLook l = EarthTimeline.lookOf(year);
    final double ma = year < 0 ? -year / 1e6 : 0;
    final double arch = ma >= 2500 ? ((ma - 2500) / 1500).clamp(0.0, 1.0) : 0.0;
    final double lava = ma >= 4400 ? 1.0 : l.lava;
    return DeepLook(ma, lava, arch, l.snowball, l.barren, l.iceAge, l.seaLevel);
  }

  /// Kunci terkuantisasi — tekstur hanya dibuat ulang bila kunci berubah.
  int get key {
    final double q = ma < 3
        ? (ma * 10).roundToDouble() / 10
        : ma < 70
        ? ma.roundToDouble()
        : ma < 340
        ? (ma / 4).roundToDouble() * 4
        : ma < 1400
        ? (ma / 20).roundToDouble() * 20
        : (ma / 100).roundToDouble() * 100;
    return Object.hash(q, (lava * 24).round(), (archean * 20).round(), (snowball * 20).round(), (barren * 10).round(), (ice * 20).round());
  }

  double get driftMa => math.min(ma, 1100);
  bool get hasLand => lava < 0.995;
}

// ---------------------------------------------------------------------------
// GAMBAR PROSEDURAL (isolate): lava & awan
// ---------------------------------------------------------------------------
Uint8List deepLavaPixels(List<int> a) {
  final int w = a[0], h = a[1];
  final math.Random rnd = math.Random(a[2]);
  const int n = 380, bl = 18, bo = 36;
  final Float64List sx = Float64List(n), sy = Float64List(n), sz = Float64List(n), heat = Float64List(n);
  final List<List<int>> grid = List<List<int>>.generate(bl * bo, (_) => <int>[]);
  for (int i = 0; i < n; i++) {
    final double z = rnd.nextDouble() * 2 - 1, t = rnd.nextDouble() * math.pi * 2, r = math.sqrt(1 - z * z);
    sx[i] = r * math.cos(t);
    sy[i] = r * math.sin(t);
    sz[i] = z;
    heat[i] = rnd.nextDouble();
    final int gl = ((math.asin(z) / math.pi + 0.5) * bl).floor().clamp(0, bl - 1);
    final int go = ((t / (math.pi * 2)) * bo).floor() % bo;
    grid[gl * bo + go].add(i);
  }
  final Uint8List px = Uint8List(w * h * 4);
  for (int yy = 0; yy < h; yy++) {
    final double lat = math.pi / 2 - (yy + 0.5) / h * math.pi;
    final double cl = math.cos(lat), z = math.sin(lat);
    final int gl = ((lat / math.pi + 0.5) * bl).floor().clamp(0, bl - 1);
    final int span = gl <= 1 || gl >= bl - 2 ? bo ~/ 2 : (gl <= 3 || gl >= bl - 4 ? 4 : 2);
    for (int xx = 0; xx < w; xx++) {
      final double lon = (xx + 0.5) / w * math.pi * 2 - math.pi;
      final double x = cl * math.cos(lon), y = cl * math.sin(lon);
      final double t = lon < 0 ? lon + math.pi * 2 : lon;
      final int go = ((t / (math.pi * 2)) * bo).floor() % bo;
      double d1 = 9, d2 = 9;
      int i1 = 0;
      for (int dl = -1; dl <= 1; dl++) {
        final int l = gl + dl;
        if (l < 0 || l >= bl) continue;
        for (int dk = -span; dk <= span; dk++) {
          final List<int> cell = grid[l * bo + ((go + dk) % bo + bo) % bo];
          for (final int i in cell) {
            final double dx = x - sx[i], dy = y - sy[i], dz = z - sz[i];
            final double d = dx * dx + dy * dy + dz * dz;
            if (d < d1) {
              d2 = d1;
              d1 = d;
              i1 = i;
            } else if (d < d2) {
              d2 = d;
            }
          }
        }
      }
      final double gap = math.sqrt(d2) - math.sqrt(d1);
      final double crack = math.exp(-gap / 0.02);
      final double hot = heat[i1];
      final double lake = hot > 0.86 ? (hot - 0.86) / 0.14 : 0.0;
      final double g = math.min(1.0, crack + lake * 0.55);
      final double base = 0.55 + 0.45 * hot;
      final int o = (yy * w + xx) * 4;
      px[o] = (30 * base + 225 * math.min(1.0, g * 1.5)).round().clamp(0, 255);
      px[o + 1] = (16 * base + (30 + 190 * g * g) * g).round().clamp(0, 255);
      px[o + 2] = (12 * base + 50 * g * g * g * g).round().clamp(0, 255);
      px[o + 3] = 255;
    }
  }
  return px;
}

/// Awan: noise fbm 3D di permukaan bola (tanpa sambungan), abu-abu tak transparan
/// untuk digambar dengan BlendMode.screen.
Uint8List deepCloudPixels(List<int> a) {
  final int w = a[0], h = a[1], seed = a[2];
  int hash(int x, int y, int z) {
    int k = (x * 374761393 + y * 668265263 + z * 1274126177 + seed * 974711) & 0x7fffffff;
    k = ((k ^ (k >> 13)) * 1274126177) & 0x7fffffff;
    return k ^ (k >> 16);
  }

  double vn(double x, double y, double z) {
    final int xi = x.floor(), yi = y.floor(), zi = z.floor();
    final double fx = x - xi, fy = y - yi, fz = z - zi;
    final double ux = fx * fx * (3 - 2 * fx), uy = fy * fy * (3 - 2 * fy), uz = fz * fz * (3 - 2 * fz);
    double c(int i, int j, int k) => (hash(xi + i, yi + j, zi + k) & 1023) / 1023.0;
    final double x00 = c(0, 0, 0) + (c(1, 0, 0) - c(0, 0, 0)) * ux;
    final double x10 = c(0, 1, 0) + (c(1, 1, 0) - c(0, 1, 0)) * ux;
    final double x01 = c(0, 0, 1) + (c(1, 0, 1) - c(0, 0, 1)) * ux;
    final double x11 = c(0, 1, 1) + (c(1, 1, 1) - c(0, 1, 1)) * ux;
    final double y0 = x00 + (x10 - x00) * uy, y1 = x01 + (x11 - x01) * uy;
    return y0 + (y1 - y0) * uz;
  }

  final Uint8List px = Uint8List(w * h * 4);
  for (int yy = 0; yy < h; yy++) {
    final double lat = math.pi / 2 - (yy + 0.5) / h * math.pi;
    final double cl = math.cos(lat), z = math.sin(lat);
    final double band = 0.55 + 0.30 * math.cos(lat * 2 * 2).abs() + 0.15 * math.exp(-math.pow(lat / 0.12, 2).toDouble());
    for (int xx = 0; xx < w; xx++) {
      final double lon = (xx + 0.5) / w * math.pi * 2 - math.pi;
      double x = cl * math.cos(lon), y = cl * math.sin(lon), zz = z;
      // pusaran ringan agar awan tampak "mengalir"
      final double warp = vn(x * 1.6 + 7, y * 1.6, zz * 1.6) - 0.5;
      x += warp * 0.35;
      y -= warp * 0.25;
      double f = 0, amp = 0.55, fr = 3.4;
      for (int o = 0; o < 5; o++) {
        f += vn(x * fr + 11, y * fr + 3, zz * fr + 5) * amp;
        fr *= 2.05;
        amp *= 0.5;
      }
      double d = ((f + (band - 0.75) * 0.3 - 0.53) / 0.15).clamp(0.0, 1.0);
      d = d * d * (3 - 2 * d);
      final int v = (d * 215).round();
      final int o = (yy * w + xx) * 4;
      px[o] = v;
      px[o + 1] = v;
      px[o + 2] = v;
      px[o + 3] = 255;
    }
  }
  return px;
}

Future<ui.Image> deepImageFrom(Uint8List px, int w, int h) {
  final Completer<ui.Image> c = Completer<ui.Image>();
  ui.decodeImageFromPixels(px, w, h, ui.PixelFormat.rgba8888, c.complete);
  return c.future;
}
