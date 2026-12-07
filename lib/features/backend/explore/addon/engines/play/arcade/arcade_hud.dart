// ============================================================================
// HUD ARCADE — futuristik lembut (lihat arcade_fx.dart), dipakai SEMUA
// template arcade. Tanpa setState: ValueNotifier/ListenableBuilder.
//
//   [◁][ poin 01.240 ◆ 36 x3 ][ energi ▰▰▱ ][ waktu 0:42 ]     [♪][❚❚]
//   [ soal 04 / 10 ·······································  ◔ ]
//   [ Planet manakah yang paling dekat dengan Matahari?          ]
//   [ ▔▔▔▔▔▔▔▔▔▔ garis cahaya progres ▔▔▔▔▔▔▔▔                  ]
//   ─────────────── arena ───────────────
//   [◀ A][▶ D]                                      ( ⤒ spasi )
//
// Dialog: kartu misi (siap), jeda (latar buram), hasil (lencana S/A/B/C).
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';

import '../../games/game_kit.dart';
import '../../labs/wb/utils/english/english_voice.dart';
import '../play_music.dart';
import 'arcade_controls.dart';
import 'arcade_core.dart';
import 'arcade_fx.dart';

class _Ring extends CustomPainter {
  _Ring(this.v);
  final double v;
  static const SweepGradient _grad = SweepGradient(colors: [Fx.peri, Fx.pink, Fx.mintLine, Fx.peri], transform: GradientRotation(-math.pi / 2));

  @override
  void paint(Canvas c, Size s) {
    final Rect r = (Offset.zero & s).deflate(2.5);
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    c.drawArc(r, 0, math.pi * 2, false, p..color = Fx.track);
    if (v > 0) {
      p.shader = _grad.createShader(r);
      c.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, p);
    }
  }

  @override
  bool shouldRepaint(_Ring o) => (o.v - v).abs() > 0.004;
}

class _Gem extends StatelessWidget {
  const _Gem();
  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: math.pi / 4,
    child: Container(width: 8, height: 8, color: Fx.pink),
  );
}

// ============================================================================
class ArcadeHud extends StatelessWidget {
  const ArcadeHud({
    super.key,
    required this.state,
    required this.rules,
    required this.rounds,
    required this.template,
    required this.title,
    required this.howTo,
    required this.pack,
    required this.coins,
    required this.is3D,
    required this.padKind,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onLeave,
    this.controls,
    this.liveTop,
    this.liveBottom,
    this.readyExtra,
    this.resultTiles,
    this.coinWord,
  });

  final ArcadeState state;
  final ArcadeRules rules;
  final int rounds;
  final String template, title, howTo;
  final AddonPack pack;

  /// Template mengumpulkan koin/kristal.
  final bool coins;

  /// 3D: bagian atas & tombol kontrol melayang di atas adegan.
  final bool is3D;
  final PadKind padKind;

  /// Tombol kontrol layar (3D: ditampilkan HUD; 2D: dipasang layar di bawah arena).
  final Widget? controls;
  final VoidCallback onStart, onPause, onResume, onLeave;

  /// Pengganti kartu soal saat bermain (mis. kartu misi Jelajah 3D).
  final Widget? liveTop;

  /// Ditaruh tepat di atas tombol kontrol saat bermain (mis. ajakan "dekat …").
  final Widget? liveBottom;

  /// Tambahan di kartu misi sebelum tombol mulai (mis. pilihan mode).
  final Widget? readyExtra;

  /// Ubin tambahan di layar hasil (dibangun saat hasil tampil).
  final List<Widget> Function()? resultTiles;

  /// Nama koleksi (bawaan: kristal / koin).
  final String? coinWord;

  static bool get keyboard => kIsWeb || defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.windows || defaultTargetPlatform == TargetPlatform.linux;

  int get _points => state.score.value * 100 + (coins ? state.coins.value * 10 : 0);
  bool get _hasQuestion => template != 'platformer';
  bool get _counted => template != 'catcher' && template != 'platformer' && template != 'explorer3d';
  String get _coinWord => coinWord ?? (is3D ? 'kristal' : 'koin');

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final bool portrait = box.maxHeight > box.maxWidth;
        return ValueListenableBuilder<ArcadeStatus>(
          valueListenable: state.status,
          builder: (_, s, __) {
            final bool live = s == ArcadeStatus.playing || s == ArcadeStatus.paused;
            return Stack(
              fit: StackFit.expand,
              children: [
                _pulseGlow(),
                if (live && is3D)
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [top(portrait), const SizedBox(height: 8), _pulseChip()]),
                    ),
                  ),
                if (live && is3D && (controls != null || liveBottom != null))
                  SafeArea(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (liveBottom != null) Center(child: liveBottom),
                            if (liveBottom != null && controls != null) const SizedBox(height: 10),
                            if (controls != null) controls!,
                          ],
                        ),
                      ),
                    ),
                  ),
                if (live && !is3D) Align(alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.only(top: 8), child: _pulseChip())),
                if (s == ArcadeStatus.ready) _ready(portrait),
                if (s == ArcadeStatus.paused) _paused(),
                if (s == ArcadeStatus.over) _result(portrait),
                // tombol kembali melayang di kiri atas (saat menunggu & di layar hasil)
                if (!live)
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Align(alignment: Alignment.topLeft, child: FxIconButton(Icons.arrow_back_rounded, tooltip: 'Kembali', onTap: onLeave)),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  // ------------------------------------------------------------------ bagian atas
  /// Bilah status + kartu soal. Dipakai di atas arena (2D) atau melayang (3D).
  Widget top(bool portrait) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _bar(),
        if (_hasQuestion) ...[
          const SizedBox(height: 8),
          Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 600), child: liveTop ?? _question(portrait))),
        ],
      ],
    );
  }

  Widget _bar() {
    return Row(
      children: [
        FxIconButton(Icons.arrow_back_rounded, tooltip: 'Kembali', onTap: onLeave),
        const SizedBox(width: 8),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            // tidak pernah meluap: diperkecil bila layar sangat sempit
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FxPanel(
                    height: 38,
                    cut: 8,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListenableBuilder(
                      listenable: Listenable.merge([state.score, state.coins, state.combo]),
                      builder: (_, __) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('poin', style: Fx.label(10.5, c: Fx.sub)),
                          const SizedBox(width: 7),
                          FxCount(_points, pad: 5, style: Fx.mono(15)),
                          if (coins) ...[
                            const SizedBox(width: 12),
                            const _Gem(),
                            const SizedBox(width: 6),
                            FxCount(state.coins.value, pad: 2, style: Fx.mono(13, c: Fx.peachInk)),
                          ],
                          if (state.combo.value >= 2) ...[
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: ShapeDecoration(color: Fx.lilac, shape: Fx.cut(4)),
                              child: Text('x${state.combo.value}', style: Fx.mono(12, c: Fx.lilacInk)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (rules.lives > 0) ...[
                    const SizedBox(width: 6),
                    FxPanel(
                      height: 38,
                      cut: 8,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: ValueListenableBuilder<int>(
                        valueListenable: state.lives,
                        builder: (_, l, __) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (int i = 0; i < rules.lives; i++) ...[
                              if (i > 0) const SizedBox(width: 3),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                width: rules.lives > 4 ? 8 : 14,
                                height: 8,
                                decoration: ShapeDecoration(color: i < l ? Fx.peri : Fx.track, shape: Fx.cut(2.5)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (rules.timeLimit > 0) ...[
                    const SizedBox(width: 6),
                    FxPanel(
                      height: 38,
                      cut: 8,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: ValueListenableBuilder<int>(
                        valueListenable: state.time,
                        builder: (_, s, __) => Text('${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}', style: Fx.mono(14, c: s <= 10 ? Fx.roseInk : Fx.ink)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(color: Fx.glass, shape: Fx.cut(7), clipBehavior: Clip.antiAlias, child: const PlayMuteButton(size: 38)),
        ValueListenableBuilder<ArcadeStatus>(
          valueListenable: state.status,
          builder: (_, s, __) => s == ArcadeStatus.playing
              ? Padding(padding: const EdgeInsets.only(left: 6), child: FxIconButton(Icons.pause_rounded, tooltip: 'Jeda (Esc)', onTap: onPause))
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _question(bool portrait) {
    return FxPanel(
      cut: 10,
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 0),
      child: ListenableBuilder(
        listenable: Listenable.merge([state.round, state.roundNo, state.legend]),
        builder: (_, __) {
          final ArcadeRound? r = state.round.value;
          final List<String> legend = state.legend.value;
          final int n = state.roundNo.value;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (r?.image != null) ...[
                    ClipPath(clipper: ShapeBorderClipper(shape: Fx.cut(7)), child: GameMedia(r!.image, pack, width: 42, height: 42, fit: BoxFit.cover)),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (r != null && _counted) Text('soal ${n.toString().padLeft(2, '0')} / ${rounds.toString().padLeft(2, '0')}', style: Fx.label(10.5)),
                        if (r != null && _counted) const SizedBox(height: 3),
                        Text(r?.prompt ?? title, maxLines: 3, overflow: TextOverflow.ellipsis, style: Fx.t(portrait ? 15 : 16, h: 1.3)),
                        if (legend.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 5,
                            runSpacing: 5,
                            children: [
                              for (final String l in legend)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: ShapeDecoration(color: Fx.tile, shape: Fx.cut(4)),
                                  child: Text(l, style: Fx.t(12, c: Fx.body)),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (r?.speak != null)
                    IconButton(
                      tooltip: 'Dengar lagi',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => EnglishVoice.instance.speak(r!.speak!),
                      icon: const Icon(Icons.volume_up_rounded, size: 20, color: Fx.body),
                    ),
                  if (is3D) ...[
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: RepaintBoundary(
                        child: ValueListenableBuilder<double>(
                          valueListenable: state.clock,
                          builder: (_, v, __) => CustomPaint(painter: _Ring(v)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              if (_counted)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: RepaintBoundary(
                    child: ValueListenableBuilder<double>(
                      valueListenable: state.clock,
                      builder: (_, c, __) {
                        final double part = is3D ? (1 - c) : 0;
                        final double f = rounds <= 0 ? 0 : (((n - 1).clamp(0, rounds) + part) / rounds).clamp(0.0, 1.0);
                        return FxGlowLine(value: f);
                      },
                    ),
                  ),
                )
              else
                const SizedBox(height: 2),
            ],
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------------ kilatan benar / salah
  Widget _pulseGlow() => IgnorePointer(
    child: ValueListenableBuilder<ArcadePulse?>(
      valueListenable: state.pulse,
      builder: (_, p, __) => p == null
          ? const SizedBox.shrink()
          : TweenAnimationBuilder<double>(
              key: ObjectKey(p),
              tween: Tween<double>(begin: 1, end: 0),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOut,
              builder: (_, v, __) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 1.05,
                    colors: [const Color(0x00FFFFFF), (p.good ? Fx.mintGlow : Fx.roseGlow).withValues(alpha: 0.5 * v)],
                    stops: const [0.62, 1],
                  ),
                ),
              ),
            ),
    ),
  );

  Widget _pulseChip() => IgnorePointer(
    child: SizedBox(
      height: 30,
      child: ValueListenableBuilder<ArcadePulse?>(
        valueListenable: state.pulse,
        builder: (_, p, __) => p == null || p.label.isEmpty
            ? const SizedBox.shrink()
            : TweenAnimationBuilder<double>(
                key: ObjectKey(p),
                tween: Tween<double>(begin: 1, end: 0),
                duration: const Duration(milliseconds: 1700),
                builder: (_, v, child) => Opacity(opacity: (v * 2.2).clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, (1 - v) * -6), child: child)),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: ShapeDecoration(color: p.good ? Fx.mint : Fx.rose, shape: Fx.cut(6), shadows: Fx.shadow),
                    child: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Fx.t(13, c: p.good ? Fx.mintInk : Fx.roseInk)),
                  ),
                ),
              ),
      ),
    ),
  );

  // ------------------------------------------------------------------ dialog: kartu misi
  Widget _keysLegend() {
    Widget item(List<String> keys, String what) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final String k in keys) ...[FxKey(k), const SizedBox(width: 3)],
        const SizedBox(width: 3),
        Text(what, style: Fx.t(12, c: Fx.sub)),
      ],
    );
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: [
        switch (padKind) {
          PadKind.lanes => item(['A', 'D'], 'pindah'),
          PadKind.lanesJump => item(['A', 'D'], template == 'platformer' ? 'jalan' : 'jalur'),
          PadKind.dpad => item(['W', 'A', 'S', 'D'], 'gerak'),
          PadKind.stick => item(['W', 'A', 'S', 'D'], 'jalan'),
          PadKind.none => item(['klik'], 'pilih jawaban'),
        },
        if (padKind == PadKind.lanesJump || padKind == PadKind.stick) item(['spasi'], 'lompat'),
        if (padKind == PadKind.stick) item(['E'], 'ambil / buka'),
        if (padKind == PadKind.stick) item(['Z', 'C'], 'putar kamera'),
        if (padKind == PadKind.stick) item(['Q'], 'pusatkan kamera'),
        if (padKind == PadKind.stick) item(['1', '4'], 'jawab peti'),
        item(['esc'], 'jeda'),
      ],
    );
  }

  Widget _ready(bool portrait) {
    final Widget card = FxPanel(
      ticks: true,
      cut: 14,
      color: Fx.glassHi,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FxEnter(
            child: Row(
              children: [
                Container(width: 18, height: 3, decoration: const BoxDecoration(gradient: LinearGradient(colors: Fx.glow))),
                const SizedBox(width: 8),
                Text(is3D ? 'misi · arcade 3D' : 'misi · arcade', style: Fx.label(11)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          FxEnter(delay: 60, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Fx.t(portrait ? 21 : 24, w: FontWeight.w500, h: 1.2))),
          const SizedBox(height: 8),
          FxEnter(delay: 110, child: Text(howTo, style: Fx.t(13.5, c: Fx.body, h: 1.5))),
          if (readyExtra != null) ...[const SizedBox(height: 12), FxEnter(delay: 135, child: readyExtra!)],
          const SizedBox(height: 14),
          FxEnter(
            delay: 160,
            child: Row(
              children: [
                if (_counted) Expanded(child: FxTile('soal', text: rounds.toString().padLeft(2, '0'))),
                if (_counted && (rules.lives > 0 || rules.timeLimit > 0)) const SizedBox(width: 8),
                if (rules.lives > 0) Expanded(child: FxTile('energi', text: '${rules.lives}')),
                if (rules.lives > 0 && rules.timeLimit > 0) const SizedBox(width: 8),
                if (rules.timeLimit > 0) Expanded(child: FxTile('waktu', text: '${rules.timeLimit.round()} s')),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FxEnter(
            delay: 210,
            child: Row(
              children: [
                Expanded(child: FxButton('Mulai misi', icon: Icons.play_arrow_rounded, primary: true, expand: true, height: 50, keyHint: keyboard ? 'enter' : null, onTap: onStart)),
                const SizedBox(width: 8),
                FxButton('Kembali', height: 50, onTap: onLeave),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FxEnter(delay: 260, child: _keysLegend()),
        ],
      ),
    );
    final Alignment at = !is3D ? Alignment.center : (portrait ? Alignment.bottomCenter : Alignment.centerLeft);
    return ColoredBox(
      color: is3D ? const Color(0x00000000) : const Color(0x40EEF0FA),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 58, 14, 14),
          child: Align(
            alignment: at,
            child: ConstrainedBox(constraints: BoxConstraints(maxWidth: portrait ? 480 : 420), child: SingleChildScrollView(child: card)),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ dialog: jeda
  Widget _paused() {
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: ColoredBox(
          color: const Color(0x59EEF0FA),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: FxEnter(
                    child: FxPanel(
                      ticks: true,
                      cut: 14,
                      color: Fx.glassHi,
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Container(width: 8, height: 8, decoration: ShapeDecoration(color: Fx.peri, shape: Fx.cut(2))),
                              const SizedBox(width: 8),
                              Text('sistem dijeda', style: Fx.label(11)),
                              const Spacer(),
                              if (keyboard) const FxKey('esc'),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('Istirahat sebentar', style: Fx.t(21, w: FontWeight.w500)),
                          const SizedBox(height: 12),
                          _statRows(false, [
                            FxTile('poin', text: Fx.digits(_points, pad: 5)),
                            if (_counted) FxTile('soal', text: '${state.roundNo.value.toString().padLeft(2, '0')}/${rounds.toString().padLeft(2, '0')}') else FxTile('benar', text: '${state.score.value}'),
                            if (coins) FxTile(_coinWord, text: '${state.coins.value}', color: Fx.peachInk),
                          ]),
                          const SizedBox(height: 14),
                          FxButton('Lanjutkan', icon: Icons.play_arrow_rounded, primary: true, expand: true, keyHint: keyboard ? 'esc' : null, onTap: onResume),
                          const SizedBox(height: 8),
                          FxButton('Ulangi dari awal', icon: Icons.replay_rounded, expand: true, keyHint: keyboard ? 'R' : null, onTap: onStart),
                          const SizedBox(height: 8),
                          FxButton('Keluar', icon: Icons.logout_rounded, expand: true, onTap: onLeave),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Text('musik & suara', style: Fx.label(10.5, c: Fx.sub)),
                              const Spacer(),
                              Material(color: Fx.tile, shape: Fx.cut(7), clipBehavior: Clip.antiAlias, child: const PlayMuteButton(size: 36)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Kotak angka: 2 per baris di HP tegak, satu baris di layar lebar
  /// (tanpa tinggi tetap → tidak meluap).
  Widget _statRows(bool portrait, List<Widget> items) {
    Widget row(List<Widget> l) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < l.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: l[i])],
      ],
    );
    if (items.length <= 3) return row(items);
    final int per = portrait ? 2 : 3;
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < items.length; i += per) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 8));
      rows.add(row(items.sublist(i, math.min(i + per, items.length))));
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }

  // ------------------------------------------------------------------ dialog: hasil
  Widget _result(bool portrait) {
    final int s = state.score.value;
    final int tot = math.max(state.total.value, s);
    final int stars = GameOutcome.starsFor(s, tot);
    final String rank = FxRank.of(s, tot);
    final String msg = switch (rank) {
      'S' => 'Luar biasa, sempurna',
      'A' => 'Hebat, hampir sempurna',
      'B' => 'Bagus, sedikit lagi',
      _ => 'Ayo coba lagi',
    };
    final List<ArcadeAnswer> ans = state.answers;
    final List<ArcadeAnswer> show = [...ans.where((a) => !a.ok), ...ans.where((a) => a.ok)].take(4).toList();
    final Widget card = FxPanel(
      ticks: true,
      cut: 14,
      color: Fx.glassHi,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              FxRank(rank, size: portrait ? 60 : 68),
              const SizedBox(width: 14),
              Expanded(
                child: FxEnter(
                  delay: 120,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('misi selesai · peringkat $rank', style: Fx.label(10.5)),
                      const SizedBox(height: 3),
                      Text(msg, maxLines: 2, style: Fx.t(portrait ? 18 : 21, w: FontWeight.w500, h: 1.2)),
                      const SizedBox(height: 4),
                      Row(children: [for (int i = 0; i < 3; i++) Icon(Icons.star_rounded, size: 20, color: i < stars ? Fx.star : Fx.track)]),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FxEnter(
            delay: 200,
            child: _statRows(portrait, [
              FxTile('benar', text: '$s/$tot', color: Fx.mintInk),
              FxTile('poin', value: _points),
              if (coins) FxTile(_coinWord, value: state.coins.value, color: Fx.peachInk),
              FxTile('combo', text: 'x${state.bestCombo}', color: Fx.lilacInk),
              if (state.meter.value > 0) FxTile('jarak', value: state.meter.value.round(), suffix: ' m'),
              ...?resultTiles?.call(),
            ]),
          ),
          if (show.isNotEmpty) ...[
            const SizedBox(height: 14),
            FxEnter(
              delay: 260,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('rekap jawaban', style: Fx.label(10.5, c: Fx.sub)),
                  const SizedBox(height: 6),
                  for (final ArcadeAnswer a in show)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
                      decoration: ShapeDecoration(color: Fx.tile, shape: Fx.cut(6)),
                      child: Row(
                        children: [
                          Container(width: 3, height: 18, color: a.ok ? Fx.mintGlow : Fx.roseGlow),
                          const SizedBox(width: 10),
                          Expanded(flex: 3, child: Text(a.prompt, maxLines: 1, overflow: TextOverflow.ellipsis, style: Fx.t(13))),
                          const SizedBox(width: 8),
                          Flexible(
                            flex: 2,
                            child: Text(
                              a.ok ? a.right : (a.picked.isEmpty ? '→ ${a.right}' : '${a.picked} → ${a.right}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: Fx.t(12.5, c: a.ok ? Fx.mintInk : Fx.roseInk),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (ans.length > show.length) Text('dan ${ans.length - show.length} soal lainnya', style: Fx.t(12, c: Fx.sub)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          FxEnter(
            delay: 320,
            child: Row(
              children: [
                Expanded(child: FxButton('Main lagi', icon: Icons.replay_rounded, primary: true, expand: true, height: 48, keyHint: keyboard ? 'enter' : null, onTap: onStart)),
                const SizedBox(width: 8),
                FxButton('Selesai', icon: Icons.check_rounded, height: 48, onTap: onLeave),
              ],
            ),
          ),
        ],
      ),
    );
    final Alignment at = !is3D ? Alignment.center : (portrait ? Alignment.bottomCenter : Alignment.centerLeft);
    return ColoredBox(
      color: is3D ? const Color(0x00000000) : const Color(0x59EEF0FA),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 58, 14, 14),
          child: Align(
            alignment: at,
            child: ConstrainedBox(constraints: BoxConstraints(maxWidth: portrait ? 480 : 460), child: SingleChildScrollView(child: FxEnter(child: card))),
          ),
        ),
      ),
    );
  }
}
