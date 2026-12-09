// ============================================================================
// PUSTAKA KARAKTER 3D — karakter/monster beranimasi disimpan SEKALI di server
// dan dipakai semua paket. Paket cukup menulis "character": "bunny" (pemain),
// "enemy": "mushnub" (penjaga Jelajah), atau "pets": ["cat"] (hiasan).
//
// Firestore  addon_characters/{id}  { title, version, path, size, role, active }
// Storage    {path}  → zip berisi:
//   character.json  { id, title, version, role: player|enemy|flyer|pet,
//                     model: "model.glb", scale, height, foot, hover, radius,
//                     turn: true, anim: { idle, run, walk, jump, win, use, hit, fly } }
//   model.glb       model berkulit + klip animasi
//   preview.png     gambar kecil untuk daftar (opsional)
//
// Tanpa internet: unduhan terakhir dipakai. Belum pernah diunduh → game memakai
// model paket (data.models.player) atau karakter bentuk dasar.
// ============================================================================

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart' as fs;
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'arcade3d.dart';
import 'world_kit.dart';

class CharacterKit {
  CharacterKit._(this.id, this.json, this.glb);
  final String id;
  final Map<String, dynamic> json;
  final Uint8List glb;

  String get title => '${json['title'] ?? id}';
  int get version => json['version'] is num ? (json['version'] as num).toInt() : 1;

  /// player | enemy | flyer | pet
  String get role => '${json['role'] ?? 'player'}';
  bool get flyer => role == 'flyer' || hover > 0.05;

  double _num(String k, double d) => json[k] is num ? (json[k] as num).toDouble() : d;

  /// Skala satuan model → meter (dihitung saat paket karakter dibuat).
  double get scale => _num('scale', 1);
  double get height => _num('height', 1.6);

  /// Naikkan model agar titik terendahnya tepat di tanah.
  double get foot => _num('foot', 0);

  /// Melayang di atas tanah (monster terbang).
  double get hover => _num('hover', 0);
  double get radius => _num('radius', 0.45);
  bool get turn => json['turn'] != false;

  /// peran → nama klip di model.glb
  Map<String, String> get anim => {
        if (json['anim'] is Map)
          for (final MapEntry<dynamic, dynamic> e in (json['anim'] as Map).entries)
            if ('${e.value}'.isNotEmpty) '${e.key}': '${e.value}',
      };

  static CharacterKit fromZip(String id, Uint8List zip) {
    final Map<String, Uint8List> raw = AddonZipReader.read(zip);
    final String? cj = raw.keys.where((k) => k.endsWith('character.json')).firstOrNull;
    if (cj == null) throw const FormatException('paket karakter tanpa character.json');
    final String prefix = cj.substring(0, cj.length - 'character.json'.length);
    final Map<String, dynamic> j = (jsonDecode(utf8.decode(raw[cj]!)) as Map).cast<String, dynamic>();
    final Uint8List? glb = raw['$prefix${j['model'] ?? 'model.glb'}'];
    if (glb == null) throw const FormatException('paket karakter tanpa model.glb');
    return CharacterKit._(id, j, glb);
  }

  /// Model baru (tiap pemanggilan = salinan sendiri dengan animasi sendiri),
  /// dibungkus node berskala & berputar sehingga menghadap +Z dan berdiri di y = 0.
  /// [extraScale] mengali skala (mis. musuh sedikit lebih kecil).
  Future<(fs.Node holder, fs.Node model)> build({int maxTexture = 1024, double extraScale = 1}) async {
    final fs.Node model = await fs.Node.fromGlbBytes(glb, maxTextureSize: maxTexture);
    final double s = scale * extraScale;
    final fs.Node hold = fs.Node(name: 'char_$id');
    hold.scale = vm.Vector3(s, s, s);
    if (turn) hold.rotation = Arcade3D.rotY(math.pi);
    hold.position = vm.Vector3(0, (foot + hover) * extraScale, 0);
    hold.add(model);
    return (hold, model);
  }

  /// Rig animasi: peran dari character.json, lalu nama cadangan [fallback].
  AnimRig rig(fs.Node model, {Map<String, List<String>> fallback = const {}}) {
    final Map<String, String> names = <String, String>{};
    final Map<String, String> mine = anim;
    final Set<String> roles = {...mine.keys, ...fallback.keys};
    for (final String r in roles) {
      for (final String n in [if (mine[r] != null) mine[r]!, ...?fallback[r]]) {
        if (model.findAnimationByName(n) != null) {
          names[r] = n;
          break;
        }
      }
    }
    return AnimRig(model, names);
  }
}

// ============================================================================
class CharacterLibrary {
  CharacterLibrary._();
  static final CharacterLibrary instance = CharacterLibrary._();

  final Map<String, Future<CharacterKit?>> _kits = <String, Future<CharacterKit?>>{};
  final Map<String, CharacterKit> _ready = <String, CharacterKit>{};

  /// Id karakter yang sah: huruf kecil, angka, garis bawah (3–40).
  static bool validId(String id) => RegExp(r'^[a-z0-9_]{3,40}$').hasMatch(id);

  Future<Uint8List?> zipOf(String id, {void Function(double p)? onProgress}) =>
      AddonLibraryZip.fetch(collection: 'addon_characters', id: id, cacheKey: 'character_kit_$id', manifest: 'character.json', onProgress: onProgress);

  /// Muat karakter (sekali per sesi; null = tidak ada / gagal).
  Future<CharacterKit?> load(String id, {void Function(double p)? onProgress}) {
    final CharacterKit? cached = _ready[id];
    if (cached != null) {
      onProgress?.call(1.0);
      return Future<CharacterKit?>.value(cached);
    }
    final Future<CharacterKit?>? existing = _kits[id];
    if (existing != null) {
      if (onProgress == null) return existing;
      onProgress(0.15);
      return existing.then((k) {
        onProgress(1.0);
        return k;
      });
    }
    return _kits[id] = _load(id, onProgress: onProgress);
  }

  Future<CharacterKit?> _load(String id, {void Function(double p)? onProgress}) async {
    if (!validId(id)) {
      onProgress?.call(1.0);
      return null;
    }
    final Uint8List? z = await zipOf(
      id,
      onProgress: onProgress == null ? null : (p) => onProgress((p.clamp(0.0, 1.0) * 0.90).clamp(0.01, 0.90)),
    );
    if (z == null) {
      _kits.remove(id); // boleh dicoba lagi (mis. setelah online)
      onProgress?.call(1.0);
      return null;
    }
    try {
      final CharacterKit kit = CharacterKit.fromZip(id, z);
      _ready[id] = kit;
      onProgress?.call(1.0);
      return kit;
    } catch (e) {
      debugPrint('[CharacterLibrary] karakter "$id" rusak: $e');
      onProgress?.call(1.0);
      return null;
    }
  }
}
