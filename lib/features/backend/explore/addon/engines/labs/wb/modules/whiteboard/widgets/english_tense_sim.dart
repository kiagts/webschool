// ============================================================================
// LAB BAHASA INGGRIS — SIMULATOR TENSES (gaya HUD, tanpa setState)
// Pilih siapa · kegiatan · kapan → adegan di garis waktu, kalimat berwarna
// (+ / − / ?), rumus, perbandingan 16 tense, dan kuis "tebak tense".
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../utils/english/english_grammar.dart';
import '../../../utils/english/english_voice.dart';
import 'english_emoji.dart';
import 'english_fx.dart';
import 'english_fx_quiz.dart';

const Color _cSubj = Color(0xFF60A5FA);
const Color _cAux = Color(0xFFF59E0B);
const Color _cVerb = Color(0xFF22C55E);
const Color _cTime = Color(0xFFA78BFA);
const Color _cNot = Color(0xFFEF4444);

class _Activity {
  final String emoji, verb, object, prop;
  const _Activity(this.emoji, this.verb, this.object, this.prop);
}

class _TimeCue {
  final String label, labelId, tenseId;
  const _TimeCue(this.label, this.labelId, this.tenseId);
}

class EnTenseSimPane extends StatefulWidget {
  final ValueChanged<String>? toBoard;
  final VoidCallback? onBack;
  const EnTenseSimPane({super.key, this.toBoard, this.onBack});
  @override
  State<EnTenseSimPane> createState() => _EnTenseSimPaneState();
}

class _EnTenseSimPaneState extends State<EnTenseSimPane> with SingleTickerProviderStateMixin {
  static const List<_Activity> activities = [
    _Activity('⚽', 'play', 'football', '🥅'),
    _Activity('📖', 'read', 'a novel', '📚'),
    _Activity('🍳', 'cook', 'fried rice', '🍚'),
    _Activity('🏊', 'swim', 'in the pool', '🌊'),
    _Activity('✍️', 'write', 'a letter', '✉️'),
    _Activity('🧹', 'clean', 'the classroom', '🏫'),
    _Activity('🌱', 'plant', 'a mango tree', '🌳'),
    _Activity('📺', 'watch', 'a movie', '🎬'),
    _Activity('🍎', 'eat', 'an apple', '🧺'),
    _Activity('🏃', 'run', 'in the park', '🌳'),
    _Activity('📝', 'study', 'English', '🎓'),
    _Activity('🛒', 'buy', 'some bread', '🍞'),
  ];

  static const List<_TimeCue> cues = [
    _TimeCue('every day', 'setiap hari', 'simple_present'),
    _TimeCue('now', 'sekarang', 'present_continuous'),
    _TimeCue('already', 'sudah', 'present_perfect'),
    _TimeCue('for two hours', 'selama dua jam (sampai kini)', 'present_perfect_continuous'),
    _TimeCue('yesterday', 'kemarin', 'simple_past'),
    _TimeCue('at 8 p.m. yesterday', 'pukul 8 malam kemarin', 'past_continuous'),
    _TimeCue('before the guests came', 'sebelum tamu datang', 'past_perfect'),
    _TimeCue('for an hour before the bell rang', 'selama sejam sebelum bel berbunyi', 'past_perfect_continuous'),
    _TimeCue('tomorrow', 'besok', 'simple_future'),
    _TimeCue('at this time tomorrow', 'besok pada jam ini', 'future_continuous'),
    _TimeCue('by next month', 'paling lambat bulan depan', 'future_perfect'),
    _TimeCue('for two years by next June', 'sudah dua tahun pada Juni depan', 'future_perfect_continuous'),
    _TimeCue('the next day', 'keesokan harinya (dilihat dari masa lalu)', 'past_future'),
    _TimeCue('at that time the next day', 'pada saat itu keesokan harinya', 'past_future_continuous'),
    _TimeCue('by the following week', 'paling lambat minggu berikutnya (dulu)', 'past_future_perfect'),
    _TimeCue('for a month by then', 'sudah sebulan pada saat itu (dulu)', 'past_future_perfect_continuous'),
    _TimeCue('next weekend (plan)', 'akhir pekan depan (rencana)', 'going_to'),
  ];

  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  final ValueNotifier<int> _act = ValueNotifier<int>(0);
  final ValueNotifier<int> _cue = ValueNotifier<int>(1);
  final ValueNotifier<int> _subj = ValueNotifier<int>(3);
  final ValueNotifier<EnForm> _form = ValueNotifier<EnForm>(EnForm.positive);
  final ValueNotifier<int> _mode = ValueNotifier<int>(0); // 0 simulator, 1 tebak tense
  final ValueNotifier<List<EnFxQ>?> _quiz = ValueNotifier<List<EnFxQ>?>(null);
  late final Listenable _deps = Listenable.merge([_act, _cue, _subj, _form]);

  @override
  void dispose() {
    _anim.dispose();
    for (final ValueNotifier<Object?> n in [_act, _cue, _subj, _form, _mode, _quiz]) {
      n.dispose();
    }
    super.dispose();
  }

  static EnVerb verbOf(String base) => EnglishGrammar.verbs.firstWhere((v) => v.base == base, orElse: () => EnglishGrammar.verbs.first);

  /// Kalimat lengkap dengan keterangan waktu.
  static String sentenceFor(_Activity a, _TimeCue c, EnSubject su, EnForm f) {
    final String base = EnglishGrammar.build(c.tenseId, su, verbOf(a.verb), a.object, f);
    final String body = base.substring(0, base.length - 1);
    final String end = base.substring(base.length - 1);
    final String time = c.label.replaceAll(' (plan)', '');
    if (c.tenseId == 'present_perfect') {
      final EnVerb v = verbOf(a.verb);
      if (f == EnForm.positive) return '${body.replaceFirst(' ${v.pp}', ' already ${v.pp}')}$end';
      return '$body yet$end';
    }
    return '$body $time$end';
  }

  EnTense get _tense => EnglishGrammar.tense(cues[_cue.value].tenseId);

  void _startQuiz() {
    final math.Random r = math.Random();
    final List<EnFxQ> qs = <EnFxQ>[];
    final List<int> order = List<int>.generate(cues.length, (i) => i)..shuffle(r);
    for (int k = 0; k < 10; k++) {
      final int ci = order[k % order.length];
      final _Activity a = activities[r.nextInt(activities.length)];
      final EnSubject su = EnglishGrammar.subjects[r.nextInt(EnglishGrammar.subjects.length)];
      final EnForm f = EnForm.values[r.nextInt(3)];
      final EnTense ans = EnglishGrammar.tense(cues[ci].tenseId);
      final List<String> others = <String>{
        for (final _TimeCue c in cues)
          if (c.tenseId != ans.id) EnglishGrammar.tense(c.tenseId).name,
      }.toList()..shuffle(r);
      final List<String> opts = <String>[ans.name, ...others.take(3)]..shuffle(r);
      final String s = sentenceFor(a, cues[ci], su, f);
      qs.add(EnFxQ(prompt: s, hint: 'Tense apa yang dipakai kalimat ini?', options: opts, answer: opts.indexOf(ans.name), explain: '${ans.name} — ${ans.nameId}. Rumus: ${ans.formulaPos}. Penanda: ${ans.signals.take(4).join(', ')}.', speak: s));
    }
    _quiz.value = qs;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _mode,
      builder: (_, m, __) {
        if (m == 1) {
          return EnFxStage(
            title: 'Tebak tense',
            onBack: () => _mode.value = 0,
            body: ValueListenableBuilder<List<EnFxQ>?>(
              valueListenable: _quiz,
              builder: (_, q, __) => q == null ? const SizedBox.shrink() : EnFxQuiz(title: 'Tebak tense', questions: q, onExit: () => _mode.value = 0, onRestart: _startQuiz),
            ),
          );
        }
        return EnFxStage(
          title: 'Simulator Tenses',
          onBack: widget.onBack,
          sheet: _sheet,
          sheetTitle: 'Siapa & melakukan apa',
          controls: [
            // keterangan waktu = penentu tense → selalu tampil
            EnFxStrip(items: [for (final _TimeCue c in cues) c.label], selected: _cue, mono: true, onTap: (i) => _cue.value = i),
          ],
          body: ListenableBuilder(listenable: _deps, builder: (_, __) => _simulator()),
          bottom: EnFxBottomBar(
            children: [
              Expanded(
                child: Builder(
                  builder: (ctx) => EnFxButton(
                    'Siapa & apa',
                    icon: Icons.edit_rounded,
                    expand: true,
                    onTap: () => EnFxSheet.show(ctx, title: 'Siapa & melakukan apa', builder: _sheet),
                  ),
                ),
              ),
              Expanded(
                child: EnFxButton(
                  'Tebak tense',
                  icon: Icons.bolt_rounded,
                  primary: true,
                  expand: true,
                  onTap: () {
                    _startQuiz();
                    _mode.value = 1;
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sheet(BuildContext context) {
    return ListenableBuilder(
      listenable: _deps,
      builder: (_, __) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _controls(),
          const SizedBox(height: 14),
          _compare(activities[_act.value], EnglishGrammar.subjects[_subj.value]),
        ],
      ),
    );
  }

  Widget _simulator() {
    final _Activity a = activities[_act.value];
    final _TimeCue c = cues[_cue.value];
    final EnSubject su = EnglishGrammar.subjects[_subj.value];
    final EnTense te = _tense;
    final String sentence = sentenceFor(a, c, su, _form.value);
    final EnVerb v = verbOf(a.verb);
    return LayoutBuilder(
      builder: (_, box) {
        final bool wide = box.maxWidth >= 900;
        final List<Widget> left = [_stage(te, a, su), const SizedBox(height: 12), _sentenceCard(te, sentence, su, v, c)];
        final List<Widget> right = [_formulas(te), const SizedBox(height: 12), _info(te, v)];
        if (wide) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ListView(padding: const EdgeInsets.only(bottom: 20), children: left),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: ListView(padding: const EdgeInsets.only(bottom: 20), children: right),
                ),
              ],
            ),
          );
        }
        return ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [...left, const SizedBox(height: 12), ...right]);
      },
    );
  }

  Widget _stage(EnTense te, _Activity a, EnSubject su) {
    return RepaintBoundary(
      child: Container(
        height: 250,
        decoration: BoxDecoration(
          color: EnFx.stage,
          borderRadius: BorderRadius.circular(18),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: EnFxDots(EnFx.dots)),
            CustomPaint(painter: _TenseScene(_anim, te, a, su.word, _form.value, EnFx.dark)),
            Positioned(left: 10, top: 10, child: EnFxTag(te.name)),
          ],
        ),
      ),
    );
  }

  Widget _sentenceCard(EnTense te, String sentence, EnSubject su, EnVerb v, _TimeCue c) {
    return EnFxPanel(
      active: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(te.name, style: EnFx.h(15)),
                    Text(
                      te.nameId,
                      style: EnFx.t(11.5, color: EnFx.cyanInk, w: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              EnFxSpeakButton(sentence, size: 38),
              const SizedBox(width: 6),
              EnFxIconBtn(Icons.slow_motion_video_rounded, tooltip: 'Dengarkan pelan', size: 38, onTap: () => EnglishVoice.instance.speak(sentence, speed: 0.3)),
              if (widget.toBoard != null) ...[
                const SizedBox(width: 6),
                EnFxIconBtn(Icons.edit_note_rounded, tooltip: 'Tulis ke papan', size: 38, onTap: () => widget.toBoard!('${te.name}\n$sentence\nRumus: ${_formulaOf(te, _form.value)}')),
              ],
            ],
          ),
          const SizedBox(height: 12),
          _ColoredSentence(sentence: sentence, subject: su.word, verb: v, time: c.label),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _legend('Subjek', _cSubj),
              _legend('Kata bantu', _cAux),
              _legend('Kata kerja', _cVerb),
              _legend('not', _cNot),
              _legend('Keterangan waktu', _cTime),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legend(String s, Color c) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
      ),
      const SizedBox(width: 5),
      Text(s, style: EnFx.t(10.5)),
    ],
  );

  Widget _sectionLabel(String s) => Padding(
    padding: const EdgeInsets.only(bottom: 6, top: 2),
    child: Text(s, style: EnFx.h(12.5, w: FontWeight.w500)),
  );

  Widget _hRow(int n, Widget Function(int i) item) => SizedBox(
    height: 36,
    child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: n, separatorBuilder: (_, __) => const SizedBox(width: 6), itemBuilder: (_, i) => item(i)),
  );

  Widget _controls() {
    return Padding(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionLabel('Siapa?'),
          _hRow(EnglishGrammar.subjects.length, (i) => EnFxChip(EnglishGrammar.subjects[i].word, selected: i == _subj.value, onTap: () => _subj.value = i)),
          const SizedBox(height: 12),
          _sectionLabel('Melakukan apa?'),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: activities.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) => _EmojiChip(activities[i].emoji, '${activities[i].verb} ${activities[i].object}', selected: i == _act.value, onTap: () => _act.value = i),
            ),
          ),
        ],
      ),
    );
  }

  static String _formulaOf(EnTense te, EnForm f) => f == EnForm.positive ? te.formulaPos : (f == EnForm.negative ? te.formulaNeg : te.formulaQ);

  Widget _formulas(EnTense te) {
    Widget row(EnForm f, String sign, String text, Color c) {
      final bool on = f == _form.value;
      return GestureDetector(
        onTap: () => _form.value = f,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: on ? c.withOpacity(0.10) : EnFx.surface2,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.withOpacity(0.16), borderRadius: BorderRadius.circular(8)),
                child: Text(sign, style: EnFx.mono(14, c, weight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: EnFx.mono(12.5, on ? EnFx.ink : EnFx.body))),
            ],
          ),
        ),
      );
    }

    return EnFxPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const EnFxLabel('Rumus'),
          row(EnForm.positive, '+', te.formulaPos, EnFx.good),
          row(EnForm.negative, '−', te.formulaNeg, EnFx.bad),
          row(EnForm.question, '?', te.formulaQ, EnFx.cyanInk),
        ],
      ),
    );
  }

  Widget _info(EnTense te, EnVerb v) {
    return EnFxPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const EnFxLabel('Kapan dipakai?'),
          Text(te.use, style: EnFx.t(12.5, color: EnFx.body, height: 1.5)),
          const SizedBox(height: 10),
          Text('Bentuk kata kerja "${v.base}" (${v.id})', style: EnFx.t(11)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (String k, String w) in [('V1', v.base), ('V-s', v.s), ('V-ing', v.ingForm), ('V2', v.past), ('V3', v.pp)])
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: EnFx.surface2,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '$k ', style: EnFx.mono(10, EnFx.sub)),
                        TextSpan(
                          text: w,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: EnFx.ink),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text('Penanda waktu lain', style: EnFx.t(11)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final String s in te.signals) EnFxTag(s, color: _cTime)]),
        ],
      ),
    );
  }

  Widget _compare(_Activity a, EnSubject su) {
    return EnFxPanel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const EnFxLabel('Bandingkan semua tense', trailing: 'ketuk untuk memilih'),
          for (int i = 0; i < cues.length; i++)
            Builder(
              builder: (_) {
                final bool on = i == _cue.value;
                final String s = sentenceFor(a, cues[i], su, _form.value);
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _cue.value = i,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: on ? EnFx.cyan.withOpacity(0.08) : null,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(EnglishGrammar.tense(cues[i].tenseId).name, style: EnFx.mono(10.5, on ? EnFx.cyanInk : EnFx.sub)),
                              const SizedBox(height: 2),
                              Text(
                                s,
                                style: TextStyle(fontSize: 13, color: EnFx.ink, fontWeight: on ? FontWeight.w600 : FontWeight.w400),
                              ),
                            ],
                          ),
                        ),
                        EnFxSpeakButton(s, size: 28),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _EmojiChip extends StatelessWidget {
  final String emoji, label;
  final bool selected;
  final VoidCallback onTap;
  const _EmojiChip(this.emoji, this.label, {required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: selected ? EnFx.cyan.withOpacity(0.12) : EnFx.surface2,
        borderRadius: BorderRadius.circular(11),
        boxShadow: selected ? EnFx.glow(0.12) : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 11, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                EnEmoji(emoji, size: 26),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(fontSize: 12.5, color: selected ? EnFx.cyanStrong : EnFx.body, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ColoredSentence extends StatelessWidget {
  final String sentence, subject, time;
  final EnVerb verb;
  const _ColoredSentence({required this.sentence, required this.subject, required this.verb, required this.time});

  static const Set<String> _aux = {'am', 'is', 'are', 'was', 'were', 'do', 'does', 'did', 'have', 'has', 'had', 'will', 'would', 'been', 'be', 'going', 'to', 'shall'};
  static String _clean(String w) => w.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  @override
  Widget build(BuildContext context) {
    final List<String> words = sentence.split(' ');
    final List<String> cw = words.map(_clean).toList();
    final Set<String> verbForms = {verb.base, verb.s, verb.ingForm, verb.past, verb.pp};
    final Set<String> subjWords = subject.toLowerCase().split(' ').toSet();
    int mainVerb = -1;
    for (int i = 0; i < cw.length; i++) {
      if (verbForms.contains(cw[i])) mainVerb = i;
    }
    final List<String> tw = time.replaceAll(' (plan)', '').split(' ').map(_clean).where((x) => x.isNotEmpty).toList();
    int timeStart = cw.length;
    if (tw.length <= cw.length) {
      bool same = true;
      for (int k = 0; k < tw.length; k++) {
        if (cw[cw.length - tw.length + k] != tw[k]) same = false;
      }
      if (same) timeStart = cw.length - tw.length;
    }
    final List<InlineSpan> spans = <InlineSpan>[];
    for (int i = 0; i < words.length; i++) {
      final String w = cw[i];
      Color c = EnFx.ink;
      if (i < 4 && subjWords.contains(w) && !_aux.contains(w) && (mainVerb < 0 || i < mainVerb)) {
        c = _cSubj;
      } else if (w == 'not') {
        c = _cNot;
      } else if (i == mainVerb) {
        c = _cVerb;
      } else if (i < mainVerb && _aux.contains(w)) {
        c = _cAux;
      } else if (i >= timeStart || w == 'already' || w == 'yet') {
        c = _cTime;
      }
      spans.add(
        TextSpan(
          text: i == words.length - 1 ? words[i] : '${words[i]} ',
          style: TextStyle(color: c),
        ),
      );
    }
    return Text.rich(
      TextSpan(children: spans),
      style: const TextStyle(fontSize: 21, height: 1.35, fontWeight: FontWeight.w600),
    );
  }
}

// ============================================================================
// ADEGAN GARIS WAKTU
// ============================================================================
class _TenseScene extends CustomPainter {
  final Animation<double> anim;
  final EnTense te;
  final _Activity act;
  final String subject;
  final EnForm form;
  final bool dark;
  _TenseScene(this.anim, this.te, this.act, this.subject, this.form, this.dark) : super(repaint: Listenable.merge([anim, EnEmojiPack.version]));

  static final Map<String, TextPainter> _cache = <String, TextPainter>{};
  static TextPainter _tp(String s, double size, Color color, {bool mono = false, FontWeight fw = FontWeight.w600}) {
    final String k = '$s|$size|${color.value}|$mono|$fw';
    if (_cache.length > 300) _cache.clear();
    return _cache.putIfAbsent(
      k,
      () => TextPainter(
        text: TextSpan(
          text: s,
          style: mono ? EnFx.mono(size, color) : TextStyle(fontSize: size, color: color, fontWeight: fw),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  @override
  void paint(Canvas c, Size s) {
    final double ph = anim.value;
    final double w = s.width, h = s.height;
    double xOf(double v) => w * (0.5 + v / 6.6);
    final Color sub = EnFx.sub;
    final Color cy = dark ? EnFx.cyan : const Color(0xFF0891B2);
    // zona lampau / masa depan
    c.drawRect(Rect.fromLTRB(0, 0, xOf(-0.2), h), Paint()..shader = LinearGradient(colors: [EnFx.indigo.withOpacity(dark ? 0.10 : 0.07), EnFx.indigo.withOpacity(0)]).createShader(Rect.fromLTRB(0, 0, xOf(-0.2), h)));
    c.drawRect(Rect.fromLTRB(xOf(0.2), 0, w, h), Paint()..shader = LinearGradient(colors: [cy.withOpacity(0), cy.withOpacity(dark ? 0.10 : 0.07)]).createShader(Rect.fromLTRB(xOf(0.2), 0, w, h)));
    final double ly = h - 44;
    c.drawRect(Rect.fromLTRB(16, ly - 1, w - 18, ly + 1), Paint()..shader = EnFx.grad.createShader(Rect.fromLTRB(16, ly - 1, w - 18, ly + 1)));
    final Path arrow = Path()
      ..moveTo(w - 8, ly)
      ..lineTo(w - 20, ly - 6)
      ..lineTo(w - 20, ly + 6)
      ..close();
    c.drawPath(arrow, Paint()..color = cy);
    for (final (double v, String l) in const [(-2.4, 'LAMPAU'), (0.0, 'SEKARANG'), (2.4, 'MASA DEPAN')]) {
      final double x = xOf(v);
      c.drawLine(
        Offset(x, ly - 5),
        Offset(x, ly + 5),
        Paint()
          ..color = sub
          ..strokeWidth = 1.4,
      );
      final TextPainter tp = _tp(l, 9.5, v == 0 ? const Color(0xFFF59E0B) : sub, mono: true);
      tp.paint(c, Offset(x - tp.width / 2, ly + 11));
    }
    final Paint nowP = Paint()
      ..color = const Color(0xFFF59E0B).withOpacity(0.8)
      ..strokeWidth = 1.4;
    for (double y = 30; y < ly; y += 8) {
      c.drawLine(Offset(xOf(0), y), Offset(xOf(0), y + 4), nowP);
    }
    final double sx = xOf(te.start), ex = xOf(te.end);
    final double baseY = ly - 46;
    final bool negative = form == EnForm.negative;
    final bool habitual = te.id == 'simple_present';
    final bool future = te.start > 0.2 && !te.id.startsWith('past_future');
    final double dim = future ? 0.6 : 1;
    void node(double x, Color col) {
      c.drawCircle(Offset(x, ly), 9, Paint()..color = col.withOpacity(0.18));
      c.drawCircle(Offset(x, ly), 4.5, Paint()..color = col);
    }

    if (habitual) {
      for (int i = 0; i < 7; i++) {
        final double x = 30 + (w - 60) * i / 6;
        final double bump = math.sin((ph * 2 - i / 7) * math.pi * 2).abs() * 8;
        EnEmojiPack.paint(c, act.emoji, Offset(x, baseY - bump), 32, opacity: (x - xOf(0)).abs() < 30 ? 1 : 0.55);
        node(x, _cVerb);
      }
    } else if (sx != ex) {
      final RRect band = RRect.fromRectAndRadius(Rect.fromLTRB(sx, ly - 5, ex, ly + 5), const Radius.circular(5));
      c.drawRRect(band, Paint()..color = _cVerb.withOpacity(0.28));
      node(sx, _cVerb);
      node(ex, _cVerb);
      if (te.progressive) {
        final double k = 0.5 - 0.5 * math.cos(ph * math.pi * 2);
        final double x = sx + (ex - sx) * k;
        EnEmojiPack.paint(c, act.emoji, Offset(x, baseY - math.sin(ph * math.pi * 8).abs() * 10), 46, opacity: dim, rotation: math.sin(ph * math.pi * 4) * 0.12);
        final TextPainter tp = _tp('…ing', 13, _cVerb, mono: true);
        tp.paint(c, Offset(x + 26, baseY - 36));
      } else {
        final double x = sx + (ex - sx) * ph;
        EnEmojiPack.paint(c, act.emoji, Offset(x, baseY), 40, opacity: 0.85);
        EnEmojiPack.paint(c, '✅', Offset(xOf(0) + 24, baseY - 46), 28);
        EnEmojiPack.paint(c, act.prop, Offset(xOf(0) + 28, baseY - 4), 34);
      }
    } else {
      final double pulse = 1 + math.sin(ph * math.pi * 2) * 0.08;
      c.drawCircle(Offset(sx, ly), 16 + 4 * pulse, Paint()..color = _cVerb.withOpacity(0.12));
      node(sx, _cVerb);
      EnEmojiPack.paint(c, act.emoji, Offset(sx, baseY), 48 * pulse, opacity: dim);
      EnEmojiPack.paint(c, act.prop, Offset(sx + 36, baseY + 8), 30, opacity: future ? 0.5 : 0.9);
      if (future) {
        final TextPainter tp = _tp('rencana / prediksi', 10.5, EnFx.indigoInk, mono: true);
        tp.paint(c, Offset(sx - tp.width / 2, baseY - 54));
      }
    }
    if (te.ref != null) {
      final double rx = xOf(te.ref!);
      final Paint rp = Paint()
        ..color = _cTime
        ..strokeWidth = 1.6;
      for (double y = ly - 34; y < ly; y += 6) {
        c.drawLine(Offset(rx, y), Offset(rx, y + 3), rp);
      }
      node(rx, _cTime);
      final String lbl = te.id.startsWith('past_perfect')
          ? 'kejadian ke-2'
          : te.id.startsWith('future_perfect')
          ? 'batas waktu'
          : te.id == 'going_to'
          ? 'rencana dibuat'
          : 'sudut pandang lampau';
      final TextPainter tp = _tp(lbl, 10, _cTime, mono: true);
      tp.paint(c, Offset(rx - tp.width / 2, ly - 50));
      final Path arc = Path()
        ..moveTo(sx, ly - 10)
        ..quadraticBezierTo((sx + rx) / 2, ly - 36, rx, ly - 10);
      c.drawPath(
        arc,
        Paint()
          ..color = _cTime.withOpacity(0.7)
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke,
      );
    }
    final TextPainter sp = _tp(subject, 12, _cSubj, fw: FontWeight.w700);
    final double tx = s.width - sp.width - 14;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(tx - 8, 9, sp.width + 16, sp.height + 8), const Radius.circular(8)), Paint()..color = _cSubj.withOpacity(0.12));
    sp.paint(c, Offset(tx, 13));
    if (negative) {
      EnEmojiPack.paint(c, '🚫', Offset(sx + (ex - sx) / 2, baseY - 4), 62, opacity: 0.55);
    } else if (form == EnForm.question) {
      EnEmojiPack.paint(c, '❓', Offset(sx + (ex - sx) / 2 + 30, baseY - 44), 30);
    }
  }

  @override
  bool shouldRepaint(covariant _TenseScene o) => o.te != te || o.act != act || o.subject != subject || o.form != form || o.dark != dark;
}
