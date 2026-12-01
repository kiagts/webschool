// ============================================================================
// LAB BAHASA INGGRIS — KUIS SINGKAT BERGAYA HUD (dipakai Preposisi, Pengubah
// Kata, 16 Tenses). Tanpa setState: indeks, pilihan & skor di ValueNotifier.
// ============================================================================

import 'package:material_ui/material_ui.dart';

import '../../../utils/english/english_voice.dart';
import 'english_fx.dart';

class EnFxQ {
  final String prompt; // boleh berisi "____" sebagai rumpang
  final String? hint; // terjemahan / petunjuk kecil
  final List<String> options;
  final int answer;
  final String? explain;
  final String? speak; // kalimat lengkap untuk diucapkan setelah menjawab
  final Widget? visual; // mis. panggung animasi
  const EnFxQ({required this.prompt, required this.options, required this.answer, this.hint, this.explain, this.speak, this.visual});
}

class EnFxQuiz extends StatefulWidget {
  final String title;
  final List<EnFxQ> questions;
  final VoidCallback onExit;
  final VoidCallback? onRestart;
  final ValueChanged<int>? onQuestion; // dipanggil saat soal berganti (mis. putar adegan)
  const EnFxQuiz({super.key, required this.title, required this.questions, required this.onExit, this.onRestart, this.onQuestion});
  @override
  State<EnFxQuiz> createState() => _EnFxQuizState();
}

class _EnFxQuizState extends State<EnFxQuiz> {
  final ValueNotifier<int> _i = ValueNotifier<int>(0);
  final ValueNotifier<int?> _picked = ValueNotifier<int?>(null);
  final ValueNotifier<int> _score = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onQuestion?.call(0));
  }

  @override
  void dispose() {
    _i.dispose();
    _picked.dispose();
    _score.dispose();
    super.dispose();
  }

  void _pick(int o) {
    if (_picked.value != null) return;
    final EnFxQ q = widget.questions[_i.value];
    _picked.value = o;
    if (o == q.answer) _score.value++;
    if (q.speak != null) EnglishVoice.instance.speak(q.speak!);
  }

  void _next() {
    _picked.value = null;
    _i.value++;
    if (_i.value < widget.questions.length) widget.onQuestion?.call(_i.value);
  }

  void _again() {
    _picked.value = null;
    _score.value = 0;
    _i.value = 0;
    widget.onRestart?.call();
    widget.onQuestion?.call(0);
  }

  @override
  Widget build(BuildContext context) {
    final int n = widget.questions.length;
    return ValueListenableBuilder<int>(
      valueListenable: _i,
      builder: (_, i, __) {
        if (i >= n) return _result(n);
        final EnFxQ q = widget.questions[i];
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
          children: [
            Row(
              children: [
                EnFxTag('${i + 1}/$n'),
                const SizedBox(width: 10),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Stack(
                      children: [
                        Container(height: 4, color: EnFx.line),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: (i + 1) / n,
                          child: Container(height: 4, decoration: BoxDecoration(gradient: EnFx.grad)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ValueListenableBuilder<int>(
                  valueListenable: _score,
                  builder: (_, s, __) => Text(
                    'Skor $s',
                    style: EnFx.t(11, color: EnFx.cyanInk, w: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (q.visual != null) ...[q.visual!, const SizedBox(height: 12)],
            EnFxPanel(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ValueListenableBuilder<int?>(
                    valueListenable: _picked,
                    builder: (_, p, __) => _prompt(q, p == null ? null : q.options[q.answer]),
                  ),
                  if (q.hint != null) ...[const SizedBox(height: 6), Text(q.hint!, style: EnFx.t(12))],
                ],
              ),
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<int?>(
              valueListenable: _picked,
              builder: (_, p, __) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int o = 0; o < q.options.length; o++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: EnFxOption(q.options[o], state: p == null ? null : (o == p ? o == q.answer : null), reveal: p != null && o == q.answer, onTap: p == null ? () => _pick(o) : null),
                    ),
                  if (p != null) ...[
                    if (q.explain != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2, bottom: 10),
                        child: EnFxPanel(
                          padding: const EdgeInsets.all(12),
                          color: (p == q.answer ? EnFx.good : EnFx.bad).withOpacity(0.08),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(p == q.answer ? Icons.check_circle_rounded : Icons.lightbulb_rounded, size: 17, color: p == q.answer ? EnFx.good : const Color(0xFFF59E0B)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(q.explain!, style: EnFx.t(12.5, color: EnFx.body)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    EnFxButton(i == n - 1 ? 'Lihat hasil' : 'Soal berikutnya', icon: Icons.arrow_forward_rounded, primary: true, expand: true, onTap: _next),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _prompt(EnFxQ q, String? fill) {
    final TextStyle base = TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: EnFx.ink, height: 1.35);
    final int b = q.prompt.indexOf('____');
    if (b < 0) return Text(q.prompt, style: base);
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: q.prompt.substring(0, b)),
          TextSpan(
            text: fill ?? ' ____ ',
            style: TextStyle(color: EnFx.dark ? EnFx.cyan : const Color(0xFF0891B2), decoration: fill == null ? null : TextDecoration.underline),
          ),
          TextSpan(text: q.prompt.substring(b + 4)),
        ],
      ),
    );
  }

  Widget _result(int n) {
    final int s = _score.value;
    final double r = n == 0 ? 0 : s / n;
    final String msg = r >= 0.9
        ? 'Luar biasa! Kamu sudah menguasainya.'
        : r >= 0.7
        ? 'Bagus! Sedikit lagi sempurna.'
        : r >= 0.5
        ? 'Lumayan. Coba ulangi sekali lagi.'
        : 'Tidak apa-apa, pelajari lagi lalu coba ulang.';
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: EnFxPanel(
          active: true,
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.title, style: EnFx.t(12)),
              const SizedBox(height: 10),
              ShaderMask(
                shaderCallback: (rect) => EnFx.grad.createShader(rect),
                child: Text(
                  '$s / $n',
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                msg,
                textAlign: TextAlign.center,
                style: EnFx.t(13, color: EnFx.body),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EnFxButton('Selesai', icon: Icons.close_rounded, onTap: widget.onExit),
                  const SizedBox(width: 10),
                  EnFxButton('Ulangi', icon: Icons.refresh_rounded, primary: true, onTap: _again),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
