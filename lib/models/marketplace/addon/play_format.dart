// ============================================================================
// FORMAT PINTU TUNGGAL  (engine id: "play")
// ----------------------------------------------------------------------------
// Satu format untuk semua materi bermain. Data ditulis SEKALI di "content",
// lalu dipakai oleh banyak game lewat "games[].source".
//
// {
//   "schema_version": 2,
//   "manifest": { "id": "buah_sayur", "engine": "play", "version": "1.0.0", "title": "Buah & Sayur" },
//   "skin":     { "accent": "#38BDF8", "background": "assets/bg.jpg", "music": "assets/lagu.mp3", "cover": "assets/cover.jpg" },
//   "content": {
//     "words":      [ { "id": "apple", "word": "apple", "meaning": "apel", "emoji": "🍎", "image": "assets/apple.png", "tags": ["buah"] } ],
//     "questions":  [ { "q": "2 + 3 = ?", "options": ["4","5","6"], "answer": 1, "tags": ["mudah"] } ],
//     "pairs":      [ { "left": "H2O", "right": "air" } ],
//     "sentences":  [ { "text": "I [eat] an apple.", "translation": "Saya makan apel." } ],
//     "statements": [ { "text": "Matahari adalah bintang.", "answer": true } ],
//     "categories": [ { "name": "Buah", "items": ["apel", "jeruk"] } ],
//     "sequences":  [ { "title": "Daur air", "items": ["Penguapan", "Pengembunan", "Hujan"] } ],
//     "odd_one_out":[ { "items": ["kucing", "anjing", "mawar"], "answer": 2 } ],
//     "catch":      [ { "prompt": "Tangkap buah!", "correct": ["apel"], "wrong": ["wortel"] } ]
//   },
//   "games": [
//     { "id": "buah_hujan", "title": "Hujan Buah", "template": "falling_pictures",
//       "source": { "bank": "words", "tags": ["buah"] }, "rules": { "time_limit": 60 },
//       "group": "Level 1", "requires": null, "assets": ["assets/lv1/"] }
//   ],
//   "assets": { "assets/apple.png": { "url": "https://…", "lazy": true, "group": "buah_hujan", "size": 48213 } }
// }
//
// • "source" boleh string ringkas: "words", "words:buah", "questions:mudah,sedang".
// • Bila bank yang dibutuhkan kosong, dibuat otomatis dari bank lain bila bisa
//   (mis. kuis dari "words", benar-salah dari "words"/"questions").
// • Isi langsung di "data" tetap boleh (mis. "levels" petualangan) dan menang
//   atas hasil "source".
// • Paket lama (english_vocab & edu_games) dibaca lewat adapter yang sama.
// Tanpa Flutter → dipakai aplikasi, panel admin (validasi & pratinjau), dan tes.
// ============================================================================

import 'dart:math' as math;
import 'dart:typed_data';

import 'addon_pack.dart';

/// Cara template dijalankan aplikasi.
enum PlayKind {
  /// Game Flutter ringan (bekas engine edu_games).
  widget,

  /// Komponen lab Bahasa Inggris (kartu, kuis dengar, hujan gambar, dst).
  vocab,

  /// Peta petualangan yang memanggil game lain per level.
  adventure,

  /// Arcade Flame (pembaruan berikutnya).
  flame,
}

class PlayTemplate {
  final String id, label, category, blurb;

  /// Bank utama yang dibutuhkan ("" = cukup isi "data"/"rules").
  final String bank;

  /// Kunci data yang diisi untuk game (mis. "words", "questions").
  final String field;
  final int minItems;
  final PlayKind kind;
  final bool available;
  const PlayTemplate(this.id, this.label, this.category, this.kind, {this.bank = '', this.field = '', this.minItems = 1, this.available = true, this.blurb = ''});
}

class PlayFormat {
  static const int schemaVersion = 2;

  // -- batas aman untuk HP siswa
  static const int maxImageSide = 1024;
  static const int warnAssetBytes = 1536 * 1024; // 1,5 MB per file
  static const int maxGroupBytes = 5 * 1024 * 1024; // ±5 MB per level
  static const int warnEagerBytes = 20 * 1024 * 1024; // aset yang ikut "Pasang"

  static const List<String> banks = ['words', 'questions', 'pairs', 'sentences', 'statements', 'categories', 'sequences', 'odd_one_out', 'catch'];

  static const String catVocab = 'Kosakata';
  static const String catWord = 'Kata';
  static const String catConcept = 'Konsep';
  static const String catArcade = 'Arcade';
  static const String catBoard = 'Papan & Kuis';
  static const String catAdventure = 'Petualangan';

  static const List<PlayTemplate> _list = [
    // ---- kosakata bergambar (komponen lab bahasa Inggris)
    PlayTemplate('vocab_set', 'Paket Kosakata', catVocab, PlayKind.vocab, bank: 'words', field: 'words', minItems: 4, blurb: 'Kartu, kuis dengar, kuis gambar, eja, dan game dalam satu tempat.'),
    PlayTemplate('cards', 'Kartu Kata', catVocab, PlayKind.vocab, bank: 'words', field: 'words', minItems: 1, blurb: 'Kartu bolak-balik dengan gambar, suara, dan arti.'),
    PlayTemplate('listen_quiz', 'Kuis Dengar', catVocab, PlayKind.vocab, bank: 'words', field: 'words', minItems: 4, blurb: 'Dengarkan kata, pilih gambarnya.'),
    PlayTemplate('picture_quiz', 'Kuis Gambar', catVocab, PlayKind.vocab, bank: 'words', field: 'words', minItems: 4, blurb: 'Lihat gambar, pilih katanya.'),
    PlayTemplate('spell', 'Eja Kata', catVocab, PlayKind.vocab, bank: 'words', field: 'words', minItems: 1, blurb: 'Ketik kata yang sesuai dengan gambar.'),
    PlayTemplate('falling_pictures', 'Hujan Gambar', catVocab, PlayKind.vocab, bank: 'words', field: 'words', minItems: 4, blurb: 'Ketuk gambar yang jatuh sesuai kata yang disebut.'),
    PlayTemplate('guess_picture', 'Tebak Gambar', catVocab, PlayKind.vocab, bank: 'words', field: 'words', minItems: 4, blurb: 'Gambar terbuka perlahan — tebak secepatnya.'),
    PlayTemplate('memory_match', 'Pasangkan Gambar', catVocab, PlayKind.vocab, bank: 'words', field: 'words', minItems: 4, blurb: 'Pasangkan gambar dengan katanya.'),
    // ---- kata
    PlayTemplate('crossword', 'TTS Interaktif', catWord, PlayKind.widget, bank: 'words', field: 'words', minItems: 3),
    PlayTemplate('word_search', 'Cari Kata', catWord, PlayKind.widget, bank: 'words', field: 'words', minItems: 3),
    PlayTemplate('scramble', 'Susun Huruf', catWord, PlayKind.widget, bank: 'words', field: 'words', minItems: 1),
    PlayTemplate('guess_word', 'Tebak Kata', catWord, PlayKind.widget, bank: 'words', field: 'words', minItems: 1),
    PlayTemplate('fill_blank', 'Isi Rumpang', catWord, PlayKind.widget, bank: 'sentences', field: 'sentences', minItems: 1),
    // ---- konsep
    PlayTemplate('matching', 'Pasangkan', catConcept, PlayKind.widget, bank: 'pairs', field: 'pairs', minItems: 2),
    PlayTemplate('memory', 'Kartu Memori', catConcept, PlayKind.widget, bank: 'pairs', field: 'pairs', minItems: 2),
    PlayTemplate('sequence', 'Urutkan', catConcept, PlayKind.widget, bank: 'sequences', field: 'rounds', minItems: 1),
    PlayTemplate('categorize', 'Kelompokkan', catConcept, PlayKind.widget, bank: 'categories', field: 'categories', minItems: 2),
    PlayTemplate('true_false', 'Benar–Salah Kilat', catConcept, PlayKind.widget, bank: 'statements', field: 'statements', minItems: 1),
    PlayTemplate('odd_one_out', 'Cari yang Beda', catConcept, PlayKind.widget, bank: 'odd_one_out', field: 'rounds', minItems: 1),
    PlayTemplate('label_image', 'Labeli Gambar', catConcept, PlayKind.widget),
    // ---- arcade ringan
    PlayTemplate('catch_answer', 'Tangkap Jawaban', catArcade, PlayKind.widget, bank: 'catch', field: 'rounds', minItems: 1),
    PlayTemplate('math_race', 'Hitung Kilat', catArcade, PlayKind.widget),
    PlayTemplate('picture_reveal', 'Buka Gambar', catArcade, PlayKind.widget, bank: 'questions', field: 'questions', minItems: 1),
    PlayTemplate('spin_wheel', 'Roda Soal', catArcade, PlayKind.widget, bank: 'questions', field: 'questions', minItems: 1),
    // ---- papan & kuis
    PlayTemplate('quiz', 'Kuis Kilat', catBoard, PlayKind.widget, bank: 'questions', field: 'questions', minItems: 1),
    PlayTemplate('snakes_ladders', 'Ular Tangga', catBoard, PlayKind.widget, bank: 'questions', field: 'questions', minItems: 1),
    PlayTemplate('quiz_ladder', 'Tangga Juara', catBoard, PlayKind.widget, bank: 'questions', field: 'questions', minItems: 1),
    // ---- petualangan
    PlayTemplate('adventure', 'Petualangan', catAdventure, PlayKind.adventure),
    // ---- arcade Flame (Fase 2). "rules": time_limit, lives, speed 1–3, rounds,
    //      difficulty 0–1, mode (balon: read/listen/picture), items (keranjang);
    //      "sprites": { "player": "assets/…", "item": "assets/…", "background": "assets/…" }
    PlayTemplate('runner', 'Lari & Jawab', catArcade, PlayKind.flame, bank: 'questions', field: 'questions', minItems: 1, blurb: 'Geser ke jalur gerbang berisi jawaban yang benar.'),
    PlayTemplate('runner3d', 'Lari 3D', catArcade, PlayKind.flame, bank: 'questions', field: 'questions', minItems: 1, blurb: 'Versi 3D: lari di 3 jalur, lewati gerbang jawaban benar, kumpulkan koin.'),
    PlayTemplate('shooter', 'Tembak Jawaban', catArcade, PlayKind.flame, bank: 'questions', field: 'questions', minItems: 1, blurb: 'Ketuk jawaban benar yang berjatuhan untuk menembaknya.'),
    PlayTemplate('catcher', 'Keranjang Jawaban', catArcade, PlayKind.flame, bank: 'catch', field: 'rounds', minItems: 1, blurb: 'Geser keranjang, tangkap yang sesuai perintah.'),
    // Jelajah 3D: "rooms": [{title, world: hutan|senja|salju|museum, source: "words:tag",
    //   enemies 0–3, chests 0|1}], "mode": pameran|misi, "chest_source": "questions:tag"
    PlayTemplate('explorer3d', 'Jelajah 3D', catAdventure, PlayKind.flame, bank: 'words', field: 'words', minItems: 3, blurb: 'Jelajahi hutan 3D, temukan benda, buka peti soal & gerbang, hindari penjaga.'),
    PlayTemplate('maze', 'Labirin Soal', catArcade, PlayKind.flame, bank: 'questions', field: 'questions', minItems: 1, blurb: 'Jalan di labirin menuju pintu jawaban yang benar.'),
    PlayTemplate('balloon_pop', 'Letus Balon', catArcade, PlayKind.flame, bank: 'words', field: 'words', minItems: 4, blurb: 'Letuskan balon yang cocok dengan arti atau ucapan.'),
    // ---- platformer (Fase 3): "map" (peta teks) / "tiled" (assets/…tmj) / "length" (otomatis)
    PlayTemplate('platformer', 'Petualang Lompat', catAdventure, PlayKind.flame, bank: 'questions', field: 'questions', minItems: 1, blurb: 'Lari & lompat, sundul blok soal, capai bendera.'),
  ];

  static final Map<String, PlayTemplate> templates = {for (final PlayTemplate t in _list) t.id: t};

  /// Nama lama yang tetap diterima.
  static const Map<String, String> aliases = {'quiz_set': 'quiz', 'tts': 'crossword', 'flashcards': 'cards', 'vocab_theme': 'vocab_set'};

  static PlayTemplate? template(String? id) => templates[aliases[id] ?? id];

  // ------------------------------------------------------------------ validasi
  static void validate(AddonPack pack, List<AddonIssue> out) {
    final PlayPack pp = PlayPack.from(pack);
    if (pp.games.isEmpty) out.add(const AddonIssue('games', 'paket belum berisi game — tambahkan minimal satu di "games" (atau materi play_game)'));

    // bank konten
    pack.content.forEach((k, v) {
      if (!banks.contains(k)) out.add(AddonIssue('content.$k', 'bank "$k" tidak dikenal (yang tersedia: ${banks.join(', ')})', error: false));
      if (v is! List) out.add(AddonIssue('content.$k', 'harus berupa daftar [ ... ]'));
    });
    final List<Map<String, dynamic>> words = pp.banks['words'] ?? const [];
    final Set<String> seen = <String>{};
    int noPic = 0;
    for (int i = 0; i < words.length; i++) {
      final Map<String, dynamic> w = words[i];
      final String word = _s(w['word']);
      if (word.isEmpty) out.add(AddonIssue('content.words[$i].word', 'wajib diisi'));
      if (_s(w['meaning']).isEmpty) out.add(AddonIssue('content.words[$i].meaning', 'arti wajib diisi', error: false));
      if (_s(w['emoji']).isEmpty && _s(w['image']).isEmpty) noPic++;
      if (word.isNotEmpty && !seen.add('${word.toLowerCase()}|${_tags(w).join(',')}')) out.add(AddonIssue('content.words[$i].word', 'kata "$word" ganda', error: false));
    }
    // satu catatan saja (paket kosakata besar wajar punya kata tanpa gambar)
    if (noPic > 0) out.add(AddonIssue('content.words', '$noPic kata tanpa "emoji"/"image" — kata itu tidak ikut game gambar (kartu, eja, teka-teki tetap bisa)', error: false));
    final List<Map<String, dynamic>> qs = pp.banks['questions'] ?? const [];
    for (int i = 0; i < qs.length; i++) {
      final Map<String, dynamic> q = qs[i];
      final List<String> opts = _strs(q['options']);
      if (_s(q['q']).isEmpty) out.add(AddonIssue('content.questions[$i].q', 'pertanyaan wajib diisi'));
      if (opts.length < 2) out.add(AddonIssue('content.questions[$i].options', 'minimal 2 pilihan'));
      final dynamic a = q['answer'];
      final bool okAns = a is num ? a >= 0 && a < opts.length : opts.contains(_s(a));
      if (opts.length >= 2 && !okAns) out.add(AddonIssue('content.questions[$i].answer', 'isi indeks (mulai 0) atau teks pilihan yang benar'));
    }

    // game
    final Set<String> ids = <String>{};
    for (int i = 0; i < pp.games.length; i++) {
      final PlayGame g = pp.games[i];
      final String p = 'games[$i]';
      if (g.id.isEmpty) out.add(AddonIssue('$p.id', 'wajib diisi'));
      if (!ids.add(g.id)) out.add(AddonIssue('$p.id', 'id "${g.id}" dipakai lebih dari sekali'));
      final PlayTemplate? t = template(g.template);
      if (t == null) {
        out.add(AddonIssue('$p.template', 'template "${g.template}" belum dikenal aplikasi versi ini', error: false));
        continue;
      }
      if (!t.available) out.add(AddonIssue('$p.template', '"${t.label}" tersedia di pembaruan aplikasi berikutnya — untuk sementara tampil "segera hadir"', error: false));
      if (t.field.isNotEmpty) {
        final int n = _len(pp.resolve(g)[t.field]);
        if (n < t.minItems) out.add(AddonIssue('$p.source', '"${t.label}" butuh minimal ${t.minItems} isi dari bank "${t.bank}" (sekarang $n)'));
      }
      if (t.kind == PlayKind.adventure && _maps(g.data['levels']).isEmpty) out.add(AddonIssue('$p.data.levels', 'petualangan butuh daftar "levels"'));
      if (t.kind == PlayKind.flame && t.available) _checkArcade(g, pp.resolve(g), p, out);
      if (t.id == 'label_image' && (_s(g.data['image']).isEmpty || _maps(g.data['labels']).isEmpty)) out.add(AddonIssue('$p.data', 'isi "image" dan "labels"'));
    }
    for (int i = 0; i < pp.games.length; i++) {
      final String? r = pp.games[i].requires;
      if (r != null && r.isNotEmpty && !ids.contains(r)) out.add(AddonIssue('games[$i].requires', 'game "$r" tidak ada'));
    }

    // aset yang dirujuk
    void walk(dynamic v, String path) {
      if (v is String && v.startsWith('assets/') && !v.endsWith('/') && !pack.hasAsset(v)) {
        out.add(AddonIssue(path, 'aset "$v" tidak ada di dalam paket'));
      } else if (v is Map) {
        v.forEach((k, x) => walk(x, '$path.$k'));
      } else if (v is List) {
        for (int i = 0; i < v.length; i++) {
          walk(v[i], '$path[$i]');
        }
      }
    }

    walk(pack.content, 'content');
    walk(pack.games, 'games'); // materi play_* sudah dicek per modul oleh AddonPackValidator
    walk(pack.skin, 'skin');
    checkSizes(pack, out);
  }

  static void _checkArcade(PlayGame g, Map<String, dynamic> d, String p, List<AddonIssue> out) {
    final dynamic sp = d['sprites'];
    if (sp != null && sp is! Map) out.add(AddonIssue('$p.sprites', 'harus berupa objek { "player": "assets/…" }'));
    if (sp is Map) {
      for (final dynamic k in sp.keys) {
        final bool plat = g.template == 'platformer';
        final Set<String> names = plat ? const {'player', 'enemy', 'coin', 'background'} : const {'player', 'item', 'background'};
        if (!names.contains('$k')) out.add(AddonIssue('$p.sprites.$k', 'nama sprite yang dipakai: ${names.join(', ')}', error: false));
      }
    }
    // model 3D opsional untuk template *3d: { "player": "assets/…/karakter.glb" }
    final dynamic md = d['models'];
    if (md != null && md is! Map) out.add(AddonIssue('$p.models', 'harus berupa objek { "player": "assets/…glb" }'));
    if (md is Map) {
      for (final MapEntry<dynamic, dynamic> e in md.entries) {
        if (!'${e.value}'.toLowerCase().endsWith('.glb')) out.add(AddonIssue('$p.models.${e.key}', 'isi path file .glb (glTF biner)', error: false));
      }
    }
    // pustaka 3D (server): karakter, kit dunia, hewan
    if (g.template.endsWith('3d')) checkLibraryRefs(d, p, out);
    final dynamic speed = d['speed'];
    if (speed != null && (speed is! num || speed < 1 || speed > 3)) out.add(AddonIssue('$p.rules.speed', 'isi angka 1 (pelan) sampai 3 (cepat)', error: false));
    if (g.template == 'catcher') {
      final bool ok = _maps(d['rounds']).any((r) => _strs(r['correct']).isNotEmpty && _strs(r['wrong']).isNotEmpty);
      if (!ok) out.add(AddonIssue('$p.source', 'Keranjang Jawaban butuh ronde berisi "correct" dan "wrong" (atau bank "categories" / kata bertag minimal 2 kelompok)'));
    }
    if (g.template == 'platformer') checkPlatformer(d, p, out);
    if (g.template == 'explorer3d') checkExplorer(d, p, out);
    if (g.template == 'balloon_pop') {
      final String mode = _s(d['mode']);
      if (mode.isNotEmpty && !const {'read', 'listen', 'picture'}.contains(mode)) out.add(AddonIssue('$p.rules.mode', 'pilih "read", "listen", atau "picture"', error: false));
    }
  }

  static final RegExp _libId = RegExp(r'^[a-z0-9_]{3,40}$');

  /// "character", "kit", "pets" → id dari Pustaka Karakter 3D / Dunia 3D.
  static void checkLibraryRefs(Map<String, dynamic> d, String p, List<AddonIssue> out) {
    final String c = _s(d['character']);
    if (c.isNotEmpty && !_libId.hasMatch(c)) out.add(AddonIssue('$p.character', 'id karakter dari Pustaka Karakter 3D: huruf kecil/angka/garis bawah, mis. "bunny"', error: false));
    final String k = _s(d['kit']);
    if (k.isNotEmpty && !_libId.hasMatch(k)) out.add(AddonIssue('$p.kit', 'id kit dari Pustaka Dunia 3D, mis. "hutan_pagi"', error: false));
    final dynamic pets = d['pets'];
    if (pets != null && (pets is! List || pets.any((x) => !_libId.hasMatch('$x')))) out.add(AddonIssue('$p.pets', 'daftar id karakter, mis. ["cat", "dog"]', error: false));
  }

  /// Cek Jelajah 3D (dipakai juga oleh superadmin lewat salinan logika).
  static void checkExplorer(Map<String, dynamic> d, String p, List<AddonIssue> out) {
    const Set<String> worlds = {'hutan', 'senja', 'salju', 'museum', 'kota', 'pantai', 'taman', 'sekolah'};
    final String mode = _s(d['mode']);
    if (mode.isNotEmpty && mode != 'pameran' && mode != 'misi') out.add(AddonIssue('$p.mode', 'pilih "pameran" (kenali benda dulu) atau "misi" (langsung misi)', error: false));
    final dynamic raw = d['rooms'];
    if (raw != null && raw is! List) out.add(AddonIssue('$p.rooms', 'harus berupa daftar area [ { "title", "world", "source" } ]'));
    final List<Map<String, dynamic>> rooms = _maps(raw);
    if (rooms.length > 6) out.add(AddonIssue('$p.rooms', 'maksimal 6 area agar tetap ringan di HP', error: false));
    for (int i = 0; i < rooms.length; i++) {
      final Map<String, dynamic> r = rooms[i];
      final String w = _s(r['world']);
      // selain 8 tema bawaan, "world" boleh berisi id kit dari Pustaka Dunia 3D
      if (w.isNotEmpty && !worlds.contains(w) && !RegExp(r'^[a-z0-9_]{3,40}$').hasMatch(w)) out.add(AddonIssue('$p.rooms[$i].world', 'tema: ${worlds.join(', ')}, atau id kit dari Pustaka Dunia 3D', error: false));
      final int n = _len(r['items']);
      if (n == 0) out.add(AddonIssue('$p.rooms[$i]', 'area belum berisi benda — isi "source" (mis. "words:jelajah_tumbuhan") atau "items"'));
      if (n > 6) out.add(AddonIssue('$p.rooms[$i].items', 'hanya 6 benda pertama yang ditampilkan per area', error: false));
      final dynamic e = r['enemies'];
      if (e != null && (e is! num || e < 0 || e > 3)) out.add(AddonIssue('$p.rooms[$i].enemies', 'isi 0 sampai 3', error: false));
      final String en = _s(r['enemy']);
      if (en.isNotEmpty && !_libId.hasMatch(en)) out.add(AddonIssue('$p.rooms[$i].enemy', 'jamur, kumbang, bola, robot, kepiting, atau id monster dari Pustaka Karakter 3D', error: false));
      final String kt = _s(r['kit']);
      if (kt.isNotEmpty && !_libId.hasMatch(kt)) out.add(AddonIssue('$p.rooms[$i].kit', 'id kit dari Pustaka Dunia 3D, mis. "hutan_sakura"', error: false));
    }
    if (_len(d['questions']) == 0) out.add(AddonIssue('$p.chest_source', 'belum ada soal peti — peti akan langsung terbuka tanpa soal', error: false));
  }

  /// Cek level platformer (dipakai juga oleh superadmin lewat salinan logika).
  static void checkPlatformer(Map<String, dynamic> d, String p, List<AddonIssue> out) {
    final dynamic map = d['map'];
    final String tiled = _s(d['tiled']);
    final int nq = _len(d['questions']);
    if (map != null && tiled.isNotEmpty) out.add(AddonIssue(p, 'isi salah satu: "map" atau "tiled" (sekarang keduanya — "tiled" dipakai)', error: false));
    if (map != null && tiled.isEmpty) {
      final List<String> rows = map is List ? [for (final dynamic r in map) '$r'] : (map is String ? map.split('\n') : const <String>[]);
      if (rows.isEmpty) {
        out.add(AddonIssue('$p.map', 'peta teks berupa daftar baris, mis. ["......", "S..?.G", "######"]'));
        return;
      }
      final int w = rows.fold<int>(0, (m, r) => math.max(m, r.length));
      if (rows.length > 40 || w > 400) out.add(AddonIssue('$p.map', 'peta maksimal 400 kolom × 40 baris (sekarang $w × ${rows.length})'));
      final String all = rows.join();
      final int q = '?'.allMatches(all).length;
      if (!all.contains('#') && !all.contains('B') && !all.contains('=')) out.add(AddonIssue('$p.map', 'peta belum punya pijakan (#, B, atau =)'));
      if (!all.contains('S')) out.add(AddonIssue('$p.map', 'tanpa "S" — pemain mulai di kolom kiri', error: false));
      if (!all.contains('G')) out.add(AddonIssue('$p.map', 'tanpa "G" — bendera finis diletakkan di ujung kanan', error: false));
      if (q == 0) out.add(AddonIssue('$p.map', 'belum ada blok soal "?"', error: false));
      if (q > nq && nq > 0) out.add(AddonIssue('$p.map', '$q blok "?" tetapi hanya $nq soal — sisanya menjadi bata biasa', error: false));
      final String bad = all.replaceAll(RegExp(r'[#B=?o E^CSG.]'), '');
      if (bad.isNotEmpty) out.add(AddonIssue('$p.map', 'karakter tidak dikenal "${bad.substring(0, math.min(5, bad.length))}" (dipakai: # B = ? o E ^ C S G . spasi)', error: false));
    }
    if (tiled.isNotEmpty) {
      if (!tiled.startsWith('assets/') || !(tiled.endsWith('.tmj') || tiled.endsWith('.json'))) out.add(AddonIssue('$p.tiled', 'isi path aset Tiled JSON, mis. "assets/level1.tmj"'));
      out.add(AddonIssue('$p.tiled', 'pastikan di Tiled: tileset "Embed in map", Tile Layer Format = CSV, peta tidak "Infinite"; cantumkan gambar tileset di "assets" game', error: false));
    }
    final dynamic len = d['length'];
    if (len != null && (len is! num || len < 40 || len > 400)) out.add(AddonIssue('$p.length', 'panjang level otomatis 40–400 ubin', error: false));
  }

  /// Peringatan ukuran: file besar, gambar > 1024 px, level > 5 MB.
  static void checkSizes(AddonPack pack, List<AddonIssue> out) {
    final Map<String, int> size = <String, int>{...pack.assetSizes};
    pack.files.forEach((k, v) {
      if (k.startsWith('assets/')) size[k] = v.length;
    });
    int eager = 0;
    final Map<String, int> groups = <String, int>{};
    size.forEach((k, n) {
      if (n > warnAssetBytes) out.add(AddonIssue('assets.$k', 'file ${_mb(n)} — sebaiknya di bawah ${_mb(warnAssetBytes)} agar cepat di HP siswa', error: false));
      final String? g = pack.assetGroups[k];
      if (g != null) groups[g] = (groups[g] ?? 0) + n;
      if (!pack.isLazy(k)) eager += n;
    });
    groups.forEach((g, n) {
      if (n > maxGroupBytes) out.add(AddonIssue('assets(group: $g)', 'total ${_mb(n)} — usahakan ≤ ${_mb(maxGroupBytes)} per level', error: false));
    });
    if (eager > warnEagerBytes) out.add(AddonIssue('assets', '${_mb(eager)} aset ikut terunduh saat Pasang — tandai aset level dengan "lazy": true', error: false));
    pack.files.forEach((k, v) {
      final (int, int)? d = imageSize(v);
      if (d != null && math.max(d.$1, d.$2) > maxImageSide) out.add(AddonIssue('assets.$k', 'gambar ${d.$1}×${d.$2} px — perkecil ke maksimal $maxImageSide px', error: false));
    });
  }

  /// Ukuran gambar dari header PNG / JPEG / WebP (tanpa decode). null = tidak dikenal.
  static (int, int)? imageSize(Uint8List b) {
    if (b.length > 24 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
      final ByteData d = ByteData.sublistView(b);
      return (d.getUint32(16), d.getUint32(20));
    }
    if (b.length > 4 && b[0] == 0xFF && b[1] == 0xD8) {
      int i = 2;
      while (i + 9 < b.length) {
        if (b[i] != 0xFF) {
          i++;
          continue;
        }
        final int m = b[i + 1];
        final int len = (b[i + 2] << 8) | b[i + 3];
        if (m >= 0xC0 && m <= 0xCF && m != 0xC4 && m != 0xC8 && m != 0xCC) {
          return ((b[i + 7] << 8) | b[i + 8], (b[i + 5] << 8) | b[i + 6]);
        }
        i += 2 + len;
      }
      return null;
    }
    if (b.length > 30 && b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 && b[8] == 0x57 && b[9] == 0x45) {
      final String c = String.fromCharCodes(b.sublist(12, 16));
      if (c == 'VP8X') return (1 + (b[24] | b[25] << 8 | b[26] << 16), 1 + (b[27] | b[28] << 8 | b[29] << 16));
      if (c == 'VP8 ' && b.length > 30) return ((b[26] | b[27] << 8) & 0x3FFF, (b[28] | b[29] << 8) & 0x3FFF);
    }
    return null;
  }

  static String _mb(int n) => n >= 1024 * 1024 ? '${(n / 1024 / 1024).toStringAsFixed(1)} MB' : '${(n / 1024).round()} KB';

  // ------------------------------------------------------------------ template admin
  static const String templateJson = '''{
  "schema_version": 2,
  "manifest": {
    "id": "buah_dan_sayur",
    "engine": "play",
    "engine_min_version": 1,
    "version": "1.0.0",
    "title": "Buah & Sayur"
  },
  "skin": { "accent": "#38BDF8" },
  "content": {
    "words": [
      { "word": "apple", "ipa": "/ˈæpl/", "meaning": "apel", "example": "I eat an apple.", "emoji": "🍎", "tags": ["buah"] },
      { "word": "banana", "ipa": "/bəˈnɑːnə/", "meaning": "pisang", "example": "Monkeys love bananas.", "emoji": "🍌", "tags": ["buah"] },
      { "word": "orange", "ipa": "/ˈɒrɪndʒ/", "meaning": "jeruk", "example": "I drink orange juice.", "emoji": "🍊", "tags": ["buah"] },
      { "word": "grape", "ipa": "/ɡreɪp/", "meaning": "anggur", "example": "These grapes are sweet.", "emoji": "🍇", "tags": ["buah"] },
      { "word": "carrot", "ipa": "/ˈkærət/", "meaning": "wortel", "example": "Rabbits eat carrots.", "emoji": "🥕", "tags": ["sayur"] },
      { "word": "corn", "ipa": "/kɔːn/", "meaning": "jagung", "example": "We grill corn at night.", "emoji": "🌽", "tags": ["sayur"] },
      { "word": "broccoli", "ipa": "/ˈbrɒkəli/", "meaning": "brokoli", "example": "Broccoli is green.", "emoji": "🥦", "tags": ["sayur"] },
      { "word": "tomato", "ipa": "/təˈmɑːtəʊ/", "meaning": "tomat", "example": "The tomato is red.", "emoji": "🍅", "tags": ["sayur"] }
    ],
    "questions": [
      { "q": "Which one is a fruit?", "options": ["carrot", "apple", "corn"], "answer": "apple" }
    ]
  },
  "games": [
    { "id": "kosakata", "title": "Kosakata Buah & Sayur", "template": "vocab_set", "source": "words" },
    { "id": "hujan_buah", "title": "Hujan Buah", "template": "falling_pictures", "source": "words:buah", "group": "Level 1" },
    { "id": "kelompokkan", "title": "Buah atau Sayur?", "template": "categorize", "source": "words", "group": "Level 1", "requires": "hujan_buah" },
    { "id": "kuis", "title": "Kuis Kilat", "template": "quiz", "source": "words", "rules": { "time_limit": 60 }, "group": "Level 2", "requires": "kelompokkan" },
    { "id": "cari_kata", "title": "Cari Kata", "template": "word_search", "source": "words", "group": "Level 2" },
    { "id": "balon", "title": "Letus Balon", "template": "balloon_pop", "source": "words", "rules": { "mode": "listen", "speed": 2 }, "group": "Arcade" },
    { "id": "keranjang", "title": "Buah atau Sayur?", "template": "catcher", "source": "words", "rules": { "time_limit": 60 }, "group": "Arcade" }
  ]
}''';

  // ------------------------------------------------------------------ util
  static String _s(dynamic v, [String d = '']) => v == null ? d : '$v'.trim();
  static List<String> _strs(dynamic v) => [for (final dynamic x in (v is List ? v : const [])) if (x != null && '$x'.trim().isNotEmpty) '$x'.trim()];
  static List<Map<String, dynamic>> _maps(dynamic v) => [for (final dynamic x in (v is List ? v : const [])) if (x is Map) x.cast<String, dynamic>()];
  static int _len(dynamic v) => v is List ? v.length : 0;
  static List<String> _tags(Map<String, dynamic> m) {
    final dynamic t = m['tags'] ?? m['tag'];
    return t is List ? _strs(t) : (_s(t).isEmpty ? const [] : [_s(t)]);
  }
}

// ============================================================================
// MODEL
// ============================================================================
class PlayGame {
  final String id, title, template;
  final String? group, requires, cover, blurb;
  final dynamic source;
  final Map<String, dynamic> rules;

  /// Isi langsung (menang atas hasil "source").
  final Map<String, dynamic> data;

  /// Aset yang wajib siap sebelum game dibuka (path, atau folder diakhiri "/").
  final List<String> assets;
  final bool hidden;
  const PlayGame({required this.id, required this.title, required this.template, this.group, this.requires, this.cover, this.blurb, this.source, this.rules = const {}, this.data = const {}, this.assets = const [], this.hidden = false});

  static PlayGame fromJson(Map<String, dynamic> j) {
    const Set<String> known = {'id', 'title', 'template', 'type', 'group', 'level', 'requires', 'cover', 'blurb', 'description', 'source', 'rules', 'data', 'assets', 'hidden'};
    final Map<String, dynamic> data = <String, dynamic>{
      // kunci tambahan di objek game dianggap isi langsung (mis. "levels", "image", "labels")
      for (final MapEntry<String, dynamic> e in j.entries)
        if (!known.contains(e.key)) e.key: e.value,
      ...(j['data'] is Map ? (j['data'] as Map).cast<String, dynamic>() : const <String, dynamic>{}),
    };
    final String tpl = PlayFormat._s(j['template'] ?? j['type']);
    return PlayGame(
      id: PlayFormat._s(j['id']),
      title: PlayFormat._s(j['title'], PlayFormat.template(tpl)?.label ?? 'Game'),
      template: PlayFormat.aliases[tpl] ?? tpl,
      group: PlayFormat._s(j['group'] ?? j['level']).isEmpty ? null : PlayFormat._s(j['group'] ?? j['level']),
      requires: PlayFormat._s(j['requires']).isEmpty ? null : PlayFormat._s(j['requires']),
      cover: PlayFormat._s(j['cover']).isEmpty ? null : PlayFormat._s(j['cover']),
      blurb: PlayFormat._s(j['blurb'] ?? j['description']).isEmpty ? null : PlayFormat._s(j['blurb'] ?? j['description']),
      source: j['source'],
      rules: j['rules'] is Map ? (j['rules'] as Map).cast<String, dynamic>() : const {},
      data: data,
      assets: PlayFormat._strs(j['assets']),
      hidden: j['hidden'] == true,
    );
  }

  PlayTemplate? get def => PlayFormat.template(template);
}

class PlaySkin {
  final int? accent; // ARGB
  final String? background, music, cover;
  const PlaySkin({this.accent, this.background, this.music, this.cover});

  static PlaySkin fromJson(Map<String, dynamic> j) {
    int? color(dynamic v) {
      final String h = PlayFormat._s(v).replaceFirst('#', '');
      if (h.length != 6 && h.length != 8) return null;
      final int? n = int.tryParse(h, radix: 16);
      return n == null ? null : (h.length == 6 ? 0xFF000000 | n : n);
    }

    String? str(dynamic v) => PlayFormat._s(v).isEmpty ? null : PlayFormat._s(v);
    return PlaySkin(accent: color(j['accent']), background: str(j['background']), music: str(j['music']), cover: str(j['cover']));
  }
}

class PlayPack {
  final AddonPack pack;
  final Map<String, List<Map<String, dynamic>>> banks;
  final List<PlayGame> games;
  final PlaySkin skin;

  /// Info tema kosakata (paket lama english_vocab): id → {title, title_id, emoji}.
  final Map<String, Map<String, dynamic>> themes;

  /// true = dibaca dari format lama lewat adapter.
  final bool legacy;
  const PlayPack({required this.pack, required this.banks, required this.games, this.skin = const PlaySkin(), this.themes = const {}, this.legacy = false});

  List<PlayGame> get visibleGames => games.where((g) => !g.hidden).toList();
  PlayGame? game(String id) {
    for (final PlayGame g in games) {
      if (g.id == id) return g;
    }
    return null;
  }

  // ------------------------------------------------------------------ adapter
  static PlayPack from(AddonPack p) {
    switch (p.engine) {
      case 'english_vocab':
        return _fromVocab(p);
      case 'edu_games':
        return _fromEdu(p);
      default:
        if (p.games.isEmpty && p.modules.any((m) => '${m['type']}'.startsWith('play_'))) return _fromModules(p);
        return PlayPack(
          pack: p,
          banks: {for (final MapEntry<String, dynamic> e in p.content.entries) e.key: PlayFormat._maps(e.value)},
          games: p.games.map(PlayGame.fromJson).toList(),
          skin: PlaySkin.fromJson(p.skin),
        );
    }
  }

  /// Paket terbitan superadmin: materi play_content (bank, digabung),
  /// play_game (satu game per materi), play_skin (tampilan, yang pertama).
  static PlayPack _fromModules(AddonPack p) {
    final Map<String, List<Map<String, dynamic>>> banks = {for (final String b in PlayFormat.banks) b: <Map<String, dynamic>>[]};
    final List<PlayGame> games = <PlayGame>[];
    Map<String, dynamic>? skin;
    for (final Map<String, dynamic> m in p.modules) {
      switch ('${m['type']}') {
        case 'play_content':
          for (final String b in PlayFormat.banks) {
            banks[b]!.addAll(PlayFormat._maps(m[b]));
          }
        case 'play_game':
          games.add(PlayGame.fromJson(m));
        case 'play_skin':
          skin ??= m;
      }
    }
    banks.removeWhere((_, v) => v.isEmpty);
    return PlayPack(pack: p, banks: banks, games: games, skin: PlaySkin.fromJson(skin ?? const {}));
  }

  static PlayPack _fromVocab(AddonPack p) {
    final List<Map<String, dynamic>> words = <Map<String, dynamic>>[];
    final List<PlayGame> games = <PlayGame>[];
    final Map<String, Map<String, dynamic>> themes = <String, Map<String, dynamic>>{};
    for (final Map<String, dynamic> m in p.modules) {
      if (PlayFormat._s(m['type']) != 'vocab_theme') continue;
      final String id = PlayFormat._s(m['id']);
      themes[id] = {'title': m['title'], 'title_id': m['title_id'], 'emoji': m['emoji']};
      for (final Map<String, dynamic> w in PlayFormat._maps(m['words'])) {
        words.add({...w, 'tags': [id]});
      }
      games.add(PlayGame(id: id, title: PlayFormat._s(m['title'], id), template: 'vocab_set', source: 'words:$id', data: {'games': PlayFormat._strs(m['games']), 'theme': id}, cover: PlayFormat._s(m['emoji']).isEmpty ? null : PlayFormat._s(m['emoji'])));
    }
    return PlayPack(pack: p, banks: {'words': words}, games: games, themes: themes, legacy: true);
  }

  static PlayPack _fromEdu(AddonPack p) {
    const List<String> defaultPlayAs = ['crossword', 'word_search', 'scramble', 'guess_word'];
    final List<PlayGame> games = <PlayGame>[];
    for (final Map<String, dynamic> m in p.modules) {
      final String id = PlayFormat._s(m['id']);
      final String type = PlayFormat._s(m['type']);
      if (id.isEmpty) continue;
      final bool hidden = m['hidden'] == true;
      if (type == 'word_list') {
        final List<String> as = PlayFormat._strs(m['play_as']).isEmpty ? defaultPlayAs : PlayFormat._strs(m['play_as']);
        for (final String g in as) {
          final PlayTemplate? t = PlayFormat.template(g);
          if (t == null || t.kind == PlayKind.adventure) continue;
          games.add(PlayGame(id: '$id:${t.id}', title: '${PlayFormat._s(m['title'], id)} · ${t.label}', template: t.id, data: m, group: PlayFormat._s(m['title'], id), hidden: hidden));
        }
        continue;
      }
      games.add(PlayGame(id: id, title: PlayFormat._s(m['title'], id), template: PlayFormat.aliases[type] ?? type, data: m, hidden: hidden));
    }
    return PlayPack(pack: p, banks: const {}, games: games, legacy: true);
  }

  // ------------------------------------------------------------------ pemilihan isi bank
  /// Pilih isi bank sesuai "source" (string ringkas atau objek).
  List<Map<String, dynamic>> select(dynamic source, String fallbackBank) {
    String bank = fallbackBank;
    List<String> tags = const [], ids = const [];
    int limit = 0;
    bool shuffle = false;
    if (source is String && source.trim().isNotEmpty) {
      final List<String> parts = source.split(':');
      bank = parts.first.trim();
      if (parts.length > 1) tags = parts[1].split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    } else if (source is Map) {
      bank = PlayFormat._s(source['bank'], fallbackBank);
      tags = PlayFormat._strs(source['tags'] is List ? source['tags'] : [source['tag']]);
      ids = PlayFormat._strs(source['ids']);
      limit = source['limit'] is num ? (source['limit'] as num).toInt() : 0;
      shuffle = source['shuffle'] == true;
    }
    Iterable<Map<String, dynamic>> it = banks[bank] ?? const [];
    if (ids.isNotEmpty) it = it.where((m) => ids.contains(PlayFormat._s(m['id'] ?? m['word'])));
    if (tags.isNotEmpty) it = it.where((m) => PlayFormat._tags(m).any(tags.contains));
    final List<Map<String, dynamic>> l = it.toList();
    if (shuffle) l.shuffle();
    return limit > 0 && l.length > limit ? l.sublist(0, limit) : l;
  }

  String _bankOf(dynamic source, String d) {
    if (source is String && source.trim().isNotEmpty) return source.split(':').first.trim();
    if (source is Map) return PlayFormat._s(source['bank'], d);
    return d;
  }

  /// Data lengkap untuk menjalankan [g] (format yang dibaca game Flutter lama
  /// maupun komponen kosakata). Paket lama: isi modul dikembalikan apa adanya.
  Map<String, dynamic> resolve(PlayGame g) {
    final PlayTemplate? t = g.def;
    final Map<String, dynamic> out = <String, dynamic>{};
    if (t != null && t.field.isNotEmpty && !g.data.containsKey(t.field) && (g.source != null || banks.isNotEmpty)) {
      final String want = t.bank;
      final String from = _bankOf(g.source, want);
      final List<Map<String, dynamic>> src = select(g.source, want);
      out[t.field] = _convert(from, want, t, src);
    }
    final Map<String, dynamic> r = <String, dynamic>{...out, ...g.data, ...g.rules, 'id': g.id, 'title': g.title, 'type': t?.id ?? g.template};
    if (t != null && t.id == 'explorer3d') _resolveExplorer(g, t, r);
    return r;
  }

  /// Jelajah 3D: isi benda tiap area dari "source"-nya sendiri, dan soal peti
  /// dari "chest_source" (bawaan: bank "questions").
  void _resolveExplorer(PlayGame g, PlayTemplate t, Map<String, dynamic> r) {
    final List<Map<String, dynamic>> rooms = PlayFormat._maps(r['rooms']);
    if (rooms.isNotEmpty) {
      final List<Map<String, dynamic>> filled = [
        for (final Map<String, dynamic> m in rooms)
          <String, dynamic>{
            ...m,
            if (m['items'] is! List && m['source'] != null) 'items': select(m['source'], 'words'),
          },
      ];
      r['rooms'] = filled;
      r['words'] = [for (final Map<String, dynamic> m in filled) ...PlayFormat._maps(m['items'])];
    }
    if (r['questions'] is! List) {
      final dynamic src = r['chest_source'] ?? 'questions';
      final String from = _bankOf(src, 'questions');
      final List<dynamic> qs = _convert(from, 'questions', t, select(src, 'questions'));
      // bank soal kosong → buat dari kata di area
      if (qs.isNotEmpty) {
        r['questions'] = qs;
      } else {
        // bank soal kosong → soal tebak benda dari petunjuk benda di area
        final List<Map<String, dynamic>> w = PlayFormat._maps(r['words']).where((x) => PlayFormat._s(x['word']).isNotEmpty && PlayFormat._s(x['clue'], PlayFormat._s(x['meaning'])).isNotEmpty).toList();
        final math.Random rnd = math.Random(w.length * 17 + 3);
        r['questions'] = w.length < 2
            ? const []
            : [
                for (final Map<String, dynamic> x in w)
                  () {
                    final String word = PlayFormat._s(x['word']);
                    final List<String> opts = <String>{word, ...(w.where((y) => y != x).toList()..shuffle(rnd)).take(3).map((y) => PlayFormat._s(y['word']))}.toList()..shuffle(rnd);
                    return <String, dynamic>{'q': '${PlayFormat._s(x['clue'], PlayFormat._s(x['meaning']))} — benda apakah ini?', 'options': opts, 'answer': opts.indexOf(word)};
                  }(),
              ];
      }
    }
  }

  List<dynamic> _convert(String from, String want, PlayTemplate t, List<Map<String, dynamic>> src) {
    final math.Random rnd = math.Random(src.length * 31 + t.id.hashCode);
    String s(dynamic v, [String d = '']) => PlayFormat._s(v, d);

    // bank sama → ubah ke kunci yang dibaca game
    if (from == want) {
      if (want == 'words' && t.kind == PlayKind.widget) {
        return [for (final Map<String, dynamic> w in src) if (s(w['word'] ?? w['answer']).isNotEmpty) {'answer': s(w['word'] ?? w['answer']), 'clue': s(w['clue'], s(w['meaning'])), if (s(w['image']).isNotEmpty) 'image': w['image']}];
      }
      return src;
    }

    // ---- dibuat dari "words"
    if (from == 'words') {
      final List<Map<String, dynamic>> w = src.where((x) => s(x['word']).isNotEmpty).toList();
      switch (want) {
        case 'questions':
          if (w.length < 2) return const [];
          return [
            for (final Map<String, dynamic> x in w)
              () {
                final List<String> opts = <String>{s(x['word']), ...(w.where((y) => y != x).toList()..shuffle(rnd)).take(3).map((y) => s(y['word']))}.toList()..shuffle(rnd);
                final String pic = s(x['image'], s(x['emoji']));
                return <String, dynamic>{
                  'q': s(x['meaning']).isEmpty ? 'Kata apakah ini?' : 'Bahasa Inggris dari "${s(x['meaning'])}" adalah …',
                  'options': opts,
                  'answer': opts.indexOf(s(x['word'])),
                  if (pic.startsWith('assets/') || pic.startsWith('http')) 'image': pic,
                };
              }(),
          ];
        case 'pairs':
          return [for (final Map<String, dynamic> x in w) if (s(x['meaning']).isNotEmpty) {'left': s(x['word']), 'right': s(x['meaning'])}];
        case 'statements':
          final List<Map<String, dynamic>> m = w.where((x) => s(x['meaning']).isNotEmpty).toList();
          if (m.length < 2) return const [];
          return [
            for (int i = 0; i < m.length; i++)
              if (i.isEven)
                {'text': '"${s(m[i]['word'])}" artinya "${s(m[i]['meaning'])}".', 'answer': true}
              else
                {'text': '"${s(m[i]['word'])}" artinya "${s(m[(i + 1) % m.length]['meaning'])}".', 'answer': false},
          ];
        case 'sentences':
          return [
            for (final Map<String, dynamic> x in w)
              if (s(x['example']).toLowerCase().contains(s(x['word']).toLowerCase()))
                {'text': s(x['example']).replaceFirst(RegExp(RegExp.escape(s(x['word'])), caseSensitive: false), '[${s(x['word'])}]'), 'translation': s(x['meaning'])},
          ];
        case 'categories':
          return _groupByTag(w, (x) => s(x['word']));
        case 'catch':
          // benda jatuh: gambar paket → emoji → kata
          return _catchFrom(_groupByTag(w, (x) => s(x['image']).isNotEmpty ? s(x['image']) : (s(x['emoji']).isNotEmpty ? s(x['emoji']) : s(x['word']))));
      }
    }
    // ---- dibuat dari "questions"
    if (from == 'questions' && want == 'statements') {
      final List<Map<String, dynamic>> out = <Map<String, dynamic>>[];
      for (int i = 0; i < src.length; i++) {
        final List<String> o = PlayFormat._strs(src[i]['options']);
        if (o.length < 2) continue;
        final dynamic a = src[i]['answer'];
        final int ai = a is num ? a.toInt().clamp(0, o.length - 1) : math.max(0, o.indexOf(s(a)));
        final bool truth = i.isEven;
        final String pick = truth ? o[ai] : o[(ai + 1 + rnd.nextInt(o.length - 1)) % o.length];
        out.add({'text': '${s(src[i]['q'])} → $pick', 'answer': truth});
      }
      return out;
    }
    if (from == 'categories' && want == 'catch') return _catchFrom(src);
    if (from == 'pairs' && want == 'questions' && src.length >= 2) {
      return [
        for (final Map<String, dynamic> x in src)
          () {
            final List<String> opts = <String>{s(x['right']), ...(src.where((y) => y != x).toList()..shuffle(rnd)).take(3).map((y) => s(y['right']))}.toList()..shuffle(rnd);
            return <String, dynamic>{'q': s(x['left']), 'options': opts, 'answer': opts.indexOf(s(x['right']))};
          }(),
      ];
    }
    return src; // bank lain dipakai apa adanya
  }

  List<Map<String, dynamic>> _groupByTag(List<Map<String, dynamic>> w, String Function(Map<String, dynamic>) item) {
    final Map<String, List<String>> g = <String, List<String>>{};
    for (final Map<String, dynamic> x in w) {
      final List<String> t = PlayFormat._tags(x);
      if (t.isEmpty) continue;
      (g[t.first] ??= <String>[]).add(item(x));
    }
    return [for (final MapEntry<String, List<String>> e in g.entries) {'name': themes[e.key]?['title_id'] ?? themes[e.key]?['title'] ?? e.key, 'items': e.value}];
  }

  List<Map<String, dynamic>> _catchFrom(List<Map<String, dynamic>> cats) {
    if (cats.length < 2) return const [];
    return [
      for (int i = 0; i < cats.length; i++)
        {
          'prompt': 'Tangkap: ${PlayFormat._s(cats[i]['name'])}',
          'correct': PlayFormat._strs(cats[i]['items']),
          'wrong': [for (int j = 0; j < cats.length; j++) if (j != i) ...PlayFormat._strs(cats[j]['items'])],
        },
    ];
  }

  // ------------------------------------------------------------------ aset per game
  static final Expando<Map<PlayGame, List<String>>> _assetsCache = Expando<Map<PlayGame, List<String>>>('play_assets');

  /// Semua aset yang dipakai [g]: daftar "assets" game (folder diakhiri "/"),
  /// kelompok aset bernama id/grup game, dan setiap "assets/…" di data hasil resolve.
  List<String> assetsFor(PlayGame g) {
    final Map<PlayGame, List<String>> cache = _assetsCache[this] ??= Map<PlayGame, List<String>>.identity();
    final List<String>? hit = cache[g];
    if (hit != null) return hit;

    final Set<String> out = <String>{};
    final Iterable<String> all = <String>{...pack.assetUrls.keys, ...pack.files.keys};
    for (final String a in g.assets) {
      final String n = AddonPack.norm(a);
      if (n.endsWith('/')) {
        out.addAll(all.where((k) => k.startsWith(n)));
      } else {
        out.add(n);
      }
    }
    out.addAll(pack.assetsInGroup(g.id));
    if (g.group != null) out.addAll(pack.assetsInGroup(g.group!));
    void walk(dynamic v) {
      if (v is String && v.startsWith('assets/') && pack.hasAsset(v)) {
        out.add(AddonPack.norm(v));
      } else if (v is Map) {
        v.values.forEach(walk);
      } else if (v is List) {
        v.forEach(walk);
      }
    }

    walk(resolve(g));
    if (g.source is Map) {
      final Map<String, dynamic> sm = (g.source as Map).cast<String, dynamic>();
      if (sm['shuffle'] == true && sm['limit'] is num) {
        final Map<String, dynamic> full = Map<String, dynamic>.from(sm)..remove('limit');
        walk(select(full, g.def?.bank ?? 'words'));
      }
    }
    if (g.cover != null) walk(g.cover);
    final List<String> res = List<String>.unmodifiable(out);
    cache[g] = res;
    return res;
  }

  /// Aset kulit (latar, musik, sampul) — dimuat saat hub dibuka.
  List<String> get skinAssets => [for (final String? s in [skin.background, skin.music, skin.cover]) if (s != null && s.startsWith('assets/') && pack.hasAsset(s)) AddonPack.norm(s)];
}
