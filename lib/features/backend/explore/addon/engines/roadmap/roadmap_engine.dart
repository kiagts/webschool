// ============================================================================
// ENGINE PAKET MATERI (id "roadmap") — satu paket berisi BANYAK BAB; setiap bab
// berisi materi yang masing-masing memakai engine-nya sendiri (e-course, lab,
// flashcard, game, kuis). Format: models/marketplace/addon/roadmap_format.dart.
//
// • Beranda paket: progres keseluruhan, tombol "Lanjutkan", daftar bab.
//   Paket berisi satu bab (atau paket lama) langsung menampilkan jalur babnya.
// • Halaman bab: tujuan pembelajaran + jalur materi per bagian.
// • SEMUA bab & materi terbuka — urutan hanya saran (sorotan "Berikutnya").
//   Materi baru terkunci bila penyusun mengisi "requires".
// • Materi dibuka langsung (initialItem); setelah ditutup kembali ke jalur.
// • Engine dimuat saat dibutuhkan (deferred), aset diunduh per materi.
// • Lab selesai lewat tombol "Tandai selesai"; lainnya otomatis dari skor.
// Tanpa setState: semua status lewat ValueNotifier.
// ============================================================================

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:skulhub/models/marketplace/addon/roadmap_format.dart';

import '../../services/addon_assets.dart';
import '../../services/addon_audio.dart';
import '../../widgets/addon_notify.dart';
import '../../widgets/addon_ui.dart';
import '../engine_api.dart';
import '../engine_registry.dart';

/// Tampilan per jenis materi.
class RoadmapStyle {
  static IconData icon(RoadmapKind k) => switch (k) {
        RoadmapKind.read => Icons.menu_book_rounded,
        RoadmapKind.tutorial => Icons.handyman_rounded,
        RoadmapKind.lab => Icons.science_rounded,
        RoadmapKind.cards => Icons.style_rounded,
        RoadmapKind.game => Icons.sports_esports_rounded,
        RoadmapKind.quiz => Icons.quiz_rounded,
      };

  static Color color(RoadmapKind k) => switch (k) {
        RoadmapKind.read => const Color(0xFF0EA5E9),
        RoadmapKind.tutorial => const Color(0xFFF97316),
        RoadmapKind.lab => const Color(0xFF14B8A6),
        RoadmapKind.cards => const Color(0xFF6366F1),
        RoadmapKind.game => const Color(0xFF8B5CF6),
        RoadmapKind.quiz => const Color(0xFFF59E0B),
      };

  static String label(RoadmapKind k) => switch (k) {
        RoadmapKind.read => 'Baca',
        RoadmapKind.tutorial => 'Tutorial',
        RoadmapKind.lab => 'Lab',
        RoadmapKind.cards => 'Flashcard',
        RoadmapKind.game => 'Game',
        RoadmapKind.quiz => 'Kuis',
      };

  /// Warna bab (bergiliran agar daftar bab tidak monoton).
  static const List<Color> chapterColors = [
    Color(0xFF6366F1),
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
    Color(0xFF8B5CF6),
    Color(0xFF14B8A6),
    Color(0xFFF97316),
  ];
  static Color chapter(int number) => chapterColors[(number - 1) % chapterColors.length];
}

class RoadmapEngine extends StatefulWidget {
  final AddonEngineContext ctx;
  const RoadmapEngine({super.key, required this.ctx});

  @override
  State<RoadmapEngine> createState() => _RoadmapEngineState();
}

class _RoadmapEngineState extends State<RoadmapEngine> {
  late final RoadmapPack _rp = RoadmapPack.from(widget.ctx.pack);
  late final ValueNotifier<Map<String, dynamic>> _scores = ValueNotifier<Map<String, dynamic>>(Map<String, dynamic>.from(widget.ctx.scores));

  /// Materi yang sedang disiapkan (judul, progres 0–1; <0 = memuat kode).
  final ValueNotifier<(String, double)?> _busy = ValueNotifier<(String, double)?>(null);

  bool get _single => _rp.chapters.length <= 1;

  @override
  void didUpdateWidget(covariant RoadmapEngine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.ctx.scores, widget.ctx.scores)) {
      _scores.value = Map<String, dynamic>.from(widget.ctx.scores);
    }
  }

  @override
  void dispose() {
    _scores.dispose();
    _busy.dispose();
    super.dispose();
  }

  void _report(String key, int score, int total) {
    final Map<String, dynamic> m = Map<String, dynamic>.from(_scores.value);
    final Map prev = m[key] as Map? ?? const {};
    final int best = (prev['best'] as num?)?.toInt() ?? -1;
    m[key] = {'best': score > best ? score : best, 'total': total, 'last': score, 'played': ((prev['played'] as num?)?.toInt() ?? 0) + 1};
    _scores.value = m;
    widget.ctx.onScore(key, score, total);
  }

  bool _allDone(Map<String, dynamic> sc) => _rp.chapters.isNotEmpty && _rp.chapters.every((c) => c.required.isEmpty || c.done(sc));

  /// Syarat yang menahan [s] (hanya bila penyusun mengisi "requires").
  RoadmapStep? _blocker(RoadmapStep s) {
    for (final String r in s.requires) {
      final RoadmapStep? x = _rp.step(r);
      if (x != null && !x.done(_scores.value)) return x;
    }
    return null;
  }

  // ------------------------------------------------------------------ buka bab & materi
  void _openChapter(BuildContext context, RoadmapChapter c) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _ChapterPage(state: this, chapter: c)));
  }

  Future<void> _openStep(BuildContext context, RoadmapStep s) async {
    if (_busy.value != null) return;
    if (!_rp.unlocked(s, _scores.value)) {
      final RoadmapStep? b = _blocker(s);
      AddonNotify.info(context, b == null ? 'Materi ini belum terbuka.' : 'Selesaikan "${b.title}" dulu untuk membuka materi ini.', title: 'Masih terkunci');
      return;
    }
    final AddonEngineInfo? info = AddonEngineRegistry.of(s.engine);
    if (info == null || !info.available) {
      AddonNotify.warning(context, 'Jenis materi "${s.engine}" belum didukung aplikasi versi ini. Coba perbarui aplikasi.', title: 'Belum bisa dibuka');
      return;
    }
    HapticFeedback.selectionClick();
    final RoadmapChapter? ch = _rp.chapterOf(s);
    final bool chWasDone = ch?.done(_scores.value) ?? false;
    final bool allWasDone = _allDone(_scores.value);
    _busy.value = (s.title, 0.04);
    try {
      await info.load();
      final Set<String> need = _rp.assetsFor(s);
      final AddonPack pack = widget.ctx.pack;
      if (AddonAssets.instance.missingCount(pack, need) > 0) {
        _busy.value = (s.title, 0.12);
        final List<String> failed = await AddonAssets.instance.prepare(
          pack,
          need,
          onProgress: (p) => _busy.value = (s.title, (0.12 + p.clamp(0.0, 1.0) * 0.88).clamp(0.12, 1.0)),
        );
        if (failed.isNotEmpty && context.mounted) {
          AddonNotify.warning(context, '${failed.length} gambar/suara belum bisa diunduh. Periksa internet — materi tetap dibuka.');
        }
      } else {
        _busy.value = (s.title, 1.0);
      }
    } catch (_) {
      _busy.value = null;
      if (context.mounted) AddonNotify.error(context, 'Materi gagal dimuat. Periksa internet lalu coba lagi.');
      return;
    }
    _busy.value = null;
    if (!context.mounted) return;

    late final MaterialPageRoute<void> route;
    final AddonEngineContext ctx = AddonEngineContext(
      addon: widget.ctx.addon,
      pack: _rp.subsetFor(s),
      scores: _scores.value,
      onScore: _report,
      openAddon: widget.ctx.openAddon,
      initialItem: s.openItem,
      // materi ditutup → langsung kembali ke jalur (tanpa beranda engine)
      onInitialItemClosed: () {
        if (route.isCurrent) {
          route.navigator?.pop();
        } else if (route.isActive) {
          route.navigator?.removeRoute(route);
        }
      },
    );
    final List<RoadmapStep> list = ch?.steps ?? _rp.steps;
    route = MaterialPageRoute<void>(
      builder: (_) => _StepPage(
        step: s,
        place: [if (!_single && ch != null) 'Bab ${ch.number}', 'Materi ${list.indexOf(s) + 1} dari ${list.length}'].join(' · '),
        child: info.build(ctx),
      ),
    );
    await Navigator.of(context).push(route);
    if (!context.mounted) return;
    await _afterStep(context, s, ch, chWasDone, allWasDone);
  }

  Future<void> _afterStep(BuildContext context, RoadmapStep s, RoadmapChapter? ch, bool chWasDone, bool allWasDone) async {
    final Map<String, dynamic> sc0 = _scores.value;
    if (s.doneOnView && !s.done(sc0)) {
      _mark(s); // materi tanpa kuis: cukup dibuka
    } else if (s.markByButton && !s.done(sc0)) {
      final bool ok = await AddonDialog.confirm(
        context,
        title: 'Sudah selesai?',
        message: 'Tandai "${s.title}" sebagai selesai agar progres bab bertambah.',
        confirmText: 'Tandai selesai',
        cancelText: 'Nanti',
        icon: Icons.check_circle_rounded,
        color: AddonUi.green,
      );
      if (ok) _mark(s);
    } else if (s.scored && !s.done(sc0) && s.percent(sc0) >= 0 && context.mounted) {
      AddonNotify.info(context, 'Nilaimu ${s.percent(sc0)}%. Butuh ${s.pass}% agar dihitung selesai — coba lagi, kamu pasti bisa!', title: 'Hampir!');
    }
    if (!context.mounted) return;
    final Map<String, dynamic> sc = _scores.value;
    if (!allWasDone && _allDone(sc) && !_single) {
      HapticFeedback.heavyImpact();
      AddonNotify.success(context, 'Semua bab di paket ini sudah selesai. Luar biasa!', title: 'Paket tuntas 🏆');
    } else if (ch != null && !chWasDone && ch.done(sc)) {
      HapticFeedback.mediumImpact();
      AddonNotify.success(context, 'Semua materi wajib ${_single ? 'bab ini' : 'Bab ${ch.number}'} sudah selesai. Hebat!', title: 'Bab selesai 🎉');
    }
  }

  void _mark(RoadmapStep s) {
    HapticFeedback.lightImpact();
    _report(s.markKey, 1, 1);
  }

  // ------------------------------------------------------------------ beranda paket
  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    if (_rp.steps.isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Paket ini belum berisi materi.', style: TextStyle(color: ui.sub))));
    }
    return Stack(children: [
      ValueListenableBuilder<Map<String, dynamic>>(
        valueListenable: _scores,
        builder: (ctx, sc, __) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _single
                ? _chapterBody(ctx, ui, sc, _rp.chapters.first, standalone: true)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
                    children: [
                      _packHeader(ctx, ui, sc),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
                        child: Text('Daftar bab', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ui.text)),
                      ),
                      for (final RoadmapChapter c in _rp.chapters) _chapterCard(ctx, ui, sc, c),
                    ],
                  ),
          ),
        ),
      ),
      _overlay(),
    ]);
  }

  Widget _overlay() => ValueListenableBuilder<(String, double)?>(
        valueListenable: _busy,
        builder: (ctx, b, __) => b == null ? const SizedBox.shrink() : _busyOverlay(ctx, AddonUi.of(ctx), b),
      );

  Widget _progressBar(AddonUi ui, double p, {double h = 7}) => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: p),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: h, color: AddonUi.green, backgroundColor: ui.surface3),
        ),
      );

  Widget _stars(AddonUi ui, int n, int max) => Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.star_rounded, size: 16, color: AddonUi.gold),
        const SizedBox(width: 3),
        Text(max > 0 ? '$n/$max' : '$n', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ui.text)),
      ]);

  Widget _packHeader(BuildContext ctx, AddonUi ui, Map<String, dynamic> sc) {
    final RoadmapInfo info = _rp.info;
    final int doneCh = _rp.doneChapters(sc), total = _rp.chapters.length;
    final int req = _rp.chapters.fold(0, (n, c) => n + c.required.length);
    final int doneReq = _rp.chapters.fold(0, (n, c) => n + c.doneCount(sc));
    final RoadmapStep? next = _rp.next(sc);
    final RoadmapChapter? nextCh = next == null ? null : _rp.chapterOf(next);
    final Color accent = Theme.of(ctx).colorScheme.primary;
    final String line = info.line(total);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ui.card(radius: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(info.title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ui.text)),
        if (info.subtitle.isNotEmpty || line.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(info.subtitle.isNotEmpty ? info.subtitle : line, style: TextStyle(fontSize: 12, color: ui.sub)),
          ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: Text('$doneCh dari $total bab selesai · $doneReq/$req materi', style: TextStyle(fontSize: 12, color: ui.sub))),
          _stars(ui, _rp.totalStars(sc), _rp.maxStars),
        ]),
        const SizedBox(height: 6),
        _progressBar(ui, req == 0 ? 0 : doneReq / req),
        const SizedBox(height: 14),
        if (next != null)
          AddonPrimaryButton(
            text: doneReq == 0 ? 'Mulai: ${next.title}' : 'Lanjutkan${nextCh == null ? '' : ' Bab ${nextCh.number}'}: ${next.title}',
            icon: Icons.play_arrow_rounded,
            color: accent,
            height: 44,
            onTap: () => _openStep(ctx, next),
          )
        else
          Row(children: [
            const Icon(Icons.emoji_events_rounded, color: AddonUi.gold, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('Semua bab sudah selesai. Coba materi bonus atau ulangi untuk menambah bintang.', style: TextStyle(fontSize: 12.5, color: ui.text))),
          ]),
      ]),
    );
  }

  Widget _chapterCard(BuildContext ctx, AddonUi ui, Map<String, dynamic> sc, RoadmapChapter c) {
    final bool done = c.done(sc);
    final bool isNext = identical(_rp.nextChapter(sc), c);
    final Color cc = RoadmapStyle.chapter(c.number);
    final int req = c.required.length, d = c.doneCount(sc);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PressScale(
        onTap: () => _openChapter(ctx, c),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: ui.card(radius: 16, color: isNext ? ui.soft(cc, 0.08) : null).copyWith(
                border: Border.all(color: isNext ? cc.withOpacity(0.5) : ui.line, width: isNext ? 1.4 : 1),
              ),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: done ? ui.soft(AddonUi.green, 0.22) : (isNext ? cc : ui.soft(cc, 0.16)), borderRadius: BorderRadius.circular(14)),
              child: done
                  ? Icon(Icons.check_rounded, color: ui.onSoft(AddonUi.green))
                  : Text('${c.number}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: isNext ? Colors.white : ui.onSoft(cc))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text('Bab ${c.number} · ${c.title}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ui.text)),
                  ),
                  if (isNext) ...[const SizedBox(width: 6), AddonPill('Berikutnya', color: cc)],
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(child: Text('$d/$req materi · ${c.steps.length - req > 0 ? '${c.steps.length - req} bonus' : 'tanpa bonus'}', style: TextStyle(fontSize: 11.5, color: ui.sub))),
                  if (c.maxStars > 0) _stars(ui, c.stars(sc), c.maxStars),
                ]),
                const SizedBox(height: 6),
                _progressBar(ui, c.progress(sc), h: 5),
              ]),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, color: ui.faint),
          ]),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ halaman bab
  Widget _chapterBody(BuildContext ctx, AddonUi ui, Map<String, dynamic> sc, RoadmapChapter c, {bool standalone = false}) {
    final RoadmapStep? next = _rp.nextIn(c, sc);
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
      children: [
        _chapterHeader(ctx, ui, sc, c, next, standalone: standalone),
        for (final ({String title, List<RoadmapStep> steps}) sec in c.sections) ...[
          if (sec.title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
              child: Text(sec.title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ui.text)),
            )
          else
            const SizedBox(height: 14),
          for (int i = 0; i < sec.steps.length; i++) _stepTile(ctx, ui, sc, sec.steps[i], next, last: i == sec.steps.length - 1),
        ],
      ],
    );
  }

  Widget _chapterHeader(BuildContext ctx, AddonUi ui, Map<String, dynamic> sc, RoadmapChapter c, RoadmapStep? next, {required bool standalone}) {
    final int done = c.doneCount(sc), total = c.required.length;
    final Color accent = standalone ? Theme.of(ctx).colorScheme.primary : RoadmapStyle.chapter(c.number);
    final String title = standalone ? (_rp.info.title.isNotEmpty ? _rp.info.title : c.title) : c.title;
    final String line = standalone ? _rp.info.line(1) : (_rp.info.title);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ui.card(radius: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!standalone) Text('BAB ${c.number}', style: TextStyle(fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w700, color: ui.onSoft(accent))),
        Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ui.text)),
        if (line.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(line, style: TextStyle(fontSize: 12, color: ui.sub))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text('$done dari $total materi wajib', style: TextStyle(fontSize: 12, color: ui.sub))),
          _stars(ui, c.stars(sc), c.maxStars),
        ]),
        const SizedBox(height: 6),
        _progressBar(ui, c.progress(sc)),
        if (c.objectives.isNotEmpty)
          Theme(
            data: Theme.of(ctx).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 4),
              dense: true,
              leading: Icon(Icons.flag_rounded, size: 18, color: ui.sub),
              title: Text('Tujuan pembelajaran', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: ui.text)),
              children: [
                for (final String t in c.objectives)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(padding: const EdgeInsets.only(top: 6), child: Icon(Icons.circle, size: 5, color: ui.sub)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(t, style: TextStyle(fontSize: 12.5, height: 1.4, color: ui.text))),
                    ]),
                  ),
              ],
            ),
          )
        else
          const SizedBox(height: 12),
        if (next != null)
          AddonPrimaryButton(
            text: done == 0 ? 'Mulai: ${next.title}' : 'Lanjutkan: ${next.title}',
            icon: Icons.play_arrow_rounded,
            color: accent,
            height: 44,
            onTap: () => _openStep(ctx, next),
          )
        else if (c.done(sc))
          Row(children: [
            const Icon(Icons.emoji_events_rounded, color: AddonUi.gold, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('Bab ini sudah selesai. Coba materi bonus atau ulangi untuk menambah bintang.', style: TextStyle(fontSize: 12.5, color: ui.text))),
          ]),
        if (next != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Semua materi bisa dibuka — urutan ini hanya saran.', style: TextStyle(fontSize: 11, color: ui.faint)),
          ),
      ]),
    );
  }

  Widget _stepTile(BuildContext ctx, AddonUi ui, Map<String, dynamic> sc, RoadmapStep s, RoadmapStep? next, {required bool last}) {
    final bool done = s.done(sc);
    final bool open = _rp.unlocked(s, sc);
    final bool current = identical(next, s);
    final Color kc = RoadmapStyle.color(s.kind);
    final int pct = s.percent(sc);
    final int stars = s.stars(sc);

    final String status;
    if (!open) {
      final RoadmapStep? b = _blocker(s);
      status = b == null ? 'Terkunci' : 'Terbuka setelah "${b.title}"';
    } else if (done) {
      status = s.scored ? 'Nilai terbaik $pct%' : (s.markByButton ? 'Ditandai selesai' : 'Selesai');
    } else if (s.scored && pct >= 0) {
      status = 'Nilai $pct% · butuh ${s.pass}%';
    } else if (s.markByButton) {
      status = 'Coba percobaannya, lalu tandai selesai';
    } else {
      status = s.scored ? 'Lulus ${s.pass}%' : 'Siap dikerjakan';
    }

    final Widget dot = AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? ui.soft(AddonUi.green, 0.2) : (current ? kc : (open ? ui.soft(kc, 0.18) : ui.surface3)),
        border: s.optional ? Border.all(color: AddonUi.gold, width: 1.5) : null,
      ),
      child: Icon(
        done ? Icons.check_rounded : (open ? RoadmapStyle.icon(s.kind) : Icons.lock_rounded),
        size: 19,
        color: done ? ui.onSoft(AddonUi.green) : (current ? Colors.white : (open ? ui.onSoft(kc) : ui.faint)),
      ),
    );

    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 38,
          child: Column(children: [
            dot,
            if (!last) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 3), color: done ? AddonUi.green.withOpacity(0.45) : ui.line)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 10),
            child: PressScale(
              onTap: () => _openStep(ctx, s),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                decoration: ui.card(radius: 14, color: current ? ui.soft(kc, 0.10) : null).copyWith(
                      border: Border.all(color: current ? kc.withOpacity(0.55) : ui.line, width: current ? 1.4 : 1),
                    ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(
                          child: Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: open ? ui.text : ui.sub)),
                        ),
                        if (s.optional) ...[const SizedBox(width: 6), const AddonPill('Bonus', color: AddonUi.gold)],
                        if (current) ...[const SizedBox(width: 6), AddonPill('Berikutnya', color: kc)],
                      ]),
                      const SizedBox(height: 3),
                      Text('${RoadmapStyle.label(s.kind)} · $status', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: ui.sub)),
                      if (open && !done && s.markByButton)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _mark(s),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Icon(Icons.check_circle_outline_rounded, size: 15, color: ui.onSoft(AddonUi.green)),
                                const SizedBox(width: 4),
                                Text('Tandai selesai', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: ui.onSoft(AddonUi.green))),
                              ]),
                            ),
                          ),
                        ),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  if (s.scored && stars >= 0)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      for (int k = 0; k < 3; k++) Icon(k < stars ? Icons.star_rounded : Icons.star_outline_rounded, size: 16, color: k < stars ? AddonUi.gold : ui.faint),
                    ])
                  else if (open)
                    Icon(current ? Icons.play_circle_fill_rounded : Icons.chevron_right_rounded, size: current ? 26 : 22, color: current ? kc : ui.faint),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _busyOverlay(BuildContext ctx, AddonUi ui, (String, double) b) {
    final double pct = b.$2 < 0 ? 0.04 : b.$2.clamp(0.0, 1.0);
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withOpacity(0.35),
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(28),
            padding: const EdgeInsets.all(20),
            constraints: const BoxConstraints(maxWidth: 360),
            decoration: ui.card(radius: 22),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(pct < 0.1 ? Icons.hourglass_top_rounded : Icons.cloud_download_rounded, size: 30, color: Theme.of(ctx).colorScheme.primary),
              const SizedBox(height: 10),
              Text('Menyiapkan "${b.$1}"', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ui.text)),
              const SizedBox(height: 4),
              Text('Gambar & suara diunduh sekali, berikutnya bisa tanpa internet.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: ui.sub)),
              const SizedBox(height: 14),
              ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: pct.clamp(0.02, 1.0), minHeight: 6)),
              Padding(padding: const EdgeInsets.only(top: 6), child: Text('${(pct * 100).round()}%', style: TextStyle(fontSize: 12, color: ui.sub))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Halaman satu bab: jalur materinya. Status (skor, unduhan) dipegang beranda paket.
class _ChapterPage extends StatelessWidget {
  final _RoadmapEngineState state;
  final RoadmapChapter chapter;
  const _ChapterPage({required this.state, required this.chapter});

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    final Color cc = RoadmapStyle.chapter(chapter.number);
    return Scaffold(
      backgroundColor: ui.bg,
      body: SafeArea(
        child: Stack(children: [
          Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
              child: Row(children: [
                AddonCircleButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop(), tooltip: 'Kembali ke daftar bab'),
                const SizedBox(width: 10),
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: ui.soft(cc, 0.18), borderRadius: BorderRadius.circular(10)),
                  child: Text('${chapter.number}', style: TextStyle(fontWeight: FontWeight.w800, color: ui.onSoft(cc))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(chapter.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: ui.text)),
                ),
              ]),
            ),
            Expanded(
              child: ValueListenableBuilder<Map<String, dynamic>>(
                valueListenable: state._scores,
                builder: (ctx, sc, __) => Center(
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: state._chapterBody(ctx, ui, sc, chapter)),
                ),
              ),
            ),
          ]),
          state._overlay(),
        ]),
      ),
    );
  }
}

/// Halaman satu materi: kepala ringkas + engine materi.
class _StepPage extends StatelessWidget {
  final RoadmapStep step;
  final String place;
  final Widget child;
  const _StepPage({required this.step, required this.place, required this.child});

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    final Color kc = RoadmapStyle.color(step.kind);
    return Scaffold(
      backgroundColor: ui.bg,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
            child: Row(children: [
              AddonCircleButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop(), tooltip: 'Kembali ke jalur'),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(color: ui.soft(kc, 0.16), borderRadius: BorderRadius.circular(12)),
                child: Icon(RoadmapStyle.icon(step.kind), size: 16, color: ui.onSoft(kc)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(step.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ui.text)),
                  Text('$place · ${RoadmapStyle.label(step.kind)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: ui.sub)),
                ]),
              ),
              AddonAudioButton(size: 38, color: ui.sub),
            ]),
          ),
          Expanded(child: SafeArea(top: false, child: AddonSoftTheme(accent: kc, child: child))),
        ]),
      ),
    );
  }
}
