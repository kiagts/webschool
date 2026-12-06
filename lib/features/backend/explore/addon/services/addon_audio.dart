// ============================================================================
// PENGATURAN SUARA GLOBAL ADDON — berlaku di SEMUA materi (game, kuis, lab
// bahasa, musik paket) dan tersimpan di perangkat (shared_preferences).
//
//   Semua suara  ── saklar utama (bisu total)
//   Musik latar  ── + volume
//   Efek suara   ── + volume (langkah, ambil, benar/salah, peti, …)
//   Suara bacaan ── pengucapan bahasa Inggris (TTS)
//
// AddonAudio.instance.musicOn / sfxOn / voiceOn dipakai pemutar masing-masing.
// AddonAudioSheet.show(context) membuka lembar pengaturan.
// Tanpa setState: ValueNotifier.
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AddonAudio {
  AddonAudio._() {
    unawaited(_load());
    for (final ValueNotifier<Object> n in <ValueNotifier<Object>>[all, music, sfx, voice, musicVolume, sfxVolume]) {
      n.addListener(_save);
    }
  }
  static final AddonAudio instance = AddonAudio._();

  final ValueNotifier<bool> all = ValueNotifier<bool>(true);
  final ValueNotifier<bool> music = ValueNotifier<bool>(true);
  final ValueNotifier<bool> sfx = ValueNotifier<bool>(true);
  final ValueNotifier<bool> voice = ValueNotifier<bool>(true);
  final ValueNotifier<double> musicVolume = ValueNotifier<double>(0.6);
  final ValueNotifier<double> sfxVolume = ValueNotifier<double>(0.8);

  bool get musicOn => all.value && music.value;
  bool get sfxOn => all.value && sfx.value;
  bool get voiceOn => all.value && voice.value;

  /// Berubah setiap ada pengaturan yang diganti.
  late final Listenable changes = Listenable.merge([all, music, sfx, voice, musicVolume, sfxVolume]);

  bool _loading = true;
  static const String _k = 'addon_audio_';

  Future<void> _load() async {
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      all.value = p.getBool('${_k}all') ?? true;
      music.value = p.getBool('${_k}music') ?? true;
      sfx.value = p.getBool('${_k}sfx') ?? true;
      voice.value = p.getBool('${_k}voice') ?? true;
      musicVolume.value = p.getDouble('${_k}music_vol') ?? 0.6;
      sfxVolume.value = p.getDouble('${_k}sfx_vol') ?? 0.8;
    } catch (_) {
      // tanpa penyimpanan: pakai bawaan
    } finally {
      _loading = false;
    }
  }

  Timer? _debounce;
  void _save() {
    if (_loading) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final SharedPreferences p = await SharedPreferences.getInstance();
        await p.setBool('${_k}all', all.value);
        await p.setBool('${_k}music', music.value);
        await p.setBool('${_k}sfx', sfx.value);
        await p.setBool('${_k}voice', voice.value);
        await p.setDouble('${_k}music_vol', musicVolume.value);
        await p.setDouble('${_k}sfx_vol', sfxVolume.value);
      } catch (_) {}
    });
  }
}

// ============================================================================
// Lembar pengaturan suara
// ============================================================================
class AddonAudioSheet extends StatelessWidget {
  const AddonAudioSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const AddonAudioSheet(),
  );

  static const Color _ink = Color(0xFF2B3150), _sub = Color(0xFF6B7290), _peri = Color(0xFF5B6BD6), _soft = Color(0xFFF4F5FB);

  @override
  Widget build(BuildContext context) {
    final AddonAudio a = AddonAudio.instance;
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          margin: const EdgeInsets.all(10),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [BoxShadow(color: Color(0x29465A78), blurRadius: 30, offset: Offset(0, 12))],
          ),
          child: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: a.changes,
              builder: (_, __) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: const Color(0xFFE2E5F1), borderRadius: BorderRadius.circular(9)))),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.tune_rounded, size: 20, color: _peri),
                      const SizedBox(width: 8),
                      const Expanded(child: Text('Pengaturan suara', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: _ink))),
                      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, size: 20, color: _sub)),
                    ],
                  ),
                  const Text('Berlaku di semua materi dan tersimpan di perangkat ini.', style: TextStyle(fontSize: 12, color: _sub)),
                  const SizedBox(height: 12),
                  _row(icon: a.all.value ? Icons.volume_up_rounded : Icons.volume_off_rounded, title: 'Semua suara', sub: a.all.value ? 'Aktif' : 'Semua materi dibisukan', value: a.all.value, onChanged: (v) => a.all.value = v, strong: true),
                  const SizedBox(height: 8),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 180),
                    opacity: a.all.value ? 1 : 0.45,
                    child: IgnorePointer(
                      ignoring: !a.all.value,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _row(icon: Icons.music_note_rounded, title: 'Musik latar', value: a.music.value, onChanged: (v) => a.music.value = v, slider: a.musicVolume),
                          _row(icon: Icons.graphic_eq_rounded, title: 'Efek suara', sub: 'Langkah, ambil benda, benar & salah', value: a.sfx.value, onChanged: (v) => a.sfx.value = v, slider: a.sfxVolume),
                          _row(icon: Icons.record_voice_over_rounded, title: 'Suara bacaan', sub: 'Pengucapan kata bahasa Inggris', value: a.voice.value, onChanged: (v) => a.voice.value = v),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row({required IconData icon, required String title, String? sub, required bool value, required ValueChanged<bool> onChanged, ValueNotifier<double>? slider, bool strong = false}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(color: strong ? const Color(0xFFEEF0FC) : _soft, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Icon(icon, size: 18, color: value ? _peri : _sub),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 13.5, color: _ink, fontWeight: strong ? FontWeight.w600 : FontWeight.w500)),
                    if (sub != null) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: _sub)),
                  ],
                ),
              ),
              Switch.adaptive(value: value, onChanged: onChanged, activeColor: _peri),
            ],
          ),
          if (slider != null && value)
            Row(
              children: [
                const SizedBox(width: 44),
                const Icon(Icons.volume_down_rounded, size: 16, color: _sub),
                Expanded(
                  child: SliderTheme(
                    data: const SliderThemeData(trackHeight: 4, thumbShape: RoundSliderThumbShape(enabledThumbRadius: 8), overlayShape: RoundSliderOverlayShape(overlayRadius: 16), activeTrackColor: _peri, inactiveTrackColor: Color(0xFFDDE1F3), thumbColor: Colors.white),
                    child: Slider(value: slider.value, onChanged: (v) => slider.value = v),
                  ),
                ),
                const Icon(Icons.volume_up_rounded, size: 16, color: _sub),
                const SizedBox(width: 8),
              ],
            ),
        ],
      ),
    );
  }
}

/// Tombol kecil pembuka pengaturan suara (ikon mengikuti saklar utama).
class AddonAudioButton extends StatelessWidget {
  const AddonAudioButton({super.key, this.size = 40, this.color = const Color(0xFF2B3150)});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: AddonAudio.instance.all,
    builder: (_, on, __) => SizedBox(
      width: size,
      height: size,
      child: IconButton(
        tooltip: 'Pengaturan suara',
        padding: EdgeInsets.zero,
        onPressed: () => AddonAudioSheet.show(context),
        icon: Icon(on ? Icons.volume_up_rounded : Icons.volume_off_rounded, size: size * 0.48, color: color),
      ),
    ),
  );
}
