// ============================================================================
// PRO GLOBE OVERLAY — batas & nama wilayah per era di atas bola Bumi 3D
// ----------------------------------------------------------------------------
// • Era modern  : semua negara (Natural Earth) — garis batas + nama negara yang
//                 menyesuaikan zoom & tidak saling tumpuk; Indonesia disorot.
// • Era sejarah : wilayah kekaisaran/kerajaan dibentuk dari gabungan poligon
//                 negara modern (garis pantai realistis) + kotak potong lintang/
//                 bujur, lalu diberi label nama & periode.
// • Spanduk era : "1293 – 1500 M · Kemaharajaan Majapahit …" di atas bola.
// Semua titik diproyeksikan dengan satu matriks dunia per frame (cepat).
// ============================================================================

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../utils/geo/earth_timeline.dart';
import '../../../utils/geo/geo_data.dart';

/// Anggota wilayah: kode ISO-3 negara modern, opsional dipotong kotak [minLon,minLat,maxLon,maxLat].
class _Member {
  final String iso;
  final List<double>? box;
  const _Member(this.iso, [this.box]);
}

_Member _m(String spec) {
  final int at = spec.indexOf('@');
  if (at < 0) return _Member(spec);
  final List<double> b = spec.substring(at + 1).split(',').map((e) => double.parse(e)).toList();
  return _Member(spec.substring(0, at), b);
}

class ProGlobeOverlay {
  /// Perkiraan wilayah tiap entitas sejarah (id dari Dynamic3DLoader.getEarthHistoricalEmpires).
  static const Map<String, List<String>> territories = {
    'emp_rome': ['ITA', 'ESP', 'PRT', 'FRA', 'BEL', 'CHE', 'AUT', 'SVN', 'HRV', 'BIH', 'SRB', 'MNE', 'ALB', 'MKD', 'GRC', 'BGR', 'ROU', 'TUR', 'CYP', 'SYR', 'LBN', 'ISR', 'PSE', 'JOR', 'EGY@24,22,37,32', 'TUN', 'LBY@9,29,25,33.5', 'DZA@-2,34,9,37.5', 'MAR@-7,33,-1,36', 'GBR@-6,50,2,55.5'],
    'emp_han': ['CHN@73,18,128,43', 'VNM@102,16,110,23.5', 'PRK'],
    'emp_maurya': ['IND@68,12,92,35', 'PAK', 'BGD', 'NPL', 'AFG@60,30,72,37'],
    'emp_nusantara_awal': ['IDN@95,-9,120,6'],
    'emp_sriwijaya': ['IDN@95,-9,116,6', 'MYS@99,0,105,7', 'SGP', 'THA@97,5,103,12'],
    'emp_abbasid': ['IRQ', 'SYR', 'IRN', 'EGY', 'JOR', 'LBN', 'ISR', 'PSE', 'KWT', 'SAU@35,16,52,32', 'YEM', 'TUN', 'LBY@9,29,25,33.5', 'TKM', 'UZB', 'AFG', 'PAK@60,24,72,30'],
    'emp_tang_song': ['CHN@97,18,125,42'],
    'emp_majapahit': ['IDN', 'TLS', 'MYS', 'SGP', 'BRN'],
    'emp_mongol': ['MNG', 'CHN', 'KAZ', 'RUS@37,42,120,62', 'IRN', 'IRQ', 'AFG', 'TKM', 'UZB', 'KGZ', 'TJK', 'KOR', 'PRK', 'UKR', 'GEO', 'ARM', 'AZE'],
    'emp_ottoman': ['TUR', 'GRC', 'BGR', 'MKD', 'ALB', 'SRB', 'BIH', 'MNE'],
    'emp_kesultanan_nusantara': ['IDN@95,-11,131,6', 'BRN', 'MYS@99,0,105,7'],
    'emp_ottoman_peak': ['TUR', 'GRC', 'BGR', 'MKD', 'ALB', 'SRB', 'BIH', 'MNE', 'HUN', 'ROU', 'MDA', 'UKR@29,44,38,47', 'SYR', 'LBN', 'ISR', 'PSE', 'JOR', 'IRQ', 'KWT', 'EGY', 'LBY@9,25,25,33.5', 'TUN', 'DZA@-2,32,9,37.5', 'SAU@34,16,45,32', 'YEM', 'CYP', 'GEO@40,41,46,43.5'],
    'emp_mughal': ['IND@68,12,92,36', 'PAK', 'BGD', 'AFG@60,31,72,37'],
    'emp_qing': ['CHN', 'MNG', 'TWN'],
    'emp_hindia_belanda': ['IDN'],
    'emp_british': ['GBR', 'IRL', 'CAN', 'AUS', 'NZL', 'IND', 'PAK', 'BGD', 'MMR', 'LKA', 'MYS', 'SGP', 'ZAF', 'EGY', 'SDN', 'KEN', 'UGA', 'NGA', 'GHA', 'ZWE', 'ZMB', 'MWI', 'BWA'],
    'emp_russian': ['RUS', 'KAZ', 'UZB', 'TKM', 'KGZ', 'TJK', 'UKR', 'BLR', 'FIN', 'POL@17,50,24,55', 'LTU', 'LVA', 'EST', 'GEO', 'ARM', 'AZE', 'MDA'],
    'emp_proklamasi_ri': ['IDN'],
    'emp_allies_eurasia': ['USA', 'GBR', 'CAN', 'AUS', 'NZL', 'RUS', 'UKR', 'BLR', 'KAZ', 'CHN@73,18,112,48'],
    'emp_axis_42': ['DEU', 'ITA', 'JPN', 'AUT', 'CZE', 'POL', 'FRA@-5,43,8,51.5', 'KOR', 'PRK', 'TWN', 'PHL', 'IDN', 'MYS', 'SGP', 'MMR', 'THA', 'VNM', 'LAO', 'KHM', 'CHN@110,20,125,42'],
    'country_nkri': ['IDN'],
    'country_china': ['CHN'],
    'country_india': ['IND'],
    'country_eu': ['AUT', 'BEL', 'BGR', 'HRV', 'CYP', 'CZE', 'DNK', 'EST', 'FIN', 'FRA', 'DEU', 'GRC', 'HUN', 'IRL', 'ITA', 'LVA', 'LTU', 'LUX', 'MLT', 'NLD', 'POL', 'PRT', 'ROU', 'SVK', 'SVN', 'ESP', 'SWE'],
    'country_russia': ['RUS'],
    'country_mena': ['SAU', 'ARE', 'QAT', 'KWT', 'OMN', 'BHR', 'YEM'],
    'country_usa': ['USA'],
    'country_aus': ['AUS'],
  };

  static _GlobeGeo? _geo;
  static GeoDataset? _src;

  static _GlobeGeo? _ensure() {
    final GeoRepository repo = GeoRepository.instance;
    final GeoDataset? ds = repo.cached(GeoAssets.worldCountries);
    if (ds == null) {
      if (!repo.isMissing(GeoAssets.worldCountries)) repo.load(GeoAssets.worldCountries);
      return null;
    }
    if (!identical(ds, _src)) {
      _geo = _GlobeGeo.build(ds);
      _src = ds;
    }
    return _geo;
  }

  /// Kembalikan false bila data negara belum tersedia (pemanggil memakai overlay lama).
  ///
  /// [m] = storage Matrix4 (kolom-mayor) dari model→dunia; [origin] = posisi objek di kanvas.
  static bool paint(
    Canvas canvas, {
    required Float64List m,
    required Offset origin,
    required double canvasScale,
    required double timeline,
    required List<Map<String, dynamic>> empires,
    required String eraTitle,
    required String eraPeriod,
    double radius = 93.6,
    bool showTerritoryLabels = true,
  }) {
    final _GlobeGeo? geo = _ensure();
    final _Proj pj = _Proj(m, origin, radius);
    final double rPx = pj.r * canvasScale; // jari-jari bola di layar (px)
    final double year = EarthTimeline.yearOf(timeline);
    final EarthLook look = EarthTimeline.lookOf(year);
    _trackDrag(timeline);
    if (_dragging) showTerritoryLabels = false; // label dilewati saat slider digeser
    final bool modern = year >= 1991;

    if (year < -12000) {
      // [PRO] zaman geologi & zaman es: tanpa batas politik
      if (look.iceAge > 0.02) _paintIceAge(canvas, pj, canvasScale, look);
      _paintGeoLabels(canvas, pj, canvasScale, rPx, year);
      _paintEraBanner(canvas, pj, canvasScale, eraPeriod, eraTitle, false);
      return true;
    }
    if (geo == null) return false;
    final _Lod lod = rPx < 260 ? geo.coarse : geo.fine;

    if (look.ancientTint > 0.01) {
      canvas.drawCircle(pj.center, pj.r, Paint()..color = const Color(0xFFC8A46A).withOpacity(look.ancientTint * 0.42));
    }
    if (look.iceAge > 0.02) _paintIceAge(canvas, pj, canvasScale, look);
    if (modern) {
      _paintModern(canvas, geo, lod, pj, canvasScale, rPx);
    } else if (!_paintBasemaps(canvas, pj, canvasScale, rPx, year)) {
      _paintHistoric(canvas, geo, lod, pj, canvasScale, rPx, empires, showTerritoryLabels);
    }
    _paintEraBanner(canvas, pj, canvasScale, eraPeriod, eraTitle, modern);
    return true;
  }

  // --------------------------------------------------------------------------
  // [PRO] ZAMAN ES: lapisan es & paparan benua (muka laut turun)
  static List<Float32List>? _iceRings, _shelfRings;
  static void _paintIceAge(Canvas c, _Proj pj, double cs, EarthLook look) {
    _iceRings ??= [for (final List<double> r in EarthTimeline.iceSheets) _GlobeGeo._ring(Float32List.fromList(r), 0.5)];
    _shelfRings ??= [for (final List<double> r in EarthTimeline.exposedShelves) _GlobeGeo._ring(Float32List.fromList(r), 0.5)];
    final double shelfA = (-look.seaLevel / 120).clamp(0.0, 1.0);
    if (shelfA > 0.02) {
      final Path shelves = Path();
      for (final Float32List r in _shelfRings!) {
        pj.addClampedPolygon(shelves, r);
      }
      c.drawPath(shelves, Paint()..color = const Color(0xFF8D7B4F).withOpacity(0.75 * shelfA));
      c.drawPath(
        shelves,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.5, 0.8 / cs)
          ..color = const Color(0xFFFDE68A).withOpacity(0.5 * shelfA),
      );
    }
    final Path ice = Path();
    for (final Float32List r in _iceRings!) {
      pj.addClampedPolygon(ice, r);
    }
    c.drawPath(ice, Paint()..color = const Color(0xFFF8FAFC).withOpacity(0.86 * look.iceAge));
    // tudung es kutub meluas
    final double capLat = 72 - 14 * look.iceAge;
    final Path cap = pj.boxPath(-180, capLat, 180, 90);
    c.drawPath(cap, Paint()..color = const Color(0xFFE0F2FE).withOpacity(0.55 * look.iceAge));
  }

  static void _paintGeoLabels(Canvas c, _Proj pj, double cs, double rPx, double year) {
    final double fs = (rPx * 0.05).clamp(9.0, 16.0).toDouble() / cs;
    for (final List<Object> l in EarthTimeline.geoLabels(year)) {
      final List<double> u = _GlobeGeo.unit((l[1] as num).toDouble(), (l[2] as num).toDouble());
      final _P p = pj.point(u[0], u[1], u[2]);
      if (p.facing < 0.2) continue;
      final TextPainter tp = _tp(l[0] as String, fs, Colors.white, ((p.facing - 0.2) / 0.3).clamp(0.0, 1.0).toDouble(), 1.0);
      tp.paint(c, p.o - Offset(tp.width / 2, tp.height / 2));
    }
  }

  // --------------------------------------------------------------------------
  // [PRO] GEOJSON SEJARAH NYATA (assets/maps/history/world_<tahun>.geojson)
  static bool? _histAvailable; // null = belum dicek, false = tidak dipasang
  static final Map<int, _GlobeGeo> _histGeo = <int, _GlobeGeo>{}; // tahun → geometri siap gambar
  static final List<int> _histOrder = <int>[];
  static final Set<int> _histLoading = <int>{};

  /// Dipanggil saat overlay perlu digambar ulang (data selesai dimuat / slider berhenti).
  static void Function()? onNeedsRepaint;

  // [PRO] deteksi slider sedang digeser: selama digeser tidak memuat/membangun data baru,
  // tidak menggambar label, dan memakai geometri kasar → geser jauh lebih ringan.
  static double _lastTimeline = -1;
  static int _lastChangeMs = 0;
  static Timer? _idleTimer;
  static bool _dragging = false;

  static void _trackDrag(double timeline) {
    final int now = DateTime.now().millisecondsSinceEpoch;
    if ((timeline - _lastTimeline).abs() > 1e-9) {
      _lastTimeline = timeline;
      _lastChangeMs = now;
      _idleTimer?.cancel();
      _idleTimer = Timer(const Duration(milliseconds: 260), () {
        _dragging = false;
        onNeedsRepaint?.call();
      });
    }
    _dragging = now - _lastChangeMs < 240;
  }

  /// Apakah GeoJSON sejarah terpasang (untuk petunjuk di UI).
  static bool? get historicalBasemapsInstalled => _histAvailable;

  /// Muat & bangun snapshot di latar (hanya saat slider diam).
  static void _request(int y) {
    if (_histAvailable == false || _histGeo.containsKey(y) || _histLoading.contains(y)) return;
    final String path = EarthTimeline.snapshotPath(y);
    final GeoRepository repo = GeoRepository.instance;
    if (repo.isMissing(path)) return;
    _histLoading.add(y);
    final GeoDataset? cached = repo.cached(path);
    final Future<GeoDataset?> fut = cached != null ? Future<GeoDataset?>.value(cached) : repo.load(path);
    fut
        .then((GeoDataset? ds) {
          _histLoading.remove(y);
          if (ds == null) {
            _histAvailable ??= false;
            return;
          }
          _histAvailable = true;
          // beri satu frame jeda agar UI tetap responsif sebelum membangun geometri
          Future<void>.delayed(const Duration(milliseconds: 16), () {
            _histGeo[y] = _GlobeGeo.build(ds);
            _histOrder.remove(y);
            _histOrder.add(y);
            while (_histOrder.length > 10) {
              _histGeo.remove(_histOrder.removeAt(0));
            }
            onNeedsRepaint?.call();
          });
        })
        .catchError((Object _) {
          _histLoading.remove(y);
        });
  }

  /// Snapshot terdekat yang sudah siap (dipakai saat slider digeser).
  static (int, _GlobeGeo)? _nearestBuilt(double year) {
    (int, _GlobeGeo)? best;
    double bd = double.infinity;
    _histGeo.forEach((int y, _GlobeGeo g) {
      final double d = (y - year).abs();
      if (d < bd) {
        bd = d;
        best = (y, g);
      }
    });
    return best;
  }

  static Color _nameColor(String name) {
    int h = 0;
    for (final int cu in name.codeUnits) {
      h = (h * 31 + cu) & 0x7fffffff;
    }
    return HSVColor.fromAHSV(1, (h % 360).toDouble(), 0.55, 0.85).toColor();
  }

  static bool _paintBasemaps(Canvas c, _Proj pj, double cs, double rPx, double year) {
    if (_histAvailable == false) return false;
    final (int, int, double) sn = EarthTimeline.snapshotsFor(year);
    _GlobeGeo? a = _histGeo[sn.$1];
    _GlobeGeo? b = sn.$2 == sn.$1 ? a : _histGeo[sn.$2];
    double f = sn.$3;
    if (!_dragging) {
      _request(sn.$1);
      if (sn.$2 != sn.$1) _request(sn.$2);
    }
    if (a == null || b == null) {
      // belum siap: pakai snapshot terdekat yang sudah ada (tanpa pudar-silang)
      final (int, _GlobeGeo)? near = _nearestBuilt(year);
      if (near == null) return false; // gambar wilayah bawaan sementara
      a = near.$2;
      b = near.$2;
      f = 0;
    }
    final bool labelsOk = !_dragging;
    void layer(_GlobeGeo g, double alpha, bool labels) {
      if (alpha < 0.02) return;
      final _Lod lod = (rPx < 260 || _dragging) ? g.coarse : g.fine;
      final Path edges = Path();
      final Map<String, Path> fills = <String, Path>{}; // satu drawPath per warna (lebih sedikit panggilan gambar)
      for (int fi = 0; fi < g.features.length; fi++) {
        final _GFeature ft = g.features[fi];
        if (!pj.maybeVisible(ft)) continue;
        // wilayah tanpa nama (belum dikuasai negara/kerajaan) hanya digambar garisnya
        final Path? fill = ft.name.isEmpty ? null : fills.putIfAbsent(ft.group.isNotEmpty ? ft.group : ft.name, () => Path());
        for (final Float32List ring in lod.rings[fi]) {
          if (fill != null) pj.addClampedPolygon(fill, ring);
          pj.addPolyline(edges, ring);
        }
      }
      // koloni & wilayah bawahan memakai warna negara induknya (SUBJECTO)
      fills.forEach((String key, Path p) => c.drawPath(p, Paint()..color = _nameColor(key).withOpacity(0.34 * alpha)));
      c.drawPath(
        edges,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.5, 0.9 / cs)
          ..color = Colors.white.withOpacity(0.55 * alpha),
      );
      if (!labels) return;
      final List<Rect> placed = <Rect>[];
      for (final int fi in g.byArea) {
        final _GFeature ft = g.features[fi];
        if (ft.name.isEmpty) continue;
        final _P p = pj.point(ft.lx, ft.ly, ft.lz);
        if (p.facing < 0.25) continue;
        final double sizePx = math.sqrt(ft.area) * (rPx * math.pi / 180) * math.sqrt(p.facing);
        if (sizePx < 34) continue;
        final double fsPx = (sizePx * 0.12).clamp(8.5, 14.0).toDouble();
        final TextPainter tp = _tp(ft.name, fsPx / cs, Colors.white, ((p.facing - 0.25) / 0.25).clamp(0.0, 1.0).toDouble() * alpha, 0.2);
        final Rect r = Rect.fromCenter(center: p.o, width: tp.width + 4 / cs, height: tp.height);
        if (placed.any((q) => q.overlaps(r))) continue;
        placed.add(r);
        tp.paint(c, Offset(r.center.dx - tp.width / 2, r.center.dy - tp.height / 2));
        if (placed.length > 90) break;
      }
    }

    if (identical(a, b)) {
      layer(a, 1, labelsOk);
    } else {
      layer(a, 1 - f, labelsOk && f < 0.5);
      layer(b, f, labelsOk && f >= 0.5);
    }
    return true;
  }

  // --------------------------------------------------------------------------
  static void _paintModern(Canvas c, _GlobeGeo geo, _Lod lod, _Proj pj, double cs, double rPx) {
    final Path borders = Path();
    final Path idn = Path();
    for (int fi = 0; fi < geo.features.length; fi++) {
      final _GFeature f = geo.features[fi];
      if (!pj.maybeVisible(f)) continue;
      for (final Float32List ring in lod.rings[fi]) {
        pj.addPolyline(borders, ring);
        if (f.iso == 'IDN') pj.addClampedPolygon(idn, ring);
      }
    }
    c.drawPath(idn, Paint()..color = const Color(0xFF34D399).withOpacity(0.22));
    c.drawPath(
      borders,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = math.max(0.5, 0.9 / cs)
        ..color = Colors.white.withOpacity(0.62),
    );

    // label negara: besar dulu, tanpa tumpang-tindih
    final List<Rect> placed = <Rect>[];
    for (final int fi in geo.byArea) {
      final _GFeature f = geo.features[fi];
      final _P p = pj.point(f.lx, f.ly, f.lz);
      if (p.facing < 0.22) continue;
      final double sizePx = math.sqrt(f.area) * (rPx * math.pi / 180) * math.sqrt(p.facing);
      final bool isIdn = f.iso == 'IDN';
      if (sizePx < 30 && !isIdn) continue;
      final double fsPx = (sizePx * 0.13).clamp(isIdn ? 11.0 : 8.5, isIdn ? 17.0 : 14.0).toDouble();
      final double alpha = ((p.facing - 0.22) / 0.25).clamp(0.0, 1.0).toDouble();
      final String label = sizePx > 120 ? f.name.toUpperCase() : f.name;
      final TextPainter tp = _tp(label, fsPx / cs, isIdn ? const Color(0xFFA7F3D0) : Colors.white, alpha, sizePx > 120 ? 1.2 : 0.2);
      final Rect r = Rect.fromCenter(center: p.o, width: tp.width + 4 / cs, height: tp.height);
      if (placed.any((q) => q.overlaps(r))) continue;
      placed.add(r);
      tp.paint(c, Offset(r.center.dx - tp.width / 2, r.center.dy - tp.height / 2));
      if (placed.length > 140) break;
    }
  }

  // --------------------------------------------------------------------------
  static void _paintHistoric(Canvas c, _GlobeGeo geo, _Lod lod, _Proj pj, double cs, double rPx, List<Map<String, dynamic>> empires, bool labels) {
    // garis pantai halus agar daratan tetap terbaca
    final Path coast = Path();
    for (int fi = 0; fi < geo.features.length; fi++) {
      if (!pj.maybeVisible(geo.features[fi])) continue;
      for (final Float32List ring in lod.rings[fi]) {
        pj.addPolyline(coast, ring);
      }
    }
    c.drawPath(
      coast,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.4, 0.6 / cs)
        ..color = Colors.white.withOpacity(0.12),
    );

    final List<Rect> placed = <Rect>[];
    for (final Map<String, dynamic> emp in empires) {
      final String id = (emp['id'] ?? '').toString();
      final Color col = emp['color'] as Color;
      final double ea = ((emp['alpha'] as num?) ?? 1.0).toDouble();
      // [PRO] anggota wilayah yang diinterpolasi per tahun (meluas dari / menyusut ke ibu kota)
      final List<dynamic>? members = emp['members'] as List<dynamic>?;
      if (members != null) {
        final double capLat = (emp['centerLat'] as num).toDouble(), capLon = (emp['centerLon'] as num).toDouble();
        final List<double> capBox = <double>[capLon - 0.05, capLat - 0.05, capLon + 0.05, capLat + 0.05];
        for (final dynamic md in members) {
          final Map<String, dynamic> mm = md as Map<String, dynamic>;
          final String iso = mm['iso'] as String;
          final List<int>? idx = geo.byIso[iso];
          final List<double>? full = geo.bboxByIso[iso];
          if (idx == null || full == null) continue;
          final bool inA = mm['inA'] as bool, inB = mm['inB'] as bool;
          final List<double> bA = inA ? ((mm['boxA'] as List<double>?) ?? full) : capBox;
          final List<double> bB = inB ? ((mm['boxB'] as List<double>?) ?? full) : capBox;
          final double f = (mm['f'] as num).toDouble();
          final List<double> box = [for (int i = 0; i < 4; i++) bA[i] + (bB[i] - bA[i]) * f];
          if (box[2] - box[0] < 0.08 || box[3] - box[1] < 0.08) continue;
          final bool clipNeeded = box[0] > full[0] + 0.01 || box[1] > full[1] + 0.01 || box[2] < full[2] - 0.01 || box[3] < full[3] - 0.01;
          final Path memFill = Path();
          final Path memEdge = Path();
          for (final int fi in idx) {
            if (!pj.maybeVisible(geo.features[fi])) continue;
            for (final Float32List ring in lod.rings[fi]) {
              pj.addClampedPolygon(memFill, ring);
              pj.addPolyline(memEdge, ring);
            }
          }
          c.save();
          if (clipNeeded) c.clipPath(pj.boxPath(box[0], box[1], box[2], box[3]));
          c.drawPath(memFill, Paint()..color = col.withOpacity(0.36 * ea));
          c.drawPath(memEdge, _edgePaint(col, cs)..color = _lighten(col).withOpacity(0.85 * ea));
          c.restore();
        }
      }
      final List<String>? specs = members != null ? const <String>[] : territories[id];
      if (specs == null) continue;
      final Path fill = Path()..fillType = PathFillType.nonZero;
      for (final String spec in specs) {
        final _Member mem = _m(spec);
        final List<int>? idx = geo.byIso[mem.iso];
        if (idx == null) continue;
        final Path memFill = Path();
        final Path memEdge = Path();
        for (final int fi in idx) {
          if (!pj.maybeVisible(geo.features[fi])) continue;
          for (final Float32List ring in lod.rings[fi]) {
            pj.addClampedPolygon(memFill, ring);
            pj.addPolyline(memEdge, ring);
          }
        }
        if (mem.box != null) {
          final List<double> b = mem.box!;
          final Path clip = pj.boxPath(b[0], b[1], b[2], b[3]);
          fill.addPath(Path.combine(PathOperation.intersect, memFill, clip), Offset.zero);
          c.save();
          c.clipPath(clip);
          c.drawPath(memEdge, _edgePaint(col, cs));
          c.restore();
        } else {
          fill.addPath(memFill, Offset.zero);
          c.drawPath(memEdge, _edgePaint(col, cs));
        }
      }
      if (members == null) c.drawPath(fill, Paint()..color = col.withOpacity(0.36));
      // label wilayah
      if (!labels || ea < 0.35) continue;
      final double lat = (emp['centerLat'] as num).toDouble(), lon = (emp['centerLon'] as num).toDouble();
      final List<double> u = _GlobeGeo.unit(lat, lon);
      final _P p = pj.point(u[0], u[1], u[2]);
      if (p.facing < 0.18) continue;
      final String name = (emp['name'] as String).split('(').first.trim();
      final String period = (emp['period'] ?? '').toString();
      final double alpha = ((p.facing - 0.18) / 0.25).clamp(0.0, 1.0).toDouble();
      final double fs = (rPx * 0.045).clamp(9.0, 14.0).toDouble() / cs;
      final TextPainter t1 = _tp(name, fs, Colors.white, alpha, 0.2);
      final TextPainter t2 = _tp(period, fs * 0.82, _lighten(col), alpha, 0.2);
      final double w = math.max(t1.width, t2.width) + 12 / cs, h = t1.height + t2.height + 6 / cs;
      Rect r = Rect.fromCenter(center: p.o, width: w, height: h);
      for (int k = 0; k < 6 && placed.any((q) => q.overlaps(r)); k++) {
        r = r.shift(Offset(0, h + 2 / cs));
      }
      placed.add(r);
      c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(6 / cs)), Paint()..color = const Color(0xFF0F172A).withOpacity(0.78 * alpha));
      c.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(6 / cs)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 / cs
          ..color = col.withOpacity(0.9 * alpha),
      );
      t1.paint(c, Offset(r.center.dx - t1.width / 2, r.top + 3 / cs));
      t2.paint(c, Offset(r.center.dx - t2.width / 2, r.top + 3 / cs + t1.height));
    }
  }

  static Paint _edgePaint(Color col, double cs) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = math.max(0.6, 1.1 / cs)
    ..color = _lighten(col).withOpacity(0.85);

  static Color _lighten(Color c) => Color.lerp(c, Colors.white, 0.35)!;

  static void _paintEraBanner(Canvas c, _Proj pj, double cs, String period, String title, bool modern) {
    final double fs = 12.5 / cs;
    final TextPainter t1 = _tp(period.toUpperCase(), fs * 1.05, modern ? const Color(0xFF6EE7B7) : const Color(0xFFFCD34D), 1, 1.0);
    final TextPainter t2 = _tp(title.length > 70 ? '${title.substring(0, 68)}…' : title, fs * 0.9, Colors.white, 1, 0.1);
    final double w = math.max(t1.width, t2.width) + 22 / cs, h = t1.height + t2.height + 12 / cs;
    final Rect r = Rect.fromCenter(center: pj.center + Offset(0, -pj.r - h / 2 - 16 / cs), width: w, height: h);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(h / 2)), Paint()..color = const Color(0xFF0B1120).withOpacity(0.84));
    c.drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(h / 2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 / cs
        ..color = Colors.white.withOpacity(0.18),
    );
    t1.paint(c, Offset(r.center.dx - t1.width / 2, r.top + 6 / cs));
    t2.paint(c, Offset(r.center.dx - t2.width / 2, r.top + 6 / cs + t1.height));
  }

  static final Map<String, TextPainter> _cache = <String, TextPainter>{};
  static TextPainter _tp(String s, double size, Color color, double alpha, double spacing) {
    final int aq = (alpha * 4).round();
    final String key = '$s|${(size * 10).round()}|${color.value}|$aq|$spacing';
    final TextPainter? hit = _cache[key];
    if (hit != null) return hit;
    if (_cache.length > 900) _cache.clear();
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: color.withOpacity(color.opacity * aq / 4),
          fontSize: size,
          fontWeight: FontWeight.w700,
          letterSpacing: spacing * size * 0.1,
          shadows: [Shadow(color: Colors.black.withOpacity(0.85 * aq / 4), blurRadius: size * 0.35)],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    _cache[key] = tp;
    return tp;
  }
}

// ----------------------------------------------------------------------------
// GEOMETRI PRA-HITUNG (vektor satuan per titik, 2 tingkat detail)
// ----------------------------------------------------------------------------
class _GFeature {
  final String name;
  final String iso;
  String group = ''; // [PRO] SUBJECTO/PARTOF dari GeoJSON sejarah
  final double area;
  final double lx, ly, lz; // titik label (vektor satuan)
  final double cx, cy, cz; // pusat kotak batas
  final double spread; // radius sudut kasar (rad)
  _GFeature(this.name, this.iso, this.area, this.lx, this.ly, this.lz, this.cx, this.cy, this.cz, this.spread);
}

class _Lod {
  final List<List<Float32List>> rings = <List<Float32List>>[]; // per fitur: cincin xyz satuan
}

class _GlobeGeo {
  final List<_GFeature> features = <_GFeature>[];
  final _Lod fine = _Lod();
  final _Lod coarse = _Lod();
  final List<int> byArea = <int>[];
  final Map<String, List<int>> byIso = <String, List<int>>{};
  final Map<String, List<double>> bboxByIso = <String, List<double>>{}; // [minLon,minLat,maxLon,maxLat]

  static List<double> unit(double lat, double lon) {
    final double th = (90.0 - lat) * math.pi / 180.0, ph = lon * math.pi / 180.0;
    final double st = math.sin(th);
    return <double>[st * math.sin(ph), -math.cos(th), st * math.cos(ph)];
  }

  static Float32List _ring(Float32List lonlat, double tolDeg) {
    final List<double> out = <double>[];
    double plon = 1e9, plat = 1e9;
    final int n = lonlat.length ~/ 2;
    for (int i = 0; i < n; i++) {
      final double lon = lonlat[i * 2], lat = lonlat[i * 2 + 1];
      final bool last = i == n - 1;
      if (!last && (lon - plon).abs() < tolDeg && (lat - plat).abs() < tolDeg) continue;
      // pecah segmen panjang agar melengkung mengikuti bola
      if (plon < 1e8) {
        final double d = math.max((lon - plon).abs(), (lat - plat).abs());
        if (d > 4 && d < 180) {
          final int steps = (d / 3).ceil();
          for (int s = 1; s < steps; s++) {
            final double t = s / steps;
            final List<double> u = unit(plat + (lat - plat) * t, plon + (lon - plon) * t);
            out
              ..add(u[0])
              ..add(u[1])
              ..add(u[2]);
          }
        }
      }
      final List<double> u = unit(lat, lon);
      out
        ..add(u[0])
        ..add(u[1])
        ..add(u[2]);
      plon = lon;
      plat = lat;
    }
    return Float32List.fromList(out);
  }

  static _GlobeGeo build(GeoDataset ds) {
    final _GlobeGeo g = _GlobeGeo();
    for (final GeoFeature f in ds.features) {
      final List<Float32List> fine = <Float32List>[], coarse = <Float32List>[];
      for (final List<Float32List> poly in f.polygons) {
        for (int ri = 0; ri < poly.length; ri++) {
          final Float32List r = poly[ri];
          if (r.length < 6) continue;
          final Float32List a = _ring(r, 0.22);
          if (a.length >= 9) fine.add(a);
          final double span = math.max(_span(r, 0), _span(r, 1));
          if (span > 1.2 || ri == 0 && f.areaDeg2 > 2) {
            final Float32List b = _ring(r, 0.9);
            if (b.length >= 9) coarse.add(b);
          }
        }
      }
      final List<double> l = unit(f.labelLat, f.labelLon);
      final List<double> cc = unit((f.minLat + f.maxLat) / 2, (f.minLon + f.maxLon) / 2);
      final double spread = math.max(f.maxLat - f.minLat, math.min(f.maxLon - f.minLon, 200.0)) * math.pi / 180 * 0.6;
      g.features.add(_GFeature(f.name, f.iso, f.areaDeg2, l[0], l[1], l[2], cc[0], cc[1], cc[2], spread)..group = f.group);
      g.fine.rings.add(fine);
      g.coarse.rings.add(coarse);
      g.byIso.putIfAbsent(f.iso.toUpperCase(), () => <int>[]).add(g.features.length - 1);
      final List<double>? bb = g.bboxByIso[f.iso.toUpperCase()];
      if (bb == null) {
        g.bboxByIso[f.iso.toUpperCase()] = <double>[f.minLon, f.minLat, f.maxLon, f.maxLat];
      } else {
        bb[0] = math.min(bb[0], f.minLon);
        bb[1] = math.min(bb[1], f.minLat);
        bb[2] = math.max(bb[2], f.maxLon);
        bb[3] = math.max(bb[3], f.maxLat);
      }
    }
    g.byArea.addAll(List<int>.generate(g.features.length, (i) => i)..sort((a, b) => g.features[b].area.compareTo(g.features[a].area)));
    return g;
  }

  static double _span(Float32List r, int off) {
    double mn = 1e9, mx = -1e9;
    for (int i = off; i < r.length; i += 2) {
      if (r[i] < mn) mn = r[i];
      if (r[i] > mx) mx = r[i];
    }
    return mx - mn;
  }
}

// ----------------------------------------------------------------------------
// PROYEKSI ORTOGRAFIS (sesuai projectWorld3DToCanvas: x,y dunia + posisi objek)
// ----------------------------------------------------------------------------
class _P {
  final Offset o;
  final double facing; // cos sudut terhadap arah pandang (1 = tepat menghadap)
  const _P(this.o, this.facing);
}

class _Proj {
  final Float64List m;
  final Offset origin;
  final double radius;
  late final double cx, cy, cz, r;
  Offset get center => Offset(origin.dx + cx, origin.dy + cy);

  _Proj(this.m, this.origin, this.radius) {
    cx = m[12];
    cy = m[13];
    cz = m[14];
    final double ax = m[0] * radius, ay = m[1] * radius, az = m[2] * radius;
    r = math.sqrt(ax * ax + ay * ay + az * az);
  }

  double _wz(double x, double y, double z) => (m[2] * x + m[6] * y + m[10] * z) * radius;

  _P point(double x, double y, double z) {
    final double wx = (m[0] * x + m[4] * y + m[8] * z) * radius;
    final double wy = (m[1] * x + m[5] * y + m[9] * z) * radius;
    final double wz = (m[2] * x + m[6] * y + m[10] * z) * radius;
    return _P(Offset(origin.dx + cx + wx, origin.dy + cy + wy), r > 0 ? wz / r : 0);
  }

  bool maybeVisible(_GFeature f) => _wz(f.cx, f.cy, f.cz) / (r == 0 ? 1 : r) > -math.sin(math.min(f.spread, 1.5)) - 0.05;

  /// Garis (terputus di balik bola).
  void addPolyline(Path path, Float32List ring) {
    bool pen = false;
    final int n = ring.length ~/ 3;
    for (int i = 0; i <= n; i++) {
      final int k = (i % n) * 3;
      final double x = ring[k], y = ring[k + 1], z = ring[k + 2];
      final double wz = m[2] * x + m[6] * y + m[10] * z;
      if (wz < 0.02) {
        pen = false;
        continue;
      }
      final double px = origin.dx + cx + (m[0] * x + m[4] * y + m[8] * z) * radius;
      final double py = origin.dy + cy + (m[1] * x + m[5] * y + m[9] * z) * radius;
      if (pen) {
        path.lineTo(px, py);
      } else {
        path.moveTo(px, py);
        pen = true;
      }
    }
  }

  /// Poligon tertutup; titik di balik bola dijepit ke tepi piringan (untuk isian).
  /// Cincin yang seluruhnya di belakang bola diabaikan.
  void addClampedPolygon(Path path, Float32List ring) {
    final int n = ring.length ~/ 3;
    bool any = false;
    for (int i = 0; i < n && !any; i++) {
      final int k = i * 3;
      if (m[2] * ring[k] + m[6] * ring[k + 1] + m[10] * ring[k + 2] >= 0) any = true;
    }
    if (!any) return;
    for (int i = 0; i < n; i++) {
      final int k = i * 3;
      final double x = ring[k], y = ring[k + 1], z = ring[k + 2];
      double wx = (m[0] * x + m[4] * y + m[8] * z) * radius;
      double wy = (m[1] * x + m[5] * y + m[9] * z) * radius;
      final double wz = m[2] * x + m[6] * y + m[10] * z;
      if (wz < 0) {
        final double l = math.sqrt(wx * wx + wy * wy);
        if (l > 1e-6) {
          wx = wx / l * r;
          wy = wy / l * r;
        }
      }
      if (i == 0) {
        path.moveTo(origin.dx + cx + wx, origin.dy + cy + wy);
      } else {
        path.lineTo(origin.dx + cx + wx, origin.dy + cy + wy);
      }
    }
    path.close();
  }

  /// Kotak lintang/bujur terproyeksi (untuk memotong wilayah sebagian negara).
  Path boxPath(double minLon, double minLat, double maxLon, double maxLat) {
    final List<double> pts = <double>[];
    void edge(double lon0, double lat0, double lon1, double lat1) {
      for (int s = 0; s < 12; s++) {
        final double t = s / 12;
        final List<double> u = _GlobeGeo.unit(lat0 + (lat1 - lat0) * t, lon0 + (lon1 - lon0) * t);
        pts.addAll(u);
      }
    }

    edge(minLon, minLat, maxLon, minLat);
    edge(maxLon, minLat, maxLon, maxLat);
    edge(maxLon, maxLat, minLon, maxLat);
    edge(minLon, maxLat, minLon, minLat);
    final Path p = Path();
    addClampedPolygon(p, Float32List.fromList(pts));
    return p;
  }
}

/// Dipakai view untuk mengecek apakah ada data negara (mis. menampilkan petunjuk aset).
bool proGlobeHasCountryData() => GeoRepository.instance.isLoaded(GeoAssets.worldCountries);
