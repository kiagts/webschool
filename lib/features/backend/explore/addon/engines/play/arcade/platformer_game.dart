// ============================================================================
// PLATFORMER — "Petualang Lompat"
// Lari & lompat, sundul blok "?" dari bawah → kartu soal (game berhenti
// sejenak). Benar: skor + koin; salah: blok jadi abu-abu (nyawa TIDAK
// berkurang). Nyawa hanya berkurang karena musuh, duri, atau jurang.
// Ringan: logika 30×/detik, ubin statis digambar sekali per potongan
// (ui.Picture) dan hanya potongan yang terlihat yang digambar ulang.
// Sprite opsional: player (strip animasi), enemy, coin, tiles (Tiled), background.
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../../../services/addon_sfx.dart';
import '../../labs/wb/modules/whiteboard/widgets/english_fx.dart';
import 'arcade_core.dart';
import 'platformer_level.dart';

class PlatformerGame extends ArcadeGame {
  PlatformerGame({required super.allRounds, required super.rules, required super.state, required super.accent, super.sprites, super.data});

  // ---- fisika (ubin/detik)
  static const double _gravity = 38, _maxFall = 18, _jumpV = 15.2, _accel = 42, _pw = 0.7, _ph = 0.9;
  double get _run => 6.5 * rules.speed.clamp(0.8, 1.2);

  late PlatformLevel _lv;
  double _x = 0, _y = 0, _vx = 0, _vy = 0; // _x,_y = kiri-atas pemain
  bool _onGround = false, _faceLeft = false;
  int _move = 0;
  bool _jumpHeld = false;
  double _jumpBuf = 0, _coyote = 0, _invuln = 0, _camX = 0, _camY = 0, _jumpT = 0, _stepPh = 0;
  double _respawnX = 0;
  bool _won = false;

  /// sel blok soal → indeks soal
  final Map<int, int> _qOf = <int, int>{};
  int? _askingCell;
  final List<_Pop> _pops = <_Pop>[];

  // ---- gambar
  double _t = 32; // ukuran ubin di layar (px)
  final Map<int, ui.Picture> _chunks = <int, ui.Picture>{};
  static const int _chunkCols = 16;

  // ------------------------------------------------------------------ input dari Flutter
  void setMove(int dir) {
    _move = dir;
    if (dir != 0) _faceLeft = dir < 0;
  }

  void jumpDown() {
    _jumpHeld = true;
    _jumpBuf = 0.14;
  }

  void jumpUp() => _jumpHeld = false;

  bool get asking => _askingCell != null;

  @override
  bool get frozen => asking;

  // ------------------------------------------------------------------ level
  PlatformLevel _build() {
    final int nQ = math.min(allRounds.length, gInt0(data['questions_count'], math.min(allRounds.length, 8)));
    final dynamic tiled = data['tiled_doc'];
    if (tiled is Map<String, dynamic>) return PlatformLevel.fromTiled(tiled, '${data['tiled_base'] ?? ''}');
    final dynamic map = data['map'];
    if (map is List && map.isNotEmpty) return PlatformLevel.fromText([for (final dynamic r in map) '$r']);
    if (map is String && map.trim().isNotEmpty) return PlatformLevel.fromText(map.split('\n'));
    return PlatformLevel.generate(length: gInt0(data['length'], 110 + nQ * 6), questions: nQ, seed: data['seed'] is num ? (data['seed'] as num).toInt() : null);
  }

  static int gInt0(dynamic v, int d) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;

  @override
  void reset() {
    _lv = _build();
    for (final ui.Picture p in _chunks.values) {
      p.dispose();
    }
    _chunks.clear();
    _qOf.clear();
    final List<ArcadeRound> rs = rounds;
    for (int i = 0; i < _lv.questionCells.length && i < rs.length; i++) {
      _qOf[_lv.questionCells[i]] = i;
    }
    // blok "?" tanpa soal → bata biasa
    for (final int c in _lv.questionCells) {
      if (!_qOf.containsKey(c)) _lv.tiles[c] = PTile.brick;
    }
    _askingCell = null;
    _pops.clear();
    _won = false;
    _stepPh = 0;
    _respawnX = _lv.startX;
    _spawnAt(_lv.startX, _lv.startY);
    _camX = math.max(0, _x * _t - gw * 0.4);
  }

  @override
  void startRound(ArcadeRound r) {
    // seluruh blok soal = total kesempatan (bintang = benar / jumlah blok)
    countAttempt(math.max(1, _qOf.length)); // tanpa blok soal: finis = 1 bintang penuh
    state.round.value = null;
  }

  void _spawnAt(double x, double bottom) {
    _x = x;
    _y = bottom - _ph - 0.01;
    _vx = 0;
    _vy = 0;
    _onGround = false;
  }

  /// Titik muncul ulang: kolom padat terdekat dari [x].
  void _respawn() {
    int col = _respawnX.floor();
    for (int d = 0; d < 12; d++) {
      for (final int c in [col + d, col - d]) {
        if (c < 0 || c >= _lv.w) continue;
        for (int y = 1; y < _lv.h; y++) {
          if (_lv.solidAt(c, y) && !_lv.solidAt(c, y - 1) && !_lv.solidAt(c, y - 2) && _lv.at(c, y - 1) != PTile.spike) {
            _spawnAt(c + 0.15, y.toDouble());
            _invuln = 1.6;
            return;
          }
        }
      }
    }
    _spawnAt(_lv.startX, _lv.startY);
    _invuln = 1.6;
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    final double nt = (size.y / 11).clamp(22.0, 56.0).toDouble();
    if ((nt - _t).abs() > 0.5) {
      _t = nt;
      for (final ui.Picture p in _chunks.values) {
        p.dispose();
      }
      _chunks.clear();
    }
  }

  // ------------------------------------------------------------------ soal blok
  void _ask(int cell) {
    final int? qi = _qOf[cell];
    if (qi == null || _lv.tiles[cell] != PTile.question) return;
    _askingCell = cell;
    _move = 0;
    _jumpHeld = false;
    AddonSfx.instance.play('pick', gain: 0.9);
    state.question.value = rounds[qi];
  }

  /// Dipanggil kartu soal Flutter setelah siswa memilih.
  void answer(bool correct) {
    final int? cell = _askingCell;
    _askingCell = null;
    state.question.value = null;
    if (cell == null) return;
    _lv.tiles[cell] = correct ? PTile.usedGood : PTile.usedBad;
    final double cx = cell % _lv.w + 0.5, cy = (cell ~/ _lv.w).toDouble();
    if (correct) {
      hit(sfx: false);
      AddonSfx.instance.play('coin', gain: 0.9);
      state.coins.value += 3;
      _pops.add(_Pop(cx, cy - 0.6, true));
    } else {
      // salah: tanpa bonus, nyawa tidak berkurang (kesepakatan desain)
      AddonSfx.instance.play('bump', gain: 0.75);
      _pops.add(_Pop(cx, cy - 0.6, false));
    }
  }

  // ------------------------------------------------------------------ logika
  @override
  void tick(double dt) {
    if (asking || _won) return;
    for (final _Pop p in _pops) {
      p.life -= dt;
    }
    _pops.removeWhere((p) => p.life <= 0);
    if (_invuln > 0) _invuln -= dt;

    // horizontal
    final double target = _move * _run;
    if (_vx < target) {
      _vx = math.min(target, _vx + _accel * dt);
    } else if (_vx > target) {
      _vx = math.max(target, _vx - _accel * dt);
    }
    // lompat (coyote time + buffer + tinggi lompatan tergantung lama tekan)
    _coyote = _onGround ? 0.1 : _coyote - dt;
    if (_jumpBuf > 0) _jumpBuf -= dt;
    if (_jumpBuf > 0 && _coyote > 0) {
      _vy = -_jumpV;
      _jumpBuf = 0;
      _coyote = 0;
      _jumpT = 0;
      AddonSfx.instance.play('jump', gain: 0.85);
    }
    _jumpT += dt;
    // lepas tombol = lompatan lebih rendah, tapi minimal 0,12 dtk (ketukan singkat di HP tetap menjangkau blok "?")
    if (!_jumpHeld && _jumpT > 0.12 && _vy < -9) _vy = -9;
    _vy = math.min(_maxFall, _vy + _gravity * dt);

    _moveX(_vx * dt);
    final bool wasOnGround = _onGround;
    final double prevVy = _vy;
    _moveY(_vy * dt);
    if (_onGround && !wasOnGround && prevVy > 5.5) {
      AddonSfx.instance.play('land', gain: (prevVy / _maxFall).clamp(0.45, 0.85));
    }
    if (_onGround && _vx.abs() > 1.2) {
      final double prevPh = _stepPh;
      _stepPh += _vx.abs() * dt * 0.62;
      if (_stepPh.floor() != prevPh.floor()) {
        AddonSfx.instance.play('step', gain: 0.45, minGapMs: 120);
      }
    }
    if (!running || asking) return;

    // jatuh ke jurang
    if (_y > _lv.h + 1) {
      _hurt();
      return;
    }
    // duri (separuh bawah ubin)
    final int x0 = _x.floor(), x1 = (_x + _pw - 0.01).floor();
    final int y0 = _y.floor(), y1 = (_y + _ph - 0.01).floor();
    for (int ty = y0; ty <= y1; ty++) {
      for (int tx = x0; tx <= x1; tx++) {
        if (_lv.at(tx, ty) == PTile.spike && _y + _ph > ty + 0.45) {
          _hurt();
          return;
        }
      }
    }
    // koin
    for (final PCoin c in _lv.coins) {
      if (!c.taken && (c.x - (_x + _pw / 2)).abs() < 0.6 && (c.y - (_y + _ph / 2)).abs() < 0.7) {
        c.taken = true;
        state.coins.value++;
        AddonSfx.instance.play('coin', gain: 0.85);
      }
    }
    // musuh
    for (final PEnemy e in _lv.enemies) {
      if (!e.alive) continue;
      _moveEnemy(e, dt);
      final bool overlap = _x < e.x + 0.8 && _x + _pw > e.x && _y < e.y + 0.8 && _y + _ph > e.y;
      if (!overlap) continue;
      if (_vy > 0 && (_y + _ph) - e.y < 0.45) {
        e.alive = false;
        _vy = -10;
        state.coins.value++;
        _pops.add(_Pop(e.x + 0.4, e.y, true));
        AddonSfx.instance.play('stomp', gain: 0.95);
      } else {
        _hurt();
        return;
      }
    }
    // titik cek & finis
    for (final double c in _lv.checkpoints) {
      if (_x >= c && c > _respawnX) {
        _respawnX = c;
        AddonSfx.instance.play('sparkle', gain: 0.85);
      }
    }
    if (_x + _pw / 2 >= _lv.goalX) {
      _won = true;
      if (_qOf.isEmpty) hit(sfx: false);
      AddonSfx.instance.play('chest', gain: 0.95);
      end();
      return;
    }
    // kamera halus
    final double cx = (_x * _t - gw * 0.4).clamp(0.0, math.max(0.0, _lv.w * _t - gw)).toDouble();
    _camX += (cx - _camX) * math.min(1, dt * 8);
    final double worldH = _lv.h * _t;
    final double cy = worldH <= gh ? worldH - gh : (_y * _t - gh * 0.55).clamp(0.0, worldH - gh).toDouble();
    _camY += (cy - _camY) * math.min(1, dt * 6);
  }

  void _hurt() {
    if (_invuln > 0 && _y <= _lv.h + 1) return;
    AddonSfx.instance.play('hit', gain: 0.85);
    miss();
    if (running) _respawn();
  }

  void _moveX(double dx) {
    _x += dx;
    final int y0 = _y.floor(), y1 = (_y + _ph - 0.01).floor();
    if (dx > 0) {
      final int col = (_x + _pw).floor();
      for (int ty = y0; ty <= y1; ty++) {
        if (_lv.solidAt(col, ty)) {
          _x = col - _pw - 0.001;
          _vx = 0;
          break;
        }
      }
    } else if (dx < 0) {
      final int col = _x.floor();
      for (int ty = y0; ty <= y1; ty++) {
        if (_lv.solidAt(col, ty)) {
          _x = col + 1.001;
          _vx = 0;
          break;
        }
      }
    }
  }

  void _moveY(double dy) {
    _y += dy;
    _onGround = false;
    final int x0 = _x.floor(), x1 = (_x + _pw - 0.01).floor();
    if (dy > 0) {
      final int row = (_y + _ph).floor();
      for (int tx = x0; tx <= x1; tx++) {
        if (_lv.solidAt(tx, row) && row >= 0) {
          _y = row - _ph;
          _vy = 0;
          _onGround = true;
          return;
        }
      }
    } else if (dy < 0) {
      final int row = _y.floor();
      if (row < 0) return;
      // kolom tengah lebih dulu (rasa "menyundul" yang pas)
      final int mid = (_x + _pw / 2).floor();
      for (final int tx in <int>{mid, x0, x1}) {
        if (_lv.solidAt(tx, row)) {
          _y = row + 1.0;
          _vy = 0;
          final int cell = row * _lv.w + tx;
          if (tx >= 0 && tx < _lv.w && _lv.tiles[cell] == PTile.question) {
            _ask(cell);
          } else {
            AddonSfx.instance.play('bump', gain: 0.75, minGapMs: 90);
          }
          return;
        }
      }
    }
  }

  void _moveEnemy(PEnemy e, double dt) {
    final double nx = e.x + e.vx * dt;
    final int front = e.vx > 0 ? (nx + 0.8).floor() : nx.floor();
    final int row = (e.y + 0.4).floor(), below = (e.y + 0.8 + 0.05).floor();
    if (_lv.solidAt(front, row) || !_lv.solidAt(front, below)) {
      e.vx = -e.vx;
    } else {
      e.x = nx;
    }
  }

  // ------------------------------------------------------------------ gambar
  @override
  void renderScene(Canvas c) {
    final double t = _t;
    // latar bukit sederhana (parallax), bila tidak ada sprite latar
    if (sprites['background'] == null) {
      final Paint hill = ArcadeGame.fillOf(EnFx.surface2.withOpacity(0.7));
      for (int i = -1; i < 6; i++) {
        final double hx = i * gw * 0.42 - (_camX * 0.25) % (gw * 0.42);
        c.drawCircle(Offset(hx + gw * 0.2, gh * 0.95), gw * 0.24, hill);
      }
    }
    c.save();
    c.translate(-_camX.roundToDouble(), -_camY.roundToDouble());

    // ubin statis per potongan
    final int c0 = (_camX / t).floor() ~/ _chunkCols, c1 = ((_camX + gw) / t).floor() ~/ _chunkCols;
    for (int k = c0; k <= c1; k++) {
      ui.Picture? p = _chunks[k];
      if (p == null) {
        p = _recordChunk(k);
        if (p != null) _chunks[k] = p;
      }
      if (p != null) c.drawPicture(p);
    }
    // blok soal (dinamis)
    for (final int cell in _lv.questionCells) {
      final int kind = _lv.tiles[cell];
      if (kind != PTile.question && kind != PTile.usedGood && kind != PTile.usedBad) continue;
      final Rect r = Rect.fromLTWH((cell % _lv.w) * t, (cell ~/ _lv.w) * t, t, t);
      if (r.right < _camX || r.left > _camX + gw) continue;
      _drawBlock(c, r, kind);
    }
    // koin
    for (final PCoin k in _lv.coins) {
      if (k.taken) continue;
      final Offset p = Offset(k.x * t, k.y * t);
      if (p.dx < _camX - t || p.dx > _camX + gw + t) continue;
      final Rect r = Rect.fromCenter(center: p, width: t * 0.6 * math.cos(this.t * 4 + k.x).abs().clamp(0.25, 1.0), height: t * 0.6);
      if (!paintSprite(c, 'coin', r)) {
        c.drawOval(r, ArcadeGame.fillOf(const Color(0xFFEAB308)));
        c.drawOval(r.deflate(r.width * 0.22), ArcadeGame.fillOf(const Color(0xFFFDE047)));
      }
    }
    // musuh
    for (final PEnemy e in _lv.enemies) {
      if (!e.alive) continue;
      final Rect r = Rect.fromLTWH(e.x * t, e.y * t, 0.8 * t, 0.8 * t);
      if (r.right < _camX || r.left > _camX + gw) continue;
      if (!_spriteFlip(c, 'enemy', r, e.vx > 0)) {
        c.drawRRect(RRect.fromRectAndCorners(r, topLeft: Radius.circular(t * 0.4), topRight: Radius.circular(t * 0.4), bottomLeft: Radius.circular(t * 0.1), bottomRight: Radius.circular(t * 0.1)), ArcadeGame.fillOf(const Color(0xFFE11D48)));
        final double ex = e.vx > 0 ? 0.08 : -0.08;
        c.drawCircle(r.center + Offset((-0.14 + ex) * t, -0.08 * t), t * 0.07, ArcadeGame.fillOf(Colors.white));
        c.drawCircle(r.center + Offset((0.14 + ex) * t, -0.08 * t), t * 0.07, ArcadeGame.fillOf(Colors.white));
      }
    }
    // bendera finis & titik cek
    _flag(c, _lv.goalX, accent, tall: true);
    for (final double cp in _lv.checkpoints) {
      _flag(c, cp, cp <= _respawnX ? EnFx.teal : EnFx.sub, tall: false);
    }
    // pemain (berkedip saat kebal)
    if (_invuln <= 0 || ((_invuln * 10).floor() % 2 == 0)) _drawPlayer(c);
    // efek kecil
    for (final _Pop p in _pops) {
      final double k = 1 - p.life / 0.6;
      text.paintIn(
        c,
        p.good ? '+1' : '✕',
        Rect.fromCenter(center: Offset(p.x * t, (p.y - k * 0.8) * t), width: t * 2, height: t),
        t * 0.5,
        (p.good ? EnFx.good : EnFx.bad).withOpacity(1 - k),
        weight: FontWeight.w800,
        maxLines: 1,
      );
    }
    c.restore();
  }

  void _flag(Canvas c, double x, Color col, {required bool tall}) {
    final double t = _t;
    int ground = _lv.h - 1;
    final int cx = x.floor().clamp(0, _lv.w - 1);
    for (int y = 0; y < _lv.h; y++) {
      if (_lv.solidAt(cx, y)) {
        ground = y;
        break;
      }
    }
    final double px = (x + 0.5) * t, py = ground * t;
    if (px < _camX - t * 2 || px > _camX + gw + t * 2) return;
    final double hgt = (tall ? 5.5 : 2.2) * t;
    c.drawRect(Rect.fromLTWH(px - 2, py - hgt, 4, hgt), ArcadeGame.fillOf(EnFx.sub));
    final Path f = Path()
      ..moveTo(px + 2, py - hgt)
      ..lineTo(px + 2 + t * (tall ? 1.3 : 0.8), py - hgt + t * (tall ? 0.45 : 0.3))
      ..lineTo(px + 2, py - hgt + t * (tall ? 0.9 : 0.6))
      ..close();
    c.drawPath(f, ArcadeGame.fillOf(col));
  }

  void _drawBlock(Canvas c, Rect r, int kind) {
    final Rect b = r.deflate(1.5);
    final Color col = switch (kind) {
      PTile.question => const Color(0xFFEAB308),
      PTile.usedGood => accent,
      _ => EnFx.sub.withOpacity(0.45),
    };
    c.drawRRect(RRect.fromRectAndRadius(b, Radius.circular(_t * 0.18)), ArcadeGame.fillOf(col));
    final String mark = kind == PTile.question ? '?' : (kind == PTile.usedGood ? '✓' : '');
    if (mark.isNotEmpty) {
      final double bob = kind == PTile.question ? math.sin(t * 5) * 1.5 : 0;
      text.paintIn(c, mark, b.translate(0, bob), _t * 0.6, EnFx.onGrad, weight: FontWeight.w800, maxLines: 1);
    }
  }

  bool _spriteFlip(Canvas c, String name, Rect r, bool flip) {
    final ui.Image? img = sprites[name];
    if (img == null) return false;
    _drawFrame(c, img, r, 0, flip);
    return true;
  }

  /// Gambar satu frame dari strip horizontal (frame persegi).
  void _drawFrame(Canvas c, ui.Image img, Rect dst, int frame, bool flip) {
    final int n = math.max(1, (img.width / img.height).round());
    final double fw = img.width / n;
    final Rect src = Rect.fromLTWH((frame % n) * fw, 0, fw, img.height.toDouble());
    if (flip) {
      c.save();
      c.translate(dst.center.dx, 0);
      c.scale(-1, 1);
      c.translate(-dst.center.dx, 0);
    }
    c.drawImageRect(img, src, dst, Paint()..filterQuality = FilterQuality.low);
    if (flip) c.restore();
  }

  void _drawPlayer(Canvas c) {
    final double t = _t;
    final Rect r = Rect.fromLTWH(_x * t, _y * t, _pw * t, _ph * t);
    final ui.Image? img = sprites['player'];
    if (img != null) {
      final int n = math.max(1, (img.width / img.height).round());
      final int frame = !_onGround ? n - 1 : (_vx.abs() > 0.5 && n > 2 ? 1 + ((this.t * 10).floor() % (n - 2)) : 0);
      _drawFrame(c, img, Rect.fromCenter(center: r.center, width: r.height * 1.1, height: r.height * 1.1), frame, _faceLeft);
      return;
    }
    final double squash = _onGround ? 0 : 0.06;
    final Rect body = Rect.fromLTRB(r.left + squash * t, r.top - squash * t, r.right - squash * t, r.bottom);
    c.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(t * 0.22)), ArcadeGame.fillOf(accent));
    final double dir = _faceLeft ? -1 : 1;
    final Offset eye = Offset(body.center.dx + dir * t * 0.12, body.top + t * 0.3);
    c.drawCircle(eye, t * 0.08, ArcadeGame.fillOf(EnFx.onGrad));
    c.drawCircle(eye + Offset(-dir * t * 0.2, 0), t * 0.08, ArcadeGame.fillOf(EnFx.onGrad));
  }

  /// Rekam ubin statis satu potongan (16 kolom) menjadi ui.Picture.
  ui.Picture? _recordChunk(int k) {
    final int x0 = k * _chunkCols, x1 = math.min(_lv.w, x0 + _chunkCols);
    if (x0 >= _lv.w || x1 <= 0) return null;
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Canvas c = Canvas(rec);
    final double t = _t;
    final ui.Image? sheet = sprites['tiles'];
    final PTileset? ts = _lv.tileset;
    if (_lv.isTiled && sheet != null && ts != null) {
      final Paint p = Paint()..filterQuality = FilterQuality.low;
      for (final PTiledLayer l in _lv.layers) {
        for (int y = 0; y < _lv.h; y++) {
          for (int x = x0; x < x1; x++) {
            final int gid = l.gids[y * _lv.w + x];
            if (gid < ts.firstGid) continue;
            final int id = gid - ts.firstGid;
            final double sx = (ts.margin + (id % ts.columns) * (ts.tileW + ts.spacing)).toDouble();
            final double sy = (ts.margin + (id ~/ ts.columns) * (ts.tileH + ts.spacing)).toDouble();
            c.drawImageRect(sheet, Rect.fromLTWH(sx, sy, ts.tileW.toDouble(), ts.tileH.toDouble()), Rect.fromLTWH(x * t, y * t, t + 0.5, t + 0.5), p);
          }
        }
      }
    } else {
      final Color body = EnFx.dark ? const Color(0xFF3A2A20) : const Color(0xFFD6B48C);
      final Color grass = EnFx.teal;
      final Color brick = EnFx.dark ? const Color(0xFF9A3412) : const Color(0xFFC2410C);
      final Paint line = Paint()
        ..color = Colors.black.withOpacity(0.18)
        ..strokeWidth = 1.2;
      for (int y = 0; y < _lv.h; y++) {
        for (int x = x0; x < x1; x++) {
          final int kind = _lv.at(x, y);
          final Rect r = Rect.fromLTWH(x * t, y * t, t + 0.5, t + 0.5);
          switch (kind) {
            case PTile.ground:
              c.drawRect(r, ArcadeGame.fillOf(body));
              if (!_lv.solidAt(x, y - 1)) c.drawRect(Rect.fromLTWH(r.left, r.top, r.width, t * 0.24), ArcadeGame.fillOf(grass));
            case PTile.brick:
            case PTile.platform:
              final Rect b = kind == PTile.platform ? Rect.fromLTWH(r.left, r.top, r.width, t * 0.45) : r;
              c.drawRect(b, ArcadeGame.fillOf(brick));
              c.drawLine(Offset(b.left, b.top + b.height / 2), Offset(b.right, b.top + b.height / 2), line);
              c.drawLine(Offset(b.left + b.width / 2, b.top), Offset(b.left + b.width / 2, b.top + b.height / 2), line);
            case PTile.spike:
              final Path sp = Path();
              for (int i = 0; i < 3; i++) {
                final double sx = r.left + i * t / 3;
                sp
                  ..moveTo(sx, r.bottom)
                  ..lineTo(sx + t / 6, r.top + t * 0.4)
                  ..lineTo(sx + t / 3, r.bottom);
              }
              c.drawPath(sp, ArcadeGame.fillOf(EnFx.bad));
          }
        }
      }
    }
    // duri dari objek Tiled tetap tampak walau tileset tidak menggambarnya
    if (_lv.isTiled) {
      for (int y = 0; y < _lv.h; y++) {
        for (int x = x0; x < x1; x++) {
          if (_lv.at(x, y) != PTile.spike) continue;
          final Rect r = Rect.fromLTWH(x * t, y * t, t, t);
          final Path sp = Path()
            ..moveTo(r.left, r.bottom)
            ..lineTo(r.center.dx, r.top + t * 0.4)
            ..lineTo(r.right, r.bottom)
            ..close();
          c.drawPath(sp, ArcadeGame.fillOf(EnFx.bad.withOpacity(0.85)));
        }
      }
    }
    return rec.endRecording();
  }

  @override
  void onRemove() {
    for (final ui.Picture p in _chunks.values) {
      p.dispose();
    }
    _chunks.clear();
    super.onRemove();
  }
}

class _Pop {
  final double x, y;
  final bool good;
  double life = 0.6;
  _Pop(this.x, this.y, this.good);
}
