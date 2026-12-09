// ============================================================================
// ARCADE (Flame) — KERANGKA BERSAMA
// ----------------------------------------------------------------------------
// • Data: soal / kata / ronde tangkap → [ArcadeRound] (satu bentuk untuk semua)
// • [ArcadeGame]: dasar game Flame ringan — langkah logika tetap 30×/detik,
//   gambar datar (tanpa partikel/shader/bayangan), teks di-cache, objek
//   dipakai ulang, jeda otomatis.
// • Input datang dari Flutter (ketuk / geser / tombol arah) → koordinat
//   arena, sehingga hanya API dasar Flame yang dipakai (Game, GameWidget).
// • Skor, nyawa, waktu, soal: ValueNotifier → ditampilkan widget Flutter
//   (arcade_screen.dart) bergaya sama dengan lab.
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../services/addon_sfx.dart';
import '../../games/game_kit.dart';
import '../../labs/wb/modules/whiteboard/widgets/english_emoji.dart';
import '../../labs/wb/modules/whiteboard/widgets/english_fx.dart';

// ============================================================================
// DATA
// ============================================================================
class ArcadeOption {
  final String label;
  final String emoji;
  final String? image;
  final bool correct;
  const ArcadeOption(this.label, {this.emoji = '', this.image, this.correct = false});
  bool get hasPicture => emoji.isNotEmpty || image != null;

  /// Isi pilihan berupa teks biasa, emoji, atau path gambar paket.
  static ArcadeOption parse(String v, {bool correct = false}) {
    final String s = v.trim();
    if (s.startsWith('assets/') || s.startsWith('http')) return ArcadeOption('', image: s, correct: correct);
    if (_isEmoji(s)) return ArcadeOption('', emoji: s, correct: correct);
    return ArcadeOption(s, correct: correct);
  }

  static bool _isEmoji(String s) => s.isNotEmpty && s.runes.length <= 4 && s.runes.every((r) => r > 0x2190);
}

class ArcadeRound {
  final String prompt;

  /// Teks yang diucapkan (bahasa Inggris) — null bila tidak perlu.
  final String? speak;
  final String? image;
  final List<ArcadeOption> options;
  const ArcadeRound(this.prompt, this.options, {this.speak, this.image});
  List<ArcadeOption> get rights => options.where((o) => o.correct).toList();
  List<ArcadeOption> get wrongs => options.where((o) => !o.correct).toList();
}

class ArcadeRules {
  final double timeLimit; // detik, 0 = tanpa batas
  final int lives; // 0 = tak terbatas
  final double speed; // pengali kecepatan
  final double difficulty; // 0..1 — seberapa cepat makin sulit
  final int rounds;
  final int items; // catcher: benda per ronde
  final String mode;
  const ArcadeRules({this.timeLimit = 0, this.lives = 3, this.speed = 1, this.difficulty = 0.5, this.rounds = 10, this.items = 10, this.mode = ''});

  static const Map<String, double> _defaultTime = {'catcher': 90, 'maze': 180};

  static ArcadeRules of(String template, Map<String, dynamic> d) {
    final double sp = gDouble(d['speed'], 2);
    return ArcadeRules(
      timeLimit: gDouble(d['time_limit'] ?? d['time_limit_sec'], _defaultTime[template] ?? 0),
      lives: gInt(d['lives'], 3),
      // 1 pelan · 2 normal · 3 cepat (boleh desimal)
      speed: sp <= 3 ? (0.55 + sp * 0.225) : 1.25,
      difficulty: gDouble(d['difficulty'], 0.5).clamp(0, 1).toDouble(),
      rounds: gInt(d['rounds'], 10),
      items: gInt(d['items'], 10).clamp(4, 30),
      mode: gStr(d['mode']),
    );
  }
}

/// Mengubah data hasil resolve (lihat play_format.dart) menjadi ronde arcade.
class ArcadeData {
  static List<ArcadeRound> build(String template, Map<String, dynamic> d, ArcadeRules rules, math.Random rnd) {
    List<ArcadeRound> out;
    switch (template) {
      case 'catcher':
        out = _fromCatch(d);
      case 'balloon_pop':
        out = _fromWords(d, rules, rnd);
      default:
        final int maxOpt = template.startsWith('runner') ? 3 : 4;
        out = _fromQuestions(d, maxOpt, rnd);
    }
    if (template != 'catcher') out.shuffle(rnd);
    final int n = rules.rounds <= 0 ? out.length : math.min(rules.rounds, out.length);
    return out.take(n).toList();
  }

  static List<ArcadeRound> _fromQuestions(Map<String, dynamic> d, int maxOpt, math.Random rnd) {
    final List<ArcadeRound> out = <ArcadeRound>[];
    for (final GameQuestion q in GameQuestion.list(d['questions'])) {
      final List<String> wrong = [
        for (int i = 0; i < q.options.length; i++)
          if (i != q.answer) q.options[i],
      ]..shuffle(rnd);
      final List<ArcadeOption> opts = [
        ArcadeOption.parse(q.correctText, correct: true),
        for (final String w in wrong.take(maxOpt - 1)) ArcadeOption.parse(w),
      ]..shuffle(rnd);
      out.add(ArcadeRound(q.q, opts, image: q.image));
    }
    return out;
  }

  static List<ArcadeRound> _fromCatch(Map<String, dynamic> d) {
    final List<ArcadeRound> out = <ArcadeRound>[];
    for (final Map<String, dynamic> r in gMaps(d['rounds'])) {
      final List<ArcadeOption> opts = [
        for (final String s in gStrs(r['correct'])) ArcadeOption.parse(s, correct: true),
        for (final String s in gStrs(r['wrong'])) ArcadeOption.parse(s),
      ];
      if (opts.any((o) => o.correct) && opts.any((o) => !o.correct)) out.add(ArcadeRound(gStr(r['prompt'], 'Tangkap jawaban yang benar!'), opts));
    }
    return out;
  }

  /// Balon: "read" = arti ditulis · "listen" = kata diucapkan · "picture" =
  /// balon bergambar, kata ditulis & diucapkan · default = arti + ucapan.
  static List<ArcadeRound> _fromWords(Map<String, dynamic> d, ArcadeRules rules, math.Random rnd) {
    final List<Map<String, dynamic>> w = gMaps(d['words']).where((x) => gStr(x['word']).isNotEmpty).toList();
    if (w.length < 2) return const [];
    final String mode = rules.mode;
    final bool pictures = mode == 'picture';
    ArcadeOption opt(Map<String, dynamic> x, bool ok) => pictures ? ArcadeOption(gStr(x['word']), emoji: gStr(x['emoji']), image: gStr(x['image']).isEmpty ? null : gStr(x['image']), correct: ok) : ArcadeOption(gStr(x['word']), correct: ok);
    return [
      for (final Map<String, dynamic> x in w)
        () {
          final List<Map<String, dynamic>> others = (w.where((y) => y != x).toList()..shuffle(rnd)).take(3).toList();
          final List<ArcadeOption> opts = [opt(x, true), for (final Map<String, dynamic> o in others) opt(o, false)]..shuffle(rnd);
          final String word = gStr(x['word']);
          final String meaning = gStr(x['meaning']);
          return switch (mode) {
            'listen' => ArcadeRound('Dengarkan, lalu letuskan balon yang tepat', opts, speak: word),
            'read' => ArcadeRound(meaning.isEmpty ? word : meaning, opts),
            'picture' => ArcadeRound(word, opts, speak: word),
            _ => ArcadeRound(meaning.isEmpty ? 'Letuskan: $word' : meaning, opts, speak: word),
          };
        }(),
    ];
  }
}

// ============================================================================
// STATUS (dibaca Flutter)
// ============================================================================
enum ArcadeStatus { ready, playing, paused, over }

class ArcadeState {
  final ValueNotifier<ArcadeStatus> status = ValueNotifier<ArcadeStatus>(ArcadeStatus.ready);
  final ValueNotifier<int> score = ValueNotifier<int>(0);
  final ValueNotifier<int> total = ValueNotifier<int>(0);
  final ValueNotifier<int> lives = ValueNotifier<int>(3);
  final ValueNotifier<int> time = ValueNotifier<int>(0); // detik tersisa (dibulatkan)
  final ValueNotifier<ArcadeRound?> round = ValueNotifier<ArcadeRound?>(null);
  final ValueNotifier<int> roundNo = ValueNotifier<int>(0);

  /// Label pilihan yang perlu tampil di kartu soal (labirin: A, B, C, D).
  final ValueNotifier<List<String>> legend = ValueNotifier<List<String>>(const []);

  /// Platformer: koin terkumpul & soal blok yang sedang ditanyakan.
  final ValueNotifier<int> coins = ValueNotifier<int>(0);
  final ValueNotifier<ArcadeRound?> question = ValueNotifier<ArcadeRound?>(null);

  /// Benar berturut-turut (combo) & rekor combo satu permainan.
  final ValueNotifier<int> combo = ValueNotifier<int>(0);
  int bestCombo = 0;

  /// Denyut umpan balik terakhir (benar / salah) → kilatan & label di HUD.
  final ValueNotifier<ArcadePulse?> pulse = ValueNotifier<ArcadePulse?>(null);

  /// Game 3D: jarak tempuh (m) & sisa waktu menuju gerbang soal (1 → 0).
  final ValueNotifier<double> meter = ValueNotifier<double>(0);
  final ValueNotifier<double> clock = ValueNotifier<double>(1);

  /// Rekap jawaban (diisi template yang tahu pilihan pemain, mis. runner3d).
  final List<ArcadeAnswer> answers = <ArcadeAnswer>[];

  void dispose() {
    for (final ValueNotifier<Object?> n in [status, score, total, lives, time, round, roundNo, legend, coins, question, combo, pulse, meter, clock]) {
      n.dispose();
    }
  }
}

/// Satu kejadian benar/salah untuk HUD. [label] opsional (mis. "jawabannya Mars").
class ArcadePulse {
  ArcadePulse(this.good, [this.label = '']);
  final bool good;
  final String label;
}

/// Satu baris rekap: soal, jawaban pemain (kosong = tidak memilih), jawaban benar.
class ArcadeAnswer {
  const ArcadeAnswer(this.prompt, this.picked, this.right, this.ok);
  final String prompt;
  final String picked;
  final String right;
  final bool ok;
}

// ============================================================================
// TEKS TER-CACHE (TextPainter dibuat sekali per label)
// ============================================================================
class ArcadeText {
  final Map<String, TextPainter> _cache = <String, TextPainter>{};

  TextPainter get(String text, double maxWidth, double size, Color color, {FontWeight weight = FontWeight.w600, int maxLines = 3}) {
    final String key = '$text|${maxWidth.round()}|${size.round()}|${color.toARGB32()}|$weight|$maxLines';
    final TextPainter? hit = _cache[key];
    if (hit != null) return hit;
    if (_cache.length > 160) clear();
    double fs = size;
    TextPainter tp;
    while (true) {
      tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontSize: fs, fontWeight: weight, color: color, height: 1.15),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: maxLines,
        ellipsis: '…',
      )..layout(maxWidth: math.max(10, maxWidth));
      if (!tp.didExceedMaxLines || fs <= 10) break;
      tp.dispose();
      fs -= 1;
    }
    _cache[key] = tp;
    return tp;
  }

  /// Gambar teks di tengah [r].
  void paintIn(Canvas c, String text, Rect r, double size, Color color, {FontWeight weight = FontWeight.w600, int maxLines = 3}) {
    final TextPainter tp = get(text, r.width, size, color, weight: weight, maxLines: maxLines);
    tp.paint(c, Offset(r.center.dx - tp.width / 2, r.center.dy - tp.height / 2));
  }

  void clear() {
    for (final TextPainter t in _cache.values) {
      t.dispose();
    }
    _cache.clear();
  }
}

// ============================================================================
// GAME DASAR
// ============================================================================
abstract class ArcadeGame with Game {
  ArcadeGame({required this.allRounds, required this.rules, required this.state, required this.accent, this.sprites = const {}, this.data = const {}, int? seed}) : rnd = math.Random(seed);

  /// Data mentah game (peta platformer, dll.).
  final Map<String, dynamic> data;

  final List<ArcadeRound> allRounds;
  final ArcadeRules rules;
  final ArcadeState state;
  final Color accent;

  /// Gambar opsional dari paket: "player", "item", "background", … (sudah di-decode).
  final Map<String, ui.Image> sprites;
  final math.Random rnd;
  final ArcadeText text = ArcadeText();

  static const double step = 1 / 30; // logika 30×/detik (hemat CPU HP siswa)

  List<ArcadeRound> rounds = const [];
  int roundIx = 0;
  double elapsed = 0;
  double _acc = 0;
  double _flash = 0;
  bool _flashGood = true;

  /// Sisa langkah logika (0..1) untuk interpolasi gambar 60 fps (game 3D).
  double get lerpT => (_acc / step).clamp(0.0, 1.0);

  /// Waktu berjalan untuk animasi kecil (goyang, kedip).
  double get t => elapsed;
  bool get running => state.status.value == ArcadeStatus.playing;
  ArcadeRound? get round => roundIx < rounds.length ? rounds[roundIx] : null;
  double get gw => size.x;
  double get gh => size.y;

  /// Kecepatan naik perlahan tiap ronde (maks ×1,8).
  double get speedMul => rules.speed * (1 + rules.difficulty * roundIx * 0.06).clamp(1.0, 1.8);

  /// true = memakai loop GameWidget Flame; false = digerakkan SceneView (game 3D).
  bool get usesFlameEngine => true;

  // ------------------------------------------------------------------ siklus
  /// Mulai (atau ulangi) permainan.
  void start() {
    rounds = List<ArcadeRound>.from(allRounds);
    if (rounds.length > 1) rounds.shuffle(rnd);
    roundIx = 0;
    elapsed = 0;
    _acc = 0;
    _flash = 0;
    state
      ..score.value = 0
      ..total.value = 0
      ..lives.value = rules.lives
      ..time.value = rules.timeLimit.ceil()
      ..legend.value = const []
      ..coins.value = 0
      ..question.value = null
      ..combo.value = 0
      ..bestCombo = 0
      ..pulse.value = null
      ..meter.value = 0
      ..clock.value = 1
      ..answers.clear();
    reset();
    state.status.value = ArcadeStatus.playing;
    _enterRound();
  }

  void pause() {
    if (state.status.value != ArcadeStatus.playing) return;
    state.status.value = ArcadeStatus.paused;
    if (usesFlameEngine) pauseEngine();
  }

  void resume() {
    if (state.status.value != ArcadeStatus.paused) return;
    _acc = 0;
    state.status.value = ArcadeStatus.playing;
    if (usesFlameEngine) resumeEngine();
  }

  void end() {
    if (state.status.value == ArcadeStatus.over) return;
    state.status.value = ArcadeStatus.over;
    HapticFeedback.mediumImpact();
  }

  void _enterRound() {
    final ArcadeRound? r = round;
    if (r == null) {
      end();
      return;
    }
    state
      ..round.value = r
      ..roundNo.value = roundIx + 1;
    startRound(r);
  }

  /// Lanjut ke ronde berikutnya (atau selesai bila habis).
  void nextRound() {
    if (!running) return;
    roundIx++;
    _enterRound();
  }

  /// Jawaban / tangkapan benar.
  void hit({bool sfx = true}) {
    if (sfx) AddonSfx.instance.play('good');
    state.score.value++;
    state.combo.value++;
    state.bestCombo = math.max(state.bestCombo, state.combo.value);
    state.pulse.value = ArcadePulse(true);
    _flash = 0.35;
    _flashGood = true;
    HapticFeedback.lightImpact();
  }

  /// Salah: nyawa berkurang; habis → selesai.
  void miss() {
    AddonSfx.instance.play('bad');
    state.combo.value = 0;
    state.pulse.value = ArcadePulse(false);
    _flash = 0.45;
    _flashGood = false;
    HapticFeedback.mediumImpact();
    if (rules.lives <= 0) return;
    state.lives.value = math.max(0, state.lives.value - 1);
    if (state.lives.value == 0) end();
  }

  /// Satu kesempatan menjawab (dipakai untuk bintang: skor / total).
  void countAttempt([int n = 1]) => state.total.value += n;

  // ------------------------------------------------------------------ hook template
  /// true = waktu & logika berhenti sementara (tanpa status "jeda").
  bool get frozen => false;

  /// false = kilatan bingkai benar/salah digambar HUD Flutter (game 3D).
  bool get drawsFlash => !flashByHud;

  /// Diset layar arcade bila HUD layar penuh yang menggambar kilatan.
  bool flashByHud = false;

  void reset();
  void startRound(ArcadeRound r);
  void tick(double dt);
  void renderScene(Canvas c);

  void onTapAt(Offset p) {}
  void onDragTo(Offset p) {}

  /// Jari/mouse dilepas setelah menggeser (mis. putar kamera Jelajah 3D).
  void onDragEnd() {}
  void onSwipe(AxisDirection d) {}
  void onDirection(AxisDirection d) => onSwipe(d);

  // ------------------------------------------------------------------ Flame
  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  void update(double dt) {
    if (!running || !hasLayout) return;
    _acc += math.min(dt, 0.1);
    while (_acc >= step) {
      _acc -= step;
      if (frozen) continue; // mis. kartu soal terbuka: waktu & logika berhenti
      elapsed += step;
      if (_flash > 0) _flash -= step;
      if (rules.timeLimit > 0) {
        final int left = math.max(0, (rules.timeLimit - elapsed).ceil());
        if (left != state.time.value) state.time.value = left;
        if (left <= 0) {
          end();
          return;
        }
      }
      tick(step);
      if (!running) return;
    }
  }

  @override
  void render(Canvas canvas) {
    if (!hasLayout) return;
    final ui.Image? bg = sprites['background'];
    if (bg != null) {
      drawImageFit(canvas, bg, Offset.zero & Size(gw, gh), fit: BoxFit.cover, opacity: 0.55);
    }
    if (state.status.value == ArcadeStatus.ready) return; // arena baru digambar setelah "Mulai"
    renderScene(canvas);
    if (_flash > 0 && drawsFlash) {
      final Paint p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = (_flashGood ? EnFx.good : EnFx.bad).withOpacity((_flash * 2).clamp(0, 0.8).toDouble());
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(3, 3, gw - 6, gh - 6), const Radius.circular(16)), p);
    }
  }

  @override
  void onRemove() {
    text.clear();
    for (final ui.Image img in sprites.values) {
      img.dispose();
    }
    super.onRemove();
  }

  // ------------------------------------------------------------------ alat gambar
  static void drawImageFit(Canvas c, ui.Image img, Rect dst, {BoxFit fit = BoxFit.contain, double opacity = 1}) {
    final Size src = Size(img.width.toDouble(), img.height.toDouble());
    final FittedSizes fs = applyBoxFit(fit, src, dst.size);
    final Rect s = Alignment.center.inscribe(fs.source, Offset.zero & src);
    final Rect d = Alignment.center.inscribe(fs.destination, dst);
    c.drawImageRect(
      img,
      s,
      d,
      Paint()
        ..color = Color.fromRGBO(255, 255, 255, opacity)
        ..filterQuality = FilterQuality.low,
    );
  }

  /// Isi pilihan di dalam kotak [r]: gambar/emoji bila ada, selain itu teks.
  void paintOption(Canvas c, ArcadeOption o, Rect r, {Color? ink, double fontSize = 15}) {
    if (o.hasPicture) {
      final double s = math.min(r.width, r.height) * 0.78;
      EnPic.paint(c, o.emoji, o.image, r.center, s);
      return;
    }
    text.paintIn(c, o.label, r.deflate(6), fontSize, ink ?? EnFx.ink);
  }

  /// Gambar sprite bernama bila ada; kembalikan false bila tidak ada.
  bool paintSprite(Canvas c, String name, Rect r) {
    final ui.Image? img = sprites[name];
    if (img == null) return false;
    drawImageFit(c, img, r);
    return true;
  }

  static final Paint fill = Paint();
  static Paint fillOf(Color c) => fill..color = c;
}
