// ============================================================================
// LAB BAHASA INGGRIS VIRTUAL (SMA kelas 10–11)
// 1. Kosakata bergambar + suara (21 tema: kartu, kuis dengar, kuis gambar, eja)
// 2. Game (hujan gambar — sentuh apel → "apple!", tebak gambar buram, pasangkan)
// 3. Simulator tenses (adegan animasi + keterangan waktu + kalimat berwarna)
// 4. Grammar interaktif (garis waktu, susun kalimat, pasif, singular & plural,
//    kata kerja V1-V2-V3, preposisi, perbandingan)
// 5. Reading & listening (7 jenis teks, bacakan dengan sorotan kata, mode simak, soal)
// 6. Speaking & dialog (ungkapan, latihan ucap dengan penilaian, bermain peran)
// ============================================================================

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:skulhub/features/backend/explore/addon/widgets/addon_notify.dart';

import '../../../theme/board_theme.dart';
import '../../../utils/english/english_grammar.dart';
import '../../../utils/english/english_lab_data.dart';
import '../../../utils/english/english_voice.dart';
import '../controllers/whiteboard_controller.dart';
import '../controllers/whiteboard_pro_extensions.dart';
import 'english_lab_common.dart';
import 'english_lab_games.dart';
import 'english_lab_grammar_plus.dart';

const Color _kAccent = kEnAccent;

class EnglishLabPanel {
  static Future<void> open(BuildContext context, WhiteboardController controller, {int section = 0}) {
    final Size screen = MediaQuery.of(context).size;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup Lab Bahasa Inggris',
      barrierColor: Colors.black.withOpacity(0.55),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, a1, a2) => EnglishLabScreen(controller: controller, boardSize: screen, initialSection: section),
      transitionBuilder: (ctx, a, _, child) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween<double>(begin: 0.97, end: 1).animate(a), child: child)),
    ).whenComplete(() => EnglishVoice.instance.stop());
  }
}

class EnglishLabScreen extends StatefulWidget {
  final WhiteboardController controller;
  final Size boardSize;
  final int initialSection;
  const EnglishLabScreen({super.key, required this.controller, required this.boardSize, this.initialSection = 0});
  @override
  State<EnglishLabScreen> createState() => _EnglishLabScreenState();
}

class _EnglishLabScreenState extends State<EnglishLabScreen> {
  late int _section = widget.initialSection.clamp(0, _sections.length - 1);
  static const List<List<Object>> _sections = [
    ['Kosakata', Icons.style_rounded, '21 tema bergambar, suara & kuis'],
    ['Game Tebak Gambar', Icons.sports_esports_rounded, 'Hujan gambar, tebak & pasangkan'],
    ['Simulator Tenses', Icons.movie_filter_rounded, 'Adegan animasi di garis waktu'],
    ['Grammar', Icons.timeline_rounded, 'Tenses, plural, V1-V2-V3, preposisi …'],
    ['Reading & Listening', Icons.menu_book_rounded, '7 jenis teks + soal'],
    ['Speaking & Dialog', Icons.record_voice_over_rounded, 'Ungkapan & bermain peran'],
  ];

  @override
  void initState() {
    super.initState();
    widget.controller.labPauseDepth++;
  }

  @override
  void dispose() {
    widget.controller.labPauseDepth = math.max(0, widget.controller.labPauseDepth - 1);
    super.dispose();
  }

  // [SKULHUB] tanpa papan: teks disalin ke clipboard
  void toBoard(String text) => widget.controller.proInsertText(text, widget.boardSize, color: const Color(0xFFC7D2FE));

  /// Bagian yang tampil sesuai materi bawaan aktif (Kosakata & Game selalu tampil).
  static const List<List<String>> _sectionIds = [
    [],
    [],
    ['tense_simulator'],
    ['tense_timeline', 'sentence_builder', 'passive', 'plural', 'verb_forms', 'preposition', 'comparison'],
    ['reading'],
    ['speaking'],
  ];
  bool _secVis(int i) => _sectionIds[i].isEmpty || _sectionIds[i].any(widget.controller.labItemVisible);

  // header menyembunyikan diri saat menggulir ke bawah (HP)
  bool _headerOn = true;

  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n.direction == ScrollDirection.reverse && _headerOn && n.metrics.pixels > 24) setState(() => _headerOn = false);
    if (n.direction == ScrollDirection.forward && !_headerOn) setState(() => _headerOn = true);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    ProTokens.syncApp(context);
    final BoardTheme t = ProTokens.t;
    final Size sz = MediaQuery.of(context).size;
    final bool wide = sz.width >= 980;
    final Widget content = [
      _VocabPane(lab: this),
      EnglishGamesPane(toBoard: toBoard),
      TenseSimulatorPane(toBoard: toBoard),
      _GrammarPane(lab: this),
      _ReadingPane(lab: this),
      _SpeakingPane(lab: this),
    ][_section];
    return Theme(
      data: ProTokens.materialTheme(t),
      child: Material(
        type: MaterialType.transparency,
        child: ProFullScreen(
          child: Column(
                children: [
                  ClipRect(
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.bottomCenter,
                      heightFactor: wide || _headerOn ? 1 : 0,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [_header(t), Divider(height: 1, color: t.surfaceBorder)]),
                    ),
                  ),
                  if (!wide)
                    SizedBox(
                      height: 46,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        children: [
                          for (int i = 0; i < _sections.length; i++)
                            if (_secVis(i))
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ProChip(label: _sections[i][0] as String, icon: _sections[i][1] as IconData, selected: i == _section, color: _kAccent, onTap: () => _go(i)),
                            ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(width: 230, child: _nav(t)),
                              VerticalDivider(width: 1, color: t.surfaceBorder),
                              Expanded(child: content),
                            ],
                          )
                        : NotificationListener<UserScrollNotification>(onNotification: _onScroll, child: content),
                  ),
                ],
              ),
        ),
      ),
    );
  }

  void _go(int i) {
    EnglishVoice.instance.stop();
    setState(() {
      _section = i;
      _headerOn = true;
    });
  }

  Widget _header(BoardTheme t) {
    final EnglishVoice v = EnglishVoice.instance;
    final bool compact = ProTokens.compact(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 12 : 16, 8, 6, 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: _kAccent.withOpacity(0.16), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.translate_rounded, color: _kAccent, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Lab Bahasa Inggris', maxLines: 1, overflow: TextOverflow.ellipsis, style: ProTokens.title(context)),
                Text(_sections[_section][2] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: t.textSecondary)),
              ],
            ),
          ),
          Tooltip(message: 'Logat', child: ProChip(label: compact ? (v.accent == 'en-US' ? '🇺🇸' : '🇬🇧') : (v.accent == 'en-US' ? '🇺🇸 US' : '🇬🇧 UK'), onTap: () => setState(() => v.accent = v.accent == 'en-US' ? 'en-GB' : 'en-US'))),
          const SizedBox(width: 4),
          Tooltip(message: v.slow ? 'Suara pelan' : 'Suara normal', child: ProChip(label: compact ? (v.slow ? '🐢' : '🗣️') : (v.slow ? '🐢 Pelan' : '🗣️ Normal'), onTap: () => setState(() => v.slow = !v.slow))),
          const SizedBox(width: 2),
          ProIconButton(icon: Icons.record_voice_over_rounded, tooltip: 'Pilih suara (${v.voiceLabel})', onTap: () => _voiceDialog(), size: compact ? 34 : 38),
          ProIconButton(icon: Icons.close_rounded, tooltip: 'Tutup', onTap: () => Navigator.of(context).pop(), size: compact ? 34 : 38),
        ],
      ),
    );
  }

  Future<void> _voiceDialog() async {
    final EnglishVoice v = EnglishVoice.instance;
    await v.loadVoices();
    if (!mounted) return;
    await AddonDialog.show<void>(
      context,
      title: 'Suara pembaca',
      icon: Icons.record_voice_over_rounded,
      color: const Color(0xFF6366F1),
      maxWidth: 520,
      actions: const [AddonDialogAction<void>('Selesai', primary: true, color: Color(0xFF6366F1))],
      content: StatefulBuilder(builder: (ctx, setD) {
        final BoardTheme t = ProTokens.t;
        return SizedBox(
          height: 400,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Pilih suara paling natural di perangkat ini. Suara bertanda ⭐ (Neural/Natural/Enhanced/Google) terdengar paling alami. '
                'Di Windows/Edge pilih "Microsoft … Online (Natural)"; di Android pasang "Speech Services by Google"; di iPhone unduh suara "Enhanced/Premium" di Pengaturan › Aksesibilitas › Konten Lisan.',
                style: TextStyle(fontSize: 12, color: t.textSecondary, height: 1.35)),
            const SizedBox(height: 8),
            Row(children: [
              const Text('Nada'),
              Expanded(child: Slider(value: v.pitch, min: 0.8, max: 1.25, onChanged: (x) => setD(() => v.pitch = x))),
              TextButton.icon(onPressed: () => v.speak('The quick brown fox jumps over the lazy dog.'), icon: const Icon(Icons.volume_up_rounded, size: 18), label: const Text('Tes')),
            ]),
            Expanded(
              child: ListView(children: [
                RadioListTile<String?>(
                  value: null,
                  groupValue: v.preferredVoice,
                  title: const Text('Otomatis (terbaik)'),
                  onChanged: (x) => setD(() => v.preferredVoice = null),
                ),
                for (final EnVoiceInfo vi in v.voices)
                  RadioListTile<String?>(
                    value: vi.name,
                    groupValue: v.preferredVoice,
                    dense: true,
                    title: Text('${vi.natural ? '⭐ ' : ''}${vi.name}'),
                    subtitle: Text(vi.locale),
                    secondary: IconButton(
                      tooltip: 'Coba',
                      icon: const Icon(Icons.play_arrow_rounded),
                      onPressed: () async {
                        final String? old = v.preferredVoice;
                        v.preferredVoice = vi.name;
                        await v.speak('Hello! I can read English for your class.');
                        v.preferredVoice = old;
                      },
                    ),
                    onChanged: (x) => setD(() => v.preferredVoice = x),
                  ),
                if (v.voices.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('Daftar suara belum tersedia di perangkat/browser ini. Suara bawaan tetap dipakai.')),
              ]),
            ),
          ]),
        );
      }),
    );
    if (mounted) setState(() {});
  }

  Widget _nav(BoardTheme t) {
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        for (int i = 0; i < _sections.length; i++)
          if (_secVis(i))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Material(
              color: i == _section ? _kAccent.withOpacity(0.14) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _go(i),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Icon(_sections[i][1] as IconData, color: i == _section ? _kAccent : t.textSecondary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_sections[i][0] as String, style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary)),
                            Text(_sections[i][2] as String, style: TextStyle(fontSize: 10.8, color: t.textSecondary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        Text('Suara memakai text-to-speech perangkat. Tombol 🎤 memakai pengenalan ucapan (butuh izin mikrofon).', style: TextStyle(fontSize: 10.5, color: t.textSecondary, height: 1.4)),
      ],
    );
  }
}

// ============================================================================
// Komponen kecil bersama
// ============================================================================
typedef _Speak = EnSpeak;
typedef _Card = EnCard;
typedef _ScoreBadge = EnScoreBadge;
typedef _Option = EnOption;

// ============================================================================
// 1. KOSAKATA
// ============================================================================
class _VocabPane extends StatefulWidget {
  final _EnglishLabScreenState lab;
  const _VocabPane({required this.lab});
  @override
  State<_VocabPane> createState() => _VocabPaneState();
}

class _VocabPaneState extends State<_VocabPane> {
  int _theme = 0;
  int _mode = 0; // 0 kartu, 1 kuis dengar, 2 kuis gambar, 3 eja
  final Set<int> _flipped = <int>{};
  final math.Random _rnd = math.Random();
  int _qi = 0, _right = 0, _total = 0;
  List<int> _opts = <int>[];
  int? _picked;
  final TextEditingController _spell = TextEditingController();
  bool? _spellOk;

  EnTheme get th => EnglishLabData.allThemes[_theme];

  @override
  void dispose() {
    _spell.dispose();
    super.dispose();
  }

  void _newQuestion() {
    final int n = th.words.length;
    _qi = _rnd.nextInt(n);
    final Set<int> s = <int>{_qi};
    while (s.length < math.min(4, n)) {
      s.add(_rnd.nextInt(n));
    }
    _opts = s.toList()..shuffle(_rnd);
    _picked = null;
    _spell.clear();
    _spellOk = null;
    if (_mode == 1) EnglishVoice.instance.speak(th.words[_qi].word);
  }

  void _setMode(int m) {
    setState(() {
      _mode = m;
      _right = 0;
      _total = 0;
      _flipped.clear();
      if (m > 0) _newQuestion();
    });
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (int i = 0; i < EnglishLabData.allThemes.length; i++)
            ProChip(
              label: '${EnglishLabData.allThemes[i].emoji} ${EnglishLabData.allThemes[i].title}',
              selected: i == _theme,
              color: _kAccent,
              onTap: () => setState(() {
                _theme = i;
                _flipped.clear();
                if (_mode > 0) _newQuestion();
              }),
            ),
        ]),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final List<Object> m in const [
                  ['Kartu', Icons.style_rounded],
                  ['Kuis dengar', Icons.hearing_rounded],
                  ['Kuis gambar', Icons.image_search_rounded],
                  ['Eja kata', Icons.keyboard_rounded],
                ])
                  ProChip(label: m[0] as String, icon: m[1] as IconData, selected: _mode == const ['Kartu', 'Kuis dengar', 'Kuis gambar', 'Eja kata'].indexOf(m[0] as String), onTap: () => _setMode(const ['Kartu', 'Kuis dengar', 'Kuis gambar', 'Eja kata'].indexOf(m[0] as String))),
              ]),
            ),
            if (_mode > 0) _ScoreBadge(_right, _total),
            const SizedBox(width: 6),
            ProButton.outlined(
              onPressed: () => widget.lab.toBoard('${th.emoji} Vocabulary — ${th.title} (${th.titleId})\n${th.words.map((w) => '• ${w.word} ${w.ipa} = ${w.meaning}').join('\n')}'),
              icon: const Icon(Icons.note_add_outlined, size: 18),
              label: const Text('Salin'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text('${th.title} — ${th.titleId}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: t.textPrimary)),
        const SizedBox(height: 8),
        if (_mode == 0) _cards(t) else _quiz(t),
      ],
    );
  }

  Widget _cards(BoardTheme t) {
    return LayoutBuilder(builder: (ctx, c) {
      final int cols = math.max(1, (c.maxWidth / 220).floor());
      final double w = (c.maxWidth - (cols - 1) * 10) / cols;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (int i = 0; i < th.words.length; i++)
            SizedBox(
              width: w,
              height: 190,
              child: GestureDetector(
                onTap: () => setState(() => _flipped.contains(i) ? _flipped.remove(i) : _flipped.add(i)),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                  child: _flipped.contains(i) ? _back(t, th.words[i], i) : _front(t, th.words[i], i),
                ),
              ),
            ),
        ],
      );
    });
  }

  Widget _front(BoardTheme t, EnWord w, int i) {
    return _Card(
      key: ValueKey<String>('f$i'),
      child: Column(
        children: [
          Row(children: [
            Text(w.pos, style: TextStyle(fontSize: 10.5, color: t.textSecondary, fontStyle: FontStyle.italic)),
            const Spacer(),
            _Speak(w.word),
          ]),
          Text(w.emoji, style: const TextStyle(fontSize: 52)),
          const Spacer(),
          Text(w.word, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: t.textPrimary)),
          Text(w.ipa, style: TextStyle(fontSize: 12, color: t.textSecondary)),
        ],
      ),
    );
  }

  Widget _back(BoardTheme t, EnWord w, int i) {
    return _Card(
      key: ValueKey<String>('b$i'),
      color: _kAccent.withOpacity(0.12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(w.meaning, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: t.textPrimary))),
            _Speak(w.example),
          ]),
          const SizedBox(height: 6),
          Text('“${w.example}”', style: TextStyle(fontSize: 12.5, height: 1.4, fontStyle: FontStyle.italic, color: t.textPrimary)),
          const Spacer(),
          Text('ketuk untuk membalik', style: TextStyle(fontSize: 10, color: t.textSecondary)),
        ],
      ),
    );
  }

  void _answer(int idx) {
    if (_picked != null) return;
    setState(() {
      _picked = idx;
      _total++;
      if (idx == _qi) _right++;
    });
    EnglishVoice.instance.speak(th.words[_qi].word);
  }

  Widget _quiz(BoardTheme t) {
    if (_opts.isEmpty) _newQuestion();
    final EnWord w = th.words[_qi];
    final Widget prompt;
    if (_mode == 1) {
      prompt = Column(children: [
        Text('Dengarkan, lalu pilih gambar yang tepat', style: TextStyle(color: t.textSecondary)),
        const SizedBox(height: 6),
        ProButton.filled(onPressed: () => EnglishVoice.instance.speak(w.word), icon: const Icon(Icons.volume_up_rounded), label: const Text('Putar lagi')),
      ]);
    } else {
      prompt = Column(children: [
        Text(w.emoji, style: const TextStyle(fontSize: 80)),
        Text(_mode == 3 ? 'Ketik kata bahasa Inggrisnya: “${w.meaning}”' : 'Pilih kata yang sesuai dengan gambar', style: TextStyle(color: t.textSecondary)),
      ]);
    }
    final bool answered = _picked != null || _spellOk != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Card(child: Center(child: prompt)),
        const SizedBox(height: 12),
        if (_mode == 3)
          Row(children: [
            Expanded(
              child: TextField(
                controller: _spell,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  hintText: 'tulis di sini…',
                  suffixIcon: _spellOk == null ? null : Icon(_spellOk! ? Icons.check_circle_rounded : Icons.cancel_rounded, color: _spellOk! ? const Color(0xFF22C55E) : const Color(0xFFEF4444)),
                ),
                onSubmitted: (_) => _checkSpell(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: _spellOk == null ? _checkSpell : null, child: const Text('Periksa')),
          ])
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (final int o in _opts)
                SizedBox(
                  width: _mode == 1 ? 120 : 200,
                  child: _Option(
                    _mode == 1 ? th.words[o].emoji : th.words[o].word,
                    fontSize: _mode == 1 ? 40 : 15,
                    state: _picked == o ? (o == _qi) : null,
                    reveal: _picked != null && o == _qi,
                    onTap: () => _answer(o),
                  ),
                ),
            ],
          ),
        if (answered) ...[
          const SizedBox(height: 12),
          _Card(
            color: const Color(0xFF22C55E).withOpacity(0.08),
            child: Row(children: [
              Text(w.emoji, style: const TextStyle(fontSize: 30)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${w.word}  ${w.ipa}', style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary)),
                  Text('${w.meaning} · “${w.example}”', style: TextStyle(fontSize: 12, color: t.textSecondary)),
                ]),
              ),
              _Speak(w.example),
            ]),
          ),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight, child: ProButton.filled(onPressed: () => setState(_newQuestion), icon: const Icon(Icons.arrow_forward_rounded), label: const Text('Soal berikutnya'))),
        ],
      ],
    );
  }

  void _checkSpell() {
    final bool ok = EnglishGrammar.norm(_spell.text) == EnglishGrammar.norm(th.words[_qi].word);
    setState(() {
      _spellOk = ok;
      _total++;
      if (ok) _right++;
    });
    EnglishVoice.instance.speak(th.words[_qi].word);
  }
}

// ============================================================================
// 2. GRAMMAR
// ============================================================================
class _GrammarPane extends StatefulWidget {
  final _EnglishLabScreenState lab;
  const _GrammarPane({required this.lab});
  @override
  State<_GrammarPane> createState() => _GrammarPaneState();
}

class _GrammarPaneState extends State<_GrammarPane> {
  // [SKULHUB] tab grammar mengikuti materi bawaan aktif
  static const List<String> _ids = ['tense_timeline', 'sentence_builder', 'passive', 'plural', 'verb_forms', 'preposition', 'comparison'];
  bool _vis(int i) => widget.lab.widget.controller.labItemVisible(_ids[i]);
  late int _tab = () {
    final int? s = widget.lab.widget.controller.initialSub;
    if (s != null && s >= 0 && s < _ids.length && _vis(s)) return s;
    for (int i = 0; i < _ids.length; i++) {
      if (_vis(i)) return i;
    }
    return 0;
  }();
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            if (_vis(0)) ProChip(label: 'Garis waktu tenses', icon: Icons.timeline_rounded, selected: _tab == 0, color: _kAccent, onTap: () => setState(() => _tab = 0)),
            if (_vis(1)) ProChip(label: 'Susun kalimat', icon: Icons.drag_indicator_rounded, selected: _tab == 1, color: _kAccent, onTap: () => setState(() => _tab = 1)),
            if (_vis(2)) ProChip(label: 'Aktif → Pasif', icon: Icons.swap_horiz_rounded, selected: _tab == 2, color: _kAccent, onTap: () => setState(() => _tab = 2)),
            if (_vis(3)) ProChip(label: 'Singular & Plural', icon: Icons.filter_9_plus_rounded, selected: _tab == 3, color: _kAccent, onTap: () => setState(() => _tab = 3)),
            if (_vis(4)) ProChip(label: 'Kata kerja V1-V2-V3', icon: Icons.published_with_changes_rounded, selected: _tab == 4, color: _kAccent, onTap: () => setState(() => _tab = 4)),
            if (_vis(5)) ProChip(label: 'Preposisi', icon: Icons.inventory_2_rounded, selected: _tab == 5, color: _kAccent, onTap: () => setState(() => _tab = 5)),
            if (_vis(6)) ProChip(label: 'Perbandingan', icon: Icons.bar_chart_rounded, selected: _tab == 6, color: _kAccent, onTap: () => setState(() => _tab = 6)),
          ]),
        ),
        Expanded(
          child: [
            _TensePane(lab: widget.lab),
            const _BuilderPane(),
            const _PassivePane(),
            PluralPane(toBoard: widget.lab.toBoard),
            VerbFormsPane(toBoard: widget.lab.toBoard),
            PrepositionPane(toBoard: widget.lab.toBoard),
            ComparisonPane(toBoard: widget.lab.toBoard),
          ][_tab],
        ),
      ],
    );
  }
}

class _TensePane extends StatefulWidget {
  final _EnglishLabScreenState lab;
  const _TensePane({required this.lab});
  @override
  State<_TensePane> createState() => _TensePaneState();
}

class _TensePaneState extends State<_TensePane> {
  int _tense = 0, _subj = 2, _verb = 0;
  EnForm _form = EnForm.positive;
  final TextEditingController _obj = TextEditingController(text: 'English');

  @override
  void dispose() {
    _obj.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final EnTense te = EnglishGrammar.tenses[_tense];
    final EnSubject su = EnglishGrammar.subjects[_subj];
    final EnVerb v = EnglishGrammar.verbs[_verb];
    final String sentence = EnglishGrammar.build(te.id, su, v, _obj.text, _form);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (int i = 0; i < EnglishGrammar.tenses.length; i++) ProChip(label: EnglishGrammar.tenses[i].name, selected: i == _tense, color: _kAccent, onTap: () => setState(() => _tense = i)),
        ]),
        const SizedBox(height: 12),
        _Card(
          padding: EdgeInsets.zero,
          child: SizedBox(height: 170, child: CustomPaint(painter: _TimelinePainter(te, ProTokens.t), size: Size.infinite)),
        ),
        const SizedBox(height: 10),
        Text('${te.name} — ${te.nameId}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: t.textPrimary)),
        Text(te.use, style: TextStyle(fontSize: 12.5, height: 1.4, color: t.textSecondary)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final List<String> f in [
            ['(+)', te.formulaPos],
            ['(−)', te.formulaNeg],
            ['(?)', te.formulaQ],
          ])
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Text('${f[0]}  ${f[1]}', style: TextStyle(fontFamily: 'monospace', fontSize: 12.5, fontWeight: FontWeight.w700, color: t.textPrimary)),
            ),
        ]),
        const SizedBox(height: 8),
        Text('Kata keterangan waktu: ${te.signals.join(' · ')}', style: TextStyle(fontSize: 12, color: t.textSecondary)),
        const SizedBox(height: 14),
        const ProSectionHeader('Pembuat kalimat', subtitle: 'Pilih subjek, kata kerja, dan bentuk kalimat'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (int i = 0; i < EnglishGrammar.subjects.length; i++) ProChip(label: EnglishGrammar.subjects[i].word, selected: i == _subj, onTap: () => setState(() => _subj = i)),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (int i = 0; i < EnglishGrammar.verbs.length; i++) ProChip(label: '${EnglishGrammar.verbs[i].base} (${EnglishGrammar.verbs[i].id})', selected: i == _verb, onTap: () => setState(() => _verb = i)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: TextField(controller: _obj, decoration: const InputDecoration(labelText: 'Objek / keterangan (opsional)'), onChanged: (_) => setState(() {}))),
          const SizedBox(width: 8),
          for (final EnForm f in EnForm.values)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: ProChip(label: const {EnForm.positive: '(+)', EnForm.negative: '(−)', EnForm.question: '(?)'}[f]!, selected: _form == f, onTap: () => setState(() => _form = f)),
            ),
        ]),
        const SizedBox(height: 10),
        _Card(
          color: _kAccent.withOpacity(0.12),
          child: Row(children: [
            Expanded(child: Text(sentence, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: t.textPrimary))),
            _Speak(sentence),
            IconButton(
              tooltip: 'Salin',
              icon: const Icon(Icons.note_add_outlined),
              onPressed: () => widget.lab.toBoard('📘 ${te.name}\n(+) ${te.formulaPos}\n(−) ${te.formulaNeg}\n(?) ${te.formulaQ}\nContoh: $sentence\nSinyal: ${te.signals.join(', ')}'),
            ),
          ]),
        ),
        const SizedBox(height: 6),
        Text('V1 ${v.base} · V2 ${v.past} · V3 ${v.pp} · V-ing ${v.ingForm} · -s ${v.s}', style: TextStyle(fontSize: 11.5, color: t.textSecondary)),
      ],
    );
  }
}

class _TimelinePainter extends CustomPainter {
  final EnTense te;
  final BoardTheme bt;
  _TimelinePainter(this.te, this.bt);

  @override
  void paint(Canvas c, Size s) {
    final double y = s.height * 0.55;
    final double x0 = 30, x1 = s.width - 30;
    double xOf(double u) => x0 + (u + 3) / 6 * (x1 - x0);
    final Paint axis = Paint()
      ..color = bt.textSecondary
      ..strokeWidth = 2;
    c.drawLine(Offset(x0, y), Offset(x1, y), axis);
    c.drawPath(Path()
      ..moveTo(x1, y)
      ..lineTo(x1 - 10, y - 6)
      ..lineTo(x1 - 10, y + 6)
      ..close(), Paint()..color = bt.textSecondary);
    void label(String txt, Offset at, Color col, {double size = 11, bool bold = false}) {
      final TextPainter tp = TextPainter(text: TextSpan(text: txt, style: TextStyle(color: col, fontSize: size, fontWeight: bold ? FontWeight.w600 : FontWeight.w500)), textDirection: TextDirection.ltr)..layout();
      tp.paint(c, at - Offset(tp.width / 2, 0));
    }

    label('PAST', Offset(xOf(-2.2), y + 14), bt.textSecondary, bold: true);
    label('FUTURE', Offset(xOf(2.2), y + 14), bt.textSecondary, bold: true);
    // sekarang
    final double xn = xOf(0);
    c.drawLine(Offset(xn, y - 50), Offset(xn, y + 10), Paint()
      ..color = const Color(0xFFF59E0B)
      ..strokeWidth = 2.5);
    label('NOW', Offset(xn, y + 14), const Color(0xFFF59E0B), bold: true);
    // titik acuan
    if (te.ref != null) {
      final double xr = xOf(te.ref!);
      c.drawLine(Offset(xr, y - 36), Offset(xr, y + 6), Paint()
        ..color = const Color(0xFF22D3EE)
        ..strokeWidth = 2);
      label(te.ref! < 0 ? 'kejadian lampau lain' : (te.ref == 0 ? 'rencana dibuat' : 'batas waktu'), Offset(xr, y - 54), const Color(0xFF22D3EE), size: 10);
    }
    final Paint ev = Paint()..color = _kAccent;
    if ((te.end - te.start).abs() < 0.01) {
      c.drawCircle(Offset(xOf(te.start), y), 9, ev);
      c.drawCircle(Offset(xOf(te.start), y), 15, Paint()..color = _kAccent.withOpacity(0.25));
    } else if (te.progressive) {
      final Path wave = Path();
      final double a = xOf(te.start), b = xOf(te.end);
      wave.moveTo(a, y - 20);
      for (double x = a; x <= b; x += 2) {
        wave.lineTo(x, y - 20 + math.sin((x - a) / 7) * 7);
      }
      c.drawPath(
          wave,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..color = _kAccent);
      c.drawRect(Rect.fromLTRB(a, y - 4, b, y + 4), Paint()..color = _kAccent.withOpacity(0.5));
    } else if (te.id == 'simple_present') {
      for (double u = -2.6; u <= 2.6; u += 0.65) {
        c.drawCircle(Offset(xOf(u), y), 6, ev);
      }
      label('berulang (kebiasaan/fakta)', Offset(xn, y - 70), _kAccent, size: 11, bold: true);
    } else {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(xOf(te.start), y - 6, xOf(te.end), y + 6), const Radius.circular(6)), ev);
    }
    label(te.name, Offset(s.width / 2, 8), bt.textPrimary, size: 13, bold: true);
  }

  @override
  bool shouldRepaint(covariant _TimelinePainter o) => o.te != te;
}

// ---------------------------------------------------------------- susun kalimat
class _BuilderPane extends StatefulWidget {
  const _BuilderPane();
  @override
  State<_BuilderPane> createState() => _BuilderPaneState();
}

class _BuilderPaneState extends State<_BuilderPane> {
  int _i = 0, _right = 0, _total = 0;
  List<int> _bank = <int>[]; // indeks ke it.tiles (kata kembar tetap unik)
  final List<int> _answer = <int>[];
  bool? _ok;
  final math.Random _rnd = math.Random();

  EnBuildItem get it => EnglishLabData.builder[_i];

  @override
  void initState() {
    super.initState();
    _load(0);
  }

  void _load(int i) {
    _i = i % EnglishLabData.builder.length;
    _bank = List<int>.generate(it.tiles.length, (k) => k)..shuffle(_rnd);
    if (_bank.length > 1 && _bank.map((k) => it.tiles[k]).join(' ') == it.tiles.join(' ')) _bank = _bank.reversed.toList();
    _answer.clear();
    _ok = null;
  }

  void _toAnswer(int w, {int? at}) {
    setState(() {
      _bank.remove(w);
      _answer.remove(w);
      _answer.insert((at ?? _answer.length).clamp(0, _answer.length), w);
      _ok = null;
    });
  }

  void _toBank(int w) {
    setState(() {
      _answer.remove(w);
      _bank.add(w);
      _ok = null;
    });
  }

  void _check() {
    final String got = EnglishGrammar.norm(_answer.map((k) => it.tiles[k]).join(' '));
    final bool ok = got == EnglishGrammar.norm(it.sentence) || it.alsoAccept.any((a) => EnglishGrammar.norm(a) == got);
    setState(() {
      _ok = ok;
      _total++;
      if (ok) _right++;
    });
    if (ok) EnglishVoice.instance.speak(it.sentence);
  }

  Widget _tile(int w, bool inAnswer, BoardTheme t) {
    final Widget chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: inAnswer ? _kAccent.withOpacity(0.22) : (t.isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06)),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: inAnswer ? _kAccent : t.surfaceBorder),
      ),
      child: Text(it.tiles[w], style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: t.textPrimary)),
    );
    return Draggable<int>(
      data: w,
      feedback: Material(color: Colors.transparent, child: Opacity(opacity: 0.9, child: chip)),
      childWhenDragging: Opacity(opacity: 0.3, child: chip),
      child: GestureDetector(onTap: () => inAnswer ? _toBank(w) : _toAnswer(w), child: chip),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(children: [
          ProChip(label: it.topic, color: _kAccent, selected: true),
          const SizedBox(width: 8),
          Text('Soal ${_i + 1} / ${EnglishLabData.builder.length}', style: TextStyle(color: t.textSecondary)),
          const Spacer(),
          _ScoreBadge(_right, _total),
        ]),
        const SizedBox(height: 10),
        Text('Susun kata menjadi kalimat yang benar (seret atau ketuk kartu kata):', style: TextStyle(color: t.textSecondary)),
        const SizedBox(height: 4),
        Text('🇮🇩 ${it.hintId}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: t.textPrimary)),
        const SizedBox(height: 12),
        DragTarget<int>(
          onWillAcceptWithDetails: (_) => true,
          onAcceptWithDetails: (d) => _toAnswer(d.data),
          builder: (ctx, cand, rej) => Container(
            constraints: const BoxConstraints(minHeight: 80),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cand.isNotEmpty ? _kAccent.withOpacity(0.1) : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _ok == null ? _kAccent.withOpacity(0.5) : (_ok! ? const Color(0xFF22C55E) : const Color(0xFFEF4444)), width: 2),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_answer.isEmpty) Text('Jatuhkan kata di sini…', style: TextStyle(color: t.textSecondary)),
                for (int k = 0; k < _answer.length; k++)
                  DragTarget<int>(
                    onWillAcceptWithDetails: (d) => d.data != _answer[k],
                    onAcceptWithDetails: (d) => _toAnswer(d.data, at: k),
                    builder: (c2, cd, rj) => Container(
                      decoration: BoxDecoration(border: Border(left: BorderSide(color: cd.isNotEmpty ? _kAccent : Colors.transparent, width: 3))),
                      child: _tile(_answer[k], true, t),
                    ),
                  ),
                if (_answer.isNotEmpty) Text(it.end, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: t.textPrimary)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        DragTarget<int>(
          onWillAcceptWithDetails: (d) => _answer.contains(d.data),
          onAcceptWithDetails: (d) => _toBank(d.data),
          builder: (ctx, cand, rej) => Wrap(spacing: 8, runSpacing: 8, children: [for (final int w in _bank) _tile(w, false, t)]),
        ),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ProButton.filled(onPressed: _answer.isEmpty ? null : _check, icon: const Icon(Icons.check_rounded), label: const Text('Periksa')),
          ProButton.outlined(onPressed: () => setState(() => _load(_i)), icon: const Icon(Icons.restart_alt_rounded, size: 18), label: const Text('Acak ulang')),
          ProButton.outlined(onPressed: () => EnglishVoice.instance.speak(it.sentence), icon: const Icon(Icons.volume_up_rounded, size: 18), label: const Text('Dengar jawaban')),
          ProButton.outlined(onPressed: () => setState(() => _load(_i + 1)), icon: const Icon(Icons.arrow_forward_rounded, size: 18), label: const Text('Berikutnya')),
        ]),
        if (_ok != null) ...[
          const SizedBox(height: 12),
          _Card(
            color: (_ok! ? const Color(0xFF22C55E) : const Color(0xFFEF4444)).withOpacity(0.1),
            child: Text(_ok! ? '✅ Benar! ${it.sentence}' : '❌ Belum tepat. Coba lagi, atau ketuk “Dengar jawaban”.', style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary)),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- aktif → pasif
class _PassivePane extends StatefulWidget {
  const _PassivePane();
  @override
  State<_PassivePane> createState() => _PassivePaneState();
}

class _PassivePaneState extends State<_PassivePane> {
  int _i = 0, _step = 0;
  final TextEditingController _try = TextEditingController();
  double? _score;
  // generator
  int _gTense = 0, _gVerb = 9;
  final TextEditingController _gObj = TextEditingController(text: 'a letter');
  final TextEditingController _gAgent = TextEditingController(text: 'Rina');
  bool _gPlural = false;

  static const List<String> _gTenses = ['simple_present', 'present_continuous', 'present_perfect', 'simple_past', 'past_continuous', 'past_perfect', 'simple_future', 'going_to', 'future_perfect'];

  @override
  void dispose() {
    _try.dispose();
    _gObj.dispose();
    _gAgent.dispose();
    super.dispose();
  }

  EnPassiveItem get it => EnglishLabData.passives[_i];

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final List<String> steps = [
      'Kalimat aktif: ${it.active}',
      'Temukan OBJEK kalimat aktif, jadikan SUBJEK kalimat pasif.',
      'Pilih “be” sesuai tense & subjek baru, lalu kata kerja bentuk ke-3 (V3).',
      'Pelaku ditaruh setelah “by …” (boleh dihilangkan bila tidak penting).',
      'Kalimat pasif: ${it.passive}',
    ];
    final String gen = EnglishGrammar.passive(_gTenses[_gTense], _gObj.text.isEmpty ? 'it' : _gObj.text, _gPlural, EnglishGrammar.verbs[_gVerb], agent: _gAgent.text);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(children: [
          Text('Soal ${_i + 1} / ${EnglishLabData.passives.length}', style: TextStyle(color: t.textSecondary)),
          const Spacer(),
          ProButton.outlined(
            onPressed: () => setState(() {
              _i = (_i + 1) % EnglishLabData.passives.length;
              _step = 0;
              _try.clear();
              _score = null;
            }),
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            label: const Text('Soal berikutnya'),
          ),
        ]),
        const SizedBox(height: 8),
        _Card(
          child: Row(children: [
            Expanded(child: Text(it.active, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: t.textPrimary))),
            _Speak(it.active),
          ]),
        ),
        const SizedBox(height: 10),
        TextField(controller: _try, decoration: const InputDecoration(labelText: 'Tulis kalimat pasifnya…')),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton(onPressed: () => setState(() => _score = EnglishGrammar.similarity(_try.text, it.passive)), child: const Text('Periksa')),
          ProButton.outlined(onPressed: () => setState(() => _step = math.min(_step + 1, steps.length - 1)), icon: const Icon(Icons.lightbulb_outline_rounded, size: 18), label: Text(_step == 0 ? 'Tunjukkan langkah' : 'Langkah berikutnya')),
        ]),
        if (_score != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _score! >= 0.97 ? '✅ Tepat sekali!' : (_score! >= 0.75 ? '🟡 Hampir benar (${(_score! * 100).round()}%). Periksa “be” dan V3.' : '❌ Belum tepat (${(_score! * 100).round()}%).'),
              style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary),
            ),
          ),
        const SizedBox(height: 10),
        for (int k = 0; k <= _step; k++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _Card(
              color: k == steps.length - 1 ? const Color(0xFF22C55E).withOpacity(0.12) : null,
              child: Row(children: [
                CircleAvatar(radius: 12, backgroundColor: _kAccent, child: Text('${k + 1}', style: const TextStyle(fontSize: 11, color: Colors.white))),
                const SizedBox(width: 10),
                Expanded(child: Text(steps[k], style: TextStyle(color: t.textPrimary, fontWeight: k == steps.length - 1 ? FontWeight.w600 : FontWeight.w500))),
                if (k == steps.length - 1) _Speak(it.passive),
              ]),
            ),
          ),
        if (_step == steps.length - 1) Text('Catatan: ${it.note}', style: TextStyle(fontSize: 12, color: t.textSecondary)),
        const SizedBox(height: 18),
        const ProSectionHeader('Pembuat kalimat pasif', subtitle: 'Objek + be (sesuai tense) + V3 + by pelaku'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (int i = 0; i < _gTenses.length; i++) ProChip(label: EnglishGrammar.tense(_gTenses[i]).name, selected: i == _gTense, onTap: () => setState(() => _gTense = i)),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (int i = 0; i < EnglishGrammar.verbs.length; i++) ProChip(label: '${EnglishGrammar.verbs[i].base}→${EnglishGrammar.verbs[i].pp}', selected: i == _gVerb, onTap: () => setState(() => _gVerb = i)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: TextField(controller: _gObj, decoration: const InputDecoration(labelText: 'Objek (jadi subjek baru)'), onChanged: (_) => setState(() {}))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: _gAgent, decoration: const InputDecoration(labelText: 'Pelaku (by …)'), onChanged: (_) => setState(() {}))),
          const SizedBox(width: 8),
          ProChip(label: _gPlural ? 'Jamak' : 'Tunggal', selected: _gPlural, onTap: () => setState(() => _gPlural = !_gPlural)),
        ]),
        const SizedBox(height: 8),
        _Card(
          color: _kAccent.withOpacity(0.12),
          child: Row(children: [
            Expanded(child: Text(gen, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: t.textPrimary))),
            _Speak(gen),
          ]),
        ),
      ],
    );
  }
}

// ============================================================================
// 3. READING & LISTENING
// ============================================================================
class _ReadingPane extends StatefulWidget {
  final _EnglishLabScreenState lab;
  const _ReadingPane({required this.lab});
  @override
  State<_ReadingPane> createState() => _ReadingPaneState();
}

class _ReadingPaneState extends State<_ReadingPane> {
  int _text = 0;
  bool _listening = false; // mode simak: teks disembunyikan
  bool _showStructure = true;
  final Map<int, int> _answers = <int, int>{};
  final List<TapGestureRecognizer> _recs = <TapGestureRecognizer>[];
  String? _gloss;

  EnText get tx => EnglishLabData.texts[_text];

  @override
  void dispose() {
    for (final TapGestureRecognizer r in _recs) {
      r.dispose();
    }
    super.dispose();
  }

  void _select(int i) {
    EnglishVoice.instance.stop();
    setState(() {
      _text = i;
      _answers.clear();
      _gloss = null;
    });
  }

  List<InlineSpan> _spans(String para, int offset, List<int>? range, BoardTheme t) {
    // sorot kata yang sedang dibacakan & tandai kosakata glosarium
    final List<InlineSpan> out = <InlineSpan>[];
    final RegExp word = RegExp(r"[A-Za-z’'-]+|[^A-Za-z’'-]+");
    final String lower = para.toLowerCase();
    // posisi glosarium (frasa bisa lebih dari satu kata)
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

    for (final Match m in word.allMatches(para)) {
      final String s = m.group(0)!;
      final int gs = offset + m.start, ge = offset + m.end;
      final bool hot = range != null && range[0] < ge && range[1] > gs && RegExp(r'[A-Za-z]').hasMatch(s);
      final String? g = glossAt(m.start);
      TapGestureRecognizer? rec;
      if (g != null) {
        rec = TapGestureRecognizer()
          ..onTap = () {
            setState(() => _gloss = g);
            EnglishVoice.instance.speak(g);
          };
        _recs.add(rec);
      }
      out.add(TextSpan(
        text: s,
        recognizer: rec,
        style: TextStyle(
          backgroundColor: hot ? const Color(0xFFFDE047).withOpacity(0.55) : null,
          decoration: g != null ? TextDecoration.underline : null,
          decorationStyle: TextDecorationStyle.dotted,
          decorationColor: _kAccent,
          color: g != null ? (t.isDark ? const Color(0xFFC7D2FE) : const Color(0xFF4338CA)) : t.textPrimary,
          fontWeight: g != null ? FontWeight.w700 : FontWeight.w400,
        ),
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    for (final TapGestureRecognizer r in _recs) {
      r.dispose();
    }
    _recs.clear();
    final int correct = _answers.entries.where((e) => tx.questions[e.key].answer == e.value).length;
    final bool allDone = _answers.length == tx.questions.length;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (int i = 0; i < EnglishLabData.texts.length; i++) ProChip(label: '${EnglishLabData.texts[i].emoji} ${EnglishLabData.texts[i].genre}', selected: i == _text, color: _kAccent, onTap: () => _select(i)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tx.title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: t.textPrimary)),
              Text('${tx.genre} (${tx.genreId}) — ${tx.purpose}', style: TextStyle(fontSize: 12, color: t.textSecondary)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          ValueListenableBuilder<bool>(
            valueListenable: EnglishVoice.instance.speaking,
            builder: (_, sp, __) => ProButton.filled(
              style: FilledButton.styleFrom(backgroundColor: _kAccent),
              onPressed: () => sp ? EnglishVoice.instance.stop() : EnglishVoice.instance.speak(tx.fullText),
              icon: Icon(sp ? Icons.stop_rounded : Icons.play_arrow_rounded),
              label: Text(sp ? 'Berhenti' : 'Bacakan teks'),
            ),
          ),
          ProChip(label: _listening ? '🎧 Mode simak (teks tersembunyi)' : '📖 Mode baca', selected: _listening, onTap: () => setState(() => _listening = !_listening)),
          ProChip(label: 'Struktur teks', selected: _showStructure, onTap: () => setState(() => _showStructure = !_showStructure)),
          ProButton.outlined(
            onPressed: () => widget.lab.toBoard('${tx.emoji} ${tx.title} — ${tx.genre}\n${tx.parts.map((p) => '[${p[0]}] ${p[1]}').join('\n')}'),
            icon: const Icon(Icons.note_add_outlined, size: 18),
            label: const Text('Salin'),
          ),
        ]),
        const SizedBox(height: 10),
        if (_listening && !allDone)
          _Card(child: Text('🎧 Dengarkan teks dengan tombol “Bacakan teks”, lalu jawab pertanyaan. Teks akan muncul setelah semua soal dijawab.', style: TextStyle(color: t.textSecondary)))
        else
          ValueListenableBuilder<List<int>?>(
            valueListenable: EnglishVoice.instance.wordRange,
            builder: (_, range, __) {
              int off = 0;
              final List<Widget> paras = <Widget>[];
              for (final List<String> p in tx.parts) {
                paras.add(Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (_showStructure)
                      Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: _kAccent.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                        child: Text(p[0], style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _kAccent)),
                      ),
                    RichText(text: TextSpan(style: TextStyle(fontSize: 15.5, height: 1.6, color: t.textPrimary), children: _spans(p[1], off, range, t))),
                  ]),
                ));
                off += p[1].length + 2;
              }
              return _Card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: paras));
            },
          ),
        if (_gloss != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _Card(
              color: _kAccent.withOpacity(0.1),
              child: Text('📒 $_gloss = ${tx.glossary.entries.firstWhere((e) => e.key.toLowerCase() == _gloss!.toLowerCase(), orElse: () => MapEntry(_gloss!, '?')).value}', style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary)),
            ),
          ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final MapEntry<String, String> g in tx.glossary.entries) ProChip(label: '${g.key} = ${g.value}', onTap: () => EnglishVoice.instance.speak(g.key)),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: ProSectionHeader('Pertanyaan pemahaman', subtitle: '${tx.questions.length} soal')),
          _ScoreBadge(correct, _answers.length),
        ]),
        for (int qi = 0; qi < tx.questions.length; qi++) _question(t, qi),
      ],
    );
  }

  Widget _question(BoardTheme t, int qi) {
    final EnQuestion q = tx.questions[qi];
    final int? a = _answers[qi];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _Card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${qi + 1}. ${q.q}', style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary))),
            _Speak(q.q, size: 18),
          ]),
          const SizedBox(height: 6),
          for (int o = 0; o < q.options.length; o++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _Option(
                '${String.fromCharCode(65 + o)}. ${q.options[o]}',
                state: a == o ? (o == q.answer) : null,
                reveal: a != null && o == q.answer,
                onTap: a != null ? null : () => setState(() => _answers[qi] = o),
              ),
            ),
          if (a != null) Text((a == q.answer ? '✅ ' : '❌ ') + q.why, style: TextStyle(fontSize: 12, color: t.textSecondary)),
        ]),
      ),
    );
  }
}

// ============================================================================
// 4. SPEAKING & DIALOG
// ============================================================================
class _SpeakingPane extends StatefulWidget {
  final _EnglishLabScreenState lab;
  const _SpeakingPane({required this.lab});
  @override
  State<_SpeakingPane> createState() => _SpeakingPaneState();
}

class _SpeakingPaneState extends State<_SpeakingPane> {
  int _ex = 0;
  String _myRole = 'B';
  int _line = -1; // baris aktif saat bermain peran
  bool _running = false;
  final Map<int, double> _scores = <int, double>{};
  final Map<String, double> _phraseScores = <String, double>{};
  String _heard = '';
  int _session = 0;

  EnExpression get ex => EnglishLabData.expressions[_ex];

  @override
  void dispose() {
    _session++;
    EnglishVoice.instance.stop();
    super.dispose();
  }

  Future<double?> _practice(String target) async {
    setState(() => _heard = '…');
    final String? got = await EnglishVoice.instance.listen(onPartial: (p) {
      if (mounted) setState(() => _heard = p);
    });
    if (!mounted) return null;
    if (got == null) {
      setState(() => _heard = '');
      widget.lab.widget.controller.showCustomNotification('Pengenalan ucapan tidak tersedia di perangkat ini. Ucapkan kalimatnya, lalu tekan “Lanjut”.', isError: true);
      return null;
    }
    final double s = EnglishGrammar.similarity(got, target);
    setState(() => _heard = got);
    return s;
  }

  Future<void> _play() async {
    final int session = ++_session;
    setState(() {
      _running = true;
      _scores.clear();
      _line = 0;
    });
    while (mounted && session == _session && _line < ex.dialog.length) {
      final EnLine l = ex.dialog[_line];
      if (l.speaker != _myRole) {
        await EnglishVoice.instance.speak(l.text);
        if (!mounted || session != _session) return;
        setState(() => _line++);
      } else {
        // giliran siswa: tunggu tombol 🎤 / Lanjut
        return;
      }
    }
    if (mounted && session == _session) setState(() => _running = false);
  }

  Future<void> _myTurnSpeak() async {
    final EnLine l = ex.dialog[_line];
    final double? s = await _practice(l.text);
    if (s != null) setState(() => _scores[_line] = s);
  }

  void _next() {
    setState(() => _line++);
    _continue();
  }

  Future<void> _continue() async {
    final int session = _session;
    while (mounted && session == _session && _line < ex.dialog.length) {
      final EnLine l = ex.dialog[_line];
      if (l.speaker == _myRole) return;
      await EnglishVoice.instance.speak(l.text);
      if (!mounted || session != _session) return;
      setState(() => _line++);
    }
    if (mounted && session == _session) setState(() => _running = false);
  }

  void _stop() {
    _session++;
    EnglishVoice.instance.stop();
    setState(() {
      _running = false;
      _line = -1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final String myName = _myRole == 'A' ? ex.roleA : ex.roleB;
    final bool myTurn = _running && _line >= 0 && _line < ex.dialog.length && ex.dialog[_line].speaker == _myRole;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (int i = 0; i < EnglishLabData.expressions.length; i++)
            ProChip(
              label: '${EnglishLabData.expressions[i].emoji} ${EnglishLabData.expressions[i].title}',
              selected: i == _ex,
              color: _kAccent,
              onTap: () {
                _stop();
                setState(() {
                  _ex = i;
                  _phraseScores.clear();
                  _heard = '';
                });
              },
            ),
        ]),
        const SizedBox(height: 12),
        Text('${ex.title} — ${ex.titleId}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: t.textPrimary)),
        const SizedBox(height: 8),
        const ProSectionHeader('Ungkapan', subtitle: '🔊 dengarkan · 🎤 latih ucapan (dinilai otomatis)'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final List<String> p in ex.phrases)
            _Card(
              padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(p[0], style: TextStyle(fontSize: 10, color: t.textSecondary, fontWeight: FontWeight.w700)),
                  Text(p[1], style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: t.textPrimary)),
                ]),
                _Speak(p[1], size: 18),
                IconButton(
                  tooltip: 'Latih ucapan',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.mic_rounded, size: 18),
                  onPressed: () async {
                    final double? s = await _practice(p[1].replaceAll('…', ''));
                    if (s != null) setState(() => _phraseScores[p[1]] = s);
                  },
                ),
                if (_phraseScores[p[1]] != null) Padding(padding: const EdgeInsets.only(right: 6), child: Text('${(_phraseScores[p[1]]! * 100).round()}%', style: TextStyle(fontWeight: FontWeight.w700, color: _phraseScores[p[1]]! >= 0.8 ? const Color(0xFF22C55E) : const Color(0xFFF59E0B)))),
              ]),
            ),
        ]),
        if (_heard.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('🎤 Terdengar: “$_heard”', style: TextStyle(fontStyle: FontStyle.italic, color: t.textSecondary)),
          ),
        const SizedBox(height: 18),
        ProSectionHeader('Bermain peran', subtitle: ex.situation),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('Saya berperan sebagai:', style: TextStyle(color: t.textSecondary)),
          ProChip(label: ex.roleA, selected: _myRole == 'A', onTap: _running ? null : () => setState(() => _myRole = 'A')),
          ProChip(label: ex.roleB, selected: _myRole == 'B', onTap: _running ? null : () => setState(() => _myRole = 'B')),
          if (!_running) ProButton.filled(style: FilledButton.styleFrom(backgroundColor: _kAccent), onPressed: _play, icon: const Icon(Icons.play_arrow_rounded), label: const Text('Mulai dialog')) else ProButton.outlined(onPressed: _stop, icon: const Icon(Icons.stop_rounded), label: const Text('Berhenti')),
          ProButton.outlined(
            onPressed: () => widget.lab.toBoard('${ex.emoji} ${ex.title}\n${ex.situation}\n${ex.dialog.map((l) => '${l.speaker == 'A' ? ex.roleA : ex.roleB}: ${l.text}').join('\n')}'),
            icon: const Icon(Icons.note_add_outlined, size: 18),
            label: const Text('Salin'),
          ),
        ]),
        const SizedBox(height: 10),
        for (int i = 0; i < ex.dialog.length; i++) _bubble(t, i),
        if (myTurn)
          _Card(
            color: _kAccent.withOpacity(0.14),
            child: Row(children: [
              Expanded(child: Text('Giliran Anda ($myName): ucapkan kalimat yang disorot.', style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary))),
              ValueListenableBuilder<bool>(
                valueListenable: EnglishVoice.instance.listening,
                builder: (_, on, __) => ProButton.filled(onPressed: on ? null : _myTurnSpeak, icon: Icon(on ? Icons.graphic_eq_rounded : Icons.mic_rounded), label: Text(on ? 'Mendengarkan…' : 'Bicara')),
              ),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: _next, child: const Text('Lanjut')),
            ]),
          ),
        if (!_running && _scores.isNotEmpty)
          _Card(
            color: const Color(0xFF22C55E).withOpacity(0.1),
            child: Text('Dialog selesai! Rata-rata kemiripan ucapan: ${(_scores.values.reduce((a, b) => a + b) / _scores.length * 100).round()}%', style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary)),
          ),
      ],
    );
  }

  Widget _bubble(BoardTheme t, int i) {
    final EnLine l = ex.dialog[i];
    final bool mine = l.speaker == _myRole;
    final bool active = i == _line && _running;
    final String name = l.speaker == 'A' ? ex.roleA : ex.roleB;
    final double? s = _scores[i];
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          decoration: BoxDecoration(
            color: mine ? _kAccent.withOpacity(active ? 0.3 : 0.14) : (t.isDark ? Colors.white.withOpacity(active ? 0.14 : 0.05) : Colors.black.withOpacity(active ? 0.1 : 0.04)),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: active ? const Color(0xFFFDE047) : Colors.transparent, width: 2),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: t.textSecondary)),
                Text(l.text, style: TextStyle(fontSize: 14, color: t.textPrimary)),
                if (s != null) Text('Kemiripan ucapan ${(s * 100).round()}%', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: s >= 0.8 ? const Color(0xFF22C55E) : const Color(0xFFF59E0B))),
              ]),
            ),
            _Speak(l.text, size: 18),
          ]),
        ),
      ),
    );
  }
}
