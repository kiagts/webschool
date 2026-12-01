// ============================================================================
// LAB BAHASA INGGRIS — PREPOSISI LENGKAP (tempat · gerak · waktu · lainnya ·
// kolokasi) dengan panggung animasi, audio, tips & latihan. Tanpa setState.
// ============================================================================

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../utils/english/english_prep_data.dart';
import '../../../utils/english/english_voice.dart';
import 'english_fx.dart';
import 'english_fx_quiz.dart';
import 'english_prep_scene.dart';

class EnPrepPane extends StatefulWidget {
  final VoidCallback? onBack;
  final ValueChanged<String>? toBoard;
  const EnPrepPane({super.key, this.onBack, this.toBoard});
  @override
  State<EnPrepPane> createState() => _EnPrepPaneState();
}

class _EnPrepPaneState extends State<EnPrepPane> {
  static const List<String> _tabs = ['Tempat', 'Gerak', 'Waktu', 'Lainnya', 'Kolokasi'];
  final PrepEngine _engine = PrepEngine();
  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  final ValueNotifier<int> _sel = ValueNotifier<int>(0);
  final ValueNotifier<bool> _playing = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _autoVoice = ValueNotifier<bool>(true);
  final ValueNotifier<List<EnFxQ>?> _quiz = ValueNotifier<List<EnFxQ>?>(null);
  final ValueNotifier<String> _collocKind = ValueNotifier<String>('');
  final ValueNotifier<int> _collocSel = ValueNotifier<int>(0);
  Timer? _auto;
  int _spoken = -1, _token = 0;

  List<EnPrep> get _list => _tab.value < 4 ? EnPrepData.of(EnPrepGroup.values[_tab.value]) : const <EnPrep>[];
  EnPrep? get _cur => _list.isEmpty ? null : _list[_sel.value.clamp(0, _list.length - 1)];

  @override
  void initState() {
    super.initState();
    _engine.onArrive = _arrived;
    _engine.go(_list.first.scene);
  }

  @override
  void dispose() {
    _auto?.cancel();
    _engine.onArrive = null;
    _engine.dispose();
    for (final ValueNotifier<Object?> n in [_tab, _sel, _playing, _autoVoice, _quiz, _collocKind, _collocSel]) {
      n.dispose();
    }
    super.dispose();
  }

  void _arrived(String scene) {
    final EnPrep? p = _cur;
    if (p == null || p.scene != scene || _quiz.value != null) return;
    if (_spoken != _token && (_autoVoice.value || _playing.value)) {
      _spoken = _token;
      EnglishVoice.instance.speak(p.example);
    }
    if (_playing.value) {
      _auto?.cancel();
      _auto = Timer(const Duration(milliseconds: 3200), _advance);
    }
  }

  void _select(int i) {
    _sel.value = i;
    _token++;
    final EnPrep? p = _cur;
    if (p != null) _engine.go(p.scene);
  }

  void _setTab(int t) {
    _stopPlay();
    _quiz.value = null;
    _sel.value = 0;
    _token++;
    if (t < 4) _engine.go(_list.first.scene);
  }

  void _togglePlay() {
    if (_playing.value) {
      _stopPlay();
      return;
    }
    _playing.value = true;
    _select(_sel.value);
  }

  void _stopPlay() {
    _auto?.cancel();
    _playing.value = false;
  }

  void _advance() {
    if (!_playing.value) return;
    if (_sel.value >= _list.length - 1) {
      _stopPlay();
      return;
    }
    _select(_sel.value + 1);
  }

  // ------------------------------------------------------------------ kuis
  static String _blank(String sentence, String key) {
    final RegExp re = RegExp('\\b${RegExp.escape(key)}\\b', caseSensitive: false);
    final Match? m = re.firstMatch(sentence);
    if (m == null) return sentence;
    return sentence.replaceRange(m.start, m.end, '____');
  }

  /// Pasangan yang sama-sama benar di kalimat contoh → jangan jadi pengecoh.
  static const Map<String, List<String>> _near = {
    'within': ['in'],
    'in': ['within', 'inside'],
    'by': ['before', 'until', 'near', 'beside', 'next to'],
    'before': ['by'],
    'until': ['by', 'till'],
    'across': ['over', 'via'],
    'via': ['across', 'over', 'through'],
    'over': ['across', 'above', 'via'],
    'above': ['over'],
    'to': ['towards'],
    'towards': ['to'],
    'past': ['by'],
    'during': ['throughout', 'in'],
    'throughout': ['during'],
    'near': ['by', 'close to'],
    'beside': ['by', 'next to'],
    'next to': ['by', 'beside'],
    'under': ['below', 'beneath', 'underneath'],
    'because of': ['due to'],
    'due to': ['because of'],
    'despite': ['in spite of'],
    'in spite of': ['despite'],
  };

  void _exitQuiz() {
    _quiz.value = null;
    _token++;
    final EnPrep? p = _cur;
    if (p != null && _tab.value < 4) _engine.go(p.scene);
  }

  void _startQuiz() {
    _stopPlay();
    final math.Random r = math.Random();
    final List<EnFxQ> qs = <EnFxQ>[];
    if (_tab.value == 4) {
      const List<String> pool = ['in', 'at', 'of', 'on', 'for', 'to', 'with', 'about', 'from'];
      final List<EnColloc> items = [...EnPrepData.collocations]..shuffle(r);
      for (final EnColloc c in items.take(10)) {
        final String prompt = _blankColloc(c);
        final List<String> opts = <String>[
          c.prep,
          ...([...pool]
                ..remove(c.prep)
                ..shuffle(r))
              .take(3),
        ]..shuffle(r);
        qs.add(EnFxQ(prompt: prompt, hint: c.exampleId, options: opts, answer: opts.indexOf(c.prep), explain: '${c.phrase} = ${c.meaning}', speak: c.example));
      }
    } else {
      final List<EnPrep> list = _list;
      final List<EnPrep> pick = [...list]..shuffle(r);
      for (final EnPrep p in pick.take(math.min(10, list.length))) {
        final List<String> wrong = <String>{
          for (final EnPrep o in list)
            if (o.scene != p.scene && o.key != p.key && !(_near[p.key] ?? const <String>[]).contains(o.key) && !(_near[o.key] ?? const <String>[]).contains(p.key)) o.key,
        }.toList()..shuffle(r);
        final List<String> opts = <String>[p.key, ...wrong.take(3)]..shuffle(r);
        qs.add(
          EnFxQ(
            prompt: _blank(p.example, p.key),
            hint: p.exampleId,
            options: opts,
            answer: opts.indexOf(p.key),
            explain: '${p.word} = ${p.meaning}${p.tip == null ? '' : '. ${p.tip}'}',
            speak: p.example,
            visual: PrepStage(engine: _engine, height: 200),
          ),
        );
      }
    }
    _quiz.value = qs;
  }

  static String _blankColloc(EnColloc c) {
    final String low = c.example.toLowerCase();
    final String head = c.head.split(' ').last.toLowerCase();
    int from = low.indexOf(head.length > 4 ? head.substring(0, head.length - 1) : head);
    if (from < 0) from = 0;
    final RegExp re = RegExp('\\b${RegExp.escape(c.prep)}\\b', caseSensitive: false);
    final Match? m = re.allMatches(c.example).where((Match x) => x.start >= from).firstOrNull ?? re.firstMatch(c.example);
    if (m == null) return c.example;
    return c.example.replaceRange(m.start, m.end, '____');
  }

  // ------------------------------------------------------------------ UI
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<EnFxQ>?>(
      valueListenable: _quiz,
      builder: (_, quiz, __) {
        if (quiz != null) {
          final List<EnPrep> snap = _list;
          return EnFxStage(
            title: 'Latihan · ${_tabs[_tab.value]}',
            onBack: _exitQuiz,
            body: EnFxQuiz(
              title: 'Latihan · ${_tabs[_tab.value]}',
              questions: quiz,
              onExit: _exitQuiz,
              onRestart: _startQuiz,
              onQuestion: (i) {
                if (_tab.value >= 4 || i >= quiz.length) return;
                final String ans = quiz[i].options[quiz[i].answer];
                final EnPrep? p = snap.where((EnPrep e) => e.key == ans).firstOrNull;
                if (p != null) _engine.go(p.scene);
              },
            ),
          );
        }
        return ValueListenableBuilder<int>(
          valueListenable: _tab,
          builder: (_, t, __) => EnFxStage(
            title: 'Preposisi · ${_tabs[t]}',
            onBack: widget.onBack,
            sheet: _sheet,
            controls: [
              EnFxGroupBar(
                items: _tabs,
                value: _tab,
                onChanged: (i) {
                  _tab.value = i;
                  _setTab(i);
                },
              ),
              if (t < 4)
                EnFxStrip(items: [for (final EnPrep p in _list) p.word], selected: _sel, mono: true, onTap: _select)
              else
                EnFxStrip(
                  items: ['Semua', ...EnPrepData.collocKinds],
                  selected: _collocSel,
                  onTap: (i) {
                    _collocSel.value = i;
                    _collocKind.value = i == 0 ? '' : EnPrepData.collocKinds[i - 1];
                  },
                ),
            ],
            body: t == 4 ? _CollocView(kind: _collocKind, toBoard: widget.toBoard) : _PrepView(state: this),
            bottom: _bottomBar(t),
          ),
        );
      },
    );
  }

  /// Bottom sheet: hanya pengaturan yang jarang diganti (suara ditambahkan otomatis).
  Widget _sheet(BuildContext context) {
    return EnFxSheetSection(
      'Pemutaran',
      child: ValueListenableBuilder<bool>(
        valueListenable: _autoVoice,
        builder: (_, on, __) => Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            EnFxChip('Ucapkan otomatis saat memilih kata', icon: on ? Icons.volume_up_rounded : Icons.volume_off_rounded, selected: on, onTap: () => _autoVoice.value = !on),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar(int t) {
    if (t == 4)
      return EnFxBottomBar(
        children: [
          Expanded(
            child: EnFxButton('Latihan', icon: Icons.bolt_rounded, primary: true, expand: true, onTap: _startQuiz),
          ),
        ],
      );
    return EnFxBottomBar(
      children: [
        EnFxIconBtn(Icons.chevron_left_rounded, tooltip: 'Sebelumnya', size: 44, onTap: () => _select((_sel.value - 1 + _list.length) % _list.length)),
        Expanded(
          child: ValueListenableBuilder<bool>(
            valueListenable: _playing,
            builder: (_, on, __) => EnFxButton(on ? 'Berhenti' : 'Putar semua', icon: on ? Icons.stop_rounded : Icons.play_arrow_rounded, expand: true, onTap: _togglePlay),
          ),
        ),
        EnFxIconBtn(Icons.chevron_right_rounded, tooltip: 'Berikutnya', size: 44, onTap: () => _select((_sel.value + 1) % _list.length)),
        Expanded(
          child: EnFxButton('Latihan', icon: Icons.bolt_rounded, primary: true, expand: true, onTap: _startQuiz),
        ),
      ],
    );
  }
}

// ============================================================================
// TAMPILAN PREPOSISI (panggung + kalimat + pilihan kata + tips)
// ============================================================================
class _PrepView extends StatelessWidget {
  final _EnPrepPaneState state;
  const _PrepView({required this.state});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, box) {
        final bool wide = box.maxWidth >= 860;
        final Widget stage = _stage(wide ? 340 : math.min(300, box.maxHeight * 0.42));
        final Widget sentence = _sentence();
        final Widget extra = _extra();
        if (wide) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: ListView(children: [stage, const SizedBox(height: 12), sentence, const SizedBox(height: 12)])),
                const SizedBox(width: 14),
                Expanded(flex: 5, child: ListView(children: [extra, const SizedBox(height: 12), if (state._tab.value == 2) const _AtOnInGuide()])),
              ],
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
          children: [
            stage,
            const SizedBox(height: 10),
            sentence,
            const SizedBox(height: 12),
            extra,
            if (state._tab.value == 2) ...[const SizedBox(height: 12), const _AtOnInGuide()],
          ],
        );
      },
    );
  }

  Widget _stage(double h) {
    return Stack(
      children: [
        PrepStage(engine: state._engine, height: h),
        Positioned(
          left: 10,
          top: 10,
          child: ValueListenableBuilder<int>(
            valueListenable: state._sel,
            builder: (_, i, __) => EnFxTag('${state._cur?.key ?? ''} · ${i + 1}/${state._list.length}'),
          ),
        ),
        Positioned(
          right: 8,
          top: 8,
          child: EnFxIconBtn(
            Icons.replay_rounded,
            tooltip: 'Ulangi animasi',
            size: 34,
            onTap: () {
              state._token++;
              state._engine.replay();
            },
          ),
        ),
      ],
    );
  }

  Widget _sentence() {
    return ValueListenableBuilder<int>(
      valueListenable: state._sel,
      builder: (_, __, ___) {
        final EnPrep? p = state._cur;
        if (p == null) return const SizedBox.shrink();
        return EnFxPanel(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        EnFxHighlight(p.example, p.key),
                        const SizedBox(height: 4),
                        Text(p.exampleId, style: EnFx.t(12.5)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  EnFxSpeakButton(p.example),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  EnFxTag(p.word, color: EnFx.indigoInk),
                  Text(
                    p.meaning,
                    style: EnFx.t(12.5, color: EnFx.body, w: FontWeight.w500),
                  ),
                  if (state.widget.toBoard != null)
                    InkWell(
                      onTap: () => state.widget.toBoard!(p.example),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        child: Text(
                          'Tulis ke papan',
                          style: EnFx.t(11.5, color: EnFx.cyanInk, w: FontWeight.w500),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _extra() {
    return ValueListenableBuilder<int>(
      valueListenable: state._sel,
      builder: (_, __, ___) {
        final EnPrep? p = state._cur;
        final String? tip = p?.tip;
        if (tip == null) return const SizedBox.shrink();
        return EnFxPanel(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: EnFx.cyan.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                child: Icon(Icons.tips_and_updates_rounded, size: 15, color: EnFx.cyanInk),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Perhatikan', style: EnFx.h(12.5, w: FontWeight.w500)),
                    const SizedBox(height: 3),
                    Text(tip, style: EnFx.t(12.5, color: EnFx.body)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================================
// PANDUAN at / on / in (waktu) — ketuk contoh untuk melihat preposisinya
// ============================================================================
class _AtOnInGuide extends StatefulWidget {
  const _AtOnInGuide();
  @override
  State<_AtOnInGuide> createState() => _AtOnInGuideState();
}

class _AtOnInGuideState extends State<_AtOnInGuide> {
  static const List<List<String>> _items = [
    ['7 o\'clock', 'at', 'jam tertentu'],
    ['noon', 'at', 'momen tertentu'],
    ['night', 'at', 'ungkapan tetap: at night'],
    ['Monday', 'on', 'nama hari'],
    ['17 August', 'on', 'tanggal'],
    ['my birthday', 'on', 'hari khusus'],
    ['July', 'in', 'bulan'],
    ['2025', 'in', 'tahun'],
    ['the morning', 'in', 'bagian hari'],
    ['the rainy season', 'in', 'musim'],
    ['the 21st century', 'in', 'abad'],
    ['Monday morning', 'on', 'hari + bagian hari → on'],
  ];
  final ValueNotifier<int> _pick = ValueNotifier<int>(0);

  @override
  void dispose() {
    _pick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return EnFxPanel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const EnFxLabel('Panduan at · on · in'),
          Row(
            children: [
              for (final List<String> g in const [
                ['at', 'jam & momen'],
                ['on', 'hari & tanggal'],
                ['in', 'bulan, tahun, musim'],
              ])
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                    decoration: BoxDecoration(
                      color: EnFx.surface2,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Text(g[0], style: EnFx.mono(15, EnFx.cyanInk, weight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(g[1], textAlign: TextAlign.center, style: EnFx.t(10.5)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text('Coba: ketuk satu ungkapan', style: EnFx.t(11)),
          const SizedBox(height: 6),
          ValueListenableBuilder<int>(
            valueListenable: _pick,
            builder: (_, k, __) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (int i = 0; i < _items.length; i++) EnFxChip(_items[i][0], selected: i == k, onTap: () => _pick.value = i),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: EnFx.ink),
                          children: [
                            TextSpan(
                              text: _items[k][1],
                              style: TextStyle(color: EnFx.dark ? EnFx.cyan : const Color(0xFF0891B2)),
                            ),
                            TextSpan(text: ' ${_items[k][0]}'),
                            TextSpan(text: '  · ${_items[k][2]}', style: EnFx.t(12)),
                          ],
                        ),
                      ),
                    ),
                    EnFxSpeakButton('${_items[k][1]} ${_items[k][0]}', size: 36),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// KOLOKASI (kata sifat/kerja/benda + preposisi)
// ============================================================================
class _CollocView extends StatelessWidget {
  final ValueNotifier<String> kind;
  final ValueChanged<String>? toBoard;
  const _CollocView({required this.kind, this.toBoard});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: kind,
      builder: (_, k, __) {
        final List<EnColloc> items = [
          for (final EnColloc c in EnPrepData.collocations)
            if (k.isEmpty || c.kind == k) c,
        ];
        return LayoutBuilder(
          builder: (_, box) {
            final int cols = box.maxWidth >= 1100 ? 3 : (box.maxWidth >= 700 ? 2 : 1);
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 104),
                    delegate: SliverChildBuilderDelegate((_, i) => _CollocCard(items[i], toBoard: toBoard), childCount: items.length),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _CollocCard extends StatelessWidget {
  final EnColloc c;
  final ValueChanged<String>? toBoard;
  const _CollocCard(this.c, {this.toBoard});
  @override
  Widget build(BuildContext context) {
    return EnFxPanel(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      radius: 14,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text.rich(
                  TextSpan(
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: EnFx.ink),
                    children: [
                      TextSpan(text: '${c.head} '),
                      TextSpan(
                        text: c.prep,
                        style: TextStyle(color: EnFx.dark ? EnFx.cyan : const Color(0xFF0891B2)),
                      ),
                      TextSpan(text: '  ${c.meaning}', style: EnFx.t(11.5)),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  c.example,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EnFx.t(12.5, color: EnFx.body),
                ),
                Text(c.exampleId, maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.t(11)),
              ],
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              EnFxSpeakButton(c.example, size: 34),
              if (toBoard != null) ...[
                const SizedBox(height: 6),
                EnFxIconBtn(Icons.edit_note_rounded, tooltip: 'Tulis ke papan', size: 34, onTap: () => toBoard!(c.example)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
