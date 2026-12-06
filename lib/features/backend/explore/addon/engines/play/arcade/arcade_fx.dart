// ============================================================================
// KIT DESAIN ARCADE — membulat lembut & berdimensi (pastel, tanpa neon)
// • panel kaca bergradasi putih → lavender, tepi cahaya tipis di atas,
//   bayangan berlapis bernuansa periwinkle (terasa melayang)
// • tombol kapsul/bulat yang "timbul": bayangan bawah padat, turun 2 px saat
//   ditekan
// • angka huruf mono yang berputar naik, garis cahaya bergradasi
// • lencana peringkat berbentuk koin berkilau
// Dipakai HUD, dialog, dan tombol kontrol arcade.
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:material_ui/material_ui.dart';

import '../../labs/wb/modules/whiteboard/widgets/english_fx.dart';

class Fx {
  static const Color ink = Color(0xFF2B3150);
  static const Color body = Color(0xFF4A5175);
  static const Color sub = Color(0xFF6B7290);
  static const Color glass = Color(0xEBFFFFFF);
  static const Color glassHi = Color(0xF7FFFFFF);
  static const Color tile = Color(0xFFF3F5FF);
  static const Color track = Color(0xFFE6E8F6);
  static const Color peri = Color(0xFFAAB6FF);
  static const Color periHi = Color(0xFFC6CDFF);
  static const Color periLo = Color(0xFF9CA8F6);
  static const Color periEdge = Color(0xFF7F8AD8);
  static const Color periSoft = Color(0xFFDCE1FF);
  static const Color periInk = Color(0xFF1F2A5C);
  static const Color periText = Color(0xFF4B57B8);
  static const Color pink = Color(0xFFF5A8C8);
  static const Color mintLine = Color(0xFF9FE3C6);
  static const Color lilac = Color(0xFFEBE6FF);
  static const Color lilacInk = Color(0xFF4B3F99);
  static const Color mint = Color(0xFFD9F5E9);
  static const Color mintInk = Color(0xFF1F5C45);
  static const Color mintGlow = Color(0xFF96E2C4);
  static const Color rose = Color(0xFFFFE1E6);
  static const Color roseInk = Color(0xFF8A2F43);
  static const Color roseGlow = Color(0xFFFFB0BE);
  static const Color peachInk = Color(0xFF8A5A1C);
  static const Color star = Color(0xFFFFC56E);
  static const List<Color> glow = [peri, pink, mintLine];

  /// Bayangan berlapis: dekat (tajam tipis) + jauh (lembut menyebar).
  static const List<BoxShadow> shadow = [
    BoxShadow(color: Color(0x143C468C), blurRadius: 3, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x30465A78), blurRadius: 24, offset: Offset(0, 10)),
  ];
  static const List<BoxShadow> shadowSoft = [
    BoxShadow(color: Color(0x123C468C), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x1F465A78), blurRadius: 12, offset: Offset(0, 5)),
  ];

  /// Gradasi permukaan kaca (putih → lavender sangat muda).
  static const LinearGradient glassGrad = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF7FFFFFF), Color(0xEBF3F2FF)]);
  static const LinearGradient tileGrad = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFFFFF), Color(0xFFF2F4FD)]);
  static const LinearGradient primaryGrad = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [periHi, periLo]);
  static const LinearGradient secondaryGrad = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFFFFF), Color(0xFFECEFFB)]);

  /// Tepi cahaya tipis (bukan garis tegas): putih tembus pandang.
  static const BorderSide rim = BorderSide(color: Color(0xB3FFFFFF), width: 1);

  static TextStyle t(double s, {Color c = ink, FontWeight w = FontWeight.w400, double? h, double ls = 0}) =>
      TextStyle(fontSize: s, color: c, fontWeight: w, height: h, letterSpacing: ls, decoration: TextDecoration.none);

  /// Angka & label teknis: huruf mono, lebar tetap.
  static TextStyle mono(double s, {Color c = ink, FontWeight w = FontWeight.w500, double ls = 0.4}) => TextStyle(
    fontFamily: 'RobotoMono',
    fontFamilyFallback: EnFx.monoFallback,
    fontSize: s,
    color: c,
    fontWeight: w,
    letterSpacing: ls,
    decoration: TextDecoration.none,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// Label kecil berjarak huruf lebar (tetap huruf kecil).
  static TextStyle label(double s, {Color c = periText}) => mono(s, c: c, w: FontWeight.w400, ls: 1.1);

  /// Bentuk membulat. [r] = ukuran lama (radius akhir = r × 2).
  static ShapeBorder cut(double r, {bool rimLight = false}) => RoundedRectangleBorder(borderRadius: BorderRadius.circular(r * 2), side: rimLight ? rim : BorderSide.none);

  /// "01.240" — angka dengan nol di depan & titik ribuan.
  static String digits(int n, {int pad = 0}) {
    final String raw = n.abs().toString().padLeft(pad, '0');
    final StringBuffer b = StringBuffer();
    for (int i = 0; i < raw.length; i++) {
      if (i > 0 && (raw.length - i) % 3 == 0) b.write('.');
      b.write(raw[i]);
    }
    return n < 0 ? '-$b' : b.toString();
  }
}

// ---------------------------------------------------------------------------
/// Garis cahaya bergradasi (progres).
class FxGlowLine extends StatelessWidget {
  const FxGlowLine({super.key, this.height = 4, this.value = 1});
  final double height;
  final double value;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Fx.track),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0.0, 1.0),
            child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: Fx.glow))),
          ),
        ],
      ),
    ),
  );
}

/// Panel kaca membulat & melayang. [ticks] dibiarkan untuk kompatibilitas.
class FxPanel extends StatelessWidget {
  const FxPanel({super.key, required this.child, this.padding = const EdgeInsets.all(12), this.cut = 10, this.color, this.ticks = false, this.width, this.height, this.shadow = true});
  final Widget child;
  final EdgeInsets padding;
  final double cut;

  /// null = gradasi kaca bawaan.
  final Color? color;
  final bool ticks, shadow;
  final double? width, height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    padding: padding,
    decoration: ShapeDecoration(
      color: color == null || color == Fx.glass || color == Fx.glassHi ? null : color,
      gradient: color == null || color == Fx.glass || color == Fx.glassHi ? Fx.glassGrad : null,
      shape: Fx.cut(cut, rimLight: true),
      shadows: shadow ? Fx.shadow : null,
    ),
    child: child,
  );
}

/// Keycap kecil: petunjuk tombol keyboard ("esc", "enter", "A").
class FxKey extends StatelessWidget {
  const FxKey(this.text, {super.key, this.on = false, this.dark = false});
  final String text;
  final bool on, dark;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(color: on ? Fx.peri : (dark ? const Color(0x73FFFFFF) : const Color(0xFFEEF0FB)), borderRadius: BorderRadius.circular(6)),
    child: Text(text, style: Fx.mono(10.5, c: on || dark ? Fx.periInk : Fx.body, w: FontWeight.w400, ls: 0.2)),
  );
}

// ---------------------------------------------------------------------------
/// Permukaan tombol "timbul": turun 2 px & bayangan menipis saat ditekan.
class FxPressable extends StatefulWidget {
  const FxPressable({super.key, required this.child, required this.onTap, required this.shape, this.primary = false, this.width, this.height, this.tint});
  final Widget child;
  final VoidCallback? onTap;
  final ShapeBorder shape;
  final bool primary;
  final double? width, height;

  /// Gradasi pengganti (mis. hijau untuk jawaban benar).
  final Gradient? tint;

  @override
  State<FxPressable> createState() => _FxPressableState();
}

class _FxPressableState extends State<FxPressable> {
  final ValueNotifier<bool> _down = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _down.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool p = widget.primary;
    final Color edge = p ? Fx.periEdge : const Color(0xFFD5D9EE);
    return Listener(
      onPointerDown: (_) => _down.value = widget.onTap != null,
      onPointerUp: (_) => _down.value = false,
      onPointerCancel: (_) => _down.value = false,
      child: GestureDetector(
        onTap: widget.onTap,
        child: ValueListenableBuilder<bool>(
          valueListenable: _down,
          builder: (_, d, child) => AnimatedContainer(
            duration: const Duration(milliseconds: 80),
            width: widget.width,
            height: widget.height,
            transform: Matrix4.translationValues(0, d ? 2 : 0, 0),
            decoration: ShapeDecoration(
              gradient: widget.tint ?? (p ? Fx.primaryGrad : Fx.secondaryGrad),
              shape: widget.shape,
              shadows: [
                BoxShadow(color: edge, offset: Offset(0, d ? 1 : 3)),
                BoxShadow(color: p ? const Color(0x52646EDC) : const Color(0x2E465A78), blurRadius: d ? 8 : 18, offset: Offset(0, d ? 3 : 8)),
              ],
            ),
            child: child,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Tombol kapsul. [keyHint] menampilkan keycap di kanan.
class FxButton extends StatelessWidget {
  const FxButton(this.label, {super.key, required this.onTap, this.icon, this.primary = false, this.expand = false, this.height = 48, this.keyHint});
  final String label;
  final IconData? icon;
  final bool primary, expand;
  final double height;
  final String? keyHint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color fg = primary ? Fx.periInk : Fx.body;
    final TextStyle st = Fx.t(14, c: fg, w: primary ? FontWeight.w500 : FontWeight.w400);
    final Widget text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: st);
    return FxPressable(
      onTap: onTap,
      primary: primary,
      height: height,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 10)],
            // Expanded hanya bila lebar dibatasi (expand)
            if (expand) Expanded(child: text) else text,
            if (keyHint != null) ...[const SizedBox(width: 10), FxKey(keyHint!, dark: primary)],
          ],
        ),
      ),
    );
  }
}

/// Tombol ikon bulat (kembali, jeda).
class FxIconButton extends StatelessWidget {
  const FxIconButton(this.icon, {super.key, required this.tooltip, required this.onTap, this.size = 40});
  final IconData icon;
  final String tooltip;
  final double size;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: FxPressable(
      onTap: onTap,
      width: size,
      height: size,
      shape: const CircleBorder(),
      child: Icon(icon, size: size * 0.46, color: Fx.body),
    ),
  );
}

/// Angka yang berputar naik ke nilai baru.
class FxCount extends StatelessWidget {
  const FxCount(this.value, {super.key, required this.style, this.pad = 0, this.suffix = ''});
  final int value;
  final TextStyle style;
  final int pad;
  final String suffix;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(end: value.toDouble()),
    duration: const Duration(milliseconds: 650),
    curve: Curves.easeOutCubic,
    builder: (_, v, __) => Text('${Fx.digits(v.round(), pad: pad)}$suffix', maxLines: 1, style: style),
  );
}

/// Kotak angka hasil: label mono kecil + angka besar (berputar naik).
class FxTile extends StatelessWidget {
  const FxTile(this.label, {super.key, this.value, this.text, this.color = Fx.ink, this.suffix = ''});
  final String label;
  final int? value;
  final String? text;
  final String suffix;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
    decoration: ShapeDecoration(gradient: Fx.tileGrad, shape: Fx.cut(7, rimLight: true), shadows: Fx.shadowSoft),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, maxLines: 1, style: Fx.label(10.5, c: Fx.sub)),
        const SizedBox(height: 3),
        if (value != null) FxCount(value!, suffix: suffix, style: Fx.mono(18, c: color)) else Text(text ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: Fx.mono(18, c: color)),
      ],
    ),
  );
}

/// Muncul halus: pudar + naik sedikit, dengan jeda [delay] (ms).
class FxEnter extends StatelessWidget {
  const FxEnter({super.key, required this.child, this.delay = 0, this.dy = 14});
  final Widget child;
  final int delay;
  final double dy;
  @override
  Widget build(BuildContext context) {
    final int total = 420 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * dy), child: c)),
    );
  }
}

/// Lencana peringkat (S / A / B / C) berbentuk koin berkilau.
class FxRank extends StatelessWidget {
  const FxRank(this.rank, {super.key, this.size = 64});
  final String rank;
  final double size;
  @override
  Widget build(BuildContext context) {
    final Color tint = switch (rank) {
      'S' => const Color(0xFFFFD58A),
      'A' => Fx.peri,
      'B' => Fx.mintGlow,
      _ => Fx.roseGlow,
    };
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.elasticOut,
      builder: (_, v, c) => Transform.scale(scale: v, child: c),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(center: const Alignment(-0.35, -0.45), radius: 0.95, colors: [Colors.white, Color.lerp(Colors.white, tint, 0.45)!, tint], stops: const [0, 0.4, 1]),
          boxShadow: [BoxShadow(color: tint.withValues(alpha: 0.55), blurRadius: 22, offset: const Offset(0, 10)), const BoxShadow(color: Color(0x1F3C468C), blurRadius: 3, offset: Offset(0, 1))],
        ),
        child: Text(rank, style: Fx.mono(size * 0.48, c: Fx.periInk, w: FontWeight.w500, ls: 0)),
      ),
    );
  }

  /// Peringkat dari persentase benar.
  static String of(int score, int total) {
    if (total <= 0) return 'C';
    final double p = score / math.max(1, total);
    if (p >= 0.9) return 'S';
    if (p >= 0.75) return 'A';
    if (p >= 0.5) return 'B';
    return 'C';
  }
}
