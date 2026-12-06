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
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../../../services/addon_audio.dart';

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

  /// Alasan terakhir latih ucap gagal (bahasa manusia), null bila berhasil.
  final ValueNotifier<String?> listenError = ValueNotifier<String?>(null);
  Completer<String>? _heard;
  String _heardText = '';
  String? _sttLocale;
  String? _sttLocaleFor;
  Completer<void>? _done;
  int _session = 0;
  int _chunkBase = 0;
  bool _talking = false; // ada ucapan yang sedang berjalan
  Completer<void>? _started;
  bool _startEventsWork = false; // platform ini mengirim event "mulai"?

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
        // playAndRecord (bukan playback): mikrofon tetap bisa dipakai untuk latih ucap
        // setelah aplikasi membacakan sesuatu; tetap bersuara walau tombol senyap aktif.
        await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playAndRecord, [
          IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
          IosTextToSpeechAudioCategoryOptions.allowBluetooth,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
          IosTextToSpeechAudioCategoryOptions.mixWithOthers,
        ], IosTextToSpeechAudioMode.defaultMode);
      }
      _tts.setStartHandler(() {
        _startEventsWork = true;
        speaking.value = true;
        final Completer<void>? c = _started;
        if (c != null && !c.isCompleted) c.complete();
      });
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
  /// Ketukan beruntun: hanya permintaan TERAKHIR yang dibunyikan; permintaan lama
  /// dibatalkan dengan rapi (jeda singkat setelah stop agar tidak diabaikan
  /// platform), dan bila suara ternyata tidak mulai, dicoba ulang sekali.
  Future<void> speak(String text, {double? speed}) async {
    final String t = text.trim();
    if (t.isEmpty || !AddonAudio.instance.voiceOn) return; // dibisukan di pengaturan suara
    final int session = ++_session;
    try {
      await _initTts();
      if (session != _session) return;
      if (_talking || speaking.value) {
        try {
          await _tts.stop();
        } catch (_) {}
        _finish();
        _talking = false;
        // speak() tepat setelah stop() sering diabaikan Android/Chrome
        await Future<void>.delayed(Duration(milliseconds: kIsWeb ? 110 : 70));
        if (session != _session) return;
      }
      await _applyVoice();
      await _tts.setSpeechRate(_platformRate(speed: speed));
      await _tts.setPitch(pitch);
      await _tts.setVolume(1.0);
      if (session != _session) return;
      _talking = true;
      speaking.value = true;
      final List<(int, String)> parts = t.length > 160 ? _chunks(t) : <(int, String)>[(0, t)];
      for (final (int, String) part in parts) {
        if (session != _session) break;
        _chunkBase = part.$1;
        bool ok = await _speakOnce(part.$2, session);
        if (!ok && session == _session) {
          // platform menolak / tidak mulai → ulangi sekali
          try {
            await _tts.stop();
          } catch (_) {}
          await Future<void>.delayed(const Duration(milliseconds: 220));
          if (session == _session) ok = await _speakOnce(part.$2, session);
        }
      }
    } catch (e) {
      debugPrint('EnglishVoice speak: $e');
    } finally {
      if (session == _session) {
        _talking = false;
        speaking.value = false;
        wordRange.value = null;
      }
    }
  }

  /// true bila ucapan terdengar (atau tak bisa dipastikan); false bila jelas tidak mulai.
  Future<bool> _speakOnce(String text, int session) async {
    final Completer<void> started = Completer<void>();
    _started = started;
    _done = Completer<void>();
    final Completer<void> done = _done!;
    final Future<dynamic> run = _tts.speak(text);
    if (_startEventsWork) {
      final bool began = await Future.any<bool>(<Future<bool>>[
        started.future.then((_) => true),
        done.future.then((_) => true),
        Future<bool>.delayed(const Duration(milliseconds: 1100), () => false),
      ]);
      if (!began) return false;
    }
    final Duration limit = Duration(milliseconds: 1500 + text.length * 110);
    // beberapa platform tidak memanggil completion handler → batas waktu
    await Future.any<void>(<Future<void>>[
      done.future,
      run.then((_) {}, onError: (Object _) {}),
      Future<void>.delayed(limit),
    ]);
    if (session == _session && !done.isCompleted) {
      // run selesai lebih dulu (awaitSpeakCompletion) → anggap selesai
      await done.future.timeout(const Duration(milliseconds: 50), onTimeout: () {});
    }
    return true;
  }

  Future<void> stop() async {
    _session++;
    _talking = false;
    try {
      await _tts.stop();
    } catch (_) {}
    _finish();
    speaking.value = false;
    wordRange.value = null;
  }

  /// Siapkan pengenalan ucapan. Hasil "gagal" tidak disimpan permanen: bila izin
  /// mikrofon baru diberikan, percobaan berikutnya langsung berhasil.
  Future<bool> get canListen async {
    if (_sttReady == true) return true;
    try {
      _sttReady = await _stt.initialize(onStatus: _onSttStatus, onError: _onSttError, debugLogging: kDebugMode);
    } catch (e) {
      debugPrint('EnglishVoice STT init: $e');
      _sttReady = false;
    }
    if (_sttReady != true) {
      listenError.value ??= kIsWeb
          ? 'Browser ini belum mendukung pengenalan ucapan. Pakai Google Chrome atau Microsoft Edge, dan buka aplikasi lewat https.'
          : 'Pengenalan ucapan tidak tersedia. Izinkan mikrofon untuk aplikasi ini, dan pastikan layanan pengenalan suara (mis. Google) terpasang.';
    }
    return _sttReady == true;
  }

  void _onSttStatus(String s) {
    listening.value = s == 'listening';
    // sesi selesai tanpa hasil final → kembalikan yang sudah terdengar
    if ((s == 'done' || s == 'notListening') && _heard != null && !_heard!.isCompleted) {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (_heard != null && !_heard!.isCompleted) _heard!.complete(_heardText);
      });
    }
  }

  void _onSttError(SpeechRecognitionError e) {
    listening.value = false;
    listenError.value = _errorText(e.errorMsg);
    debugPrint('EnglishVoice STT error: ${e.errorMsg} (permanent: ${e.permanent})');
    if (_heard != null && !_heard!.isCompleted) _heard!.complete(_heardText);
  }

  static String _errorText(String code) {
    final String c = code.toLowerCase();
    if (c.contains('permission') || c.contains('not-allowed') || c.contains('service-not-allowed')) {
      return 'Izin mikrofon ditolak. Buka pengaturan aplikasi/browser lalu izinkan mikrofon.';
    }
    if (c.contains('no_match') || c.contains('no-speech') || c.contains('speech_timeout')) {
      return 'Suaramu tidak terdengar jelas. Dekatkan mikrofon dan ucapkan lagi.';
    }
    if (c.contains('network') || c.contains('server')) {
      return 'Pengenalan ucapan butuh koneksi internet. Periksa jaringan lalu coba lagi.';
    }
    if (c.contains('language')) {
      return 'Bahasa Inggris belum tersedia untuk pengenalan suara di perangkat ini. Pasang bahasa English di pengaturan suara.';
    }
    if (c.contains('audio') || c.contains('capture')) {
      return 'Mikrofon tidak bisa dipakai (mungkin sedang dipakai aplikasi lain).';
    }
    if (c.contains('busy')) return 'Pengenal suara sedang sibuk. Tunggu sebentar lalu coba lagi.';
    return 'Pengenalan ucapan gagal ($code). Coba lagi.';
  }

  /// Kode bahasa pengenal suara yang benar-benar ada di perangkat (en_US / en-US …).
  Future<String> _localeId() async {
    if (_sttLocale != null && _sttLocaleFor == _accent) return _sttLocale!;
    final String want = _accent.toLowerCase().replaceAll('-', '_');
    String pick = kIsWeb ? _accent : _accent.replaceAll('-', '_');
    try {
      final List<LocaleName> ls = await _stt.locales();
      String? en;
      for (final LocaleName l in ls) {
        final String id = l.localeId.toLowerCase().replaceAll('-', '_');
        if (id == want) {
          en = l.localeId;
          break;
        }
        if (en == null && id.startsWith('en')) en = l.localeId;
      }
      if (en != null) pick = en;
    } catch (_) {}
    if (kIsWeb) pick = pick.replaceAll('_', '-');
    _sttLocaleFor = _accent;
    return _sttLocale = pick;
  }

  /// Dengarkan ucapan siswa (maks. [seconds] detik). Mengembalikan teks yang dikenali
  /// (bisa kosong bila tidak terdengar), atau null bila mikrofon/pengenalan ucapan
  /// tidak tersedia. Alasan kegagalan ada di [listenError].
  Future<String?> listen({int seconds = 8, void Function(String partial)? onPartial}) async {
    listenError.value = null;
    if (!await canListen) return null;
    await stop();
    // beri jeda agar sesi audio pembaca suara benar-benar lepas (Android/iOS)
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final Completer<String> out = Completer<String>();
    _heard = out;
    _heardText = '';
    try {
      listening.value = true;
      await _stt.listen(
        localeId: await _localeId(),
        listenFor: Duration(seconds: seconds),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
        onResult: (SpeechRecognitionResult r) {
          _heardText = r.recognizedWords;
          onPartial?.call(_heardText);
          if (r.finalResult && !out.isCompleted) out.complete(_heardText);
        },
      );
      final String res = await out.future.timeout(Duration(seconds: seconds + 3), onTimeout: () => _heardText);
      if (res.trim().isEmpty && listenError.value == null) listenError.value = _errorText('no_match');
      return res;
    } catch (e) {
      debugPrint('EnglishVoice listen: $e');
      listenError.value ??= _errorText('$e');
      return _heardText.isEmpty ? null : _heardText;
    } finally {
      _heard = null;
      try {
        await _stt.stop();
      } catch (_) {}
      listening.value = false;
    }
  }
}
