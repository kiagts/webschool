// ============================================================================
// MULTIPLAYER — KONEKSI REALTIME DATABASE (siap dipecah ke banyak database)
// ----------------------------------------------------------------------------
// Sekarang cukup satu database (bawaan proyek). Bila kelak ramai sekali,
// buat database tambahan di Firebase Console lalu daftarkan URL-nya di
// [MultiDb.shards] — ruang dibagi otomatis menurut PIN, tanpa ubah kode lain.
// ============================================================================

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

class MultiDb {
  MultiDb._();

  /// URL database tambahan (kosong = pakai database bawaan proyek).
  /// Contoh: ['https://skulhub-rooms-1.asia-southeast1.firebasedatabase.app',
  ///          'https://skulhub-rooms-2.asia-southeast1.firebasedatabase.app']
  static const List<String> shards = <String>[];

  static FirebaseDatabase _forUrl(String? url) => url == null ? FirebaseDatabase.instance : FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: url);

  /// Database tempat ruang [pin] berada (deterministik dari PIN).
  static FirebaseDatabase forPin(int pin) => shards.isEmpty ? _forUrl(null) : _forUrl(shards[pin % shards.length]);

  static DatabaseReference room(int pin) => forPin(pin).ref('rooms/$pin');

  // ------------------------------------------------------------------ waktu server
  static final Map<FirebaseDatabase, int> _offset = <FirebaseDatabase, int>{};
  static final Map<FirebaseDatabase, StreamSubscription<DatabaseEvent>> _offSub = <FirebaseDatabase, StreamSubscription<DatabaseEvent>>{};
  static final Map<FirebaseDatabase, Completer<void>> _offReady = <FirebaseDatabase, Completer<void>>{};

  /// True bila selisih waktu server untuk ruang [pin] sudah diterima.
  static bool hasServerOffset(int pin) => _offset.containsKey(forPin(pin));

  /// Pantau selisih jam HP vs server (agar hitung mundur sama di semua HP).
  static void watchClock(int pin) {
    final FirebaseDatabase db = forPin(pin);
    final Completer<void> ready = _offReady.putIfAbsent(db, Completer<void>.new);
    _offSub[db] ??= db.ref('.info/serverTimeOffset').onValue.listen((e) {
      final Object? v = e.snapshot.value;
      if (v is num) {
        _offset[db] = v.toInt();
        if (!ready.isCompleted) ready.complete();
      }
    });
  }

  /// Tunggu offset waktu server siap (maks [timeout]) sebelum memakai [now].
  static Future<void> ensureClock(int pin, {Duration timeout = const Duration(seconds: 2)}) async {
    watchClock(pin);
    final FirebaseDatabase db = forPin(pin);
    if (_offset.containsKey(db)) return;
    final Completer<void>? ready = _offReady[db];
    if (ready == null || ready.isCompleted) return;
    try {
      await ready.future.timeout(timeout);
    } on TimeoutException {
      // tetap lanjut memakai jam perangkat bila koneksi lambat
    }
  }

  /// Perkiraan waktu server sekarang (ms sejak epoch).
  static int now(int pin) => DateTime.now().millisecondsSinceEpoch + (_offset[forPin(pin)] ?? 0);
}
