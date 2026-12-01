// ============================================================================
// LAB BAHASA INGGRIS — PENGUBAH KATA
// Ketik kata apa saja → bentuk V1/V2/V3/V-ing/V-s, jamak/tunggal, atau
// perbandingan; cari terbalik ("ate" → eat), alasan aturannya, contoh & audio,
// pustaka ±200 kata kerja tak beraturan per pola, dan latihan. Tanpa setState.
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../utils/english/english_morph.dart';
import '../../../utils/english/english_plural.dart';
import '../../../utils/english/english_voice.dart';
import '../../../utils/english/english_words.dart';
import 'english_fx.dart';
import 'english_fx_quiz.dart';

class EnWordChangerPane extends StatefulWidget {
  final VoidCallback? onBack;
  final ValueChanged<String>? toBoard;
  final String initial;
  const EnWordChangerPane({super.key, this.onBack, this.toBoard, this.initial = 'eat'});
  @override
  State<EnWordChangerPane> createState() => _EnWordChangerPaneState();
}

class _EnWordChangerPaneState extends State<EnWordChangerPane> {
  late final TextEditingController _text = TextEditingController(text: widget.initial);
  final FocusNode _focus = FocusNode();
  late final ValueNotifier<String> _q = ValueNotifier<String>(widget.initial);
  final ValueNotifier<EnWordKind> _kind = ValueNotifier<EnWordKind>(EnWordKind.verb);
  late final ValueNotifier<int> _kindI = ValueNotifier<int>(_kind.value.index); // cermin [_kind] untuk bar jenis
  final ValueNotifier<int> _form = ValueNotifier<int>(1);
  final ValueNotifier<String?> _base = ValueNotifier<String?>(null); // pilihan bila kata ambigu
  final ValueNotifier<String> _pattern = ValueNotifier<String>('ABC');
  final ValueNotifier<List<EnFxQ>?> _quiz = ValueNotifier<List<EnFxQ>?>(null);
  late final Listenable _all = Listenable.merge([_q, _kind, _form, _base]);

  @override
  void initState() {
    super.initState();
    _kind.addListener(_syncKind);
    _apply(widget.initial, speak: false);
  }

  void _syncKind() => _kindI.value = _kind.value.index;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    for (final ValueNotifier<Object?> n in [_q, _kind, _form, _base, _pattern, _quiz, _kindI]) {
      n.dispose();
    }
    super.dispose();
  }

  /// Terapkan kata baru: tebak jenis & bentuk yang diketik.
  void _apply(String raw, {bool speak = false, EnWordKind? kind}) {
    final String w = raw.trim().toLowerCase();
    _base.value = null;
    _kind.value = kind ?? EnWords.guessKind(w);
    if (_kind.value == EnWordKind.verb) {
      final List<EnVerbHit> hits = EnWords.lookupVerb(w);
      if (hits.isNotEmpty) _form.value = hits.first.form == 0 ? (_form.value == 0 ? 1 : _form.value) : hits.first.form;
    }
    _q.value = w;
    if (speak && w.isNotEmpty) EnglishVoice.instance.speak(w);
  }

  void _load(String w, {EnWordKind? kind}) {
    _text.text = w;
    _text.selection = TextSelection.collapsed(offset: w.length);
    _apply(w, speak: true, kind: kind);
  }

  void _random() => _load(EnWords.randomWord(_kind.value), kind: _kind.value);

  // ------------------------------------------------------------------ latihan
  void _startQuiz() {
    final math.Random r = math.Random();
    final List<EnFxQ> qs = <EnFxQ>[];
    final Set<String> used = <String>{};
    while (qs.length < 10) {
      final int kind = qs.length < 7 ? 0 : (qs.length < 9 ? 1 : 2);
      if (kind == 0) {
        final String b = EnWords.randomWord(EnWordKind.verb);
        if (!used.add(b)) continue;
        final EnVerbForms f = EnglishMorph.forms(b);
        final int form = const [1, 1, 2, 2, 1, 2, 3, 4][r.nextInt(8)];
        final String ans = EnWords.formOf(f, form).split('/').first;
        final List<String> opts = <String>[ans, ...EnWords.verbDistractors(f, form)]..shuffle(r);
        qs.add(
          EnFxQ(
            prompt: 'Apa ${EnWords.formLong[form]} dari "$b"?',
            hint: f.meaning.isEmpty ? null : 'arti: ${f.meaning}',
            options: opts,
            answer: opts.indexOf(ans),
            explain: '${f.base} · ${f.past} · ${f.pp} — ${EnWords.why(f, form)}',
            speak: EnWords.example(f, form),
          ),
        );
      } else if (kind == 1) {
        final String n = EnWords.sampleNouns[r.nextInt(EnWords.sampleNouns.length)];
        if (!used.add(n)) continue;
        final EnPluralResult p = EnglishPlural.pluralize(n);
        final Set<String> d = {'${n}s', '${n}es', if (n.endsWith('y')) '${n.substring(0, n.length - 1)}ies', if (n.endsWith('f')) '${n.substring(0, n.length - 1)}ves', '${n}en', n}..remove(p.plural);
        final List<String> opts = <String>[p.plural, ...(d.toList()..shuffle(r)).take(3)]..shuffle(r);
        qs.add(EnFxQ(prompt: 'Bentuk jamak dari "$n" adalah …', options: opts, answer: opts.indexOf(p.plural), explain: p.explanation, speak: 'one $n, two ${p.plural}'));
      } else {
        final String a = EnWords.adjectives[r.nextInt(EnWords.adjectives.length)][0];
        if (!used.add(a)) continue;
        final EnComparison c = EnglishMorph.compare(a);
        final Set<String> d = {'${a}er', 'more $a', '$a${a[a.length - 1]}er', if (a.endsWith('y')) '${a.substring(0, a.length - 1)}ier', '${a}r'}..remove(c.comparative);
        final List<String> opts = <String>[c.comparative, ...(d.toList()..shuffle(r)).take(3)]..shuffle(r);
        qs.add(EnFxQ(prompt: 'Bentuk perbandingan (comparative) dari "$a" adalah …', options: opts, answer: opts.indexOf(c.comparative), explain: EnglishMorph.comparisonRules[c.ruleId], speak: 'This one is ${c.comparative}.'));
      }
    }
    _quiz.value = qs;
  }

  // ------------------------------------------------------------------ UI
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<EnFxQ>?>(
      valueListenable: _quiz,
      builder: (_, quiz, __) {
        if (quiz != null) {
          return EnFxStage(
            title: 'Latihan · Pengubah Kata',
            onBack: () => _quiz.value = null,
            body: EnFxQuiz(title: 'Latihan · Pengubah Kata', questions: quiz, onExit: () => _quiz.value = null, onRestart: _startQuiz),
          );
        }
        return EnFxStage(
          title: 'Pengubah Kata',
          onBack: widget.onBack,
          controls: [
            EnFxGroupBar(
              items: const ['Kata kerja', 'Kata benda', 'Kata sifat'],
              value: _kindI,
              onChanged: (i) {
                final EnWordKind kk = EnWordKind.values[i];
                if (_q.value.isEmpty) _load(EnWords.randomWord(kk), kind: kk);
                _kind.value = kk;
              },
            ),
          ],
          sheetTitle: 'Daftar kata kerja',
          sheet: (ctx) => _library(sheetCtx: ctx),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _input(),
                      const SizedBox(height: 12),
                      ListenableBuilder(listenable: _all, builder: (_, __) => _result()),
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottom: EnFxBottomBar(
            children: [
              Expanded(
                child: EnFxButton('Kata acak', icon: Icons.casino_rounded, expand: true, onTap: _random),
              ),
              Expanded(
                child: EnFxButton('Latihan 10 soal', icon: Icons.bolt_rounded, primary: true, expand: true, onTap: _startQuiz),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _input() {
    return ListenableBuilder(
      listenable: _focus,
      builder: (_, __) {
        final bool on = _focus.hasFocus;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: on ? EnFx.surface2 : EnFx.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, size: 19, color: on ? EnFx.cyanInk : EnFx.sub),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _text,
                  focusNode: _focus,
                  autocorrect: false,
                  textInputAction: TextInputAction.search,
                  style: TextStyle(fontSize: 15, color: EnFx.ink, fontWeight: FontWeight.w500),
                  cursorColor: EnFx.cyan,
                  decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: 'Ketik kata: eat, ate, children, bigger…', hintStyle: EnFx.t(13.5)),
                  onChanged: (v) => _apply(v),
                  onSubmitted: (v) => _apply(v, speak: true),
                ),
              ),
              ValueListenableBuilder<String>(
                valueListenable: _q,
                builder: (_, q, __) => q.isEmpty
                    ? const SizedBox.shrink()
                    : InkWell(
                        onTap: () {
                          _text.clear();
                          _apply('');
                          _focus.requestFocus();
                        },
                        child: Icon(Icons.close_rounded, size: 18, color: EnFx.sub),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _result() {
    final String q = _q.value;
    if (q.isEmpty) {
      return EnFxPanel(
        padding: const EdgeInsets.all(18),
        child: Text('Ketik sebuah kata di atas, atau ketuk "Kata acak".', style: EnFx.t(13)),
      );
    }
    return switch (_kind.value) {
      EnWordKind.verb => _verb(q),
      EnWordKind.noun => _noun(q),
      EnWordKind.adj => _adj(q),
    };
  }

  // ------------------------------------------------------------------ kata kerja
  Widget _verb(String q) {
    final List<EnVerbHit> hits = EnWords.lookupVerb(q);
    final List<String> bases = <String>{for (final EnVerbHit h in hits) h.f.base}.toList();
    String base = _base.value ?? (bases.isNotEmpty ? bases.first : (EnWords.guessBase(q) ?? q));
    if (!bases.contains(base) && bases.isNotEmpty && _base.value == null) base = bases.first;
    final bool known = bases.contains(base);
    final EnVerbForms f = EnglishMorph.forms(base);
    final int form = _form.value;
    final String word = EnWords.formOf(f, form);
    final String example = EnWords.example(f, form);
    final List<EnVerbHit> mine = hits.where((EnVerbHit h) => h.f.base == base && h.form != 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mine.isNotEmpty || bases.length > 1 || !known) _lookupBanner(q, hits, bases, base, known),
        EnFxSegment(items: EnWords.formNames, value: form, onChanged: (i) => _form.value = i),
        const SizedBox(height: 12),
        EnFxPanel(
          active: true,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  EnFxTag(EnWords.formNames[form]),
                  const SizedBox(width: 6),
                  EnFxTag(f.regular ? 'beraturan' : 'pola ${f.pattern}', color: EnFx.indigoInk),
                  const Spacer(),
                  if (f.meaning.isNotEmpty)
                    Flexible(
                      child: Text(f.meaning, maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.t(12)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: ShaderMask(
                      shaderCallback: (r) => EnFx.grad.createShader(r),
                      child: Text(
                        word,
                        style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700, color: Colors.white, height: 1.1),
                      ),
                    ),
                  ),
                  EnFxSpeakButton(word.split('/').first),
                ],
              ),
              if (form == 1 && f.regular)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('akhiran -ed dibaca ${f.edSound}', style: EnFx.mono(11, EnFx.sub)),
                ),
              if (form == 4)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('akhiran dibaca ${EnglishMorph.sSound(f.s)}', style: EnFx.mono(11, EnFx.sub)),
                ),
              const SizedBox(height: 12),
              Container(height: 1, color: EnFx.lineSoft),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: EnFxHighlight(example, word.split('/').first, size: 15)),
                  const SizedBox(width: 8),
                  EnFxSpeakButton(example, size: 34),
                ],
              ),
              if (widget.toBoard != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => widget.toBoard!('${f.base} – ${f.past} – ${f.pp} – ${f.ing} – ${f.s}'),
                    icon: Icon(Icons.edit_note_rounded, size: 16, color: EnFx.cyanInk),
                    label: Text(
                      'Tulis ke papan',
                      style: EnFx.t(12, color: EnFx.cyanInk, w: FontWeight.w500),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _formsTable(f, form),
        const SizedBox(height: 12),
        _whyCard('Kenapa "${word.split('/').first}"?', EnWords.why(f, form), extra: f.regular ? null : _samePattern(f)),
      ],
    );
  }

  Widget _lookupBanner(String q, List<EnVerbHit> hits, List<String> bases, String base, bool known) {
    final String txt;
    if (!known) {
      txt = 'Kata "$q" tidak ada di daftar. Jika ini kata kerja beraturan, bentuk dasarnya kemungkinan "$base".';
    } else {
      final List<String> as = [for (final EnVerbHit h in hits.where((EnVerbHit h) => h.f.base == base && h.form != 0)) EnWords.formNames[h.form]];
      txt = as.isEmpty ? '"$q" adalah bentuk dasar.' : '"$q" adalah ${as.join(' / ')} dari "$base".';
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: EnFxPanel(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        color: EnFx.cyan.withOpacity(EnFx.dark ? 0.07 : 0.06),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(known ? Icons.manage_search_rounded : Icons.help_outline_rounded, size: 16, color: EnFx.cyanInk),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(txt, style: EnFx.t(12.5, color: EnFx.body)),
                ),
              ],
            ),
            if (bases.length > 1) ...[
              const SizedBox(height: 8),
              Text('Kata ini cocok dengan beberapa kata kerja — pilih:', style: EnFx.t(11)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final String b in bases)
                    EnFxChip(
                      '$b · ${[for (final EnVerbHit h in hits.where((EnVerbHit h) => h.f.base == b)) EnWords.formNames[h.form]].join('/')}',
                      mono: true,
                      selected: b == base,
                      onTap: () => _base.value = b,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _formsTable(EnVerbForms f, int form) {
    return EnFxPanel(
      padding: const EdgeInsets.all(6),
      child: Row(
        children: [
          for (int i = 0; i < 5; i++)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  _form.value = i;
                  EnglishVoice.instance.speak(EnWords.formOf(f, i).split('/').first);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
                  decoration: BoxDecoration(color: i == form ? EnFx.cyan.withOpacity(0.10) : null, borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    children: [
                      Text(EnWords.formNames[i], style: EnFx.mono(10, i == form ? EnFx.cyanInk : EnFx.sub)),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          EnWords.formOf(f, i),
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: i == form ? EnFx.ink : EnFx.body),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _whyCard(String title, String body, {Widget? extra}) {
    return EnFxPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(gradient: EnFx.grad, borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.lightbulb_rounded, size: 15, color: EnFx.onGrad),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title, style: EnFx.h(13.5, w: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(body, style: EnFx.t(12.5, color: EnFx.body, height: 1.5)),
          if (extra != null) ...[const SizedBox(height: 10), extra],
        ],
      ),
    );
  }

  Widget _samePattern(EnVerbForms f) {
    final List<String> same = (EnWords.byPattern[f.pattern] ?? const <String>[]).where((String b) => b != f.base).take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Kata kerja lain dengan pola ${f.pattern}:', style: EnFx.t(11)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final String b in same) EnFxChip(b, mono: true, onTap: () => _load(b, kind: EnWordKind.verb))],
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ kata benda
  Widget _noun(String q) {
    final EnSingularResult s = EnglishPlural.singularize(q);
    final String single = s.wasPlural ? s.singular : q;
    final EnPluralResult p = EnglishPlural.pluralize(single);
    final bool unc = p.countability == EnCountability.uncountable;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.wasPlural && s.singular != q)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: EnFxPanel(
              padding: const EdgeInsets.all(12),
              color: EnFx.cyan.withOpacity(0.06),
              child: Row(
                children: [
                  Icon(Icons.manage_search_rounded, size: 16, color: EnFx.cyanInk),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('"$q" adalah bentuk jamak dari "${s.singular}".', style: EnFx.t(12.5, color: EnFx.body)),
                  ),
                ],
              ),
            ),
          ),
        EnFxPanel(
          active: true,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(child: _bigCell('Tunggal', '${EnglishMorph.article(single)} $single', single)),
              Container(width: 1, height: 64, color: EnFx.lineSoft),
              Expanded(child: _bigCell(unc ? 'Tak terhitung' : 'Jamak', unc ? (p.unit == null ? '—' : 'two ${EnglishPlural.pluralize(p.unit!).plural} of $single') : p.plural, unc ? single : p.plural, grad: true)),
            ],
          ),
        ),
        if (p.alternatives.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Bentuk lain yang juga benar: ${p.alternatives.join(', ')}', style: EnFx.t(12)),
          ),
        const SizedBox(height: 12),
        _whyCard('Kenapa begitu?', p.explanation.isEmpty ? 'Aturan umum: tambah -s.' : p.explanation),
        if (!unc) ...[
          const SizedBox(height: 12),
          EnFxPanel(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(child: EnFxHighlight('I have one $single, she has two ${p.plural}.', p.plural, size: 14.5)),
                EnFxSpeakButton('I have one $single, she has two ${p.plural}.', size: 34),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _bigCell(String label, String text, String speak, {bool grad = false}) {
    final Widget t = Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: grad ? Colors.white : EnFx.ink),
    );
    return InkWell(
      onTap: () => EnglishVoice.instance.speak(speak),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
        child: Column(
          children: [
            Text(label, style: EnFx.mono(10, EnFx.sub)),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: grad ? ShaderMask(shaderCallback: (r) => EnFx.grad.createShader(r), child: t) : t,
            ),
            const SizedBox(height: 4),
            Icon(Icons.volume_up_rounded, size: 14, color: EnFx.sub),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ kata sifat
  Widget _adj(String q) {
    String a = q.replaceFirst(RegExp(r'^(the most|more|most|the)\s+'), '');
    final String? fromDeg = EnWords.adjFromDegree(q);
    if (fromDeg != null) a = fromDeg;
    final EnComparison c = EnglishMorph.compare(a);
    final String m = EnWords.adjMeaning(a);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (fromDeg != null && fromDeg != q)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: EnFxPanel(
              padding: const EdgeInsets.all(12),
              color: EnFx.cyan.withOpacity(0.06),
              child: Text('"$q" berasal dari kata sifat "$a".', style: EnFx.t(12.5, color: EnFx.body)),
            ),
          ),
        EnFxPanel(
          active: true,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(child: _bigCell('Positif', c.positive, c.positive)),
              Container(width: 1, height: 64, color: EnFx.lineSoft),
              Expanded(child: _bigCell('Komparatif', c.comparative, c.comparative, grad: true)),
              Container(width: 1, height: 64, color: EnFx.lineSoft),
              Expanded(child: _bigCell('Superlatif', c.superlative, c.superlative)),
            ],
          ),
        ),
        if (m.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('arti: $m', style: EnFx.t(12)),
          ),
        const SizedBox(height: 12),
        _whyCard('Kenapa "${c.comparative}"?', EnglishMorph.comparisonRules[c.ruleId] ?? ''),
        const SizedBox(height: 12),
        EnFxPanel(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              for (final String s in ['This box is ${c.positive}.', 'This box is ${c.comparative} than that one.', 'This is ${c.superlative} box of all.'])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          s,
                          style: TextStyle(fontSize: 14, color: EnFx.ink, fontWeight: FontWeight.w500),
                        ),
                      ),
                      EnFxSpeakButton(s, size: 30),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ pustaka
  Widget _library({BuildContext? sheetCtx}) {
    return EnFxPanel(
      padding: const EdgeInsets.all(14),
      child: ValueListenableBuilder<String>(
        valueListenable: _pattern,
        builder: (_, pat, __) {
          final Map<String, List<String>> g = EnWords.byPattern;
          final List<String> keys = g.keys.toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EnFxLabel('Kata kerja tak beraturan', trailing: '${EnglishMorph.irregularVerbs.length} kata'),
              EnFxSegment(items: [for (final String k in keys) '$k ${g[k]!.length}'], value: keys.indexOf(pat), onChanged: (i) => _pattern.value = keys[i]),
              const SizedBox(height: 8),
              Text(EnWords.patternInfo[pat] ?? '', style: EnFx.t(11.5)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final String b in g[pat]!)
                    EnFxChip(
                      b,
                      mono: true,
                      onTap: () {
                        _load(b, kind: EnWordKind.verb);
                        if (sheetCtx != null) Navigator.of(sheetCtx).maybePop();
                      },
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
