// ============================================================================
// ARENA — POIN & PAPAN PERINGKAT (Firestore)
// ----------------------------------------------------------------------------
//   arena_boards/{papan}/entries/{uid}
//     uid, name, photo, school_id, school_name, points, wins, matches, updated_at
// Nama papan:
//   {arenaId}__all · {arenaId}__w2026-49                 ← per Arena (nasional)
//   {arenaId}__all__s_{sekolah} · {arenaId}__w…__s_{…}   ← per Arena, per sekolah
//   _global__…                                           ← gabungan semua Arena
// Kueri hanya orderBy('points') di subkoleksi → tidak perlu indeks gabungan.
// ============================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';

import '../play/multi/multi_hub_screen.dart' show multiMe;
import '../play/multi/multi_room.dart' show MultiMe;

/// Identitas pemain Arena (dari akun yang login).
class ArenaPlayer {
  final String uid, name;
  final String? photo;
  final String schoolId, schoolName;
  const ArenaPlayer({required this.uid, required this.name, this.photo, this.schoolId = '', this.schoolName = ''});
}

String? _try(Object? Function() f) {
  try {
    final String s = '${f() ?? ''}'.trim();
    return s.isEmpty || s == 'null' ? null : s;
  } catch (_) {
    return null; // field tidak ada di model user
  }
}

/// Pemain yang sedang login (null = belum login).
/// SEKOLAH: menyesuaikan nama field di model user Anda — ubah di sini bila berbeda.
ArenaPlayer? arenaPlayer() {
  final MultiMe? me = multiMe();
  if (me == null) return null;
  final dynamic u = Get.isRegistered<UserController>() ? Get.find<UserController>().userData.value : null;
  final String sid = _try(() => u.schoolId) ?? _try(() => u.sekolahId) ?? _try(() => u.idSekolah) ?? _try(() => u.school?.id) ?? '';
  final String sname = _try(() => u.schoolName) ?? _try(() => u.namaSekolah) ?? _try(() => u.sekolah) ?? _try(() => u.school?.name) ?? '';
  return ArenaPlayer(uid: me.uid, name: me.name, photo: me.photo, schoolId: sid, schoolName: sname);
}

class ArenaRankEntry {
  final String uid, name, schoolName;
  final String? photo;
  final int points, wins, matches;
  const ArenaRankEntry({required this.uid, required this.name, this.photo, this.schoolName = '', this.points = 0, this.wins = 0, this.matches = 0});
  factory ArenaRankEntry.of(Map<String, dynamic> d, String id) => ArenaRankEntry(
        uid: '${d['uid'] ?? id}',
        name: '${d['name'] ?? 'Pemain'}',
        photo: d['photo'] as String?,
        schoolName: '${d['school_name'] ?? ''}',
        points: (d['points'] as num?)?.toInt() ?? 0,
        wins: (d['wins'] as num?)?.toInt() ?? 0,
        matches: (d['matches'] as num?)?.toInt() ?? 0,
      );
}

class ArenaPoints {
  static CollectionReference<Map<String, dynamic>> get _boards => FirebaseFirestore.instance.collection('arena_boards');

  /// Kunci minggu ISO, mis. "w2026-49" (Senin–Minggu).
  static String weekKey([DateTime? at]) {
    final DateTime d = DateTime.utc((at ?? DateTime.now()).year, (at ?? DateTime.now()).month, (at ?? DateTime.now()).day);
    final DateTime thu = d.add(Duration(days: 4 - (d.weekday == 7 ? 7 : d.weekday)));
    final DateTime jan1 = DateTime.utc(thu.year, 1, 1);
    final int week = ((thu.difference(jan1).inDays) / 7).floor() + 1;
    return 'w${thu.year}-${week.toString().padLeft(2, '0')}';
  }

  /// Nama papan. [arenaId] null = gabungan semua Arena.
  static String board({String? arenaId, required bool weekly, String school = ''}) =>
      '${arenaId ?? '_global'}__${weekly ? weekKey() : 'all'}${school.isEmpty ? '' : '__s_$school'}';

  /// Tambah poin pemain yang sedang login. Diam-diam gagal bila offline.
  static Future<void> award({required String arenaId, required int points, bool win = false}) async {
    final ArenaPlayer? p = arenaPlayer();
    if (p == null) return;
    final int pts = points < 0 ? 0 : points;
    final List<String> boards = <String>[
      for (final String? a in [arenaId, null])
        for (final bool w in const [true, false]) ...[
          board(arenaId: a, weekly: w),
          if (p.schoolId.isNotEmpty) board(arenaId: a, weekly: w, school: p.schoolId),
        ],
    ];
    try {
      final WriteBatch b = FirebaseFirestore.instance.batch();
      for (final String id in boards) {
        b.set(
          _boards.doc(id).collection('entries').doc(p.uid),
          {
            'uid': p.uid,
            'name': p.name,
            'photo': p.photo,
            'school_id': p.schoolId,
            'school_name': p.schoolName,
            'points': FieldValue.increment(pts),
            'wins': FieldValue.increment(win ? 1 : 0),
            'matches': FieldValue.increment(1),
            'updated_at': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
      await b.commit();
    } catch (e) {
      debugPrint('poin arena: $e');
    }
  }

  static Future<List<ArenaRankEntry>> top(String boardId, {int limit = 50}) async {
    final QuerySnapshot<Map<String, dynamic>> s = await _boards.doc(boardId).collection('entries').orderBy('points', descending: true).limit(limit).get();
    return [for (final QueryDocumentSnapshot<Map<String, dynamic>> d in s.docs) ArenaRankEntry.of(d.data(), d.id)];
  }

  static Future<ArenaRankEntry?> mine(String boardId, String uid) async {
    final DocumentSnapshot<Map<String, dynamic>> d = await _boards.doc(boardId).collection('entries').doc(uid).get();
    return d.exists ? ArenaRankEntry.of(d.data() ?? const {}, d.id) : null;
  }

  // ------------------------------------------------------------------ aturan poin
  /// Lawan komputer: jawaban benar + bonus menang menurut tingkat.
  static int bot({required int correct, required int result, required String level}) {
    final int bonus = const {'mudah': 3, 'sedang': 6, 'sulit': 10}[level] ?? 6;
    return correct + (result > 0 ? bonus : (result == 0 ? bonus ~/ 2 : 0));
  }

  /// Duel online: jawaban benar + 15 menang / 7 seri.
  static int duel({required int correct, required int result}) => correct + (result > 0 ? 15 : (result == 0 ? 7 : 0));

  /// Ruang ramai (Kuis Langsung, Bertahan Hidup, Balapan): dasar + bonus juara (bila ≥3 pemain).
  static int room({required int base, required int rank, required int players}) {
    final int bonus = players >= 3 ? (const {1: 15, 2: 10, 3: 6}[rank] ?? 0) : 0;
    return base + bonus;
  }

  /// Cerdas Cermat: regu pemenang 10, regu lain 3 (bila ≥2 regu bermain).
  static int cc({required bool teamWon, required int teams}) => teams < 2 ? 0 : (teamWon ? 10 : 3);
}
