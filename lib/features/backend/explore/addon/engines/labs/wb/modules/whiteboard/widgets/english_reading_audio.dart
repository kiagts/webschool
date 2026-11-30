// ============================================================================
// LAB BAHASA INGGRIS — AUDIO READING
// Rekaman MP3 dari Storage `lab_assets/english/reading/<id>.mp3` (disimpan di
// perangkat setelah diunduh). Bila tidak ada / gagal → suara perangkat (TTS).
// Sorotan kata untuk MP3 diperkirakan dari posisi putar (bobot panjang kata
// + jeda tanda baca), atau persis dari berkas waktu `<id>.json` bila ada
// ({"words":[[awal_huruf, akhir_huruf, awal_ms, akhir_ms], …]}).
// Butuh paket `just_audio` di pubspec.yaml.
// Android/iOS: diputar dari berkas sementara · web: dari data URL.
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../../../lab_assets.dart';
import '../../../utils/english/english_lab_data.dart';
import '../../../utils/english/english_voice.dart';
import 'english_audio_file_stub.dart' if (dart.library.io) 'english_audio_file_io.dart';

enum EnReadState { idle, loading, playing, paused }

class EnReadAudio {
  EnReadAudio._() {
    EnglishVoice.instance.wordRange.addListener(_mirrorTts);
  }
  static final EnReadAudio instance = EnReadAudio._();

  final ValueNotifier<EnReadState> state = ValueNotifier<EnReadState>(EnReadState.idle);
  final ValueNotifier<bool> recorded = ValueNotifier<bool>(false); // true = MP3
  final ValueNotifier<double> progress = ValueNotifier<double>(0);
  final ValueNotifier<List<int>?> range = ValueNotifier<List<int>?>(null);
  final ValueNotifier<String?> textId = ValueNotifier<String?>(null);

  final Set<String> _missing = <String>{};
  AudioPlayer? _player;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;
  List<_W> _words = const <_W>[];
  List<List<int>>? _timed; // [awal_huruf, akhir_huruf, awal_ms, akhir_ms]
  double _total = 1;
  int _session = 0;
  bool _tts = false;

  static String relOf(String id) => 'english/reading/$id.mp3';
  static String timingOf(String id) => 'english/reading/$id.json';

  void _mirrorTts() {
    if (_tts) range.value = EnglishVoice.instance.wordRange.value;
  }

  Future<void> toggle(EnText tx) async {
    if (textId.value == tx.id) {
      switch (state.value) {
        case EnReadState.playing:
          return _tts ? stop() : pause();
        case EnReadState.paused:
          return resume();
        case EnReadState.loading:
          return stop();
        case EnReadState.idle:
          break;
      }
    }
    return play(tx);
  }

  Future<void> play(EnText tx) async {
    await stop();
    final int s = ++_session;
    textId.value = tx.id;
    state.value = EnReadState.loading;
    Uint8List? bytes;
    // berkas waktu diambil bersamaan dengan MP3 (tidak menambah waktu tunggu)
    final Future<List<List<int>>?> timing = _missing.contains(tx.id) ? Future<List<List<int>>?>.value(null) : _loadTiming(tx);
    if (!_missing.contains(tx.id)) {
      try {
        bytes = await LabAssets.get(relOf(tx.id));
      } catch (_) {}
      if (bytes == null) _missing.add(tx.id);
    }
    if (s != _session) return;
    if (bytes != null && await _playMp3(tx, bytes, s, timing)) return;
    if (s != _session) return;
    // cadangan: suara perangkat
    _tts = true;
    recorded.value = false;
    state.value = EnReadState.playing;
    await EnglishVoice.instance.speak(tx.fullText);
    if (s == _session) {
      _tts = false;
      state.value = EnReadState.idle;
      range.value = null;
    }
  }

  Future<bool> _playMp3(EnText tx, Uint8List bytes, int s, Future<List<List<int>>?> timing) async {
    try {
      final AudioPlayer p = AudioPlayer();
      _player = p;
      final String? path = kIsWeb ? null : await enTempAudioFile('${tx.id}.mp3', bytes);
      if (path != null) {
        await p.setFilePath(path);
      } else {
        await p.setUrl('data:audio/mpeg;base64,${base64Encode(bytes)}');
      }
      if (s != _session) return true;
      await p.setSpeed(EnglishVoice.instance.slow ? 0.8 : 1.0);
      _prepareWords(tx.fullText);
      _timed = await timing;
      if (s != _session) return true;
      recorded.value = true;
      _posSub = p.positionStream.listen((Duration pos) {
        final Duration? d = p.duration;
        if (d == null || d.inMilliseconds <= 0) return;
        final double f = (pos.inMilliseconds / d.inMilliseconds).clamp(0.0, 1.0);
        progress.value = f;
        range.value = _timed != null ? _timedAt(pos.inMilliseconds) : _rangeAt(f);
      });
      _stateSub = p.playerStateStream.listen((PlayerState st) {
        if (st.processingState == ProcessingState.completed) {
          stop();
        } else if (state.value != EnReadState.loading || st.playing) {
          state.value = st.playing ? EnReadState.playing : EnReadState.paused;
        }
      });
      state.value = EnReadState.playing;
      unawaited(p.play());
      return true;
    } catch (e) {
      debugPrint('[EnReadAudio] MP3 gagal diputar: $e');
      await _disposePlayer();
      return false;
    }
  }

  Future<void> pause() async => _player?.pause();
  Future<void> resume() async {
    final AudioPlayer? p = _player;
    if (p == null) return;
    state.value = EnReadState.playing;
    unawaited(p.play());
  }

  Future<void> seekFraction(double f) async {
    final AudioPlayer? p = _player;
    final Duration? d = p?.duration;
    if (p == null || d == null) return;
    await p.seek(Duration(milliseconds: (d.inMilliseconds * f.clamp(0.0, 1.0)).round()));
  }

  Future<void> stop() async {
    _session++;
    _timed = null;
    if (_tts) {
      _tts = false;
      await EnglishVoice.instance.stop();
    }
    await _disposePlayer();
    state.value = EnReadState.idle;
    progress.value = 0;
    range.value = null;
  }

  Future<void> _disposePlayer() async {
    await _posSub?.cancel();
    await _stateSub?.cancel();
    _posSub = null;
    _stateSub = null;
    final AudioPlayer? p = _player;
    _player = null;
    if (p != null) {
      try {
        await p.stop();
        await p.dispose();
      } catch (_) {}
    }
  }

  // ------------------------------------------------------------------ waktu persis
  Future<List<List<int>>?> _loadTiming(EnText tx) async {
    try {
      final Uint8List? b = await LabAssets.get(timingOf(tx.id));
      if (b == null) return null;
      final Object? j = jsonDecode(utf8.decode(b));
      if (j is! Map || j['words'] is! List) return null;
      final List<List<int>> w = <List<int>>[
        for (final Object? e in j['words'] as List)
          if (e is List && e.length >= 4) <int>[for (final Object? x in e.take(4)) (x as num).toInt()],
      ];
      // berkas waktu harus cocok dengan teks yang tampil sekarang
      final String t = tx.fullText;
      if (w.isEmpty || w.any((e) => e[0] < 0 || e[1] > t.length || e[0] >= e[1])) return null;
      return w;
    } catch (e) {
      debugPrint('[EnReadAudio] berkas waktu ${tx.id} tidak dipakai: $e');
      return null;
    }
  }

  List<int>? _timedAt(int ms) {
    final List<List<int>> w = _timed!;
    if (ms < w.first[2]) return null;
    int lo = 0, hi = w.length - 1;
    while (lo < hi) {
      final int mid = (lo + hi + 1) >> 1;
      if (w[mid][2] <= ms) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return <int>[w[lo][0], w[lo][1]];
  }

  // ------------------------------------------------------------------ perkiraan sorotan
  void _prepareWords(String text) {
    final List<_W> l = <_W>[];
    double acc = 0;
    for (final Match m in RegExp(r"[A-Za-z0-9’'-]+").allMatches(text)) {
      final String after = m.end < text.length ? text[m.end] : '';
      double w = m.end - m.start + 2.0;
      if ('.!?'.contains(after) && after.isNotEmpty) w += 7;
      if (',;:'.contains(after) && after.isNotEmpty) w += 3;
      if (text.indexOf('\n', m.end) == m.end + 1 || text.indexOf('\n', m.end) == m.end + 2) w += 8;
      l.add(_W(m.start, m.end, acc));
      acc += w;
    }
    _words = l;
    _total = acc <= 0 ? 1 : acc;
  }

  List<int>? _rangeAt(double f) {
    if (_words.isEmpty) return null;
    final double t = f * _total;
    int lo = 0, hi = _words.length - 1;
    while (lo < hi) {
      final int mid = (lo + hi + 1) >> 1;
      if (_words[mid].at <= t) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    final _W w = _words[lo];
    return <int>[w.start, w.end];
  }
}

class _W {
  final int start, end;
  final double at;
  const _W(this.start, this.end, this.at);
}
