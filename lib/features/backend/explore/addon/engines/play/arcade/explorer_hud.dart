// ============================================================================
// HUD JELAJAH 3D — kartu misi + peta mini, ajakan "dekat …", peringatan
// penjaga, pilihan mode (pameran / langsung misi), kartu info pameran, dan
// dialog peti soal. Gaya mengikuti arcade_fx.dart (membulat & berdimensi).
// Tanpa setState: ValueNotifier/ValueListenableBuilder.
// ============================================================================

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';

import '../../games/game_kit.dart';
import 'arcade_core.dart';
import 'arcade_fx.dart';
import 'explorer3d_game.dart';

/// Warna lembut per tema area (peta mini & ikon).
Color _worldTint(String w) => switch (w) {
  'senja' => const Color(0xFFF6C9A0),
  'salju' => const Color(0xFFDCE6F1),
  'museum' => const Color(0xFFDCE1FF),
  _ => const Color(0xFFC6E3AE),
};

class _Bubble extends StatelessWidget {
  const _Bubble({required this.icon, required this.tint, required this.ink, this.size = 42});
  final IconData icon;
  final Color tint, ink;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(center: const Alignment(-0.3, -0.4), colors: [Colors.white, tint]),
      boxShadow: const [BoxShadow(color: Color(0x1F465A78), blurRadius: 8, offset: Offset(0, 3))],
    ),
    child: Icon(icon, size: size * 0.5, color: ink),
  );
}

// ---------------------------------------------------------------------------
/// Kartu misi + peta mini (menggantikan kartu soal di HUD arcade).
class ExplorerMissionBar extends StatelessWidget {
  const ExplorerMissionBar({super.key, required this.game});
  final Explorer3DGame game;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: FxPanel(
            cut: 10,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: ValueListenableBuilder<ExplorerMission?>(
              valueListenable: game.mission,
              builder: (_, m, __) {
                if (m == null) return const SizedBox(height: 44);
                final (IconData, Color, Color) look = switch (m.kind) {
                  'learn' => (Icons.menu_book_rounded, const Color(0xFFDCE1FF), Fx.periText),
                  'chest' => (Icons.inventory_2_rounded, const Color(0xFFFFE2A8), Fx.peachInk),
                  'treasure' => (Icons.diamond_rounded, const Color(0xFFFFE2A8), Fx.peachInk),
                  'gate' => (Icons.door_front_door_rounded, const Color(0xFFCDEEDD), Fx.mintInk),
                  _ => (Icons.my_location_rounded, const Color(0xFFCDEBB6), const Color(0xFF3F7A3A)),
                };
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Bubble(icon: look.$1, tint: look.$2, ink: look.$3, size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Text(m.label, style: Fx.label(10.5)),
                              const Spacer(),
                              Flexible(child: Text(m.area, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: Fx.label(10, c: Fx.sub))),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(m.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Fx.t(15.5, w: FontWeight.w500, h: 1.25)),
                          if (m.hint.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(m.hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: Fx.t(12, c: Fx.body)),
                          ],
                          const SizedBox(height: 7),
                          FxGlowLine(value: m.progress),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(width: 8),
        _MiniMap(game: game),
      ],
    );
  }
}

class _MiniMap extends StatelessWidget {
  const _MiniMap({required this.game});
  final Explorer3DGame game;
  @override
  Widget build(BuildContext context) => FxPanel(
    width: 96,
    cut: 8,
    padding: const EdgeInsets.all(7),
    child: ValueListenableBuilder<ExplorerMap?>(
      valueListenable: game.map,
      builder: (_, m, __) {
        if (m == null) return const SizedBox(height: 70);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('peta', style: Fx.label(9.5, c: Fx.sub)),
            const SizedBox(height: 5),
            Row(
              children: [
                for (int i = 0; i < m.areas; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    child: Container(
                      height: 5,
                      decoration: BoxDecoration(color: i <= m.area ? _worldTint(m.worlds[i]) : Fx.track, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 5),
            AspectRatio(
              aspectRatio: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, _worldTint(m.worlds[m.area])]),
                ),
                child: CustomPaint(painter: _MapPainter(m)),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Peta mini: jalan, air, gerbang, target, penjaga, dan panah arah kamera.
class _MapPainter extends CustomPainter {
  _MapPainter(this.m);
  final ExplorerMap m;

  @override
  void paint(Canvas c, Size s) {
    Offset at(Offset p) => Offset(p.dx * s.width, p.dy * s.height);
    final RRect clip = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(8));
    c.save();
    c.clipRRect(clip);
    // peta berputar mengikuti kamera: arah pandang selalu ke atas
    final Offset mid = s.center(Offset.zero);
    c.save();
    c.translate(mid.dx, mid.dy);
    c.rotate(-m.heading);
    c.translate(-mid.dx, -mid.dy);
    for (final Rect w in m.water ?? const <Rect>[]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromPoints(at(w.topLeft), at(w.bottomRight)), const Radius.circular(4)), Paint()..color = const Color(0xFFAED8F0));
    }
    if (m.path.length > 1) {
      final Path p = Path()..moveTo(at(m.path.first).dx, at(m.path.first).dy);
      for (final Offset o in m.path.skip(1)) {
        p.lineTo(at(o).dx, at(o).dy);
      }
      c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xCCFFFFFF),
      );
    }
    // gerbang di tepi atas
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(s.width / 2, 1.5), width: 14, height: 3), const Radius.circular(2)), Paint()..color = const Color(0xFF8A6442));
    final Offset? t = m.target;
    if (t != null) {
      c.drawCircle(at(t), 5.5, Paint()..color = const Color(0x66FFC56E));
      c.drawCircle(at(t), 3.5, Paint()..color = const Color(0xFFF2A93B));
    }
    for (final Offset e in m.enemies) {
      c.drawCircle(at(e), 3, Paint()..color = const Color(0xFFE0647A));
    }
    final Offset pp0 = at(m.player);
    c.restore();
    // pemain + panah arah pandang (selalu ke atas karena peta ikut berputar)
    final Offset pp = mid + _rot(pp0 - mid, -m.heading);
    const Offset dir = Offset(0, -1);
    final Offset side = Offset(-dir.dy, dir.dx);
    final Path arrow = Path()
      ..moveTo(pp.dx + dir.dx * 8, pp.dy + dir.dy * 8)
      ..lineTo(pp.dx + side.dx * 4, pp.dy + side.dy * 4)
      ..lineTo(pp.dx - side.dx * 4, pp.dy - side.dy * 4)
      ..close();
    c.drawPath(arrow, Paint()..color = const Color(0x994B57B8));
    c.drawCircle(pp, 4.2, Paint()..color = Colors.white);
    c.drawCircle(pp, 3, Paint()..color = Fx.periText);
    c.restore();
  }

  static Offset _rot(Offset v, double a) => Offset(v.dx * math.cos(a) - v.dy * math.sin(a), v.dx * math.sin(a) + v.dy * math.cos(a));

  @override
  bool shouldRepaint(_MapPainter o) => !identical(o.m, m);
}

// ---------------------------------------------------------------------------
/// Ajakan interaksi ("dekat Daun · E") & peringatan penjaga, di atas tombol.
class ExplorerPrompt extends StatelessWidget {
  const ExplorerPrompt({super.key, required this.game, required this.keyboard});
  final Explorer3DGame game;
  final bool keyboard;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: game.danger,
          builder: (_, d, __) => AnimatedOpacity(
            opacity: d ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF0F2), Color(0xFFFFD9DF)]),
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [BoxShadow(color: Color(0x33A03C50), blurRadius: 12, offset: Offset(0, 5))],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFFC2455E), shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text('awas penjaga · lompati!', style: Fx.t(12, c: Fx.roseInk)),
                ],
              ),
            ),
          ),
        ),
        ValueListenableBuilder<String?>(
          valueListenable: game.prompt,
          builder: (_, p, __) => p == null
              ? const SizedBox(height: 38)
              : GestureDetector(
                  onTap: game.interact,
                  child: FxPanel(
                    height: 38,
                    cut: 10,
                    padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('dekat ', style: Fx.t(13, c: Fx.body)),
                        Text(p, style: Fx.t(13, w: FontWeight.w500)),
                        const SizedBox(width: 8),
                        const FxKey('E', on: true),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
/// Pilihan mode di kartu misi: pameran dulu / langsung misi.
class ExplorerModeToggle extends StatelessWidget {
  const ExplorerModeToggle({super.key, required this.game});
  final Explorer3DGame game;
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: game.exhibit,
      builder: (_, on, __) {
        Widget seg(String label, bool active, VoidCallback tap) => Expanded(
          child: GestureDetector(
            onTap: tap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: active ? Fx.secondaryGrad : null,
                boxShadow: active ? Fx.shadowSoft : null,
              ),
              child: Text(label, style: Fx.t(13, c: active ? Fx.periInk : Fx.sub, w: active ? FontWeight.w500 : FontWeight.w400)),
            ),
          ),
        );
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: const Color(0xFFECEEF9), borderRadius: BorderRadius.circular(999)),
          child: Row(children: [seg('Pameran dulu', on, () => game.exhibit.value = true), seg('Langsung misi', !on, () => game.exhibit.value = false)]),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
/// Lapisan dialog: kartu info pameran & peti soal.
class ExplorerOverlays extends StatelessWidget {
  const ExplorerOverlays({super.key, required this.game, required this.pack, required this.keyboard});
  final Explorer3DGame game;
  final AddonPack pack;
  final bool keyboard;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ValueListenableBuilder<ExplorerInfo?>(
          valueListenable: game.info,
          builder: (_, i, __) => i == null ? const SizedBox.shrink() : _InfoCard(key: ObjectKey(i), info: i, pack: pack, keyboard: keyboard, onClose: game.closeInfo),
        ),
        ValueListenableBuilder<ExplorerChest?>(
          valueListenable: game.chest,
          builder: (_, c, __) => c == null ? const SizedBox.shrink() : _ChestDialog(key: ObjectKey(c), chest: c, pack: pack, keyboard: keyboard, onAnswer: game.answerChest),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({super.key, required this.info, required this.pack, required this.keyboard, required this.onClose});
  final ExplorerInfo info;
  final AddonPack pack;
  final bool keyboard;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final Widget pic = Container(
      width: 88,
      height: 88,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(center: Alignment(-0.3, -0.4), colors: [Color(0xFFF7FBF2), Color(0xFFD6EAC4)]),
        boxShadow: [BoxShadow(color: Color(0x33507846), blurRadius: 16, offset: Offset(0, 7))],
      ),
      alignment: Alignment.center,
      child: info.image != null
          ? Padding(padding: const EdgeInsets.all(12), child: GameMedia(info.image, pack, width: 64, height: 64, fit: BoxFit.contain))
          : Text(info.emoji.isEmpty ? '?' : info.emoji, style: const TextStyle(fontSize: 40)),
    );
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: FxEnter(
              child: FxPanel(
                cut: 13,
                color: Fx.glassHi,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        pic,
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('pameran ${info.count} · ${info.area}', maxLines: 1, overflow: TextOverflow.ellipsis, style: Fx.label(10.5)),
                              const SizedBox(height: 3),
                              Text(info.name, style: Fx.t(22, w: FontWeight.w500)),
                              if (info.sub.isNotEmpty) Text(info.sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: Fx.t(13, c: Fx.body)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (info.info.isNotEmpty && info.info != info.sub) ...[
                      const SizedBox(height: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 160),
                        child: SingleChildScrollView(child: Text(info.info, style: Fx.t(13.5, c: Fx.body, h: 1.55))),
                      ),
                    ],
                    const SizedBox(height: 14),
                    FxButton('Paham, lanjut', icon: Icons.check_rounded, primary: true, expand: true, height: 50, keyHint: keyboard ? 'E' : null, onTap: onClose),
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

class _ChestDialog extends StatefulWidget {
  const _ChestDialog({super.key, required this.chest, required this.pack, required this.keyboard, required this.onAnswer});
  final ExplorerChest chest;
  final AddonPack pack;
  final bool keyboard;
  final ValueChanged<int> onAnswer;
  @override
  State<_ChestDialog> createState() => _ChestDialogState();
}

class _ChestDialogState extends State<_ChestDialog> {
  final ValueNotifier<int?> _picked = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _picked.dispose();
    super.dispose();
  }

  void pick(int i) {
    if (_picked.value != null) return;
    _picked.value = i;
    widget.onAnswer(i);
  }

  @override
  Widget build(BuildContext context) {
    final ArcadeRound r = widget.chest.round;
    return ColoredBox(
      color: const Color(0x55EEF0FA),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: FxEnter(
                child: FxPanel(
                  cut: 13,
                  color: Fx.glassHi,
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                  child: ValueListenableBuilder<int?>(
                    valueListenable: _picked,
                    builder: (_, p, __) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            _Bubble(icon: widget.chest.treasure ? Icons.diamond_rounded : Icons.inventory_2_rounded, tint: const Color(0xFFF6D293), ink: Fx.peachInk, size: 44),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${widget.chest.treasure ? 'peti harta' : 'peti soal'} · ${widget.chest.area}', maxLines: 1, overflow: TextOverflow.ellipsis, style: Fx.label(10.5)),
                                  Text('hadiah: ${widget.chest.reward}', maxLines: 1, overflow: TextOverflow.ellipsis, style: Fx.t(12.5, c: Fx.peachInk)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (r.image != null) ...[
                          ClipRRect(borderRadius: BorderRadius.circular(16), child: GameMedia(r.image, widget.pack, height: 110, fit: BoxFit.contain)),
                          const SizedBox(height: 10),
                        ],
                        Text(r.prompt, style: Fx.t(17, w: FontWeight.w500, h: 1.35)),
                        const SizedBox(height: 12),
                        for (int i = 0; i < r.options.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _option(r.options[i], i, p),
                          ),
                        if (widget.keyboard)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(children: [FxKey('1–${r.options.length}'), const SizedBox(width: 6), Text('pilih jawaban', style: Fx.t(12, c: Fx.sub))]),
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
    );
  }

  Widget _option(ArcadeOption o, int i, int? picked) {
    final bool done = picked != null;
    final bool good = done && o.correct;
    final bool bad = picked == i && !o.correct;
    final Gradient? tint = good
        ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE6F9EF), Color(0xFFCDEEDD)])
        : (bad ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF0F2), Color(0xFFFFD9DF)]) : null);
    final Color fg = good ? Fx.mintInk : (bad ? Fx.roseInk : Fx.ink);
    return FxPressable(
      onTap: done ? null : () => pick(i),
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
            if (o.image != null) ...[
              ClipRRect(borderRadius: BorderRadius.circular(8), child: GameMedia(o.image, widget.pack, width: 40, height: 40, fit: BoxFit.cover)),
              const SizedBox(width: 10),
            ],
            Expanded(child: Text(o.label.isNotEmpty ? o.label : o.emoji, style: Fx.t(14.5, c: fg))),
            if (good) const Icon(Icons.check_rounded, size: 18, color: Fx.mintInk),
            if (bad) const Icon(Icons.close_rounded, size: 18, color: Fx.roseInk),
          ],
        ),
      ),
    );
  }
}
