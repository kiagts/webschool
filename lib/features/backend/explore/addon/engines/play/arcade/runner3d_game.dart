// ============================================================================
// LARI 3D (runner3d) — jalan setapak hutan, 3 jalur, gerbang jawaban
// ----------------------------------------------------------------------------
// Dunia: pemain diam di z = 0 menghadap +Z; potongan jalan (chunk), pagar,
// pohon, rintangan, kristal, dan gerbang bergerak ke arah kamera (−Z).
// Kamera di belakang & atas pemain (sisi −Z), sehingga +X dunia = kanan layar.
//   • geser/ketuk kiri–kanan atau ← → / A D = pindah jalur
//   • geser atas / ketuk tengah / ↑ W Spasi = lompat
//   • lewati gerbang berisi jawaban benar → bintang + konfeti
//   • kristal = bonus · tabrak tong/peti/batu = energi berkurang
//
// Karakter: model .glb dari paket (data.models.player) dengan klip animasi
// (data.anim: {"run": "Running", "jump": "Jump", "idle": "Idle",
// "win": "Dance", "wave": "Wave", "hit": "No"}). Tanpa model → karakter
// bentuk dasar dengan lutut & siku yang menekuk.
// Kualitas otomatis (data.quality: low | medium | high untuk memaksa).
//
// Pustaka (server, diunduh sekali lalu disimpan di perangkat):
//   "character": "bunny"      karakter dari Pustaka Karakter 3D (mengalahkan models.player)
//   "kit": "hutan_sakura"     kit dari Pustaka Dunia 3D: langit, tanah, pohon & semak asli
//                             (boleh juga "world": "<id kit>")
// ============================================================================

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_scene/scene.dart' as fs;
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../../services/addon_sfx.dart';
import 'arcade3d.dart';
import 'arcade_core.dart';
import 'character_kit.dart';
import 'world_kit.dart';

/// Suasana dunia (data.world): "hutan" (bawaan), "senja", "salju".
class _World {
  const _World({
    required this.zenith,
    required this.horizon,
    required this.ground,
    required this.haze,
    required this.sun,
    required this.light,
    required this.lightDir,
    required this.intensity,
    required this.dirtA,
    required this.dirtB,
    required this.dirtDark,
    required this.dirtTrack,
    required this.grassA,
    required this.grassB,
    required this.grassLight,
    required this.grassDark,
    required this.greens,
    required this.pines,
    this.snowCaps = false,
    this.flowers = true,
  });
  final Color zenith, horizon, ground, haze;
  final vm.Vector3 sun, light, lightDir;
  final double intensity;
  final Color dirtA, dirtB, dirtDark, dirtTrack, grassA, grassB, grassLight, grassDark;
  final List<Color> greens, pines;
  final bool snowCaps, flowers;

  static Color _shift(Color c, double k) => k >= 0 ? Color.lerp(c, const Color(0xFFFFFFFF), k)! : Color.lerp(c, const Color(0xFF000000), -k)!;

  /// Warna jalan & rumput diselaraskan dengan kit dunia (tepi jalan menyatu dengan tanah kit).
  _World tinted({Color? ground, Color? path, Color? haze}) => _World(
        zenith: zenith,
        horizon: horizon,
        ground: this.ground,
        haze: haze ?? this.haze,
        sun: sun,
        light: light,
        lightDir: lightDir,
        intensity: intensity,
        dirtA: path == null ? dirtA : _shift(path, -0.1),
        dirtB: path == null ? dirtB : _shift(path, 0.12),
        dirtDark: path == null ? dirtDark : _shift(path, -0.28),
        dirtTrack: path == null ? dirtTrack : _shift(path, 0.2),
        grassA: ground == null ? grassA : _shift(ground, -0.12),
        grassB: ground == null ? grassB : _shift(ground, 0.08),
        grassLight: ground == null ? grassLight : _shift(ground, 0.22),
        grassDark: ground == null ? grassDark : _shift(ground, -0.3),
        greens: greens,
        pines: pines,
        snowCaps: snowCaps,
        flowers: flowers,
      );

  static final Map<String, _World> all = {
    'hutan': _World(
      zenith: const Color(0xFF9CC3E6),
      horizon: const Color(0xFFEAF0DC),
      ground: const Color(0xFF6F8E57),
      haze: const Color(0xFFDDE7D3),
      sun: vm.Vector3(0.45, 0.6, 0.65),
      light: vm.Vector3(1.0, 0.94, 0.84),
      lightDir: vm.Vector3(-0.45, -1.0, -0.55),
      intensity: 2.7,
      dirtA: const Color(0xFFA6835B),
      dirtB: const Color(0xFFCDB087),
      dirtDark: const Color(0xFF8D6C4A),
      dirtTrack: const Color(0xFFD3B98F),
      grassA: const Color(0xFF6A9449),
      grassB: const Color(0xFF9DC36A),
      grassLight: const Color(0xFFB5D27F),
      grassDark: const Color(0xFF4E7438),
      greens: const [Color(0xFF5E8F45), Color(0xFF79A957), Color(0xFF6B9C4C), Color(0xFF8DBA63)],
      pines: const [Color(0xFF3F6B47), Color(0xFF4C7A50), Color(0xFF56865A), Color(0xFF466F4E)],
    ),
    // matahari rendah di depan pemain: langit lavender–peach, cahaya keemasan
    'senja': _World(
      zenith: const Color(0xFF8F92D8),
      horizon: const Color(0xFFFFCBA6),
      ground: const Color(0xFF6E6A55),
      haze: const Color(0xFFF2D3C2),
      sun: vm.Vector3(0.25, 0.22, 0.95),
      light: vm.Vector3(1.0, 0.76, 0.56),
      lightDir: vm.Vector3(-0.25, -0.55, -0.9),
      intensity: 2.5,
      dirtA: const Color(0xFFA67A58),
      dirtB: const Color(0xFFD6A982),
      dirtDark: const Color(0xFF86624A),
      dirtTrack: const Color(0xFFE0BC95),
      grassA: const Color(0xFF7D9447),
      grassB: const Color(0xFFB9BE6A),
      grassLight: const Color(0xFFD6C784),
      grassDark: const Color(0xFF5B6E37),
      greens: const [Color(0xFF6F8F3F), Color(0xFF8AA650), Color(0xFF7C9B48), Color(0xFFA2B460)],
      pines: const [Color(0xFF3F5E45), Color(0xFF4E6B4B), Color(0xFF5A7650), Color(0xFF465F48)],
    ),
    // jalan setapak bersalju: tanah putih, pucuk cemara bertopi salju, tanpa bunga
    'salju': _World(
      zenith: const Color(0xFFA6C6EC),
      horizon: const Color(0xFFEFF3FA),
      ground: const Color(0xFFDCE5EF),
      haze: const Color(0xFFE7EEF6),
      sun: vm.Vector3(0.4, 0.5, 0.7),
      light: vm.Vector3(0.96, 0.97, 1.0),
      lightDir: vm.Vector3(-0.4, -1.0, -0.6),
      intensity: 2.3,
      dirtA: const Color(0xFFB6A592),
      dirtB: const Color(0xFFDCD3C7),
      dirtDark: const Color(0xFF948472),
      dirtTrack: const Color(0xFFE9E3DA),
      grassA: const Color(0xFFE6EDF5),
      grassB: const Color(0xFFFFFFFF),
      grassLight: const Color(0xFFFFFFFF),
      grassDark: const Color(0xFFC9D5E4),
      greens: const [Color(0xFFE9EFF6), Color(0xFFDDE6F0), Color(0xFFF5F8FC), Color(0xFF6E8F6A)],
      pines: const [Color(0xFF3E5F55), Color(0xFF4A6B5E), Color(0xFF557566), Color(0xFF42645A)],
      snowCaps: true,
      flowers: false,
    ),
  };
}

class _Gate3D {
  _Gate3D(this.root, this.board, this.boardMat, this.face, this.faceMat);
  final fs.Node root;
  final fs.Node board;
  final fs.PhysicallyBasedMaterial boardMat;

  /// Permukaan papan bertulisan (tekstur dicetak per ronde).
  final fs.Node face;
  final fs.PhysicallyBasedMaterial faceMat;
  int lane = 1;
  ArcadeOption? option;
  bool used = false;
}

class _Thing3D {
  _Thing3D(this.node, {this.height = 0.8});
  final fs.Node node;
  final double height;
  int lane = 1;
  double z = -100;
  bool active = false;
}

class Runner3DGame extends Arcade3DGame {
  Runner3DGame({required super.allRounds, required super.rules, required super.state, required super.accent, super.sprites = const {}, super.data = const {}});

  static const List<double> laneX = [-1.7, 0, 1.7];
  static const double spawnZ = 46, chunkLen = 12, pathW = 7.6;
  static const int nChunks = 9;
  static const double boardY = 2.35;
  static const List<Color> boardColors = [Color(0xFFDCE3FF), Color(0xFFFFE0E8), Color(0xFFD9F2E4)];

  /// Nama klip yang dicoba per peran bila data.anim tidak menyebutkan.
  static const Map<String, List<String>> clipNames = {
    'run': ['Running', 'Run', 'run', 'running', 'Sprint', 'Run_Forward', 'RunFast'],
    'jump': ['Jump', 'jump', 'Jump_Start', 'Jumping', 'WalkJump'],
    'idle': ['Idle', 'idle', 'Idle_Neutral', 'Breathing', 'Stand'],
    'win': ['Dance', 'Victory', 'Cheer', 'Celebrate', 'ThumbsUp', 'Yes'],
    'wave': ['Wave', 'wave', 'Hello', 'Greeting'],
    'hit': ['No', 'Hit', 'HitReact', 'Hit_React', 'HitRecieve'],
  };

  // ------------------------------------------------------------------ status logika
  int lane = 1;
  double px = 0, py = 0, vy = 0;
  bool jumping = false;
  double dist = 0;
  double rowZ = -100;
  bool rowActive = false, rowResolved = false;
  double resolveT = 0;
  double shakeT = 0, hurtT = 0;
  int? chosen;

  // ---- kecepatan & waktu reaksi
  /// Kecepatan dasar disesuaikan dengan skala rules.speed (0.775 pelan · 1.0 normal · 1.25 cepat).
  double get _base => (8.2 * rules.speed).clamp(6.2, 11.0);

  /// Laju adaptif: pelan di awal, naik saat benar, turun saat salah.
  double _pace = 0.85;

  /// Sedikit melambat menjelang gerbang (bisa dimatikan: data.slow_gate = false).
  double _slow = 1;
  double get speed => _base * _pace * _slow;

  /// Waktu (detik) dari gerbang muncul sampai tiba — data.lead_time.
  double get _lead => (data['lead_time'] is num ? (data['lead_time'] as num).toDouble() : 6.2 - rules.difficulty * 1.1).clamp(4.5, 9.0);
  double _spawnNow = spawnZ;
  double _roundStartZ = spawnZ;
  double _camFastT = 0;
  bool _disposed = false;

  /// Perbandingan laju terhadap normal (untuk animasi lari & FOV).
  double get _runRate => speed / 8.5;

  // ---- gerak halus
  double _laneFromX = 0, _laneT = 1, _jumpBuf = 0, _stepPh = 0, _lean = 0;

  // ------------------------------------------------------------------ node
  late final Quality3D q;
  late final _World w = _resolveWorld();

  /// Kit dunia & karakter dari pustaka (null = bentuk dasar bawaan).
  WorldKit? _kit;
  CharacterKit? _char;

  String get _kitId {
    final String k = '${data['kit'] ?? ''}';
    if (k.isNotEmpty) return k;
    final String wd = '${data['world'] ?? ''}';
    return wd.isEmpty || _World.all.containsKey(wd) ? '' : wd;
  }

  _World _resolveWorld() {
    final WorldKit? k = _kit;
    final _World base = _World.all['${data['world'] ?? ''}'] ?? _World.all[k?.base ?? ''] ?? _World.all['hutan']!;
    return k == null ? base : base.tinted(ground: k.groundColor, path: k.pathColor, haze: k.fog);
  }
  late final fs.Node player, body, torso, head, armL, armR, foreL, foreR, legL, legR, shinL, shinR;
  fs.Node? holder;
  AnimRig? rig;
  final List<fs.Node> chunks = <fs.Node>[];
  final List<_Gate3D> gates = <_Gate3D>[];
  final List<_Thing3D> gems = <_Thing3D>[];
  final List<_Thing3D> blocks = <_Thing3D>[];
  late final Burst3D burst;
  late final fs.PhysicallyBasedMaterial goodMat, badMat;

  // kamera halus
  final vm.Vector3 _camPos = vm.Vector3(2.0, 1.8, 5.2);
  final vm.Vector3 _camTgt = vm.Vector3(0, 1.0, 0);
  ArcadeStatus _seen = ArcadeStatus.ready;
  double _waveT = 0;

  // ================================================================== BANGUN
  @override
  Future<void> build3D(AddonPack pack, {void Function(String step, double p)? onProgress}) async {
    q = quality;
    applyQuality(q);
    final String kid = _kitId;
    if (kid.isNotEmpty) {
      onProgress?.call('Mengunduh dunia 3D…', 0.05);
      try {
        _kit = await WorldLibrary.instance
            .load(
              kid,
              maxTexture: q == Quality3D.high ? 2048 : 1024,
              onProgress: onProgress == null ? null : (p) => onProgress('Mengunduh dunia 3D…', (0.05 + p.clamp(0.0, 1.0) * 0.50).clamp(0.05, 0.55)),
            )
            .timeout(const Duration(seconds: 90));
      } catch (e) {
        debugPrint('[Runner3D] kit "$kid" dilewati: $e');
      }
    }
    final String cid = '${data['character'] ?? ''}';
    if (cid.isNotEmpty) {
      onProgress?.call('Mengunduh karakter 3D…', 0.55);
      try {
        _char = await CharacterLibrary.instance
            .load(
              cid,
              onProgress: onProgress == null ? null : (p) => onProgress('Mengunduh karakter 3D…', (0.55 + p.clamp(0.0, 1.0) * 0.22).clamp(0.55, 0.77)),
            )
            .timeout(const Duration(seconds: 60));
      } catch (e) {
        debugPrint('[Runner3D] karakter "$cid" dilewati: $e');
      }
    }
    onProgress?.call('Menyusun lintasan 3D…', 0.80);
    _sky();
    _textures();
    onProgress?.call('Menyusun lintasan 3D…', 0.85);
    final WorldKit? k = _kit;
    final fs.Texture2D? kg = k?.ground;
    if (k != null && kg != null) {
      _grassM
        ..baseColorTexture = kg
        ..baseColorTextureTransform = fs.TextureTransform(scale: vm.Vector2(34 / k.groundTile, chunkLen / k.groundTile));
      _grassM.baseColorFactor = Arcade3D.lin(k.groundTint);
    }
    final math.Random r = math.Random(11);
    for (int i = 0; i < nChunks; i++) {
      final fs.Node c = _chunk(i, r);
      scene.add(c);
      chunks.add(c);
    }
    onProgress?.call('Menyiapkan pemain & gerbang…', 0.92);
    await _player(pack);
    onProgress?.call('Menyiapkan pemain & gerbang…', 0.95);
    _gates();
    _pickups();
    burst = Burst3D(scene, const [Color(0xFFF6C77A), Color(0xFFAAB6FF), Color(0xFFF5A8C8), Color(0xFF9FDDB8)]);
    built = true;
    sync3D(0);
    onProgress?.call('Siap bermain!', 1.0);
  }

  // ------------------------------------------------------------------ langit, cahaya, efek
  void _sky() {
    final Color haze = w.haze;
    final fs.GradientSkySource sky = fs.GradientSkySource(
      zenithColor: Arcade3D.lin3(w.zenith),
      horizonColor: Arcade3D.lin3(w.horizon),
      groundColor: Arcade3D.lin3(w.ground),
      sunDirection: w.sun.normalized(),
      sunColor: w.light * 2.4,
    );
    scene.skybox = fs.Skybox(sky);
    // langit yang sama menerangi semua benda (pantulan & cahaya lingkungan)
    if (q != Quality3D.low) scene.skyEnvironment = fs.SkyEnvironment(sky);
    scene.directionalLight = fs.DirectionalLight(
      direction: w.lightDir,
      color: w.light,
      intensity: w.intensity,
      castsShadow: q != Quality3D.low,
      shadowCascadeCount: q == Quality3D.high ? 2 : 1,
      shadowMaxDistance: q == Quality3D.low ? 26 : 46,
      shadowMapResolution: q == Quality3D.high ? 2048 : 1024,
      shadowSoftness: 0.16,
    );
    scene.fog
      ..enabled = true
      ..mode = fs.FogMode.linear
      ..start = 48
      ..end = 106
      ..maxOpacity = 1
      ..color = Arcade3D.lin3(haze);
    final WorldKit? k = _kit;
    if (k != null) {
      final fs.EnvironmentMap? env = k.environment;
      if (env != null) {
        // langit kit (foto equirect) sebagai latar & cahaya sekitar
        scene.skyEnvironment = null;
        scene.environment = env;
        scene.environmentIntensity = k.envIntensity;
        scene.skybox = fs.Skybox(fs.EnvironmentSkySource(), intensity: k.envIntensity);
      }
      final Color? sc = k.sunColor;
      scene.directionalLight = fs.DirectionalLight(
        direction: k.sunDir ?? w.lightDir,
        color: sc == null ? w.light : Arcade3D.lin3(sc),
        intensity: k.sunIntensity ?? w.intensity,
        castsShadow: q != Quality3D.low,
        shadowCascadeCount: q == Quality3D.high ? 2 : 1,
        shadowMaxDistance: q == Quality3D.low ? 26 : 46,
        shadowMapResolution: q == Quality3D.high ? 2048 : 1024,
        shadowSoftness: 0.16,
      );
      // gerbang muncul ±44–74 m di depan → kabut tidak boleh terlalu dekat
      scene.fog
        ..start = math.max(k.fogStart ?? 48.0, 38.0)
        ..end = math.max(k.fogEnd ?? 106.0, 88.0);
    }
    if (q == Quality3D.low) return; // HP: tanpa efek layar tambahan (ringan untuk GPU)
    final pp = scene.postProcess;
    pp.colorGrading
      ..enabled = true
      ..saturation = 1.06
      ..temperature = 0.06
      ..contrast = 1.04;
    pp.vignette
      ..enabled = true
      ..intensity = 0.22
      ..radius = 0.82;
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

  // ------------------------------------------------------------------ tekstur jalan & rumput
  late final fs.Texture2D _dirtTex, _grassTex;

  Color _grass(double u, double v, {int seed = 5}) {
    final double n = Tex3D.fbm(u, v, base: 8, octaves: 3, seed: seed);
    Color c = Tex3D.mix(w.grassA, w.grassB, n);
    final double s = Tex3D.noise(u, v, 64, seed + 40);
    if (s > 0.78) c = Tex3D.mix(c, w.grassLight, (s - 0.78) * 3);
    if (s < 0.16) c = Tex3D.mix(c, w.grassDark, (0.16 - s) * 3);
    return c;
  }

  void _textures() {
    final int res = q == Quality3D.high ? 192 : (q == Quality3D.medium ? 128 : 96);
    final double l1 = 0.5 - 1.7 / pathW, l2 = 0.5 + 1.7 / pathW;
    _dirtTex = Tex3D.build(res, res, (u, v) {
      final double n = Tex3D.fbm(u, v, base: 4, octaves: 3, seed: 3);
      final double n2 = Tex3D.fbm(u, v, base: 16, octaves: 2, seed: 7);
      Color c = Tex3D.mix(w.dirtA, w.dirtB, n);
      if (n2 > 0.62) c = Tex3D.mix(c, w.dirtDark, (n2 - 0.62) * 2.2);
      // jejak padat di tengah tiap jalur (petunjuk jalur yang halus)
      final double dl = math.min((u - 0.5).abs(), math.min((u - l1).abs(), (u - l2).abs()));
      c = Tex3D.mix(c, w.dirtTrack, math.exp(-math.pow(dl / 0.045, 2).toDouble()) * 0.35);
      // kerikil
      final double p = Tex3D.noise(u, v, 96, 21);
      if (p > 0.84) c = Tex3D.mix(c, const Color(0xFFE8DCC4), (p - 0.84) * 5);
      if (p < 0.1) c = Tex3D.mix(c, const Color(0xFF7A5E43), (0.1 - p) * 5);
      // tepi berumput yang tidak rata
      final double d = (u - 0.5).abs();
      final double edge = 0.37 + (Tex3D.noise(0.37, v, 10, 11) - 0.5) * 0.07 + (n2 - 0.5) * 0.04;
      final double t = ((d - edge + 0.02) / 0.05).clamp(0.0, 1.0);
      if (t <= 0) return c;
      return Tex3D.mix(c, _grass(u, v), t * t * (3 - 2 * t));
    });
    _grassTex = Tex3D.build(res ~/ 2, res ~/ 2, (u, v) => _grass(u, v, seed: 9));
  }

  // ------------------------------------------------------------------ satu potong jalan + hiasan
  fs.Node _chunk(int index, math.Random r) {
    final fs.Node c = fs.Node(name: 'chunk$index');
    for (final double z in const [-3.0, 3.0]) {
      final fs.Node p = Arcade3D.mesh(_pathG, _dirtM);
      p.position = vm.Vector3(0, 0, z);
      c.add(p);
    }
    for (final int s in const [-1, 1]) {
      final fs.Node g = Arcade3D.mesh(_sideG, _grassM);
      g.position = vm.Vector3(s * (pathW / 2 + 17), 0, 0);
      c.add(g);
    }
    final WorldKit? kit = _kit;
    if (kit != null && kit.props.isNotEmpty) {
      _kitChunk(c, r, kit);
      return c;
    }

    final List<(vm.Matrix4, Color?)> posts = [], rails = [], tufts = [], leaves = [], rocks = [], caps = [], stems = [], flowers = [], trunks = [], cones = [], blobs = [];
    double rr(double a, double b) => a + r.nextDouble() * (b - a);
    Color pick(List<Color> l) => l[r.nextInt(l.length)];
    const List<Color> woods = [Color(0xFF8A6442), Color(0xFF7B5A3C), Color(0xFF9A7350)];
    final List<Color> greens = w.greens;
    final List<Color> pines = w.pines;
    final int dense = switch (q) {
      Quality3D.low => 1,
      Quality3D.medium => 2,
      Quality3D.high => 3,
    };

    for (final int s in const [-1, 1]) {
      // pagar kayu di tepi jalan (tidak di setiap potong)
      if (r.nextDouble() < 0.6) {
        final double fx = s * (pathW / 2 + 0.25);
        for (double z = -6; z <= 6; z += 2) {
          posts.add((Arcade3D.place(vm.Vector3(fx, 0.5, z), r: Arcade3D.rotZ(rr(-0.06, 0.06)), s: vm.Vector3(1, rr(0.9, 1.1), 1)), pick(woods)));
          if (z < 6) {
            for (final double y in const [0.45, 0.82]) {
              rails.add((Arcade3D.place(vm.Vector3(fx, y + rr(-0.03, 0.03), z + 1), r: Arcade3D.rotX(rr(-0.04, 0.04))), pick(woods)));
            }
          }
        }
      }
      // rumput
      for (int i = 0; i < 18 * dense; i++) {
        final double x = s * rr(pathW / 2 - 0.15, pathW / 2 + 9);
        tufts.add((Arcade3D.place(vm.Vector3(x, 0.16, rr(-6, 6)), r: Arcade3D.rotY(rr(0, 6.28)) * Arcade3D.rotZ(rr(-0.25, 0.25)), s: vm.Vector3.all(rr(0.6, 1.5))), pick(greens)));
      }
      // pakis (daun memanjang yang mekar dari tengah)
      if (q != Quality3D.low) {
        for (int i = 0; i < 2 + dense; i++) {
          final vm.Vector3 at = vm.Vector3(s * rr(pathW / 2 + 0.4, pathW / 2 + 4), 0.05, rr(-5.5, 5.5));
          final double k = rr(0.8, 1.3);
          final Color col = pick(greens);
          for (int j = 0; j < 7; j++) {
            final vm.Quaternion rot = Arcade3D.rotY(j * math.pi * 2 / 7 + rr(-0.2, 0.2)) * Arcade3D.rotX(-rr(0.45, 0.75));
            final vm.Vector3 off = rot.rotated(vm.Vector3(0, 0, 0.28 * k));
            leaves.add((Arcade3D.place(at + off, r: rot, s: vm.Vector3(0.17 * k, 0.05 * k, 0.6 * k)), col));
          }
        }
      }
      // batu
      for (int i = 0; i < 1 + dense; i++) {
        final double x = s * rr(pathW / 2 - 0.1, pathW / 2 + 7);
        final double k = rr(0.25, 0.8);
        rocks.add((Arcade3D.place(vm.Vector3(x, k * 0.12, rr(-6, 6)), r: Arcade3D.rotY(rr(0, 6.28)) * Arcade3D.rotX(rr(-0.3, 0.3)), s: vm.Vector3(k * rr(0.8, 1.4), k * rr(0.45, 0.7), k)), pick(const [Color(0xFF9C978D), Color(0xFFB1AA9C), Color(0xFF8C887F)])));
      }
      // jamur & bunga kecil di tepi jalan
      if (q != Quality3D.low && w.flowers) {
        for (int i = 0; i < dense - 1 + r.nextInt(2); i++) {
          final vm.Vector3 at = vm.Vector3(s * rr(pathW / 2 + 0.3, pathW / 2 + 3), 0, rr(-5.5, 5.5));
          for (int j = 0; j < 3; j++) {
            final vm.Vector3 p = at + vm.Vector3(rr(-0.25, 0.25), 0, rr(-0.25, 0.25));
            final double k = rr(0.7, 1.3);
            stems.add((Arcade3D.place(p + vm.Vector3(0, 0.07 * k, 0), s: vm.Vector3.all(k)), const Color(0xFFF3EEE4)));
            caps.add((Arcade3D.place(p + vm.Vector3(0, 0.15 * k, 0), s: vm.Vector3(0.17 * k, 0.09 * k, 0.17 * k)), pick(const [Color(0xFFE47B79), Color(0xFFD9685F), Color(0xFFE9A15F)])));
          }
        }
        for (int i = 0; i < 6 * dense; i++) {
          flowers.add((Arcade3D.place(vm.Vector3(s * rr(pathW / 2 - 0.05, pathW / 2 + 3.5), rr(0.08, 0.18), rr(-6, 6)), s: vm.Vector3.all(rr(0.06, 0.09))), pick(const [Color(0xFF8FB3F2), Color(0xFFF4F1F8), Color(0xFFF2D36B), Color(0xFFC9A3F0)])));
        }
      }
      // semak
      for (int i = 0; i < 2 + dense; i++) {
        final double k = rr(0.6, 1.3);
        blobs.add((Arcade3D.place(vm.Vector3(s * rr(pathW / 2 + 1.0, pathW / 2 + 5), k * 0.45, rr(-6, 6)), r: Arcade3D.rotY(rr(0, 6.28)), s: vm.Vector3(k * 1.2, k * 0.85, k)), pick(greens)));
      }
      // pohon cemara (dekat & jauh) dan pohon rindang
      final int nPine = 2 + dense + (q == Quality3D.low ? 0 : 2);
      for (int i = 0; i < nPine; i++) {
        final bool far = i >= 2 + dense;
        final double h = far ? rr(9, 14) : rr(5, 8.5);
        final vm.Vector3 at = vm.Vector3(s * (far ? rr(13, 26) : rr(pathW / 2 + 2.2, pathW / 2 + 8)), 0, rr(-6, 6));
        trunks.add((Arcade3D.place(at + vm.Vector3(0, h * 0.15, 0), s: vm.Vector3(h * 0.09, h * 0.3, h * 0.09)), pick(woods)));
        final Color col = pick(pines);
        for (int t = 0; t < 4; t++) {
          final double rad = h * (0.3 - t * 0.055);
          // dunia salju: tingkat teratas bertopi salju
          final Color tc = w.snowCaps && t == 3 ? const Color(0xFFF2F6FA) : col;
          cones.add((Arcade3D.place(at + vm.Vector3(0, h * (0.3 + t * 0.17), 0), r: Arcade3D.rotY(rr(0, 6.28)), s: vm.Vector3(rad * 2, h * 0.36, rad * 2)), tc));
        }
      }
      if (r.nextDouble() < 0.7) {
        final double h = rr(4, 6);
        final vm.Vector3 at = vm.Vector3(s * rr(pathW / 2 + 3, pathW / 2 + 9), 0, rr(-5, 5));
        trunks.add((Arcade3D.place(at + vm.Vector3(0, h * 0.25, 0), s: vm.Vector3(h * 0.07, h * 0.5, h * 0.07)), pick(woods)));
        final Color col = pick(greens);
        for (int t = 0; t < 3; t++) {
          final double k = h * rr(0.28, 0.4);
          blobs.add((Arcade3D.place(at + vm.Vector3(rr(-0.6, 0.6), h * rr(0.62, 0.82), rr(-0.6, 0.6)), r: Arcade3D.rotY(rr(0, 6.28)), s: vm.Vector3(k * 1.15, k * 0.9, k)), col));
        }
      }
    }

    void add(List<(vm.Matrix4, Color?)> items, fs.Geometry g, fs.Material m) {
      if (items.isNotEmpty) c.add(Arcade3D.instances(g, m, items));
    }

    add(posts, _postG, _woodM);
    add(rails, _railG, _woodM);
    add(trunks, _trunkG, _woodM);
    add(tufts, _tuftG, _leafM);
    add(leaves, _leafG, _leafM);
    add(rocks, _rockG, _rockM);
    add(blobs, _blobG, _leafM);
    add(cones, _coneG, _leafM);
    add(stems, _stemG, _leafM);
    add(caps, _capG, _capM);
    add(flowers, _flowerG, _capM);
    return c;
  }

  /// Hiasan satu potong jalan dari kit dunia: semak di tepi jalan, dua baris
  /// pohon, latar jauh, batu/pakis, rumput & bunga. Satu draw call per bagian.
  void _kitChunk(fs.Node c, math.Random r, WorldKit k) {
    final Map<(fs.Geometry, fs.Material), List<(vm.Matrix4, Color?)>> bk = <(fs.Geometry, fs.Material), List<(vm.Matrix4, Color?)>>{};
    double rr(double a, double b) => a + r.nextDouble() * (b - a);
    WorldProp? pick(List<WorldProp> l) => l.isEmpty ? null : l[r.nextInt(l.length)];
    void inst(WorldProp p, double x, double z) {
      final double s = rr(p.scaleMin, p.scaleMax);
      final vm.Matrix4 m = Arcade3D.place(vm.Vector3(x, 0, z), r: Arcade3D.rotY(rr(0, math.pi * 2)), s: vm.Vector3.all(s));
      for (final (fs.Geometry, fs.Material, vm.Matrix4) part in p.parts) {
        (bk[(part.$1, part.$2)] ??= <(vm.Matrix4, Color?)>[]).add((m * part.$3, null));
      }
    }

    final int dense = switch (q) {
      Quality3D.low => 1,
      Quality3D.medium => 2,
      Quality3D.high => 3,
    };
    const double half = chunkLen / 2, edgeX = pathW / 2;
    final List<WorldProp> edge = k.role('edge'), tall = k.role('tall'), far = k.role('far'), mark = k.role('landmark');
    for (final int sd in const [-1, 1]) {
      final WorldProp? e0 = pick(edge);
      if (e0 != null) {
        final double step = e0.spacing ?? 1.5;
        for (double z = -half + rr(0, step); z < half; z += step) {
          inst(pick(edge)!, sd * (edgeX + 0.7 + rr(0, 0.35)), z);
        }
      }
      if (tall.isNotEmpty) {
        final double step = tall.first.spacing ?? 4.2;
        for (double z = -half + rr(0, step); z < half; z += rr(step * 0.85, step * 1.2)) {
          inst(pick(tall)!, sd * rr(edgeX + 2.6, edgeX + 5.2), z);
          if (q != Quality3D.low) inst(pick(tall)!, sd * rr(edgeX + 7.5, edgeX + 12), z + rr(-1.5, 1.5));
        }
      }
      if (far.isNotEmpty && q == Quality3D.high) inst(pick(far)!, sd * rr(19, 27), rr(-half, half));
      if (mark.isNotEmpty && r.nextDouble() < 0.12) inst(pick(mark)!, sd * rr(edgeX + 9, edgeX + 14), rr(-half + 2, half - 2));
      for (final WorldProp p in k.role('scatter')) {
        final int n = ((p.count ?? 3) * 0.35 + r.nextDouble()).floor();
        for (int i = 0; i < n; i++) {
          inst(p, sd * rr(edgeX + 1.3, edgeX + 8), rr(-half, half));
        }
      }
      for (final WorldProp p in k.role('detail')) {
        final int n = ((p.count ?? 10) * 0.22 * dense + r.nextDouble()).floor();
        for (int i = 0; i < n; i++) {
          inst(p, sd * rr(edgeX + 0.2, edgeX + 9), rr(-half, half));
        }
      }
    }
    bk.forEach((key, items) => c.add(Arcade3D.instances(key.$1, key.$2, items)));
  }

  // geometri & material bersama (dibuat sekali, dipakai semua potong jalan)
  late final fs.Geometry _pathG = fs.PlaneGeometry(width: pathW, depth: chunkLen / 2);
  late final fs.Geometry _sideG = fs.PlaneGeometry(width: 34, depth: chunkLen);
  late final fs.PhysicallyBasedMaterial _dirtM = Arcade3D.mat(Colors.white, rough: 0.96)..baseColorTexture = _dirtTex;
  late final fs.PhysicallyBasedMaterial _grassM = Arcade3D.mat(Colors.white, rough: 0.98)
    ..baseColorTexture = _grassTex
    ..baseColorTextureTransform = fs.TextureTransform(scale: vm.Vector2(6, 2));
  late final fs.Geometry _postG = fs.CuboidGeometry(vm.Vector3(0.13, 1.0, 0.13));
  late final fs.Geometry _railG = fs.CuboidGeometry(vm.Vector3(0.07, 0.09, 2.04));
  late final fs.Geometry _trunkG = fs.CylinderGeometry(bottomRadius: 0.5, topRadius: 0.38, height: 1, radialSegments: 8);
  late final fs.Geometry _tuftG = fs.CylinderGeometry(bottomRadius: 0.07, topRadius: 0, height: 0.34, radialSegments: 4);
  late final fs.Geometry _leafG = fs.IcosphereGeometry(radius: 0.5, subdivisions: 1);
  late final fs.Geometry _rockG = fs.IcosphereGeometry(radius: 0.5, subdivisions: 1);
  late final fs.Geometry _blobG = fs.IcosphereGeometry(radius: 0.5, subdivisions: 2);
  late final fs.Geometry _coneG = fs.CylinderGeometry(bottomRadius: 0.5, topRadius: 0, height: 1, radialSegments: 9);
  late final fs.Geometry _stemG = fs.CylinderGeometry(bottomRadius: 0.035, topRadius: 0.03, height: 0.14, radialSegments: 6);
  late final fs.Geometry _capG = fs.SphereGeometry(radius: 0.5, segments: 12, rings: 8);
  late final fs.Geometry _flowerG = fs.IcosphereGeometry(radius: 0.5, subdivisions: 0);
  late final fs.PhysicallyBasedMaterial _woodM = Arcade3D.mat(Colors.white, rough: 0.85);
  late final fs.PhysicallyBasedMaterial _leafM = Arcade3D.mat(Colors.white, rough: 0.8);
  late final fs.PhysicallyBasedMaterial _rockM = Arcade3D.mat(Colors.white, rough: 0.9);
  late final fs.PhysicallyBasedMaterial _capM = Arcade3D.mat(Colors.white, rough: 0.55);

  // ------------------------------------------------------------------ pemain
  Future<void> _player(AddonPack pack) async {
    player = fs.Node(name: 'player');
    body = fs.Node(name: 'body');
    final Color shirt = Color.lerp(accent, const Color(0xFFAAB6FF), 0.55)!;
    final fs.PhysicallyBasedMaterial shirtM = Arcade3D.mat(shirt, rough: 0.6);
    final fs.PhysicallyBasedMaterial skinM = Arcade3D.mat(const Color(0xFFF2C9A5), rough: 0.6);
    final fs.PhysicallyBasedMaterial pantsM = Arcade3D.mat(const Color(0xFF46557A), rough: 0.75);
    final fs.PhysicallyBasedMaterial shoeM = Arcade3D.mat(const Color(0xFFF7F5F0), rough: 0.5);
    torso = fs.Node(name: 'torso');
    torso.position = vm.Vector3(0, 0.95, 0);
    body.add(torso);
    final fs.Node chest = Arcade3D.mesh(fs.CapsuleGeometry(radius: 0.26, height: 0.36), shirtM);
    chest.position = vm.Vector3(0, 0.12, 0);
    torso.add(chest);
    head = fs.Node(name: 'head');
    head.position = vm.Vector3(0, 0.62, 0);
    torso.add(head);
    head.add(Arcade3D.mesh(fs.SphereGeometry(radius: 0.22), skinM));
    final fs.Node hair = Arcade3D.mesh(fs.SphereGeometry(radius: 0.235, segments: 24, rings: 12), Arcade3D.mat(const Color(0xFF3B2A22), rough: 0.8));
    hair.position = vm.Vector3(0, 0.05, -0.03);
    hair.scale = vm.Vector3(1, 0.85, 1);
    head.add(hair);
    final fs.Node bag = Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(0.4, 0.44, 0.18)), Arcade3D.mat(const Color(0xFFF2C46B), rough: 0.6));
    bag.position = vm.Vector3(0, 0.12, -0.26);
    torso.add(bag);

    // anggota tubuh 2 ruas: pangkal (bahu/pinggul) → ujung (siku/lutut)
    (fs.Node, fs.Node) limb(fs.Node parent, double x, double y, double r, double h1, double h2, fs.Material m1, fs.Material m2, {fs.Material? tip}) {
      final fs.Node top = fs.Node()..position = vm.Vector3(x, y, 0);
      final fs.Node a = Arcade3D.mesh(fs.CapsuleGeometry(radius: r, height: h1), m1);
      a.position = vm.Vector3(0, -(h1 / 2 + r * 0.5), 0);
      top.add(a);
      final fs.Node joint = fs.Node()..position = vm.Vector3(0, -(h1 + r), 0);
      final fs.Node b = Arcade3D.mesh(fs.CapsuleGeometry(radius: r * 0.9, height: h2), m2);
      b.position = vm.Vector3(0, -(h2 / 2 + r * 0.4), 0);
      joint.add(b);
      if (tip != null) {
        final fs.Node shoe = Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(r * 2.1, r * 1.1, r * 3.2)), tip);
        shoe.position = vm.Vector3(0, -(h2 + r * 1.2), r * 0.7);
        joint.add(shoe);
      }
      top.add(joint);
      parent.add(top);
      return (top, joint);
    }

    final (fs.Node, fs.Node) aL = limb(torso, -0.34, 0.3, 0.075, 0.2, 0.2, shirtM, skinM);
    final (fs.Node, fs.Node) aR = limb(torso, 0.34, 0.3, 0.075, 0.2, 0.2, shirtM, skinM);
    final (fs.Node, fs.Node) lL = limb(body, -0.13, 0.72, 0.1, 0.22, 0.24, pantsM, pantsM, tip: shoeM);
    final (fs.Node, fs.Node) lR = limb(body, 0.13, 0.72, 0.1, 0.22, 0.24, pantsM, pantsM, tip: shoeM);
    armL = aL.$1;
    foreL = aL.$2;
    armR = aR.$1;
    foreR = aR.$2;
    legL = lL.$1;
    shinL = lL.$2;
    legR = lR.$1;
    shinR = lR.$2;
    player.add(body);

    final CharacterKit? ck = _char;
    if (ck != null) {
      try {
        final (fs.Node hold, fs.Node cm) = await ck.build(maxTexture: q == Quality3D.high ? 2048 : 1024);
        final AnimRig rg = ck.rig(cm, fallback: clipNames);
        body.visible = false;
        player.add(hold);
        holder = hold;
        if (!rg.isEmpty) {
          rig = rg;
          rg.loop(rg.has('idle') ? 'idle' : (rg.has('run') ? 'run' : rg.clips.keys.first));
        }
      } catch (e) {
        debugPrint('[Runner3D] karakter "${ck.id}" gagal dimuat: $e');
      }
    }
    final fs.Node? model = holder != null ? null : await loadModel(pack, 'player');
    if (model != null) {
      body.visible = false;
      double ms = (data['model_scale'] is num) ? (data['model_scale'] as num).toDouble() : 0;
      if (ms <= 0) {
        // skala otomatis: tinggi model ≈ 1,75 m
        final vm.Aabb3? b = model.combinedLocalBounds;
        final double h = b == null ? 0 : (b.max.y - b.min.y);
        ms = h > 0.01 ? 1.75 / h : 1;
      }
      // Transformasi di node pembungkus, bukan akar model (akar glTF bisa membawa
      // konversi sumbu sendiri). glTF menghadap kamera setelah diimpor → putar
      // agar membelakangi kamera. "model_turn": false = tanpa putar.
      final fs.Node hold = fs.Node(name: 'model');
      hold.scale = vm.Vector3(ms, ms, ms);
      if (data['model_turn'] != false) hold.rotation = Arcade3D.rotY(math.pi);
      hold.add(model);
      player.add(hold);
      holder = hold;
      final Map<String, String> names = <String, String>{};
      final dynamic custom = data['anim'];
      for (final MapEntry<String, List<String>> e in clipNames.entries) {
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
        rg.loop(rg.has('idle') ? 'idle' : (rg.has('run') ? 'run' : rg.clips.keys.first));
      }
    }
    // bayangan kontak lembut di bawah kaki (menempel di tanah tanpa berkedip)
    final fs.PhysicallyBasedMaterial blobM = Arcade3D.mat(const Color(0xFF000000), rough: 1)..baseColorFactor = vm.Vector4(0, 0, 0, 0.24);
    blobM.alphaMode = fs.AlphaMode.blend;
    blobM.depthLayer = 1;
    final fs.Node blob = Arcade3D.mesh(fs.DiscGeometry(radius: 0.4), blobM);
    blob.position = vm.Vector3(0, 0.012, 0);
    player.add(blob);
    scene.add(player);
  }

  // ------------------------------------------------------------------ gerbang kayu (3, dipakai ulang)
  void _gates() {
    final fs.Geometry postG = fs.CylinderGeometry(bottomRadius: 0.1, topRadius: 0.09, height: 3.0, radialSegments: 10);
    final fs.Geometry beamG = fs.CuboidGeometry(vm.Vector3(1.8, 0.16, 0.18));
    final fs.Geometry ropeG = fs.CylinderGeometry(bottomRadius: 0.018, topRadius: 0.018, height: 0.26, radialSegments: 5);
    final fs.Geometry boardG = fs.CuboidGeometry(vm.Vector3(1.42, 0.76, 0.08));
    final fs.Geometry frameG = fs.CuboidGeometry(vm.Vector3(1.5, 0.84, 0.06));
    final fs.Geometry faceG = fs.PlaneGeometry(width: 1.34, depth: 0.70);
    final fs.PhysicallyBasedMaterial woodM = Arcade3D.mat(const Color(0xFF7E5A3C), rough: 0.8);
    final fs.PhysicallyBasedMaterial ropeM = Arcade3D.mat(const Color(0xFFD8C7A6), rough: 0.9);
    for (int i = 0; i < 3; i++) {
      final fs.Node root = fs.Node(name: 'gate$i');
      for (final double dx in const [-0.78, 0.78]) {
        final fs.Node post = Arcade3D.mesh(postG, woodM);
        post.position = vm.Vector3(dx, 1.5, 0);
        root.add(post);
      }
      final fs.Node beam = Arcade3D.mesh(beamG, woodM);
      beam.position = vm.Vector3(0, 2.98, 0);
      root.add(beam);
      for (final double dx in const [-0.5, 0.5]) {
        final fs.Node rope = Arcade3D.mesh(ropeG, ropeM);
        rope.position = vm.Vector3(dx, 2.8, 0);
        root.add(rope);
      }
      final fs.Node frame = Arcade3D.mesh(frameG, woodM);
      frame.position = vm.Vector3(0, boardY, 0.03);
      root.add(frame);
      final fs.PhysicallyBasedMaterial bm = Arcade3D.mat(boardColors[i], rough: 0.7);
      final fs.Node board = Arcade3D.mesh(boardG, bm);
      board.position = vm.Vector3(0, boardY, 0);
      root.add(board);
      // muka papan menghadap kamera (−Z): bidang +Y diputar −90° pada sumbu X
      final fs.PhysicallyBasedMaterial fm = Arcade3D.mat(Colors.white, rough: 0.85, glow: 0.12);
      final fs.Node face = Arcade3D.mesh(faceG, fm);
      face
        ..position = vm.Vector3(0, boardY, -0.05)
        ..rotation = Arcade3D.rotX(-math.pi / 2)
        ..visible = false;
      root.add(face);
      root.visible = false;
      scene.add(root);
      gates.add(_Gate3D(root, board, bm, face, fm));
    }
    goodMat = Arcade3D.mat(const Color(0xFFBDEFD6), rough: 0.6, glow: 0.35);
    badMat = Arcade3D.mat(const Color(0xFFFFC9D2), rough: 0.6, glow: 0.2);
  }

  // ------------------------------------------------------------------ kristal & rintangan
  void _pickups() {
    final fs.Geometry gemG = fs.IcosphereGeometry(radius: 0.2, subdivisions: 0);
    final fs.PhysicallyBasedMaterial gemM = Arcade3D.mat(const Color(0xFFF4A6C8), rough: 0.22, glow: 0.55);
    for (int i = 0; i < 16; i++) {
      final fs.Node n = Arcade3D.mesh(gemG, gemM);
      n.visible = false;
      scene.add(n);
      gems.add(_Thing3D(n));
    }
    final fs.PhysicallyBasedMaterial woodM = Arcade3D.mat(const Color(0xFFA9773F), rough: 0.75);
    final fs.PhysicallyBasedMaterial darkWoodM = Arcade3D.mat(const Color(0xFF7D5631), rough: 0.8);
    final fs.PhysicallyBasedMaterial hoopM = Arcade3D.mat(const Color(0xFF6B6863), rough: 0.45, metal: 0.6);
    final fs.PhysicallyBasedMaterial stoneM = Arcade3D.mat(const Color(0xFF9D978C), rough: 0.9);
    final fs.PhysicallyBasedMaterial spikeM = Arcade3D.mat(const Color(0xFFCBC5B8), rough: 0.7);
    for (int i = 0; i < 6; i++) {
      final fs.Node n = fs.Node(name: 'block$i');
      double h = 0.8;
      switch (i % 3) {
        case 0: // tong rebah
          {
          final vm.Quaternion side = Arcade3D.rotZ(math.pi / 2);
          final fs.Node b = Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 0.38, topRadius: 0.38, height: 1.0, radialSegments: 16), woodM);
          b
            ..position = vm.Vector3(0, 0.38, 0)
            ..rotation = side;
          n.add(b);
          for (final double dx in const [-0.32, 0.32]) {
            final fs.Node hp = Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 0.395, topRadius: 0.395, height: 0.06, radialSegments: 16), hoopM);
            hp
              ..position = vm.Vector3(dx, 0.38, 0)
              ..rotation = side;
            n.add(hp);
          }
          h = 0.76;
          }
        case 1: // peti kayu
          {
          final fs.Node b = Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(0.9, 0.74, 0.74)), woodM);
          b.position = vm.Vector3(0, 0.37, 0);
          n.add(b);
          for (final double y in const [0.06, 0.68]) {
            final fs.Node st = Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(0.93, 0.08, 0.77)), darkWoodM);
            st.position = vm.Vector3(0, y, 0);
            n.add(st);
          }
          h = 0.74;
          }
        default: // pagar batu berduri
          {
          final fs.Node b = Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(1.3, 0.34, 0.5)), stoneM);
          b.position = vm.Vector3(0, 0.17, 0);
          n.add(b);
          for (final double dx in const [-0.42, 0.0, 0.42]) {
            final fs.Node sp = Arcade3D.mesh(fs.CylinderGeometry(bottomRadius: 0.14, topRadius: 0, height: 0.48, radialSegments: 6), spikeM);
            sp.position = vm.Vector3(dx, 0.58, 0);
            n.add(sp);
          }
          h = 0.82;
          }
      }
      n.visible = false;
      scene.add(n);
      blocks.add(_Thing3D(n, height: h));
    }
  }

  @override
  void onRemove() {
    _disposed = true;
    _signCache.clear();
    super.onRemove();
  }

  // ================================================================== SIKLUS
  @override
  void reset() {
    lane = 1;
    _pace = 0.85;
    _slow = 1;
    _camFastT = 1.1;
    _laneFromX = 0;
    _laneT = 1;
    _jumpBuf = 0;
    px = 0;
    py = 0;
    vy = 0;
    jumping = false;
    dist = 0;
    rowActive = false;
    rowResolved = false;
    shakeT = 0;
    hurtT = 0;
    chosen = null;
    for (final _Thing3D c in [...gems, ...blocks]) {
      c.active = false;
    }
  }

  @override
  void startRound(ArcadeRound r) {
    // gerbang selalu muncul ±_lead detik sebelum tiba, berapa pun kecepatannya
    _slow = 1;
    _spawnNow = (_base * _pace * _lead).clamp(44.0, 74.0);
    final double introExtra = roundIx == 0 ? (_base * _pace * 0.75) : 0;
    rowZ = _spawnNow + introExtra;
    _roundStartZ = rowZ;
    rowActive = true;
    rowResolved = false;
    chosen = null;
    state.clock.value = 1;
    final List<ArcadeOption> opts = r.options.take(3).toList();
    final List<int> lanes = opts.length == 3 ? const [0, 1, 2] : (opts.length == 2 ? const [0, 2] : const [1]);
    for (int i = 0; i < gates.length; i++) {
      final _Gate3D g = gates[i];
      g.used = i < opts.length;
      g.option = g.used ? opts[i] : null;
      g.lane = g.used ? lanes[i] : 1;
      g.board.mesh?.primitives.first.material = g.boardMat;
      g.faceMat.baseColorFactor = Arcade3D.lin(Colors.white);
      g.face.visible = false;
    }
    // pilihan jawaban tampil di kartu soal sesuai urutan jalur (kiri · tengah · kanan)
    const List<String> arrows = ['◀', '▲', '▶'];
    final List<(int, String)> byLane = [for (int i = 0; i < opts.length; i++) (lanes[i], _labelOf(opts[i]))]..sort((a, b) => a.$1.compareTo(b.$1));
    state.legend.value = [for (final (int, String) x in byLane) '${arrows[x.$1]}  ${x.$2}'];
    final int token = ++_signToken;
    unawaited(_prepareSigns(token));
    // kristal berderet di satu jalur, rintangan sesuai tingkat kesulitan
    final int gemLane = rnd.nextInt(3);
    int ci = 0;
    for (final _Thing3D c in gems) {
      c.active = false;
    }
    for (double z = 18 + introExtra; z < rowZ - 9 && ci < gems.length; z += 2.0) {
      final _Thing3D c = gems[ci++];
      c
        ..active = true
        ..lane = gemLane
        ..z = z;
    }
    final int nBlocks = (rules.difficulty * 2.5 + roundIx * 0.15).round().clamp(0, 4);
    final List<_Thing3D> pool = List<_Thing3D>.from(blocks)..shuffle(rnd);
    for (final _Thing3D b in blocks) {
      b.active = false;
    }
    for (int i = 0; i < nBlocks; i++) {
      final _Thing3D b = pool[i];
      b.lane = rnd.nextInt(3);
      b.z = 22 + introExtra + i * 7.5 + rnd.nextDouble() * 3;
      b.active = b.z <= rowZ - 10;
      // jangan menutup seluruh deret kristal
      if (b.lane == gemLane) b.lane = (gemLane + 1 + rnd.nextInt(2)) % 3;
    }
  }

  @override
  void tick(double dt) {
    // melambat halus ±1 detik sebelum gerbang (lebih banyak waktu memilih)
    final bool slowGate = data['slow_gate'] != false;
    final double tGate = rowActive && !rowResolved ? rowZ / math.max(0.1, _base * _pace) : 99;
    final double wantSlow = slowGate && tGate < 1.1 ? 0.78 : 1.0;
    _slow += (wantSlow - _slow) * math.min(1, dt * 6);
    final double v = speed;
    dist += v * dt;
    if (dist - state.meter.value >= 1) state.meter.value = dist.floorToDouble();
    if (_jumpBuf > 0) _jumpBuf -= dt;
    if (jumping) {
      vy -= 24 * dt;
      py += vy * dt;
      if (py <= 0) {
        py = 0;
        vy = 0;
        jumping = false;
        AddonSfx.instance.play('land', gain: 0.7);
        if (_jumpBuf > 0) {
          _jumpBuf = 0;
          _jump(); // lompat yang ditekan sesaat sebelum mendarat tidak hilang
        }
      }
    } else {
      // langkah kaki mengikuti jarak tempuh
      final double prev = _stepPh;
      _stepPh += v * dt / 1.35;
      if (_stepPh.floor() != prev.floor()) AddonSfx.instance.play('step', gain: 0.55, minGapMs: 120);
    }
    if (shakeT > 0) shakeT -= dt;
    if (hurtT > 0) hurtT -= dt;
    if (rowActive) {
      rowZ -= v * dt;
      if (!rowResolved) {
        final double next = ((rowZ - 0.2) / math.max(0.1, _roundStartZ - 0.2)).clamp(0.0, 1.0);
        if ((next - state.clock.value).abs() >= 0.012 || next <= 0 || next >= 1) {
          state.clock.value = next;
        }
      }
      if (!rowResolved && rowZ <= 0.2) _resolve();
      if (rowResolved) {
        resolveT -= dt;
        if (resolveT <= 0) {
          rowActive = false;
          nextRound();
          return;
        }
      }
    }
    for (final _Thing3D c in gems) {
      if (!c.active) continue;
      c.z -= v * dt;
      if (c.z.abs() < 0.55 && c.lane == lane && py < 1.3) {
        c.active = false;
        state.coins.value++;
        AddonSfx.instance.play('coin', gain: 0.8);
      } else if (c.z < -4) {
        c.active = false;
      }
    }
    for (final _Thing3D b in blocks) {
      if (!b.active) continue;
      b.z -= v * dt;
      if (b.z.abs() < 0.45 && b.lane == lane && py < b.height) {
        b.active = false;
        AddonSfx.instance.play('hit');
        _hurt();
        miss();
        state.pulse.value = ArcadePulse(false, 'aduh, tertabrak');
        if (!running) return;
      } else if (b.z < -4) {
        b.active = false;
      }
    }
  }

  static String _labelOf(ArcadeOption? o) {
    if (o == null) return '';
    if (o.label.isNotEmpty) return o.label;
    if (o.emoji.isNotEmpty) return o.emoji;
    return 'gambar';
  }

  void _resolve() {
    rowResolved = true;
    resolveT = 1.0;
    state.clock.value = 0;
    countAttempt();
    _Gate3D? picked;
    for (final _Gate3D g in gates) {
      if (g.used && g.lane == lane) picked = g;
    }
    chosen = picked == null ? null : gates.indexOf(picked);
    ArcadeOption? right;
    for (final _Gate3D g in gates) {
      if (!g.used) continue;
      if (g.option!.correct) {
        right ??= g.option;
        g.board.mesh?.primitives.first.material = goodMat;
        g.faceMat.baseColorFactor = Arcade3D.lin(const Color(0xFFBDEFD6));
      } else if (identical(g, picked)) {
        g.board.mesh?.primitives.first.material = badMat;
        g.faceMat.baseColorFactor = Arcade3D.lin(const Color(0xFFFFC9D2));
      }
    }
    final bool ok = picked != null && picked.option!.correct;
    final ArcadeRound? r = round;
    if (r != null) state.answers.add(ArcadeAnswer(r.prompt, _labelOf(picked?.option), _labelOf(right), ok));
    if (ok) {
      if (roundIx >= 2) _pace = math.min(1.25, _pace + 0.05);
      hit();
      burst.fire(vm.Vector3(laneX[picked!.lane], 2.2, 1.5));
      final int c = state.combo.value;
      state.pulse.value = ArcadePulse(true, c >= 2 ? 'benar · combo x$c' : 'benar');
    } else {
      _pace = math.max(0.72, _pace - 0.1);
      shakeT = 0.3;
      _hurt();
      miss();
      state.pulse.value = ArcadePulse(false, right == null ? 'belum tepat' : 'jawabannya ${_labelOf(right)}');
    }
  }

  void _hurt() {
    shakeT = 0.35;
    hurtT = 0.4;
    final AnimRig? rg = rig;
    if (rg != null && rg.has('hit') && !jumping) rg.once('hit', speed: 2.2, then: 'run', hold: 0.4);
  }

  // ------------------------------------------------------------------ input
  void _move(int d) {
    final int to = (lane + d).clamp(0, 2);
    if (to == lane) return;
    _laneFromX = px;
    _laneT = 0;
    lane = to;
    AddonSfx.instance.play('swish', gain: 0.7);
  }

  void _jump() {
    if (jumping) {
      _jumpBuf = 0.22; // ditekan saat di udara → lompat lagi begitu mendarat
      return;
    }
    jumping = true;
    AddonSfx.instance.play('jump', gain: 0.8);
    vy = 8.6;
    final AnimRig? rg = rig;
    if (rg != null && rg.has('jump')) {
      const double air = 2 * 8.6 / 24; // lama di udara (detik)
      rg.once('jump', speed: (rg.lengthOf('jump') / air).clamp(0.4, 2.5), then: 'run', hold: air * 0.95);
    }
  }

  @override
  void onSwipe(AxisDirection d) {
    switch (d) {
      case AxisDirection.left:
        _move(-1);
      case AxisDirection.right:
        _move(1);
      case AxisDirection.up:
        _jump();
      case AxisDirection.down:
        break;
    }
  }

  @override
  void onTapAt(Offset p) {
    if (p.dx < gw * 0.33) {
      _move(-1);
    } else if (p.dx > gw * 0.67) {
      _move(1);
    } else {
      _jump();
    }
  }

  // ================================================================== VISUAL 60 FPS
  double _vis(double z) => z - (running ? speed * lerpT * ArcadeGame.step : 0);

  /// Pergantian status → animasi karakter yang sesuai.
  void _onStatusChange(ArcadeStatus s) {
    final AnimRig? rg = rig;
    if (rg == null) return;
    rg.freeze(s == ArcadeStatus.paused);
    switch (s) {
      case ArcadeStatus.ready:
        rg.has('wave') ? rg.once('wave', then: 'idle') : rg.loop('idle');
      case ArcadeStatus.playing:
        // lanjut dari jeda: klip yang sedang diputar (mis. lompat) dibiarkan
        if (rg.current != 'jump' && rg.current != 'hit') rg.loop('run', speed: (_runRate * 1.05).clamp(0.7, 1.6));
      case ArcadeStatus.paused:
        break;
      case ArcadeStatus.over:
        final bool good = state.score.value * 2 >= math.max(1, state.total.value);
        if (good && rg.has('win')) {
          rg.loop('win');
        } else {
          rg.loop('idle');
        }
    }
  }

  @override
  void sync3D(double dt) {
    final ArcadeStatus st = state.status.value;
    if (st != _seen) {
      _seen = st;
      _onStatusChange(st);
    }
    final bool showcase = st == ArcadeStatus.ready || st == ArcadeStatus.over;
    final double ahead = running ? speed * lerpT * ArcadeGame.step : 0;
    final double d = dist + ahead;

    // ---- pemain
    // pindah jalur: meluncur 0,22 dtk dengan percepatan lembut (smootherstep)
    if (_laneT < 1) _laneT = math.min(1, _laneT + dt / 0.22);
    final double e = _laneT * _laneT * _laneT * (_laneT * (_laneT * 6 - 15) + 10);
    final double nx = _laneFromX + (laneX[lane] - _laneFromX) * e;
    final double vx = dt > 0 ? (nx - px) / dt : 0;
    px = nx;
    // badan condong ke arah gerak, kembali tegak saat lurus
    _lean += ((vx * 0.045).clamp(-0.32, 0.32) - _lean) * (1 - math.exp(-dt * 12));
    // tinggi lompatan dihaluskan di antara langkah logika (30 Hz → 60 fps)
    final double vpy = jumping && running ? math.max(0.0, py + vy * lerpT * ArcadeGame.step - 12 * math.pow(lerpT * ArcadeGame.step, 2)) : py;
    player.position = vm.Vector3(px, vpy, 0);
    player.rotation = Arcade3D.rotY(showcase ? 0 : _lean * 0.7) * Arcade3D.rotZ(-_lean * 0.5);
    final AnimRig? rg = rig;
    if (rg != null) {
      if (st != ArcadeStatus.paused) {
        if (st == ArcadeStatus.playing && rg.current == 'run') rg.clips['run']?.playbackTimeScale = (_runRate * 1.05).clamp(0.7, 1.6);
        rg.update(dt);
      }
      // melambai lagi sesekali saat menunggu
      if (st == ArcadeStatus.ready) {
        _waveT += dt;
        if (_waveT > 6 && rg.has('wave')) {
          _waveT = 0;
          rg.once('wave', then: 'idle');
        }
      }
    } else if (holder == null) {
      _poseBody(st, d);
    } else {
      // model tanpa klip: ayun & condong sederhana
      final double ph = d * 2.2;
      holder!.position = vm.Vector3(0, running && !jumping ? math.sin(ph * 2).abs() * 0.06 : 0, 0);
    }

    // ---- potongan jalan bergulir
    final double loop = nChunks * chunkLen;
    for (int i = 0; i < chunks.length; i++) {
      double z = (i * chunkLen - d) % loop;
      if (z < 0) z += loop;
      chunks[i].position = vm.Vector3(0, 0, z - chunkLen * 1.5);
    }

    // ---- gerbang
    final double gz = _vis(rowZ);
    final bool live = st == ArcadeStatus.playing || st == ArcadeStatus.paused;
    for (final _Gate3D g in gates) {
      g.root.visible = live && rowActive && g.used;
      if (g.root.visible) g.root.position = vm.Vector3(laneX[g.lane], 0, gz);
    }

    // ---- kristal berputar & rintangan
    final double spin = elapsed * 2.6;
    for (final _Thing3D c in gems) {
      c.node.visible = live && c.active;
      if (!c.node.visible) continue;
      c.node.position = vm.Vector3(laneX[c.lane], 0.85 + math.sin(elapsed * 4 + c.z) * 0.08, _vis(c.z));
      c.node.rotation = Arcade3D.rotY(spin);
      c.node.scale = vm.Vector3(1, 1.5, 1);
    }
    for (final _Thing3D b in blocks) {
      b.node.visible = live && b.active;
      if (b.node.visible) b.node.position = vm.Vector3(laneX[b.lane], 0, _vis(b.z));
    }
    burst.update(dt, scroll: running ? speed * dt : 0);

    // ---- kamera: depan (menunggu / hasil) ↔ belakang (bermain)
    final bool portrait = hasLayout && gh > gw;
    final vm.Vector3 wantPos, wantTgt;
    if (showcase) {
      wantPos = vm.Vector3(px + 1.1, portrait ? 1.9 : 1.7, portrait ? 5.4 : 4.6);
      wantTgt = vm.Vector3(px, portrait ? 0.75 : 1.0, 0);
    } else if (portrait) {
      wantPos = vm.Vector3(px * 0.45, 3.5 + py * 0.3, -6.6);
      wantTgt = vm.Vector3(px * 0.25, 0.95 + py * 0.15, 6.5);
    } else {
      wantPos = vm.Vector3(px * 0.55, 3.0 + py * 0.3, -6.2);
      wantTgt = vm.Vector3(px * 0.3, 1.2 + py * 0.15, 6.0);
    }
    if (!showcase && _camFastT > 0) _camFastT = math.max(0, _camFastT - dt);
    final double camRate = showcase ? 2.2 : (_camFastT > 0 ? 6.2 : 3.2);
    final double k = 1 - math.exp(-dt * camRate);
    _camPos.setFrom(_camPos + (wantPos - _camPos) * k);
    _camTgt.setFrom(_camTgt + (wantTgt - _camTgt) * k);
    final double sk = shakeT > 0 ? shakeT * 0.6 : 0;
    final double jx = sk > 0 ? math.sin(elapsed * 90) * sk * 0.3 : 0;
    final double jy = sk > 0 ? math.cos(elapsed * 77) * sk * 0.2 : 0;
    camera.position = _camPos + vm.Vector3(jx, jy, 0);
    camera.target = _camTgt.clone();
    final double baseFov = (portrait ? 64 : 55) * math.pi / 180;
    final double boost = running ? ((_runRate - 1) * 0.12).clamp(0.0, 0.1) : 0;
    camera.fovRadiansY += (baseFov + boost - camera.fovRadiansY) * k;
  }

  /// Karakter bentuk dasar: siklus lari dengan lutut & siku menekuk.
  void _poseBody(ArcadeStatus st, double d) {
    if (st == ArcadeStatus.paused) return;
    final double t = elapsed;
    if (st == ArcadeStatus.playing && !jumping) {
      final double ph = d * 1.55;
      final double s = math.sin(ph);
      body.position = vm.Vector3(0, math.sin(ph * 2).abs() * 0.07, 0);
      torso.rotation = Arcade3D.rotX(0.16 + (hurtT > 0 ? -0.25 : 0));
      legL.rotation = Arcade3D.rotX(-s * 0.85);
      legR.rotation = Arcade3D.rotX(s * 0.85);
      shinL.rotation = Arcade3D.rotX(math.max(0.0, math.cos(ph)) * 1.25 + 0.1);
      shinR.rotation = Arcade3D.rotX(math.max(0.0, -math.cos(ph)) * 1.25 + 0.1);
      armL.rotation = Arcade3D.rotX(s * 0.9);
      armR.rotation = Arcade3D.rotX(-s * 0.9);
      foreL.rotation = Arcade3D.rotX(-1.2);
      foreR.rotation = Arcade3D.rotX(-1.2);
      head.rotation = Arcade3D.rotX(-0.1);
    } else if (st == ArcadeStatus.playing) {
      // pose lompat: lutut ditekuk, lengan terangkat
      body.position = vm.Vector3.zero();
      torso.rotation = Arcade3D.rotX(0.08);
      legL.rotation = Arcade3D.rotX(-0.75);
      legR.rotation = Arcade3D.rotX(-0.2);
      shinL.rotation = Arcade3D.rotX(1.3);
      shinR.rotation = Arcade3D.rotX(0.6);
      armL.rotation = Arcade3D.rotX(-2.3) * Arcade3D.rotZ(-0.3);
      armR.rotation = Arcade3D.rotX(-2.3) * Arcade3D.rotZ(0.3);
      foreL.rotation = Arcade3D.rotX(-0.3);
      foreR.rotation = Arcade3D.rotX(-0.3);
    } else if (st == ArcadeStatus.over) {
      // gembira: melompat kecil, kedua tangan ke atas
      final double b = math.sin(t * 7).abs();
      body.position = vm.Vector3(0, b * 0.18, 0);
      torso.rotation = Arcade3D.rotX(0);
      legL.rotation = Arcade3D.rotX(-b * 0.3);
      legR.rotation = Arcade3D.rotX(-b * 0.3);
      shinL.rotation = Arcade3D.rotX(b * 0.6);
      shinR.rotation = Arcade3D.rotX(b * 0.6);
      armL.rotation = Arcade3D.rotZ(-2.6 + math.sin(t * 7) * 0.2);
      armR.rotation = Arcade3D.rotZ(2.6 - math.sin(t * 7) * 0.2);
      foreL.rotation = Arcade3D.rotX(0);
      foreR.rotation = Arcade3D.rotX(0);
    } else {
      // menunggu: bernapas & melambai
      final double br = math.sin(t * 2) * 0.02;
      body.position = vm.Vector3(0, br, 0);
      torso.rotation = Arcade3D.rotX(0);
      legL.rotation = Arcade3D.rotX(0);
      legR.rotation = Arcade3D.rotX(0);
      shinL.rotation = Arcade3D.rotX(0.05);
      shinR.rotation = Arcade3D.rotX(0.05);
      armL.rotation = Arcade3D.rotZ(-0.12);
      foreL.rotation = Arcade3D.rotX(-0.2);
      armR.rotation = Arcade3D.rotZ(2.5);
      foreR.rotation = Arcade3D.rotZ(math.sin(t * 6) * 0.45);
      head.rotation = Arcade3D.rotY(math.sin(t * 0.8) * 0.15);
    }
  }

  // ------------------------------------------------------------------ label tajam di atas gerbang
  // Teks digambar Flutter (bukan tekstur 3D) di posisi proyeksi gerbang:
  // selalu tajam & cukup besar walau gerbang masih jauh. Memudar saat gerbang
  // sudah dekat (tulisan di papan kayu sendiri sudah terbaca).
  late final Widget _labels = RepaintBoundary(child: CustomPaint(painter: _GateLabelPainter(this), size: Size.infinite));

  @override
  bool get shouldRepaintOverlay => rowActive && state.status.value == ArcadeStatus.playing;

  @override
  Widget? overlay() => _labels;

  /// Data label per frame: (titik layar, ukuran huruf, teks, 0 biasa / 1 benar / 2 salah, keburaman).
  List<(Offset, double, String, int, double)> gateLabels() {
    final List<(Offset, double, String, int, double)> out = [];
    if (!rowActive || state.status.value == ArcadeStatus.ready || state.status.value == ArcadeStatus.over) return out;
    final double gz = _vis(rowZ);
    final double fadeIn = ((_roundStartZ - gz + 0.5) / 2.0).clamp(0.0, 1.0);
    final double fadeOut = rowResolved ? 0 : ((gz - 3.5) / 5).clamp(0.0, 1.0);
    final double a = fadeIn * fadeOut;
    if (a <= 0.01) return out;
    for (final _Gate3D g in gates) {
      if (!g.used) continue;
      final double x = laneX[g.lane];
      final Offset? p0 = project(vm.Vector3(x, boardY + 0.95, gz));
      final Offset? p1 = project(vm.Vector3(x + 0.8, boardY + 0.95, gz));
      if (p0 == null || p1 == null) continue;
      final double half = (p1 - p0).distance;
      out.add((p0, (half * 0.42).clamp(13.0, 22.0), _labelOf(g.option), 0, a));
    }
    return out;
  }

  // ------------------------------------------------------------------ tulisan papan (tekstur)
  // Teks/gambar jawaban dicetak ke tekstur lalu dipasang di muka papan 3D,
  // sehingga mengecil wajar bersama papan (tidak terpencar dari jauh).
  int _signToken = 0;
  final Map<String, fs.Texture2D> _signCache = <String, fs.Texture2D>{};

  Future<void> _prepareSigns(int token) async {
    if (_signCache.length > 40) _signCache.clear();
    for (int i = 0; i < gates.length; i++) {
      final _Gate3D g = gates[i];
      final ArcadeOption? o = g.option;
      if (!g.used || o == null) continue;
      final String key = '${o.label}|${o.emoji}|${o.image ?? ''}|$i';
      fs.Texture2D? tex = _signCache[key];
      if (tex == null) {
        tex = await _signTexture(o, boardColors[i]);
        if (_disposed || token != _signToken) return; // ronde sudah berganti
        if (tex != null) _signCache[key] = tex;
        await Future<void>.delayed(Duration.zero);
        if (_disposed || token != _signToken) return;
      }
      if (tex != null) {
        g.faceMat.baseColorTexture = tex;
        g.face.visible = true;
      }
    }
  }

  Future<fs.Texture2D?> _signTexture(ArcadeOption o, Color bg) async {
    try {
      const int w = 512, h = 268, outW = 256, outH = 134;
      final ui.PictureRecorder rec = ui.PictureRecorder();
      final Canvas c = Canvas(rec);
      // bidang papan: v bertambah ke ATAS, jadi gambar dibalik vertikal (skala 0.5×)
      c.translate(0, outH.toDouble());
      c.scale(0.5, -0.5);
      const Rect all = Rect.fromLTWH(0, 0, w + 0.0, h + 0.0);
      c.drawRect(all, Paint()..color = const Color(0xFF8A6442));
      final RRect panel = RRect.fromRectAndRadius(all.deflate(12), const Radius.circular(34));
      c.drawRRect(panel, Paint()..shader = ui.Gradient.linear(const Offset(0, 0), const Offset(0, h + 0.0), [Color.lerp(bg, Colors.white, 0.55)!, bg]));
      // kilap lembut di bagian atas papan
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(30, 22, w - 60.0, 10), const Radius.circular(5)), Paint()..color = const Color(0x59FFFFFF));
      final Rect content = Rect.fromLTWH(40, 34, w - 80.0, h - 68.0);
      if (o.hasPicture) {
        paintOption(c, o, content);
      } else {
        _fitText(c, o.label, content);
      }
      final ui.Picture pic = rec.endRecording();
      final ui.Image img = await pic.toImage(outW, outH);
      pic.dispose();
      final fs.Texture2D tex = await fs.Texture2D.fromImage(img);
      img.dispose();
      return tex;
    } catch (e) {
      debugPrint('[Runner3D] tulisan papan gagal dibuat: $e');
      return null;
    }
  }

  /// Teks sebesar mungkin: satu baris, atau dua baris yang hanya dipecah di
  /// spasi (kata tidak pernah dipotong di tengah).
  static void _fitText(Canvas c, String s, Rect r) {
    final List<String> words = s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    TextPainter? trySize(double size) {
      final TextStyle st = TextStyle(fontSize: size, color: const Color(0xFF2B3150), fontWeight: FontWeight.w500, height: 1.08);
      for (final String w in words) {
        final TextPainter m = TextPainter(text: TextSpan(text: w, style: st), textDirection: TextDirection.ltr)..layout();
        final bool ok = m.width <= r.width;
        m.dispose();
        if (!ok) return null;
      }
      final TextPainter t = TextPainter(text: TextSpan(text: s, style: st), textAlign: TextAlign.center, textDirection: TextDirection.ltr, maxLines: 2)..layout(maxWidth: r.width);
      if (!t.didExceedMaxLines && t.height <= r.height) return t;
      t.dispose();
      return null;
    }

    TextPainter? tp = trySize(96);
    if (tp == null) {
      int lo = 5, hi = 15; // 30..90 kelipatan 6
      while (lo <= hi) {
        final int mid = (lo + hi) >> 1;
        final TextPainter? hit = trySize(mid * 6.0);
        if (hit != null) {
          tp?.dispose();
          tp = hit;
          lo = mid + 1;
        } else {
          hi = mid - 1;
        }
      }
    }
    tp ??= TextPainter(
      text: TextSpan(text: s, style: const TextStyle(fontSize: 30, color: Color(0xFF2B3150), fontWeight: FontWeight.w500, height: 1.08)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: r.width);
    tp.paint(c, Offset(r.center.dx - tp.width / 2, r.center.dy - tp.height / 2));
    tp.dispose();
  }
}


/// Pelukis label gerbang (pil lembut, tidak saling tumpuk, tetap di dalam layar).
class _GateLabelPainter extends CustomPainter {
  _GateLabelPainter(this.game) : super(repaint: game.frame);
  final Runner3DGame game;

  static const List<Color> _tints = [Color(0xFFEEF1FF), Color(0xFFFFEEF2), Color(0xFFE9F7EF)];

  @override
  void paint(Canvas c, Size size) {
    final List<(Offset, double, String, int, double)> ls = game.gateLabels();
    if (ls.isEmpty) return;
    final double maxW = math.min(220, size.width * 0.3);
    final List<(Rect, String, double, double, int)> boxes = [];
    for (int i = 0; i < ls.length; i++) {
      final (Offset p, double sz, String text, int _, double a) = ls[i];
      final double qsz = sz.round().clamp(13, 22).toDouble();
      final double aa = (a * 20).round().clamp(1, 20) / 20.0;
      final TextPainter tp = game.text.get(text, maxW, qsz, Color.fromRGBO(43, 49, 80, aa), weight: FontWeight.w600, maxLines: 2);
      final double w = tp.width + qsz * 1.3, h = tp.height + qsz * 0.75;
      boxes.add((Rect.fromCenter(center: p.translate(0, -h / 2), width: w, height: h), text, qsz, aa, i));
    }
    // dorong ke samping bila bertumpuk (gerbang jauh berdekatan di layar)
    boxes.sort((x, y) => x.$1.center.dx.compareTo(y.$1.center.dx));
    for (int i = 1; i < boxes.length; i++) {
      final Rect prev = boxes[i - 1].$1, cur = boxes[i].$1;
      final double over = prev.right + 8 - cur.left;
      if (over > 0) {
        boxes[i - 1] = (prev.shift(Offset(-over / 2, 0)), boxes[i - 1].$2, boxes[i - 1].$3, boxes[i - 1].$4, boxes[i - 1].$5);
        boxes[i] = (cur.shift(Offset(over / 2, 0)), boxes[i].$2, boxes[i].$3, boxes[i].$4, boxes[i].$5);
      }
    }
    for (final (Rect r0, String text, double qsz, double a, int i) in boxes) {
      Rect r = r0;
      if (r.left < 8) r = r.shift(Offset(8 - r.left, 0));
      if (r.right > size.width - 8) r = r.shift(Offset(size.width - 8 - r.right, 0));
      final RRect rr = RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
      c.drawRRect(rr.shift(const Offset(0, 3)), Paint()..color = Color.fromRGBO(43, 49, 80, 0.12 * a));
      c.drawRRect(
        rr,
        Paint()
          ..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [Colors.white.withValues(alpha: a), _tints[i % 3].withValues(alpha: a)]),
      );
      // ekor kecil menunjuk ke gerbang
      final Path tail = Path()
        ..moveTo(r.center.dx - 6, r.bottom - 1)
        ..lineTo(r.center.dx, r.bottom + 6)
        ..lineTo(r.center.dx + 6, r.bottom - 1)
        ..close();
      c.drawPath(tail, Paint()..color = _tints[i % 3].withValues(alpha: a));
      final TextPainter tp = game.text.get(text, maxW, qsz, Color.fromRGBO(43, 49, 80, a), weight: FontWeight.w600, maxLines: 2);
      tp.paint(c, Offset(r.center.dx - tp.width / 2, r.center.dy - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_GateLabelPainter o) => false;
}
