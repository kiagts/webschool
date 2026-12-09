// ============================================================================
// ENGINE ARENA (id "arena") — ajang bertanding siswa.
//   Pilih set soal → pilih mode:
//   Duel Satu Layar · Lawan Komputer · Duel Online (cari lawan / tantang teman /
//   komputer bila tidak ada lawan) · Kuis Langsung · Bertahan Hidup · Balapan ·
//   Cerdas Cermat. Gabung PIN untuk semua mode ruang. Papan peringkat Firestore.
// Format: models/marketplace/addon/arena_format.dart. Tanpa setState.
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/arena_format.dart';

import '../../widgets/addon_notify.dart';
import '../engine_api.dart';
import 'arena_fx.dart';
import '../play/multi/duel_local_screen.dart';
import '../play/multi/multi_hub_screen.dart';
import '../play/multi/multi_live_screens.dart';
import '../play/multi/multi_room.dart';
import 'arena_bot_screen.dart';
import 'arena_cc.dart';
import 'arena_duel.dart';
import 'arena_leaderboard.dart';
import 'arena_points.dart';
import 'arena_race.dart';

/// Ubah soal Arena → soal ruang (MultiQuestion).
List<MultiQuestion> arenaToMulti(List<ArenaQ> qs) => [for (final ArenaQ q in qs) MultiQuestion(q.q, q.options, q.answer)];

/// Ambil [n] soal acak tanpa berulang.
List<ArenaQ> arenaPick(ArenaSet s, int n) => (List<ArenaQ>.from(s.questions)..shuffle(math.Random())).take(n.clamp(1, s.questions.length)).toList();

class ArenaEngine extends StatefulWidget {
  final AddonEngineContext ctx;
  const ArenaEngine({super.key, required this.ctx});

  @override
  State<ArenaEngine> createState() => _ArenaEngineState();
}

class _ArenaEngineState extends State<ArenaEngine> {
  late final ArenaPack _ap = ArenaPack.from(widget.ctx.pack);
  late final List<ArenaSet> _sets = [..._ap.sets, if (_ap.sets.length > 1) _ap.all];
  final ValueNotifier<int> _set = ValueNotifier<int>(0);
  final ValueNotifier<bool> _busy = ValueNotifier<bool>(false);

  String get _arenaId => widget.ctx.addon.id ?? _ap.id;
  String get _title => widget.ctx.addon.title ?? _ap.title;
  ArenaSet get _cur => _sets[_set.value.clamp(0, _sets.length - 1)];
  Future<ArenaRankEntry?>? _rankFuture;

  void _refreshRank() {
    final MultiMe? me = multiMe();
    _rankFuture = (_points && me != null) ? ArenaPoints.mine(ArenaPoints.board(arenaId: _arenaId, weekly: true), me.uid) : null;
  }

  @override
  void initState() {
    super.initState();
    _refreshRank();
  }

  @override
  void didUpdateWidget(covariant ArenaEngine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ctx.addon.id != widget.ctx.addon.id) _refreshRank();
  }

  @override
  void dispose() {
    _set.dispose();
    _busy.dispose();
    super.dispose();
  }

  static const Map<String, (IconData, Color, String)> _modeUi = {
    ArenaMode.duelLocal: (Icons.people_alt_rounded, Color(0xFF6EE7B7), 'Berdua di satu HP'),
    ArenaMode.bot: (Icons.smart_toy_rounded, Color(0xFFA5B4FC), 'Latihan sendiri, tanpa internet'),
    ArenaMode.duelOnline: (Icons.sports_mma_rounded, Color(0xFFF9A8D4), 'Lawan teman atau pemain lain'),
    ArenaMode.live: (Icons.bolt_rounded, Color(0xFFFDBA74), 'Dipandu guru, main sekelas'),
    ArenaMode.survival: (Icons.local_fire_department_rounded, Color(0xFFFDA4AF), 'Salah sekali langsung keluar'),
    ArenaMode.race: (Icons.flag_rounded, Color(0xFF7DD3FC), 'Siapa paling cepat dan tepat'),
    ArenaMode.cc: (Icons.notifications_active_rounded, Color(0xFFFDE68A), 'Main beregu pakai bel'),
  };

  bool get _points => _ap.settings.points;

  @override
  Widget build(BuildContext context) {
    if (_ap.sets.isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Arena ini belum punya set soal.', style: ArenaFx.t(14))));
    }
    return ArenaBackground(
      child: Stack(children: [
      ValueListenableBuilder<int>(
        valueListenable: _set,
        builder: (ctx, si, __) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 32), children: [
              _header(ctx),
              const SizedBox(height: 14),
              const MultiJoinButton(),
              const SizedBox(height: 10),
              ArenaLabel('Set soal', trailing: '${_cur.questions.length} soal'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (int i = 0; i < _sets.length; i++) ArenaChip('${_sets[i].title} · ${_sets[i].questions.length}', selected: i == si, onTap: () => _set.value = i),
              ]),
              const SizedBox(height: 22),
              ArenaLabel('Pilih mode'),
              for (final String m in _ap.settings.modes) _modeCard(ctx, m),
            ]),
          ),
        ),
      ),
      ValueListenableBuilder<bool>(
        valueListenable: _busy,
        builder: (_, b, __) => b ? const ColoredBox(color: Color(0x55000000), child: Center(child: CircularProgressIndicator())) : const SizedBox.shrink(),
      ),
    ]),
    );
  }

  Widget _header(BuildContext ctx) {
    final ArenaPlayer? me = arenaPlayer();
    return ArenaPanel(
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(gradient: ArenaFx.grad, borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.emoji_events_rounded, color: ArenaFx.onGrad, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ArenaFx.h(15)),
            const SizedBox(height: 2),
            if (_points && me != null)
              FutureBuilder<ArenaRankEntry?>(
                future: _rankFuture,
                builder: (_, s) => Text('${s.data?.points ?? 0} poin minggu ini · ${s.data?.wins ?? 0} menang', style: ArenaFx.t(12)),
              )
            else
              Text('${_ap.sets.length} set soal', style: ArenaFx.t(12)),
          ]),
        ),
        if (_points) ...[
          const SizedBox(width: 8),
          ArenaIconBtn(
            Icons.leaderboard_rounded,
            tooltip: 'Peringkat',
            onTap: () async {
              await ArenaLeaderboardScreen.open(ctx, arenaId: _arenaId, arenaTitle: _title);
              if (mounted) setState(_refreshRank);
            },
          ),
        ],
      ]),
    );
  }

  Widget _modeCard(BuildContext ctx, String m) {
    final (IconData icon, Color c, String sub) = _modeUi[m] ?? (Icons.extension_rounded, ArenaFx.lavender, '');
    return ArenaTile(icon: icon, title: ArenaMode.label(m), subtitle: sub, color: c, onTap: () => _start(ctx, m));
  }

  // ------------------------------------------------------------------ mulai
  Future<void> _start(BuildContext ctx, String mode) async {
    final ArenaSet set = _cur;
    final ArenaSetup? s = await ArenaSetupSheet.show(ctx, mode: mode, available: set.questions.length, settings: _ap.settings);
    if (s == null || !ctx.mounted) return;
    final List<ArenaQ> qs = arenaPick(set, s.count);
    final String title = set.id == '_all' ? _title : set.title;
    final String? pointsArena = _points ? _arenaId : null;
    bool played = false;
    if (mode == ArenaMode.duelLocal) {
      await DuelLocalScreen.open(ctx, title: title, questions: arenaToMulti(qs), count: qs.length, seconds: s.seconds);
      played = true;
    } else if (mode == ArenaMode.bot) {
      await ArenaBotScreen.open(ctx, title: title, questions: qs, seconds: s.seconds, level: s.level, arenaId: pointsArena);
      played = true;
    } else if (mode == ArenaMode.duelOnline) {
      await ArenaDuelLobby.open(ctx, arenaId: _arenaId, setId: set.id, title: title, questions: qs, seconds: s.seconds, botLevel: _ap.settings.bot, points: _points);
      played = true;
    } else {
      final MultiMe? me = multiMe();
      if (me == null) {
        AddonNotify.warning(ctx, 'Masuk ke akun dulu untuk membuat ruang.');
        return;
      }
      _busy.value = true;
      try {
        switch (mode) {
          case ArenaMode.live:
          case ArenaMode.survival:
            final MultiRoom room = await MultiRoom.create(
              me: me,
              mode: mode == ArenaMode.survival ? MultiMode.survival : MultiMode.live,
              title: title,
              questions: arenaToMulti(qs),
              qTime: s.seconds,
              max: _ap.settings.maxPlayers,
              arena: pointsArena ?? '',
            );
            _busy.value = false;
            if (ctx.mounted) {
              await Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => MultiHostScreen(room: room)));
              played = true;
            }
          case ArenaMode.race:
            final RaceRoom room = await RaceRoom.create(me: me, title: title, questions: qs, seconds: s.seconds, max: _ap.settings.maxPlayers, arena: pointsArena ?? '');
            _busy.value = false;
            if (ctx.mounted) {
              await Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => RaceHostScreen(room: room)));
              played = true;
            }
          case ArenaMode.cc:
            final CcRoom room = await CcRoom.create(me: me, title: title, questions: qs, seconds: s.seconds, teams: s.teams, max: _ap.settings.maxPlayers, arena: pointsArena ?? '');
            _busy.value = false;
            if (ctx.mounted) {
              await Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => CcHostScreen(room: room)));
              played = true;
            }
        }
      } catch (e, st) {
        FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st, library: 'Arena', context: ErrorDescription('Ruang gagal dibuat')));
        if (ctx.mounted) AddonNotify.error(ctx, multiFriendly(e), title: 'Ruang gagal dibuat');
      } finally {
        if (mounted) _busy.value = false;
      }
    }
    if (played && mounted) {
      widget.ctx.onScore(_cur.id, 1, 1);
      setState(_refreshRank);
    }
  }
}

// ============================================================================
// LEMBAR ATUR PERTANDINGAN
// ============================================================================
class ArenaSetup {
  final int count, seconds, teams;
  final String level;
  const ArenaSetup(this.count, this.seconds, this.level, this.teams);
}

class ArenaSetupSheet extends StatefulWidget {
  final String mode;
  final int available;
  final ArenaSettings settings;
  const ArenaSetupSheet._({required this.mode, required this.available, required this.settings});

  static Future<ArenaSetup?> show(BuildContext context, {required String mode, required int available, required ArenaSettings settings}) => showModalBottomSheet<ArenaSetup>(
        context: context,
        isScrollControlled: true,
        backgroundColor: ArenaFx.sheet,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
        builder: (_) => ArenaSetupSheet._(mode: mode, available: available, settings: settings),
      );

  @override
  State<ArenaSetupSheet> createState() => _ArenaSetupSheetState();
}

class _ArenaSetupSheetState extends State<ArenaSetupSheet> {
  late final ValueNotifier<int> _count = ValueNotifier<int>(math.min(widget.settings.count, widget.available));
  late final ValueNotifier<int> _sec = ValueNotifier<int>(widget.settings.seconds);
  late final ValueNotifier<String> _level = ValueNotifier<String>(widget.settings.bot);
  final ValueNotifier<int> _teams = ValueNotifier<int>(2);

  @override
  void dispose() {
    for (final ChangeNotifier n in [_count, _sec, _level, _teams]) {
      n.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int maxQ = widget.available;
    final List<int> counts = <int>{for (final int n in [5, 10, 15, 20, 30]) if (n <= maxQ) n, if (maxQ < 30) maxQ, widget.settings.count.clamp(1, maxQ)}.toList()..sort();
    final List<int> secs = <int>{10, 15, 20, 30, widget.settings.seconds}.toList()..sort();
    final bool race = widget.mode == ArenaMode.race;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: ListenableBuilder(
          listenable: Listenable.merge([_count, _sec, _level, _teams]),
          builder: (_, __) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(gradient: ArenaFx.grad, borderRadius: BorderRadius.circular(3)))),
            const SizedBox(height: 12),
            Text('Atur ${ArenaMode.label(widget.mode)}', style: ArenaFx.h(15)),
            const SizedBox(height: 12),
            ArenaLabel('Jumlah soal', trailing: 'tersedia $maxQ'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final int n in counts) ArenaChip('$n', selected: _count.value == n, onTap: () => _count.value = n),
            ]),
            const SizedBox(height: 12),
            ArenaLabel(race ? 'Rata-rata waktu per soal (batas waktu total)' : 'Waktu per soal'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final int s in secs) ArenaChip('$s detik', selected: _sec.value == s, onTap: () => _sec.value = s),
            ]),
            if (widget.mode == ArenaMode.bot) ...[
              const SizedBox(height: 12),
              ArenaLabel('Tingkat komputer'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final String l in const ['mudah', 'sedang', 'sulit']) ArenaChip(l[0].toUpperCase() + l.substring(1), selected: _level.value == l, onTap: () => _level.value = l),
              ]),
            ],
            if (widget.mode == ArenaMode.cc) ...[
              const SizedBox(height: 12),
              ArenaLabel('Jumlah regu'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final int t in const [2, 3, 4]) ArenaChip('$t regu', selected: _teams.value == t, onTap: () => _teams.value = t),
              ]),
            ],
            const SizedBox(height: 18),
            ArenaButton(
              const {ArenaMode.duelLocal: 'Mulai duel', ArenaMode.bot: 'Mulai', ArenaMode.duelOnline: 'Lanjut'}[widget.mode] ?? 'Buat ruang',
              icon: Icons.play_arrow_rounded,
              primary: true,
              expand: true,
              height: 50,
              onTap: () => Navigator.of(context).pop(ArenaSetup(_count.value.clamp(1, maxQ), _sec.value, _level.value, _teams.value)),
            ),
          ]),
        ),
      ),
    );
  }
}
