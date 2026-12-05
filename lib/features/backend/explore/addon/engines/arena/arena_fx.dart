// ============================================================================
// ARENA FX — gaya visual Arena: futuristik, modern, pastel lembut.
// • Tanpa garis tepi tegas: kedalaman dari bayangan lembut & isi kaca.
// • Latar gradien pastel + gumpalan cahaya statis (ringan untuk HP lemah).
// • Ikut tema terang/gelap (gelap = pastel di atas navy).
// • Tombol & sentuhan besar (tombol utama ≥ 54 px).
// Nama anggota sengaja mirip EnFx (orange, teal, onGrad, …) agar mudah dipakai.
// ============================================================================

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../labs/wb/modules/whiteboard/widgets/english_fx.dart' show EnFx;

class ArenaFx {
  static bool get dark => EnFx.dark;

  // -- pastel
  static const Color lavender = Color(0xFFA78BFA);
  static const Color sky = Color(0xFF7DD3FC);
  static const Color mint = Color(0xFF6EE7B7);
  static const Color peach = Color(0xFFFDBA74);
  static const Color pink = Color(0xFFF9A8D4);
  static const Color lemon = Color(0xFFFDE68A);
  static const Color coral = Color(0xFFFDA4AF);
  static const List<Color> pastels = [lavender, sky, mint, peach, pink, lemon];

  /// Aksen utama (ungu lembut) & kedua (mint). Nama lama dipertahankan.
  static const Color orange = Color(0xFF8B7CF6);
  static const Color accent = orange;
  static const Color teal = Color(0xFF34D3B4);
  static const Color good = Color(0xFF34D399);
  static const Color bad = Color(0xFFFB7185);
  static const Color warn = Color(0xFFFBBF24);
  static const Color gold = Color(0xFFFCD34D);

  /// Teks di atas isi pastel/gradien (kontras tinggi).
  static const Color onGrad = Color(0xFF1E1B4B);

  // -- permukaan
  static Color get bg => dark ? const Color(0xFF0D1224) : const Color(0xFFF6F5FF);
  static Color get surface => dark ? const Color(0xFF182039) : Colors.white;
  static Color get surface2 => dark ? const Color(0xFF212B4A) : const Color(0xFFF1EFFE);
  static Color get sheet => dark ? const Color(0xFF151C33) : const Color(0xFFFBFAFF);
  static Color get line => dark ? const Color(0x1AFFFFFF) : const Color(0x14312E81);
  static Color get selFill => dark ? const Color(0x338B7CF6) : const Color(0x1F8B7CF6);

  // -- teks
  static Color get ink => dark ? const Color(0xFFEEF0FF) : const Color(0xFF1E1B4B);
  static Color get body => dark ? const Color(0xFFC9CDEB) : const Color(0xFF3B3768);
  static Color get sub => dark ? const Color(0xFF9097BF) : const Color(0xFF6B6893);
  static Color get cyanInk => dark ? const Color(0xFFC4B5FD) : const Color(0xFF6D4FE0);

  /// Gradien tombol utama & sorotan.
  static const LinearGradient grad = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFB9A6FF), Color(0xFF8FD8FF)]);
  static LinearGradient gradOf(Color c) => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.alphaBlend(Colors.white.withOpacity(0.35), c), c]);

  /// Warna teks/ikon yang terbaca di atas isi tipis warna [c].
  static Color tone(Color c) => dark ? Color.alphaBlend(Colors.white.withOpacity(0.45), c) : Color.alphaBlend(Colors.black.withOpacity(0.40), c);

  /// Bayangan lembut (pengganti garis tepi).
  static List<BoxShadow> soft([double k = 1]) => dark
      ? [BoxShadow(color: Colors.black.withOpacity(0.28 * k), blurRadius: 18 * k, offset: Offset(0, 6 * k))]
      : [BoxShadow(color: const Color(0xFF5B4BC4).withOpacity(0.07 * k), blurRadius: 20 * k, offset: Offset(0, 6 * k))];

  /// Pendar warna (untuk elemen aktif).
  static List<BoxShadow> glow(Color c, [double k = 1]) => [BoxShadow(color: c.withOpacity((dark ? 0.35 : 0.28) * k), blurRadius: 16 * k, offset: Offset(0, 5 * k))];

  // -- tipografi
  static TextStyle h(double size, {FontWeight w = FontWeight.w600, Color? color}) => TextStyle(fontSize: size, fontWeight: w, color: color ?? ink, height: 1.25);
  static TextStyle t(double size, {Color? color, FontWeight w = FontWeight.w400, double height = 1.4}) => TextStyle(fontSize: size, color: color ?? sub, fontWeight: w, height: height);
}

/// Latar Arena: gradien pastel + gumpalan cahaya statis.
class ArenaBackground extends StatelessWidget {
  final Widget child;
  const ArenaBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final bool d = ArenaFx.dark;
    Widget blob(Alignment a, Color c, double size) => Align(
          alignment: a,
          child: IgnorePointer(
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [c.withOpacity(d ? 0.16 : 0.30), c.withOpacity(0)])),
            ),
          ),
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: d ? const [Color(0xFF0D1224), Color(0xFF121933), Color(0xFF0F1A2B)] : const [Color(0xFFF6F3FF), Color(0xFFEFF9FF), Color(0xFFFFF6EE)],
        ),
      ),
      child: Stack(children: [
        blob(const Alignment(-1.2, -1.1), ArenaFx.lavender, 340),
        blob(const Alignment(1.3, -0.4), ArenaFx.sky, 300),
        blob(const Alignment(-0.6, 1.3), ArenaFx.mint, 320),
        blob(const Alignment(1.2, 1.2), ArenaFx.pink, 260),
        Positioned.fill(child: child),
      ]),
    );
  }
}

/// Kartu kaca lembut tanpa garis tepi.
class ArenaPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool active;
  final double radius;
  final Color? color;
  const ArenaPanel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.active = false, this.radius = 20, this.color});
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (ArenaFx.dark ? ArenaFx.surface.withOpacity(active ? 0.95 : 0.82) : Colors.white.withOpacity(active ? 0.96 : 0.80)),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: active ? ArenaFx.glow(ArenaFx.accent, 0.5) : ArenaFx.soft(),
      ),
      child: child,
    );
  }
}

class ArenaLabel extends StatelessWidget {
  final String text;
  final String? trailing;
  const ArenaLabel(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 8),
      child: Row(children: [
        Expanded(child: Text(text, style: ArenaFx.h(13.5, w: FontWeight.w600))),
        if (trailing != null) Text(trailing!, style: ArenaFx.t(12)),
      ]),
    );
  }
}

/// Tombol. primary = gradien pastel; lainnya = kaca lembut. Tinggi minimal 44.
class ArenaButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool primary;
  final double height;
  final bool expand;
  const ArenaButton(this.label, {super.key, this.icon, this.onTap, this.primary = false, this.height = 48, this.expand = false});
  @override
  Widget build(BuildContext context) {
    final bool off = onTap == null;
    final double h = math.max(math.min(height, 52), 44);
    final Color fg = primary ? ArenaFx.onGrad : ArenaFx.ink;
    final Widget content = Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 8)],
      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: fg))),
    ]);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: off ? 0.5 : 1,
      child: GestureDetector(
        onTap: off
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: Container(
          height: h,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            gradient: primary ? ArenaFx.grad : null,
            color: primary ? null : (ArenaFx.dark ? ArenaFx.surface2 : Colors.white.withOpacity(0.9)),
            borderRadius: BorderRadius.circular(h / 2.4),
            boxShadow: off ? null : (primary ? ArenaFx.glow(ArenaFx.lavender, 0.6) : ArenaFx.soft(0.6)),
          ),
          child: content,
        ),
      ),
    );
  }
}

class ArenaIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  final double size;
  const ArenaIconBtn(this.icon, {super.key, required this.tooltip, this.onTap, this.active = false, this.size = 42});
  @override
  Widget build(BuildContext context) {
    final double s = math.max(size, 40);
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: Container(
          width: s,
          height: s,
          decoration: BoxDecoration(
            gradient: active ? ArenaFx.grad : null,
            color: active ? null : (ArenaFx.dark ? ArenaFx.surface2 : Colors.white.withOpacity(0.9)),
            borderRadius: BorderRadius.circular(s / 2.8),
            boxShadow: ArenaFx.soft(0.6),
          ),
          child: Icon(icon, size: s * 0.44, color: active ? ArenaFx.onGrad : ArenaFx.body),
        ),
      ),
    );
  }
}

class ArenaChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  const ArenaChip(this.label, {super.key, this.selected = false, this.onTap, this.icon});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected ? ArenaFx.grad : null,
          color: selected ? null : (ArenaFx.dark ? ArenaFx.surface2 : Colors.white.withOpacity(0.85)),
          borderRadius: BorderRadius.circular(14),
          boxShadow: selected ? ArenaFx.glow(ArenaFx.lavender, 0.4) : ArenaFx.soft(0.4),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: selected ? ArenaFx.onGrad : ArenaFx.body), const SizedBox(width: 6)],
          Text(label, style: TextStyle(fontSize: 13, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? ArenaFx.onGrad : ArenaFx.body)),
        ]),
      ),
    );
  }
}

/// Label kecil berwarna pastel.
class ArenaTag extends StatelessWidget {
  final String text;
  final Color? color;
  const ArenaTag(this.text, {super.key, this.color});
  @override
  Widget build(BuildContext context) {
    final Color c = color ?? ArenaFx.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withOpacity(ArenaFx.dark ? 0.20 : 0.13), borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: ArenaFx.tone(c))),
    );
  }
}

class ArenaPill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? color;
  const ArenaPill(this.text, {super.key, this.icon, this.color});
  @override
  Widget build(BuildContext context) {
    final Color c = color ?? ArenaFx.accent;
    final Color fg = ArenaFx.tone(c);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: c.withOpacity(ArenaFx.dark ? 0.20 : 0.14), borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: fg))),
      ]),
    );
  }
}

class ArenaSegment extends StatelessWidget {
  final List<String> items;
  final int value;
  final ValueChanged<int> onChanged;
  const ArenaSegment({super.key, required this.items, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: ArenaFx.dark ? ArenaFx.surface.withOpacity(0.85) : Colors.white.withOpacity(0.75), borderRadius: BorderRadius.circular(16), boxShadow: ArenaFx.soft(0.4)),
      child: Row(children: [
        for (int i = 0; i < items.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(i);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                height: 38,
                margin: EdgeInsets.only(right: i == items.length - 1 ? 0 : 4),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(gradient: i == value ? ArenaFx.grad : null, borderRadius: BorderRadius.circular(12)),
                child: Text(items[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: i == value ? ArenaFx.onGrad : ArenaFx.sub, fontWeight: i == value ? FontWeight.w600 : FontWeight.w400)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Kartu pilihan (mode, opsi lobi): ikon pastel + judul + keterangan singkat.
class ArenaTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final Color color;
  final VoidCallback? onTap;
  final Widget? badge;
  const ArenaTile({super.key, required this.icon, required this.title, required this.subtitle, required this.color, this.onTap, this.badge});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          decoration: BoxDecoration(
            color: ArenaFx.dark ? ArenaFx.surface.withOpacity(0.88) : Colors.white.withOpacity(0.88),
            borderRadius: BorderRadius.circular(20),
            boxShadow: ArenaFx.soft(0.6),
          ),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: color.withOpacity(ArenaFx.dark ? 0.24 : 0.22), borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: ArenaFx.tone(color), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(title, style: ArenaFx.h(14))),
                  if (badge != null) ...[const SizedBox(width: 6), badge!],
                ]),
                const SizedBox(height: 2),
                Text(subtitle, style: ArenaFx.t(12)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: ArenaFx.sub.withOpacity(0.7)),
          ]),
        ),
      ),
    );
  }
}
