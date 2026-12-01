// ============================================================================
// VECTOR MAP ELEMENT — peta vektor realistis (GeoJSON) sebagai elemen papan
// ----------------------------------------------------------------------------
// Turunan dari ImageElement sehingga otomatis bisa dipilih, digeser, diskala,
// diputar, di-undo/redo, dan disimpan oleh controller lama tanpa perubahan logika.
// Tampilan selalu digambar ulang sebagai VEKTOR (tajam di zoom berapa pun);
// raster `image` hanya dipakai untuk ukuran/hit-test dan cadangan.
// ============================================================================

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../utils/geo/geo_data.dart';
import 'canvas_elements.dart';

enum VectorMapStyle { politik, fisik, satelit, kapur, kosong }

extension VectorMapStyleInfo on VectorMapStyle {
  static const Map<VectorMapStyle, String> _labels = {
    VectorMapStyle.politik: 'Politik (warna negara)',
    VectorMapStyle.fisik: 'Fisik (iklim/lintang)',
    VectorMapStyle.satelit: 'Citra Satelit',
    VectorMapStyle.kapur: 'Garis Kapur (papan gelap)',
    VectorMapStyle.kosong: 'Peta Buta (latihan)',
  };
  String get label => _labels[this] ?? name;
}

class VectorMapConfig {
  String regionId;
  GeoProjectionKind projection;
  VectorMapStyle style;
  bool labels;
  bool graticule;
  bool scaleBar;
  bool compass;
  bool legend;
  bool provinces;
  bool specialParallels;
  String title;
  Map<String, int> highlights; // nama fitur -> warna ARGB
  double width;
  double height;
  double orthoLon;
  double orthoLat;

  VectorMapConfig({
    this.regionId = 'indonesia',
    this.projection = GeoProjectionKind.equirectangular,
    this.style = VectorMapStyle.politik,
    this.labels = true,
    this.graticule = true,
    this.scaleBar = true,
    this.compass = true,
    this.legend = true,
    this.provinces = false,
    this.specialParallels = true,
    this.title = '',
    Map<String, int>? highlights,
    this.width = 960,
    this.height = 540,
    this.orthoLon = 118,
    this.orthoLat = -2,
  }) : highlights = highlights ?? <String, int>{};

  GeoRegion get region => GeoRegions.byId(regionId);

  VectorMapConfig copy() => VectorMapConfig.fromJson(toJson());

  Map<String, dynamic> toJson() => {
    'regionId': regionId,
    'projection': projection.name,
    'style': style.name,
    'labels': labels,
    'graticule': graticule,
    'scaleBar': scaleBar,
    'compass': compass,
    'legend': legend,
    'provinces': provinces,
    'specialParallels': specialParallels,
    'title': title,
    'highlights': highlights,
    'width': width,
    'height': height,
    'orthoLon': orthoLon,
    'orthoLat': orthoLat,
  };

  static VectorMapConfig fromJson(Map<String, dynamic> j) => VectorMapConfig(
    regionId: (j['regionId'] ?? 'indonesia').toString(),
    projection: GeoProjectionKind.values.firstWhere((p) => p.name == j['projection'], orElse: () => GeoProjectionKind.equirectangular),
    style: VectorMapStyle.values.firstWhere((s) => s.name == j['style'], orElse: () => VectorMapStyle.politik),
    labels: j['labels'] as bool? ?? true,
    graticule: j['graticule'] as bool? ?? true,
    scaleBar: j['scaleBar'] as bool? ?? true,
    compass: j['compass'] as bool? ?? true,
    legend: j['legend'] as bool? ?? true,
    provinces: j['provinces'] as bool? ?? false,
    specialParallels: j['specialParallels'] as bool? ?? true,
    title: (j['title'] ?? '').toString(),
    highlights: (j['highlights'] as Map?)?.map((k, v) => MapEntry(k.toString(), (v as num).toInt())) ?? <String, int>{},
    width: (j['width'] as num? ?? 960).toDouble(),
    height: (j['height'] as num? ?? 540).toDouble(),
    orthoLon: (j['orthoLon'] as num? ?? 118).toDouble(),
    orthoLat: (j['orthoLat'] as num? ?? -2).toDouble(),
  );

  /// Tentukan ukuran elemen dari rasio aspek wilayah & proyeksi (lebar tetap).
  void autoSize({double baseWidth = 960}) {
    final GeoProjection proj = buildProjection();
    final double asp = GeoViewport.aspect(proj, region).clamp(0.8, 2.6).toDouble();
    width = baseWidth;
    height = (baseWidth / asp).clamp(360.0, 900.0).toDouble();
    if (projection == GeoProjectionKind.orthographic) {
      width = 720;
      height = 720;
    }
  }

  GeoProjection buildProjection() {
    if (projection == GeoProjectionKind.orthographic) {
      final GeoRegion r = region;
      final bool customCenter = regionId == 'globe_id';
      return GeoProjection(GeoProjectionKind.orthographic, centerLon: customCenter ? orthoLon : r.centerLon, centerLat: customCenter ? orthoLat : r.centerLat.clamp(-60.0, 60.0).toDouble());
    }
    return GeoProjection(projection);
  }

  String get signature => jsonEncode(toJson());
}

// ----------------------------------------------------------------------------
// ELEMEN
// ----------------------------------------------------------------------------
class VectorMapElement extends ImageElement {
  VectorMapConfig config;
  ui.Image _img;
  Uint8List _bytes;
  final RxInt version = 0.obs;

  // cache gambar vektor (ui.Picture) — dibuat ulang hanya saat konfigurasi/data berubah
  ui.Picture? cachedPicture;
  String cachedSignature = '';

  VectorMapElement._({required ui.Image image, required Uint8List bytes, required Offset position, required this.config})
    : _img = image,
      _bytes = bytes,
      super(image: image, imageBytes: bytes, initialPosition: position);

  @override
  ui.Image get image => _img;

  @override
  Uint8List get imageBytes => _bytes;

  static Future<VectorMapElement> create(VectorMapConfig cfg, Offset position) async {
    await VectorMapRenderer.ensureData(cfg);
    final ui.Image img = await VectorMapRenderer.rasterize(cfg);
    final ByteData? png = await img.toByteData(format: ui.ImageByteFormat.png);
    return VectorMapElement._(image: img, bytes: png?.buffer.asUint8List() ?? Uint8List(0), position: position, config: cfg);
  }

  /// Terapkan konfigurasi baru (dipanggil dari panel pengaturan peta).
  Future<void> applyConfig(VectorMapConfig cfg) async {
    config = cfg;
    await VectorMapRenderer.ensureData(cfg);
    final ui.Image img = await VectorMapRenderer.rasterize(cfg);
    final ByteData? png = await img.toByteData(format: ui.ImageByteFormat.png);
    _img = img;
    _bytes = png?.buffer.asUint8List() ?? Uint8List(0);
    cachedPicture = null;
    cachedSignature = '';
    version.value++;
  }

  @override
  CanvasElement clone() {
    final VectorMapElement c = VectorMapElement._(image: _img, bytes: _bytes, position: position.value, config: config.copy());
    c.id = id;
    c.scale.value = scale.value;
    c.rotation.value = rotation.value;
    c.activeHandle.value = activeHandle.value;
    c.editMode.value = editMode.value;
    c.cachedPicture = cachedPicture;
    c.cachedSignature = cachedSignature;
    return c;
  }

  @override
  Map<String, dynamic> toJson() => {
    'className': 'VectorMapElement',
    'id': id,
    'position': {'dx': position.value.dx, 'dy': position.value.dy},
    'scale': scale.value,
    'rotation': rotation.value,
    'config': config.toJson(),
  };

  static Future<VectorMapElement> fromJsonAsync(Map<String, dynamic> json) async {
    final VectorMapConfig cfg = VectorMapConfig.fromJson((json['config'] as Map).cast<String, dynamic>());
    final VectorMapElement el = await create(cfg, Offset((json['position']['dx'] as num).toDouble(), (json['position']['dy'] as num).toDouble()));
    el.id = json['id'] as String;
    el.scale.value = (json['scale'] as num? ?? 1).toDouble();
    el.rotation.value = (json['rotation'] as num? ?? 0).toDouble();
    return el;
  }
}

// ----------------------------------------------------------------------------
// RENDERER
// ----------------------------------------------------------------------------
class VectorMapRenderer {
  static const List<Color> _politicalPalette = [Color(0xFFF6D49A), Color(0xFFB9E1A7), Color(0xFFF3B7A6), Color(0xFFC6C3EC), Color(0xFFF7E89B), Color(0xFFA9D8E2), Color(0xFFE9C1DF), Color(0xFFD8CBB0)];

  static Future<void> ensureData(VectorMapConfig cfg) async {
    await GeoRepository.instance.load(GeoAssets.worldCountries);
    if (cfg.provinces) await GeoRepository.instance.load(GeoAssets.indonesiaProvinces);
    if (cfg.style == VectorMapStyle.satelit) await EarthTextureService.instance.ensureLoaded();
  }

  static Future<ui.Image> rasterize(VectorMapConfig cfg) async {
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Canvas c = Canvas(rec);
    paint(c, cfg);
    return rec.endRecording().toImage(cfg.width.round(), cfg.height.round());
  }

  static ui.Picture record(VectorMapConfig cfg) {
    final ui.PictureRecorder rec = ui.PictureRecorder();
    paint(Canvas(rec), cfg);
    return rec.endRecording();
  }

  static int _hash(String s) {
    int h = 0;
    for (int i = 0; i < s.length; i++) {
      h = (h * 31 + s.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    return h;
  }

  /// Gambar peta ke kanvas pada kotak (0,0)-(w,h).
  static void paint(Canvas canvas, VectorMapConfig cfg) {
    final double w = cfg.width, h = cfg.height;
    final Rect frame = Rect.fromLTWH(0, 0, w, h);
    final RRect rframe = RRect.fromRectAndRadius(frame, const Radius.circular(14));
    final GeoDataset? countries = GeoRepository.instance.cached(GeoAssets.worldCountries);
    final GeoDataset? provinces = cfg.provinces ? GeoRepository.instance.cached(GeoAssets.indonesiaProvinces) : null;
    final GeoRegion region = cfg.region;
    final GeoProjection proj = cfg.buildProjection();
    final bool ortho = proj.kind == GeoProjectionKind.orthographic;
    final GeoViewport vp = GeoViewport.fit(proj, region, w, h, margin: ortho ? 24 : 0);
    final bool chalk = cfg.style == VectorMapStyle.kapur;
    final VectorMapStyle style = (cfg.style == VectorMapStyle.satelit && EarthTextureService.instance.texture == null) ? VectorMapStyle.fisik : cfg.style;

    // ---- latar & bingkai ----
    if (!chalk) {
      canvas.drawRRect(rframe.shift(const Offset(0, 6)), Paint()..color = Colors.black.withOpacity(0.22)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    }
    canvas.save();
    canvas.clipRRect(rframe);
    final Offset globeCenter = Offset(vp.tx, vp.ty);
    final double globeR = vp.scale;
    Color ocean = const Color(0xFFCFE7F5);
    switch (style) {
      case VectorMapStyle.politik:
        ocean = const Color(0xFFCFE7F5);
        break;
      case VectorMapStyle.fisik:
      case VectorMapStyle.satelit:
        ocean = const Color(0xFF1B5E95);
        break;
      case VectorMapStyle.kapur:
        ocean = Colors.transparent;
        break;
      case VectorMapStyle.kosong:
        ocean = const Color(0xFFE6EFF6);
        break;
    }
    if (ortho) {
      if (!chalk) canvas.drawRect(frame, Paint()..color = style == VectorMapStyle.politik || style == VectorMapStyle.kosong ? const Color(0xFFF8FAFC) : const Color(0xFF0B1220));
      final Paint sea = Paint();
      if (style == VectorMapStyle.fisik || style == VectorMapStyle.satelit) {
        sea.shader = ui.Gradient.radial(globeCenter - Offset(globeR * 0.3, globeR * 0.35), globeR * 1.3, const [Color(0xFF2A7BC0), Color(0xFF0E3B6E)]);
      } else {
        sea.color = chalk ? Colors.white.withOpacity(0.03) : ocean;
      }
      canvas.drawCircle(globeCenter, globeR, sea);
    } else if (!chalk) {
      if (style == VectorMapStyle.fisik || style == VectorMapStyle.satelit) {
        canvas.drawRect(frame, Paint()..shader = ui.Gradient.linear(frame.topCenter, frame.bottomCenter, const [Color(0xFF184F82), Color(0xFF1F6AA8), Color(0xFF184F82)], const [0.0, 0.5, 1.0]));
      } else {
        canvas.drawRect(frame, Paint()..color = ocean);
      }
    }

    if (countries == null) {
      _drawMissingData(canvas, frame, chalk);
      canvas.restore();
      return;
    }

    // ---- citra satelit (mesh warping untuk semua proyeksi) ----
    if (style == VectorMapStyle.satelit) {
      _drawSatelliteMesh(canvas, vp, region, ortho);
    }

    // ---- daratan ----
    final Map<GeoFeature, Path> paths = <GeoFeature, Path>{};
    final Map<GeoFeature, Rect> bounds = <GeoFeature, Rect>{};
    for (final GeoFeature f in countries.features) {
      if (!ortho && (f.maxLon < region.minLon - 5 || f.minLon > region.maxLon + 5 || f.maxLat < region.minLat - 5 || f.minLat > region.maxLat + 5)) continue;
      final _BuiltPath? bp = _buildFeaturePath(f, vp, ortho);
      if (bp == null) continue;
      if (!bp.bounds.overlaps(frame.inflate(40))) continue;
      paths[f] = bp.path;
      bounds[f] = bp.bounds;
    }

    Paint landPaintFor(GeoFeature f) {
      if (style == VectorMapStyle.politik) return Paint()..color = _politicalPalette[_hash(f.iso.isNotEmpty ? f.iso : f.name) % _politicalPalette.length];
      if (style == VectorMapStyle.kapur) return Paint()..color = Colors.white.withOpacity(0.06);
      if (style == VectorMapStyle.kosong) return Paint()..color = const Color(0xFFF7F5EF);
      return Paint()..color = Colors.transparent;
    }

    final Paint fisikLand = Paint()..shader = _latitudeGradient(vp, frame);
    paths.forEach((f, p) {
      if (style == VectorMapStyle.satelit) return;
      canvas.drawPath(p, style == VectorMapStyle.fisik ? fisikLand : landPaintFor(f));
    });

    // ---- sorotan (highlight) ----
    final Map<String, int> hl = cfg.highlights;
    if (hl.isNotEmpty) {
      paths.forEach((f, p) {
        final int? col = hl[f.name] ?? hl[f.nameEn] ?? hl[f.iso];
        if (col == null) return;
        final Color c = Color(col);
        canvas.drawPath(p, Paint()..color = c.withOpacity(chalk ? 0.45 : 0.78));
        canvas.drawPath(p, Paint()..color = Color.lerp(c, Colors.black, 0.35)!..style = PaintingStyle.stroke..strokeWidth = 1.8..strokeJoin = StrokeJoin.round);
      });
    }

    // ---- graticule ----
    if (cfg.graticule) _drawGraticule(canvas, vp, region, frame, ortho, style);
    if (cfg.specialParallels && !ortho) _drawSpecialParallels(canvas, vp, region, frame, style);

    // ---- batas negara / garis pantai ----
    final Paint border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = chalk ? 1.2 : 0.8
      ..color = chalk ? Colors.white.withOpacity(0.85) : (style == VectorMapStyle.politik ? const Color(0xFF6B7280) : (style == VectorMapStyle.kosong ? const Color(0xFF9CA3AF) : Colors.white.withOpacity(0.55)));
    paths.forEach((f, p) => canvas.drawPath(p, border));

    // ---- provinsi ----
    if (provinces != null) {
      final Paint pv = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = chalk ? Colors.white.withOpacity(0.45) : (style == VectorMapStyle.politik || style == VectorMapStyle.kosong ? const Color(0xFF94A3B8) : Colors.white.withOpacity(0.4));
      for (final GeoFeature f in provinces.features) {
        final _BuiltPath? bp = _buildFeaturePath(f, vp, ortho);
        if (bp == null || !bp.bounds.overlaps(frame)) continue;
        final int? col = hl[f.name] ?? hl[f.nameEn];
        if (col != null) {
          canvas.drawPath(bp.path, Paint()..color = Color(col).withOpacity(0.75));
        }
        canvas.drawPath(bp.path, pv);
        paths[f] = bp.path;
        bounds[f] = bp.bounds;
      }
    }

    // ---- tepi bola ----
    if (ortho) {
      canvas.drawCircle(globeCenter, globeR, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = chalk ? Colors.white70 : const Color(0xFF94A3B8));
      if (style == VectorMapStyle.fisik || style == VectorMapStyle.satelit) {
        canvas.drawCircle(globeCenter, globeR + 6, Paint()..style = PaintingStyle.stroke..strokeWidth = 10..shader = ui.Gradient.radial(globeCenter, globeR + 12, [const Color(0x0038BDF8), const Color(0x6638BDF8), const Color(0x0038BDF8)], const [0.9, 0.96, 1.0]));
      }
    }

    // ---- label ----
    if (cfg.labels && style != VectorMapStyle.kosong) {
      _drawLabels(canvas, cfg, vp, frame, countries, provinces, bounds, style, ortho);
    } else if (style == VectorMapStyle.kosong && hl.isNotEmpty) {
      // peta buta: beri nomor pada wilayah yang disorot
      int k = 1;
      bounds.forEach((f, b) {
        if (hl.containsKey(f.name) || hl.containsKey(f.nameEn) || hl.containsKey(f.iso)) {
          final Offset c = vp.toPx(f.labelLon, f.labelLat);
          _badge(canvas, '${k++}', c);
        }
      });
    }

    canvas.restore();

    // ---- dekorasi kartografi ----
    if (cfg.title.trim().isNotEmpty) _drawTitle(canvas, cfg.title.trim(), chalk);
    if (cfg.compass && !ortho) _drawCompass(canvas, Offset(w - 38, 40), chalk);
    final double spanLon = region.maxLon - region.minLon;
    if (cfg.scaleBar && !ortho && spanLon <= 70) _drawScaleBar(canvas, vp, region, Offset(18, h - 22), chalk);
    if (cfg.legend && hl.isNotEmpty && style != VectorMapStyle.kosong) _drawLegend(canvas, hl, Size(w, h), chalk);
    _drawCredit(canvas, Size(w, h), provinces != null, style == VectorMapStyle.satelit, chalk);
    canvas.drawRRect(rframe, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = chalk ? Colors.white.withOpacity(0.5) : const Color(0x33000000));
  }

  static Shader _latitudeGradient(GeoViewport vp, Rect frame) {
    // titik henti warna berdasar lintang yang diproyeksikan (berlaku untuk proyeksi apa pun)
    const List<double> lats = [80, 62, 48, 35, 25, 12, 0, -12, -25, -35, -48, -62, -80];
    const List<Color> cols = [Color(0xFFF1F5F9), Color(0xFF8FA585), Color(0xFF5F8D45), Color(0xFF8C9A52), Color(0xFFC9AE74), Color(0xFF4E8F3A), Color(0xFF2F7A2E), Color(0xFF4E8F3A), Color(0xFFC9AE74), Color(0xFF7FA05A), Color(0xFF6A8E4A), Color(0xFFB8C4B0), Color(0xFFF8FAFC)];
    final double centerLon = vp.projection.kind == GeoProjectionKind.orthographic ? vp.projection.centerLon : 0;
    final List<double> ys = lats.map((l) => vp.toPx(centerLon, l).dy).toList();
    final double y0 = ys.first, y1 = ys.last;
    final List<double> stops = ys.map((y) => ((y - y0) / (y1 - y0)).clamp(0.0, 1.0).toDouble()).toList();
    for (int i = 1; i < stops.length; i++) {
      if (stops[i] < stops[i - 1]) stops[i] = stops[i - 1];
    }
    return ui.Gradient.linear(Offset(frame.center.dx, y0), Offset(frame.center.dx, y1), cols, stops);
  }

  static _BuiltPath? _buildFeaturePath(GeoFeature f, GeoViewport vp, bool ortho) {
    final Path path = Path()..fillType = PathFillType.evenOdd;
    double minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    bool any = false;
    final double limbR = vp.scale;
    final Offset c = Offset(vp.tx, vp.ty);
    final double jumpLimit = vp.width * 0.5;

    void addRing(Float32List r, bool close) {
      if (r.length < 4) return;
      Offset? last;
      bool started = false;
      int visibleCount = 0;
      final int n = r.length ~/ 2;
      for (int i = 0; i < n; i++) {
        final double lon = r[i * 2], lat = r[i * 2 + 1];
        Offset p = vp.toPx(lon, lat);
        if (ortho) {
          final double vis = vp.projection.visibility(lon, lat);
          if (vis < 0) {
            // proyeksikan titik di balik bola ke tepi (limb) agar bentuk tetap tertutup
            final Offset d = p - c;
            final double len = d.distance;
            p = len < 1e-6 ? c : c + d / len * limbR;
          } else {
            visibleCount++;
          }
        } else {
          visibleCount++;
        }
        if (last != null && (p - last).distance < 0.55 && i != n - 1) continue;
        if (!started || (!ortho && last != null && (p.dx - last.dx).abs() > jumpLimit)) {
          path.moveTo(p.dx, p.dy);
          started = true;
        } else {
          path.lineTo(p.dx, p.dy);
        }
        last = p;
        if (p.dx < minX) minX = p.dx;
        if (p.dx > maxX) maxX = p.dx;
        if (p.dy < minY) minY = p.dy;
        if (p.dy > maxY) maxY = p.dy;
      }
      if (visibleCount > 0) any = true;
      if (close && started) path.close();
    }

    for (final List<Float32List> poly in f.polygons) {
      for (final Float32List ring in poly) {
        addRing(ring, true);
      }
    }
    for (final Float32List l in f.lines) {
      addRing(l, false);
    }
    if (!any || !minX.isFinite) return null;
    return _BuiltPath(path, Rect.fromLTRB(minX, minY, maxX, maxY));
  }

  static void _drawSatelliteMesh(Canvas canvas, GeoViewport vp, GeoRegion region, bool ortho) {
    final ui.Image? tex = EarthTextureService.instance.texture;
    final ui.ImageShader? shader = EarthTextureService.instance.shader;
    if (tex == null || shader == null) return;
    final double iw = tex.width.toDouble(), ih = tex.height.toDouble();
    double lon0, lon1, lat0, lat1;
    if (ortho) {
      lon0 = vp.projection.centerLon - 90;
      lon1 = vp.projection.centerLon + 90;
      lat0 = -90;
      lat1 = 90;
    } else {
      lon0 = math.max(-180, region.minLon - 4);
      lon1 = math.min(180, region.maxLon + 4);
      lat0 = math.max(-90, region.minLat - 4);
      lat1 = math.min(90, region.maxLat + 4);
    }
    const int gx = 96, gy = 56;
    final List<Offset> pos = <Offset>[];
    final List<Offset> uv = <Offset>[];
    final List<double> vis = <double>[];
    for (int j = 0; j <= gy; j++) {
      final double lat = lat1 - (lat1 - lat0) * j / gy;
      for (int i = 0; i <= gx; i++) {
        double lon = lon0 + (lon1 - lon0) * i / gx;
        pos.add(vp.toPx(lon, lat));
        double wl = lon;
        while (wl > 180) {
          wl -= 360;
        }
        while (wl < -180) {
          wl += 360;
        }
        uv.add(Offset((wl + 180) / 360 * (iw - 1), (90 - lat) / 180 * (ih - 1)));
        vis.add(vp.projection.visibility(lon, lat));
      }
    }
    final List<int> idx = <int>[];
    for (int j = 0; j < gy; j++) {
      for (int i = 0; i < gx; i++) {
        final int a = j * (gx + 1) + i, b = a + 1, c = a + gx + 1, d = c + 1;
        if (ortho && (vis[a] < 0 || vis[b] < 0 || vis[c] < 0 || vis[d] < 0)) continue;
        // jangan bentangkan sel yang melintasi garis tanggal internasional pada tekstur
        if ((uv[b].dx - uv[a].dx).abs() > iw * 0.5) continue;
        idx..add(a)..add(b)..add(c)..add(b)..add(d)..add(c);
      }
    }
    if (idx.isEmpty) return;
    final ui.Vertices verts = ui.Vertices(ui.VertexMode.triangles, pos, textureCoordinates: uv, indices: idx);
    canvas.drawVertices(verts, BlendMode.srcOver, Paint()..shader = shader..filterQuality = FilterQuality.medium);
  }

  static double _graticuleStep(double span) {
    if (span > 150) return 30;
    if (span > 60) return 15;
    if (span > 25) return 5;
    if (span > 10) return 2;
    return 1;
  }

  static void _drawGraticule(Canvas canvas, GeoViewport vp, GeoRegion region, Rect frame, bool ortho, VectorMapStyle style) {
    final bool dark = style == VectorMapStyle.fisik || style == VectorMapStyle.satelit || style == VectorMapStyle.kapur;
    final Paint gp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = dark ? Colors.white.withOpacity(0.22) : const Color(0x332563EB);
    final double step = ortho ? 15 : _graticuleStep(region.maxLon - region.minLon);
    final double lonA = ortho ? -180 : (region.minLon / step).floorToDouble() * step;
    final double lonB = ortho ? 180 : (region.maxLon / step).ceilToDouble() * step;
    final double latA = ortho ? -75 : math.max(-85.0, (region.minLat / step).floorToDouble() * step);
    final double latB = ortho ? 75 : math.min(85.0, (region.maxLat / step).ceilToDouble() * step);
    final Color lblColor = dark ? Colors.white.withOpacity(0.8) : const Color(0xFF475569);

    void polyline(List<List<double>> pts) {
      final Path p = Path();
      bool pen = false;
      for (final List<double> ll in pts) {
        if (ortho && vp.projection.visibility(ll[0], ll[1]) < 0) {
          pen = false;
          continue;
        }
        final Offset o = vp.toPx(ll[0], ll[1]);
        if (!pen) {
          p.moveTo(o.dx, o.dy);
          pen = true;
        } else {
          p.lineTo(o.dx, o.dy);
        }
      }
      canvas.drawPath(p, gp);
    }

    for (double lon = lonA; lon <= lonB + 1e-9; lon += step) {
      polyline([for (double lat = ortho ? -90 : latA; lat <= (ortho ? 90 : latB) + 1e-9; lat += 1) <double>[lon, lat]]);
      if (!ortho && lon > region.minLon && lon < region.maxLon) {
        final Offset o = vp.toPx(lon, region.minLat);
        _smallText(canvas, formatLon(lon), Offset(o.dx, math.min(o.dy, frame.bottom) - 9), lblColor, center: true);
      }
    }
    for (double lat = latA; lat <= latB + 1e-9; lat += step) {
      polyline([for (double lon = ortho ? -180 : lonA; lon <= (ortho ? 180 : lonB) + 1e-9; lon += 1) <double>[lon, lat]]);
      if (!ortho && lat > region.minLat && lat < region.maxLat) {
        final Offset o = vp.toPx(region.minLon, lat);
        _smallText(canvas, formatLat(lat), Offset(math.max(o.dx, frame.left) + 4, o.dy - 7), lblColor);
      }
    }
  }

  static void _drawSpecialParallels(Canvas canvas, GeoViewport vp, GeoRegion region, Rect frame, VectorMapStyle style) {
    final bool dark = style == VectorMapStyle.fisik || style == VectorMapStyle.satelit || style == VectorMapStyle.kapur;
    for (final GeoSpecialParallel sp in GeoSpecialParallel.all) {
      if (sp.lat < region.minLat || sp.lat > region.maxLat) continue;
      final Color col = sp.lat == 0 ? const Color(0xFFDC2626) : (dark ? const Color(0xFFFDE68A) : const Color(0xFFB45309));
      final Paint p = Paint()
        ..color = col.withOpacity(0.85)
        ..strokeWidth = sp.lat == 0 ? 1.4 : 1.0
        ..style = PaintingStyle.stroke;
      // garis putus-putus
      final double lonA = region.minLon, lonB = region.maxLon;
      Offset? prev;
      int k = 0;
      for (double lon = lonA; lon <= lonB; lon += 0.5) {
        final Offset o = vp.toPx(lon, sp.lat);
        if (prev != null && (k ~/ 3).isEven) canvas.drawLine(prev, o, p);
        prev = o;
        k++;
      }
      final Offset end = vp.toPx(lonB, sp.lat);
      _smallText(canvas, sp.name, Offset(math.min(end.dx, frame.right) - 6, end.dy - 8), col, alignRight: true, bold: true);
    }
  }

  static void _drawLabels(Canvas canvas, VectorMapConfig cfg, GeoViewport vp, Rect frame, GeoDataset countries, GeoDataset? provinces, Map<GeoFeature, Rect> bounds, VectorMapStyle style, bool ortho) {
    final List<Rect> placed = <Rect>[];
    final bool dark = style == VectorMapStyle.fisik || style == VectorMapStyle.satelit || style == VectorMapStyle.kapur;
    final Color fill = dark ? Colors.white : const Color(0xFF1F2937);
    final Color halo = dark ? const Color(0xCC0B1220) : const Color(0xE6FFFFFF);

    void tryLabel(GeoFeature f, {required bool force, double minSize = 8.5, double maxSize = 15, bool italic = false}) {
      final Rect? b = bounds[f];
      if (b == null) return;
      if (ortho && vp.projection.visibility(f.labelLon, f.labelLat) < 0.2) return;
      final Offset c = vp.toPx(f.labelLon, f.labelLat);
      if (!frame.deflate(6).contains(c)) return;
      final double sz = (math.sqrt(b.width * b.height) / 8).clamp(minSize, maxSize).toDouble();
      final String text = f.name.isNotEmpty ? f.name : f.nameEn;
      if (text.isEmpty) return;
      final TextPainter tp = _tp(text, sz, fill, bold: !italic, italic: italic);
      if (!force && (b.width < tp.width * 0.55 || b.height < tp.height * 0.6)) return;
      final Rect r = Rect.fromCenter(center: c, width: tp.width + 4, height: tp.height + 2);
      if (placed.any((p) => p.overlaps(r))) return;
      placed.add(r);
      final TextPainter hp = _tp(text, sz, halo, bold: !italic, italic: italic, stroke: 3.2);
      hp.paint(canvas, c - Offset(hp.width / 2, hp.height / 2));
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    }

    final Map<String, int> hl = cfg.highlights;
    // label wilayah yang disorot dulu
    for (final GeoFeature f in bounds.keys) {
      if (hl.containsKey(f.name) || hl.containsKey(f.nameEn) || hl.containsKey(f.iso)) tryLabel(f, force: true, minSize: 10, maxSize: 16);
    }
    if (provinces != null) {
      for (final GeoFeature f in provinces.features) {
        tryLabel(f, force: false, minSize: 7.5, maxSize: 11, italic: true);
      }
    }
    for (final GeoFeature f in countries.features) {
      tryLabel(f, force: false);
    }
  }

  static TextPainter _tp(String text, double size, Color color, {bool bold = false, bool italic = false, double stroke = 0}) {
    final TextStyle st = stroke > 0
        ? TextStyle(fontSize: size, fontWeight: bold ? FontWeight.w700 : FontWeight.w500, fontStyle: italic ? FontStyle.italic : FontStyle.normal, letterSpacing: 0.2, foreground: Paint()..style = PaintingStyle.stroke..strokeWidth = stroke..strokeJoin = StrokeJoin.round..color = color)
        : TextStyle(fontSize: size, color: color, fontWeight: bold ? FontWeight.w700 : FontWeight.w500, fontStyle: italic ? FontStyle.italic : FontStyle.normal, letterSpacing: 0.2);
    return TextPainter(text: TextSpan(text: text, style: st), textDirection: TextDirection.ltr, textAlign: TextAlign.center)..layout(maxWidth: 180);
  }

  static void _smallText(Canvas canvas, String text, Offset at, Color color, {bool center = false, bool alignRight = false, bool bold = false}) {
    final TextPainter tp = TextPainter(text: TextSpan(text: text, style: TextStyle(color: color, fontSize: 9.5, fontWeight: bold ? FontWeight.w700 : FontWeight.w500)), textDirection: TextDirection.ltr)..layout();
    double x = at.dx;
    if (center) x -= tp.width / 2;
    if (alignRight) x -= tp.width;
    tp.paint(canvas, Offset(x, at.dy - tp.height / 2));
  }

  static void _badge(Canvas canvas, String text, Offset c) {
    canvas.drawCircle(c, 10, Paint()..color = const Color(0xFF1D4ED8));
    canvas.drawCircle(c, 10, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.5);
    final TextPainter tp = TextPainter(text: TextSpan(text: text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)), textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  static void _drawTitle(Canvas canvas, String title, bool chalk) {
    final TextPainter tp = TextPainter(text: TextSpan(text: title, style: TextStyle(color: chalk ? Colors.white : const Color(0xFF0F172A), fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: -0.2)), textDirection: TextDirection.ltr)..layout(maxWidth: 520);
    final Rect r = Rect.fromLTWH(14, 12, tp.width + 24, tp.height + 12);
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(9)), Paint()..color = chalk ? Colors.black.withOpacity(0.35) : Colors.white.withOpacity(0.92));
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(9)), Paint()..style = PaintingStyle.stroke..color = chalk ? Colors.white38 : const Color(0x22000000));
    tp.paint(canvas, Offset(r.left + 12, r.top + 6));
  }

  static void _drawCompass(Canvas canvas, Offset c, bool chalk) {
    final Color fg = chalk ? Colors.white : const Color(0xFF0F172A);
    canvas.drawCircle(c, 20, Paint()..color = chalk ? Colors.black.withOpacity(0.3) : Colors.white.withOpacity(0.9));
    canvas.drawCircle(c, 20, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = fg.withOpacity(0.4));
    final Path north = Path()
      ..moveTo(c.dx, c.dy - 15)
      ..lineTo(c.dx + 6, c.dy + 2)
      ..lineTo(c.dx, c.dy - 2)
      ..lineTo(c.dx - 6, c.dy + 2)
      ..close();
    canvas.drawPath(north, Paint()..color = const Color(0xFFDC2626));
    final Path south = Path()
      ..moveTo(c.dx, c.dy + 15)
      ..lineTo(c.dx + 6, c.dy + 2)
      ..lineTo(c.dx, c.dy + 5)
      ..lineTo(c.dx - 6, c.dy + 2)
      ..close();
    canvas.drawPath(south, Paint()..color = fg.withOpacity(0.55));
    _smallText(canvas, 'U', c + const Offset(0, -27), fg, center: true, bold: true);
  }

  static double _niceKm(double v) {
    if (v <= 0 || !v.isFinite) return 100;
    final double mag = math.pow(10, (math.log(v) / math.ln10).floorToDouble()).toDouble();
    final double n = v / mag;
    final double step = n < 1.5 ? 1 : (n < 3.5 ? 2 : (n < 7.5 ? 5 : 10));
    return step * mag;
  }

  static void _drawScaleBar(Canvas canvas, GeoViewport vp, GeoRegion region, Offset at, bool chalk) {
    final double kmpx = vp.kmPerPx(region.centerLon, region.centerLat);
    if (!kmpx.isFinite) return;
    final double km = _niceKm(kmpx * 130);
    final double px = km / kmpx;
    final Color fg = chalk ? Colors.white : const Color(0xFF0F172A);
    final Rect bg = Rect.fromLTWH(at.dx - 8, at.dy - 22, px + 64, 32);
    canvas.drawRRect(RRect.fromRectAndRadius(bg, const Radius.circular(8)), Paint()..color = chalk ? Colors.black.withOpacity(0.3) : Colors.white.withOpacity(0.88));
    const int seg = 4;
    for (int i = 0; i < seg; i++) {
      final Rect r = Rect.fromLTWH(at.dx + px * i / seg, at.dy - 6, px / seg, 5);
      canvas.drawRect(r, Paint()..color = i.isEven ? fg : (chalk ? Colors.transparent : Colors.white));
      canvas.drawRect(r, Paint()..style = PaintingStyle.stroke..strokeWidth = 0.8..color = fg);
    }
    _smallText(canvas, '0', Offset(at.dx, at.dy - 14), fg, center: true);
    final String lbl = km >= 1 ? '${km.toStringAsFixed(km == km.roundToDouble() ? 0 : 1)} km' : '${(km * 1000).round()} m';
    _smallText(canvas, lbl, Offset(at.dx + px, at.dy - 14), fg, center: true, bold: true);
    _smallText(canvas, '1 cm ≈ ${(kmpx * 37.8).toStringAsFixed(0)} km', Offset(at.dx + px + 10, at.dy - 3), fg.withOpacity(0.7));
  }

  static void _drawLegend(Canvas canvas, Map<String, int> hl, Size size, bool chalk) {
    final List<MapEntry<String, int>> items = hl.entries.take(8).toList();
    final double rowH = 18;
    double maxW = 60;
    final List<TextPainter> tps = items.map((e) {
      final TextPainter tp = TextPainter(text: TextSpan(text: e.key, style: TextStyle(color: chalk ? Colors.white : const Color(0xFF0F172A), fontSize: 11, fontWeight: FontWeight.w600)), textDirection: TextDirection.ltr)..layout(maxWidth: 200);
      maxW = math.max(maxW, tp.width);
      return tp;
    }).toList();
    final double w = maxW + 40, h = items.length * rowH + 30;
    final Rect r = Rect.fromLTWH(size.width - w - 14, size.height - h - 28, w, h);
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(9)), Paint()..color = chalk ? Colors.black.withOpacity(0.35) : Colors.white.withOpacity(0.93));
    _smallText(canvas, 'KETERANGAN', Offset(r.left + 10, r.top + 11), chalk ? Colors.white70 : const Color(0xFF64748B), bold: true);
    for (int i = 0; i < items.length; i++) {
      final double y = r.top + 24 + i * rowH;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left + 10, y + 3, 14, 11), const Radius.circular(3)), Paint()..color = Color(items[i].value));
      tps[i].paint(canvas, Offset(r.left + 30, y + 1));
    }
  }

  static void _drawCredit(Canvas canvas, Size size, bool provinces, bool satellite, bool chalk) {
    final String text = 'Data: Natural Earth${provinces ? ' • geoBoundaries' : ''}${satellite ? ' • NASA' : ''}';
    _smallText(canvas, text, Offset(size.width - 10, size.height - 9), chalk ? Colors.white54 : const Color(0x99334155), alignRight: true);
  }

  static void _drawMissingData(Canvas canvas, Rect frame, bool chalk) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        children: [
          TextSpan(text: 'Data peta belum terpasang\n', style: TextStyle(color: chalk ? Colors.white : const Color(0xFF0F172A), fontSize: 17, fontWeight: FontWeight.w800)),
          TextSpan(text: 'Tambahkan ${GeoAssets.worldCountries}\n(Natural Earth Admin 0 – Countries) lalu daftarkan di pubspec.yaml.', style: TextStyle(color: chalk ? Colors.white70 : const Color(0xFF475569), fontSize: 12.5, height: 1.4)),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: frame.width - 60);
    tp.paint(canvas, frame.center - Offset(tp.width / 2, tp.height / 2));
  }
}

class _BuiltPath {
  final Path path;
  final Rect bounds;
  _BuiltPath(this.path, this.bounds);
}

// ----------------------------------------------------------------------------
// PAINTER UNTUK KANVAS PAPAN
// ----------------------------------------------------------------------------
class VectorMapPainter extends CustomPainter {
  final VectorMapElement element;
  final bool isSelected;
  final double canvasScale;
  VectorMapPainter(this.element, this.isSelected, {this.canvasScale = 1});

  @override
  void paint(Canvas canvas, Size size) {
    final VectorMapConfig cfg = element.config;
    final String sig = '${cfg.signature}|${GeoRepository.instance.isLoaded(GeoAssets.worldCountries)}|${EarthTextureService.instance.texture != null}';
    if (element.cachedPicture == null || element.cachedSignature != sig) {
      if (!GeoRepository.instance.isLoaded(GeoAssets.worldCountries) && !GeoRepository.instance.isMissing(GeoAssets.worldCountries)) {
        // data belum dimuat (mis. papan baru dibuka): muat lalu gambar ulang
        VectorMapRenderer.ensureData(cfg).then((_) => element.version.value++);
      }
      element.cachedPicture = VectorMapRenderer.record(cfg);
      element.cachedSignature = sig;
    }
    canvas.save();
    canvas.translate(element.position.value.dx, element.position.value.dy);
    canvas.rotate(element.rotation.value);
    canvas.scale(element.scale.value);
    canvas.translate(-cfg.width / 2, -cfg.height / 2);
    canvas.drawPicture(element.cachedPicture!);
    if (isSelected) {
      final double s = element.scale.value <= 0 ? 1 : element.scale.value;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(-6 / s, -6 / s, cfg.width + 12 / s, cfg.height + 12 / s), Radius.circular(16 / s)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 / (s * canvasScale)
          ..color = const Color(0xFF38BDF8),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant VectorMapPainter old) => true;
}
