// Suara bahasa Inggris untuk engine addon (flutter_tts): memilih suara paling
// natural di perangkat (Neural/Natural/Enhanced/Google/Siri) dan kecepatan
// yang benar per platform (web 1.0 = normal; Android/iOS 0.5 = normal).
//
// Andal saat dipanggil beruntun (game cepat):
//  • Setiap panggilan mendapat nomor giliran; panggilan lama yang tertinggal
//    tidak akan menyela panggilan baru.
//  • Setelah stop() ada jeda pendek — banyak browser/HP mengabaikan speak()
//    yang datang terlalu cepat sesudah stop().
//  • Pengaman: bila suara tidak mulai dalam ~1 detik, diputar ulang sekali.
//  • speak(text, queue: true) → menunggu kalimat yang sedang diucapkan selesai
//    (dipakai untuk "Find the …" setelah pujian "Yes! apple!").

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../services/addon_audio.dart';

class AddonEnglishVoice {
  AddonEnglishVoice._();
  static final AddonEnglishVoice instance = AddonEnglishVoice._();

  final FlutterTts _tts = FlutterTts();
  bool slow = false;
  String accent = 'en-US';
  final ValueNotifier<bool> speaking = ValueNotifier<bool>(false);

  Future<void>? _initF;
  Future<void>? _voiceF;
  String? _voiceFor;
  double? _rate;
  bool _pitchSet = false;

  int _gen = 0; // nomor giliran panggilan terbaru
  int _epoch = 0; // naik setiap ada panggilan yang memotong / stop()
  bool _active = false; // mesin TTS sedang (atau baru saja) berbicara
  Future<void>? _current; // panggilan terakhir (untuk mode antre)
  Completer<void>? _started;
  bool _startEventsWork = false; // platform ini mengirim event "mulai"?

  static int _score(String name, String locale) {
    final String n = name.toLowerCase(), l = locale.toLowerCase().replaceAll('_', '-');
    if (!l.startsWith('en')) return -1;
    int s = l.startsWith('en-us') || l.startsWith('en-gb') ? 20 : 0;
    const Map<String, int> good = {'natural': 70, 'neural': 65, 'premium': 60, 'enhanced': 55, 'wavenet': 60, 'siri': 45, 'google': 35, 'online': 25, 'samantha': 18, 'aria': 20, 'jenny': 20};
    good.forEach((k, v) {
      if (n.contains(k)) s += v;
    });
    for (final String bad in const ['compact', 'espeak', 'novelty', 'whisper', 'zarvox', 'bells', 'bubbles', 'jester', 'organ']) {
      if (n.contains(bad)) s -= 80;
    }
    return s;
  }

  // -------------------------------------------------------------- persiapan (sekali)
  Future<void> _init() => _initF ??= _doInit();

  Future<void> _doInit() async {
    try {
      await _tts.awaitSpeakCompletion(true);
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [IosTextToSpeechAudioCategoryOptions.mixWithOthers, IosTextToSpeechAudioCategoryOptions.defaultToSpeaker]);
      }
      _tts.setStartHandler(() {
        _startEventsWork = true;
        speaking.value = true;
        final Completer<void>? c = _started;
        if (c != null && !c.isCompleted) c.complete();
      });
      _tts.setCompletionHandler(() => speaking.value = false);
      _tts.setCancelHandler(() => speaking.value = false);
      _tts.setErrorHandler((_) => speaking.value = false);
    } catch (e) {
      debugPrint('TTS init: $e');
    }
  }

  // -------------------------------------------------------------- suara (sekali per logat)
  Future<void> _pickVoice() {
    if (_voiceFor == accent && _voiceF != null) return _voiceF!;
    _voiceFor = accent;
    return _voiceF = _doPickVoice(accent);
  }

  Future<void> _doPickVoice(String acc) async {
    try {
      await _tts.setLanguage(acc);
      final dynamic raw = await _tts.getVoices;
      if (raw is! List) return;
      Map<String, String>? best;
      int bestScore = -1;
      for (final dynamic v in raw) {
        if (v is! Map) continue;
        final String name = '${v['name'] ?? ''}', loc = '${v['locale'] ?? v['language'] ?? ''}';
        int s = _score(name, loc);
        if (loc.toLowerCase().replaceAll('_', '-').startsWith(acc.toLowerCase())) s += 30;
        if (s > bestScore) {
          bestScore = s;
          best = {'name': name, 'locale': loc};
        }
      }
      if (best != null) await _tts.setVoice(best);
    } catch (e) {
      debugPrint('TTS voice: $e');
    }
  }

  Future<void> _applyRate() async {
    final double f = slow ? 0.72 : 1.0;
    final double r = kIsWeb ? 0.95 * f : 0.5 * f;
    if (_rate != r) {
      _rate = r;
      await _tts.setSpeechRate(r);
    }
    if (!_pitchSet) {
      _pitchSet = true;
      await _tts.setPitch(1.0);
    }
  }

  // -------------------------------------------------------------- bicara
  /// Ucapkan [text]. Default memotong kalimat yang sedang diucapkan.
  /// [queue] = true → tunggu kalimat sebelumnya selesai dulu (tidak memotong).
  Future<void> speak(String text, {bool queue = false}) {
    final String t = text.trim();
    if (t.isEmpty || !AddonAudio.instance.voiceOn) return Future<void>.value(); // dibisukan di pengaturan suara
    final Future<void>? prev = _current;
    final Future<void> f;
    if (queue && prev != null) {
      // tidak membatalkan apa pun; batal sendiri bila ada panggilan "potong" setelahnya
      final int ep = _epoch;
      f = prev.timeout(const Duration(seconds: 6), onTimeout: () {}).catchError((Object _) {}).then<void>((_) {
        if (ep != _epoch) return Future<void>.value();
        return _say(t, ++_gen, interrupt: false);
      });
    } else {
      _epoch++;
      f = _say(t, ++_gen, interrupt: true);
    }
    _current = f;
    return f;
  }

  Future<void> _say(String text, int my, {required bool interrupt}) async {
    try {
      await _init();
      if (my != _gen) return;
      if (_active && interrupt) {
        await _tts.stop();
        _active = false;
        // jeda kecil: speak() tepat setelah stop() sering diabaikan
        await Future<void>.delayed(Duration(milliseconds: kIsWeb ? 90 : 45));
      }
      await _pickVoice();
      await _applyRate();
      if (my != _gen) return; // sudah ada panggilan yang lebih baru

      final Duration limit = Duration(milliseconds: 2500 + text.length * 120);
      _active = true;
      bool ok = await _speakOnce(text, limit);
      // Pengaman: platform mengirim event mulai, tapi kali ini tidak mulai → ulangi sekali.
      if (!ok && my == _gen) {
        await _tts.stop();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        if (my == _gen) ok = await _speakOnce(text, limit);
      }
    } catch (e) {
      debugPrint('TTS speak: $e');
    } finally {
      if (my == _gen) {
        _active = false;
        speaking.value = false;
      }
    }
  }

  /// true bila ucapan terdengar (atau tak bisa dipastikan); false bila jelas tidak mulai.
  Future<bool> _speakOnce(String text, Duration limit) async {
    final Completer<void> started = Completer<void>();
    _started = started;
    final Future<dynamic> run = _tts.speak(text);
    if (_startEventsWork) {
      final bool began = await Future.any<bool>([
        started.future.then((_) => true),
        run.then((_) => true, onError: (Object _) => false),
        Future<bool>.delayed(const Duration(milliseconds: 1100), () => false),
      ]);
      if (!began) return false;
    }
    await run.timeout(limit, onTimeout: () => null);
    return true;
  }

  Future<void> stop() async {
    _gen++; // batalkan panggilan yang masih menunggu
    _epoch++;
    _current = null;
    try {
      await _tts.stop();
    } catch (_) {}
    _active = false;
    speaking.value = false;
  }
}
