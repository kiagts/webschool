// ============================================================================
// LAB BAHASA INGGRIS — SUSUN KALIMAT & AKTIF → PASIF (gaya HUD, tanpa setState)
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../utils/english/english_grammar.dart';
import '../../../utils/english/english_lab_data.dart';
import '../../../utils/english/english_voice.dart';
import 'english_fx.dart';

// ============================================================================
// SUSUN KALIMAT
// ============================================================================
class _BState {
  final int item;
  final List<int> bank, answer;
  final bool? ok;
  const _BState(this.item, this.bank, this.answer, [this.ok]);
}

class EnBuilderPane extends StatefulWidget {
  final VoidCallback? onBack;
  const EnBuilderPane({super.key, this.onBack});
  @override
  State<EnBuilderPane> createState() => _EnBuilderPaneState();
}

class _EnBuilderPaneState extends State<EnBuilderPane> {
  final math.Random _rnd = math.Random();
  late final ValueNotifier<_BState> _s = ValueNotifier<_BState>(_fresh(0));
  final ValueNotifier<(int, int)> _score = ValueNotifier<(int, int)>((0, 0));

  EnBuildItem get it => EnglishLabData.builder[_s.value.item];

  @override
  void dispose() {
    _s.dispose();
    _score.dispose();
    super.dispose();
  }

  _BState _fresh(int i) {
    final int k = i % EnglishLabData.builder.length;
    final EnBuildItem b = EnglishLabData.builder[k];
    List<int> bank = List<int>.generate(b.tiles.length, (j) => j)..shuffle(_rnd);
    if (bank.length > 1 && bank.map((j) => b.tiles[j]).join(' ') == b.tiles.join(' ')) bank = bank.reversed.toList();
    return _BState(k, bank, const <int>[]);
  }

  void _toAnswer(int w, {int? at}) {
    final _BState s = _s.value;
    final List<int> bank = [...s.bank]..remove(w);
    final List<int> ans = [...s.answer]..remove(w);
    ans.insert((at ?? ans.length).clamp(0, ans.length), w);
    HapticFeedback.selectionClick();
    _s.value = _BState(s.item, bank, ans);
  }

  void _toBank(int w) {
    final _BState s = _s.value;
    _s.value = _BState(s.item, [...s.bank, w], [...s.answer]..remove(w));
  }

  void _check() {
    final _BState s = _s.value;
    final String got = EnglishGrammar.norm(s.answer.map((k) => it.tiles[k]).join(' '));
    final bool ok = got == EnglishGrammar.norm(it.sentence) || it.alsoAccept.any((a) => EnglishGrammar.norm(a) == got);
    ok ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    _s.value = _BState(s.item, s.bank, s.answer, ok);
    _score.value = (_score.value.$1 + (ok ? 1 : 0), _score.value.$2 + 1);
    if (ok) EnglishVoice.instance.speak(it.sentence);
  }

  Widget _tile(int w, bool inAnswer) {
    final Widget chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: inAnswer ? EnFx.cyan.withOpacity(0.14) : EnFx.surface2,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        it.tiles[w],
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: EnFx.ink),
      ),
    );
    return Draggable<int>(
      data: w,
      feedback: Material(
        color: Colors.transparent,
        child: Opacity(opacity: 0.9, child: chip),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: chip),
      child: GestureDetector(onTap: () => inAnswer ? _toBank(w) : _toAnswer(w), child: chip),
    );
  }

  @override
  Widget build(BuildContext context) => EnFxStage(title: 'Susun kalimat', onBack: widget.onBack, sheetTitle: 'Suara', sheet: (_) => const SizedBox.shrink(), body: _content(context));

  Widget _content(BuildContext context) {
    return ValueListenableBuilder<_BState>(
      valueListenable: _s,
      builder: (_, s, __) => ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          Row(
            children: [
              EnFxTag(it.topic),
              const SizedBox(width: 8),
              Text('Soal ${s.item + 1} / ${EnglishLabData.builder.length}', style: EnFx.t(12)),
              const Spacer(),
              ValueListenableBuilder<(int, int)>(
                valueListenable: _score,
                builder: (_, sc, __) => EnFxTag('${sc.$1}/${sc.$2}', color: EnFx.indigoInk),
              ),
            ],
          ),
          const SizedBox(height: 12),
          EnFxPanel(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Susun kata menjadi kalimat yang benar — seret atau ketuk kartu kata', style: EnFx.t(12)),
                const SizedBox(height: 6),
                Text(it.hintId, style: EnFx.h(16)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          DragTarget<int>(
            onWillAcceptWithDetails: (_) => true,
            onAcceptWithDetails: (d) => _toAnswer(d.data),
            builder: (_, cand, __) {
              final Color bd = s.ok == null ? EnFx.cyan.withOpacity(cand.isNotEmpty ? 0.8 : 0.4) : (s.ok! ? EnFx.good : EnFx.bad);
              return AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                constraints: const BoxConstraints(minHeight: 84),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: s.ok == null ? (cand.isNotEmpty ? EnFx.selFill : EnFx.surface) : bd.withOpacity(EnFx.dark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (s.answer.isEmpty) Text('Jatuhkan kata di sini…', style: EnFx.t(13)),
                    for (int k = 0; k < s.answer.length; k++)
                      DragTarget<int>(
                        onWillAcceptWithDetails: (d) => d.data != s.answer[k],
                        onAcceptWithDetails: (d) => _toAnswer(d.data, at: k),
                        builder: (_, cd, __) => Container(
                          decoration: BoxDecoration(),
                          child: _tile(s.answer[k], true),
                        ),
                      ),
                    if (s.answer.isNotEmpty) Text(it.end, style: EnFx.h(18)),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          DragTarget<int>(
            onWillAcceptWithDetails: (d) => s.answer.contains(d.data),
            onAcceptWithDetails: (d) => _toBank(d.data),
            builder: (_, __, ___) => Wrap(spacing: 8, runSpacing: 8, children: [for (final int w in s.bank) _tile(w, false)]),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: EnFxButton('Periksa', icon: Icons.check_rounded, primary: true, expand: true, onTap: s.answer.isEmpty ? null : _check),
              ),
              const SizedBox(width: 8),
              EnFxIconBtn(Icons.restart_alt_rounded, tooltip: 'Acak ulang', size: 44, onTap: () => _s.value = _fresh(s.item)),
              const SizedBox(width: 6),
              EnFxIconBtn(Icons.volume_up_rounded, tooltip: 'Dengar jawaban', size: 44, onTap: () => EnglishVoice.instance.speak(it.sentence)),
              const SizedBox(width: 6),
              EnFxIconBtn(Icons.arrow_forward_rounded, tooltip: 'Soal berikutnya', size: 44, onTap: () => _s.value = _fresh(s.item + 1)),
            ],
          ),
          if (s.ok != null) ...[
            const SizedBox(height: 12),
            EnFxPanel(
              padding: const EdgeInsets.all(12),
              color: (s.ok! ? EnFx.good : EnFx.bad).withOpacity(0.08),
              child: Row(
                children: [
                  Icon(s.ok! ? Icons.check_circle_rounded : Icons.info_rounded, color: s.ok! ? EnFx.good : EnFx.bad, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.ok! ? 'Benar! ${it.sentence}' : 'Belum tepat. Coba lagi, atau ketuk ikon suara untuk mendengar jawabannya.',
                      style: EnFx.t(13, color: EnFx.ink, w: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// AKTIF → PASIF
// ============================================================================
class EnPassivePane extends StatefulWidget {
  final VoidCallback? onBack;
  const EnPassivePane({super.key, this.onBack});
  @override
  State<EnPassivePane> createState() => _EnPassivePaneState();
}

class _EnPassivePaneState extends State<EnPassivePane> {
  static const List<String> _gTenses = ['simple_present', 'present_continuous', 'present_perfect', 'simple_past', 'past_continuous', 'past_perfect', 'simple_future', 'going_to', 'future_perfect', 'past_future', 'past_future_perfect'];
  final ValueNotifier<int> _i = ValueNotifier<int>(0);
  final ValueNotifier<int> _step = ValueNotifier<int>(0);
  final ValueNotifier<double?> _score = ValueNotifier<double?>(null);
  final TextEditingController _try = TextEditingController();
  // pembuat kalimat
  final ValueNotifier<int> _gTense = ValueNotifier<int>(0);
  final ValueNotifier<int> _gVerb = ValueNotifier<int>(9);
  final ValueNotifier<bool> _gPlural = ValueNotifier<bool>(false);
  final TextEditingController _gObj = TextEditingController(text: 'a letter');
  final TextEditingController _gAgent = TextEditingController(text: 'Rina');

  EnPassiveItem get it => EnglishLabData.passives[_i.value];

  @override
  void dispose() {
    for (final ChangeNotifier n in [_i, _step, _score, _try, _gTense, _gVerb, _gPlural, _gObj, _gAgent]) {
      n.dispose();
    }
    super.dispose();
  }

  void _nextItem() {
    _i.value = (_i.value + 1) % EnglishLabData.passives.length;
    _step.value = 0;
    _try.clear();
    _score.value = null;
  }

  @override
  Widget build(BuildContext context) => EnFxStage(title: 'Aktif → Pasif', onBack: widget.onBack, sheetTitle: 'Suara', sheet: (_) => const SizedBox.shrink(), body: _content(context));

  Widget _content(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        ListenableBuilder(listenable: Listenable.merge([_i, _step, _score]), builder: (_, __) => _practice()),
        const SizedBox(height: 20),
        _generator(),
      ],
    );
  }

  Widget _practice() {
    final List<String> steps = [
      'Kalimat aktif: ${it.active}',
      'Temukan OBJEK kalimat aktif, jadikan SUBJEK kalimat pasif.',
      'Pilih "be" sesuai tense & subjek baru, lalu kata kerja bentuk ke-3 (V3).',
      'Pelaku ditaruh setelah "by …" (boleh dihilangkan bila tidak penting).',
      'Kalimat pasif: ${it.passive}',
    ];
    final double? sc = _score.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            EnFxTag('Soal ${_i.value + 1} / ${EnglishLabData.passives.length}'),
            const SizedBox(width: 6),
            EnFxTag(EnglishGrammar.tense(it.tenseId).name, color: EnFx.indigoInk),
            const Spacer(),
            EnFxIconBtn(Icons.arrow_forward_rounded, tooltip: 'Soal berikutnya', size: 36, onTap: _nextItem),
          ],
        ),
        const SizedBox(height: 10),
        EnFxPanel(
          active: true,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(child: Text(it.active, style: EnFx.h(17))),
              EnFxSpeakButton(it.active, size: 36),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _field(_try, 'Tulis kalimat pasifnya…'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: EnFxButton('Periksa', icon: Icons.check_rounded, primary: true, expand: true, onTap: () => _score.value = EnglishGrammar.similarity(_try.text, it.passive)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: EnFxButton(_step.value == 0 ? 'Tunjukkan langkah' : 'Langkah berikutnya', icon: Icons.lightbulb_outline_rounded, expand: true, onTap: () => _step.value = math.min(_step.value + 1, steps.length - 1)),
            ),
          ],
        ),
        if (sc != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                EnFxTag('${(sc * 100).round()}%', color: sc >= 0.97 ? EnFx.good : (sc >= 0.75 ? const Color(0xFFF59E0B) : EnFx.bad)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sc >= 0.97 ? 'Tepat sekali!' : (sc >= 0.75 ? 'Hampir benar — periksa "be" dan V3.' : 'Belum tepat. Lihat langkah-langkahnya.'),
                    style: EnFx.t(12.5, color: EnFx.ink, w: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        for (int k = 0; k <= _step.value; k++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: EnFxPanel(
              padding: const EdgeInsets.all(10),
              color: k == steps.length - 1 ? EnFx.good.withOpacity(0.08) : null,
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(gradient: EnFx.grad, borderRadius: BorderRadius.circular(7)),
                    child: Text('${k + 1}', style: EnFx.mono(11, EnFx.onGrad, weight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      steps[k],
                      style: EnFx.t(13, color: EnFx.ink, w: k == steps.length - 1 ? FontWeight.w600 : FontWeight.w400),
                    ),
                  ),
                  if (k == steps.length - 1) EnFxSpeakButton(it.passive, size: 30),
                ],
              ),
            ),
          ),
        if (_step.value == steps.length - 1) Text('Catatan: ${it.note}', style: EnFx.t(12)),
      ],
    );
  }

  Widget _field(TextEditingController c, String hint, {ValueChanged<String>? onChanged}) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: EnFx.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.centerLeft,
      child: TextField(
        controller: c,
        onChanged: onChanged,
        style: TextStyle(fontSize: 14.5, color: EnFx.ink),
        cursorColor: EnFx.cyan,
        decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: hint, hintStyle: EnFx.t(13.5)),
      ),
    );
  }

  Widget _generator() {
    return ListenableBuilder(
      listenable: Listenable.merge([_gTense, _gVerb, _gPlural, _gObj, _gAgent]),
      builder: (_, __) {
        final String gen = EnglishGrammar.passive(_gTenses[_gTense.value], _gObj.text.isEmpty ? 'it' : _gObj.text, _gPlural.value, EnglishGrammar.verbs[_gVerb.value], agent: _gAgent.text);
        return EnFxPanel(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const EnFxLabel('Pembuat kalimat pasif', trailing: 'objek + be + V3 + by …'),
              Text('Tense', style: EnFx.t(11)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (int i = 0; i < _gTenses.length; i++) EnFxChip(EnglishGrammar.tense(_gTenses[i]).name, selected: i == _gTense.value, onTap: () => _gTense.value = i),
                ],
              ),
              const SizedBox(height: 10),
              Text('Kata kerja', style: EnFx.t(11)),
              const SizedBox(height: 6),
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: EnglishGrammar.verbs.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) => EnFxChip('${EnglishGrammar.verbs[i].base} → ${EnglishGrammar.verbs[i].pp}', mono: true, selected: i == _gVerb.value, onTap: () => _gVerb.value = i),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _field(_gObj, 'Objek (jadi subjek baru)')),
                  const SizedBox(width: 8),
                  Expanded(child: _field(_gAgent, 'Pelaku (by …)')),
                  const SizedBox(width: 8),
                  EnFxChip(_gPlural.value ? 'Jamak' : 'Tunggal', selected: _gPlural.value, onTap: () => _gPlural.value = !_gPlural.value),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: EnFx.surface2,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(gen, style: EnFx.h(16))),
                    EnFxSpeakButton(gen, size: 36),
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
