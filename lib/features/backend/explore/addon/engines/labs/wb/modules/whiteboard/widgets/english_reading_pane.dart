// ============================================================================
// LAB BAHASA INGGRIS — READING & LISTENING (gaya HUD, tanpa setState)
// 7 jenis teks · audio rekaman (MP3) atau suara perangkat · sorotan kata ·
// mode simak · struktur teks · glosarium ketuk · soal pemahaman.
// ============================================================================

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../utils/english/english_lab_data.dart';
import '../../../utils/english/english_voice.dart';
import 'english_emoji.dart';
import 'english_fx.dart';
import 'english_reading_audio.dart';

class EnReadingPane extends StatefulWidget {
  final ValueChanged<String>? toBoard;
  final VoidCallback? onBack;
  const EnReadingPane({super.key, this.toBoard, this.onBack});
  @override
  State<EnReadingPane> createState() => _EnReadingPaneState();
}

class _EnReadingPaneState extends State<EnReadingPane> {
  final ValueNotifier<int> _text = ValueNotifier<int>(0);
  final ValueNotifier<bool> _listenMode = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _structure = ValueNotifier<bool>(true);
  final ValueNotifier<Map<int, int>> _answers = ValueNotifier<Map<int, int>>(<int, int>{});
  final ValueNotifier<String?> _gloss = ValueNotifier<String?>(null);
  final Map<String, TapGestureRecognizer> _recs = <String, TapGestureRecognizer>{};
  final EnReadAudio _audio = EnReadAudio.instance;

  EnText get tx => EnglishLabData.texts[_text.value];

  @override
  void dispose() {
    _audio.stop();
    _clearRecs();
    for (final ValueNotifier<Object?> n in [_text, _listenMode, _structure, _answers, _gloss]) {
      n.dispose();
    }
    super.dispose();
  }

  void _clearRecs() {
    for (final TapGestureRecognizer r in _recs.values) {
      r.dispose();
    }
    _recs.clear();
  }

  void _select(int i) {
    _audio.stop();
    _clearRecs();
    _answers.value = <int, int>{};
    _gloss.value = null;
    _text.value = i;
  }

  TapGestureRecognizer _rec(String g) => _recs[g.toLowerCase()] ??= (TapGestureRecognizer()
    ..onTap = () {
      _gloss.value = g;
      EnglishVoice.instance.speak(g);
    });

  List<InlineSpan> _spans(String para, int offset, List<int>? range) {
    final List<InlineSpan> out = <InlineSpan>[];
    final String lower = para.toLowerCase();
    final List<List<int>> gl = <List<int>>[];
    tx.glossary.forEach((k, v) {
      final int i = lower.indexOf(k.toLowerCase());
      if (i >= 0) gl.add(<int>[i, i + k.length]);
    });
    String? glossAt(int pos) {
      for (final List<int> g in gl) {
        if (pos >= g[0] && pos < g[1]) return para.substring(g[0], g[1]);
      }
      return null;
    }

    final Color hl = EnFx.dark ? EnFx.cyan.withOpacity(0.28) : const Color(0xFF22D3EE).withOpacity(0.35);
    for (final Match m in RegExp(r"[A-Za-z’'-]+|[^A-Za-z’'-]+").allMatches(para)) {
      final String s = m.group(0)!;
      final int gs = offset + m.start, ge = offset + m.end;
      final bool hot = range != null && range[0] < ge && range[1] > gs && RegExp(r'[A-Za-z]').hasMatch(s);
      final String? g = glossAt(m.start);
      out.add(
        TextSpan(
          text: s,
          recognizer: g == null ? null : _rec(g),
          style: TextStyle(
            backgroundColor: hot ? hl : null,
            decoration: g != null ? TextDecoration.underline : null,
            decorationStyle: TextDecorationStyle.dotted,
            decorationColor: EnFx.cyanInk,
            color: g != null ? EnFx.indigoInk : EnFx.ink,
            fontWeight: g != null ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      );
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _text,
      builder: (_, ti, __) => EnFxStage(
        title: 'Reading · ${tx.genre}',
        onBack: widget.onBack,
        sheet: _sheet,
        sheetTitle: 'Teks & tampilan',
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
          children: [
            _titleCard(),
            const SizedBox(height: 10),
            _player(),
            const SizedBox(height: 12),
            _body(),
            ValueListenableBuilder<String?>(
              valueListenable: _gloss,
              builder: (_, g, __) => g == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: EnFxPanel(
                        active: true,
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(Icons.menu_book_rounded, size: 17, color: EnFx.cyanInk),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: g,
                                      style: TextStyle(fontWeight: FontWeight.w700, color: EnFx.ink),
                                    ),
                                    TextSpan(
                                      text: '  =  ${tx.glossary.entries.firstWhere((e) => e.key.toLowerCase() == g.toLowerCase(), orElse: () => MapEntry(g, '?')).value}',
                                      style: TextStyle(color: EnFx.body),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            EnFxIconBtn(Icons.close_rounded, tooltip: 'Tutup', size: 30, onTap: () => _gloss.value = null),
                          ],
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            EnFxLabel('Kosakata penting', trailing: '${tx.glossary.length} kata · ketuk untuk dengar'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final MapEntry<String, String> g in tx.glossary.entries)
                  EnFxChip(
                    '${g.key} · ${g.value}',
                    icon: Icons.volume_up_rounded,
                    onTap: () {
                      _gloss.value = g.key;
                      EnglishVoice.instance.speak(g.key);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 18),
            _questions(),
          ],
        ),
      ),
    );
  }

  Widget _sheet(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _text,
      builder: (_, ti, __) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EnFxSheetSection(
            'Teks',
            trailing: '${EnglishLabData.texts.length} teks',
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (int i = 0; i < EnglishLabData.texts.length; i++)
                  EnFxChip(
                    '${EnglishLabData.texts[i].genre} · ${EnglishLabData.texts[i].title}',
                    selected: i == ti,
                    onTap: () {
                      _select(i);
                      Navigator.of(context).maybePop();
                    },
                  ),
              ],
            ),
          ),
          EnFxSheetSection(
            'Tampilan',
            child: ListenableBuilder(
              listenable: Listenable.merge([_listenMode, _structure]),
              builder: (_, __) => Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  EnFxChip('Mode simak', icon: Icons.headphones_rounded, selected: _listenMode.value, onTap: () => _listenMode.value = !_listenMode.value),
                  EnFxChip('Label struktur', icon: Icons.account_tree_rounded, selected: _structure.value, onTap: () => _structure.value = !_structure.value),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _titleCard() {
    return EnFxPanel(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: EnFx.surface2,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: EnEmoji(tx.emoji, size: 36),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EnFxTag('${tx.genre} · ${tx.genreId}'),
                const SizedBox(height: 5),
                Text(tx.title, style: EnFx.h(17)),
                Text(tx.purpose, maxLines: 2, overflow: TextOverflow.ellipsis, style: EnFx.t(12)),
              ],
            ),
          ),
          if (widget.toBoard != null) EnFxIconBtn(Icons.edit_note_rounded, tooltip: 'Tulis ke papan', size: 36, onTap: () => widget.toBoard!('${tx.title} — ${tx.genre}\n${tx.parts.map((p) => '[${p[0]}] ${p[1]}').join('\n')}')),
        ],
      ),
    );
  }

  Widget _player() {
    return ListenableBuilder(
      listenable: Listenable.merge([_audio.state, _audio.recorded, _audio.textId, _listenMode, _structure]),
      builder: (_, __) {
        final bool mine = _audio.textId.value == tx.id;
        final EnReadState st = mine ? _audio.state.value : EnReadState.idle;
        final bool playing = st == EnReadState.playing, loading = st == EnReadState.loading;
        return EnFxPanel(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () => _audio.toggle(tx),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(gradient: EnFx.grad, borderRadius: BorderRadius.circular(14), boxShadow: EnFx.glow(0.18)),
                      child: loading
                          ? const Padding(
                              padding: EdgeInsets.all(13),
                              child: CircularProgressIndicator(strokeWidth: 2.4, color: EnFx.onGrad),
                            )
                          : Icon(playing ? (_audio.recorded.value ? Icons.pause_rounded : Icons.stop_rounded) : Icons.play_arrow_rounded, color: EnFx.onGrad, size: 26),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(loading ? 'Menyiapkan audio…' : (playing ? 'Sedang dibacakan' : (st == EnReadState.paused ? 'Dijeda' : 'Bacakan teks')), style: EnFx.h(13, w: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(mine && st != EnReadState.idle && !loading ? (_audio.recorded.value ? 'Audio rekaman' : 'Suara perangkat') : 'Kata yang dibaca akan disorot', style: EnFx.t(11)),
                      ],
                    ),
                  ),
                  if (_listenMode.value) EnFxPill('Mode simak', icon: Icons.headphones_rounded),
                ],
              ),
              if (mine && _audio.recorded.value && st != EnReadState.idle) ...[
                const SizedBox(height: 8),
                ValueListenableBuilder<double>(
                  valueListenable: _audio.progress,
                  builder: (_, p, __) => SliderTheme(
                    data: SliderTheme.of(context).copyWith(trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6), overlayShape: SliderComponentShape.noOverlay, activeTrackColor: EnFx.cyan, inactiveTrackColor: EnFx.line, thumbColor: EnFx.cyan),
                    child: Slider(value: p, onChanged: (v) => _audio.seekFraction(v)),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _body() {
    return ListenableBuilder(
      listenable: Listenable.merge([_listenMode, _structure, _answers]),
      builder: (_, __) {
        final bool allDone = _answers.value.length == tx.questions.length;
        if (_listenMode.value && !allDone) {
          return EnFxPanel(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Icon(Icons.headphones_rounded, color: EnFx.cyanInk),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Dengarkan teksnya dengan tombol putar, lalu jawab pertanyaan di bawah. Teks muncul setelah semua soal terjawab.', style: EnFx.t(13, color: EnFx.body)),
                ),
              ],
            ),
          );
        }
        return ValueListenableBuilder<List<int>?>(
          valueListenable: _audio.range,
          builder: (_, range, __) {
            final List<int>? r = _audio.textId.value == tx.id ? range : null;
            int off = 0;
            final List<Widget> paras = <Widget>[];
            for (final List<String> p in tx.parts) {
              paras.add(
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_structure.value)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: EnFxTag(p[0], color: EnFx.indigoInk),
                        ),
                      RichText(
                        text: TextSpan(
                          style: TextStyle(fontSize: 15.5, height: 1.65, color: EnFx.ink),
                          children: _spans(p[1], off, r),
                        ),
                      ),
                    ],
                  ),
                ),
              );
              off += p[1].length + 2;
            }
            return EnFxPanel(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: paras),
            );
          },
        );
      },
    );
  }

  Widget _questions() {
    return ValueListenableBuilder<Map<int, int>>(
      valueListenable: _answers,
      builder: (_, ans, __) {
        final int correct = ans.entries.where((e) => tx.questions[e.key].answer == e.value).length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EnFxLabel('Pertanyaan pemahaman', trailing: '$correct benar · ${ans.length}/${tx.questions.length} dijawab'),
            for (int qi = 0; qi < tx.questions.length; qi++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: EnFxPanel(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          EnFxTag('${qi + 1}'),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(tx.questions[qi].q, style: EnFx.h(13.5, w: FontWeight.w600)),
                          ),
                          EnFxSpeakButton(tx.questions[qi].q, size: 30),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (int o = 0; o < tx.questions[qi].options.length; o++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: EnFxOption(
                            '${String.fromCharCode(65 + o)}. ${tx.questions[qi].options[o]}',
                            state: ans[qi] == o ? o == tx.questions[qi].answer : null,
                            reveal: ans[qi] != null && o == tx.questions[qi].answer,
                            onTap: ans[qi] != null ? null : () => _answers.value = <int, int>{...ans, qi: o},
                          ),
                        ),
                      if (ans[qi] != null) Text(tx.questions[qi].why, style: EnFx.t(12, color: EnFx.body)),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
