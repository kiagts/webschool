// ============================================================================
// FORMAT PAKET MATERI (engine "roadmap") — satu paket berisi BANYAK BAB
// ----------------------------------------------------------------------------
// Bab (urutan di daftar = nomor bab):
//   { "id": "bab_1", "type": "roadmap_chapter", "title": "Hello, How Are You?", "objectives": ["…"] }
// Langkah (materi) dengan engine & jenisnya sendiri + "chapter": id bab:
//   { "id": "b1_baca", "chapter": "bab_1", "engine": "ecourse",  "type": "course_chapter", "section": "Ayo belajar", … }
//   { "id": "b1_lab",  "chapter": "bab_1", "engine": "chem_lab", "type": "lab_item", "item": "netralisasi" }
//   { "id": "b1_game", "chapter": "bab_1", "engine": "play",     "type": "play_game", "template": "categorize", "pass": 60 }
//   { "id": "b1_kuis", "chapter": "bab_1", "engine": "quiz_set", "type": "quiz_set", "questions": [...], "pass": 70 }
// Materi pendukung (bukan langkah):
//   { "type": "play_content", "chapter": "bab_1", … }  ← bank game KHUSUS bab itu
//   { "type": "play_skin", … }                         ← tanpa "chapter" = seluruh paket
// Kolom langkah: section (bagian), optional (bonus), requires (syarat — hanya
// bila diisi; tanpa itu semua langkah TERBUKA dan urutan hanya saran), pass
// (nilai lulus %, bawaan 60), mark ("auto" | "button"; bawaan lab = tombol).
// Paket lama tanpa bab dibaca sebagai satu bab.
// Tanpa Flutter → dipakai aplikasi, validator, dan unit test.
// ============================================================================

import 'addon_pack.dart';
import 'play_format.dart';

/// Engine yang boleh menjadi langkah.
class RoadmapEngines {
  static const Set<String> labs = {'physics_sim', 'chem_lab', 'bio_lab', 'math_graph', 'history_globe', 'english_grammar', 'dynamic_lab'};
  static const Set<String> content = {'ecourse', 'tutorial', 'quiz_set', 'flashcard'};
  static const Set<String> games = {'play'};
  static bool known(String e) => labs.contains(e) || content.contains(e) || games.contains(e);

  /// Jenis materi yang dibuka sebagai langkah, per engine.
  static const Map<String, Set<String>> stepTypes = {
    'ecourse': {'course_chapter'},
    'tutorial': {'tutorial_guide'},
    'quiz_set': {'quiz_set'},
    'flashcard': {'flashcard_deck'},
    'play': {'play_game'},
  };

  /// Jenis materi pendukung (dipakai bersama, tidak tampil sebagai langkah).
  static const Set<String> shared = {'play_content', 'play_skin'};

  static const String chapterType = 'roadmap_chapter';
}

/// Jenis langkah untuk ikon & aturan selesai.
enum RoadmapKind { read, tutorial, lab, cards, game, quiz }

class RoadmapStep {
  final int index; // urutan di daftar materi paket
  final Map<String, dynamic> module;
  const RoadmapStep(this.index, this.module);

  String get id => _s(module['id']);
  String get chapter => _s(module['chapter']);
  String get engine => _s(module['engine']);
  String get type => _s(module['type']);
  String get title => _s(module['title'], id);
  String get subtitle => _s(module['subtitle'] ?? module['description']);
  String get section => _s(module['section']);
  bool get optional => module['optional'] == true;
  List<String> get requires => _strs(module['requires']);

  /// Id materi bawaan lab (mis. percobaan "netralisasi").
  String get labItem => _s(module['item']);

  /// Nilai lulus 0–100 (bawaan 60).
  int get pass => (_n(module['pass'], 60)).clamp(0, 100);

  RoadmapKind get kind {
    if (RoadmapEngines.labs.contains(engine)) return RoadmapKind.lab;
    switch (engine) {
      case 'ecourse':
        return RoadmapKind.read;
      case 'tutorial':
        return RoadmapKind.tutorial;
      case 'flashcard':
        return RoadmapKind.cards;
      case 'quiz_set':
        return RoadmapKind.quiz;
    }
    final String tpl = _s(module['template']);
    // kartu & kamus kosakata = materi baca (tanpa nilai), bukan game
    if (tpl == 'cards' || tpl == 'vocab_set') return RoadmapKind.cards;
    return tpl == 'quiz' ? RoadmapKind.quiz : RoadmapKind.game;
  }

  /// true = selesai lewat tombol "Tandai selesai" (bukan skor).
  bool get markByButton {
    final String m = _s(module['mark']);
    if (m == 'button') return true;
    if (m == 'auto') return false;
    return kind == RoadmapKind.lab;
  }

  /// Langkah bernilai (punya skor & bintang). Materi tanpa kuis (bacaan,
  /// kartu, tutorial) tidak bernilai: selesai setelah dibuka.
  bool get scored => kind == RoadmapKind.game || kind == RoadmapKind.quiz;

  /// Selesai otomatis setelah dibuka & ditutup (materi tanpa kuis).
  /// E-course tetap per pelajaran; lab tetap lewat tombol "Tandai selesai".
  bool get doneOnView => !scored && !markByButton && !(kind == RoadmapKind.read && engine == 'ecourse');

  /// Item yang langsung dibuka engine (initialItem).
  String get openItem => kind == RoadmapKind.lab && labItem.isNotEmpty ? labItem : id;

  // ------------------------------------------------------------------ status
  /// Ringkasan skor terbaik langkah ini dari peta skor user (null = belum ada).
  ({int best, int total})? bestOf(Map<String, dynamic> scores) {
    ({int best, int total})? out;
    double ratio = -1;
    scores.forEach((k, v) {
      if (v is! Map) return;
      final bool mine = k == id || k.startsWith('$id:');
      if (!mine || k == markKey) return;
      final int b = _n(v['best'], 0), t = _n(v['total'], 1);
      final double r = t <= 0 ? 0 : b / t;
      if (r > ratio) {
        ratio = r;
        out = (best: b, total: t);
      }
    });
    return out;
  }

  /// Persen terbaik 0–100 (-1 = belum dikerjakan).
  int percent(Map<String, dynamic> scores) {
    final ({int best, int total})? b = bestOf(scores);
    if (b == null) return -1;
    return b.total <= 0 ? 100 : (b.best * 100 / b.total).round().clamp(0, 100);
  }

  /// Selesai menurut jenisnya. E-course: semua pelajarannya sudah diselesaikan.
  bool done(Map<String, dynamic> scores) {
    if (scores[markKey] != null) return true; // ditandai selesai
    if (kind == RoadmapKind.read && engine == 'ecourse') {
      final List<Map<String, dynamic>> lessons = _maps(module['lessons']);
      if (lessons.isEmpty) return scores.containsKey(id);
      return lessons.every((l) => scores.containsKey('$id:${_s(l['id'], _s(l['title']))}'));
    }
    if (markByButton) return false;
    if (scored) return percent(scores) >= pass;
    return bestOf(scores) != null;
  }

  /// Sudah pernah dikerjakan (walau belum lulus).
  bool started(Map<String, dynamic> scores) => scores.keys.any((k) => k == id || k.startsWith('$id:'));

  /// Bintang 0–3 (-1 = belum ada skor).
  int stars(Map<String, dynamic> scores) {
    final int p = percent(scores);
    if (p < 0) return -1;
    return p >= 90 ? 3 : (p >= 60 ? 2 : (p >= 30 ? 1 : 0));
  }

  /// Kunci skor yang dipakai tombol "Tandai selesai".
  String get markKey => '$id:roadmap_done';
}

/// Satu bab beserta langkah-langkahnya.
class RoadmapChapter {
  final int number; // 1, 2, 3 … (urutan di paket)
  final String id;
  final String title;
  final List<String> objectives;
  final List<RoadmapStep> steps;
  const RoadmapChapter({required this.number, required this.id, required this.title, required this.objectives, required this.steps});

  /// "Bab 1 · Hello, How Are You?"
  String get label => 'Bab $number · $title';

  List<RoadmapStep> get required => steps.where((s) => !s.optional).toList();

  /// Bagian (sub-bab) sesuai urutan kemunculan; langkah tanpa section ikut bagian sebelumnya.
  List<({String title, List<RoadmapStep> steps})> get sections {
    final List<({String title, List<RoadmapStep> steps})> out = <({String title, List<RoadmapStep> steps})>[];
    for (final RoadmapStep s in steps) {
      final String t = s.section;
      if (out.isEmpty || (t.isNotEmpty && t != out.last.title)) {
        out.add((title: t, steps: <RoadmapStep>[]));
      }
      out.last.steps.add(s);
    }
    return out;
  }

  int doneCount(Map<String, dynamic> scores) => required.where((s) => s.done(scores)).length;

  /// Bab selesai = semua langkah wajib selesai (bonus tidak wajib).
  bool done(Map<String, dynamic> scores) => required.isNotEmpty && doneCount(scores) == required.length;

  bool started(Map<String, dynamic> scores) => steps.any((s) => s.started(scores));

  /// 0.0 – 1.0
  double progress(Map<String, dynamic> scores) => required.isEmpty ? 0 : doneCount(scores) / required.length;

  int stars(Map<String, dynamic> scores) {
    int n = 0;
    for (final RoadmapStep s in steps) {
      final int st = s.stars(scores);
      if (st > 0) n += st;
    }
    return n;
  }

  int get maxStars => steps.where((s) => s.scored).length * 3;
}

/// Kepala paket (dari manifest; paket lama: materi "roadmap_info").
class RoadmapInfo {
  final Map<String, dynamic> manifest;
  final Map<String, dynamic> legacy; // materi "roadmap_info" paket lama
  const RoadmapInfo(this.manifest, this.legacy);

  String get title => _s(manifest['title'], _s(legacy['bab'], 'Paket Materi'));
  String get subtitle => _s(manifest['subtitle']);
  String get subject => _s(manifest['subject_label'], _s(legacy['mapel']));

  /// "Bahasa Inggris · 8 bab"
  String line(int chapters) => [if (subject.isNotEmpty) subject, if (chapters > 1) '$chapters bab'].join(' · ');
}

class RoadmapPack {
  final AddonPack pack;
  final List<RoadmapChapter> chapters;
  final RoadmapInfo info;
  const RoadmapPack._(this.pack, this.chapters, this.info);

  static bool isStep(Map<String, dynamic> m) {
    final String t = _s(m['type']);
    if (t == 'roadmap_info' || t == RoadmapEngines.chapterType || RoadmapEngines.shared.contains(t)) return false;
    return m['step'] != false;
  }

  factory RoadmapPack.from(AddonPack p) {
    Map<String, dynamic> legacy = const {};
    final List<Map<String, dynamic>> chMods = <Map<String, dynamic>>[];
    final List<RoadmapStep> steps = <RoadmapStep>[];
    for (int i = 0; i < p.modules.length; i++) {
      final Map<String, dynamic> m = p.modules[i];
      final String t = _s(m['type']);
      if (t == 'roadmap_info') {
        if (legacy.isEmpty) legacy = m;
      } else if (t == RoadmapEngines.chapterType) {
        chMods.add(m);
      } else if (isStep(m)) {
        steps.add(RoadmapStep(i, m));
      }
    }
    final List<RoadmapChapter> chapters = <RoadmapChapter>[];
    if (chMods.isEmpty) {
      // paket lama (satu bab)
      chapters.add(RoadmapChapter(
        number: 1,
        id: '',
        title: _s(legacy['bab'], _s(p.manifest['title'], 'Materi')),
        objectives: _strs(legacy['tujuan']),
        steps: steps,
      ));
    } else {
      for (int i = 0; i < chMods.length; i++) {
        final String id = _s(chMods[i]['id']);
        chapters.add(RoadmapChapter(
          number: i + 1,
          id: id,
          title: _s(chMods[i]['title'], 'Bab ${i + 1}'),
          objectives: _strs(chMods[i]['objectives']),
          steps: steps.where((s) => s.chapter == id).toList(), // langkah tanpa bab tidak tampil
        ));
      }
    }
    return RoadmapPack._(p, chapters, RoadmapInfo(p.manifest, legacy));
  }

  /// Semua langkah di semua bab, berurutan.
  List<RoadmapStep> get steps => [for (final RoadmapChapter c in chapters) ...c.steps];

  RoadmapStep? step(String id) {
    for (final RoadmapStep s in steps) {
      if (s.id == id) return s;
    }
    return null;
  }

  RoadmapChapter? chapterOf(RoadmapStep s) {
    for (final RoadmapChapter c in chapters) {
      if (c.steps.any((x) => identical(x, s))) return c;
    }
    return null;
  }

  RoadmapChapter? chapter(String id) {
    for (final RoadmapChapter c in chapters) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Terbuka? Langkah selalu terbuka (urutan hanya saran) — kecuali penyusun
  /// mengisi "requires": maka semua syaratnya harus selesai.
  bool unlocked(RoadmapStep s, Map<String, dynamic> scores) {
    if (s.requires.isEmpty) return true;
    return s.requires.every((r) => step(r)?.done(scores) ?? true);
  }

  int doneChapters(Map<String, dynamic> scores) => chapters.where((c) => c.done(scores)).length;

  int totalStars(Map<String, dynamic> scores) => chapters.fold(0, (n, c) => n + c.stars(scores));

  int get maxStars => chapters.fold(0, (n, c) => n + c.maxStars);

  /// Langkah yang disarankan berikutnya di satu bab: wajib, terbuka, belum selesai.
  RoadmapStep? nextIn(RoadmapChapter c, Map<String, dynamic> scores) {
    for (final RoadmapStep s in c.steps) {
      if (!s.optional && !s.done(scores) && unlocked(s, scores)) return s;
    }
    return null;
  }

  /// Saran berikutnya di seluruh paket: lanjutkan bab yang sudah dimulai, lalu bab pertama yang belum selesai.
  RoadmapStep? next(Map<String, dynamic> scores) {
    for (final RoadmapChapter c in chapters) {
      if (c.started(scores) && !c.done(scores)) {
        final RoadmapStep? s = nextIn(c, scores);
        if (s != null) return s;
      }
    }
    for (final RoadmapChapter c in chapters) {
      final RoadmapStep? s = nextIn(c, scores);
      if (s != null) return s;
    }
    return null;
  }

  /// Bab yang disarankan berikutnya (untuk sorotan di daftar bab).
  RoadmapChapter? nextChapter(Map<String, dynamic> scores) {
    final RoadmapStep? s = next(scores);
    return s == null ? null : chapterOf(s);
  }

  /// Materi pendukung untuk langkah [s]: milik bab langkah itu + milik seluruh paket (tanpa "chapter").
  /// Milik bab didahulukan (mis. tampilan khusus bab menang atas tampilan paket).
  List<Map<String, dynamic>> sharedFor(RoadmapStep s) {
    final List<Map<String, dynamic>> own = <Map<String, dynamic>>[], all = <Map<String, dynamic>>[];
    for (final Map<String, dynamic> m in pack.modules) {
      if (!RoadmapEngines.shared.contains(_s(m['type']))) continue;
      final String ch = _s(m['chapter']);
      if (ch.isEmpty) {
        all.add(m);
      } else if (ch == s.chapter) {
        own.add(m);
      }
    }
    return [...own, ...all];
  }

  /// Game tersembunyi (`"step": false`) yang dirujuk level petualangan di bab [s] atau seluruh paket.
  List<Map<String, dynamic>> _hiddenGamesFor(RoadmapStep s) {
    final List<Map<String, dynamic>> out = <Map<String, dynamic>>[];
    for (final Map<String, dynamic> m in pack.modules) {
      if (_s(m['engine']) != 'play' || _s(m['type']) != 'play_game' || m['step'] != false) continue;
      final String ch = _s(m['chapter']);
      if (ch.isEmpty || ch == s.chapter) {
        out.add({...m, 'hidden': true}..remove('requires'));
      }
    }
    return out;
  }

  /// Paket kecil untuk satu langkah: materi langkah itu (tanpa "requires") + materi pendukung babnya.
  AddonPack subsetFor(RoadmapStep s) {
    final List<Map<String, dynamic>> mods = <Map<String, dynamic>>[];
    if (!(s.kind == RoadmapKind.lab && s.type == 'lab_item')) {
      mods.add(Map<String, dynamic>.from(s.module)..remove('requires'));
    }
    if (RoadmapEngines.games.contains(s.engine)) {
      mods.addAll(_hiddenGamesFor(s));
      mods.addAll(sharedFor(s));
    }
    return pack.subset(s.engine, mods);
  }

  /// Aset yang dirujuk langkah (dan materi pendukungnya) → diunduh sebelum langkah dibuka.
  Set<String> assetsFor(RoadmapStep s) {
    final Set<String> out = <String>{};
    void walk(dynamic v) {
      if (v is String && v.startsWith('assets/') && !v.endsWith('/')) {
        out.add(AddonPack.norm(v));
      } else if (v is Map) {
        v.values.forEach(walk);
      } else if (v is List) {
        v.forEach(walk);
      }
    }

    if (s.engine == 'play') {
      // game: biarkan engine play mengunduh sendiri per level (lebih hemat)
      for (final Map<String, dynamic> m in sharedFor(s)) {
        if (_s(m['type']) == 'play_skin') walk(m);
      }
      return out;
    }
    walk(s.module);
    return out;
  }

  // ------------------------------------------------------------------ validasi
  static void validate(AddonPack pack, List<AddonIssue> out) {
    final RoadmapPack rp = RoadmapPack.from(pack);
    if (rp.steps.isEmpty) out.add(const AddonIssue('modules', 'paket belum berisi materi'));
    for (final RoadmapChapter c in rp.chapters) {
      if (c.steps.isEmpty && c.id.isNotEmpty) out.add(AddonIssue('bab ${c.number}', '"${c.title}" belum berisi materi', error: false));
    }
    final Set<String> ids = {for (final RoadmapStep s in rp.steps) s.id};
    for (final RoadmapStep s in rp.steps) {
      final String p = 'modules[${s.index}]';
      if (s.engine.isEmpty) {
        out.add(AddonIssue('$p.engine', 'setiap materi wajib punya "engine" (mis. "ecourse", "chem_lab", "play")'));
        continue;
      }
      if (!RoadmapEngines.known(s.engine)) {
        out.add(AddonIssue('$p.engine', 'engine "${s.engine}" belum bisa dipakai di aplikasi versi ini', error: false));
        continue;
      }
      final Set<String>? types = RoadmapEngines.stepTypes[s.engine];
      if (types != null && !types.contains(s.type)) {
        out.add(AddonIssue('$p.type', 'materi ${s.engine} harus berjenis ${types.map((t) => '"$t"').join(' / ')} (sekarang "${s.type}")'));
      }
      if (s.kind == RoadmapKind.lab && s.type == 'lab_item' && s.labItem.isEmpty) {
        out.add(AddonIssue('$p.item', 'isi id percobaan lab, mis. "netralisasi"'));
      }
      for (final String r in s.requires) {
        if (r == s.id) out.add(AddonIssue('$p.requires', 'materi tidak boleh mensyaratkan dirinya sendiri'));
        if (!ids.contains(r)) out.add(AddonIssue('$p.requires', 'syarat "$r" tidak ada di paket ini'));
      }
      final dynamic pass = s.module['pass'];
      if (pass != null && (pass is! num || pass < 0 || pass > 100)) out.add(AddonIssue('$p.pass', 'nilai lulus harus angka 0–100'));
    }
    // game: dicek per bab dengan validator pintu tunggal (bank, sumber, template)
    for (final RoadmapChapter c in rp.chapters) {
      final List<RoadmapStep> games = c.steps.where((s) => s.engine == 'play').toList();
      if (games.isEmpty) continue;
      final List<Map<String, dynamic>> play = [
        for (final RoadmapStep g in games) Map<String, dynamic>.from(g.module)..remove('requires'),
        ...rp._hiddenGamesFor(games.first),
        ...rp.sharedFor(games.first),
      ];
      final List<AddonIssue> sub = <AddonIssue>[];
      PlayFormat.validate(pack.subset('play', play), sub);
      for (final AddonIssue i in sub) {
        out.add(AddonIssue('bab ${c.number}: ${i.path}', i.message, error: i.error));
      }
    }
  }
}

String _s(dynamic v, [String d = '']) {
  final String s = '${v ?? ''}'.trim();
  return s.isEmpty ? d : s;
}

int _n(dynamic v, int d) => v is num ? v.toInt() : (int.tryParse('${v ?? ''}') ?? d);
List<String> _strs(dynamic v) => v is List ? [for (final dynamic x in v) if ('${x ?? ''}'.trim().isNotEmpty) '$x'.trim()] : (v is String && v.trim().isNotEmpty ? [v.trim()] : const []);
List<Map<String, dynamic>> _maps(dynamic v) => v is List ? [for (final dynamic x in v) if (x is Map) x.cast<String, dynamic>()] : const [];
