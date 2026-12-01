// ============================================================================
// LAB BAHASA INGGRIS VIRTUAL (SMA kelas 10–11) — tampilan HUD futuristik
// Mode: Grammar (Pengubah Kata, Preposisi, 16 Tenses, Simulator, Susun kalimat,
// Pasif, Plural, Perbandingan) · Kosakata (kartu + Tebak Gambar) · Reading ·
// Speaking. Cangkang tanpa setState (ValueNotifier).
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_notify.dart';

import '../../../theme/board_theme.dart';
import '../../../utils/english/english_voice.dart';
import '../controllers/whiteboard_controller.dart';
import '../controllers/whiteboard_pro_extensions.dart';
import 'english_builder_pane.dart';
import 'english_fx.dart';
import 'english_games_pane.dart';
import 'english_plural_pane.dart';
import 'english_prep_pane.dart';
import 'english_reading_audio.dart';
import 'english_reading_pane.dart';
import 'english_speaking_pane.dart';
import 'english_tense16.dart';
import 'english_tense_sim.dart';
import 'english_vocab_pane.dart';
import 'english_word_changer.dart';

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
      transitionBuilder: (ctx, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween<double>(begin: 0.97, end: 1).animate(a), child: child),
      ),
    ).whenComplete(() {
      EnglishVoice.instance.stop();
      EnReadAudio.instance.stop();
    });
  }
}

/// Satu alat lab (dibuka layar penuh).
class _EnTool {
  final String id, title, desc, group;
  final IconData icon;
  final List<String> items; // id materi bawaan yang membuatnya tampil
  final bool isNew;
  const _EnTool(this.id, this.title, this.desc, this.icon, this.items, this.group, {this.isNew = false});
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
  static const List<String> _groups = ['Grammar', 'Kosakata & permainan', 'Keterampilan'];
  static const List<_EnTool> _tools = [
    _EnTool('words', 'Pengubah Kata', 'V1–V2–V3, jamak, perbandingan', Icons.published_with_changes_rounded, ['verb_forms', 'plural', 'comparison'], 'Grammar', isNew: true),
    _EnTool('prep', 'Preposisi', 'Tempat, gerak, waktu & kolokasi', Icons.place_rounded, ['preposition'], 'Grammar', isNew: true),
    _EnTool('tense16', '16 Tenses', 'Garis waktu, rumus & kalimat', Icons.timeline_rounded, ['tense_timeline'], 'Grammar', isNew: true),
    _EnTool('tense_sim', 'Simulator Tenses', 'Adegan di garis waktu', Icons.movie_filter_rounded, ['tense_simulator'], 'Grammar'),
    _EnTool('builder', 'Susun kalimat', 'Seret kata jadi kalimat', Icons.drag_indicator_rounded, ['sentence_builder'], 'Grammar'),
    _EnTool('passive', 'Aktif → Pasif', 'Ubah kalimat langkah demi langkah', Icons.swap_horiz_rounded, ['passive'], 'Grammar'),
    _EnTool('plural', 'Singular & plural', 'Jamak kata apa saja', Icons.filter_9_plus_rounded, ['plural'], 'Grammar'),
    _EnTool('comparison', 'Perbandingan', 'Comparative & superlative', Icons.bar_chart_rounded, ['comparison'], 'Grammar'),
    _EnTool('vocab', 'Kosakata', 'Kartu, kuis dengar, kuis gambar, eja', Icons.style_rounded, ['vocab'], 'Kosakata & permainan'),
    _EnTool('games', 'Permainan', 'Hujan Gambar, Tebak Gambar, Pasangkan', Icons.sports_esports_rounded, ['games'], 'Kosakata & permainan'),
    _EnTool('reading', 'Reading', '7 jenis teks, audio & soal', Icons.menu_book_rounded, ['reading'], 'Keterampilan'),
    _EnTool('speaking', 'Speaking', 'Ungkapan, latih ucap & dialog', Icons.record_voice_over_rounded, ['speaking'], 'Keterampilan'),
  ];
  static const List<String> _subToTool = ['tense16', 'builder', 'passive', 'plural', 'words', 'prep', 'comparison'];

  /// Alat terakhir yang dibuka (bertahan selama aplikasi berjalan).
  static String? _lastTool;

  final ValueNotifier<String?> _tool = ValueNotifier<String?>(null);

  @override
  void initState() {
    super.initState();
    widget.controller.labPauseDepth++;
    final int? sub = widget.controller.initialSub;
    final String? first = switch (widget.initialSection) {
      0 => 'vocab',
      1 => 'games',
      2 => 'tense_sim',
      3 => (sub != null && sub >= 0 && sub < _subToTool.length) ? _subToTool[sub] : null,
      4 => 'reading',
      5 => 'speaking',
      _ => null,
    };
    if (first != null && _visible.any((t) => t.id == first)) _tool.value = first;
  }

  @override
  void dispose() {
    widget.controller.labPauseDepth = math.max(0, widget.controller.labPauseDepth - 1);
    _tool.dispose();
    super.dispose();
  }

  // [SKULHUB] tanpa papan: teks disalin ke clipboard
  void toBoard(String text) => widget.controller.proInsertText(text, widget.boardSize, color: const Color(0xFFFED7AA));

  List<_EnTool> get _visible => [
    for (final _EnTool t in _tools)
      if (t.items.any(widget.controller.labItemVisible)) t,
  ];

  void _open(String id) {
    EnglishVoice.instance.stop();
    _lastTool = id;
    _tool.value = id;
  }

  void _closeTool() {
    EnglishVoice.instance.stop();
    EnReadAudio.instance.stop();
    _tool.value = null;
  }

  // ------------------------------------------------------------------ build
  @override
  Widget build(BuildContext context) {
    ProTokens.syncApp(context);
    final BoardTheme t = ProTokens.t;
    return Theme(
      data: ProTokens.materialTheme(t),
      child: Material(
        color: EnFx.bg,
        child: SafeArea(
          bottom: false,
          child: ValueListenableBuilder<String?>(
            valueListenable: _tool,
            builder: (_, id, __) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: KeyedSubtree(key: ValueKey<String>(id ?? '_hub'), child: id == null ? _hub() : _toolView(id)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolView(String id) => switch (id) {
    'words' => EnWordChangerPane(onBack: _closeTool, toBoard: toBoard),
    'prep' => EnPrepPane(onBack: _closeTool, toBoard: toBoard),
    'tense16' => EnTense16Pane(onBack: _closeTool, toBoard: toBoard),
    'tense_sim' => EnTenseSimPane(onBack: _closeTool, toBoard: toBoard),
    'builder' => EnBuilderPane(onBack: _closeTool),
    'passive' => EnPassivePane(onBack: _closeTool),
    'plural' => EnPluralPane(onBack: _closeTool, toBoard: toBoard),
    'comparison' => EnComparisonPane(onBack: _closeTool, toBoard: toBoard),
    'vocab' => EnVocabPane(onBack: _closeTool, toBoard: toBoard),
    'games' => EnGamesPane(onBack: _closeTool),
    'reading' => EnReadingPane(onBack: _closeTool, toBoard: toBoard),
    _ => EnSpeakingPane(onBack: _closeTool, toBoard: toBoard),
  };

  // ------------------------------------------------------------------ beranda
  Widget _hub() {
    final List<_EnTool> tools = _visible;
    final _EnTool? last = _lastTool == null ? null : tools.where((t) => t.id == _lastTool).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 6),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: EnFx.sky, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.translate_rounded, color: EnFx.onGrad, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Lab Bahasa Inggris', maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.h(16)),
                    Text('${tools.length} alat · ketuk untuk membuka', maxLines: 1, style: EnFx.t(11.5)),
                  ],
                ),
              ),
              EnFxIconBtn(
                Icons.record_voice_over_rounded,
                tooltip: 'Suara pembaca',
                size: 40,
                onTap: () => EnFxSheet.show(context, title: 'Suara pembaca', builder: (_) => _voiceSheet()),
              ),
              const SizedBox(width: 6),
              EnFxIconBtn(Icons.close_rounded, tooltip: 'Tutup', size: 40, onTap: () => Navigator.of(context).pop()),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (_, box) {
              final int cols = box.maxWidth >= 1100 ? 3 : (box.maxWidth >= 640 ? 2 : 1);
              return CustomScrollView(
                slivers: [
                  if (last != null || tools.isNotEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                      sliver: SliverToBoxAdapter(child: _hero(last ?? tools.first, last != null)),
                    ),
                  for (final String g in _groups)
                    if (tools.any((t) => t.group == g)) ...[
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                        sliver: SliverToBoxAdapter(
                          child: Text(g, style: EnFx.h(13, w: FontWeight.w500)),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        sliver: SliverGrid(
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 72),
                          delegate: SliverChildListDelegate([for (final _EnTool t in tools.where((t) => t.group == g)) _toolCard(t)]),
                        ),
                      ),
                    ],
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _hero(_EnTool t, bool resume) {
    return Material(
      color: EnFx.surface2,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _open(t.id),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: EnFx.selFill, borderRadius: BorderRadius.circular(16)),
                child: Icon(t.icon, color: EnFx.cyanInk, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      resume ? 'Lanjutkan belajar' : 'Mulai belajar',
                      style: EnFx.t(11.5, color: EnFx.cyanInk, w: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(t.title, style: EnFx.h(16)),
                    Text(t.desc, maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.t(12)),
                  ],
                ),
              ),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: EnFx.sky, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.arrow_forward_rounded, color: EnFx.onGrad, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolCard(_EnTool t) {
    return Material(
      color: EnFx.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _open(t.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: EnFx.surface2, borderRadius: BorderRadius.circular(13)),
                child: Icon(t.icon, size: 20, color: EnFx.cyanInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: EnFx.h(13.5, w: FontWeight.w600),
                          ),
                        ),
                        if (t.isNew) ...[const SizedBox(width: 6), const EnFxTag('Baru')],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(t.desc, maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.t(11.5)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: EnFx.sub),
            ],
          ),
        ),
      ),
    );
  }

  Widget _voiceSheet() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Logat dan kecepatan berlaku untuk semua alat. Untuk memilih suara tertentu di perangkat ini, ketuk tombol di bawah.', style: EnFx.t(12.5, color: EnFx.body)),
        const SizedBox(height: 12),
        EnFxButton('Pilih suara perangkat', icon: Icons.tune_rounded, expand: true, onTap: _voiceDialog),
      ],
    );
  }

  // ------------------------------------------------------------------ suara
  Future<void> _voiceDialog() async {
    final EnglishVoice v = EnglishVoice.instance;
    await v.loadVoices();
    if (!mounted) return;
    final ValueNotifier<int> tick = ValueNotifier<int>(0);
    await AddonDialog.show<void>(
      context,
      title: 'Suara pembaca',
      icon: Icons.record_voice_over_rounded,
      color: EnFx.orange,
      maxWidth: 520,
      actions: const [AddonDialogAction<void>('Selesai', primary: true, color: EnFx.orange)],
      content: ValueListenableBuilder<int>(
        valueListenable: tick,
        builder: (ctx, _, __) {
          final BoardTheme t = ProTokens.t;
          return SizedBox(
            height: 400,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Pilih suara yang paling alami di perangkat ini. Suara bertanda ⭐ (Neural/Natural/Enhanced/Google) biasanya terdengar paling alami. '
                  'Di Windows/Edge pilih "Microsoft … Online (Natural)"; di Android pasang "Speech Services by Google"; di iPhone unduh suara "Enhanced/Premium" di Pengaturan › Aksesibilitas › Konten Lisan.',
                  style: TextStyle(fontSize: 12, color: t.textSecondary, height: 1.35),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text('Nada'),
                    Expanded(
                      child: Slider(
                        value: v.pitch,
                        min: 0.8,
                        max: 1.25,
                        onChanged: (x) {
                          v.pitch = x;
                          tick.value++;
                        },
                      ),
                    ),
                    TextButton.icon(onPressed: () => v.speak('The quick brown fox jumps over the lazy dog.'), icon: const Icon(Icons.volume_up_rounded, size: 18), label: const Text('Tes')),
                  ],
                ),
                Expanded(
                  child: ListView(
                    children: [
                      RadioListTile<String?>(
                        value: null,
                        groupValue: v.preferredVoice,
                        title: const Text('Otomatis (terbaik)'),
                        onChanged: (x) {
                          v.preferredVoice = null;
                          tick.value++;
                        },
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
                          onChanged: (x) {
                            v.preferredVoice = x;
                            tick.value++;
                          },
                        ),
                      if (v.voices.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('Daftar suara belum tersedia di perangkat/browser ini. Suara bawaan tetap dipakai.')),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    tick.dispose();
  }
}
