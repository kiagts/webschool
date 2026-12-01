// ============================================================================
// LAB BAHASA INGGRIS — SINGULAR & PLURAL · PERBANDINGAN (gaya HUD, tanpa setState)
// Plural : ubah kata apa saja (dua arah, banyak kata sekaligus) · penghitung
//          bergambar · aturan jamak · kuis.
// Perbandingan : grafik batang beranimasi, -er/-est, more/most, as … as.
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../utils/english/english_morph.dart';
import '../../../utils/english/english_voice.dart';
import 'english_emoji.dart';
import 'english_fx.dart';
import 'english_fx_quiz.dart';

String _art(String w) => EnglishMorph.article(w);

class _Noun {
  final String word, emoji, meaning;
  final String? container;
  const _Noun(this.word, this.emoji, this.meaning, [this.container]);
}

class EnPluralPane extends StatefulWidget {
  final ValueChanged<String>? toBoard;
  final VoidCallback? onBack;
  const EnPluralPane({super.key, this.toBoard, this.onBack});
  @override
  State<EnPluralPane> createState() => _EnPluralPaneState();
}

class _EnPluralPaneState extends State<EnPluralPane> {
  static const List<_Noun> nouns = [
    _Noun('apple', '🍎', 'apel'),
    _Noun('book', '📕', 'buku'),
    _Noun('cat', '🐱', 'kucing'),
    _Noun('box', '📦', 'kotak'),
    _Noun('bus', '🚌', 'bus'),
    _Noun('watch', '⌚', 'jam tangan'),
    _Noun('dish', '🍽️', 'piring'),
    _Noun('baby', '👶', 'bayi'),
    _Noun('cherry', '🍒', 'ceri'),
    _Noun('key', '🔑', 'kunci'),
    _Noun('toy', '🧸', 'mainan'),
    _Noun('knife', '🔪', 'pisau'),
    _Noun('leaf', '🍃', 'daun'),
    _Noun('wolf', '🐺', 'serigala'),
    _Noun('tomato', '🍅', 'tomat'),
    _Noun('potato', '🥔', 'kentang'),
    _Noun('photo', '📷', 'foto'),
    _Noun('man', '👨', 'laki-laki'),
    _Noun('woman', '👩', 'perempuan'),
    _Noun('child', '🧒', 'anak'),
    _Noun('person', '🧑', 'orang'),
    _Noun('foot', '🦶', 'kaki'),
    _Noun('tooth', '🦷', 'gigi'),
    _Noun('mouse', '🐭', 'tikus'),
    _Noun('sheep', '🐑', 'domba'),
    _Noun('fish', '🐟', 'ikan'),
    _Noun('deer', '🦌', 'rusa'),
    _Noun('cactus', '🌵', 'kaktus'),
    _Noun('water', '💧', 'air', 'glass'),
    _Noun('rice', '🍚', 'nasi', 'bowl'),
    _Noun('milk', '🥛', 'susu', 'carton'),
    _Noun('bread', '🍞', 'roti', 'loaf'),
    _Noun('coffee', '☕', 'kopi', 'cup'),
    _Noun('honey', '🍯', 'madu', 'jar'),
    _Noun('cheese', '🧀', 'keju', 'piece'),
    _Noun('juice', '🧃', 'jus', 'bottle'),
    _Noun('sugar', '🍬', 'gula', 'spoonful'),
    _Noun('information', 'ℹ️', 'informasi', 'piece'),
  ];
  static const Map<String, String> _containerEmoji = {'glass': '🥛', 'bowl': '🥣', 'carton': '🧃', 'loaf': '🍞', 'cup': '☕', 'jar': '🫙', 'piece': '🧩', 'bottle': '🍾', 'spoonful': '🥄'};
  static const Map<String, List<String>> _ruleEx = {
    'regular': ['book', 'cat', 'pen', 'house'],
    'es': ['box', 'bus', 'watch', 'dish', 'class'],
    'ies': ['baby', 'city', 'cherry', 'story'],
    'ys': ['key', 'toy', 'boy', 'day'],
    'ves': ['knife', 'leaf', 'wolf', 'life'],
    'fs': ['roof', 'chief', 'cliff', 'belief'],
    'oes': ['tomato', 'potato', 'hero', 'volcano'],
    'os': ['photo', 'piano', 'radio', 'video'],
    'irregular': ['child', 'foot', 'tooth', 'mouse', 'person'],
    'men': ['man', 'woman', 'policeman', 'fisherman'],
    'same': ['sheep', 'fish', 'deer', 'species'],
    'latin': ['cactus', 'fungus', 'analysis', 'phenomenon', 'bacterium'],
    'uncountable': ['water', 'rice', 'information', 'advice', 'furniture'],
  };

  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  final ValueNotifier<int> _noun = ValueNotifier<int>(0);
  final ValueNotifier<int> _count = ValueNotifier<int>(3);
  final ValueNotifier<bool> _toSingular = ValueNotifier<bool>(false);
  final ValueNotifier<List<EnFxQ>?> _quiz = ValueNotifier<List<EnFxQ>?>(null);
  final TextEditingController _free = TextEditingController(text: 'city, child, knife');

  @override
  void initState() {
    super.initState();
    EnEmojiPack.ensure();
  }

  @override
  void dispose() {
    for (final ChangeNotifier n in [_tab, _noun, _count, _toSingular, _quiz, _free]) {
      n.dispose();
    }
    super.dispose();
  }

  String _containerPhrase(_Noun n, int k) {
    final String cont = n.container ?? 'piece';
    if (k == 1) return '${_art(cont)} $cont of ${n.word}';
    return '${EnglishMorph.numberWord(k)} ${EnglishMorph.plural(cont).plural} of ${n.word}';
  }

  String _sentence(_Noun n, int k) {
    final EnPlural p = EnglishMorph.plural(n.word);
    if (!p.countable) return k == 0 ? 'There is no ${n.word}.' : 'There ${k == 1 ? 'is' : 'are'} ${_containerPhrase(n, k)}.';
    return EnglishMorph.thereBe(n.word, k);
  }

  void _startQuiz() {
    final math.Random r = math.Random();
    final List<_Noun> pool = nouns.where((n) => EnglishMorph.plural(n.word).countable).toList()..shuffle(r);
    _quiz.value = [
      for (final _Noun n in pool.take(10))
        () {
          final EnPlural p = EnglishMorph.plural(n.word);
          final String w = n.word;
          final Set<String> d = {'${w}s', '${w}es', if (w.endsWith('y')) '${w.substring(0, w.length - 1)}ies', if (w.endsWith('f') || w.endsWith('fe')) '${w.replaceAll(RegExp(r'fe?$'), '')}ves', '${w}en', w}..remove(p.plural);
          final List<String> opts = <String>[p.plural, ...(d.toList()..shuffle(r)).take(3)]..shuffle(r);
          return EnFxQ(
            prompt: 'one $w → three ____',
            hint: n.meaning,
            options: opts,
            answer: opts.indexOf(p.plural),
            explain: '${p.singular} → ${p.plural}. ${p.rule}',
            speak: 'one $w, three ${p.plural}',
            visual: Center(child: EnEmoji(n.emoji, size: 72)),
          );
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<EnFxQ>?>(
      valueListenable: _quiz,
      builder: (_, q, __) {
        if (q != null) {
          return EnFxStage(
            title: 'Kuis jamak',
            onBack: () => _quiz.value = null,
            body: EnFxQuiz(title: 'Kuis jamak', questions: q, onExit: () => _quiz.value = null, onRestart: _startQuiz),
          );
        }
        return ValueListenableBuilder<int>(
          valueListenable: _tab,
          builder: (_, t, __) => EnFxStage(
            title: 'Singular & plural',
            onBack: widget.onBack,
            sheetTitle: 'Suara',
            sheet: (_) => const SizedBox.shrink(),
            controls: [
              EnFxGroupBar(items: const ['Ubah kata', 'Penghitung', 'Aturan'], value: _tab, onChanged: (i) => _tab.value = i),
            ],
            body: [_freeTool, _counter, _rules][t](),
            bottom: EnFxBottomBar(
              children: [
                Expanded(
                  child: EnFxButton('Kuis jamak', icon: Icons.bolt_rounded, primary: true, expand: true, onTap: _startQuiz),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------------ ubah kata apa saja
  Widget _freeTool() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: _toSingular,
          builder: (_, s, __) => EnFxSegment(items: const ['Tunggal → Jamak', 'Jamak → Tunggal'], mono: false, value: s ? 1 : 0, onChanged: (i) => _toSingular.value = i == 1),
        ),
        const SizedBox(height: 10),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: EnFx.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.centerLeft,
          child: TextField(
            controller: _free,
            autocorrect: false,
            style: TextStyle(fontSize: 15, color: EnFx.ink, fontWeight: FontWeight.w500),
            cursorColor: EnFx.cyan,
            decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: 'Ketik kata benda — pisahkan dengan koma untuk banyak kata', hintStyle: EnFx.t(13)),
          ),
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<bool>(
          valueListenable: _toSingular,
          builder: (_, s, __) => Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final String w in s ? const ['children', 'mice', 'knives', 'cities', 'cacti', 'criteria', 'teeth'] : const ['city', 'mouse', 'knife', 'bus', 'analysis', 'mother-in-law', 'furniture']) EnFxChip(w, mono: true, onTap: () => _free.text = w),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: Listenable.merge([_free, _toSingular]),
          builder: (_, __) {
            final List<String> items = _free.text.split(RegExp(r'[,;\n]')).map((e) => e.trim()).where((e) => e.isNotEmpty).take(12).toList();
            if (items.isEmpty)
              return EnFxPanel(
                padding: const EdgeInsets.all(16),
                child: Text('Ketik sebuah kata benda…', style: EnFx.t(13)),
              );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final String w in items) Padding(padding: const EdgeInsets.only(bottom: 10), child: _resultCard(w, _toSingular.value)),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _resultCard(String input, bool toSingular) {
    if (toSingular) {
      final EnSingularResult s = EnglishPlural.singularize(input);
      return EnFxPanel(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _pair(input, s.singular, 'Jamak', 'Tunggal'),
            const SizedBox(height: 8),
            Text(s.explanation, style: EnFx.t(12.5, color: EnFx.body)),
            if (s.alternatives.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Bisa juga: ${s.alternatives.join(', ')}', style: EnFx.t(12)),
              ),
          ],
        ),
      );
    }
    final EnPluralResult r = EnglishPlural.pluralize(input);
    return EnFxPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _pair(r.singular, r.countability == EnCountability.uncountable ? '—' : r.plural, 'Tunggal', 'Jamak')),
              if (widget.toBoard != null) EnFxIconBtn(Icons.edit_note_rounded, tooltip: 'Tulis ke papan', size: 34, onTap: () => widget.toBoard!('${r.singular} → ${r.plural}\n${r.explanation}')),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              EnFxTag(r.countabilityLabel, color: EnFx.indigoInk),
              if (r.endingSound != '—') EnFxTag('akhiran ${r.endingSound}'),
              if (r.countable) EnFxTag("posesif: ${r.possessiveSingular} · ${r.possessivePlural}", color: EnFx.sub),
            ],
          ),
          const SizedBox(height: 8),
          Text(r.explanation, style: EnFx.t(12.5, color: EnFx.body, height: 1.5)),
          if (r.alternatives.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Juga benar: ${r.alternatives.join(', ')}', style: EnFx.t(12)),
            ),
          if (r.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(r.note, style: EnFx.t(11.5).copyWith(fontStyle: FontStyle.italic)),
            ),
          const SizedBox(height: 8),
          for (final String ex in r.examples.take(3))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(ex, style: TextStyle(fontSize: 13.5, color: EnFx.ink)),
                  ),
                  EnFxSpeakButton(ex, size: 28),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _pair(String a, String b, String la, String lb) {
    Widget cell(String label, String w, bool grad) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: EnFx.mono(10, EnFx.sub)),
        const SizedBox(height: 2),
        InkWell(
          onTap: () => EnglishVoice.instance.speak(w),
          child: grad
              ? ShaderMask(
                  shaderCallback: (r) => EnFx.grad.createShader(r),
                  child: Text(
                    w,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                )
              : Text(w, style: EnFx.h(22, w: FontWeight.w700)),
        ),
      ],
    );
    return Row(
      children: [
        Flexible(child: cell(la, a, false)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Icon(Icons.arrow_forward_rounded, size: 18, color: EnFx.cyanInk),
        ),
        Flexible(child: cell(lb, b, true)),
      ],
    );
  }

  // ------------------------------------------------------------------ penghitung
  Widget _counter() {
    return ListenableBuilder(
      listenable: Listenable.merge([_noun, _count]),
      builder: (_, __) {
        final _Noun n = nouns[_noun.value];
        final int k = _count.value;
        final EnPlural p = EnglishMorph.plural(n.word);
        final String sentence = _sentence(n, k);
        final String q = p.countable ? 'How many ${p.plural} are there?' : 'How much ${n.word} is there?';
        final String ans = p.countable ? (k == 0 ? 'There are no ${p.plural}.' : (k == 1 ? 'There is only one.' : 'There are ${EnglishMorph.numberWord(k)}.')) : (k == 0 ? 'There is none.' : 'There ${k == 1 ? 'is' : 'are'} ${_containerPhrase(n, k)}.');
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
          children: [
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: nouns.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final bool on = i == _noun.value;
                  final bool unc = !EnglishMorph.plural(nouns[i].word).countable;
                  return GestureDetector(
                    onTap: () => _noun.value = i,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.fromLTRB(5, 2, 10, 2),
                      decoration: BoxDecoration(
                        color: on ? EnFx.cyan.withOpacity(0.12) : EnFx.surface,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          EnEmoji(nouns[i].emoji, size: 24),
                          const SizedBox(width: 5),
                          Text(
                            nouns[i].word,
                            style: TextStyle(fontSize: 12.5, color: on ? EnFx.cyanStrong : EnFx.body, fontWeight: on ? FontWeight.w600 : FontWeight.w400),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 4),
            Text('Garis ungu = uncountable (tak terhitung)', style: EnFx.t(10.5)),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: EnFx.stage,
                borderRadius: BorderRadius.circular(18),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned.fill(child: CustomPaint(painter: EnFxDots(EnFx.dots))),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            EnFxIconBtn(Icons.remove_rounded, tooltip: 'Kurangi', size: 38, onTap: k > 0 ? () => _count.value = k - 1 : null),
                            Expanded(
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(trackHeight: 3, activeTrackColor: EnFx.cyan, inactiveTrackColor: EnFx.line, thumbColor: EnFx.cyan, overlayShape: SliderComponentShape.noOverlay),
                                child: Slider(
                                  value: k.toDouble(),
                                  min: 0,
                                  max: 12,
                                  divisions: 12,
                                  onChanged: (v) {
                                    if (v.round() != k) HapticFeedback.selectionClick();
                                    _count.value = v.round();
                                  },
                                ),
                              ),
                            ),
                            EnFxIconBtn(Icons.add_rounded, tooltip: 'Tambah', size: 38, onTap: k < 12 ? () => _count.value = k + 1 : null),
                            const SizedBox(width: 10),
                            ShaderMask(
                              shaderCallback: (r) => EnFx.grad.createShader(r),
                              child: Text(
                                '$k',
                                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          height: 150,
                          child: Center(
                            child: k == 0
                                ? Text('(kosong)', style: EnFx.t(15))
                                : Wrap(
                                    alignment: WrapAlignment.center,
                                    spacing: 4,
                                    runSpacing: 4,
                                    children: [
                                      for (int i = 0; i < k; i++)
                                        TweenAnimationBuilder<double>(
                                          key: ValueKey<String>('${n.word}_$i'),
                                          tween: Tween<double>(begin: 0, end: 1),
                                          duration: const Duration(milliseconds: 340),
                                          curve: Curves.elasticOut,
                                          builder: (_, s, child) => Transform.scale(scale: s, child: child),
                                          child: p.countable
                                              ? EnEmoji(n.emoji, size: 42)
                                              : Stack(
                                                  clipBehavior: Clip.none,
                                                  children: [
                                                    EnEmoji(_containerEmoji[n.container] ?? '📦', size: 44),
                                                    Positioned(right: -4, bottom: -2, child: EnEmoji(n.emoji, size: 20)),
                                                  ],
                                                ),
                                        ),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            EnFxPanel(
              active: true,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(sentence, style: EnFx.h(19, w: FontWeight.w700)),
                      ),
                      EnFxSpeakButton(sentence, size: 38),
                      if (widget.toBoard != null) ...[
                        const SizedBox(width: 6),
                        EnFxIconBtn(Icons.edit_note_rounded, tooltip: 'Tulis ke papan', size: 38, onTap: () => widget.toBoard!('${p.singular} → ${p.plural}\n$sentence\n$q — $ans')),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text('$q  →  $ans', style: EnFx.t(13, color: EnFx.body)),
                      ),
                      EnFxSpeakButton('$q $ans', size: 30),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(height: 1, color: EnFx.lineSoft),
                  const SizedBox(height: 10),
                  if (p.countable) ...[
                    _formRow('Tunggal', '${_art(p.singular)} ${p.singular}', n.meaning),
                    _formRow('Jamak', p.plural, 'akhiran dibaca ${p.plural == p.singular ? '—' : EnglishMorph.sSound(p.singular)}'),
                  ] else ...[
                    _formRow('Uncountable', n.word, '${n.meaning} — tidak dihitung langsung'),
                    _formRow('Pakai wadah', _containerPhrase(n, 2), 'some · much · a lot of ${n.word}'),
                  ],
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: EnFx.cyan.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Aturan: ${p.rule}',
                      style: EnFx.t(12.5, color: EnFx.ink, w: FontWeight.w500),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    p.countable ? 'Ingat: is + tunggal (There is one ${p.singular}), are + jamak (There are two ${p.plural}). Bertanya: How many …?' : 'Ingat: uncountable selalu memakai is dan How much …? Jamakkan wadahnya: two ${EnglishMorph.plural(n.container ?? 'piece').plural} of ${n.word}.',
                    style: EnFx.t(12, height: 1.45),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _formRow(String a, String b, String c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        SizedBox(width: 96, child: Text(a, style: EnFx.mono(10.5, EnFx.sub))),
        Flexible(child: Text(b, style: EnFx.h(16))),
        const SizedBox(width: 6),
        EnFxSpeakButton(b, size: 26),
        const SizedBox(width: 8),
        Expanded(child: Text(c, style: EnFx.t(11.5))),
      ],
    ),
  );

  // ------------------------------------------------------------------ aturan
  Widget _rules() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        for (final MapEntry<String, List<String>> e in _ruleEx.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: EnFxPanel(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(EnglishMorph.pluralRules[e.key] ?? '', style: EnFx.h(13, w: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final String w in e.value)
                        Builder(
                          builder: (_) {
                            final EnPlural p = EnglishMorph.plural(w);
                            return EnFxChip(p.countable ? '${p.singular} → ${p.plural}' : '${p.singular} → some ${p.singular}', mono: true, icon: Icons.volume_up_rounded, onTap: () => EnglishVoice.instance.speak(p.countable ? '${p.singular}, ${p.plural}' : p.singular));
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (widget.toBoard != null)
          EnFxButton(
            'Tulis ringkasan aturan ke papan',
            icon: Icons.edit_note_rounded,
            expand: true,
            onTap: () => widget.toBoard!('Singular → Plural\n${_ruleEx.entries.map((e) => '• ${e.value.take(3).map((w) => '$w → ${EnglishMorph.plural(w).plural}').join(', ')}  (${EnglishMorph.pluralRules[e.key]})').join('\n')}'),
          ),
      ],
    );
  }
}

// ============================================================================
// PERBANDINGAN
// ============================================================================
class _CompSet {
  final String adj, meaning, unit;
  final List<(String, String, double)> items; // (emoji, nama, nilai), urut dari paling …
  const _CompSet(this.adj, this.meaning, this.items, this.unit);
}

class EnComparisonPane extends StatefulWidget {
  final ValueChanged<String>? toBoard;
  final VoidCallback? onBack;
  const EnComparisonPane({super.key, this.toBoard, this.onBack});
  @override
  State<EnComparisonPane> createState() => _EnComparisonPaneState();
}

class _EnComparisonPaneState extends State<EnComparisonPane> {
  static const List<_CompSet> sets = [
    _CompSet('tall', 'tinggi', [('🦒', 'giraffe', 5.5), ('🐘', 'elephant', 3.2), ('🐴', 'horse', 1.6)], 'm'),
    _CompSet('fast', 'cepat', [('🐆', 'cheetah', 110.0), ('🐎', 'horse', 70.0), ('🐢', 'turtle', 1.0)], 'km/h'),
    _CompSet('big', 'besar', [('🐋', 'whale', 30.0), ('🐘', 'elephant', 7.0), ('🐕', 'dog', 1.0)], 'm'),
    _CompSet('heavy', 'berat', [('🐘', 'elephant', 6000.0), ('🐄', 'cow', 700.0), ('🐑', 'sheep', 80.0)], 'kg'),
    _CompSet('long', 'panjang', [('🐍', 'python', 6.0), ('🐊', 'crocodile', 4.5), ('🦎', 'lizard', 0.3)], 'm'),
    _CompSet('expensive', 'mahal', [('🚗', 'car', 250.0), ('🏍️', 'motorbike', 25.0), ('🚲', 'bicycle', 2.0)], 'juta Rp'),
    _CompSet('hot', 'panas', [('☀️', 'the sun', 5500.0), ('🌋', 'lava', 1100.0), ('☕', 'coffee', 80.0)], '°C'),
    _CompSet('happy', 'bahagia', [('😆', 'Dina', 10.0), ('🙂', 'Budi', 6.0), ('😐', 'Sari', 3.0)], 'poin'),
    _CompSet('good', 'baik', [('🥇', 'Team A', 95.0), ('🥈', 'Team B', 80.0), ('🥉', 'Team C', 60.0)], 'poin'),
    _CompSet('beautiful', 'indah', [('🌅', 'Raja Ampat', 10.0), ('🏖️', 'Kuta', 8.0), ('🏞️', 'the park', 6.0)], 'poin'),
    _CompSet('cheap', 'murah', [('🍬', 'candy', 1.0), ('🍫', 'chocolate', 10.0), ('🎂', 'cake', 100.0)], 'ribu Rp'),
    _CompSet('old', 'tua', [('👴', 'Grandpa', 75.0), ('👨', 'Dad', 45.0), ('🧒', 'Andi', 10.0)], 'tahun'),
  ];

  final ValueNotifier<int> _s = ValueNotifier<int>(0);
  final TextEditingController _adj = TextEditingController(text: 'interesting');

  @override
  void initState() {
    super.initState();
    EnEmojiPack.ensure();
  }

  @override
  void dispose() {
    _s.dispose();
    _adj.dispose();
    super.dispose();
  }

  static String _the(String n) => RegExp(r'^[A-Z]').hasMatch(n) || n.startsWith('the ') ? n : 'the $n';
  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  @override
  Widget build(BuildContext context) {
    return EnFxStage(
      title: 'Perbandingan',
      onBack: widget.onBack,
      // kata sifat selalu tampil; bottom sheet hanya untuk suara
      sheetTitle: 'Suara',
      sheet: (_) => const SizedBox.shrink(),
      controls: [
        EnFxStrip(items: [for (final _CompSet c in sets) c.adj], selected: _s, mono: true, onTap: (i) => _s.value = i),
      ],
      bottom: EnFxBottomBar(
        children: [
          EnFxIconBtn(Icons.chevron_left_rounded, tooltip: 'Sebelumnya', size: 44, onTap: () => _s.value = (_s.value - 1 + sets.length) % sets.length),
          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: _s,
              builder: (_, si, __) => Center(
                child: Text(sets[si].adj, style: EnFx.mono(14, EnFx.cyanInk, weight: FontWeight.w600)),
              ),
            ),
          ),
          EnFxIconBtn(Icons.chevron_right_rounded, tooltip: 'Berikutnya', size: 44, onTap: () => _s.value = (_s.value + 1) % sets.length),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
        children: [
          ValueListenableBuilder<int>(
            valueListenable: _s,
            builder: (_, si, __) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _chart(sets[si]),
                const SizedBox(height: 12),
                _lines(sets[si]),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _custom(),
        ],
      ),
    );
  }

  Widget _chart(_CompSet cs) {
    final EnComparison cmp = EnglishMorph.compare(cs.adj);
    final List<(String, String, double)> it = cs.items;
    final bool inverse = cs.adj == 'cheap';
    final double maxV = it.map((e) => e.$3).reduce(math.max);
    final List<Color> cols = [EnFx.cyan, EnFx.indigo, EnFx.sub];
    return Container(
      height: 250,
      decoration: BoxDecoration(
        color: EnFx.stage,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: EnFxDots(EnFx.dots))),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (int i = 0; i < it.length; i++)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        EnFxTag(i == 0 ? cmp.superlative.replaceFirst('the ', '') : (i == 1 ? cmp.comparative : cs.adj), color: i == 0 ? EnFx.cyanInk : (i == 1 ? EnFx.indigoInk : EnFx.sub)),
                        const SizedBox(height: 6),
                        TweenAnimationBuilder<double>(
                          key: ValueKey<String>('${cs.adj}_$i'),
                          tween: Tween<double>(begin: 0, end: inverse ? (1 - i * 0.3) : math.max(0.08, math.sqrt(it[i].$3 / maxV))),
                          duration: const Duration(milliseconds: 750),
                          curve: Curves.easeOutCubic,
                          builder: (_, k, __) => Container(
                            width: 54,
                            height: 108 * k,
                            decoration: BoxDecoration(
                              color: cols[i],
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        EnEmoji(it[i].$1, size: 38),
                        const SizedBox(height: 2),
                        Text(
                          it[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: EnFx.t(11.5, color: EnFx.ink, w: FontWeight.w500),
                        ),
                        Text('${it[i].$3 % 1 == 0 ? it[i].$3.toInt() : it[i].$3} ${cs.unit}', style: EnFx.mono(10, EnFx.sub)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _lines(_CompSet cs) {
    final EnComparison cmp = EnglishMorph.compare(cs.adj);
    final List<(String, String, double)> it = cs.items;
    final List<String> lines = [
      '${_cap(_the(it[0].$2))} is ${cmp.comparative} than ${_the(it[1].$2)}.',
      '${_cap(_the(it[1].$2))} is ${cmp.comparative} than ${_the(it[2].$2)}.',
      '${_cap(_the(it[0].$2))} is ${cmp.superlative} of the three.',
      '${_cap(_the(it[2].$2))} is not as ${cs.adj} as ${_the(it[1].$2)}.',
    ];
    return EnFxPanel(
      active: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(cmp.positive, style: EnFx.h(18)),
                    Icon(Icons.arrow_forward_rounded, size: 16, color: EnFx.sub),
                    Text(cmp.comparative, style: EnFx.h(18).copyWith(color: EnFx.indigoInk)),
                    Icon(Icons.arrow_forward_rounded, size: 16, color: EnFx.sub),
                    Text(cmp.superlative, style: EnFx.h(18).copyWith(color: EnFx.cyanInk)),
                  ],
                ),
              ),
              EnFxSpeakButton('${cmp.positive}, ${cmp.comparative}, ${cmp.superlative}', size: 36),
              if (widget.toBoard != null) ...[
                const SizedBox(width: 6),
                EnFxIconBtn(Icons.edit_note_rounded, tooltip: 'Tulis ke papan', size: 36, onTap: () => widget.toBoard!('${cmp.positive} → ${cmp.comparative} → ${cmp.superlative}\n${lines.join('\n')}')),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text('${cs.meaning} · ${cmp.rule}', style: EnFx.t(12)),
          const SizedBox(height: 10),
          Container(height: 1, color: EnFx.lineSoft),
          const SizedBox(height: 6),
          for (final String l in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l,
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: EnFx.ink),
                    ),
                  ),
                  EnFxSpeakButton(l, size: 28),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _custom() {
    return EnFxPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const EnFxLabel('Coba kata sifat lain'),
          Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: EnFx.surface2,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.centerLeft,
            child: TextField(
              controller: _adj,
              autocorrect: false,
              style: TextStyle(fontSize: 15, color: EnFx.ink, fontWeight: FontWeight.w500),
              cursorColor: EnFx.cyan,
              decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: 'mis. interesting', hintStyle: EnFx.t(13)),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final String a in const ['small', 'big', 'happy', 'busy', 'careful', 'famous', 'good', 'bad', 'far', 'nice', 'thin', 'modern', 'quiet']) EnFxChip(a, mono: true, onTap: () => _adj.text = a),
            ],
          ),
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: _adj,
            builder: (_, __) {
              final EnComparison c = EnglishMorph.compare(_adj.text.trim().isEmpty ? 'big' : _adj.text);
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${c.comparative}  ·  ${c.superlative}', style: EnFx.h(16)),
                        const SizedBox(height: 2),
                        Text(c.rule, style: EnFx.t(12)),
                      ],
                    ),
                  ),
                  EnFxSpeakButton('${c.positive}, ${c.comparative}, ${c.superlative}', size: 34),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
