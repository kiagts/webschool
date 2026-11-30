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

  /// Pantau selisih jam HP vs server (agar hitung mundur sama di semua HP).
  static void watchClock(int pin) {
    final FirebaseDatabase db = forPin(pin);
    _offSub[db] ??= db.ref('.info/serverTimeOffset').onValue.listen((e) {
      final Object? v = e.snapshot.value;
      if (v is num) _offset[db] = v.toInt();
    });
  }

  /// Perkiraan waktu server sekarang (ms sejak epoch).
  static int now(int pin) => DateTime.now().millisecondsSinceEpoch + (_offset[forPin(pin)] ?? 0);
}
