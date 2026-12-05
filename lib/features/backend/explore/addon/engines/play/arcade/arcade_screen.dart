// ============================================================================
// LAYAR ARCADE — HUD Flutter (skor, nyawa, waktu, soal, jeda, hasil) di atas
// arena Flame. Tanpa setState: semua lewat ValueNotifier.
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';

import '../../games/game_kit.dart';
import '../../labs/wb/modules/whiteboard/widgets/english_fx.dart';
import '../../labs/wb/utils/english/english_voice.dart';
import '../../../services/addon_assets.dart';
import '../../../widgets/addon_notify.dart';
import '../play_music.dart';
import 'arcade3d.dart';
import 'arcade_core.dart';
import 'arcade_games.dart';
import 'platformer_game.dart';
import 'platformer_level.dart';

class ArcadeScreen extends StatefulWidget {
  final String template;
  final String title;
  final Map<String, dynamic> data;
  final AddonPack pack;
  final Color accent;

  /// Dipanggil setiap kali satu permainan selesai.
  final void Function(int score, int total) onFinish;
  const ArcadeScreen({super.key, required this.template, required this.title, required this.data, required this.pack, required this.accent, required this.onFinish});

  static Future<void> open(BuildContext context, {required String template, required String title, required Map<String, dynamic> data, required AddonPack pack, required Color accent, required void Function(int score, int total) onFinish}) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ArcadeScreen(template: template, title: title, data: data, pack: pack, accent: accent, onFinish: onFinish),
    ),
  );

  @override
  State<ArcadeScreen> createState() => _ArcadeScreenState();
}

class _ArcadeScreenState extends State<ArcadeScreen> with WidgetsBindingObserver {
  late final ArcadeRules _rules = ArcadeRules.of(widget.template, widget.data);
  late final List<ArcadeRound> _rounds = ArcadeData.build(widget.template, widget.data, _rules, math.Random());
  final ArcadeState _st = ArcadeState();
  final ValueNotifier<Widget?> _view = ValueNotifier<Widget?>(null);
  final ValueNotifier<String?> _loadError = ValueNotifier<String?>(null);
  final FocusNode _focus = FocusNode(debugLabel: 'arcade');
  bool get _isPlat => widget.template == 'platformer';
  bool get _hasCoins => _isPlat || widget.template == 'runner3d';
  ArcadeGame? _game;
  Offset? _panStart, _panLast;
  bool _reported = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _st.status.addListener(_onStatus);
    _st.round.addListener(_onRound);
    if (_rounds.isNotEmpty) unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _st.status.removeListener(_onStatus);
    _st.round.removeListener(_onRound);
    _view.dispose();
    _loadError.dispose();
    _focus.dispose();
    _st.dispose();
    super.dispose();
  }

  /// Muat sprite paket (data.sprites) lalu buat game.
  Future<ui.Image?> _decode(Uint8List b, {int? width}) async {
    try {
      final ui.Codec codec = await ui.instantiateImageCodec(b, targetWidth: width);
      return (await codec.getNextFrame()).image;
    } catch (_) {
      return null;
    }
  }

  Future<void> _load() async {
    final Map<String, ui.Image> sprites = <String, ui.Image>{};
    final Map<String, dynamic> data = Map<String, dynamic>.from(widget.data);
    final dynamic sp = widget.data['sprites'];
    if (sp is Map) {
      for (final MapEntry<dynamic, dynamic> e in sp.entries) {
        final Uint8List? b = widget.pack.asset('${e.value}');
        if (b == null) continue;
        final String k = '${e.key}';
        // tileset & strip animasi dibaca ukuran asli (potongan per frame harus tepat)
        final ui.Image? img = await _decode(b, width: k == 'background' ? 720 : (k == 'tiles' || k == 'player' || k == 'enemy' || k == 'coin' ? null : 256));
        if (img != null) sprites[k] = img;
      }
    }
    // platformer: peta Tiled (.tmj) + gambar tileset dari paket
    if (_isPlat && '${widget.data['tiled'] ?? ''}'.isNotEmpty) {
      final String path = '${widget.data['tiled']}';
      try {
        final Uint8List? b = widget.pack.asset(path);
        if (b == null) throw const FormatException('File peta belum terunduh. Periksa internet lalu buka lagi.');
        final Map<String, dynamic> doc = (jsonDecode(utf8.decode(b)) as Map).cast<String, dynamic>();
        final String base = path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '';
        PlatformLevel.fromTiled(doc, base); // cek lebih awal → pesan jelas bila format salah
        data['tiled_doc'] = doc;
        data['tiled_base'] = base;
        final String? img = PlatformLevel.tilesetImageOf(doc, base);
        if (img != null && sprites['tiles'] == null) {
          if (!widget.pack.isReady(img)) await AddonAssets.instance.prepare(widget.pack, [img]);
          final Uint8List? tb = widget.pack.asset(img);
          final ui.Image? ti = tb == null ? null : await _decode(tb);
          if (ti != null) sprites['tiles'] = ti;
        }
      } on FormatException catch (e) {
        _loadError.value = 'Peta level tidak bisa dibaca: ${e.message}';
        return;
      } catch (e) {
        _loadError.value = 'Peta level tidak bisa dibaca ($e).';
        return;
      }
    }
    if (!mounted) return;
    // template 3D: siapkan Flutter GPU; bila belum didukung → versi 2D
    String template = widget.template;
    if (Arcade3D.is3D(template) && !await Arcade3D.ensureReady()) {
      template = Arcade3D.fallback[template]!;
      if (mounted) AddonNotify.info(context, 'Perangkat ini belum mendukung tampilan 3D, jadi permainan memakai versi 2D.', title: 'Mode 2D');
    }
    if (!mounted) return;
    if (Arcade3D.is3D(template)) sprites.remove('background')?.dispose(); // latar 3D = langit adegan
    final ArcadeFactory? make = ArcadeTemplates.factories[template];
    if (make == null) return;
    final ArcadeGame g = make(allRounds: _rounds, rules: _rules, state: _st, accent: widget.accent, sprites: sprites, data: data);
    if (g is Arcade3DGame) {
      try {
        await g.build3D(widget.pack);
      } catch (e) {
        debugPrint('[Arcade3D] adegan gagal dibuat: $e');
        _loadError.value = 'Tampilan 3D gagal disiapkan. Coba buka lagi.';
        return;
      }
      if (!mounted) return;
    }
    _game = g;
    _view.value = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => _ifRunning((g) => g.onTapAt(d.localPosition)),
      onPanStart: (d) {
        _panStart = d.localPosition;
        _panLast = d.localPosition;
        _ifRunning((g) => g.onDragTo(d.localPosition));
      },
      onPanUpdate: (d) {
        _panLast = d.localPosition;
        _ifRunning((g) => g.onDragTo(d.localPosition));
      },
      onPanEnd: (_) {
        final Offset? a = _panStart, b = _panLast;
        _panStart = null;
        if (a == null || b == null) return;
        final Offset d = b - a;
        if (d.distance < 28) return;
        final AxisDirection dir = d.dx.abs() > d.dy.abs() ? (d.dx > 0 ? AxisDirection.right : AxisDirection.left) : (d.dy > 0 ? AxisDirection.down : AxisDirection.up);
        _ifRunning((g) => g.onSwipe(dir));
      },
      child: g is Arcade3DGame
          ? Stack(fit: StackFit.expand, children: [g.sceneView(), GameWidget<ArcadeGame>(game: g)])
          : GameWidget<ArcadeGame>(game: g),
    );
  }

  void _ifRunning(void Function(ArcadeGame g) f) {
    final ArcadeGame? g = _game;
    if (g != null && g.running) f(g);
  }

  void _start() {
    final ArcadeGame? g = _game;
    if (g == null) return;
    if (!g.hasLayout) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
      return;
    }
    _reported = false;
    if (g.paused) g.resumeEngine();
    g.start();
  }

  void _onStatus() {
    if (_st.status.value == ArcadeStatus.over && !_reported) {
      _reported = true;
      widget.onFinish(_st.score.value, math.max(_st.total.value, _st.score.value));
    }
  }

  void _onRound() {
    final String? s = _st.round.value?.speak;
    if (s != null && s.isNotEmpty) {
      Future<void>.delayed(const Duration(milliseconds: 250), () {
        if (mounted && _st.status.value == ArcadeStatus.playing) EnglishVoice.instance.speak(s);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _game?.pause();
  }

  Future<void> _leave() async {
    _game?.pause();
    if (mounted) Navigator.of(context).maybePop();
  }

  // ------------------------------------------------------------------ tampilan
  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (_, __) => _game?.pause(),
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          backgroundColor: EnFx.bg,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(),
                if (_rounds.isNotEmpty && !_isPlat) _promptCard(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: ColoredBox(
                        color: EnFx.stage,
                        child: _rounds.isEmpty ? _empty() : Stack(fit: StackFit.expand, children: [_arena(), _questionLayer(), _overlay()]),
                      ),
                    ),
                  ),
                ),
                if (ArcadeTemplates.usesPad.contains(widget.template) && _rounds.isNotEmpty) _pad(),
                if (_isPlat && _rounds.isNotEmpty) _platPad(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: Row(
        children: [
          EnFxIconBtn(Icons.arrow_back_rounded, tooltip: 'Kembali', size: 40, onTap: _leave),
          const SizedBox(width: 10),
          Expanded(
            child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.h(15)),
          ),
          if (_hasCoins) ...[
            ValueListenableBuilder<int>(
              valueListenable: _st.coins,
              builder: (_, s, __) => EnFxPill('$s', icon: Icons.monetization_on_rounded, color: const Color(0xFFEAB308)),
            ),
            const SizedBox(width: 6),
          ],
          ValueListenableBuilder<int>(
            valueListenable: _st.score,
            builder: (_, s, __) => EnFxPill('$s', icon: Icons.star_rounded, color: const Color(0xFFF59E0B)),
          ),
          if (_rules.lives > 0) ...[
            const SizedBox(width: 6),
            ValueListenableBuilder<int>(
              valueListenable: _st.lives,
              builder: (_, l, __) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < _rules.lives; i++) Icon(i < l ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 17, color: i < l ? EnFx.bad : EnFx.sub),
                ],
              ),
            ),
          ],
          if (_rules.timeLimit > 0) ...[
            const SizedBox(width: 6),
            ValueListenableBuilder<int>(
              valueListenable: _st.time,
              builder: (_, s, __) => EnFxPill('${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}', icon: Icons.timer_outlined, color: s <= 10 ? EnFx.bad : null),
            ),
          ],
          const SizedBox(width: 4),
          const PlayMuteButton(size: 38),
          ValueListenableBuilder<ArcadeStatus>(
            valueListenable: _st.status,
            builder: (_, s, __) => s == ArcadeStatus.playing ? EnFxIconBtn(Icons.pause_rounded, tooltip: 'Jeda', size: 38, onTap: () => _game?.pause()) : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _promptCard() {
    return ValueListenableBuilder<ArcadeRound?>(
      valueListenable: _st.round,
      builder: (_, r, __) {
        if (r == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: EnFxPanel(
            active: true,
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (r.image != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: GameMedia(r.image, widget.pack, width: 54, height: 54, fit: BoxFit.cover),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Text(r.prompt, maxLines: 3, overflow: TextOverflow.ellipsis, style: EnFx.h(15.5)),
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: _st.roundNo,
                      builder: (_, n, __) => Text(widget.template == 'catcher' ? '' : '$n/${_rounds.length}', style: EnFx.t(11)),
                    ),
                    if (r.speak != null) EnFxIconBtn(Icons.volume_up_rounded, tooltip: 'Dengar lagi', size: 36, onTap: () => EnglishVoice.instance.speak(r.speak!)),
                  ],
                ),
                ValueListenableBuilder<List<String>>(
                  valueListenable: _st.legend,
                  builder: (_, l, __) => l.isEmpty
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Wrap(spacing: 6, runSpacing: 6, children: [for (final String s in l) EnFxTag(s)]),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _arena() {
    return ValueListenableBuilder<String?>(
      valueListenable: _loadError,
      builder: (_, err, __) => err != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  err,
                  textAlign: TextAlign.center,
                  style: EnFx.t(13, color: EnFx.body),
                ),
              ),
            )
          : ValueListenableBuilder<Widget?>(
              valueListenable: _view,
              builder: (_, v, __) =>
                  v ??
                  Center(
                    child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: widget.accent)),
                  ),
            ),
    );
  }

  Widget _overlay() {
    return ValueListenableBuilder<ArcadeStatus>(
      valueListenable: _st.status,
      builder: (_, s, __) => switch (s) {
        ArcadeStatus.playing => const SizedBox.shrink(),
        ArcadeStatus.ready => _card(
          icon: Icons.sports_esports_rounded,
          title: 'Siap?',
          body: ArcadeTemplates.howTo[widget.template] ?? '',
          info: [
            if (_rules.lives > 0) '${_rules.lives} nyawa',
            if (_rules.timeLimit > 0) '${_rules.timeLimit.round()} detik',
            if (widget.template != 'catcher') '${_rounds.length} soal',
          ],
          actions: [EnFxButton('Mulai', icon: Icons.play_arrow_rounded, primary: true, expand: true, onTap: _start)],
        ),
        ArcadeStatus.paused => _card(
          icon: Icons.pause_circle_rounded,
          title: 'Dijeda',
          body: 'Istirahat dulu — tekan Lanjut bila siap.',
          actions: [
            Expanded(
              child: EnFxButton('Ulang', icon: Icons.replay_rounded, expand: true, onTap: _start),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: EnFxButton('Lanjut', icon: Icons.play_arrow_rounded, primary: true, expand: true, onTap: () => _game?.resume()),
            ),
          ],
        ),
        ArcadeStatus.over => _result(),
      },
    );
  }

  Widget _result() {
    final int s = _st.score.value;
    final int t = math.max(_st.total.value, s);
    final int stars = GameOutcome.starsFor(s, t);
    final String msg = stars == 3 ? 'Luar biasa!' : (stars == 2 ? 'Bagus sekali!' : (stars == 1 ? 'Lumayan, ayo coba lagi!' : 'Jangan menyerah, coba lagi!'));
    return _card(
      icon: Icons.emoji_events_rounded,
      title: msg,
      body: 'Benar $s dari $t',
      starsRow: stars,
      actions: [
        Expanded(
          child: EnFxButton('Selesai', icon: Icons.check_rounded, expand: true, onTap: _leave),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: EnFxButton('Main lagi', icon: Icons.replay_rounded, primary: true, expand: true, onTap: _start),
        ),
      ],
    );
  }

  Widget _card({required IconData icon, required String title, required String body, List<String> info = const [], required List<Widget> actions, int? starsRow}) {
    return ColoredBox(
      color: Colors.black.withOpacity(EnFx.dark ? 0.35 : 0.18),
      child: Center(
        child: Container(
          width: 320,
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          decoration: BoxDecoration(color: EnFx.sheet, borderRadius: BorderRadius.circular(22)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 34, color: widget.accent),
              const SizedBox(height: 8),
              Text(title, textAlign: TextAlign.center, style: EnFx.h(17)),
              if (starsRow != null) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [for (int i = 0; i < 3; i++) Icon(Icons.star_rounded, size: 30, color: i < starsRow ? const Color(0xFFF59E0B) : EnFx.line)],
                ),
              ],
              const SizedBox(height: 6),
              Text(
                body,
                textAlign: TextAlign.center,
                style: EnFx.t(13, color: EnFx.body),
              ),
              if (info.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [for (final String i in info) EnFxTag(i)]),
              ],
              const SizedBox(height: 16),
              Row(children: actions.length == 1 ? [Expanded(child: actions.first)] : actions),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pad() {
    Widget b(IconData i, AxisDirection d, String tip) => EnFxIconBtn(
      i,
      tooltip: tip,
      size: 52,
      onTap: () {
        HapticFeedback.selectionClick();
        _ifRunning((g) => g.onDirection(d));
      },
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            b(Icons.keyboard_arrow_left_rounded, AxisDirection.left, 'Kiri'),
            const SizedBox(width: 10),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                b(Icons.keyboard_arrow_up_rounded, AxisDirection.up, 'Atas'),
                const SizedBox(height: 6),
                b(Icons.keyboard_arrow_down_rounded, AxisDirection.down, 'Bawah'),
              ],
            ),
            const SizedBox(width: 10),
            b(Icons.keyboard_arrow_right_rounded, AxisDirection.right, 'Kanan'),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ platformer
  PlatformerGame? get _plat => _game is PlatformerGame ? _game as PlatformerGame : null;

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    final PlatformerGame? g = _plat;
    final LogicalKeyboardKey k = e.logicalKey;
    final bool down = e is KeyDownEvent || e is KeyRepeatEvent;
    final bool up = e is KeyUpEvent;
    if (g != null) {
      if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) {
        if (down) g.setMove(-1);
        if (up && _heldDir == -1) g.setMove(0);
        _heldDir = down ? -1 : (up && _heldDir == -1 ? 0 : _heldDir);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyD) {
        if (down) g.setMove(1);
        if (up && _heldDir == 1) g.setMove(0);
        _heldDir = down ? 1 : (up && _heldDir == 1 ? 0 : _heldDir);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyW) {
        if (e is KeyDownEvent) g.jumpDown();
        if (up) g.jumpUp();
        return KeyEventResult.handled;
      }
    } else if (e is KeyDownEvent) {
      final AxisDirection? d = switch (k) {
        LogicalKeyboardKey.arrowLeft => AxisDirection.left,
        LogicalKeyboardKey.arrowRight => AxisDirection.right,
        LogicalKeyboardKey.arrowUp => AxisDirection.up,
        LogicalKeyboardKey.arrowDown => AxisDirection.down,
        _ => null,
      };
      if (d != null) {
        _ifRunning((g) => g.onDirection(d));
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  int _heldDir = 0;

  /// Tombol tahan: ← → di kiri, Lompat di kanan (multi-sentuh).
  Widget _platPad() {
    Widget hold(IconData icon, String tip, {required VoidCallback down, required VoidCallback up, double size = 64, bool primary = false}) {
      return Listener(
        onPointerDown: (_) => down(),
        onPointerUp: (_) => up(),
        onPointerCancel: (_) => up(),
        child: Tooltip(
          message: tip,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: primary ? widget.accent : EnFx.surface2, borderRadius: BorderRadius.circular(size * 0.32)),
            child: Icon(icon, size: size * 0.48, color: primary ? EnFx.onGrad : EnFx.ink),
          ),
        ),
      );
    }

    void move(int d) => _plat?.setMove(d);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Row(
          children: [
            hold(Icons.arrow_back_rounded, 'Kiri', down: () => move(-1), up: () => move(0)),
            const SizedBox(width: 12),
            hold(Icons.arrow_forward_rounded, 'Kanan', down: () => move(1), up: () => move(0)),
            const Spacer(),
            hold(Icons.arrow_upward_rounded, 'Lompat', size: 76, primary: true, down: () => _plat?.jumpDown(), up: () => _plat?.jumpUp()),
          ],
        ),
      ),
    );
  }

  /// Kartu soal saat blok "?" disundul (game menunggu jawaban).
  Widget _questionLayer() {
    return ValueListenableBuilder<ArcadeRound?>(
      valueListenable: _st.question,
      builder: (_, q, __) => q == null
          ? const SizedBox.shrink()
          : _BlockQuestion(
              key: ObjectKey(q),
              round: q,
              pack: widget.pack,
              accent: widget.accent,
              onDone: (ok) => _plat?.answer(ok),
            ),
    );
  }

  Widget _empty() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text('Data permainan ini belum cukup (butuh soal / kata / ronde tangkap). Hubungi admin materi.', textAlign: TextAlign.center, style: EnFx.t(13)),
    ),
  );
}

class _BlockQuestion extends StatefulWidget {
  final ArcadeRound round;
  final AddonPack pack;
  final Color accent;
  final ValueChanged<bool> onDone;
  const _BlockQuestion({super.key, required this.round, required this.pack, required this.accent, required this.onDone});
  @override
  State<_BlockQuestion> createState() => _BlockQuestionState();
}

class _BlockQuestionState extends State<_BlockQuestion> {
  final ValueNotifier<int?> _picked = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _picked.dispose();
    super.dispose();
  }

  void _pick(int i) {
    if (_picked.value != null) return;
    _picked.value = i;
    final bool ok = widget.round.options[i].correct;
    ok ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    Future<void>.delayed(const Duration(milliseconds: 850), () {
      if (mounted) widget.onDone(ok);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ArcadeRound r = widget.round;
    return ColoredBox(
      color: Colors.black.withOpacity(EnFx.dark ? 0.4 : 0.22),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              decoration: BoxDecoration(color: EnFx.sheet, borderRadius: BorderRadius.circular(22)),
              child: ValueListenableBuilder<int?>(
                valueListenable: _picked,
                builder: (_, p, __) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: const Color(0xFFEAB308), borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            '?',
                            style: TextStyle(fontWeight: FontWeight.w800, color: EnFx.onGrad),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('Blok soal', style: EnFx.t(12, w: FontWeight.w600)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (r.image != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: GameMedia(r.image, widget.pack, height: 120, fit: BoxFit.contain),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Text(r.prompt, style: EnFx.h(16)),
                    const SizedBox(height: 12),
                    for (int i = 0; i < r.options.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: EnFxOption(
                          r.options[i].label.isNotEmpty ? r.options[i].label : r.options[i].emoji,
                          state: p == i ? r.options[i].correct : null,
                          reveal: p != null && r.options[i].correct,
                          onTap: p != null ? null : () => _pick(i),
                        ),
                      ),
                    if (p != null)
                      Text(
                        r.options[p].correct ? 'Benar! +3 koin' : 'Belum tepat — blok jadi abu-abu, ayo lanjut!',
                        textAlign: TextAlign.center,
                        style: EnFx.t(12.5, color: r.options[p].correct ? EnFx.good : EnFx.body, w: FontWeight.w600),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
