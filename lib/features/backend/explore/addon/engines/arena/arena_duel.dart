// ============================================================================
// ARENA — DUEL ONLINE (1 lawan 1, Realtime Database)
// ----------------------------------------------------------------------------
//   rooms/{pin}  meta    mode:"duel", host, hostName, title, arena, qCount, qTime,
//                        public, createdAt, expiresAt
//                state   status (waiting|question|reveal|end), q, startAt, dur
//                questions/{i}  { q, o:[…], a }
//                answers/{i}/{uid}  { c, t }
//                reveal/{i}  { correct }
//                players/{uid}  name, photo, score, correct, online
//   arena_queue/{arena_set}/{uid}  { name, photo, at, room }   ← antrean cari lawan
// Cari lawan: pemain BARU mengklaim pemain yang menunggu LEBIH LAMA (transaksi),
// sehingga dua pemain tidak saling klaim. 30 detik tanpa lawan → lawan komputer.
// Kedua HP menjalankan aturan yang sama; perpindahan status lewat transaksi
// (hanya satu yang berhasil). Tanpa setState.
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
import '../play/multi/multi_hub_screen.dart';
import '../play/multi/multi_room.dart';
import '../play/multi/multi_widgets.dart';
import 'arena_bot_screen.dart';
import 'arena_points.dart';

int _i(Object? v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;

class DuelPlayer {
  final String uid, name;
  final String? photo;
  final int score, correct;
  final bool online;
  const DuelPlayer(this.uid, this.name, this.photo, this.score, this.correct, this.online);
  static DuelPlayer of(String uid, Map v) => DuelPlayer(uid, '${v['name'] ?? 'Pemain'}', v['photo'] as String?, _i(v['score']), _i(v['correct']), v['online'] != false);
}

class DuelState {
  final String status;
  final int q, startAt, dur;
  const DuelState({this.status = 'waiting', this.q = -1, this.startAt = 0, this.dur = 15000});
  static DuelState of(Object? v) => v is Map ? DuelState(status: '${v['status'] ?? 'waiting'}', q: _i(v['q'], -1), startAt: _i(v['startAt']), dur: _i(v['dur'], 15000)) : const DuelState();
  int get endsAt => startAt + dur;
}

class DuelQ {
  final String q;
  final List<String> o;
  final int a;
  const DuelQ(this.q, this.o, this.a);
  static DuelQ? of(Object? v) {
    if (v is! Map) return null;
    final Object? o = v['o'];
    return DuelQ('${v['q'] ?? ''}', o is List ? [for (final Object? x in o) '$x'] : const [], _i(v['a'], -1));
  }
}

class ArenaDuelRoom {
  ArenaDuelRoom._(this.pin, this.me) : _ref = MultiDb.room(pin);

  final int pin;
  final MultiMe me;
  final DatabaseReference _ref;

  final ValueNotifier<Map<String, Object?>> meta = ValueNotifier<Map<String, Object?>>(const {});
  final ValueNotifier<DuelState> state = ValueNotifier<DuelState>(const DuelState());
  final ValueNotifier<List<DuelPlayer>> players = ValueNotifier<List<DuelPlayer>>(const []);
  final ValueNotifier<Map<String, int>> picks = ValueNotifier<Map<String, int>>(const {}); // jawaban soal sekarang
  final ValueNotifier<String?> gone = ValueNotifier<String?>(null);
  List<DuelQ> questions = const [];

  final List<StreamSubscription<DatabaseEvent>> _subs = <StreamSubscription<DatabaseEvent>>[];
  StreamSubscription<DatabaseEvent>? _ansSub;
  Timer? _timer, _nextTimer;
  bool _disposed = false;
  int _watchQ = -2;

  bool get isHost => '${meta.value['host'] ?? ''}' == me.uid;
  String get title => '${meta.value['title'] ?? 'Duel'}';
  String get arena => '${meta.value['arena'] ?? ''}';
  bool get isPublic => meta.value['public'] == true;
  DuelPlayer? get mine => players.value.where((p) => p.uid == me.uid).firstOrNull;
  DuelPlayer? get rival => players.value.where((p) => p.uid != me.uid).firstOrNull;

  // ------------------------------------------------------------------ buat & gabung
  static Future<ArenaDuelRoom> create({required MultiMe me, required String title, required List<ArenaQ> questions, required int seconds, String arena = '', bool public = false}) async {
    final int pin = await make(me: me, title: title, questions: questions, seconds: seconds, arena: arena, public: public);
    final ArenaDuelRoom r = ArenaDuelRoom._(pin, me);
    await r._listen();
    return r;
  }

  /// Siapkan ruang duel dan kembalikan PIN-nya (tanpa mendengarkan).
  static Future<int> make({required MultiMe me, required String title, required List<ArenaQ> questions, required int seconds, String arena = '', bool public = false}) async {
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
      'meta/mode': 'duel',
      'meta/hostName': me.name,
      'meta/title': title,
      'meta/arena': arena,
      'meta/qCount': questions.length,
      'meta/qTime': seconds,
      'meta/public': public,
      'meta/createdAt': ServerValue.timestamp,
      'meta/expiresAt': MultiDb.now(pin) + const Duration(hours: 1).inMilliseconds,
      'state': {'status': 'waiting', 'q': -1, 'dur': seconds * 1000},
      'questions': {for (int i = 0; i < questions.length; i++) '$i': {'q': questions[i].q, 'o': questions[i].options, 'a': questions[i].answer}},
      'players/${me.uid}': {'name': me.name, if (me.photo != null) 'photo': me.photo, 'score': 0, 'correct': 0, 'online': true},
    });
    return pin;
  }

  /// Gabung lewat PIN. Mengembalikan (ruang, pesan galat).
  static Future<(ArenaDuelRoom?, String?)> join({required MultiMe me, required int pin}) async {
    await MultiDb.ensureClock(pin);
    final DatabaseReference ref = MultiDb.room(pin);
    final Object? m = (await ref.child('meta').get()).value;
    if (m is! Map || m['mode'] != 'duel') return (null, 'Duel dengan PIN itu tidak ditemukan.');
    if (_i(m['expiresAt']) > 0 && _i(m['expiresAt']) < MultiDb.now(pin)) return (null, 'Duel ini sudah berakhir.');
    final Object? ps = (await ref.child('players').get()).value;
    final Map pm = ps is Map ? ps : const {};
    if (!pm.containsKey(me.uid)) {
      if (pm.length >= 2) return (null, 'Duel ini sudah penuh (2 pemain).');
      await ref.child('players/${me.uid}').set({'name': me.name, if (me.photo != null) 'photo': me.photo, 'score': 0, 'correct': 0, 'online': true});
    }
    final ArenaDuelRoom r = ArenaDuelRoom._(pin, me);
    await r._listen();
    // pemain kedua masuk → mulai
    if (pm.length + (pm.containsKey(me.uid) ? 0 : 1) >= 2) unawaited(r._startIfReady());
    return (r, null);
  }

  Future<void> _startIfReady() async {
    await _ref.child('state').runTransaction((Object? cur) {
      final DuelState s = DuelState.of(cur);
      if (s.status != 'waiting') return Transaction.abort();
      return Transaction.success({'status': 'question', 'q': 0, 'startAt': MultiDb.now(pin) + 1500, 'dur': s.dur});
    });
  }

  Future<void> _listen() async {
    final Object? qv = (await _ref.child('questions').get()).value;
    final List<Object?> raw = qv is List ? qv : (qv is Map ? [for (int i = 0; i < qv.length; i++) qv['$i']] : const []);
    questions = [for (final Object? x in raw) DuelQ.of(x) ?? const DuelQ('', [], -1)];
    final FirebaseDatabase db = MultiDb.forPin(pin);
    _subs.add(db.ref('.info/connected').onValue.listen((e) {
      if (_disposed || e.snapshot.value != true) return;
      _ref.child('players/${me.uid}/online').onDisconnect().set(false);
      _ref.child('players/${me.uid}/online').set(true);
    }));
    _subs.add(_ref.child('meta').onValue.listen((e) {
      if (_disposed) return;
      final Object? v = e.snapshot.value;
      if (v is! Map) {
        if (state.value.status != 'end') gone.value ??= 'Duel sudah ditutup.';
        return;
      }
      meta.value = {for (final MapEntry<Object?, Object?> x in v.entries) '${x.key}': x.value};
    }));
    _subs.add(_ref.child('players').onValue.listen((e) {
      if (_disposed) return;
      final Object? v = e.snapshot.value;
      final List<DuelPlayer> l = <DuelPlayer>[
        if (v is Map)
          for (final MapEntry<Object?, Object?> x in v.entries)
            if (x.value is Map) DuelPlayer.of('${x.key}', x.value! as Map),
      ];
      players.value = l;
      if (l.length >= 2 && state.value.status == 'waiting') unawaited(_startIfReady());
    }));
    _subs.add(_ref.child('state').onValue.listen((e) {
      if (_disposed || e.snapshot.value == null) return;
      _onState(DuelState.of(e.snapshot.value));
    }));
  }

  void _onState(DuelState s) {
    state.value = s;
    if (s.q >= 0 && s.q != _watchQ) {
      _watchQ = s.q;
      picks.value = const {};
      _ansSub?.cancel();
      _ansSub = _ref.child('answers/${s.q}').onValue.listen((e) {
        if (_disposed) return;
        final Map<String, int> m = <String, int>{};
        for (final DataSnapshot c in e.snapshot.children) {
          if (c.key != null) m[c.key!] = _i(c.child('c').value, -1);
        }
        picks.value = m;
        if (state.value.status == 'question' && m.length >= players.value.length && players.value.length >= 2) unawaited(_tryReveal(state.value.q));
      });
    }
    _timer?.cancel();
    _nextTimer?.cancel();
    if (s.status == 'question') {
      final int left = s.endsAt - MultiDb.now(pin);
      _timer = Timer(Duration(milliseconds: math.max(200, left + 400)), () => _tryReveal(s.q));
    } else if (s.status == 'reveal') {
      // tuan rumah lanjut setelah 1,8 dtk; lawan menjadi cadangan setelah 4 dtk
      _nextTimer = Timer(Duration(milliseconds: isHost ? 1800 : 4000), () => _advance(s.q));
    }
  }

  Future<void> answer(int c) async {
    final DuelState s = state.value;
    if (s.status != 'question' || picks.value.containsKey(me.uid) || MultiDb.now(pin) < s.startAt) return;
    picks.value = {...picks.value, me.uid: c};
    await _ref.child('answers/${s.q}/${me.uid}').set({'c': c, 't': ServerValue.timestamp});
  }

  Future<void> _tryReveal(int q) async {
    if (_disposed) return;
    final TransactionResult r = await _ref.child('state').runTransaction((Object? cur) {
      final DuelState s = DuelState.of(cur);
      if (s.status != 'question' || s.q != q) return Transaction.abort();
      return Transaction.success({'status': 'reveal', 'q': s.q, 'startAt': s.startAt, 'dur': s.dur});
    });
    if (!r.committed || _disposed) return;
    final DuelState s = DuelState.of(r.snapshot.value);
    final int key = q < questions.length ? questions[q].a : -1;
    final DataSnapshot ans = await _ref.child('answers/$q').get();
    final Map<String, Object?> up = <String, Object?>{'reveal/$q': {'correct': key}};
    for (final DuelPlayer p in players.value) {
      final DataSnapshot a = ans.child(p.uid);
      final int c = _i(a.child('c').value, -1), t = _i(a.child('t').value);
      final bool ok = c == key && key >= 0;
      final int gain = ok ? MultiScore.points(elapsedMs: t - s.startAt, durMs: s.dur, streak: 0) : 0;
      up['players/${p.uid}/score'] = p.score + gain;
      up['players/${p.uid}/correct'] = p.correct + (ok ? 1 : 0);
    }
    await _ref.update(up);
  }

  Future<void> _advance(int q) async {
    if (_disposed) return;
    final int n = questions.length;
    await _ref.child('state').runTransaction((Object? cur) {
      final DuelState s = DuelState.of(cur);
      if (s.status != 'reveal' || s.q != q) return Transaction.abort();
      if (q + 1 >= n) return Transaction.success({'status': 'end', 'q': q, 'startAt': s.startAt, 'dur': s.dur});
      return Transaction.success({'status': 'question', 'q': q + 1, 'startAt': MultiDb.now(pin) + 300, 'dur': s.dur});
    });
  }

  Future<void> leave() async {
    try {
      await _ref.child('players/${me.uid}/online').onDisconnect().cancel();
      if (state.value.status == 'waiting' && isHost) {
        await _ref.remove(); // duel belum dimulai → hapus ruang
      } else if (state.value.status != 'end') {
        await _ref.child('players/${me.uid}/online').set(false);
      }
    } catch (_) {}
    dispose();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _nextTimer?.cancel();
    _ansSub?.cancel();
    for (final StreamSubscription<DatabaseEvent> s in _subs) {
      s.cancel();
    }
    for (final ChangeNotifier n in [meta, state, players, picks, gone]) {
      n.dispose();
    }
  }
}

// ============================================================================
// ANTREAN CARI LAWAN
// ============================================================================
class ArenaQueue {
  ArenaQueue(this.arena, this.setId, this.me);
  final String arena, setId;
  final MultiMe me;

  DatabaseReference get _q => FirebaseDatabase.instance.ref('arena_queue/${_key('${arena}_$setId')}');
  static String _key(String s) => s.replaceAll(RegExp(r'[.#$\[\]/]'), '_');

  StreamSubscription<DatabaseEvent>? _mineSub;
  Timer? _scan;
  int _myAt = 0;
  bool _stopped = false;

  /// Mulai mencari. [onMatch] dipanggil sekali dengan (PIN, saya pembuat ruang?).
  Future<void> start({required Future<int> Function() createRoom, required void Function(int pin, bool creator) onMatch}) async {
    await MultiDb.ensureClock(0);
    _myAt = MultiDb.now(0);
    await _q.child(me.uid).set({'name': me.name, if (me.photo != null) 'photo': me.photo, 'at': ServerValue.timestamp, 'room': null});
    await _q.child(me.uid).onDisconnect().remove();
    final Object? at = (await _q.child('${me.uid}/at').get()).value;
    if (at is num) _myAt = at.toInt();
    // diklaim pemain lain → masuk ruangnya
    _mineSub = _q.child('${me.uid}/room').onValue.listen((e) {
      final Object? v = e.snapshot.value;
      if (_stopped || v is! num) return;
      _stopped = true;
      onMatch(v.toInt(), false);
    });
    Future<void> tryClaim() async {
      if (_stopped) return;
      final DataSnapshot w = await _q.orderByChild('at').limitToFirst(10).get();
      for (final DataSnapshot c in w.children) {
        if (_stopped) return;
        final String? uid = c.key;
        final Object? v = c.value;
        if (uid == null || uid == me.uid || v is! Map || v['room'] != null) continue;
        final int theirAt = _i(v['at']);
        if (theirAt >= _myAt) continue; // hanya klaim yang menunggu lebih lama
        if (MultiDb.now(0) - theirAt > 90000) continue; // antrean basi
        // kunci diri sendiri dulu agar tidak sekaligus diklaim orang lain
        final TransactionResult self = await _q.child('${me.uid}/room').runTransaction((Object? cur) => cur == null ? Transaction.success('busy') : Transaction.abort());
        if (!self.committed) return; // sudah diklaim → pendengar di atas yang menangani
        final int pin = await createRoom();
        final TransactionResult claim = await _q.child('$uid/room').runTransaction((Object? cur) => cur == null ? Transaction.success(pin) : Transaction.abort());
        if (claim.committed) {
          _stopped = true;
          await _q.child(me.uid).remove();
          onMatch(pin, true);
          return;
        }
        // gagal mengklaim → buka kunci diri, hapus ruang, coba lagi nanti
        await _q.child('${me.uid}/room').set(null);
        unawaited(MultiDb.room(pin).remove());
      }
    }

    await tryClaim();
    _scan = Timer.periodic(const Duration(seconds: 3), (_) => tryClaim());
  }

  Future<void> stop() async {
    _stopped = true;
    _scan?.cancel();
    await _mineSub?.cancel();
    try {
      await _q.child(me.uid).onDisconnect().cancel();
      await _q.child(me.uid).remove();
    } catch (_) {}
  }
}

// ============================================================================
// LOBI DUEL ONLINE — cari lawan · tantang teman · masukkan PIN
// ============================================================================
class ArenaDuelLobby extends StatefulWidget {
  final String arenaId, setId, title, botLevel;
  final List<ArenaQ> questions;
  final int seconds;
  final bool points;
  const ArenaDuelLobby({super.key, required this.arenaId, required this.setId, required this.title, required this.questions, required this.seconds, required this.botLevel, required this.points});

  static Future<void> open(BuildContext context, {required String arenaId, required String setId, required String title, required List<ArenaQ> questions, required int seconds, required String botLevel, required bool points}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ArenaDuelLobby(arenaId: arenaId, setId: setId, title: title, questions: questions, seconds: seconds, botLevel: botLevel, points: points)));

  @override
  State<ArenaDuelLobby> createState() => _ArenaDuelLobbyState();
}

class _ArenaDuelLobbyState extends State<ArenaDuelLobby> with SingleTickerProviderStateMixin {
  static const int waitSec = 30;
  final ValueNotifier<bool> _searching = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _busy = ValueNotifier<bool>(false);
  late final AnimationController _wait = AnimationController(vsync: this, duration: const Duration(seconds: waitSec));
  ArenaQueue? _queue;

  @override
  void initState() {
    super.initState();
    _wait.addStatusListener((s) {
      if (s == AnimationStatus.completed && _searching.value) _toBot();
    });
  }

  @override
  void dispose() {
    unawaited(_queue?.stop());
    _wait.dispose();
    _searching.dispose();
    _busy.dispose();
    super.dispose();
  }

  String get _arena => widget.points ? widget.arenaId : '';

  Future<void> _search() async {
    final MultiMe? me = multiMe();
    if (me == null) {
      AddonNotify.warning(context, 'Masuk ke akun dulu untuk duel online.');
      return;
    }
    _searching.value = true;
    _wait.forward(from: 0);
    final ArenaQueue q = _queue = ArenaQueue(widget.arenaId, widget.setId, me);
    try {
      await q.start(
        createRoom: () => ArenaDuelRoom.make(me: me, title: widget.title, questions: widget.questions, seconds: widget.seconds, arena: _arena, public: true),
        onMatch: (pin, creator) => _enter(me, pin),
      );
    } catch (e, st) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st, library: 'Arena', context: ErrorDescription('Cari lawan')));
      _cancel();
      if (mounted) AddonNotify.error(context, multiFriendly(e), title: 'Gagal mencari lawan');
    }
  }

  void _cancel() {
    _wait.stop();
    _searching.value = false;
    unawaited(_queue?.stop());
    _queue = null;
  }

  Future<void> _enter(MultiMe me, int pin) async {
    _wait.stop();
    final ArenaQueue? q = _queue;
    _queue = null;
    unawaited(q?.stop());
    final (ArenaDuelRoom? room, String? err) = await ArenaDuelRoom.join(me: me, pin: pin);
    if (!mounted) {
      room?.dispose();
      return;
    }
    _searching.value = false;
    if (room == null) {
      AddonNotify.error(context, err ?? 'Gagal masuk duel.');
      return;
    }
    HapticFeedback.mediumImpact();
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ArenaDuelScreen(room: room)));
  }

  Future<void> _toBot() async {
    _cancel();
    if (!mounted) return;
    AddonNotify.info(context, 'Belum ada lawan. Kamu main melawan komputer.', title: 'Komputer');
    await ArenaBotScreen.open(context, title: widget.title, questions: List<ArenaQ>.from(widget.questions), seconds: widget.seconds, level: widget.botLevel, arenaId: widget.points ? widget.arenaId : null);
  }

  Future<void> _challenge() async {
    final MultiMe? me = multiMe();
    if (me == null) {
      AddonNotify.warning(context, 'Masuk ke akun dulu untuk menantang teman.');
      return;
    }
    _busy.value = true;
    try {
      final ArenaDuelRoom room = await ArenaDuelRoom.create(me: me, title: widget.title, questions: widget.questions, seconds: widget.seconds, arena: _arena);
      _busy.value = false;
      if (mounted) await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ArenaDuelScreen(room: room)));
    } catch (e, st) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: st, library: 'Arena', context: ErrorDescription('Tantang teman')));
      if (mounted) AddonNotify.error(context, multiFriendly(e), title: 'Gagal membuat duel');
    } finally {
      if (mounted) _busy.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiScaffold(
      title: 'Duel Online · ${widget.title}',
      onBack: () => Navigator.of(context).maybePop(),
      body: Stack(children: [
        ValueListenableBuilder<bool>(
          valueListenable: _searching,
          builder: (_, s, __) => s ? _searchingView() : _options(),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: _busy,
          builder: (_, b, __) => b ? const ColoredBox(color: Color(0x55000000), child: Center(child: CircularProgressIndicator())) : const SizedBox.shrink(),
        ),
      ]),
    );
  }

  Widget _option(IconData icon, String title, String sub, Color c, VoidCallback onTap) => ArenaTile(icon: icon, title: title, subtitle: sub, color: c, onTap: onTap);

  Widget _options() => ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
        ArenaPanel(
          child: Row(children: [
            ArenaTag('${widget.questions.length} soal'),
            const SizedBox(width: 6),
            ArenaTag('${widget.seconds} detik / soal'),
            const Spacer(),
            if (widget.points) ArenaPill('menang +15 poin', icon: Icons.star_rounded, color: const Color(0xFFF59E0B)),
          ]),
        ),
        const SizedBox(height: 14),
        _option(Icons.travel_explore_rounded, 'Cari lawan', 'Dipasangkan dengan pemain lain yang sedang mencari', ArenaFx.pink, _search),
        _option(Icons.person_add_alt_1_rounded, 'Tantang teman', 'Buat PIN, lalu kirim ke temanmu', ArenaFx.sky, _challenge),
        _option(Icons.dialpad_rounded, 'Punya PIN?', 'Masukkan PIN dari temanmu', ArenaFx.mint, () => MultiJoinScreen.open(context)),
      ]);

  Widget _searchingView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 140,
              height: 140,
              child: AnimatedBuilder(
                animation: _wait,
                builder: (_, __) => Stack(alignment: Alignment.center, children: [
                  SizedBox.expand(child: CircularProgressIndicator(value: 1 - _wait.value, strokeWidth: 7, backgroundColor: ArenaFx.line, color: const Color(0xFFF472B6))),
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.travel_explore_rounded, size: 40, color: Color(0xFFF472B6)),
                    Text('${(waitSec * (1 - _wait.value)).ceil()} dtk', style: ArenaFx.h(14)),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            Text('Mencari lawan…', style: ArenaFx.h(16)),
            const SizedBox(height: 4),
            Text('Set: ${widget.title}', textAlign: TextAlign.center, style: ArenaFx.t(13)),
            const SizedBox(height: 18),
            ArenaButton('Batal', icon: Icons.close_rounded, onTap: _cancel),
            const SizedBox(height: 8),
            TextButton(onPressed: _toBot, child: Text('Lawan komputer sekarang', style: ArenaFx.t(13, color: ArenaFx.cyanInk, w: FontWeight.w600))),
          ]),
        ),
      );
}

// ============================================================================
// LAYAR DUEL
// ============================================================================
class ArenaDuelScreen extends StatefulWidget {
  final ArenaDuelRoom room;
  const ArenaDuelScreen({super.key, required this.room});
  @override
  State<ArenaDuelScreen> createState() => _ArenaDuelScreenState();
}

class _ArenaDuelScreenState extends State<ArenaDuelScreen> {
  ArenaDuelRoom get r => widget.room;
  late final Listenable _all = Listenable.merge([r.meta, r.state, r.players, r.picks, r.gone]);
  bool _awarded = false;

  @override
  void initState() {
    super.initState();
    r.state.addListener(_onState);
  }

  @override
  void dispose() {
    r.state.removeListener(_onState);
    r.leave();
    super.dispose();
  }

  void _onState() {
    if (r.state.value.status != 'end' || _awarded || r.arena.isEmpty) return;
    final DuelPlayer? me = r.mine, rv = r.rival;
    if (me == null) return;
    _awarded = true;
    final int result = rv == null ? 1 : me.score.compareTo(rv.score);
    final int pts = ArenaPoints.duel(correct: me.correct, result: result);
    unawaited(ArenaPoints.award(arenaId: r.arena, points: pts, win: result > 0));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AddonNotify.success(context, '+$pts poin', title: result > 0 ? 'Menang' : (result == 0 ? 'Seri' : 'Belum menang'));
    });
  }

  Future<void> _exit() async {
    final String st = r.state.value.status;
    final bool ok = st == 'end' || st == 'waiting' || r.gone.value != null || await AddonDialog.confirm(context, title: 'Tinggalkan duel?', message: 'Lawanmu akan menang jika kamu keluar.', confirmText: 'Keluar', destructive: true);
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
          final DuelState s = r.state.value;
          return MultiScaffold(
            title: 'Duel · ${r.title}',
            onBack: _exit,
            body: r.gone.value != null
                ? _msg(Icons.logout_rounded, r.gone.value!)
                : switch (s.status) {
                    'waiting' => _waiting(),
                    'end' => _end(),
                    _ => _play(s),
                  },
          );
        },
      ),
    );
  }

  Widget _msg(IconData icon, String t, {String? sub}) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: ArenaFx.orange),
            const SizedBox(height: 12),
            Text(t, textAlign: TextAlign.center, style: ArenaFx.h(15)),
            if (sub != null) ...[const SizedBox(height: 6), Text(sub, textAlign: TextAlign.center, style: ArenaFx.t(13))],
            const SizedBox(height: 16),
            ArenaButton('Kembali', primary: true, onTap: () => Navigator.of(context).pop()),
          ]),
        ),
      );

  Widget _waiting() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.sports_mma_rounded, size: 52, color: Color(0xFFF472B6)),
            const SizedBox(height: 10),
            Text(r.isPublic ? 'Lawan ditemukan. Menyiapkan duel…' : 'Bagikan PIN ini ke temanmu', textAlign: TextAlign.center, style: ArenaFx.h(16)),
            if (!r.isPublic) ...[
              const SizedBox(height: 12),
              Row(mainAxisSize: MainAxisSize.min, children: [
                MultiPinText(r.pin, size: 48),
                const SizedBox(width: 6),
                ArenaIconBtn(Icons.copy_rounded, tooltip: 'Salin PIN', size: 38, onTap: () {
                  Clipboard.setData(ClipboardData(text: '${r.pin}'));
                  AddonNotify.success(context, 'PIN disalin.');
                }),
              ]),
              const SizedBox(height: 6),
              Text('Teman membuka Arena → Gabung dengan PIN', style: ArenaFx.t(12.5)),
            ],
            const SizedBox(height: 18),
            const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3)),
            const SizedBox(height: 8),
            Text('Menunggu lawan bergabung…', style: ArenaFx.t(13)),
          ]),
        ),
      );

  Widget _scoreBar() {
    final DuelPlayer? me = r.mine, rv = r.rival;
    final bool meAns = r.picks.value.containsKey(r.me.uid), rvAns = rv != null && r.picks.value.containsKey(rv.uid);
    Widget side(DuelPlayer? p, String fallback, bool answered, Color c, {bool right = false}) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: c.withOpacity(0.10), borderRadius: BorderRadius.circular(14)),
            child: Row(mainAxisAlignment: right ? MainAxisAlignment.end : MainAxisAlignment.start, children: [
              if (!right) ...[MultiAvatar(name: p?.name ?? fallback, photo: p?.photo, size: 30, faded: p != null && !p.online), const SizedBox(width: 8)],
              Flexible(
                child: Column(crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                  Text(p?.name ?? fallback, maxLines: 1, overflow: TextOverflow.ellipsis, style: ArenaFx.t(11.5, w: FontWeight.w600)),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    if (answered && right) Padding(padding: const EdgeInsets.only(right: 4), child: Icon(Icons.check_circle_rounded, size: 14, color: c)),
                    Text('${p?.score ?? 0}', style: ArenaFx.h(16)),
                    if (answered && !right) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.check_circle_rounded, size: 14, color: c)),
                  ]),
                ]),
              ),
              if (right) ...[const SizedBox(width: 8), MultiAvatar(name: p?.name ?? fallback, photo: p?.photo, size: 30, faded: p != null && !p.online)],
            ]),
          ),
        );
    return Row(children: [side(me, 'Kamu', meAns, ArenaFx.orange), const SizedBox(width: 8), side(rv, 'Lawan', rvAns, ArenaFx.teal, right: true)]);
  }

  Widget _play(DuelState s) {
    final DuelQ? q = s.q >= 0 && s.q < r.questions.length ? r.questions[s.q] : null;
    final bool rv = s.status == 'reveal';
    final int? mine = r.picks.value[r.me.uid];
    final DuelPlayer? opp = r.rival;
    final int? theirs = opp == null ? null : r.picks.value[opp.uid];
    return ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 20), children: [
      _scoreBar(),
      const SizedBox(height: 12),
      Row(children: [
        ArenaTag('Soal ${s.q + 1} / ${r.questions.length}'),
        if (opp != null && !opp.online) ...[const SizedBox(width: 6), ArenaTag('lawan terputus', color: ArenaFx.bad)],
        const Spacer(),
        if (!rv) MultiCountdown(pin: r.pin, endsAt: s.endsAt, durMs: s.dur, size: 48),
      ]),
      const SizedBox(height: 12),
      if (q != null) ...[
        MultiFitText(q.q, style: ArenaFx.h(16), maxLines: 5),
        const SizedBox(height: 14),
        MultiOptionGrid(
          options: q.o,
          item: (i) => MultiOptionButton(
            index: i,
            text: q.o[i],
            minHeight: 62,
            selected: mine == i,
            state: rv ? (i == q.a ? true : (i == mine ? false : null)) : null,
            dim: rv ? (i != q.a && i != mine) : (mine != null && mine != i),
            onTap: rv || mine != null ? null : () => r.answer(i),
          ),
        ),
        const SizedBox(height: 12),
        if (rv)
          Text(
            [mine == q.a ? 'Benar' : (mine == null ? 'Waktu habis.' : 'Belum tepat.'), if (opp != null) (theirs == q.a ? '${opp.name} benar.' : '${opp.name} salah.')].join(' '),
            textAlign: TextAlign.center,
            style: ArenaFx.t(13, color: ArenaFx.body, w: FontWeight.w600),
          )
        else if (mine != null)
          Text('Jawaban terkirim. Menunggu lawan…', textAlign: TextAlign.center, style: ArenaFx.t(13)),
      ],
    ]);
  }

  Widget _end() {
    final DuelPlayer? me = r.mine, rv = r.rival;
    final int res = me == null ? -1 : (rv == null ? 1 : me.score.compareTo(rv.score));
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Icon(res > 0 ? Icons.emoji_events_rounded : (res == 0 ? Icons.handshake_rounded : Icons.sentiment_neutral_rounded), size: 64, color: res > 0 ? const Color(0xFFF59E0B) : ArenaFx.orange),
            const SizedBox(height: 10),
            Text(res > 0 ? 'Kamu menang' : (res == 0 ? 'Seri' : '${rv?.name ?? 'Lawan'} menang'), textAlign: TextAlign.center, style: ArenaFx.h(18)),
            const SizedBox(height: 16),
            _scoreBar(),
            const SizedBox(height: 10),
            Text('Benar: kamu ${me?.correct ?? 0} · ${rv?.name ?? 'Lawan'} ${rv?.correct ?? 0} dari ${r.questions.length} soal', textAlign: TextAlign.center, style: ArenaFx.t(13)),
            const SizedBox(height: 20),
            ArenaButton('Selesai', icon: Icons.check_rounded, primary: true, expand: true, height: 50, onTap: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    );
  }
}
