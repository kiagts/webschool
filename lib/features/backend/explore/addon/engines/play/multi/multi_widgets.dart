// ============================================================================
// ARENA / MULTIPLAYER — KOMPONEN TAMPILAN BERSAMA (futuristik pastel lembut, tanpa setState)
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../arena/arena_fx.dart';
import 'multi_db.dart';
import 'multi_room.dart';

/// 4 warna + 4 bentuk pilihan (bentuk membantu yang sulit membedakan warna).
class MultiOpt {
  static const List<Color> colors = [Color(0xFFB9A6FF), Color(0xFF8FE3D0), Color(0xFFFFD59A), Color(0xFFFBB6CE)];
  static const List<IconData> shapes = [Icons.change_history_rounded, Icons.diamond_rounded, Icons.circle, Icons.square_rounded];
  static Color color(int i) => colors[i % colors.length];
  static IconData shape(int i) => shapes[i % shapes.length];
}

/// Tombol pilihan besar.
class MultiOptionButton extends StatelessWidget {
  final int index;
  final String text;
  final bool? state; // null biasa · true benar · false salah
  final bool dim, selected;
  final VoidCallback? onTap;
  final double minHeight;
  const MultiOptionButton({super.key, required this.index, required this.text, this.state, this.dim = false, this.selected = false, this.onTap, this.minHeight = 62});

  @override
  Widget build(BuildContext context) {
    final Color base = MultiOpt.color(index);
    final Color c = state == true ? const Color(0xFF86EFAC) : (state == false ? const Color(0xFFFDA4AF) : base);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: dim ? 0.38 : 1,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 160),
        scale: selected ? 1.02 : 1,
        child: GestureDetector(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: BoxConstraints(minHeight: minHeight),
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            decoration: BoxDecoration(
              gradient: ArenaFx.gradOf(c),
              borderRadius: BorderRadius.circular(18),
              boxShadow: selected || state != null ? ArenaFx.glow(c, 0.7) : ArenaFx.soft(0.5),
            ),
            child: Row(children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.45), borderRadius: BorderRadius.circular(10)),
                child: Icon(state == true ? Icons.check_rounded : (state == false ? Icons.close_rounded : MultiOpt.shape(index)), color: ArenaFx.onGrad, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(child: MultiFitText(text, maxLines: 4, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: ArenaFx.onGrad, height: 1.25))),
              if (selected && state == null) const Icon(Icons.radio_button_checked_rounded, color: ArenaFx.onGrad, size: 18),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Teks yang mengecil otomatis (sampai [minSize]) agar muat di kotaknya —
/// pilihan jawaban panjang tidak lagi terpotong. Ukuran maksimum = style.fontSize.
class MultiFitText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final double minSize;
  final int maxLines;
  final TextAlign align;
  const MultiFitText(this.text, {super.key, required this.style, this.minSize = 10.5, this.maxLines = 4, this.align = TextAlign.start});

  // hasil ukur disimpan: teks & kotak yang sama tidak diukur ulang (ringan di HP lambat)
  static final Map<String, double> _cache = <String, double>{};

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final double maxSize = style.fontSize ?? 15;
      double size = maxSize;
      if (box.maxWidth.isFinite && box.maxWidth > 0) {
        final TextScaler scaler = MediaQuery.textScalerOf(context);
        final TextDirection dir = Directionality.of(context);
        final String key = '$text|${box.maxWidth.round()}|${box.maxHeight.isFinite ? box.maxHeight.round() : -1}|$maxSize|$maxLines|${scaler.scale(10)}|${style.fontWeight?.value}';
        final double? hit = _cache[key];
        if (hit != null) {
          size = hit;
        } else {
          bool fits(double fs) {
            final TextPainter tp = TextPainter(text: TextSpan(text: text, style: style.copyWith(fontSize: fs)), textDirection: dir, textScaler: scaler, maxLines: maxLines)
              ..layout(maxWidth: box.maxWidth);
            final bool ok = !tp.didExceedMaxLines && (!box.maxHeight.isFinite || tp.height <= box.maxHeight);
            tp.dispose();
            return ok;
          }

          if (!fits(maxSize)) {
            // pencarian biner (±4 kali ukur, bukan 10)
            double lo = minSize, hi = maxSize;
            while (hi - lo > 0.5) {
              final double mid = (lo + hi) / 2;
              if (fits(mid)) {
                lo = mid;
              } else {
                hi = mid;
              }
            }
            size = lo;
          }
          if (_cache.length > 400) _cache.clear();
          _cache[key] = size;
        }
      }
      return Text(text, maxLines: maxLines, overflow: TextOverflow.ellipsis, textAlign: align, style: style.copyWith(fontSize: math.max(size, minSize)));
    });
  }
}

/// Grid 2×2 (atau 1 kolom di layar sempit / 2 pilihan).
class MultiOptionGrid extends StatelessWidget {
  final List<String> options;
  final Widget Function(int i) item;
  const MultiOptionGrid({super.key, required this.options, required this.item});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, box) {
      final bool two = box.maxWidth >= 520 || options.length == 2;
      final int cols = two ? 2 : 1;
      return Wrap(spacing: 12, runSpacing: 12, children: [
        for (int i = 0; i < options.length; i++) SizedBox(width: (box.maxWidth - (cols - 1) * 12) / cols, child: item(i)),
      ]);
    });
  }
}

/// Avatar pemain (foto bila ada, selain itu inisial berwarna).
class MultiAvatar extends StatelessWidget {
  final String name;
  final String? photo;
  final double size;
  final bool faded;
  const MultiAvatar({super.key, required this.name, this.photo, this.size = 36, this.faded = false});
  @override
  Widget build(BuildContext context) {
    final String ini = name.trim().isEmpty ? '?' : name.trim().split(RegExp(r'\s+')).take(2).where((w) => w.isNotEmpty).map((w) => String.fromCharCode(w.runes.first).toUpperCase()).join();
    final Color c = MultiOpt.color(name.hashCode.abs());
    final Widget a = photo != null && photo!.startsWith('http')
        ? ClipOval(child: Image.network(photo!, width: size, height: size, fit: BoxFit.cover, cacheWidth: (size * 2).round(), errorBuilder: (_, __, ___) => _ini(ini, c)))
        : _ini(ini, c);
    return Opacity(opacity: faded ? 0.4 : 1, child: SizedBox(width: size, height: size, child: a));
  }

  Widget _ini(String t, Color c) => Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        child: Text(t, style: TextStyle(fontSize: size * 0.38, fontWeight: FontWeight.w800, color: ArenaFx.onGrad)),
      );
}

/// PIN besar berjarak (untuk proyektor).
class MultiPinText extends StatelessWidget {
  final int pin;
  final double size;
  const MultiPinText(this.pin, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) {
    final String p = '$pin';
    return Text('${p.substring(0, 3)} ${p.substring(3)}', style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, letterSpacing: 4, color: ArenaFx.cyanInk, fontFeatures: const [FontFeature.tabularFigures()]));
  }
}

/// Hitung mundur dari waktu server (sama di semua HP).
class MultiCountdown extends StatefulWidget {
  final int pin, endsAt, durMs;
  final double size;
  const MultiCountdown({super.key, required this.pin, required this.endsAt, required this.durMs, this.size = 54});
  @override
  State<MultiCountdown> createState() => _MultiCountdownState();
}

class _MultiCountdownState extends State<MultiCountdown> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(days: 1))..repeat(period: const Duration(seconds: 1));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final int left = math.max(0, widget.endsAt - MultiDb.now(widget.pin));
        final double f = widget.durMs <= 0 ? 0 : (left / widget.durMs).clamp(0.0, 1.0);
        final int sec = (left / 1000).ceil();
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(alignment: Alignment.center, children: [
            CircularProgressIndicator(value: f, strokeWidth: 5, backgroundColor: ArenaFx.line, color: sec <= 5 ? ArenaFx.bad : ArenaFx.orange),
            Text('$sec', style: TextStyle(fontSize: widget.size * 0.36, fontWeight: FontWeight.w800, color: ArenaFx.ink)),
          ]),
        );
      },
    );
  }
}

/// Podium 3 besar (balok 3D pastel).
class MultiPodium extends StatelessWidget {
  final List<MultiPlayer> top;
  const MultiPodium({super.key, required this.top});
  @override
  Widget build(BuildContext context) => ArenaPodium3D(entries: [for (final MultiPlayer p in top.take(3)) (name: p.name, photo: p.photo, value: '${p.score}')]);
}

/// Podium 3D: balok (sisi atas, depan, samping) bergradien pastel + avatar melayang.
/// Satu AnimationController — ringan untuk HP siswa.
class ArenaPodium3D extends StatefulWidget {
  final List<({String name, String? photo, String value})> entries; // urutan juara 1, 2, 3
  final double height;
  const ArenaPodium3D({super.key, required this.entries, this.height = 230});
  @override
  State<ArenaPodium3D> createState() => _ArenaPodium3DState();
}

class _ArenaPodium3DState extends State<ArenaPodium3D> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat(reverse: true);

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  static const List<Color> _tone = [Color(0xFFFCD34D), Color(0xFFC4B5FD), Color(0xFFFDBA74)];

  @override
  Widget build(BuildContext context) {
    Widget col(int rank, double blockH) {
      if (rank >= widget.entries.length) return const Expanded(child: SizedBox());
      final ({String name, String? photo, String value}) e = widget.entries[rank];
      final Color c = _tone[rank];
      return Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          AnimatedBuilder(
            animation: _float,
            builder: (_, child) => Transform.translate(offset: Offset(0, -6 * Curves.easeInOut.transform((_float.value + rank * 0.33) % 1.0)), child: child),
            child: Column(children: [
              if (rank == 0) const Icon(Icons.workspace_premium_rounded, size: 20, color: Color(0xFFF5B83D)),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: ArenaFx.gradOf(c), boxShadow: ArenaFx.glow(c, 0.5)),
                child: MultiAvatar(name: e.name, photo: e.photo, size: rank == 0 ? 52 : 42),
              ),
            ]),
          ),
          const SizedBox(height: 6),
          Text(e.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ArenaFx.h(12.5, w: FontWeight.w500)),
          Text(e.value, style: ArenaFx.t(11.5, color: ArenaFx.sub)),
          const SizedBox(height: 8),
          SizedBox(height: blockH + 16, width: double.infinity, child: CustomPaint(painter: _BlockPainter(c, rank + 1, ArenaFx.dark))),
        ]),
      );
    }

    return SizedBox(
      height: widget.height,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [col(1, 64), col(0, 92), col(2, 46)]),
    );
  }
}

/// Balok podium 3D: sisi atas terang, depan gradien, samping kanan gelap.
class _BlockPainter extends CustomPainter {
  final Color c;
  final int rank;
  final bool dark;
  const _BlockPainter(this.c, this.rank, this.dark);

  @override
  void paint(Canvas canvas, Size s) {
    const double depth = 12, side = 8, inset = 8;
    final double l = inset, r = s.width - inset - side, top = depth, bottom = s.height;
    final Paint p = Paint()..isAntiAlias = true;
    // bayangan lantai
    canvas.drawOval(Rect.fromLTWH(l - 4, bottom - 8, r - l + side + 8, 14), Paint()..color = Colors.black.withOpacity(dark ? 0.35 : 0.10)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    // depan
    final Rect front = Rect.fromLTRB(l, top, r, bottom);
    p.shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.alphaBlend(Colors.white.withOpacity(0.15), c), Color.alphaBlend((dark ? Colors.black : const Color(0xFF7C6FD6)).withOpacity(0.25), c)]).createShader(front);
    canvas.drawRRect(RRect.fromRectAndCorners(front, bottomLeft: const Radius.circular(10)), p);
    // samping
    final Path sidePath = Path()
      ..moveTo(r, top)
      ..lineTo(r + side, top - depth * 0.6)
      ..lineTo(r + side, bottom - depth * 0.6)
      ..lineTo(r, bottom)
      ..close();
    p.shader = null;
    p.color = Color.alphaBlend(Colors.black.withOpacity(dark ? 0.40 : 0.18), c);
    canvas.drawPath(sidePath, p);
    // atas
    final Path topPath = Path()
      ..moveTo(l, top)
      ..lineTo(l + side, top - depth * 0.6)
      ..lineTo(r + side, top - depth * 0.6)
      ..lineTo(r, top)
      ..close();
    p.color = Color.alphaBlend(Colors.white.withOpacity(0.55), c);
    canvas.drawPath(topPath, p);
    // kilau
    canvas.drawRect(Rect.fromLTWH(l + 8, top + 6, 6, (bottom - top) * 0.55), Paint()..color = Colors.white.withOpacity(0.30));
    // angka
    final TextPainter tp = TextPainter(
      text: TextSpan(text: '$rank', style: TextStyle(fontSize: rank == 1 ? 24 : 20, fontWeight: FontWeight.w600, color: ArenaFx.onGrad.withOpacity(0.75))),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(l + (r - l - tp.width) / 2, top + 10));
    tp.dispose();
  }

  @override
  bool shouldRepaint(_BlockPainter o) => o.c != c || o.rank != rank || o.dark != dark;
}

/// Baris peringkat ringkas.
class MultiRankRow extends StatelessWidget {
  final int rank;
  final MultiPlayer p;
  final bool me;
  final Widget? trailing;
  const MultiRankRow({super.key, required this.rank, required this.p, this.me = false, this.trailing});
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: me ? null : (ArenaFx.dark ? ArenaFx.surface.withOpacity(0.85) : Colors.white.withOpacity(0.85)),
        gradient: me ? LinearGradient(colors: [ArenaFx.lavender.withOpacity(0.35), ArenaFx.sky.withOpacity(0.30)]) : null,
        borderRadius: BorderRadius.circular(18),
        boxShadow: ArenaFx.soft(0.5),
      ),
      child: Row(children: [
        SizedBox(width: 28, child: Text('$rank', style: ArenaFx.t(13, color: ArenaFx.sub, w: FontWeight.w500))),
        MultiAvatar(name: p.name, photo: p.photo, size: 30, faded: !p.alive || !p.online),
        const SizedBox(width: 10),
        Expanded(child: Text(p.name + (me ? ' (kamu)' : ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: p.alive ? ArenaFx.ink : ArenaFx.sub))),
        if (!p.alive) const Padding(padding: EdgeInsets.only(right: 8), child: ArenaTag('tersingkir', color: ArenaFx.bad)),
        Text('${p.score}', style: ArenaFx.h(14)),
        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
      ]),
    );
  }
}

/// Kerangka layar multiplayer.
class MultiScaffold extends StatelessWidget {
  final String title;
  final VoidCallback onBack;
  final List<Widget> actions;
  final Widget body;
  final Widget? bottom;
  const MultiScaffold({super.key, required this.title, required this.onBack, this.actions = const [], required this.body, this.bottom});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ArenaFx.bg,
      body: ArenaBackground(
        child: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Row(children: [
                ArenaIconBtn(Icons.arrow_back_rounded, tooltip: 'Kembali', onTap: onBack),
                const SizedBox(width: 12),
                Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ArenaFx.h(15, w: FontWeight.w500))),
                ...actions,
              ]),
            ),
            Expanded(child: body),
            if (bottom != null) bottom!,
          ]),
        ),
      ),
    );
  }
}

/// Chip pemain (avatar + nama) bergaya kaca lembut; ketuk = aksi (mis. keluarkan).
class ArenaPersonChip extends StatelessWidget {
  final String name;
  final String? photo;
  final bool faded;
  final VoidCallback? onTap;
  final Color? tint;
  const ArenaPersonChip({super.key, required this.name, this.photo, this.faded = false, this.onTap, this.tint});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
        decoration: BoxDecoration(
          color: tint != null ? tint!.withOpacity(ArenaFx.dark ? 0.22 : 0.16) : (ArenaFx.dark ? ArenaFx.surface.withOpacity(0.88) : Colors.white.withOpacity(0.88)),
          borderRadius: BorderRadius.circular(22),
          boxShadow: ArenaFx.soft(0.4),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          MultiAvatar(name: name, photo: photo, size: 30, faded: faded),
          const SizedBox(width: 8),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: ArenaFx.ink))),
        ]),
      ),
    );
  }
}
