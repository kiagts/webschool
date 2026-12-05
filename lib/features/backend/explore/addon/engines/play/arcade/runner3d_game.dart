// ============================================================================
// LARI 3D (runner3d) — 3 jalur, gerbang jawaban datang dari depan
// ----------------------------------------------------------------------------
// Dunia: pemain diam di z = 0 menghadap +Z; jalan, pohon, koin, rintangan,
// dan gerbang bergerak ke arah kamera (−Z). Kamera di belakang & atas pemain
// (sisi −Z), sehingga +X dunia = kanan layar.
//   • geser/ketuk kiri–kanan = pindah jalur · geser atas / ketuk tengah = lompat
//   • lewati gerbang berisi jawaban benar → bintang + konfeti
//   • koin = bonus · tabrak rintangan = nyawa berkurang
// Model .glb opsional dari paket: data.models.player (skala: data.model_scale).
// ============================================================================

import 'dart:math' as math;

import 'package:flutter_scene/scene.dart' as fs;
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'arcade3d.dart';
import 'arcade_core.dart';

class _Gate3D {
  _Gate3D(this.root, this.board, this.boardMat);
  final fs.Node root;
  final fs.Node board;
  final fs.PhysicallyBasedMaterial boardMat;
  int lane = 1;
  ArcadeOption? option;
  bool used = false;
}

class _Thing3D {
  _Thing3D(this.node);
  final fs.Node node;
  int lane = 1;
  double z = -100;
  bool active = false;
}

class Runner3DGame extends Arcade3DGame {
  Runner3DGame({required super.allRounds, required super.rules, required super.state, required super.accent, super.sprites = const {}, super.data = const {}});

  static const List<double> laneX = [-1.7, 0, 1.7];
  static const double spawnZ = 46, tileLen = 4, treeGap = 6;
  static const int nTiles = 16, nTrees = 18;
  static const List<Color> boardColors = [Color(0xFF8FB8F2), Color(0xFFF2AFC8), Color(0xFF9FD9AE)];

  // ------------------------------------------------------------------ status logika
  int lane = 1;
  double px = 0, py = 0, vy = 0;
  bool jumping = false;
  double dist = 0;
  double rowZ = -100;
  bool rowActive = false, rowResolved = false;
  double resolveT = 0;
  double shakeT = 0;
  int? chosen;

  double get speed => 8.5 * speedMul;

  // ------------------------------------------------------------------ node
  late final fs.Node player, legL, legR, armL, armR, body;
  final List<fs.Node> tiles = <fs.Node>[];
  final List<fs.Node> trees = <fs.Node>[];
  final List<_Gate3D> gates = <_Gate3D>[];
  final List<_Thing3D> coins = <_Thing3D>[];
  final List<_Thing3D> blocks = <_Thing3D>[];
  late final Burst3D burst;
  late final fs.PhysicallyBasedMaterial goodMat, badMat;

  @override
  Future<void> build3D(AddonPack pack) async {
    // langit pastel, kabut di cakrawala, cahaya matahari dengan bayangan
    final Color horizon = const Color(0xFFFBE7D6);
    scene.skybox = fs.Skybox(fs.GradientSkySource(
      zenithColor: Arcade3D.lin3(const Color(0xFF8DBDF0)),
      horizonColor: Arcade3D.lin3(horizon),
      groundColor: Arcade3D.lin3(const Color(0xFF9FC79A)),
      sunDirection: vm.Vector3(0.35, 0.55, 0.75),
      sunColor: vm.Vector3(2.2, 2.0, 1.7),
    ));
    scene.directionalLight = fs.DirectionalLight(
      direction: vm.Vector3(-0.35, -1.0, 0.45),
      intensity: 2.4,
      castsShadow: true,
      shadowCascadeCount: 2,
      shadowMaxDistance: 45,
      shadowMapResolution: 1024,
      shadowSoftness: 0.12,
    );
    scene.fog
      ..enabled = true
      ..mode = fs.FogMode.linear
      ..start = 26
      ..end = 58
      ..maxOpacity = 1
      ..color = Arcade3D.lin3(horizon);

    // rumput (statis) + ubin jalan yang digulir
    final fs.Node grass = Arcade3D.mesh(fs.PlaneGeometry(width: 80, depth: 160), Arcade3D.mat(const Color(0xFF9CCB8E), rough: 0.95));
    grass.position = vm.Vector3(0, -0.02, 50);
    scene.add(grass);
    final fs.Geometry roadG = fs.PlaneGeometry(width: 5.6, depth: tileLen);
    final fs.Geometry dashG = fs.CuboidGeometry(vm.Vector3(0.09, 0.02, 1.5));
    final fs.Geometry curbG = fs.CuboidGeometry(vm.Vector3(0.22, 0.14, tileLen));
    final List<fs.PhysicallyBasedMaterial> roadM = [Arcade3D.mat(const Color(0xFF7E8796), rough: 0.9), Arcade3D.mat(const Color(0xFF758090), rough: 0.9)];
    final fs.PhysicallyBasedMaterial dashM = Arcade3D.mat(const Color(0xFFF4F1EA), rough: 0.7);
    final List<fs.PhysicallyBasedMaterial> curbM = [Arcade3D.mat(const Color(0xFFEDEDED)), Arcade3D.mat(const Color(0xFFE58C8C))];
    for (int i = 0; i < nTiles; i++) {
      final fs.Node t = fs.Node(name: 'tile$i');
      t.add(Arcade3D.mesh(roadG, roadM[i % 2]));
      for (final double dx in const [-0.85, 0.85]) {
        final fs.Node d = Arcade3D.mesh(dashG, dashM);
        d.position = vm.Vector3(dx, 0.01, 0);
        t.add(d);
      }
      for (final double dx in const [-2.9, 2.9]) {
        final fs.Node cb = Arcade3D.mesh(curbG, curbM[i % 2]);
        cb.position = vm.Vector3(dx, 0.07, 0);
        t.add(cb);
      }
      scene.add(t);
      tiles.add(t);
    }

    // pohon di kiri–kanan
    final fs.Geometry trunkG = fs.CylinderGeometry(bottomRadius: 0.16, topRadius: 0.12, height: 1.0, radialSegments: 10);
    final fs.Geometry crownG = fs.CylinderGeometry(bottomRadius: 0.85, topRadius: 0.0, height: 1.9, radialSegments: 12);
    final fs.Geometry bushG = fs.IcosphereGeometry(radius: 0.75, subdivisions: 1);
    final fs.PhysicallyBasedMaterial trunkM = Arcade3D.mat(const Color(0xFF9A6B47), rough: 0.9);
    final List<fs.PhysicallyBasedMaterial> leafM = [Arcade3D.mat(const Color(0xFF6DB67A), rough: 0.85), Arcade3D.mat(const Color(0xFF86C58C), rough: 0.85), Arcade3D.mat(const Color(0xFF5FA57E), rough: 0.85)];
    final math.Random tr = math.Random(3);
    for (int i = 0; i < nTrees; i++) {
      final fs.Node tree = fs.Node(name: 'tree$i');
      final double s = 0.8 + tr.nextDouble() * 0.6;
      final fs.Node trunk = Arcade3D.mesh(trunkG, trunkM);
      trunk.position = vm.Vector3(0, 0.5, 0);
      tree.add(trunk);
      if (i % 3 == 2) {
        final fs.Node bush = Arcade3D.mesh(bushG, leafM[i % 3]);
        bush.position = vm.Vector3(0, 1.3, 0);
        tree.add(bush);
      } else {
        final fs.Node crown = Arcade3D.mesh(crownG, leafM[i % 3]);
        crown.position = vm.Vector3(0, 1.85, 0);
        tree.add(crown);
      }
      tree.scale = vm.Vector3(s, s, s);
      tree.position = vm.Vector3((i.isEven ? -1 : 1) * (4.2 + tr.nextDouble() * 2.4), 0, i * treeGap / 2);
      scene.add(tree);
      trees.add(tree);
    }

    // pemain: badan, kepala, tas, lengan & kaki berayun (atau model .glb)
    player = fs.Node(name: 'player');
    body = fs.Node(name: 'body');
    final Color shirt = Color.alphaBlend(Colors.white.withOpacity(0.25), accent);
    final fs.PhysicallyBasedMaterial shirtM = Arcade3D.mat(shirt, rough: 0.55);
    final fs.PhysicallyBasedMaterial skinM = Arcade3D.mat(const Color(0xFFF2C9A5), rough: 0.6);
    final fs.PhysicallyBasedMaterial pantsM = Arcade3D.mat(const Color(0xFF4B5B7A), rough: 0.7);
    final fs.Node torso = Arcade3D.mesh(fs.CapsuleGeometry(radius: 0.27, height: 0.42), shirtM);
    torso.position = vm.Vector3(0, 1.0, 0);
    body.add(torso);
    final fs.Node head = Arcade3D.mesh(fs.SphereGeometry(radius: 0.23), skinM);
    head.position = vm.Vector3(0, 1.62, 0);
    body.add(head);
    final fs.Node hair = Arcade3D.mesh(fs.SphereGeometry(radius: 0.245, segments: 24, rings: 12), Arcade3D.mat(const Color(0xFF3B2A22), rough: 0.8));
    hair.position = vm.Vector3(0, 1.67, -0.03);
    hair.scale = vm.Vector3(1, 0.85, 1);
    body.add(hair);
    final fs.Node bag = Arcade3D.mesh(fs.CuboidGeometry(vm.Vector3(0.42, 0.46, 0.2)), Arcade3D.mat(const Color(0xFFF2B84B), rough: 0.6));
    bag.position = vm.Vector3(0, 1.05, -0.27);
    body.add(bag);
    fs.Node limb(double x, double y, double r, double h, fs.Material m) {
      final fs.Node pivot = fs.Node();
      pivot.position = vm.Vector3(x, y, 0);
      final fs.Node part = Arcade3D.mesh(fs.CapsuleGeometry(radius: r, height: h), m);
      part.position = vm.Vector3(0, -(h / 2 + r * 0.6), 0);
      pivot.add(part);
      body.add(pivot);
      return pivot;
    }

    legL = limb(-0.13, 0.66, 0.1, 0.38, pantsM);
    legR = limb(0.13, 0.66, 0.1, 0.38, pantsM);
    armL = limb(-0.36, 1.22, 0.075, 0.36, shirtM);
    armR = limb(0.36, 1.22, 0.075, 0.36, shirtM);
    player.add(body);
    final fs.Node? model = await loadModel(pack, 'player');
    if (model != null) {
      body.visible = false;
      final double ms = (data['model_scale'] is num) ? (data['model_scale'] as num).toDouble() : 1.0;
      // Transformasi dipasang di node pembungkus, bukan di akar model (akar hasil
      // impor glTF bisa membawa konversi sumbu sendiri).
      final fs.Node holder = fs.Node(name: 'model');
      holder.scale = vm.Vector3(ms, ms, ms);
      // glTF menghadap +Z, setelah diimpor menghadap kamera (−Z) → putar agar
      // pemain membelakangi kamera dan berlari ke depan. "model_turn": false = tanpa putar.
      if (data['model_turn'] != false) holder.rotation = Arcade3D.rotY(math.pi);
      holder.add(model);
      player.add(holder);
    }
    // bayangan kontak lembut di bawah kaki
    final fs.PhysicallyBasedMaterial blobM = Arcade3D.mat(const Color(0xFF000000), rough: 1)..baseColorFactor = vm.Vector4(0, 0, 0, 0.22);
    blobM.alphaMode = fs.AlphaMode.blend;
    blobM.depthLayer = 1; // menempel di jalan tanpa berkedip (z-fighting)
    final fs.Node blob = Arcade3D.mesh(fs.DiscGeometry(radius: 0.38), blobM);
    blob.position = vm.Vector3(0, 0.012, 0);
    player.add(blob);
    scene.add(player);

    // gerbang jawaban (3 buah, dipakai ulang tiap ronde)
    final fs.Geometry postG = fs.CylinderGeometry(bottomRadius: 0.09, topRadius: 0.09, height: 2.9, radialSegments: 12);
    final fs.Geometry boardG = fs.CuboidGeometry(vm.Vector3(1.46, 0.8, 0.1));
    final fs.Geometry capG = fs.SphereGeometry(radius: 0.13);
    final fs.PhysicallyBasedMaterial postM = Arcade3D.mat(const Color(0xFFF4F1EA), rough: 0.45);
    for (int i = 0; i < 3; i++) {
      final fs.Node root = fs.Node(name: 'gate$i');
      for (final double dx in const [-0.74, 0.74]) {
        final fs.Node post = Arcade3D.mesh(postG, postM);
        post.position = vm.Vector3(dx, 1.45, 0);
        root.add(post);
        final fs.Node cap = Arcade3D.mesh(capG, postM);
        cap.position = vm.Vector3(dx, 2.95, 0);
        root.add(cap);
      }
      final fs.PhysicallyBasedMaterial bm = Arcade3D.mat(boardColors[i], rough: 0.5);
      final fs.Node board = Arcade3D.mesh(boardG, bm);
      board.position = vm.Vector3(0, 2.55, 0);
      root.add(board);
      root.visible = false;
      scene.add(root);
      gates.add(_Gate3D(root, board, bm));
    }
    goodMat = Arcade3D.mat(const Color(0xFF6CD08C), rough: 0.45, glow: 0.6);
    badMat = Arcade3D.mat(const Color(0xFFF08A8A), rough: 0.5, glow: 0.3);

    // koin emas & rintangan
    final fs.Geometry coinG = fs.CylinderGeometry(bottomRadius: 0.3, topRadius: 0.3, height: 0.07, radialSegments: 24);
    final fs.PhysicallyBasedMaterial coinM = Arcade3D.mat(const Color(0xFFF5C542), rough: 0.28, metal: 1.0, glow: 0.15);
    for (int i = 0; i < 14; i++) {
      final fs.Node n = Arcade3D.mesh(coinG, coinM);
      n.visible = false;
      scene.add(n);
      coins.add(_Thing3D(n));
    }
    final fs.Geometry blockG = fs.CuboidGeometry(vm.Vector3(1.25, 0.55, 0.45));
    final fs.Geometry stripeG = fs.CuboidGeometry(vm.Vector3(1.27, 0.12, 0.47));
    final fs.PhysicallyBasedMaterial blockM = Arcade3D.mat(const Color(0xFFF29E6B), rough: 0.55);
    final fs.PhysicallyBasedMaterial stripeM = Arcade3D.mat(const Color(0xFFF7F3EC), rough: 0.5);
    for (int i = 0; i < 4; i++) {
      final fs.Node n = fs.Node(name: 'block$i');
      final fs.Node b = Arcade3D.mesh(blockG, blockM);
      b.position = vm.Vector3(0, 0.275, 0);
      n.add(b);
      final fs.Node st = Arcade3D.mesh(stripeG, stripeM);
      st.position = vm.Vector3(0, 0.4, 0);
      n.add(st);
      n.visible = false;
      scene.add(n);
      blocks.add(_Thing3D(n));
    }
    burst = Burst3D(scene, const [Color(0xFFF6C454), Color(0xFF7EC8F2), Color(0xFFF29BC1), Color(0xFF8FD9A1)]);
    built = true;
    sync3D(0);
  }

  // ------------------------------------------------------------------ siklus
  @override
  void reset() {
    lane = 1;
    px = 0;
    py = 0;
    vy = 0;
    jumping = false;
    dist = 0;
    rowActive = false;
    rowResolved = false;
    shakeT = 0;
    chosen = null;
    for (final _Thing3D c in [...coins, ...blocks]) {
      c.active = false;
    }
  }

  @override
  void startRound(ArcadeRound r) {
    rowZ = spawnZ;
    rowActive = true;
    rowResolved = false;
    chosen = null;
    final List<ArcadeOption> opts = r.options.take(3).toList();
    final List<int> lanes = opts.length == 3 ? const [0, 1, 2] : (opts.length == 2 ? const [0, 2] : const [1]);
    for (int i = 0; i < gates.length; i++) {
      final _Gate3D g = gates[i];
      g.used = i < opts.length;
      g.option = g.used ? opts[i] : null;
      g.lane = g.used ? lanes[i] : 1;
      g.board.mesh?.primitives.first.material = g.boardMat;
    }
    // koin berderet di satu jalur, rintangan sesuai tingkat kesulitan
    final int coinLane = rnd.nextInt(3);
    int ci = 0;
    for (final _Thing3D c in coins) {
      c.active = false;
    }
    for (double z = 12; z < rowZ - 9 && ci < coins.length; z += 2.2) {
      final _Thing3D c = coins[ci++];
      c
        ..active = true
        ..lane = coinLane
        ..z = z;
    }
    final int nBlocks = (rules.difficulty * 2.5 + roundIx * 0.15).round().clamp(0, blocks.length);
    for (int i = 0; i < blocks.length; i++) {
      final _Thing3D b = blocks[i];
      b.active = i < nBlocks;
      if (!b.active) continue;
      b.lane = rnd.nextInt(3);
      b.z = 16 + i * 7.0 + rnd.nextDouble() * 3;
      if (b.z > rowZ - 10) b.active = false;
      // jangan menutup seluruh deret koin
      if (b.lane == coinLane) b.lane = (coinLane + 1 + rnd.nextInt(2)) % 3;
    }
  }

  @override
  void tick(double dt) {
    final double v = speed;
    dist += v * dt;
    if (jumping) {
      vy -= 24 * dt;
      py += vy * dt;
      if (py <= 0) {
        py = 0;
        vy = 0;
        jumping = false;
      }
    }
    if (shakeT > 0) shakeT -= dt;
    if (rowActive) {
      rowZ -= v * dt;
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
    for (final _Thing3D c in coins) {
      if (!c.active) continue;
      c.z -= v * dt;
      if (c.z.abs() < 0.55 && c.lane == lane && py < 1.3) {
        c.active = false;
        state.coins.value++;
      } else if (c.z < -4) {
        c.active = false;
      }
    }
    for (final _Thing3D b in blocks) {
      if (!b.active) continue;
      b.z -= v * dt;
      if (b.z.abs() < 0.45 && b.lane == lane && py < 0.6) {
        b.active = false;
        shakeT = 0.35;
        miss();
        if (!running) return;
      } else if (b.z < -4) {
        b.active = false;
      }
    }
  }

  void _resolve() {
    rowResolved = true;
    resolveT = 0.55;
    countAttempt();
    _Gate3D? picked;
    for (final _Gate3D g in gates) {
      if (g.used && g.lane == lane) picked = g;
    }
    chosen = picked == null ? null : gates.indexOf(picked);
    for (final _Gate3D g in gates) {
      if (!g.used) continue;
      if (g.option!.correct) {
        g.board.mesh?.primitives.first.material = goodMat;
      } else if (identical(g, picked)) {
        g.board.mesh?.primitives.first.material = badMat;
      }
    }
    if (picked != null && picked.option!.correct) {
      hit();
      burst.fire(vm.Vector3(laneX[picked.lane], 2.2, 1.5));
    } else {
      shakeT = 0.3;
      miss();
    }
  }

  // ------------------------------------------------------------------ input
  void _move(int d) => lane = (lane + d).clamp(0, 2);

  void _jump() {
    if (jumping) return;
    jumping = true;
    vy = 8.6;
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

  // ------------------------------------------------------------------ visual 60 fps
  double _vis(double z) => z - (running ? speed * lerpT * ArcadeGame.step : 0);

  @override
  void sync3D(double dt) {
    final double ahead = running ? speed * lerpT * ArcadeGame.step : 0;
    final double d = dist + ahead;
    // pemain: geser jalur halus, lompat, ayunan langkah
    px += (laneX[lane] - px) * (1 - math.exp(-dt * 14));
    final double run = running ? d * 2.4 : elapsed * 2;
    final double bob = jumping ? 0 : (math.sin(run * 2).abs() * 0.06);
    player.position = vm.Vector3(px, py + bob, 0);
    player.rotation = Arcade3D.rotY((laneX[lane] - px) * 0.18) * Arcade3D.rotZ(-(laneX[lane] - px) * 0.08);
    final double sw = jumping ? 0.5 : math.sin(run) * 0.75;
    legL.rotation = Arcade3D.rotX(sw);
    legR.rotation = Arcade3D.rotX(-sw);
    armL.rotation = Arcade3D.rotX(-sw * 0.8);
    armR.rotation = Arcade3D.rotX(sw * 0.8);
    // jalan & pohon digulir
    final double loop = nTiles * tileLen;
    for (int i = 0; i < tiles.length; i++) {
      double z = (i * tileLen - d) % loop;
      if (z < 0) z += loop;
      tiles[i].position = vm.Vector3(0, 0, z - tileLen * 2);
    }
    final double tLoop = nTrees * treeGap / 2;
    for (int i = 0; i < trees.length; i++) {
      final vm.Vector3 p0 = trees[i].position;
      double z = (i * treeGap / 2 - d) % tLoop;
      if (z < 0) z += tLoop;
      trees[i].position = vm.Vector3(p0.x, 0, z - 6);
    }
    // gerbang
    final double gz = _vis(rowZ);
    for (final _Gate3D g in gates) {
      g.root.visible = rowActive && g.used;
      if (g.root.visible) g.root.position = vm.Vector3(laneX[g.lane], 0, gz);
    }
    // koin berputar & rintangan
    final double spin = elapsed * 3;
    for (final _Thing3D c in coins) {
      c.node.visible = c.active;
      if (!c.active) continue;
      c.node.position = vm.Vector3(laneX[c.lane], 0.75 + math.sin(elapsed * 4 + c.z) * 0.08, _vis(c.z));
      c.node.rotation = Arcade3D.rotY(spin) * Arcade3D.rotX(math.pi / 2);
    }
    for (final _Thing3D b in blocks) {
      b.node.visible = b.active;
      if (b.active) b.node.position = vm.Vector3(laneX[b.lane], 0, _vis(b.z));
    }
    burst.update(dt, scroll: running ? speed * dt : 0);
    // kamera mengikuti dari belakang; goyang saat salah/tabrak
    final double sk = shakeT > 0 ? shakeT * 0.6 : 0;
    final double jx = sk > 0 ? math.sin(elapsed * 90) * sk * 0.3 : 0;
    final double jy = sk > 0 ? math.cos(elapsed * 77) * sk * 0.2 : 0;
    camera.position = vm.Vector3(px * 0.55 + jx, 3.1 + py * 0.3 + jy, -6.4);
    camera.target = vm.Vector3(px * 0.3, 1.15 + py * 0.15, 7);
  }

  // ------------------------------------------------------------------ label jawaban (Flame)
  @override
  void renderScene(Canvas c) {
    if (!built || !rowActive) return;
    final double gz = _vis(rowZ);
    if (gz < 1.2) return;
    for (int i = 0; i < gates.length; i++) {
      final _Gate3D g = gates[i];
      if (!g.used || g.option == null) continue;
      final double gx = laneX[g.lane];
      final Offset? mid = project(vm.Vector3(gx, 2.55, gz - 0.06));
      final Offset? left = project(vm.Vector3(gx - 0.73, 2.55, gz - 0.06));
      final Offset? right = project(vm.Vector3(gx + 0.73, 2.55, gz - 0.06));
      if (mid == null || left == null || right == null) continue;
      final double w = (right.dx - left.dx).abs();
      if (w < 22) continue;
      final double h = w * 0.55;
      final Rect r = Rect.fromCenter(center: mid, width: w * 0.9, height: h * 0.86);
      final double fade = ((spawnZ - gz) / 6).clamp(0.0, 1.0);
      if (fade < 1) {
        c.saveLayer(r.inflate(4), Paint()..color = Color.fromRGBO(255, 255, 255, fade));
        paintOption(c, g.option!, r, ink: const Color(0xFF1F2937), fontSize: (w * 0.2).clamp(9.0, 22.0));
        c.restore();
      } else {
        paintOption(c, g.option!, r, ink: const Color(0xFF1F2937), fontSize: (w * 0.2).clamp(9.0, 22.0));
      }
    }
  }
}
