// ============================================================================
// HUD ARCADE 3D — layar penuh, gaya pastel bersih (panel kaca putih, bayangan
// halus, tanpa garis tepi tajam). Semua lewat ValueNotifier/ListenableBuilder,
// tanpa setState.
//   • bermain : poin + kristal + combo, energi, panel soal + cincin waktu,
//               tombol suara & jeda, progres soal, petunjuk keyboard
//   • siap    : kartu mulai (karakter terlihat dari depan di belakangnya)
//   • jeda    : latar diburamkan + ringkasan + lanjut / ulang / keluar
//   • selesai : bintang, angka hasil, rekap jawaban, main lagi
// Tata letak menyesuaikan HP tegak (portrait) maupun layar lebar.
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';

import '../../games/game_kit.dart';
import '../../labs/wb/utils/english/english_voice.dart';
import '../play_music.dart';
import 'arcade_core.dart';

class _P {
  static const Color ink = Color(0xFF2B3150);
  static const Color body = Color(0xFF4A5175);
  static const Color sub = Color(0xFF6B7290);
  static const Color glass = Color(0xD9FFFFFF);
  static const Color glassSoft = Color(0xB8FFFFFF);
  static const Color tile = Color(0xFFF4F6FF);
  static const Color track = Color(0xFFE6E9F8);
  static const Color peri = Color(0xFFAAB6FF);
  static const Color periInk = Color(0xFF1F2A5C);
  static const Color periText = Color(0xFF4B57B8);
  static const Color lilac = Color(0xFFEBE6FF);
  static const Color lilacInk = Color(0xFF4B3F99);
  static const Color mint = Color(0xFFD9F5E9);
  static const Color mintInk = Color(0xFF1F5C45);
  static const Color mintGlow = Color(0xFF96E2C4);
  static const Color rose = Color(0xFFFFE1E6);
  static const Color roseInk = Color(0xFF8A2F43);
  static const Color roseGlow = Color(0xFFFFB0BE);
  static const Color peach = Color(0xFFFFCF96);
  static const Color peachInk = Color(0xFF8A5A1C);
  static const Color star = Color(0xFFFFC56E);
  static const List<BoxShadow> shadow = [BoxShadow(color: Color(0x17505A8C), blurRadius: 24, offset: Offset(0, 8))];
}

TextStyle _t(double s, {Color c = _P.ink, FontWeight w = FontWeight.w400, double? h}) => TextStyle(fontSize: s, color: c, fontWeight: w, height: h, decoration: TextDecoration.none, letterSpacing: 0);

String _fmt(int n) {
  final String s = n.abs().toString();
  final StringBuffer b = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return n < 0 ? '-$b' : b.toString();
}

Widget _glass({required Widget child, EdgeInsets padding = const EdgeInsets.all(12), double radius = 16, Color color = _P.glass, double? width}) => Container(
  width: width,
  padding: padding,
  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius), boxShadow: _P.shadow),
  child: child,
);

class _Btn extends StatelessWidget {
  const _Btn(this.label, {required this.onTap, this.icon, this.primary = false, this.expand = false, this.height = 48});
  final String label;
  final IconData? icon;
  final bool primary, expand;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color fg = primary ? _P.periInk : _P.body;
    final Widget row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 8)],
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(14, c: fg, w: primary ? FontWeight.w500 : FontWeight.w400))),
      ],
    );
    return Material(
      color: primary ? _P.peri : _P.glass,
      borderRadius: BorderRadius.circular(14),
      elevation: 0,
      shadowColor: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), boxShadow: primary ? const [] : _P.shadow),
          child: row,
        ),
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn(this.icon, {required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: _P.glass,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 20, color: _P.body)),
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {this.bg = _P.tile, this.fg = _P.body});
  final String text;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
    child: Text(text, style: _t(12, c: fg)),
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.color = _P.ink});
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
    decoration: BoxDecoration(color: _P.tile, borderRadius: BorderRadius.circular(14)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: _t(11, c: _P.sub)),
        const SizedBox(height: 2),
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(18, c: color, w: FontWeight.w500)),
      ],
    ),
  );
}

class _Gem extends StatelessWidget {
  const _Gem({this.size = 13});
  final double size;
  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: math.pi / 4,
    child: Container(
      width: size * 0.72,
      height: size * 0.72,
      decoration: BoxDecoration(color: const Color(0xFFF5A8C8), borderRadius: BorderRadius.circular(2)),
    ),
  );
}

class _Ring extends CustomPainter {
  _Ring(this.v);
  final double v;
  @override
  void paint(Canvas c, Size s) {
    final Rect r = (Offset.zero & s).deflate(3);
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    c.drawArc(r, 0, math.pi * 2, false, p..color = _P.track);
    if (v > 0) c.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, p..color = v < 0.25 ? _P.roseGlow : _P.peri);
  }

  @override
  bool shouldRepaint(_Ring o) => (o.v - v).abs() > 0.004;
}

// ============================================================================
class Arcade3DHud extends StatelessWidget {
  const Arcade3DHud({
    super.key,
    required this.state,
    required this.rules,
    required this.rounds,
    required this.title,
    required this.howTo,
    required this.pack,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onLeave,
  });

  final ArcadeState state;
  final ArcadeRules rules;
  final int rounds;
  final String title, howTo;
  final AddonPack pack;
  final VoidCallback onStart, onPause, onResume, onLeave;

  static bool get keyboard => kIsWeb || defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.windows || defaultTargetPlatform == TargetPlatform.linux;

  int get _points => state.score.value * 100 + state.coins.value * 10;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final bool portrait = box.maxHeight > box.maxWidth;
        return ValueListenableBuilder<ArcadeStatus>(
          valueListenable: state.status,
          builder: (_, s, __) => Stack(
            fit: StackFit.expand,
            children: [
              _pulseGlow(),
              if (s == ArcadeStatus.playing || s == ArcadeStatus.paused) _play(portrait, box.maxWidth),
              if (s == ArcadeStatus.ready) _ready(portrait),
              if (s == ArcadeStatus.paused) _paused(),
              if (s == ArcadeStatus.over) _result(portrait),
            ],
          ),
        );
      },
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
                    colors: [const Color(0x00FFFFFF), (p.good ? _P.mintGlow : _P.roseGlow).withValues(alpha: 0.5 * v)],
                    stops: const [0.62, 1],
                  ),
                ),
              ),
            ),
    ),
  );

  // ------------------------------------------------------------------ HUD bermain
  Widget _play(bool portrait, double width) {
    final Widget question = _question(portrait);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _score(portrait),
                    if (!portrait) ...[
                      const SizedBox(width: 14),
                      Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 540), child: question))),
                      const SizedBox(width: 14),
                    ] else
                      const Spacer(),
                    _corner(),
                  ],
                ),
                if (portrait) ...[const SizedBox(height: 10), question],
                const SizedBox(height: 10),
                _pulseChip(),
                const Spacer(),
                Center(child: _progress(math.min(420, width - 28))),
              ],
            ),
            if (keyboard && !portrait)
              Positioned(
                left: 0,
                bottom: 0,
                child: _glass(
                  color: _P.glassSoft,
                  radius: 12,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text('← → pindah jalur · ↑ atau spasi lompat · Esc jeda', style: _t(12, c: _P.body)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _score(bool portrait) {
    return SizedBox(
      width: portrait ? 176 : 220,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _glass(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
            child: ListenableBuilder(
              listenable: Listenable.merge([state.score, state.coins, state.combo]),
              builder: (_, __) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('poin', style: _t(12, c: _P.sub)),
                      const Spacer(),
                      Text(_fmt(_points), style: _t(portrait ? 20 : 24, w: FontWeight.w500)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const _Gem(),
                      const SizedBox(width: 6),
                      Text('${state.coins.value}', style: _t(13, c: _P.peachInk)),
                      const Spacer(),
                      if (state.combo.value >= 2) _Chip('combo x${state.combo.value}', bg: _P.lilac, fg: _P.lilacInk),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (rules.lives > 0 || rules.timeLimit > 0) ...[
            const SizedBox(height: 8),
            _glass(
              color: _P.glassSoft,
              radius: 14,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                children: [
                  if (rules.lives > 0) ...[
                    Text('energi', style: _t(12, c: _P.sub)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ValueListenableBuilder<int>(
                        valueListenable: state.lives,
                        builder: (_, l, __) => Row(
                          children: [
                            for (int i = 0; i < rules.lives; i++) ...[
                              if (i > 0) const SizedBox(width: 5),
                              Expanded(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  height: 8,
                                  decoration: BoxDecoration(color: i < l ? _P.peri : _P.track, borderRadius: BorderRadius.circular(4)),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (rules.timeLimit > 0) ...[
                    if (rules.lives > 0) const SizedBox(width: 10) else const Spacer(),
                    ValueListenableBuilder<int>(
                      valueListenable: state.time,
                      builder: (_, s, __) => Text('${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}', style: _t(13, c: s <= 10 ? _P.roseInk : _P.ink)),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _question(bool portrait) {
    return _glass(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: ListenableBuilder(
        listenable: Listenable.merge([state.round, state.roundNo]),
        builder: (_, __) {
          final ArcadeRound? r = state.round.value;
          if (r == null) return const SizedBox(height: 48);
          return Row(
            children: [
              if (r.image != null) ...[
                ClipRRect(borderRadius: BorderRadius.circular(10), child: GameMedia(r.image, pack, width: 48, height: 48, fit: BoxFit.cover)),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('soal ${state.roundNo.value} dari $rounds', style: _t(12, c: _P.periText)),
                    const SizedBox(height: 3),
                    Text(r.prompt, maxLines: 3, overflow: TextOverflow.ellipsis, style: _t(portrait ? 15 : 16.5, h: 1.3)),
                  ],
                ),
              ),
              if (r.speak != null)
                IconButton(
                  tooltip: 'Dengar lagi',
                  onPressed: () => EnglishVoice.instance.speak(r.speak!),
                  icon: const Icon(Icons.volume_up_rounded, size: 20, color: _P.body),
                ),
              const SizedBox(width: 6),
              SizedBox(
                width: 40,
                height: 40,
                child: ValueListenableBuilder<double>(
                  valueListenable: state.clock,
                  builder: (_, v, __) => CustomPaint(painter: _Ring(v)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _corner() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        decoration: BoxDecoration(color: _P.glass, borderRadius: BorderRadius.circular(14)),
        child: const PlayMuteButton(size: 44),
      ),
      const SizedBox(width: 8),
      _IconBtn(Icons.pause_rounded, tooltip: 'Jeda (Esc)', onTap: onPause),
    ],
  );

  Widget _pulseChip() => SizedBox(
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
                  decoration: BoxDecoration(color: p.good ? _P.mint : _P.rose, borderRadius: BorderRadius.circular(999), boxShadow: _P.shadow),
                  child: Text(p.label, style: _t(13, c: p.good ? _P.mintInk : _P.roseInk)),
                ),
              ),
            ),
    ),
  );

  Widget _progress(double w) => _glass(
    width: w,
    color: _P.glassSoft,
    radius: 14,
    padding: const EdgeInsets.fromLTRB(16, 9, 16, 11),
    child: ListenableBuilder(
      listenable: Listenable.merge([state.roundNo, state.clock, state.meter]),
      builder: (_, __) {
        final int n = state.roundNo.value;
        final double f = rounds <= 0 ? 0 : (((n - 1).clamp(0, rounds) + (1 - state.clock.value)) / rounds).clamp(0.0, 1.0);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text('soal $n/$rounds', style: _t(12, c: _P.sub)),
                const Spacer(),
                Text('${state.meter.value.round()} m', style: _t(12, c: _P.ink)),
              ],
            ),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: _P.track),
                    FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: f, child: const ColoredBox(color: _P.peri)),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  // ------------------------------------------------------------------ siap
  Widget _ready(bool portrait) {
    final Widget card = _glass(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('arcade 3D', style: _t(12, c: _P.periText)),
          const SizedBox(height: 4),
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(portrait ? 20 : 24, w: FontWeight.w500, h: 1.2)),
          const SizedBox(height: 8),
          Text(howTo, style: _t(13.5, c: _P.body, h: 1.5)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _Chip('$rounds soal'),
              if (rules.lives > 0) _Chip('${rules.lives} energi'),
              if (rules.timeLimit > 0) _Chip('${rules.timeLimit.round()} detik'),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _Btn('Mulai', icon: Icons.play_arrow_rounded, primary: true, expand: true, height: 52, onTap: onStart)),
              const SizedBox(width: 10),
              _Btn('Kembali', height: 52, onTap: onLeave),
            ],
          ),
          if (keyboard) ...[
            const SizedBox(height: 12),
            Text('Keyboard: ← → atau A D pindah jalur, ↑ W atau spasi lompat, Esc jeda. Enter untuk mulai.', style: _t(12, c: _P.sub, h: 1.45)),
          ] else ...[
            const SizedBox(height: 12),
            Text('Geser kiri/kanan untuk pindah jalur, geser ke atas atau ketuk tengah untuk melompat.', style: _t(12, c: _P.sub, h: 1.45)),
          ],
        ],
      ),
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Align(
          alignment: portrait ? Alignment.bottomCenter : Alignment.centerLeft,
          child: ConstrainedBox(constraints: BoxConstraints(maxWidth: portrait ? 520 : 400), child: SingleChildScrollView(child: card)),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ jeda
  Widget _paused() {
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: ColoredBox(
          color: const Color(0x55EEF0FA),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: _glass(
                  width: 380,
                  radius: 22,
                  color: const Color(0xF0FFFFFF),
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('permainan dijeda', style: _t(12, c: _P.periText)),
                      const SizedBox(height: 4),
                      Text('Istirahat sebentar', style: _t(22, w: FontWeight.w500)),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(child: _Stat('poin', _fmt(_points))),
                          const SizedBox(width: 8),
                          Expanded(child: _Stat('soal', '${state.roundNo.value}/$rounds')),
                          const SizedBox(width: 8),
                          Expanded(child: _Stat('kristal', '${state.coins.value}', color: _P.peachInk)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _Btn('Lanjutkan', icon: Icons.play_arrow_rounded, primary: true, expand: true, onTap: onResume),
                      const SizedBox(height: 8),
                      _Btn('Ulangi dari awal', icon: Icons.replay_rounded, expand: true, onTap: onStart),
                      const SizedBox(height: 8),
                      _Btn('Keluar', icon: Icons.logout_rounded, expand: true, onTap: onLeave),
                      const SizedBox(height: 14),
                      const Divider(height: 1, color: Color(0xFFECEEFA)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text('Musik & suara', style: _t(13, c: _P.body)),
                          const Spacer(),
                          const PlayMuteButton(size: 40),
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
    );
  }

  // ------------------------------------------------------------------ hasil
  Widget _result(bool portrait) {
    final int s = state.score.value;
    final int tot = math.max(state.total.value, s);
    final int stars = GameOutcome.starsFor(s, tot);
    final String msg = stars == 3 ? 'Luar biasa, sempurna' : (stars == 2 ? 'Hebat, hampir sempurna' : (stars == 1 ? 'Lumayan, ayo coba lagi' : 'Jangan menyerah, coba lagi'));
    final List<ArcadeAnswer> ans = state.answers;
    final List<ArcadeAnswer> show = [...ans.where((a) => !a.ok), ...ans.where((a) => a.ok)].take(4).toList();
    final Widget card = _glass(
      radius: 22,
      color: const Color(0xF2FFFFFF),
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              for (int i = 0; i < 3; i++) Icon(Icons.star_rounded, size: 34, color: i < stars ? _P.star : _P.track),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('misi selesai', style: _t(12, c: _P.periText)),
                    Text(msg, maxLines: 2, style: _t(portrait ? 18 : 21, w: FontWeight.w500, h: 1.2)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: portrait ? 2 : 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: portrait ? 2.4 : 1.45,
            children: [
              _Stat('benar', '$s/$tot', color: _P.mintInk),
              _Stat('kristal', '${state.coins.value}', color: _P.peachInk),
              _Stat('combo', 'x${state.bestCombo}', color: _P.lilacInk),
              _Stat('jarak', '${state.meter.value.round()} m'),
            ],
          ),
          if (show.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('rekap jawaban', style: _t(12, c: _P.sub)),
            const SizedBox(height: 6),
            for (final ArcadeAnswer a in show)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
                decoration: BoxDecoration(color: _P.tile, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    Icon(a.ok ? Icons.check_rounded : Icons.close_rounded, size: 18, color: a.ok ? const Color(0xFF3FAE84) : const Color(0xFFE0647A)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(a.prompt, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(13, c: _P.ink))),
                    const SizedBox(width: 8),
                    Text(a.ok ? a.right : (a.picked.isEmpty ? '→ ${a.right}' : '${a.picked} → ${a.right}'), style: _t(12.5, c: a.ok ? _P.mintInk : _P.roseInk)),
                  ],
                ),
              ),
            if (ans.length > show.length) Text('dan ${ans.length - show.length} soal lainnya', style: _t(12, c: _P.sub)),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _Btn('Main lagi', icon: Icons.replay_rounded, primary: true, expand: true, height: 50, onTap: onStart)),
              const SizedBox(width: 10),
              _Btn('Selesai', icon: Icons.check_rounded, height: 50, onTap: onLeave),
            ],
          ),
        ],
      ),
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Align(
          alignment: portrait ? Alignment.bottomCenter : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: portrait ? 520 : 460, maxHeight: double.infinity),
            child: SingleChildScrollView(child: card),
          ),
        ),
      ),
    );
  }
}
