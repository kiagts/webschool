// ============================================================================
// LAB BAHASA INGGRIS — PERMAINAN KOSAKATA (gaya HUD, tanpa setState)
// 1. Hujan Gambar  : gambar berjatuhan; disentuh → berbunyi. Mode bebas ·
//                    dengar & sentuh · baca & sentuh (nyawa, level, skor).
// 2. Tebak Gambar  : gambar buram makin jelas — tebak secepatnya.
// 3. Pasangkan     : memori kartu gambar ↔ kata (bersuara).
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../utils/english/english_lab_data.dart';
import '../../../utils/english/english_voice.dart';
import 'english_emoji.dart';
import 'english_fx.dart';

/// Skor game: (id tema, id game, skor, total).
typedef EnScoreFn = void Function(String themeId, String game, int score, int total);

class EnGamesPane extends StatefulWidget {
  final VoidCallback? onBack;

  /// Tema dari paket JSON (null = tema bawaan lab).
  final List<EnTheme>? themes;
  final EnScoreFn? onScore;
  final int initialGame;
  const EnGamesPane({super.key, this.onBack, this.themes, this.onScore, this.initialGame = 0});

  static const List<(String, String, IconData)> games = [
    ('falling_pictures', 'Hujan Gambar', Icons.water_drop_rounded),
    ('guess_picture', 'Tebak Gambar', Icons.image_search_rounded),
    ('memory_match', 'Pasangkan', Icons.grid_view_rounded),
  ];

  @override
  State<EnGamesPane> createState() => _EnGamesPaneState();
}

class _EnGamesPaneState extends State<EnGamesPane> {
  late final ValueNotifier<int> _game = ValueNotifier<int>(widget.initialGame.clamp(0, 2));
  final ValueNotifier<int> _theme = ValueNotifier<int>(0);
  final ValueNotifier<int> _rainMode = ValueNotifier<int>(0);
  late final List<EnTheme> themes = (widget.themes ?? EnglishLabData.allThemes).where((t) => t.words.length >= 4).toList();

  @override
  void initState() {
    super.initState();
    EnEmojiPack.ensure();
  }

  @override
  void dispose() {
    _game.dispose();
    _theme.dispose();
    _rainMode.dispose();
    super.dispose();
  }

  void _score(EnTheme th, String game, int s, int t) => widget.onScore?.call(th.id, game, s, t);

  @override
  Widget build(BuildContext context) {
    if (themes.isEmpty) {
      return EnFxStage(
        title: 'Permainan',
        onBack: widget.onBack,
        body: Center(child: Text('Belum ada tema kosakata (minimal 4 kata).', style: EnFx.t(13))),
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([_game, _theme, _rainMode]),
      builder: (_, __) {
        final EnTheme th = themes[_theme.value.clamp(0, themes.length - 1)];
        final int g = _game.value;
        return EnFxStage(
          title: EnGamesPane.games[g].$2,
          onBack: widget.onBack,
          sheet: _sheet,
          sheetTitle: g == 0 ? 'Tema & cara main' : 'Pilih tema',
          controls: [
            EnFxGroupBar(items: [for (final (String, String, IconData) x in EnGamesPane.games) x.$2], value: _game, onChanged: (i) => _game.value = i),
          ],
          actions: [
            Builder(
              builder: (ctx) => EnThemeButton(
                theme: th,
                onTap: () => EnFxSheet.show(ctx, title: g == 0 ? 'Tema & cara main' : 'Pilih tema', builder: _sheet),
              ),
            ),
          ],
          body: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: switch (g) {
              0 => EnRainGame(key: ValueKey<String>('rain_${th.id}_${_rainMode.value}'), theme: th, mode: _rainMode.value, onScore: (s, t) => _score(th, 'falling_pictures', s, t)),
              1 => EnGuessGame(key: ValueKey<String>('guess_${th.id}'), theme: th, onScore: (s, t) => _score(th, 'guess_picture', s, t)),
              _ => EnMemoryGame(key: ValueKey<String>('mem_${th.id}'), theme: th, onScore: (s, t) => _score(th, 'memory_match', s, t)),
            },
          ),
        );
      },
    );
  }

  Widget _sheet(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_game, _theme, _rainMode]),
      builder: (_, __) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_game.value == 0)
            EnFxSheetSection(
              'Cara main',
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (int m, String l, IconData ic) in const [(0, 'Bebas', Icons.touch_app_rounded), (1, 'Dengar lalu sentuh', Icons.hearing_rounded), (2, 'Baca lalu sentuh', Icons.menu_book_rounded)]) EnFxChip(l, icon: ic, selected: m == _rainMode.value, onTap: () => _rainMode.value = m),
                ],
              ),
            ),
          EnFxSheetSection(
            'Tema',
            trailing: '${themes.length} tema',
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (int i = 0; i < themes.length; i++)
                  _ThemeChip(
                    themes[i],
                    selected: i == _theme.value,
                    onTap: () {
                      _theme.value = i;
                      Navigator.of(context).maybePop();
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip tema bergambar (dipakai di bottom sheet).
class _ThemeChip extends StatelessWidget {
  final EnTheme theme;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeChip(this.theme, {required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
    color: selected ? EnFx.selFill : EnFx.surface2,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            EnEmoji(theme.emoji, size: 26),
            const SizedBox(width: 6),
            Text(
              theme.title,
              style: TextStyle(fontSize: 12.5, color: selected ? EnFx.cyanStrong : EnFx.body, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
            ),
          ],
        ),
      ),
    ),
  );
}

String _art(String w) => RegExp(r'^[aeiouAEIOU]').hasMatch(w) ? 'an' : 'a';

// ============================================================================
// 1. HUJAN GAMBAR
// ============================================================================
class _Drop {
  final EnWord w;
  final double x, vy, size, phase;
  double y;
  double pop = -1;
  bool wrong = false;
  _Drop(this.w, this.x, this.y, this.vy, this.size, this.phase);
}

class _Float {
  final String text;
  final Offset at;
  final Color color;
  double age = 0;
  _Float(this.text, this.at, this.color);
}

class EnRainGame extends StatefulWidget {
  final EnTheme theme;
  final int mode; // 0 bebas, 1 dengar, 2 baca
  final void Function(int score, int total)? onScore;
  const EnRainGame({super.key, required this.theme, this.mode = 0, this.onScore});
  @override
  State<EnRainGame> createState() => _RainGameState();
}

class _RainGameState extends State<EnRainGame> with SingleTickerProviderStateMixin {
  static int best = 0;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final List<_Drop> drops = <_Drop>[];
  final List<_Float> floats = <_Float>[];
  final math.Random _rnd = math.Random();
  final ValueNotifier<int> frame = ValueNotifier<int>(0);
  final ValueNotifier<int> _hud = ValueNotifier<int>(0);
  Size _size = const Size(600, 400);
  double _spawn = 0, time = 0, _acc = 0;
  late int _mode = widget.mode; // 0 bebas, 1 dengar, 2 baca
  bool _running = true, _over = false;
  int _score = 0, _lives = 3, _streak = 0;
  EnWord? _target;

  List<EnWord> get words => widget.theme.words;
  int get level => 1 + _score ~/ 50;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    if (_mode > 0) WidgetsBinding.instance.addPostFrameCallback((_) => _newTarget());
  }

  @override
  void dispose() {
    _ticker.dispose();
    frame.dispose();
    _hud.dispose();
    super.dispose();
  }

  void _restart(int mode) {
    _mode = mode;
    drops.clear();
    floats.clear();
    _score = 0;
    _lives = 3;
    _streak = 0;
    _over = false;
    _running = true;
    _target = null;
    _hud.value++;
    if (mode > 0) _newTarget();
  }

  void _newTarget() {
    EnWord t = words[_rnd.nextInt(words.length)];
    while (_target != null && words.length > 1 && identical(t, _target)) {
      t = words[_rnd.nextInt(words.length)];
    }
    _target = t;
    _hud.value++;
    if (_mode == 1) EnglishVoice.instance.speak('Find the ${t.word}.');
  }

  void _tick(Duration e) {
    final double dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = e;
    if (!_running || _over) return;
    time += dt;
    _spawn -= dt;
    final double interval = math.max(0.42, (_mode == 0 ? 0.9 : 1.15) - level * 0.07);
    if (_spawn <= 0) {
      _spawn = interval;
      EnWord w = words[_rnd.nextInt(words.length)];
      if (_target != null && _rnd.nextDouble() < 0.35) w = _target!;
      final double size = (_size.shortestSide * (0.13 + _rnd.nextDouble() * 0.05)).clamp(46.0, 110.0).toDouble();
      final double speed = (_size.height * (0.12 + level * 0.018)) * (0.85 + _rnd.nextDouble() * 0.3);
      drops.add(_Drop(w, 0.08 + _rnd.nextDouble() * 0.84, -size, speed, size, _rnd.nextDouble() * 6.28));
    }
    for (final _Drop d in drops) {
      if (d.pop >= 0) {
        d.pop += dt * 2.5;
      } else {
        d.y += d.vy * dt;
      }
    }
    final double floor = _size.height - 24;
    for (final _Drop d in drops) {
      if (d.pop < 0 && d.y > floor - d.size * 0.3 && _mode > 0 && _target != null && identical(d.w, _target)) _miss();
    }
    drops.removeWhere((d) => d.pop > 1 || (d.pop < 0 && d.y > floor - d.size * 0.3));
    for (final _Float f in floats) {
      f.age += dt;
    }
    floats.removeWhere((f) => f.age > 1.4);
    // HP lemah: gambar ulang ±30 fps (logika tetap halus)
    _acc += dt;
    if (_acc >= 1 / 31) {
      _acc = 0;
      frame.value++;
    }
  }

  void _miss() {
    _lives--;
    _streak = 0;
    HapticFeedback.mediumImpact();
    if (_lives <= 0) {
      _over = true;
      if (_score > best) best = _score;
      widget.onScore?.call(_score, math.max(_score, best));
      EnglishVoice.instance.speak('Game over! Your score is $_score.');
    }
    _hud.value++;
  }

  void _tap(Offset p) {
    if (_over) return;
    for (int i = drops.length - 1; i >= 0; i--) {
      final _Drop d = drops[i];
      if (d.pop >= 0) continue;
      final Offset c = Offset(d.x * _size.width + math.sin(time * 2 + d.phase) * 10, d.y);
      if ((c - p).distance < d.size * 0.62) {
        _hit(d, c);
        return;
      }
    }
  }

  void _hit(_Drop d, Offset at) {
    HapticFeedback.selectionClick();
    d.pop = 0;
    if (_mode == 0 || _target == null) {
      floats.add(_Float(d.w.word, at, EnFx.cyan));
      EnglishVoice.instance.speak(d.w.word);
      _score++;
    } else if (identical(d.w, _target)) {
      _streak++;
      final int pts = 10 + math.min(_streak, 5) * 2;
      _score += pts;
      floats.add(_Float('✓ ${d.w.word} +$pts', at, EnFx.good));
      EnglishVoice.instance.speak(_streak >= 3 ? 'Excellent! ${d.w.word}!' : 'Yes! ${d.w.word}!');
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted && !_over) _newTarget();
      });
    } else {
      d.wrong = true;
      floats.add(_Float('✗ ${d.w.word}', at, EnFx.bad));
      EnglishVoice.instance.speak('No, that is ${_art(d.w.word)} ${d.w.word}.');
      _miss();
    }
    _hud.value++;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _hud,
      builder: (_, __, ___) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              EnFxPill('$_score', icon: Icons.star_rounded),
              const SizedBox(width: 6),
              EnFxPill('Lv $level', color: EnFx.indigoInk),
              if (_mode > 0) ...[const SizedBox(width: 6), EnFxPill('${math.max(0, _lives)}', icon: Icons.favorite_rounded, color: EnFx.bad)],
              const Spacer(),
              Text('Terbaik $best', style: EnFx.t(11)),
              const SizedBox(width: 8),
              EnFxIconBtn(
                _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                tooltip: _running ? 'Jeda' : 'Lanjut',
                size: 36,
                onTap: () {
                  _running = !_running;
                  _hud.value++;
                },
              ),
            ],
          ),
          if (_mode > 0 && _target != null && !_over)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: EnFxPanel(
                active: true,
                padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                child: Row(
                  children: [
                    Text(_mode == 1 ? 'Sentuh gambar yang kamu dengar' : 'Sentuh gambar:', style: EnFx.t(12.5)),
                    const SizedBox(width: 8),
                    if (_mode == 2)
                      Flexible(
                        child: Text(_target!.word, overflow: TextOverflow.ellipsis, style: EnFx.h(20)),
                      ),
                    const Spacer(),
                    EnFxSpeakButton('Find the ${_target!.word}.', size: 34),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: LayoutBuilder(
                builder: (_, cons) {
                  _size = Size(cons.maxWidth, cons.maxHeight);
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => _tap(d.localPosition),
                        child: RepaintBoundary(child: CustomPaint(painter: _RainPainter(this, EnFx.dark))),
                      ),
                      if (_over)
                        ColoredBox(
                          color: Colors.black.withOpacity(0.55),
                          child: Center(
                            child: EnFxPanel(
                              active: true,
                              padding: const EdgeInsets.all(22),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Permainan selesai',
                                    style: EnFx.t(13, color: EnFx.body, w: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '$_score',
                                    style: TextStyle(fontSize: 44, fontWeight: FontWeight.w700, color: EnFx.cyanInk),
                                  ),
                                  Text('Terbaik $best', style: EnFx.t(12)),
                                  const SizedBox(height: 14),
                                  EnFxButton('Main lagi', icon: Icons.replay_rounded, primary: true, onTap: () => _restart(_mode)),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RainPainter extends CustomPainter {
  final _RainGameState g;
  final bool dark;
  _RainPainter(this.g, this.dark) : super(repaint: g.frame);

  static final Map<String, TextPainter> _labels = <String, TextPainter>{};

  @override
  void paint(Canvas c, Size s) {
    final List<Color> sky = dark ? const [Color(0xFF0B1226), Color(0xFF14213D)] : const [Color(0xFFBAE6FD), Color(0xFFF0F9FF)];
    c.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), sky));
    // bintang (gelap) / awan (terang)
    if (dark) {
      final Paint st = Paint()..color = Colors.white.withOpacity(0.5);
      for (int i = 0; i < 40; i++) {
        final double x = (i * 97.0) % s.width, y = (i * 53.0) % (s.height * 0.7);
        c.drawCircle(Offset(x, y), (0.6 + (i % 3) * 0.4) * (0.6 + 0.4 * math.sin(g.time * 2 + i)), st);
      }
    } else {
      final Paint w = Paint()..color = Colors.white.withOpacity(0.9);
      for (int i = 0; i < 4; i++) {
        final double x = ((g.time * 12 + i * 260) % (s.width + 200)) - 100;
        final Offset o = Offset(x, 30.0 + i * 22);
        c.drawCircle(o, 22, w);
        c.drawCircle(o + const Offset(22, 6), 18, w);
        c.drawCircle(o + const Offset(-20, 8), 16, w);
      }
    }
    // tanah
    final Rect ground = Rect.fromLTWH(0, s.height - 24, s.width, 24);
    c.drawRect(ground, Paint()..color = dark ? const Color(0xFF15304A) : const Color(0xFF86EFAC));
    c.drawRect(Rect.fromLTWH(0, s.height - 24, s.width, 1.5), Paint()..shader = EnFx.grad.createShader(ground));
    for (final _Drop d in g.drops) {
      final Offset o = Offset(d.x * s.width + math.sin(g.time * 2 + d.phase) * 10, d.y);
      double k = d.size;
      double a = 1;
      if (d.pop >= 0) {
        k *= 1 + d.pop * 0.8;
        a = (1 - d.pop).clamp(0.0, 1.0);
        if (!d.wrong)
          c.drawCircle(
            o,
            d.size * 0.5 * (1 + d.pop),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = EnFx.cyan.withOpacity(a * 0.8),
          );
      }
      EnPic.paint(c, d.w.emoji, d.w.image, o, k, opacity: a, rotation: math.sin(g.time * 3 + d.phase) * 0.15);
    }
    for (final _Float f in g.floats) {
      final double al = (1.4 - f.age).clamp(0.0, 1.0);
      final String key = '${f.text}|${f.color.value}';
      final TextPainter tp = _labels[key] ??= (TextPainter(
        text: TextSpan(
          text: f.text,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: f.color,
            shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout());
      if (_labels.length > 120) _labels.clear();
      c.saveLayer(Rect.fromLTWH(f.at.dx - tp.width, f.at.dy - 120, tp.width * 2, 140), Paint()..color = Color.fromRGBO(0, 0, 0, al));
      tp.paint(c, Offset(f.at.dx - tp.width / 2, f.at.dy - 40 - f.age * 50));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _RainPainter o) => o.dark != dark;
}

// ============================================================================
// 2. TEBAK GAMBAR (buram → jelas)
// ============================================================================
class EnGuessGame extends StatefulWidget {
  final EnTheme theme;
  final void Function(int score, int total)? onScore;
  const EnGuessGame({super.key, required this.theme, this.onScore});
  @override
  State<EnGuessGame> createState() => _GuessGameState();
}

class _GuessGameState extends State<EnGuessGame> with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  final math.Random _rnd = math.Random();
  final ValueNotifier<EnWord?> _picked = ValueNotifier<EnWord?>(null);
  final ValueNotifier<int> _round = ValueNotifier<int>(0);
  late EnWord _w;
  List<EnWord> _opts = <EnWord>[];
  int _score = 0, _right = 0;

  @override
  void initState() {
    super.initState();
    _next();
  }

  @override
  void dispose() {
    _reveal.dispose();
    _picked.dispose();
    _round.dispose();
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
    _picked.value = null;
    _round.value++;
    _reveal.forward(from: 0);
  }

  void _answer(EnWord o) {
    if (_picked.value != null) return;
    _reveal.stop();
    final bool ok = identical(o, _w);
    _score += ok ? (10 * (1 - _reveal.value) + 2).round() : 0;
    if (ok) _right++;
    widget.onScore?.call(_right, _round.value);
    ok ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    _picked.value = o;
    EnglishVoice.instance.speak(ok ? 'Correct! It is ${_art(_w.word)} ${_w.word}.' : 'It is ${_art(_w.word)} ${_w.word}.');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_picked, _round]),
      builder: (_, __) {
        final EnWord? picked = _picked.value;
        return ListView(
          children: [
            Row(
              children: [
                EnFxTag('Ronde ${_round.value}'),
                const SizedBox(width: 6),
                EnFxTag('Skor $_score', color: EnFx.indigoInk),
                const Spacer(),
                Text('Makin cepat menebak, makin besar poinnya', style: EnFx.t(11)),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              height: 230,
              decoration: BoxDecoration(
                color: EnFx.stage,
                borderRadius: BorderRadius.circular(18),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: EnFxDots(EnFx.dots)),
                  Center(
                    child: AnimatedBuilder(
                      animation: _reveal,
                      builder: (_, child) {
                        final double r = picked != null ? 1 : _reveal.value;
                        final double blur = 22 * (1 - r);
                        return Transform.scale(
                          scale: 3.2 - 2.2 * r,
                          child: ImageFiltered(
                            imageFilter: ui.ImageFilter.blur(sigmaX: blur + 0.01, sigmaY: blur + 0.01),
                            child: child,
                          ),
                        );
                      },
                      child: EnPic(emoji: _w.emoji, image: _w.image, size: 130),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            AnimatedBuilder(
              animation: _reveal,
              builder: (_, __) => ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Stack(
                  children: [
                    Container(height: 4, color: EnFx.line),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: picked != null ? 1 : _reveal.value,
                      child: Container(height: 4, decoration: BoxDecoration(gradient: EnFx.grad)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (_, box) {
                final int cols = box.maxWidth >= 560 ? 2 : 1;
                final double cw = (box.maxWidth - (cols - 1) * 8) / cols;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final EnWord o in _opts)
                      SizedBox(
                        width: cw,
                        child: EnFxOption(o.word, state: identical(picked, o) ? identical(o, _w) : null, reveal: picked != null && identical(o, _w), onTap: picked != null ? null : () => _answer(o)),
                      ),
                  ],
                );
              },
            ),
            if (picked != null) ...[
              const SizedBox(height: 10),
              EnFxPanel(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    EnPic(emoji: _w.emoji, image: _w.image, size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('${_w.word} ${_w.ipa} — ${_w.meaning}\n"${_w.example}"', style: EnFx.t(12.5, color: EnFx.body)),
                    ),
                    EnFxSpeakButton(_w.example, size: 34),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              EnFxButton('Berikutnya', icon: Icons.arrow_forward_rounded, primary: true, expand: true, onTap: _next),
            ],
          ],
        );
      },
    );
  }
}

// ============================================================================
// 3. PASANGKAN (memori gambar ↔ kata)
// ============================================================================
class EnMemoryGame extends StatefulWidget {
  final EnTheme theme;
  final void Function(int score, int total)? onScore;
  const EnMemoryGame({super.key, required this.theme, this.onScore});
  @override
  State<EnMemoryGame> createState() => _MemoryGameState();
}

class _MemoryGameState extends State<EnMemoryGame> {
  final math.Random _rnd = math.Random();
  late List<(EnWord, bool)> _cards; // (kata, kartu gambar?)
  final ValueNotifier<Set<int>> _open = ValueNotifier<Set<int>>(<int>{});
  final ValueNotifier<Set<int>> _done = ValueNotifier<Set<int>>(<int>{});
  final ValueNotifier<int> _moves = ValueNotifier<int>(0);
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  @override
  void dispose() {
    _open.dispose();
    _done.dispose();
    _moves.dispose();
    super.dispose();
  }

  void _deal() {
    final List<EnWord> ws = List<EnWord>.from(widget.theme.words)..shuffle(_rnd);
    _cards = [
      for (final EnWord w in ws.take(math.min(6, ws.length))) ...[(w, true), (w, false)],
    ]..shuffle(_rnd);
    _open.value = <int>{};
    _done.value = <int>{};
    _moves.value = 0;
  }

  Future<void> _flip(int i) async {
    if (_busy || _open.value.contains(i) || _done.value.contains(i)) return;
    _open.value = {..._open.value, i};
    EnglishVoice.instance.speak(_cards[i].$1.word);
    if (_open.value.length == 2) {
      _moves.value++;
      final List<int> o = _open.value.toList();
      final bool match = identical(_cards[o[0]].$1, _cards[o[1]].$1) && _cards[o[0]].$2 != _cards[o[1]].$2;
      _busy = true;
      await Future<void>.delayed(const Duration(milliseconds: 850));
      if (!mounted) return;
      if (match) _done.value = {..._done.value, ...o};
      _open.value = <int>{};
      _busy = false;
      if (match && _done.value.length == _cards.length) {
        EnglishVoice.instance.speak('Well done! You finished in ${_moves.value} moves.');
        final int pairs = _cards.length ~/ 2;
        // skor: makin sedikit langkah makin tinggi (maks = jumlah pasangan)
        widget.onScore?.call(math.max(1, pairs - math.max(0, _moves.value - pairs) ~/ 2), pairs);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_open, _done, _moves]),
      builder: (_, __) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              EnFxTag('Langkah ${_moves.value}'),
              const SizedBox(width: 6),
              EnFxTag('Pasangan ${_done.value.length ~/ 2}/${_cards.length ~/ 2}', color: EnFx.indigoInk),
              const Spacer(),
              EnFxButton('Acak ulang', icon: Icons.shuffle_rounded, height: 36, onTap: _deal),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: LayoutBuilder(
              builder: (_, cons) {
                final int cols = cons.maxWidth > 700 ? 6 : (cons.maxWidth > 420 ? 4 : 3);
                return GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.05),
                  itemCount: _cards.length,
                  itemBuilder: (_, i) {
                    final bool done = _done.value.contains(i);
                    final bool shown = _open.value.contains(i) || done;
                    final (EnWord, bool) cd = _cards[i];
                    return GestureDetector(
                      onTap: () => _flip(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: shown ? null : EnFx.grad,
                          color: shown ? (done ? EnFx.good.withOpacity(0.12) : EnFx.surface) : null,
                          boxShadow: shown && !done ? EnFx.glow(0.12) : null,
                        ),
                        child: Center(
                          child: shown
                              ? (cd.$2
                                    ? EnPic(emoji: cd.$1.emoji, image: cd.$1.image, size: 52)
                                    : Padding(
                                        padding: const EdgeInsets.all(6),
                                        child: Text(cd.$1.word, textAlign: TextAlign.center, style: EnFx.h(15)),
                                      ))
                              : Text('?', style: EnFx.mono(28, EnFx.onGrad, weight: FontWeight.w700)),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Tombol tema di kanan atas: emoji + nama tema, ketuk untuk ganti tema.
class EnThemeButton extends StatelessWidget {
  final EnTheme theme;
  final VoidCallback onTap;
  const EnThemeButton({super.key, required this.theme, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: EnFx.surface2,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              EnEmoji(theme.emoji, size: 24),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  theme.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: EnFx.ink),
                ),
              ),
              Icon(Icons.expand_more_rounded, size: 18, color: EnFx.sub),
            ],
          ),
        ),
      ),
    );
  }
}
