// ============================================================================
// ARENA — CERDAS CERMAT BEREGU (Realtime Database)
// ----------------------------------------------------------------------------
//   rooms/{pin}  meta    mode:"cc", host, hostName, title, arena, qCount, qTime,
//                        teams (2–4), max, locked, createdAt, expiresAt
//                teams/{t}     { name, score }
//                state   status (lobby|question|answer|reveal|end), q, startAt, dur,
//                        buzzer (uid), team, until (batas menjawab), tried:[regu]
//                questions/{i} { q, o:[…] }            ← TANPA kunci jawaban
//                pick/{i}      { uid, c }              ← jawaban penekan bel
//                reveal/{i}    { correct, team }
//                players/{uid} name, photo, team, online
//   keys/{pin}   [indeks jawaban benar]                ← hanya tuan rumah
// Bel: transaksi pada state (hanya penekan pertama yang menang). Tuan rumah
// menilai otomatis: benar +100, salah −50 lalu bel dibuka untuk regu lain.
// Tuan rumah bisa mengubah nilai regu (+/−10). Tanpa setState.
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
import 'arena_points.dart';

int _i(Object? v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;

class CcTeam {
  final int index;
  final String name;
  final int score;
  const CcTeam(this.index, this.name, this.score);
  static const List<Color> colors = [Color(0xFFF9A8D4), Color(0xFF93C5FD), Color(0xFF86EFAC), Color(0xFFFCD34D)];
  Color get color => colors[index % colors.length];
}

class CcPlayer {
  final String uid, name;
  final String? photo;
  final int team;
  final bool online;
  const CcPlayer(this.uid, this.name, this.photo, this.team, this.online);
  static CcPlayer of(String uid, Map v) => CcPlayer(uid, '${v['name'] ?? 'Pemain'}', v['photo'] as String?, _i(v['team']), v['online'] != false);
}

class CcState {
  final String status;
  final int q, startAt, dur, rem, team, until;
  final String buzzer;
  final List<int> tried;
  const CcState({this.status = 'lobby', this.q = -1, this.startAt = 0, this.dur = 20000, this.rem = -1, this.buzzer = '', this.team = -1, this.until = 0, this.tried = const []});
  static CcState of(Object? v) {
    if (v is! Map) return const CcState();
    final Object? t = v['tried'];
    return CcState(
      status: '${v['status'] ?? 'lobby'}',
      q: _i(v['q'], -1),
      startAt: _i(v['startAt']),
      dur: _i(v['dur'], 20000),
      rem: _i(v['rem'], -1),
      buzzer: '${v['buzzer'] ?? ''}',
      team: _i(v['team'], -1),
      until: _i(v['until']),
      tried: t is List ? [for (final Object? x in t) _i(x, -1)] : (t is Map ? [for (final Object? x in t.values) _i(x, -1)] : const []),
    );
  }

  Map<String, Object?> toMap() => {'status': status, 'q': q, 'startAt': startAt, 'dur': dur, 'rem': rem, 'buzzer': buzzer.isEmpty ? null : buzzer, 'team': team, 'until': until, 'tried': tried};
  CcState copy({String? status, int? q, int? startAt, int? rem, String? buzzer, int? team, int? until, List<int>? tried}) =>
      CcState(status: status ?? this.status, q: q ?? this.q, startAt: startAt ?? this.startAt, dur: dur, rem: rem ?? this.rem, buzzer: buzzer ?? this.buzzer, team: team ?? this.team, until: until ?? this.until, tried: tried ?? this.tried);
  int get endsAt => startAt + (rem >= 0 ? rem : dur);
}

class CcRoom {
  CcRoom._(this.pin, this.me, this.isHost) : _ref = MultiDb.room(pin);

  static const int answerMs = 10000; // waktu menjawab setelah menekan bel
  static const int right = 100, wrong = -50;

  final int pin;
  final MultiMe me;
  final bool isHost;
  final DatabaseReference _ref;

  final ValueNotifier<Map<String, Object?>> meta = ValueNotifier<Map<String, Object?>>(const {});
  final ValueNotifier<CcState> state = ValueNotifier<CcState>(const CcState());
  final ValueNotifier<List<CcTeam>> teams = ValueNotifier<List<CcTeam>>(const []);
  final ValueNotifier<List<CcPlayer>> players = ValueNotifier<List<CcPlayer>>(const []);
  final ValueNotifier<(int, int)?> reveal = ValueNotifier<(int, int)?>(null); // (jawaban benar, regu yang benar)
  final ValueNotifier<String?> gone = ValueNotifier<String?>(null);
  List<MultiPublicQ> questions = const [];
  List<int> _keys = const [];

  final List<StreamSubscription<DatabaseEvent>> _subs = <StreamSubscription<DatabaseEvent>>[];
  StreamSubscription<DatabaseEvent>? _pickSub, _revSub;
  Timer? _timer;
  bool _disposed = false, _grading = false;
  int _watchQ = -2;

  String get title => '${meta.value['title'] ?? 'Cerdas Cermat'}';
  String get arena => '${meta.value['arena'] ?? ''}';
  int get qCount => questions.length;
  int get max => _i(meta.value['max'], 100);
  bool get locked => meta.value['locked'] == true;
  CcPlayer? get mine => players.value.where((p) => p.uid == me.uid).firstOrNull;
  String teamName(int t) => t >= 0 && t < teams.value.length ? teams.value[t].name : 'Regu ${String.fromCharCode(65 + t)}';
  String playerName(String uid) => players.value.where((p) => p.uid == uid).firstOrNull?.name ?? 'Pemain';

  // ------------------------------------------------------------------ buat & gabung
  static Future<CcRoom> create({required MultiMe me, required String title, required List<ArenaQ> questions, required int seconds, int teams = 2, int max = 100, String arena = ''}) async {
    final math.Random rnd = math.Random.secure();
    int pin = 0;
    for (int attempt = 0; attempt < 12 && pin == 0; attempt++) {
      final int p = 100000 + rnd.nextInt(900000);
      final TransactionResult r = await MultiDb.room(p).child('meta/host').runTransaction((Object? cur) => cur == null ? Transaction.success(me.uid) : Transaction.abort());
      if (r.committed) pin = p;
    }
    if (pin == 0) throw StateError('Gagal membuat PIN, coba lagi.');
    await MultiDb.ensureClock(pin);
    final int nt = teams.clamp(2, 4);
    await MultiDb.room(pin).update({
      'meta/mode': 'cc',
      'meta/hostName': me.name,
      'meta/title': title,
      'meta/arena': arena,
      'meta/qCount': questions.length,
      'meta/qTime': seconds,
      'meta/teams': nt,
      'meta/max': max.clamp(2, 100),
      'meta/locked': false,
      'meta/createdAt': ServerValue.timestamp,
      'meta/expiresAt': MultiDb.now(pin) + const Duration(hours: 3).inMilliseconds,
      'teams': {for (int t = 0; t < nt; t++) '$t': {'name': 'Regu ${String.fromCharCode(65 + t)}', 'score': 0}},
      'state': {'status': 'lobby', 'q': -1, 'dur': seconds * 1000},
      'questions': {for (int i = 0; i < questions.length; i++) '$i': {'q': questions[i].q, 'o': questions[i].options}},
    });
    await MultiDb.forPin(pin).ref('keys/$pin').set([for (final ArenaQ q in questions) q.answer]);
    final CcRoom r = CcRoom._(pin, me, true).._keys = [for (final ArenaQ q in questions) q.answer];
    await r._listen();
    return r;
  }

  static Future<(CcRoom?, String?)> join({required MultiMe me, required int pin}) async {
    await MultiDb.ensureClock(pin);
    final DatabaseReference ref = MultiDb.room(pin);
    final Object? m = (await ref.child('meta').get()).value;
    if (m is! Map || m['mode'] != 'cc') return (null, 'Cerdas Cermat dengan PIN itu tidak ditemukan.');
    if (_i(m['expiresAt']) > 0 && _i(m['expiresAt']) < MultiDb.now(pin)) return (null, 'Ruang ini sudah berakhir.');
    if (m['host'] == me.uid) {
      final Object? k = (await MultiDb.forPin(pin).ref('keys/$pin').get()).value;
      final CcRoom r = CcRoom._(pin, me, true).._keys = k is List ? [for (final Object? x in k) _i(x, -1)] : const [];
      await r._listen();
      return (r, null);
    }
    if ((await ref.child('kicked/${me.uid}').get()).value == true) return (null, 'Kamu dikeluarkan dari ruang ini.');
    if ((await ref.child('state/status').get()).value == 'end') return (null, 'Permainan sudah selesai.');
    if ((await ref.child('players/${me.uid}').get()).value == null) {
      if (m['locked'] == true) return (null, 'Ruang dikunci oleh tuan rumah.');
      final DataSnapshot all = await ref.child('players').get();
      if (all.children.length >= _i(m['max'], 100)) return (null, 'Ruang penuh.');
      // masuk ke regu dengan anggota paling sedikit
      final int nt = _i(m['teams'], 2);
      final List<int> count = List<int>.filled(nt, 0);
      for (final DataSnapshot c in all.children) {
        final int t = _i(c.child('team').value, -1);
        if (t >= 0 && t < nt) count[t]++;
      }
      int best = 0;
      for (int t = 1; t < nt; t++) {
        if (count[t] < count[best]) best = t;
      }
      await ref.child('players/${me.uid}').set({'name': me.name, if (me.photo != null) 'photo': me.photo, 'team': best, 'online': true});
    }
    final CcRoom r = CcRoom._(pin, me, false);
    await r._listen();
    return (r, null);
  }

  Future<void> _listen() async {
    final Object? qv = (await _ref.child('questions').get()).value;
    final List<Object?> raw = qv is List ? qv : (qv is Map ? [for (int i = 0; i < qv.length; i++) qv['$i']] : const []);
    questions = [for (final Object? x in raw) MultiPublicQ.of(x) ?? const MultiPublicQ('', [])];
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
        if (state.value.status != 'end') gone.value ??= 'Ruang sudah ditutup oleh tuan rumah.';
        return;
      }
      meta.value = {for (final MapEntry<Object?, Object?> x in v.entries) '${x.key}': x.value};
    }));
    _subs.add(_ref.child('teams').onValue.listen((e) {
      if (_disposed) return;
      final Object? v = e.snapshot.value;
      final List<Object?> l = v is List ? v : (v is Map ? [for (int i = 0; i < v.length; i++) v['$i']] : const []);
      teams.value = [
        for (int t = 0; t < l.length; t++)
          if (l[t] is Map) CcTeam(t, '${(l[t]! as Map)['name'] ?? 'Regu'}', _i((l[t]! as Map)['score'])),
      ];
    }));
    _subs.add(_ref.child('players').onValue.listen((e) {
      if (_disposed) return;
      final Object? v = e.snapshot.value;
      if (v == null && state.value.status == 'end') return;
      players.value = <CcPlayer>[
        if (v is Map)
          for (final MapEntry<Object?, Object?> x in v.entries)
            if (x.value is Map) CcPlayer.of('${x.key}', x.value! as Map),
      ]..sort((a, b) => a.team != b.team ? a.team.compareTo(b.team) : a.name.compareTo(b.name));
      if (!isHost && state.value.status != 'lobby' && !players.value.any((p) => p.uid == me.uid) && gone.value == null) gone.value = 'Kamu dikeluarkan dari ruang.';
    }));
    _subs.add(_ref.child('state').onValue.listen((e) {
      if (_disposed || e.snapshot.value == null) return;
      _onState(CcState.of(e.snapshot.value));
    }));
  }

  void _onState(CcState s) {
    state.value = s;
    if (s.q >= 0 && s.q != _watchQ) {
      _watchQ = s.q;
      reveal.value = null;
      _revSub?.cancel();
      _revSub = _ref.child('reveal/${s.q}').onValue.listen((e) {
        final Object? v = e.snapshot.value;
        if (!_disposed) reveal.value = v is Map ? (_i(v['correct'], -1), _i(v['team'], -1)) : null;
      });
      if (isHost) {
        _pickSub?.cancel();
        _pickSub = _ref.child('pick/${s.q}').onValue.listen((e) {
          final Object? v = e.snapshot.value;
          if (v is Map) unawaited(_grade('${v['uid'] ?? ''}', _i(v['c'], -1)));
        });
      }
    }
    if (!isHost) return;
    _timer?.cancel();
    if (s.status == 'question') {
      _timer = Timer(Duration(milliseconds: math.max(200, s.endsAt - MultiDb.now(pin) + 400)), () => showAnswer());
    } else if (s.status == 'answer') {
      _timer = Timer(Duration(milliseconds: math.max(200, s.until - MultiDb.now(pin) + 400)), () => _grade(s.buzzer, -1)); // tidak menjawab = salah
    }
  }

  // ------------------------------------------------------------------ tuan rumah
  Future<void> start() => _ask(0);

  Future<void> _ask(int i) async {
    final int dur = _i(meta.value['qTime'], 20) * 1000;
    await _ref.update({'state': CcState(status: 'question', q: i, startAt: MultiDb.now(pin) + 400, dur: dur, rem: dur).toMap(), 'pick/$i': null});
  }

  /// Nilai jawaban penekan bel (hanya tuan rumah).
  Future<void> _grade(String uid, int c) async {
    final CcState s = state.value;
    if (!isHost || _grading || s.status != 'answer' || uid != s.buzzer) return;
    _grading = true;
    try {
      final int key = s.q < _keys.length ? _keys[s.q] : -1;
      final int t = s.team;
      if (c == key && key >= 0) {
        await _ref.update({
          'teams/$t/score': ServerValue.increment(right),
          'reveal/${s.q}': {'correct': key, 'team': t},
          'state/status': 'reveal',
        });
      } else {
        final List<int> tried = [...s.tried, t];
        final int nTeams = teams.value.length;
        final bool allTried = tried.toSet().length >= nTeams;
        final int rem = s.rem >= 0 ? s.rem : s.dur;
        final bool timeUp = rem <= 0;
        await _ref.update({
          'teams/$t/score': ServerValue.increment(wrong),
          'pick/${s.q}': null,
          if (allTried || timeUp) ...{
            'reveal/${s.q}': {'correct': key, 'team': -1},
            'state/status': 'reveal',
            'state/tried': tried,
          } else
            'state': s.copy(status: 'question', startAt: MultiDb.now(pin), buzzer: '', team: -1, until: 0, tried: tried).toMap(),
        });
      }
    } finally {
      _grading = false;
    }
  }

  /// Tampilkan jawaban tanpa pemenang (waktu habis / dipercepat tuan rumah).
  Future<void> showAnswer() async {
    final CcState s = state.value;
    if (!isHost || (s.status != 'question' && s.status != 'answer')) return;
    final int key = s.q < _keys.length ? _keys[s.q] : -1;
    await _ref.update({'reveal/${s.q}': {'correct': key, 'team': -1}, 'state/status': 'reveal'});
  }

  Future<void> next() async {
    final CcState s = state.value;
    if (s.q + 1 >= qCount) {
      await end();
    } else {
      await _ask(s.q + 1);
    }
  }

  Future<void> end() async {
    _timer?.cancel();
    await _ref.update({'state/status': 'end', 'meta/expiresAt': MultiDb.now(pin) + const Duration(minutes: 30).inMilliseconds});
  }

  Future<void> adjust(int team, int delta) => _ref.child('teams/$team/score').set(ServerValue.increment(delta));
  Future<void> kick(String uid) => _ref.update({'kicked/$uid': true, 'players/$uid': null});
  Future<void> setLocked(bool v) => _ref.child('meta/locked').set(v);

  Future<void> close() async {
    _timer?.cancel();
    await MultiDb.forPin(pin).ref('keys/$pin').remove();
    await _ref.remove();
  }

  // ------------------------------------------------------------------ pemain
  Future<void> setTeam(int t) async {
    if (state.value.status == 'lobby') await _ref.child('players/${me.uid}/team').set(t);
  }

  /// Tekan bel. true = berhasil (giliran menjawab).
  Future<bool> buzz() async {
    final CcPlayer? p = mine;
    if (p == null) return false;
    final TransactionResult r = await _ref.child('state').runTransaction((Object? cur) {
      final CcState s = CcState.of(cur);
      final int now = MultiDb.now(pin);
      if (s.status != 'question' || s.buzzer.isNotEmpty || s.tried.contains(p.team) || now < s.startAt) return Transaction.abort();
      final int rem = math.max(0, s.endsAt - now);
      return Transaction.success(s.copy(status: 'answer', buzzer: me.uid, team: p.team, until: now + answerMs, rem: rem).toMap());
    });
    return r.committed;
  }

  Future<void> answer(int c) async {
    final CcState s = state.value;
    if (s.status != 'answer' || s.buzzer != me.uid) return;
    await _ref.child('pick/${s.q}').set({'uid': me.uid, 'c': c});
  }

  Future<void> leave() async {
    if (!isHost) {
      try {
        await _ref.child('players/${me.uid}/online').onDisconnect().cancel();
        if (state.value.status != 'end' && gone.value == null) await _ref.child('players/${me.uid}/online').set(false);
      } catch (_) {}
    }
    dispose();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _pickSub?.cancel();
    _revSub?.cancel();
    for (final StreamSubscription<DatabaseEvent> s in _subs) {
      s.cancel();
    }
    for (final ChangeNotifier n in [meta, state, teams, players, reveal, gone]) {
      n.dispose();
    }
  }
}

// ============================================================================
// PAPAN NILAI REGU (dipakai tuan rumah & pemain)
// ============================================================================
class _TeamBoard extends StatelessWidget {
  final CcRoom room;
  final bool editable;
  const _TeamBoard({required this.room, this.editable = false});
  @override
  Widget build(BuildContext context) {
    final List<CcTeam> ts = room.teams.value;
    final int top = ts.isEmpty ? 0 : ts.map((t) => t.score).reduce(math.max);
    return Row(children: [
      for (final CcTeam t in ts)
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
            decoration: BoxDecoration(
              color: t.color.withOpacity(room.state.value.team == t.index && room.state.value.status == 'answer' ? 0.28 : 0.12),
              borderRadius: BorderRadius.circular(16),
              boxShadow: t.score == top && top > 0 ? ArenaFx.glow(t.color, 0.7) : ArenaFx.soft(0.4),
            ),
            child: Column(children: [
              Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: t.color)),
              Text('${t.score}', style: ArenaFx.h(20)),
              Text('${room.players.value.where((p) => p.team == t.index).length} anggota', style: ArenaFx.t(11)),
              if (editable)
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton(visualDensity: VisualDensity.compact, tooltip: '−10', icon: const Icon(Icons.remove_circle_outline_rounded, size: 20), onPressed: () => room.adjust(t.index, -10)),
                  IconButton(visualDensity: VisualDensity.compact, tooltip: '+10', icon: const Icon(Icons.add_circle_outline_rounded, size: 20), onPressed: () => room.adjust(t.index, 10)),
                ]),
            ]),
          ),
        ),
    ]);
  }
}

// ============================================================================
// TUAN RUMAH
// ============================================================================
class CcHostScreen extends StatefulWidget {
  final CcRoom room;
  const CcHostScreen({super.key, required this.room});
  @override
  State<CcHostScreen> createState() => _CcHostScreenState();
}

class _CcHostScreenState extends State<CcHostScreen> {
  CcRoom get r => widget.room;
  late final Listenable _all = Listenable.merge([r.meta, r.state, r.teams, r.players, r.reveal]);

  @override
  void dispose() {
    r.dispose();
    super.dispose();
  }

  Future<void> _exit() async {
    final bool ok = r.state.value.status == 'end' || await AddonDialog.confirm(context, title: 'Tutup Cerdas Cermat?', message: 'Permainan berhenti untuk semua pemain dan ruang dihapus.', confirmText: 'Tutup', destructive: true);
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
          final CcState s = r.state.value;
          return MultiScaffold(
            title: 'Cerdas Cermat · ${r.title}',
            onBack: _exit,
            actions: [
              ArenaPill('${r.players.value.length}/${r.max}', icon: Icons.groups_rounded),
              if (s.status != 'end') ...[
                const SizedBox(width: 6),
                ArenaIconBtn(r.locked ? Icons.lock_rounded : Icons.lock_open_rounded, tooltip: r.locked ? 'Ruang dikunci' : 'Kunci ruang', active: r.locked, size: 38, onTap: () => r.setLocked(!r.locked)),
              ],
            ],
            body: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (s.status == 'lobby') ...[
                      ArenaPanel(
                        child: Column(children: [
                          Text('Buka Arena → Gabung dengan PIN, lalu masukkan PIN ini', textAlign: TextAlign.center, style: ArenaFx.t(13, color: ArenaFx.body)),
                          const SizedBox(height: 10),
                          MultiPinText(r.pin, size: 52),
                          const SizedBox(height: 6),
                          Wrap(spacing: 6, children: [ArenaTag('${r.qCount} soal'), ArenaTag('benar +${CcRoom.right}'), ArenaTag('salah ${CcRoom.wrong}')]),
                        ]),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _TeamBoard(room: r, editable: true),
                    const SizedBox(height: 14),
                    if (s.status == 'lobby') ..._lobbyTeams() else if (s.status == 'end') _end() else _question(s),
                  ]),
                ),
              ),
            ),
            bottom: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: switch (s.status) {
                  'lobby' => ArenaButton(r.players.value.isEmpty ? 'Menunggu pemain…' : 'Mulai (${r.players.value.length} pemain)', icon: Icons.play_arrow_rounded, primary: true, expand: true, height: 52, onTap: r.players.value.isEmpty ? null : r.start),
                  'question' || 'answer' => ArenaButton('Tampilkan jawaban', icon: Icons.visibility_rounded, expand: true, height: 52, onTap: r.showAnswer),
                  'reveal' => ArenaButton(s.q + 1 >= r.qCount ? 'Lihat hasil akhir' : 'Soal berikutnya', icon: Icons.navigate_next_rounded, primary: true, expand: true, height: 52, onTap: r.next),
                  _ => ArenaButton('Tutup ruang', icon: Icons.close_rounded, expand: true, height: 52, onTap: _exit),
                },
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _lobbyTeams() => [
        for (final CcTeam t in r.teams.value) ...[
          Text('${t.name} · ${r.players.value.where((p) => p.team == t.index).length}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: t.color)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final CcPlayer p in r.players.value.where((p) => p.team == t.index))
              ArenaPersonChip(
                name: p.name,
                photo: p.photo,
                faded: !p.online,
                tint: t.color,
                onTap: () async {
                  final bool ok = await AddonDialog.confirm(context, title: 'Keluarkan ${p.name}?', message: 'Pemain ini tidak bisa masuk lagi.', confirmText: 'Keluarkan', destructive: true);
                  if (ok) await r.kick(p.uid);
                },
              ),
          ]),
          const SizedBox(height: 12),
        ],
      ];

  Widget _question(CcState s) {
    final MultiPublicQ? q = s.q >= 0 && s.q < r.questions.length ? r.questions[s.q] : null;
    final (int, int)? rv = r.reveal.value;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        ArenaTag('Soal ${s.q + 1} / ${r.qCount}'),
        const SizedBox(width: 8),
        if (s.tried.isNotEmpty && s.status != 'reveal') ArenaTag('sudah mencoba: ${s.tried.map(r.teamName).join(', ')}', color: ArenaFx.bad),
        const Spacer(),
        if (s.status == 'question') MultiCountdown(pin: r.pin, endsAt: s.endsAt, durMs: s.dur, size: 56),
        if (s.status == 'answer') MultiCountdown(pin: r.pin, endsAt: s.until, durMs: CcRoom.answerMs, size: 56),
      ]),
      const SizedBox(height: 12),
      Text(q?.q ?? '…', textAlign: TextAlign.center, style: ArenaFx.h(19)),
      const SizedBox(height: 16),
      if (s.status == 'answer')
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text('${r.playerName(s.buzzer)} (${r.teamName(s.team)}) menjawab…', textAlign: TextAlign.center, style: ArenaFx.h(15)),
        ),
      if (q != null)
        MultiOptionGrid(
          options: q.options,
          item: (i) => MultiOptionButton(
            index: i,
            text: q.options[i],
            minHeight: 62,
            state: rv != null && i == rv.$1 ? true : null,
            dim: rv != null && i != rv.$1,
          ),
        ),
      if (rv != null) ...[
        const SizedBox(height: 12),
        Text(rv.$2 >= 0 ? '${r.teamName(rv.$2)} benar! +${CcRoom.right}' : 'Tidak ada regu yang benar.', textAlign: TextAlign.center, style: ArenaFx.h(15)),
      ],
    ]);
  }

  Widget _end() {
    final List<CcTeam> ts = [...r.teams.value]..sort((a, b) => b.score.compareTo(a.score));
    final int top = ts.isEmpty ? 0 : ts.first.score;
    final List<CcTeam> winners = top <= 0 ? const [] : ts.where((t) => t.score == top).toList();
    final String headline = winners.isEmpty ? 'Selesai' : (winners.length > 1 ? 'Seri: ${winners.map((t) => t.name).join(' & ')}' : '${winners.first.name} juara!');
    return Column(children: [
      Icon(winners.isEmpty ? Icons.flag_rounded : Icons.emoji_events_rounded, size: 56, color: winners.isEmpty ? ArenaFx.orange : const Color(0xFFF59E0B)),
      const SizedBox(height: 6),
      Text(headline, textAlign: TextAlign.center, style: ArenaFx.h(18)),
      const SizedBox(height: 10),
      for (int i = 0; i < ts.length; i++) Text('${i + 1}. ${ts[i].name} — ${ts[i].score}', style: ArenaFx.h(14)),
    ]);
  }
}

// ============================================================================
// PEMAIN
// ============================================================================
class CcPlayerScreen extends StatefulWidget {
  final CcRoom room;
  const CcPlayerScreen({super.key, required this.room});
  @override
  State<CcPlayerScreen> createState() => _CcPlayerScreenState();
}

class _CcPlayerScreenState extends State<CcPlayerScreen> {
  CcRoom get r => widget.room;
  final ValueNotifier<bool> _busy = ValueNotifier<bool>(false);
  late final Listenable _all = Listenable.merge([r.meta, r.state, r.teams, r.players, r.reveal, r.gone, _busy]);
  bool _awarded = false;

  @override
  void initState() {
    super.initState();
    r.state.addListener(_onState);
  }

  @override
  void dispose() {
    r.state.removeListener(_onState);
    _busy.dispose();
    r.leave();
    super.dispose();
  }

  void _onState() {
    if (r.state.value.status != 'end' || _awarded || r.arena.isEmpty) return;
    final CcPlayer? me = r.mine;
    if (me == null) return;
    _awarded = true;
    final List<CcTeam> ts = r.teams.value;
    final int top = ts.isEmpty ? 0 : ts.map((t) => t.score).reduce(math.max);
    final bool won = ts.any((t) => t.index == me.team && t.score == top && top > 0);
    final int active = {for (final CcPlayer p in r.players.value) p.team}.length;
    final int pts = ArenaPoints.cc(teamWon: won, teams: active);
    if (pts <= 0) return;
    unawaited(ArenaPoints.award(arenaId: r.arena, points: pts, win: won));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AddonNotify.success(context, '+$pts poin', title: won ? 'Regumu juara' : 'Permainan selesai');
    });
  }

  Future<void> _exit() async {
    final bool done = r.state.value.status == 'end' || r.gone.value != null;
    final bool ok = done || await AddonDialog.confirm(context, title: 'Keluar dari Cerdas Cermat?', message: 'Kamu bisa masuk lagi dengan PIN yang sama.', confirmText: 'Keluar');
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
          final CcState s = r.state.value;
          final CcPlayer? me = r.mine;
          return MultiScaffold(
            title: 'Cerdas Cermat · ${r.title}',
            onBack: _exit,
            actions: [if (me != null) ArenaPill(r.teamName(me.team), icon: Icons.groups_rounded, color: CcTeam.colors[me.team % 4])],
            body: r.gone.value != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(r.gone.value!, textAlign: TextAlign.center, style: ArenaFx.h(15)),
                        const SizedBox(height: 16),
                        ArenaButton('Kembali', primary: true, onTap: () => Navigator.of(context).pop()),
                      ]),
                    ),
                  )
                : ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 20), children: [
                    _TeamBoard(room: r),
                    const SizedBox(height: 14),
                    ...switch (s.status) {
                      'lobby' => _lobby(me),
                      'end' => _end(me),
                      _ => _question(s, me),
                    },
                  ]),
          );
        },
      ),
    );
  }

  List<Widget> _lobby(CcPlayer? me) => [
        Text('Pilih regu', textAlign: TextAlign.center, style: ArenaFx.h(15)),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          for (final CcTeam t in r.teams.value) ArenaChip(t.name, icon: Icons.groups_rounded, selected: me?.team == t.index, onTap: () => r.setTeam(t.index)),
        ]),
        const SizedBox(height: 18),
        Text('Menunggu tuan rumah memulai…', textAlign: TextAlign.center, style: ArenaFx.t(13)),
      ];

  List<Widget> _question(CcState s, CcPlayer? me) {
    final MultiPublicQ? q = s.q >= 0 && s.q < r.questions.length ? r.questions[s.q] : null;
    final bool myTurn = s.status == 'answer' && s.buzzer == r.me.uid;
    final bool myTeamTried = me != null && s.tried.contains(me.team);
    final (int, int)? rv = r.reveal.value;
    return [
      Row(children: [
        ArenaTag('Soal ${s.q + 1} / ${r.qCount}'),
        const Spacer(),
        if (s.status == 'question') MultiCountdown(pin: r.pin, endsAt: s.endsAt, durMs: s.dur, size: 46),
        if (myTurn) MultiCountdown(pin: r.pin, endsAt: s.until, durMs: CcRoom.answerMs, size: 46),
      ]),
      const SizedBox(height: 10),
      MultiFitText(q?.q ?? '…', style: ArenaFx.h(16), maxLines: 5),
      const SizedBox(height: 16),
      if (s.status == 'reveal' && rv != null) ...[
        Text(rv.$2 >= 0 ? '${r.teamName(rv.$2)} benar!' : 'Tidak ada regu yang benar.', textAlign: TextAlign.center, style: ArenaFx.h(15)),
        const SizedBox(height: 6),
        if (q != null && rv.$1 >= 0 && rv.$1 < q.options.length) Text('Jawaban: ${q.options[rv.$1]}', textAlign: TextAlign.center, style: ArenaFx.t(14, color: ArenaFx.body, w: FontWeight.w600)),
      ] else if (myTurn && q != null) ...[
        Text('Giliranmu. Pilih jawaban:', textAlign: TextAlign.center, style: ArenaFx.h(14)),
        const SizedBox(height: 10),
        MultiOptionGrid(
          options: q.options,
          item: (i) => MultiOptionButton(
            index: i,
            text: q.options[i],
            minHeight: 62,
            onTap: _busy.value
                ? null
                : () async {
                    _busy.value = true;
                    try {
                      await r.answer(i);
                    } finally {
                      if (mounted) _busy.value = false;
                    }
                  },
          ),
        ),
      ] else if (s.status == 'answer')
        Text('${r.playerName(s.buzzer)} (${r.teamName(s.team)}) sedang menjawab…', textAlign: TextAlign.center, style: ArenaFx.h(15))
      else
        Center(
          child: GestureDetector(
            onTap: (myTeamTried || _busy.value)
                ? null
                : () async {
                    _busy.value = true;
                    try {
                      HapticFeedback.heavyImpact();
                      final bool ok = await r.buzz();
                      if (!ok && mounted) AddonNotify.info(context, 'Regu lain lebih cepat');
                    } finally {
                      if (mounted) _busy.value = false;
                    }
                  },
            child: Container(
              width: 190,
              height: 190,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (myTeamTried || _busy.value) ? ArenaFx.line : const Color(0xFFF472B6),
                boxShadow: (myTeamTried || _busy.value) ? null : [BoxShadow(color: const Color(0xFFF472B6).withOpacity(0.35), blurRadius: 24, spreadRadius: 4)],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.notifications_active_rounded, size: 56, color: myTeamTried ? ArenaFx.sub : Colors.white),
                Text(myTeamTried ? 'Regumu sudah mencoba' : 'Bel', textAlign: TextAlign.center, style: TextStyle(fontSize: myTeamTried ? 12.5 : 20, fontWeight: FontWeight.w600, color: myTeamTried ? ArenaFx.sub : Colors.white)),
              ]),
            ),
          ),
        ),
    ];
  }

  List<Widget> _end(CcPlayer? me) {
    final List<CcTeam> ts = [...r.teams.value]..sort((a, b) => b.score.compareTo(a.score));
    final int top = ts.isEmpty ? 0 : ts.first.score;
    final List<CcTeam> winners = top <= 0 ? const [] : ts.where((t) => t.score == top).toList();
    final bool won = me != null && winners.any((t) => t.index == me.team);
    final String headline = winners.isEmpty
        ? 'Selesai'
        : winners.length > 1
            ? (won ? 'Seri di peringkat 1!' : 'Seri: ${winners.map((t) => t.name).join(' & ')}')
            : (won ? 'Regumu juara' : '${winners.first.name} juara');
    return [
      Icon(winners.isEmpty ? Icons.flag_rounded : Icons.emoji_events_rounded, size: 56, color: won ? const Color(0xFFF59E0B) : ArenaFx.orange),
      const SizedBox(height: 6),
      Text(headline, textAlign: TextAlign.center, style: ArenaFx.h(17)),
      const SizedBox(height: 10),
      for (int i = 0; i < ts.length; i++) Text('${i + 1}. ${ts[i].name} — ${ts[i].score}', textAlign: TextAlign.center, style: ArenaFx.h(14)),
      const SizedBox(height: 14),
      ArenaButton('Selesai', icon: Icons.check_rounded, primary: true, expand: true, onTap: () => Navigator.of(context).pop()),
    ];
  }
}
