// ============================================================================
// GAME ARCADE: Tangkap Jawaban · Hitung Kilat · Tebak Gambar · Roda Soal
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import 'game_kit.dart';

// ============================================================================
// 13. TANGKAP JAWABAN — jawaban berjatuhan, ketuk yang benar
// ============================================================================
class CatchAnswerGame extends StatefulWidget {
  final GameArgs args;
  const CatchAnswerGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => gMaps(d['rounds']).any((r) => gStrs(r['correct']).isNotEmpty) ? null : 'Isi ronde dengan daftar "correct" dan "wrong".';
  @override
  State<CatchAnswerGame> createState() => _CatchAnswerGameState();
}

class _Drop {
  final String text;
  final bool good;
  final double x; // 0–1
  double y; // px
  final double speed; // px/detik
  bool hit = false;
  _Drop(this.text, this.good, this.x, this.y, this.speed);
}

class _CatchAnswerGameState extends State<CatchAnswerGame> with SingleTickerProviderStateMixin {
  late final List<Map<String, dynamic>> rounds = gMaps(widget.args.data['rounds']).where((r) => gStrs(r['correct']).isNotEmpty).toList();
  late final int target = gInt(widget.args.data['target'], 5);
  late final int roundSec = gInt(widget.args.data['seconds_per_round'], 25);
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  final List<_Drop> _drops = <_Drop>[];
  int _r = 0, _caught = 0, _roundCaught = 0, _lives = 3;
  double _h = 500, _spawnIn = 0, _roundLeft = 0, _flashT = 0;
  Duration _last = Duration.zero;
  String? _flash;
  bool _over = false, _between = false;

  @override
  void initState() {
    super.initState();
    _lives = gInt(widget.args.data['lives'], 3);
    _roundLeft = roundSec.toDouble();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _tick(Duration t) {
    final double dt = ((t - _last).inMicroseconds / 1e6).clamp(0, 0.05).toDouble();
    _last = t;
    if (_over || _between) return;
    _roundLeft -= dt;
    _spawnIn -= dt;
    if (_flashT > 0) {
      _flashT -= dt;
      if (_flashT <= 0) _flash = null;
    }
    final double level = 1 + _r * 0.18 + (roundSec - _roundLeft) / roundSec * 0.5;
    if (_spawnIn <= 0) {
      final Map<String, dynamic> r = rounds[_r];
      final bool good = widget.args.rnd.nextDouble() < 0.45;
      final List<String> pool = good ? gStrs(r['correct']) : gStrs(r['wrong']);
      final List<String> p = pool.isEmpty ? gStrs(r['correct']) : pool;
      _drops.add(_Drop(p[widget.args.rnd.nextInt(p.length)], pool.isEmpty || good, 0.08 + widget.args.rnd.nextDouble() * 0.84, -60, (90 + widget.args.rnd.nextDouble() * 50) * level));
      _spawnIn = 0.85 / level;
    }
    for (final _Drop d in _drops) {
      d.y += d.speed * dt;
    }
    _drops.removeWhere((d) => d.y > _h + 60 || d.hit);
    if (_roundCaught >= target || _roundLeft <= 0) _nextRound();
    _frame.value++;
  }

  void _hit(_Drop d) {
    if (d.hit || _over) return;
    d.hit = true;
    if (d.good) {
      GameFx.good();
      _caught++;
      _roundCaught++;
      _flash = '+1';
      _flashT = 0.6;
    } else {
      GameFx.bad();
      _lives--;
      _flash = '✗';
      _flashT = 0.6;
      if (_lives <= 0) _finish();
    }
    _frame.value++;
  }

  void _nextRound() {
    if (_r + 1 >= rounds.length) return _finish();
    _between = true;
    _drops.clear();
    setState(() {});
    Future<void>.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      setState(() {
        _r++;
        _roundCaught = 0;
        _roundLeft = roundSec.toDouble();
        _between = false;
      });
    });
  }

  void _finish() {
    if (_over) return;
    _over = true;
    _ticker.stop();
    widget.args.finish(GameOutcome(_caught, math.max(1, target * rounds.length), note: _lives <= 0 ? 'Nyawa habis' : ''));
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    final Map<String, dynamic> r = rounds[_r];
    return Column(
      children: [
        ValueListenableBuilder<int>(
          valueListenable: _frame,
          builder: (_, __, ___) => GameHud([
            HeartsChip(_lives, gInt(widget.args.data['lives'], 3)),
            HudChip(icon: Icons.ads_click_rounded, text: '$_roundCaught/$target', color: GameColors.good),
            HudChip(icon: Icons.timer_outlined, text: '${_roundLeft.ceil().clamp(0, 999)} dtk', color: GameColors.blue),
            HudChip(icon: Icons.layers_outlined, text: 'Ronde ${_r + 1}/${rounds.length}', color: col),
          ]),
        ),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.all(10),
          decoration: gameBox(col),
          child: Text(
            gStr(r['prompt'], 'Tangkap jawaban yang benar!'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              _h = c.maxHeight;
              return ClipRect(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [col.withOpacity(0.04), col.withOpacity(0.14)]),
                        ),
                      ),
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: _frame,
                      builder: (_, __, ___) => Stack(
                        children: [
                          for (final _Drop d in _drops)
                            Positioned(
                              left: d.x * c.maxWidth - 60,
                              top: d.y,
                              width: 120,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (_) => _hit(d),
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).cardColor,
                                      borderRadius: BorderRadius.circular(30),
                                      border: Border.all(color: col.withOpacity(0.6), width: 2),
                                      boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 3))],
                                    ),
                                    child: GameMedia.isPicture(d.text)
                                        ? GameMedia(d.text, widget.args.pack, width: 54, height: 54)
                                        : Text(
                                            d.text,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          if (_flash != null)
                            Positioned(
                              right: 16,
                              top: 10,
                              child: Text(
                                _flash!,
                                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: _flash == '+1' ? GameColors.good : GameColors.bad),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_between)
                      Positioned.fill(
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(18)),
                            child: Text(
                              'Ronde ${_r + 2} — bersiap!',
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: col),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 14. HITUNG KILAT
// ============================================================================
class MathRaceGame extends StatefulWidget {
  final GameArgs args;
  const MathRaceGame({super.key, required this.args});
  @override
  State<MathRaceGame> createState() => _MathRaceGameState();
}

class _MathRaceGameState extends State<MathRaceGame> {
  late final List<(String, String)> qs = _build();
  int _i = 0, _score = 0;
  String _input = '';
  bool? _ok;
  late final GameClock _clock = GameClock(widget.args.timeLimit > 0 ? widget.args.timeLimit : 60, _end);

  List<(String, String)> _build() {
    final List<Map<String, dynamic>> given = gMaps(widget.args.data['questions']);
    if (given.isNotEmpty) return shuffled(given.map((q) => (gStr(q['q']), gStr(q['answer']))).where((q) => q.$1.isNotEmpty), widget.args.rnd);
    final Map<String, dynamic> g = (widget.args.data['generator'] as Map?)?.cast<String, dynamic>() ?? widget.args.data;
    final List<String> ops = gStrs(g['ops']).isEmpty ? ['+', '-'] : gStrs(g['ops']);
    final int lo = gInt(g['min'], 1), hi = math.max(gInt(g['max'], 20), lo + 1);
    final int n = gInt(g['count'], 20);
    final math.Random r = widget.args.rnd;
    int rand() => lo + r.nextInt(hi - lo + 1);
    return [
      for (int i = 0; i < n; i++)
        () {
          final String op = ops[r.nextInt(ops.length)];
          int a = rand(), b = rand();
          switch (op) {
            case '-':
            case '−':
              if (b > a) {
                final int t = a;
                a = b;
                b = t;
              }
              return ('$a − $b', '${a - b}');
            case '×':
            case 'x':
            case '*':
              return ('$a × $b', '${a * b}');
            case '÷':
            case '/':
              final int q = math.max(1, b);
              final int k = math.max(1, (a / math.max(1, q)).round());
              return ('${q * k} ÷ $q', '$k');
            default:
              return ('$a + $b', '${a + b}');
          }
        }(),
    ];
  }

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

  void _key(String k) {
    if (_ok != null) return;
    GameFx.tap();
    setState(() {
      if (k == '⌫') {
        if (_input.isNotEmpty) _input = _input.substring(0, _input.length - 1);
      } else if (k == '-') {
        _input = _input.startsWith('-') ? _input.substring(1) : '-$_input';
      } else if (_input.length < 8) {
        _input += k;
      }
    });
  }

  void _submit() {
    if (_input.isEmpty || _ok != null) return;
    final String want = qs[_i].$2.replaceAll(',', '.');
    final double? a = double.tryParse(_input.replaceAll(',', '.')), b = double.tryParse(want);
    final bool ok = a != null && b != null ? (a - b).abs() < 1e-9 : _input.trim() == want.trim();
    ok ? GameFx.good() : GameFx.bad();
    setState(() {
      _ok = ok;
      if (ok) _score++;
    });
    Future<void>.delayed(Duration(milliseconds: ok ? 350 : 900), () {
      if (!mounted) return;
      if (_i + 1 >= qs.length) return _end();
      setState(() {
        _i++;
        _input = '';
        _ok = null;
      });
    });
  }

  void _end() {
    _clock.stop();
    widget.args.finish(GameOutcome(_score, qs.length, note: '${_i + (_ok != null ? 1 : 0)} soal dikerjakan'));
  }

  @override
  Widget build(BuildContext context) {
    if (qs.isEmpty) return const GameEmpty('Soal hitungan belum ada.');
    final Color col = widget.args.color;
    final Color st = _ok == null ? col : (_ok! ? GameColors.good : GameColors.bad);
    Widget key(String k, {Color? c, VoidCallback? onTap, int flex = 1}) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Material(
          color: (c ?? Theme.of(context).cardColor),
          borderRadius: BorderRadius.circular(14),
          elevation: 1,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap ?? () => _key(k),
            child: SizedBox(
              height: 56,
              child: Center(
                child: Text(
                  k,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c != null ? Colors.white : null),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Column(
      children: [
        GameHud([
          ClockChip(_clock),
          HudChip(icon: Icons.calculate_outlined, text: '${_i + 1}/${qs.length}', color: col),
          HudChip(icon: Icons.check_rounded, text: '$_score benar', color: GameColors.good),
        ]),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text('${qs[_i].$1} = ?', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 14),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 220,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: gameBox(st, alpha: 0.12),
                  child: Text(
                    _input.isEmpty ? ' ' : _input,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 29, fontWeight: FontWeight.w700, color: st),
                  ),
                ),
                if (_ok == false)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Jawaban: ${qs[_i].$2}',
                      style: const TextStyle(color: GameColors.bad, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    key('7'),
                    key('8'),
                    key('9'),
                    key('⌫', c: Colors.blueGrey),
                  ],
                ),
                Row(
                  children: [
                    key('4'),
                    key('5'),
                    key('6'),
                    key('-', c: Colors.blueGrey),
                  ],
                ),
                Row(
                  children: [
                    key('1'),
                    key('2'),
                    key('3'),
                    key('.', c: Colors.blueGrey),
                  ],
                ),
                Row(
                  children: [
                    key('0', flex: 2),
                    key('OK', c: col, onTap: _submit, flex: 2),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 15. TEBAK GAMBAR — jawab soal untuk membuka kotak penutup gambar
// ============================================================================
class PictureRevealGame extends StatefulWidget {
  final GameArgs args;
  const PictureRevealGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) {
    if (gStr(d['image']).isEmpty || gStr(d['answer']).isEmpty) return 'Isi "image" dan "answer".';
    return GameQuestion.list(d['questions']).isEmpty ? 'Isi minimal 1 soal untuk membuka kotak.' : null;
  }

  @override
  State<PictureRevealGame> createState() => _PictureRevealGameState();
}

class _PictureRevealGameState extends State<PictureRevealGame> {
  late final List<GameQuestion> qs = shuffled(GameQuestion.list(widget.args.data['questions']), widget.args.rnd);
  late final int side = math.sqrt(qs.length.clamp(4, 16)).ceil().clamp(2, 4);
  late final List<int> _order = shuffled(List<int>.generate(side * side, (i) => i), widget.args.rnd);
  final Set<int> _open = <int>{};
  int _q = 0, _correct = 0, _guesses = 2;
  bool _guessing = false, _over = false;
  final TextEditingController _txt = TextEditingController();
  String? _msg;

  List<String> get _accept => [gStr(widget.args.data['answer']), ...gStrs(widget.args.data['accept'])].map((e) => e.toLowerCase().trim()).toList();

  @override
  void dispose() {
    _txt.dispose();
    super.dispose();
  }

  void _answered(bool ok) {
    setState(() {
      if (ok) {
        _correct++;
        // buka 1 kotak (atau lebih bila soal lebih sedikit dari kotak)
        final int per = math.max(1, (side * side / qs.length).floor());
        for (int k = 0; k < per; k++) {
          final int? next = _order.cast<int?>().firstWhere((i) => !_open.contains(i), orElse: () => null);
          if (next != null) _open.add(next);
        }
      }
      _q++;
      if (_q >= qs.length || _open.length >= side * side) _guessing = true;
    });
  }

  void _guess(String v) {
    if (_over) return;
    final bool ok = _accept.contains(v.toLowerCase().trim());
    final int solveBonus = math.max(2, (qs.length + 1) ~/ 2);
    final int total = qs.length + solveBonus;
    if (ok) {
      GameFx.good();
      final int hidden = side * side - _open.length;
      final int unasked = math.max(0, qs.length - _q);
      final int guessPts = _guesses >= 2 ? solveBonus : math.max(1, solveBonus - 1);
      final int score = (_correct + unasked + guessPts).clamp(0, total);
      setState(() {
        _over = true;
        _open.addAll(List<int>.generate(side * side, (i) => i));
        _msg = 'Benar! Ini adalah ${widget.args.data['answer']} 🎉';
      });
      Future<void>.delayed(const Duration(milliseconds: 1300), () {
        if (mounted) widget.args.finish(GameOutcome(score, total, note: '$hidden kotak masih tertutup saat menebak'));
      });
    } else {
      GameFx.bad();
      setState(() {
        _guesses--;
        _msg = _guesses > 0 ? 'Belum tepat, sisa $_guesses kesempatan.' : 'Kesempatan habis. Jawabannya: ${widget.args.data['answer']}';
        if (_guesses <= 0) {
          _over = true;
          _open.addAll(List<int>.generate(side * side, (i) => i));
        }
      });
      if (_guesses <= 0) {
        Future<void>.delayed(const Duration(milliseconds: 1600), () {
          if (mounted) widget.args.finish(GameOutcome(_correct, total));
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    final List<String> options = gStrs(widget.args.data['options']);
    final Widget pic = AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            Positioned.fill(child: GameMedia(gStr(widget.args.data['image']), widget.args.pack, fit: BoxFit.cover, emojiSize: 160)),
            Positioned.fill(
              child: GridView.count(
                crossAxisCount: side,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                children: [
                  for (int i = 0; i < side * side; i++)
                    AnimatedOpacity(
                      opacity: _open.contains(i) ? 0 : 1,
                      duration: const Duration(milliseconds: 450),
                      child: Container(
                        decoration: BoxDecoration(
                          color: GameColors.palette[i % GameColors.palette.length],
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final Widget guessBox = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(gStr(widget.args.data['prompt'], 'Gambar apakah ini?'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 10),
        if (options.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final String o in options)
                ActionChip(
                  label: Text(o, style: const TextStyle(fontWeight: FontWeight.w700)),
                  onPressed: _over ? null : () => _guess(o),
                ),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _txt,
                  enabled: !_over,
                  decoration: const InputDecoration(hintText: 'Ketik jawaban', isDense: true, border: OutlineInputBorder()),
                  onSubmitted: _guess,
                ),
              ),
              const SizedBox(width: 8),
              GameButton('Tebak', color: col, onTap: _over ? null : () => _guess(_txt.text)),
            ],
          ),
        if (_msg != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _msg!,
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w600, color: _over && _guesses > 0 ? GameColors.good : GameColors.bad),
            ),
          ),
        if (_guessing && !_over && _q < qs.length && _open.length < side * side) TextButton.icon(onPressed: () => setState(() => _guessing = false), icon: const Icon(Icons.undo_rounded), label: const Text('Kembali menjawab soal')),
      ],
    );
    final Widget side2 = _guessing || _over
        ? Padding(padding: const EdgeInsets.all(14), child: guessBox)
        : Column(
            children: [
              Expanded(
                child: McqCard(key: ValueKey<int>(_q), q: qs[_q], pack: widget.args.pack, color: col, compact: true, header: 'Jawab benar untuk membuka kotak', onAnswered: _answered),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextButton.icon(onPressed: () => setState(() => _guessing = true), icon: const Icon(Icons.psychology_alt_outlined), label: const Text('Saya sudah tahu — tebak sekarang')),
              ),
            ],
          );
    return Column(
      children: [
        GameHud([
          HudChip(icon: Icons.grid_view_rounded, text: '${_open.length}/${side * side} terbuka', color: col),
          HudChip(icon: Icons.quiz_outlined, text: '${math.min(_q + 1, qs.length)}/${qs.length} soal', color: GameColors.blue),
          HudChip(icon: Icons.favorite_rounded, text: '$_guesses tebakan', color: GameColors.bad),
        ]),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth > c.maxHeight * 1.2) {
                return Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Center(child: pic),
                      ),
                    ),
                    Expanded(child: side2),
                  ],
                );
              }
              return Column(
                children: [
                  SizedBox(
                    height: math.min(c.maxWidth, c.maxHeight * 0.42),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Center(child: pic),
                    ),
                  ),
                  Expanded(child: side2),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 16. RODA SOAL
// ============================================================================
class SpinWheelGame extends StatefulWidget {
  final GameArgs args;
  const SpinWheelGame({super.key, required this.args});
  static String? problem(Map<String, dynamic> d) => GameQuestion.list(d['questions']).isEmpty ? 'Isi daftar soal.' : null;
  @override
  State<SpinWheelGame> createState() => _SpinWheelGameState();
}

class _SpinWheelGameState extends State<SpinWheelGame> with SingleTickerProviderStateMixin {
  late final List<GameQuestion> qs = shuffled(GameQuestion.list(widget.args.data['questions']), widget.args.rnd);
  late final List<int> seg = () {
    final List<int> l = gStrs(widget.args.data['segments']).map((e) => int.tryParse(e) ?? 10).toList();
    return l.length >= 2 ? l : <int>[10, 20, 50, 10, 30, 100, 20, 40];
  }();
  late final int spins = math.min(qs.length, gInt(widget.args.data['spins'], 8));
  late final AnimationController _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  double _from = 0, _to = 0;
  int _done = 0, _correct = 0, _points = 0;
  int? _landed;
  bool _asking = false;

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  void _spin() {
    if (_ac.isAnimating || _asking) return;
    final int target = widget.args.rnd.nextInt(seg.length);
    final double per = 2 * math.pi / seg.length;
    // jarum di atas (−π/2); segmen target berhenti di bawah jarum
    final double base = (_to / (2 * math.pi)).ceil() * 2 * math.pi;
    _from = _to;
    _to = base + 2 * math.pi * 4 + (2 * math.pi - (target + 0.5) * per);
    _ac.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() {
        _landed = target;
        _asking = true;
      });
    });
    setState(() => _landed = null);
  }

  void _answered(bool ok) {
    setState(() {
      if (ok) {
        _correct++;
        _points += seg[_landed!];
      }
      _done++;
      _asking = false;
    });
    if (_done >= spins) widget.args.finish(GameOutcome(_correct, spins, note: '$_points poin dari roda'));
  }

  @override
  Widget build(BuildContext context) {
    final Color col = widget.args.color;
    final Widget wheel = AspectRatio(
      aspectRatio: 1,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _ac,
            builder: (_, child) => Transform.rotate(
              angle: _from + (_to - _from) * Curves.easeOutCubic.transform(_ac.value),
              child: child,
            ),
            child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _WheelPainter(seg))),
          ),
          const Align(
            alignment: Alignment.topCenter,
            child: Icon(Icons.arrow_drop_down_rounded, size: 64, color: GameColors.bad),
          ),
          GestureDetector(
            onTap: _spin,
            child: Container(
              width: 74,
              height: 74,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: col,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
              ),
              child: const Text(
                'PUTAR',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
    final Widget panel = _asking && _landed != null
        ? McqCard(key: ValueKey<int>(_done), q: qs[_done], pack: widget.args.pack, color: col, compact: true, header: 'Nilai soal ini: ${seg[_landed!]} poin', onAnswered: _answered)
        : Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _ac.isAnimating ? 'Berputar…' : 'Ketuk PUTAR untuk mendapatkan soal',
                style: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w700),
              ),
            ),
          );
    return Column(
      children: [
        GameHud([
          HudChip(icon: Icons.casino_outlined, text: 'Putaran ${math.min(_done + 1, spins)}/$spins', color: col),
          HudChip(icon: Icons.star_rounded, text: '$_points poin', color: GameColors.gold),
          HudChip(icon: Icons.check_rounded, text: '$_correct benar', color: GameColors.good),
        ]),
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth > c.maxHeight * 1.2) {
                return Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Center(child: wheel),
                      ),
                    ),
                    Expanded(child: panel),
                  ],
                );
              }
              return Column(
                children: [
                  SizedBox(
                    height: math.min(c.maxWidth, c.maxHeight * (_asking ? 0.34 : 0.62)),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Center(child: wheel),
                    ),
                  ),
                  Expanded(child: panel),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WheelPainter extends CustomPainter {
  final List<int> seg;
  _WheelPainter(this.seg);
  @override
  void paint(Canvas canvas, Size size) {
    final double r = math.min(size.width, size.height) / 2;
    final Offset c = size.center(Offset.zero);
    final double per = 2 * math.pi / seg.length;
    for (int i = 0; i < seg.length; i++) {
      final double a0 = -math.pi / 2 + i * per;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a0, per, true, Paint()..color = GameColors.palette[i % GameColors.palette.length]);
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: '${seg[i]}',
          style: TextStyle(color: Colors.white, fontSize: r * 0.13, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(a0 + per / 2);
      canvas.translate(r * 0.68, 0);
      canvas.rotate(math.pi / 2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
      tp.dispose();
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _WheelPainter o) => o.seg != seg;
}
