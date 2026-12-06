// ============================================================================
// MUSIK LATAR PAKET ("skin.music") — diputar berulang di hub & arcade,
// dengan tombol bisu. Memakai just_audio (sudah ada di aplikasi).
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';

import '../labs/wb/modules/whiteboard/widgets/english_audio_file_stub.dart' if (dart.library.io) '../labs/wb/modules/whiteboard/widgets/english_audio_file_io.dart';
import '../labs/wb/modules/whiteboard/widgets/english_fx.dart';
import '../../services/addon_audio.dart';

class PlayMusic with WidgetsBindingObserver {
  PlayMusic._() {
    // ikut pengaturan suara global (berlaku di semua materi, tersimpan)
    AddonAudio.instance.changes.addListener(_syncGlobal);
    _syncGlobal();
  }
  static final PlayMusic instance = PlayMusic._();

  /// true = musik dibisukan (mengikuti AddonAudio: saklar utama & musik).
  final ValueNotifier<bool> muted = ValueNotifier<bool>(false);

  void _syncGlobal() {
    muted.value = !AddonAudio.instance.musicOn;
    _applyMute();
  }

  /// true bila paket punya musik yang sedang dimuat/diputar.
  final ValueNotifier<bool> active = ValueNotifier<bool>(false);

  AudioPlayer? _player;
  String? _key;
  int _users = 0;

  /// Volume efektif (dikali pengaturan volume musik global).
  double get volume => 0.55 * AddonAudio.instance.musicVolume.value;

  /// Mulai musik [asset] dari [pack] (aman dipanggil berkali-kali).
  Future<void> start(AddonPack pack, String? asset) async {
    _users++;
    if (asset == null) return;
    final String key = '${pack.id}|$asset';
    if (_key == key && _player != null) return;
    final Uint8List? bytes = pack.asset(asset);
    if (bytes == null) return;
    await _dispose();
    _key = key;
    try {
      final AudioPlayer p = AudioPlayer();
      _player = p;
      final String? path = kIsWeb ? null : await enTempAudioFile('music_${pack.id}_${asset.hashCode.abs()}.mp3', bytes);
      if (path != null) {
        await p.setFilePath(path);
      } else {
        await p.setUrl('data:audio/mpeg;base64,${base64Encode(bytes)}');
      }
      await p.setLoopMode(LoopMode.one);
      await p.setVolume(muted.value ? 0 : volume);
      active.value = true;
      muted.addListener(_applyMute);
      WidgetsBinding.instance.addObserver(this);
      unawaited(p.play());
    } catch (e) {
      debugPrint('musik latar gagal diputar: $e');
      await _dispose();
    }
  }

  /// Panggil saat layar yang memanggil [start] ditutup. Berhenti bila tidak ada lagi.
  Future<void> release() async {
    _users = (_users - 1).clamp(0, 999);
    if (_users == 0) await _dispose();
  }

  Future<void> pause() async {
    await _player?.pause();
  }

  Future<void> resume() async {
    final AudioPlayer? p = _player;
    if (p != null && !muted.value) unawaited(p.play());
  }

  void _applyMute() => _player?.setVolume(muted.value ? 0 : volume);

  /// Aplikasi ke latar belakang → musik berhenti; kembali → lanjut.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(resume());
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      unawaited(pause());
    }
  }

  Future<void> _dispose() async {
    muted.removeListener(_applyMute);
    WidgetsBinding.instance.removeObserver(this);
    final AudioPlayer? p = _player;
    _player = null;
    _key = null;
    active.value = false;
    if (p != null) {
      try {
        await p.dispose();
      } catch (_) {}
    }
  }
}

/// Tombol pengaturan suara (musik, efek, bacaan) — berlaku di semua materi.
class PlayMuteButton extends StatelessWidget {
  final double size;
  const PlayMuteButton({super.key, this.size = 40});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AddonAudio.instance.all,
      builder: (_, on, __) => EnFxIconBtn(on ? Icons.volume_up_rounded : Icons.volume_off_rounded, tooltip: 'Pengaturan suara', size: size, onTap: () => AddonAudioSheet.show(context)),
    );
  }
}
