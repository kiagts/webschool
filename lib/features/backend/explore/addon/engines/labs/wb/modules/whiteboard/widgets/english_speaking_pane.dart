// ============================================================================
// LAB BAHASA INGGRIS — SPEAKING & DIALOG (gaya HUD, tanpa setState)
// Ungkapan (dengar + latih ucap dinilai otomatis) · bermain peran dengan
// giliran bicara.
// ============================================================================

import 'package:material_ui/material_ui.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_notify.dart';

import '../../../utils/english/english_grammar.dart';
import '../../../utils/english/english_lab_data.dart';
import '../../../utils/english/english_voice.dart';
import 'english_emoji.dart';
import 'english_fx.dart';

class EnSpeakingPane extends StatefulWidget {
  final ValueChanged<String>? toBoard;
  final VoidCallback? onBack;
  const EnSpeakingPane({super.key, this.toBoard, this.onBack});
  @override
  State<EnSpeakingPane> createState() => _EnSpeakingPaneState();
}

class _EnSpeakingPaneState extends State<EnSpeakingPane> {
  final ValueNotifier<int> _ex = ValueNotifier<int>(0);
  final ValueNotifier<String> _role = ValueNotifier<String>('B');
  final ValueNotifier<int> _line = ValueNotifier<int>(-1);
  final ValueNotifier<bool> _running = ValueNotifier<bool>(false);
  final ValueNotifier<Map<int, double>> _scores = ValueNotifier<Map<int, double>>(<int, double>{});
  final ValueNotifier<Map<String, double>> _phraseScores = ValueNotifier<Map<String, double>>(<String, double>{});
  final ValueNotifier<String> _heard = ValueNotifier<String>('');
  int _session = 0;

  EnExpression get ex => EnglishLabData.expressions[_ex.value];

  @override
  void dispose() {
    _session++;
    EnglishVoice.instance.stop();
    for (final ValueNotifier<Object?> n in [_ex, _role, _line, _running, _scores, _phraseScores, _heard]) {
      n.dispose();
    }
    super.dispose();
  }

  Future<double?> _practice(String target) async {
    _heard.value = '…';
    final String? got = await EnglishVoice.instance.listen(
      onPartial: (p) {
        if (mounted) _heard.value = p;
      },
    );
    if (!mounted) return null;
    if (got == null || got.trim().isEmpty) {
      _heard.value = '';
      AddonNotify.warning(context, EnglishVoice.instance.listenError.value ?? 'Suaramu belum terdengar. Coba lagi.');
      return null;
    }
    _heard.value = got;
    return EnglishGrammar.similarity(got, target);
  }

  Future<void> _play() async {
    final int s = ++_session;
    _running.value = true;
    _scores.value = <int, double>{};
    _line.value = 0;
    await _continue(s);
  }

  Future<void> _continue(int s) async {
    while (mounted && s == _session && _line.value < ex.dialog.length) {
      final EnLine l = ex.dialog[_line.value];
      if (l.speaker == _role.value) return; // giliran siswa
      await EnglishVoice.instance.speak(l.text);
      if (!mounted || s != _session) return;
      _line.value++;
    }
    if (mounted && s == _session) _running.value = false;
  }

  Future<void> _mySpeak() async {
    final int i = _line.value;
    final double? sc = await _practice(ex.dialog[i].text);
    if (sc != null && mounted) _scores.value = <int, double>{..._scores.value, i: sc};
  }

  void _next() {
    _line.value++;
    _continue(_session);
  }

  void _stop() {
    _session++;
    EnglishVoice.instance.stop();
    _running.value = false;
    _line.value = -1;
  }

  void _pick(int i) {
    _stop();
    _phraseScores.value = <String, double>{};
    _heard.value = '';
    _scores.value = <int, double>{};
    _ex.value = i;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _ex,
      builder: (_, ei, __) => EnFxStage(
        title: 'Speaking · ${ex.title}',
        onBack: widget.onBack,
        sheetTitle: 'Pilih topik',
        sheet: (ctx) => EnFxSheetSection(
          'Topik',
          trailing: '${EnglishLabData.expressions.length} topik',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (int i = 0; i < EnglishLabData.expressions.length; i++)
                EnFxChip(
                  EnglishLabData.expressions[i].title,
                  selected: i == ei,
                  onTap: () {
                    _pick(i);
                    Navigator.of(ctx).maybePop();
                  },
                ),
            ],
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
          children: [
            EnFxPanel(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  EnEmoji(ex.emoji, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ex.title, style: EnFx.h(16)),
                        Text(
                          ex.titleId,
                          style: EnFx.t(12, color: EnFx.cyanInk, w: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            EnFxLabel('Ungkapan', trailing: 'dengar · latih ucapan'),
            ValueListenableBuilder<Map<String, double>>(
              valueListenable: _phraseScores,
              builder: (_, scores, __) => LayoutBuilder(
                builder: (_, box) {
                  final int cols = box.maxWidth >= 760 ? 2 : 1;
                  final double w = (box.maxWidth - (cols - 1) * 8) / cols;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final List<String> p in ex.phrases)
                        SizedBox(
                          width: w,
                          child: EnFxPanel(
                            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                            radius: 14,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(p[0], style: EnFx.mono(10, EnFx.sub)),
                                      const SizedBox(height: 2),
                                      Text(p[1], style: EnFx.h(13.5, w: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                                if (scores[p[1]] != null) Padding(padding: const EdgeInsets.only(right: 6), child: _scoreTag(scores[p[1]]!)),
                                EnFxSpeakButton(p[1], size: 32),
                                const SizedBox(width: 6),
                                ValueListenableBuilder<bool>(
                                  valueListenable: EnglishVoice.instance.listening,
                                  builder: (_, on, __) => EnFxIconBtn(
                                    Icons.mic_rounded,
                                    tooltip: 'Latih ucapan',
                                    size: 34,
                                    active: on,
                                    onTap: on
                                        ? null
                                        : () async {
                                            final double? s = await _practice(p[1].replaceAll('…', ''));
                                            if (s != null && mounted) _phraseScores.value = <String, double>{..._phraseScores.value, p[1]: s};
                                          },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            ValueListenableBuilder<String?>(
              valueListenable: EnglishVoice.instance.listenError,
              builder: (_, err, __) => err == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: EnFxPanel(
                        padding: const EdgeInsets.all(10),
                        color: const Color(0xFFF59E0B).withOpacity(0.08),
                        child: Row(
                          children: [
                            const Icon(Icons.mic_off_rounded, size: 16, color: Color(0xFFF59E0B)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(err, style: EnFx.t(12.5, color: EnFx.body)),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
            ValueListenableBuilder<String>(
              valueListenable: _heard,
              builder: (_, h, __) => h.isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        children: [
                          Icon(Icons.graphic_eq_rounded, size: 16, color: EnFx.cyanInk),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Terdengar: "$h"',
                              style: EnFx.t(12.5, color: EnFx.body).copyWith(fontStyle: FontStyle.italic),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 18),
            EnFxLabel('Bermain peran', trailing: null),
            Text(ex.situation, style: EnFx.t(12.5, color: EnFx.body)),
            const SizedBox(height: 10),
            ListenableBuilder(
              listenable: Listenable.merge([_role, _running, _line, _scores]),
              builder: (_, __) => _dialog(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scoreTag(double s) => EnFxTag('${(s * 100).round()}%', color: s >= 0.8 ? EnFx.good : const Color(0xFFF59E0B));

  Widget _dialog() {
    final bool running = _running.value;
    final int line = _line.value;
    final String role = _role.value;
    final bool myTurn = running && line >= 0 && line < ex.dialog.length && ex.dialog[line].speaker == role;
    final Map<int, double> scores = _scores.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Peranku', style: EnFx.t(12)),
            const SizedBox(width: 8),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    EnFxChip(ex.roleA, selected: role == 'A', onTap: running ? null : () => _role.value = 'A'),
                    const SizedBox(width: 6),
                    EnFxChip(ex.roleB, selected: role == 'B', onTap: running ? null : () => _role.value = 'B'),
                  ],
                ),
              ),
            ),
            if (widget.toBoard != null) EnFxIconBtn(Icons.edit_note_rounded, tooltip: 'Tulis dialog ke papan', size: 36, onTap: () => widget.toBoard!('${ex.title}\n${ex.situation}\n${ex.dialog.map((l) => '${l.speaker == 'A' ? ex.roleA : ex.roleB}: ${l.text}').join('\n')}')),
          ],
        ),
        const SizedBox(height: 10),
        for (int i = 0; i < ex.dialog.length; i++) _bubble(i, role, running && i == line, scores[i]),
        const SizedBox(height: 6),
        if (myTurn)
          EnFxPanel(
            active: true,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Giliranmu (${role == 'A' ? ex.roleA : ex.roleB}) — ucapkan kalimat yang disorot.',
                    style: EnFx.t(12.5, color: EnFx.ink, w: FontWeight.w500),
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: EnglishVoice.instance.listening,
                  builder: (_, on, __) => EnFxButton(on ? 'Mendengarkan…' : 'Bicara', icon: on ? Icons.graphic_eq_rounded : Icons.mic_rounded, primary: true, height: 40, onTap: on ? null : _mySpeak),
                ),
                const SizedBox(width: 8),
                EnFxButton('Lanjut', icon: Icons.arrow_forward_rounded, height: 40, onTap: _next),
              ],
            ),
          ),
        if (!running && scores.isNotEmpty)
          EnFxPanel(
            padding: const EdgeInsets.all(12),
            color: EnFx.good.withOpacity(0.08),
            child: Text(
              'Dialog selesai! Rata-rata kemiripan ucapan: ${(scores.values.reduce((a, b) => a + b) / scores.length * 100).round()}%',
              style: EnFx.t(13, color: EnFx.ink, w: FontWeight.w600),
            ),
          ),
        const SizedBox(height: 10),
        running ? EnFxButton('Berhenti', icon: Icons.stop_rounded, expand: true, onTap: _stop) : EnFxButton('Mulai dialog', icon: Icons.play_arrow_rounded, primary: true, expand: true, onTap: _play),
      ],
    );
  }

  Widget _bubble(int i, String role, bool active, double? s) {
    final EnLine l = ex.dialog[i];
    final bool mine = l.speaker == role;
    final String name = l.speaker == 'A' ? ex.roleA : ex.roleB;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
          decoration: BoxDecoration(
            color: active ? EnFx.selFill : (mine ? EnFx.surface2 : EnFx.surface),
            borderRadius: BorderRadius.only(topLeft: const Radius.circular(14), topRight: const Radius.circular(14), bottomLeft: Radius.circular(mine ? 14 : 4), bottomRight: Radius.circular(mine ? 4 : 14)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: EnFx.mono(10, mine ? EnFx.indigoInk : EnFx.sub)),
                    const SizedBox(height: 2),
                    Text(l.text, style: TextStyle(fontSize: 14, color: EnFx.ink, height: 1.35)),
                    if (s != null) Padding(padding: const EdgeInsets.only(top: 4), child: _scoreTag(s)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              EnFxSpeakButton(l.text, size: 28),
            ],
          ),
        ),
      ),
    );
  }
}
