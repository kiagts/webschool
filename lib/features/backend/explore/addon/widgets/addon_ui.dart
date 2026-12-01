// ============================================================================
// GAYA ADDON SKULHUB — modern, lembut, mendukung tema gelap.
// Tanpa garis tepi: pemisah memakai permukaan berlapis + bayangan halus.
// Semua warna dibaca dari Theme (brightness) sehingga otomatis ikut dark mode.
// ============================================================================

import 'package:material_ui/material_ui.dart';

class AddonUi {
  final bool dark;
  const AddonUi._(this.dark);

  /// Mengikuti tema aplikasi (ThemeController → MaterialApp.theme). Kecerahan
  /// latar ikut diperiksa, berjaga-jaga bila tema gelap tidak menyetel `brightness`.
  static AddonUi of(BuildContext context) => AddonUi._(isDarkTheme(Theme.of(context)));

  static bool isDarkTheme(ThemeData th) => th.brightness == Brightness.dark || th.scaffoldBackgroundColor.computeLuminance() < 0.18;

  // ---------------------------------------------------------------- permukaan
  Color get bg => dark ? const Color(0xFF0B1020) : const Color(0xFFF5F6FB);
  Color get surface => dark ? const Color(0xFF141A2C) : Colors.white;
  Color get surface2 => dark ? const Color(0xFF1B2238) : const Color(0xFFF0F2F8);
  Color get surface3 => dark ? const Color(0xFF232B45) : const Color(0xFFE7EAF3);

  // ---------------------------------------------------------------- teks
  Color get text => dark ? const Color(0xFFF1F5F9) : const Color(0xFF111827);
  Color get sub => dark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280);
  Color get faint => dark ? const Color(0xFF64748B) : const Color(0xFF9CA3AF);

  // ---------------------------------------------------------------- aksen
  static const Color green = Color(0xFF10B981);
  static const Color gold = Color(0xFFF59E0B);
  static const Color sky = Color(0xFF0EA5E9);
  static const Color indigo = Color(0xFF6366F1);
  static const Color rose = Color(0xFFF43F5E);

  /// Warna lembut dari [c] di atas permukaan (pastel di terang, redup di gelap).
  Color soft(Color c, [double amount = 0.14]) => Color.lerp(surface, c, dark ? (amount * 1.5).clamp(0.0, 1.0) : amount)!;

  /// Versi teks yang terbaca dari warna aksen (sedikit lebih terang di gelap).
  Color onSoft(Color c) => dark ? Color.lerp(c, Colors.white, 0.35)! : Color.lerp(c, Colors.black, 0.18)!;

  /// Garis rambut ala admin dashboard (sangat tipis, hampir tak terlihat).
  Color get line => dark ? Colors.white.withOpacity(0.07) : const Color(0xFF0F172A).withOpacity(0.08);

  /// Bayangan minimal (gaya admin): hanya memberi kedalaman tipis.
  List<BoxShadow> shadow([Color? tint, double strength = 1]) => strength <= 0 ? const <BoxShadow>[] : [BoxShadow(color: Colors.black.withOpacity((dark ? 0.22 : 0.025) * strength.clamp(0.0, 2.0)), blurRadius: 12, offset: const Offset(0, 4))];

  /// Kartu standar: permukaan + garis rambut + bayangan minimal.
  BoxDecoration card({double radius = 16, Color? color, Color? shadowTint, double shadowStrength = 1, bool border = true}) => BoxDecoration(
    color: color ?? surface,
    borderRadius: BorderRadius.circular(radius),
    border: border ? Border.all(color: line) : null,
    boxShadow: shadow(shadowTint, shadowStrength),
  );
}

/// Efek tekan (mengecil) & hover (membesar sedikit) TANPA setState:
/// state disimpan di ValueNotifier, hanya Transform yang dibangun ulang.
class PressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressed, hovered;
  const PressScale({super.key, required this.child, this.onTap, this.pressed = 0.97, this.hovered = 1.0});
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  final ValueNotifier<double> _scale = ValueNotifier<double>(1);
  bool _hover = false;

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  void _set(bool down) => _scale.value = down ? widget.pressed : (_hover ? widget.hovered : 1);

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) {
        _hover = true;
        _set(false);
      },
      onExit: (_) {
        _hover = false;
        _set(false);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTap: widget.onTap,
        child: ValueListenableBuilder<double>(
          valueListenable: _scale,
          child: widget.child,
          builder: (_, v, child) => AnimatedScale(scale: v, duration: const Duration(milliseconds: 140), curve: Curves.easeOut, child: child),
        ),
      ),
    );
  }
}

/// Pil lembut (tanpa garis tepi).
class AddonPill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  final bool solid;
  const AddonPill(this.text, {super.key, required this.color, this.icon, this.solid = false});

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    final Color fg = solid ? Colors.white : ui.onSoft(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: solid ? color : ui.soft(color, 0.14), borderRadius: BorderRadius.circular(30)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 5)],
          Text(
            text,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500, color: fg),
          ),
        ],
      ),
    );
  }
}

/// Tombol utama: warna solid kontras, sudut 12, kilau halus di atas
/// (kesan modern-futuristik tapi bersih). Tanpa setState.
class AddonPrimaryButton extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final double height;
  final double? progress; // 0..1 → isi tombol menjadi bar progres
  const AddonPrimaryButton({super.key, required this.text, required this.icon, required this.color, this.onTap, this.height = 46, this.progress});

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    final bool off = onTap == null && progress == null;
    final Color c = off ? ui.surface3 : color;
    final Color fg = off ? ui.faint : Colors.white;
    return PressScale(
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: c,
          gradient: off ? null : LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(c, Colors.white, 0.10)!, c]),
          boxShadow: off ? null : [BoxShadow(color: c.withOpacity(ui.dark ? 0.35 : 0.22), blurRadius: 10, offset: const Offset(0, 3))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (progress != null && progress! >= 0)
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress!.clamp(0.0, 1.0),
                  child: Container(color: Colors.white.withOpacity(0.22)),
                ),
              ),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 17, color: fg),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tombol sekunder lembut.
class AddonSoftButton extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  const AddonSoftButton({super.key, required this.text, required this.icon, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    return Material(
      color: ui.soft(color, ui.dark ? 0.16 : 0.13),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: ui.onSoft(color)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: ui.onSoft(color)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tombol ikon bulat (tutup/kembali) — semi transparan di atas sampul.
class AddonCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool onImage;
  final String? tooltip;
  const AddonCircleButton({super.key, required this.icon, required this.onTap, this.onImage = false, this.tooltip});

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    final Widget b = Material(
      color: onImage ? Colors.black.withOpacity(0.32) : ui.surface,
      shape: onImage ? const CircleBorder() : CircleBorder(side: BorderSide(color: ui.line)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 18, color: onImage ? Colors.white : ui.text),
        ),
      ),
    );
    return tooltip == null ? b : Tooltip(message: tooltip!, child: b);
  }
}

/// Kerangka abu lembut saat memuat.
class AddonSkeleton extends StatefulWidget {
  final double? width, height;
  final double radius;
  const AddonSkeleton({super.key, this.width, this.height, this.radius = 18});
  @override
  State<AddonSkeleton> createState() => _AddonSkeletonState();
}

class _AddonSkeletonState extends State<AddonSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    return AnimatedBuilder(
      animation: _a,
      builder: (_, __) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: Color.lerp(ui.surface2, ui.surface3, _a.value), borderRadius: BorderRadius.circular(widget.radius)),
      ),
    );
  }
}

/// Tema lembut untuk seluruh isi addon (engine, game, lab): chip, tombol,
/// kolom isian, kartu, dialog — TANPA garis tepi, teks ringkas, ikut dark mode.
class AddonSoftTheme extends StatelessWidget {
  final Widget child;
  final Color? accent;
  const AddonSoftTheme({super.key, required this.child, this.accent});

  @override
  Widget build(BuildContext context) {
    final AddonUi ui = AddonUi.of(context);
    final ThemeData base = Theme.of(context);
    final Color c = accent ?? AddonUi.indigo;
    final OutlineInputBorder none = OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none);
    const StadiumBorder pill = StadiumBorder();
    const TextStyle btn = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);
    return Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: ui.bg,
        cardColor: ui.surface,
        dividerColor: ui.surface3,
        colorScheme: base.colorScheme.copyWith(primary: c, surface: ui.surface),
        cardTheme: base.cardTheme.copyWith(
          elevation: 0,
          color: ui.surface,
          surfaceTintColor: Colors.transparent,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        appBarTheme: base.appBarTheme.copyWith(
          backgroundColor: ui.bg,
          foregroundColor: ui.text,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          titleTextStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ui.text),
        ),
        chipTheme: base.chipTheme.copyWith(
          side: BorderSide.none,
          shape: pill,
          backgroundColor: ui.surface,
          selectedColor: ui.soft(c, 0.20),
          disabledColor: ui.surface2,
          labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ui.text),
          secondaryLabelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ui.onSoft(c)),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          showCheckmark: false,
          elevation: 0,
          pressElevation: 0,
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(side: BorderSide.none, backgroundColor: ui.soft(c, 0.12), foregroundColor: ui.onSoft(c), shape: pill, textStyle: btn, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(backgroundColor: c, foregroundColor: Colors.white, elevation: 0, shape: pill, textStyle: btn, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(backgroundColor: c, foregroundColor: Colors.white, elevation: 0, shape: pill, textStyle: btn),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: ui.onSoft(c), shape: pill, textStyle: btn),
        ),
        iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: ui.text)),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            side: const MaterialStatePropertyAll(BorderSide.none),
            backgroundColor: MaterialStateProperty.resolveWith((s) => s.contains(MaterialState.selected) ? ui.soft(c, 0.22) : ui.surface2),
            foregroundColor: MaterialStatePropertyAll(ui.text),
            textStyle: const MaterialStatePropertyAll(TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: ui.surface2,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: none,
          enabledBorder: none,
          focusedBorder: none,
          disabledBorder: none,
          errorBorder: none,
          focusedErrorBorder: none,
          hintStyle: TextStyle(fontSize: 13, color: ui.faint),
        ),
        dividerTheme: DividerThemeData(color: ui.surface3, thickness: 1, space: 1),
        dialogTheme: base.dialogTheme.copyWith(
          backgroundColor: ui.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        ),
        bottomSheetTheme: base.bottomSheetTheme.copyWith(
          backgroundColor: ui.surface,
          surfaceTintColor: Colors.transparent,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        ),
        listTileTheme: base.listTileTheme.copyWith(
          titleTextStyle: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ui.text),
          subtitleTextStyle: TextStyle(fontSize: 12, color: ui.sub),
        ),
        sliderTheme: base.sliderTheme.copyWith(activeTrackColor: c, inactiveTrackColor: ui.soft(c, 0.20), thumbColor: c, overlayColor: c.withOpacity(0.12), trackHeight: 4),
        progressIndicatorTheme: ProgressIndicatorThemeData(color: c, linearTrackColor: ui.soft(c, 0.16)),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: ui.text),
        child: child,
      ),
    );
  }
}
