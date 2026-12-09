// ============================================================================
// ARCADE — 5 TEMPLATE
//   runner       Lari & Jawab        geser ke jalur jawaban benar
//   shooter      Tembak Jawaban      ketuk jawaban yang jatuh
//   catcher      Keranjang Jawaban   geser keranjang menangkap yang sesuai
//   maze         Labirin Soal        jalan ke pintu jawaban benar
//   balloon_pop  Letus Balon         letuskan balon yang cocok
// Semua digambar datar (Canvas) — sprite paket opsional: "player", "item".
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import '../../../services/addon_sfx.dart';
import '../../labs/wb/modules/whiteboard/widgets/english_fx.dart';
import 'arcade_core.dart';
import 'platformer_game.dart';
import 'explorer3d_game.dart';
import 'runner3d_game.dart';

typedef ArcadeFactory = ArcadeGame Function({required List<ArcadeRound> allRounds, required ArcadeRules rules, required ArcadeState state, required Color accent, Map<String, ui.Image> sprites, Map<String, dynamic> data});

class ArcadeTemplates {
  static final Map<String, ArcadeFactory> factories = {
    'runner': RunnerGame.new,
    'shooter': ShooterGame.new,
    'catcher': CatcherGame.new,
    'maze': MazeGame.new,
    'balloon_pop': BalloonGame.new,
    'platformer': PlatformerGame.new,
    'runner3d': Runner3DGame.new,
    'explorer3d': Explorer3DGame.new,
  };

  /// Petunjuk singkat di layar "Siap?".
  static const Map<String, String> howTo = {
    'explorer3d': 'Jelajahi tiap area dengan joystick (WASD). Dekati papan benda lalu tekan ambil (E). Selesaikan misi, buka peti soal untuk mendapat kunci gerbang, dan lompati penjaga.',
    'runner3d': 'Lari di jalan setapak hutan dan masuki gerbang berisi jawaban yang benar. Kumpulkan kristal, lompati tong, peti, dan batu.',
    'runner': 'Baca soal, lalu pindah jalur (geser atau tombol ◀ ▶) ke gerbang berisi jawaban yang benar sebelum gerbang sampai.',
    'shooter': 'Jawaban berjatuhan. Ketuk jawaban yang benar untuk menembaknya. Jangan biarkan jawaban benar lolos!',
    'catcher': 'Geser keranjang (atau tombol ◀ ▶) ke kiri–kanan. Tangkap hanya benda yang sesuai perintah.',
    'maze': 'Geser layar atau pakai tombol arah. Jalan ke pintu huruf yang jawabannya benar.',
    'balloon_pop': 'Balon beterbangan. Ketuk balon yang cocok dengan soal atau kata yang diucapkan.',
    'platformer': 'Tahan ◀ ▶ untuk berjalan, tekan tombol lompat. Sundul blok "?" dari bawah untuk menjawab soal, injak musuh, hindari duri dan jurang, lalu capai bendera.',
  };

  /// Template yang butuh tombol arah di layar.
  static const Set<String> usesPad = {'maze'};
}

// ============================================================================
// RUNNER — 3 jalur, gerbang jawaban datang dari atas
// ============================================================================
class RunnerGame extends ArcadeGame {
  RunnerGame({required super.allRounds, required super.rules, required super.state, required super.accent, super.sprites, super.data});

  int _lane = 1;
  double _px = 0; // posisi x pemain (animasi)
  double _gateY = 0;
  double _scroll = 0;
  double _cool = 0; // jeda setelah gerbang lewat
  bool _resolved = false;
  int? _hitLane;
  List<ArcadeOption?> _doors = const [null, null, null];

  double get _laneW => gw / 3;
  double _laneX(int i) => _laneW * (i + 0.5);
  double get _playerY => gh * 0.84;
  double get _gateH => (gh * 0.17).clamp(64.0, 112.0).toDouble();
  double get _speed => gh * 0.20 * speedMul;

  @override
  void reset() {
    _lane = 1;
    _px = gw / 2;
  }

  @override
  void startRound(ArcadeRound r) {
    countAttempt();
    final List<ArcadeOption> o = r.options.take(3).toList();
    final List<int> lanes = [0, 1, 2]..shuffle(rnd);
    final List<ArcadeOption?> d = [null, null, null];
    for (int i = 0; i < o.length; i++) {
      d[lanes[i]] = o[i];
    }
    _doors = d;
    _gateY = -_gateH;
    _resolved = false;
    _hitLane = null;
    _cool = 0;
  }

  @override
  void tick(double dt) {
    final double v = _speed;
    _scroll = (_scroll + v * dt) % 48;
    _px += (_laneX(_lane) - _px) * math.min(1, dt * 14);
    _gateY += v * dt;
    if (!_resolved && _gateY + _gateH >= _playerY - 18) {
      _resolved = true;
      _hitLane = _lane;
      final ArcadeOption? o = _doors[_lane];
      if (o != null && o.correct) {
        hit();
      } else {
        miss();
      }
      _cool = 0.55;
    }
    if (_resolved && running) {
      _cool -= dt;
      if (_cool <= 0) nextRound();
    }
  }

  @override
  void onSwipe(AxisDirection d) {
    final int prev = _lane;
    if (d == AxisDirection.left) _lane = math.max(0, _lane - 1);
    if (d == AxisDirection.right) _lane = math.min(2, _lane + 1);
    if (_lane != prev) AddonSfx.instance.play('swish', gain: 0.65);
  }

  @override
  void onTapAt(Offset p) {
    final int next = (p.dx / _laneW).floor().clamp(0, 2);
    if (next != _lane) {
      _lane = next;
      AddonSfx.instance.play('swish', gain: 0.65);
    }
  }

  @override
  void onDragTo(Offset p) {}

  @override
  void renderScene(Canvas c) {
    // jalan & garis jalur bergerak
    final Paint dash = Paint()
      ..color = EnFx.line
      ..strokeWidth = 3;
    for (int l = 1; l < 3; l++) {
      final double x = _laneW * l;
      for (double y = -48 + _scroll; y < gh; y += 48) {
        c.drawLine(Offset(x, y), Offset(x, y + 22), dash);
      }
    }
    // gerbang
    for (int i = 0; i < 3; i++) {
      final Rect r = Rect.fromLTWH(_laneW * i + 6, _gateY, _laneW - 12, _gateH);
      final ArcadeOption? o = _doors[i];
      Color fillC = o == null ? EnFx.surface2 : EnFx.surface;
      if (_resolved && o != null && o.correct) fillC = EnFx.good.withOpacity(0.28);
      if (_resolved && _hitLane == i && !(o?.correct ?? false)) fillC = EnFx.bad.withOpacity(0.28);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(14)), ArcadeGame.fillOf(fillC));
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left, r.top, r.width, 5), const Radius.circular(3)), ArcadeGame.fillOf(accent.withOpacity(0.7)));
      if (o != null) {
        paintOption(c, o, r.deflate(4), fontSize: 15);
      } else {
        text.paintIn(c, '✕', r, 22, EnFx.sub);
      }
    }
    // pemain
    final double bob = math.sin(t * 12) * 2.5;
    final Rect pr = Rect.fromCenter(center: Offset(_px, _playerY + bob), width: 46, height: 46);
    if (!paintSprite(c, 'player', pr)) {
      c.drawCircle(pr.center, 21, ArcadeGame.fillOf(accent));
      c.drawCircle(pr.center + const Offset(-7, -4), 3.2, ArcadeGame.fillOf(EnFx.onGrad));
      c.drawCircle(pr.center + const Offset(7, -4), 3.2, ArcadeGame.fillOf(EnFx.onGrad));
      c.drawCircle(Offset(_px, _playerY + 26), 5, ArcadeGame.fillOf(EnFx.line));
    }
  }
}

// ============================================================================
// SHOOTER — jawaban jatuh, ketuk untuk menembak
// ============================================================================
class _Rock {
  ArcadeOption o;
  Rect r;
  double vy;
  bool alive = true;
  _Rock(this.o, this.r, this.vy);
}

class _Boom {
  Offset p;
  double life;
  bool good;
  _Boom(this.p, this.good) : life = 0.35;
}

class ShooterGame extends ArcadeGame {
  ShooterGame({required super.allRounds, required super.rules, required super.state, required super.accent, super.sprites, super.data});

  final List<_Rock> _rocks = <_Rock>[];
  final List<_Boom> _booms = <_Boom>[];
  final List<Offset> _stars = <Offset>[];
  double _shipX = 0;
  double _starY = 0;
  _Rock? _target;
  Offset? _bullet;
  double _cool = -1;

  double get _shipY => gh - 42;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _stars
      ..clear()
      ..addAll(List<Offset>.generate(26, (_) => Offset(rnd.nextDouble() * size.x, rnd.nextDouble() * size.y)));
  }

  @override
  void reset() {
    _rocks.clear();
    _booms.clear();
    _shipX = gw / 2;
    _bullet = null;
    _target = null;
  }

  @override
  void startRound(ArcadeRound r) {
    countAttempt();
    _rocks.clear();
    _bullet = null;
    _target = null;
    _cool = -1;
    final int n = r.options.length;
    final double slot = gw / n;
    final List<int> order = List<int>.generate(n, (i) => i)..shuffle(rnd);
    for (int i = 0; i < n; i++) {
      final double w = math.min(slot - 10, 170);
      final double h = r.options[i].hasPicture ? 64 : 58;
      final double x = slot * order[i] + (slot - w) / 2;
      _rocks.add(_Rock(r.options[i], Rect.fromLTWH(x, -h - i * 46.0, w, h), gh * (0.075 + rnd.nextDouble() * 0.02) * speedMul));
    }
  }

  @override
  void tick(double dt) {
    _starY = (_starY + dt * 30) % gh;
    for (final _Boom b in _booms) {
      b.life -= dt;
    }
    _booms.removeWhere((b) => b.life <= 0);
    if (_cool > 0) {
      _cool -= dt;
      if (_cool <= 0) nextRound();
      return;
    }
    for (final _Rock k in _rocks) {
      if (!k.alive) continue;
      k.r = k.r.shift(Offset(0, k.vy * dt));
      if (k.r.bottom >= _shipY - 14) {
        k.alive = false;
        if (k.o.correct) {
          _booms.add(_Boom(k.r.center, false));
          miss();
          if (running) _cool = 0.5;
          return;
        }
      }
    }
    // peluru
    final _Rock? tg = _target;
    final Offset? b = _bullet;
    if (tg != null && b != null) {
      final Offset to = tg.r.center - b;
      final double d = to.distance;
      final double stepLen = 1100 * dt;
      if (d <= stepLen || !tg.alive) {
        _bullet = null;
        _target = null;
        if (tg.alive) {
          tg.alive = false;
          _booms.add(_Boom(tg.r.center, tg.o.correct));
          if (tg.o.correct) {
            hit();
            for (final _Rock k in _rocks) {
              k.alive = false;
            }
            _cool = 0.45;
          } else {
            miss();
          }
        }
      } else {
        _bullet = b + to / d * stepLen;
      }
    }
    if (_cool < 0 && _rocks.every((k) => !k.alive) && running) _cool = 0.2;
  }

  @override
  void onTapAt(Offset p) {
    if (_bullet != null || _cool > 0) return;
    for (final _Rock k in _rocks) {
      if (k.alive && k.r.inflate(12).contains(p)) {
        _shipX = k.r.center.dx.clamp(24, gw - 24).toDouble();
        _target = k;
        _bullet = Offset(_shipX, _shipY - 20);
        AddonSfx.instance.play('shoot', gain: 0.7);
        return;
      }
    }
  }

  @override
  void onDragTo(Offset p) => _shipX = p.dx.clamp(24, gw - 24).toDouble();

  @override
  void renderScene(Canvas c) {
    final Paint sp = ArcadeGame.fillOf(EnFx.sub.withOpacity(0.35));
    for (final Offset s in _stars) {
      c.drawCircle(Offset(s.dx, (s.dy + _starY) % gh), 1.4, sp);
    }
    for (final _Rock k in _rocks) {
      if (!k.alive) continue;
      c.drawRRect(RRect.fromRectAndRadius(k.r, const Radius.circular(16)), ArcadeGame.fillOf(EnFx.surface));
      if (!paintSprite(c, 'item', Rect.fromCenter(center: k.r.topCenter, width: 22, height: 22))) {
        c.drawCircle(k.r.topCenter + const Offset(0, 2), 4, ArcadeGame.fillOf(accent.withOpacity(0.6)));
      }
      paintOption(c, k.o, k.r.deflate(2), fontSize: 14.5);
    }
    final Offset? b = _bullet;
    if (b != null) c.drawCircle(b, 5, ArcadeGame.fillOf(accent));
    for (final _Boom m in _booms) {
      final double k = 1 - m.life / 0.35;
      c.drawCircle(
        m.p,
        16 + k * 34,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * (1 - k) + 1
          ..color = (m.good ? EnFx.good : EnFx.bad).withOpacity(1 - k),
      );
    }
    // pesawat
    final Rect sr = Rect.fromCenter(center: Offset(_shipX, _shipY), width: 48, height: 48);
    if (!paintSprite(c, 'player', sr)) {
      final Path ship = Path()
        ..moveTo(_shipX, _shipY - 22)
        ..lineTo(_shipX + 20, _shipY + 16)
        ..lineTo(_shipX, _shipY + 8)
        ..lineTo(_shipX - 20, _shipY + 16)
        ..close();
      c.drawPath(ship, ArcadeGame.fillOf(accent));
    }
  }
}

// ============================================================================
// CATCHER — keranjang menangkap benda yang sesuai
// ============================================================================
class _Drop {
  ArcadeOption o;
  Offset p;
  double vy;
  bool alive = true;
  _Drop(this.o, this.p, this.vy);
}

class CatcherGame extends ArcadeGame {
  CatcherGame({required super.allRounds, required super.rules, required super.state, required super.accent, super.sprites, super.data});

  final List<_Drop> _drops = <_Drop>[];
  double _bx = 0;
  double _spawnIn = 0;
  int _spawned = 0;

  double get _bw => (gw * 0.26).clamp(84.0, 150.0).toDouble();
  double get _by => gh - 54;
  static const double _item = 58;

  @override
  void reset() {
    _drops.clear();
    _bx = gw / 2;
  }

  @override
  void startRound(ArcadeRound r) {
    _drops.clear();
    _spawned = 0;
    _spawnIn = 0.6;
  }

  @override
  void tick(double dt) {
    final ArcadeRound? r = round;
    if (r == null) return;
    _spawnIn -= dt;
    if (_spawnIn <= 0 && _spawned < rules.items) {
      _spawned++;
      final bool good = rnd.nextDouble() < 0.5;
      final List<ArcadeOption> pool = good ? r.rights : r.wrongs;
      final ArcadeOption o = pool[rnd.nextInt(pool.length)];
      if (o.correct) countAttempt();
      _drops.add(_Drop(o, Offset(_item / 2 + 6 + rnd.nextDouble() * (gw - _item - 12), -_item), gh * (0.16 + rnd.nextDouble() * 0.05) * speedMul));
      _spawnIn = (1.15 / speedMul).clamp(0.55, 1.4).toDouble();
    }
    final Rect basket = Rect.fromCenter(center: Offset(_bx, _by), width: _bw, height: 40);
    for (final _Drop d in _drops) {
      if (!d.alive) continue;
      d.p = d.p.translate(0, d.vy * dt);
      final Rect ir = Rect.fromCenter(center: d.p, width: _item * 0.8, height: _item * 0.8);
      if (ir.overlaps(basket.translate(0, -8)) && d.p.dy < _by) {
        d.alive = false;
        if (d.o.correct) {
          hit();
        } else {
          miss();
          if (!running) return;
        }
      } else if (d.p.dy > gh + _item) {
        d.alive = false;
      }
    }
    _drops.removeWhere((d) => !d.alive);
    if (_spawned >= rules.items && _drops.isEmpty) {
      // ronde (kategori) berikutnya; bila habis, ulang dari awal sampai waktu habis
      if (roundIx + 1 >= rounds.length && rules.timeLimit > 0) {
        roundIx = -1;
      }
      nextRound();
    }
  }

  @override
  void onDragTo(Offset p) => _bx = p.dx.clamp(_bw / 2, gw - _bw / 2).toDouble();

  @override
  void onTapAt(Offset p) => onDragTo(p);

  /// Tombol ◀ ▶ / keyboard: geser keranjang per langkah.
  @override
  void onSwipe(AxisDirection d) {
    if (d == AxisDirection.left) onDragTo(Offset(_bx - gw * 0.22, 0));
    if (d == AxisDirection.right) onDragTo(Offset(_bx + gw * 0.22, 0));
  }

  @override
  void renderScene(Canvas c) {
    for (final _Drop d in _drops) {
      final Rect r = Rect.fromCenter(center: d.p, width: _item, height: _item);
      if (d.o.hasPicture) {
        paintOption(c, d.o, r);
      } else {
        final TextPainter tp = text.get(d.o.label, 140, 14, EnFx.ink, maxLines: 2);
        final Rect box = Rect.fromCenter(center: d.p, width: tp.width + 20, height: tp.height + 14);
        c.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(12)), ArcadeGame.fillOf(EnFx.surface));
        tp.paint(c, Offset(box.center.dx - tp.width / 2, box.center.dy - tp.height / 2));
      }
    }
    final Rect b = Rect.fromCenter(center: Offset(_bx, _by), width: _bw, height: 40);
    if (!paintSprite(c, 'player', b.inflate(10))) {
      final Path basket = Path()
        ..moveTo(b.left, b.top)
        ..lineTo(b.right, b.top)
        ..lineTo(b.right - 12, b.bottom)
        ..lineTo(b.left + 12, b.bottom)
        ..close();
      c.drawPath(basket, ArcadeGame.fillOf(accent));
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(b.left - 4, b.top - 5, b.width + 8, 8), const Radius.circular(4)), ArcadeGame.fillOf(EnFx.cyanInk));
    }
  }
}

// ============================================================================
// MAZE — labirin acak, pintu berhuruf A–D
// ============================================================================
class MazeGame extends ArcadeGame {
  MazeGame({required super.allRounds, required super.rules, required super.state, required super.accent, super.sprites, super.data});

  static const int _n = 1, _e = 2, _s = 4, _w = 8;
  static const List<String> _letters = ['A', 'B', 'C', 'D'];
  static const List<Color> _doorColors = [Color(0xFFF97316), Color(0xFF14B8A6), Color(0xFFEC4899), Color(0xFFEAB308)];

  int _cols = 7, _rows = 9;
  double _cell = 40;
  Offset _origin = Offset.zero;
  List<int> _walls = const [];
  Path _wallPath = Path();
  final Map<int, int> _doors = <int, int>{}; // sel → indeks pilihan
  int _pos = 0;
  Offset _drawPos = Offset.zero;
  AxisDirection? _queued;
  double _moveCool = 0;
  double _cool = -1;

  Offset _cellCenter(int i) => _origin + Offset((i % _cols + 0.5) * _cell, (i ~/ _cols + 0.5) * _cell);

  @override
  void reset() {}

  void _layout() {
    _cols = gw > gh ? 11 : 7;
    _cell = gw / _cols;
    _rows = (gh / _cell).floor().clamp(5, 15);
    if (_rows * _cell > gh) _cell = gh / _rows;
    _origin = Offset((gw - _cols * _cell) / 2, (gh - _rows * _cell) / 2);
  }

  @override
  void startRound(ArcadeRound r) {
    countAttempt();
    _layout();
    _generate();
    _pos = (_rows ~/ 2) * _cols + _cols ~/ 2;
    _drawPos = _cellCenter(_pos);
    _queued = null;
    _cool = -1;
    // pintu: sel terjauh, berjauhan satu sama lain
    final List<int> dist = _bfs(_pos);
    final List<int> cells = List<int>.generate(_cols * _rows, (i) => i)..sort((a, b) => dist[b].compareTo(dist[a]));
    final List<int> picked = <int>[];
    final int k = math.min(4, r.options.length);
    for (final int c in cells) {
      if (picked.length >= k) break;
      if (dist[c] < 3) continue;
      if (picked.every((p) => (p % _cols - c % _cols).abs() + (p ~/ _cols - c ~/ _cols).abs() >= 3)) picked.add(c);
    }
    for (final int c in cells) {
      if (picked.length >= k) break;
      if (c != _pos && !picked.contains(c)) picked.add(c);
    }
    _doors.clear();
    for (int i = 0; i < picked.length; i++) {
      _doors[picked[i]] = i;
    }
    state.legend.value = [for (int i = 0; i < k; i++) '${_letters[i]}  ${r.options[i].hasPicture ? (r.options[i].label.isEmpty ? r.options[i].emoji : r.options[i].label) : r.options[i].label}'];
  }

  void _generate() {
    final int n = _cols * _rows;
    _walls = List<int>.filled(n, _n | _e | _s | _w);
    final List<bool> seen = List<bool>.filled(n, false);
    final List<int> stack = <int>[rnd.nextInt(n)];
    seen[stack.first] = true;
    while (stack.isNotEmpty) {
      final int c = stack.last;
      final List<(int, int, int)> nb = _neighbors(c).where((x) => !seen[x.$1]).toList();
      if (nb.isEmpty) {
        stack.removeLast();
        continue;
      }
      final (int, int, int) x = nb[rnd.nextInt(nb.length)];
      _walls[c] &= ~x.$2;
      _walls[x.$1] &= ~x.$3;
      seen[x.$1] = true;
      stack.add(x.$1);
    }
    // beberapa jalan pintas agar tidak terlalu menyesatkan
    for (int i = 0; i < n ~/ 8; i++) {
      final int c = rnd.nextInt(n);
      final List<(int, int, int)> nb = _neighbors(c);
      final (int, int, int) x = nb[rnd.nextInt(nb.length)];
      _walls[c] &= ~x.$2;
      _walls[x.$1] &= ~x.$3;
    }
    final Path p = Path();
    for (int i = 0; i < n; i++) {
      final double x = _origin.dx + (i % _cols) * _cell, y = _origin.dy + (i ~/ _cols) * _cell;
      if (_walls[i] & _n != 0)
        p
          ..moveTo(x, y)
          ..lineTo(x + _cell, y);
      if (_walls[i] & _w != 0)
        p
          ..moveTo(x, y)
          ..lineTo(x, y + _cell);
      if (i % _cols == _cols - 1 && _walls[i] & _e != 0)
        p
          ..moveTo(x + _cell, y)
          ..lineTo(x + _cell, y + _cell);
      if (i ~/ _cols == _rows - 1 && _walls[i] & _s != 0)
        p
          ..moveTo(x, y + _cell)
          ..lineTo(x + _cell, y + _cell);
    }
    _wallPath = p;
  }

  /// (sel tetangga, dinding di sel ini, dinding di tetangga)
  List<(int, int, int)> _neighbors(int c) {
    final int x = c % _cols, y = c ~/ _cols;
    return [
      if (y > 0) (c - _cols, _n, _s),
      if (x < _cols - 1) (c + 1, _e, _w),
      if (y < _rows - 1) (c + _cols, _s, _n),
      if (x > 0) (c - 1, _w, _e),
    ];
  }

  List<int> _bfs(int from) {
    final List<int> d = List<int>.filled(_cols * _rows, -1);
    final List<int> q = <int>[from];
    d[from] = 0;
    for (int h = 0; h < q.length; h++) {
      final int c = q[h];
      for (final (int, int, int) x in _neighbors(c)) {
        if (_walls[c] & x.$2 == 0 && d[x.$1] < 0) {
          d[x.$1] = d[c] + 1;
          q.add(x.$1);
        }
      }
    }
    return d;
  }

  @override
  void tick(double dt) {
    if (_cool > 0) {
      _cool -= dt;
      if (_cool <= 0) nextRound();
      return;
    }
    final Offset target = _cellCenter(_pos);
    _drawPos += (target - _drawPos) * math.min(1, dt * 16);
    _moveCool -= dt;
    final AxisDirection? q = _queued;
    if (q != null && _moveCool <= 0) {
      _queued = null;
      _step(q);
    }
  }

  void _step(AxisDirection d) {
    final (int dx, int dy, int wall) = switch (d) {
      AxisDirection.up => (0, -1, _n),
      AxisDirection.down => (0, 1, _s),
      AxisDirection.left => (-1, 0, _w),
      AxisDirection.right => (1, 0, _e),
    };
    if (_walls[_pos] & wall != 0) return;
    _pos += dy * _cols + dx;
    _moveCool = 0.11;
    final int? door = _doors[_pos];
    if (door != null) {
      final ArcadeRound? r = round;
      if (r == null) return;
      if (r.options[door].correct) {
        hit();
        _cool = 0.45;
      } else {
        _doors.remove(_pos);
        miss();
      }
    } else {
      AddonSfx.instance.play('step', gain: 0.45, minGapMs: 85);
    }
  }

  @override
  void onSwipe(AxisDirection d) {
    if (_cool > 0) return;
    if (_moveCool <= 0) {
      _step(d);
    } else {
      _queued = d;
    }
  }

  @override
  void renderScene(Canvas c) {
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(_origin.dx, _origin.dy, _cols * _cell, _rows * _cell), const Radius.circular(10)), ArcadeGame.fillOf(EnFx.surface.withOpacity(0.6)));
    c.drawPath(
      _wallPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(3, _cell * 0.09)
        ..strokeCap = StrokeCap.round
        ..color = EnFx.sub.withOpacity(0.75),
    );
    _doors.forEach((cell, i) {
      final Offset p = _cellCenter(cell);
      c.drawCircle(p, _cell * 0.36, ArcadeGame.fillOf(_doorColors[i]));
      text.paintIn(
        c,
        _letters[i],
        Rect.fromCenter(center: p, width: _cell, height: _cell),
        _cell * 0.38,
        EnFx.onGrad,
        weight: FontWeight.w800,
        maxLines: 1,
      );
    });
    final Rect pr = Rect.fromCenter(center: _drawPos, width: _cell * 0.8, height: _cell * 0.8);
    if (!paintSprite(c, 'player', pr)) {
      c.drawCircle(_drawPos, _cell * 0.3, ArcadeGame.fillOf(EnFx.ink));
      c.drawCircle(_drawPos, _cell * 0.2, ArcadeGame.fillOf(accent));
    }
  }
}

// ============================================================================
// BALLOON — letuskan balon yang cocok
// ============================================================================
class _Balloon {
  ArcadeOption o;
  double x, y, phase;
  double pop = 0; // >0 sedang meletus
  bool alive = true;
  _Balloon(this.o, this.x, this.y, this.phase);
}

class BalloonGame extends ArcadeGame {
  BalloonGame({required super.allRounds, required super.rules, required super.state, required super.accent, super.sprites, super.data});

  static const List<Color> _colors = [Color(0xFFF97316), Color(0xFF14B8A6), Color(0xFFEC4899), Color(0xFFEAB308), Color(0xFF22C55E), Color(0xFFF43F5E)];
  final List<_Balloon> _b = <_Balloon>[];
  int _escapes = 0;
  double _cool = -1;

  double get _r => (gw / 4 * 0.40).clamp(32.0, 54.0).toDouble();
  double get _vy => gh * 0.085 * speedMul;

  @override
  void reset() => _b.clear();

  @override
  void startRound(ArcadeRound r) {
    countAttempt();
    _b.clear();
    _escapes = 0;
    _cool = -1;
    final int n = r.options.length;
    final double slot = gw / n;
    final List<int> order = List<int>.generate(n, (i) => i)..shuffle(rnd);
    for (int i = 0; i < n; i++) {
      _b.add(_Balloon(r.options[i], slot * (order[i] + 0.5), gh + _r + i * _r * 1.3, rnd.nextDouble() * 6));
    }
  }

  @override
  void tick(double dt) {
    if (_cool > 0) {
      _cool -= dt;
      for (final _Balloon b in _b) {
        if (b.pop > 0) b.pop += dt;
      }
      if (_cool <= 0) nextRound();
      return;
    }
    for (final _Balloon b in _b) {
      if (b.pop > 0) {
        b.pop += dt;
        if (b.pop > 0.3) b.alive = false;
        continue;
      }
      if (!b.alive) continue;
      b.y -= _vy * dt;
      if (b.y < -_r * 2.4) {
        b.y = gh + _r;
        if (b.o.correct && ++_escapes >= 2) {
          miss();
          if (running) _cool = 0.3;
          return;
        }
      }
    }
  }

  @override
  void onTapAt(Offset p) {
    if (_cool > 0) return;
    for (final _Balloon b in _b) {
      if (!b.alive || b.pop > 0) continue;
      final Offset c = Offset(b.x + math.sin(t * 1.6 + b.phase) * 8, b.y);
      if ((p - c).distance <= _r * 1.15) {
        b.pop = 0.001;
        AddonSfx.instance.play('shoot', gain: 0.45);
        if (b.o.correct) {
          hit();
          _cool = 0.5;
        } else {
          miss();
        }
        return;
      }
    }
  }

  @override
  void renderScene(Canvas c) {
    final double r = _r;
    for (int i = 0; i < _b.length; i++) {
      final _Balloon b = _b[i];
      if (!b.alive) continue;
      final Offset ctr = Offset(b.x + math.sin(t * 1.6 + b.phase) * 8, b.y);
      final Color col = _colors[(i + b.o.label.length) % _colors.length];
      if (b.pop > 0) {
        final double k = (b.pop / 0.3).clamp(0, 1).toDouble();
        c.drawCircle(
          ctr,
          r * (1 + k * 0.6),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5 * (1 - k) + 1
            ..color = (b.o.correct ? EnFx.good : EnFx.bad).withOpacity(1 - k),
        );
        continue;
      }
      c.drawLine(
        ctr + Offset(0, r * 1.15),
        ctr + Offset(math.sin(t * 2 + b.phase) * 6, r * 2.1),
        Paint()
          ..color = EnFx.sub.withOpacity(0.6)
          ..strokeWidth = 1.5,
      );
      final Rect body = Rect.fromCenter(center: ctr, width: r * 2, height: r * 2.3);
      if (!paintSprite(c, 'item', body)) {
        c.drawOval(body, ArcadeGame.fillOf(col));
        c.drawCircle(ctr + Offset(-r * 0.4, -r * 0.5), r * 0.16, ArcadeGame.fillOf(Colors.white.withOpacity(0.35)));
        final Path knot = Path()
          ..moveTo(ctr.dx - 6, ctr.dy + r * 1.15 + 6)
          ..lineTo(ctr.dx + 6, ctr.dy + r * 1.15 + 6)
          ..lineTo(ctr.dx, ctr.dy + r * 1.15 - 2)
          ..close();
        c.drawPath(knot, ArcadeGame.fillOf(col));
      }
      if (b.o.hasPicture) {
        paintOption(c, b.o, Rect.fromCenter(center: ctr, width: r * 1.5, height: r * 1.5));
      } else {
        text.paintIn(
          c,
          b.o.label,
          Rect.fromCenter(center: ctr, width: r * 1.8, height: r * 1.9),
          15,
          EnFx.onGrad,
          weight: FontWeight.w700,
        );
      }
    }
  }
}
