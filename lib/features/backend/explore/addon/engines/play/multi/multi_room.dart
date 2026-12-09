// ============================================================================
// MULTIPLAYER — MESIN RUANG (Kuis Langsung & Bertahan Hidup)
// ----------------------------------------------------------------------------
// Struktur RTDB (satu ruang = satu PIN 6 angka):
//   rooms/{pin}/meta       host, hostName, mode, title, max, locked, qCount,
//                          qTime, createdAt, expiresAt
//   rooms/{pin}/state      status (lobby|question|reveal|end), q, startAt,
//                          dur, hostOnline
//   rooms/{pin}/questions/{i}  { q, o:[pilihan] }        ← TANPA kunci jawaban
//   rooms/{pin}/answers/{i}/{uid}  { c, t }              ← pilihan + waktu server
//   rooms/{pin}/reveal/{i}  { correct, counts:[…] }
//   rooms/{pin}/players/{uid}  name, photo, score, streak, alive, online, last
//   rooms/{pin}/kicked/{uid}   true
//   keys/{pin}             [indeks jawaban benar]        ← hanya tuan rumah
// Tuan rumah yang menghitung skor (satu sumber kebenaran, mudah dikunci
// dengan aturan keamanan nanti). Tanpa setState: semua lewat ValueNotifier.
// ============================================================================

import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import 'multi_db.dart';

enum MultiMode { live, survival }

extension MultiModeX on MultiMode {
  String get id => this == MultiMode.live ? 'live' : 'survival';
  String get label => this == MultiMode.live ? 'Kuis Langsung' : 'Bertahan Hidup';
  static MultiMode of(String? s) => s == 'survival' ? MultiMode.survival : MultiMode.live;
}

class MultiMe {
  final String uid, name;
  final String? photo;
  const MultiMe(this.uid, this.name, this.photo);
}

class MultiQuestion {
  final String q;
  final List<String> options;
  final int answer;
  const MultiQuestion(this.q, this.options, this.answer);
}

/// Soal yang dilihat pemain (tanpa jawaban).
class MultiPublicQ {
  final String q;
  final List<String> options;
  const MultiPublicQ(this.q, this.options);
  static MultiPublicQ? of(Object? v) {
    if (v is! Map) return null;
    final Object? o = v['o'];
    return MultiPublicQ('${v['q'] ?? ''}', o is List ? [for (final Object? x in o) '$x'] : const []);
  }
}

class MultiPlayer {
  final String uid, name;
  final String? photo;
  final int score, streak;
  final bool alive, online;
  final int lastQ, lastGain;
  final bool lastOk;
  const MultiPlayer({required this.uid, required this.name, this.photo, this.score = 0, this.streak = 0, this.alive = true, this.online = true, this.lastQ = -1, this.lastGain = 0, this.lastOk = false});

  static MultiPlayer of(String uid, Map v) {
    final Object? last = v['last'];
    return MultiPlayer(
      uid: uid,
      name: '${v['name'] ?? 'Pemain'}',
      photo: v['photo'] as String?,
      score: _i(v['score']),
      streak: _i(v['streak']),
      alive: v['alive'] != false,
      online: v['online'] != false,
      lastQ: last is Map ? _i(last['q'], -1) : -1,
      lastGain: last is Map ? _i(last['gain']) : 0,
      lastOk: last is Map && last['ok'] == true,
    );
  }
}

class MultiMeta {
  final String host, hostName, title;
  final String arena; // id Arena untuk poin papan peringkat ('' = tanpa poin)
  final MultiMode mode;
  final int max, qCount, qTime, expiresAt;
  final bool locked;
  const MultiMeta({required this.host, required this.hostName, required this.title, required this.mode, required this.max, required this.qCount, required this.qTime, required this.expiresAt, required this.locked, this.arena = ''});
  static MultiMeta? of(Object? v) {
    if (v is! Map || v['host'] == null) return null;
    return MultiMeta(
      host: '${v['host']}',
      hostName: '${v['hostName'] ?? ''}',
      title: '${v['title'] ?? 'Kuis'}',
      mode: MultiModeX.of(v['mode'] as String?),
      max: _i(v['max'], MultiRoom.maxPlayers),
      qCount: _i(v['qCount']),
      qTime: _i(v['qTime'], 20),
      expiresAt: _i(v['expiresAt']),
      locked: v['locked'] == true,
      arena: '${v['arena'] ?? ''}',
    );
  }
}

class MultiState {
  final String status; // lobby | question | reveal | end
  final int q, startAt, dur;
  final bool hostOnline;
  const MultiState({this.status = 'lobby', this.q = -1, this.startAt = 0, this.dur = 20000, this.hostOnline = true});
  static MultiState of(Object? v) {
    if (v is! Map) return const MultiState(status: 'lobby');
    return MultiState(status: '${v['status'] ?? 'lobby'}', q: _i(v['q'], -1), startAt: _i(v['startAt']), dur: _i(v['dur'], 20000), hostOnline: v['hostOnline'] != false);
  }

  int get endsAt => startAt + dur;
}

class MultiReveal {
  final int correct;
  final List<int> counts;
  const MultiReveal(this.correct, this.counts);
  static MultiReveal? of(Object? v) {
    if (v is! Map) return null;
    final Object? c = v['counts'];
    return MultiReveal(_i(v['correct'], -1), c is List ? [for (final Object? x in c) _i(x)] : const []);
  }
}

int _i(Object? v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;

/// Hasil percobaan masuk ruang.
class MultiJoin {
  final MultiRoom? room;
  final String? error;
  const MultiJoin(this.room, this.error);
}

class MultiRoom {
  MultiRoom._(this.pin, this.me, this.isHost) : _ref = MultiDb.room(pin);

  static const int maxPlayers = 100;
  static const Duration life = Duration(hours: 3);

  final int pin;
  final MultiMe me;
  final bool isHost;
  final DatabaseReference _ref;

  final ValueNotifier<MultiMeta?> meta = ValueNotifier<MultiMeta?>(null);
  final ValueNotifier<MultiState> state = ValueNotifier<MultiState>(const MultiState());
  final ValueNotifier<List<MultiPlayer>> players = ValueNotifier<List<MultiPlayer>>(const []);
  final ValueNotifier<MultiPublicQ?> question = ValueNotifier<MultiPublicQ?>(null);
  final ValueNotifier<MultiReveal?> reveal = ValueNotifier<MultiReveal?>(null);
  final ValueNotifier<int?> myAnswer = ValueNotifier<int?>(null);
  final ValueNotifier<int> answered = ValueNotifier<int>(0);

  /// Alasan ruang berakhir untuk pemain ini (dikeluarkan / ruang dihapus).
  final ValueNotifier<String?> gone = ValueNotifier<String?>(null);

  final List<StreamSubscription<DatabaseEvent>> _subs = <StreamSubscription<DatabaseEvent>>[];
  StreamSubscription<DatabaseEvent>? _qSub, _revSub, _ansSub;
  List<int> _keys = const [];
  Timer? _timer;
  bool _revealing = false;
  bool _disposed = false;
  int _shownQ = -2;

  // ------------------------------------------------------------------ buat
  static Future<MultiRoom> create({required MultiMe me, required MultiMode mode, required String title, required List<MultiQuestion> questions, int qTime = 20, int max = maxPlayers, String arena = ''}) async {
    if (questions.isEmpty) throw StateError('Belum ada soal.');
    final math.Random rnd = math.Random.secure();
    int pin = 0;
    for (int attempt = 0; attempt < 12 && pin == 0; attempt++) {
      final int p = 100000 + rnd.nextInt(900000);
      final TransactionResult r = await MultiDb.room(p).child('meta/host').runTransaction((Object? cur) => cur == null ? Transaction.success(me.uid) : Transaction.abort());
      if (r.committed) pin = p;
    }
    if (pin == 0) throw StateError('Gagal membuat PIN, coba lagi.');
    await MultiDb.ensureClock(pin);
    final List<MultiQuestion> qs = questions.take(100).toList();
    await MultiDb.room(pin).update({
      'meta/hostName': me.name,
      'meta/mode': mode.id,
      'meta/title': title,
      'meta/max': max.clamp(2, maxPlayers),
      'meta/locked': false,
      'meta/qCount': qs.length,
      'meta/qTime': qTime,
      'meta/arena': arena,
      'meta/createdAt': ServerValue.timestamp,
      'meta/expiresAt': MultiDb.now(pin) + life.inMilliseconds,
      'state': {'status': 'lobby', 'q': -1, 'hostOnline': true},
      'questions': {for (int i = 0; i < qs.length; i++) '$i': {'q': qs[i].q, 'o': qs[i].options}},
    });
    await MultiDb.forPin(pin).ref('keys/$pin').set([for (final MultiQuestion q in qs) q.answer]);
    unawaited(_sweep(pin));
    final MultiRoom room = MultiRoom._(pin, me, true).._keys = [for (final MultiQuestion q in qs) q.answer];
    room._listen();
    return room;
  }

  /// Hapus ruang kedaluwarsa (maks 20 sekali jalan) — ringan, tanpa server.
  static Future<void> _sweep(int pin) async {
    if (!MultiDb.hasServerOffset(pin)) return;
    try {
      final FirebaseDatabase db = MultiDb.forPin(pin);
      // startAt(1): ruang yang baru dipesan (expiresAt belum terisi) tidak ikut terhapus
      final DataSnapshot old = await db.ref('rooms').orderByChild('meta/expiresAt').startAt(1).endAt(MultiDb.now(pin)).limitToFirst(20).get();
      for (final DataSnapshot c in old.children) {
        if (c.key == null || c.key == '$pin') continue;
        try {
          await db.ref('rooms/${c.key}').remove();
          await db.ref('keys/${c.key}').remove(); // diizinkan aturan bila ruangnya sudah tidak ada
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('sweep ruang: $e');
    }
  }

  /// Mode ruang [pin] apa adanya (live | survival | duel | race | cc), null = tidak ada.
  static Future<String?> modeOf(int pin) async {
    final Object? v = (await MultiDb.room(pin).child('meta/mode').get()).value;
    return v == null ? null : '$v';
  }

  // ------------------------------------------------------------------ gabung
  static Future<MultiJoin> join({required MultiMe me, required int pin}) async {
    if (pin < 100000 || pin > 999999) return const MultiJoin(null, 'PIN terdiri dari 6 angka.');
    await MultiDb.ensureClock(pin);
    final DatabaseReference ref = MultiDb.room(pin);
    final DataSnapshot metaSnap = await ref.child('meta').get();
    final MultiMeta? m = MultiMeta.of(metaSnap.value);
    if (m == null) return const MultiJoin(null, 'Ruang dengan PIN itu tidak ditemukan.');
    if (m.expiresAt > 0 && m.expiresAt < MultiDb.now(pin)) return const MultiJoin(null, 'Ruang ini sudah berakhir.');
    // tuan rumah kembali (mis. aplikasi sempat tertutup)
    if (m.host == me.uid) {
      final DataSnapshot k = await MultiDb.forPin(pin).ref('keys/$pin').get();
      final Object? kv = k.value;
      final MultiRoom room = MultiRoom._(pin, me, true).._keys = kv is List ? [for (final Object? x in kv) _i(x, -1)] : const [];
      room._listen();
      return MultiJoin(room, null);
    }
    if ((await ref.child('kicked/${me.uid}').get()).value == true) return const MultiJoin(null, 'Kamu dikeluarkan dari ruang ini oleh tuan rumah.');
    final MultiState st = MultiState.of((await ref.child('state').get()).value);
    if (st.status == 'end') return const MultiJoin(null, 'Permainan di ruang ini sudah selesai.');
    final DataSnapshot mine = await ref.child('players/${me.uid}').get();
    if (mine.value == null) {
      if (m.locked) return const MultiJoin(null, 'Ruang dikunci oleh tuan rumah.');
      final DataSnapshot all = await ref.child('players').get();
      if (all.children.length >= m.max) return MultiJoin(null, 'Ruang penuh (${m.max} pemain).');
      final bool lateSurvivor = m.mode == MultiMode.survival && st.status != 'lobby';
      await ref.child('players/${me.uid}').set({
        'name': me.name,
        if (me.photo != null) 'photo': me.photo,
        'score': 0,
        'streak': 0,
        'alive': !lateSurvivor, // Bertahan Hidup: datang terlambat = penonton
        'online': true,
        'joinedAt': ServerValue.timestamp,
      });
    }
    final MultiRoom room = MultiRoom._(pin, me, false);
    room._listen();
    return MultiJoin(room, null);
  }

  // ------------------------------------------------------------------ dengar
  void _listen() {
    final FirebaseDatabase db = MultiDb.forPin(pin);
    // kehadiran (online/offline) + pemulihan saat koneksi kembali
    _subs.add(db.ref('.info/connected').onValue.listen((e) {
      if (_disposed || e.snapshot.value != true) return;
      if (isHost) {
        _ref.child('state/hostOnline').onDisconnect().set(false);
        _ref.child('state/hostOnline').set(true);
      } else if (gone.value == null) {
        // hanya bila masih terdaftar — pemain yang dikeluarkan tidak "hidup" lagi
        _ref.child('players/${me.uid}').get().then((snap) {
          if (_disposed || snap.value == null || gone.value != null) return;
          _ref.child('players/${me.uid}/online').onDisconnect().set(false);
          _ref.child('players/${me.uid}/online').set(true);
        });
      }
    }));
    _subs.add(_ref.child('meta').onValue.listen((e) {
      if (_disposed) return;
      final MultiMeta? m = MultiMeta.of(e.snapshot.value);
      if (m == null) {
        // ruang dihapus: hentikan penanda offline otomatis (agar tidak membuat data yatim)
        if (!isHost) _ref.child('players/${me.uid}/online').onDisconnect().cancel();
        // permainan sudah selesai → podium tetap tampil
        if (state.value.status != 'end') gone.value ??= 'Ruang sudah ditutup oleh tuan rumah.';
        return;
      }
      meta.value = m;
    }));
    _subs.add(_ref.child('state').onValue.listen((e) {
      if (_disposed) return;
      if (e.snapshot.value == null) return; // ruang dihapus — ditangani pendengar meta
      _onState(MultiState.of(e.snapshot.value));
    }));
    _subs.add(_ref.child('players').onValue.listen((e) {
      if (_disposed) return;
      final Object? v = e.snapshot.value;
      if (v == null && state.value.status == 'end') return; // podium tetap tampil
      final List<MultiPlayer> l = <MultiPlayer>[
        if (v is Map)
          for (final MapEntry<Object?, Object?> x in v.entries)
            if (x.value is Map) MultiPlayer.of('${x.key}', x.value! as Map),
      ]..sort((a, b) => b.score != a.score ? b.score.compareTo(a.score) : a.name.compareTo(b.name));
      players.value = l;
      if (!isHost && state.value.status != 'lobby' && !l.any((p) => p.uid == me.uid) && gone.value == null) {
        gone.value = 'Kamu dikeluarkan dari ruang oleh tuan rumah.';
      }
      if (isHost) _maybeEarlyReveal();
    }));
    if (!isHost) {
      _subs.add(_ref.child('kicked/${me.uid}').onValue.listen((e) {
        if (!_disposed && e.snapshot.value == true) gone.value = 'Kamu dikeluarkan dari ruang oleh tuan rumah.';
      }));
    }
  }

  void _onState(MultiState s) {
    final MultiState prev = state.value;
    state.value = s;
    if (s.q != _shownQ && s.q >= 0) {
      _shownQ = s.q;
      myAnswer.value = null;
      reveal.value = null;
      answered.value = 0;
      _qSub?.cancel();
      _qSub = _ref.child('questions/${s.q}').onValue.listen((e) {
        if (!_disposed) question.value = MultiPublicQ.of(e.snapshot.value);
      });
      _revSub?.cancel();
      _revSub = _ref.child('reveal/${s.q}').onValue.listen((e) {
        if (!_disposed) reveal.value = MultiReveal.of(e.snapshot.value);
      });
      _ansSub?.cancel();
      _ansSub = _ref.child('answers/${s.q}').onValue.listen((e) {
        if (_disposed) return;
        answered.value = e.snapshot.children.length;
        final Object? mine = e.snapshot.child(me.uid).child('c').value;
        if (mine is num && myAnswer.value == null) myAnswer.value = mine.toInt();
        if (isHost) _maybeEarlyReveal();
      });
    }
    if (isHost && s.status == 'question' && (prev.status != 'question' || prev.q != s.q)) {
      _timer?.cancel();
      final int left = s.endsAt - MultiDb.now(pin);
      _timer = Timer(Duration(milliseconds: math.max(300, left + 600)), _revealNow);
    }
  }

  // ------------------------------------------------------------------ tuan rumah
  int get aliveOnline => players.value.where((p) => p.alive && p.online).length;

  void _maybeEarlyReveal() {
    final MultiState s = state.value;
    if (s.status != 'question' || _revealing) return;
    final int need = players.value.where((p) => p.alive && p.online).length;
    if (need > 0 && answered.value >= need) _revealNow();
  }

  Future<void> start() => _ask(0);

  Future<void> _ask(int i) async {
    _revealing = false;
    await _ref.child('state').update({'status': 'question', 'q': i, 'startAt': ServerValue.timestamp, 'dur': (meta.value?.qTime ?? 20) * 1000});
  }

  /// Hitung skor soal sekarang lalu tampilkan jawaban.
  Future<void> _revealNow() async {
    if (_disposed) return;
    final MultiState s = state.value;
    if (!isHost || s.status != 'question' || _revealing) return;
    _revealing = true;
    _timer?.cancel();
    final int qi = s.q;
    final int key = qi < _keys.length ? _keys[qi] : -1;
    final DataSnapshot ans = await _ref.child('answers/$qi').get();
    final MultiPublicQ? pq = question.value;
    final List<int> counts = List<int>.filled(pq?.options.length ?? 4, 0);
    final Map<String, (int, int)> picks = <String, (int, int)>{};
    for (final DataSnapshot a in ans.children) {
      final Object? v = a.value;
      if (v is! Map || a.key == null) continue;
      final int c = _i(v['c'], -1), t = _i(v['t']);
      picks[a.key!] = (c, t);
      if (c >= 0 && c < counts.length) counts[c]++;
    }
    final bool survival = meta.value?.mode == MultiMode.survival;
    final List<MultiPlayer> ps = players.value;
    final Iterable<MultiPlayer> alive = ps.where((p) => p.alive);
    final bool anyRight = alive.any((p) => picks[p.uid]?.$1 == key);
    final Map<String, Object?> up = <String, Object?>{};
    for (final MultiPlayer p in ps) {
      final (int, int)? pick = picks[p.uid];
      final bool ok = pick != null && pick.$1 == key;
      final int gain = ok ? MultiScore.points(elapsedMs: pick.$2 - s.startAt, durMs: s.dur, streak: p.streak) : 0;
      up['players/${p.uid}/score'] = p.score + gain;
      up['players/${p.uid}/streak'] = ok ? p.streak + 1 : 0;
      up['players/${p.uid}/last'] = {'q': qi, 'ok': ok, 'gain': gain};
      // Bertahan Hidup: salah / tidak menjawab tersingkir — kecuali semua salah
      if (survival && p.alive && !ok && anyRight) up['players/${p.uid}/alive'] = false;
    }
    up['reveal/$qi'] = {'correct': key, 'counts': counts};
    up['state/status'] = 'reveal';
    await _ref.update(up);
  }

  /// Soal berikutnya, atau selesai bila habis / tinggal satu yang bertahan.
  Future<void> next() async {
    final MultiState s = state.value;
    final MultiMeta? m = meta.value;
    if (m == null) return;
    final int aliveCount = players.value.where((p) => p.alive).length;
    if (s.q + 1 >= m.qCount || (m.mode == MultiMode.survival && aliveCount <= 1 && players.value.length > 1)) {
      await end();
    } else {
      await _ask(s.q + 1);
    }
  }

  Future<void> skipToReveal() => _revealNow();

  Future<void> end() async {
    _timer?.cancel();
    await _ref.update({'state/status': 'end', 'meta/expiresAt': MultiDb.now(pin) + const Duration(minutes: 30).inMilliseconds});
  }

  Future<void> kick(String uid) => _ref.update({'kicked/$uid': true, 'players/$uid': null});

  Future<void> setLocked(bool v) => _ref.child('meta/locked').set(v);

  /// Tutup & hapus ruang (tuan rumah).
  Future<void> close() async {
    _timer?.cancel();
    await _ref.child('state/hostOnline').onDisconnect().cancel();
    await MultiDb.forPin(pin).ref('keys/$pin').remove();
    await _ref.remove();
  }

  // ------------------------------------------------------------------ pemain
  /// Kirim jawaban (sekali per soal, hanya saat waktu masih berjalan).
  Future<void> answer(int choice) async {
    final MultiState s = state.value;
    if (isHost || s.status != 'question' || myAnswer.value != null) return;
    final MultiPlayer? mePlayer = players.value.where((p) => p.uid == me.uid).firstOrNull;
    if (mePlayer != null && !mePlayer.alive) return;
    if (MultiDb.now(pin) > s.endsAt + 500) return;
    myAnswer.value = choice;
    await _ref.child('answers/${s.q}/${me.uid}').set({'c': choice, 't': ServerValue.timestamp});
  }

  /// Keluar dari ruang (pemain) — data pemain tetap ada agar bisa kembali.
  Future<void> leave() async {
    if (!isHost) {
      try {
        await _ref.child('players/${me.uid}/online').onDisconnect().cancel();
        if (gone.value == null && meta.value != null && state.value.status != 'end') await _ref.child('players/${me.uid}/online').set(false);
      } catch (_) {}
    }
    dispose();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    for (final StreamSubscription<DatabaseEvent> s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _qSub?.cancel();
    _revSub?.cancel();
    _ansSub?.cancel();
    for (final ValueNotifier<Object?> n in [meta, state, players, question, reveal, myAnswer, answered, gone]) {
      n.dispose();
    }
  }
}

/// Rumus skor: benar 500 + bonus kecepatan s.d. 500 + bonus beruntun s.d. 250.
class MultiScore {
  static int points({required int elapsedMs, required int durMs, required int streak}) {
    final double f = durMs <= 0 ? 0 : (elapsedMs / durMs).clamp(0.0, 1.0);
    return 500 + (500 * (1 - f)).round() + math.min(streak, 5) * 50;
  }
}
