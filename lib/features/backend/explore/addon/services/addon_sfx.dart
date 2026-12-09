// ============================================================================
// EFEK SUARA ADDON — disintesis saat jalan (tanpa file aset), diputar lewat
// just_audio. Mengikuti AddonAudio (saklar & volume efek suara).
//
//   AddonSfx.instance.play('good');
//
// Suara: step, jump, land, swish, coin, pick, good, bad, hit, chest, open,
//        click, whoosh, sparkle.
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../engines/labs/wb/modules/whiteboard/widgets/english_audio_file_stub.dart' if (dart.library.io) '../engines/labs/wb/modules/whiteboard/widgets/english_audio_file_io.dart';
import 'addon_audio.dart';

class AddonSfx {
  AddonSfx._();
  static final AddonSfx instance = AddonSfx._();

  static const int _sr = 22050;

  /// Suara → (volume relatif, jumlah pemutar paralel).
  static const Map<String, (double, int)> _spec = {
    'step': (0.32, 3),
    'jump': (0.52, 2),
    'land': (0.48, 2),
    'swish': (0.45, 2),
    'coin': (0.42, 3),
    'pick': (0.55, 2),
    'good': (0.6, 2),
    'bad': (0.55, 2),
    'hit': (0.65, 1),
    'stomp': (0.58, 2),
    'bump': (0.5, 2),
    'shoot': (0.42, 3),
    'chest': (0.6, 1),
    'open': (0.55, 1),
    'click': (0.35, 2),
    'whoosh': (0.45, 1),
    'sparkle': (0.45, 1),
  };

  final Map<String, List<AudioPlayer>> _players = <String, List<AudioPlayer>>{};
  final Map<String, int> _next = <String, int>{};
  Future<void>? _ready;
  final Map<String, DateTime> _last = <String, DateTime>{};

  /// Siapkan semua suara (aman dipanggil berkali-kali; dipanggil otomatis).
  Future<void> warmUp() => _ready ??= _init();

  Future<void> _init() async {
    for (final MapEntry<String, (double, int)> e in _spec.entries) {
      try {
        final Uint8List wav = _wav(_synth(e.key));
        final String? path = kIsWeb ? null : await enTempAudioFile('sfx_${e.key}.wav', wav);
        final List<AudioPlayer> list = <AudioPlayer>[];
        for (int i = 0; i < e.value.$2; i++) {
          final AudioPlayer p = AudioPlayer();
          if (path != null) {
            await p.setFilePath(path);
          } else {
            await p.setUrl('data:audio/wav;base64,${base64Encode(wav)}');
          }
          list.add(p);
        }
        _players[e.key] = list;
      } catch (err) {
        debugPrint('[AddonSfx] "${e.key}" gagal disiapkan: $err');
      }
    }
  }

  /// Putar efek [name]. [gain] 0..1 dikali volume efek global.
  void play(String name, {double gain = 1, double minGapMs = 30}) {
    final AddonAudio a = AddonAudio.instance;
    if (!a.sfxOn) return;
    final DateTime now = DateTime.now();
    final DateTime? prev = _last[name];
    if (prev != null && now.difference(prev).inMilliseconds < minGapMs) return;
    _last[name] = now;
    final List<AudioPlayer>? list = _players[name];
    if (list == null || list.isEmpty) {
      final Future<void> r = warmUp();
      unawaited(r.then((_) {
        final List<AudioPlayer>? loaded = _players[name];
        if (loaded != null && loaded.isNotEmpty && a.sfxOn) {
          _trigger(loaded, name, gain, a);
        }
      }));
      return;
    }
    _trigger(list, name, gain, a);
  }

  void _trigger(List<AudioPlayer> list, String name, double gain, AddonAudio a) {
    final int i = (_next[name] ?? 0) % list.length;
    _next[name] = i + 1;
    final AudioPlayer p = list[i];
    final double vol = ((_spec[name]?.$1 ?? 0.5) * gain * a.sfxVolume.value).clamp(0.0, 1.0);
    unawaited(() async {
      try {
        if (p.playing) await p.pause();
        await p.setVolume(vol);
        await p.seek(Duration.zero);
        await p.play();
      } catch (_) {}
    }());
  }

  // ------------------------------------------------------------------ sintesis
  static Float64List _buf(double sec) => Float64List((sec * _sr).round());

  static double _env(double t, double attack, double decay) => t < attack ? t / attack : math.exp(-(t - attack) * decay);

  static Float64List _synth(String name) {
    final math.Random r = math.Random(name.hashCode);
    double noise() => r.nextDouble() * 2 - 1;
    switch (name) {
      case 'step':
        {
          final Float64List b = _buf(0.09);
          double lp = 0;
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            lp += (noise() - lp) * 0.18; // derap lembut (derau disaring)
            b[i] = (lp * 1.6 + math.sin(2 * math.pi * 95 * t) * 0.5) * _env(t, 0.004, 38);
          }
          return b;
        }
      case 'jump':
        {
          final Float64List b = _buf(0.2);
          double ph = 0;
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            ph += 2 * math.pi * (260 + 620 * (t / 0.2)) / _sr;
            b[i] = (math.sin(ph) * 0.7 + noise() * 0.08) * _env(t, 0.01, 12);
          }
          return b;
        }
      case 'land':
        {
          final Float64List b = _buf(0.16);
          double lp = 0;
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            lp += (noise() - lp) * 0.08;
            b[i] = (math.sin(2 * math.pi * (80 - 30 * t / 0.16) * t) * 0.9 + lp) * _env(t, 0.003, 22);
          }
          return b;
        }
      case 'swish':
      case 'whoosh':
        {
          final double len = name == 'swish' ? 0.18 : 0.38;
          final Float64List b = _buf(len);
          double lp = 0, hp = 0;
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            final double cut = 0.04 + 0.25 * math.sin(math.pi * t / len);
            lp += (noise() - lp) * cut;
            hp = lp - hp * 0.2;
            b[i] = hp * math.sin(math.pi * t / len) * 0.9;
          }
          return b;
        }
      case 'coin':
        return _tones([(1320.0, 0.06), (1760.0, 0.16)], shape: 0.35);
      case 'pick':
        return _tones([(660.0, 0.05), (990.0, 0.05), (1320.0, 0.14)], shape: 0.2);
      case 'good':
        return _tones([(523.25, 0.08), (659.25, 0.08), (783.99, 0.08), (1046.5, 0.28)], shape: 0.15);
      case 'bad':
        {
          final Float64List b = _buf(0.34);
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            final double f = t < 0.15 ? 311 : 233;
            final double s = math.sin(2 * math.pi * f * t) + 0.35 * math.sin(2 * math.pi * f * 2.01 * t);
            b[i] = s * 0.55 * _env(t < 0.15 ? t : t - 0.15, 0.006, 9);
          }
          return b;
        }
      case 'hit':
        {
          final Float64List b = _buf(0.26);
          double lp = 0;
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            lp += (noise() - lp) * 0.25;
            b[i] = (math.sin(2 * math.pi * (120 - 60 * t / 0.26) * t) * 0.9 + lp * 0.7) * _env(t, 0.002, 14);
          }
          return b;
        }
      case 'chest':
      case 'sparkle':
        {
          final List<double> notes = name == 'chest' ? const [523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0] : const [1568.0, 2093.0, 2637.0];
          final double len = name == 'chest' ? 0.9 : 0.45;
          final Float64List b = _buf(len);
          for (int k = 0; k < notes.length; k++) {
            final int start = (k * 0.07 * _sr).round();
            for (int i = start; i < b.length; i++) {
              final double t = (i - start) / _sr;
              b[i] += math.sin(2 * math.pi * notes[k] * t) * 0.32 * _env(t, 0.004, 6);
            }
          }
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            b[i] += noise() * 0.03 * _env(t, 0.02, 5) * (math.sin(t * 90).abs()); // kilau
          }
          return b;
        }
      case 'open':
        {
          final Float64List b = _buf(0.55);
          double lp = 0;
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            lp += (noise() - lp) * 0.05;
            final double f = 140 + 90 * t;
            b[i] = (math.sin(2 * math.pi * f * t) * 0.35 + lp * 0.9) * _env(t, 0.05, 4.5);
          }
          return b;
        }
      case 'stomp':
        {
          final Float64List b = _buf(0.16);
          double lp = 0, ph = 0;
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            lp += (noise() - lp) * 0.25;
            final double f = t < 0.055 ? (420 - 270 * (t / 0.055)) : (230 + 380 * ((t - 0.055) / 0.105));
            ph += 2 * math.pi * f / _sr;
            b[i] = (math.sin(ph) * 0.8 + (t < 0.055 ? lp * 0.35 : 0)) * _env(t, 0.003, 18);
          }
          return b;
        }
      case 'bump':
        {
          final Float64List b = _buf(0.11);
          double ph = 0;
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            ph += 2 * math.pi * (185 - 95 * (t / 0.11)) / _sr;
            b[i] = (math.sin(ph) * 0.85 + math.sin(ph * 2.0) * 0.25) * _env(t, 0.002, 28);
          }
          return b;
        }
      case 'shoot':
        {
          final Float64List b = _buf(0.10);
          double ph = 0;
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            ph += 2 * math.pi * (880 - 560 * (t / 0.10)) / _sr;
            b[i] = math.sin(ph) * 0.7 * _env(t, 0.002, 26);
          }
          return b;
        }
      default: // click
        {
          final Float64List b = _buf(0.03);
          for (int i = 0; i < b.length; i++) {
            final double t = i / _sr;
            b[i] = math.sin(2 * math.pi * 2200 * t) * _env(t, 0.001, 160);
          }
          return b;
        }
    }
  }

  /// Nada berurutan lembut (campuran sinus + sedikit kotak).
  static Float64List _tones(List<(double, double)> notes, {double shape = 0.2}) {
    final double len = notes.fold(0.0, (s, n) => s + n.$2) + 0.05;
    final Float64List b = _buf(len);
    double start = 0;
    for (final (double, double) n in notes) {
      final int s0 = (start * _sr).round();
      for (int i = s0; i < b.length; i++) {
        final double t = (i - s0) / _sr;
        final double ph = 2 * math.pi * n.$1 * t;
        final double w = math.sin(ph) * (1 - shape) + (math.sin(ph) >= 0 ? 1 : -1) * shape * 0.5;
        b[i] += w * 0.5 * _env(t, 0.004, 1 / math.max(0.04, n.$2) * 2.2);
      }
      start += n.$2;
    }
    return b;
  }

  static Uint8List _wav(Float64List s) {
    double peak = 0;
    for (final double v in s) {
      peak = math.max(peak, v.abs());
    }
    final double norm = peak > 0 ? 0.92 / peak : 1;
    final int n = s.length;
    final ByteData d = ByteData(44 + n * 2);
    void str(int o, String t) {
      for (int i = 0; i < t.length; i++) {
        d.setUint8(o + i, t.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    d.setUint32(4, 36 + n * 2, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    d.setUint32(16, 16, Endian.little);
    d.setUint16(20, 1, Endian.little);
    d.setUint16(22, 1, Endian.little);
    d.setUint32(24, _sr, Endian.little);
    d.setUint32(28, _sr * 2, Endian.little);
    d.setUint16(32, 2, Endian.little);
    d.setUint16(34, 16, Endian.little);
    str(36, 'data');
    d.setUint32(40, n * 2, Endian.little);
    for (int i = 0; i < n; i++) {
      // fade-out 3 ms di ujung agar tidak "klik"
      final double fade = i > n - 66 ? (n - i) / 66 : 1;
      d.setInt16(44 + i * 2, (s[i] * norm * fade * 32767).round().clamp(-32768, 32767), Endian.little);
    }
    return d.buffer.asUint8List();
  }
}
