// ============================================================================
// ARENA — PAPAN PERINGKAT: Minggu ini / Sepanjang waktu · Sekolahku / Nasional
// · Arena ini / Semua Arena. Tanpa setState (ValueNotifier + FutureBuilder).
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'arena_fx.dart';
import '../play/multi/multi_widgets.dart';
import 'arena_points.dart';

class ArenaLeaderboardScreen extends StatefulWidget {
  final String arenaId, arenaTitle;
  const ArenaLeaderboardScreen({super.key, required this.arenaId, required this.arenaTitle});

  static Future<void> open(BuildContext context, {required String arenaId, required String arenaTitle}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ArenaLeaderboardScreen(arenaId: arenaId, arenaTitle: arenaTitle)));

  @override
  State<ArenaLeaderboardScreen> createState() => _ArenaLeaderboardScreenState();
}

class _ArenaLeaderboardScreenState extends State<ArenaLeaderboardScreen> {
  final ValueNotifier<int> _period = ValueNotifier<int>(0); // 0 minggu ini, 1 sepanjang waktu
  final ValueNotifier<int> _scope = ValueNotifier<int>(0); // 0 sekolahku, 1 nasional
  final ValueNotifier<int> _which = ValueNotifier<int>(0); // 0 arena ini, 1 semua arena
  late final ArenaPlayer? _me = arenaPlayer();
  late final Listenable _all = Listenable.merge([_period, _scope, _which]);

  @override
  void initState() {
    super.initState();
    if ((_me?.schoolId ?? '').isEmpty) _scope.value = 1; // sekolah tidak diketahui → nasional
  }

  @override
  void dispose() {
    _period.dispose();
    _scope.dispose();
    _which.dispose();
    super.dispose();
  }

  String get _board => ArenaPoints.board(
        arenaId: _which.value == 0 ? widget.arenaId : null,
        weekly: _period.value == 0,
        school: _scope.value == 0 ? (_me?.schoolId ?? '') : '',
      );

  Future<({List<ArenaRankEntry> top, ArenaRankEntry? mine})> _load(String board) async {
    final List<ArenaRankEntry> top = await ArenaPoints.top(board);
    ArenaRankEntry? mine;
    if (_me != null && !top.any((e) => e.uid == _me!.uid)) mine = await ArenaPoints.mine(board, _me!.uid);
    return (top: top, mine: mine);
  }

  @override
  Widget build(BuildContext context) {
    final bool hasSchool = (_me?.schoolId ?? '').isNotEmpty;
    return MultiScaffold(
      title: 'Papan Peringkat',
      onBack: () => Navigator.of(context).maybePop(),
      body: ListenableBuilder(
        listenable: _all,
        builder: (_, __) {
          final String board = _board;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            _hero(),
            const SizedBox(height: 16),
            ArenaSegment(items: const ['Minggu ini', 'Sepanjang waktu'], value: _period.value, onChanged: (i) => _period.value = i),
            const SizedBox(height: 10),
            if (hasSchool) ...[
              ArenaSegment(items: [_me!.schoolName.isEmpty ? 'Sekolahku' : _me!.schoolName, 'Nasional'], value: _scope.value, onChanged: (i) => _scope.value = i),
              const SizedBox(height: 10),
            ],
            ArenaSegment(items: [widget.arenaTitle, 'Semua Arena'], value: _which.value, onChanged: (i) => _which.value = i),
            const SizedBox(height: 18),
            FutureBuilder<({List<ArenaRankEntry> top, ArenaRankEntry? mine})>(
              key: ValueKey<String>(board),
              future: _load(board),
              builder: (_, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()));
                }
                if (snap.hasError) {
                  return ArenaPanel(child: Text('Papan peringkat belum bisa dimuat. Periksa internet lalu coba lagi.', style: ArenaFx.t(13)));
                }
                final List<ArenaRankEntry> top = snap.data?.top ?? const [];
                final ArenaRankEntry? mine = snap.data?.mine;
                if (top.isEmpty) {
                  return ArenaPanel(
                    padding: const EdgeInsets.all(24),
                    child: Column(children: [
                      const _Trophy3D(size: 72),
                      const SizedBox(height: 12),
                      Text('Belum ada poin di papan ini', style: ArenaFx.h(15)),
                      const SizedBox(height: 4),
                      Text('Main di Arena untuk mulai mengumpulkan poin.', textAlign: TextAlign.center, style: ArenaFx.t(13)),
                    ]),
                  );
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ArenaPodium3D(entries: [for (final ArenaRankEntry e in top.take(3)) (name: e.name, photo: e.photo, value: '${e.points} poin')]),
                  const SizedBox(height: 18),
                  for (int i = 3; i < top.length; i++) _row3D(i + 1, top[i], top[i].uid == _me?.uid, i - 3),
                  if (top.length <= 3)
                    for (int i = 0; i < top.length; i++)
                      if (top[i].uid == _me?.uid) _row3D(i + 1, top[i], true, 0),
                  if (mine != null) ...[
                    const SizedBox(height: 8),
                    Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text('Posisimu (di luar 50 besar)', style: ArenaFx.t(12, w: FontWeight.w600))),
                    _row3D(null, mine, true, 0),
                  ],
                  const SizedBox(height: 14),
                  Text('Poin = jawaban benar + bonus menang. Duel Satu Layar tidak memberi poin. Papan mingguan dimulai ulang setiap Senin.', textAlign: TextAlign.center, style: ArenaFx.t(11.5)),
                ]);
              },
            ),
          ]);
        },
      ),
    );
  }

  Widget _hero() {
    final String scope = [
      _period.value == 0 ? 'Minggu ini' : 'Sepanjang waktu',
      _scope.value == 0 && (_me?.schoolId ?? '').isNotEmpty ? (_me!.schoolName.isEmpty ? 'Sekolahku' : _me!.schoolName) : 'Nasional',
      _which.value == 0 ? widget.arenaTitle : 'Semua Arena',
    ].join(' · ');
    return ArenaPanel(
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        const _Trophy3D(size: 50),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Papan Peringkat', style: ArenaFx.h(16)),
            const SizedBox(height: 4),
            Text(scope, maxLines: 2, overflow: TextOverflow.ellipsis, style: ArenaFx.t(12.5)),
          ]),
        ),
      ]),
    );
  }

  /// Kartu peringkat 3D: lapisan belakang berwarna + kartu kaca miring sedikit.
  Widget _row3D(int? rank, ArenaRankEntry e, bool me, int order) {
    final Color c = me ? ArenaFx.lavender : ArenaFx.pastels[((rank ?? 4) - 1) % ArenaFx.pastels.length];
    final Widget card = Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
      decoration: BoxDecoration(
        gradient: me
            ? LinearGradient(colors: [ArenaFx.lavender.withOpacity(ArenaFx.dark ? 0.45 : 0.40), ArenaFx.sky.withOpacity(ArenaFx.dark ? 0.35 : 0.32)])
            : null,
        color: me ? null : (ArenaFx.dark ? ArenaFx.surface.withOpacity(0.95) : Colors.white.withOpacity(0.95)),
        borderRadius: BorderRadius.circular(22),
        boxShadow: ArenaFx.soft(0.6),
      ),
      child: Row(children: [
        _Gem(text: rank == null ? '–' : '$rank', color: c),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: ArenaFx.gradOf(c)),
          child: MultiAvatar(name: e.name, photo: e.photo, size: 32),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.name + (me ? ' (kamu)' : ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: ArenaFx.h(14.5)),
            const SizedBox(height: 2),
            Text([if (e.schoolName.isNotEmpty) e.schoolName, '${e.matches} main · ${e.wins} menang'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: ArenaFx.t(11.5)),
          ]),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${e.points}', style: ArenaFx.h(14.5)),
          Text('poin', style: ArenaFx.t(10.5)),
        ]),
      ]),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + math.min(order, 10) * 45),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: child)),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Stack(clipBehavior: Clip.none, children: [
          // lapisan belakang (memberi kesan tebal/3D)
          Positioned.fill(
            top: 5,
            bottom: -4,
            child: DecoratedBox(decoration: BoxDecoration(gradient: ArenaFx.gradOf(c), borderRadius: BorderRadius.circular(22))),
          ),
          Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateX(-0.05),
            child: card,
          ),
        ]),
      ),
    );
  }
}

/// Lencana peringkat berbentuk permata (belah ketupat) gradien pastel.
class _Gem extends StatelessWidget {
  final String text;
  final Color color;
  const _Gem({required this.text, required this.color});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 34,
      child: Stack(alignment: Alignment.center, children: [
        Transform.rotate(
          angle: math.pi / 4,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(gradient: ArenaFx.gradOf(color), borderRadius: BorderRadius.circular(7)),
          ),
        ),
        Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ArenaFx.onGrad)),
      ]),
    );
  }
}

/// Piala 3D: lapisan bertumpuk + pendar, sedikit mengambang.
class _Trophy3D extends StatefulWidget {
  final double size;
  const _Trophy3D({required this.size});
  @override
  State<_Trophy3D> createState() => _Trophy3DState();
}

class _Trophy3DState extends State<_Trophy3D> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double s = widget.size;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final double k = Curves.easeInOut.transform(_c.value);
        return Transform.translate(
          offset: Offset(0, -4 * k),
          child: Container(
            width: s,
            height: s,
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFF1B8), Color(0xFFFCD34D), Color(0xFFF9A8D4)]),
              borderRadius: BorderRadius.circular(s * 0.32),
              boxShadow: ArenaFx.glow(const Color(0xFFFCD34D), 0.35 + 0.25 * k),
            ),
            child: Stack(alignment: Alignment.center, children: [
              Transform.translate(offset: const Offset(2, 3), child: Icon(Icons.emoji_events_rounded, size: s * 0.6, color: const Color(0xFFB45309).withOpacity(0.35))),
              Icon(Icons.emoji_events_rounded, size: s * 0.6, color: Colors.white),
            ]),
          ),
        );
      },
    );
  }
}
