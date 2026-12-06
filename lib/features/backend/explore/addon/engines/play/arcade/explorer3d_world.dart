// ============================================================================
// DUNIA JELAJAH 3D — tema (langit, tanah, jalan, hiasan) dan "kit" benda
// low-poly lembut yang dirakit dari bentuk dasar (tanpa file model).
//
// Benda dibuat sebagai daftar bagian (geometri, matriks lokal, warna, cahaya):
//   • ExKit.inst()  → masuk keranjang instans (satu draw call per geometri)
//   • ExKit.node()  → node sendiri (bisa disembunyikan bila menghalangi kamera)
// ============================================================================

import 'dart:math' as math;

import 'package:flutter_scene/scene.dart' as fs;
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'arcade3d.dart';

typedef ExPart = (fs.Geometry, vm.Matrix4, Color, double);

// ---------------------------------------------------------------------------
// Tema
// ---------------------------------------------------------------------------
class ExWorld {
  const ExWorld({
    required this.zenith,
    required this.horizon,
    required this.ground,
    required this.haze,
    required this.light,
    required this.lightDir,
    required this.intensity,
    required this.groundA,
    required this.groundB,
    required this.pathA,
    required this.pathB,
    required this.greens,
    required this.trees,
    required this.enemy,
    required this.pedestal,
    required this.floor,
    required this.pathKind,
    this.fx = '',
    this.fxColor = const Color(0xFF9CCB6E),
    this.butterflies = false,
    this.birds = true,
    this.birdColor = const Color(0xFF5A607E),
    this.snow = false,
    this.indoor = false,
  });
  final Color zenith, horizon, ground, haze, groundA, groundB, pathA, pathB, fxColor, birdColor;
  final vm.Vector3 light, lightDir;
  final double intensity;
  final List<Color> greens, trees;
  final String enemy, pedestal;

  /// grass | snow | sand | paving | field | tiles
  final String floor;

  /// dirt | ice | sand | road | concrete | brick | carpet
  final String pathKind;

  /// partikel: leaf | petal | snow | ''
  final String fx;
  final bool butterflies, birds, snow, indoor;

  /// Salinan dengan suasana dari kit dunia (partikel, kupu-kupu, burung, kabut).
  ExWorld copyWith({String? fx, Color? fxColor, bool? butterflies, bool? birds, Color? haze, String? enemy}) => ExWorld(
        zenith: zenith,
        horizon: horizon,
        ground: ground,
        haze: haze ?? this.haze,
        light: light,
        lightDir: lightDir,
        intensity: intensity,
        groundA: groundA,
        groundB: groundB,
        pathA: pathA,
        pathB: pathB,
        greens: greens,
        trees: trees,
        enemy: enemy ?? this.enemy,
        pedestal: pedestal,
        floor: floor,
        pathKind: pathKind,
        fx: fx ?? this.fx,
        fxColor: fxColor ?? this.fxColor,
        butterflies: butterflies ?? this.butterflies,
        birds: birds ?? this.birds,
        birdColor: birdColor,
        snow: snow,
        indoor: indoor,
      );

  static const List<String> keys = ['hutan', 'senja', 'salju', 'museum', 'kota', 'pantai', 'taman', 'sekolah'];

  static final Map<String, ExWorld> all = {
    'hutan': ExWorld(
      zenith: const Color(0xFF9CC3E6),
      horizon: const Color(0xFFEAF0DC),
      ground: const Color(0xFF6F8E57),
      haze: const Color(0xFFDDE7D3),
      light: vm.Vector3(1.0, 0.94, 0.84),
      lightDir: vm.Vector3(-0.45, -1.0, 0.35),
      intensity: 2.6,
      groundA: const Color(0xFF79AA54),
      groundB: const Color(0xFFA6CE78),
      pathA: const Color(0xFFC9A87C),
      pathB: const Color(0xFFE6CFA6),
      greens: const [Color(0xFF5E8F45), Color(0xFF79A957), Color(0xFF6B9C4C), Color(0xFF8DBA63)],
      trees: const [Color(0xFF3F6B47), Color(0xFF4C7A50), Color(0xFF56865A), Color(0xFF6A9B55)],
      enemy: 'jamur',
      pedestal: 'stump',
      floor: 'grass',
      pathKind: 'dirt',
      fx: 'leaf',
      fxColor: const Color(0xFF9CCB6E),
      butterflies: true,
    ),
    'senja': ExWorld(
      zenith: const Color(0xFF8F92D8),
      horizon: const Color(0xFFFFCBA6),
      ground: const Color(0xFF6E6A55),
      haze: const Color(0xFFF2D3C2),
      light: vm.Vector3(1.0, 0.76, 0.56),
      lightDir: vm.Vector3(-0.3, -0.6, 0.8),
      intensity: 2.4,
      groundA: const Color(0xFF8E9A4E),
      groundB: const Color(0xFFC2BF6E),
      pathA: const Color(0xFFC79A74),
      pathB: const Color(0xFFE8C29A),
      greens: const [Color(0xFF6F8F3F), Color(0xFF8AA650), Color(0xFFA2B460)],
      trees: const [Color(0xFF3F5E45), Color(0xFF4E6B4B), Color(0xFFB87A4E), Color(0xFFC9925A)],
      enemy: 'kumbang',
      pedestal: 'stone',
      floor: 'grass',
      pathKind: 'dirt',
      fx: 'leaf',
      fxColor: const Color(0xFFE5A060),
      butterflies: true,
    ),
    'salju': ExWorld(
      zenith: const Color(0xFFA6C6EC),
      horizon: const Color(0xFFEFF3FA),
      ground: const Color(0xFFDCE5EF),
      haze: const Color(0xFFE7EEF6),
      light: vm.Vector3(0.96, 0.97, 1.0),
      lightDir: vm.Vector3(-0.4, -1.0, 0.5),
      intensity: 2.2,
      groundA: const Color(0xFFE4ECF5),
      groundB: const Color(0xFFFFFFFF),
      pathA: const Color(0xFFC9D6E6),
      pathB: const Color(0xFFE4ECF6),
      greens: const [Color(0xFFE9EFF6), Color(0xFFDDE6F0)],
      trees: const [Color(0xFF3E5F55), Color(0xFF4A6B5E), Color(0xFF557566)],
      enemy: 'bola',
      pedestal: 'ice',
      floor: 'snow',
      pathKind: 'ice',
      fx: 'snow',
      fxColor: const Color(0xFFFFFFFF),
      birdColor: const Color(0xFF6E7898),
      snow: true,
    ),
    'museum': ExWorld(
      zenith: const Color(0xFFDCDFF6),
      horizon: const Color(0xFFF4F2FB),
      ground: const Color(0xFFE4E2F2),
      haze: const Color(0xFFEDEBF8),
      light: vm.Vector3(1.0, 0.98, 0.96),
      lightDir: vm.Vector3(-0.3, -1.0, 0.4),
      intensity: 2.3,
      groundA: const Color(0xFFE8E6F6),
      groundB: const Color(0xFFF7F6FD),
      pathA: const Color(0xFFCFC6F2),
      pathB: const Color(0xFFDDD6F8),
      greens: const [Color(0xFFCFD3F2), Color(0xFFDADDF6)],
      trees: const [Color(0xFFBFC4EC), Color(0xFFCDD1F1)],
      enemy: 'robot',
      pedestal: 'plinth',
      floor: 'tiles',
      pathKind: 'carpet',
      birds: false,
      indoor: true,
    ),
    'kota': ExWorld(
      zenith: const Color(0xFFA9C4EC),
      horizon: const Color(0xFFF3EEE6),
      ground: const Color(0xFFB9B4AC),
      haze: const Color(0xFFE9E6EE),
      light: vm.Vector3(1.0, 0.95, 0.88),
      lightDir: vm.Vector3(-0.5, -1.0, 0.3),
      intensity: 2.5,
      groundA: const Color(0xFFE3DDD2),
      groundB: const Color(0xFFF3EEE5),
      pathA: const Color(0xFFA9AFC2),
      pathB: const Color(0xFFBDC2D2),
      greens: const [Color(0xFF7FB069), Color(0xFF94C07A)],
      trees: const [Color(0xFF6E9F62), Color(0xFF7FB06C), Color(0xFF8CBF76)],
      enemy: 'robot',
      pedestal: 'kiosk',
      floor: 'paving',
      pathKind: 'road',
      birdColor: const Color(0xFF8C90A8),
    ),
    'pantai': ExWorld(
      zenith: const Color(0xFF8EC8EE),
      horizon: const Color(0xFFFFF1DC),
      ground: const Color(0xFFE8D2A8),
      haze: const Color(0xFFF4EEDF),
      light: vm.Vector3(1.0, 0.96, 0.86),
      lightDir: vm.Vector3(-0.3, -1.0, 0.45),
      intensity: 2.8,
      groundA: const Color(0xFFEBD3A4),
      groundB: const Color(0xFFF8E7C4),
      pathA: const Color(0xFFCFAE7C),
      pathB: const Color(0xFFDDBE8E),
      greens: const [Color(0xFF5FA463), Color(0xFF77B86C), Color(0xFF8CC57A)],
      trees: const [Color(0xFF5FA463), Color(0xFF77B86C)],
      enemy: 'kepiting',
      pedestal: 'crate',
      floor: 'sand',
      pathKind: 'sand',
      birdColor: const Color(0xFFF7F8FC),
    ),
    'taman': ExWorld(
      zenith: const Color(0xFF9EC9EC),
      horizon: const Color(0xFFF1F4E2),
      ground: const Color(0xFF7EA25F),
      haze: const Color(0xFFE2ECD8),
      light: vm.Vector3(1.0, 0.95, 0.86),
      lightDir: vm.Vector3(-0.45, -1.0, 0.4),
      intensity: 2.6,
      groundA: const Color(0xFF86BC5E),
      groundB: const Color(0xFFB1D982),
      pathA: const Color(0xFFE0A58C),
      pathB: const Color(0xFFF0C2A8),
      greens: const [Color(0xFF6FAE55), Color(0xFF86C068), Color(0xFF5E9C4A)],
      trees: const [Color(0xFF5E9E52), Color(0xFF76B460), Color(0xFF8CC46E)],
      enemy: 'kumbang',
      pedestal: 'stone',
      floor: 'grass',
      pathKind: 'brick',
      fx: 'petal',
      fxColor: const Color(0xFFF6B8CF),
      butterflies: true,
    ),
    'sekolah': ExWorld(
      zenith: const Color(0xFFA3C9F0),
      horizon: const Color(0xFFF3F1E6),
      ground: const Color(0xFF7E9F60),
      haze: const Color(0xFFE4ECDC),
      light: vm.Vector3(1.0, 0.96, 0.9),
      lightDir: vm.Vector3(-0.4, -1.0, 0.35),
      intensity: 2.6,
      groundA: const Color(0xFF7DB75A),
      groundB: const Color(0xFF95C970),
      pathA: const Color(0xFFD6D6D2),
      pathB: const Color(0xFFE8E7E2),
      greens: const [Color(0xFF6FAE55), Color(0xFF86C068)],
      trees: const [Color(0xFF5E9E52), Color(0xFF76B460), Color(0xFF8CC46E)],
      enemy: 'bola',
      pedestal: 'desk',
      floor: 'field',
      pathKind: 'concrete',
      fx: 'leaf',
      fxColor: const Color(0xFFB9D98A),
    ),
  };
}

// ---------------------------------------------------------------------------
// Kit benda low-poly
// ---------------------------------------------------------------------------
class ExKit {
  ExKit();

  // geometri satuan (diskalakan lewat matriks)
  final fs.Geometry cyl = fs.CylinderGeometry(radialSegments: 12);
  final fs.Geometry cone = fs.CylinderGeometry(topRadius: 0, radialSegments: 9);
  final fs.Geometry ball = fs.IcosphereGeometry(subdivisions: 2);
  final fs.Geometry rock = fs.IcosphereGeometry(subdivisions: 1);
  final fs.Geometry box = fs.CuboidGeometry(vm.Vector3.all(1));
  final fs.Geometry pyr = fs.CylinderGeometry(topRadius: 0, radialSegments: 4);
  final fs.Geometry hexa = fs.CylinderGeometry(radialSegments: 6);
  late final fs.PhysicallyBasedMaterial white = Arcade3D.mat(Colors.white, rough: 0.82);

  final Map<String, fs.PhysicallyBasedMaterial> _mats = <String, fs.PhysicallyBasedMaterial>{};
  fs.PhysicallyBasedMaterial mat(Color c, [double glow = 0]) => _mats.putIfAbsent('${c.toARGB32()}_$glow', () => Arcade3D.mat(c, rough: glow > 0 ? 0.4 : 0.78, glow: glow));

  final Map<fs.Geometry, List<(vm.Matrix4, Color?)>> _bk = <fs.Geometry, List<(vm.Matrix4, Color?)>>{};

  // ---- matriks
  static vm.Matrix4 m(double x, double y, double z, {double s = 1, double? sx, double? sy, double? sz, vm.Quaternion? r}) =>
      vm.Matrix4.compose(vm.Vector3(x, y, z), r ?? vm.Quaternion.identity(), vm.Vector3(sx ?? s, sy ?? s, sz ?? s));

  /// Putar dulu baru skala (untuk limas persegi).
  static vm.Matrix4 sr(double x, double y, double z, double sx, double sy, double sz, vm.Quaternion r) =>
      vm.Matrix4.compose(vm.Vector3(x, y, z), vm.Quaternion.identity(), vm.Vector3(sx, sy, sz)) * vm.Matrix4.compose(vm.Vector3.zero(), r, vm.Vector3.all(1));

  static vm.Matrix4 at(double x, double z, {double rotY = 0, double s = 1, double y = 0}) => vm.Matrix4.compose(vm.Vector3(x, y, z), Arcade3D.rotY(rotY), vm.Vector3.all(s));

  // ---- penempatan
  void inst(List<ExPart> parts, vm.Matrix4 where) {
    for (final ExPart p in parts) {
      (_bk[p.$1] ??= <(vm.Matrix4, Color?)>[]).add((where * p.$2, p.$3));
    }
  }

  fs.Node flush(String name) {
    final fs.Node n = fs.Node(name: name);
    _bk.forEach((g, items) {
      if (items.isNotEmpty) n.add(Arcade3D.instances(g, white, items));
    });
    _bk.clear();
    return n;
  }

  fs.Node node(List<ExPart> parts, vm.Matrix4 where, {String name = ''}) {
    final fs.Node n = fs.Node(name: name)..localTransform = where;
    for (final ExPart p in parts) {
      n.add(fs.Node(mesh: fs.Mesh(p.$1, mat(p.$3, p.$4)))..localTransform = p.$2);
    }
    return n;
  }

  // ======================================================================
  // Benda (koordinat lokal, alas di y = 0, depan menghadap −Z)
  // ======================================================================
  List<ExPart> pine(double h, Color c, {bool snowy = false}) => [
    (cyl, m(0, h * 0.15, 0, sx: h * 0.09, sy: h * 0.3, sz: h * 0.09), const Color(0xFF8A6442), 0),
    for (int t = 0; t < 4; t++) (cone, m(0, h * (0.3 + t * 0.17), 0, sx: h * (0.6 - t * 0.11), sy: h * 0.36, sz: h * (0.6 - t * 0.11), r: Arcade3D.rotY(t * 0.7)), snowy && t == 3 ? const Color(0xFFF2F6FA) : c, 0),
  ];

  List<ExPart> roundTree(double h, Color c) => [
    (cyl, m(0, h * 0.25, 0, sx: h * 0.1, sy: h * 0.5, sz: h * 0.1), const Color(0xFF8A6442), 0),
    (ball, m(0, h * 0.62, 0, sx: h * 0.62, sy: h * 0.55, sz: h * 0.62), c, 0),
    (ball, m(h * 0.18, h * 0.8, h * 0.06, s: h * 0.4), Color.lerp(c, Colors.white, 0.12)!, 0),
    (ball, m(-h * 0.16, h * 0.76, -h * 0.1, s: h * 0.38), Color.lerp(c, Colors.black, 0.06)!, 0),
  ];

  List<ExPart> palm(double h) {
    final List<ExPart> out = <ExPart>[];
    for (int i = 0; i < 6; i++) {
      final double t = i / 6;
      out.add((cyl, m(t * t * h * 0.3, (i + 0.5) * h / 6, 0, sx: 0.34 - i * 0.025, sy: h / 6 * 1.08, sz: 0.34 - i * 0.025, r: Arcade3D.rotZ(-0.12 - t * 0.2)), i.isEven ? const Color(0xFFB08A5E) : const Color(0xFF9C7650), 0));
    }
    final double cx = h * 0.3, cy = h;
    for (int k = 0; k < 7; k++) {
      final double a = k * math.pi * 2 / 7;
      out.add((box, m(cx + math.sin(a) * 0.8, cy - 0.2, math.cos(a) * 0.8, sx: 0.42, sy: 0.06, sz: 1.9, r: Arcade3D.rotY(a) * Arcade3D.rotX(0.42)), k.isEven ? const Color(0xFF5FA463) : const Color(0xFF77B86C), 0));
    }
    for (int k = 0; k < 3; k++) {
      out.add((ball, m(cx + math.sin(k * 2.1) * 0.22, cy - 0.3, math.cos(k * 2.1) * 0.22, s: 0.24), const Color(0xFF8A6442), 0));
    }
    return out;
  }

  List<ExPart> bush(double s, Color c) => [
    (ball, m(0, s * 0.35, 0, sx: s, sy: s * 0.75, sz: s * 0.9), c, 0),
    (ball, m(s * 0.45, s * 0.28, s * 0.15, s: s * 0.65), Color.lerp(c, Colors.white, 0.1)!, 0),
    (ball, m(-s * 0.42, s * 0.25, -s * 0.1, s: s * 0.6), Color.lerp(c, Colors.black, 0.05)!, 0),
  ];

  List<ExPart> boulder(double s, Color c, {bool snowy = false}) => [
    (rock, m(0, s * 0.3, 0, sx: s * 1.3, sy: s * 0.75, sz: s, r: Arcade3D.rotY(s * 3)), c, 0),
    if (snowy) (rock, m(0, s * 0.58, 0, sx: s * 1.0, sy: s * 0.25, sz: s * 0.8, r: Arcade3D.rotY(s * 3)), const Color(0xFFF4F7FB), 0),
  ];

  List<ExPart> mushrooms(Color cap) => [
    for (final (double, double, double) p in const [(0.0, 0.0, 1.0), (0.32, 0.18, 0.7), (-0.26, 0.22, 0.6)]) ...[
      (cyl, m(p.$1, 0.14 * p.$3, p.$2, sx: 0.12 * p.$3, sy: 0.28 * p.$3, sz: 0.12 * p.$3), const Color(0xFFFFF3E6), 0),
      (ball, m(p.$1, 0.3 * p.$3, p.$2, sx: 0.36 * p.$3, sy: 0.2 * p.$3, sz: 0.36 * p.$3), cap, 0),
    ],
  ];

  List<ExPart> log() => [
    (cyl, m(0, 0.28, 0, sx: 0.56, sy: 2.2, sz: 0.56, r: Arcade3D.rotZ(math.pi / 2)), const Color(0xFF8A6442), 0),
    (cyl, m(1.11, 0.28, 0, sx: 0.5, sy: 0.02, sz: 0.5, r: Arcade3D.rotZ(math.pi / 2)), const Color(0xFFD9B27E), 0),
  ];

  List<ExPart> hill(double r, Color c) => [(ball, m(0, 0, 0, sx: r * 2, sy: r * 0.7, sz: r * 1.6), c, 0)];

  List<ExPart> mountain(double h, Color c, {bool cap = true}) => [
    (cone, m(0, h / 2, 0, sx: h * 1.5, sy: h, sz: h * 1.5, r: Arcade3D.rotY(h)), c, 0),
    if (cap) (cone, m(0, h * 0.82, 0, sx: h * 0.54, sy: h * 0.36, sz: h * 0.54, r: Arcade3D.rotY(h)), const Color(0xFFF4F7FB), 0),
  ];

  List<ExPart> house(double w, double d, double h, Color wall, Color roof) => [
    (box, m(0, h / 2, 0, sx: w, sy: h, sz: d), wall, 0),
    (pyr, sr(0, h + h * 0.28, 0, w * 1.56, h * 0.56, d * 1.56, Arcade3D.rotY(math.pi / 4)), roof, 0),
    (box, m(0, h * 0.3, -d / 2 - 0.03, sx: w * 0.22, sy: h * 0.6, sz: 0.08), const Color(0xFF8A6A58), 0),
    (box, m(-w * 0.3, h * 0.62, -d / 2 - 0.03, sx: w * 0.2, sy: h * 0.24, sz: 0.06), const Color(0xFFCFE6F8), 0),
    (box, m(w * 0.3, h * 0.62, -d / 2 - 0.03, sx: w * 0.2, sy: h * 0.24, sz: 0.06), const Color(0xFFCFE6F8), 0),
    (box, m(w * 0.28, h + h * 0.4, d * 0.15, sx: 0.4, sy: h * 0.5, sz: 0.4), Color.lerp(roof, Colors.black, 0.15)!, 0),
  ];

  List<ExPart> shop(double w, double d, double h, Color wall, Color awning) => [
    (box, m(0, h / 2, 0, sx: w, sy: h, sz: d), wall, 0),
    (box, m(0, h + 0.15, 0, sx: w + 0.3, sy: 0.3, sz: d + 0.3), Color.lerp(wall, Colors.black, 0.08)!, 0),
    (box, m(0, h * 0.72, -d / 2 - 0.5, sx: w * 0.92, sy: 0.08, sz: 1.0, r: Arcade3D.rotX(-0.35)), awning, 0),
    (box, m(0, h * 0.35, -d / 2 - 0.03, sx: w * 0.7, sy: h * 0.42, sz: 0.06), const Color(0xFFCFE6F8), 0),
    (box, m(0, h * 0.9, -d / 2 - 0.05, sx: w * 0.6, sy: h * 0.16, sz: 0.06), const Color(0xFFFFFFFF), 0),
  ];

  List<ExPart> lamp({Color glow = const Color(0xFFFFE2A8)}) => [
    (cyl, m(0, 1.35, 0, sx: 0.13, sy: 2.7, sz: 0.13), const Color(0xFF5E6684), 0),
    (ball, m(0, 2.8, 0, s: 0.36), glow, 0.9),
    (cone, m(0, 3.0, 0, sx: 0.42, sy: 0.2, sz: 0.42), const Color(0xFF5E6684), 0),
  ];

  List<ExPart> bench(Color c) => [
    (box, m(0, 0.45, 0, sx: 1.5, sy: 0.08, sz: 0.46), c, 0),
    (box, m(0, 0.72, 0.21, sx: 1.5, sy: 0.4, sz: 0.06), c, 0),
    (box, m(-0.62, 0.22, 0, sx: 0.08, sy: 0.44, sz: 0.4), const Color(0xFF5E6684), 0),
    (box, m(0.62, 0.22, 0, sx: 0.08, sy: 0.44, sz: 0.4), const Color(0xFF5E6684), 0),
  ];

  /// Air mancur (tanpa permukaan air — dipasang terpisah agar bisa beriak).
  List<ExPart> fountain() => [
    (cyl, m(0, 0.25, 0, sx: 4.4, sy: 0.5, sz: 4.4), const Color(0xFFE6E1DA), 0),
    (cyl, m(0, 1.1, 0, sx: 0.5, sy: 1.4, sz: 0.5), const Color(0xFFDAD4CC), 0),
    (cyl, m(0, 1.78, 0, sx: 1.7, sy: 0.24, sz: 1.7), const Color(0xFFE6E1DA), 0),
    (ball, m(0, 2.1, 0, s: 0.42), const Color(0xFFBFE4FA), 0.5),
  ];

  List<ExPart> swing() => [
    for (final double x in const [-1.7, 1.7])
      for (final double z in const [-0.32, 0.32]) (cyl, m(x, 1.1, z, sx: 0.12, sy: 2.3, sz: 0.12, r: Arcade3D.rotX(z > 0 ? -0.27 : 0.27)), const Color(0xFFE08A6E), 0),
    (cyl, m(0, 2.2, 0, sx: 0.12, sy: 3.5, sz: 0.12, r: Arcade3D.rotZ(math.pi / 2)), const Color(0xFF8AA7E0), 0),
    for (final double x in const [-0.75, 0.75]) ...[
      (box, m(x, 0.55, 0, sx: 0.6, sy: 0.06, sz: 0.3), const Color(0xFFF4C46A), 0),
      (cyl, m(x - 0.25, 1.38, 0, sx: 0.03, sy: 1.66, sz: 0.03), const Color(0xFF8A90A8), 0),
      (cyl, m(x + 0.25, 1.38, 0, sx: 0.03, sy: 1.66, sz: 0.03), const Color(0xFF8A90A8), 0),
    ],
  ];

  List<ExPart> umbrella(Color c) => [
    (cyl, m(0, 1.1, 0, sx: 0.1, sy: 2.2, sz: 0.1), const Color(0xFFF4F1EA), 0),
    (cone, m(0, 2.15, 0, sx: 2.6, sy: 0.7, sz: 2.6), c, 0),
    (box, m(1.1, 0.012, 0.3, sx: 0.85, sy: 0.02, sz: 1.7), Color.lerp(c, Colors.white, 0.4)!, 0),
  ];

  List<ExPart> sandcastle() => [
    (box, m(0, 0.25, 0, sx: 1.4, sy: 0.5, sz: 1.4), const Color(0xFFE6C990), 0),
    for (final (double, double) p in const [(-0.6, -0.6), (0.6, -0.6), (-0.6, 0.6), (0.6, 0.6)]) ...[
      (cyl, m(p.$1, 0.45, p.$2, sx: 0.42, sy: 0.9, sz: 0.42), const Color(0xFFE9CE96), 0),
      (cone, m(p.$1, 1.05, p.$2, sx: 0.5, sy: 0.32, sz: 0.5), const Color(0xFFDDBE80), 0),
    ],
  ];

  List<ExPart> snowman() => [
    (ball, m(0, 0.45, 0, s: 0.95), const Color(0xFFF7FAFD), 0),
    (ball, m(0, 1.05, 0, s: 0.68), const Color(0xFFF7FAFD), 0),
    (ball, m(0, 1.52, 0, s: 0.48), const Color(0xFFF7FAFD), 0),
    (cone, m(0, 1.52, -0.3, sx: 0.09, sy: 0.32, sz: 0.09, r: Arcade3D.rotX(-math.pi / 2)), const Color(0xFFF29A4A), 0),
    (ball, m(-0.09, 1.6, -0.21, s: 0.06), const Color(0xFF2B3150), 0),
    (ball, m(0.09, 1.6, -0.21, s: 0.06), const Color(0xFF2B3150), 0),
    (cyl, m(0, 1.8, 0, sx: 0.36, sy: 0.3, sz: 0.36), const Color(0xFF4B57B8), 0),
    (box, m(0, 1.24, 0, sx: 0.6, sy: 0.12, sz: 0.62), const Color(0xFFE0647A), 0),
  ];

  /// Gedung sekolah memanjang di sumbu X, depan menghadap −Z.
  List<ExPart> school(double len) => [
    (box, m(0, 1.8, 0, sx: len, sy: 3.6, sz: 4.4), const Color(0xFFF6EEDC), 0),
    (box, m(0, 3.75, 0, sx: len + 0.5, sy: 0.3, sz: 5.0), const Color(0xFFE59A84), 0),
    (box, m(0, 0.15, -2.4, sx: len, sy: 0.3, sz: 0.6), const Color(0xFFD8D2C6), 0),
    for (double x = -len / 2 + 1.4; x < len / 2 - 1; x += 2.2) (box, m(x, 2.0, -2.22, sx: 1.2, sy: 1.0, sz: 0.06), const Color(0xFFCFE6F8), 0),
    (box, m(0, 1.0, -2.24, sx: 1.4, sy: 2.0, sz: 0.08), const Color(0xFF8A6A58), 0),
    (box, m(0, 3.2, -2.26, sx: 3.2, sy: 0.5, sz: 0.06), const Color(0xFFFFFFFF), 0),
  ];

  List<ExPart> hoop() => [
    (cyl, m(0, 1.6, 0.4, sx: 0.14, sy: 3.2, sz: 0.14), const Color(0xFF8A90A8), 0),
    (box, m(0, 3.2, 0.3, sx: 1.3, sy: 0.85, sz: 0.06), const Color(0xFFFFFFFF), 0),
    (cyl, m(0, 2.85, -0.05, sx: 0.55, sy: 0.04, sz: 0.55), const Color(0xFFF29A4A), 0),
  ];

  List<ExPart> flagPole() => [
    (cyl, m(0, 3.2, 0, sx: 0.12, sy: 6.4, sz: 0.12), const Color(0xFFC9CDDC), 0),
    (ball, m(0, 6.45, 0, s: 0.18), const Color(0xFFF6C77A), 0.3),
    (cyl, m(0, 0.15, 0, sx: 1.4, sy: 0.3, sz: 1.4), const Color(0xFFDAD4CC), 0),
  ];

  /// Bendera merah putih (node terpisah agar bisa berkibar).
  List<ExPart> flag() => [
    (box, m(0.62, 0.2, 0, sx: 1.2, sy: 0.4, sz: 0.03), const Color(0xFFE0474C), 0),
    (box, m(0.62, -0.2, 0, sx: 1.2, sy: 0.4, sz: 0.03), const Color(0xFFFFFFFF), 0),
  ];

  List<ExPart> column() => [
    (box, m(0, 0.15, 0, sx: 1.1, sy: 0.3, sz: 1.1), const Color(0xFFF4F3FB), 0),
    (cyl, m(0, 2.3, 0, sx: 0.75, sy: 4.0, sz: 0.75), const Color(0xFFFBFAFF), 0),
    (box, m(0, 4.45, 0, sx: 1.1, sy: 0.3, sz: 1.1), const Color(0xFFF4F3FB), 0),
  ];

  List<ExPart> artPlinth(Color c) => [
    (box, m(0, 0.5, 0, sx: 0.9, sy: 1.0, sz: 0.9), const Color(0xFFFBFAFF), 0),
    (ball, m(0, 1.35, 0, sx: 0.6, sy: 0.7, sz: 0.6), c, 0.15),
  ];

  List<ExPart> fence(double len, Color c) => [
    for (double x = -len / 2; x <= len / 2 + 0.01; x += 1.6) (box, m(x, 0.45, 0, sx: 0.14, sy: 0.9, sz: 0.14), c, 0),
    (box, m(0, 0.72, 0, sx: len, sy: 0.1, sz: 0.08), c, 0),
    (box, m(0, 0.4, 0, sx: len, sy: 0.1, sz: 0.08), c, 0),
  ];

  List<ExPart> wall(double len, double h, Color c) => [(box, m(0, h / 2, 0, sx: len, sy: h, sz: 0.5), c, 0)];

  List<ExPart> flowers(math.Random r, Color leaf, List<Color> petals, {int n = 7, double spread = 0.9}) => [
    for (int i = 0; i < n; i++) ...() {
      final double x = (r.nextDouble() - 0.5) * spread * 2, z = (r.nextDouble() - 0.5) * spread * 2;
      return <ExPart>[
        (cone, m(x, 0.14, z, sx: 0.08, sy: 0.3, sz: 0.08), leaf, 0),
        (ball, m(x, 0.3, z, s: 0.15), petals[r.nextInt(petals.length)], 0),
      ];
    }(),
  ];

  List<ExPart> tuft(Color c) => [(cone, m(0, 0.17, 0, sx: 0.14, sy: 0.34, sz: 0.14), c, 0)];

  List<ExPart> bridge(double len) => [
    (box, m(0, 0.18, 0, sx: 2.6, sy: 0.22, sz: len), const Color(0xFFB98A5C), 0),
    for (final double x in const [-1.25, 1.25]) ...[
      (box, m(x, 0.75, 0, sx: 0.1, sy: 0.1, sz: len), const Color(0xFF8A6442), 0),
      for (double z = -len / 2; z <= len / 2 + 0.01; z += len / 3) (box, m(x, 0.5, z, sx: 0.14, sy: 0.7, sz: 0.14), const Color(0xFF8A6442), 0),
    ],
    for (double z = -len / 2 + 0.3; z < len / 2; z += 0.6) (box, m(0, 0.3, z, sx: 2.5, sy: 0.03, sz: 0.06), const Color(0xFF9C7650), 0),
  ];

  // ---- tiang/alas benda
  List<ExPart> pedestal(String kind) {
    final List<ExPart> base = switch (kind) {
      'stump' => [
        (cyl, m(0, 0.35, 0, sx: 1.24, sy: 0.7, sz: 1.24), const Color(0xFF9A7048), 0),
        (cyl, m(0, 0.71, 0, sx: 1.1, sy: 0.02, sz: 1.1), const Color(0xFFD9B27E), 0),
      ],
      'ice' => [(hexa, m(0, 0.45, 0, sx: 1.1, sy: 0.9, sz: 1.1), const Color(0xFFCFE3F6), 0.06)],
      'plinth' => [(box, m(0, 0.45, 0, sx: 1.0, sy: 0.9, sz: 1.0), const Color(0xFFF4F3FB), 0)],
      'kiosk' => [
        (box, m(0, 0.45, 0, sx: 1.1, sy: 0.9, sz: 0.8), const Color(0xFFF1DCC8), 0),
        (box, m(0, 0.92, 0, sx: 1.2, sy: 0.06, sz: 0.9), const Color(0xFFE59A84), 0),
      ],
      'crate' => [
        (box, m(0, 0.42, 0, sx: 0.9, sy: 0.84, sz: 0.9), const Color(0xFFC99A66), 0),
        (box, m(0, 0.42, -0.46, sx: 0.92, sy: 0.12, sz: 0.04), const Color(0xFF9C7650), 0),
      ],
      'desk' => [
        (box, m(0, 0.75, 0, sx: 1.3, sy: 0.08, sz: 0.75), const Color(0xFFD9B27E), 0),
        for (final (double, double) p in const [(-0.56, -0.3), (0.56, -0.3), (-0.56, 0.3), (0.56, 0.3)]) (box, m(p.$1, 0.37, p.$2, sx: 0.07, sy: 0.74, sz: 0.07), const Color(0xFF8A90A8), 0),
      ],
      _ => [
        (cyl, m(0, 0.4, 0, sx: 1.2, sy: 0.8, sz: 1.2), const Color(0xFFB8AE9C), 0),
        (cyl, m(0, 0.81, 0, sx: 1.0, sy: 0.03, sz: 1.0), const Color(0xFF7EA35A), 0),
      ],
    };
    return [...base, (cyl, m(0, 1.1, 0, sx: 0.1, sy: 0.7, sz: 0.1), const Color(0xFF8A6442), 0)];
  }
}
