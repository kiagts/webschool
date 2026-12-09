// ============================================================================
// GAME EDUKASI — PERANGKAT BERSAMA
// Model data (soal, kata), kontrak game, tampilan gambar dari paket, jam
// hitung mundur, HUD, kartu soal pilihan ganda, layar mulai & hasil.
// Semua game memakai widget Flutter biasa (tanpa game engine) agar ringan.
// ============================================================================

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';

import '../../services/addon_sfx.dart';

// ----------------------------------------------------------------------------
// PEMBACA JSON AMAN
// ----------------------------------------------------------------------------
String gStr(dynamic v, [String d = '']) => v == null ? d : '$v'.trim();
int gInt(dynamic v, int d) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;
double gDouble(dynamic v, double d) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? d;
bool gBool(dynamic v, bool d) => v is bool ? v : (v == null ? d : '$v' == 'true');
List<Map<String, dynamic>> gMaps(dynamic v) => [
  for (final dynamic x in (v is List ? v : const []))
    if (x is Map) x.cast<String, dynamic>(),
];
List<String> gStrs(dynamic v) => [
  for (final dynamic x in (v is List ? v : const []))
    if (x != null && '$x'.trim().isNotEmpty) '$x'.trim(),
];

// ----------------------------------------------------------------------------
// MODEL
// ----------------------------------------------------------------------------
class GameQuestion {
  final String q, explanation;
  final String? image;
  final List<String> options;
  final int answer;
  const GameQuestion({required this.q, required this.options, required this.answer, this.explanation = '', this.image});

  static GameQuestion? fromJson(Map<String, dynamic> j) {
    final List<String> opts = gStrs(j['options']);
    if (gStr(j['q']).isEmpty || opts.length < 2) return null;
    int a = j['answer'] is num ? (j['answer'] as num).toInt() : opts.indexOf(gStr(j['answer']));
    if (a < 0 || a >= opts.length) a = 0;
    final String img = gStr(j['image']);
    return GameQuestion(q: gStr(j['q']), options: opts, answer: a, explanation: gStr(j['explanation'] ?? j['explain']), image: img.isEmpty ? null : img);
  }

  static List<GameQuestion> list(dynamic v) => gMaps(v).map(GameQuestion.fromJson).whereType<GameQuestion>().toList();

  String get correctText => options[answer];
}

class GameWord {
  final String answer, clue;
  final String? image;
  final int? row, col;
  final bool? across;
  const GameWord(this.answer, this.clue, {this.image, this.row, this.col, this.across});

  static GameWord? fromJson(dynamic j) {
    if (j is String) return j.trim().isEmpty ? null : GameWord(j.trim(), '');
    if (j is! Map) return null;
    final String a = gStr(j['answer'] ?? j['word']);
    if (a.isEmpty) return null;
    final String img = gStr(j['image']);
    final String dir = gStr(j['dir']).toLowerCase();
    return GameWord(a, gStr(j['clue'] ?? j['hint']), image: img.isEmpty ? null : img, row: j['row'] is num ? (j['row'] as num).toInt() : null, col: j['col'] is num ? (j['col'] as num).toInt() : null, across: dir.isEmpty ? null : (dir == 'across' || dir == 'mendatar' || dir == 'h'));
  }

  static List<GameWord> list(dynamic v) => (v is List ? v : const <dynamic>[]).map(GameWord.fromJson).whereType<GameWord>().toList();

  /// Huruf besar tanpa spasi/tanda baca.
  String get letters => answer.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
}

class GameOutcome {
  final int score, total;
  final String note;
  const GameOutcome(this.score, this.total, {this.note = ''});
  double get ratio => total <= 0 ? 0 : (score / total).clamp(0, 1).toDouble();
  int get stars => starsFor(score, total);
  static int starsFor(int score, int total) {
    if (total <= 0) return 0;
    final double r = score / total;
    return r >= 0.9 ? 3 : (r >= 0.6 ? 2 : (r >= 0.3 ? 1 : 0));
  }
}

/// Dipakai setiap game.
class GameArgs {
  final Map<String, dynamic> data;
  final AddonPack pack;
  final Color color;
  final math.Random rnd;

  /// Panggil SEKALI saat permainan selesai.
  final void Function(GameOutcome o) finish;
  GameArgs({required this.data, required this.pack, required this.color, required this.finish, int? seed}) : rnd = math.Random(seed);

  int get timeLimit => gInt(data['time_limit'] ?? data['time_limit_sec'], 0);
  String get title => gStr(data['title'], 'Game');
}

class GameDef {
  final String id, label, category, blurb;
  final IconData icon;
  final Color color;
  final Widget Function(GameArgs a) build;

  /// Mengembalikan alasan bila data tidak cukup untuk dimainkan.
  final String? Function(Map<String, dynamic> d)? problem;
  const GameDef({required this.id, required this.label, required this.category, required this.blurb, required this.icon, required this.color, required this.build, this.problem});
}

// ----------------------------------------------------------------------------
// WARNA & EFEK
// ----------------------------------------------------------------------------
class GameColors {
  static const Color good = Color(0xFF22A06B);
  static const Color bad = Color(0xFFE5484D);
  static const Color gold = Color(0xFFF5A524);
  static const Color blue = Color(0xFF3E7BFA);
  static const Color purple = Color(0xFF8B5CF6);
  static const Color teal = Color(0xFF14B8A6);
  static const Color orange = Color(0xFFF97316);
  static const Color pink = Color(0xFFEC4899);
  static const List<Color> palette = [blue, orange, teal, purple, pink, good, gold, Color(0xFF0EA5E9)];
}

class GameFx {
  static void good() {
    HapticFeedback.lightImpact();
    AddonSfx.instance.play('good');
  }

  static void bad() {
    HapticFeedback.mediumImpact();
    AddonSfx.instance.play('bad');
  }

  static void tap() {
    HapticFeedback.selectionClick();
    AddonSfx.instance.play('click', gain: 0.75);
  }
}

List<T> shuffled<T>(Iterable<T> l, math.Random r) => List<T>.from(l)..shuffle(r);

// ----------------------------------------------------------------------------
// GAMBAR: "assets/x.png" (paket) · URL http(s) · emoji/teks
// ----------------------------------------------------------------------------
class GameMedia extends StatelessWidget {
  final String? src;
  final AddonPack pack;
  final double? width, height;
  final BoxFit fit;
  final double emojiSize;
  final BorderRadius? radius;
  const GameMedia(this.src, this.pack, {super.key, this.width, this.height, this.fit = BoxFit.contain, this.emojiSize = 40, this.radius});

  static bool isPicture(String? s) => s != null && (s.startsWith('http') || s.startsWith('assets/'));

  @override
  Widget build(BuildContext context) {
    final String s = src ?? '';
    if (s.isEmpty) return SizedBox(width: width, height: height);
    final double dpr = (MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0).clamp(1.0, 3.0);
    int? cw, ch;
    if (width != null && width!.isFinite && width! > 0) {
      final double maxSide = height != null && height!.isFinite && height! > 0 ? math.max(width!, height!) : width!;
      cw = (maxSide * dpr).round().clamp(24, 1600);
    } else if (height != null && height!.isFinite && height! > 0) {
      ch = (height! * dpr).round().clamp(24, 1600);
    }
    Widget? img;
    if (s.startsWith('http')) {
      img = Image.network(s, width: width, height: height, fit: fit, cacheWidth: cw, cacheHeight: ch, errorBuilder: (_, __, ___) => _broken());
    } else if (s.startsWith('assets/')) {
      final Uint8List? b = pack.asset(s);
      final String? url = pack.assetUrl(s);
      if (b != null) {
        img = Image.memory(b, width: width, height: height, fit: fit, cacheWidth: cw, cacheHeight: ch, gaplessPlayback: true);
      } else if (url != null) {
        img = Image.network(url, width: width, height: height, fit: fit, cacheWidth: cw, cacheHeight: ch, errorBuilder: (_, __, ___) => _broken());
      } else {
        img = _broken();
      }
    }
    if (img != null) return radius == null ? img : ClipRRect(borderRadius: radius!, child: img);
    return SizedBox(
      width: width,
      height: height,
      child: Center(
        child: Text(
          s,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: emojiSize),
        ),
      ),
    );
  }

  Widget _broken() => SizedBox(
    width: width,
    height: height,
    child: const Center(child: Icon(Icons.image_not_supported_outlined, color: Colors.grey)),
  );
}

// ----------------------------------------------------------------------------
// JAM HITUNG MUNDUR (tidak me-rebuild seluruh game)
// ----------------------------------------------------------------------------
class GameClock {
  final ValueNotifier<int> left;
  final VoidCallback onEnd;
  Timer? _t;
  GameClock(int seconds, this.onEnd) : left = ValueNotifier<int>(seconds);
  bool get enabled => left.value > 0 || _t != null;

  void start() {
    _t?.cancel();
    if (left.value <= 0) return;
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      left.value = left.value - 1;
      if (left.value <= 0) {
        _t?.cancel();
        _t = null;
        onEnd();
      }
    });
  }

  void stop() {
    _t?.cancel();
    _t = null;
  }

  void reset(int s) {
    stop();
    left.value = s;
  }

  void dispose() {
    _t?.cancel();
    left.dispose();
  }
}

class ClockChip extends StatelessWidget {
  final GameClock clock;
  const ClockChip(this.clock, {super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: clock.left,
    builder: (_, s, __) {
      final bool low = s <= 10;
      return HudChip(icon: Icons.timer_outlined, text: '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}', color: low ? GameColors.bad : GameColors.blue);
    },
  );
}

class HudChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const HudChip({super.key, required this.icon, required this.text, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color, fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ],
    ),
  );
}

class HeartsChip extends StatelessWidget {
  final int lives, max;
  const HeartsChip(this.lives, this.max, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (int i = 0; i < max; i++) Icon(i < lives ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 18, color: GameColors.bad),
    ],
  );
}

/// Baris HUD di atas game.
class GameHud extends StatelessWidget {
  final List<Widget> children;
  const GameHud(this.children, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
    child: Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: children),
  );
}

/// Tombol besar membulat.
class GameButton extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color color;
  final VoidCallback? onTap;
  final bool outline;
  const GameButton(this.text, {super.key, this.icon, required this.color, this.onTap, this.outline = false});
  @override
  Widget build(BuildContext context) {
    final Widget child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 17), const SizedBox(width: 6)],
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
    final ButtonStyle st = ButtonStyle(
      elevation: const MaterialStatePropertyAll(0),
      padding: const MaterialStatePropertyAll(EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
      shape: MaterialStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      side: const MaterialStatePropertyAll(BorderSide.none),
    );
    final AddonUi u = AddonUi.of(context);
    return outline
        ? FilledButton(
            onPressed: onTap,
            style: st.copyWith(backgroundColor: MaterialStatePropertyAll(u.soft(color, 0.14)), foregroundColor: MaterialStatePropertyAll(u.onSoft(color))),
            child: child,
          )
        : FilledButton(
            onPressed: onTap,
            style: st.copyWith(backgroundColor: MaterialStatePropertyAll(onTap == null ? u.surface3 : color), foregroundColor: const MaterialStatePropertyAll(Colors.white)),
            child: child,
          );
  }
}

/// Kotak bulat berwarna lembut.
/// [border] dipertahankan demi kompatibilitas, tetapi tidak lagi menggambar garis.
BoxDecoration gameBox(Color c, {double radius = 16, double alpha = 0.10, bool border = false}) => BoxDecoration(
  color: c.withOpacity(alpha + (border ? 0.04 : 0)),
  borderRadius: BorderRadius.circular(radius),
);

/// Tampilan saat data game kosong.
class GameEmpty extends StatelessWidget {
  final String text;
  const GameEmpty(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.extension_off_outlined, size: 42, color: Theme.of(context).disabledColor),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).disabledColor),
          ),
        ],
      ),
    ),
  );
}

// ----------------------------------------------------------------------------
// KARTU SOAL PILIHAN GANDA (dipakai Kuis, Ular Tangga, Tangga Juara, dll.)
// ----------------------------------------------------------------------------
class McqCard extends StatefulWidget {
  final GameQuestion q;
  final AddonPack pack;
  final Color color;
  final Set<int> hidden; // opsi yang disembunyikan (bantuan 50:50)
  final void Function(bool correct) onAnswered;
  final bool compact;
  final String? header;
  const McqCard({super.key, required this.q, required this.pack, required this.color, required this.onAnswered, this.hidden = const {}, this.compact = false, this.header});
  @override
  State<McqCard> createState() => _McqCardState();
}

class _McqCardState extends State<McqCard> {
  int? _picked;

  void _pick(int i) {
    if (_picked != null) return;
    final bool ok = i == widget.q.answer;
    ok ? GameFx.good() : GameFx.bad();
    setState(() => _picked = i);
    if (widget.q.explanation.isEmpty) {
      Future<void>.delayed(Duration(milliseconds: ok ? 650 : 1100), () {
        if (mounted) widget.onAnswered(ok);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final GameQuestion q = widget.q;
    final ThemeData th = Theme.of(context);
    final bool done = _picked != null;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.header != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                widget.header!,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: widget.color),
              ),
            ),
          if (q.image != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Center(
                child: GameMedia(q.image, widget.pack, height: widget.compact ? 110 : 160, emojiSize: 64, radius: BorderRadius.circular(12)),
              ),
            ),
          Text(
            q.q,
            style: TextStyle(fontSize: widget.compact ? 14.5 : 15.5, fontWeight: FontWeight.w600, height: 1.35),
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < q.options.length; i++)
            if (!widget.hidden.contains(i))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _option(i, th, done),
              ),
          if (done && q.explanation.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: gameBox(GameColors.blue),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lightbulb_outline_rounded, color: GameColors.blue, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(q.explanation, style: const TextStyle(fontSize: 13, height: 1.4))),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: GameButton('Lanjut', icon: Icons.arrow_forward_rounded, color: widget.color, onTap: () => widget.onAnswered(_picked == q.answer)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _option(int i, ThemeData th, bool done) {
    final bool isAns = i == widget.q.answer;
    final bool isPick = i == _picked;
    Color c = widget.color;
    IconData? ic;
    if (done && isAns) {
      c = GameColors.good;
      ic = Icons.check_circle_rounded;
    } else if (done && isPick) {
      c = GameColors.bad;
      ic = Icons.cancel_rounded;
    }
    final bool lit = done && (isAns || isPick);
    final AddonUi u = AddonUi.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: u.card(radius: 16, color: lit ? u.soft(c, 0.16) : u.surface, shadowStrength: lit ? 0 : 0.45),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: done ? null : () => _pick(i),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: lit ? c : u.soft(c, 0.14), shape: BoxShape.circle),
                  child: Text(
                    String.fromCharCode(65 + i),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: lit ? Colors.white : u.onSoft(c)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GameMedia.isPicture(widget.q.options[i])
                      ? Align(alignment: Alignment.centerLeft, child: GameMedia(widget.q.options[i], widget.pack, height: 56))
                      : Text(
                          widget.q.options[i],
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: u.text),
                        ),
                ),
                if (ic != null) Icon(ic, color: c, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------------
// LAYAR BERMAIN: kartu mulai → game → hasil (bintang)
// ----------------------------------------------------------------------------
class GamePlayPage extends StatefulWidget {
  final GameDef def;
  final Map<String, dynamic> data;
  final AddonPack pack;
  final String title;

  /// Dipanggil setiap kali satu permainan selesai.
  final void Function(GameOutcome o)? onOutcome;
  final bool skipIntro;
  const GamePlayPage({super.key, required this.def, required this.data, required this.pack, required this.title, this.onOutcome, this.skipIntro = false});

  static Future<void> open(BuildContext context, {required GameDef def, required Map<String, dynamic> data, required AddonPack pack, String? title, void Function(GameOutcome o)? onOutcome, bool skipIntro = false}) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => GamePlayPage(def: def, data: data, pack: pack, title: title ?? gStr(data['title'], def.label), onOutcome: onOutcome, skipIntro: skipIntro),
    ),
  );

  @override
  State<GamePlayPage> createState() => _GamePlayPageState();
}

class _GamePlayPageState extends State<GamePlayPage> {
  late bool _started = widget.skipIntro;
  int _round = 0;
  GameOutcome? _result;

  @override
  void initState() {
    super.initState();
    unawaited(AddonSfx.instance.warmUp());
  }

  void _finish(GameOutcome o) {
    if (_result != null || !mounted) return;
    if (o.stars == 3) {
      AddonSfx.instance.play('chest', gain: 0.85);
    } else if (o.stars == 2) {
      AddonSfx.instance.play('sparkle', gain: 0.85);
    }
    setState(() => _result = o);
    widget.onOutcome?.call(o);
  }

  void _replay() => setState(() {
    _round++;
    _result = null;
    _started = true;
  });

  @override
  Widget build(BuildContext context) {
    final GameDef d = widget.def;
    final String? problem = d.problem?.call(widget.data);
    return AddonSoftTheme(
      accent: d.color,
      child: Builder(
        builder: (context) {
          final AddonUi u = AddonUi.of(context);
          return Scaffold(
            backgroundColor: u.bg,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                    child: Row(
                      children: [
                        AddonCircleButton(icon: Icons.arrow_back_ios_new_rounded, onTap: () => Navigator.of(context).maybePop(), tooltip: 'Kembali'),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(color: u.soft(d.color, 0.16), borderRadius: BorderRadius.circular(12)),
                          child: Icon(d.icon, size: 16, color: u.onSoft(d.color)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: u.text),
                              ),
                              Text(d.label, maxLines: 1, style: TextStyle(fontSize: 11, color: u.sub)),
                            ],
                          ),
                        ),
                        if (_started && _result == null) AddonCircleButton(icon: Icons.restart_alt_rounded, onTap: _replay, tooltip: 'Ulangi'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: problem != null
                        ? GameEmpty(problem)
                        : Stack(
                            children: [
                              Positioned.fill(
                                child: SafeArea(
                                  top: false,
                                  child: _started
                                      ? KeyedSubtree(
                                          key: ValueKey<int>(_round),
                                          child: d.build(GameArgs(data: widget.data, pack: widget.pack, color: d.color, finish: _finish, seed: DateTime.now().microsecondsSinceEpoch)),
                                        )
                                      : _intro(context),
                                ),
                              ),
                              if (_result != null)
                                Positioned.fill(
                                  child: GameResultView(outcome: _result!, color: d.color, onReplay: _replay, onClose: () => Navigator.of(context).maybePop()),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final GameDef d = widget.def;
    final Map<String, dynamic> m = widget.data;
    final int t = gInt(m['time_limit'] ?? m['time_limit_sec'], 0);
    final String diff = gStr(m['difficulty']);
    final String ins = gStr(m['instructions'], d.blurb);
    final String cover = gStr(m['cover'] ?? m['emoji']);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [d.color, d.color.withOpacity(0.6)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: cover.isNotEmpty ? Center(child: GameMedia(cover, widget.pack, width: 64, height: 64, emojiSize: 48)) : Icon(d.icon, size: 48, color: Colors.white),
              ),
              const SizedBox(height: 16),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                d.label,
                style: TextStyle(fontSize: 12.5, color: d.color, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  if (diff.isNotEmpty) HudChip(icon: Icons.speed_rounded, text: diff[0].toUpperCase() + diff.substring(1), color: GameColors.purple),
                  if (t > 0) HudChip(icon: Icons.timer_outlined, text: t >= 60 ? '${t ~/ 60} menit' : '$t detik', color: GameColors.blue),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                ins,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 1.45, color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.8)),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: 220,
                child: GameButton('Mulai', icon: Icons.play_arrow_rounded, color: d.color, onTap: () => setState(() => _started = true)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GameResultView extends StatelessWidget {
  final GameOutcome outcome;
  final Color color;
  final VoidCallback onReplay, onClose;
  final String closeText;
  const GameResultView({super.key, required this.outcome, required this.color, required this.onReplay, required this.onClose, this.closeText = 'Selesai'});

  @override
  Widget build(BuildContext context) {
    final int s = outcome.stars;
    const List<String> msg = ['Jangan menyerah, coba lagi!', 'Lumayan! Terus berlatih.', 'Bagus sekali!', 'Luar biasa, sempurna!'];
    return ColoredBox(
      color: Colors.black.withOpacity(0.45),
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.85, end: 1),
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutBack,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            constraints: const BoxConstraints(maxWidth: 380),
            decoration: AddonUi.of(context).card(radius: 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (int i = 0; i < 3; i++)
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: Duration(milliseconds: 420 + i * 220),
                        curve: Curves.elasticOut,
                        builder: (_, v, __) => Transform.scale(
                          scale: i < s ? v : 1,
                          child: Padding(
                            padding: EdgeInsets.only(bottom: i == 1 ? 14 : 0, left: 2, right: 2),
                            child: Icon(i < s ? Icons.star_rounded : Icons.star_outline_rounded, size: i == 1 ? 54 : 44, color: i < s ? GameColors.gold : Colors.grey.shade400),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  msg[s],
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Skor ${outcome.score} dari ${outcome.total}',
                  style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w600),
                ),
                if (outcome.note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    outcome.note,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: GameButton('Main lagi', icon: Icons.replay_rounded, color: color, outline: true, onTap: onReplay),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GameButton(closeText, icon: Icons.check_rounded, color: color, onTap: onClose),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
