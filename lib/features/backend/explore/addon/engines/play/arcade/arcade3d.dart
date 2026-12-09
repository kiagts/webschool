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

import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:flutter_scene/scene.dart' as fs;
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'arcade_core.dart';

class Arcade3D {
  /// Template 3D → template 2D pengganti.
  static const Map<String, String> fallback = {'runner3d': 'runner', 'shooter3d': 'shooter', 'explorer3d': 'maze'};

  static bool is3D(String template) => fallback.containsKey(template);

  static Future<bool>? _ready;

  /// Alasan terakhir 3D gagal disiapkan (untuk ditampilkan saat jatuh ke 2D).
  static String? lastError;

  /// Siapkan sumber daya GPU sekali. false = perangkat/peramban belum mendukung.
  static Future<bool> ensureReady() => _ready ??= _init();

  static Future<bool> _init() async {
    try {
      await fs.Scene.initializeStaticResources().timeout(const Duration(seconds: 25));
      return true;
    } catch (e) {
      lastError = '$e';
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

  /// Matriks posisi + putaran + skala untuk satu instans.
  static vm.Matrix4 place(vm.Vector3 p, {vm.Quaternion? r, vm.Vector3? s}) => vm.Matrix4.compose(p, r ?? vm.Quaternion.identity(), s ?? vm.Vector3.all(1));

  /// Node berisi banyak salinan [g] (satu draw call). [items] = (matriks, warna kali).
  static fs.Node instances(fs.Geometry g, fs.Material m, List<(vm.Matrix4, Color?)> items, {String name = ''}) {
    final fs.InstancedMesh im = fs.InstancedMesh(geometry: g, material: m);
    for (final (vm.Matrix4, Color?) it in items) {
      im.addInstance(it.$1, color: it.$2 == null ? null : lin(it.$2!));
    }
    return fs.Node(name: name)..addComponent(fs.InstancedMeshComponent(im));
  }
}

/// Tingkat kualitas gambar (otomatis dari perangkat, bisa dipaksa data.quality).
enum Quality3D { low, medium, high }

// ============================================================================
// TEKSTUR PROSEDURAL — dibuat saat jalan (tanpa file gambar), mulus berulang
// ============================================================================
class Tex3D {
  // tabel permutasi (aman di web: tanpa perkalian bilangan besar)
  static final List<int> _perm = List<int>.generate(256, (i) => i)..shuffle(math.Random(1337));
  static final List<double> _val = () {
    final math.Random r = math.Random(7);
    return List<double>.generate(256, (_) => r.nextDouble());
  }();

  static double _r(int x, int y, int s) => _val[_perm[(_perm[(x + s * 37) & 255] + y) & 255]];

  /// Noise nilai periodik: kisi [p]×[p] yang membungkus (u, v ∈ 0..1).
  static double noise(double u, double v, int p, int seed) {
    final double x = u * p, y = v * p;
    final int x0 = x.floor(), y0 = y.floor();
    final double fx = x - x0, fy = y - y0;
    final double sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
    final int xa = x0 % p, ya = y0 % p; // Dart: % selalu ≥ 0 untuk p > 0
    final int xb = (xa + 1) % p, yb = (ya + 1) % p;
    final double a = _r(xa, ya, seed), b = _r(xb, ya, seed);
    final double c = _r(xa, yb, seed), d = _r(xb, yb, seed);
    return (a + (b - a) * sx) + ((c + (d - c) * sx) - (a + (b - a) * sx)) * sy;
  }

  /// Fractal noise 0..1 (beberapa oktaf, tetap periodik).
  static double fbm(double u, double v, {int base = 4, int octaves = 4, int seed = 1}) {
    double sum = 0, amp = 0.5, norm = 0;
    int p = base;
    for (int i = 0; i < octaves; i++) {
      sum += noise(u, v, p, seed + i * 17) * amp;
      norm += amp;
      amp *= 0.5;
      p *= 2;
    }
    return sum / norm;
  }

  static Color mix(Color a, Color b, double t) => Color.lerp(a, b, t.clamp(0.0, 1.0))!;

  /// Bangun tekstur [w]×[h] dari fungsi warna per piksel (u, v = 0..1).
  static fs.Texture2D build(int w, int h, Color Function(double u, double v) f) {
    final Uint8List px = Uint8List(w * h * 4);
    int k = 0;
    for (int y = 0; y < h; y++) {
      final double v = y / h;
      for (int x = 0; x < w; x++) {
        final Color c = f(x / w, v);
        px[k++] = (c.r * 255).round();
        px[k++] = (c.g * 255).round();
        px[k++] = (c.b * 255).round();
        px[k++] = 255;
      }
    }
    return fs.Texture2D.fromPixels(px, w, h);
  }
}

// ============================================================================
// ANIMASI MODEL (.glb) — klip dicampur halus (crossfade) berdasarkan bobot
// ============================================================================
class AnimRig {
  /// [names]: kunci peran (run, jump, idle, win, wave, hit) → nama klip di file.
  AnimRig(fs.Node model, Map<String, String> names) {
    for (final MapEntry<String, String> e in names.entries) {
      final fs.Animation? a = model.findAnimationByName(e.value);
      if (a == null) continue;
      final fs.AnimationClip c = model.createAnimationClip(a)
        ..loop = true
        ..playing = false
        ..weight = 0;
      clips[e.key] = c;
      _len[e.key] = a.endTime;
      _target[e.key] = 0;
    }
  }

  final Map<String, fs.AnimationClip> clips = <String, fs.AnimationClip>{};
  final Map<String, double> _target = <String, double>{};
  final Map<String, double> _len = <String, double>{};
  final Map<String, double> _scratch = <String, double>{};
  String current = '';
  double _hold = 0;
  String _after = '';
  bool _frozen = false;

  bool get isEmpty => clips.isEmpty;
  bool has(String k) => clips.containsKey(k);
  double lengthOf(String k) => _len[k] ?? 0;

  /// Putar klip berulang (lari, diam, menari).
  void loop(String k, {double speed = 1}) {
    if (!has(k)) return;
    final fs.AnimationClip c = clips[k]!;
    c.playbackTimeScale = speed;
    if (current == k && _hold <= 0) {
      if (!_frozen && !c.playing) c.playing = true;
      return;
    }
    if (current != k) {
      c
        ..loop = true
        ..playing = !_frozen;
    }
    _hold = 0;
    _focus(k);
  }

  /// Putar sekali dari awal (lompat, melambai), lalu kembali ke [then].
  void once(String k, {double speed = 1, required String then, double? hold}) {
    if (!has(k)) return;
    final fs.AnimationClip c = clips[k]!;
    c
      ..loop = false
      ..playbackTimeScale = speed
      ..replay();
    if (_frozen) c.playing = false;
    _hold = hold ?? (lengthOf(k) / math.max(speed, 0.01)) * 0.92;
    _after = then;
    _focus(k);
  }

  /// Hentikan / lanjutkan klip aktif (saat permainan dijeda atau area tidak terlihat).
  void freeze(bool f) {
    if (_frozen == f) return;
    _frozen = f;
    for (final MapEntry<String, fs.AnimationClip> e in clips.entries) {
      final bool active = e.value.weight > 0.001 || (_target[e.key] ?? 0) > 0;
      e.value.playing = !f && active;
    }
  }

  void _focus(String k) {
    current = k;
    for (final String key in _target.keys) {
      _target[key] = key == k ? 1 : 0;
    }
    final fs.AnimationClip? active = clips[k];
    if (active != null && !_frozen && !active.playing) active.playing = true;
  }

  /// Dipanggil tiap frame: bobot bergerak halus ke target (jumlah tetap 1).
  void update(double dt, {double fade = 10}) {
    if (clips.isEmpty) return;
    if (_hold > 0) {
      _hold -= dt;
      if (_hold <= 0 && _after.isNotEmpty) loop(_after, speed: clips[_after]?.playbackTimeScale ?? 1);
    }
    // Jalur cepat: bila transisi crossfade sudah selesai, lewati alokasi & loop bobot.
    final fs.AnimationClip? cur = clips[current];
    if (cur != null && cur.weight >= 0.999) {
      bool settled = true;
      for (final MapEntry<String, fs.AnimationClip> e in clips.entries) {
        if (e.key != current && (e.value.weight > 0 || (_target[e.key] ?? 0) > 0)) {
          settled = false;
          break;
        }
      }
      if (settled) {
        if (cur.weight != 1) cur.weight = 1;
        if (cur.playing != !_frozen) cur.playing = !_frozen;
        for (final MapEntry<String, fs.AnimationClip> e in clips.entries) {
          if (e.key != current && e.value.playing) e.value.playing = false;
        }
        return;
      }
    }
    final double a = 1 - math.exp(-dt * fade);
    double sum = 0;
    for (final MapEntry<String, fs.AnimationClip> e in clips.entries) {
      double v = e.value.weight + ((_target[e.key] ?? 0) - e.value.weight) * a;
      if ((_target[e.key] ?? 0) == 0 && v < 0.005) v = 0;
      _scratch[e.key] = v;
      sum += v;
    }
    for (final MapEntry<String, fs.AnimationClip> e in clips.entries) {
      final double nw = sum > 0.0001 ? _scratch[e.key]! / sum : (e.key == current ? 1 : 0);
      if (nw <= 0.001 && (_target[e.key] ?? 0) == 0) {
        e.value.weight = 0;
        if (e.value.playing) e.value.playing = false;
      } else {
        e.value.weight = nw;
        if (!_frozen && !e.value.playing) e.value.playing = true;
      }
    }
  }
}

/// Dasar game 3D: memiliki [scene] & [camera]; turunan mengisi [build3D] dan
/// [sync3D]. Logika permainan tetap di tick() (30×/detik) seperti game 2D.
abstract class Arcade3DGame extends ArcadeGame {
  Arcade3DGame({required super.allRounds, required super.rules, required super.state, required super.accent, super.sprites = const {}, super.data = const {}});

  final fs.Scene scene = fs.Scene();
  final fs.PerspectiveCamera camera = fs.PerspectiveCamera(fovRadiansY: 55 * math.pi / 180, position: vm.Vector3(0, 3, -6), target: vm.Vector3(0, 1, 6), fovFar: 400);
  bool built = false;
  Size _viewSize = Size.zero;
  bool _overlayDirty = false;

  @override
  bool get usesFlameEngine => false;

  @override
  bool get hasLayout => _viewSize.width > 0 && _viewSize.height > 0;

  @override
  double get gw => _viewSize.width;

  @override
  double get gh => _viewSize.height;

  /// false = hentikan repaint overlay 2D sementara ketika tidak ada yang perlu digambar.
  bool get shouldRepaintOverlay => true;

  /// Kilatan benar/salah digambar HUD Flutter, bukan bingkai Flame.
  @override
  bool get drawsFlash => false;

  /// Kualitas: data.quality ("low" | "medium" | "high") atau otomatis dari
  /// tingkat perangkat (web & HP kelas bawah biasanya rendah/sedang).
  Quality3D get quality {
    switch ('${data['quality'] ?? ''}') {
      case 'low':
      case 'rendah':
        return Quality3D.low;
      case 'medium':
      case 'sedang':
        return Quality3D.medium;
      case 'high':
      case 'tinggi':
        return Quality3D.high;
    }
    // Android: banyak GPU (Adreno/Mali) bisa macet bila beban berat → mulai rendah.
    if (defaultTargetPlatform == TargetPlatform.android && !kIsWeb) return Quality3D.low;
    if (kIsWeb) return Quality3D.medium;
    return switch (scene.effectiveRenderQualityTier) {
      fs.RenderQualityTier.low => Quality3D.low,
      fs.RenderQualityTier.medium => Quality3D.medium,
      fs.RenderQualityTier.high => Quality3D.high,
    };
  }

  /// Terapkan tingkat kualitas ke renderer: skala render adaptif agar tetap
  /// lancar, efek berat (AO, bloom) hanya di kualitas yang cukup.
  void applyQuality(Quality3D q) {
    scene.renderQuality
      ..tier = switch (q) {
        Quality3D.low => fs.RenderQualityTier.low,
        Quality3D.medium => fs.RenderQualityTier.medium,
        Quality3D.high => fs.RenderQualityTier.high,
      }
      ..adaptive = true
      ..minRenderScale = 0.5;
    if (q == Quality3D.low) {
      scene.renderScale = 0.78;
    } else if (q == Quality3D.medium) {
      scene.renderScale = 0.9;
    }
  }

  /// Bangun isi adegan (dipanggil setelah [Arcade3D.ensureReady] berhasil).
  Future<void> build3D(AddonPack pack, {void Function(String step, double p)? onProgress});

  /// Perbarui posisi node visual (tiap frame render).
  void sync3D(double dt);

  /// Game 3D digambar oleh SceneView (flutter_scene), bukan kanvas Flame.
  /// Template 3D boleh menimpa ini untuk gambar 2D tambahan.
  @override
  void renderScene(Canvas c) {}

  /// Lapisan 2D tajam di atas adegan (label gerbang, penanda tujuan). null = tidak ada.
  /// Digambar ulang tiap frame lewat [frame].
  Widget? overlay() => null;

  /// Naik setiap frame 3D selesai disinkronkan (untuk CustomPaint overlay).
  final ValueNotifier<int> frame = ValueNotifier<int>(0);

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
      return await fs.Node.fromGlbBytes(bytes, maxTextureSize: quality == Quality3D.high ? 2048 : 1024);
    } catch (e) {
      debugPrint('[Arcade3D] model "$name" gagal dimuat: $e');
      return null;
    }
  }

  /// Lapisan 3D (satu loop bersama: logika 30 Hz + render 60 fps tanpa GameWidget).
  Widget sceneView() => LayoutBuilder(
        builder: (context, box) {
          final Size sz = box.biggest;
          if (sz.width > 0 && sz.height > 0) _viewSize = sz;
          return fs.SceneView(
            scene,
            camera: camera,
            onTick: (_, dt) {
              final double cdt = math.min(dt, 0.1);
              update(cdt);
              if (built) {
                sync3D(cdt);
                final bool paint = shouldRepaintOverlay;
                if (paint || _overlayDirty) {
                  _overlayDirty = paint;
                  frame.value++;
                }
              }
            },
            errorBuilder: (context, error, retry) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Tampilan 3D gagal dimulai.\n$error', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
              ),
            ),
          );
        },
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
