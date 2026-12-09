// ============================================================================
// PUSTAKA DUNIA 3D ("kit dunia") — model & tekstur dunia disimpan SEKALI di
// server, diunduh saat pertama dipakai, lalu disimpan di perangkat dan dipakai
// bersama oleh semua paket. Paket cukup menulis "world": "<id kit>".
//
// Firestore  addon_worlds/{id}  { title, version, path, size, base, active }
// Storage    {path}  → zip berisi:
//   world.json   aturan dunia (lihat README_DUNIA_3D.md)
//   kit.glb      semua model (satu node bernama per benda: "Tree_Oak", "Rock_A", …)
//   *.jpg/png/webp tekstur tanah & jalan, foto langit (HDRI equirect, opsional)
//
// Tambahan world.json (semua opsional):
//   sky.fog_start / sky.fog_end   jarak kabut (m)
//   fx: leaf | petal | snow | none,  fx_color, butterflies, birds
//   ponds: n kolam (dengan benda peran "shore" di tepi & "float" di air)
//   path.width (m), path.mask (true = tepi jalan tak beraturan lewat alpha)
//   pets: ["cat", …]  karakter dari Pustaka Karakter 3D yang berkeliaran
//
// Tanpa internet: kit dari unduhan terakhir dipakai. Belum pernah diunduh →
// game memakai tema bawaan (bentuk dasar) sehingga tetap bisa dimainkan.
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_scene/scene.dart' as fs;
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../../services/addon_storage.dart';

/// Satu jenis benda dari kit: bagian-bagian mesh relatif terhadap titik alasnya.
class WorldProp {
  WorldProp({required this.node, required this.role, required this.parts, required this.radius, this.scaleMin = 1, this.scaleMax = 1, this.count, this.solid, this.occlude, this.spacing});

  final String node, role;

  /// (geometri, material, matriks relatif) — satu draw call per bagian bila diinstans.
  final List<(fs.Geometry, fs.Material, vm.Matrix4)> parts;

  /// Jari-jari tapak (m) pada skala 1.
  final double radius;
  final double scaleMin, scaleMax;
  final int? count;
  final bool? solid, occlude;
  final double? spacing;

  bool get isSolid => solid ?? role != 'detail';
  bool get isOccluder => occlude ?? (role == 'interior' || role == 'landmark');
}

class WorldKit {
  WorldKit._(this.id, this.json);
  final String id;
  final Map<String, dynamic> json;

  String get title => '${json['title'] ?? id}';
  int get version => json['version'] is num ? (json['version'] as num).toInt() : 1;

  /// Tema bawaan sebagai dasar logika (musuh, partikel, air): hutan, pantai, kota, …
  String get base => '${json['base'] ?? 'hutan'}';
  String? get enemy => json['enemy'] == null ? null : '${json['enemy']}';

  fs.Texture2D? ground, path;
  double groundTile = 4, pathTile = 2;
  Color groundTint = Colors.white;
  fs.EnvironmentMap? environment;
  double envIntensity = 1;
  Color? fog;
  double? fogStart, fogEnd;
  vm.Vector3? sunDir;
  Color? sunColor;
  double? sunIntensity;
  double? pathWidth;
  bool pathMask = false;

  /// Warna rata-rata tanah & jalan (untuk menyelaraskan tekstur buatan game, mis. Lari 3D).
  Color? groundColor, pathColor;
  final List<WorldProp> props = <WorldProp>[];
  WorldProp? pedestal;

  /// Partikel: leaf | petal | snow | '' (tanpa). null = ikut tema dasar.
  String? get fx {
    final dynamic v = json['fx'];
    if (v == null) return null;
    final String f = '$v';
    return f == 'none' ? '' : f;
  }

  Color? get fxColor => _color(json['fx_color']);
  bool? get butterflies => json['butterflies'] is bool ? json['butterflies'] as bool : null;
  bool? get birds => json['birds'] is bool ? json['birds'] as bool : null;
  int get ponds => json['ponds'] is num ? (json['ponds'] as num).toInt().clamp(0, 4) : 0;
  List<String> get pets => [for (final dynamic p in (json['pets'] is List ? json['pets'] as List : const [])) '$p'];

  List<WorldProp> role(String r) => [for (final WorldProp p in props) if (p.role == r) p];

  static Color? _color(dynamic v) {
    final String s = '${v ?? ''}'.replaceAll('#', '').trim();
    if (s.length != 6 && s.length != 8) return null;
    final int? n = int.tryParse(s.length == 6 ? 'FF$s' : s, radix: 16);
    return n == null ? null : Color(n);
  }

  static vm.Vector3? _vec(dynamic v) => v is List && v.length == 3 ? vm.Vector3((v[0] as num).toDouble(), (v[1] as num).toDouble(), (v[2] as num).toDouble()) : null;

  static Future<fs.Texture2D?> _texture(Map<String, Uint8List> files, dynamic name, {int maxWidth = 1024}) async {
    final Uint8List? b = files['${name ?? ''}'];
    if (b == null) return null;
    try {
      // kecilkan hanya bila lebih lebar dari batas (jangan memperbesar tekstur kecil)
      ui.Image img = (await (await ui.instantiateImageCodec(b)).getNextFrame()).image;
      if (img.width > maxWidth) {
        img.dispose();
        img = (await (await ui.instantiateImageCodec(b, targetWidth: maxWidth)).getNextFrame()).image;
      }
      final fs.Texture2D t = await fs.Texture2D.fromImage(img);
      img.dispose();
      return t;
    } catch (e) {
      debugPrint('[WorldKit] tekstur "$name" gagal: $e');
      return null;
    }
  }

  /// Bangun kit dari zip (dipanggil setelah Scene.initializeStaticResources).
  static Future<WorldKit> fromZip(String id, Uint8List zip, {int maxTexture = 1024}) async {
    final Map<String, Uint8List> raw = AddonZipReader.read(zip);
    // izinkan zip dengan satu folder induk
    final Map<String, Uint8List> files = <String, Uint8List>{};
    final String? prefix = raw.keys.where((k) => k.endsWith('world.json')).map((k) => k.substring(0, k.length - 'world.json'.length)).firstOrNull;
    raw.forEach((k, v) => files[prefix != null && k.startsWith(prefix) ? k.substring(prefix.length) : k] = v);
    final Uint8List? js = files['world.json'];
    if (js == null) throw const FormatException('kit dunia tanpa world.json');
    final Map<String, dynamic> j = (jsonDecode(utf8.decode(js)) as Map).cast<String, dynamic>();
    final WorldKit k = WorldKit._(id, j);

    // ---- langit & cahaya
    final Map<String, dynamic> sky = j['sky'] is Map ? (j['sky'] as Map).cast<String, dynamic>() : const {};
    final Uint8List? hdri = files['${sky['hdri'] ?? ''}'];
    if (hdri != null) {
      try {
        k.environment = await fs.EnvironmentMap.fromEquirectImageBytes(bytes: hdri, maxWidth: maxTexture * 2);
      } catch (e) {
        debugPrint('[WorldKit] HDRI gagal: $e');
      }
    }
    k.envIntensity = sky['intensity'] is num ? (sky['intensity'] as num).toDouble() : 1;
    k.fog = _color(sky['fog']);
    k.fogStart = sky['fog_start'] is num ? (sky['fog_start'] as num).toDouble() : null;
    k.fogEnd = sky['fog_end'] is num ? (sky['fog_end'] as num).toDouble() : null;
    k.sunDir = _vec(sky['sun']);
    k.sunColor = _color(sky['sun_color']);
    k.sunIntensity = sky['sun_intensity'] is num ? (sky['sun_intensity'] as num).toDouble() : null;

    // ---- tanah & jalan
    final Map<String, dynamic> g = j['ground'] is Map ? (j['ground'] as Map).cast<String, dynamic>() : const {};
    k.ground = await _texture(files, g['texture'], maxWidth: maxTexture);
    k.groundTile = g['tile'] is num ? (g['tile'] as num).toDouble() : 4;
    k.groundTint = _color(g['tint']) ?? Colors.white;
    k.groundColor = _color(g['color']);
    final Map<String, dynamic> p = j['path'] is Map ? (j['path'] as Map).cast<String, dynamic>() : const {};
    k.path = await _texture(files, p['texture'], maxWidth: maxTexture);
    k.pathTile = p['tile'] is num ? (p['tile'] as num).toDouble() : 2;
    k.pathWidth = p['width'] is num ? (p['width'] as num).toDouble() : null;
    k.pathMask = p['mask'] == true;
    k.pathColor = _color(p['color']);

    // ---- model
    final Uint8List? glb = files['${j['model'] ?? 'kit.glb'}'];
    if (glb != null) {
      final fs.Node root = await fs.Node.fromGlbBytes(glb, maxTextureSize: maxTexture);
      for (final dynamic d in (j['props'] is List ? j['props'] as List : const [])) {
        if (d is! Map) continue;
        final WorldProp? wp = _prop(root, d.cast<String, dynamic>());
        if (wp != null) k.props.add(wp);
      }
      final dynamic ped = j['pedestal'];
      if (ped is String && ped.isNotEmpty) k.pedestal = _prop(root, {'node': ped, 'role': 'pedestal', 'radius': 1.0});
    }
    return k;
  }

  static WorldProp? _prop(fs.Node root, Map<String, dynamic> d) {
    final String name = '${d['node'] ?? ''}';
    final fs.Node? n = root.getChildByName(name);
    if (n == null) {
      debugPrint('[WorldKit] node "$name" tidak ada di kit.glb');
      return null;
    }
    // bagian-bagian mesh relatif ke titik alas benda (posisi node di file diabaikan)
    final List<(fs.Geometry, fs.Material, vm.Matrix4)> parts = <(fs.Geometry, fs.Material, vm.Matrix4)>[];
    void walk(fs.Node x, vm.Matrix4 m) {
      final fs.Mesh? mesh = x.mesh;
      if (mesh != null) {
        for (final fs.MeshPrimitive pr in mesh.primitives) {
          parts.add((pr.geometry, pr.material, m.clone()));
        }
      }
      for (final fs.Node c in x.children) {
        walk(c, m * c.localTransform);
      }
    }

    final vm.Matrix4 base = n.localTransform.clone()..setTranslationRaw(0, 0, 0);
    walk(n, base);
    if (parts.isEmpty) return null;
    double radius = d['radius'] is num ? (d['radius'] as num).toDouble() : 0;
    if (radius <= 0) {
      final vm.Aabb3? b = n.combinedLocalBounds;
      radius = b == null ? 0.8 : ((b.max.x - b.min.x).abs() + (b.max.z - b.min.z).abs()) / 4;
    }
    final List<dynamic> sc = d['scale'] is List ? d['scale'] as List : (d['scale'] is num ? [d['scale'], d['scale']] : const [1, 1]);
    return WorldProp(
      node: name,
      role: '${d['role'] ?? 'scatter'}',
      parts: parts,
      radius: radius,
      scaleMin: (sc.first as num).toDouble(),
      scaleMax: (sc.last as num).toDouble(),
      count: d['count'] is num ? (d['count'] as num).toInt() : null,
      solid: d['solid'] is bool ? d['solid'] as bool : null,
      occlude: d['occlude'] is bool ? d['occlude'] as bool : null,
      spacing: d['spacing'] is num ? (d['spacing'] as num).toDouble() : null,
    );
  }
}

// ============================================================================
/// Pustaka berbasis server (dunia 3D, karakter 3D): dokumen Firestore
/// `{collection}/{id}` { version, path, active } → zip di Storage, disimpan di
/// perangkat dengan kunci [cacheKey]. Versi dibaca dari berkas [manifest] di zip.
class AddonLibraryZip {
  static final AddonStorage _store = AddonStorage.create();
  static final Map<String, Uint8List> _mem = <String, Uint8List>{};
  static final Set<String> _refreshing = <String>{};
  static final Map<String, Future<Uint8List?>> _inflight = <String, Future<Uint8List?>>{};
  static final Map<String, List<void Function(double)>> _listeners = <String, List<void Function(double)>>{};
  static final Map<String, double> _lastProg = <String, double>{};

  static int _versionOf(Uint8List zip, String manifest) {
    try {
      final Map<String, Uint8List> f = AddonZipReader.read(zip);
      final String? wj = f.keys.where((k) => k.endsWith(manifest)).firstOrNull;
      if (wj != null) return ((jsonDecode(utf8.decode(f[wj]!)) as Map)['version'] as num?)?.toInt() ?? 1;
    } catch (_) {}
    return -1;
  }

  static Future<void> _refresh(String collection, String id, String cacheKey, String manifest, Uint8List cached) async {
    if (!_refreshing.add(cacheKey)) return;
    try {
      final DocumentSnapshot<Map<String, dynamic>> doc = await FirebaseFirestore.instance.collection(collection).doc(id).get().timeout(const Duration(seconds: 5));
      final Map<String, dynamic>? m = doc.data();
      if (m == null || m['active'] == false) return;
      final int ver = (m['version'] as num?)?.toInt() ?? 1;
      final int cachedVer = ver > 1 ? _versionOf(cached, manifest) : 1;
      if (cachedVer >= ver) return;
      final String path = '${m['path'] ?? ''}';
      if (path.isEmpty) return;
      final Uint8List b = await _store.download(FirebaseStorage.instance.ref(path), maxSize: 40 * 1024 * 1024);
      await _store.write(cacheKey, b);
      _mem[cacheKey] = b;
    } catch (e) {
      debugPrint('[AddonLibrary] pembaruan latar $collection/$id dilewati: $e');
    } finally {
      _refreshing.remove(cacheKey);
    }
  }

  static Future<Uint8List?> fetch({required String collection, required String id, required String cacheKey, required String manifest, void Function(double p)? onProgress}) async {
    final Uint8List? cached = _mem[cacheKey] ?? await _store.read(cacheKey);
    if (cached != null) {
      _mem[cacheKey] = cached;
      onProgress?.call(1.0);
      unawaited(_refresh(collection, id, cacheKey, manifest, cached));
      return cached;
    }
    if (onProgress != null) {
      (_listeners[cacheKey] ??= <void Function(double)>[]).add(onProgress);
      final double? cur = _lastProg[cacheKey];
      onProgress(cur ?? 0.01);
    }
    final Future<Uint8List?> f = _inflight[cacheKey] ??= () async {
      void emit(double p) {
        final double np = p < 0 ? 0.02 : p.clamp(0.0, 1.0);
        _lastProg[cacheKey] = np;
        final List<void Function(double)>? ls = _listeners[cacheKey];
        if (ls != null) {
          for (final void Function(double) cb in List<void Function(double)>.from(ls)) {
            cb(np);
          }
        }
      }

      try {
        emit(0.02);
        final DocumentSnapshot<Map<String, dynamic>> doc = await FirebaseFirestore.instance.collection(collection).doc(id).get().timeout(const Duration(seconds: 6));
        final Map<String, dynamic>? m = doc.data();
        if (m == null || m['active'] == false) return null;
        final String path = '${m['path'] ?? ''}';
        if (path.isEmpty) return null;
        emit(0.05);
        final Uint8List b = await _store.download(
          FirebaseStorage.instance.ref(path),
          maxSize: 40 * 1024 * 1024,
          onProgress: (p) => emit((0.05 + p.clamp(0.0, 1.0) * 0.95).clamp(0.05, 1.0)),
        );
        await _store.write(cacheKey, b);
        _mem[cacheKey] = b;
        emit(1.0);
        return b;
      } catch (e) {
        debugPrint('[AddonLibrary] $collection/$id tidak bisa diambil dari server: $e');
        return null;
      }
    }().whenComplete(() {
      _inflight.remove(cacheKey);
      _listeners.remove(cacheKey);
      _lastProg.remove(cacheKey);
    });
    final Uint8List? res = await f;
    onProgress?.call(1.0);
    return res;
  }
}

// ============================================================================
class WorldLibrary {
  WorldLibrary._();
  static final WorldLibrary instance = WorldLibrary._();

  final Map<String, Future<Uint8List?>> _bytes = <String, Future<Uint8List?>>{};

  /// Zip kit [id] terbaru (server bila bisa, cadangan dari perangkat bila offline).
  Future<Uint8List?> zipOf(String id, {void Function(double p)? onProgress}) =>
      _bytes[id] ??= AddonLibraryZip.fetch(collection: 'addon_worlds', id: id, cacheKey: 'world_kit_$id', manifest: 'world.json', onProgress: onProgress);

  /// Muat kit siap pakai (null = tidak ada / gagal → pakai tema bawaan).
  Future<WorldKit?> load(String id, {int maxTexture = 1024, void Function(double p)? onProgress}) async {
    final Future<Uint8List?> f = zipOf(
      id,
      onProgress: onProgress == null ? null : (p) => onProgress((p.clamp(0.0, 1.0) * 0.88).clamp(0.01, 0.88)),
    );
    final Uint8List? z = await f;
    if (z == null) {
      onProgress?.call(1.0);
      return null;
    }
    try {
      onProgress?.call(0.92);
      final WorldKit kit = await WorldKit.fromZip(id, z, maxTexture: maxTexture);
      onProgress?.call(1.0);
      return kit;
    } catch (e) {
      debugPrint('[WorldLibrary] kit "$id" rusak: $e');
      onProgress?.call(1.0);
      return null;
    }
  }
}
