// ============================================================================
// DAFTAR ENGINE DI APLIKASI
// Kode engine diimpor dengan `deferred as` → di Flutter Web setiap engine
// menjadi file JS terpisah yang baru diunduh saat addon pertama kali dibuka,
// sehingga ukuran awal aplikasi tidak bertambah. (Di Android/iOS kode tetap
// di dalam aplikasi; yang diunduh saat "Pasang" adalah paket materinya.)
//
// MENAMBAH ENGINE BARU:
//   1. buat folder engines/<nama>/ berisi widget yang menerima AddonEngineContext
//   2. import dengan `deferred as` di bawah
//   3. daftarkan di [engines] + tambahkan validator di AddonPackValidator.engines
// ============================================================================

import 'package:material_ui/material_ui.dart';

import 'engine_api.dart';
import 'play/play_engine.dart' deferred as play;
import 'labs/lab_engines.dart' deferred as labs;
import 'content/content_engines.dart' deferred as content;
import 'roadmap/roadmap_engine.dart' deferred as roadmap;
import 'arena/arena_engine.dart' deferred as arena; // Realtime Database dimuat hanya saat Arena dibuka

class AddonEngineRegistry {
  static final Map<String, AddonEngineInfo> engines = <String, AddonEngineInfo>{
    // ---- pintu tunggal: semua materi bermain (game, kosakata, arcade)
    'play': AddonEngineInfo(
      id: 'play',
      title: 'Permainan & Kosakata',
      version: 1,
      load: () => play.loadLibrary(),
      build: (ctx) => play.PlayEngine(ctx: ctx),
    ),
    // ---- lab bawaan (kode dari aplikasi papan tulis, satu paket deferred) ----
    'physics_sim': AddonEngineInfo(id: 'physics_sim', title: 'Lab Fisika', version: 1, load: () => labs.loadLibrary(), build: (ctx) => labs.PhysicsLabEngine(ctx: ctx)),
    'bio_lab': AddonEngineInfo(id: 'bio_lab', title: 'Lab Biologi', version: 1, load: () => labs.loadLibrary(), build: (ctx) => labs.BiologyLabEngine(ctx: ctx)),
    'chem_lab': AddonEngineInfo(id: 'chem_lab', title: 'Lab Kimia', version: 1, load: () => labs.loadLibrary(), build: (ctx) => labs.ChemLabEngine(ctx: ctx)),
    // lab dari resep "lab_scene" di paket (tanpa update aplikasi untuk percobaan baru)
    'dynamic_lab': AddonEngineInfo(id: 'dynamic_lab', title: 'Lab Interaktif', version: 1, load: () => labs.loadLibrary(), build: (ctx) => labs.DynamicLabEngine(ctx: ctx)),
    'english_grammar': AddonEngineInfo(id: 'english_grammar', title: 'Lab Bahasa Inggris', version: 1, load: () => labs.loadLibrary(), build: (ctx) => labs.EnglishGrammarEngine(ctx: ctx)),
    // ---- materi ----
    'ecourse': AddonEngineInfo(id: 'ecourse', title: 'E-Course', version: 1, load: () => content.loadLibrary(), build: (ctx) => content.ECourseEngine(ctx: ctx)),
    'tutorial': AddonEngineInfo(id: 'tutorial', title: 'Tutorial', version: 1, load: () => content.loadLibrary(), build: (ctx) => content.TutorialEngine(ctx: ctx)),
    'quiz_set': AddonEngineInfo(id: 'quiz_set', title: 'Kuis & Latihan', version: 1, load: () => content.loadLibrary(), build: (ctx) => content.QuizSetEngine(ctx: ctx)),
    'flashcard': AddonEngineInfo(id: 'flashcard', title: 'Flashcard', version: 1, load: () => content.loadLibrary(), build: (ctx) => content.FlashcardEngine(ctx: ctx)),
    'math_graph': AddonEngineInfo(id: 'math_graph', title: 'Lab Matematika', version: 1, load: () => labs.loadLibrary(), build: (ctx) => labs.MathLabEngine(ctx: ctx)),
    'history_globe': AddonEngineInfo(id: 'history_globe', title: 'Lab Sejarah', version: 1, load: () => labs.loadLibrary(), build: (ctx) => labs.HistoryLabEngine(ctx: ctx)),
    // ---- paket materi: banyak bab, tiap materi memakai engine di atas ----
    'roadmap': AddonEngineInfo(id: 'roadmap', title: 'Paket Materi', version: 1, load: () => roadmap.loadLibrary(), build: (ctx) => roadmap.RoadmapEngine(ctx: ctx)),
    // ---- arena: ajang bertanding (duel, kuis langsung, balapan, cerdas cermat) ----
    'arena': AddonEngineInfo(id: 'arena', title: 'Arena', version: 1, load: () => arena.loadLibrary(), build: (ctx) => arena.ArenaEngine(ctx: ctx)),
  };

  /// Id engine lama yang dialihkan ke engine baru.
  static const Map<String, String> aliases = <String, String>{
    'english_vocab': 'play',
    'edu_games': 'play',
  };

  static AddonEngineInfo _soon(String id, String title) => AddonEngineInfo(
        id: id,
        title: title,
        version: 0,
        available: false,
        load: () async {},
        build: (_) => const Center(child: Text('Engine ini akan tersedia di pembaruan aplikasi berikutnya.')),
      );

  static AddonEngineInfo? of(String? id) => id == null ? null : engines[aliases[id] ?? id];

  /// Versi engine yang terpasang di aplikasi (0 = belum ada).
  static int versionOf(String? id) {
    final AddonEngineInfo? e = of(id);
    return (e == null || !e.available) ? 0 : e.version;
  }
}
