// ============================================================================
// ARENA — LAWAN KOMPUTER (tanpa internet). Juga dipakai Duel Online bila
// 30 detik tidak menemukan lawan.
// Bot: mudah (akurasi ±55%, lambat) · sedang (±72%) · sulit (±90%, cepat).
// Skor per soal: benar 100 + bonus cepat s.d. 100. Tanpa setState.
// ============================================================================

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/arena_format.dart';

import '../../widgets/addon_notify.dart';
import 'arena_fx.dart';
import '../play/multi/multi_widgets.dart';
import 'arena_points.dart';

class ArenaBotLevel {
  final double accuracy, minDelay, maxDelay; // delay = bagian dari waktu soal
  const ArenaBotLevel(this.accuracy, this.minDelay, this.maxDelay);
  static ArenaBotLevel of(String l) => switch (l) {
        'mudah' => const ArenaBotLevel(0.55, 0.50, 0.95),
        'sulit' => const ArenaBotLevel(0.90, 0.15, 0.45),
        _ => const ArenaBotLevel(0.72, 0.30, 0.75),
      };
}

class ArenaBotScreen extends StatefulWidget {
  final String title, level;
  final List<ArenaQ> questions;
  final int seconds;
  final String? arenaId; // null = tanpa poin
  final String opponent;
  const ArenaBotScreen({super.key, required this.title, required this.questions, required this.seconds, required this.level, this.arenaId, this.opponent = 'Komputer'});

  static Future<void> open(BuildContext context, {required String title, required List<ArenaQ> questions, required int seconds, required String level, String? arenaId, String? opponent}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ArenaBotScreen(title: title, questions: questions, seconds: seconds, level: level, arenaId: arenaId, opponent: opponent ?? 'Komputer'),
      ));

  @override
  State<ArenaBotScreen> createState() => _ArenaBotScreenState();
}

class _ArenaBotScreenState extends State<ArenaBotScreen> with SingleTickerProviderStateMixin {
  final math.Random _rnd = math.Random();
  late final ArenaBotLevel _lv = ArenaBotLevel.of(widget.level);
  late final AnimationController _clock = AnimationController(vsync: this, duration: Duration(seconds: widget.seconds));

  final ValueNotifier<int> _idx = ValueNotifier<int>(0);
  final ValueNotifier<int?> _mine = ValueNotifier<int?>(null);
  final ValueNotifier<int?> _bot = ValueNotifier<int?>(null);
  final ValueNotifier<bool> _reveal = ValueNotifier<bool>(false);
  final ValueNotifier<(int, int)> _score = ValueNotifier<(int, int)>((0, 0));
  final ValueNotifier<bool> _done = ValueNotifier<bool>(false);
  int _myCorrect = 0, _botCorrect = 0;
  double _myAt = 0, _botAt = 0;
  Timer? _botTimer, _nextTimer;
  bool _awarded = false;

  @override
  void initState() {
    super.initState();
    _clock.addStatusListener((s) {
      if (s == AnimationStatus.completed) _doReveal();
    });
    _startQ();
  }

  @override
  void dispose() {
    _botTimer?.cancel();
    _nextTimer?.cancel();
    _clock.dispose();
    for (final ChangeNotifier n in [_idx, _mine, _bot, _reveal, _score, _done]) {
      n.dispose();
    }
    super.dispose();
  }

  ArenaQ get _q => widget.questions[_idx.value];

  void _startQ() {
    _mine.value = null;
    _bot.value = null;
    _reveal.value = false;
    _clock.forward(from: 0);
    final double f = _lv.minDelay + _rnd.nextDouble() * (_lv.maxDelay - _lv.minDelay);
    _botTimer?.cancel();
    _botTimer = Timer(Duration(milliseconds: (widget.seconds * 1000 * f).round()), () {
      if (!mounted || _reveal.value) return;
      final int n = _q.options.length;
      final bool right = _rnd.nextDouble() < _lv.accuracy;
      _bot.value = right ? _q.answer : ((_q.answer + 1 + _rnd.nextInt(math.max(1, n - 1))) % n);
      _botAt = _clock.value;
      if (_mine.value != null) _doReveal();
    });
  }

  void _pick(int i) {
    if (_mine.value != null || _reveal.value) return;
    HapticFeedback.selectionClick();
    _mine.value = i;
    _myAt = _clock.value;
    if (_bot.value != null) _doReveal();
  }

  static int _pts(bool ok, double at) => ok ? 100 + (100 * (1 - at)).round() : 0;

  void _doReveal() {
    if (_reveal.value || !mounted) return;
    _clock.stop();
    _botTimer?.cancel();
    _reveal.value = true;
    final bool me = _mine.value == _q.answer, bt = _bot.value == _q.answer;
    if (me) _myCorrect++;
    if (bt) _botCorrect++;
    me ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    _score.value = (_score.value.$1 + _pts(me, _myAt), _score.value.$2 + _pts(bt, _botAt));
    _nextTimer = Timer(const Duration(milliseconds: 1700), () {
      if (!mounted) return;
      if (_idx.value + 1 >= widget.questions.length) {
        _finish();
      } else {
        _idx.value++;
        _startQ();
      }
    });
  }

  void _finish() {
    _done.value = true;
    final (int a, int b) = _score.value;
    final int result = a.compareTo(b);
    if (!_awarded && widget.arenaId != null) {
      _awarded = true;
      final int pts = ArenaPoints.bot(correct: _myCorrect, result: result, level: widget.level);
      unawaited(ArenaPoints.award(arenaId: widget.arenaId!, points: pts, win: result > 0));
      AddonNotify.success(context, '+$pts poin', title: result > 0 ? 'Menang' : (result == 0 ? 'Seri' : 'Belum menang'));
    }
  }

  void _again() {
    widget.questions.shuffle(_rnd);
    _idx.value = 0;
    _score.value = (0, 0);
    _myCorrect = 0;
    _botCorrect = 0;
    _awarded = false;
    _done.value = false;
    _startQ();
  }

  @override
  Widget build(BuildContext context) {
    return MultiScaffold(
      title: 'Lawan Komputer · ${widget.title}',
      onBack: () => Navigator.of(context).maybePop(),
      body: ListenableBuilder(
        listenable: Listenable.merge([_idx, _mine, _bot, _reveal, _score, _done]),
        builder: (_, __) => _done.value ? _result() : _play(),
      ),
    );
  }

  Widget _scoreBar() {
    final (int a, int b) = _score.value;
    Widget side(String name, int s, bool answered, Color c, {bool right = false}) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: c.withOpacity(0.10), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ArenaFx.t(12, w: FontWeight.w600)),
              Row(mainAxisSize: MainAxisSize.min, children: [
                if (right && answered) Padding(padding: const EdgeInsets.only(right: 6), child: Icon(Icons.check_circle_rounded, size: 16, color: c)),
                Text('$s', style: ArenaFx.h(18)),
                if (!right && answered) Padding(padding: const EdgeInsets.only(left: 6), child: Icon(Icons.check_circle_rounded, size: 16, color: c)),
              ]),
            ]),
          ),
        );
    return Row(children: [
      side('Kamu', a, _mine.value != null, ArenaFx.orange),
      const SizedBox(width: 8),
      side(widget.opponent, b, _bot.value != null, ArenaFx.teal, right: true),
    ]);
  }

  Widget _play() {
    final ArenaQ q = _q;
    final bool rv = _reveal.value;
    return ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
      _scoreBar(),
      const SizedBox(height: 12),
      Row(children: [
        ArenaTag('Soal ${_idx.value + 1} / ${widget.questions.length}'),
        const SizedBox(width: 10),
        Expanded(
          child: AnimatedBuilder(
            animation: _clock,
            builder: (_, __) => ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(minHeight: 8, value: 1 - _clock.value, backgroundColor: ArenaFx.line, color: _clock.value > 0.7 ? ArenaFx.bad : ArenaFx.orange),
            ),
          ),
        ),
      ]),
      const SizedBox(height: 14),
      MultiFitText(q.q, style: ArenaFx.h(16), maxLines: 5),
      const SizedBox(height: 14),
      MultiOptionGrid(
        options: q.options,
        item: (i) => MultiOptionButton(
          index: i,
          text: q.options[i],
          minHeight: 62,
          selected: _mine.value == i,
          state: rv ? (i == q.answer ? true : (i == _mine.value ? false : null)) : null,
          dim: rv ? i != q.answer && i != _mine.value : (_mine.value != null && _mine.value != i),
          onTap: rv || _mine.value != null ? null : () => _pick(i),
        ),
      ),
      const SizedBox(height: 12),
      if (rv)
        Text(
          [
            _mine.value == q.answer ? 'Benar' : (_mine.value == null ? 'Waktu habis.' : 'Belum tepat.'),
            _bot.value == q.answer ? '${widget.opponent} benar.' : '${widget.opponent} salah.',
            if (q.explanation.isNotEmpty) q.explanation,
          ].join(' '),
          textAlign: TextAlign.center,
          style: ArenaFx.t(13, color: ArenaFx.body, w: FontWeight.w600),
        )
      else if (_mine.value != null)
        Text('Menunggu ${widget.opponent}…', textAlign: TextAlign.center, style: ArenaFx.t(13)),
    ]);
  }

  Widget _result() {
    final (int a, int b) = _score.value;
    final int r = a.compareTo(b);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Icon(r > 0 ? Icons.emoji_events_rounded : (r == 0 ? Icons.handshake_rounded : Icons.sentiment_neutral_rounded), size: 64, color: r > 0 ? const Color(0xFFF59E0B) : ArenaFx.orange),
            const SizedBox(height: 10),
            Text(r > 0 ? 'Kamu menang' : (r == 0 ? 'Seri' : '${widget.opponent} menang'), textAlign: TextAlign.center, style: ArenaFx.h(18)),
            const SizedBox(height: 16),
            _scoreBar(),
            const SizedBox(height: 10),
            Text('Benar: kamu $_myCorrect · ${widget.opponent} $_botCorrect dari ${widget.questions.length} soal', textAlign: TextAlign.center, style: ArenaFx.t(13)),
            const SizedBox(height: 20),
            ArenaButton('Main lagi', icon: Icons.replay_rounded, primary: true, expand: true, height: 50, onTap: _again),
            const SizedBox(height: 8),
            ArenaButton('Selesai', icon: Icons.check_rounded, expand: true, height: 46, onTap: () => Navigator.of(context).maybePop()),
          ]),
        ),
      ),
    );
  }
}
