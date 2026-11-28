// ============================================================================
// LAB BAHASA INGGRIS — SIMULATOR TATA BAHASA
// 1. Simulator Tenses      : pilih kegiatan + keterangan waktu → adegan animasi
//                            di garis waktu, kalimat berwarna (+ / − / ?), rumus,
//                            suara, dan kuis "tebak tense".
// 2. Singular & Plural     : penghitung benda bergambar, aturan jamak, uncountable
//                            dengan wadah (a glass of water), kuis.
// 3. Kata kerja V1-V2-V3   : tabel tak beraturan (pola AAA/ABB/ABA/ABC), pengubah
//                            kata kerja (-s, -ing, -ed + cara baca), latihan, game.
// 4. Preposisi tempat      : kucing & kotak beranimasi.
// 5. Perbandingan          : -er/-est, more/most, as … as dengan grafik batang.
// ============================================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../theme/board_theme.dart';
import '../../../utils/english/english_grammar.dart';
import '../../../utils/english/english_morph.dart';
import '../../../utils/english/english_voice.dart';
import 'english_lab_common.dart';
import 'english_lab_plural_tool.dart';

const Color _cSubj = Color(0xFF3B82F6);
const Color _cAux = Color(0xFFF59E0B);
const Color _cVerb = Color(0xFF22C55E);
const Color _cTime = Color(0xFFA855F7);
const Color _cNot = Color(0xFFEF4444);

String _art(String w) => EnglishMorph.article(w);

void _feedback(bool ok) {
  if (ok) {
    HapticFeedback.lightImpact();
  } else {
    HapticFeedback.mediumImpact();
  }
}

// ============================================================================
// 1. SIMULATOR TENSES
// ============================================================================
class _Activity {
  final String emoji, verb, object, prop;
  const _Activity(this.emoji, this.verb, this.object, this.prop);
}

class _TimeCue {
  final String label, labelId, tenseId;
  const _TimeCue(this.label, this.labelId, this.tenseId);
}

class TenseSimulatorPane extends StatefulWidget {
  final EnToBoard toBoard;
  const TenseSimulatorPane({super.key, required this.toBoard});
  @override
  State<TenseSimulatorPane> createState() => _TenseSimulatorPaneState();
}

class _TenseSimulatorPaneState extends State<TenseSimulatorPane> with SingleTickerProviderStateMixin {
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
    _TimeCue('tomorrow', 'besok', 'simple_future'),
    _TimeCue('next weekend (plan)', 'akhir pekan depan (rencana)', 'going_to'),
    _TimeCue('at this time tomorrow', 'besok pada jam ini', 'future_continuous'),
    _TimeCue('by next month', 'paling lambat bulan depan', 'future_perfect'),
  ];

  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  int _act = 0, _cue = 1, _subj = 3;
  EnForm _form = EnForm.positive;
  bool _quiz = false;
  final math.Random _rnd = math.Random();
  int _qTense = 0, _right = 0, _total = 0;
  String _qSentence = '';
  List<int> _qOpts = <int>[];
  int? _qPicked;

  @override
  void dispose() {
    _anim.dispose();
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
      // "already" diletakkan sebelum V3; untuk negatif/tanya pakai "yet"
      final EnVerb v = verbOf(a.verb);
      if (f == EnForm.positive) return '${body.replaceFirst(' ${v.pp}', ' already ${v.pp}')}$end';
      return '$body yet$end';
    }
    return '$body $time$end';
  }

  int get _tenseIndex => EnglishGrammar.tenses.indexWhere((t) => t.id == cues[_cue].tenseId);

  void _newQuiz() {
    final _Activity a = activities[_rnd.nextInt(activities.length)];
    final int ci = _rnd.nextInt(cues.length);
    final EnSubject su = EnglishGrammar.subjects[_rnd.nextInt(EnglishGrammar.subjects.length)];
    _qTense = EnglishGrammar.tenses.indexWhere((t) => t.id == cues[ci].tenseId);
    _qSentence = sentenceFor(a, cues[ci], su, EnForm.values[_rnd.nextInt(3)]);
    final Set<int> o = <int>{_qTense};
    while (o.length < 4) {
      o.add(_rnd.nextInt(EnglishGrammar.tenses.length));
    }
    _qOpts = o.toList()..shuffle(_rnd);
    _qPicked = null;
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final _Activity a = activities[_act];
    final _TimeCue c = cues[_cue];
    final EnSubject su = EnglishGrammar.subjects[_subj];
    final EnTense te = EnglishGrammar.tenses[_tenseIndex.clamp(0, EnglishGrammar.tenses.length - 1)];
    final String sentence = sentenceFor(a, c, su, _form);
    final EnVerb v = verbOf(a.verb);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(children: [
          ProChip(label: '🎬 Simulator', selected: !_quiz, color: kEnAccent, onTap: () => setState(() => _quiz = false)),
          const SizedBox(width: 6),
          ProChip(
            label: '❓ Tebak tense',
            selected: _quiz,
            color: kEnAccent,
            onTap: () => setState(() {
              _quiz = true;
              _right = 0;
              _total = 0;
              _newQuiz();
            }),
          ),
          const Spacer(),
          if (_quiz) EnScoreBadge(_right, _total),
        ]),
        const SizedBox(height: 10),
        if (_quiz) ..._quizView(t) else ...[
          _label(t, '1. Siapa?'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (int i = 0; i < EnglishGrammar.subjects.length; i++) ProChip(label: EnglishGrammar.subjects[i].word, selected: i == _subj, color: _cSubj, onTap: () => setState(() => _subj = i)),
          ]),
          const SizedBox(height: 8),
          _label(t, '2. Melakukan apa?'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (int i = 0; i < activities.length; i++) ProChip(label: '${activities[i].emoji} ${activities[i].verb} ${activities[i].object}', selected: i == _act, color: _cVerb, onTap: () => setState(() => _act = i)),
          ]),
          const SizedBox(height: 8),
          _label(t, '3. Kapan? (keterangan waktu menentukan tense)'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (int i = 0; i < cues.length; i++) Tooltip(message: cues[i].labelId, child: ProChip(label: '⏱ ${cues[i].label}', selected: i == _cue, color: _cTime, onTap: () => setState(() => _cue = i))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            _label(t, '4. Bentuk kalimat:'),
            const SizedBox(width: 8),
            for (final EnForm f in EnForm.values)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ProChip(label: f == EnForm.positive ? '(+) Positif' : (f == EnForm.negative ? '(−) Negatif' : '(?) Tanya'), selected: f == _form, color: kEnAccent, onTap: () => setState(() => _form = f)),
              ),
          ]),
          const SizedBox(height: 10),
          EnCard(
            padding: EdgeInsets.zero,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(height: 210, child: CustomPaint(painter: _TenseScenePainter(_anim, te, a, su.word, _form, t.isDark), size: Size.infinite)),
            ),
          ),
          const SizedBox(height: 10),
          EnCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(te.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: kEnAccent)),
                const SizedBox(width: 8),
                Expanded(child: Text(te.nameId, style: TextStyle(color: t.textSecondary))),
                EnSpeak(sentence, size: 26),
                EnSpeak(sentence, size: 22, speed: 0.3),
                IconButton(tooltip: 'Salin', icon: const Icon(Icons.copy_rounded), onPressed: () => widget.toBoard('${te.name}\n$sentence\nRumus: ${_formula(te)}')),
              ]),
              const SizedBox(height: 4),
              _ColoredSentence(sentence: sentence, subject: su.word, verb: v, time: c.label),
              const SizedBox(height: 8),
              Wrap(spacing: 12, runSpacing: 4, children: [
                _legend('Subjek', _cSubj),
                _legend('Kata bantu (to be / do / have / will)', _cAux),
                _legend('Kata kerja', _cVerb),
                _legend('not', _cNot),
                _legend('Keterangan waktu', _cTime),
              ]),
              const Divider(height: 18),
              Text('Rumus: ${_formula(te)}', style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary)),
              const SizedBox(height: 4),
              Text(te.use, style: TextStyle(color: t.textSecondary, height: 1.4)),
              const SizedBox(height: 6),
              Text('Kata kerja: ${v.base} → ${v.s} · ${v.ingForm} · ${v.past} · ${v.pp}  (${v.id})', style: TextStyle(fontSize: 12.5, color: t.textSecondary)),
              const SizedBox(height: 4),
              Text('Penanda waktu lain: ${te.signals.join(' · ')}', style: TextStyle(fontSize: 12.5, color: t.textSecondary)),
            ]),
          ),
          const SizedBox(height: 10),
          _label(t, 'Bandingkan semua tense (subjek & kegiatan yang sama)'),
          for (int i = 0; i < cues.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Material(
                color: i == _cue ? kEnAccent.withOpacity(0.1) : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _cue = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Row(children: [
                      SizedBox(width: 190, child: Text(EnglishGrammar.tense(cues[i].tenseId).name, style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary))),
                      Expanded(child: Text(sentenceFor(a, cues[i], su, _form), style: TextStyle(color: t.textPrimary))),
                      EnSpeak(sentenceFor(a, cues[i], su, _form), size: 18),
                    ]),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  String _formula(EnTense te) => _form == EnForm.positive ? te.formulaPos : (_form == EnForm.negative ? te.formulaNeg : te.formulaQ);

  List<Widget> _quizView(BoardTheme t) {
    final EnTense ans = EnglishGrammar.tenses[_qTense];
    return [
      Text('Tense apa yang dipakai kalimat ini?', style: TextStyle(color: t.textSecondary)),
      const SizedBox(height: 8),
      EnCard(
        child: Row(children: [
          Expanded(child: Text(_qSentence, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: t.textPrimary))),
          EnSpeak(_qSentence, size: 26),
        ]),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final int o in _qOpts)
          SizedBox(
            width: 260,
            child: EnOption(
              EnglishGrammar.tenses[o].name,
              fontSize: 15,
              state: _qPicked == o ? o == _qTense : null,
              reveal: _qPicked != null && o == _qTense,
              onTap: _qPicked != null
                  ? null
                  : () {
                      final bool ok = o == _qTense;
                      _feedback(ok);
                      setState(() {
                        _qPicked = o;
                        _total++;
                        if (ok) _right++;
                      });
                      EnglishVoice.instance.speak(ok ? 'Correct! ${ans.name}.' : 'Not quite. It is ${ans.name}.');
                    },
            ),
          ),
      ]),
      if (_qPicked != null) ...[
        const SizedBox(height: 10),
        EnCard(
          color: kEnAccent.withOpacity(0.08),
          child: Text('${ans.name} — ${ans.nameId}\nRumus: ${ans.formulaPos}\n${ans.use}\nPenanda: ${ans.signals.join(', ')}', style: TextStyle(color: t.textPrimary, height: 1.4)),
        ),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerRight, child: ProButton.filled(onPressed: () => setState(_newQuiz), icon: const Icon(Icons.arrow_forward_rounded), label: const Text('Soal berikutnya'))),
      ],
    ];
  }
}

Widget _label(BoardTheme t, String s) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(s, style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary)));

Widget _legend(String s, Color c) => Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 4),
      Text(s, style: const TextStyle(fontSize: 11.5)),
    ]);

class _ColoredSentence extends StatelessWidget {
  final String sentence, subject, time;
  final EnVerb verb;
  const _ColoredSentence({required this.sentence, required this.subject, required this.verb, required this.time});

  static const Set<String> _aux = {'am', 'is', 'are', 'was', 'were', 'do', 'does', 'did', 'have', 'has', 'had', 'will', 'would', 'been', 'be', 'going', 'to', 'shall'};

  static String _clean(String w) => w.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final List<String> words = sentence.split(' ');
    final List<String> cw = words.map(_clean).toList();
    final Set<String> verbForms = {verb.base, verb.s, verb.ingForm, verb.past, verb.pp};
    final Set<String> subjWords = subject.toLowerCase().split(' ').toSet();
    // kata kerja utama = kemunculan terakhir bentuk kata kerja
    int mainVerb = -1;
    for (int i = 0; i < cw.length; i++) {
      if (verbForms.contains(cw[i])) mainVerb = i;
    }
    // keterangan waktu = kata-kata terakhir yang sama dengan label waktu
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
      Color c = t.textPrimary;
      FontWeight fw = FontWeight.w600;
      if (i < 4 && subjWords.contains(w) && !_aux.contains(w) && (mainVerb < 0 || i < mainVerb)) {
        c = _cSubj;
        fw = FontWeight.w700;
      } else if (w == 'not') {
        c = _cNot;
        fw = FontWeight.w700;
      } else if (i == mainVerb) {
        c = _cVerb;
        fw = FontWeight.w700;
      } else if (i < mainVerb && _aux.contains(w)) {
        c = _cAux;
        fw = FontWeight.w700;
      } else if (i >= timeStart || w == 'already' || w == 'yet') {
        c = _cTime;
        fw = FontWeight.w600;
      }
      spans.add(TextSpan(text: i == words.length - 1 ? words[i] : '${words[i]} ', style: TextStyle(color: c, fontWeight: fw)));
    }
    return Text.rich(TextSpan(children: spans), style: const TextStyle(fontSize: 22, height: 1.35));
  }
}

class _TenseScenePainter extends CustomPainter {
  final Animation<double> anim;
  final EnTense te;
  final _Activity act;
  final String subject;
  final EnForm form;
  final bool dark;
  _TenseScenePainter(this.anim, this.te, this.act, this.subject, this.form, this.dark) : super(repaint: anim);

  static final Map<String, TextPainter> _cache = <String, TextPainter>{};
  static TextPainter _tp(String s, double size, {Color color = Colors.black, FontWeight fw = FontWeight.w600}) {
    final String k = '$s|$size|$color|$fw';
    return _cache.putIfAbsent(k, () => TextPainter(text: TextSpan(text: s, style: TextStyle(fontSize: size, color: color, fontWeight: fw)), textDirection: TextDirection.ltr)..layout());
  }

  void _emoji(Canvas c, String e, Offset at, double size, {double opacity = 1, double rot = 0}) {
    final TextPainter tp = _tp(e, 48);
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(rot);
    c.scale(size / 48);
    if (opacity < 1) c.saveLayer(const Rect.fromLTWH(-60, -60, 120, 120), Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
    tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
    if (opacity < 1) c.restore();
    c.restore();
  }

  @override
  void paint(Canvas c, Size s) {
    final double ph = anim.value;
    final double w = s.width, h = s.height;
    double xOf(double v) => w * (0.5 + v / 6.6);
    final double focus = (te.start + te.end) / 2;
    // langit: masa lalu senja, sekarang siang, masa depan fajar
    final Color sky = focus < -0.3 ? const Color(0xFFFDBA74) : (focus > 0.3 ? const Color(0xFFA5B4FC) : const Color(0xFF7DD3FC));
    c.drawRect(Offset.zero & s, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [sky, dark ? const Color(0xFF1E293B) : Colors.white]).createShader(Offset.zero & s));
    // zona waktu
    final Paint zone = Paint();
    zone.color = const Color(0xFFF97316).withOpacity(0.10);
    c.drawRect(Rect.fromLTRB(0, 0, xOf(-0.25), h), zone);
    zone.color = const Color(0xFF6366F1).withOpacity(0.10);
    c.drawRect(Rect.fromLTRB(xOf(0.25), 0, w, h), zone);
    final double ly = h - 46;
    final Paint line = Paint()
      ..color = const Color(0xFF334155)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(16, ly), Offset(w - 16, ly), line);
    final Path arrow = Path()
      ..moveTo(w - 10, ly)
      ..lineTo(w - 22, ly - 7)
      ..lineTo(w - 22, ly + 7)
      ..close();
    c.drawPath(arrow, Paint()..color = const Color(0xFF334155));
    for (final List<Object> m in const [
      [-2.4, 'PAST · masa lalu'],
      [0.0, 'NOW · sekarang'],
      [2.4, 'FUTURE · masa depan'],
    ]) {
      final double x = xOf(m[0] as double);
      c.drawLine(Offset(x, ly - 6), Offset(x, ly + 6), line);
      final TextPainter tp = _tp(m[1] as String, 11, color: dark ? Colors.white70 : const Color(0xFF334155), fw: FontWeight.w600);
      tp.paint(c, Offset(x - tp.width / 2, ly + 10));
    }
    // garis "now"
    final Paint nowP = Paint()
      ..color = const Color(0xFFEF4444)
      ..strokeWidth = 2;
    for (double y = 8; y < ly; y += 10) {
      c.drawLine(Offset(xOf(0), y), Offset(xOf(0), y + 5), nowP);
    }
    final double sx = xOf(te.start), ex = xOf(te.end);
    final double baseY = ly - 46;
    final bool negative = form == EnForm.negative;
    final bool habitual = te.id == 'simple_present';
    final bool future = te.start > 0.2 && te.id != 'past_future';
    if (habitual) {
      // kebiasaan: kegiatan berulang di sepanjang garis waktu
      for (int i = 0; i < 7; i++) {
        final double x = 30 + (w - 60) * i / 6;
        final double bump = math.sin((ph * 2 - i / 7) * math.pi * 2).abs() * 8;
        _emoji(c, act.emoji, Offset(x, baseY - bump), 30, opacity: (x - xOf(0)).abs() < 30 ? 1 : 0.55);
        c.drawCircle(Offset(x, ly), 4, Paint()..color = _cVerb);
      }
    } else if (sx != ex) {
      // rentang (progressive / perfect continuous)
      final Paint band = Paint()
        ..color = _cVerb.withOpacity(0.3)
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round;
      c.drawLine(Offset(sx, ly), Offset(ex, ly), band);
      if (te.progressive) {
        // sedang berlangsung: kegiatan bergerak di dalam rentang (bolak-balik)
        final double k = 0.5 - 0.5 * math.cos(ph * math.pi * 2);
        final double x = sx + (ex - sx) * k;
        _emoji(c, act.emoji, Offset(x, baseY - math.sin(ph * math.pi * 8).abs() * 10), 44, rot: math.sin(ph * math.pi * 4) * 0.12, opacity: future ? 0.65 : 1);
        final TextPainter tp = _tp('…ing', 14, color: _cVerb, fw: FontWeight.w700);
        tp.paint(c, Offset(x + 24, baseY - 36));
      } else {
        // present perfect: dari masa lalu sampai sekarang, hasil terasa sekarang
        final double x = sx + (ex - sx) * ph;
        _emoji(c, act.emoji, Offset(x, baseY), 38, opacity: 0.85);
        _emoji(c, '✅', Offset(xOf(0) + 22, baseY - 46), 30);
        _emoji(c, act.prop, Offset(xOf(0) + 26, baseY - 4), 34);
      }
    } else {
      // satu titik waktu
      final double pulse = 1 + math.sin(ph * math.pi * 2) * 0.08;
      c.drawCircle(Offset(sx, ly), 7, Paint()..color = _cVerb);
      _emoji(c, act.emoji, Offset(sx, baseY), 46 * pulse, opacity: future ? 0.65 : 1);
      _emoji(c, act.prop, Offset(sx + 34, baseY + 8), 28, opacity: future ? 0.5 : 0.9);
      if (future) {
        final TextPainter tp = _tp('💭 rencana / prediksi', 12, color: const Color(0xFF4338CA), fw: FontWeight.w600);
        tp.paint(c, Offset(sx - tp.width / 2, baseY - 52));
      }
    }
    if (te.ref != null) {
      // titik acuan (past perfect / future perfect / going to / past future)
      final double rx = xOf(te.ref!);
      final Paint rp = Paint()
        ..color = _cTime
        ..strokeWidth = 2;
      c.drawLine(Offset(rx, ly - 30), Offset(rx, ly + 4), rp);
      c.drawCircle(Offset(rx, ly), 6, Paint()..color = _cTime);
      final String lbl = te.id == 'past_perfect'
          ? 'kejadian ke-2 (V2)'
          : te.id == 'future_perfect'
              ? 'batas waktu (by …)'
              : te.id == 'going_to'
                  ? 'rencana dibuat'
                  : 'sudut pandang lampau';
      final TextPainter tp = _tp(lbl, 11, color: _cTime, fw: FontWeight.w600);
      tp.paint(c, Offset(rx - tp.width / 2, ly - 46));
      // panah urutan
      final Paint ap = Paint()
        ..color = _cTime.withOpacity(0.7)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      final Path arc = Path()
        ..moveTo(sx, ly - 10)
        ..quadraticBezierTo((sx + rx) / 2, ly - 34, rx, ly - 10);
      c.drawPath(arc, ap);
    }
    // subjek
    final TextPainter sp = _tp('👤 $subject', 13, color: _cSubj, fw: FontWeight.w700);
    sp.paint(c, const Offset(12, 10));
    if (negative) {
      _emoji(c, '🚫', Offset(sx + (ex - sx) / 2, baseY - 4), 64, opacity: 0.55);
    } else if (form == EnForm.question) {
      _emoji(c, '❓', Offset(sx + (ex - sx) / 2 + 30, baseY - 44), 30);
    }
  }

  @override
  bool shouldRepaint(covariant _TenseScenePainter o) => o.te != te || o.act != act || o.subject != subject || o.form != form || o.dark != dark;
}

// ============================================================================
// 2. SINGULAR & PLURAL
// ============================================================================
class _Noun {
  final String word, emoji, meaning;
  final String? container; // untuk uncountable: "glass", "bowl", …
  const _Noun(this.word, this.emoji, this.meaning, [this.container]);
}

class PluralPane extends StatefulWidget {
  final EnToBoard toBoard;
  const PluralPane({super.key, required this.toBoard});
  @override
  State<PluralPane> createState() => _PluralPaneState();
}

class _PluralPaneState extends State<PluralPane> {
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

  int _noun = 0, _count = 3, _tab = 0;
  final math.Random _rnd = math.Random();
  final TextEditingController _ans = TextEditingController();
  final TextEditingController _custom = TextEditingController(text: 'city');
  int _q = 0, _right = 0, _total = 0;
  bool? _ok;

  @override
  void dispose() {
    _ans.dispose();
    _custom.dispose();
    super.dispose();
  }

  String _containerPhrase(_Noun n, int k) {
    final String cont = n.container ?? 'piece';
    if (k == 1) return '${_art(cont)} $cont of ${n.word}';
    final EnPlural cp = EnglishMorph.plural(cont);
    return '${EnglishMorph.numberWord(k)} ${cp.plural} of ${n.word}';
  }

  String _sentence(_Noun n, int k) {
    final EnPlural p = EnglishMorph.plural(n.word);
    if (!p.countable) {
      if (k == 0) return 'There is no ${n.word}.';
      return 'There ${k == 1 ? 'is' : 'are'} ${_containerPhrase(n, k)}.';
    }
    return EnglishMorph.thereBe(n.word, k);
  }

  void _newQ() {
    final List<int> countable = [for (int i = 0; i < nouns.length; i++) if (EnglishMorph.plural(nouns[i].word).countable) i];
    _q = countable[_rnd.nextInt(countable.length)];
    _ans.clear();
    _ok = null;
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final Widget tabs = Wrap(spacing: 6, runSpacing: 6, children: [
      ProChip(label: '🔤 Ubah kata apa saja', selected: _tab == 0, color: kEnAccent, onTap: () => setState(() => _tab = 0)),
      ProChip(label: '🔢 Penghitung bergambar', selected: _tab == 1, color: kEnAccent, onTap: () => setState(() => _tab = 1)),
      ProChip(label: '📏 Aturan jamak', selected: _tab == 2, color: kEnAccent, onTap: () => setState(() => _tab = 2)),
      ProChip(
        label: '✏️ Kuis',
        selected: _tab == 3,
        color: kEnAccent,
        onTap: () => setState(() {
          _tab = 3;
          _right = 0;
          _total = 0;
          _newQ();
        }),
      ),
    ]);
    if (_tab == 0) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          tabs,
          const SizedBox(height: 10),
          Expanded(child: PluralFreeTool(toBoard: widget.toBoard)),
        ]),
      );
    }
    return ListView(padding: const EdgeInsets.all(14), children: [
      tabs,
      const SizedBox(height: 10),
      ...[_counter, _rules, _quiz][_tab - 1](t),
    ]);
  }

  List<Widget> _counter(BoardTheme t) {
    final _Noun n = nouns[_noun];
    final EnPlural p = EnglishMorph.plural(n.word);
    final String sentence = _sentence(n, _count);
    final String q = p.countable ? 'How many ${p.plural} are there?' : 'How much ${n.word} is there?';
    final String ans = p.countable
        ? (_count == 0 ? 'There are no ${p.plural}.' : (_count == 1 ? 'There is only one.' : 'There are ${EnglishMorph.numberWord(_count)}.'))
        : (_count == 0 ? 'There is none.' : 'There ${_count == 1 ? 'is' : 'are'} ${_containerPhrase(n, _count)}.');
    return [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (int i = 0; i < nouns.length; i++)
          ProChip(
            label: '${nouns[i].emoji} ${nouns[i].word}',
            selected: i == _noun,
            color: EnglishMorph.plural(nouns[i].word).countable ? kEnAccent : const Color(0xFF0EA5E9),
            onTap: () => setState(() => _noun = i),
          ),
      ]),
      const SizedBox(height: 4),
      Text('Biru muda = uncountable (tak terhitung)', style: TextStyle(fontSize: 11.5, color: t.textSecondary)),
      const SizedBox(height: 10),
      EnCard(
        child: Column(children: [
          Row(children: [
            IconButton.filledTonal(onPressed: _count > 0 ? () => setState(() => _count--) : null, icon: const Icon(Icons.remove_rounded)),
            Expanded(
              child: Slider(value: _count.toDouble(), min: 0, max: 12, divisions: 12, label: '$_count', onChanged: (v) => setState(() => _count = v.round())),
            ),
            IconButton.filledTonal(onPressed: _count < 12 ? () => setState(() => _count++) : null, icon: const Icon(Icons.add_rounded)),
            const SizedBox(width: 8),
            Text('$_count', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: t.textPrimary)),
          ]),
          const SizedBox(height: 6),
          SizedBox(
            height: 150,
            child: Center(
              child: _count == 0
                  ? Text('(kosong)', style: TextStyle(fontSize: 18, color: t.textSecondary))
                  : Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [
                      for (int i = 0; i < _count; i++)
                        TweenAnimationBuilder<double>(
                          key: ValueKey<String>('${n.word}_$i'),
                          tween: Tween<double>(begin: 0, end: 1),
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.elasticOut,
                          builder: (ctx, k, child) => Transform.scale(scale: k, child: child),
                          child: p.countable
                              ? Text(n.emoji, style: const TextStyle(fontSize: 40))
                              : Stack(alignment: Alignment.center, children: [
                                  Text(_containerEmoji(n.container), style: const TextStyle(fontSize: 42)),
                                  Positioned(bottom: 0, right: 0, child: Text(n.emoji, style: const TextStyle(fontSize: 18))),
                                ]),
                        ),
                    ]),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      EnCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(sentence, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: t.textPrimary))),
            EnSpeak(sentence, size: 26),
            IconButton(tooltip: 'Salin', icon: const Icon(Icons.copy_rounded), onPressed: () => widget.toBoard('${n.emoji} ${p.singular} → ${p.plural}\n$sentence\n$q — $ans')),
          ]),
          Row(children: [
            Expanded(child: Text('$q  →  $ans', style: TextStyle(fontSize: 15, color: t.textSecondary))),
            EnSpeak('$q $ans'),
          ]),
          const Divider(height: 18),
          if (p.countable) ...[
            _formRow(t, 'Singular (tunggal)', '${_art(p.singular)} ${p.singular}', n.meaning),
            _formRow(t, 'Plural (jamak)', p.plural, 'baca akhiran: ${p.plural == p.singular ? '—' : EnglishMorph.sSound(p.singular)}'),
          ] else ...[
            _formRow(t, 'Uncountable', n.word, '${n.meaning} — tidak bisa dihitung langsung'),
            _formRow(t, 'Pakai wadah', _containerPhrase(n, 2), 'some ${n.word} · much ${n.word} · a lot of ${n.word}'),
          ],
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: kEnAccent.withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
            child: Text('Aturan: ${p.rule}', style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 6),
          Text(p.countable ? 'Ingat: is + tunggal (There is one ${p.singular}), are + jamak (There are two ${p.plural}). Tanya: How many …?' : 'Ingat: uncountable selalu memakai is dan How much …? Jamakkan wadahnya: two ${EnglishMorph.plural(n.container ?? 'piece').plural} of ${n.word}.', style: TextStyle(fontSize: 12.5, color: t.textSecondary, height: 1.4)),
        ]),
      ),
      const SizedBox(height: 10),
      EnCard(
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _custom,
              decoration: const InputDecoration(labelText: 'Coba kata benda apa saja', isDense: true, border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 10),
          Builder(builder: (ctx) {
            final EnPlural cp = EnglishMorph.plural(_custom.text);
            return Expanded(
              child: Text(cp.singular.isEmpty ? '' : '${cp.singular} → ${cp.plural}\n${cp.rule}', style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w700)),
            );
          }),
          EnSpeak(EnglishMorph.plural(_custom.text).plural),
        ]),
      ),
    ];
  }

  static String _containerEmoji(String? c) => const {'glass': '🥛', 'bowl': '🥣', 'carton': '🧃', 'loaf': '🍞', 'cup': '☕', 'jar': '🫙', 'piece': '🧩', 'bottle': '🍾', 'spoonful': '🥄'}[c] ?? '📦';

  Widget _formRow(BoardTheme t, String a, String b, String c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 150, child: Text(a, style: TextStyle(color: t.textSecondary))),
          Text(b, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: t.textPrimary)),
          const SizedBox(width: 6),
          EnSpeak(b, size: 18),
          Expanded(child: Text(c, style: TextStyle(fontSize: 12.5, color: t.textSecondary))),
        ]),
      );

  List<Widget> _rules(BoardTheme t) {
    const Map<String, List<String>> ex = {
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
    return [
      for (final MapEntry<String, List<String>> e in ex.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: EnCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(EnglishMorph.pluralRules[e.key] ?? '', style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final String w in e.value)
                  Builder(builder: (ctx) {
                    final EnPlural p = EnglishMorph.plural(w);
                    return ActionChip(
                      avatar: const Icon(Icons.volume_up_rounded, size: 16, color: kEnAccent),
                      label: Text(p.countable ? '${p.singular} → ${p.plural}' : '${p.singular} → some ${p.singular}'),
                      onPressed: () => EnglishVoice.instance.speak(p.countable ? '${p.singular}, ${p.plural}' : p.singular),
                    );
                  }),
              ]),
            ]),
          ),
        ),
      ProButton.outlined(
        onPressed: () => widget.toBoard('Singular → Plural\n${ex.entries.map((e) => '• ${e.value.take(3).map((w) => '$w → ${EnglishMorph.plural(w).plural}').join(', ')}  (${EnglishMorph.pluralRules[e.key]})').join('\n')}'),
        icon: const Icon(Icons.copy_rounded),
        label: const Text('Salin ringkasan aturan'),
      ),
    ];
  }

  List<Widget> _quiz(BoardTheme t) {
    final _Noun n = nouns[_q];
    final EnPlural p = EnglishMorph.plural(n.word);
    void check() {
      final bool ok = _ans.text.trim().toLowerCase() == p.plural.toLowerCase();
      _feedback(ok);
      setState(() {
        _ok = ok;
        _total++;
        if (ok) _right++;
      });
      EnglishVoice.instance.speak(ok ? 'Great! ${p.plural}.' : 'The answer is ${p.plural}.');
    }

    return [
      Row(children: [Text('Tulis bentuk jamaknya', style: TextStyle(color: t.textSecondary)), const Spacer(), EnScoreBadge(_right, _total)]),
      const SizedBox(height: 10),
      EnCard(
        child: Column(children: [
          Text('${n.emoji}  →  ${n.emoji}${n.emoji}${n.emoji}', style: const TextStyle(fontSize: 46)),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('one ${n.word}  →  three ______', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: t.textPrimary)),
            EnSpeak('one ${n.word}'),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            width: 320,
            child: TextField(
              controller: _ans,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20),
              decoration: InputDecoration(border: const OutlineInputBorder(), hintText: 'bentuk jamak', suffixIcon: _ok == null ? null : Icon(_ok! ? Icons.check_circle : Icons.cancel, color: _ok! ? _cVerb : _cNot)),
              onSubmitted: (_) => _ok == null ? check() : setState(_newQ),
            ),
          ),
          const SizedBox(height: 10),
          if (_ok != null) Text('${p.singular} → ${p.plural}\n${p.rule}', textAlign: TextAlign.center, style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          FilledButton(onPressed: _ok == null ? check : () => setState(_newQ), child: Text(_ok == null ? 'Periksa' : 'Berikutnya')),
        ]),
      ),
    ];
  }
}

// ============================================================================
// 3. KATA KERJA V1 – V2 – V3
// ============================================================================
class VerbFormsPane extends StatefulWidget {
  final EnToBoard toBoard;
  const VerbFormsPane({super.key, required this.toBoard});
  @override
  State<VerbFormsPane> createState() => _VerbFormsPaneState();
}

class _VerbFormsPaneState extends State<VerbFormsPane> {
  int _tab = 0;
  String _pattern = 'Semua';
  final TextEditingController _search = TextEditingController();
  final TextEditingController _conv = TextEditingController(text: 'stop');
  final TextEditingController _v2 = TextEditingController(), _v3 = TextEditingController();
  final math.Random _rnd = math.Random();
  late EnVerbForms _drill = _randomIrregular();
  bool? _drillOk;
  int _right = 0, _total = 0;
  // game beraturan / tidak
  EnVerbForms? _g;
  int _gRight = 0, _gTotal = 0, _gStreak = 0;
  String _gMsg = '';

  @override
  void dispose() {
    _search.dispose();
    _conv.dispose();
    _v2.dispose();
    _v3.dispose();
    super.dispose();
  }

  EnVerbForms _randomIrregular() => EnglishMorph.forms(EnglishMorph.irregularVerbs[_rnd.nextInt(EnglishMorph.irregularVerbs.length)][0]);

  void _nextGame() {
    final bool irr = _rnd.nextBool();
    _g = irr ? _randomIrregular() : EnglishMorph.forms(EnglishMorph.regularVerbs[_rnd.nextInt(EnglishMorph.regularVerbs.length)][0]);
    EnglishVoice.instance.speak(_g!.base);
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          ProChip(label: '📋 Tabel tak beraturan', selected: _tab == 0, color: kEnAccent, onTap: () => setState(() => _tab = 0)),
          ProChip(label: '🔁 Pengubah kata kerja', selected: _tab == 1, color: kEnAccent, onTap: () => setState(() => _tab = 1)),
          ProChip(label: '✏️ Latihan V2 & V3', selected: _tab == 2, color: kEnAccent, onTap: () => setState(() => _tab = 2)),
          ProChip(
            label: '🎯 Beraturan atau tidak?',
            selected: _tab == 3,
            color: kEnAccent,
            onTap: () => setState(() {
              _tab = 3;
              _gRight = 0;
              _gTotal = 0;
              _gStreak = 0;
              _gMsg = '';
              _nextGame();
            }),
          ),
        ]),
      ),
      Expanded(child: [_table, _converter, _drillView, _game][_tab](t)),
    ]);
  }

  Widget _table(BoardTheme t) {
    final String q = _search.text.trim().toLowerCase();
    final List<EnVerbForms> all = [for (final List<String> v in EnglishMorph.irregularVerbs) EnglishMorph.forms(v[0])];
    final List<EnVerbForms> rows = all.where((f) => (_pattern == 'Semua' || f.pattern == _pattern) && (q.isEmpty || f.base.contains(q) || f.past.contains(q) || f.pp.contains(q) || f.meaning.toLowerCase().contains(q))).toList();
    const Map<String, String> desc = {'AAA': 'V1 = V2 = V3 (cut-cut-cut)', 'ABB': 'V2 = V3 (buy-bought-bought)', 'ABA': 'V1 = V3 (come-came-come)', 'ABC': 'semua berbeda (go-went-gone)'};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _search,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Cari kata kerja atau arti…', isDense: true, border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 8),
          Text('${rows.length} kata', style: TextStyle(color: t.textSecondary)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          for (final String p in const ['Semua', 'AAA', 'ABB', 'ABA', 'ABC'])
            Tooltip(message: desc[p] ?? 'semua pola', child: ProChip(label: p, selected: _pattern == p, color: kEnAccent, onTap: () => setState(() => _pattern = p))),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
        child: Row(children: [
          for (final String h in const ['V1 (base)', 'V2 (past)', 'V3 (past participle)', 'Arti'])
            Expanded(child: Text(h, style: TextStyle(fontWeight: FontWeight.w700, color: t.textSecondary, fontSize: 12))),
          const SizedBox(width: 80),
        ]),
      ),
      Expanded(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          itemCount: rows.length,
          itemBuilder: (ctx, i) {
            final EnVerbForms f = rows[i];
            return Container(
              margin: const EdgeInsets.only(bottom: 3),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: i.isEven ? kEnAccent.withOpacity(0.05) : Colors.transparent, borderRadius: BorderRadius.circular(8)),
              child: Row(children: [
                Expanded(child: Text(f.base, style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary))),
                Expanded(child: Text(f.past, style: const TextStyle(fontWeight: FontWeight.w600, color: _cAux))),
                Expanded(child: Text(f.pp, style: const TextStyle(fontWeight: FontWeight.w600, color: _cVerb))),
                Expanded(child: Text(f.meaning, style: TextStyle(color: t.textSecondary))),
                SizedBox(width: 40, child: Text(f.pattern, style: TextStyle(fontSize: 11, color: t.textSecondary))),
                SizedBox(width: 40, child: EnSpeak('${f.base}, ${f.past.replaceAll('/', ' or ')}, ${f.pp.replaceAll('/', ' or ')}', size: 18)),
              ]),
            );
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(10),
        child: ProButton.outlined(
          onPressed: () => widget.toBoard('Irregular verbs${_pattern == 'Semua' ? '' : ' ($_pattern)'}\n${rows.take(24).map((f) => '${f.base} – ${f.past} – ${f.pp} (${f.meaning})').join('\n')}'),
          icon: const Icon(Icons.copy_rounded),
          label: const Text('Salin daftar (maks. 24)'),
        ),
      ),
    ]);
  }

  Widget _converter(BoardTheme t) {
    final EnVerbForms f = EnglishMorph.forms(_conv.text.isEmpty ? 'play' : _conv.text);
    final List<List<String>> rows = [
      ['V1 · base', f.base, 'I/you/we/they ${f.base} every day.'],
      ['V1 + s/es', f.s, 'He ${f.s} every day.  (baca ${EnglishMorph.sSound(f.base)})'],
      ['V-ing', f.ing, 'She is ${f.ing} now.'],
      ['V2 · past', f.past, 'They ${f.past.split('/').first} yesterday.${f.regular ? '  (baca -ed ${f.edSound})' : ''}'],
      ['V3 · past participle', f.pp, 'We have ${f.pp.split('/').first} already.'],
    ];
    return ListView(padding: const EdgeInsets.all(14), children: [
      TextField(
        controller: _conv,
        decoration: const InputDecoration(labelText: 'Ketik kata kerja (bentuk dasar), mis. stop, cry, plan, go, swim', border: OutlineInputBorder()),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final String w in const ['play', 'study', 'stop', 'like', 'visit', 'cry', 'plan', 'watch', 'go', 'swim', 'begin', 'make', 'cut', 'die', 'travel'])
          ActionChip(label: Text(w), onPressed: () => setState(() => _conv.text = w)),
      ]),
      const SizedBox(height: 10),
      EnCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(f.base, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: t.textPrimary)),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: (f.regular ? _cVerb : _cAux).withOpacity(0.18), borderRadius: BorderRadius.circular(20)),
              child: Text(f.regular ? 'Beraturan (regular)' : 'Tak beraturan · pola ${f.pattern}', style: TextStyle(fontWeight: FontWeight.w600, color: f.regular ? _cVerb : _cAux)),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(f.meaning, style: TextStyle(color: t.textSecondary))),
            EnSpeak('${f.base}, ${f.past}, ${f.pp}', size: 26),
          ]),
          const SizedBox(height: 4),
          Text(f.note, style: TextStyle(color: t.textSecondary)),
          const Divider(height: 18),
          for (final List<String> r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                SizedBox(width: 170, child: Text(r[0], style: TextStyle(color: t.textSecondary, fontWeight: FontWeight.w700))),
                SizedBox(width: 130, child: Text(r[1], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: kEnAccent))),
                Expanded(child: Text(r[2], style: TextStyle(color: t.textPrimary))),
                EnSpeak(r[2].split('  (').first, size: 18),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 10),
      EnCard(
        color: kEnAccent.withOpacity(0.06),
        child: Text(
          'Cara baca akhiran -ed:\n'
          '• /ɪd/ setelah bunyi t atau d → wanted, needed, visited\n'
          '• /t/ setelah bunyi tak bersuara p, k, s, sh, ch, f, x → stopped, watched, helped\n'
          '• /d/ setelah bunyi lainnya → played, cleaned, studied\n\n'
          'Ejaan -ing: hapus -e (make → making), -ie → -ying (die → dying), gandakan konsonan akhir (run → running).\n'
          'Ejaan -s: -es setelah s, sh, ch, x, o (watches, goes); konsonan + y → -ies (studies).',
          style: TextStyle(color: t.textPrimary, height: 1.45),
        ),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: ProButton.outlined(onPressed: () => widget.toBoard('${f.base} — ${f.meaning}\n${rows.map((r) => '${r[0]}: ${r[1]}').join('\n')}'), icon: const Icon(Icons.copy_rounded), label: const Text('Salin')),
      ),
    ]);
  }

  Widget _drillView(BoardTheme t) {
    final EnVerbForms f = _drill;
    bool match(String a, String b) => b.split('/').any((x) => x.trim().toLowerCase() == a.trim().toLowerCase());
    void check() {
      final bool ok = match(_v2.text, f.past) && match(_v3.text, f.pp);
      _feedback(ok);
      setState(() {
        _drillOk = ok;
        _total++;
        if (ok) _right++;
      });
      EnglishVoice.instance.speak(ok ? 'Excellent! ${f.base}, ${f.past}, ${f.pp}.' : 'It is ${f.base}, ${f.past}, ${f.pp}.');
    }

    void next() => setState(() {
          _drill = _randomIrregular();
          _drillOk = null;
          _v2.clear();
          _v3.clear();
        });
    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [Text('Lengkapi V2 dan V3', style: TextStyle(color: t.textSecondary)), const Spacer(), EnScoreBadge(_right, _total)]),
      const SizedBox(height: 10),
      EnCard(
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(f.base, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: t.textPrimary)),
            EnSpeak(f.base, size: 26),
          ]),
          Text(f.meaning, style: TextStyle(color: t.textSecondary)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: _v2, decoration: const InputDecoration(labelText: 'V2 (past)', border: OutlineInputBorder()))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: _v3, decoration: const InputDecoration(labelText: 'V3 (past participle)', border: OutlineInputBorder()), onSubmitted: (_) => _drillOk == null ? check() : next())),
          ]),
          const SizedBox(height: 10),
          if (_drillOk != null)
            Text('${_drillOk! ? '✅ Benar!' : '❌ Jawaban:'} ${f.base} – ${f.past} – ${f.pp}  (pola ${f.pattern})', style: TextStyle(fontWeight: FontWeight.w600, color: _drillOk! ? _cVerb : _cNot)),
          const SizedBox(height: 8),
          FilledButton(onPressed: _drillOk == null ? check : next, child: Text(_drillOk == null ? 'Periksa' : 'Berikutnya')),
        ]),
      ),
    ]);
  }

  Widget _game(BoardTheme t) {
    final EnVerbForms? g = _g;
    void answer(bool regular) {
      if (g == null) return;
      final bool ok = g.regular == regular;
      _feedback(ok);
      setState(() {
        _gTotal++;
        if (ok) {
          _gRight++;
          _gStreak++;
        } else {
          _gStreak = 0;
        }
        _gMsg = '${ok ? '✅' : '❌'} ${g.base} – ${g.past} – ${g.pp} (${g.regular ? 'beraturan' : 'tak beraturan'})';
      });
      EnglishVoice.instance.speak('${g.base}, ${g.past}, ${g.pp}').then((_) {
        if (mounted && _tab == 3) setState(_nextGame);
      });
    }

    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [Text('Beruntun: $_gStreak 🔥', style: TextStyle(fontWeight: FontWeight.w600, color: t.textPrimary)), const Spacer(), EnScoreBadge(_gRight, _gTotal)]),
      const SizedBox(height: 14),
      EnCard(
        child: Column(children: [
          Text(g?.base ?? '', style: TextStyle(fontSize: 44, fontWeight: FontWeight.w700, color: t.textPrimary)),
          Text(g?.meaning ?? '', style: TextStyle(color: t.textSecondary)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: SizedBox(height: 58, child: FilledButton.tonal(onPressed: () => answer(true), child: const Text('Regular (+ed)', style: TextStyle(fontSize: 17))))),
            const SizedBox(width: 12),
            Expanded(child: SizedBox(height: 58, child: FilledButton(onPressed: () => answer(false), child: const Text('Irregular', style: TextStyle(fontSize: 17))))),
          ]),
          const SizedBox(height: 12),
          Text(_gMsg, style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary)),
        ]),
      ),
    ]);
  }
}

// ============================================================================
// 4. PREPOSISI TEMPAT (kucing & kotak)
// ============================================================================
class _Prep {
  final String word, meaning;
  final Offset pos; // posisi kucing relatif pusat kotak (satuan px pada panggung 360×220)
  final double scale;
  final bool behindBox;
  const _Prep(this.word, this.meaning, this.pos, {this.scale = 1, this.behindBox = false});
}

class PrepositionPane extends StatefulWidget {
  final EnToBoard toBoard;
  const PrepositionPane({super.key, required this.toBoard});
  @override
  State<PrepositionPane> createState() => _PrepositionPaneState();
}

class _PrepositionPaneState extends State<PrepositionPane> {
  static const List<_Prep> preps = [
    _Prep('in', 'di dalam', Offset(0, 8), scale: 0.8, behindBox: true),
    _Prep('on', 'di atas (menempel)', Offset(0, -62)),
    _Prep('under', 'di bawah', Offset(0, 66), scale: 0.7),
    _Prep('next to', 'di sebelah', Offset(-92, 14)),
    _Prep('behind', 'di belakang', Offset(26, -34), scale: 0.75, behindBox: true),
    _Prep('in front of', 'di depan', Offset(0, 46), scale: 1.25),
    _Prep('above', 'di atas (tidak menempel)', Offset(0, -100), scale: 0.85),
    _Prep('between', 'di antara', Offset(0, 14)),
    _Prep('near', 'di dekat', Offset(110, 30), scale: 0.9),
    _Prep('around', 'mengelilingi', Offset(0, 0)),
  ];

  int _p = 0;
  bool _quiz = false;
  int _qp = 0, _right = 0, _total = 0;
  int? _picked;
  List<int> _opts = <int>[];
  final math.Random _rnd = math.Random();

  String sentence(_Prep p) => p.word == 'between' ? 'The cat is between the boxes.' : (p.word == 'around' ? 'The cat is running around the box.' : 'The cat is ${p.word} the box.');

  void _newQ() {
    _qp = _rnd.nextInt(preps.length);
    final Set<int> s = <int>{_qp};
    while (s.length < 4) {
      s.add(_rnd.nextInt(preps.length));
    }
    _opts = s.toList()..shuffle(_rnd);
    _picked = null;
    _p = _qp;
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final _Prep p = preps[_quiz ? _qp : _p];
    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [
        ProChip(label: '🐱 Jelajah', selected: !_quiz, color: kEnAccent, onTap: () => setState(() => _quiz = false)),
        const SizedBox(width: 6),
        ProChip(
          label: '❓ Kuis: di mana kucingnya?',
          selected: _quiz,
          color: kEnAccent,
          onTap: () => setState(() {
            _quiz = true;
            _right = 0;
            _total = 0;
            _newQ();
          }),
        ),
        const Spacer(),
        if (_quiz) EnScoreBadge(_right, _total),
      ]),
      const SizedBox(height: 10),
      EnCard(padding: EdgeInsets.zero, child: SizedBox(height: 240, child: FittedBox(child: SizedBox(width: 360, height: 240, child: _PrepStage(prep: p))))),
      const SizedBox(height: 10),
      if (!_quiz) ...[
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (int i = 0; i < preps.length; i++)
            ProChip(
              label: preps[i].word,
              selected: i == _p,
              color: kEnAccent,
              onTap: () {
                setState(() => _p = i);
                EnglishVoice.instance.speak(sentence(preps[i]));
              },
            ),
        ]),
        const SizedBox(height: 10),
        EnCard(
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(sentence(p), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: t.textPrimary)),
                Text('${p.word} = ${p.meaning}', style: TextStyle(color: t.textSecondary)),
                const SizedBox(height: 4),
                Text('Tanya: Where is the cat?  →  It is ${p.word} the box${p.word == 'between' ? 'es' : ''}.', style: TextStyle(fontSize: 13, color: t.textSecondary)),
              ]),
            ),
            EnSpeak(sentence(p), size: 26),
            IconButton(tooltip: 'Salin', icon: const Icon(Icons.copy_rounded), onPressed: () => widget.toBoard('🐱📦 Prepositions of place\n${preps.map((q) => '• ${q.word} = ${q.meaning}').join('\n')}')),
          ]),
        ),
      ] else ...[
        Text('Where is the cat?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: t.textPrimary)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final int o in _opts)
            SizedBox(
              width: 200,
              child: EnOption(
                'It is ${preps[o].word} the box${preps[o].word == 'between' ? 'es' : ''}.',
                fontSize: 15,
                state: _picked == o ? o == _qp : null,
                reveal: _picked != null && o == _qp,
                onTap: _picked != null
                    ? null
                    : () {
                        final bool ok = o == _qp;
                        _feedback(ok);
                        setState(() {
                          _picked = o;
                          _total++;
                          if (ok) _right++;
                        });
                        EnglishVoice.instance.speak(ok ? 'Yes! ${sentence(preps[_qp])}' : 'No. ${sentence(preps[_qp])}');
                      },
              ),
            ),
        ]),
        if (_picked != null) Align(alignment: Alignment.centerRight, child: Padding(padding: const EdgeInsets.only(top: 8), child: FilledButton(onPressed: () => setState(_newQ), child: const Text('Berikutnya')))),
      ],
    ]);
  }
}

class _PrepStage extends StatefulWidget {
  final _Prep prep;
  const _PrepStage({required this.prep});
  @override
  State<_PrepStage> createState() => _PrepStageState();
}

class _PrepStageState extends State<_PrepStage> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  Widget _box({double opacity = 1, bool open = false}) => Opacity(
        opacity: opacity,
        child: Container(
          width: 110,
          height: 80,
          decoration: BoxDecoration(
            color: const Color(0xFFD97706),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFF92400E), width: 3),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 4))],
          ),
          child: Center(child: Text(open ? '' : 'BOX', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF78350F), letterSpacing: 2))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final _Prep p = widget.prep;
    final bool around = p.word == 'around';
    return AnimatedBuilder(animation: around ? _spin : const AlwaysStoppedAnimation<double>(0), builder: (ctx, _) => _stage(p, around));
  }

  Widget _stage(_Prep p, bool around) {
    const Offset c = Offset(180, 130);
    final bool between = p.word == 'between';
    final bool inBox = p.word == 'in';
    Offset pos = p.pos;
    if (around) {
      final double a = _spin.value * math.pi * 2;
      pos = Offset(math.cos(a) * 95, math.sin(a) * 62);
    }
    final Widget cat = AnimatedPositioned(
      duration: around ? Duration.zero : const Duration(milliseconds: 550),
      curve: Curves.easeOutBack,
      left: c.dx + pos.dx - 28,
      top: c.dy + pos.dy - 30,
      child: AnimatedScale(duration: const Duration(milliseconds: 450), scale: p.scale, child: const Text('🐱', style: TextStyle(fontSize: 48))),
    );
    final List<Widget> boxes = between
        ? [
            Positioned(left: c.dx - 160, top: c.dy - 40, child: _box()),
            Positioned(left: c.dx + 50, top: c.dy - 40, child: _box()),
          ]
        : [
            Positioned(left: c.dx - 55, top: c.dy - 40, child: _box(open: inBox)),
          ];
    final bool catBehind = p.behindBox || (around && math.sin(_spin.value * math.pi * 2) < 0);
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xFFE0F2FE), const Color(0xFFE0F2FE), Colors.green.shade200])),
        ),
      ),
      Positioned(left: 0, right: 0, top: c.dy + 40, child: Container(height: 2, color: Colors.green.shade700)),
      if (catBehind) cat,
      ...boxes,
      if (inBox)
        // dinding depan kotak terbuka: kucing tampak menyembul dari dalam
        Positioned(left: c.dx - 55, top: c.dy - 12, child: Container(width: 110, height: 52, decoration: BoxDecoration(color: const Color(0xFFB45309), borderRadius: const BorderRadius.vertical(bottom: Radius.circular(6)), border: Border.all(color: const Color(0xFF92400E), width: 3)))),
      if (!catBehind) cat,
    ]);
  }
}

// ============================================================================
// 5. PERBANDINGAN (comparative & superlative)
// ============================================================================
class _CompSet {
  final String adj, meaning;
  final List<(String, String, double)> items; // (emoji, nama, nilai) — urut dari paling …
  final String unit;
  const _CompSet(this.adj, this.meaning, this.items, this.unit);
}

class ComparisonPane extends StatefulWidget {
  final EnToBoard toBoard;
  const ComparisonPane({super.key, required this.toBoard});
  @override
  State<ComparisonPane> createState() => _ComparisonPaneState();
}

class _ComparisonPaneState extends State<ComparisonPane> {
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

  int _s = 0;
  final TextEditingController _adj = TextEditingController(text: 'interesting');

  @override
  void dispose() {
    _adj.dispose();
    super.dispose();
  }

  static String _the(String n) => RegExp(r'^[A-Z]').hasMatch(n) || n.startsWith('the ') ? n : 'the $n';
  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final _CompSet cs = sets[_s];
    final EnComparison cmp = EnglishMorph.compare(cs.adj);
    final List<(String, String, double)> it = cs.items;
    // "cheap": nilai kecil = paling murah, jadi skala batang dibalik
    final bool inverse = cs.adj == 'cheap';
    final double maxV = it.map((e) => e.$3).reduce(math.max);
    final List<String> lines = [
      '${_cap(_the(it[0].$2))} is ${cmp.comparative} than ${_the(it[1].$2)}.',
      '${_cap(_the(it[1].$2))} is ${cmp.comparative} than ${_the(it[2].$2)}.',
      '${_cap(_the(it[0].$2))} is ${cmp.superlative} of the three.',
      '${_cap(_the(it[2].$2))} is not as ${cs.adj} as ${_the(it[1].$2)}.',
    ];
    final EnComparison custom = EnglishMorph.compare(_adj.text.isEmpty ? 'big' : _adj.text);
    return ListView(padding: const EdgeInsets.all(14), children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (int i = 0; i < sets.length; i++) ProChip(label: sets[i].adj, selected: i == _s, color: kEnAccent, onTap: () => setState(() => _s = i)),
      ]),
      const SizedBox(height: 10),
      EnCard(
        child: SizedBox(
          height: 210,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (int i = 0; i < it.length; i++)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text(i == 0 ? cmp.superlative.replaceFirst('the ', '').toUpperCase() : (i == 1 ? cmp.comparative.toUpperCase() : cs.adj.toUpperCase()), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: i == 0 ? _cAux : t.textSecondary)),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<double>(
                    key: ValueKey<String>('${cs.adj}_$i'),
                    tween: Tween<double>(begin: 0, end: inverse ? (1 - i * 0.3) : math.max(0.08, math.sqrt(it[i].$3 / maxV))),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (ctx, k, _) => Container(
                      width: 56,
                      height: 110 * k,
                      decoration: BoxDecoration(color: [_cAux, kEnAccent, _cSubj][i].withOpacity(0.75), borderRadius: const BorderRadius.vertical(top: Radius.circular(8))),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(it[i].$1, style: const TextStyle(fontSize: 34)),
                  Text('${it[i].$2} · ${it[i].$3 % 1 == 0 ? it[i].$3.toInt() : it[i].$3} ${cs.unit}', style: TextStyle(fontSize: 11.5, color: t.textSecondary)),
                ]),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      EnCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('${cmp.positive} → ${cmp.comparative} → ${cmp.superlative}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: kEnAccent)),
            const SizedBox(width: 8),
            Expanded(child: Text('(${cs.meaning})', style: TextStyle(color: t.textSecondary))),
            EnSpeak('${cmp.positive}, ${cmp.comparative}, ${cmp.superlative}', size: 24),
            IconButton(tooltip: 'Salin', icon: const Icon(Icons.copy_rounded), onPressed: () => widget.toBoard('${cmp.positive} → ${cmp.comparative} → ${cmp.superlative}\n${lines.join('\n')}')),
          ]),
          Text('Aturan: ${cmp.rule}', style: TextStyle(color: t.textSecondary)),
          const Divider(height: 18),
          for (final String l in lines)
            Row(children: [
              Expanded(child: Text(l, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: t.textPrimary))),
              EnSpeak(l, size: 18),
            ]),
        ]),
      ),
      const SizedBox(height: 10),
      EnCard(
        child: Row(children: [
          Expanded(child: TextField(controller: _adj, decoration: const InputDecoration(labelText: 'Coba kata sifat lain', isDense: true, border: OutlineInputBorder()), onChanged: (_) => setState(() {}))),
          const SizedBox(width: 10),
          Expanded(child: Text('${custom.comparative} · ${custom.superlative}\n${custom.rule}', style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary))),
          EnSpeak('${custom.positive}, ${custom.comparative}, ${custom.superlative}'),
        ]),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final String a in const ['small', 'big', 'happy', 'busy', 'careful', 'famous', 'good', 'bad', 'far', 'nice', 'thin', 'modern', 'quiet'])
          ActionChip(label: Text(a), onPressed: () => setState(() => _adj.text = a)),
      ]),
    ]);
  }
}
