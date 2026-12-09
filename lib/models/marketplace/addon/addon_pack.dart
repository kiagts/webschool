// ============================================================================
// FORMAT PAKET MATERI ADDON (.json atau .zip)
// ----------------------------------------------------------------------------
// A. Satu file JSON (paling mudah — cukup upload ini):
//    {
//      "schema_version": 1,
//      "manifest": { "id": "...", "engine": "english_vocab", "engine_min_version": 1,
//                    "version": "1.0.0", "title": "..." },
//      "modules": [ { "type": "vocab_theme", "id": "fruits", "title": "Fruits", ... } ]
//    }
// B. Zip (bila ada gambar / audio / GLB / GeoJSON):
//    manifest.json   → seperti "manifest" di atas + "modules": ["content/fruits.json", ...]
//    content/*.json  → satu modul per file
//    assets/...      → dirujuk dari modul, mis. "image": "assets/apple.png"
// C. Pintu tunggal (engine "play") — lihat play_format.dart:
//    { "manifest": {..., "engine": "play"}, "skin": {...},
//      "content": { "words": [...], "questions": [...], ... },
//      "games": [ { "id": "...", "template": "quiz", "source": {...} } ],
//      "assets": { "assets/lv1/bg.png": { "url": "...", "lazy": true, "group": "lv1" } } }
//    Aset "lazy" tidak ikut diunduh saat Pasang — baru diunduh per level saat
//    game dibuka (lalu disimpan di perangkat), agar pemasangan cepat & hemat.
// Tanpa Flutter → bisa dipakai di aplikasi, panel admin, dan unit test.
// ============================================================================

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'arena_format.dart';
import 'lab_scene_format.dart';
import 'play_format.dart';
import 'roadmap_format.dart';

class AddonPack {
  final Map<String, dynamic> manifest;
  final List<Map<String, dynamic>> modules;
  final Map<String, Uint8List> files; // aset (path relatif → byte)

  /// Aset paket terbitan teraschool: "assets/x.png" → URL unduhan (dimuat saat dibutuhkan).
  final Map<String, String> assetUrls;

  /// Aset yang baru diunduh saat game/level memintanya (tidak ikut "Pasang").
  final Set<String> lazyAssets;

  /// Kelompok aset (biasanya id game / level) → dipakai unduhan per level.
  final Map<String, String> assetGroups;

  /// Ukuran aset (byte) bila diisi admin → dipakai peringatan & progres.
  final Map<String, int> assetSizes;

  /// Bagian format pintu tunggal (engine "play").
  final Map<String, dynamic> content;
  final List<Map<String, dynamic>> games;
  final Map<String, dynamic> skin;

  /// Aset lazy yang sudah dimuat selama aplikasi berjalan (diisi AddonAssets).
  /// Dipakai bersama oleh paket-langkah hasil [subset].
  final Map<String, Uint8List> _loaded;

  AddonPack({
    required this.manifest,
    required this.modules,
    this.files = const {},
    this.assetUrls = const {},
    this.lazyAssets = const {},
    this.assetGroups = const {},
    this.assetSizes = const {},
    this.content = const {},
    this.games = const [],
    this.skin = const {},
    Map<String, Uint8List>? loaded,
  }) : _loaded = loaded ?? <String, Uint8List>{};

  /// Paket kecil dengan engine lain & materi tertentu (dipakai roadmap per langkah).
  /// Aset, URL, dan cache aset lazy dipakai bersama dengan paket induk.
  AddonPack subset(String engine, List<Map<String, dynamic>> mods) => AddonPack(
        manifest: <String, dynamic>{...manifest, 'engine': engine},
        modules: mods,
        files: files,
        assetUrls: assetUrls,
        lazyAssets: lazyAssets,
        assetGroups: assetGroups,
        assetSizes: assetSizes,
        loaded: _loaded,
      );

  String get id => '${manifest['id'] ?? ''}';
  String get engine => '${manifest['engine'] ?? ''}';
  String get version => '${manifest['version'] ?? '1.0.0'}';
  String get title => '${manifest['title'] ?? id}';
  int get engineMinVersion => (manifest['engine_min_version'] as num?)?.toInt() ?? 1;

  /// Judul-judul modul (untuk tab "Isi Materi").
  List<String> get contentTitles => modules.map((m) => '${m['title'] ?? m['id'] ?? 'Modul'}').toList();

  Uint8List? asset(String path) => files[_norm(path)] ?? _loaded[_norm(path)];
  String? assetUrl(String path) => assetUrls[_norm(path)];
  bool hasAsset(String path) => files.containsKey(_norm(path)) || assetUrls.containsKey(_norm(path));

  /// True bila byte aset sudah ada di memori (bisa dipakai tanpa internet).
  bool isReady(String path) => files.containsKey(_norm(path)) || _loaded.containsKey(_norm(path));
  bool isLazy(String path) => lazyAssets.contains(_norm(path));

  /// Dipanggil pemuat aset setelah aset lazy selesai diunduh / dibaca dari cache.
  void attach(String path, Uint8List bytes) => _loaded[_norm(path)] = bytes;
  void detachAll() => _loaded.clear();

  /// Semua aset dalam satu kelompok (mis. satu level).
  List<String> assetsInGroup(String group) => [for (final MapEntry<String, String> e in assetGroups.entries) if (e.value == group) e.key];

  static String norm(String p) => _norm(p);

  /// Isi manifest.json saat paket JSON + aset dibundel menjadi zip di perangkat.
  /// URL aset tetap dicatat agar aset lazy bisa diunduh nanti.
  Map<String, dynamic> bundleManifest() => <String, dynamic>{
        ...manifest,
        'modules': modules,
        if (content.isNotEmpty) 'content': content,
        if (games.isNotEmpty) 'games': games,
        if (skin.isNotEmpty) 'skin': skin,
        // semua URL dicatat: aset lazy diunduh nanti, aset biasa yang gagal
        // terunduh saat Pasang tetap bisa dimuat online.
        if (assetUrls.isNotEmpty)
          'assets': <String, dynamic>{
            for (final MapEntry<String, String> e in assetUrls.entries)
              e.key: <String, dynamic>{'url': e.value, if (lazyAssets.contains(e.key)) 'lazy': true, if (assetGroups[e.key] != null) 'group': assetGroups[e.key], if (assetSizes[e.key] != null) 'size': assetSizes[e.key]},
          },
      };
  String? text(String path) {
    final Uint8List? b = asset(path);
    return b == null ? null : utf8.decode(b, allowMalformed: true);
  }

  static final RegExp _reDotSlash = RegExp(r'^\./');
  static final RegExp _reLeadSlash = RegExp(r'^/');

  static String _norm(String p) => p.replaceAll('\\', '/').replaceFirst(_reDotSlash, '').replaceFirst(_reLeadSlash, '');

  /// True bila byte adalah zip (diawali "PK").
  static bool isZip(Uint8List b) => b.length > 3 && b[0] == 0x50 && b[1] == 0x4B;

  /// Baca paket dari byte hasil unduhan / file yang dipilih admin.
  static AddonPack parse(Uint8List bytes) {
    if (isZip(bytes)) return _parseZip(bytes);
    final dynamic j = jsonDecode(utf8.decode(bytes, allowMalformed: true));
    if (j is! Map) throw const FormatException('Isi JSON harus berupa objek { ... }');
    return fromJson(j.cast<String, dynamic>());
  }

  static AddonPack fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> man = (j['manifest'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    return _build(man, _maps(j['modules']), j, const {});
  }

  static List<Map<String, dynamic>> _maps(dynamic v) => <Map<String, dynamic>>[
        for (final dynamic m in (v is List ? v : const [])) if (m is Map) m.cast<String, dynamic>(),
      ];

  /// [src] = objek yang memuat "assets", "content", "games", "skin".
  static AddonPack _build(Map<String, dynamic> man, List<Map<String, dynamic>> mods, Map<String, dynamic> src, Map<String, Uint8List> files) {
    final Map<String, String> urls = <String, String>{};
    final Set<String> lazy = <String>{};
    final Map<String, String> groups = <String, String>{};
    final Map<String, int> sizes = <String, int>{};
    final dynamic assets = src['assets'];
    if (assets is Map) {
      assets.forEach((k, v) {
        final String key = _norm('$k');
        final String? u = v is Map ? v['url'] as String? : (v is String ? v : null);
        if (u != null && u.isNotEmpty) urls[key] = u;
        if (v is Map) {
          if (v['lazy'] == true) lazy.add(key);
          if ('${v['group'] ?? ''}'.isNotEmpty) groups[key] = '${v['group']}';
          if (v['size'] is num) sizes[key] = (v['size'] as num).toInt();
        }
      });
    }
    Map<String, dynamic> obj(dynamic v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
    final Map<String, dynamic> cleanMan = Map<String, dynamic>.from(man)..removeWhere((k, _) => const {'content', 'games', 'skin', 'assets', 'modules'}.contains(k));
    return AddonPack(
      manifest: cleanMan,
      modules: mods,
      files: files,
      assetUrls: urls,
      lazyAssets: lazy,
      assetGroups: groups,
      assetSizes: sizes,
      content: obj(src['content']),
      games: _maps(src['games']),
      skin: obj(src['skin']),
    );
  }

  static AddonPack _parseZip(Uint8List bytes) {
    final Map<String, Uint8List> files = <String, Uint8List>{};
    for (final MapEntry<String, Uint8List> f in AddonZipReader.read(bytes).entries) {
      final String n = _norm(f.key);
      if (n.startsWith('__MACOSX/') || n.split('/').last.startsWith('.')) continue;
      files[n] = f.value;
    }
    // dukung zip yang berisi satu folder induk (mis. "english_pack/manifest.json")
    String root = '';
    if (!files.containsKey('manifest.json')) {
      final String m = files.keys.firstWhere((k) => k.endsWith('/manifest.json'), orElse: () => '');
      if (m.isEmpty) throw const FormatException('manifest.json tidak ditemukan di dalam zip');
      root = m.substring(0, m.length - 'manifest.json'.length);
    }
    Map<String, Uint8List> rel = files;
    if (root.isNotEmpty) {
      rel = {for (final MapEntry<String, Uint8List> e in files.entries) if (e.key.startsWith(root)) e.key.substring(root.length): e.value};
    }
    final Map<String, dynamic> man = (jsonDecode(utf8.decode(rel['manifest.json']!)) as Map).cast<String, dynamic>();
    // "content" / "games" / "skin" boleh ditulis langsung atau berupa path file di zip
    dynamic fromFile(dynamic v) {
      if (v is! String) return v;
      final Uint8List? b = rel[_norm(v)];
      if (b == null) throw FormatException('File "$v" tidak ditemukan di dalam zip');
      return jsonDecode(utf8.decode(b, allowMalformed: true));
    }

    final Map<String, dynamic> src = <String, dynamic>{
      'assets': man['assets'],
      'content': fromFile(man['content']),
      'games': fromFile(man['games']),
      'skin': fromFile(man['skin']),
    };
    final List<Map<String, dynamic>> mods = <Map<String, dynamic>>[];
    for (final dynamic p in (man['modules'] as List? ?? const [])) {
      if (p is Map) {
        mods.add(p.cast<String, dynamic>()); // modul ditulis langsung di manifest
        continue;
      }
      final Uint8List? b = rel[_norm('$p')];
      if (b == null) throw FormatException('Modul "$p" tidak ditemukan di dalam zip');
      final dynamic mj = jsonDecode(utf8.decode(b, allowMalformed: true));
      if (mj is List) {
        for (final dynamic x in mj) {
          if (x is Map) mods.add(x.cast<String, dynamic>());
        }
      } else if (mj is Map) {
        mods.add(mj.cast<String, dynamic>());
      }
    }
    return _build(man, mods, src, rel);
  }
}

// ============================================================================
// VALIDASI (dipakai panel admin sebelum upload, dan aplikasi sebelum membuka)
// ============================================================================
class AddonIssue {
  final String path; // mis. "modules[2].words[5].word"
  final String message;
  final bool error; // false = peringatan
  const AddonIssue(this.path, this.message, {this.error = true});
  @override
  String toString() => '${error ? '✗' : '⚠'} $path: $message';
}

typedef AddonModuleValidator = void Function(Map<String, dynamic> module, String path, List<AddonIssue> out);

class AddonPackValidator {
  /// Validator per engine. Tambahkan di sini saat engine baru dibuat.
  static final Map<String, AddonModuleValidator> engines = <String, AddonModuleValidator>{
    'arena': ArenaPack.checkModule,
    'english_vocab': _englishVocab,
    'edu_games': _eduGames,
  };

  static const Set<String> eduGameTypes = {
    'word_list', 'crossword', 'word_search', 'scramble', 'guess_word', 'fill_blank', 'matching', 'sequence', 'categorize', 'true_false', 'memory', //
    'odd_one_out', 'label_image', 'catch_answer', 'math_race', 'picture_reveal', 'spin_wheel', 'quiz', 'quiz_set', 'snakes_ladders', 'quiz_ladder', 'adventure',
  };

  static void _eduGames(Map<String, dynamic> m, String p, List<AddonIssue> out) {
    final String t = '${m['type'] ?? ''}';
    if (!eduGameTypes.contains(t)) out.add(AddonIssue('$p.type', 'jenis game "$t" belum dikenal aplikasi versi ini', error: false));
  }

  /// Engine yang dikenal aplikasi versi ini (selain itu → peringatan).
  static const Set<String> knownEngines = {'english_vocab', 'edu_games', 'physics_sim', 'chem_lab', 'bio_lab', 'math_graph', 'history_globe', 'english_grammar', 'dynamic_lab', 'ecourse', 'tutorial', 'quiz_set', 'flashcard', 'play', 'roadmap', 'arena'};

  static List<AddonIssue> validate(AddonPack pack) {
    final List<AddonIssue> out = <AddonIssue>[];
    final Map<String, dynamic> m = pack.manifest;
    void req(String k, String why) {
      final dynamic v = m[k];
      if (v == null || (v is String && v.trim().isEmpty)) out.add(AddonIssue('manifest.$k', why));
    }

    req('id', 'wajib diisi (huruf kecil, angka, garis bawah), mis. "english_vocab_basic"');
    req('engine', 'wajib diisi, mis. "english_vocab"');
    req('version', 'wajib diisi, mis. "1.0.0"');
    req('title', 'wajib diisi');
    final String id = '${m['id'] ?? ''}';
    if (id.isNotEmpty && !RegExp(r'^[a-z0-9_]+$').hasMatch(id)) out.add(const AddonIssue('manifest.id', 'hanya boleh huruf kecil, angka, dan garis bawah'));
    if (m['version'] != null && !RegExp(r'^\d+\.\d+\.\d+$').hasMatch('${m['version']}')) out.add(const AddonIssue('manifest.version', 'format harus x.y.z, mis. "1.0.0"'));
    if (pack.engine.isNotEmpty && !knownEngines.contains(pack.engine)) out.add(AddonIssue('manifest.engine', 'engine "${pack.engine}" belum dikenal aplikasi versi ini', error: false));
    final bool play = pack.engine == 'play';
    if (play) {
      PlayFormat.validate(pack, out);
    } else if (pack.engine == 'roadmap') {
      RoadmapPack.validate(pack, out);
    } else if (pack.engine == 'arena') {
      ArenaPack.validate(pack, out);
    } else if (pack.modules.isEmpty) {
      out.add(const AddonIssue('modules', 'paket tidak punya modul/materi'));
    }

    final Set<String> ids = <String>{};
    final AddonModuleValidator? ev = engines[pack.engine];
    const Set<String> noIdTypes = {'play_content', 'play_skin', 'roadmap_info', 'arena_settings'};
    const Set<String> noTitleTypes = {'play_content', 'play_skin', 'roadmap_info', 'arena_settings', 'lab_item', 'play_game'};
    for (int i = 0; i < pack.modules.length; i++) {
      final Map<String, dynamic> mod = pack.modules[i];
      final String p = 'modules[$i]';
      final String mt = '${mod['type'] ?? ''}';
      final String mid = '${mod['id'] ?? ''}';
      if (mid.isEmpty) {
        if (!noIdTypes.contains(mt)) out.add(AddonIssue('$p.id', 'wajib diisi'));
      } else if (!ids.add(mid)) {
        out.add(AddonIssue('$p.id', 'id "$mid" dipakai lebih dari sekali'));
      }
      if (!noTitleTypes.contains(mt) && '${mod['title'] ?? ''}'.isEmpty) out.add(AddonIssue('$p.title', 'wajib diisi'));
      (pack.engine == 'roadmap' ? engines['${mod['engine'] ?? ''}'] : ev)?.call(mod, p, out);
      // percobaan dinamis boleh ada di lab mana pun (dan di Paket Materi)
      if (mt == 'lab_scene') LabRecipe.check(mod, p, out, pack: pack);
      _checkAssets(pack, mod, p, out);
    }
    return out;
  }

  static bool hasErrors(List<AddonIssue> l) => l.any((e) => e.error);

  static void _checkAssets(AddonPack pack, Map<String, dynamic> mod, String p, List<AddonIssue> out) {
    // setiap string yang diawali "assets/" harus ada di zip.
    // Path folder (diakhiri "/", mis. "assets/platformer/") = daftar unduhan per level, bukan satu file.
    void walk(dynamic v, String path) {
      if (v is String) {
        final String nv = AddonPack.norm(v);
        if (nv.startsWith('assets/') && !nv.endsWith('/') && !pack.hasAsset(nv)) {
          out.add(AddonIssue(path, 'aset "$v" tidak ada di dalam paket'));
        }
      } else if (v is Map) {
        v.forEach((k, x) => walk(x, '$path.$k'));
      } else if (v is List) {
        for (int i = 0; i < v.length; i++) {
          walk(v[i], '$path[$i]');
        }
      }
    }

    walk(mod, p);
  }

  // --------------------------------------------------------------- english_vocab
  static void _englishVocab(Map<String, dynamic> mod, String p, List<AddonIssue> out) {
    final String type = '${mod['type'] ?? ''}';
    if (type != 'vocab_theme') {
      out.add(AddonIssue('$p.type', 'engine english_vocab hanya menerima "vocab_theme" (sekarang "$type")'));
      return;
    }
    final dynamic words = mod['words'];
    if (words is! List || words.isEmpty) {
      out.add(AddonIssue('$p.words', 'wajib berisi daftar kata'));
      return;
    }
    if (words.length < 4) out.add(AddonIssue('$p.words', 'minimal 4 kata agar kuis & game bisa dimainkan', error: false));
    final Set<String> seen = <String>{};
    for (int i = 0; i < words.length; i++) {
      final dynamic w = words[i];
      final String wp = '$p.words[$i]';
      if (w is! Map) {
        out.add(AddonIssue(wp, 'harus berupa objek { "word": ..., "meaning": ... }'));
        continue;
      }
      final String word = '${w['word'] ?? ''}'.trim();
      if (word.isEmpty) out.add(AddonIssue('$wp.word', 'wajib diisi'));
      if ('${w['meaning'] ?? ''}'.trim().isEmpty) out.add(AddonIssue('$wp.meaning', 'arti bahasa Indonesia wajib diisi'));
      if ('${w['emoji'] ?? ''}'.isEmpty && '${w['image'] ?? ''}'.isEmpty) out.add(AddonIssue('$wp', 'isi "emoji" atau "image" agar bisa dipakai di game gambar', error: false));
      if (word.isNotEmpty && !seen.add(word.toLowerCase())) out.add(AddonIssue('$wp.word', 'kata "$word" ganda dalam tema ini', error: false));
    }
    final dynamic games = mod['games'];
    if (games != null && games is! List) out.add(AddonIssue('$p.games', 'harus berupa daftar'));
  }
}

/// Template JSON siap isi untuk setiap engine (tombol "Salin template" di panel admin).
class AddonTemplates {
  static const Map<String, String> byEngine = {
    'play': PlayFormat.templateJson,
    'english_vocab': '''{
  "schema_version": 1,
  "manifest": {
    "id": "english_vocab_baru",
    "engine": "english_vocab",
    "engine_min_version": 1,
    "version": "1.0.0",
    "title": "Kosakata Bergambar"
  },
  "modules": [
    {
      "type": "vocab_theme",
      "id": "fruits",
      "title": "Fruits",
      "title_id": "Buah-buahan",
      "emoji": "🍎",
      "words": [
        { "word": "apple", "ipa": "/ˈæpl/", "meaning": "apel", "example": "An apple a day keeps the doctor away.", "emoji": "🍎" },
        { "word": "banana", "ipa": "/bəˈnɑːnə/", "meaning": "pisang", "example": "Monkeys love bananas.", "emoji": "🍌" },
        { "word": "orange", "ipa": "/ˈɒrɪndʒ/", "meaning": "jeruk", "example": "I drink orange juice.", "emoji": "🍊" },
        { "word": "grape", "ipa": "/ɡreɪp/", "meaning": "anggur", "example": "These grapes are sweet.", "emoji": "🍇" }
      ],
      "games": ["cards", "listen_quiz", "falling_pictures", "memory_match"]
    }
  ]
}''',
  };
}

// ============================================================================
// PEMBACA ZIP MANDIRI
// ZipDecoder bawaan package:archive 3.x gagal di web WebAssembly
// ("inflateBuffer requires html or io"). Pembaca ini hanya memakai Inflate
// murni-Dart, jadi jalan di Android, iOS, web JS, dan web WASM.
// Mendukung file tersimpan (stored) dan Deflate; zip64/sandi tidak.
// ============================================================================
class AddonZipReader {
  AddonZipReader._();

  static Map<String, Uint8List> read(Uint8List b) {
    if (b.length < 22) throw const FormatException('File zip kosong atau rusak');
    final ByteData d = ByteData.sublistView(b);
    int u16(int o) => d.getUint16(o, Endian.little);
    int u32(int o) => d.getUint32(o, Endian.little);

    // End Of Central Directory dicari dari belakang (komentar zip maks 65535 byte)
    int eocd = -1;
    final int stop = b.length - 22 - 65535;
    for (int i = b.length - 22; i >= 0 && i >= stop; i--) {
      if (u32(i) == 0x06054b50) {
        eocd = i;
        break;
      }
    }
    if (eocd < 0) throw const FormatException('File ini bukan zip atau zip-nya rusak');
    final int count = u16(eocd + 10);
    int p = u32(eocd + 16);
    if (count == 0xFFFF || p == 0xFFFFFFFF) throw const FormatException('Zip64 belum didukung, buat ulang zip dengan ukuran lebih kecil');

    final Map<String, Uint8List> out = <String, Uint8List>{};
    for (int k = 0; k < count; k++) {
      if (p + 46 > b.length || u32(p) != 0x02014b50) throw const FormatException('Daftar isi zip rusak');
      final int flags = u16(p + 8), method = u16(p + 10);
      final int csize = u32(p + 20);
      final int nlen = u16(p + 28), xlen = u16(p + 30), clen = u16(p + 32);
      final int local = u32(p + 42);
      final String name = utf8.decode(b.sublist(p + 46, p + 46 + nlen), allowMalformed: true);
      p += 46 + nlen + xlen + clen;
      if (name.endsWith('/')) continue; // folder
      if (flags & 1 != 0) throw FormatException('File "$name" di dalam zip memakai sandi');
      if (local + 30 > b.length || u32(local) != 0x04034b50) throw FormatException('Isi zip rusak di "$name"');
      final int start = local + 30 + u16(local + 26) + u16(local + 28);
      if (start + csize > b.length) throw FormatException('Isi zip terpotong di "$name"');
      final Uint8List raw = b.sublist(start, start + csize);
      if (method == 0) {
        out[name] = raw;
      } else if (method == 8) {
        out[name] = Uint8List.fromList(Inflate(raw).getBytes());
      } else {
        throw FormatException('Kompresi zip jenis $method tidak didukung ("$name"). Buat ulang zip dengan kompresi biasa (Deflate).');
      }
    }
    return out;
  }
}
