// ============================================================================
// ENGINE ADDON: BAHASA INGGRIS · KOSAKATA & GAME  (engine id: "english_vocab")
// Semua materi dari paket JSON (modul "vocab_theme"):
//   • Kartu bergambar (balik kartu, IPA, arti, contoh, suara)
//   • Kuis dengar  : dengarkan kata → pilih gambar
//   • Kuis gambar  : lihat gambar → pilih kata
//   • Hujan gambar : gambar jatuh; disentuh berbunyi ("apple!"); mode tangkap kata
//   • Pasangkan    : memori kartu gambar ↔ kata
// Skor dilaporkan ke ctx.onScore → tersimpan di user_addons.scores
//
// Tampilan: ringkas & lembut, tanpa garis tepi, ikut tema gelap.
// HP → pilihan mode di bawah (seperti navigasi aplikasi), isi memenuhi layar.
// ============================================================================

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_ui.dart';

import '../engine_api.dart';
import 'english_voice.dart';

const Color _kAccent = AddonUi.indigo;
const Color _kGood = Color(0xFF10B981);
const Color _kBad = Color(0xFFF43F5E);

// ----------------------------------------------------------------------------
// DATA
// ----------------------------------------------------------------------------
class VocabWord {
  final String word, meaning, ipa, example, emoji;
  final String? image; // "assets/x.png" (dari paket) atau URL http(s)
  const VocabWord({required this.word, required this.meaning, this.ipa = '', this.example = '', this.emoji = '', this.image});

  factory VocabWord.fromJson(Map<String, dynamic> j) => VocabWord(
    word: '${j['word'] ?? ''}'.trim(),
    meaning: '${j['meaning'] ?? ''}'.trim(),
    ipa: '${j['ipa'] ?? ''}',
    example: '${j['example'] ?? ''}',
    emoji: '${j['emoji'] ?? ''}',
    image: (j['image'] as String?)?.trim().isEmpty ?? true ? null : (j['image'] as String).trim(),
  );

  String get article => RegExp(r'^[aeiouAEIOU]').hasMatch(word) ? 'an' : 'a';
}

class VocabTheme {
  final String id, title, titleId, emoji;
  final List<VocabWord> words;
  final List<String> games;
  const VocabTheme({required this.id, required this.title, this.titleId = '', this.emoji = '📘', required this.words, this.games = const []});

  factory VocabTheme.fromJson(Map<String, dynamic> j) => VocabTheme(
    id: '${j['id']}',
    title: '${j['title'] ?? j['id']}',
    titleId: '${j['title_id'] ?? ''}',
    emoji: '${j['emoji'] ?? '📘'}',
    words: [
      for (final dynamic w in (j['words'] as List? ?? const []))
        if (w is Map) VocabWord.fromJson(w.cast<String, dynamic>()),
    ]..removeWhere((w) => w.word.isEmpty),
    games: [for (final dynamic g in (j['games'] as List? ?? const [])) '$g'],
  );

  bool allows(String g) => games.isEmpty || games.contains(g);
}

// ----------------------------------------------------------------------------
// ENGINE
// ----------------------------------------------------------------------------
class EnglishVocabEngine extends StatefulWidget {
  final AddonEngineContext ctx;
  const EnglishVocabEngine({super.key, required this.ctx});
  @override
  State<EnglishVocabEngine> createState() => _EnglishVocabEngineState();
}

class _EnglishVocabEngineState extends State<EnglishVocabEngine> {
  late final List<VocabTheme> themes = [
    for (final Map<String, dynamic> m in widget.ctx.pack.modules)
      if ('${m['type']}' == 'vocab_theme') VocabTheme.fromJson(m),
  ]..removeWhere((t) => t.words.isEmpty);
  int _theme = 0;
  int _mode = 0;

  static const List<(String, String, IconData)> _modes = [
    ('cards', 'Kartu', Icons.style_rounded),
    ('listen_quiz', 'Dengar', Icons.hearing_rounded),
    ('picture_quiz', 'Tebak', Icons.image_search_rounded),
    ('falling_pictures', 'Hujan', Icons.water_drop_rounded),
    ('memory_match', 'Pasang', Icons.grid_view_rounded),
  ];

  @override
  void dispose() {
    AddonEnglishVoice.instance.stop();
    super.dispose();
  }

  void _score(String game, int score, int total) => widget.ctx.onScore('${themes[_theme].id}:$game', score, total);

  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    if (themes.isEmpty)
      return Center(
        child: Text('Paket ini belum berisi tema kosakata.', style: TextStyle(fontSize: 13, color: u.sub)),
      );
    final VocabTheme th = themes[_theme.clamp(0, themes.length - 1)];
    final List<(String, String, IconData)> modes = _modes.where((m) => th.allows(m.$1) || (m.$1 == 'picture_quiz' && th.allows('listen_quiz'))).toList();
    final int mode = _mode.clamp(0, modes.length - 1);
    final String modeId = modes[mode].$1;

    final Widget body = switch (modeId) {
      'cards' => _CardsView(key: ValueKey('c${th.id}'), theme: th, pack: widget.ctx),
      'listen_quiz' => _QuizView(key: ValueKey('l${th.id}'), theme: th, listen: true, pack: widget.ctx, onDone: (s, t) => _score('listen_quiz', s, t)),
      'picture_quiz' => _QuizView(key: ValueKey('p${th.id}'), theme: th, listen: false, pack: widget.ctx, onDone: (s, t) => _score('picture_quiz', s, t)),
      'falling_pictures' => _FallingGame(key: ValueKey('f${th.id}'), theme: th, onDone: (s, t) => _score('falling_pictures', s, t)),
      _ => _MemoryGame(key: ValueKey('m${th.id}'), theme: th, pack: widget.ctx, onDone: (s, t) => _score('memory_match', s, t)),
    };

    return LayoutBuilder(
      builder: (context, box) {
        final bool wide = box.maxWidth >= 720;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // tema + pengaturan suara
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 2, 10, 6),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(left: 12),
                        itemCount: themes.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, i) => _Pill(
                          text: '${themes[i].emoji}  ${themes[i].title}',
                          selected: i == _theme,
                          onTap: () => setState(() {
                            _theme = i;
                            _mode = 0;
                          }),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const _VoiceToggles(),
                ],
              ),
            ),
            if (wide)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _ModeTabs(modes: modes, index: mode, onTap: (i) => setState(() => _mode = i)),
                ),
              ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(wide ? 12 : 10, 0, wide ? 12 : 10, wide ? 12 : 0),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: KeyedSubtree(key: ValueKey('$modeId${th.id}'), child: body),
                ),
              ),
            ),
            if (!wide) _BottomModes(modes: modes, index: mode, onTap: (i) => setState(() => _mode = i)),
          ],
        );
      },
    );
  }
}

// ----------------------------------------------------------------------------
// KOMPONEN KECIL
// ----------------------------------------------------------------------------
class _Pill extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  const _Pill({required this.text, required this.selected, required this.onTap, this.icon});
  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? _kAccent : u.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: selected ? [BoxShadow(color: _kAccent.withOpacity(0.28), blurRadius: 10, offset: const Offset(0, 3))] : u.shadow(null, 0.4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 14, color: selected ? Colors.white : u.sub), const SizedBox(width: 5)],
            Text(
              text,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: selected ? Colors.white : u.text),
            ),
          ],
        ),
      ),
    );
  }
}

class _VoiceToggles extends StatefulWidget {
  const _VoiceToggles();
  @override
  State<_VoiceToggles> createState() => _VoiceTogglesState();
}

class _VoiceTogglesState extends State<_VoiceToggles> {
  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    final AddonEnglishVoice v = AddonEnglishVoice.instance;
    Widget b(String t, String tip, VoidCallback onTap) => Tooltip(
      message: tip,
      child: GestureDetector(
        onTap: () => setState(onTap),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: u.surface2, borderRadius: BorderRadius.circular(20)),
          child: Text(
            t,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: u.text),
          ),
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        b(v.accent == 'en-US' ? '🇺🇸 US' : '🇬🇧 UK', 'Logat', () => v.accent = v.accent == 'en-US' ? 'en-GB' : 'en-US'),
        const SizedBox(width: 6),
        b(v.slow ? '🐢' : '🗣️', v.slow ? 'Suara pelan' : 'Suara normal', () => v.slow = !v.slow),
      ],
    );
  }
}

/// Navigasi mode di bawah (HP).
class _BottomModes extends StatelessWidget {
  final List<(String, String, IconData)> modes;
  final int index;
  final ValueChanged<int> onTap;
  const _BottomModes({required this.modes, required this.index, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(8, 6, 8, 6 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: u.surface,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(u.dark ? 0.3 : 0.05), blurRadius: 16, offset: const Offset(0, -4))],
      ),
      child: Row(
        children: [
          for (int i = 0; i < modes.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(color: i == index ? u.soft(_kAccent, 0.16) : Colors.transparent, borderRadius: BorderRadius.circular(20)),
                      child: Icon(modes[i].$3, size: 20, color: i == index ? u.onSoft(_kAccent) : u.faint),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      modes[i].$2,
                      style: TextStyle(fontSize: 10.5, fontWeight: i == index ? FontWeight.w700 : FontWeight.w500, color: i == index ? u.text : u.sub),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tab mode di atas (tablet/desktop).
class _ModeTabs extends StatelessWidget {
  final List<(String, String, IconData)> modes;
  final int index;
  final ValueChanged<int> onTap;
  const _ModeTabs({required this.modes, required this.index, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: u.surface2, borderRadius: BorderRadius.circular(16)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < modes.length; i++)
            GestureDetector(
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: i == index ? u.surface : Colors.transparent, borderRadius: BorderRadius.circular(12), boxShadow: i == index ? u.shadow(null, 0.5) : null),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(modes[i].$3, size: 15, color: i == index ? _kAccent : u.sub),
                    const SizedBox(width: 6),
                    Text(
                      modes[i].$2,
                      style: TextStyle(fontSize: 12, fontWeight: i == index ? FontWeight.w700 : FontWeight.w500, color: i == index ? u.text : u.sub),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Pic extends StatelessWidget {
  final VocabWord w;
  final double size;
  final AddonEngineContext pack;
  const _Pic(this.w, this.size, this.pack);
  @override
  Widget build(BuildContext context) {
    final String? img = w.image;
    if (img != null) {
      if (img.startsWith('http')) return Image.network(img, width: size, height: size, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _emoji());
      final Uint8List? b = pack.pack.asset(img);
      if (b != null) return Image.memory(b, width: size, height: size, fit: BoxFit.contain, gaplessPlayback: true);
    }
    return _emoji();
  }

  Widget _emoji() => SizedBox(
    width: size,
    height: size,
    child: Center(
      child: Text(w.emoji.isNotEmpty ? w.emoji : w.word.substring(0, 1).toUpperCase(), style: TextStyle(fontSize: size * 0.74)),
    ),
  );
}

class _SpeakBtn extends StatelessWidget {
  final String text;
  final double size;
  const _SpeakBtn(this.text, {this.size = 16});
  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    return Material(
      color: u.soft(_kAccent, 0.12),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => AddonEnglishVoice.instance.speak(text),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Icon(Icons.volume_up_rounded, size: size, color: u.onSoft(_kAccent)),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const _Chip(this.text, {this.color = _kGood, this.icon});
  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: u.soft(color, 0.14), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: u.onSoft(color)), const SizedBox(width: 4)],
          Text(
            text,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: u.onSoft(color)),
          ),
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tip;
  const _RoundIcon(this.icon, this.onTap, {this.tip});
  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    final Widget w = Material(
      color: u.surface2,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Icon(icon, size: 17, color: u.text),
        ),
      ),
    );
    return tip == null ? w : Tooltip(message: tip!, child: w);
  }
}

// ----------------------------------------------------------------------------
// 1. KARTU
// ----------------------------------------------------------------------------
class _CardsView extends StatefulWidget {
  final VocabTheme theme;
  final AddonEngineContext pack;
  const _CardsView({super.key, required this.theme, required this.pack});
  @override
  State<_CardsView> createState() => _CardsViewState();
}

class _CardsViewState extends State<_CardsView> {
  final Set<int> _flipped = <int>{};

  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    final List<VocabWord> ws = widget.theme.words;
    return LayoutBuilder(
      builder: (ctx, c) {
        final int cols = (c.maxWidth / 170).floor().clamp(2, 6);
        return GridView.builder(
          padding: const EdgeInsets.only(top: 4, bottom: 12),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.86),
          itemCount: ws.length,
          itemBuilder: (ctx, i) {
            final VocabWord w = ws[i];
            final bool back = _flipped.contains(i);
            return GestureDetector(
              onTap: () {
                setState(() => back ? _flipped.remove(i) : _flipped.add(i));
                if (!back) AddonEnglishVoice.instance.speak(w.word);
              },
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                transitionBuilder: (child, a) => ScaleTransition(
                  scale: Tween<double>(begin: 0.94, end: 1).animate(a),
                  child: FadeTransition(opacity: a, child: child),
                ),
                child: Container(
                  key: ValueKey<bool>(back),
                  padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                  decoration: u.card(radius: 20, color: back ? u.soft(_kAccent, 0.10) : u.surface, shadowStrength: 0.6),
                  child: back
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              w.meaning,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: u.onSoft(_kAccent)),
                            ),
                            if (w.example.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Flexible(
                                child: Text(
                                  '“${w.example}”',
                                  textAlign: TextAlign.center,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, height: 1.35, color: u.sub),
                                ),
                              ),
                              const SizedBox(height: 6),
                              _SpeakBtn(w.example, size: 15),
                            ],
                          ],
                        )
                      : Column(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: FittedBox(child: _Pic(w, 90, widget.pack)),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              w.word,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: u.text),
                            ),
                            if (w.ipa.isNotEmpty)
                              Text(
                                w.ipa,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11, color: u.faint),
                              ),
                            const SizedBox(height: 6),
                            _SpeakBtn(w.word),
                          ],
                        ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ----------------------------------------------------------------------------
// 2. KUIS (dengar / gambar) — 10 soal per ronde
// ----------------------------------------------------------------------------
class _QuizView extends StatefulWidget {
  final VocabTheme theme;
  final bool listen;
  final AddonEngineContext pack;
  final void Function(int score, int total) onDone;
  const _QuizView({super.key, required this.theme, required this.listen, required this.pack, required this.onDone});
  @override
  State<_QuizView> createState() => _QuizViewState();
}

class _QuizViewState extends State<_QuizView> {
  static const int rounds = 10;
  final math.Random _rnd = math.Random();
  late VocabWord _q;
  List<VocabWord> _opts = <VocabWord>[];
  VocabWord? _picked;
  int _n = 0, _right = 0;

  /// Tanpa setState: perubahan soal/jawaban cukup menaikkan [_rev];
  /// hanya isi kuis ini yang dibangun ulang.
  final ValueNotifier<int> _rev = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _next();
  }

  @override
  void dispose() {
    _rev.dispose();
    super.dispose();
  }

  void _next() {
    final List<VocabWord> ws = widget.theme.words;
    _q = ws[_rnd.nextInt(ws.length)];
    final Set<VocabWord> s = <VocabWord>{_q};
    while (s.length < math.min(4, ws.length)) {
      s.add(ws[_rnd.nextInt(ws.length)]);
    }
    _opts = s.toList()..shuffle(_rnd);
    _picked = null;
    _n++;
    // soal dengar: langsung ucapkan katanya (tanpa jeda buatan)
    if (widget.listen) WidgetsBinding.instance.addPostFrameCallback((_) => AddonEnglishVoice.instance.speak(_q.word));
  }

  void _answer(VocabWord o) {
    if (_picked != null) return;
    final bool ok = identical(o, _q);
    ok ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    _picked = o;
    if (ok) _right++;
    _rev.value++;
    // yang diketuk langsung bersuara (memotong suara lain), lalu umpan balik menyusul
    final AddonEnglishVoice v = AddonEnglishVoice.instance;
    v.speak(o.word);
    v.speak(ok ? 'Correct!' : 'No. It is ${_q.article} ${_q.word}.', queue: true);
    if (_n >= rounds) widget.onDone(_right, rounds);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(valueListenable: _rev, builder: (context, _, __) => _view(context));

  Widget _view(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    final bool finished = _n >= rounds && _picked != null;
    return LayoutBuilder(
      builder: (context, box) {
        final double maxW = math.min(box.maxWidth, 620);
        final double optW = (maxW - 10) / 2;
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: maxW,
            child: ListView(
              padding: const EdgeInsets.only(top: 4, bottom: 16),
              children: [
                // progres
                Row(
                  children: [
                    Text(
                      'Soal $_n/$rounds',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: u.sub),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(value: _n / rounds, minHeight: 6, color: _kAccent, backgroundColor: u.surface3),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _Chip('Benar $_right', icon: Icons.check_rounded),
                  ],
                ),
                const SizedBox(height: 14),
                // soal
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
                  decoration: u.card(radius: 22, shadowStrength: 0.6),
                  child: Column(
                    children: [
                      if (widget.listen)
                        GestureDetector(
                          onTap: () => AddonEnglishVoice.instance.speak(_q.word),
                          child: Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: [Color.lerp(_kAccent, Colors.white, 0.15)!, _kAccent], begin: Alignment.topLeft, end: Alignment.bottomRight),
                              boxShadow: [BoxShadow(color: _kAccent.withOpacity(0.35), blurRadius: 18, offset: const Offset(0, 6))],
                            ),
                            child: const Icon(Icons.volume_up_rounded, color: Colors.white, size: 34),
                          ),
                        )
                      else
                        _Pic(_q, 110, widget.pack),
                      const SizedBox(height: 12),
                      Text(
                        widget.listen ? 'Gambar mana yang kamu dengar?' : 'Apa nama gambar ini dalam bahasa Inggris?',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: u.sub),
                      ),
                      if (widget.listen)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('Ketuk tombol untuk mendengar lagi', style: TextStyle(fontSize: 11, color: u.faint)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // pilihan
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final VocabWord o in _opts) SizedBox(width: optW, child: _option(u, o)),
                  ],
                ),
                if (_picked != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: u.card(radius: 18, color: u.soft(identical(_picked, _q) ? _kGood : _kBad, 0.10), shadowStrength: 0),
                    child: Row(
                      children: [
                        _Pic(_q, 40, widget.pack),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: _q.word,
                                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: u.text),
                                    ),
                                    if (_q.ipa.isNotEmpty)
                                      TextSpan(
                                        text: '  ${_q.ipa}',
                                        style: TextStyle(fontSize: 11.5, color: u.faint),
                                      ),
                                  ],
                                ),
                              ),
                              Text(_q.meaning, style: TextStyle(fontSize: 12.5, color: u.sub)),
                              if (_q.example.isNotEmpty)
                                Text(
                                  '“${_q.example}”',
                                  style: TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: u.sub),
                                ),
                            ],
                          ),
                        ),
                        _SpeakBtn(_q.example.isNotEmpty ? _q.example : _q.word),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AddonPrimaryButton(
                    text: finished ? 'Skor $_right/$rounds · Main lagi' : 'Berikutnya',
                    icon: finished ? Icons.replay_rounded : Icons.arrow_forward_rounded,
                    color: _kAccent,
                    height: 46,
                    onTap: () {
                      if (finished) {
                        _n = 0;
                        _right = 0;
                      }
                      _next();
                      _rev.value++;
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _option(AddonUi u, VocabWord o) {
    Color bg = u.surface;
    Color? mark;
    if (_picked != null) {
      if (identical(o, _q)) {
        bg = u.soft(_kGood, 0.16);
        mark = _kGood;
      } else if (identical(o, _picked)) {
        bg = u.soft(_kBad, 0.14);
        mark = _kBad;
      }
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: u.card(radius: 18, color: bg, shadowStrength: _picked == null ? 0.5 : 0.2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _answer(o),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 10, vertical: widget.listen ? 10 : 16),
            child: Stack(
              alignment: Alignment.center,
              children: [
                widget.listen
                    ? _Pic(o, 72, widget.pack)
                    : Text(
                        o.word,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: u.text),
                      ),
                if (mark != null) Positioned(top: 0, right: 0, child: Icon(mark == _kGood ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 18, color: mark)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------------
// 3. HUJAN GAMBAR
// ----------------------------------------------------------------------------
class _Drop {
  final VocabWord w;
  final double x, vy, size, phase;
  double y;
  double pop = -1;
  _Drop(this.w, this.x, this.y, this.vy, this.size, this.phase);
}

class _FallingGame extends StatefulWidget {
  final VocabTheme theme;
  final void Function(int score, int total) onDone;
  const _FallingGame({super.key, required this.theme, required this.onDone});
  @override
  State<_FallingGame> createState() => _FallingGameState();
}

class _FallingGameState extends State<_FallingGame> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  final List<_Drop> _drops = <_Drop>[];
  final List<List<Object>> _floats = <List<Object>>[]; // [teks, x, y, umur, warna]
  final math.Random _rnd = math.Random();
  Duration _last = Duration.zero;
  Size _size = const Size(600, 400);
  double _spawn = 0, _time = 0;
  int _mode = 0; // 0 bebas, 1 dengar & tangkap
  int _score = 0, _lives = 3, _streak = 0;
  VocabWord? _target;
  bool _over = false, _paused = false;
  bool _dark = false;

  List<VocabWord> get words => widget.theme.words;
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
      _paused = false;
      _target = null;
    });
    if (mode == 1) _newTarget();
  }

  void _newTarget({bool queue = false}) {
    VocabWord t = words[_rnd.nextInt(words.length)];
    while (words.length > 1 && identical(t, _target)) {
      t = words[_rnd.nextInt(words.length)];
    }
    setState(() => _target = t);
    AddonEnglishVoice.instance.speak('Find the ${t.word}.', queue: queue);
  }

  void _tick(Duration e) {
    final double dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = e;
    if (_paused || _over) return;
    _time += dt;
    _spawn -= dt;
    if (_spawn <= 0) {
      _spawn = math.max(0.45, (_mode == 0 ? 0.9 : 1.15) - level * 0.07);
      VocabWord w = words[_rnd.nextInt(words.length)];
      if (_target != null && _rnd.nextDouble() < 0.35) w = _target!;
      final double size = (_size.shortestSide * (0.13 + _rnd.nextDouble() * 0.05)).clamp(46.0, 110.0);
      final double speed = _size.height * (0.12 + level * 0.018) * (0.85 + _rnd.nextDouble() * 0.3);
      _drops.add(_Drop(w, 0.08 + _rnd.nextDouble() * 0.84, -size, speed, size, _rnd.nextDouble() * 6.28));
    }
    for (final _Drop d in _drops) {
      if (d.pop >= 0) {
        d.pop += dt * 2.5;
      } else {
        d.y += d.vy * dt;
      }
    }
    final double ground = _size.height - 20;
    for (final _Drop d in _drops.where((d) => d.pop < 0 && d.y > ground).toList()) {
      if (_mode == 1 && identical(d.w, _target)) _miss();
    }
    _drops.removeWhere((d) => d.pop > 1 || (d.pop < 0 && d.y > ground));
    for (final List<Object> f in _floats) {
      f[3] = (f[3] as double) + dt;
    }
    _floats.removeWhere((f) => (f[3] as double) > 1.4);
    _frame.value++;
  }

  void _miss() {
    _lives--;
    _streak = 0;
    HapticFeedback.mediumImpact();
    if (_lives <= 0) {
      _over = true;
      widget.onDone(_score, math.max(_score, 100));
      AddonEnglishVoice.instance.speak('Game over! Your score is $_score.', queue: true);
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
    HapticFeedback.selectionClick();
    d.pop = 0;
    if (_mode == 0) {
      _score++;
      _floats.add(<Object>[d.w.word, at.dx, at.dy, 0.0, _kAccent]);
      AddonEnglishVoice.instance.speak(d.w.word);
    } else if (identical(d.w, _target)) {
      _streak++;
      final int pts = 10 + math.min(_streak, 5) * 2;
      _score += pts;
      _floats.add(<Object>['✓ ${d.w.word} +$pts', at.dx, at.dy, 0.0, _kGood]);
      AddonEnglishVoice.instance.speak(_streak >= 3 ? 'Excellent! ${d.w.word}!' : 'Yes! ${d.w.word}!');
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted && !_over) _newTarget(queue: true);
      });
    } else {
      _floats.add(<Object>['✗ ${d.w.word}', at.dx, at.dy, 0.0, _kBad]);
      AddonEnglishVoice.instance.speak('No, that is ${d.w.article} ${d.w.word}.');
      _miss();
      // ingatkan lagi kata yang dicari (menunggu kalimat sebelumnya selesai)
      if (!_over && _target != null) AddonEnglishVoice.instance.speak('Find the ${_target!.word}.', queue: true);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    _dark = u.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 34,
          child: Row(
            children: [
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _Pill(text: 'Sentuh & dengar', icon: Icons.touch_app_rounded, selected: _mode == 0, onTap: () => _restart(0)),
                    const SizedBox(width: 6),
                    _Pill(text: 'Dengar & tangkap', icon: Icons.hearing_rounded, selected: _mode == 1, onTap: () => _restart(1)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (_mode == 1 && _target != null) ...[_RoundIcon(Icons.volume_up_rounded, () => AddonEnglishVoice.instance.speak('Find the ${_target!.word}.'), tip: 'Ulangi kata'), const SizedBox(width: 6)],
              _RoundIcon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded, () => setState(() => _paused = !_paused), tip: _paused ? 'Lanjut' : 'Jeda'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: LayoutBuilder(
              builder: (ctx, c) {
                _size = Size(c.maxWidth, c.maxHeight);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => _tap(d.localPosition),
                      child: RepaintBoundary(child: CustomPaint(painter: _RainPainter(this, _frame))),
                    ),
                    // HUD melayang
                    Positioned(
                      top: 10,
                      left: 10,
                      right: 10,
                      child: IgnorePointer(
                        child: Row(
                          children: [
                            _glass('⭐ $_score  ·  Lv $level'),
                            const Spacer(),
                            if (_mode == 1) _glass('❤️' * math.max(0, _lives)),
                          ],
                        ),
                      ),
                    ),
                    if (_paused && !_over)
                      Container(
                        color: Colors.black26,
                        child: const Center(child: Icon(Icons.pause_circle_filled_rounded, size: 64, color: Colors.white)),
                      ),
                    if (_over)
                      Container(
                        color: Colors.black.withOpacity(0.35),
                        child: Center(
                          child: Container(
                            margin: const EdgeInsets.all(24),
                            padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
                            constraints: const BoxConstraints(maxWidth: 320),
                            decoration: u.card(radius: 24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Permainan selesai',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: u.text),
                                ),
                                const SizedBox(height: 4),
                                Text('Skor $_score · Level $level', style: TextStyle(fontSize: 13, color: u.sub)),
                                const SizedBox(height: 16),
                                AddonPrimaryButton(text: 'Main lagi', icon: Icons.replay_rounded, color: _kAccent, height: 44, onTap: () => _restart(_mode)),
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
        const SizedBox(height: 10),
      ],
    );
  }

  static Widget _glass(String t) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: Colors.white.withOpacity(0.75), borderRadius: BorderRadius.circular(20)),
    child: Text(
      t,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1F2937)),
    ),
  );
}

class _RainPainter extends CustomPainter {
  final _FallingGameState g;
  _RainPainter(this.g, Listenable repaint) : super(repaint: repaint);

  static final Map<String, TextPainter> _cache = <String, TextPainter>{};
  static TextPainter _tp(String s) => _cache.putIfAbsent(
    s,
    () => TextPainter(
      text: TextSpan(text: s, style: const TextStyle(fontSize: 64)),
      textDirection: TextDirection.ltr,
    )..layout(),
  );

  @override
  void paint(Canvas c, Size s) {
    final List<Color> sky = g._dark ? const [Color(0xFF1E3A5F), Color(0xFF0F172A)] : const [Color(0xFF93C5FD), Color(0xFFE0F2FE)];
    c.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), sky));
    final Paint cloud = Paint()..color = Colors.white.withOpacity(g._dark ? 0.12 : 0.85);
    for (int i = 0; i < 4; i++) {
      final Offset o = Offset(((g._time * 12 + i * 260) % (s.width + 200)) - 100, 60.0 + i * 22);
      c.drawCircle(o, 22, cloud);
      c.drawCircle(o + const Offset(22, 6), 18, cloud);
      c.drawCircle(o + const Offset(-20, 8), 16, cloud);
    }
    c.drawRect(Rect.fromLTWH(0, s.height - 20, s.width, 20), Paint()..color = g._dark ? const Color(0xFF166534) : const Color(0xFF84CC16));
    for (final _Drop d in g._drops) {
      final Offset o = Offset(d.x * s.width + math.sin(g._time * 2 + d.phase) * 10, d.y);
      final TextPainter tp = _tp(d.w.emoji.isNotEmpty ? d.w.emoji : d.w.word.substring(0, 1).toUpperCase());
      double k = d.size / 64, a = 1;
      if (d.pop >= 0) {
        k *= 1 + d.pop * 0.8;
        a = (1 - d.pop).clamp(0.0, 1.0);
      }
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(math.sin(g._time * 3 + d.phase) * 0.15);
      c.scale(k);
      if (a < 1) c.saveLayer(const Rect.fromLTWH(-70, -70, 140, 140), Paint()..color = Color.fromRGBO(0, 0, 0, a));
      tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      if (a < 1) c.restore();
      c.restore();
    }
    for (final List<Object> f in g._floats) {
      final double age = f[3] as double;
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: f[0] as String,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: (f[4] as Color).withOpacity((1.4 - age).clamp(0.0, 1.0)),
            shadows: const [Shadow(color: Colors.white, blurRadius: 6)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset((f[1] as double) - tp.width / 2, (f[2] as double) - 40 - age * 50));
    }
  }

  @override
  bool shouldRepaint(covariant _RainPainter o) => false;
}

// ----------------------------------------------------------------------------
// 4. PASANGKAN (memori gambar ↔ kata) — kartu menyesuaikan tinggi layar
// ----------------------------------------------------------------------------
class _MemoryGame extends StatefulWidget {
  final VocabTheme theme;
  final AddonEngineContext pack;
  final void Function(int score, int total) onDone;
  const _MemoryGame({super.key, required this.theme, required this.pack, required this.onDone});
  @override
  State<_MemoryGame> createState() => _MemoryGameState();
}

class _MemoryGameState extends State<_MemoryGame> {
  final math.Random _rnd = math.Random();
  late List<(VocabWord, bool)> _cards;
  final Set<int> _open = <int>{}, _done = <int>{};
  int _moves = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    final List<VocabWord> pick = (List<VocabWord>.from(widget.theme.words)..shuffle(_rnd)).take(6).toList();
    _cards = [
      for (final VocabWord w in pick) ...[(w, true), (w, false)],
    ]..shuffle(_rnd);
    _open.clear();
    _done.clear();
    _moves = 0;
  }

  Future<void> _flip(int i) async {
    if (_busy || _open.contains(i) || _done.contains(i)) return;
    setState(() => _open.add(i));
    AddonEnglishVoice.instance.speak(_cards[i].$1.word);
    if (_open.length < 2) return;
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
    if (match && _done.length == _cards.length) {
      final int pairs = _cards.length ~/ 2;
      widget.onDone(math.max(0, 100 - (_moves - pairs) * 8), 100);
      AddonEnglishVoice.instance.speak('Well done! You finished in $_moves moves.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AddonUi u = AddonUi.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _Chip('Langkah $_moves', color: _kAccent, icon: Icons.touch_app_rounded),
            const SizedBox(width: 6),
            _Chip('${_done.length ~/ 2}/${_cards.length ~/ 2} pasang', icon: Icons.check_rounded),
            const Spacer(),
            _RoundIcon(Icons.shuffle_rounded, () => setState(_deal), tip: 'Acak ulang'),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: LayoutBuilder(
            builder: (ctx, c) {
              const double gap = 8;
              final int cols = c.maxWidth > 700 ? 6 : (c.maxWidth > 420 ? 4 : 3);
              final int rows = (_cards.length / cols).ceil();
              final double cw = (c.maxWidth - gap * (cols - 1)) / cols;
              final double ch = ((c.maxHeight - 10 - gap * (rows - 1)) / rows).clamp(60.0, cw * 1.5);
              return GridView.builder(
                padding: const EdgeInsets.only(bottom: 10),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: gap, crossAxisSpacing: gap, childAspectRatio: cw / ch),
                itemCount: _cards.length,
                itemBuilder: (ctx, i) {
                  final bool done = _done.contains(i);
                  final bool shown = _open.contains(i) || done;
                  final (VocabWord, bool) cd = _cards[i];
                  return GestureDetector(
                    onTap: () => _flip(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: done ? u.soft(_kGood, 0.18) : (shown ? u.surface : null),
                        gradient: shown ? null : LinearGradient(colors: [Color.lerp(_kAccent, Colors.white, 0.12)!, Color.lerp(_kAccent, Colors.black, 0.15)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
                        boxShadow: shown ? u.shadow(null, 0.5) : [BoxShadow(color: _kAccent.withOpacity(0.25), blurRadius: 10, offset: const Offset(0, 4))],
                      ),
                      child: Center(
                        child: shown
                            ? (cd.$2
                                  ? Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: FittedBox(child: _Pic(cd.$1, 56, widget.pack)),
                                    )
                                  : Padding(
                                      padding: const EdgeInsets.all(6),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          cd.$1.word,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: done ? u.onSoft(_kGood) : u.text),
                                        ),
                                      ),
                                    ))
                            : Icon(Icons.question_mark_rounded, size: 22, color: Colors.white.withOpacity(0.9)),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
