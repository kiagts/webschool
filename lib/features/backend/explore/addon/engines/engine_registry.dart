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
import 'games/edu_games_engine.dart' deferred as edu_games;
import 'labs/lab_engines.dart' deferred as labs;
import 'content/content_engines.dart' deferred as content;

class AddonEngineRegistry {
  static final Map<String, AddonEngineInfo> engines = <String, AddonEngineInfo>{
    // ---- pintu tunggal: semua materi bermain (format baru + paket kosakata lama)
    'play': AddonEngineInfo(
      id: 'play',
      title: 'Permainan & Kosakata',
      version: 1,
      load: () => play.loadLibrary(),
      build: (ctx) => play.PlayEngine(ctx: ctx),
    ),
    'english_vocab': AddonEngineInfo(
      id: 'english_vocab',
      title: 'Bahasa Inggris · Kosakata & Game',
      version: 2,
      load: () => play.loadLibrary(),
      build: (ctx) => play.PlayEngine(ctx: ctx),
    ),
    'edu_games': AddonEngineInfo(
      id: 'edu_games',
      title: 'Game Edukasi (TTS, Cari Kata, Ular Tangga, Petualangan, dll.)',
      version: 1,
      load: () => edu_games.loadLibrary(),
      build: (ctx) => edu_games.EduGamesEngine(ctx: ctx),
    ),
    // ---- lab bawaan (kode dari aplikasi papan tulis, satu paket deferred) ----
    'physics_sim': AddonEngineInfo(
      id: 'physics_sim',
      title: 'Lab Fisika',
      version: 1,
      load: () => labs.loadLibrary(),
      build: (ctx) => labs.PhysicsLabEngine(ctx: ctx),
    ),
    'bio_lab': AddonEngineInfo(
      id: 'bio_lab',
      title: 'Lab Biologi',
      version: 1,
      load: () => labs.loadLibrary(),
      build: (ctx) => labs.BiologyLabEngine(ctx: ctx),
    ),
    'chem_lab': AddonEngineInfo(
      id: 'chem_lab',
      title: 'Lab Kimia',
      version: 1,
      load: () => labs.loadLibrary(),
      build: (ctx) => labs.ChemLabEngine(ctx: ctx),
    ),
    'english_grammar': AddonEngineInfo(
      id: 'english_grammar',
      title: 'Lab Bahasa Inggris',
      version: 1,
      load: () => labs.loadLibrary(),
      build: (ctx) => labs.EnglishGrammarEngine(ctx: ctx),
    ),
    // ---- materi ----
    'ecourse': AddonEngineInfo(
      id: 'ecourse',
      title: 'E-Course',
      version: 1,
      load: () => content.loadLibrary(),
      build: (ctx) => content.ECourseEngine(ctx: ctx),
    ),
    'tutorial': AddonEngineInfo(
      id: 'tutorial',
      title: 'Tutorial',
      version: 1,
      load: () => content.loadLibrary(),
      build: (ctx) => content.TutorialEngine(ctx: ctx),
    ),
    'quiz_set': AddonEngineInfo(
      id: 'quiz_set',
      title: 'Kuis & Latihan',
      version: 1,
      load: () => content.loadLibrary(),
      build: (ctx) => content.QuizSetEngine(ctx: ctx),
    ),
    'flashcard': AddonEngineInfo(
      id: 'flashcard',
      title: 'Flashcard',
      version: 1,
      load: () => content.loadLibrary(),
      build: (ctx) => content.FlashcardEngine(ctx: ctx),
    ),
    'math_graph': AddonEngineInfo(
      id: 'math_graph',
      title: 'Lab Matematika',
      version: 1,
      load: () => labs.loadLibrary(),
      build: (ctx) => labs.MathLabEngine(ctx: ctx),
    ),
    'history_globe': AddonEngineInfo(
      id: 'history_globe',
      title: 'Lab Sejarah',
      version: 1,
      load: () => labs.loadLibrary(),
      build: (ctx) => labs.HistoryLabEngine(ctx: ctx),
    ),
  };

  static AddonEngineInfo _soon(String id, String title) => AddonEngineInfo(
    id: id,
    title: title,
    version: 0,
    available: false,
    load: () async {},
    build: (_) => const Center(child: Text('Engine ini akan tersedia di pembaruan aplikasi berikutnya.')),
  );

  static AddonEngineInfo? of(String? id) => id == null ? null : engines[id];

  /// Versi engine yang terpasang di aplikasi (0 = belum ada).
  static int versionOf(String? id) {
    final AddonEngineInfo? e = of(id);
    return (e == null || !e.available) ? 0 : e.version;
  }
}
