// ============================================================================
// FORMAT ARENA (engine "arena") — ajang bertanding siswa
// ----------------------------------------------------------------------------
//   { "type": "arena_set", "id": "kosakata", "title": "Kosakata Dasar",
//     "questions": [ { "q": "…", "options": ["…","…"], "answer": 0, "explanation"?: "…" } ] }
//   { "type": "arena_settings", "id": "pengaturan", "modes": ["duel_local","bot",…],
//     "count": 10, "seconds": 15, "bot": "sedang", "max_players": 100, "points": true }
// Sama dengan teraschool (model/marketplace/addon/addon_arena.dart).
// Tanpa Flutter → dipakai aplikasi, validator, dan unit test.
// ============================================================================

import 'addon_pack.dart';

/// Mode Arena.
class ArenaMode {
  static const String duelLocal = 'duel_local';
  static const String bot = 'bot';
  static const String duelOnline = 'duel_online';
  static const String live = 'live';
  static const String survival = 'survival';
  static const String race = 'race';
  static const String cc = 'cc';
  static const List<String> all = [duelLocal, bot, duelOnline, live, survival, race, cc];

  static String label(String m) => const {
        duelLocal: 'Duel Satu Layar',
        bot: 'Lawan Komputer',
        duelOnline: 'Duel Online',
        live: 'Kuis Langsung',
        survival: 'Bertahan Hidup',
        race: 'Balapan',
        cc: 'Cerdas Cermat',
      }[m] ??
      m;
}

/// Satu soal pilihan ganda Arena (jawaban berupa indeks).
class ArenaQ {
  final String q;
  final List<String> options;
  final int answer;
  final String explanation;
  const ArenaQ(this.q, this.options, this.answer, [this.explanation = '']);
}

class ArenaSet {
  final String id, title;
  final List<ArenaQ> questions;
  const ArenaSet(this.id, this.title, this.questions);
}

class ArenaSettings {
  final List<String> modes;
  final int count, seconds, maxPlayers;
  final String bot; // mudah | sedang | sulit
  final bool points;
  const ArenaSettings({this.modes = ArenaMode.all, this.count = 10, this.seconds = 15, this.maxPlayers = 100, this.bot = 'sedang', this.points = true});

  factory ArenaSettings.of(Map<String, dynamic> m) {
    final List<String> ms = [for (final String x in _strs(m['modes'])) if (ArenaMode.all.contains(x)) x];
    return ArenaSettings(
      modes: ms.isEmpty ? ArenaMode.all : ms,
      count: _n(m['count'], 10).clamp(3, 50),
      seconds: _n(m['seconds'], 15).clamp(5, 120),
      maxPlayers: _n(m['max_players'], 100).clamp(2, 100),
      bot: const ['mudah', 'sedang', 'sulit'].contains(_s(m['bot'])) ? _s(m['bot']) : 'sedang',
      points: m['points'] != false,
    );
  }
}

class ArenaPack {
  final AddonPack pack;
  final List<ArenaSet> sets;
  final ArenaSettings settings;
  const ArenaPack._(this.pack, this.sets, this.settings);

  String get id => pack.id;
  String get title => '${pack.manifest['title'] ?? 'Arena'}';

  factory ArenaPack.from(AddonPack p) {
    final List<ArenaSet> sets = <ArenaSet>[];
    Map<String, dynamic>? st;
    for (final Map<String, dynamic> m in p.modules) {
      final String t = _s(m['type']);
      if (t == 'arena_settings') {
        st ??= m;
      } else if (t == 'arena_set') {
        final List<ArenaQ> qs = <ArenaQ>[];
        for (final Map<String, dynamic> q in _maps(m['questions'])) {
          final List<String> o = _strs(q['options']);
          if (_s(q['q']).isEmpty || o.length < 2) continue;
          final dynamic a = q['answer'];
          final int ai = a is num ? a.toInt() : o.indexOf(_s(a));
          if (ai < 0 || ai >= o.length) continue;
          final List<String> kept;
          final int newAi;
          if (o.length <= 4) {
            kept = o;
            newAi = ai;
          } else {
            final List<int> idx = <int>[0, 1, 2, ai >= 3 ? ai : 3]..sort();
            kept = [for (final int i in idx) o[i]];
            newAi = idx.indexOf(ai);
          }
          qs.add(ArenaQ(_s(q['q']), kept, newAi, _s(q['explanation'])));
        }
        if (qs.isNotEmpty) sets.add(ArenaSet(_s(m['id']), _s(m['title'], 'Set soal'), qs));
      }
    }
    return ArenaPack._(p, sets, ArenaSettings.of(st ?? const {}));
  }

  /// Semua soal dari semua set (tanpa soal kembar) — dipakai pilihan "Semua set".
  ArenaSet get all {
    final Set<String> seen = <String>{};
    return ArenaSet('_all', 'Semua set', [
      for (final ArenaSet s in sets)
        for (final ArenaQ q in s.questions)
          if (seen.add(q.q.toLowerCase())) q,
    ]);
  }

  // ------------------------------------------------------------------ validasi
  static void validate(AddonPack pack, List<AddonIssue> out) {
    final ArenaPack ap = ArenaPack.from(pack);
    if (ap.sets.isEmpty) out.add(const AddonIssue('modules', 'Arena belum punya set soal'));
  }

  static void checkModule(Map<String, dynamic> m, String p, List<AddonIssue> out) {
    final String t = _s(m['type']);
    if (t != 'arena_set') return;
    final List<Map<String, dynamic>> qs = _maps(m['questions']);
    if (qs.isEmpty) out.add(AddonIssue('$p.questions', 'set soal kosong'));
    for (int i = 0; i < qs.length; i++) {
      final List<String> o = _strs(qs[i]['options']);
      final dynamic a = qs[i]['answer'];
      final bool ok = a is num ? a >= 0 && a < o.length : o.contains(_s(a));
      if (o.length < 2 || !ok) out.add(AddonIssue('$p.questions[$i]', 'pilihan / jawaban tidak valid', error: false));
    }
  }
}

String _s(dynamic v, [String d = '']) {
  final String s = '${v ?? ''}'.trim();
  return s.isEmpty ? d : s;
}

int _n(dynamic v, int d) => v is num ? v.toInt() : (int.tryParse('${v ?? ''}') ?? d);
List<String> _strs(dynamic v) => v is List ? [for (final dynamic x in v) if ('${x ?? ''}'.trim().isNotEmpty) '$x'.trim()] : const [];
List<Map<String, dynamic>> _maps(dynamic v) => v is List ? [for (final dynamic x in v) if (x is Map) x.cast<String, dynamic>()] : const [];
