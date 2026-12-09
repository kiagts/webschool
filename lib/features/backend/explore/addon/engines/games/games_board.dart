// ============================================================================
// GAME PAPAN & KUIS: Kuis Kilat · Ular Tangga Edukasi · Tangga Juara
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game_kit.dart';

// ============================================================================
// 17. KUIS KILAT
// ============================================================================
class QuizGame extends StatefulWidget {
  final GameArgs args;
  const QuizGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => GameQuestion.list(d['questions']).isEmpty ? 'Daftar soal masih kosong.' : null;
  @override
  State<QuizGame> createState() => _QuizGameState();
}

class _QuizGameState extends State<QuizGame> {
  late final List<GameQuestion> qs = gBool(widget.args.data['shuffle'], true) ? shuffled(GameQuestion.list(widget.args.data['questions']), widget.args.rnd) : GameQuestion.list(widget.args.data['questions']);
  late final int per = gInt(widget.args.data['seconds_per_question'], 0);
  int _i = 0, _score = 0, _combo = 0;
  late final GameClock _clock = GameClock(per > 0 ? per : widget.args.timeLimit, () {
    if (per > 0) {
      _answered(false);
    } else {
      _end();
    }
  });

  @override
  void initState() {
    super.initState();
    _clock.start();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _answered(bool ok) {
    if (!mounted) return;
    setState(() {
      if (ok) {
        _score++;
        _combo++;
      } else {
        _combo = 0;
      }
    });
    if (_i + 1 >= qs.length) return _end();
    setState(() => _i++);
    if (per > 0) {
      _clock.reset(per);
      _clock.start();
    }
  }

  void _end() {
    _clock.stop();
    widget.args.finish(GameOutcome(_score, qs.length));
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    return Column(
      children: [
        GameHud([
          if (per > 0 || widget.args.timeLimit > 0) ClockChip(_clock),
          HudChip(icon: Icons.quiz_outlined, text: '${_i + 1}/${qs.length}', color: col),
          HudChip(icon: Icons.check_rounded, text: '$_score benar', color: GameColors.good),
          if (_combo >= 2) HudChip(icon: Icons.local_fire_department_rounded, text: '$_combo beruntun', color: GameColors.orange),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: (_i) / qs.length, minHeight: 6, color: col, backgroundColor: col.withOpacity(0.12)),
          ),
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: McqCard(key: ValueKey<int>(_i), q: qs[_i], pack: widget.args.pack, color: col, onAnswered: _answered),
            ),
          ),
        ),
      ],
    );
  }
}

/// Dialog soal (dipakai Ular Tangga).
Future<bool> showQuestionDialog(BuildContext context, GameQuestion q, GameArgs a, {String? header}) async {
  final bool? r = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
        child: McqCard(q: q, pack: a.pack, color: a.color, compact: true, header: header, onAnswered: (ok) => Navigator.of(ctx).pop(ok)),
      ),
    ),
  );
  return r ?? false;
}

// ============================================================================
// 18. ULAR TANGGA EDUKASI
// Kaki tangga: jawab benar → naik. Kepala ular: jawab benar → selamat.
// ============================================================================
class SnakesLaddersGame extends StatefulWidget {
  final GameArgs args;
  const SnakesLaddersGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => GameQuestion.list(d['questions']).isEmpty ? 'Ular tangga butuh daftar soal.' : null;
  @override
  State<SnakesLaddersGame> createState() => _SnakesLaddersGameState();
}

class _SnakesLaddersGameState extends State<SnakesLaddersGame> {
  late final int size = const [30, 50, 100].contains(gInt(widget.args.data['board_size'], 50)) ? gInt(widget.args.data['board_size'], 50) : 50;
  late final int cols = 10;
  late final int rows = size ~/ cols;
  late final Map<int, int> ladders = _pairs('ladders', true);
  late final Map<int, int> snakes = _pairs('snakes', false);
  late final List<GameQuestion> qs = shuffled(GameQuestion.list(widget.args.data['questions']), widget.args.rnd);
  late final List<String> names = () {
    final List<String> n = gStrs(widget.args.data['players']);
    return n.isEmpty ? <String>['Kamu'] : n.take(4).toList();
  }();
  late final List<int> pos = List<int>.filled(names.length, 1);
  int _turn = 0, _qi = 0, _asked = 0, _right = 0, _die = 1;
  bool _rolling = false;
  String _log = 'Lempar dadu untuk mulai!';
  int? _winner;
  static const List<Color> tokenColors = [GameColors.bad, GameColors.blue, GameColors.good, GameColors.gold];

  Map<int, int> _pairs(String key, bool up) {
    final Map<int, int> m = <int, int>{};
    for (final dynamic p in (widget.args.data[key] as List? ?? const [])) {
      if (p is List && p.length == 2 && p[0] is num && p[1] is num) {
        final int a = (p[0] as num).toInt(), b = (p[1] as num).toInt();
        if (a > 1 && a < size && b >= 1 && b <= size && (up ? b > a : b < a)) m[a] = b;
      }
    }
    if (m.isNotEmpty || (widget.args.data[key] is List && (widget.args.data[key] as List).isEmpty)) return m;
    // otomatis (deterministik per ukuran papan)
    final math.Random r = math.Random(size * (up ? 3 : 7));
    final int count = size ~/ 10 + (size >= 100 ? 2 : 1);
    // ular tidak boleh menimpa tangga
    final Set<int> used = <int>{1, size, if (!up) ...ladders.keys, if (!up) ...ladders.values};
    int guard = 0;
    while (m.length < count && guard++ < 500) {
      final int a = up ? 2 + r.nextInt(size - 12) : 12 + r.nextInt(size - 13);
      final int jump = cols + r.nextInt(cols * 2);
      final int b = up ? math.min(size - 1, a + jump) : math.max(2, a - jump);
      if (used.contains(a) || used.contains(b) || (a - 1) ~/ cols == (b - 1) ~/ cols) continue;
      used.addAll([a, b]);
      m[a] = b;
    }
    return m;
  }

  Offset _cellCenter(int n, double cw, double ch) {
    final int i = n - 1;
    final int row = i ~/ cols;
    final int c = row.isEven ? i % cols : cols - 1 - i % cols;
    return Offset((c + 0.5) * cw, (rows - 1 - row + 0.5) * ch);
  }

  GameQuestion _nextQ() => qs[_qi++ % qs.length];

  Future<void> _roll() async {
    if (_rolling || _winner != null) return;
    setState(() => _rolling = true);
    for (int k = 0; k < 8; k++) {
      await Future<void>.delayed(const Duration(milliseconds: 70));
      if (!mounted) return;
      setState(() => _die = 1 + widget.args.rnd.nextInt(6));
    }
    final int p = _turn;
    int to = math.min(size, pos[p] + _die);
    setState(() {
      pos[p] = to;
      _log = '${names[p]} mendapat $_die → kotak $to';
    });
    await Future<void>.delayed(const Duration(milliseconds: 520));
    if (!mounted) return;
    if (ladders.containsKey(to)) {
      _asked++;
      final bool ok = await showQuestionDialog(context, _nextQ(), widget.args, header: '🪜 Jawab benar untuk naik tangga ke kotak ${ladders[to]}!');
      if (!mounted) return;
      if (ok) {
        _right++;
        to = ladders[to]!;
        _log = '${names[p]} benar! Naik tangga ke $to 🎉';
      } else {
        _log = '${names[p]} salah, tetap di kotak $to';
      }
    } else if (snakes.containsKey(to)) {
      _asked++;
      final bool ok = await showQuestionDialog(context, _nextQ(), widget.args, header: '🐍 Awas ular! Jawab benar agar tidak turun ke kotak ${snakes[to]}.');
      if (!mounted) return;
      if (ok) {
        _right++;
        _log = '${names[p]} benar! Lolos dari ular 💪';
      } else {
        to = snakes[to]!;
        _log = '${names[p]} salah, turun ke kotak $to';
      }
    }
    setState(() {
      pos[p] = to;
      _rolling = false;
      if (to >= size) {
        _winner = p;
        _log = '${names[p]} mencapai garis akhir! 🏆';
      } else if (_die != 6) {
        _turn = (_turn + 1) % names.length;
      } else {
        _log += ' · dadu 6, lempar lagi!';
      }
    });
    if (_winner != null) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      widget.args.finish(GameOutcome(_asked == 0 ? 1 : _right, math.max(1, _asked), note: names.length > 1 ? 'Pemenang: ${names[_winner!]}' : 'Sampai garis akhir'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    final Color cellTextColor = Theme.of(context).colorScheme.onSurface.withOpacity(0.68);
    final Widget board = AspectRatio(
      aspectRatio: cols / rows,
      child: LayoutBuilder(
        builder: (context, c) {
          final double cw = c.maxWidth / cols, ch = c.maxHeight / rows;
          return Stack(
            children: [
              // kotak
              for (int n = 1; n <= size; n++)
                Positioned(
                  left: _cellCenter(n, cw, ch).dx - cw / 2,
                  top: _cellCenter(n, cw, ch).dy - ch / 2,
                  width: cw,
                  height: ch,
                  child: Container(
                    decoration: BoxDecoration(
                      color: n == size ? GameColors.gold.withOpacity(0.5) : (((n - 1) ~/ cols + n).isEven ? col.withOpacity(0.10) : col.withOpacity(0.22)),
                      border: Border.all(color: Colors.white.withOpacity(0.6), width: 0.5),
                    ),
                    padding: const EdgeInsets.all(2),
                    alignment: Alignment.topLeft,
                    child: Text(
                      n == size ? '🏁' : '$n',
                      style: TextStyle(fontSize: math.max(8.0, cw * 0.22), fontWeight: FontWeight.w700, color: cellTextColor),
                    ),
                  ),
                ),
              Positioned.fill(
                child: IgnorePointer(child: CustomPaint(painter: _SlPainter(ladders, snakes, (n) => _cellCenter(n, cw, ch), cw))),
              ),
              // bidak
              for (int p = 0; p < names.length; p++)
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 480),
                  curve: Curves.easeInOut,
                  left: _cellCenter(pos[p], cw, ch).dx - cw * 0.22 + (p % 2) * cw * 0.2 - cw * 0.1,
                  top: _cellCenter(pos[p], cw, ch).dy - ch * 0.22 + (p ~/ 2) * ch * 0.2 - ch * 0.05,
                  width: cw * 0.44,
                  height: cw * 0.44,
                  child: Container(
                    decoration: BoxDecoration(
                      color: tokenColors[p],
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      names[p].characters.first.toUpperCase(),
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: cw * 0.2),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
    final Widget controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            for (int p = 0; p < names.length; p++)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: tokenColors[p].withOpacity(p == _turn ? 0.25 : 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: tokenColors[p], width: p == _turn ? 2 : 1),
                ),
                child: Text(
                  '${names[p]} · ${pos[p]}',
                  style: TextStyle(fontWeight: FontWeight.w600, color: tokenColors[p]),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          _log,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedRotation(
              turns: _rolling ? _die / 6 : 0,
              duration: const Duration(milliseconds: 70),
              child: Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: col, width: 2),
                ),
                child: Text(const ['⚀', '⚁', '⚂', '⚃', '⚄', '⚅'][_die - 1], style: const TextStyle(fontSize: 38)),
              ),
            ),
            const SizedBox(width: 14),
            GameButton(_winner != null ? 'Selesai' : 'Lempar dadu (${names[_turn]})', icon: Icons.casino_rounded, color: tokenColors[_turn], onTap: _rolling || _winner != null ? null : _roll),
          ],
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth > c.maxHeight * 1.3) {
          return Row(
            children: [
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Center(child: board),
                ),
              ),
              Expanded(
                flex: 2,
                child: Center(
                  child: Padding(padding: const EdgeInsets.all(12), child: controls),
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Center(child: board),
              ),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 14), child: controls),
          ],
        );
      },
    );
  }
}

class _SlPainter extends CustomPainter {
  final Map<int, int> ladders, snakes;
  final Offset Function(int n) at;
  final double cw;
  _SlPainter(this.ladders, this.snakes, this.at, this.cw);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint rail = Paint()
      ..color = const Color(0xFF8D5524)
      ..strokeWidth = math.max(2.0, cw * 0.07)
      ..strokeCap = StrokeCap.round;
    ladders.forEach((a, b) {
      final Offset p0 = at(a), p1 = at(b);
      final Offset d = p1 - p0;
      final double len = d.distance;
      if (len == 0) return;
      final Offset n = Offset(-d.dy, d.dx) / len * cw * 0.16;
      canvas.drawLine(p0 + n, p1 + n, rail);
      canvas.drawLine(p0 - n, p1 - n, rail);
      final int steps = math.max(2, (len / (cw * 0.35)).floor());
      for (int i = 1; i < steps; i++) {
        final Offset m = p0 + d * (i / steps);
        canvas.drawLine(m + n, m - n, rail..strokeWidth = math.max(1.5, cw * 0.05));
      }
      rail.strokeWidth = math.max(2.0, cw * 0.07);
    });
    snakes.forEach((a, b) {
      final Offset p0 = at(a), p1 = at(b);
      final Offset d = p1 - p0;
      final double len = d.distance;
      if (len == 0) return;
      final Offset n = Offset(-d.dy, d.dx) / len;
      final Path path = Path()..moveTo(p0.dx, p0.dy);
      const int seg = 24;
      for (int i = 1; i <= seg; i++) {
        final double t = i / seg;
        final Offset m = p0 + d * t + n * math.sin(t * math.pi * 4) * cw * 0.28 * (1 - t * 0.5);
        path.lineTo(m.dx, m.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF2E7D32).withOpacity(0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(4.0, cw * 0.16)
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFA5D6A7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, cw * 0.05)
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(p0, math.max(5.0, cw * 0.15), Paint()..color = const Color(0xFF1B5E20));
      canvas.drawCircle(p0 + Offset(cw * 0.05, -cw * 0.04), math.max(1.5, cw * 0.035), Paint()..color = Colors.white);
    });
  }

  @override
  bool shouldRepaint(covariant _SlPainter o) => o.cw != cw;
}

// ============================================================================
// 19. TANGGA JUARA — soal makin sulit, bantuan 50:50 & ganti soal
// ============================================================================
class QuizLadderGame extends StatefulWidget {
  final GameArgs args;
  const QuizLadderGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => GameQuestion.list(d['questions']).length < 3 ? 'Tangga Juara butuh minimal 3 soal.' : null;
  @override
  State<QuizLadderGame> createState() => _QuizLadderGameState();
}

class _QuizLadderGameState extends State<QuizLadderGame> {
  late final List<GameQuestion> all = GameQuestion.list(widget.args.data['questions']);
  late final int levels = math.min(gInt(widget.args.data['levels'], 10), all.length).clamp(3, 15);
  late final List<GameQuestion> spare = all.skip(levels).toList();
  late final List<GameQuestion> qs = all.take(levels).toList();
  late final List<int> prize = List<int>.generate(levels, (i) => (100 * math.pow(2, i * 13 / math.max(1, levels - 1))).round() ~/ 100 * 100);
  late final Set<int> safe = gStrs(widget.args.data['safe_levels']).map((e) => int.tryParse(e) ?? 0).where((e) => e > 0).toSet().isNotEmpty ? gStrs(widget.args.data['safe_levels']).map((e) => int.tryParse(e) ?? 0).toSet() : {for (int l = 5; l < levels; l += 5) l};
  int _lvl = 0; // soal ke- (0-based) yang sedang dijawab
  bool _used50 = false, _usedSwap = false;
  Set<int> _hidden = <int>{};
  int _ver = 0;
  late final int per = gInt(widget.args.data['seconds_per_question'], 30);
  late final GameClock _clock = GameClock(per, () => _answered(false));

  @override
  void initState() {
    super.initState();
    if (per > 0) _clock.start();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  int get _safeReached {
    int s = 0;
    for (final int l in safe) {
      if (l <= _lvl && l > s) s = l;
    }
    return s;
  }

  void _restartClock() {
    if (per > 0) {
      _clock.reset(per);
      _clock.start();
    }
  }

  void _answered(bool ok) {
    _clock.stop();
    if (!ok) {
      final int keep = _safeReached;
      widget.args.finish(GameOutcome(keep, levels, note: keep > 0 ? 'Jatuh ke anak tangga aman: ${prize[keep - 1]} poin' : 'Belum mencapai anak tangga aman'));
      return;
    }
    if (_lvl + 1 >= levels) {
      widget.args.finish(GameOutcome(levels, levels, note: 'JUARA! ${prize.last} poin 🏆'));
      return;
    }
    setState(() {
      _lvl++;
      _hidden = <int>{};
      _ver++;
    });
    _restartClock();
  }

  void _fifty() {
    final GameQuestion q = qs[_lvl];
    final List<int> wrong = shuffled([
      for (int i = 0; i < q.options.length; i++)
        if (i != q.answer) i,
    ], widget.args.rnd);
    setState(() {
      _used50 = true;
      _hidden = wrong.take(math.max(0, q.options.length - 2)).toSet();
      _ver++;
    });
  }

  void _swap() {
    if (spare.isEmpty) return;
    setState(() {
      _usedSwap = true;
      qs[_lvl] = spare.removeAt(0);
      _hidden = <int>{};
      _ver++;
    });
    _restartClock();
  }

  void _walkAway() {
    _clock.stop();
    widget.args.finish(GameOutcome(_lvl, levels, note: _lvl > 0 ? 'Berhenti dengan ${prize[_lvl - 1]} poin' : 'Berhenti di awal'));
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    final Widget ladder = ListView(
      reverse: true,
      padding: const EdgeInsets.all(8),
      children: [
        for (int l = 0; l < levels; l++)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: l == _lvl ? col : (l < _lvl ? GameColors.good.withOpacity(0.15) : Colors.transparent),
              borderRadius: BorderRadius.circular(10),
              border: safe.contains(l + 1) ? Border.all(color: GameColors.gold, width: 1.5) : null,
            ),
            child: Row(
              children: [
                Text(
                  '${l + 1}',
                  style: TextStyle(fontWeight: FontWeight.w700, color: l == _lvl ? Colors.white : null),
                ),
                const Spacer(),
                if (safe.contains(l + 1)) Icon(Icons.shield_rounded, size: 14, color: l == _lvl ? Colors.white : GameColors.gold),
                const SizedBox(width: 4),
                Text(
                  '${prize[l]}',
                  style: TextStyle(fontWeight: FontWeight.w600, color: l == _lvl ? Colors.white : (l < _lvl ? GameColors.good : null)),
                ),
              ],
            ),
          ),
      ],
    );
    final Widget main = Column(
      children: [
        GameHud([
          if (per > 0) ClockChip(_clock),
          HudChip(icon: Icons.stairs_rounded, text: 'Soal ${_lvl + 1}/$levels · ${prize[_lvl]} poin', color: col),
          ActionChip(avatar: const Icon(Icons.filter_2_rounded, size: 16), label: const Text('50:50'), onPressed: _used50 ? null : _fifty),
          ActionChip(avatar: const Icon(Icons.swap_horiz_rounded, size: 16), label: const Text('Ganti soal'), onPressed: _usedSwap || spare.isEmpty ? null : _swap),
          ActionChip(avatar: const Icon(Icons.directions_walk_rounded, size: 16), label: const Text('Berhenti'), onPressed: _walkAway),
        ]),
        Expanded(
          child: McqCard(key: ValueKey<int>(_ver), q: qs[_lvl], pack: widget.args.pack, color: col, hidden: _hidden, onAnswered: _answered),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 720) {
          return Row(
            children: [
              Expanded(child: main),
              SizedBox(width: 200, child: ladder),
            ],
          );
        }
        return Column(
          children: [
            Expanded(child: main),
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                children: [
                  for (int l = 0; l < levels; l++)
                    Container(
                      margin: const EdgeInsets.only(right: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: l == _lvl ? col : (l < _lvl ? GameColors.good.withOpacity(0.18) : col.withOpacity(0.06)),
                        borderRadius: BorderRadius.circular(10),
                        border: safe.contains(l + 1) ? Border.all(color: GameColors.gold) : null,
                      ),
                      child: Text(
                        '${prize[l]}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: l == _lvl ? Colors.white : null),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
