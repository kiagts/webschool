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
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';

import '../../games/game_kit.dart';
import '../../labs/wb/modules/whiteboard/widgets/english_fx.dart';
import '../../labs/wb/utils/english/english_voice.dart';
import '../../../services/addon_assets.dart';
import '../../../services/addon_sfx.dart';
import '../../../widgets/addon_notify.dart';
import 'arcade3d.dart';
import 'arcade_controls.dart';
import 'arcade_core.dart';
import 'arcade_fx.dart';
import 'arcade_games.dart';
import 'arcade_hud.dart';
import 'explorer3d_game.dart';
import 'explorer_hud.dart';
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
  final ValueNotifier<(String, double)> _loadProg = ValueNotifier<(String, double)>(('Menyiapkan permainan…', 0.02));
  final FocusNode _focus = FocusNode(debugLabel: 'arcade');
  bool get _isPlat => widget.template == 'platformer';
  bool get _hasCoins => _isPlat || widget.template == 'runner3d' || widget.template == 'explorer3d';

  /// Template 3D: HUD melayang di atas adegan (2D: HUD di atas arena).
  bool get _is3D => Arcade3D.is3D(widget.template);
  ArcadeGame? _game;
  Offset? _panStart, _panLast;
  bool _swiped = false; // geser sudah dikenali di tengah gerakan
  bool _reported = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _st.status.addListener(_onStatus);
    _st.round.addListener(_onRound);
    unawaited(AddonSfx.instance.warmUp());
    if (_rounds.isNotEmpty || widget.template == 'explorer3d') unawaited(_load());
  }

  @override
  void dispose() {
    _pressed.dispose();
    if (_live3D) _mark3D(false);
    final ArcadeGame? g = _game;
    if (g is Arcade3DGame) g.onRemove();
    WidgetsBinding.instance.removeObserver(this);
    _st.status.removeListener(_onStatus);
    _st.round.removeListener(_onRound);
    _view.dispose();
    _loadError.dispose();
    _loadProg.dispose();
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

  void _setLoad(String step, double p) {
    if (mounted) _loadProg.value = (step, p.clamp(0.02, 1.0));
  }

  Future<void> _load() async {
    _setLoad('Menyiapkan aset permainan…', 0.04);
    final Map<String, ui.Image> sprites = <String, ui.Image>{};
    final Map<String, dynamic> data = Map<String, dynamic>.from(widget.data);
    final dynamic sp = widget.data['sprites'];
    if (sp is Map && sp.isNotEmpty) {
      int idx = 0;
      final int totalSp = sp.length;
      for (final MapEntry<dynamic, dynamic> e in sp.entries) {
        idx++;
        final Uint8List? b = widget.pack.asset('${e.value}');
        if (b != null) {
          final String k = '${e.key}';
          // tileset & strip animasi dibaca ukuran asli (potongan per frame harus tepat)
          final ui.Image? img = await _decode(b, width: k == 'background' ? 720 : (k == 'tiles' || k == 'player' || k == 'enemy' || k == 'coin' ? null : 256));
          if (img != null) sprites[k] = img;
        }
        _setLoad('Menyiapkan gambar…', 0.04 + (idx / totalSp) * 0.12);
      }
    }
    // platformer: peta Tiled (.tmj) + gambar tileset dari paket
    if (_isPlat && '${widget.data['tiled'] ?? ''}'.isNotEmpty) {
      _setLoad('Memuat peta level…', 0.16);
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
          if (!widget.pack.isReady(img)) {
            await AddonAssets.instance.prepare(
              widget.pack,
              [img],
              onProgress: (p) => _setLoad('Mengunduh gambar peta…', 0.16 + p.clamp(0.0, 1.0) * 0.12),
            );
          }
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
    // pengaman: bila aplikasi sempat berhenti saat 3D tampil (mis. GPU HP macet),
    // kali ini pakai 2D dulu; pembukaan berikutnya mencoba 3D lagi.
    bool crashed = false;
    if (Arcade3D.is3D(template)) {
      _setLoad('Menyiapkan tampilan 3D…', 0.18);
      try {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        crashed = prefs.getBool(_crashKey) ?? false;
        if (crashed) await prefs.remove(_crashKey);
      } catch (_) {}
    }
    if (Arcade3D.is3D(template) && crashed) {
      template = Arcade3D.fallback[template]!;
      if (mounted) AddonNotify.info(context, 'Aplikasi sempat berhenti saat menampilkan 3D, jadi kali ini permainan memakai versi 2D. Buka lagi untuk mencoba 3D.', title: 'Mode 2D');
    } else if (Arcade3D.is3D(template) && !await Arcade3D.ensureReady()) {
      template = Arcade3D.fallback[template]!;
      if (mounted) {
        final String why = (Arcade3D.lastError ?? '').replaceAll('\n', ' ');
        AddonNotify.info(context, 'Tampilan 3D belum bisa dipakai, jadi permainan memakai versi 2D.${why.isEmpty ? '' : '\nAlasan: ${why.length > 160 ? '${why.substring(0, 160)}…' : why}'}', title: 'Mode 2D');
      }
    }
    if (!mounted) return;
    if (Arcade3D.is3D(template)) sprites.remove('background')?.dispose(); // latar 3D = langit adegan
    final ArcadeFactory? make = ArcadeTemplates.factories[template];
    if (make == null) return;
    final ArcadeGame g = make(allRounds: _rounds, rules: _rules, state: _st, accent: widget.accent, sprites: sprites, data: data);
    g.flashByHud = true; // kilatan benar/salah digambar HUD
    if (g is Arcade3DGame) {
      _setLoad('Memuat dunia & karakter 3D…', 0.20);
      try {
        await g.build3D(
          widget.pack,
          onProgress: (step, p) => _setLoad(step, (0.20 + p.clamp(0.0, 1.0) * 0.80).clamp(0.20, 1.0)),
        );
      } catch (e) {
        debugPrint('[Arcade3D] adegan gagal dibuat: $e');
        _loadError.value = 'Tampilan 3D gagal disiapkan. Coba buka lagi.';
        return;
      }
      if (!mounted) return;
    } else {
      _setLoad('Siap bermain!', 1.0);
    }
    _game = g;
    if (g is Arcade3DGame) _mark3D(true);
    _view.value = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => _ifRunning((g) => g.onTapAt(d.localPosition)),
      onPanStart: (d) {
        _swiped = false;
        _panStart = d.localPosition;
        _panLast = d.localPosition;
        _ifRunning((g) => g.onDragTo(d.localPosition));
      },
      onPanUpdate: (d) {
        _panLast = d.localPosition;
        _ifRunning((g) => g.onDragTo(d.localPosition));
        // geser dikenali langsung saat jari melewati ambang (terasa sigap, tidak menunggu dilepas)
        final Offset? a = _panStart;
        if (!_swiped && a != null) {
          final Offset m = d.localPosition - a;
          if (m.distance >= 26) {
            _swiped = true;
            final AxisDirection dir = m.dx.abs() > m.dy.abs() ? (m.dx > 0 ? AxisDirection.right : AxisDirection.left) : (m.dy > 0 ? AxisDirection.down : AxisDirection.up);
            _ifRunning((g) => g.onSwipe(dir));
          }
        }
      },
      onPanEnd: (_) {
        _game?.onDragEnd();
        final Offset? a = _panStart, b = _panLast;
        _panStart = null;
        if (_swiped || a == null || b == null) return;
        final Offset d = b - a;
        if (d.distance < 28) return;
        final AxisDirection dir = d.dx.abs() > d.dy.abs() ? (d.dx > 0 ? AxisDirection.right : AxisDirection.left) : (d.dy > 0 ? AxisDirection.down : AxisDirection.up);
        _ifRunning((g) => g.onSwipe(dir));
      },
      child: g is Arcade3DGame
          ? Stack(fit: StackFit.expand, children: [g.sceneView(), if (g.overlay() case final Widget ov) IgnorePointer(child: ov)])
          : GameWidget<ArcadeGame>(game: g),
    );
  }

  static const String _crashKey = 'arcade3d_running';
  bool _live3D = false;

  /// Tandai 3D sedang tampil; dihapus saat layar ditutup normal.
  void _mark3D(bool on) {
    _live3D = on;
    SharedPreferences.getInstance().then((p) => on ? p.setBool(_crashKey, true) : p.remove(_crashKey)).catchError((_) => false);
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
    _focus.requestFocus(); // tombol panah langsung ke game, bukan ke tombol Mulai
  }

  void _resume() {
    _game?.resume();
    _focus.requestFocus();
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
  Widget build(BuildContext context) => _buildFull();

  /// Layar penuh untuk semua arcade. 3D: HUD melayang di atas adegan.
  /// 2D: bilah status + kartu soal di atas arena (arena tidak tertutup).
  Explorer3DGame? get _ex => _game is Explorer3DGame ? _game as Explorer3DGame : null;

  /// HUD dibangun ulang saat permainan siap (kait khusus Jelajah 3D).
  ArcadeHud _hud() {
    final Explorer3DGame? ex = _ex;
    return ArcadeHud(
      state: _st,
      rules: _rules,
      rounds: _rounds.length,
      template: widget.template,
      title: widget.title,
      howTo: ArcadeTemplates.howTo[widget.template] ?? '',
      pack: widget.pack,
      coins: _hasCoins,
      is3D: _is3D,
      padKind: _padKind,
      controls: _is3D && _padKind != PadKind.none ? _controls(context) : null,
      onStart: _start,
      onPause: () => _game?.pause(),
      onResume: _resume,
      onLeave: _leave,
      liveTop: ex == null ? null : ExplorerMissionBar(game: ex),
      liveBottom: ex == null ? null : ExplorerPrompt(game: ex, keyboard: ArcadeHud.keyboard),
      readyExtra: ex == null ? null : ExplorerModeToggle(game: ex),
      coinWord: widget.template == 'explorer3d' ? 'kunci' : null,
      resultTiles: ex == null
          ? null
          : () => [
              FxTile('dipelajari', text: '${ex.learnedTotal}'),
              FxTile('tertangkap', text: '${ex.caught}', color: Fx.roseInk),
            ],
    );
  }

  Widget _buildFull() {
    final Widget hud = ValueListenableBuilder<Widget?>(
      valueListenable: _view,
      builder: (_, v, __) => v == null
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Align(alignment: Alignment.topLeft, child: FxIconButton(Icons.arrow_back_rounded, tooltip: 'Kembali', onTap: _leave)),
              ),
            )
          : _hud(),
    );
    final Widget stage;
    if (_rounds.isEmpty && widget.template != 'explorer3d') {
      stage = SafeArea(child: _empty());
    } else if (_is3D) {
      stage = _arena();
    } else {
      stage = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Builder(
                builder: (ctx) {
                  final Size sz = MediaQuery.sizeOf(ctx);
                  return ValueListenableBuilder<Widget?>(valueListenable: _view, builder: (_, __, ___) => _hud().top(sz.height > sz.width));
                },
              ),
            ),
          ),
          Expanded(
            child: Stack(fit: StackFit.expand, children: [_arena(), _questionLayer()]),
          ),
          if (_padKind != PadKind.none)
            SafeArea(
              top: false,
              child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: _controls(context)),
            ),
        ],
      );
    }
    return PopScope(
      onPopInvokedWithResult: (_, __) => _game?.pause(),
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          backgroundColor: const Color(0xFFEEF0FA),
          body: Stack(
            fit: StackFit.expand,
            children: [
              stage,
              if (_rounds.isNotEmpty || widget.template == 'explorer3d') hud,
              // kartu info pameran & peti soal (hanya saat bermain)
              ValueListenableBuilder<Widget?>(
                valueListenable: _view,
                builder: (_, __, ___) {
                  final Explorer3DGame? ex = _ex;
                  if (ex == null) return const SizedBox.shrink();
                  return ValueListenableBuilder<ArcadeStatus>(
                    valueListenable: _st.status,
                    builder: (_, s, __) => s == ArcadeStatus.playing ? ExplorerOverlays(game: ex, pack: widget.pack, keyboard: ArcadeHud.keyboard) : const SizedBox.shrink(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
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
                    child: ValueListenableBuilder<(String, double)>(
                      valueListenable: _loadProg,
                      builder: (_, st, __) {
                        final double pct = st.$2.clamp(0.02, 1.0);
                        return Container(
                          width: 280,
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                          decoration: BoxDecoration(color: EnFx.sheet, borderRadius: BorderRadius.circular(20), boxShadow: Fx.shadow),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(_is3D ? Icons.view_in_ar_rounded : Icons.sports_esports_rounded, size: 30, color: widget.accent),
                            const SizedBox(height: 10),
                            Text('Menyiapkan "${widget.title}"', textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: EnFx.h(14)),
                            const SizedBox(height: 4),
                            Text(st.$1, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: EnFx.t(11.5)),
                            const SizedBox(height: 14),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(minHeight: 6, value: pct, backgroundColor: EnFx.line, color: widget.accent),
                            ),
                            const SizedBox(height: 6),
                            Text('${(pct * 100).round()}%', style: EnFx.t(11)),
                          ]),
                        );
                      },
                    ),
                  ),
            ),
    );
  }

  PlatformerGame? get _plat => _game is PlatformerGame ? _game as PlatformerGame : null;

  /// Tombol keyboard → id tombol layar (agar ikut menyala).
  String? _keyId(LogicalKeyboardKey k) {
    final bool jumpPad = _padKind == PadKind.lanesJump;
    if (_padKind == PadKind.stick) {
      if (k == LogicalKeyboardKey.space) return 'jump';
      if (k == LogicalKeyboardKey.keyE) return 'use';
      if (k == LogicalKeyboardKey.keyQ) return 'cam';
    }
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) return 'left';
    if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyD) return 'right';
    if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.keyS) return 'down';
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyW) return jumpPad ? 'jump' : 'up';
    if (k == LogicalKeyboardKey.space) return jumpPad ? 'jump' : null;
    return null;
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    final LogicalKeyboardKey k = e.logicalKey;
    final bool down = e is KeyDownEvent;
    final bool up = e is KeyUpEvent;
    final ArcadeStatus s = _st.status.value;
    final String? id = _keyId(k);
    if (down) {
      // Esc / P = jeda ↔ lanjut · R = ulangi · Enter = mulai / lanjut / main lagi
      if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) {
        if (s == ArcadeStatus.playing) {
          _game?.pause();
          return KeyEventResult.handled;
        }
        if (s == ArcadeStatus.paused) {
          _resume();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      }
      if (k == LogicalKeyboardKey.keyR && (s == ArcadeStatus.paused || s == ArcadeStatus.over)) {
        _start();
        return KeyEventResult.handled;
      }
      // Jelajah 3D: 1–4 = jawaban peti, Enter = tutup kartu info, Z/C = putar kamera
      final Explorer3DGame? ex = _ex;
      if (ex != null && (k == LogicalKeyboardKey.keyZ || k == LogicalKeyboardKey.keyC)) {
        ex.spinCamera(k == LogicalKeyboardKey.keyZ ? -1 : 1);
        return KeyEventResult.handled;
      }
      if (ex != null && s == ArcadeStatus.playing) {
        const List<LogicalKeyboardKey> nums = [LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3, LogicalKeyboardKey.digit4];
        final int n = nums.indexOf(k);
        final ExplorerChest? c = ex.chest.value;
        if (n >= 0 && c != null) {
          if (n < c.round.options.length) ex.answerChest(n);
          return KeyEventResult.handled;
        }
        if ((k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) && ex.info.value != null) {
          ex.closeInfo();
          return KeyEventResult.handled;
        }
      }
      if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter || (k == LogicalKeyboardKey.space && s != ArcadeStatus.playing)) {
        if (s == ArcadeStatus.ready || s == ArcadeStatus.over) {
          _start();
          return KeyEventResult.handled;
        }
        if (s == ArcadeStatus.paused) {
          _resume();
          return KeyEventResult.handled;
        }
      }
    }
    if (up && (k == LogicalKeyboardKey.keyZ || k == LogicalKeyboardKey.keyC)) {
      _ex?.spinCamera(0);
      return KeyEventResult.handled;
    }
    if (id == null) return KeyEventResult.ignored;
    // tombol layar yang sama ikut menyala, dan aksinya sama persis
    if (down) {
      if (!_pressed.value.contains(id)) _padDown(id, haptic: false);
    } else if (up) {
      _padUp(id);
    }
    return KeyEventResult.handled;
  }

  // ------------------------------------------------------------------ tombol kontrol layar
  PadKind get _padKind => ArcadePad.kindOf(widget.template);
  final ValueNotifier<Set<String>> _pressed = ValueNotifier<Set<String>>(<String>{});

  void _press(String id, bool on) {
    final Set<String> next = <String>{..._pressed.value};
    on ? next.add(id) : next.remove(id);
    _pressed.value = next;
  }

  /// Arah keyboard yang sedang ditahan → vektor gerak Jelajah 3D.
  void _syncKeys(Explorer3DGame ex) {
    final Set<String> on = _pressed.value;
    double x = 0, y = 0;
    if (on.contains('left')) x -= 1;
    if (on.contains('right')) x += 1;
    if (on.contains('up')) y -= 1;
    if (on.contains('down')) y += 1;
    ex.setKeys(Offset(x, y));
  }

  Offset _lastStick = Offset.zero;

  /// Joystick layar. Bila Jelajah 3D jatuh ke 2D, arah dominan diteruskan.
  void _onStick(Offset v) {
    final Explorer3DGame? ex = _ex;
    if (ex != null) {
      ex.setStick(v);
      return;
    }
    if (v.distance < 0.6) {
      _lastStick = Offset.zero;
      return;
    }
    final Offset dir = v.dx.abs() > v.dy.abs() ? Offset(v.dx.sign, 0) : Offset(0, v.dy.sign);
    if (dir == _lastStick) return;
    _lastStick = dir;
    final AxisDirection d = dir.dx < 0 ? AxisDirection.left : (dir.dx > 0 ? AxisDirection.right : (dir.dy < 0 ? AxisDirection.up : AxisDirection.down));
    _ifRunning((g) => g.onDirection(d));
  }

  void _padDown(String id, {bool haptic = true}) {
    _press(id, true);
    final Explorer3DGame? ex = _ex;
    if (ex != null) {
      if (id == 'jump') ex.jump();
      if (id == 'use') ex.interact();
      if (id == 'cam') ex.recenter();
      _syncKeys(ex);
      return;
    }
    final PlatformerGame? p = _plat;
    if (p != null) {
      if (id == 'left') p.setMove(-1);
      if (id == 'right') p.setMove(1);
      if (id == 'jump') p.jumpDown();
      return;
    }
    final AxisDirection? d = switch (id) {
      'left' => AxisDirection.left,
      'right' => AxisDirection.right,
      'up' || 'jump' => AxisDirection.up,
      'down' => AxisDirection.down,
      _ => null,
    };
    if (d != null) _ifRunning((g) => g.onDirection(d));
  }

  void _padUp(String id) {
    _press(id, false);
    final Explorer3DGame? ex = _ex;
    if (ex != null) {
      _syncKeys(ex);
      return;
    }
    final PlatformerGame? p = _plat;
    if (p == null) return;
    if (id == 'left' || id == 'right') {
      // tombol arah lain masih ditahan → tetap berjalan ke arah itu
      p.setMove(_pressed.value.contains('left') ? -1 : (_pressed.value.contains('right') ? 1 : 0));
    }
    if (id == 'jump') p.jumpUp();
  }

  Widget _controls(BuildContext context) {
    final Size sz = MediaQuery.sizeOf(context);
    return ArcadePad(kind: _padKind, pressed: _pressed, onDown: _padDown, onUp: _padUp, onStick: _onStick, compact: sz.height < 520);
  }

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
    AddonSfx.instance.play(ok ? 'good' : 'bad');
    ok ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    Future<void>.delayed(const Duration(milliseconds: 850), () {
      if (mounted) widget.onDone(ok);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ArcadeRound r = widget.round;
    return ColoredBox(
      color: const Color(0x66EEF0FA),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: FxEnter(
              child: FxPanel(
                ticks: true,
                cut: 14,
                color: Fx.glassHi,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: ValueListenableBuilder<int?>(
                  valueListenable: _picked,
                  builder: (_, p, __) => Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            alignment: Alignment.center,
                            decoration: ShapeDecoration(color: const Color(0xFFFFE7B8), shape: Fx.cut(6)),
                            child: Text('?', style: Fx.mono(14, c: Fx.peachInk)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text('blok soal', style: Fx.label(11))),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (r.image != null) ...[
                        ClipPath(
                          clipper: ShapeBorderClipper(shape: Fx.cut(10)),
                          child: GameMedia(r.image, widget.pack, height: 120, fit: BoxFit.contain),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Text(r.prompt, style: Fx.t(16, w: FontWeight.w500, h: 1.35)),
                      const SizedBox(height: 12),
                      for (int i = 0; i < r.options.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _option(i, p),
                        ),
                      if (p != null)
                        Text(
                          r.options[p].correct ? 'benar · +3 koin' : 'belum tepat · blok jadi abu-abu, ayo lanjut',
                          textAlign: TextAlign.center,
                          style: Fx.label(11, c: r.options[p].correct ? Fx.mintInk : Fx.roseInk),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _option(int i, int? picked) {
    final ArcadeOption o = widget.round.options[i];
    final bool done = picked != null;
    final bool mine = picked == i;
    final Gradient? tint = done && o.correct
        ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE6F9EF), Color(0xFFCDEEDD)])
        : (mine ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF0F2), Color(0xFFFFD9DF)]) : null);
    final Color fg = done && o.correct ? Fx.mintInk : (mine ? Fx.roseInk : Fx.ink);
    return FxPressable(
      onTap: done ? null : () => _pick(i),
      shape: Fx.cut(8, rimLight: true),
      tint: tint,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFECEFFC)),
              child: Text(String.fromCharCode(65 + i), style: Fx.mono(12, c: Fx.periText)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(o.label.isNotEmpty ? o.label : o.emoji, style: Fx.t(14.5, c: fg))),
            if (done && o.correct) const Icon(Icons.check_rounded, size: 18, color: Fx.mintInk),
            if (mine && !o.correct) const Icon(Icons.close_rounded, size: 18, color: Fx.roseInk),
          ],
        ),
      ),
    );
  }
}
