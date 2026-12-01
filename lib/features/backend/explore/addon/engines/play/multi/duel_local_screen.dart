// ============================================================================
// DUEL SATU LAYAR — 2 pemain berhadapan di satu HP/tablet (tanpa internet)
// Layar dibagi: pemain atas (diputar 180°) vs pemain bawah. Soal sama,
// siapa benar duluan dapat poin. Salah → terkunci di soal itu.
//
// Kelancaran: tiap bagian punya pendengarnya sendiri (tidak membangun ulang
// seluruh layar tiap detik), waktu berjalan memakai AnimationController
// (bilah waktu halus), dan pergantian soal memakai transisi pudar + geser.
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../labs/wb/modules/whiteboard/widgets/english_fx.dart';
import 'multi_room.dart';
import 'multi_widgets.dart';

class DuelLocalScreen extends StatefulWidget {
  final String title;
  final List<MultiQuestion> questions;
  final int seconds;
  const DuelLocalScreen({super.key, required this.title, required this.questions, this.seconds = 15});

  static Future<void> open(BuildContext context, {required String title, required List<MultiQuestion> questions, int count = 10, int seconds = 15}) {
    final List<MultiQuestion> q = (List<MultiQuestion>.from(questions)..shuffle(math.Random())).take(count).toList();
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DuelLocalScreen(title: title, questions: q, seconds: seconds),
      ),
    );
  }

  @override
  State<DuelLocalScreen> createState() => _DuelLocalScreenState();
}

class _DuelLocalScreenState extends State<DuelLocalScreen> with TickerProviderStateMixin {
  final ValueNotifier<int> _idx = ValueNotifier<int>(0);
  final ValueNotifier<List<int>> _score = ValueNotifier<List<int>>(const [0, 0]);
  final ValueNotifier<List<bool>> _locked = ValueNotifier<List<bool>>(const [false, false]);

  /// null = berjalan · -1 = tidak ada yang benar · 0/1 = pemain yang benar
  final ValueNotifier<int?> _winner = ValueNotifier<int?>(null);
  final ValueNotifier<bool> _done = ValueNotifier<bool>(false);
  late final AnimationController _time =
      AnimationController(
        vsync: this,
        duration: Duration(seconds: widget.seconds),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed && _winner.value == null) _resolve(-1);
      });
  // jeda singkat setelah soal selesai — bilahnya terlihat terisi (bukan "menunggu" kosong)
  late final AnimationController _gap = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _advance();
    });

  /// Hasil soal yang sudah lewat — dipakai soal yang sedang memudar keluar
  /// agar tidak "berkedip" kembali aktif selama transisi.
  final Map<int, (int?, List<bool>)> _frozen = <int, (int?, List<bool>)>{};

  MultiQuestion get _q => widget.questions[_idx.value];

  @override
  void initState() {
    super.initState();
    _startQ();
  }

  @override
  void dispose() {
    _gap.dispose();
    _time.dispose();
    for (final ValueNotifier<Object?> n in [_idx, _score, _locked, _winner, _done]) {
      n.dispose();
    }
    super.dispose();
  }

  void _startQ() {
    _locked.value = const [false, false];
    _winner.value = null;
    _time.forward(from: 0);
  }

  void _tap(int player, int option) {
    if (_winner.value != null || _locked.value[player]) return;
    if (option == _q.answer) {
      HapticFeedback.lightImpact();
      _score.value = List<int>.from(_score.value)..[player] += 1;
      _resolve(player);
    } else {
      HapticFeedback.mediumImpact();
      final List<bool> l = List<bool>.from(_locked.value)..[player] = true;
      _locked.value = l;
      if (l.every((e) => e)) _resolve(-1);
    }
  }

  void _resolve(int who) {
    _time.stop();
    _winner.value = who;
    // salah semua / waktu habis → jeda lebih pendek
    _gap.duration = Duration(milliseconds: who >= 0 ? 1100 : 900);
    _gap.forward(from: 0);
  }

  void _advance() {
    if (!mounted) return;
    _frozen[_idx.value] = (_winner.value, _locked.value);
    if (_idx.value + 1 >= widget.questions.length) {
      _done.value = true;
    } else {
      _idx.value++;
      _startQ();
    }
  }

  void _restart() {
    _gap.stop();
    _frozen.clear();
    widget.questions.shuffle(math.Random());
    _score.value = const [0, 0];
    _idx.value = 0;
    _done.value = false;
    _startQ();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EnFx.bg,
      body: SafeArea(
        child: ValueListenableBuilder<bool>(
          valueListenable: _done,
          builder: (_, done, __) => AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: done
                ? KeyedSubtree(key: const ValueKey('hasil'), child: _result())
                : Column(
                    key: const ValueKey('main'),
                    children: [
                      Expanded(child: RotatedBox(quarterTurns: 2, child: _side(1))),
                      _middle(),
                      Expanded(child: _side(0)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ bilah tengah
  Widget _middle() {
    return Container(
      color: EnFx.surface,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              EnFxIconBtn(Icons.close_rounded, tooltip: 'Keluar', size: 36, onTap: () => Navigator.of(context).maybePop()),
              const SizedBox(width: 6),
              Expanded(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_idx, _time, _winner]),
                  builder: (_, __) {
                    final bool last = _idx.value + 1 >= widget.questions.length;
                    final String t = _winner.value != null ? (last ? 'Menghitung hasil…' : 'Soal berikutnya…') : 'Soal ${_idx.value + 1}/${widget.questions.length} · ${(widget.seconds * (1 - _time.value)).ceil()} dtk';
                    return Text(t, textAlign: TextAlign.center, style: EnFx.h(13));
                  },
                ),
              ),
              ValueListenableBuilder<List<int>>(
                valueListenable: _score,
                builder: (_, s, __) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RotatedBox(
                      quarterTurns: 2,
                      child: EnFxPill('${s[1]}', icon: Icons.star_rounded, color: MultiOpt.color(1)),
                    ),
                    const SizedBox(width: 6),
                    EnFxPill('${s[0]}', icon: Icons.star_rounded, color: MultiOpt.color(0)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // bilah waktu: halus 60 fps tanpa membangun ulang soal
          AnimatedBuilder(
            animation: Listenable.merge([_time, _gap, _winner]),
            builder: (_, __) {
              final bool waiting = _winner.value != null;
              final double v = waiting ? _gap.value : 1 - _time.value;
              return ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(minHeight: 5, value: v, backgroundColor: EnFx.line, color: waiting ? EnFx.good : (v < 0.25 ? EnFx.bad : EnFx.orange)),
              );
            },
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ sisi pemain
  Widget _side(int p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              EnFxTag(p == 0 ? 'Pemain bawah' : 'Pemain atas', color: MultiOpt.color(p)),
              const Spacer(),
              ListenableBuilder(listenable: Listenable.merge([_winner, _locked]), builder: (_, __) => _status(p)),
            ],
          ),
          const SizedBox(height: 6),
          // soal + pilihan berganti bersama dengan transisi (kunci = nomor soal)
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: _idx,
              builder: (_, i, __) => AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween<Offset>(begin: const Offset(0.06, 0), end: Offset.zero).animate(a),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(key: ValueKey<int>(i), child: _questionBlock(p, i)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _status(int p) {
    final int? w = _winner.value;
    final bool locked = _locked.value[p];
    String status = '';
    Color c = EnFx.body;
    if (w == p) {
      status = 'Benar! +1';
      c = EnFx.good;
    } else if (w != null && w >= 0) {
      status = 'Lawan lebih cepat';
    } else if (w == -1) {
      status = 'Tidak ada yang benar';
    } else if (w == null && locked) {
      status = 'Salah — tunggu soal berikutnya';
      c = EnFx.bad;
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: Text(
        status,
        key: ValueKey<String>(status),
        style: EnFx.t(12.5, color: c, w: FontWeight.w700),
      ),
    );
  }

  Widget _questionBlock(int p, int qi) {
    final MultiQuestion q = widget.questions[qi];
    return LayoutBuilder(
      builder: (_, box) {
        // soal maksimal ±32% tinggi area, sisanya untuk pilihan
        final double qMax = math.max(44, box.maxHeight * 0.32);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: qMax),
              child: MultiFitText(q.q, maxLines: 5, minSize: 12, style: EnFx.h(16.5)),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([_winner, _locked]),
                builder: (_, __) => _optionGrid(p, q, qi),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Pilihan mengisi seluruh area: 2 kolom × n baris, sel sama besar.
  Widget _optionGrid(int p, MultiQuestion q, int qi) {
    final (int?, List<bool>)? f = qi == _idx.value ? null : _frozen[qi];
    final int? w = f != null ? f.$1 : _winner.value;
    final bool locked = f != null ? f.$2[p] : _locked.value[p];
    final bool frozen = f != null;
    Widget cell(int i) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: SizedBox.expand(
          child: MultiOptionButton(
            index: i,
            text: q.options[i],
            minHeight: 0,
            state: w != null && i == q.answer ? true : null,
            dim: locked || (w != null && i != q.answer),
            onTap: (frozen || w != null || locked) ? null : () => _tap(p, i),
          ),
        ),
      ),
    );
    final int n = q.options.length;
    return Column(
      children: [
        for (int r = 0; r < (n + 1) ~/ 2; r++)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                cell(r * 2),
                if (r * 2 + 1 < n) cell(r * 2 + 1),
              ],
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------------ hasil
  Widget _result() {
    final List<int> s = _score.value;
    final String msg = s[0] == s[1] ? 'Seri!' : (s[0] > s[1] ? 'Pemain bawah menang!' : 'Pemain atas menang!');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events_rounded, size: 56, color: Color(0xFFF59E0B)),
            const SizedBox(height: 10),
            Text(msg, style: EnFx.h(22)),
            const SizedBox(height: 6),
            Text(
              'Bawah ${s[0]} — ${s[1]} Atas',
              style: EnFx.t(15, color: EnFx.body, w: FontWeight.w600),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                EnFxButton('Selesai', icon: Icons.check_rounded, onTap: () => Navigator.of(context).maybePop()),
                const SizedBox(width: 10),
                EnFxButton('Main lagi', icon: Icons.replay_rounded, primary: true, onTap: _restart),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
