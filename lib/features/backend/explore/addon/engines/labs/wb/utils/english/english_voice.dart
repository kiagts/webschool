// ============================================================================
// LAB BAHASA INGGRIS — SUARA (text-to-speech & pengenalan ucapan)
// Paket: flutter_tts (bacakan) dan speech_to_text (dengarkan ucapan siswa).
// ----------------------------------------------------------------------------
// Agar suara se-natural mungkin:
//  • otomatis memilih suara terbaik di perangkat (Neural/Natural/Enhanced/
//    Premium/Google/Siri) untuk aksen US atau UK — bisa diganti manual;
//  • kecepatan disesuaikan per platform (web 1,0 = normal; Android/iOS 0,5 = normal);
//  • teks panjang dibacakan per kalimat (jeda alami, tidak terpotong di Chrome);
//  • iOS: tetap bersuara walau tombol senyap aktif.
// Semua pemanggilan dibungkus try/catch: bila perangkat tidak mendukung,
// lab tetap berjalan.
// ============================================================================

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class EnVoiceInfo {
  final String name, locale;
  final int score;
  const EnVoiceInfo(this.name, this.locale, this.score);
  bool get natural => score >= 60;
}

class EnglishVoice {
  EnglishVoice._();
  static final EnglishVoice instance = EnglishVoice._();

  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();
  bool _ttsReady = false;
  bool? _sttReady;
  String _accent = 'en-US'; // en-US / en-GB
  bool slow = false;
  double pitch = 1.0;

  /// Nama suara yang dipilih pengguna (null = otomatis terbaik).
  String? preferredVoice;
  List<EnVoiceInfo> voices = <EnVoiceInfo>[];
  EnVoiceInfo? _active;

  /// Kata yang sedang dibacakan (untuk sorotan "karaoke"): [start, end) dalam teks penuh.
  final ValueNotifier<List<int>?> wordRange = ValueNotifier<List<int>?>(null);
  final ValueNotifier<bool> speaking = ValueNotifier<bool>(false);
  final ValueNotifier<bool> listening = ValueNotifier<bool>(false);
  Completer<void>? _done;
  int _session = 0;
  int _chunkBase = 0;

  String get accent => _accent;
  set accent(String a) {
    _accent = a;
    _active = null; // pilih ulang suara terbaik untuk aksen baru
  }

  /// Nilai lama (0..1) tetap didukung: < 0,4 berarti pelan.
  double get rate => slow ? 0.3 : 0.45;
  set rate(double v) => slow = v < 0.4;

  String get voiceLabel => _active == null ? 'Otomatis' : _active!.name;

  double _platformRate({double? speed}) {
    final double factor = speed != null ? (speed / 0.45) : (slow ? 0.72 : 1.0);
    // web: 1,0 = normal; Android & iOS (flutter_tts): 0,5 = normal
    return kIsWeb ? (0.95 * factor).clamp(0.3, 2.0).toDouble() : (0.5 * factor).clamp(0.15, 1.0).toDouble();
  }

  static int _score(String name, String locale, String want) {
    final String n = name.toLowerCase();
    final String l = locale.toLowerCase().replaceAll('_', '-');
    if (!l.startsWith('en')) return -1;
    int s = 0;
    if (l == want.toLowerCase()) s += 40;
    for (final MapEntry<String, int> k in const {
      'natural': 70, 'neural': 65, 'enhanced': 55, 'premium': 60, 'wavenet': 60, 'studio': 55, 'siri': 45,
      'google': 35, 'online': 25, 'aria': 20, 'jenny': 20, 'guy': 15, 'samantha': 18, 'daniel': 15, 'serena': 15, 'karen': 10, 'moira': 8,
    }.entries) {
      if (n.contains(k.key)) s += k.value;
    }
    for (final String bad in const ['compact', 'espeak', 'robot', 'novelty', 'whisper', 'bad news', 'bells', 'boing', 'bubbles', 'cellos', 'zarvox', 'trinoids', 'jester', 'organ', 'superstar']) {
      if (n.contains(bad)) s -= 80;
    }
    return s;
  }

  Future<void> _initTts() async {
    if (_ttsReady) return;
    _ttsReady = true;
    try {
      await _tts.awaitSpeakCompletion(true);
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [IosTextToSpeechAudioCategoryOptions.mixWithOthers, IosTextToSpeechAudioCategoryOptions.defaultToSpeaker]);
      }
      _tts.setStartHandler(() => speaking.value = true);
      _tts.setCompletionHandler(_finish);
      _tts.setCancelHandler(_finish);
      _tts.setErrorHandler((_) => _finish());
      _tts.setProgressHandler((String text, int start, int end, String word) => wordRange.value = <int>[_chunkBase + start, _chunkBase + end]);
    } catch (e) {
      debugPrint('EnglishVoice TTS init: $e');
    }
    await loadVoices();
  }

  /// Daftar suara bahasa Inggris di perangkat, terbaik lebih dulu.
  Future<List<EnVoiceInfo>> loadVoices() async {
    try {
      final dynamic raw = await _tts.getVoices;
      final List<EnVoiceInfo> out = <EnVoiceInfo>[];
      if (raw is List) {
        for (final dynamic v in raw) {
          if (v is! Map) continue;
          final String name = '${v['name'] ?? ''}';
          final String loc = '${v['locale'] ?? v['language'] ?? ''}';
          final int sc = _score(name, loc, _accent);
          if (sc >= 0 && name.isNotEmpty) out.add(EnVoiceInfo(name, loc, sc));
        }
      }
      out.sort((a, b) => b.score.compareTo(a.score));
      voices = out;
    } catch (e) {
      debugPrint('EnglishVoice voices: $e');
    }
    return voices;
  }

  Future<void> _applyVoice() async {
    if (_active != null && (preferredVoice == null || _active!.name == preferredVoice)) return;
    if (voices.isEmpty) await loadVoices();
    EnVoiceInfo? pick;
    if (preferredVoice != null) {
      for (final EnVoiceInfo v in voices) {
        if (v.name == preferredVoice) pick = v;
      }
    }
    if (pick == null) {
      int best = -1;
      for (final EnVoiceInfo v in voices) {
        final int s = _score(v.name, v.locale, _accent);
        if (s > best) {
          best = s;
          pick = v;
        }
      }
    }
    try {
      await _tts.setLanguage(_accent);
      if (pick != null) await _tts.setVoice(<String, String>{'name': pick.name, 'locale': pick.locale});
    } catch (e) {
      debugPrint('EnglishVoice setVoice: $e');
    }
    _active = pick;
  }

  void _finish() {
    if (_done != null && !_done!.isCompleted) _done!.complete();
  }

  /// Pecah teks menjadi kalimat (jeda alami & aman untuk teks panjang).
  static List<(int, String)> _chunks(String text) {
    final List<(int, String)> out = <(int, String)>[];
    final RegExp re = RegExp(r'[^.!?\n]+[.!?]*["”’)]*\s*');
    for (final Match m in re.allMatches(text)) {
      final String s = m.group(0)!;
      if (s.trim().isEmpty) continue;
      out.add((m.start, s));
    }
    if (out.isEmpty && text.trim().isNotEmpty) out.add((0, text));
    return out;
  }

  /// Bacakan [text] (selesai ketika suara selesai, atau segera bila TTS tidak tersedia).
  Future<void> speak(String text, {double? speed}) async {
    await _initTts();
    final int session = ++_session;
    try {
      await _tts.stop();
      await _applyVoice();
      await _tts.setSpeechRate(_platformRate(speed: speed));
      await _tts.setPitch(pitch);
      await _tts.setVolume(1.0);
      speaking.value = true;
      final List<(int, String)> parts = text.length > 160 ? _chunks(text) : <(int, String)>[(0, text)];
      for (final (int, String) part in parts) {
        if (session != _session) break;
        _chunkBase = part.$1;
        _done = Completer<void>();
        await _tts.speak(part.$2);
        // beberapa platform tidak memanggil completion handler
        await _done!.future.timeout(Duration(milliseconds: 1500 + part.$2.length * 110), onTimeout: () {});
      }
    } catch (e) {
      debugPrint('EnglishVoice speak: $e');
    } finally {
      if (session == _session) {
        speaking.value = false;
        wordRange.value = null;
      }
    }
  }

  Future<void> stop() async {
    _session++;
    try {
      await _tts.stop();
    } catch (_) {}
    _finish();
    speaking.value = false;
    wordRange.value = null;
  }

  Future<bool> get canListen async {
    if (_sttReady != null) return _sttReady!;
    try {
      _sttReady = await _stt.initialize(onStatus: (s) => listening.value = s == 'listening', onError: (_) => listening.value = false);
    } catch (e) {
      debugPrint('EnglishVoice STT init: $e');
      _sttReady = false;
    }
    return _sttReady!;
  }

  /// Dengarkan ucapan siswa (maks. [seconds] detik). Mengembalikan teks yang dikenali
  /// (atau null bila mikrofon/pengenalan ucapan tidak tersedia).
  Future<String?> listen({int seconds = 8, void Function(String partial)? onPartial}) async {
    if (!await canListen) return null;
    await stop();
    final Completer<String> out = Completer<String>();
    String last = '';
    try {
      listening.value = true;
      await _stt.listen(
        localeId: _accent.replaceAll('-', '_'),
        listenFor: Duration(seconds: seconds),
        pauseFor: const Duration(seconds: 3),
        onResult: (SpeechRecognitionResult r) {
          last = r.recognizedWords;
          onPartial?.call(last);
          if (r.finalResult && !out.isCompleted) out.complete(last);
        },
      );
      final String res = await out.future.timeout(Duration(seconds: seconds + 3), onTimeout: () => last);
      return res;
    } catch (e) {
      debugPrint('EnglishVoice listen: $e');
      return last.isEmpty ? null : last;
    } finally {
      try {
        await _stt.stop();
      } catch (_) {}
      listening.value = false;
    }
  }
}
