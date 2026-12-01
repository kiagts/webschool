// ============================================================================
// LAB BAHASA INGGRIS — KOSAKATA BERGAMBAR (gaya HUD, tanpa setState)
// Kartu bolak-balik · kuis dengar · kuis gambar · eja kata. Gambar 3D dari
// paket emoji (EnEmoji), suara dari EnglishVoice.
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../utils/english/english_grammar.dart';
import '../../../utils/english/english_lab_data.dart';
import '../../../utils/english/english_voice.dart';
import 'english_emoji.dart';
import 'english_fx.dart';
import 'english_games_pane.dart';

/// Keadaan satu soal kuis kosakata.
class _VQ {
  final int qi;
  final List<int> opts;
  final int? picked;
  final bool? spellOk;
  const _VQ(this.qi, this.opts, {this.picked, this.spellOk});
  bool get answered => picked != null || spellOk != null;
}

class EnVocabPane extends StatefulWidget {
  final ValueChanged<String>? toBoard;
  final VoidCallback? onBack;

  /// Tema dari paket JSON (null = tema bawaan lab).
  final List<EnTheme>? themes;

  /// Skor (id tema, mode, skor, total) — dipakai engine materi.
  final EnScoreFn? onScore;

  /// true = game (Hujan, Tebak, Pasangkan) ikut tampil sebagai mode.
  final bool includeGames;
  final String title;

  /// Batasi mode yang tampil (id mode, mis. ["listen_quiz"]). null = semua.
  final List<String>? onlyModes;
  final String? initialMode;
  const EnVocabPane({super.key, this.toBoard, this.onBack, this.themes, this.onScore, this.includeGames = false, this.title = 'Kosakata', this.onlyModes, this.initialMode});
  @override
  State<EnVocabPane> createState() => _EnVocabPaneState();
}

class _EnVocabPaneState extends State<EnVocabPane> {
  /// (id, label, ikon, kode) — kode 0 kartu · 1 dengar · 2 gambar · 3 eja · 4–6 game
  static const List<(String, String, IconData, int)> _allModes = [
    ('cards', 'Kartu', Icons.style_rounded, 0),
    ('listen_quiz', 'Kuis dengar', Icons.hearing_rounded, 1),
    ('picture_quiz', 'Kuis gambar', Icons.image_search_rounded, 2),
    ('spell', 'Eja kata', Icons.keyboard_rounded, 3),
    ('falling_pictures', 'Hujan Gambar', Icons.water_drop_rounded, 4),
    ('guess_picture', 'Tebak Gambar', Icons.blur_on_rounded, 5),
    ('memory_match', 'Pasangkan', Icons.grid_view_rounded, 6),
  ];
  final ValueNotifier<int> _theme = ValueNotifier<int>(0);
  late final ValueNotifier<String> _modeId = ValueNotifier<String>(widget.initialMode ?? widget.onlyModes?.first ?? 'cards');
  final ValueNotifier<Set<int>> _flipped = ValueNotifier<Set<int>>(<int>{});
  final ValueNotifier<int> _modeI = ValueNotifier<int>(0); // posisi mode di deretan (selalu tampil)
  final ValueNotifier<_VQ?> _q = ValueNotifier<_VQ?>(null);
  final ValueNotifier<(int, int)> _score = ValueNotifier<(int, int)>((0, 0));
  final TextEditingController _spell = TextEditingController();
  final math.Random _rnd = math.Random();
  late final List<EnTheme> _themes = (widget.themes ?? EnglishLabData.allThemes).where((t) => t.words.isNotEmpty).toList();

  EnTheme get th => _themes[_theme.value.clamp(0, _themes.length - 1)];

  bool _allowed(EnTheme t, String id) => switch (id) {
    'picture_quiz' => t.allows('picture_quiz') || t.allows('listen_quiz'),
    'spell' => t.allows('spell') || t.allows('listen_quiz'),
    'guess_picture' => t.allows('guess_picture') || t.allows('picture_quiz') || t.allows('falling_pictures'),
    _ => t.allows(id),
  };

  List<(String, String, IconData, int)> get _modes {
    final List<(String, String, IconData, int)> l = [
      for (final m in _allModes)
        if ((m.$4 < 4 || widget.includeGames) && (widget.onlyModes == null || widget.onlyModes!.contains(m.$1)) && (widget.onlyModes != null || _allowed(th, m.$1)) && (m.$4 < 4 || th.words.length >= 4)) m,
    ];
    return l.isEmpty ? [_allModes.first] : l;
  }

  (String, String, IconData, int) get _cur => _modes.firstWhere((m) => m.$1 == _modeId.value, orElse: () => _modes.first);
  int get _code => _cur.$4;

  @override
  void initState() {
    super.initState();
    EnEmojiPack.ensure();
    _theme.addListener(_syncMode);
    _modeId.addListener(_syncMode);
    _syncMode();
    if (_themes.isNotEmpty && _code >= 1 && _code <= 3)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _newQuestion();
      });
  }

  @override
  void dispose() {
    _spell.dispose();
    for (final ValueNotifier<Object?> n in [_theme, _modeId, _flipped, _q, _score, _modeI]) {
      n.dispose();
    }
    super.dispose();
  }

  void _syncMode() {
    if (_themes.isNotEmpty) _modeI.value = _modes.indexWhere((m) => m.$1 == _cur.$1);
  }

  void _openThemes(BuildContext ctx) => EnFxSheet.show(ctx, title: 'Pilih tema', builder: _sheet);

  void _newQuestion() {
    final int n = th.words.length;
    final int qi = _rnd.nextInt(n);
    final Set<int> s = <int>{qi};
    while (s.length < math.min(4, n)) {
      s.add(_rnd.nextInt(n));
    }
    _spell.clear();
    _q.value = _VQ(qi, s.toList()..shuffle(_rnd));
    if (_code == 1) EnglishVoice.instance.speak(th.words[qi].word);
  }

  void _setMode(String id) {
    _modeId.value = id;
    _score.value = (0, 0);
    _flipped.value = <int>{};
    if (_code >= 1 && _code <= 3) _newQuestion();
  }

  void _setTheme(int i) {
    _theme.value = i;
    _flipped.value = <int>{};
    _score.value = (0, 0);
    if (!_modes.any((m) => m.$1 == _modeId.value)) _modeId.value = _modes.first.$1;
    if (_code >= 1 && _code <= 3) _newQuestion();
  }

  void _report() {
    final (int, int) sc = _score.value;
    widget.onScore?.call(th.id, _cur.$1, sc.$1, sc.$2);
  }

  void _answer(int o) {
    final _VQ? q = _q.value;
    if (q == null || q.answered) return;
    final bool ok = o == q.qi;
    ok ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    _q.value = _VQ(q.qi, q.opts, picked: o);
    _score.value = (_score.value.$1 + (ok ? 1 : 0), _score.value.$2 + 1);
    _report();
    EnglishVoice.instance.speak(th.words[q.qi].word);
  }

  void _checkSpell() {
    final _VQ? q = _q.value;
    if (q == null || q.answered) return;
    final bool ok = EnglishGrammar.norm(_spell.text) == EnglishGrammar.norm(th.words[q.qi].word);
    _q.value = _VQ(q.qi, q.opts, spellOk: ok);
    _score.value = (_score.value.$1 + (ok ? 1 : 0), _score.value.$2 + 1);
    _report();
    EnglishVoice.instance.speak(th.words[q.qi].word);
  }

  @override
  Widget build(BuildContext context) {
    if (_themes.isEmpty) {
      return EnFxStage(
        title: widget.title,
        onBack: widget.onBack,
        body: Center(child: Text('Belum ada tema kosakata.', style: EnFx.t(13))),
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([_theme, _modeId]),
      builder: (_, __) {
        final int code = _code;
        final Widget body = switch (code) {
          0 => CustomScrollView(slivers: _cards()),
          4 => Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: EnRainGame(key: ValueKey<String>('rain_${th.id}'), theme: th, onScore: (s, t) => widget.onScore?.call(th.id, 'falling_pictures', s, t)),
          ),
          5 => Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: EnGuessGame(key: ValueKey<String>('guess_${th.id}'), theme: th, onScore: (s, t) => widget.onScore?.call(th.id, 'guess_picture', s, t)),
          ),
          6 => Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: EnMemoryGame(key: ValueKey<String>('mem_${th.id}'), theme: th, onScore: (s, t) => widget.onScore?.call(th.id, 'memory_match', s, t)),
          ),
          _ => ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
            children: [
              Center(
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: _quiz()),
              ),
            ],
          ),
        };
        return EnFxStage(
          title: _themes.length > 1 ? widget.title : th.title,
          onBack: widget.onBack,
          // tema (21) & tulis ke papan jarang diganti → bottom sheet
          sheet: (_themes.length > 1 || widget.toBoard != null) ? _sheet : null,
          sheetTitle: 'Pilih tema',
          controls: [
            if (_modes.length > 1) EnFxStrip(items: [for (final m in _modes) m.$2], selected: _modeI, onTap: (i) => _setMode(_modes[i].$1)),
          ],
          actions: [
            if (_themes.length > 1)
              Builder(
                builder: (ctx) => EnThemeButton(theme: th, onTap: () => _openThemes(ctx)),
              ),
          ],
          hud: [
            if (code >= 1 && code <= 3)
              ValueListenableBuilder<(int, int)>(
                valueListenable: _score,
                builder: (_, s, __) => EnFxPill('${s.$1}/${s.$2}', icon: Icons.star_rounded),
              ),
          ],
          body: body,
        );
      },
    );
  }

  Widget _sheet(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_theme, _modeId]),
      builder: (_, __) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_themes.length > 1)
            EnFxSheetSection(
              'Tema',
              trailing: '${_themes.length} tema',
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (int i = 0; i < _themes.length; i++)
                    Material(
                      color: i == _theme.value ? EnFx.selFill : EnFx.surface2,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          _setTheme(i);
                          Navigator.of(context).maybePop();
                        },
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              EnEmoji(_themes[i].emoji, size: 26),
                              const SizedBox(width: 6),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _themes[i].title,
                                    style: TextStyle(fontSize: 12.5, color: i == _theme.value ? EnFx.cyanStrong : EnFx.ink, fontWeight: i == _theme.value ? FontWeight.w600 : FontWeight.w500),
                                  ),
                                  Text('${_themes[i].words.length} kata', style: EnFx.t(9.5)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (widget.toBoard != null) EnFxButton('Tulis daftar kata ke papan', icon: Icons.edit_note_rounded, expand: true, onTap: () => widget.toBoard!('Vocabulary — ${th.title} (${th.titleId})\n${th.words.map((w) => '• ${w.word} ${w.ipa} = ${w.meaning}').join('\n')}')),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ kartu
  List<Widget> _cards() {
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
        sliver: SliverToBoxAdapter(child: EnFxLabel('${th.title} · ${th.titleId}', trailing: 'ketuk kartu untuk membalik')),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
        sliver: SliverLayoutBuilder(
          builder: (_, c) {
            final int cols = math.max(2, (c.crossAxisExtent / 200).floor());
            return SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 186),
              delegate: SliverChildBuilderDelegate(
                (_, i) => _FlipCard(word: th.words[i], index: i, flipped: _flipped),
                childCount: th.words.length,
              ),
            );
          },
        ),
      ),
    ];
  }

  // ------------------------------------------------------------------ kuis
  Widget _quiz() {
    return ValueListenableBuilder<_VQ?>(
      valueListenable: _q,
      builder: (_, q, __) {
        if (q == null) return const SizedBox.shrink();
        final EnWord w = th.words[q.qi];
        final int mode = _code;
        final Widget prompt = mode == 1
            ? Column(
                children: [
                  Text('Dengarkan, lalu pilih gambar yang tepat', style: EnFx.t(12.5)),
                  const SizedBox(height: 12),
                  EnFxButton('Putar lagi', icon: Icons.volume_up_rounded, primary: true, onTap: () => EnglishVoice.instance.speak(w.word)),
                ],
              )
            : Column(
                children: [
                  EnPic(emoji: w.emoji, image: w.image, size: 110),
                  const SizedBox(height: 8),
                  Text(mode == 3 ? 'Ketik kata bahasa Inggris untuk "${w.meaning}"' : 'Pilih kata yang sesuai dengan gambar', textAlign: TextAlign.center, style: EnFx.t(12.5)),
                ],
              );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EnFxPanel(
              active: true,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 14),
              child: Center(child: prompt),
            ),
            const SizedBox(height: 12),
            if (mode == 3)
              _spellBox(q)
            else
              LayoutBuilder(
                builder: (_, box) {
                  final int cols = mode == 1 ? (box.maxWidth >= 520 ? 4 : 2) : (box.maxWidth >= 640 ? 2 : 1);
                  final double cw = (box.maxWidth - (cols - 1) * 8) / cols;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final int o in q.opts)
                        SizedBox(
                          width: cw,
                          child: mode == 1
                              ? _PictureOption(th.words[o].emoji, image: th.words[o].image, state: q.picked == o ? o == q.qi : null, reveal: q.picked != null && o == q.qi, onTap: () => _answer(o))
                              : EnFxOption(th.words[o].word, state: q.picked == o ? o == q.qi : null, reveal: q.picked != null && o == q.qi, onTap: q.answered ? null : () => _answer(o)),
                        ),
                    ],
                  );
                },
              ),
            if (q.answered) ...[
              const SizedBox(height: 12),
              EnFxPanel(
                padding: const EdgeInsets.all(12),
                color: (q.picked == q.qi || q.spellOk == true ? EnFx.good : EnFx.bad).withOpacity(0.08),
                child: Row(
                  children: [
                    EnPic(emoji: w.emoji, image: w.image, size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: w.word, style: EnFx.h(15)),
                                TextSpan(text: '  ${w.ipa}', style: EnFx.mono(11, EnFx.sub)),
                              ],
                            ),
                          ),
                          Text('${w.meaning} · "${w.example}"', style: EnFx.t(12, color: EnFx.body)),
                        ],
                      ),
                    ),
                    EnFxSpeakButton(w.example, size: 34),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              EnFxButton('Soal berikutnya', icon: Icons.arrow_forward_rounded, primary: true, expand: true, onTap: _newQuestion),
            ],
          ],
        );
      },
    );
  }

  Widget _spellBox(_VQ q) {
    final bool? ok = q.spellOk;
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: ok == null ? EnFx.surface2 : (ok ? EnFx.good : EnFx.bad).withOpacity(EnFx.dark ? 0.2 : 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _spell,
                    autocorrect: false,
                    enableSuggestions: false,
                    enabled: ok == null,
                    style: TextStyle(fontSize: 16, color: EnFx.ink, fontWeight: FontWeight.w600),
                    cursorColor: EnFx.cyan,
                    decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: 'tulis di sini…', hintStyle: EnFx.t(14)),
                    onSubmitted: (_) => _checkSpell(),
                  ),
                ),
                if (ok != null) Icon(ok ? Icons.check_circle_rounded : Icons.cancel_rounded, color: ok ? EnFx.good : EnFx.bad, size: 20),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        EnFxButton('Periksa', icon: Icons.check_rounded, primary: true, height: 48, onTap: ok == null ? _checkSpell : null),
      ],
    );
  }
}

class _PictureOption extends StatelessWidget {
  final String emoji;
  final String? image;
  final bool? state;
  final bool reveal;
  final VoidCallback onTap;
  const _PictureOption(this.emoji, {this.image, this.state, this.reveal = false, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final Color bd = state == false ? EnFx.bad : ((state == true || reveal) ? EnFx.good : EnFx.line);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 104,
        decoration: BoxDecoration(
          color: bd == EnFx.line ? EnFx.surface : bd.withOpacity(0.10),
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: EnPic(emoji: emoji, image: image, size: 64),
      ),
    );
  }
}

/// Kartu kosakata yang berputar saat diketuk.
class _FlipCard extends StatelessWidget {
  final EnWord word;
  final int index;
  final ValueNotifier<Set<int>> flipped;
  const _FlipCard({required this.word, required this.index, required this.flipped});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Set<int>>(
      valueListenable: flipped,
      builder: (_, set, __) {
        final bool back = set.contains(index);
        return GestureDetector(
          onTap: () {
            final Set<int> n = {...set};
            back ? n.remove(index) : n.add(index);
            flipped.value = n;
            if (!back) EnglishVoice.instance.speak(word.word);
          },
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: back ? 1 : 0),
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            builder: (_, k, __) {
              final bool showBack = k > 0.5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(math.pi * k),
                child: showBack ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: _back()) : _front(),
              );
            },
          ),
        );
      },
    );
  }

  Widget _front() => EnFxPanel(
    padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
    child: Column(
      children: [
        Row(
          children: [
            EnFxTag(word.pos, color: EnFx.indigoInk),
            const Spacer(),
            EnFxSpeakButton(word.word, size: 28),
          ],
        ),
        const Spacer(),
        EnPic(emoji: word.emoji, image: word.image, size: 64),
        const Spacer(),
        Text(word.word, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.h(16)),
        Text(word.ipa, style: EnFx.mono(10.5, EnFx.sub)),
      ],
    ),
  );

  Widget _back() => EnFxPanel(
    active: true,
    padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(word.meaning, maxLines: 2, style: EnFx.h(14.5))),
            EnFxSpeakButton(word.example, size: 28),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Text(
            '"${word.example}"',
            overflow: TextOverflow.fade,
            style: EnFx.t(12.5, color: EnFx.body).copyWith(fontStyle: FontStyle.italic),
          ),
        ),
        Text('ketuk untuk membalik', style: EnFx.t(9.5)),
      ],
    ),
  );
}
