// ============================================================================
// JELAJAH 3D (explorer3d) — berjalan bebas di beberapa area bertema yang luas
// ----------------------------------------------------------------------------
// Tiap area adalah lapangan terbuka (±28–48 m) dengan jalan setapak berkelok,
// landmark (kolam, sungai + jembatan, air mancur, laut, gedung…), papan benda
// tersebar di tepi jalan, satu peti soal, penjaga yang berpatroli, dan gerbang
// terkunci ke area berikutnya. Area berderet ke arah +Z.
//
// Kamera orang ketiga bisa diputar (geser layar / tombol Z & C); joystick
// mengikuti arah kamera. Kamera tidak keluar dari area dan benda yang
// menghalangi pandangan ke karakter disembunyikan sementara.
//
// Alur tiap area: pameran (opsional) → misi "Temukan …" → peti soal (kunci) →
// gerbang terbuka. Area terakhir: peti harta → selesai.
//
// Data (lihat README):
//   "rooms": [{ "title", "world": hutan|senja|salju|museum|kota|pantai|taman|sekolah,
//               "size": kecil|sedang|besar, "source": "words:…", "items": [...],
//               "chests": 0|1, "enemies": 0–3, "enemy": jamur|kumbang|bola|robot|kepiting
//               atau id karakter dari Pustaka Karakter 3D (mis. "mushnub", "glub"),
//               "kit": id kit dari Pustaka Dunia 3D (mis. "hutan_sakura") }],
//   "mode": "pameran" (bawaan) | "misi",
//   "kit": kit dunia untuk semua area, "character": id karakter pemain (mis. "bunny"),
//   "pets": ["cat", …] hewan dari pustaka yang berkeliaran ([] = tanpa hewan)
// ============================================================================

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_scene/scene.dart' as fs;
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../../services/addon_sfx.dart';
import '../../games/game_kit.dart';
import 'arcade3d.dart';
import 'arcade_core.dart';
import 'character_kit.dart';
import 'explorer3d_world.dart';
import 'world_kit.dart';

// ---------------------------------------------------------------------------
// Data untuk HUD
// ---------------------------------------------------------------------------
class ExplorerMission {
  const ExplorerMission({required this.label, required this.area, required this.title, required this.hint, required this.progress, required this.kind});
  final String label, area, title, hint;
  final double progress;

  /// learn | find | chest | gate | treasure
  final String kind;
}

class ExplorerInfo {
  const ExplorerInfo({required this.name, required this.sub, required this.info, required this.area, this.image, this.emoji = '', this.count = ''});
  final String name, sub, info, area, emoji, count;
  final String? image;
}

class ExplorerChest {
  const ExplorerChest(this.round, {required this.area, required this.treasure, required this.reward});
  final ArcadeRound round;
  final String area, reward;
  final bool treasure;
}

class ExplorerMap {
  const ExplorerMap({required this.area, required this.areas, required this.player, required this.enemies, required this.worlds, required this.path, required this.heading, this.target, this.water});
  final int area, areas;

  /// Posisi dinormalisasi 0..1 di dalam area aktif (x: kiri→kanan, y: gerbang di atas).
  final Offset player;
  final Offset? target;
  final List<Offset> enemies;
  final List<String> worlds;

  /// Jalan setapak (titik dinormalisasi).
  final List<Offset> path;

  /// Arah kamera (radian, 0 = menghadap gerbang) untuk panah di peta.
  final double heading;

  /// Persegi air (laut/sungai/kolam) dinormalisasi, bila ada.
  final List<Rect>? water;
}

// ---------------------------------------------------------------------------
// Isi area
// ---------------------------------------------------------------------------
class _ExItem {
  _ExItem({required this.name, required this.clue, required this.info, required this.image, required this.emoji, required this.area});
  final String name, clue, info, emoji;
  final String? image;
  final int area;
  late vm.Vector3 pos;
  late fs.Node sign;
  late fs.PhysicallyBasedMaterial signMat;
  bool learned = false, found = false, painted = false;
}

class _ExChest {
  _ExChest(this.area, this.pos, this.root, this.lid, this.glowMat, {required this.treasure});
  final int area;
  final vm.Vector3 pos;
  final fs.Node root, lid;
  final fs.PhysicallyBasedMaterial glowMat;
  final bool treasure;
  bool open = false;
  double lidT = 0;
}

class _ExEnemy {
  _ExEnemy(this.area, this.root, this.a, this.b, this.speed, this.kind, {this.rig, this.flyer = false});
  final int area;
  final fs.Node root;
  final vm.Vector3 a, b;
  final double speed;
  final String kind;

  /// Monster beranimasi dari Pustaka Karakter (null = penjaga bentuk dasar).
  final AnimRig? rig;
  final bool flyer;
  double t = 0, face = 0;
  int dir = 1;
  vm.Vector3 pos = vm.Vector3.zero();
  bool get model => rig != null;
}

/// Hewan peliharaan dari pustaka yang berkeliaran (hiasan, tidak menyerang).
class _ExPet {
  _ExPet(this.area, this.root, this.rig, this.pos, this.speed);
  final int area;
  final fs.Node root;
  final AnimRig rig;
  vm.Vector3 pos;
  final double speed;
  vm.Vector3? goal;
  double wait = 1, face = 0;
}

/// Benda tinggi di dalam area yang bisa disembunyikan bila menghalangi kamera.
class _Occ {
  _Occ(this.node, this.x, this.z, this.r);
  final fs.Node node;
  final double x, z, r;
}

class _ExArea {
  _ExArea({required this.title, required this.worldKey, required this.world, required this.z0, required this.w, required this.l, required this.items, required this.enemyKind});
  final String title, worldKey, enemyKind;
  final ExWorld world;
  final double z0, w, l;
  final List<_ExItem> items;
  _ExChest? chest;
  final List<_ExEnemy> enemies = <_ExEnemy>[];
  final List<_ExPet> pets = <_ExPet>[];
  late fs.Node door, root;
  late fs.PhysicallyBasedMaterial lockMat;
  List<vm.Vector2> path = const [];
  final List<_Occ> occ = <_Occ>[];
  final List<(double, double, double)> solids = <(double, double, double)>[]; // x, z, r
  final List<Rect> water = <Rect>[];
  final List<fs.Node> flags = <fs.Node>[];

  /// Kit dunia dari pustaka (model & tekstur realistis). null = tema bawaan.
  WorldKit? kit;

  /// Sungai melintang: z tengah, setengah lebar, x jembatan.
  (double, double, double)? stream;

  /// Batas laut (pantai): pemain tidak boleh melewati x ini.
  double? seaX;
  bool unlocked = false;
  double doorT = 0;

  double get maxX => (seaX ?? w / 2) - 1.0;
  double get minX => -w / 2 + 1.0;
}

class _Fly {
  _Fly(this.node, this.wings, this.a, this.r, this.sp, this.h);
  final fs.Node node;
  final List<fs.Node> wings;
  final double a, r, sp, h;
}

class _Bit {
  _Bit(this.node);
  final fs.Node node;
  vm.Vector3 p = vm.Vector3.zero();
  double spin = 0, sway = 0, fall = 1;
}

// ============================================================================
class Explorer3DGame extends Arcade3DGame {
  Explorer3DGame({required List<ArcadeRound> allRounds, required super.rules, required super.state, required super.accent, super.sprites = const {}, super.data = const {}})
    // tanpa soal peti pun permainan tetap jalan (ronde kosong tidak mengakhiri game)
    : super(allRounds: allRounds.isEmpty ? const [ArcadeRound('', [])] : allRounds);

  // ------------------------------------------------------------------ untuk HUD
  final ValueNotifier<ExplorerMission?> mission = ValueNotifier<ExplorerMission?>(null);
  final ValueNotifier<String?> prompt = ValueNotifier<String?>(null);
  final ValueNotifier<ExplorerInfo?> info = ValueNotifier<ExplorerInfo?>(null);
  final ValueNotifier<ExplorerChest?> chest = ValueNotifier<ExplorerChest?>(null);
  final ValueNotifier<ExplorerMap?> map = ValueNotifier<ExplorerMap?>(null);
  final ValueNotifier<bool> danger = ValueNotifier<bool>(false);

  /// true = pameran dulu (kartu info tiap benda) sebelum misi.
  late final ValueNotifier<bool> exhibit = ValueNotifier<bool>('${data['mode'] ?? 'pameran'}' != 'misi');

  int learnedTotal = 0, caught = 0;

  @override
  bool get frozen => info.value != null || chest.value != null;

  // ------------------------------------------------------------------ status logika
  late final Quality3D q;
  final ExKit kit = ExKit();
  final List<_ExArea> areas = <_ExArea>[];
  int areaIx = 0;
  String phase = 'learn';
  final List<_ExItem> _todo = <_ExItem>[];
  _ExItem? target;
  int _qIx = 0;
  int foundTotal = 0, findTotal = 0;

  // pemain
  vm.Vector3 pos = vm.Vector3(0, 0, 1.5);
  double py = 0, vy = 0, yaw = 0;
  bool jumping = false;
  Offset _stick = Offset.zero, _keys = Offset.zero;
  double _speedNow = 0, _invuln = 0, _knock = 0;
  vm.Vector3 _knockDir = vm.Vector3.zero();
  double _mapT = 0;
  String? _near; // id interaksi terdekat: item:i | chest | gate

  // kamera
  double camYaw = 0, _camSpin = 0;
  Offset? _lastDrag;

  /// Kemiringan kamera 0 (rendah) … 1 (tinggi, hampir dari atas) — geser naik/turun.
  double _camLift = 0.35;

  /// Detik sejak kamera terakhir diputar manual (kamera ikut otomatis setelah ±1,4 dtk).
  double _manualT = 9;
  bool _recenter = false;
  double _shake = 0;

  // gerak dengan percepatan (mulai & berhenti tidak kaku)
  double _vx = 0, _vz = 0, _stepPh = 0;
  bool _wasAir = false;

  // penanda tujuan & debu langkah
  late final fs.Node _marker;
  final List<(fs.Node, vm.Vector3, double)> _dust = <(fs.Node, vm.Vector3, double)>[];
  int _dustIx = 0;
  double _dustT = 0;

  // node
  late final fs.Node player, body;
  fs.Node? holder;
  AnimRig? rig;
  late final fs.Node ring;
  late final fs.PhysicallyBasedMaterial ringMat;
  late final Burst3D burst;
  final vm.Vector3 _camPos = vm.Vector3(0, 4, -5);
  final vm.Vector3 _camTgt = vm.Vector3(0, 1, 3);
  ArcadeStatus _seen = ArcadeStatus.ready;
  int _worldShown = -1;
  late AddonPack _pack;
  double _clock = 0;

  // suasana hidup
  final List<_Fly> _butterflies = <_Fly>[], _birds = <_Fly>[];
  final List<(fs.Node, double, double, double)> _clouds = <(fs.Node, double, double, double)>[];
  final List<_Bit> _bits = <_Bit>[];
  late final fs.PhysicallyBasedMaterial _bitMat = Arcade3D.mat(const Color(0xFF9CCB6E), rough: 0.7);
  late final fs.PhysicallyBasedMaterial _birdMat = Arcade3D.mat(const Color(0xFF5A607E), rough: 0.7);
  final List<(fs.PhysicallyBasedMaterial, fs.TextureTransform, double)> _waters = <(fs.PhysicallyBasedMaterial, fs.TextureTransform, double)>[];
  fs.Texture2D? _waterTex;

  bool _disposed = false;

  _ExArea get area => areas[areaIx];

  // ================================================================== BANGUN
  @override
  Future<void> build3D(AddonPack pack, {void Function(String step, double p)? onProgress}) async {
    _pack = pack;
    q = quality;
    applyQuality(q);
    await _loadKits(onProgress: onProgress);
    if (_disposed) return;
    onProgress?.call('Menyusun area jelajah…', 0.66);
    _parseAreas();
    double z = 0;
    for (int i = 0; i < areas.length; i++) {
      if (i > 0) await Future<void>.delayed(Duration.zero);
      if (_disposed) return;
      onProgress?.call('Menyusun area ${i + 1}/${areas.length}…', (0.66 + (i / math.max(1, areas.length)) * 0.26).clamp(0.66, 0.92));
      await _buildArea(i);
      z += areas[i].l;
    }
    if (_disposed) return;
    onProgress?.call('Menyiapkan pemain…', 0.94);
    await _buildPlayer(pack);
    ringMat = Arcade3D.mat(const Color(0xFFAAB6FF), rough: 0.5, glow: 0.6)
      ..baseColorFactor = vm.Vector4(0.55, 0.6, 1.0, 0.55)
      ..alphaMode = fs.AlphaMode.blend
      ..depthLayer = 2;
    ring = Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 1.0, topRadius: 1.0, height: 0.02, radialSegments: 32), ringMat)..visible = false;
    scene.add(ring);
    burst = Burst3D(scene, const [Color(0xFFF6C77A), Color(0xFFAAB6FF), Color(0xFFF5A8C8), Color(0xFF9FDDB8)]);
    _buildAmbient();
    _buildGuides();
    pos = vm.Vector3(areas.first.path.first.x, 0, areas.first.z0 + 1.6);
    _applyWorld(0);
    built = true;
    debugPrint('[Explorer3D] ${areas.length} area, panjang ${z.toStringAsFixed(0)} m');
    sync3D(0);
    onProgress?.call('Siap bermain!', 1.0);
    unawaited(_paintAllSigns());
  }

  @override
  void onRemove() {
    _disposed = true;
    super.onRemove();
  }

  // ------------------------------------------------------------------ kit dunia (pustaka server)
  final Map<String, WorldKit> _kitById = <String, WorldKit>{};

  /// Id kit untuk satu area: "kit" eksplisit, atau "world" yang bukan tema bawaan.
  String _kitIdOf(Map<String, dynamic> r) {
    final String k = gStr(r['kit']);
    if (k.isNotEmpty) return k;
    final String w = gStr(r['world']);
    return w.isEmpty || ExWorld.all.containsKey(w) ? gStr(data['kit']) : w;
  }

  Future<void> _loadKits({void Function(String step, double p)? onProgress}) async {
    final Set<String> ids = {for (final Map<String, dynamic> r in gMaps(data['rooms'])) _kitIdOf(r)}..remove('');
    if (gStr(data['kit']).isNotEmpty) ids.add(gStr(data['kit']));
    final List<String> worldIds = ids.toList();
    // estimasi awal sebelum kit terunduh: hitung karakter eksplisit dari data paket
    final Set<String> baseChars = <String>{
      gStr(data['character']),
      for (final Map<String, dynamic> r in gMaps(data['rooms'])) gStr(r['enemy']),
      for (final dynamic p in (data['pets'] is List ? data['pets'] as List : const [])) '$p',
    }..removeWhere((c) => c.isEmpty || _builtinEnemies.contains(c) || !CharacterLibrary.validId(c));
    final int worldSteps = worldIds.length;
    for (int wi = 0; wi < worldIds.length; wi++) {
      final String id = worldIds[wi];
      final double baseP = 0.04 + (wi / math.max(1, worldSteps)) * 0.42;
      final double spanP = 0.42 / math.max(1, worldSteps);
      onProgress?.call('Mengunduh dunia 3D…', baseP);
      try {
        final WorldKit? k = await WorldLibrary.instance
            .load(
              id,
              maxTexture: q == Quality3D.high ? 2048 : 1024,
              onProgress: onProgress == null ? null : (p) => onProgress('Mengunduh dunia 3D…', (baseP + p.clamp(0.0, 1.0) * spanP).clamp(0.04, 0.46)),
            )
            .timeout(const Duration(seconds: 90));
        if (k != null) _kitById[id] = k;
      } catch (e) {
        debugPrint('[Explorer3D] kit "$id" dilewati: $e');
      }
    }
    // karakter: pemain, penjaga (id bukan bentuk dasar), hewan
    final Set<String> chars = <String>{
      ...baseChars,
      for (final WorldKit k in _kitById.values) ...[k.enemy ?? '', ...k.pets],
    }..removeWhere((c) => c.isEmpty || _builtinEnemies.contains(c) || !CharacterLibrary.validId(c));
    final List<String> charIds = chars.toList();
    final double charStart = worldIds.isEmpty ? 0.04 : 0.46;
    final double charSpan = 0.64 - charStart;
    for (int ci = 0; ci < charIds.length; ci++) {
      final String id = charIds[ci];
      final double baseP = charStart + (ci / math.max(1, charIds.length)) * charSpan;
      final double spanP = charSpan / math.max(1, charIds.length);
      onProgress?.call('Mengunduh karakter 3D…', baseP);
      try {
        final CharacterKit? c = await CharacterLibrary.instance
            .load(
              id,
              onProgress: onProgress == null ? null : (p) => onProgress('Mengunduh karakter 3D…', (baseP + p.clamp(0.0, 1.0) * spanP).clamp(charStart, 0.64)),
            )
            .timeout(const Duration(seconds: 60));
        if (c != null) _charById[id] = c;
      } catch (e) {
        debugPrint('[Explorer3D] karakter "$id" dilewati: $e');
      }
    }
  }

  static const Set<String> _builtinEnemies = {'jamur', 'kumbang', 'bola', 'robot', 'kepiting'};
  final Map<String, CharacterKit> _charById = <String, CharacterKit>{};

  /// Suasana tema dasar ditimpa pengaturan kit (partikel, kupu-kupu, burung, kabut).
  ExWorld _withKit(ExWorld w, WorldKit? k) {
    if (k == null) return w;
    return w.copyWith(fx: k.fx, fxColor: k.fxColor, butterflies: k.butterflies, birds: k.birds, haze: k.fog);
  }

  /// Hewan untuk area: data.pets (paket) atau pets dari kit.
  List<String> _petsFor(WorldKit? k) {
    final dynamic p = data['pets'];
    final List<String> ids = p is List ? [for (final dynamic x in p) '$x'] : (k?.pets ?? const []);
    return [for (final String id in ids) if (_charById.containsKey(id)) id];
  }

  // ------------------------------------------------------------------ data area
  static (double, double) _sizeOf(dynamic s) => switch ('$s') {
    'kecil' || 'small' => (28.0, 32.0),
    'besar' || 'large' => (46.0, 52.0),
    _ => (36.0, 42.0),
  };

  void _parseAreas() {
    final List<Map<String, dynamic>> rooms = gMaps(data['rooms']);
    final List<Map<String, dynamic>> pool = gMaps(data['words']);
    const List<String> cycle = ['hutan', 'taman', 'pantai', 'kota', 'sekolah', 'senja', 'salju'];
    List<Map<String, dynamic>> itemsOf(Map<String, dynamic> r, int i, int n) {
      final List<Map<String, dynamic>> own = gMaps(r['items']);
      if (own.isNotEmpty) return own;
      final int per = (pool.length / math.max(1, n)).ceil();
      return pool.skip(i * per).take(math.min(6, per)).toList();
    }

    final List<Map<String, dynamic>> plan = rooms.isNotEmpty
        ? rooms
        : [
            for (int i = 0; i < math.min(3, math.max(1, (pool.length / 3).ceil())); i++) {'title': 'Area ${i + 1}', 'world': cycle[i % cycle.length], 'chests': 1, 'enemies': i + 1},
          ];
    double z0 = 0;
    for (int i = 0; i < plan.length; i++) {
      final Map<String, dynamic> r = plan[i];
      final WorldKit? kit = _kitById[_kitIdOf(r)];
      final String wk = ExWorld.all.containsKey('${r['world']}')
          ? '${r['world']}'
          : (kit != null && ExWorld.all.containsKey(kit.base) ? kit.base : cycle[i % cycle.length]);
      final ExWorld w = _withKit(ExWorld.all[wk]!, kit);
      final (double, double) sz = _sizeOf(r['size'] ?? data['size']);
      final List<_ExItem> items = [
        for (final Map<String, dynamic> m in itemsOf(r, i, plan.length).take(6))
          if (gStr(m['word'] ?? m['name']).isNotEmpty)
            _ExItem(
              name: gStr(m['word'] ?? m['name']),
              clue: gStr(m['clue'], gStr(m['meaning'])),
              info: gStr(m['info'], gStr(m['example'], gStr(m['meaning']))),
              image: gStr(m['image']).isEmpty ? null : gStr(m['image']),
              emoji: gStr(m['emoji']),
              area: i,
            ),
      ];
      final _ExArea a = _ExArea(title: gStr(r['title'], 'Area ${i + 1}'), worldKey: wk, world: w, z0: z0, w: sz.$1, l: sz.$2, items: items, enemyKind: gStr(r['enemy'], kit?.enemy ?? w.enemy));
      a.kit = kit;
      areas.add(a);
      z0 += sz.$2;
      final int chests = r['chests'] is num ? (r['chests'] as num).toInt() : 1;
      final bool last = i == plan.length - 1;
      _plan[i] = (chests > 0 || last, last, (r['enemies'] is num ? (r['enemies'] as num).toInt() : (last ? 2 : 1)).clamp(0, 3));
    }
    if (areas.isEmpty) {
      areas.add(_ExArea(title: 'Area 1', worldKey: 'hutan', world: ExWorld.all['hutan']!, z0: 0, w: 36, l: 42, items: const [], enemyKind: 'jamur'));
      _plan[0] = (true, true, 1);
    }
    findTotal = areas.fold(0, (s, a) => s + a.items.length);
  }

  /// per area: (ada peti, peti harta, jumlah penjaga)
  final Map<int, (bool, bool, int)> _plan = <int, (bool, bool, int)>{};

  // ------------------------------------------------------------------ jalan setapak
  static List<vm.Vector2> _makePath(math.Random r, _ExArea a) {
    const int n = 8;
    final double amp = a.w * 0.22;
    final double ph = r.nextDouble() * math.pi * 2;
    final double freq = 1.1 + r.nextDouble() * 0.9;
    final double shift = a.seaX != null ? -a.w * 0.12 : 0;
    final List<vm.Vector2> ctrl = <vm.Vector2>[];
    for (int i = 0; i <= n; i++) {
      final double t = i / n;
      final double taper = math.sin(math.pi * t);
      double x = (math.sin(t * math.pi * freq + ph) * amp + (r.nextDouble() - 0.5) * 2) * taper + shift * taper;
      x = x.clamp(a.minX + 2.5, a.maxX - 2.5);
      ctrl.add(vm.Vector2(x, a.z0 + 0.2 + t * (a.l - 0.9)));
    }
    final List<vm.Vector2> out = <vm.Vector2>[];
    for (int i = 0; i < n; i++) {
      final vm.Vector2 p0 = ctrl[math.max(0, i - 1)], p1 = ctrl[i], p2 = ctrl[i + 1], p3 = ctrl[math.min(n, i + 2)];
      for (int k = 0; k < 4; k++) {
        final double t = k / 4, t2 = t * t, t3 = t2 * t;
        out.add((p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5);
      }
    }
    out.add(ctrl.last);
    return out;
  }

  static vm.Vector2 _pathAt(List<vm.Vector2> p, double t) {
    final double f = t.clamp(0.0, 1.0) * (p.length - 1);
    final int i = math.min(p.length - 2, f.floor());
    final double k = f - i;
    return p[i] + (p[i + 1] - p[i]) * k;
  }

  static vm.Vector2 _pathDir(List<vm.Vector2> p, double t) {
    final vm.Vector2 d = _pathAt(p, t + 0.02) - _pathAt(p, t - 0.02);
    return d.length < 1e-6 ? vm.Vector2(0, 1) : d.normalized();
  }

  static double _segDist2(double px, double pz, vm.Vector2 a, vm.Vector2 b) {
    final double dx = b.x - a.x, dz = b.y - a.y;
    final double l2 = dx * dx + dz * dz;
    double t = l2 <= 1e-9 ? 0 : ((px - a.x) * dx + (pz - a.y) * dz) / l2;
    t = t.clamp(0.0, 1.0);
    final double ex = a.x + dx * t - px, ez = a.y + dz * t - pz;
    return ex * ex + ez * ez;
  }

  static double _segDist(double px, double pz, vm.Vector2 a, vm.Vector2 b) => math.sqrt(_segDist2(px, pz, a, b));

  static double _pathDist2(List<vm.Vector2> p, double x, double z) {
    double best = 1e9;
    for (int i = 0; i < p.length - 1; i++) {
      // lewati ruas yang jelas jauh (hemat saat membuat tekstur)
      if ((p[i].y - z).abs() > 3.5 && (p[i + 1].y - z).abs() > 3.5) continue;
      final double d2 = _segDist2(x, z, p[i], p[i + 1]);
      if (d2 < best) best = d2;
    }
    return best;
  }

  static double _pathDist(List<vm.Vector2> p, double x, double z) {
    double best = 1e9;
    for (int i = 0; i < p.length - 1; i++) {
      if ((p[i].y - z).abs() > 8 && (p[i + 1].y - z).abs() > 8) continue;
      final double d = _segDist(x, z, p[i], p[i + 1]);
      if (d < best) best = d;
    }
    return best;
  }

  // ------------------------------------------------------------------ tekstur tanah
  fs.Texture2D _groundTex(_ExArea a, double gw, int res) {
    final ExWorld w = a.world;
    final int seed = a.z0.round() + 3;
    const double hw = 1.35;
    const double pathCheck2 = (hw + 0.5) * (hw + 0.5);
    final (double, double, double)? st = a.stream;
    return Tex3D.build(res, (res * a.l / gw).round().clamp(64, 512), (u, v) {
      final double x = (u - 0.5) * gw, z = a.z0 + v * a.l;
      final double n = Tex3D.fbm(u, v, base: 6, octaves: 3, seed: seed);
      final double fine = Tex3D.noise(u * 3 % 1, v * 3 % 1, 32, seed + 9);
      Color c;
      switch (w.floor) {
        case 'snow':
          c = Tex3D.mix(w.groundA, w.groundB, n);
          if (fine > 0.86) c = Tex3D.mix(c, Colors.white, 0.8);
        case 'sand':
          c = Tex3D.mix(w.groundA, w.groundB, n);
          c = Tex3D.mix(c, const Color(0xFFD9BE8C), (math.sin(z * 2.2 + n * 6) * 0.5 + 0.5) * 0.12);
          final double sx = a.seaX ?? 1e9;
          if (x > sx - 6) c = Tex3D.mix(c, const Color(0xFFCFB27E), ((x - (sx - 6)) / 6).clamp(0.0, 1.0) * 0.7);
        case 'paving':
          final double tx = (x / 1.6) - (x / 1.6).floorToDouble(), tz = (z / 1.6) - (z / 1.6).floorToDouble();
          final double edge = math.min(math.min(tx, 1 - tx), math.min(tz, 1 - tz));
          final int cell = ((x / 1.6).floor() * 7 + (z / 1.6).floor() * 13) & 7;
          c = Tex3D.mix(w.groundA, w.groundB, cell / 7 * 0.6 + n * 0.4);
          if (edge < 0.05) c = Tex3D.mix(c, const Color(0xFFC9C1B4), 0.7);
        case 'field':
          c = Tex3D.mix(w.groundA, w.groundB, n * 0.6 + (((z / 3).floor()).isEven ? 0.35 : 0.0));
          final double bx = (x.abs() - (a.w / 2 - 1.6)).abs();
          if (bx < 0.09 && x.abs() < a.w / 2) c = Tex3D.mix(c, Colors.white, 0.85);
        case 'tiles':
          final bool chk = (((x / 2).floor() + (z / 2).floor()) & 1) == 0;
          c = Tex3D.mix(chk ? w.groundA : w.groundB, Colors.white, n * 0.15);
        default:
          c = Tex3D.mix(w.groundA, w.groundB, n);
          if (fine > 0.82) c = Tex3D.mix(c, Colors.white, (fine - 0.82) * 1.2);
          if (fine < 0.14) c = Tex3D.mix(c, Colors.black, (0.14 - fine) * 0.6);
      }
      // jalan setapak
      final double d2 = _pathDist2(a.path, x, z);
      if (d2 < pathCheck2) {
        final double d = math.sqrt(d2);
        final double pn = Tex3D.fbm(u, v, base: 10, octaves: 2, seed: seed + 5);
        Color pc = Tex3D.mix(w.pathA, w.pathB, pn);
        switch (w.pathKind) {
          case 'brick':
            final double bz = (z / 0.5) - (z / 0.5).floorToDouble();
            final double bxx = ((x + ((z / 0.5).floor().isEven ? 0.25 : 0)) / 0.5);
            if (bz < 0.1 || bxx - bxx.floorToDouble() < 0.06) pc = Tex3D.mix(pc, const Color(0xFFC88E77), 0.6);
          case 'road':
            if (d < 0.09 && (z * 0.8).floor().isEven) pc = const Color(0xFFF6F3EA);
          case 'concrete':
            final double cz = (z / 2) - (z / 2).floorToDouble();
            if (cz < 0.03) pc = Tex3D.mix(pc, const Color(0xFFBDBDB8), 0.6);
          default:
            break;
        }
        final bool hard = w.pathKind == 'road' || w.pathKind == 'brick' || w.pathKind == 'concrete' || w.pathKind == 'carpet';
        if (d < hw) {
          c = pc;
        } else if (hard) {
          c = d < hw + 0.22 ? Tex3D.mix(pc, Colors.white, 0.55) : c; // tepi trotoar
        } else {
          c = Tex3D.mix(pc, c, (d - hw) / 0.5);
        }
      }
      // tepi sungai
      if (st != null) {
        final double dz = (z - st.$1).abs() - st.$2;
        if (dz < 0.6 && dz > -0.2) c = Tex3D.mix(c, const Color(0xFF9C8E6E), 0.5);
      }
      return c;
    });
  }

  fs.Texture2D _water() => _waterTex ??= Tex3D.build(96, 96, (u, v) {
    final double n = Tex3D.fbm(u, v, base: 4, octaves: 4, seed: 77);
    final double s = Tex3D.noise(u, v, 16, 81);
    Color c = Tex3D.mix(const Color(0xFF7FC4E6), const Color(0xFFA9DDF2), n);
    if (s > 0.78) c = Tex3D.mix(c, Colors.white, (s - 0.78) * 2.2);
    return c;
  });

  fs.Node _waterPlane(double w, double d, vm.Vector3 at, {Color tint = Colors.white, double speed = 1, double tile = 4, bool round = false}) {
    final fs.TextureTransform tt = fs.TextureTransform(scale: vm.Vector2(w / tile, d / tile));
    final fs.PhysicallyBasedMaterial m = Arcade3D.mat(tint, rough: 0.12, glow: 0.08)
      ..baseColorTexture = _water()
      ..baseColorTextureTransform = tt
      ..depthLayer = 1;
    _waters.add((m, tt, speed));
    final fs.Geometry g = round ? fs.CylinderGeometry(bottomRadius: w / 2, topRadius: w / 2, height: 0.02, radialSegments: 32) : fs.PlaneGeometry(width: w, depth: d);
    return Arcade3D.mesh(g, m)..position = at;
  }

  // ================================================================== AREA
  Future<void> _buildArea(int i) async {
    final _ExArea a = areas[i];
    final ExWorld w = a.world;
    final math.Random r = math.Random(i * 97 + 5 + a.worldKey.length * 13);
    double rr(double x, double y) => x + r.nextDouble() * (y - x);
    Color pick(List<Color> l) => l[r.nextInt(l.length)];
    final fs.Node root = fs.Node(name: 'area$i');
    scene.add(root);
    a.root = root;
    final int dense = switch (q) {
      Quality3D.low => 1,
      Quality3D.medium => 2,
      Quality3D.high => 3,
    };
    final double cz = a.z0 + a.l / 2;
    if (a.worldKey == 'pantai') a.seaX = a.w / 2 - 5;
    a.path = _makePath(r, a);

    // ---- posisi benda di tepi jalan, peti, sungai, jalur penjaga
    final int n = a.items.length;
    final List<double> ts = [for (int k = 0; k < n; k++) n == 1 ? 0.45 : 0.20 + k * (0.58 / (n - 1))];
    for (int k = 0; k < n; k++) {
      final vm.Vector2 p = _pathAt(a.path, ts[k]);
      final vm.Vector2 d = _pathDir(a.path, ts[k]);
      final double side = k.isEven ? 1 : -1;
      final double x = (p.x + d.y * side * 3.0).clamp(a.minX + 1.2, a.maxX - 1.2);
      final double z = p.y - d.x * side * 3.0;
      a.items[k].pos = vm.Vector3(x, 0, z);
    }
    final (bool, bool, int) plan = _plan[i] ?? (true, false, 1);
    if (plan.$1) {
      const double tc = 0.88;
      final vm.Vector2 p = _pathAt(a.path, tc);
      final vm.Vector2 d = _pathDir(a.path, tc);
      final double side = n.isEven ? 1 : -1;
      final vm.Vector3 at = vm.Vector3((p.x + d.y * side * 3.4).clamp(a.minX + 1.4, a.maxX - 1.4), 0, p.y - d.x * side * 3.4);
      a.chest = _buildChest(i, at, plan.$2);
    }
    final List<double> mids = [for (int k = 0; k < n - 1; k++) (ts[k] + ts[k + 1]) / 2];
    if (mids.isEmpty) mids.addAll(const [0.3, 0.6]);
    double? streamT;
    if (w.floor == 'grass' && w.pathKind == 'dirt') {
      streamT = mids.reduce((x, y) => (x - 0.45).abs() < (y - 0.45).abs() ? x : y);
      final vm.Vector2 sp = _pathAt(a.path, streamT);
      a.stream = (sp.y, 1.05, sp.x);
    }
    final List<double> laneTs = [...mids.where((m) => m != streamT), 0.95]..sort((x, y) => ((x - 0.55).abs()).compareTo((y - 0.55).abs()));
    final List<double> laneZ = [for (final double t in laneTs.take(plan.$3)) _pathAt(a.path, t).y];

    // ---- tanah
    final double gw = a.w + 40;
    final int res = q == Quality3D.high ? 224 : (q == Quality3D.medium ? 160 : 128);
    final WorldKit? wkit = a.kit;
    final fs.Texture2D? kitGround = wkit?.ground;
    if (wkit != null && kitGround != null) {
      // tanah realistis dari kit (diulang) + jalan setapak berupa pita bertekstur
      final fs.PhysicallyBasedMaterial gm = Arcade3D.mat(wkit.groundTint, rough: 0.95)
        ..baseColorTexture = kitGround
        ..baseColorTextureTransform = fs.TextureTransform(scale: vm.Vector2(gw / wkit.groundTile, a.l / wkit.groundTile));
      root.add(Arcade3D.mesh(fs.PlaneGeometry(width: gw, depth: a.l + 0.05), gm)..position = vm.Vector3(0, 0, cz));
      final fs.Texture2D? pt = wkit.path;
      final fs.PhysicallyBasedMaterial pm = Arcade3D.mat(pt == null ? w.pathA : Colors.white, rough: 0.95)..depthLayer = 1;
      if (pt != null) {
        pm.baseColorTexture = pt;
        // tepi jalan tak beraturan (alpha tekstur) → menyatu dengan tanah
        if (wkit.pathMask) pm.alphaMode = fs.AlphaMode.mask;
      }
      root.add(Arcade3D.mesh(_ribbon(a.path, (wkit.pathWidth ?? 2.7) / 2, wkit.pathTile), pm));
    } else {
      final fs.PhysicallyBasedMaterial groundM = Arcade3D.mat(Colors.white, rough: 0.95)..baseColorTexture = _groundTex(a, gw, res);
      root.add(Arcade3D.mesh(fs.PlaneGeometry(width: gw, depth: a.l + 0.05), groundM)..position = vm.Vector3(0, 0, cz));
    }
    if (i == 0) {
      // tanah di depan area pertama (di belakang kamera)
      final fs.PhysicallyBasedMaterial fm = Arcade3D.mat(w.groundA, rough: 0.95);
      root.add(Arcade3D.mesh(fs.PlaneGeometry(width: gw, depth: 24), fm)..position = vm.Vector3(0, -0.01, a.z0 - 12));
    }
    if (i == areas.length - 1) {
      final fs.PhysicallyBasedMaterial fm = Arcade3D.mat(w.groundA, rough: 0.95);
      root.add(Arcade3D.mesh(fs.PlaneGeometry(width: gw, depth: 30), fm)..position = vm.Vector3(0, -0.01, a.z0 + a.l + 15));
    }

    // ---- penghalang ruang (bebas = tidak bertabrakan dengan jalan, benda, sungai, jalur penjaga)
    bool free(double x, double z, double rad, {bool nearPath = false}) {
      if (x - rad < a.minX + 0.5 || x + rad > a.maxX + 0.5 || z - rad < a.z0 + 2.5 || z + rad > a.z0 + a.l - 3) return false;
      if (!nearPath && _pathDist(a.path, x, z) < rad + 1.9) return false;
      for (final _ExItem it in a.items) {
        if ((it.pos.x - x) * (it.pos.x - x) + (it.pos.z - z) * (it.pos.z - z) < (rad + 2.2) * (rad + 2.2)) return false;
      }
      final _ExChest? c = a.chest;
      if (c != null && (c.pos.x - x) * (c.pos.x - x) + (c.pos.z - z) * (c.pos.z - z) < (rad + 2.4) * (rad + 2.4)) return false;
      for (final (double, double, double) s in a.solids) {
        if ((s.$1 - x) * (s.$1 - x) + (s.$2 - z) * (s.$2 - z) < (s.$3 + rad + 0.8) * (s.$3 + rad + 0.8)) return false;
      }
      for (final double lz in laneZ) {
        if ((z - lz).abs() < rad + 1.2) return false;
      }
      final (double, double, double)? st = a.stream;
      if (st != null && (z - st.$1).abs() < st.$2 + rad + 0.8) return false;
      return true;
    }

    vm.Vector2? spot(double rad, {int tries = 40, bool nearPath = false}) {
      for (int k = 0; k < tries; k++) {
        final double x = rr(a.minX, a.maxX), z = rr(a.z0 + 2, a.z0 + a.l - 2);
        if (free(x, z, rad, nearPath: nearPath)) return vm.Vector2(x, z);
      }
      return null;
    }

    void solid(double x, double z, double rad) => a.solids.add((x, z, rad));
    void occluder(List<ExPart> parts, double x, double z, double rad, {double rot = 0, double s = 1}) {
      final fs.Node nd = kit.node(parts, ExKit.at(x, z, rotY: rot, s: s));
      root.add(nd);
      a.occ.add(_Occ(nd, x, z, rad * s));
      solid(x, z, rad * s * 0.6);
    }

    void deco(List<ExPart> parts, double x, double z, {double rot = 0, double s = 1, double y = 0}) => kit.inst(parts, ExKit.at(x, z, rotY: rot, s: s, y: y));

    // ---- sungai + jembatan
    final (double, double, double)? st = a.stream;
    if (st != null) {
      root.add(_waterPlane(gw, st.$2 * 2, vm.Vector3(0, 0.03, st.$1), tint: const Color(0xFFDDF1FF), speed: 1.4));
      a.water.add(Rect.fromLTRB(-a.w / 2, st.$1 - st.$2, a.w / 2, st.$1 + st.$2));
      root.add(kit.node(kit.bridge(st.$2 * 2 + 1.6), ExKit.at(st.$3, st.$1)));
      // tepi sungai: batu kit (bila ada) dipasang di _kitDecor
      for (double x = -gw / 2; x < gw / 2 && (wkit == null || wkit.role('shore').isEmpty); x += 1.3) {
        if ((x - st.$3).abs() < 1.8) continue;
        for (final double s in const [-1, 1]) {
          deco(kit.boulder(rr(0.25, 0.5), pick(const [Color(0xFFA39C90), Color(0xFFB7AFA2)])), x + rr(-0.4, 0.4), st.$1 + s * (st.$2 + 0.1));
        }
      }
    }

    // ---- laut (pantai)
    final double? sea = a.seaX;
    if (sea != null) {
      root.add(_waterPlane(80, a.l + 0.1, vm.Vector3(sea + 40, 0.03, cz), tint: const Color(0xFFCFF0F2), speed: 0.9, tile: 6));
      final fs.PhysicallyBasedMaterial foam = Arcade3D.mat(const Color(0xFFFFFFFF), rough: 0.6, glow: 0.1)..depthLayer = 2;
      root.add(Arcade3D.mesh(fs.PlaneGeometry(width: 0.7, depth: a.l), foam)..position = vm.Vector3(sea + 0.2, 0.04, cz));
      a.water.add(Rect.fromLTRB(sea, a.z0, a.w / 2 + 10, a.z0 + a.l));
    }

    if (wkit != null && wkit.props.isNotEmpty) {
      _kitDecor(a, i, wkit, r, gw, root, spot, solid);
    } else {
      // ---- landmark & hiasan per tema
      final double area2 = a.w * a.l / (36 * 42); // relatif ukuran sedang
      int cnt(num base) => math.max(1, (base * area2).round());
      switch (a.worldKey) {
        case 'hutan':
          final vm.Vector2? pond = spot(3.6);
          if (pond != null) {
            root.add(_waterPlane(6.6, 6.6, vm.Vector3(pond.x, 0.03, pond.y), tint: const Color(0xFFDDF1FF), round: true, tile: 3));
            for (int k = 0; k < 12; k++) {
              final double an = k / 12 * math.pi * 2;
              deco(kit.boulder(rr(0.3, 0.55), const Color(0xFFA39C90)), pond.x + math.cos(an) * 3.3, pond.y + math.sin(an) * 3.3);
            }
            a.water.add(Rect.fromCircle(center: Offset(pond.x, pond.y), radius: 3.2));
            solid(pond.x, pond.y, 3.3);
          }
          for (int k = 0; k < cnt(3 + dense * 2); k++) {
            final vm.Vector2? p = spot(1.2);
            if (p == null) break;
            final double h = rr(4.5, 7.5);
            occluder(r.nextBool() ? kit.pine(h, pick(w.trees)) : kit.roundTree(h * 0.8, pick(w.greens)), p.x, p.y, 1.4, rot: rr(0, 6.28));
          }
          for (int k = 0; k < cnt(3); k++) {
            final vm.Vector2? p = spot(0.6);
            if (p != null) deco(kit.mushrooms(pick(const [Color(0xFFE76F6A), Color(0xFFF2A65A), Color(0xFFB98ADB)])), p.x, p.y, rot: rr(0, 6.28));
          }
          for (int k = 0; k < cnt(2); k++) {
            final vm.Vector2? p = spot(1.3);
            if (p != null) {
              deco(kit.log(), p.x, p.y, rot: rr(0, 6.28));
              solid(p.x, p.y, 0.9);
            }
          }
        case 'senja':
          for (int k = 0; k < cnt(3 + dense); k++) {
            final vm.Vector2? p = spot(1.2);
            if (p == null) break;
            occluder(kit.roundTree(rr(4, 6), pick(w.trees)), p.x, p.y, 1.4, rot: rr(0, 6.28));
          }
          for (int k = 0; k < cnt(4); k++) {
            final vm.Vector2 p = _pathAt(a.path, 0.08 + k * 0.24);
            final vm.Vector2 d = _pathDir(a.path, 0.08 + k * 0.24);
            final double s = k.isEven ? 1 : -1;
            root.add(kit.node(kit.lamp(glow: const Color(0xFFFFD39A)), ExKit.at(p.x + d.y * s * 2.1, p.y - d.x * s * 2.1)));
          }
          for (int k = 0; k < cnt(4); k++) {
            final vm.Vector2? p = spot(1.0);
            if (p != null) {
              deco(kit.boulder(rr(0.7, 1.3), pick(const [Color(0xFFB39E86), Color(0xFFA48E78)])), p.x, p.y);
              solid(p.x, p.y, 0.9);
            }
          }
        case 'salju':
          final vm.Vector2? frozen = spot(3.8);
          if (frozen != null) {
            final fs.PhysicallyBasedMaterial ice = Arcade3D.mat(const Color(0xFFD8ECFA), rough: 0.08, glow: 0.06)..depthLayer = 1;
            root.add(Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 3.6, topRadius: 3.6, height: 0.04, radialSegments: 28), ice)..position = vm.Vector3(frozen.x, 0.02, frozen.y));
            a.water.add(Rect.fromCircle(center: Offset(frozen.x, frozen.y), radius: 3.6));
          }
          for (int k = 0; k < cnt(4 + dense * 2); k++) {
            final vm.Vector2? p = spot(1.2);
            if (p == null) break;
            occluder(kit.pine(rr(4.5, 7.5), pick(w.trees), snowy: true), p.x, p.y, 1.4, rot: rr(0, 6.28));
          }
          for (int k = 0; k < cnt(2 + dense); k++) {
            final vm.Vector2? p = spot(0.8);
            if (p != null) {
              root.add(kit.node(kit.snowman(), ExKit.at(p.x, p.y, rotY: rr(-0.6, 0.6) + math.pi)));
              solid(p.x, p.y, 0.6);
            }
          }
          for (int k = 0; k < cnt(4); k++) {
            final vm.Vector2? p = spot(1.0);
            if (p != null) {
              deco(kit.boulder(rr(0.6, 1.2), const Color(0xFFAEB6C4), snowy: true), p.x, p.y);
              solid(p.x, p.y, 0.8);
            }
          }
        case 'museum':
          for (double z = a.z0 + 5; z < a.z0 + a.l - 4; z += 7) {
            for (final double x in [a.minX + 1.5, a.maxX - 1.5]) {
              if (free(x, z, 0.8, nearPath: true)) occluder(kit.column(), x, z, 0.8);
            }
          }
          for (int k = 0; k < cnt(5); k++) {
            final vm.Vector2? p = spot(0.8);
            if (p != null) {
              root.add(kit.node(kit.artPlinth(pick(const [Color(0xFFF5A8C8), Color(0xFFAAB6FF), Color(0xFF9FDDB8), Color(0xFFF6C77A)])), ExKit.at(p.x, p.y)));
              solid(p.x, p.y, 0.7);
            }
          }
        case 'kota':
          final vm.Vector2? plaza = spot(2.8);
          if (plaza != null) {
            root.add(kit.node(kit.fountain(), ExKit.at(plaza.x, plaza.y)));
            root.add(_waterPlane(3.9, 3.9, vm.Vector3(plaza.x, 0.52, plaza.y), tint: const Color(0xFFE6F6FF), round: true, tile: 2));
            solid(plaza.x, plaza.y, 2.4);
            a.water.add(Rect.fromCircle(center: Offset(plaza.x, plaza.y), radius: 2.2));
          }
          for (double t = 0.06; t < 0.97; t += 0.12) {
            final vm.Vector2 p = _pathAt(a.path, t);
            final vm.Vector2 d = _pathDir(a.path, t);
            final double s = ((t * 100).round() ~/ 12).isEven ? 1 : -1;
            final double x = p.x + d.y * s * 2.2, z = p.y - d.x * s * 2.2;
            root.add(kit.node(kit.lamp(), ExKit.at(x, z)));
            solid(x, z, 0.2);
          }
          for (int k = 0; k < cnt(3 + dense); k++) {
            final vm.Vector2? p = spot(1.1);
            if (p == null) break;
            occluder([...kit.roundTree(rr(3.2, 4.2), pick(w.trees)), (kit.cyl, ExKit.m(0, 0.25, 0, sx: 1.6, sy: 0.5, sz: 1.6), const Color(0xFFE3D7C6), 0.0)], p.x, p.y, 1.2);
          }
          for (int k = 0; k < cnt(3); k++) {
            final vm.Vector2? p = spot(0.9, nearPath: true);
            if (p != null) {
              deco(kit.bench(const Color(0xFF8AA7E0)), p.x, p.y, rot: rr(0, 6.28));
              solid(p.x, p.y, 0.7);
            }
          }
        case 'pantai':
          for (int k = 0; k < cnt(3 + dense * 2); k++) {
            final vm.Vector2? p = spot(1.0);
            if (p == null) break;
            occluder(kit.palm(rr(4.5, 6.5)), p.x, p.y, 1.2, rot: rr(0, 6.28));
          }
          for (int k = 0; k < cnt(3); k++) {
            final vm.Vector2? p = spot(1.4);
            if (p != null) occluder(kit.umbrella(pick(const [Color(0xFFF5A8C8), Color(0xFF8FD3E8), Color(0xFFF6C77A), Color(0xFFAAB6FF)])), p.x, p.y, 1.3);
          }
          final vm.Vector2? castle = spot(1.2);
          if (castle != null) {
            deco(kit.sandcastle(), castle.x, castle.y, rot: rr(0, 6.28));
            solid(castle.x, castle.y, 1.0);
          }
          for (int k = 0; k < 14; k++) {
            deco([(kit.ball, ExKit.m(0, 0.04, 0, sx: 0.2, sy: 0.08, sz: 0.16), pick(const [Color(0xFFF7D6C8), Color(0xFFF2E6D8), Color(0xFFE9B7B0)]), 0.0)], rr(a.minX, a.maxX), rr(a.z0 + 1, a.z0 + a.l - 1));
          }
          for (double z = a.z0 + 2; z < a.z0 + a.l; z += rr(4, 7)) {
            deco(kit.boulder(rr(0.6, 1.1), const Color(0xFFA9A195)), sea! + rr(0.6, 1.6), z);
          }
        case 'taman':
          final vm.Vector2? f = spot(2.8);
          if (f != null) {
            root.add(kit.node(kit.fountain(), ExKit.at(f.x, f.y)));
            root.add(_waterPlane(3.9, 3.9, vm.Vector3(f.x, 0.52, f.y), tint: const Color(0xFFE6F6FF), round: true, tile: 2));
            solid(f.x, f.y, 2.4);
            a.water.add(Rect.fromCircle(center: Offset(f.x, f.y), radius: 2.2));
          }
          final vm.Vector2? sw = spot(2.2);
          if (sw != null) occluder(kit.swing(), sw.x, sw.y, 1.6, rot: rr(-0.5, 0.5));
          for (int k = 0; k < cnt(3 + dense * 2); k++) {
            final vm.Vector2? p = spot(1.2);
            if (p == null) break;
            occluder(kit.roundTree(rr(3.8, 5.4), pick(w.trees)), p.x, p.y, 1.3, rot: rr(0, 6.28));
          }
          for (int k = 0; k < cnt(4 + dense); k++) {
            final vm.Vector2? p = spot(1.0);
            if (p != null) deco(kit.flowers(r, const Color(0xFF6FAE55), const [Color(0xFFF5A8C8), Color(0xFFF6C77A), Color(0xFFAAB6FF), Color(0xFFFFFFFF)], n: 9), p.x, p.y);
          }
          for (int k = 0; k < cnt(3); k++) {
            final vm.Vector2? p = spot(0.9, nearPath: true);
            if (p != null) {
              deco(kit.bench(const Color(0xFFE08A6E)), p.x, p.y, rot: rr(0, 6.28));
              solid(p.x, p.y, 0.7);
            }
          }
        case 'sekolah':
          final vm.Vector2? fp = spot(1.2);
          if (fp != null) {
            root.add(kit.node(kit.flagPole(), ExKit.at(fp.x, fp.y)));
            final fs.Node fl = kit.node(kit.flag(), ExKit.at(fp.x + 0.06, fp.y, y: 5.8));
            root.add(fl);
            a.flags.add(fl);
            solid(fp.x, fp.y, 0.8);
          }
          final vm.Vector2? hp = spot(1.2);
          if (hp != null) occluder(kit.hoop(), hp.x, hp.y, 0.9, rot: rr(0, 6.28));
          for (int k = 0; k < cnt(3 + dense); k++) {
            final vm.Vector2? p = spot(1.2);
            if (p == null) break;
            occluder(kit.roundTree(rr(4, 5.5), pick(w.trees)), p.x, p.y, 1.3, rot: rr(0, 6.28));
          }
          for (int k = 0; k < cnt(3); k++) {
            final vm.Vector2? p = spot(0.9, nearPath: true);
            if (p != null) {
              deco(kit.bench(const Color(0xFF8AA7E0)), p.x, p.y, rot: rr(0, 6.28));
              solid(p.x, p.y, 0.7);
            }
          }
      }
      // rumput & bunga kecil di alam
      if (w.floor == 'grass' || w.floor == 'field') {
        for (int k = 0; k < cnt(16 * dense); k++) {
          final double x = rr(a.minX, a.maxX), z = rr(a.z0 + 0.5, a.z0 + a.l - 0.5);
          if (_pathDist(a.path, x, z) < 1.8) continue;
          deco(kit.tuft(pick(w.greens)), x, z, rot: rr(0, 6.28), s: rr(0.8, 1.5));
        }
        if (q != Quality3D.low && w.floor == 'grass') {
          for (int k = 0; k < cnt(6 * dense); k++) {
            final double x = rr(a.minX, a.maxX), z = rr(a.z0 + 0.5, a.z0 + a.l - 0.5);
            if (_pathDist(a.path, x, z) < 1.8) continue;
            deco(kit.flowers(r, pick(w.greens), const [Color(0xFF8FB3F2), Color(0xFFF4F1F8), Color(0xFFF2D36B), Color(0xFFF5A8C8)], n: 4, spread: 0.5), x, z);
          }
        }
      }

      // ---- tepi area: rendah di sisi dalam, tinggi jauh di luar (kamera tak pernah di belakangnya)
      _boundary(a, i, r, gw, deco);
    }

    // ---- tiang benda
    for (final _ExItem it in a.items) {
      final WorldProp? ped = a.kit?.pedestal;
      if (ped != null) {
        root.add(_propNode(ped, ExKit.at(it.pos.x, it.pos.z, rotY: rr(-0.3, 0.3))));
      } else {
        root.add(kit.node(kit.pedestal(w.pedestal), ExKit.at(it.pos.x, it.pos.z, rotY: rr(-0.3, 0.3))));
      }
      solid(it.pos.x, it.pos.z, 1.05);
      it.signMat = Arcade3D.mat(Colors.white, rough: 0.85, glow: 0.12);
      it.sign = Arcade3D.mesh(fs.PlaneGeometry(width: 1.5, depth: 1.08), it.signMat)
        ..position = it.pos + vm.Vector3(0, 2.0, 0)
        ..rotation = Arcade3D.rotX(-math.pi / 2)
        ..visible = false;
      scene.add(it.sign);
    }
    final _ExChest? ch = a.chest;
    if (ch != null) solid(ch.pos.x, ch.pos.z, ch.treasure ? 1.35 : 1.15);

    // ---- gerbang
    final double gz = a.z0 + a.l;
    final bool paved = w.floor == 'paving' || w.floor == 'tiles' || w.floor == 'field';
    final Color postC = paved ? const Color(0xFFB9BEE6) : const Color(0xFF7E5A3C);
    for (final double dx in const [-1.7, 1.7]) {
      root.add(Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 0.22, topRadius: 0.18, height: 3.6, radialSegments: 10), kit.mat(postC))..position = vm.Vector3(dx, 1.8, gz));
      solid(dx, gz, 0.5);
    }
    root.add(Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(4.1, 0.32, 0.36)), kit.mat(postC))..position = vm.Vector3(0, 3.5, gz));
    if (!paved) {
      for (final double dx in const [-1.5, -0.6, 0.5, 1.4]) {
        root.add(Arcade3D.mesh(kit.ball, kit.mat(w.snow ? const Color(0xFFE9EFF6) : const Color(0xFF6AA060)))
          ..position = vm.Vector3(dx, 3.7, gz - 0.05)
          ..scale = vm.Vector3(1.1, 0.64, 0.8));
      }
    }
    a.lockMat = Arcade3D.mat(const Color(0xFFFFE7A8), rough: 0.4, glow: 0.4);
    final fs.Node door = fs.Node(name: 'door$i');
    door.add(Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(3.1, 3.0, 0.16)), kit.mat(paved ? const Color(0xFFDCE1FF) : const Color(0xFFA27A52))));
    for (final double y in const [-0.9, 0.0, 0.9]) {
      door.add(Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(3.14, 0.08, 0.2)), kit.mat(paved ? const Color(0xFFB9BEE6) : const Color(0xFF8A6442)))..position = vm.Vector3(0, y, 0));
    }
    door.add(Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(0.5, 0.46, 0.22)), a.lockMat)..position = vm.Vector3(0, -0.1, -0.06));
    door.position = vm.Vector3(0, 1.5, gz);
    root.add(door);
    a.door = door;

    // ---- musuh (monster beranimasi dari pustaka, atau bentuk dasar)
    final CharacterKit? ek = _charById[a.enemyKind];
    final int tex = q == Quality3D.high ? 1024 : 512;
    for (int k = 0; k < laneZ.length; k++) {
      final double z = laneZ[k];
      fs.Node e;
      AnimRig? erg;
      if (ek != null) {
        e = fs.Node(name: 'enemy');
        try {
          final (fs.Node hold, fs.Node model) = await ek.build(maxTexture: tex, extraScale: 1 + k * 0.06);
          e.add(hold);
          erg = ek.rig(model, fallback: _monsterClips);
          erg.loop(erg.has('walk') ? 'walk' : (erg.has('run') ? 'run' : 'idle'));
          erg.update(1);
        } catch (err) {
          debugPrint('[Explorer3D] monster "${a.enemyKind}" gagal: $err');
          e = _enemyNode('', w);
          erg = null;
        }
      } else {
        e = _enemyNode(a.enemyKind, w);
      }
      scene.add(e);
      a.enemies.add(_ExEnemy(i, e, vm.Vector3(a.minX + 1.0, 0, z), vm.Vector3(a.maxX - 1.0, 0, z), 1.5 + k * 0.35 + rules.difficulty * 0.9, a.enemyKind, rig: erg, flyer: ek?.flyer ?? false)..t = k * 0.37);
    }
    // ---- hewan peliharaan (hiasan)
    final List<String> pets = _petsFor(a.kit);
    for (int k = 0; k < math.min(2, pets.length * 2) && pets.isNotEmpty; k++) {
      final CharacterKit pk = _charById[pets[k % pets.length]]!;
      final vm.Vector2? at = spot(0.8, nearPath: true);
      if (at == null) break;
      try {
        final (fs.Node hold, fs.Node model) = await pk.build(maxTexture: tex);
        final fs.Node n = fs.Node(name: 'pet')..add(hold);
        final AnimRig rg = pk.rig(model, fallback: _monsterClips);
        rg.loop('idle');
        rg.update(1);
        scene.add(n);
        a.pets.add(_ExPet(i, n, rg, vm.Vector3(at.x, 0, at.y), rr(0.9, 1.3))..wait = rr(0.5, 3));
      } catch (err) {
        debugPrint('[Explorer3D] hewan "${pk.id}" gagal: $err');
      }
    }
    root.add(kit.flush('decor$i'));
  }

  final math.Random _petRnd = math.Random(23);

  /// Putar sudut [a] ke [b] lewat jalur terpendek.
  static double _turnTo(double a, double b, double k) {
    double d = b - a;
    while (d > math.pi) {
      d -= math.pi * 2;
    }
    while (d < -math.pi) {
      d += math.pi * 2;
    }
    return a + d * math.min(1.0, k);
  }

  static const Map<String, List<String>> _playerClips = {
    'run': ['Running_A', 'Running', 'Run', 'run'],
    'jump': ['Jump_Full_Short', 'Jump', 'jump'],
    'idle': ['Idle', 'idle'],
    'win': ['Cheer', 'Dance', 'Victory', 'Wave'],
    'hit': ['Hit_A', 'HitReact', 'HitRecieve', 'No', 'Hit'],
    'use': ['Interact', 'PickUp', 'Use_Item', 'ThumbsUp', 'Yes'],
  };

  static const Map<String, List<String>> _monsterClips = {
    'idle': ['Idle', 'Flying_Idle'],
    'walk': ['Walk', 'Flying_Idle', 'Run'],
    'run': ['Run', 'Fast_Flying', 'Walk'],
    'hit': ['HitReact', 'HitRecieve', 'Hit'],
    'win': ['Dance', 'Yes', 'Wave'],
  };

  // ------------------------------------------------------------------ kit dunia: penempatan benda
  /// Pita jalan setapak bertekstur mengikuti garis [p] (lebar 2·[hw], tekstur diulang tiap [tile] m).
  fs.Geometry _ribbon(List<vm.Vector2> p, double hw, double tile) {
    final int n = p.length;
    final Float32List pos = Float32List(n * 2 * 3), nor = Float32List(n * 2 * 3), uv = Float32List(n * 2 * 2);
    final List<int> idx = <int>[];
    double len = 0;
    for (int i = 0; i < n; i++) {
      if (i > 0) len += (p[i] - p[i - 1]).length;
      final vm.Vector2 d = (p[math.min(n - 1, i + 1)] - p[math.max(0, i - 1)]);
      final vm.Vector2 t = d.length < 1e-6 ? vm.Vector2(0, 1) : d.normalized();
      final vm.Vector2 nm = vm.Vector2(t.y, -t.x);
      for (int s = 0; s < 2; s++) {
        final double side = s == 0 ? -1 : 1;
        final int k = i * 2 + s;
        pos[k * 3] = p[i].x + nm.x * hw * side;
        pos[k * 3 + 1] = 0.012;
        pos[k * 3 + 2] = p[i].y + nm.y * hw * side;
        nor[k * 3 + 1] = 1;
        uv[k * 2] = s.toDouble();
        uv[k * 2 + 1] = len / tile;
      }
      if (i > 0) {
        final int a0 = (i - 1) * 2, b0 = i * 2;
        idx.addAll([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1]);
      }
    }
    return fs.MeshGeometry.fromArrays(positions: pos, normals: nor, texCoords: uv, indices: idx);
  }

  /// Satu benda kit sebagai node (bisa disembunyikan bila menghalangi kamera).
  fs.Node _propNode(WorldProp p, vm.Matrix4 where) {
    final fs.Node n = fs.Node(name: p.node)..localTransform = where;
    for (final (fs.Geometry, fs.Material, vm.Matrix4) part in p.parts) {
      n.add(fs.Node(mesh: fs.Mesh(part.$1, part.$2))..localTransform = part.$3);
    }
    return n;
  }

  /// Hiasan area dari kit: pembatas rendah (edge), pohon tinggi di luar (tall),
  /// latar jauh (far), benda besar di dalam (interior / landmark), benda padat
  /// kecil (scatter), dan detail rumput/bunga (detail). Satu draw call per bagian
  /// untuk benda yang diinstans.
  void _kitDecor(_ExArea a, int i, WorldKit k, math.Random r, double gw, fs.Node root, vm.Vector2? Function(double rad, {int tries, bool nearPath}) spot, void Function(double x, double z, double rad) solid) {
    double rr(double x, double y) => x + r.nextDouble() * (y - x);
    final Map<(fs.Geometry, fs.Material), List<(vm.Matrix4, Color?)>> bk = <(fs.Geometry, fs.Material), List<(vm.Matrix4, Color?)>>{};
    final int dense = switch (q) {
      Quality3D.low => 1,
      Quality3D.medium => 2,
      Quality3D.high => 3,
    };
    final double area2 = a.w * a.l / (36 * 42);
    double scl(WorldProp p) => rr(p.scaleMin, p.scaleMax);
    void inst(WorldProp p, double x, double z, {double? s, double y = 0}) {
      final vm.Matrix4 m = ExKit.at(x, z, rotY: rr(0, math.pi * 2), s: s ?? scl(p), y: y);
      for (final (fs.Geometry, fs.Material, vm.Matrix4) part in p.parts) {
        (bk[(part.$1, part.$2)] ??= <(vm.Matrix4, Color?)>[]).add((m * part.$3, null));
      }
    }

    void node(WorldProp p, double x, double z) {
      final double s = scl(p);
      final fs.Node n = _propNode(p, ExKit.at(x, z, rotY: rr(0, math.pi * 2), s: s));
      root.add(n);
      if (p.isOccluder) a.occ.add(_Occ(n, x, z, p.radius * s));
      if (p.isSolid) solid(x, z, p.radius * s * 0.7);
    }

    WorldProp? pick(List<WorldProp> l) => l.isEmpty ? null : l[r.nextInt(l.length)];
    final double z0 = a.z0, z1 = a.z0 + a.l, hw = a.w / 2;
    final List<WorldProp> edge = k.role('edge'), tall = k.role('tall'), far = k.role('far');

    // ---- pembatas rendah di tepi (kamera tak pernah di belakangnya)
    final WorldProp? e0 = pick(edge);
    if (e0 != null) {
      final double step = e0.spacing ?? math.max(1.2, e0.radius * 1.8);
      for (final int sd in const [-1, 1]) {
        if (sd > 0 && a.seaX != null) continue;
        for (double z = z0 + 0.6; z < z1; z += step) {
          inst(pick(edge)!, sd * (hw + 0.4), z);
        }
      }
      for (double x = -hw - 0.4; x <= hw + 0.4; x += step) {
        if (x.abs() < 2.6 || (a.seaX != null && x > a.seaX!)) continue;
        inst(pick(edge)!, x, z1);
        if (i == 0) inst(pick(edge)!, x, z0 - 0.6);
      }
    }
    // ---- pohon / gedung tinggi di luar area
    if (tall.isNotEmpty) {
      final double tStep = tall.first.spacing ?? 3.1;
      for (final int sd in const [-1, 1]) {
        if (sd > 0 && a.seaX != null) continue;
        for (double z = z0 + 1; z < z1; z += rr(tStep * 0.85, tStep * 1.15)) {
          inst(pick(tall)!, sd * (hw + rr(2.4, 4.2)), z);
          if (q != Quality3D.low) inst(pick(tall)!, sd * (hw + rr(6, 11)), z + rr(-1, 1));
        }
      }
      if (i == 0) {
        for (double x = -hw - 8; x <= hw + 8; x += 3.2) {
          inst(pick(tall)!, x + rr(-0.5, 0.5), z0 - rr(5, 9));
        }
      }
    }
    for (final int sd in const [-1, 1]) {
      if (far.isEmpty) break;
      for (double z = z0; z < z1; z += 14) {
        inst(pick(far)!, sd * (hw + rr(16, 24)), z + rr(-3, 3));
      }
    }
    // ---- tepi sungai & kolam (batu, kerikil, alang-alang dari kit)
    final List<WorldProp> shore = k.role('shore'), floats = k.role('float');
    final (double, double, double)? st = a.stream;
    if (st != null && shore.isNotEmpty) {
      for (double x = -gw / 2; x < gw / 2; x += rr(0.9, 1.5)) {
        if ((x - st.$3).abs() < 1.8) continue;
        for (final int sd in const [-1, 1]) {
          inst(pick(shore)!, x + rr(-0.3, 0.3), st.$1 + sd * (st.$2 + rr(0.0, 0.35)));
        }
      }
    }
    for (int pi = 0; pi < k.ponds; pi++) {
      final double rad = rr(2.4, 3.3);
      final vm.Vector2? at = spot(rad + 0.6);
      if (at == null) break;
      root.add(_waterPlane(rad * 2, rad * 2, vm.Vector3(at.x, 0.03, at.y), tint: const Color(0xFFDDF1FF), round: true, tile: 3));
      a.water.add(Rect.fromCircle(center: Offset(at.x, at.y), radius: rad - 0.2));
      solid(at.x, at.y, rad + 0.1);
      final int ring = (rad * 2 * math.pi / 0.85).round();
      for (int c = 0; c < ring; c++) {
        final double an = c / ring * math.pi * 2 + rr(-0.08, 0.08);
        final WorldProp? sp = pick(shore);
        if (sp == null) break;
        final double rr0 = rad + rr(-0.05, 0.3);
        inst(sp, at.x + math.cos(an) * rr0, at.y + math.sin(an) * rr0);
      }
      for (final WorldProp f in floats) {
        for (int c = 0; c < (f.count ?? 5); c++) {
          final double an = rr(0, math.pi * 2), d = math.sqrt(r.nextDouble()) * rad * 0.75;
          inst(f, at.x + math.cos(an) * d, at.y + math.sin(an) * d, y: 0.045);
        }
      }
    }

    // ---- di dalam area
    for (final WorldProp p in k.role('landmark')) {
      final vm.Vector2? at = spot(p.radius * p.scaleMax + 0.6);
      if (at != null) node(p, at.x, at.y);
    }
    for (final WorldProp p in k.role('interior')) {
      final int n = ((p.count ?? 4) * area2 * (0.6 + dense * 0.2)).round();
      for (int c = 0; c < n; c++) {
        final vm.Vector2? at = spot(p.radius * p.scaleMax);
        if (at == null) break;
        node(p, at.x, at.y);
      }
    }
    for (final WorldProp p in k.role('scatter')) {
      final int n = ((p.count ?? 5) * area2).round();
      for (int c = 0; c < n; c++) {
        final vm.Vector2? at = spot(p.radius * p.scaleMax);
        if (at == null) break;
        final double s = scl(p);
        inst(p, at.x, at.y, s: s);
        if (p.isSolid) solid(at.x, at.y, p.radius * s * 0.7);
      }
    }
    for (final WorldProp p in k.role('detail')) {
      final int n = ((p.count ?? 20) * area2 * dense).round();
      for (int c = 0; c < n; c++) {
        final double x = rr(a.minX, a.maxX), z = rr(z0 + 0.5, z1 - 0.5);
        if (_pathDist(a.path, x, z) < 1.7) continue;
        if (a.water.any((Rect wr) => wr.inflate(0.3).contains(Offset(x, z)))) continue;
        inst(p, x, z);
      }
    }
    final fs.Node group = fs.Node(name: 'kit$i');
    bk.forEach((key, items) => group.add(Arcade3D.instances(key.$1, key.$2, items)));
    root.add(group);
  }

  void _boundary(_ExArea a, int i, math.Random r, double gw, void Function(List<ExPart>, double, double, {double rot, double s, double y}) deco) {
    final ExWorld w = a.world;
    double rr(double x, double y) => x + r.nextDouble() * (y - x);
    Color pick(List<Color> l) => l[r.nextInt(l.length)];
    final double z0 = a.z0, z1 = a.z0 + a.l, hw = a.w / 2;
    final bool nature = w.floor == 'grass' || w.floor == 'snow';
    // pagar rendah (semak / pagar / dinding) — tinggi ≤ 1,2 m
    void low(double x, double z, double rot) {
      switch (a.worldKey) {
        case 'kota' || 'sekolah':
          deco(kit.fence(1.6, const Color(0xFFF1E9DD)), x, z, rot: rot);
        case 'museum':
          deco(kit.wall(1.6, 1.1, const Color(0xFFF4F3FB)), x, z, rot: rot);
        case 'pantai':
          deco(kit.fence(1.6, const Color(0xFFC99A66)), x, z, rot: rot);
        default:
          deco(kit.bush(rr(0.8, 1.15), pick(w.snow ? const [Color(0xFFE9EFF6), Color(0xFFDCE6F0)] : w.greens)), x, z, rot: rr(0, 6.28));
      }
    }

    // benda tinggi di luar
    void tall(double x, double z) {
      switch (a.worldKey) {
        case 'kota':
          if (r.nextBool()) {
            deco(kit.house(rr(4, 5.5), rr(4, 5), rr(3.2, 4.2), pick(const [Color(0xFFF6D8C4), Color(0xFFDCE6F6), Color(0xFFF4ECC8), Color(0xFFE2F1DA)]), pick(const [Color(0xFFE59A84), Color(0xFF8AA7E0), Color(0xFFB98ADB)])), x, z, rot: x > 0 ? math.pi / 2 : -math.pi / 2);
          } else {
            deco(kit.shop(rr(4.5, 6), 4, rr(3.4, 4), pick(const [Color(0xFFFFF4E6), Color(0xFFEFF2FF), Color(0xFFFFEEF2)]), pick(const [Color(0xFFF5A8C8), Color(0xFF8FD3E8), Color(0xFFF6C77A)])), x, z, rot: x > 0 ? math.pi / 2 : -math.pi / 2);
          }
        case 'museum':
          deco(kit.wall(4, 4.5, const Color(0xFFE9E7F6)), x, z, rot: math.pi / 2);
        case 'pantai':
          deco(kit.palm(rr(5, 7.5)), x, z, rot: rr(0, 6.28));
        case 'taman' || 'sekolah':
          deco(kit.roundTree(rr(5, 7), pick(w.trees)), x, z, rot: rr(0, 6.28));
        case 'salju':
          deco(kit.pine(rr(6, 9), pick(w.trees), snowy: true), x, z, rot: rr(0, 6.28));
        default:
          deco(r.nextDouble() < 0.7 ? kit.pine(rr(6, 10), pick(w.trees)) : kit.roundTree(rr(5, 7), pick(w.greens)), x, z, rot: rr(0, 6.28));
      }
    }

    final double step = a.worldKey == 'kota' ? 6.5 : 3.0;
    for (final int s in const [-1, 1]) {
      if (s > 0 && a.seaX != null) continue; // sisi laut terbuka
      for (double z = z0 + 0.8; z < z1; z += 1.6) {
        low(s * (hw + 0.4), z, math.pi / 2);
      }
      if (a.worldKey == 'sekolah' && s < 0) {
        deco(kit.school(a.l * 0.7), -(hw + 4.6), z0 + a.l / 2, rot: -math.pi / 2);
        continue;
      }
      for (double z = z0 + 1; z < z1; z += step + rr(-0.4, 0.4)) {
        tall(s * (hw + (a.worldKey == 'kota' ? 4.2 : rr(2.6, 4.2))), z);
        if (nature) tall(s * (hw + rr(6, 11)), z + rr(-1, 1));
      }
    }
    // pagar gerbang (celah di tengah) & depan area pertama
    for (double x = -hw - 0.4; x <= hw + 0.4; x += 1.6) {
      if (x.abs() < 2.6) continue;
      if (a.seaX != null && x > a.seaX!) continue;
      low(x, z1, 0);
      if (i == 0) low(x, z0 - 0.6, 0);
    }
    if (i == 0) {
      for (double x = -hw - 8; x <= hw + 8; x += 3.2) {
        if (a.seaX != null && x > a.seaX!) continue;
        tall(x + rr(-0.5, 0.5), z0 - rr(5, 9));
      }
    }
    // latar jauh
    if (nature) {
      for (final int s in const [-1, 1]) {
        for (double z = z0; z < z1; z += 14) {
          deco(w.snow ? kit.mountain(rr(12, 18), const Color(0xFFB7C3D6)) : kit.hill(rr(6, 9), pick(w.greens)), s * (hw + rr(16, 22)), z + rr(-3, 3));
        }
      }
    }
  }

  _ExChest _buildChest(int area, vm.Vector3 at, bool treasure) {
    final fs.Node root = fs.Node(name: 'chest$area');
    final double k = treasure ? 1.25 : 1.0;
    final Color woodC = treasure ? const Color(0xFFE2B45C) : const Color(0xFFC58A4F);
    final fs.Node bodyN = Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(1.1 * k, 0.62 * k, 0.74 * k)), Arcade3D.mat(woodC, rough: treasure ? 0.35 : 0.75, metal: treasure ? 0.4 : 0));
    bodyN.position = vm.Vector3(0, 0.31 * k, 0);
    root.add(bodyN);
    final fs.Node lid = fs.Node(name: 'lid');
    lid.position = vm.Vector3(0, 0.62 * k, 0.37 * k); // engsel di sisi belakang
    final fs.Node lidMesh = Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(1.14 * k, 0.24 * k, 0.78 * k)), Arcade3D.mat(treasure ? const Color(0xFFC9963F) : const Color(0xFFA9733F), rough: 0.7, metal: treasure ? 0.4 : 0));
    lidMesh.position = vm.Vector3(0, 0.12 * k, -0.39 * k);
    lid.add(lidMesh);
    root.add(lid);
    final fs.PhysicallyBasedMaterial glowM = Arcade3D.mat(const Color(0xFFFFE7A8), rough: 0.3, glow: 0.5);
    final fs.Node lock = Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(0.22 * k, 0.24 * k, 0.06)), glowM);
    lock.position = vm.Vector3(0, 0.5 * k, -0.38 * k);
    root.add(lock);
    root.position = at;
    root.rotation = Arcade3D.rotY(at.x > 0 ? -0.5 : 0.5);
    scene.add(root);
    return _ExChest(area, at, root, lid, glowM, treasure: treasure);
  }

  fs.Node _enemyNode(String kind, ExWorld world) {
    final fs.Node n = fs.Node(name: 'enemy');
    final fs.PhysicallyBasedMaterial eye = Arcade3D.mat(const Color(0xFF2B3150), rough: 0.4);
    final fs.PhysicallyBasedMaterial white = Arcade3D.mat(const Color(0xFFFFFFFF), rough: 0.5);
    void eyes(double y, double z, double sep, double r) {
      for (final double dx in [-sep, sep]) {
        final fs.Node w = Arcade3D.mesh(fs.SphereGeometry(radius: r * 1.5, segments: 12, rings: 8), white);
        w.position = vm.Vector3(dx, y, z);
        n.add(w);
        final fs.Node p = Arcade3D.mesh(fs.SphereGeometry(radius: r, segments: 10, rings: 6), eye);
        p.position = vm.Vector3(dx, y, z - r * 0.9);
        n.add(p);
      }
    }

    switch (kind) {
      case 'kumbang':
        {
          final fs.Node b = Arcade3D.mesh(fs.SphereGeometry(radius: 0.5, segments: 20, rings: 12), Arcade3D.mat(const Color(0xFF5B4E9A), rough: 0.3, metal: 0.2));
          b
            ..position = vm.Vector3(0, 0.42, 0.1)
            ..scale = vm.Vector3(0.9, 0.6, 1.1);
          n.add(b);
          final fs.Node h = Arcade3D.mesh(fs.SphereGeometry(radius: 0.26, segments: 16, rings: 10), Arcade3D.mat(const Color(0xFF3B3470), rough: 0.4));
          h.position = vm.Vector3(0, 0.42, -0.5);
          n.add(h);
          eyes(0.5, -0.66, 0.11, 0.05);
          for (final double dx in const [-0.42, 0.42]) {
            for (final double dz in const [-0.25, 0.1, 0.45]) {
              final fs.Node leg = Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 0.03, topRadius: 0.03, height: 0.36, radialSegments: 5), eye);
              leg
                ..position = vm.Vector3(dx, 0.18, dz)
                ..rotation = Arcade3D.rotZ(dx > 0 ? -0.5 : 0.5);
              n.add(leg);
            }
          }
        }
      case 'bola':
        {
          final bool snowball = world.snow;
          final fs.Node b = Arcade3D.mesh(fs.SphereGeometry(radius: 0.55, segments: 22, rings: 14), Arcade3D.mat(snowball ? const Color(0xFFF7FAFD) : const Color(0xFFF29A4A), rough: snowball ? 0.9 : 0.6));
          b.position = vm.Vector3(0, 0.55, 0);
          n.add(b);
          if (!snowball) {
            // garis bola basket (cakram tipis di dalam bola, hanya tepinya terlihat)
            final fs.PhysicallyBasedMaterial line = Arcade3D.mat(const Color(0xFF7A4A2A), rough: 0.6);
            for (final vm.Quaternion rq in [vm.Quaternion.identity(), Arcade3D.rotX(math.pi / 2), Arcade3D.rotZ(math.pi / 2)]) {
              n.add(Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 0.56, topRadius: 0.56, height: 0.025, radialSegments: 24), line)
                ..position = vm.Vector3(0, 0.55, 0)
                ..rotation = rq);
            }
          }
          eyes(0.72, -0.44, 0.16, 0.06);
        }
      case 'kepiting':
        {
          final fs.PhysicallyBasedMaterial shell = Arcade3D.mat(const Color(0xFFF07F6E), rough: 0.45);
          final fs.Node b = Arcade3D.mesh(fs.SphereGeometry(radius: 0.5, segments: 20, rings: 12), shell);
          b
            ..position = vm.Vector3(0, 0.38, 0)
            ..scale = vm.Vector3(1.25, 0.6, 0.9);
          n.add(b);
          for (final double dx in const [-0.13, 0.13]) {
            n.add(Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 0.03, topRadius: 0.03, height: 0.3, radialSegments: 5), shell)..position = vm.Vector3(dx, 0.68, -0.22));
          }
          eyes(0.86, -0.24, 0.13, 0.05);
          for (final double s in const [-1, 1]) {
            n.add(Arcade3D.mesh(fs.SphereGeometry(radius: 0.2, segments: 12, rings: 8), shell)
              ..position = vm.Vector3(s * 0.72, 0.45, -0.3)
              ..scale = vm.Vector3(1, 0.7, 1.3));
            for (final double dz in const [-0.15, 0.1, 0.32]) {
              n.add(Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 0.03, topRadius: 0.03, height: 0.4, radialSegments: 5), shell)
                ..position = vm.Vector3(s * 0.55, 0.16, dz)
                ..rotation = Arcade3D.rotZ(s * 0.9));
            }
          }
        }
      case 'robot':
        {
          final fs.Node b = Arcade3D.mesh(fs.CapsuleGeometry(radius: 0.36, height: 0.5), Arcade3D.mat(const Color(0xFFA5ACD3), rough: 0.35, metal: 0.3));
          b.position = vm.Vector3(0, 0.7, 0);
          n.add(b);
          final fs.Node v = Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(0.46, 0.14, 0.1)), Arcade3D.mat(const Color(0xFFFFB0BE), rough: 0.3, glow: 0.6));
          v.position = vm.Vector3(0, 0.86, -0.32);
          n.add(v);
        }
      default: // jamur berjalan
        {
          final fs.Node stem = Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 0.26, topRadius: 0.22, height: 0.5, radialSegments: 14), Arcade3D.mat(const Color(0xFFFFF3E6), rough: 0.7));
          stem.position = vm.Vector3(0, 0.3, 0);
          n.add(stem);
          final fs.Node cap = Arcade3D.mesh(fs.SphereGeometry(radius: 0.5, segments: 20, rings: 12), Arcade3D.mat(const Color(0xFFE76F6A), rough: 0.5));
          cap
            ..position = vm.Vector3(0, 0.62, 0)
            ..scale = vm.Vector3(1.05, 0.62, 1.05);
          n.add(cap);
          for (final (double, double, double) s in const [(-0.22, 0.86, -0.18), (0.18, 0.88, -0.1), (0.05, 0.92, 0.2), (0.3, 0.78, 0.25)]) {
            final fs.Node dot = Arcade3D.mesh(fs.SphereGeometry(radius: 0.07, segments: 8, rings: 6), white);
            dot.position = vm.Vector3(s.$1, s.$2, s.$3);
            n.add(dot);
          }
          eyes(0.38, -0.24, 0.09, 0.04);
          for (final double dx in const [-0.13, 0.13]) {
            final fs.Node f = Arcade3D.mesh(fs.SphereGeometry(radius: 0.1, segments: 10, rings: 6), Arcade3D.mat(const Color(0xFFC98A6A), rough: 0.7));
            f
              ..position = vm.Vector3(dx, 0.06, 0)
              ..scale = vm.Vector3(1, 0.6, 1.4);
            n.add(f);
          }
        }
    }
    return n;
  }

  // ------------------------------------------------------------------ pemain
  Future<void> _buildPlayer(AddonPack pack) async {
    player = fs.Node(name: 'player');
    body = fs.Node(name: 'body');
    final fs.PhysicallyBasedMaterial cloth = Arcade3D.mat(Color.lerp(accent, const Color(0xFFAAB6FF), 0.55)!, rough: 0.6);
    final fs.Node torso = Arcade3D.mesh(fs.CapsuleGeometry(radius: 0.3, height: 0.5), cloth);
    torso.position = vm.Vector3(0, 0.75, 0);
    body.add(torso);
    final fs.Node head = Arcade3D.mesh(fs.SphereGeometry(radius: 0.26), Arcade3D.mat(const Color(0xFFF2C9A5), rough: 0.6));
    head.position = vm.Vector3(0, 1.42, 0);
    body.add(head);
    player.add(body);
    // karakter dari Pustaka Karakter 3D ("character": "bunny") lebih diutamakan
    final CharacterKit? ck = _charById[gStr(data['character'])];
    if (ck != null) {
      try {
        final (fs.Node hold, fs.Node model) = await ck.build(maxTexture: q == Quality3D.high ? 2048 : 1024);
        final AnimRig rg = ck.rig(model, fallback: _playerClips);
        body.visible = false;
        player.add(hold);
        holder = hold;
        if (!rg.isEmpty) {
          rig = rg;
          rg.loop(rg.has('idle') ? 'idle' : rg.clips.keys.first);
        }
      } catch (e) {
        debugPrint('[Explorer3D] karakter "${ck.id}" gagal dimuat: $e');
      }
    }
    final fs.Node? model = holder != null ? null : await loadModel(pack, 'player');
    if (model != null) {
      body.visible = false;
      double ms = (data['model_scale'] is num) ? (data['model_scale'] as num).toDouble() : 0;
      if (ms <= 0) {
        final vm.Aabb3? b = model.combinedLocalBounds;
        final double h = b == null ? 0 : (b.max.y - b.min.y);
        ms = h > 0.01 ? 1.75 / h : 1;
      }
      final fs.Node hold = fs.Node(name: 'model');
      hold.scale = vm.Vector3(ms, ms, ms);
      if (data['model_turn'] != false) hold.rotation = Arcade3D.rotY(math.pi);
      hold.add(model);
      player.add(hold);
      holder = hold;
      const Map<String, List<String>> roles = _playerClips;
      final Map<String, String> names = <String, String>{};
      final dynamic custom = data['anim'];
      for (final MapEntry<String, List<String>> e in roles.entries) {
        final String? want = custom is Map ? custom[e.key]?.toString() : null;
        for (final String n in [if (want != null && want.isNotEmpty) want, ...e.value]) {
          if (model.findAnimationByName(n) != null) {
            names[e.key] = n;
            break;
          }
        }
      }
      final AnimRig rg = AnimRig(model, names);
      if (!rg.isEmpty) {
        rig = rg;
        rg.loop(rg.has('idle') ? 'idle' : rg.clips.keys.first);
      }
    }
    final fs.PhysicallyBasedMaterial blobM = Arcade3D.mat(const Color(0xFF000000), rough: 1)..baseColorFactor = vm.Vector4(0, 0, 0, 0.24);
    blobM
      ..alphaMode = fs.AlphaMode.blend
      ..depthLayer = 2;
    final fs.Node blob = Arcade3D.mesh(fs.DiscGeometry(radius: 0.42), blobM);
    blob.position = vm.Vector3(0, 0.012, 0);
    player.add(blob);
    scene.add(player);
  }

  // ------------------------------------------------------------------ papan nama benda
  Future<void> _paintAllSigns() async {
    for (int i = 0; i < areas.length; i++) {
      for (final _ExItem it in areas[i].items) {
        if (_disposed) return;
        await _paintSign(it);
        if (_disposed) return;
        await Future<void>.delayed(Duration.zero);
      }
    }
  }

  Future<void> _paintSign(_ExItem it) async {
    try {
      const int w = 384, h = 276, outW = 256, outH = 184;
      ui.Image? pic;
      final String? path = it.image;
      if (path != null) {
        final Uint8List? b = _pack.asset(path);
        if (b != null) {
          final ui.Codec codec = await ui.instantiateImageCodec(b, targetWidth: 160);
          pic = (await codec.getNextFrame()).image;
        }
      }
      if (_disposed) {
        pic?.dispose();
        return;
      }
      final ui.PictureRecorder rec = ui.PictureRecorder();
      final Canvas c = Canvas(rec);
      c.translate(0, outH.toDouble()); // bidang: v naik ke atas → balik vertikal
      c.scale(outW / w, -outH / h);
      const Rect all = Rect.fromLTWH(0, 0, w + 0.0, h + 0.0);
      c.drawRect(all, Paint()..color = const Color(0xFF8A6442));
      c.drawRRect(RRect.fromRectAndRadius(all.deflate(10), const Radius.circular(30)), Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(0, h + 0.0), const [Color(0xFFFFFFFF), Color(0xFFEFF0FB)]));
      const Rect picR = Rect.fromLTWH(112, 24, 160, 150);
      if (pic != null) {
        final double s = math.min(picR.width / pic.width, picR.height / pic.height);
        final Rect dst = Rect.fromCenter(center: picR.center, width: pic.width * s, height: pic.height * s);
        c.drawImageRect(pic, Rect.fromLTWH(0, 0, pic.width.toDouble(), pic.height.toDouble()), dst, Paint()..filterQuality = FilterQuality.medium);
        pic.dispose();
      } else if (it.emoji.isNotEmpty) {
        final TextPainter e = TextPainter(text: TextSpan(text: it.emoji, style: const TextStyle(fontSize: 110)), textDirection: TextDirection.ltr)..layout();
        e.paint(c, Offset(picR.center.dx - e.width / 2, picR.center.dy - e.height / 2));
        e.dispose();
      } else {
        c.drawCircle(picR.center, 60, Paint()..color = const Color(0xFFDCE1FF));
      }
      double fsz = 52;
      TextPainter t;
      while (true) {
        t = TextPainter(text: TextSpan(text: it.name, style: TextStyle(fontSize: fsz, color: const Color(0xFF2B3150), fontWeight: FontWeight.w500)), textDirection: TextDirection.ltr, maxLines: 1)..layout();
        if (t.width <= w - 50 || fsz <= 26) break;
        t.dispose();
        fsz -= 4;
      }
      t.paint(c, Offset((w - t.width) / 2, 196 + (60 - t.height) / 2));
      t.dispose();
      final ui.Picture p = rec.endRecording();
      final ui.Image img = await p.toImage(outW, outH);
      p.dispose();
      if (_disposed) {
        img.dispose();
        return;
      }
      final fs.Texture2D tex = await fs.Texture2D.fromImage(img);
      img.dispose();
      if (_disposed) return;
      it.signMat.baseColorTexture = tex;
      it.painted = true;
    } catch (e) {
      debugPrint('[Explorer3D] papan "${it.name}" gagal dibuat: $e');
    }
  }

  // ------------------------------------------------------------------ suasana per area
  void _applyWorld(int i) {
    if (_worldShown == i) return;
    _worldShown = i;
    final ExWorld w = areas[i].world;
    final WorldKit? k = areas[i].kit;
    final fs.GradientSkySource sky = fs.GradientSkySource(
      zenithColor: Arcade3D.lin3(w.zenith),
      horizonColor: Arcade3D.lin3(w.horizon),
      groundColor: Arcade3D.lin3(w.ground),
      sunDirection: (-w.lightDir).normalized(),
      sunColor: w.light * 2.4,
    );
    final fs.EnvironmentMap? env = k?.environment;
    if (env != null) {
      // langit foto (HDRI) dari kit: latar + pencahayaan sekitar yang realistis
      scene.skyEnvironment = null;
      scene.environment = env;
      scene.environmentIntensity = k!.envIntensity;
      scene.skybox = fs.Skybox(fs.EnvironmentSkySource(), intensity: k.envIntensity);
    } else {
      scene.environment = null;
      scene.environmentIntensity = 1;
      scene.skybox = fs.Skybox(sky);
      scene.skyEnvironment = q != Quality3D.low ? fs.SkyEnvironment(sky) : null;
    }
    final Color? sc = k?.sunColor;
    scene.directionalLight = fs.DirectionalLight(
      direction: k?.sunDir ?? w.lightDir,
      color: sc == null ? w.light : Arcade3D.lin3(sc),
      intensity: k?.sunIntensity ?? w.intensity,
      castsShadow: q != Quality3D.low,
      shadowCascadeCount: q == Quality3D.high ? 2 : 1,
      shadowMaxDistance: q == Quality3D.low ? 28 : 48,
      shadowMapResolution: q == Quality3D.high ? 2048 : 1024,
      shadowSoftness: 0.16,
    );
    scene.fog
      ..enabled = true
      ..mode = fs.FogMode.linear
      ..start = k?.fogStart ?? 30.0
      ..end = k?.fogEnd ?? 85.0
      ..maxOpacity = 1
      ..color = Arcade3D.lin3(k?.fog ?? w.haze);
    _bitMat.baseColorFactor = Arcade3D.lin(w.fxColor);
    _birdMat.baseColorFactor = Arcade3D.lin(w.birdColor);
    if (q == Quality3D.low) return;
    final pp = scene.postProcess;
    pp.colorGrading
      ..enabled = true
      ..saturation = 1.06
      ..contrast = 1.04;
    pp.vignette
      ..enabled = true
      ..intensity = 0.2
      ..radius = 0.84;
    if (q == Quality3D.high) {
      pp.bloom
        ..enabled = true
        ..threshold = 1.0
        ..intensity = 0.12;
      scene.ambientOcclusion
        ..enabled = true
        ..radius = 0.45
        ..intensity = 0.8;
    }
  }

  // ================================================================== SIKLUS
  @override
  void reset() {
    areaIx = 0;
    pos = vm.Vector3(areas.first.path.first.x, 0, areas.first.z0 + 1.6);
    py = 0;
    vy = 0;
    yaw = 0;
    camYaw = 0;
    _camSpin = 0;
    _camLift = 0.35;
    _manualT = 9;
    _recenter = false;
    _vx = 0;
    _vz = 0;
    jumping = false;
    _invuln = 0;
    _knock = 0;
    _qIx = 0;
    foundTotal = 0;
    learnedTotal = 0;
    caught = 0;
    target = null;
    info.value = null;
    chest.value = null;
    prompt.value = null;
    danger.value = false;
    for (final _ExArea a in areas) {
      a.unlocked = false;
      a.doorT = 0;
      for (final _ExItem it in a.items) {
        it.learned = false;
        it.found = false;
      }
      final _ExChest? c = a.chest;
      if (c != null) {
        c.open = false;
        c.lidT = 0;
      }
      for (final _ExEnemy e in a.enemies) {
        e.t = 0;
        e.dir = 1;
      }
    }
    _enterArea(0);
  }

  // Ronde arcade dipakai sebagai kumpulan soal peti; tidak ada alur ronde.
  @override
  void startRound(ArcadeRound r) {}

  void _enterArea(int i) {
    areaIx = i;
    _applyWorld(i);
    final _ExArea a = area;
    final bool learn = exhibit.value && a.items.any((it) => !it.learned);
    phase = learn ? 'learn' : 'find';
    if (!learn) _startFind();
    _updateMission();
  }

  void _startFind() {
    phase = 'find';
    _todo
      ..clear()
      ..addAll(area.items.where((it) => !it.found))
      ..shuffle(rnd);
    target = _todo.isEmpty ? null : _todo.first;
    if (target == null) _afterFind();
  }

  void _afterFind() {
    final _ExChest? c = area.chest;
    if (c != null && !c.open) {
      phase = c.treasure ? 'treasure' : 'chest';
    } else {
      _unlockGate();
    }
  }

  void _unlockGate() {
    if (areaIx >= areas.length - 1) {
      _finish();
      return;
    }
    area.unlocked = true;
    phase = 'gate';
    Future<void>.delayed(const Duration(milliseconds: 700), () => AddonSfx.instance.play('open'));
  }

  void _finish() {
    phase = 'done';
    rig?.loop('win');
    burst.fire(pos + vm.Vector3(0, 2, 1), power: 1.4);
    Future<void>.delayed(const Duration(milliseconds: 1200), end);
  }

  void _updateMission() {
    final _ExArea a = area;
    final String areaLabel = '${a.title.toLowerCase()} · area ${areaIx + 1}/${areas.length}';
    final int done = foundTotal;
    final double prog = findTotal == 0 ? 0 : done / findTotal;
    final String label = 'misi ${(math.min(done + 1, math.max(1, findTotal))).toString().padLeft(2, '0')} / ${findTotal.toString().padLeft(2, '0')}';
    mission.value = switch (phase) {
      'learn' => ExplorerMission(
        label: 'pameran ${a.items.where((it) => it.learned).length.toString().padLeft(2, '0')} / ${a.items.length.toString().padLeft(2, '0')}',
        area: areaLabel,
        title: 'Pelajari benda di area ini',
        hint: 'Dekati tiap papan, lalu tekan ambil untuk membaca',
        progress: prog,
        kind: 'learn',
      ),
      'find' => ExplorerMission(
        label: label,
        area: areaLabel,
        title: target == null ? 'Area selesai' : (target!.clue.isNotEmpty ? 'Temukan: ${target!.clue}' : 'Temukan ${target!.name}'),
        hint: target == null ? '' : 'Dekati papan yang tepat, lalu tekan ambil',
        progress: prog,
        kind: 'find',
      ),
      'chest' => ExplorerMission(label: label, area: areaLabel, title: 'Buka peti soal', hint: 'Jawab benar untuk mendapat kunci gerbang', progress: prog, kind: 'chest'),
      'treasure' => ExplorerMission(label: label, area: areaLabel, title: 'Buka peti harta', hint: 'Jawab soal terakhir untuk menyelesaikan misi', progress: prog, kind: 'treasure'),
      'gate' => ExplorerMission(label: label, area: areaLabel, title: 'Gerbang terbuka', hint: 'Lanjut ke area berikutnya', progress: prog, kind: 'gate'),
      _ => ExplorerMission(label: label, area: areaLabel, title: 'Misi selesai', hint: '', progress: 1, kind: 'gate'),
    };
  }

  // ------------------------------------------------------------------ masukan
  /// Joystick layar (−1..1, y negatif = maju seperti layar).
  void setStick(Offset v) => _stick = v;

  /// Tombol arah keyboard (−1..1).
  void setKeys(Offset v) => _keys = v;

  void jump() {
    if (!running || jumping || frozen) return;
    jumping = true;
    AddonSfx.instance.play('jump', gain: 0.8);
    vy = 6.4;
    final AnimRig? rg = rig;
    if (rg != null && rg.has('jump')) {
      const double air = 2 * 6.4 / 18;
      rg.once('jump', speed: (rg.lengthOf('jump') / air).clamp(0.4, 2.5), then: 'idle', hold: air * 0.95);
    }
  }

  /// Tombol ambil / buka (E).
  void interact() {
    if (!running) return;
    if (info.value != null) {
      closeInfo();
      return;
    }
    if (frozen) return;
    final String? n = _near;
    if (n == null) {
      state.pulse.value = ArcadePulse(false, 'tidak ada apa-apa di dekatmu');
      return;
    }
    final AnimRig? rg = rig;
    if (rg != null && rg.has('use')) rg.once('use', speed: 1.6, then: 'idle', hold: 0.5);
    AddonSfx.instance.play('pick');
    if (n.startsWith('item:')) {
      final _ExItem it = area.items[int.parse(n.substring(5))];
      _useItem(it);
    } else if (n == 'chest') {
      _openChest();
    } else if (n == 'gate') {
      state.pulse.value = ArcadePulse(false, area.unlocked ? 'gerbang sudah terbuka' : 'gerbang terkunci · cari kuncinya');
    }
  }

  void _useItem(_ExItem it) {
    if (phase == 'learn') {
      final String count = '${area.items.where((x) => x.learned || identical(x, it)).length.toString().padLeft(2, '0')} / ${area.items.length.toString().padLeft(2, '0')}';
      info.value = ExplorerInfo(name: it.name, sub: it.clue, info: it.info, area: area.title.toLowerCase(), image: it.image, emoji: it.emoji, count: count);
      if (!it.learned) {
        it.learned = true;
        learnedTotal++;
      }
      return;
    }
    if (phase != 'find') {
      state.pulse.value = ArcadePulse(true, it.name);
      return;
    }
    if (it.found) {
      state.pulse.value = ArcadePulse(true, '${it.name} sudah ditemukan');
      return;
    }
    countAttempt();
    final _ExItem? want = target;
    if (want != null && identical(it, want)) {
      it.found = true;
      foundTotal++;
      hit();
      state.pulse.value = ArcadePulse(true, 'benar · ${it.name}');
      burst.fire(it.pos + vm.Vector3(0, 2.2, 0));
      _todo.remove(it);
      target = _todo.isEmpty ? null : _todo.first;
      if (target == null) _afterFind();
    } else {
      miss();
      state.answers.add(ArcadeAnswer(want == null ? it.name : 'Temukan: ${want.clue.isEmpty ? want.name : want.clue}', it.name, want?.name ?? '', false));
      state.pulse.value = ArcadePulse(false, 'bukan ${it.name}, coba lagi');
    }
    _updateMission();
  }

  /// Tutup kartu info pameran.
  void closeInfo() {
    if (info.value == null) return;
    info.value = null;
    if (phase == 'learn' && area.items.every((it) => it.learned)) {
      state.pulse.value = ArcadePulse(true, 'semua benda dipelajari · misi dimulai');
      _startFind();
    }
    _updateMission();
  }

  void _openChest() {
    if (phase != 'chest' && phase != 'treasure') {
      state.pulse.value = ArcadePulse(false, phase == 'gate' ? 'peti sudah terbuka' : 'selesaikan misi di area ini dulu');
      return;
    }
    final List<ArcadeRound> pool = rounds.where((r) => r.options.isNotEmpty).toList();
    if (pool.isEmpty) {
      _chestOpened();
      return;
    }
    final ArcadeRound r = pool[_qIx % pool.length];
    _qIx++;
    chest.value = ExplorerChest(r, area: area.title.toLowerCase(), treasure: phase == 'treasure', reward: phase == 'treasure' ? 'harta karun misi' : 'kunci gerbang area ${(areaIx + 2).toString().padLeft(2, '0')}');
  }

  /// Jawaban peti soal (dipanggil HUD).
  void answerChest(int i) {
    final ExplorerChest? c = chest.value;
    if (c == null) return;
    final ArcadeOption o = c.round.options[i];
    final ArcadeOption right = c.round.options.firstWhere((x) => x.correct, orElse: () => c.round.options.first);
    countAttempt();
    state.answers.add(ArcadeAnswer(c.round.prompt, o.label.isNotEmpty ? o.label : o.emoji, right.label.isNotEmpty ? right.label : right.emoji, o.correct));
    if (o.correct) {
      hit();
      state.pulse.value = ArcadePulse(true, c.treasure ? 'peti harta terbuka' : 'benar · kunci didapat');
    } else {
      miss();
      state.pulse.value = ArcadePulse(false, 'belum tepat · coba peti lagi');
    }
    final bool ok = o.correct;
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      chest.value = null;
      if (ok && running) _chestOpened();
    });
  }

  void _chestOpened() {
    final _ExChest? c = area.chest;
    if (c != null) {
      c.open = true;
      burst.fire(c.pos + vm.Vector3(0, 1.4, 0), power: c.treasure ? 1.5 : 1);
      AddonSfx.instance.play('chest');
    }
    state.coins.value++;
    _unlockGate();
    _updateMission();
  }


  // ------------------------------------------------------------------ suasana hidup
  void _buildAmbient() {
    final fs.Geometry wingG = fs.CuboidGeometry(vm.Vector3(0.2, 0.012, 0.16));
    final int nb = q == Quality3D.low ? 4 : 8;
    final math.Random r = math.Random(5);
    const List<Color> wc = [Color(0xFFB9A4F2), Color(0xFFF5A8C8), Color(0xFFF6D37A), Color(0xFF8FD3E8)];
    for (int i = 0; i < nb; i++) {
      final fs.Node n = fs.Node(name: 'kupu');
      final fs.PhysicallyBasedMaterial m = Arcade3D.mat(wc[i % wc.length], rough: 0.6, glow: 0.15);
      final List<fs.Node> wings = [];
      for (final double s in const [-1, 1]) {
        final fs.Node pivot = fs.Node();
        pivot.add(Arcade3D.mesh(wingG, m)..position = vm.Vector3(s * 0.1, 0, 0));
        n.add(pivot);
        wings.add(pivot);
      }
      n.visible = false;
      scene.add(n);
      _butterflies.add(_Fly(n, wings, r.nextDouble() * 6.28, 3 + r.nextDouble() * 9, 0.25 + r.nextDouble() * 0.3, 0.7 + r.nextDouble() * 1.2));
    }
    final fs.Geometry birdG = fs.CuboidGeometry(vm.Vector3(0.7, 0.03, 0.22));
    for (int i = 0; i < (q == Quality3D.low ? 3 : 5); i++) {
      final fs.Node n = fs.Node(name: 'burung');
      final List<fs.Node> wings = [];
      for (final double s in const [-1, 1]) {
        final fs.Node pivot = fs.Node();
        pivot.add(Arcade3D.mesh(birdG, _birdMat)..position = vm.Vector3(s * 0.35, 0, 0));
        n.add(pivot);
        wings.add(pivot);
      }
      n.visible = false;
      scene.add(n);
      _birds.add(_Fly(n, wings, r.nextDouble() * 6.28, 14 + r.nextDouble() * 10, 0.12 + r.nextDouble() * 0.08, 11 + r.nextDouble() * 6));
    }
    final fs.PhysicallyBasedMaterial cm = Arcade3D.mat(const Color(0xFFFFFFFF), rough: 1, glow: 0.35);
    for (int i = 0; i < (q == Quality3D.low ? 4 : 8); i++) {
      final fs.Node c = fs.Node(name: 'awan');
      for (int k = 0; k < 3; k++) {
        c.add(Arcade3D.mesh(kit.ball, cm)
          ..position = vm.Vector3((k - 1) * 3.2, k == 1 ? 0.8 : 0, r.nextDouble())
          ..scale = vm.Vector3(5 + r.nextDouble() * 2, 2.2, 3.6));
      }
      scene.add(c);
      _clouds.add((c, r.nextDouble() * 120 - 60, 34 + r.nextDouble() * 10, r.nextDouble() * 80 - 10));
    }
    final fs.Geometry bitG = fs.CuboidGeometry(vm.Vector3(0.1, 0.014, 0.08));
    for (int i = 0; i < (q == Quality3D.low ? 16 : 40); i++) {
      final _Bit b = _Bit(Arcade3D.mesh(bitG, _bitMat)..visible = false);
      b.p = vm.Vector3(r.nextDouble() * 20 - 10, r.nextDouble() * 8, r.nextDouble() * 20 - 10);
      b.spin = r.nextDouble() * 6;
      b.sway = r.nextDouble() * 6;
      b.fall = 0.5 + r.nextDouble() * 0.7;
      scene.add(b.node);
      _bits.add(b);
    }
  }

  void _syncAmbient(double dt) {
    final _ExArea a = area;
    final ExWorld w = a.world;
    final double cz = a.z0 + a.l / 2;
    final math.Random r = math.Random((_clock * 10).floor());
    for (final _Fly f in _butterflies) {
      f.node.visible = w.butterflies;
      if (!w.butterflies) continue;
      final double t = _clock * f.sp + f.a;
      f.node.position = vm.Vector3(math.sin(t) * f.r * a.w / 36, f.h + math.sin(t * 3.1) * 0.35, cz + math.cos(t * 0.8) * f.r * a.l / 42);
      f.node.rotation = Arcade3D.rotY(t + math.pi / 2);
      final double flap = math.sin(_clock * 18 + f.a) * 0.9;
      f.wings[0].rotation = Arcade3D.rotZ(flap);
      f.wings[1].rotation = Arcade3D.rotZ(-flap);
    }
    for (final _Fly f in _birds) {
      f.node.visible = w.birds;
      if (!w.birds) continue;
      final double t = _clock * f.sp + f.a;
      f.node.position = vm.Vector3(math.sin(t) * f.r, f.h + math.sin(t * 2) * 0.6, cz + math.cos(t) * f.r);
      f.node.rotation = Arcade3D.rotY(t + math.pi);
      final double flap = math.sin(_clock * 6 + f.a) * 0.5;
      f.wings[0].rotation = Arcade3D.rotZ(flap);
      f.wings[1].rotation = Arcade3D.rotZ(-flap);
    }
    for (int i = 0; i < _clouds.length; i++) {
      final (fs.Node, double, double, double) c = _clouds[i];
      final double x = ((c.$2 + _clock * 0.8 + 70) % 140) - 70;
      c.$1.visible = !w.indoor;
      c.$1.position = vm.Vector3(x, c.$3, pos.z + c.$4);
    }
    final bool fx = w.fx.isNotEmpty;
    for (final _Bit b in _bits) {
      b.node.visible = fx;
      if (!fx) continue;
      b.p.y -= b.fall * dt * (w.fx == 'snow' ? 0.9 : 0.7);
      b.sway += dt;
      if (b.p.y < 0.05) {
        b.p = vm.Vector3(r.nextDouble() * 22 - 11, 6 + r.nextDouble() * 4, r.nextDouble() * 22 - 8);
      }
      b.node.position = vm.Vector3(pos.x + b.p.x + math.sin(b.sway * 1.3) * 0.5, b.p.y, pos.z + b.p.z);
      b.node.rotation = Arcade3D.rotX(b.sway * 2 + b.spin) * Arcade3D.rotZ(b.sway * 1.4);
      b.node.scale = w.fx == 'snow' ? vm.Vector3(0.7, 4, 0.9) : vm.Vector3.all(1);
    }
    for (final (fs.PhysicallyBasedMaterial, fs.TextureTransform, double) wt in _waters) {
      wt.$2.offset = vm.Vector2(_clock * 0.03 * wt.$3, _clock * 0.018 * wt.$3);
      wt.$1.baseColorTextureTransform = wt.$2;
    }
    for (final _ExArea x in areas) {
      for (final fs.Node f in x.flags) {
        f.rotation = Arcade3D.rotY(math.sin(_clock * 2.2) * 0.25);
      }
    }
  }

  // ------------------------------------------------------------------ masukan kamera
  /// Putar kamera terus (tombol Z/C): −1 kiri, 0 berhenti, 1 kanan.
  void spinCamera(double dir) {
    _camSpin = dir;
    if (dir != 0) {
      _manualT = 0;
      _recenter = false;
    }
  }

  @override
  void onDragTo(Offset p) {
    final Offset? last = _lastDrag;
    if (last != null) {
      camYaw += (p.dx - last.dx) * 0.0085;
      _camLift = (_camLift + (p.dy - last.dy) * 0.004).clamp(0.0, 1.0);
      _manualT = 0;
      _recenter = false;
    }
    _lastDrag = p;
  }

  /// Kamera kembali ke belakang karakter (tombol pusatkan / Q).
  void recenter() {
    _recenter = true;
    _manualT = 9;
    AddonSfx.instance.play('click');
  }

  @override
  void onDragEnd() => _lastDrag = null;

  // ------------------------------------------------------------------ logika 30 Hz
  @override
  void tick(double dt) {
    if (phase == 'done') return;
    final _ExArea a = area;
    // ---- gerak relatif arah kamera
    Offset v = _stick.distance > 0.08 ? _stick : _keys;
    if (v.distance > 1) v = v / v.distance;
    const double sp = 4.8;
    final double fx = math.sin(camYaw), fz = math.cos(camYaw);
    final double tx = (fx * -v.dy + fz * v.dx) * sp, tz = (fz * -v.dy - fx * v.dx) * sp;
    // percepatan lembut: mulai berlari ±0,15 dtk, berhenti ±0,1 dtk
    final double acc = (tx * tx + tz * tz) > _vx * _vx + _vz * _vz ? 9.0 : 13.0;
    _vx += (tx - _vx) * math.min(1, dt * acc);
    _vz += (tz - _vz) * math.min(1, dt * acc);
    double vx = _vx, vz = _vz;
    if (_knock > 0) {
      _knock -= dt;
      vx = _knockDir.x * 6;
      vz = _knockDir.z * 6;
    }
    _speedNow = math.sqrt(vx * vx + vz * vz);
    if (_speedNow > 0.2 && _knock <= 0) {
      // putar badan halus ke arah gerak
      final double want = math.atan2(vx, vz);
      double d = want - yaw;
      while (d > math.pi) {
        d -= math.pi * 2;
      }
      while (d < -math.pi) {
        d += math.pi * 2;
      }
      yaw += d * math.min(1, dt * 14);
    }
    final vm.Vector3 next = pos + vm.Vector3(vx * dt, 0, vz * dt);
    // ---- batas area & gerbang
    final double zMin = a.z0 + 0.6;
    final double gateZ = a.z0 + a.l;
    next.x = next.x.clamp(a.minX, a.maxX);
    if (next.z < zMin) next.z = zMin;
    if (next.z > gateZ - 0.7) {
      final bool through = a.unlocked && next.x.abs() < 1.25;
      if (!through) next.z = gateZ - 0.7;
    }
    // ---- sungai: hanya lewat jembatan
    final (double, double, double)? st = a.stream;
    if (st != null && (next.z - st.$1).abs() < st.$2 + 0.15 && (next.x - st.$3).abs() > 1.05 && py < 0.4) {
      if ((pos.z - st.$1).abs() >= st.$2 + 0.15) {
        next.z = pos.z;
      } else {
        next.x = st.$3 + (next.x - st.$3).sign * 1.05;
      }
    }
    // ---- benda padat
    for (final (double, double, double) s in a.solids) {
      final double dx = next.x - s.$1, dz = next.z - s.$2;
      final double d2 = dx * dx + dz * dz;
      if (d2 < s.$3 * s.$3 && d2 > 1e-8) {
        final double d = math.sqrt(d2);
        next.x = s.$1 + dx / d * s.$3;
        next.z = s.$2 + dz / d * s.$3;
      }
    }
    pos = next;
    // ---- pindah area
    if (areaIx < areas.length - 1 && pos.z > gateZ + 0.6) {
      _enterArea(areaIx + 1);
      state.pulse.value = ArcadePulse(true, 'masuk ${area.title.toLowerCase()}');
    }
    // ---- lompat
    if (jumping) {
      vy -= 18 * dt;
      py += vy * dt;
      if (py <= 0) {
        py = 0;
        vy = 0;
        jumping = false;
        AddonSfx.instance.play('land', gain: 0.7);
      }
    } else if (_speedNow > 0.6) {
      final double prev = _stepPh;
      _stepPh += _speedNow * dt / 1.25;
      if (_stepPh.floor() != prev.floor()) AddonSfx.instance.play('step', gain: 0.5, minGapMs: 140);
    }
    // ---- musuh
    if (_invuln > 0) _invuln -= dt;
    bool near = false;
    for (final _ExEnemy e in area.enemies) {
      final double len = (e.b - e.a).length;
      e.t += e.dir * e.speed * dt / math.max(0.1, len);
      if (e.t > 1) {
        e.t = 1;
        e.dir = -1;
      } else if (e.t < 0) {
        e.t = 0;
        e.dir = 1;
      }
      e.pos = e.a + (e.b - e.a) * e.t;
      final double dx = pos.x - e.pos.x, dz = pos.z - e.pos.z;
      final double d = math.sqrt(dx * dx + dz * dz);
      if (d < 3.4) near = true;
      if (d < 0.9 && py < 0.55 && _invuln <= 0) {
        _invuln = 1.6;
        caught++;
        _knockDir = d > 0.01 ? vm.Vector3(dx / d, 0, dz / d) : vm.Vector3(0, 0, -1);
        _knock = 0.28;
        _shake = 0.35;
        AddonSfx.instance.play('hit');
        rig?.once('hit', speed: 1.8, then: 'idle', hold: 0.45);
        miss();
        state.pulse.value = ArcadePulse(false, 'tertangkap penjaga!');
        if (!running) return;
      }
    }
    if (danger.value != near) danger.value = near;
    // ---- interaksi terdekat
    final _ExArea b = area;
    String? best;
    String label = '';
    double bd = 2.1;
    for (int k = 0; k < b.items.length; k++) {
      final _ExItem it = b.items[k];
      final double d = math.sqrt((it.pos.x - pos.x) * (it.pos.x - pos.x) + (it.pos.z - pos.z) * (it.pos.z - pos.z));
      if (d < bd) {
        bd = d;
        best = 'item:$k';
        label = it.name;
      }
    }
    final _ExChest? ch = b.chest;
    if (ch != null && !ch.open) {
      final double d = math.sqrt((ch.pos.x - pos.x) * (ch.pos.x - pos.x) + (ch.pos.z - pos.z) * (ch.pos.z - pos.z));
      if (d < 2.2 && d < bd + 0.3) {
        best = 'chest';
        label = ch.treasure ? 'peti harta' : 'peti soal';
      }
    }
    if (best == null && pos.z > b.z0 + b.l - 2.4 && pos.x.abs() < 2.6 && !b.unlocked) {
      best = 'gate';
      label = 'gerbang terkunci';
    }
    _near = best;
    final String? p = best == null ? null : label;
    if (prompt.value != p) prompt.value = p;
    // ---- peta mini (10×/detik)
    _mapT -= dt;
    if (_mapT <= 0) {
      _mapT = 0.1;
      Offset norm(double x, double z) => Offset(((x + b.w / 2) / b.w).clamp(0.0, 1.0), (1 - (z - b.z0) / b.l).clamp(0.0, 1.0));
      // misi "temukan" tidak ditandai (itu soalnya) — yang ditandai: pameran, peti, gerbang
      final vm.Vector3? tg = guideTarget();
      map.value = ExplorerMap(
        area: areaIx,
        areas: areas.length,
        player: norm(pos.x, pos.z),
        target: tg == null ? null : norm(tg.x, tg.z),
        enemies: [for (final _ExEnemy e in b.enemies) norm(e.pos.x, e.pos.z)],
        worlds: [for (final _ExArea x in areas) x.worldKey],
        path: [for (int k = 0; k < b.path.length; k += 2) norm(b.path[k].x, b.path[k].y)],
        heading: camYaw,
        water: [for (final Rect w in b.water) Rect.fromPoints(norm(w.left, w.top), norm(w.right, w.bottom))],
      );
    }
  }

  // ================================================================== VISUAL
  void _onStatusChange(ArcadeStatus s) {
    final AnimRig? rg = rig;
    if (rg == null) return;
    rg.freeze(s == ArcadeStatus.paused);
    if (s == ArcadeStatus.over) rg.loop(rules.lives <= 0 || state.lives.value > 0 ? 'win' : 'idle');
    if (s == ArcadeStatus.ready) rg.loop('idle');
  }

  /// Jarak kamera terjauh sepanjang sinar dari pemain (tetap di dalam area).
  double _rayRoom(_ExArea a, double fx, double fz, double full) {
    final double minX = -a.w / 2 + 0.4, maxX = a.seaX != null ? a.w / 2 + 8 : a.w / 2 - 0.4;
    final double minZ = a.z0 - (areaIx == 0 ? 2.4 : 3.0), maxZ = a.z0 + a.l - 0.4;
    double d = full;
    // kamera = pos − f·d
    if (fx > 1e-4) d = math.min(d, (pos.x - minX) / fx);
    if (fx < -1e-4) d = math.min(d, (maxX - pos.x) / -fx);
    if (fz > 1e-4) d = math.min(d, (pos.z - minZ) / fz);
    if (fz < -1e-4) d = math.min(d, (maxZ - pos.z) / -fz);
    return d.clamp(1.4, full);
  }

  @override
  void sync3D(double dt) {
    _clock += dt;
    final ArcadeStatus st = state.status.value;
    if (st != _seen) {
      _seen = st;
      _onStatusChange(st);
    }
    if (st == ArcadeStatus.playing && _camSpin != 0) camYaw += _camSpin * dt * 1.9;
    // ---- pemain
    player.position = vm.Vector3(pos.x, py, pos.z);
    final double blink = _invuln > 0 ? ((elapsed * 12).floor().isEven ? 1 : 0) : 1;
    player.rotation = Arcade3D.rotY(yaw);
    final AnimRig? rg = rig;
    if (rg != null) {
      if (st == ArcadeStatus.playing && !jumping && rg.current != 'use' && rg.current != 'hit' && phase != 'done') {
        if (_speedNow > 0.3) {
          rg.loop('run', speed: (_speedNow / 4.8).clamp(0.6, 1.3));
        } else {
          rg.loop('idle');
        }
      }
      if (st != ArcadeStatus.paused) rg.update(dt);
    } else {
      final double ph = elapsed * 9;
      body.position = vm.Vector3(0, _speedNow > 0.3 ? math.sin(ph).abs() * 0.08 : math.sin(elapsed * 2) * 0.02, 0);
    }
    if (holder != null) holder!.visible = blink > 0;
    body.visible = holder == null && blink > 0;

    // ---- kamera: depan saat menunggu/hasil, belakang (bisa diputar) saat bermain
    final _ExArea cur = area;
    final bool portrait = hasLayout && gh > gw;
    final bool showcase = st == ArcadeStatus.ready || st == ArcadeStatus.over;
    // kamera ikut otomatis: saat berlari & tidak diputar manual ±1,4 dtk, kamera
    // pelan-pelan berayun ke belakang karakter (tidak saat berlari ke arah kamera)
    if (st == ArcadeStatus.playing) {
      _manualT += dt;
      double dy = yaw - camYaw;
      while (dy > math.pi) {
        dy -= math.pi * 2;
      }
      while (dy < -math.pi) {
        dy += math.pi * 2;
      }
      if (_recenter) {
        camYaw += dy * math.min(1, dt * 7);
        if (dy.abs() < 0.02) _recenter = false;
      } else if (_manualT > 1.4 && _speedNow > 1.2 && dy.abs() < 2.5) {
        camYaw += dy * math.min(1, dt * 1.3 * (_speedNow / 4.8));
      }
    }
    final double full = showcase ? (portrait ? 5.2 : 4.6) : (portrait ? 7.8 : 7.0) - _camLift * 1.2;
    // arah pandang kamera (kamera berada di pos − f·d)
    final double fx = showcase ? -math.sin(yaw) : math.sin(camYaw), fz = showcase ? -math.cos(yaw) : math.cos(camYaw);
    final double d = _rayRoom(cur, fx, fz, full);
    final double baseH = showcase ? 1.9 : (portrait ? 3.4 : 2.9) + _camLift * 4.6;
    final double h = baseH + (full - d) * 0.55;
    final vm.Vector3 wantPos = vm.Vector3(pos.x - fx * d, h, pos.z - fz * d);
    final double look = 2.6 - _camLift * 1.6;
    final vm.Vector3 wantTgt = showcase ? vm.Vector3(pos.x, portrait ? 0.85 : 1.0, pos.z) : vm.Vector3(pos.x + fx * look, 1.0, pos.z + fz * look);
    final double k = 1 - math.exp(-dt * (showcase ? 2.4 : 6.0));
    _camPos.setFrom(_camPos + (wantPos - _camPos) * k);
    _camTgt.setFrom(_camTgt + (wantTgt - _camTgt) * k);
    if (_shake > 0) _shake -= dt;
    final double sk = _shake > 0 ? _shake * 0.25 : 0;
    camera.position = _camPos + vm.Vector3(math.sin(_clock * 83) * sk, math.cos(_clock * 71) * sk * 0.6, 0);
    camera.target = _camTgt.clone();
    camera.fovRadiansY += ((portrait ? 62 : 54) * math.pi / 180 - camera.fovRadiansY) * k;

    // ---- area: gambar hanya area aktif (serta tanah tetangga dekat); sembunyikan penghalang kamera
    final double cx = _camPos.x, cz = _camPos.z;
    final double sx = pos.x - cx, sz = pos.z - cz;
    final double sl2 = math.max(1e-6, sx * sx + sz * sz);
    for (int ai = 0; ai < areas.length; ai++) {
      final _ExArea a = areas[ai];
      final bool activeArea = ai == areaIx;
      final bool showRoot = activeArea || (ai == areaIx - 1 && pos.z - cur.z0 < 16) || (ai == areaIx + 1 && (cur.unlocked || cur.z0 + cur.l - pos.z < 20));
      a.root.visible = showRoot;
      final _ExChest? cv = a.chest;
      if (cv != null) cv.root.visible = showRoot;
      if (activeArea) {
        for (final _Occ o in a.occ) {
          final double t = ((o.x - cx) * sx + (o.z - cz) * sz) / sl2;
          bool hide = false;
          if (t > -0.05 && t < 0.97) {
            final double ex = cx + sx * t - o.x, ez = cz + sz * t - o.z;
            hide = ex * ex + ez * ez < (o.r + 0.8) * (o.r + 0.8);
          }
          o.node.visible = !hide;
        }
      }
      for (final _ExItem it in a.items) {
        it.sign.visible = activeArea && it.painted;
        if (!activeArea) continue;
        final double dx = _camPos.x - it.pos.x, dz = _camPos.z - it.pos.z;
        it.sign.rotation = Arcade3D.rotY(math.atan2(-dx, -dz)) * Arcade3D.rotX(-math.pi / 2);
      }
      if (showRoot) {
        // pintu gerbang turun saat terbuka
        if (a.unlocked && a.doorT < 1) a.doorT = math.min(1, a.doorT + dt * 1.4);
        a.door.position = vm.Vector3(0, 1.5 - a.doorT * 3.2, a.z0 + a.l);
        a.lockMat.emissiveFactor = Arcade3D.lin(const Color(0xFFFFE7A8)) * (a.unlocked ? 0.1 : 0.35 + 0.25 * math.sin(_clock * 3));
        final _ExChest? c = a.chest;
        if (c != null) {
          if (c.open && c.lidT < 1) c.lidT = math.min(1, c.lidT + dt * 2.2);
          c.lid.rotation = Arcade3D.rotX(c.lidT * 1.9);
          final bool active = identical(a, area) && (phase == 'chest' || phase == 'treasure');
          c.glowMat.emissiveFactor = Arcade3D.lin(const Color(0xFFFFE7A8)) * (active ? 0.5 + 0.4 * math.sin(_clock * 4) : 0.15);
        }
      }
      // musuh: posisi, hadap, goyang (hanya di area aktif)
      for (final _ExEnemy e in a.enemies) {
        e.root.visible = activeArea;
        final AnimRig? erg = e.rig;
        if (!activeArea) {
          erg?.freeze(true);
          continue;
        }
        if (erg != null) {
          erg.freeze(st == ArcadeStatus.paused);
          // monster pustaka: berbalik halus di ujung lintasan, terbang = naik-turun pelan
          e.face = _turnTo(e.face, e.dir > 0 ? math.pi / 2 : -math.pi / 2, dt * 7);
          final double hover = e.flyer ? math.sin(_clock * 2.4 + e.t * 5) * 0.12 : 0;
          e.root.position = e.pos + vm.Vector3(0, hover, 0);
          e.root.rotation = Arcade3D.rotY(e.face);
          if (st != ArcadeStatus.paused) erg.update(dt);
          continue;
        }
        final double bob = e.kind == 'kumbang' || e.kind == 'kepiting' ? math.sin(_clock * 14) * 0.03 : math.sin(_clock * 8 + e.t * 9).abs() * 0.08;
        e.root.position = e.pos + vm.Vector3(0, bob, 0);
        final double face = e.dir > 0 ? math.pi / 2 : -math.pi / 2;
        e.root.rotation = switch (e.kind) {
          'bola' => Arcade3D.rotY(face) * Arcade3D.rotX(_clock * e.speed * 2 * e.dir),
          'kepiting' => Arcade3D.rotY(math.sin(_clock * 3) * 0.15),
          _ => Arcade3D.rotY(face + math.pi),
        };
      }
      // hewan: diam sebentar lalu berjalan ke titik dekat jalan setapak (hanya di area aktif)
      for (final _ExPet p in a.pets) {
        p.root.visible = activeArea;
        if (!activeArea) {
          p.rig.freeze(true);
          continue;
        }
        p.rig.freeze(st == ArcadeStatus.paused);
        if (st != ArcadeStatus.paused) {
          final vm.Vector3? g = p.goal;
          if (g == null) {
            p.wait -= dt;
            p.rig.loop('idle');
            if (p.wait <= 0) {
              final vm.Vector2 c = _pathAt(a.path, _petRnd.nextDouble() * 0.9 + 0.05);
              p.goal = vm.Vector3(
                (c.x + (_petRnd.nextDouble() - 0.5) * 6).clamp(a.minX + 1, a.maxX - 1),
                0,
                (p.pos.z + (c.y - p.pos.z).clamp(-6.0, 6.0) + (_petRnd.nextDouble() - 0.5) * 3).clamp(a.z0 + 2.5, a.z0 + a.l - 3),
              );
            }
          } else {
            final vm.Vector3 d = g - p.pos;
            final double len = d.length;
            if (len < 0.25) {
              p.goal = null;
              p.wait = 1.5 + _petRnd.nextDouble() * 3.5;
            } else {
              p.pos += d * (p.speed * dt / len);
              p.face = _turnTo(p.face, math.atan2(d.x, d.z), dt * 6);
              p.rig.loop(p.rig.has('walk') ? 'walk' : 'run', speed: p.speed);
            }
          }
          p.rig.update(dt);
        }
        p.root.position = p.pos;
        p.root.rotation = Arcade3D.rotY(p.face);
      }
    }

    // ---- cincin penanda interaksi
    final String? n = _near;
    vm.Vector3? at;
    double rad = 1.0;
    if (n != null && n.startsWith('item:')) {
      at = area.items[int.parse(n.substring(5))].pos;
    } else if (n == 'chest' && area.chest != null) {
      at = area.chest!.pos;
      rad = area.chest!.treasure ? 1.3 : 1.1;
    }
    ring.visible = at != null && st != ArcadeStatus.ready;
    if (at != null) {
      ring.position = vm.Vector3(at.x, 0.02, at.z);
      final double pulse = 1 + math.sin(_clock * 5) * 0.05;
      ring.scale = vm.Vector3(rad * pulse, 1, rad * pulse);
    }
    burst.update(dt);
    _syncAmbient(dt);
    _syncGuides(dt, st);
  }

  @override
  void renderScene(Canvas c) {}

  // ================================================================== PENUNJUK & DEBU
  /// Tujuan yang boleh ditunjukkan: benda pameran berikutnya, peti, atau gerbang.
  /// Misi "temukan" sengaja tidak ditunjukkan (itu soalnya).
  vm.Vector3? guideTarget() {
    final _ExArea a = area;
    switch (phase) {
      case 'learn':
        _ExItem? best;
        double bd = 1e9;
        for (final _ExItem it in a.items) {
          if (it.learned) continue;
          final double d = (it.pos.x - pos.x) * (it.pos.x - pos.x) + (it.pos.z - pos.z) * (it.pos.z - pos.z);
          if (d < bd) {
            bd = d;
            best = it;
          }
        }
        return best?.pos;
      case 'chest' || 'treasure':
        return a.chest?.pos;
      case 'gate':
        return vm.Vector3(0, 0, a.z0 + a.l);
    }
    return null;
  }

  void _buildGuides() {
    final fs.PhysicallyBasedMaterial gold = Arcade3D.mat(const Color(0xFFFFD27A), rough: 0.35, glow: 0.7);
    _marker = fs.Node(name: 'penanda');
    _marker.add(Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 0, topRadius: 0.32, height: 0.55, radialSegments: 4), gold)..position = vm.Vector3(0, 0, 0));
    _marker.add(Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 0.32, topRadius: 0, height: 0.22, radialSegments: 4), gold)..position = vm.Vector3(0, 0.38, 0));
    _marker.visible = false;
    scene.add(_marker);
    final fs.PhysicallyBasedMaterial dm = Arcade3D.mat(const Color(0xFFF4EBDD), rough: 1)
      ..baseColorFactor = vm.Vector4(0.92, 0.88, 0.8, 0.55)
      ..alphaMode = fs.AlphaMode.blend
      ..depthLayer = 2;
    final fs.Geometry g = fs.IcosphereGeometry(radius: 0.5, subdivisions: 1);
    for (int i = 0; i < (q == Quality3D.low ? 6 : 12); i++) {
      final fs.Node n = Arcade3D.mesh(g, dm)..visible = false;
      scene.add(n);
      _dust.add((n, vm.Vector3.zero(), 0));
    }
  }

  void _syncGuides(double dt, ArcadeStatus st) {
    // penanda emas berputar & memantul di atas tujuan
    final vm.Vector3? t = st == ArcadeStatus.playing ? guideTarget() : null;
    _marker.visible = t != null;
    if (t != null) {
      final double top = phase == 'gate' ? 4.4 : 3.3;
      _marker.position = vm.Vector3(t.x, top + math.sin(_clock * 3) * 0.18, t.z);
      _marker.rotation = Arcade3D.rotY(_clock * 1.8);
    }
    // debu kecil di kaki saat berlari (tidak di salju/museum yang berlantai keras tetap tipis)
    final bool run = st == ArcadeStatus.playing && !jumping && _speedNow > 2.6;
    _dustT -= dt;
    if (run && _dustT <= 0 && _dust.isNotEmpty) {
      _dustT = 0.11;
      final (fs.Node, vm.Vector3, double) d = _dust[_dustIx % _dust.length];
      _dustIx++;
      _dust[(_dustIx - 1) % _dust.length] = (d.$1, vm.Vector3(pos.x - math.sin(yaw) * 0.25 + (_dustIx.isEven ? 0.12 : -0.12), 0.08, pos.z - math.cos(yaw) * 0.25), 0.55);
    }
    for (int i = 0; i < _dust.length; i++) {
      final (fs.Node, vm.Vector3, double) d = _dust[i];
      final double life = d.$3 - dt;
      if (life <= 0) {
        d.$1.visible = false;
        if (d.$3 > 0) _dust[i] = (d.$1, d.$2, 0);
        continue;
      }
      final double k = 1 - life / 0.55;
      d.$1
        ..visible = area.world.indoor ? false : true
        ..position = d.$2 + vm.Vector3(0, k * 0.35, 0)
        ..scale = vm.Vector3.all(0.12 + k * 0.32) * (1 - k * 0.6);
      _dust[i] = (d.$1, d.$2, life);
    }
  }

  // ------------------------------------------------------------------ panah tujuan di tepi layar
  late final Widget _guideOverlay = RepaintBoundary(child: CustomPaint(painter: _GuidePainter(this), size: Size.infinite));

  @override
  bool get shouldRepaintOverlay => state.status.value == ArcadeStatus.playing && !frozen && guideTarget() != null;

  @override
  Widget? overlay() => _guideOverlay;

  /// (titik layar, di belakang kamera?, jarak meter) — null bila tidak ada tujuan.
  (Offset?, bool, double)? guideScreen() {
    if (state.status.value != ArcadeStatus.playing || frozen) return null;
    final vm.Vector3? t = guideTarget();
    if (t == null) return null;
    final double dist = math.sqrt((t.x - pos.x) * (t.x - pos.x) + (t.z - pos.z) * (t.z - pos.z));
    if (dist < 3) return null;
    final vm.Vector3 p = vm.Vector3(t.x, 2.6, t.z);
    final vm.Vector3 toT = p - _camPos;
    final vm.Vector3 fwd = (_camTgt - _camPos).normalized();
    final bool behind = toT.dot(fwd) < 0;
    return (project(p), behind, dist);
  }
}

/// Panah di tepi layar menuju tujuan bila tujuan di luar pandangan.
class _GuidePainter extends CustomPainter {
  _GuidePainter(this.game) : super(repaint: game.frame);
  final Explorer3DGame game;

  @override
  void paint(Canvas c, Size size) {
    final (Offset?, bool, double)? g = game.guideScreen();
    if (g == null) return;
    final Offset center = size.center(Offset.zero);
    Offset? p = g.$1;
    final bool behind = g.$2;
    const double m = 46;
    final Rect safe = Rect.fromLTRB(m, m + 120, size.width - m, size.height - m - 150);
    if (!behind && p != null && safe.contains(p)) return; // tujuan terlihat: penanda 3D sudah cukup
    Offset dir = p == null ? const Offset(0, -1) : (p - center);
    if (behind) dir = -dir;
    if (dir.distance < 1e-3) dir = const Offset(0, -1);
    dir = dir / dir.distance;
    // titik di tepi kotak aman
    final double sx = dir.dx.abs() < 1e-4 ? 1e9 : ((dir.dx > 0 ? safe.right : safe.left) - center.dx) / dir.dx;
    final double sy = dir.dy.abs() < 1e-4 ? 1e9 : ((dir.dy > 0 ? safe.bottom : safe.top) - center.dy) / dir.dy;
    final Offset at = center + dir * math.min(sx.abs(), sy.abs());
    final double ang = math.atan2(dir.dy, dir.dx);
    c.save();
    c.translate(at.dx, at.dy);
    // lingkaran lembut + panah
    c.drawCircle(const Offset(0, 3), 21, Paint()..color = const Color(0x242B3150));
    c.drawCircle(Offset.zero, 21, Paint()..shader = ui.Gradient.linear(const Offset(0, -21), const Offset(0, 21), const [Color(0xFFFFF4D6), Color(0xFFFFD27A)]));
    c.rotate(ang);
    final Path arrow = Path()
      ..moveTo(11, 0)
      ..lineTo(-6, -8)
      ..lineTo(-2, 0)
      ..lineTo(-6, 8)
      ..close();
    c.drawPath(arrow, Paint()..color = const Color(0xFF8A5A1C));
    c.restore();
    final TextPainter tp = game.text.get('${g.$3.round()} m', 120, 11.5, const Color(0xFF8A5A1C), weight: FontWeight.w600, maxLines: 1);
    final Offset tpos = at - dir * 36 - Offset(tp.width / 2, tp.height / 2);
    final RRect bg = RRect.fromRectAndRadius(Rect.fromLTWH(tpos.dx - 7, tpos.dy - 3, tp.width + 14, tp.height + 6), const Radius.circular(99));
    c.drawRRect(bg, Paint()..color = const Color(0xEEFFFFFF));
    tp.paint(c, tpos);
  }

  @override
  bool shouldRepaint(_GuidePainter o) => false;
}
