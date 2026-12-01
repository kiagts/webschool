// ============================================================================
// MULTIPLAYER — KOMPONEN TAMPILAN BERSAMA (gaya jingga lab, tanpa setState)
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../labs/wb/modules/whiteboard/widgets/english_fx.dart';
import 'multi_db.dart';
import 'multi_room.dart';

/// 4 warna + 4 bentuk pilihan (bentuk membantu yang sulit membedakan warna).
class MultiOpt {
  static const List<Color> colors = [Color(0xFFF97316), Color(0xFF14B8A6), Color(0xFFEAB308), Color(0xFFEC4899)];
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
  const MultiOptionButton({super.key, required this.index, required this.text, this.state, this.dim = false, this.selected = false, this.onTap, this.minHeight = 64});

  @override
  Widget build(BuildContext context) {
    final Color base = MultiOpt.color(index);
    final Color bg = state == true ? EnFx.good : (state == false ? EnFx.bad : base);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: dim ? 0.35 : 1,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: selected
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white, width: 3),
                  )
                : null,
            child: Row(
              children: [
                Icon(state == true ? Icons.check_rounded : (state == false ? Icons.close_rounded : MultiOpt.shape(index)), color: EnFx.onGrad, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: MultiFitText(
                    text,
                    maxLines: 4,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: EnFx.onGrad, height: 1.2),
                  ),
                ),
              ],
            ),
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
    return LayoutBuilder(
      builder: (context, box) {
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
              final TextPainter tp = TextPainter(
                text: TextSpan(
                  text: text,
                  style: style.copyWith(fontSize: fs),
                ),
                textDirection: dir,
                textScaler: scaler,
                maxLines: maxLines,
              )..layout(maxWidth: box.maxWidth);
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
        return Text(
          text,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          textAlign: align,
          style: style.copyWith(fontSize: math.max(size, minSize)),
        );
      },
    );
  }
}

/// Grid 2×2 (atau 1 kolom di layar sempit / 2 pilihan).
class MultiOptionGrid extends StatelessWidget {
  final List<String> options;
  final Widget Function(int i) item;
  const MultiOptionGrid({super.key, required this.options, required this.item});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, box) {
        final bool two = box.maxWidth >= 520 || options.length == 2;
        final int cols = two ? 2 : 1;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (int i = 0; i < options.length; i++) SizedBox(width: (box.maxWidth - (cols - 1) * 10) / cols, child: item(i)),
          ],
        );
      },
    );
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
        ? ClipOval(
            child: Image.network(photo!, width: size, height: size, fit: BoxFit.cover, cacheWidth: (size * 2).round(), errorBuilder: (_, __, ___) => _ini(ini, c)),
          )
        : _ini(ini, c);
    return Opacity(
      opacity: faded ? 0.4 : 1,
      child: SizedBox(width: size, height: size, child: a),
    );
  }

  Widget _ini(String t, Color c) => Container(
    alignment: Alignment.center,
    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
    child: Text(
      t,
      style: TextStyle(fontSize: size * 0.38, fontWeight: FontWeight.w800, color: EnFx.onGrad),
    ),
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
    return Text(
      '${p.substring(0, 3)} ${p.substring(3)}',
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, letterSpacing: 4, color: EnFx.cyanInk, fontFeatures: const [FontFeature.tabularFigures()]),
    );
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
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(value: f, strokeWidth: 5, backgroundColor: EnFx.line, color: sec <= 5 ? EnFx.bad : EnFx.orange),
              Text(
                '$sec',
                style: TextStyle(fontSize: widget.size * 0.36, fontWeight: FontWeight.w800, color: EnFx.ink),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Podium 3 besar.
class MultiPodium extends StatelessWidget {
  final List<MultiPlayer> top;
  const MultiPodium({super.key, required this.top});
  @override
  Widget build(BuildContext context) {
    Widget col(int rank, double h) {
      if (rank >= top.length) return const Expanded(child: SizedBox());
      final MultiPlayer p = top[rank];
      const List<Color> medal = [Color(0xFFF59E0B), Color(0xFF94A3B8), Color(0xFFC2410C)];
      return Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            MultiAvatar(name: p.name, photo: p.photo, size: rank == 0 ? 60 : 48),
            const SizedBox(height: 6),
            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: EnFx.h(13)),
            Text('${p.score}', style: EnFx.t(12, w: FontWeight.w700)),
            const SizedBox(height: 6),
            Container(
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: medal[rank].withOpacity(0.85),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
              ),
              child: Text(
                '${rank + 1}',
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: EnFx.onGrad),
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 230,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [col(1, 90), col(0, 130), col(2, 66)]),
    );
  }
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
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(color: me ? EnFx.selFill : EnFx.surface, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          SizedBox(width: 28, child: Text('$rank', style: EnFx.h(13))),
          MultiAvatar(name: p.name, photo: p.photo, size: 30, faded: !p.alive || !p.online),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              p.name + (me ? ' (Anda)' : ''),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.alive ? EnFx.ink : EnFx.sub),
            ),
          ),
          if (!p.alive)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: EnFxTag('tersingkir', color: EnFx.bad),
            ),
          Text('${p.score}', style: EnFx.h(14)),
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ],
      ),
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
      backgroundColor: EnFx.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              child: Row(
                children: [
                  EnFxIconBtn(Icons.arrow_back_rounded, tooltip: 'Kembali', size: 40, onTap: onBack),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.h(15)),
                  ),
                  ...actions,
                ],
              ),
            ),
            Expanded(child: body),
            if (bottom != null) bottom!,
          ],
        ),
      ),
    );
  }
}
