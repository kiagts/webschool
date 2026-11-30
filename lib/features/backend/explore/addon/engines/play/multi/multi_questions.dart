// ============================================================================
// MULTIPLAYER — SUMBER SOAL dari paket yang terpasang
// Setiap game di paket diubah jadi soal pilihan ganda (maks 4 pilihan):
//   questions → apa adanya · words → arti/petunjuk → kata
//   pairs → kiri → kanan · statements → Benar / Salah
// Gambar tidak dikirim (pemain tidak perlu memasang paket).
// ============================================================================

import 'dart:math' as math;

import 'package:skulhub/models/marketplace/addon/play_format.dart';

import '../../games/game_kit.dart';
import 'multi_room.dart';

class MultiSource {
  final String id, title;
  final List<MultiQuestion> questions;
  const MultiSource(this.id, this.title, this.questions);
}

class MultiQuestions {
  /// Sumber soal dari semua game paket (hanya yang menghasilkan ≥ 2 soal),
  /// ditambah "Semua soal" bila ada lebih dari satu sumber.
  static List<MultiSource> fromPack(PlayPack pp) {
    final math.Random rnd = math.Random();
    final List<MultiSource> out = <MultiSource>[];
    final Set<String> seenQ = <String>{};
    final List<MultiQuestion> all = <MultiQuestion>[];
    for (final PlayGame g in pp.visibleGames) {
      final List<MultiQuestion> qs = fromData(pp.resolve(g), rnd);
      if (qs.length < 2) continue;
      out.add(MultiSource(g.id, g.title, qs));
      for (final MultiQuestion q in qs) {
        if (seenQ.add(q.q)) all.add(q);
      }
    }
    if (out.length > 1) out.insert(0, MultiSource('_semua', 'Semua soal (${all.length})', all));
    return out;
  }

  static List<MultiQuestion> fromData(Map<String, dynamic> d, math.Random rnd) {
    final List<MultiQuestion> out = <MultiQuestion>[];
    MultiQuestion mk(String q, String right, List<String> wrong) {
      final List<String> w = (wrong.toSet()..remove(right)).toList()..shuffle(rnd);
      final List<String> o = <String>[right, ...w.take(3)]..shuffle(rnd);
      return MultiQuestion(q, o, o.indexOf(right));
    }

    // 1. soal pilihan ganda
    for (final GameQuestion q in GameQuestion.list(d['questions'])) {
      if (q.options.length < 2 || q.q.trim().isEmpty) continue;
      out.add(mk(q.q, q.correctText, [for (int i = 0; i < q.options.length; i++) if (i != q.answer) q.options[i]]));
    }
    // 2. kata: arti / petunjuk → kata
    final List<Map<String, dynamic>> words = gMaps(d['words']);
    final List<String> answers = [for (final Map<String, dynamic> w in words) gStr(w['word'] ?? w['answer'])].where((e) => e.isNotEmpty).toList();
    if (answers.length >= 2) {
      for (final Map<String, dynamic> w in words) {
        final String a = gStr(w['word'] ?? w['answer']);
        final String clue = gStr(w['meaning'], gStr(w['clue']));
        if (a.isEmpty || clue.isEmpty) continue;
        out.add(mk(gStr(w['meaning']).isNotEmpty ? 'Bahasa Inggris dari "$clue" adalah …' : clue, a, answers));
      }
    }
    // 3. pasangan
    final List<Map<String, dynamic>> pairs = gMaps(d['pairs']);
    final List<String> rights = [for (final Map<String, dynamic> p in pairs) gStr(p['right'] ?? p['b'])].where((e) => e.isNotEmpty).toList();
    if (rights.length >= 2) {
      for (final Map<String, dynamic> p in pairs) {
        final String l = gStr(p['left'] ?? p['a']), r = gStr(p['right'] ?? p['b']);
        if (l.isNotEmpty && r.isNotEmpty) out.add(mk('Pasangan yang tepat untuk "$l" adalah …', r, rights));
      }
    }
    // 4. benar–salah
    for (final Map<String, dynamic> st in gMaps(d['statements'])) {
      final String t = gStr(st['text']);
      if (t.isEmpty || st['answer'] is! bool) continue;
      out.add(MultiQuestion(t, const ['Benar', 'Salah'], st['answer'] == true ? 0 : 1));
    }
    return out;
  }
}
