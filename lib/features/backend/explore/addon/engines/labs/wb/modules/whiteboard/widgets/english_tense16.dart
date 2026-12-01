// ============================================================================
// LAB BAHASA INGGRIS — 16 TENSES (+ going to)
// Garis waktu beranimasi, rumus + / − / ?, pembuat kalimat dinamis,
// kata keterangan waktu, dan latihan. Tanpa setState.
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../utils/english/english_grammar.dart';
import '../../../utils/english/english_voice.dart';
import 'english_fx.dart';
import 'english_fx_quiz.dart';

class EnTense16Pane extends StatefulWidget {
  final VoidCallback? onBack;
  final ValueChanged<String>? toBoard;
  final String? initialTense;
  const EnTense16Pane({super.key, this.onBack, this.toBoard, this.initialTense});
  @override
  State<EnTense16Pane> createState() => _EnTense16PaneState();
}

class _EnTense16PaneState extends State<EnTense16Pane> with SingleTickerProviderStateMixin {
  static const List<String> groups = ['Present', 'Past', 'Future', 'Past Future', 'Tambahan'];
  static const Map<String, String> objects = {
    'study': 'English',
    'play': 'football',
    'watch': 'a movie',
    'visit': 'my grandma',
    'cook': 'fried rice',
    'clean': 'the room',
    'help': 'my mother',
    'plant': 'a tree',
    'stop': 'the car',
    'write': 'a letter',
    'read': 'a book',
    'eat': 'breakfast',
    'drink': 'milk',
    'go': 'to school',
    'do': 'my homework',
    'have': 'lunch',
    'make': 'a cake',
    'take': 'a photo',
    'buy': 'a new bag',
    'build': 'a sandcastle',
    'see': 'a rainbow',
    'speak': 'English',
    'swim': 'in the pool',
    'run': 'in the park',
    'teach': 'math',
    'send': 'a message',
  };

  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..repeat();
  final ValueNotifier<int> _group = ValueNotifier<int>(0);
  late final ValueNotifier<String> _tense = ValueNotifier<String>(widget.initialTense ?? 'simple_present');
  final ValueNotifier<int> _subject = ValueNotifier<int>(3);
  final ValueNotifier<int> _verb = ValueNotifier<int>(11);
  final ValueNotifier<EnForm> _form = ValueNotifier<EnForm>(EnForm.positive);
  final ValueNotifier<String> _signal = ValueNotifier<String>('');
  final ValueNotifier<List<EnFxQ>?> _quiz = ValueNotifier<List<EnFxQ>?>(null);
  final ValueNotifier<int> _tenseI = ValueNotifier<int>(0); // posisi tense di kelompoknya (untuk deretan)
  final ValueNotifier<int> _formI = ValueNotifier<int>(0);
  late final Listenable _sentenceDeps = Listenable.merge([_tense, _subject, _verb, _form, _signal]);

  List<EnTense> _of(int g) => [
    for (final EnTense t in EnglishGrammar.tenses)
      if (EnglishGrammar.groupOf(t.id) == groups[g]) t,
  ];

  @override
  void initState() {
    super.initState();
    _group.value = math.max(0, groups.indexOf(EnglishGrammar.groupOf(_tense.value)));
    for (final Listenable l in [_group, _tense, _form]) {
      l.addListener(_syncIdx);
    }
    _syncIdx();
  }

  @override
  void dispose() {
    _anim.dispose();
    for (final ValueNotifier<Object?> n in [_group, _tense, _subject, _verb, _form, _signal, _quiz, _tenseI, _formI]) {
      n.dispose();
    }
    super.dispose();
  }

  void _syncIdx() {
    _tenseI.value = _of(_group.value).indexWhere((t) => t.id == _tense.value);
    _formI.value = _form.value.index;
  }

  void _pickTense(String id) {
    _tense.value = id;
    _signal.value = '';
    _anim
      ..value = 0
      ..repeat();
  }

  String _sentence() {
    final EnVerb v = EnglishGrammar.verbs[_verb.value];
    String s = EnglishGrammar.build(_tense.value, EnglishGrammar.subjects[_subject.value], v, objects[v.base] ?? '', _form.value);
    final String sig = _signal.value;
    if (sig.isNotEmpty && s.length > 1) {
      final String end = s.substring(s.length - 1);
      s = '${s.substring(0, s.length - 1)} $sig$end';
    }
    return s;
  }

  // ------------------------------------------------------------------ latihan
  void _startQuiz() {
    final math.Random r = math.Random();
    final List<EnTense> all = EnglishGrammar.tenses.where((EnTense t) => t.id != 'going_to').toList();
    final List<EnFxQ> qs = <EnFxQ>[];
    final List<EnTense> pick = [...all]..shuffle(r);
    for (int i = 0; i < 10; i++) {
      final EnTense t = pick[i % pick.length];
      final EnSubject su = EnglishGrammar.subjects[r.nextInt(EnglishGrammar.subjects.length)];
      final EnVerb v = EnglishGrammar.verbs[r.nextInt(EnglishGrammar.verbs.length)];
      final EnForm form = i % 3 == 2 ? EnForm.negative : (i % 4 == 3 ? EnForm.question : EnForm.positive);
      final String s = EnglishGrammar.build(t.id, su, v, objects[v.base] ?? '', form);
      // pengecoh: utamakan tense yang mirip (kelompok sama) agar menantang
      final List<EnTense> near = all.where((EnTense o) => o.id != t.id && EnglishGrammar.groupOf(o.id) == EnglishGrammar.groupOf(t.id)).toList()..shuffle(r);
      final List<EnTense> far = all.where((EnTense o) => o.id != t.id && !near.contains(o)).toList()..shuffle(r);
      final List<String> opts = <String>[
        t.name,
        ...[...near.take(2), ...far].take(3).map((EnTense o) => o.name),
      ]..shuffle(r);
      if (i.isEven) {
        qs.add(EnFxQ(prompt: s, hint: 'Kalimat di atas memakai tense apa?', options: opts, answer: opts.indexOf(t.name), explain: '${t.name}: ${t.formulaPos}. ${t.use}', speak: s));
      } else {
        // pilih kalimat yang benar untuk tense tertentu
        final List<EnTense> others = [...near.take(2), ...far].take(3).toList();
        final List<String> sentences = <String>[s, for (final EnTense o in others) EnglishGrammar.build(o.id, su, v, objects[v.base] ?? '', form)];
        final List<String> uniq = sentences.toSet().toList();
        if (uniq.length < 4) {
          qs.add(EnFxQ(prompt: s, hint: 'Kalimat di atas memakai tense apa?', options: opts, answer: opts.indexOf(t.name), explain: '${t.name}: ${t.formulaPos}. ${t.use}', speak: s));
          continue;
        }
        uniq.shuffle(r);
        qs.add(EnFxQ(prompt: 'Kalimat mana yang memakai ${t.name}?', hint: t.formulaPos, options: uniq, answer: uniq.indexOf(s), explain: '${t.name} → ${t.formulaPos}', speak: s));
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
            title: 'Latihan · 16 Tenses',
            onBack: () => _quiz.value = null,
            body: EnFxQuiz(title: 'Latihan · 16 Tenses', questions: quiz, onExit: () => _quiz.value = null, onRestart: _startQuiz),
          );
        }
        return ValueListenableBuilder<String>(
          valueListenable: _tense,
          builder: (_, id, __) => EnFxStage(
            title: EnglishGrammar.tense(id).name,
            onBack: widget.onBack,
            sheet: _sheet,
            sheetTitle: 'Subjek & kata kerja',
            controls: [
              EnFxGroupBar(
                items: groups,
                value: _group,
                onChanged: (g) {
                  _group.value = g;
                  _pickTense(_of(g).first.id);
                },
              ),
              ValueListenableBuilder<int>(
                valueListenable: _group,
                builder: (_, g, __) => EnFxStrip(items: [for (final EnTense t in _of(g)) t.name], selected: _tenseI, onTap: (i) => _pickTense(_of(_group.value)[i].id)),
              ),
              EnFxGroupBar(items: const ['+  Positif', '−  Negatif', '?  Tanya'], value: _formI, onChanged: (i) => _form.value = EnForm.values[i]),
            ],
            body: LayoutBuilder(
              builder: (_, box) {
                final bool wide = box.maxWidth >= 900;
                final List<Widget> a = [_timeline(wide ? 240 : 200), const SizedBox(height: 12), _sentenceCard(), const SizedBox(height: 12), _formulas()];
                final List<Widget> b = [_info()];
                if (wide) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: ListView(padding: const EdgeInsets.only(bottom: 16), children: a),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 4,
                          child: ListView(padding: const EdgeInsets.only(bottom: 16), children: b),
                        ),
                      ],
                    ),
                  );
                }
                return ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 16), children: [...a, const SizedBox(height: 12), ...b]);
              },
            ),
            bottom: EnFxBottomBar(
              children: [
                EnFxIconBtn(Icons.chevron_left_rounded, tooltip: 'Tense sebelumnya', size: 44, onTap: () => _step(-1)),
                EnFxIconBtn(Icons.chevron_right_rounded, tooltip: 'Tense berikutnya', size: 44, onTap: () => _step(1)),
                Expanded(
                  child: EnFxButton(
                    'Subjek & kata kerja',
                    icon: Icons.edit_rounded,
                    expand: true,
                    onTap: () => EnFxSheet.show(context, title: 'Subjek & kata kerja', builder: _sheet),
                  ),
                ),
                Expanded(
                  child: EnFxButton('Latihan', icon: Icons.bolt_rounded, primary: true, expand: true, onTap: _startQuiz),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Pindah ke tense sebelum/berikutnya (urut 16 tenses + going to).
  void _step(int d) {
    final List<EnTense> all = EnglishGrammar.tenses;
    final int i = all.indexWhere((t) => t.id == _tense.value);
    final EnTense n = all[(i + d + all.length) % all.length];
    _group.value = math.max(0, groups.indexOf(EnglishGrammar.groupOf(n.id)));
    _pickTense(n.id);
  }

  /// Bottom sheet: subjek & kata kerja (jarang diganti). Kelompok, tense,
  /// dan bentuk kalimat selalu tampil di atas.
  Widget _sheet(BuildContext context) => _builderControls();

  Widget _timeline(double h) {
    return ValueListenableBuilder<String>(
      valueListenable: _tense,
      builder: (_, id, __) => RepaintBoundary(
        child: Container(
          height: h,
          decoration: BoxDecoration(
            color: EnFx.stage,
            borderRadius: BorderRadius.circular(18),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: EnFxDots(EnFx.dots)),
              CustomPaint(painter: _Timeline16(EnglishGrammar.tense(id), _anim, EnFx.dark)),
              Positioned(left: 10, top: 10, child: EnFxTag('${EnglishGrammar.groupOf(id)} · ${_of(_group.value).indexWhere((t) => t.id == id) + 1}/${_of(_group.value).length}')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _info() {
    return ValueListenableBuilder<String>(
      valueListenable: _tense,
      builder: (_, id, __) {
        final EnTense t = EnglishGrammar.tense(id);
        return EnFxPanel(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.name, style: EnFx.h(16)),
              const SizedBox(height: 2),
              Text(
                t.nameId,
                style: EnFx.t(12, color: EnFx.cyanInk, w: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Text(t.use, style: EnFx.t(12.5, color: EnFx.body, height: 1.5)),
              const SizedBox(height: 10),
              Text('Kata keterangan waktu', style: EnFx.t(11)),
              const SizedBox(height: 6),
              ValueListenableBuilder<String>(
                valueListenable: _signal,
                builder: (_, sig, __) => Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final String s in t.signals) EnFxChip(s, mono: true, selected: s == sig, onTap: () => _signal.value = s == sig ? '' : s),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _formulas() {
    return ValueListenableBuilder<String>(
      valueListenable: _tense,
      builder: (_, id, __) {
        final EnTense t = EnglishGrammar.tense(id);
        Widget row(String sign, String f, Color c) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(sign, style: EnFx.mono(13, c, weight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(f, style: EnFx.mono(12.5, EnFx.ink)),
                ),
              ),
            ],
          ),
        );
        return EnFxPanel(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EnFxLabel('Rumus'),
              row('+', t.formulaPos, EnFx.good),
              row('−', t.formulaNeg, EnFx.bad),
              row('?', t.formulaQ, EnFx.cyanInk),
            ],
          ),
        );
      },
    );
  }

  Widget _builderControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EnFxSheetSection(
          'Subjek',
          child: ValueListenableBuilder<int>(
            valueListenable: _subject,
            builder: (_, s, __) => Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (int i = 0; i < EnglishGrammar.subjects.length; i++) EnFxChip(EnglishGrammar.subjects[i].word, selected: i == s, onTap: () => _subject.value = i),
              ],
            ),
          ),
        ),
        EnFxSheetSection(
          'Kata kerja',
          child: ValueListenableBuilder<int>(
            valueListenable: _verb,
            builder: (_, v, __) => Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (int i = 0; i < EnglishGrammar.verbs.length; i++) EnFxChip(EnglishGrammar.verbs[i].base, mono: true, selected: i == v, onTap: () => _verb.value = i),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sentenceCard() {
    return ListenableBuilder(
      listenable: _sentenceDeps,
      builder: (_, __) {
        final String s = _sentence();
        final EnVerb v = EnglishGrammar.verbs[_verb.value];
        return EnFxPanel(
          active: true,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      s,
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: EnFx.ink, height: 1.35),
                    ),
                  ),
                  const SizedBox(width: 8),
                  EnFxSpeakButton(s, size: 40),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: Text('${v.base} = ${v.id} · V2 ${v.past} · V3 ${v.pp}', style: EnFx.mono(10.5, EnFx.sub))),
                  if (widget.toBoard != null)
                    InkWell(
                      onTap: () => widget.toBoard!(s),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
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
}

// ============================================================================
// GARIS WAKTU BERANIMASI
// ============================================================================
class _Timeline16 extends CustomPainter {
  final EnTense t;
  final Animation<double> a;
  final bool dark;
  _Timeline16(this.t, this.a, this.dark) : super(repaint: a);

  final Map<String, TextPainter> _tp = <String, TextPainter>{};
  void _text(Canvas c, String s, Offset at, Color col, double size, {bool bold = false, bool mono = false}) {
    final TextPainter tp = _tp['$s|$size|$bold|${col.value}'] ??= (TextPainter(
      text: TextSpan(
        text: s,
        style: mono ? EnFx.mono(size, col) : TextStyle(fontSize: size, color: col, fontWeight: bold ? FontWeight.w600 : FontWeight.w400),
      ),
      textDirection: TextDirection.ltr,
    )..layout());
    tp.paint(c, at - Offset(tp.width / 2, 0));
  }

  String get _refLabel {
    if (t.id.startsWith('past_future')) return 'sudut pandang (dulu)';
    if (t.id.startsWith('past_perfect')) return 'kejadian lain';
    if (t.id.startsWith('future_perfect')) return 'batas waktu';
    if (t.id == 'going_to') return 'rencana sekarang';
    return 'acuan';
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double k = a.value;
    final double w = size.width, h = size.height;
    final double y = h * 0.58, x0 = 28, x1 = w - 28;
    double X(double v) => x0 + (v + 3) / 6 * (x1 - x0);
    final Color sub = EnFx.sub, ink = EnFx.ink;
    final Color cy = dark ? EnFx.cyan : const Color(0xFF0891B2);
    const Color amber = Color(0xFFF59E0B);

    // sumbu + zona
    canvas.drawRect(Rect.fromLTRB(x0, y - 0.75, x1, y + 0.75), Paint()..color = sub.withOpacity(0.6));
    final Path arrow = Path()
      ..moveTo(x1 + 6, y)
      ..lineTo(x1 - 4, y - 5)
      ..lineTo(x1 - 4, y + 5)
      ..close();
    canvas.drawPath(arrow, Paint()..color = sub.withOpacity(0.6));
    for (int i = -3; i <= 3; i++) {
      canvas.drawLine(
        Offset(X(i.toDouble()), y - 4),
        Offset(X(i.toDouble()), y + 4),
        Paint()
          ..color = sub.withOpacity(0.35)
          ..strokeWidth = 1,
      );
    }
    _text(canvas, 'LAMPAU', Offset(X(-2), y + 14), sub, 10, mono: true);
    _text(canvas, 'MASA DEPAN', Offset(X(2), y + 14), sub, 10, mono: true);
    // NOW
    final double nx = X(0);
    canvas.drawLine(
      Offset(nx, y - 44),
      Offset(nx, y + 8),
      Paint()
        ..color = amber
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(Offset(nx, y), 4, Paint()..color = amber);
    _text(canvas, 'SEKARANG', Offset(nx, y - 60), amber, 10, mono: true);

    // acuan
    if (t.ref != null) {
      final double rx = X(t.ref!);
      final Paint dash = Paint()
        ..color = EnFx.indigo
        ..strokeWidth = 1.4;
      for (double yy = y - 50; yy < y + 6; yy += 7) {
        canvas.drawLine(Offset(rx, yy), Offset(rx, yy + 4), dash);
      }
      canvas.drawCircle(Offset(rx, y), 5, Paint()..color = EnFx.indigo);
      _text(canvas, _refLabel, Offset(rx, y + 28), dark ? EnFx.indigoInk : const Color(0xFF4338CA), 10.5, bold: true);
    }

    // kejadian
    final double grow = Curves.easeOutCubic.transform((k * 1.6).clamp(0.0, 1.0));
    final double sx = X(t.start), ex = X(t.end);
    if ((t.end - t.start).abs() < 0.01) {
      // titik — berdenyut
      final double pulse = 0.5 + 0.5 * math.sin(k * 2 * math.pi);
      canvas.drawCircle(Offset(sx, y), 16 + 6 * pulse, Paint()..color = cy.withOpacity(0.12 * grow));
      canvas.drawCircle(Offset(sx, y), 8 * grow, Paint()..color = cy);
      canvas.drawCircle(
        Offset(sx, y),
        8 * grow,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white.withOpacity(0.7),
      );
      _text(canvas, 'kejadian', Offset(sx, y - 34), ink, 11, bold: true);
    } else {
      final double gx = sx + (ex - sx) * grow;
      if (t.progressive) {
        // gelombang mengalir = sedang berlangsung
        final Path wave = Path();
        final double amp = 7, len = 18;
        for (double x = sx; x <= gx; x += 2) {
          final double yy = y - 16 + math.sin((x - sx) / len * 2 * math.pi - k * 2 * math.pi * 2) * amp;
          if (x == sx) {
            wave.moveTo(x, yy);
          } else {
            wave.lineTo(x, yy);
          }
        }
        canvas.drawPath(
          wave,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round
            ..shader = EnFx.grad.createShader(Rect.fromLTRB(sx, y - 30, math.max(gx, sx + 1), y)),
        );
        _text(canvas, 'sedang berlangsung', Offset((sx + ex) / 2, y - 46), ink, 11, bold: true);
      } else {
        _text(canvas, t.id == 'simple_present' ? 'kebiasaan / fakta' : 'kejadian', Offset((sx + ex) / 2, y - 46), ink, 11, bold: true);
      }
      final RRect bar = RRect.fromRectAndRadius(Rect.fromLTRB(sx, y - 5, math.max(gx, sx + 2), y + 5), const Radius.circular(5));
      canvas.drawRRect(bar, Paint()..shader = EnFx.grad.createShader(bar.outerRect));
      if (t.id == 'simple_present') {
        // pengulangan
        for (int i = 0; i < 7; i++) {
          final double px = sx + (ex - sx) * (i + 0.5) / 7;
          if (px > gx) break;
          canvas.drawCircle(Offset(px, y - 18), 3.4, Paint()..color = cy.withOpacity(0.85));
        }
      }
      canvas.drawCircle(Offset(sx, y), 5, Paint()..color = EnFx.indigo);
      if (grow > 0.98) canvas.drawCircle(Offset(ex, y), 5, Paint()..color = cy);
    }

    // panah perfect: kejadian → acuan / sekarang
    final bool perfect = t.id.contains('perfect');
    if (perfect && grow > 0.6) {
      final double target = t.ref != null ? X(t.ref!) : nx;
      final double from = (t.end - t.start).abs() < 0.01 ? sx : ex;
      if ((target - from).abs() > 6) {
        final double kk = ((grow - 0.6) / 0.4).clamp(0.0, 1.0);
        final double tx = from + (target - from) * kk;
        final Path arc = Path()
          ..moveTo(from, y - 10)
          ..quadraticBezierTo((from + tx) / 2, y - 40, tx, y - 10);
        canvas.drawPath(
          arc,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = cy.withOpacity(0.8),
        );
        if (kk >= 1) {
          final double dir = target > from ? 1 : -1;
          final Path head = Path()
            ..moveTo(tx, y - 10)
            ..lineTo(tx - 7 * dir, y - 15)
            ..lineTo(tx - 3 * dir, y - 18)
            ..close();
          canvas.drawPath(head, Paint()..color = cy);
        }
      }
    }
    // kursor pindai
    final double scan = x0 + (x1 - x0) * k;
    canvas.drawRect(Rect.fromLTRB(scan - 18, 0, scan, h), Paint()..shader = LinearGradient(colors: [cy.withOpacity(0), cy.withOpacity(dark ? 0.06 : 0.05)]).createShader(Rect.fromLTRB(scan - 18, 0, scan, h)));
  }

  @override
  bool shouldRepaint(covariant _Timeline16 o) => o.t != t || o.dark != dark;
}
