// ============================================================================
// ARENA — BALAPAN (Realtime Database)
// ----------------------------------------------------------------------------
//   rooms/{pin}  meta    mode:"race", host, hostName, title, arena, qCount, max,
//                        limit (detik total), locked, createdAt, expiresAt
//                state   status (lobby|run|end), startAt, endsAt
//                questions/{i}  { q, o:[…], a }
//                players/{uid}  name, photo, done, correct, wrong, fin, online
//                kicked/{uid}   true
// Setiap pemain mengerjakan soal dengan kecepatannya sendiri. Salah = beku 2 detik.
// Peringkat: paling banyak benar → lebih dulu selesai → lebih banyak dikerjakan.
// Tuan rumah (guru/proyektor) memantau lintasan. Tanpa setState.
// ============================================================================

import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/arena_format.dart';

import '../../widgets/addon_notify.dart';
import 'arena_fx.dart';
import '../play/multi/multi_db.dart';
import '../play/multi/multi_room.dart';
import '../play/multi/multi_widgets.dart';
import 'arena_duel.dart' show DuelQ;
import 'arena_points.dart';

int _i(Object? v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;

class RacePlayer {
  final String uid, name;
  final String? photo;
  final int done, correct, wrong, fin;
  final bool online;
  const RacePlayer(this.uid, this.name, this.photo, this.done, this.correct, this.wrong, this.fin, this.online);
  static RacePlayer of(String uid, Map v) => RacePlayer(uid, '${v['name'] ?? 'Pemain'}', v['photo'] as String?, _i(v['done']), _i(v['correct']), _i(v['wrong']), _i(v['fin']), v['online'] != false);
  bool get finished => fin > 0;
}

int _cmp(RacePlayer a, RacePlayer b) {
  if (a.correct != b.correct) return b.correct.compareTo(a.correct);
  if (a.finished != b.finished) return a.finished ? -1 : 1;
  if (a.finished && a.fin != b.fin) return a.fin.compareTo(b.fin);
  if (a.done != b.done) return b.done.compareTo(a.done);
  return a.wrong.compareTo(b.wrong);
}

class RaceRoom {
  RaceRoom._(this.pin, this.me, this.isHost) : _ref = MultiDb.room(pin);

  final int pin;
  final MultiMe me;
  final bool isHost;
  final DatabaseReference _ref;

  final ValueNotifier<Map<String, Object?>> meta = ValueNotifier<Map<String, Object?>>(const {});
  final ValueNotifier<Map<String, int>> state = ValueNotifier<Map<String, int>>(const {}); // status di [status]
  final ValueNotifier<String> status = ValueNotifier<String>('lobby');
  final ValueNotifier<List<RacePlayer>> players = ValueNotifier<List<RacePlayer>>(const []);
  final ValueNotifier<String?> gone = ValueNotifier<String?>(null);
  List<DuelQ> questions = const [];

  final List<StreamSubscription<DatabaseEvent>> _subs = <StreamSubscription<DatabaseEvent>>[];
  Timer? _endTimer;
  bool _disposed = false;

  String get title => '${meta.value['title'] ?? 'Balapan'}';
  String get arena => '${meta.value['arena'] ?? ''}';
  int get qCount => questions.length;
  int get max => _i(meta.value['max'], 100);
  bool get locked => meta.value['locked'] == true;
  int get startAt => state.value['startAt'] ?? 0;
  int get endsAt => state.value['endsAt'] ?? 0;
  RacePlayer? get mine => players.value.where((p) => p.uid == me.uid).firstOrNull;

  // ------------------------------------------------------------------ buat & gabung
  static Future<RaceRoom> create({required MultiMe me, required String title, required List<ArenaQ> questions, required int seconds, int max = 100, String arena = ''}) async {
    final math.Random rnd = math.Random.secure();
    int pin = 0;
    for (int attempt = 0; attempt < 12 && pin == 0; attempt++) {
      final int p = 100000 + rnd.nextInt(900000);
      final TransactionResult r = await MultiDb.room(p).child('meta/host').runTransaction((Object? cur) => cur == null ? Transaction.success(me.uid) : Transaction.abort());
      if (r.committed) pin = p;
    }
    if (pin == 0) throw StateError('Gagal membuat PIN, coba lagi.');
    await MultiDb.ensureClock(pin);
    await MultiDb.room(pin).update({
      'meta/mode': 'race',
      'meta/hostName': me.name,
      'meta/title': title,
      'meta/arena': arena,
      'meta/qCount': questions.length,
      'meta/max': max.clamp(2, 100),
      'meta/limit': seconds * questions.length,
      'meta/locked': false,
      'meta/createdAt': ServerValue.timestamp,
      'meta/expiresAt': MultiDb.now(pin) + const Duration(hours: 3).inMilliseconds,
      'state': {'status': 'lobby'},
      'questions': {for (int i = 0; i < questions.length; i++) '$i': {'q': questions[i].q, 'o': questions[i].options, 'a': questions[i].answer}},
    });
    final RaceRoom r = RaceRoom._(pin, me, true);
    await r._listen();
    return r;
  }

  static Future<(RaceRoom?, String?)> join({required MultiMe me, required int pin}) async {
    await MultiDb.ensureClock(pin);
    final DatabaseReference ref = MultiDb.room(pin);
    final Object? m = (await ref.child('meta').get()).value;
    if (m is! Map || m['mode'] != 'race') return (null, 'Balapan dengan PIN itu tidak ditemukan.');
    if (_i(m['expiresAt']) > 0 && _i(m['expiresAt']) < MultiDb.now(pin)) return (null, 'Balapan ini sudah berakhir.');
    if (m['host'] == me.uid) {
      final RaceRoom r = RaceRoom._(pin, me, true);
      await r._listen();
      return (r, null);
    }
    if ((await ref.child('kicked/${me.uid}').get()).value == true) return (null, 'Kamu dikeluarkan dari balapan ini.');
    final Object? st = (await ref.child('state/status').get()).value;
    if (st == 'end') return (null, 'Balapan ini sudah selesai.');
    if ((await ref.child('players/${me.uid}').get()).value == null) {
      if (m['locked'] == true) return (null, 'Ruang dikunci oleh tuan rumah.');
      final int n = (await ref.child('players').get()).children.length;
      if (n >= _i(m['max'], 100)) return (null, 'Ruang penuh.');
      await ref.child('players/${me.uid}').set({'name': me.name, if (me.photo != null) 'photo': me.photo, 'done': 0, 'correct': 0, 'wrong': 0, 'fin': 0, 'online': true});
    }
    final RaceRoom r = RaceRoom._(pin, me, false);
    await r._listen();
    return (r, null);
  }

  Future<void> _listen() async {
    final Object? qv = (await _ref.child('questions').get()).value;
    final List<Object?> raw = qv is List ? qv : (qv is Map ? [for (int i = 0; i < qv.length; i++) qv['$i']] : const []);
    questions = [for (final Object? x in raw) DuelQ.of(x) ?? const DuelQ('', [], -1)];
    final FirebaseDatabase db = MultiDb.forPin(pin);
    _subs.add(db.ref('.info/connected').onValue.listen((e) {
      if (_disposed || e.snapshot.value != true || isHost) return;
      _ref.child('players/${me.uid}').get().then((s) {
        if (_disposed || s.value == null) return;
        _ref.child('players/${me.uid}/online').onDisconnect().set(false);
        _ref.child('players/${me.uid}/online').set(true);
      });
    }));
    _subs.add(_ref.child('meta').onValue.listen((e) {
      if (_disposed) return;
      final Object? v = e.snapshot.value;
      if (v is! Map) {
        if (status.value != 'end') gone.value ??= 'Ruang sudah ditutup oleh tuan rumah.';
        return;
      }
      meta.value = {for (final MapEntry<Object?, Object?> x in v.entries) '${x.key}': x.value};
    }));
    _subs.add(_ref.child('state').onValue.listen((e) {
      if (_disposed) return;
      final Object? v = e.snapshot.value;
      if (v is! Map) return;
      state.value = {'startAt': _i(v['startAt']), 'endsAt': _i(v['endsAt'])};
      status.value = '${v['status'] ?? 'lobby'}';
      if (isHost && status.value == 'run') {
        _endTimer?.cancel();
        _endTimer = Timer(Duration(milliseconds: math.max(0, endsAt - MultiDb.now(pin)) + 500), end);
      }
    }));
    _subs.add(_ref.child('players').onValue.listen((e) {
      if (_disposed) return;
      final Object? v = e.snapshot.value;
      if (v == null && status.value == 'end') return;
      final List<RacePlayer> l = <RacePlayer>[
        if (v is Map)
          for (final MapEntry<Object?, Object?> x in v.entries)
            if (x.value is Map) RacePlayer.of('${x.key}', x.value! as Map),
      ]..sort(_cmp);
      players.value = l;
      if (!isHost && status.value != 'lobby' && !l.any((p) => p.uid == me.uid) && gone.value == null) gone.value = 'Kamu dikeluarkan dari balapan.';
      // semua selesai → akhiri lebih cepat
      if (isHost && status.value == 'run' && l.isNotEmpty && l.every((p) => p.finished || !p.online)) unawaited(end());
    }));
  }

  // ------------------------------------------------------------------ tuan rumah
  Future<void> start() async {
    final int limit = _i(meta.value['limit'], 300);
    final int at = MultiDb.now(pin) + 3500; // hitung mundur 3 detik
    await _ref.child('state').set({'status': 'run', 'startAt': at, 'endsAt': at + limit * 1000});
  }

  Future<void> end() async {
    _endTimer?.cancel();
    if (status.value == 'end') return;
    await _ref.update({'state/status': 'end', 'meta/expiresAt': MultiDb.now(pin) + const Duration(minutes: 30).inMilliseconds});
  }

  Future<void> kick(String uid) => _ref.update({'kicked/$uid': true, 'players/$uid': null});
  Future<void> setLocked(bool v) => _ref.child('meta/locked').set(v);

  Future<void> close() async {
    _endTimer?.cancel();
    await _ref.remove();
  }

  // ------------------------------------------------------------------ pemain
  /// Jawab soal ke-[done] milik pemain ini. Mengembalikan true bila benar.
  Future<bool> answer(int choice) async {
    final RacePlayer? p = mine;
    if (p == null || status.value != 'run' || p.done >= qCount) return false;
    final bool ok = choice == questions[p.done].a;
    final int done = p.done + 1;
    // tampil langsung (optimistis), lalu kirim
    players.value = [for (final RacePlayer x in players.value) x.uid == me.uid ? RacePlayer(x.uid, x.name, x.photo, done, x.correct + (ok ? 1 : 0), x.wrong + (ok ? 0 : 1), x.fin, x.online) : x];
    await _ref.child('players/${me.uid}').update({
      'done': done,
      'correct': p.correct + (ok ? 1 : 0),
      'wrong': p.wrong + (ok ? 0 : 1),
      if (done >= qCount) 'fin': ServerValue.timestamp,
    });
    return ok;
  }

  Future<void> leave() async {
    if (!isHost) {
      try {
        await _ref.child('players/${me.uid}/online').onDisconnect().cancel();
        if (status.value != 'end' && gone.value == null) await _ref.child('players/${me.uid}/online').set(false);
      } catch (_) {}
    }
    dispose();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _endTimer?.cancel();
    for (final StreamSubscription<DatabaseEvent> s in _subs) {
      s.cancel();
    }
    for (final ChangeNotifier n in [meta, state, status, players, gone]) {
      n.dispose();
    }
  }
}

// ============================================================================
// LINTASAN (dipakai tuan rumah & pemain)
// ============================================================================
class _Track extends StatelessWidget {
  final List<RacePlayer> players;
  final int total;
  final String? meUid;
  final int limit;
  const _Track({required this.players, required this.total, this.meUid, this.limit = 100});
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (int i = 0; i < players.length && i < limit; i++)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(color: players[i].uid == meUid ? ArenaFx.selFill : ArenaFx.surface, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            SizedBox(width: 26, child: Text('${i + 1}', style: ArenaFx.h(13))),
            MultiAvatar(name: players[i].name, photo: players[i].photo, size: 28, faded: !players[i].online),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(players[i].name + (players[i].uid == meUid ? ' (kamu)' : ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ArenaFx.ink))),
                  if (players[i].finished) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.flag_rounded, size: 15, color: ArenaFx.good)),
                  Text('${players[i].correct} benar', style: ArenaFx.t(11.5, w: FontWeight.w700)),
                ]),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: total == 0 ? 0 : players[i].done / total),
                    duration: const Duration(milliseconds: 400),
                    builder: (_, v, __) => LinearProgressIndicator(minHeight: 8, value: v, backgroundColor: ArenaFx.line, color: MultiOpt.color(i)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
    ]);
  }
}

// ============================================================================
// TUAN RUMAH
// ============================================================================
class RaceHostScreen extends StatefulWidget {
  final RaceRoom room;
  const RaceHostScreen({super.key, required this.room});
  @override
  State<RaceHostScreen> createState() => _RaceHostScreenState();
}

class _RaceHostScreenState extends State<RaceHostScreen> {
  RaceRoom get r => widget.room;
  late final Listenable _all = Listenable.merge([r.meta, r.state, r.status, r.players]);

  @override
  void dispose() {
    r.dispose();
    super.dispose();
  }

  Future<void> _exit() async {
    final bool ok = r.status.value == 'end' || await AddonDialog.confirm(context, title: 'Tutup balapan?', message: 'Balapan berhenti untuk semua pemain dan ruang dihapus.', confirmText: 'Tutup', destructive: true);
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
          final String st = r.status.value;
          return MultiScaffold(
            title: 'Balapan · ${r.title}',
            onBack: _exit,
            actions: [
              ArenaPill('${r.players.value.length}/${r.max}', icon: Icons.groups_rounded),
              if (st != 'end') ...[
                const SizedBox(width: 6),
                ArenaIconBtn(r.locked ? Icons.lock_rounded : Icons.lock_open_rounded, tooltip: r.locked ? 'Ruang dikunci' : 'Kunci ruang', active: r.locked, size: 38, onTap: () => r.setLocked(!r.locked)),
              ],
            ],
            body: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (st == 'lobby') ...[
                      ArenaPanel(
                        child: Column(children: [
                          Text('Buka Arena → Gabung dengan PIN, lalu masukkan PIN ini', textAlign: TextAlign.center, style: ArenaFx.t(13, color: ArenaFx.body)),
                          const SizedBox(height: 10),
                          MultiPinText(r.pin, size: 52),
                          const SizedBox(height: 6),
                          Wrap(spacing: 6, children: [ArenaTag('${r.qCount} soal'), ArenaTag('batas ${(_i(r.meta.value['limit']) / 60).ceil()} menit'), ArenaTag('salah = beku 2 detik')]),
                        ]),
                      ),
                      const SizedBox(height: 14),
                      ArenaLabel('Pemain', trailing: r.players.value.isEmpty ? 'belum ada' : 'ketuk untuk mengeluarkan'),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final RacePlayer p in r.players.value)
                          ArenaPersonChip(
                            name: p.name,
                            photo: p.photo,
                            faded: !p.online,
                            onTap: () async {
                              final bool ok = await AddonDialog.confirm(context, title: 'Keluarkan ${p.name}?', message: 'Pemain ini tidak bisa masuk lagi.', confirmText: 'Keluarkan', destructive: true);
                              if (ok) await r.kick(p.uid);
                            },
                          ),
                      ]),
                    ] else ...[
                      Row(children: [
                        Text(st == 'end' ? 'Hasil akhir' : 'Lintasan', style: ArenaFx.h(16)),
                        const Spacer(),
                        if (st == 'run') MultiCountdown(pin: r.pin, endsAt: r.endsAt, durMs: r.endsAt - r.startAt, size: 56),
                      ]),
                      const SizedBox(height: 10),
                      _Track(players: r.players.value, total: r.qCount),
                    ],
                  ]),
                ),
              ),
            ),
            bottom: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: switch (st) {
                  'lobby' => ArenaButton(r.players.value.isEmpty ? 'Menunggu pemain…' : 'Mulai balapan (${r.players.value.length})', icon: Icons.flag_rounded, primary: true, expand: true, height: 52, onTap: r.players.value.isEmpty ? null : r.start),
                  'run' => ArenaButton('Akhiri sekarang', icon: Icons.stop_rounded, expand: true, height: 52, onTap: r.end),
                  _ => ArenaButton('Tutup ruang', icon: Icons.close_rounded, expand: true, height: 52, onTap: _exit),
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

// ============================================================================
// PEMAIN
// ============================================================================
class RacePlayerScreen extends StatefulWidget {
  final RaceRoom room;
  const RacePlayerScreen({super.key, required this.room});
  @override
  State<RacePlayerScreen> createState() => _RacePlayerScreenState();
}

class _RacePlayerScreenState extends State<RacePlayerScreen> with SingleTickerProviderStateMixin {
  RaceRoom get r => widget.room;
  late final AnimationController _freeze = AnimationController(vsync: this, duration: const Duration(seconds: 2));
  final ValueNotifier<bool?> _flash = ValueNotifier<bool?>(null); // hasil jawaban terakhir
  final ValueNotifier<bool> _frozen = ValueNotifier<bool>(false);
  late final Listenable _all = Listenable.merge([r.meta, r.state, r.status, r.players, r.gone, _flash, _frozen]);
  Timer? _preTimer;
  bool _awarded = false, _sending = false;

  @override
  void initState() {
    super.initState();
    r.status.addListener(_onStatus);
    r.state.addListener(_syncPreTimer);
    r.status.addListener(_syncPreTimer);
    _freeze.addStatusListener(_onFreezeStatus);
    _syncPreTimer();
  }

  @override
  void dispose() {
    r.status.removeListener(_onStatus);
    r.state.removeListener(_syncPreTimer);
    r.status.removeListener(_syncPreTimer);
    _freeze.removeStatusListener(_onFreezeStatus);
    _preTimer?.cancel();
    _freeze.dispose();
    _flash.dispose();
    _frozen.dispose();
    r.leave();
    super.dispose();
  }

  void _onFreezeStatus(AnimationStatus status) {
    final bool f = status == AnimationStatus.forward || status == AnimationStatus.reverse;
    if (_frozen.value != f) _frozen.value = f;
  }

  void _syncPreTimer() {
    final String st = r.status.value;
    final bool waitStart = st != 'lobby' && st != 'end' && r.startAt > 0 && MultiDb.now(r.pin) < r.startAt;
    if (waitStart) {
      _preTimer ??= Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (!mounted) return;
        if (MultiDb.now(r.pin) >= r.startAt || r.status.value == 'lobby' || r.status.value == 'end') {
          _preTimer?.cancel();
          _preTimer = null;
        }
        setState(() {});
      });
    } else {
      _preTimer?.cancel();
      _preTimer = null;
    }
  }

  void _onStatus() {
    if (r.status.value != 'end' || _awarded || r.arena.isEmpty) return;
    final RacePlayer? me = r.mine;
    if (me == null) return;
    _awarded = true;
    final int rank = r.players.value.indexWhere((p) => p.uid == me.uid) + 1;
    final int pts = ArenaPoints.room(base: me.correct, rank: rank, players: r.players.value.length);
    unawaited(ArenaPoints.award(arenaId: r.arena, points: pts, win: rank == 1 && r.players.value.length > 1));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AddonNotify.success(context, '+$pts poin', title: rank == 1 ? 'Juara balapan' : 'Balapan selesai');
    });
  }

  Future<void> _pick(int i) async {
    if (_sending || _frozen.value) return;
    _sending = true;
    final bool ok = await r.answer(i);
    _sending = false;
    _flash.value = ok;
    if (ok) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.heavyImpact();
      _frozen.value = true;
      _freeze.forward(from: 0); // beku 2 detik
    }
  }

  Future<void> _exit() async {
    final bool done = r.status.value == 'end' || r.gone.value != null;
    final bool ok = done || await AddonDialog.confirm(context, title: 'Keluar dari balapan?', message: 'Kamu bisa masuk lagi dengan PIN yang sama.', confirmText: 'Keluar');
    if (ok && mounted) Navigator.of(context).pop();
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
          final String st = r.status.value;
          final RacePlayer? me = r.mine;
          return MultiScaffold(
            title: 'Balapan · ${r.title}',
            onBack: _exit,
            actions: [if (me != null) ArenaPill('${me.correct} benar', icon: Icons.check_rounded, color: ArenaFx.good)],
            body: r.gone.value != null
                ? _center(Icons.logout_rounded, r.gone.value!, action: 'Kembali', onAction: () => Navigator.of(context).pop())
                : switch (st) {
                    'lobby' => _center(Icons.flag_rounded, 'Kamu sudah masuk', sub: 'Menunggu tuan rumah memulai balapan…\n${r.qCount} soal · salah = beku 2 detik'),
                    'end' => _end(me),
                    _ => _run(me),
                  },
          );
        },
      ),
    );
  }

  Widget _center(IconData icon, String t, {String? sub, String? action, VoidCallback? onAction}) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 52, color: ArenaFx.orange),
            const SizedBox(height: 12),
            Text(t, textAlign: TextAlign.center, style: ArenaFx.h(16)),
            if (sub != null) ...[const SizedBox(height: 6), Text(sub, textAlign: TextAlign.center, style: ArenaFx.t(13))],
            if (action != null) ...[const SizedBox(height: 16), ArenaButton(action, primary: true, onTap: onAction)],
          ]),
        ),
      );

  Widget _run(RacePlayer? me) {
    final int now = MultiDb.now(r.pin);
    if (now < r.startAt) {
      return _center(Icons.timer_rounded, 'Bersiap… ${((r.startAt - now) / 1000).ceil()}', sub: 'Jawab secepat dan setepat mungkin');
    }
    if (me == null) return const Center(child: CircularProgressIndicator());
    if (me.done >= r.qCount) {
      final int rank = r.players.value.indexWhere((p) => p.uid == me.uid) + 1;
      return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 20), children: [
        Text('Selesai. Peringkat sementara $rank', textAlign: TextAlign.center, style: ArenaFx.h(16)),
        const SizedBox(height: 4),
        Text('${me.correct} benar dari ${r.qCount} · menunggu yang lain…', textAlign: TextAlign.center, style: ArenaFx.t(13)),
        const SizedBox(height: 14),
        _Track(players: r.players.value, total: r.qCount, meUid: me.uid, limit: 10),
      ]);
    }
    final DuelQ q = r.questions[me.done];
    final bool frozen = _frozen.value;
    return Stack(children: [
      ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
        Row(children: [
          ArenaTag('Soal ${me.done + 1} / ${r.qCount}'),
          const Spacer(),
          MultiCountdown(pin: r.pin, endsAt: r.endsAt, durMs: r.endsAt - r.startAt, size: 46),
        ]),
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(minHeight: 6, value: me.done / r.qCount, backgroundColor: ArenaFx.line, color: ArenaFx.good)),
        const SizedBox(height: 14),
        MultiFitText(q.q, style: ArenaFx.h(16), maxLines: 5),
        const SizedBox(height: 14),
        MultiOptionGrid(options: q.o, item: (i) => MultiOptionButton(index: i, text: q.o[i], minHeight: 62, onTap: frozen ? null : () => _pick(i))),
        const SizedBox(height: 10),
        if (_flash.value == true && !frozen) Text('Benar', textAlign: TextAlign.center, style: ArenaFx.t(13, color: ArenaFx.good, w: FontWeight.w700)),
      ]),
      if (frozen)
        Positioned.fill(
          child: ColoredBox(
            color: const Color(0xAA0B1220),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.ac_unit_rounded, size: 56, color: Color(0xFF7DD3FC)),
                const SizedBox(height: 8),
                const Text('Salah. Tunggu sebentar…', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Colors.white)),
                const SizedBox(height: 10),
                SizedBox(
                  width: 160,
                  child: AnimatedBuilder(
                    animation: _freeze,
                    builder: (_, __) => LinearProgressIndicator(value: 1 - _freeze.value, minHeight: 6, color: const Color(0xFF7DD3FC), backgroundColor: Colors.white24),
                  ),
                ),
              ]),
            ),
          ),
        ),
    ]);
  }

  Widget _end(RacePlayer? me) {
    final int rank = me == null ? 0 : r.players.value.indexWhere((p) => p.uid == me.uid) + 1;
    return ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 20), children: [
      Icon(rank == 1 ? Icons.emoji_events_rounded : Icons.flag_rounded, size: 56, color: rank == 1 ? const Color(0xFFF59E0B) : ArenaFx.orange),
      const SizedBox(height: 6),
      Text(rank == 1 ? 'Juara 1' : (rank > 0 ? 'Peringkat $rank dari ${r.players.value.length}' : 'Balapan selesai'), textAlign: TextAlign.center, style: ArenaFx.h(17)),
      if (me != null) Text('${me.correct} benar · ${me.wrong} salah', textAlign: TextAlign.center, style: ArenaFx.t(13)),
      const SizedBox(height: 14),
      _Track(players: r.players.value, total: r.qCount, meUid: me?.uid, limit: 10),
      const SizedBox(height: 12),
      ArenaButton('Selesai', icon: Icons.check_rounded, primary: true, expand: true, onTap: () => Navigator.of(context).pop()),
    ]);
  }
}
