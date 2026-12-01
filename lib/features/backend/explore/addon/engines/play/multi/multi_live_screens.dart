// ============================================================================
// MULTIPLAYER — KUIS LANGSUNG & BERTAHAN HIDUP
//   MultiHostScreen   tuan rumah (cocok untuk proyektor): lobi PIN, soal,
//                     jawaban + papan skor, podium. Bisa kunci & keluarkan.
//   MultiPlayerScreen pemain di HP: tombol pilihan besar, hasil per soal,
//                     tersingkir → menonton (Bertahan Hidup), peringkat akhir.
// ============================================================================

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../widgets/addon_notify.dart';
import '../../labs/wb/modules/whiteboard/widgets/english_fx.dart';
import 'multi_room.dart';
import 'multi_widgets.dart';

// ============================================================================
// TUAN RUMAH
// ============================================================================
class MultiHostScreen extends StatefulWidget {
  final MultiRoom room;
  const MultiHostScreen({super.key, required this.room});
  @override
  State<MultiHostScreen> createState() => _MultiHostScreenState();
}

class _MultiHostScreenState extends State<MultiHostScreen> {
  MultiRoom get r => widget.room;
  late final Listenable _all = Listenable.merge([r.meta, r.state, r.players, r.question, r.reveal, r.answered]);

  @override
  void dispose() {
    r.dispose();
    super.dispose();
  }

  Future<void> _exit() async {
    final bool ended = r.state.value.status == 'end';
    final bool ok = ended || await AddonDialog.confirm(context, title: 'Tutup ruang?', message: 'Permainan berhenti untuk semua pemain dan ruang dihapus.', confirmText: 'Tutup', destructive: true);
    if (!ok) return;
    try {
      await r.close();
    } catch (_) {}
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: ListenableBuilder(
        listenable: _all,
        builder: (_, __) {
          final MultiMeta? m = r.meta.value;
          final MultiState s = r.state.value;
          return MultiScaffold(
            title: m == null ? 'Memuat ruang…' : '${m.mode.label} · ${m.title}',
            onBack: _exit,
            actions: [
              if (m != null) EnFxPill('${r.players.value.length}/${m.max}', icon: Icons.groups_rounded),
              if (m != null && s.status != 'end') ...[
                const SizedBox(width: 6),
                EnFxIconBtn(m.locked ? Icons.lock_rounded : Icons.lock_open_rounded, tooltip: m.locked ? 'Ruang dikunci — ketuk untuk membuka' : 'Kunci ruang (tidak ada pemain baru)', active: m.locked, size: 38, onTap: () => r.setLocked(!m.locked)),
              ],
            ],
            body: m == null
                ? const Center(child: CircularProgressIndicator())
                : switch (s.status) {
                    'question' => _question(m, s),
                    'reveal' => _reveal(m, s),
                    'end' => _end(m),
                    _ => _lobby(m),
                  },
            bottom: m == null ? null : _bottom(m, s),
          );
        },
      ),
    );
  }

  Widget _bottom(MultiMeta m, MultiState s) {
    final Widget b = switch (s.status) {
      'lobby' => EnFxButton(r.players.value.isEmpty ? 'Menunggu pemain…' : 'Mulai (${r.players.value.length} pemain)', icon: Icons.play_arrow_rounded, primary: true, expand: true, height: 52, onTap: r.players.value.isEmpty ? null : r.start),
      'question' => EnFxButton('Tampilkan jawaban sekarang', icon: Icons.fast_forward_rounded, expand: true, height: 52, onTap: r.skipToReveal),
      'reveal' => EnFxButton(_isLast(m, s) ? 'Lihat hasil akhir' : 'Soal berikutnya', icon: Icons.navigate_next_rounded, primary: true, expand: true, height: 52, onTap: r.next),
      _ => EnFxButton('Tutup ruang', icon: Icons.close_rounded, expand: true, height: 52, onTap: _exit),
    };
    return SafeArea(
      top: false,
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 12), child: b),
    );
  }

  bool _isLast(MultiMeta m, MultiState s) => s.q + 1 >= m.qCount || (m.mode == MultiMode.survival && r.players.value.where((p) => p.alive).length <= 1 && r.players.value.length > 1);

  Widget _center(List<Widget> c) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: c),
      ),
    ),
  );

  // ------------------------------------------------------------------ lobi
  Widget _lobby(MultiMeta m) {
    return _center([
      EnFxPanel(
        child: Column(
          children: [
            Text(
              'Gabung lewat aplikasi Skulhub → Main Bersama → Gabung dengan PIN',
              textAlign: TextAlign.center,
              style: EnFx.t(13, color: EnFx.body),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                MultiPinText(r.pin, size: 52),
                const SizedBox(width: 6),
                EnFxIconBtn(
                  Icons.copy_rounded,
                  tooltip: 'Salin PIN',
                  size: 38,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: '${r.pin}'));
                    AddonNotify.success(context, 'PIN disalin.');
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                EnFxTag('${m.qCount} soal'),
                EnFxTag('${m.qTime} detik / soal'),
                EnFxTag(m.mode == MultiMode.survival ? 'salah = tersingkir' : 'benar + cepat = skor tinggi'),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      EnFxLabel('Pemain', trailing: r.players.value.isEmpty ? 'belum ada' : 'ketuk nama untuk mengeluarkan'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final MultiPlayer p in r.players.value)
            Material(
              color: EnFx.surface,
              borderRadius: BorderRadius.circular(22),
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => _kick(p),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MultiAvatar(name: p.name, photo: p.photo, size: 28, faded: !p.online),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 140),
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: EnFx.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ]);
  }

  Future<void> _kick(MultiPlayer p) async {
    final bool ok = await AddonDialog.confirm(context, title: 'Keluarkan ${p.name}?', message: 'Pemain ini tidak bisa masuk lagi ke ruang ini.', confirmText: 'Keluarkan', destructive: true);
    if (ok) await r.kick(p.uid);
  }

  // ------------------------------------------------------------------ soal
  Widget _question(MultiMeta m, MultiState s) {
    final MultiPublicQ? q = r.question.value;
    final int need = r.players.value.where((p) => p.alive && p.online).length;
    return _center([
      Row(
        children: [
          EnFxTag('Soal ${s.q + 1} / ${m.qCount}'),
          const SizedBox(width: 8),
          if (m.mode == MultiMode.survival) EnFxTag('${r.players.value.where((p) => p.alive).length} bertahan', color: EnFx.teal),
          const Spacer(),
          EnFxPill('${r.answered.value}/$need menjawab', icon: Icons.how_to_vote_rounded),
          const SizedBox(width: 10),
          MultiCountdown(pin: r.pin, endsAt: s.endsAt, durMs: s.dur, size: 58),
        ],
      ),
      const SizedBox(height: 16),
      Text(q?.q ?? '…', textAlign: TextAlign.center, style: EnFx.h(24)),
      const SizedBox(height: 20),
      if (q != null)
        MultiOptionGrid(
          options: q.options,
          item: (i) => MultiOptionButton(index: i, text: q.options[i], minHeight: 76),
        ),
    ]);
  }

  // ------------------------------------------------------------------ jawaban + skor
  Widget _reveal(MultiMeta m, MultiState s) {
    final MultiPublicQ? q = r.question.value;
    final MultiReveal? rv = r.reveal.value;
    final int total = rv?.counts.fold<int>(0, (a, b) => a + b) ?? 0;
    final List<MultiPlayer> ps = r.players.value;
    final int out = ps.where((p) => !p.alive && p.lastQ == s.q).length;
    return _center([
      Text(q?.q ?? '', textAlign: TextAlign.center, style: EnFx.h(19)),
      const SizedBox(height: 14),
      if (q != null && rv != null)
        for (int i = 0; i < q.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: MultiOptionButton(index: i, text: q.options[i], state: i == rv.correct ? true : null, dim: i != rv.correct, minHeight: 52),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(minHeight: 14, value: total == 0 ? 0 : (i < rv.counts.length ? rv.counts[i] : 0) / total, backgroundColor: EnFx.line, color: MultiOpt.color(i)),
                  ),
                ),
                SizedBox(width: 40, child: Text(' ${i < rv.counts.length ? rv.counts[i] : 0}', style: EnFx.h(14))),
              ],
            ),
          ),
      if (m.mode == MultiMode.survival && out > 0)
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Text(
            '$out pemain tersingkir di soal ini · ${ps.where((p) => p.alive).length} masih bertahan',
            textAlign: TextAlign.center,
            style: EnFx.t(13, color: EnFx.bad, w: FontWeight.w600),
          ),
        ),
      const SizedBox(height: 10),
      EnFxLabel('5 besar'),
      for (int i = 0; i < ps.length && i < 5; i++)
        MultiRankRow(
          rank: i + 1,
          p: ps[i],
          trailing: ps[i].lastQ == s.q && ps[i].lastGain > 0
              ? Text(
                  '+${ps[i].lastGain}',
                  style: EnFx.t(12, color: EnFx.good, w: FontWeight.w700),
                )
              : null,
        ),
    ]);
  }

  // ------------------------------------------------------------------ akhir
  Widget _end(MultiMeta m) {
    final List<MultiPlayer> ps = m.mode == MultiMode.survival ? ([...r.players.value]..sort((a, b) => a.alive != b.alive ? (a.alive ? -1 : 1) : b.score.compareTo(a.score))) : r.players.value;
    return _center([
      Text(m.mode == MultiMode.survival ? 'Yang bertahan sampai akhir' : 'Podium', textAlign: TextAlign.center, style: EnFx.h(20)),
      const SizedBox(height: 8),
      MultiPodium(top: ps.take(3).toList()),
      const SizedBox(height: 14),
      for (int i = 0; i < ps.length; i++) MultiRankRow(rank: i + 1, p: ps[i]),
    ]);
  }
}

// ============================================================================
// PEMAIN
// ============================================================================
class MultiPlayerScreen extends StatefulWidget {
  final MultiRoom room;
  const MultiPlayerScreen({super.key, required this.room});
  @override
  State<MultiPlayerScreen> createState() => _MultiPlayerScreenState();
}

class _MultiPlayerScreenState extends State<MultiPlayerScreen> {
  MultiRoom get r => widget.room;
  late final Listenable _all = Listenable.merge([r.meta, r.state, r.players, r.question, r.reveal, r.myAnswer, r.gone]);

  @override
  void dispose() {
    r.leave();
    super.dispose();
  }

  Future<void> _exit() async {
    final bool done = r.state.value.status == 'end' || r.gone.value != null;
    final bool ok = done || await AddonDialog.confirm(context, title: 'Keluar dari ruang?', message: 'Anda bisa masuk lagi dengan PIN yang sama — skor tetap tersimpan.', confirmText: 'Keluar');
    if (ok && mounted) Navigator.of(context).pop();
  }

  MultiPlayer? get _me => r.players.value.where((p) => p.uid == r.me.uid).firstOrNull;
  int get _rank => r.players.value.indexWhere((p) => p.uid == r.me.uid) + 1;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: ListenableBuilder(
        listenable: _all,
        builder: (_, __) {
          final MultiMeta? m = r.meta.value;
          final MultiState s = r.state.value;
          final MultiPlayer? me = _me;
          return MultiScaffold(
            title: m == null ? 'Ruang ${r.pin}' : '${m.mode.label} · ${m.title}',
            onBack: _exit,
            actions: [if (me != null) EnFxPill('${me.score}', icon: Icons.star_rounded, color: const Color(0xFFF59E0B))],
            body: r.gone.value != null
                ? _message(Icons.logout_rounded, r.gone.value!, action: 'Kembali', onAction: () => Navigator.of(context).pop())
                : (m == null
                      ? const Center(child: CircularProgressIndicator())
                      : switch (s.status) {
                          'question' => _question(m, s, me),
                          'reveal' => _reveal(m, s, me),
                          'end' => _end(m, me),
                          _ => _lobby(m, s, me),
                        }),
          );
        },
      ),
    );
  }

  Widget _message(IconData icon, String text, {String? sub, String? action, VoidCallback? onAction}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: EnFx.orange),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: EnFx.h(17)),
            if (sub != null) ...[const SizedBox(height: 6), Text(sub, textAlign: TextAlign.center, style: EnFx.t(13))],
            if (action != null) ...[const SizedBox(height: 16), EnFxButton(action, primary: true, onTap: onAction)],
          ],
        ),
      ),
    );
  }

  Widget _lobby(MultiMeta m, MultiState s, MultiPlayer? me) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MultiAvatar(name: r.me.name, photo: r.me.photo, size: 84),
            const SizedBox(height: 12),
            Text('Anda sudah masuk!', style: EnFx.h(20)),
            const SizedBox(height: 4),
            Text(
              r.me.name,
              style: EnFx.t(14, color: EnFx.body, w: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                EnFxTag('PIN ${r.pin}'),
                EnFxTag('${r.players.value.length} pemain'),
                EnFxTag('${m.qCount} soal'),
                if (m.mode == MultiMode.survival) EnFxTag('salah = tersingkir', color: EnFx.bad),
              ],
            ),
            const SizedBox(height: 18),
            Text(s.hostOnline ? 'Menunggu ${m.hostName.isEmpty ? 'tuan rumah' : m.hostName} memulai…' : 'Tuan rumah sedang terputus, tunggu sebentar…', textAlign: TextAlign.center, style: EnFx.t(13)),
            const SizedBox(height: 10),
            const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3)),
          ],
        ),
      ),
    );
  }

  Widget _question(MultiMeta m, MultiState s, MultiPlayer? me) {
    final MultiPublicQ? q = r.question.value;
    final int? mine = r.myAnswer.value;
    final bool out = me != null && !me.alive;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
      children: [
        Row(
          children: [
            EnFxTag('Soal ${s.q + 1} / ${m.qCount}'),
            if (out) ...[const SizedBox(width: 6), EnFxTag('menonton', color: EnFx.sub)],
            const Spacer(),
            MultiCountdown(pin: r.pin, endsAt: s.endsAt, durMs: s.dur, size: 50),
          ],
        ),
        const SizedBox(height: 12),
        Text(q?.q ?? '…', style: EnFx.h(19)),
        const SizedBox(height: 16),
        if (q != null)
          MultiOptionGrid(
            options: q.options,
            item: (i) => MultiOptionButton(
              index: i,
              text: q.options[i],
              minHeight: 72,
              selected: mine == i,
              dim: mine != null && mine != i,
              onTap: (out || mine != null) ? null : () => r.answer(i),
            ),
          ),
        const SizedBox(height: 14),
        if (out)
          Text('Anda sudah tersingkir — tetap bisa menonton sampai akhir.', textAlign: TextAlign.center, style: EnFx.t(13))
        else if (mine != null)
          Text(
            'Jawaban terkirim! Tunggu yang lain…',
            textAlign: TextAlign.center,
            style: EnFx.t(13, color: EnFx.body, w: FontWeight.w600),
          ),
      ],
    );
  }

  Widget _reveal(MultiMeta m, MultiState s, MultiPlayer? me) {
    final MultiPublicQ? q = r.question.value;
    final MultiReveal? rv = r.reveal.value;
    final bool answeredThis = me != null && me.lastQ == s.q;
    final bool ok = answeredThis && (me?.lastOk ?? false);
    final bool justOut = m.mode == MultiMode.survival && me != null && !me.alive && me.lastQ == s.q && !me.lastOk;
    final String right = q != null && rv != null && rv.correct >= 0 && rv.correct < q.options.length ? q.options[rv.correct] : '';
    return _message(
      justOut ? Icons.heart_broken_rounded : (ok ? Icons.check_circle_rounded : Icons.cancel_rounded),
      justOut ? 'Anda tersingkir!' : (ok ? 'Benar! +${me?.lastGain ?? 0}' : (r.myAnswer.value == null ? 'Waktu habis' : 'Belum tepat')),
      sub: [
        if (right.isNotEmpty) 'Jawaban: $right',
        if (me != null) 'Peringkat $_rank dari ${r.players.value.length} · skor ${me.score}',
        if (me != null && me.streak >= 2) '🔥 ${me.streak} benar beruntun',
      ].join('\n'),
    );
  }

  Widget _end(MultiMeta m, MultiPlayer? me) {
    final List<MultiPlayer> ps = m.mode == MultiMode.survival ? ([...r.players.value]..sort((a, b) => a.alive != b.alive ? (a.alive ? -1 : 1) : b.score.compareTo(a.score))) : r.players.value;
    final int rank = ps.indexWhere((p) => p.uid == r.me.uid) + 1;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
      children: [
        Text(rank == 1 ? 'Juara 1! 🏆' : (rank > 0 ? 'Peringkat $rank dari ${ps.length}' : 'Permainan selesai'), textAlign: TextAlign.center, style: EnFx.h(20)),
        const SizedBox(height: 8),
        MultiPodium(top: ps.take(3).toList()),
        const SizedBox(height: 12),
        for (int i = 0; i < ps.length && i < 10; i++) MultiRankRow(rank: i + 1, p: ps[i], me: ps[i].uid == r.me.uid),
        if (rank > 10 && me != null) MultiRankRow(rank: rank, p: me, me: true),
        const SizedBox(height: 12),
        EnFxButton('Selesai', icon: Icons.check_rounded, primary: true, expand: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}
