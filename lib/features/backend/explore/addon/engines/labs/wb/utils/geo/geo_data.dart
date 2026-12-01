// ============================================================================
// GEO DATA — pemuat GeoJSON, proyeksi peta, preset wilayah & tekstur bola bumi
// ----------------------------------------------------------------------------
// Data garis pantai/batas negara TIDAK dibundel di kode. Taruh file berikut di
// folder assets/maps/ (lihat INTEGRASI.md untuk tautan unduh resmi):
//
//   assets/maps/world_countries.geojson   Natural Earth Admin-0 Countries (1:50m disarankan)
//   assets/maps/indonesia_provinces.geojson  Batas provinsi Indonesia (geoBoundaries ADM1, opsional)
//   assets/maps/earth_daymap.jpg          Tekstur Bumi ekuirektangular 2:1 (NASA Blue Marble, opsional)
//
// Semua file opsional: bila tidak ada, peta menampilkan pesan dan bola bumi
// tetap memakai pewarnaan prosedural lama.
// ============================================================================

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;

class GeoAssets {
  static const String worldCountries = 'assets/maps/world_countries.geojson';
  static const String indonesiaProvinces = 'assets/maps/indonesia_provinces.geojson';
  static const String earthDayTexture = 'assets/maps/earth_daymap.jpg';
}

// ----------------------------------------------------------------------------
// MODEL FITUR
// ----------------------------------------------------------------------------
class GeoFeature {
  final String name; // nama tampilan (Indonesia bila tersedia)
  final String nameEn;
  final String iso;
  final String continent;
  final String subregion;
  final double population;

  /// [PRO] Kelompok kekuasaan (GeoJSON sejarah: SUBJECTO / PARTOF), mis. koloni → negara induk.
  final String group;

  /// polygons[i] = cincin-cincin (0 = luar, sisanya lubang). Tiap cincin: [lon0, lat0, lon1, lat1, ...]
  final List<List<Float32List>> polygons;
  final List<Float32List> lines;
  final double minLon, minLat, maxLon, maxLat;
  final double labelLon, labelLat;
  final double areaDeg2; // luas kasar dalam derajat² (untuk prioritas label)

  GeoFeature({
    required this.name,
    required this.nameEn,
    required this.iso,
    required this.continent,
    required this.subregion,
    required this.population,
    required this.polygons,
    required this.lines,
    required this.minLon,
    required this.minLat,
    required this.maxLon,
    required this.maxLat,
    required this.labelLon,
    required this.labelLat,
    required this.areaDeg2,
    this.group = '',
  });

  bool matches(String query) {
    final String q = query.toLowerCase().trim();
    return name.toLowerCase().contains(q) || nameEn.toLowerCase().contains(q) || iso.toLowerCase() == q;
  }

  /// Uji titik-dalam-poligon (lon/lat) — dipakai untuk ketuk-sorot negara.
  bool containsLonLat(double lon, double lat) {
    if (lon < minLon || lon > maxLon || lat < minLat || lat > maxLat) return false;
    for (final List<Float32List> poly in polygons) {
      bool inside = false;
      for (int r = 0; r < poly.length; r++) {
        if (_ringContains(poly[r], lon, lat)) inside = !inside;
      }
      if (inside) return true;
    }
    return false;
  }

  static bool _ringContains(Float32List ring, double x, double y) {
    bool c = false;
    final int n = ring.length ~/ 2;
    for (int i = 0, j = n - 1; i < n; j = i++) {
      final double xi = ring[i * 2], yi = ring[i * 2 + 1];
      final double xj = ring[j * 2], yj = ring[j * 2 + 1];
      if (((yi > y) != (yj > y)) && (x < (xj - xi) * (y - yi) / ((yj - yi) == 0 ? 1e-12 : (yj - yi)) + xi)) c = !c;
    }
    return c;
  }
}

class GeoDataset {
  final String source;
  final List<GeoFeature> features;
  GeoDataset(this.source, this.features);

  GeoFeature? byName(String name) {
    final String q = name.toLowerCase();
    for (final GeoFeature f in features) {
      if (f.name.toLowerCase() == q || f.nameEn.toLowerCase() == q || f.iso.toLowerCase() == q) return f;
    }
    return null;
  }

  GeoFeature? hitTest(double lon, double lat) {
    for (final GeoFeature f in features) {
      if (f.containsLonLat(lon, lat)) return f;
    }
    return null;
  }
}

// ----------------------------------------------------------------------------
// PARSER GEOJSON (dijalankan di isolate lewat compute)
// ----------------------------------------------------------------------------
String _pickName(Map<String, dynamic> p) {
  for (final String k in const ['NAME_ID', 'name_id', 'NAMA', 'Propinsi', 'PROVINSI', 'provinsi', 'shapeName', 'NAME_1', 'NAME', 'name', 'ADMIN', 'admin', 'NAME_LONG']) {
    final dynamic v = p[k];
    if (v is String && v.trim().isNotEmpty) return v.trim();
  }
  return '';
}

String _pickIso(Map<String, dynamic> props) {
  // Natural Earth: ISO_A3 bernilai "-99" untuk Prancis, Norwegia, Kosovo → pakai ADM0_A3
  for (final String k in const ['ISO_A3', 'ADM0_A3', 'iso_a3', 'adm0_a3', 'shapeISO', 'GID_0']) {
    final Object? v = props[k];
    if (v == null) continue;
    final String s = v.toString().trim();
    if (s.isEmpty || s == '-99') continue;
    return s.toUpperCase();
  }
  return '';
}

String _pickNameEn(Map<String, dynamic> p) {
  for (final String k in const ['NAME_EN', 'NAME', 'name', 'ADMIN', 'shapeName', 'NAME_1']) {
    final dynamic v = p[k];
    if (v is String && v.trim().isNotEmpty) return v.trim();
  }
  return '';
}

double _ringAreaDeg(Float32List r) {
  double a = 0;
  final int n = r.length ~/ 2;
  for (int i = 0, j = n - 1; i < n; j = i++) {
    a += (r[j * 2] - r[i * 2]) * (r[j * 2 + 1] + r[i * 2 + 1]);
  }
  return (a / 2).abs();
}

Float32List _ringFromCoords(List<dynamic> coords) {
  final Float32List out = Float32List(coords.length * 2);
  for (int i = 0; i < coords.length; i++) {
    final List<dynamic> c = coords[i] as List<dynamic>;
    out[i * 2] = (c[0] as num).toDouble();
    out[i * 2 + 1] = (c[1] as num).toDouble();
  }
  return out;
}

List<GeoFeature> parseGeoJsonFeatures(String text) {
  final dynamic root = jsonDecode(text);
  final List<dynamic> feats;
  if (root is Map<String, dynamic> && root['type'] == 'FeatureCollection') {
    feats = (root['features'] as List<dynamic>? ?? const <dynamic>[]);
  } else if (root is Map<String, dynamic> && root['type'] == 'Feature') {
    feats = <dynamic>[root];
  } else {
    return <GeoFeature>[];
  }
  final List<GeoFeature> out = <GeoFeature>[];
  for (final dynamic f in feats) {
    if (f is! Map<String, dynamic>) continue;
    final Map<String, dynamic> props = (f['properties'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final Map<String, dynamic>? geom = f['geometry'] as Map<String, dynamic>?;
    if (geom == null) continue;
    final String type = (geom['type'] ?? '').toString();
    final dynamic coords = geom['coordinates'];
    final List<List<Float32List>> polys = <List<Float32List>>[];
    final List<Float32List> lines = <Float32List>[];
    if (type == 'Polygon') {
      polys.add((coords as List<dynamic>).map((r) => _ringFromCoords(r as List<dynamic>)).toList());
    } else if (type == 'MultiPolygon') {
      for (final dynamic p in coords as List<dynamic>) {
        polys.add((p as List<dynamic>).map((r) => _ringFromCoords(r as List<dynamic>)).toList());
      }
    } else if (type == 'LineString') {
      lines.add(_ringFromCoords(coords as List<dynamic>));
    } else if (type == 'MultiLineString') {
      for (final dynamic l in coords as List<dynamic>) {
        lines.add(_ringFromCoords(l as List<dynamic>));
      }
    } else {
      continue;
    }
    double minLon = 999, minLat = 999, maxLon = -999, maxLat = -999;
    double bestArea = -1, area = 0;
    double lblLon = 0, lblLat = 0;
    void scan(Float32List r) {
      for (int i = 0; i < r.length; i += 2) {
        final double lo = r[i], la = r[i + 1];
        if (lo < minLon) minLon = lo;
        if (lo > maxLon) maxLon = lo;
        if (la < minLat) minLat = la;
        if (la > maxLat) maxLat = la;
      }
    }

    for (final List<Float32List> p in polys) {
      if (p.isEmpty) continue;
      for (final Float32List r in p) {
        scan(r);
      }
      final double a = _ringAreaDeg(p.first);
      area += a;
      if (a > bestArea) {
        bestArea = a;
        // titik label: rata-rata berbobot sederhana dari cincin terbesar
        double sx = 0, sy = 0;
        final int n = p.first.length ~/ 2;
        for (int i = 0; i < n; i++) {
          sx += p.first[i * 2];
          sy += p.first[i * 2 + 1];
        }
        lblLon = n > 0 ? sx / n : 0;
        lblLat = n > 0 ? sy / n : 0;
      }
    }
    for (final Float32List l in lines) {
      scan(l);
    }
    // Natural Earth v5 menyediakan titik label resmi
    if (props['LABEL_X'] is num && props['LABEL_Y'] is num) {
      lblLon = (props['LABEL_X'] as num).toDouble();
      lblLat = (props['LABEL_Y'] as num).toDouble();
    }
    out.add(GeoFeature(
      name: _pickName(props),
      nameEn: _pickNameEn(props),
      iso: _pickIso(props),
      continent: (props['CONTINENT'] ?? props['continent'] ?? '').toString(),
      subregion: (props['SUBREGION'] ?? props['subregion'] ?? '').toString(),
      population: (props['POP_EST'] is num) ? (props['POP_EST'] as num).toDouble() : 0,
      polygons: polys,
      lines: lines,
      minLon: minLon,
      minLat: minLat,
      maxLon: maxLon,
      maxLat: maxLat,
      labelLon: lblLon,
      labelLat: lblLat,
      areaDeg2: area,
      group: (props['SUBJECTO'] ?? props['PARTOF'] ?? '').toString(),
    ));
  }
  out.sort((a, b) => b.areaDeg2.compareTo(a.areaDeg2));
  return out;
}

// ----------------------------------------------------------------------------
// REPOSITORI (cache + status ketersediaan aset)
// ----------------------------------------------------------------------------
class GeoRepository {
  GeoRepository._();
  static final GeoRepository instance = GeoRepository._();

  final Map<String, GeoDataset?> _cache = <String, GeoDataset?>{};
  final Map<String, Future<GeoDataset?>> _pending = <String, Future<GeoDataset?>>{};

  /// [SKULHUB] sumber aset di luar bundle aplikasi (Firebase Storage `lab_assets/`).
  /// Mengembalikan null bila tidak ada → jatuh ke rootBundle.
  static Future<Uint8List?> Function(String path)? externalBytes;

  GeoDataset? cached(String path) => _cache[path];
  bool isLoaded(String path) => _cache.containsKey(path) && _cache[path] != null;
  bool isMissing(String path) => _cache.containsKey(path) && _cache[path] == null;

  static bool _optional(String path) => path.contains('maps/history/');

  /// Lupakan hasil sebelumnya agar [load] berikutnya mengambil ulang.
  void forget(String path) => _cache.remove(path);

  Future<GeoDataset?> load(String path) {
    if (_cache.containsKey(path)) return Future<GeoDataset?>.value(_cache[path]);
    return _pending.putIfAbsent(path, () async {
      try {
        final Uint8List? ext = await GeoRepository.externalBytes?.call(path);
        // Peta sejarah per tahun bersifat opsional & tidak dibundel di aplikasi:
        // bila tidak ada di Storage, jangan minta ke bundle (di web memicu 404 di konsol).
        if (ext == null && _optional(path)) {
          _cache[path] = null;
          return null;
        }
        final String text = ext != null ? utf8.decode(ext, allowMalformed: true) : await rootBundle.loadString(path, cache: false);
        final List<GeoFeature> feats = await compute(parseGeoJsonFeatures, text);
        final GeoDataset ds = GeoDataset(path, feats);
        _cache[path] = ds;
        return ds;
      } catch (e) {
        debugPrint('[GeoRepository] aset "$path" tidak tersedia: $e');
        // jangan dikunci: unduhan yang gagal (mis. koneksi putus) boleh dicoba lagi
        if (_optional(path)) _cache[path] = null;
        return null;
      } finally {
        _pending.remove(path);
      }
    });
  }

  /// Muat GeoJSON dari teks (mis. file yang dipilih guru lewat file picker).
  Future<GeoDataset> loadFromString(String id, String text) async {
    final List<GeoFeature> feats = await compute(parseGeoJsonFeatures, text);
    final GeoDataset ds = GeoDataset(id, feats);
    _cache[id] = ds;
    return ds;
  }
}

// ----------------------------------------------------------------------------
// PROYEKSI
// ----------------------------------------------------------------------------
enum GeoProjectionKind { equirectangular, mercator, naturalEarth, equalEarth, orthographic }

extension GeoProjectionKindInfo on GeoProjectionKind {
  static const Map<GeoProjectionKind, String> _labels = {
    GeoProjectionKind.equirectangular: 'Ekuirektangular',
    GeoProjectionKind.mercator: 'Mercator',
    GeoProjectionKind.naturalEarth: 'Natural Earth',
    GeoProjectionKind.equalEarth: 'Equal Earth (luas sama)',
    GeoProjectionKind.orthographic: 'Bola (Ortografis)',
  };
  String get label => _labels[this] ?? name;
}

/// Proyeksi mentah: lon/lat derajat -> (x, y) satuan bebas, y ke UTARA.
class GeoProjection {
  final GeoProjectionKind kind;
  final double centerLon; // meridian tengah
  final double centerLat; // hanya ortografis
  late final double _sinLat0 = math.sin(centerLat * math.pi / 180);
  late final double _cosLat0 = math.cos(centerLat * math.pi / 180);

  GeoProjection(this.kind, {this.centerLon = 0, this.centerLat = 0});

  static const double _d2r = math.pi / 180;
  static const double _a1 = 1.340264, _a2 = -0.081106, _a3 = 0.000893, _a4 = 0.003796;
  static final double _m = math.sqrt(3) / 2;

  double _wrap(double lon) {
    double l = lon - centerLon;
    while (l > 180) {
      l -= 360;
    }
    while (l < -180) {
      l += 360;
    }
    return l;
  }

  /// Nilai cos(c) jarak sudut dari pusat (ortografis). < 0 berarti di belakang bola.
  double visibility(double lon, double lat) {
    if (kind != GeoProjectionKind.orthographic) return 1;
    final double phi = lat * _d2r, lam = (lon - centerLon) * _d2r;
    return _sinLat0 * math.sin(phi) + _cosLat0 * math.cos(phi) * math.cos(lam);
  }

  Offset project(double lon, double lat) {
    if (kind == GeoProjectionKind.mercator) {
      final double la = lat.clamp(-85.0, 85.0).toDouble() * _d2r;
      return Offset(_wrap(lon) * _d2r, math.log(math.tan(math.pi / 4 + la / 2)));
    }
    if (kind == GeoProjectionKind.naturalEarth) {
      final double lam = _wrap(lon) * _d2r, phi = lat * _d2r;
      final double phi2 = phi * phi, phi4 = phi2 * phi2;
      return Offset(lam * (0.8707 - 0.131979 * phi2 + phi4 * (-0.013791 + phi4 * (0.003971 * phi2 - 0.001529 * phi4))), phi * (1.007226 + phi2 * (0.015085 + phi4 * (-0.044475 + 0.028874 * phi2 - 0.005916 * phi4))));
    }
    if (kind == GeoProjectionKind.equalEarth) {
      final double lam = _wrap(lon) * _d2r, phi = lat * _d2r;
      final double l = math.asin(_m * math.sin(phi)), l2 = l * l, l6 = l2 * l2 * l2;
      return Offset(lam * math.cos(l) / (_m * (_a1 + 3 * _a2 * l2 + l6 * (7 * _a3 + 9 * _a4 * l2))), l * (_a1 + _a2 * l2 + l6 * (_a3 + _a4 * l2)));
    }
    if (kind == GeoProjectionKind.orthographic) {
      final double phi = lat * _d2r, lam = (lon - centerLon) * _d2r;
      final double cp = math.cos(phi);
      return Offset(cp * math.sin(lam), _cosLat0 * math.sin(phi) - _sinLat0 * cp * math.cos(lam));
    }
    // ekuirektangular
    return Offset(_wrap(lon) * _d2r, lat * _d2r);
  }
}

/// Transformasi lengkap: proyeksi + skala + translasi ke piksel dalam kotak [w × h].
class GeoViewport {
  final GeoProjection projection;
  final double scale;
  final double tx;
  final double ty;
  final double width;
  final double height;
  GeoViewport(this.projection, this.scale, this.tx, this.ty, this.width, this.height);

  Offset toPx(double lon, double lat) {
    final Offset p = projection.project(lon, lat);
    return Offset(p.dx * scale + tx, -p.dy * scale + ty);
  }

  /// Sesuaikan agar kotak lon/lat [b] mengisi area [w × h] dengan margin.
  static GeoViewport fit(GeoProjection proj, GeoRegion b, double w, double h, {double margin = 18}) {
    double minX = double.infinity, maxX = -double.infinity, minY = double.infinity, maxY = -double.infinity;
    if (proj.kind == GeoProjectionKind.orthographic) {
      minX = -1;
      maxX = 1;
      minY = -1;
      maxY = 1;
    } else {
      const int n = 24;
      for (int i = 0; i <= n; i++) {
        for (int j = 0; j <= n; j++) {
          final double lon = b.minLon + (b.maxLon - b.minLon) * i / n;
          final double lat = b.minLat + (b.maxLat - b.minLat) * j / n;
          final Offset p = proj.project(lon, lat);
          if (p.dx < minX) minX = p.dx;
          if (p.dx > maxX) maxX = p.dx;
          if (p.dy < minY) minY = p.dy;
          if (p.dy > maxY) maxY = p.dy;
        }
      }
    }
    final double sx = (w - margin * 2) / (maxX - minX);
    final double sy = (h - margin * 2) / (maxY - minY);
    final double s = math.min(sx, sy);
    final double cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
    return GeoViewport(proj, s, w / 2 - cx * s, h / 2 + cy * s, w, h);
  }

  /// Rasio aspek (lebar/tinggi) proyeksi wilayah — untuk menentukan ukuran elemen.
  static double aspect(GeoProjection proj, GeoRegion b) {
    if (proj.kind == GeoProjectionKind.orthographic) return 1;
    final GeoViewport v = fit(proj, b, 1000, 1000, margin: 0);
    final Offset a = v.toPx(b.minLon, b.minLat);
    final Offset c = v.toPx(b.maxLon, b.maxLat);
    double minX = math.min(a.dx, c.dx), maxX = math.max(a.dx, c.dx);
    double minY = math.min(a.dy, c.dy), maxY = math.max(a.dy, c.dy);
    for (int i = 0; i <= 16; i++) {
      final double lon = b.minLon + (b.maxLon - b.minLon) * i / 16;
      for (final double lat in [b.minLat, b.maxLat, (b.minLat + b.maxLat) / 2]) {
        final Offset p = v.toPx(lon, lat);
        minX = math.min(minX, p.dx);
        maxX = math.max(maxX, p.dx);
        minY = math.min(minY, p.dy);
        maxY = math.max(maxY, p.dy);
      }
    }
    final double hgt = (maxY - minY).abs();
    return hgt < 1 ? 2 : ((maxX - minX).abs() / hgt);
  }

  /// km per piksel di sekitar titik (lon, lat) — untuk skala batang.
  double kmPerPx(double lon, double lat) {
    final double d = 0.5;
    final Offset a = toPx(lon - d, lat);
    final Offset b = toPx(lon + d, lat);
    final double px = (b - a).distance;
    if (px < 1e-6) return double.nan;
    return haversineKm(lat, lon - d, lat, lon + d) / px;
  }

  static double haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const double r = 6371.0088;
    final double p1 = lat1 * math.pi / 180, p2 = lat2 * math.pi / 180;
    final double dp = (lat2 - lat1) * math.pi / 180, dl = (lon2 - lon1) * math.pi / 180;
    final double h = math.sin(dp / 2) * math.sin(dp / 2) + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) * math.sin(dl / 2);
    return 2 * r * math.asin(math.min(1.0, math.sqrt(h)));
  }
}

// ----------------------------------------------------------------------------
// PRESET WILAYAH
// ----------------------------------------------------------------------------
class GeoRegion {
  final String id;
  final String name;
  final double minLon, minLat, maxLon, maxLat;
  final GeoProjectionKind preferred;
  const GeoRegion(this.id, this.name, this.minLon, this.minLat, this.maxLon, this.maxLat, {this.preferred = GeoProjectionKind.equirectangular});
  double get centerLon => (minLon + maxLon) / 2;
  double get centerLat => (minLat + maxLat) / 2;
}

class GeoRegions {
  static const List<GeoRegion> all = [
    GeoRegion('world', 'Dunia', -180, -58, 180, 84, preferred: GeoProjectionKind.naturalEarth),
    GeoRegion('indonesia', 'Indonesia', 94.5, -11.5, 141.5, 6.5),
    GeoRegion('asean', 'Asia Tenggara (ASEAN)', 91, -12, 142, 29),
    GeoRegion('asia', 'Asia', 25, -12, 150, 62, preferred: GeoProjectionKind.equalEarth),
    GeoRegion('europe', 'Eropa', -25, 34, 45, 72),
    GeoRegion('africa', 'Afrika', -20, -36, 55, 38, preferred: GeoProjectionKind.equalEarth),
    GeoRegion('n_america', 'Amerika Utara', -170, 7, -50, 75, preferred: GeoProjectionKind.equalEarth),
    GeoRegion('s_america', 'Amerika Selatan', -85, -56, -33, 14, preferred: GeoProjectionKind.equalEarth),
    GeoRegion('oceania', 'Australia & Oseania', 110, -48, 180, 0),
    GeoRegion('middle_east', 'Timur Tengah', 25, 10, 65, 42),
    GeoRegion('sumatra', 'Pulau Sumatra', 94.5, -6.5, 106.5, 6.5),
    GeoRegion('java', 'Pulau Jawa & Madura', 105, -9, 115, -5.4),
    GeoRegion('kalimantan', 'Pulau Kalimantan', 108, -4.5, 119.5, 7.5),
    GeoRegion('sulawesi', 'Pulau Sulawesi', 118.5, -6.5, 125.5, 2),
    GeoRegion('bali_nusra', 'Bali & Nusa Tenggara', 114, -11.2, 127.5, -7.5),
    GeoRegion('maluku_papua', 'Maluku & Papua', 124, -10, 141.5, 3),
    GeoRegion('globe_id', 'Bola Bumi (pusat Indonesia)', 70, -60, 170, 60, preferred: GeoProjectionKind.orthographic),
  ];

  static GeoRegion byId(String id) => all.firstWhere((r) => r.id == id, orElse: () => all.first);
}

// ----------------------------------------------------------------------------
// GARIS LINTANG ISTIMEWA
// ----------------------------------------------------------------------------
class GeoSpecialParallel {
  final String name;
  final double lat;
  const GeoSpecialParallel(this.name, this.lat);
  static const List<GeoSpecialParallel> all = [
    GeoSpecialParallel('Khatulistiwa', 0),
    GeoSpecialParallel('Garis Balik Utara', 23.436),
    GeoSpecialParallel('Garis Balik Selatan', -23.436),
    GeoSpecialParallel('Lingkar Kutub Utara', 66.563),
    GeoSpecialParallel('Lingkar Kutub Selatan', -66.563),
  ];
}

String formatLat(double lat) => lat == 0 ? '0°' : '${lat.abs().toStringAsFixed(lat == lat.roundToDouble() ? 0 : 1)}°${lat > 0 ? 'LU' : 'LS'}';
String formatLon(double lon) => (lon == 0 || lon.abs() == 180) ? '${lon.abs().toStringAsFixed(0)}°' : '${lon.abs().toStringAsFixed(lon == lon.roundToDouble() ? 0 : 1)}°${lon > 0 ? 'BT' : 'BB'}';

// ----------------------------------------------------------------------------
// TEKSTUR BOLA BUMI (untuk model 3D)
// ----------------------------------------------------------------------------
class EarthTextureService {
  EarthTextureService._();
  static final EarthTextureService instance = EarthTextureService._();

  ui.Image? texture;
  ui.ImageShader? shader;
  String sourceLabel = '';
  final List<VoidCallback> _listeners = <VoidCallback>[];
  bool _loading = false;

  void addListener(VoidCallback cb) => _listeners.add(cb);
  void removeListener(VoidCallback cb) => _listeners.remove(cb);

  static final Float64List _identity = Float64List.fromList(<double>[1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

  /// Muat tekstur: 1) foto satelit bila ada, 2) rasterisasi GeoJSON, 3) null.
  /// Batas negara TIDAK dibakar ke tekstur: batas & nama digambar sebagai vektor
  /// per era (lihat ProGlobeOverlay) sehingga ikut berubah saat slider waktu digeser.
  Future<ui.Image?> ensureLoaded({bool overlayBorders = false}) async {
    if (texture != null || _loading) return texture;
    _loading = true;
    try {
      ui.Image? img;
      GeoDataset? countries;
      try {
        final Uint8List? ext = await GeoRepository.externalBytes?.call(GeoAssets.earthDayTexture);
        final ByteData data = ext != null ? ByteData.sublistView(ext) : await rootBundle.load(GeoAssets.earthDayTexture);
        final ui.ImmutableBuffer buf = await ui.ImmutableBuffer.fromUint8List(data.buffer.asUint8List());
        final ui.ImageDescriptor desc = await ui.ImageDescriptor.encoded(buf);
        // batasi lebar 4096 px agar hemat memori (foto Blue Marble asli bisa 21.600 px)
        final int tw = math.min(desc.width, 4096);
        final ui.Codec codec = await desc.instantiateCodec(targetWidth: tw, targetHeight: (tw * desc.height / desc.width).round());
        img = (await codec.getNextFrame()).image;
        sourceLabel = 'Foto satelit';
      } catch (_) {
        img = null;
      }
      countries = await GeoRepository.instance.load(GeoAssets.worldCountries);
      if (img == null && countries != null) {
        img = await _rasterizeFromGeoJson(countries, 2048, 1024);
        sourceLabel = 'Natural Earth (vektor)';
      } else if (img != null && countries != null && overlayBorders) {
        img = await _overlayBorders(img, countries);
        sourceLabel = 'Foto satelit + batas negara';
      }
      if (img != null) {
        texture = img;
        shader = ui.ImageShader(img, TileMode.clamp, TileMode.clamp, _identity, filterQuality: FilterQuality.medium);
        for (final VoidCallback cb in List<VoidCallback>.from(_listeners)) {
          cb();
        }
      }
      return img;
    } finally {
      _loading = false;
    }
  }

  static Offset _eq(double lon, double lat, double w, double h) => Offset((lon + 180) / 360 * w, (90 - lat) / 180 * h);

  static Path _pathFor(GeoFeature f, double w, double h) {
    final Path p = Path()..fillType = PathFillType.evenOdd;
    for (final List<Float32List> poly in f.polygons) {
      for (final Float32List r in poly) {
        for (int i = 0; i < r.length; i += 2) {
          final Offset o = _eq(r[i], r[i + 1], w, h);
          if (i == 0) {
            p.moveTo(o.dx, o.dy);
          } else {
            p.lineTo(o.dx, o.dy);
          }
        }
        p.close();
      }
    }
    return p;
  }

  Future<ui.Image> _rasterizeFromGeoJson(GeoDataset ds, int w, int h) async {
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Canvas c = Canvas(rec);
    final Rect r = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    // samudra: lebih gelap di lintang tinggi
    c.drawRect(r, Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, const [Color(0xFF0B2A55), Color(0xFF1162A6), Color(0xFF1677C2), Color(0xFF1162A6), Color(0xFF0B2A55)], const [0.0, 0.3, 0.5, 0.7, 1.0]));
    // daratan dengan gradasi lintang (tundra–hutan–sabana–hutan hujan)
    final Paint land = Paint()
      ..shader = ui.Gradient.linear(
        r.topCenter,
        r.bottomCenter,
        const [Color(0xFFF1F5F9), Color(0xFFCBD5C0), Color(0xFF5E7F3E), Color(0xFF7A8F45), Color(0xFFB49B62), Color(0xFF2F7A2E), Color(0xFF1F6B2A), Color(0xFF2F7A2E), Color(0xFFB49B62), Color(0xFF6C8A43), Color(0xFFE2E8F0), Color(0xFFF8FAFC)],
        const [0.0, 0.12, 0.25, 0.32, 0.36, 0.44, 0.5, 0.56, 0.64, 0.72, 0.84, 1.0],
      );
    final Paint coast = Paint()
      ..color = const Color(0x99D9F99D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    // garis pantai dulu, lalu daratan menutupi bagian garis di perbatasan darat
    final List<Path> paths = <Path>[for (final GeoFeature f in ds.features) _pathFor(f, w.toDouble(), h.toDouble())];
    for (final Path p in paths) {
      c.drawPath(p, coast);
    }
    for (final Path p in paths) {
      c.drawPath(p, land);
    }
    // garis batas politik sengaja tidak digambar (tekstur netral untuk semua era)
    return rec.endRecording().toImage(w, h);
  }

  Future<ui.Image> _overlayBorders(ui.Image base, GeoDataset ds) async {
    final int w = base.width, h = base.height;
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Canvas c = Canvas(rec);
    c.drawImage(base, Offset.zero, Paint());
    final Paint border = Paint()
      ..color = const Color(0x8CFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, w / 3000);
    for (final GeoFeature f in ds.features) {
      c.drawPath(_pathFor(f, w.toDouble(), h.toDouble()), border);
    }
    final ui.Image out = await rec.endRecording().toImage(w, h);
    return out;
  }
}
