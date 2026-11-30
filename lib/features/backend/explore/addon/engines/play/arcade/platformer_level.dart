// ============================================================================
// PLATFORMER — PENYUSUN LEVEL (Dart murni, tanpa Flutter)
// Tiga sumber level:
//   1. "map":    peta teks (baris dari atas ke bawah)
//                #  tanah      B  bata       =  pijakan
//                ?  blok soal  o  koin       E  musuh
//                ^  duri       C  titik cek  S  mulai     G  finis
//   2. "tiled":  file Tiled .tmj (JSON) — lapisan ubin + lapisan objek
//   3. otomatis: "length" (panjang ubin) + jumlah soal → level acak yang
//                selalu bisa diselesaikan
// Satuan: ubin. Batas: 400 × 40 ubin.
// ============================================================================

import 'dart:math' as math;

/// Jenis ubin.
class PTile {
  static const int empty = 0, ground = 1, brick = 2, platform = 3, question = 4, usedBad = 5, usedGood = 6, spike = 7, deco = 8;
  static bool solid(int k) => k == ground || k == brick || k == platform || k == question || k == usedBad || k == usedGood;
}

class PEnemy {
  double x, y; // kiri-atas (ubin)
  double vx;
  bool alive = true;
  PEnemy(this.x, this.y, this.vx);
}

class PCoin {
  final double x, y; // tengah (ubin)
  bool taken = false;
  PCoin(this.x, this.y);
}

/// Satu lapisan ubin Tiled (gid per sel).
class PTiledLayer {
  final List<int> gids;
  final bool solid;
  const PTiledLayer(this.gids, this.solid);
}

class PTileset {
  final String image; // path aset paket
  final int firstGid, columns, tileW, tileH, margin, spacing;
  const PTileset({required this.image, required this.firstGid, required this.columns, required this.tileW, required this.tileH, this.margin = 0, this.spacing = 0});
}

class PlatformLevel {
  static const int maxW = 400, maxH = 40;

  final int w, h;
  final List<int> tiles; // PTile.*
  final List<PEnemy> enemies;
  final List<PCoin> coins;
  final List<double> checkpoints; // x ubin, urut
  final double startX, startY; // kiri-bawah pemain (ubin)
  final double goalX;

  /// Blok soal (indeks sel) urut dari kiri.
  final List<int> questionCells;

  // Tiled (opsional)
  final List<PTiledLayer> layers;
  final PTileset? tileset;

  PlatformLevel({
    required this.w,
    required this.h,
    required this.tiles,
    required this.enemies,
    required this.coins,
    required this.checkpoints,
    required this.startX,
    required this.startY,
    required this.goalX,
    required this.questionCells,
    this.layers = const [],
    this.tileset,
  });

  bool get isTiled => layers.isNotEmpty;
  int at(int x, int y) => (x < 0 || y < 0 || x >= w || y >= h) ? PTile.empty : tiles[y * w + x];
  bool solidAt(int x, int y) {
    if (x < 0 || x >= w) return true; // tepi dunia = dinding
    if (y < 0 || y >= h) return false;
    return PTile.solid(tiles[y * w + x]);
  }

  // ------------------------------------------------------------------ peta teks
  static PlatformLevel fromText(List<String> rows) {
    final List<String> r = rows.map((e) => e.replaceAll('\t', ' ')).toList();
    final int h = math.min(maxH, r.length);
    final int w = math.min(maxW, r.fold<int>(0, (m, e) => math.max(m, e.length)));
    final List<int> t = List<int>.filled(w * h, PTile.empty);
    final List<PEnemy> en = <PEnemy>[];
    final List<PCoin> co = <PCoin>[];
    final List<double> cp = <double>[];
    final List<int> qs = <int>[];
    double sx = 1, sy = -1, gx = -1;
    for (int y = 0; y < h; y++) {
      final String line = r[y];
      for (int x = 0; x < w; x++) {
        final String c = x < line.length ? line[x] : ' ';
        final int i = y * w + x;
        switch (c) {
          case '#':
            t[i] = PTile.ground;
          case 'B':
            t[i] = PTile.brick;
          case '=':
            t[i] = PTile.platform;
          case '?':
            t[i] = PTile.question;
          case '^':
            t[i] = PTile.spike;
          case 'o':
            co.add(PCoin(x + 0.5, y + 0.5));
          case 'E':
            en.add(PEnemy(x + 0.1, y + 0.2, -2));
          case 'C':
            cp.add(x.toDouble());
          case 'S':
            sx = x + 0.15;
            sy = y + 1.0;
          case 'G':
            gx = x.toDouble();
        }
      }
    }
    for (int x = 0; x < w; x++) {
      for (int y = 0; y < h; y++) {
        if (t[y * w + x] == PTile.question) qs.add(y * w + x);
      }
    }
    if (sy < 0) sy = _surface(t, w, h, 1).toDouble();
    if (gx < 0) gx = math.max(2, w - 3).toDouble();
    cp.sort();
    return PlatformLevel(w: w, h: h, tiles: t, enemies: en, coins: co, checkpoints: cp, startX: sx, startY: sy, goalX: gx, questionCells: qs);
  }

  /// Baris permukaan (y teratas yang padat) di kolom x — untuk letak mulai.
  static int _surface(List<int> t, int w, int h, int x) {
    for (int y = 0; y < h; y++) {
      if (PTile.solid(t[y * w + x])) return y;
    }
    return h - 1;
  }

  // ------------------------------------------------------------------ Tiled (.tmj)
  /// [doc] = JSON Tiled; [base] = folder file .tmj di paket (untuk path tileset).
  /// Lapisan ubin padat: nama berisi ground/solid/platform/tanah, atau properti
  /// "solid": true. Objek (type/class/name): start, goal, question, coin, enemy,
  /// spike, checkpoint.
  static PlatformLevel fromTiled(Map<String, dynamic> doc, String base) {
    final int w = math.min(maxW, _i(doc['width'], 0));
    final int h = math.min(maxH, _i(doc['height'], 0));
    final int tw = math.max(1, _i(doc['tilewidth'], 32));
    final int th = math.max(1, _i(doc['tileheight'], 32));
    if (w <= 0 || h <= 0) throw const FormatException('Peta Tiled kosong (width/height).');
    if (doc['infinite'] == true) throw const FormatException('Matikan "Infinite" di Tiled (peta harus berukuran tetap).');
    final List<int> t = List<int>.filled(w * h, PTile.empty);
    final List<PTiledLayer> layers = <PTiledLayer>[];
    final List<PEnemy> en = <PEnemy>[];
    final List<PCoin> co = <PCoin>[];
    final List<double> cp = <double>[];
    double sx = 1, sy = -1, gx = -1;
    final int srcW = _i(doc['width'], w);

    void eachLayer(List<dynamic> list) {
      for (final dynamic l in list) {
        if (l is! Map) continue;
        final String type = '${l['type']}';
        if (l['visible'] == false) continue;
        if (type == 'group') {
          eachLayer(l['layers'] as List? ?? const []);
        } else if (type == 'tilelayer') {
          final dynamic data = l['data'];
          if (data is! List) throw const FormatException('Lapisan ubin harus format CSV/array (bukan base64). Ubah di Map Properties → Tile Layer Format.');
          final String name = '${l['name'] ?? ''}'.toLowerCase();
          final bool solid = _prop(l, 'solid') == true || RegExp('ground|solid|platform|tanah|lantai').hasMatch(name);
          final List<int> g = List<int>.filled(w * h, 0);
          for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
              final int si = y * srcW + x;
              final int gid = si < data.length ? (_i(data[si], 0) & 0x1FFFFFFF) : 0;
              g[y * w + x] = gid;
              if (solid && gid > 0) t[y * w + x] = PTile.ground;
            }
          }
          layers.add(PTiledLayer(g, solid));
        } else if (type == 'objectgroup') {
          for (final dynamic o in (l['objects'] as List? ?? const [])) {
            if (o is! Map) continue;
            final String k = '${o['type'] ?? o['class'] ?? ''}'.toLowerCase().trim();
            final String kind = k.isNotEmpty ? k : '${o['name'] ?? ''}'.toLowerCase().trim();
            final double ox = _d(o['x']) / tw, oy = _d(o['y']) / th;
            final double ow = math.max(1, _d(o['width']) / tw), oh = math.max(1, _d(o['height']) / th);
            // objek ubin (gid) memakai titik kiri-bawah
            final double top = o['gid'] != null ? oy - oh : oy;
            final int cx = ox.floor().clamp(0, w - 1), cy = top.floor().clamp(0, h - 1);
            switch (kind) {
              case 'start':
              case 'player':
                sx = ox + 0.15;
                sy = top + oh;
              case 'goal':
              case 'finish':
              case 'finis':
                gx = ox;
              case 'question':
              case 'soal':
                t[cy * w + cx] = PTile.question;
              case 'coin':
              case 'koin':
                co.add(PCoin(ox + ow / 2, top + oh / 2));
              case 'enemy':
              case 'musuh':
                en.add(PEnemy(ox + 0.1, top + oh - 0.8, -2));
              case 'checkpoint':
                cp.add(ox);
              case 'spike':
              case 'duri':
                for (int x = cx; x < math.min(w, cx + ow.round()); x++) {
                  for (int y = cy; y < math.min(h, cy + oh.round()); y++) {
                    if (t[y * w + x] == PTile.empty) t[y * w + x] = PTile.spike;
                  }
                }
            }
          }
        }
      }
    }

    eachLayer(doc['layers'] as List? ?? const []);
    PTileset? ts;
    final List<dynamic> sets = doc['tilesets'] as List? ?? const [];
    if (sets.isNotEmpty && sets.first is Map) {
      final Map s0 = sets.first as Map;
      if (s0['source'] != null && s0['image'] == null) throw const FormatException('Tileset harus "Embed in map" (bukan file .tsx terpisah).');
      final String img = '${s0['image'] ?? ''}';
      if (img.isNotEmpty) {
        ts = PTileset(
          image: _join(base, img),
          firstGid: _i(s0['firstgid'], 1),
          columns: math.max(1, _i(s0['columns'], 1)),
          tileW: _i(s0['tilewidth'], tw),
          tileH: _i(s0['tileheight'], th),
          margin: _i(s0['margin'], 0),
          spacing: _i(s0['spacing'], 0),
        );
      }
    }
    final List<int> qs = <int>[];
    for (int x = 0; x < w; x++) {
      for (int y = 0; y < h; y++) {
        if (t[y * w + x] == PTile.question) qs.add(y * w + x);
      }
    }
    if (sy < 0) sy = _surface(t, w, h, 1).toDouble();
    if (gx < 0) gx = math.max(2, w - 3).toDouble();
    cp.sort();
    return PlatformLevel(w: w, h: h, tiles: t, enemies: en, coins: co, checkpoints: cp, startX: sx, startY: sy, goalX: gx, questionCells: qs, layers: layers, tileset: ts);
  }

  /// Path tileset relatif terhadap file .tmj → path aset paket.
  static String _join(String base, String rel) {
    if (rel.startsWith('assets/')) return rel;
    final List<String> parts = base.isEmpty ? <String>[] : base.split('/');
    for (final String p in rel.split('/')) {
      if (p == '..') {
        if (parts.isNotEmpty) parts.removeLast();
      } else if (p != '.' && p.isNotEmpty) {
        parts.add(p);
      }
    }
    return parts.join('/');
  }

  /// Path gambar tileset tanpa menyusun level (untuk diunduh lebih dulu).
  static String? tilesetImageOf(Map<String, dynamic> doc, String base) {
    final List<dynamic> sets = doc['tilesets'] as List? ?? const [];
    if (sets.isEmpty || sets.first is! Map) return null;
    final String img = '${(sets.first as Map)['image'] ?? ''}';
    return img.isEmpty ? null : _join(base, img);
  }

  static dynamic _prop(Map l, String name) {
    for (final dynamic p in (l['properties'] as List? ?? const [])) {
      if (p is Map && p['name'] == name) return p['value'];
    }
    return null;
  }

  // ------------------------------------------------------------------ otomatis
  /// Level acak yang selalu bisa diselesaikan: jurang ≤ 3 ubin, naik ≤ 2 ubin,
  /// blok soal 4 ubin di atas permukaan datar (terjangkau lompatan).
  static PlatformLevel generate({int length = 120, int questions = 5, int? seed}) {
    final math.Random r = math.Random(seed);
    final int w = length.clamp(40, maxW);
    const int h = 14;
    final List<int> t = List<int>.filled(w * h, PTile.empty);
    final List<int> top = List<int>.filled(w, 11); // baris permukaan per kolom; h = jurang
    final int nq = questions.clamp(0, 30);

    // posisi blok soal (rata)
    final Set<int> qCols = <int>{};
    for (int i = 0; i < nq; i++) {
      qCols.add((10 + (i + 0.5) * (w - 22) / math.max(1, nq)).round());
    }
    bool nearQ(int x, int pad) => qCols.any((q) => (q - x).abs() <= pad);

    int x = 0, ground = 11;
    bool afterPit = false;
    while (x < w) {
      final int left = w - x;
      final double roll = r.nextDouble();
      if (!afterPit && x > 8 && left > 10 && roll < 0.18 && !nearQ(x, 4) && !nearQ(x + 3, 4)) {
        // jurang 2–3
        final int gap = 2 + r.nextInt(2);
        for (int i = 0; i < gap && x < w; i++) {
          top[x++] = h;
        }
        afterPit = true;
        continue;
      }
      if (x > 6 && left > 10 && roll < 0.40 && !nearQ(x, 3)) {
        // setelah jurang hanya boleh turun / datar (lompatan selalu cukup)
        final int d = r.nextBool() ? -1 - r.nextInt(2) : 1 + r.nextInt(2);
        ground = (ground + (afterPit && d < 0 ? 0 : d)).clamp(8, 12);
      }
      afterPit = false;
      final int run = 4 + r.nextInt(5);
      for (int i = 0; i < run && x < w; i++) {
        top[x++] = ground;
      }
    }
    // awal & akhir datar
    for (int i = 0; i < 6; i++) {
      top[i] = top[6] >= h ? 11 : top[6];
    }
    for (int i = w - 7; i < w; i++) {
      top[i] = 11;
    }
    // di bawah & sekitar blok soal harus datar dan tidak jurang
    for (final int q in qCols) {
      final int base = top[q] >= h ? 11 : top[q];
      for (int i = math.max(0, q - 2); i <= math.min(w - 1, q + 2); i++) {
        top[i] = base;
      }
    }
    // naik maksimal 2 per langkah (pemain tidak terjebak)
    for (int i = 1; i < w; i++) {
      if (top[i] < h && top[i - 1] < h && top[i - 1] - top[i] > 2) top[i] = top[i - 1] - 2;
    }
    for (int cx = 0; cx < w; cx++) {
      for (int y = top[cx]; y < h; y++) {
        t[y * w + cx] = PTile.ground;
      }
    }
    final List<int> qs = <int>[];
    for (final int q in (qCols.toList()..sort())) {
      final int y = top[q] - 4;
      t[y * w + q] = PTile.question;
      qs.add(y * w + q);
      // bata pengapit kadang-kadang
      if (r.nextDouble() < 0.5 && q + 1 < w && t[y * w + q + 1] == PTile.empty) t[y * w + q + 1] = PTile.brick;
    }
    // koin melengkung, duri, musuh di bagian datar
    final List<PCoin> co = <PCoin>[];
    final List<PEnemy> en = <PEnemy>[];
    for (int cx = 12; cx < w - 10; cx++) {
      if (top[cx] >= h || nearQ(cx, 3)) continue;
      final bool flat = top[cx - 1] == top[cx] && top[cx + 1] == top[cx] && top[cx + 2] == top[cx];
      if (!flat) continue;
      final double roll = r.nextDouble();
      if (roll < 0.06) {
        for (int k = 0; k < 3; k++) {
          co.add(PCoin(cx + k + 0.5, top[cx] - 2.2 - (k == 1 ? 0.6 : 0)));
        }
        cx += 4;
      } else if (roll < 0.10 && cx > 16) {
        en.add(PEnemy(cx + 0.1, top[cx] - 0.8, r.nextBool() ? 2 : -2));
        cx += 6;
      } else if (roll < 0.13 && cx > 16) {
        t[(top[cx] - 1) * w + cx] = PTile.spike;
        cx += 6;
      }
    }
    return PlatformLevel(
      w: w,
      h: h,
      tiles: t,
      enemies: en,
      coins: co,
      checkpoints: [(w / 2).floorToDouble()],
      startX: 2.15,
      startY: top[2].toDouble(),
      goalX: (w - 4).toDouble(),
      questionCells: qs,
    );
  }

  static int _i(dynamic v, int d) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;
  static double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
}
