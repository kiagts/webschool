// ============================================================================
// LAB BAHASA INGGRIS — GAME KOSAKATA BERGAMBAR
// 1. Hujan Gambar  : gambar berjatuhan dari atas; disentuh → berbunyi ("apple!")
//                    mode Bebas · Dengar & sentuh · Baca & sentuh (nyawa, level, skor)
// 2. Tebak Gambar  : gambar buram makin jelas — tebak secepatnya
// 3. Pasangkan     : memori kartu gambar ↔ kata (bersuara)
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../theme/board_theme.dart';
import '../../../utils/english/english_lab_data.dart';
import '../../../utils/english/english_voice.dart';
import 'english_lab_common.dart';

class EnglishGamesPane extends StatefulWidget {
  final EnToBoard toBoard;
  const EnglishGamesPane({super.key, required this.toBoard});
  @override
  State<EnglishGamesPane> createState() => _EnglishGamesPaneState();
}

class _EnglishGamesPaneState extends State<EnglishGamesPane> {
  int _game = 0;
  int _theme = 0;

  List<EnTheme> get themes => EnglishLabData.allThemes.where((t) => t.words.length >= 6).toList();

  @override
  Widget build(BuildContext context) {
    final EnTheme th = themes[_theme.clamp(0, themes.length - 1)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            ProChip(label: '🌧️ Hujan Gambar', selected: _game == 0, color: kEnAccent, onTap: () => setState(() => _game = 0)),
            ProChip(label: '🔍 Tebak Gambar', selected: _game == 1, color: kEnAccent, onTap: () => setState(() => _game = 1)),
            ProChip(label: '🃏 Pasangkan', selected: _game == 2, color: kEnAccent, onTap: () => setState(() => _game = 2)),
          ]),
        ),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            children: [
              for (int i = 0; i < themes.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ProChip(label: '${themes[i].emoji} ${themes[i].title}', selected: i == _theme, onTap: () => setState(() => _theme = i)),
                ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: [
              FallingPicturesGame(key: ValueKey<String>('fall_${th.id}'), theme: th),
              GuessPictureGame(key: ValueKey<String>('guess_${th.id}'), theme: th),
              MemoryMatchGame(key: ValueKey<String>('mem_${th.id}'), theme: th),
            ][_game],
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 1. HUJAN GAMBAR
// ============================================================================
class _Drop {
  final EnWord w;
  double x; // 0..1
  double y; // px
  final double vy; // px/s
  final double size;
  final double phase;
  double pop = -1; // ≥0: sedang meletus
  bool wrong = false;
  _Drop(this.w, this.x, this.y, this.vy, this.size, this.phase);
}

class FallingPicturesGame extends StatefulWidget {
  final EnTheme theme;
  const FallingPicturesGame({super.key, required this.theme});
  @override
  State<FallingPicturesGame> createState() => _FallingPicturesGameState();
}

class _FallingPicturesGameState extends State<FallingPicturesGame> with SingleTickerProviderStateMixin {
  static int best = 0;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final List<_Drop> _drops = <_Drop>[];
  final List<List<Object>> _floats = <List<Object>>[]; // [teks, x, y, umur, warna]
  final math.Random _rnd = math.Random();
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  Size _size = const Size(600, 400);
  double _spawn = 0, _time = 0;
  int _mode = 0; // 0 bebas, 1 dengar, 2 baca
  bool _running = true;
  int _score = 0, _lives = 3, _streak = 0;
  EnWord? _target;
  bool _over = false;

  List<EnWord> get words => widget.theme.words;
  int get level => 1 + _score ~/ 50;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _restart(int mode) {
    setState(() {
      _mode = mode;
      _drops.clear();
      _floats.clear();
      _score = 0;
      _lives = 3;
      _streak = 0;
      _over = false;
      _running = true;
      _target = null;
    });
    if (mode > 0) _newTarget();
  }

  void _newTarget() {
    EnWord t = words[_rnd.nextInt(words.length)];
    if (_target != null && words.length > 1) {
      while (identical(t, _target)) {
        t = words[_rnd.nextInt(words.length)];
      }
    }
    setState(() => _target = t);
    if (_mode == 1) EnglishVoice.instance.speak('Find the ${t.word}.');
  }

  void _tick(Duration e) {
    final double dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = e;
    if (!_running || _over) return;
    _time += dt;
    _spawn -= dt;
    final double interval = math.max(0.42, (_mode == 0 ? 0.9 : 1.15) - level * 0.07);
    if (_spawn <= 0) {
      _spawn = interval;
      EnWord w = words[_rnd.nextInt(words.length)];
      // pastikan target sering muncul
      if (_target != null && _rnd.nextDouble() < 0.35) w = _target!;
      final double size = (_size.shortestSide * (0.13 + _rnd.nextDouble() * 0.05)).clamp(46.0, 110.0).toDouble();
      final double speed = (_size.height * (0.12 + level * 0.018)) * (0.85 + _rnd.nextDouble() * 0.3);
      _drops.add(_Drop(w, 0.08 + _rnd.nextDouble() * 0.84, -size, speed, size, _rnd.nextDouble() * 6.28));
    }
    for (final _Drop d in _drops) {
      if (d.pop >= 0) {
        d.pop += dt * 2.5;
      } else {
        d.y += d.vy * dt;
      }
    }
    // jatuh ke tanah
    final List<_Drop> landed = _drops.where((d) => d.pop < 0 && d.y > _size.height - d.size * 0.3).toList();
    for (final _Drop d in landed) {
      if (_mode > 0 && _target != null && identical(d.w, _target)) {
        _miss('Terlewat: ${d.w.word}');
      }
    }
    _drops.removeWhere((d) => d.pop > 1 || (d.pop < 0 && d.y > _size.height - d.size * 0.3));
    for (final List<Object> f in _floats) {
      f[3] = (f[3] as double) + dt;
    }
    _floats.removeWhere((f) => (f[3] as double) > 1.4);
    _frame.value++;
  }

  void _miss(String why) {
    _lives--;
    _streak = 0;
    HapticFeedback.mediumImpact();
    if (_lives <= 0) {
      _over = true;
      if (_score > best) best = _score;
      EnglishVoice.instance.speak('Game over! Your score is $_score.');
    }
    if (mounted) setState(() {});
  }

  void _tap(Offset p) {
    if (_over) return;
    for (int i = _drops.length - 1; i >= 0; i--) {
      final _Drop d = _drops[i];
      if (d.pop >= 0) continue;
      final Offset c = Offset(d.x * _size.width + math.sin(_time * 2 + d.phase) * 10, d.y);
      if ((c - p).distance < d.size * 0.62) {
        _hit(d, c);
        return;
      }
    }
  }

  void _hit(_Drop d, Offset at) {
    SystemSound.play(SystemSoundType.click);
    HapticFeedback.selectionClick();
    if (_mode == 0 || _target == null) {
      d.pop = 0;
      _floats.add(<Object>[d.w.word, at.dx, at.dy, 0.0, kEnAccent]);
      EnglishVoice.instance.speak(d.w.word);
      _score++;
      setState(() {});
      return;
    }
    if (identical(d.w, _target)) {
      d.pop = 0;
      _streak++;
      final int pts = 10 + math.min(_streak, 5) * 2;
      _score += pts;
      _floats.add(<Object>['✓ ${d.w.word} +$pts', at.dx, at.dy, 0.0, const Color(0xFF22C55E)]);
      EnglishVoice.instance.speak(_streak >= 3 ? 'Excellent! ${d.w.word}!' : 'Yes! ${d.w.word}!');
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted && !_over) _newTarget();
      });
    } else {
      d.wrong = true;
      d.pop = 0;
      _floats.add(<Object>['✗ ${d.w.word}', at.dx, at.dy, 0.0, const Color(0xFFEF4444)]);
      EnglishVoice.instance.speak('No, that is ${d.w.word.startsWith(RegExp('[aeiouAEIOU]')) ? 'an' : 'a'} ${d.w.word}.');
      _miss('Salah');
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          ProChip(label: '👆 Bebas: sentuh & dengar', selected: _mode == 0, onTap: () => _restart(0)),
          ProChip(label: '🎧 Dengar lalu sentuh', selected: _mode == 1, onTap: () => _restart(1)),
          ProChip(label: '📖 Baca lalu sentuh', selected: _mode == 2, onTap: () => _restart(2)),
          IconButton(tooltip: _running ? 'Jeda' : 'Lanjut', icon: Icon(_running ? Icons.pause_rounded : Icons.play_arrow_rounded), onPressed: () => setState(() => _running = !_running)),
          Text('Skor $_score · Level $level${_mode > 0 ? ' · ${'❤️' * math.max(0, _lives)}' : ''} · Terbaik $best', style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary)),
        ]),
        if (_mode > 0 && _target != null && !_over)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: EnCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: kEnAccent.withOpacity(0.12),
              child: Row(children: [
                Text(_mode == 1 ? '🎧 Sentuh gambar yang kamu dengar' : '📖 Sentuh gambar:', style: TextStyle(color: t.textSecondary)),
                const SizedBox(width: 8),
                if (_mode == 2) Text(_target!.word, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: t.textPrimary)),
                const Spacer(),
                EnSpeak('Find the ${_target!.word}.'),
              ]),
            ),
          ),
        const SizedBox(height: 6),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: LayoutBuilder(builder: (ctx, cons) {
              _size = Size(cons.maxWidth, cons.maxHeight);
              return Stack(fit: StackFit.expand, children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _tap(d.localPosition),
                  child: CustomPaint(painter: _RainPainter(this, _frame), size: Size.infinite),
                ),
                if (_over)
                  Container(
                    color: Colors.black54,
                    child: Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text('GAME OVER', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: Colors.white)),
                        Text('Skor $_score · Terbaik $best', style: const TextStyle(fontSize: 18, color: Colors.white70)),
                        const SizedBox(height: 12),
                        ProButton.filled(onPressed: () => _restart(_mode), icon: const Icon(Icons.replay_rounded), label: const Text('Main lagi')),
                      ]),
                    ),
                  ),
              ]);
            }),
          ),
        ),
      ],
    );
  }
}

class _RainPainter extends CustomPainter {
  final _FallingPicturesGameState g;
  _RainPainter(this.g, Listenable repaint) : super(repaint: repaint);

  static final Map<String, TextPainter> _emoji = <String, TextPainter>{};
  static TextPainter _e(String s) => _emoji.putIfAbsent(s, () => TextPainter(text: TextSpan(text: s, style: const TextStyle(fontSize: 64)), textDirection: TextDirection.ltr)..layout());

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), const [Color(0xFF7DD3FC), Color(0xFFE0F2FE)]));
    // awan
    for (int i = 0; i < 4; i++) {
      final double x = ((g._time * 12 + i * 260) % (s.width + 200)) - 100;
      final Offset o = Offset(x, 30.0 + i * 22);
      final Paint w = Paint()..color = Colors.white.withOpacity(0.85);
      c.drawCircle(o, 22, w);
      c.drawCircle(o + const Offset(22, 6), 18, w);
      c.drawCircle(o + const Offset(-20, 8), 16, w);
    }
    // tanah
    c.drawRect(Rect.fromLTWH(0, s.height - 26, s.width, 26), Paint()..color = const Color(0xFF65A30D));
    for (final _Drop d in g._drops) {
      final Offset o = Offset(d.x * s.width + math.sin(g._time * 2 + d.phase) * 10, d.y);
      final TextPainter tp = _e(d.w.emoji);
      double k = d.size / 64;
      double a = 1;
      if (d.pop >= 0) {
        k *= 1 + d.pop * 0.8;
        a = (1 - d.pop).clamp(0.0, 1.0);
      }
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(math.sin(g._time * 3 + d.phase) * 0.15);
      c.scale(k);
      if (a < 1) c.saveLayer(Rect.fromCenter(center: Offset.zero, width: 140, height: 140), Paint()..color = Color.fromRGBO(0, 0, 0, a));
      tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      if (a < 1) c.restore();
      c.restore();
    }
    for (final List<Object> f in g._floats) {
      final double age = f[3] as double;
      final TextPainter tp = TextPainter(
        text: TextSpan(text: f[0] as String, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: (f[4] as Color).withOpacity((1.4 - age).clamp(0.0, 1.0)), shadows: const [Shadow(color: Colors.white, blurRadius: 6)])),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset((f[1] as double) - tp.width / 2, (f[2] as double) - 40 - age * 50));
    }
  }

  @override
  bool shouldRepaint(covariant _RainPainter o) => false;
}

// ============================================================================
// 2. TEBAK GAMBAR (buram → jelas)
// ============================================================================
class GuessPictureGame extends StatefulWidget {
  final EnTheme theme;
  const GuessPictureGame({super.key, required this.theme});
  @override
  State<GuessPictureGame> createState() => _GuessPictureGameState();
}

class _GuessPictureGameState extends State<GuessPictureGame> with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(vsync: this, duration: const Duration(seconds: 6))..addListener(() => setState(() {}));
  final math.Random _rnd = math.Random();
  late EnWord _w;
  List<EnWord> _opts = <EnWord>[];
  EnWord? _picked;
  int _score = 0, _round = 0;

  @override
  void initState() {
    super.initState();
    _next();
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  void _next() {
    final List<EnWord> ws = widget.theme.words;
    _w = ws[_rnd.nextInt(ws.length)];
    final Set<EnWord> s = <EnWord>{_w};
    while (s.length < math.min(4, ws.length)) {
      s.add(ws[_rnd.nextInt(ws.length)]);
    }
    _opts = s.toList()..shuffle(_rnd);
    _picked = null;
    _round++;
    _reveal.forward(from: 0);
  }

  void _answer(EnWord o) {
    if (_picked != null) return;
    _reveal.stop();
    final bool ok = identical(o, _w);
    final int pts = ok ? (10 * (1 - _reveal.value) + 2).round() : 0;
    setState(() {
      _picked = o;
      _score += pts;
    });
    EnglishVoice.instance.speak(ok ? 'Correct! It is ${_art(_w.word)} ${_w.word}.' : 'It is ${_art(_w.word)} ${_w.word}.');
  }

  static String _art(String w) => RegExp(r'^[aeiouAEIOU]').hasMatch(w) ? 'an' : 'a';

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final double blur = _picked != null ? 0 : 22 * (1 - _reveal.value);
    final double zoom = _picked != null ? 1 : 3.2 - 2.2 * _reveal.value;
    return ListView(children: [
      Row(children: [
        Text('Ronde $_round', style: TextStyle(color: t.textSecondary)),
        const Spacer(),
        EnScoreBadge(_score, _round * 12),
      ]),
      const SizedBox(height: 8),
      EnCard(
        child: SizedBox(
          height: 220,
          child: ClipRect(
            child: Center(
              child: Transform.scale(
                scale: zoom,
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: blur + 0.01, sigmaY: blur + 0.01),
                  child: Text(_w.emoji, style: const TextStyle(fontSize: 120)),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      LinearProgressIndicator(value: _picked != null ? 1 : _reveal.value, color: kEnAccent),
      const SizedBox(height: 10),
      Text('Gambar apa ini? Semakin cepat menebak, semakin besar poinnya.', style: TextStyle(color: t.textSecondary)),
      const SizedBox(height: 8),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (final EnWord o in _opts)
          SizedBox(
            width: 200,
            child: EnOption(o.word, fontSize: 16, state: identical(_picked, o) ? identical(o, _w) : null, reveal: _picked != null && identical(o, _w), onTap: () => _answer(o)),
          ),
      ]),
      if (_picked != null) ...[
        const SizedBox(height: 10),
        EnCard(
          color: const Color(0xFF22C55E).withOpacity(0.08),
          child: Row(children: [
            Text(_w.emoji, style: const TextStyle(fontSize: 34)),
            const SizedBox(width: 10),
            Expanded(child: Text('${_w.word} ${_w.ipa} — ${_w.meaning}\n“${_w.example}”', style: TextStyle(color: t.textPrimary))),
            EnSpeak(_w.example),
          ]),
        ),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerRight, child: ProButton.filled(onPressed: () => setState(_next), icon: const Icon(Icons.arrow_forward_rounded), label: const Text('Berikutnya'))),
      ],
    ]);
  }
}

// ============================================================================
// 3. PASANGKAN (memori gambar ↔ kata)
// ============================================================================
class MemoryMatchGame extends StatefulWidget {
  final EnTheme theme;
  const MemoryMatchGame({super.key, required this.theme});
  @override
  State<MemoryMatchGame> createState() => _MemoryMatchGameState();
}

class _MemoryMatchGameState extends State<MemoryMatchGame> {
  final math.Random _rnd = math.Random();
  late List<(EnWord, bool)> _cards; // (kata, kartu gambar?)
  final Set<int> _open = <int>{}, _done = <int>{};
  int _moves = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    final List<EnWord> ws = List<EnWord>.from(widget.theme.words)..shuffle(_rnd);
    final List<EnWord> pick = ws.take(6).toList();
    _cards = [for (final EnWord w in pick) ...[(w, true), (w, false)]]..shuffle(_rnd);
    _open.clear();
    _done.clear();
    _moves = 0;
  }

  Future<void> _flip(int i) async {
    if (_busy || _open.contains(i) || _done.contains(i)) return;
    setState(() => _open.add(i));
    EnglishVoice.instance.speak(_cards[i].$1.word);
    if (_open.length == 2) {
      _moves++;
      final List<int> o = _open.toList();
      final bool match = identical(_cards[o[0]].$1, _cards[o[1]].$1) && _cards[o[0]].$2 != _cards[o[1]].$2;
      _busy = true;
      await Future<void>.delayed(const Duration(milliseconds: 850));
      if (!mounted) return;
      setState(() {
        if (match) _done.addAll(o);
        _open.clear();
        _busy = false;
      });
      if (match && _done.length == _cards.length) EnglishVoice.instance.speak('Well done! You finished in $_moves moves.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Text('Langkah: $_moves · Pasangan: ${_done.length ~/ 2}/6', style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary)),
        const Spacer(),
        ProButton.outlined(onPressed: () => setState(_deal), icon: const Icon(Icons.shuffle_rounded, size: 18), label: const Text('Acak ulang')),
      ]),
      const SizedBox(height: 8),
      Expanded(
        child: LayoutBuilder(builder: (ctx, cons) {
          final int cols = cons.maxWidth > 700 ? 6 : (cons.maxWidth > 420 ? 4 : 3);
          return GridView.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.1),
            itemCount: _cards.length,
            itemBuilder: (ctx, i) {
              final bool shown = _open.contains(i) || _done.contains(i);
              final (EnWord, bool) cd = _cards[i];
              return GestureDetector(
                onTap: () => _flip(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: _done.contains(i) ? const Color(0xFF22C55E).withOpacity(0.2) : (shown ? kEnAccent.withOpacity(0.16) : kEnAccent),
                    border: Border.all(color: _done.contains(i) ? const Color(0xFF22C55E) : kEnAccent),
                  ),
                  child: Center(
                    child: shown
                        ? (cd.$2 ? Text(cd.$1.emoji, style: const TextStyle(fontSize: 44)) : Padding(padding: const EdgeInsets.all(6), child: Text(cd.$1.word, textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: t.textPrimary))))
                        : const Text('?', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                ),
              );
            },
          );
        }),
      ),
    ]);
  }
}
