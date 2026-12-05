// ============================================================================
// ARCADE 3D (flutter_scene) — KERANGKA BERSAMA
// ----------------------------------------------------------------------------
// Game 3D tetap memakai [ArcadeGame] (Flame) untuk logika 30×/detik, input,
// skor/nyawa/waktu, dan label jawaban. Gambar 3D dirender oleh [SceneView]
// flutter_scene di BAWAH lapisan Flame yang transparan:
//
//   Stack [ SceneView (3D)  ,  GameWidget (label & kilatan, transparan) ]
//
// • sync3D() dipanggil tiap frame oleh SceneView → posisi node halus 60 fps
//   (logika tetap 30×/detik, ditambah interpolasi [lerpT]).
// • Label jawaban digambar Flame di posisi hasil proyeksi kamera
//   (camera.worldToScreen) → teks tajam, emoji & gambar tetap didukung.
// • Bila Flutter GPU tidak tersedia, [Arcade3D.ensureReady] gagal dan layar
//   arcade memakai versi 2D dari template yang sama.
//
// Catatan API flutter_scene 0.24: memakai package:vector_math/vector_math.dart
// (BUKAN vector_math_64), posisi/rotasi node diganti utuh (getter = salinan).
// ============================================================================

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart' as fs;
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'arcade_core.dart';

class Arcade3D {
  /// Template 3D → template 2D pengganti.
  static const Map<String, String> fallback = {'runner3d': 'runner', 'shooter3d': 'shooter'};

  static bool is3D(String template) => fallback.containsKey(template);

  static Future<bool>? _ready;

  /// Siapkan sumber daya GPU sekali. false = perangkat/peramban belum mendukung.
  static Future<bool> ensureReady() => _ready ??= _init();

  static Future<bool> _init() async {
    try {
      await fs.Scene.initializeStaticResources().timeout(const Duration(seconds: 25));
      return true;
    } catch (e) {
      debugPrint('[Arcade3D] Flutter GPU tidak tersedia: $e');
      _ready = null; // boleh dicoba lagi lain kali
      return false;
    }
  }

  /// Warna sRGB Flutter → RGBA linear flutter_scene.
  static vm.Vector4 lin(Color c, [double? alpha]) => vm.Vector4(_l(c.r), _l(c.g), _l(c.b), alpha ?? c.a);
  static vm.Vector3 lin3(Color c) => vm.Vector3(_l(c.r), _l(c.g), _l(c.b));
  static double _l(double x) => math.pow(x, 2.2).toDouble();

  /// Material plastik/doff lembut (bukan logam).
  static fs.PhysicallyBasedMaterial mat(Color c, {double rough = 0.62, double metal = 0.0, double glow = 0.0}) {
    final fs.PhysicallyBasedMaterial m = fs.PhysicallyBasedMaterial();
    m.baseColorFactor = lin(c);
    m.metallicFactor = metal;
    m.roughnessFactor = rough;
    if (glow > 0) m.emissiveFactor = lin(c) * glow;
    return m;
  }

  static fs.Node mesh(fs.Geometry g, fs.Material m, {String name = ''}) => fs.Node(name: name, mesh: fs.Mesh(g, m));

  static vm.Quaternion rotX(double a) => vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), a);
  static vm.Quaternion rotY(double a) => vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), a);
  static vm.Quaternion rotZ(double a) => vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), a);
}

/// Dasar game 3D: memiliki [scene] & [camera]; turunan mengisi [build3D] dan
/// [sync3D]. Logika permainan tetap di tick() (30×/detik) seperti game 2D.
abstract class Arcade3DGame extends ArcadeGame {
  Arcade3DGame({required super.allRounds, required super.rules, required super.state, required super.accent, super.sprites = const {}, super.data = const {}});

  final fs.Scene scene = fs.Scene();
  final fs.PerspectiveCamera camera = fs.PerspectiveCamera(fovRadiansY: 55 * math.pi / 180, position: vm.Vector3(0, 3, -6), target: vm.Vector3(0, 1, 6), fovFar: 400);
  bool built = false;

  /// Bangun isi adegan (dipanggil setelah [Arcade3D.ensureReady] berhasil).
  Future<void> build3D(AddonPack pack);

  /// Perbarui posisi node visual (tiap frame render).
  void sync3D(double dt);

  /// Proyeksi titik dunia → koordinat layar arena (null = di belakang kamera).
  Offset? project(vm.Vector3 p) => hasLayout ? camera.worldToScreen(p, Size(gw, gh)) : null;

  /// Muat model .glb opsional dari paket (data.models.<nama>). null bila tidak ada / gagal.
  Future<fs.Node?> loadModel(AddonPack pack, String name) async {
    final dynamic models = data['models'];
    if (models is! Map) return null;
    final String path = '${models[name] ?? ''}';
    if (path.isEmpty) return null;
    final Uint8List? bytes = pack.asset(path);
    if (bytes == null) return null;
    try {
      return await fs.Node.fromGlbBytes(bytes, maxTextureSize: 1024);
    } catch (e) {
      debugPrint('[Arcade3D] model "$name" gagal dimuat: $e');
      return null;
    }
  }

  /// Lapisan 3D (di bawah GameWidget).
  Widget sceneView() => fs.SceneView(
        scene,
        camera: camera,
        onTick: (_, dt) {
          if (built) sync3D(math.min(dt, 0.1));
        },
        errorBuilder: (context, error, retry) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Tampilan 3D gagal dimulai.\n$error', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
          ),
        ),
      );

  @override
  void onRemove() {
    super.onRemove();
    // lepas sumber daya GPU setelah frame terakhir selesai digambar
    WidgetsBinding.instance.addPostFrameCallback((_) => scene.dispose());
  }
}

/// Satu potong efek pecahan (konfeti) yang dipakai ulang.
class Bit3D {
  Bit3D(this.node);
  final fs.Node node;
  vm.Vector3 pos = vm.Vector3.zero();
  vm.Vector3 vel = vm.Vector3.zero();
  double spin = 0, life = 0;
}

/// Kumpulan konfeti 3D sederhana (tanpa partikel GPU khusus).
class Burst3D {
  Burst3D(fs.Scene scene, List<Color> colors, {int count = 26}) {
    final fs.Geometry g = fs.CuboidGeometry(vm.Vector3(0.14, 0.14, 0.03));
    final List<fs.PhysicallyBasedMaterial> mats = [for (final Color c in colors) Arcade3D.mat(c, rough: 0.4, glow: 0.25)];
    for (int i = 0; i < count; i++) {
      final fs.Node n = Arcade3D.mesh(g, mats[i % mats.length]);
      n.visible = false;
      scene.add(n);
      bits.add(Bit3D(n));
    }
  }

  final List<Bit3D> bits = <Bit3D>[];
  final math.Random _rnd = math.Random(9);

  void fire(vm.Vector3 at, {double power = 1}) {
    for (final Bit3D b in bits) {
      b.pos = at.clone();
      b.vel = vm.Vector3((_rnd.nextDouble() - 0.5) * 5 * power, 3 + _rnd.nextDouble() * 4 * power, (_rnd.nextDouble() - 0.5) * 3 * power);
      b.spin = _rnd.nextDouble() * 6;
      b.life = 1.1 + _rnd.nextDouble() * 0.4;
      b.node.visible = true;
    }
  }

  /// [scroll] = pergeseran dunia ke arah kamera (m) pada frame ini.
  void update(double dt, {double scroll = 0}) {
    for (final Bit3D b in bits) {
      if (b.life <= 0) continue;
      b.life -= dt;
      b.vel.y -= 9.8 * dt;
      b.pos += b.vel * dt;
      b.pos.z -= scroll;
      b.spin += dt * 8;
      if (b.life <= 0 || b.pos.y < 0) {
        b.life = 0;
        b.node.visible = false;
        continue;
      }
      b.node.position = b.pos;
      b.node.rotation = Arcade3D.rotX(b.spin) * Arcade3D.rotY(b.spin * 0.7);
    }
  }
}
