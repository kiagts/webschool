// ============================================================================
// KONTRAK ENGINE ADDON
// Setiap engine (lab / game) menerima paket materi yang sudah diunduh dan
// melaporkan skor lewat [onScore]. Engine tidak tahu soal Firestore/langganan.
// ============================================================================

import 'package:flutter/widgets.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';

class AddonEngineContext {
  final AddonModel addon;
  final AddonPack pack;

  /// Laporkan hasil sebuah modul/game (disimpan sebagai skor terbaik user).
  final void Function(String moduleId, int score, int total) onScore;

  /// Skor tersimpan user untuk addon ini: { kunci: {best, total, last, played} }.
  /// Dipakai engine untuk menampilkan bintang & membuka level petualangan.
  final Map<String, dynamic> scores;

  /// Buka addon lain (mis. blok "lab" di E-Course membuka Lab Fisika → percobaan [item]).
  final Future<void> Function(BuildContext context, String addonId, {String? item})? openAddon;

  /// Materi yang langsung dibuka saat engine tampil (dipakai [openAddon] & roadmap).
  final String? initialItem;

  /// Dipanggil engine setelah materi [initialItem] ditutup — roadmap memakainya
  /// untuk langsung kembali ke jalur belajar (tanpa melewati beranda engine).
  final VoidCallback? onInitialItemClosed;

  const AddonEngineContext({required this.addon, required this.pack, required this.onScore, this.scores = const {}, this.openAddon, this.initialItem, this.onInitialItemClosed});
}

typedef AddonEngineBuilder = Widget Function(AddonEngineContext ctx);

class AddonEngineInfo {
  final String id;
  final String title;
  final int version; // dinaikkan bila format JSON engine bertambah fitur
  final bool available; // false = engine belum ada di versi aplikasi ini
  final Future<void> Function() load; // memuat kode engine (deferred di web)
  final AddonEngineBuilder build;
  const AddonEngineInfo({required this.id, required this.title, required this.version, required this.load, required this.build, this.available = true});
}
