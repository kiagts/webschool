// ============================================================================
// LAB BAHASA INGGRIS — GAYA "BIRU LANGIT" (gelap & terang)
// • Tanpa garis tepi: pemisah = beda warna permukaan + sudut membulat.
// • Tanpa glow/gradien: aksen biru langit polos hanya untuk yang aktif/utama.
// • Ringan untuk HP lemah: tanpa grid titik, bayangan hanya di tema terang.
// • EnFxStage: alat layar penuh — tombol mengambang (kembali · atur), semua
//   pilihan di bottom sheet (bawaan Flutter, aman dengan go_router).
// Semua widget tanpa setState.
// ============================================================================

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../theme/board_theme.dart';
import '../../../utils/english/english_voice.dart';

class EnFx {
  static bool get dark => ProTokens.t.isDark;

  // -- permukaan (netral, sedikit hangat — biar aksen jingga yang menonjol)
  static Color get bg => dark ? const Color(0xFF0F1720) : const Color(0xFFF6F7F9);
  static Color get surface => dark ? const Color(0xFF18222E) : Colors.white;
  static Color get surface2 => dark ? const Color(0xFF202C3A) : const Color(0xFFEDF0F3);
  static Color get stage => dark ? const Color(0xFF141E29) : const Color(0xFFEEF1F4);
  static Color get sheet => dark ? const Color(0xFF1A2430) : Colors.white;

  /// Isi tipis (bukan garis): trek progres, pemisah halus.
  static Color get line => dark ? const Color(0x14FFFFFF) : const Color(0x0F14202C);
  static Color get lineSoft => dark ? const Color(0x0DFFFFFF) : const Color(0x0A14202C);

  /// Grid titik dihapus (ringan & bersih) — tetap ada agar kode lama aman.
  static Color get dots => Colors.transparent;

  // -- teks
  static Color get ink => dark ? const Color(0xFFE8EEF4) : const Color(0xFF14202C);
  static Color get sub => dark ? const Color(0xFF8A9AAB) : const Color(0xFF5E6B78);
  static Color get body => dark ? const Color(0xFFC9D3DD) : const Color(0xFF2E3B48);

  // -- aksen JINGGA HANGAT + tosca (nama lama dipertahankan agar kode lama aman:
  //    sky/cyan = aksen utama, teal/indigo = aksen kedua)
  static const Color orange = Color(0xFFF97316);
  static const Color sky = orange;
  static const Color cyan = orange; // isi/elemen aktif
  static const Color teal = Color(0xFF14B8A6); // aksen kedua
  static const Color indigo = teal;
  static Color get cyanInk => dark ? const Color(0xFFFDBA74) : const Color(0xFFC2410C);
  static Color get cyanStrong => dark ? const Color(0xFFFED7AA) : const Color(0xFF9A3412);
  static Color get indigoInk => dark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);
  static const Color onGrad = Color(0xFF3B1204); // teks di atas isi jingga (kontras tinggi)
  static const Color good = Color(0xFF22C55E);
  static const Color bad = Color(0xFFF43F5E);
  static const Color warn = Color(0xFFEAB308);

  /// Dulu gradien — kini warna polos (nama dipertahankan). Sedikit lebih gelap
  /// di tema terang agar teks besar berwarna jingga tetap terbaca.
  static LinearGradient get grad => dark ? const LinearGradient(colors: [Color(0xFFFB923C), Color(0xFFFB923C)]) : const LinearGradient(colors: [Color(0xFFEA580C), Color(0xFFEA580C)]);

  /// Isi lembut untuk item terpilih.
  static Color get selFill => dark ? const Color(0x33F97316) : const Color(0x1FF97316);

  /// Bayangan lembut hanya di tema terang (tanpa glow).
  static List<BoxShadow> glow([double a = 0.18]) => dark ? const <BoxShadow>[] : [BoxShadow(color: const Color(0xFF14202C).withOpacity(0.06), blurRadius: 14, offset: const Offset(0, 4))];

  static const List<String> monoFallback = ['monospace', 'Menlo', 'Consolas', 'Courier New'];
  static TextStyle mono(double size, Color color, {FontWeight weight = FontWeight.w500}) => TextStyle(fontFamily: 'RobotoMono', fontFamilyFallback: monoFallback, fontSize: size, color: color, fontWeight: weight, letterSpacing: 0);

  static TextStyle title = const TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
  static TextStyle h(double size, {FontWeight w = FontWeight.w600}) => TextStyle(fontSize: size, fontWeight: w, color: ink, height: 1.2);
  static TextStyle t(double size, {Color? color, FontWeight w = FontWeight.w400, double height = 1.4}) => TextStyle(fontSize: size, color: color ?? sub, fontWeight: w, height: height);
}

/// Panel permukaan tanpa garis tepi; [active] = isi sedikit lebih terang.
class EnFxPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool active;
  final double radius;
  final Color? color;
  const EnFxPanel({super.key, required this.child, this.padding = const EdgeInsets.all(12), this.active = false, this.radius = 18, this.color});
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (active ? EnFx.surface2 : EnFx.surface),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: active ? EnFx.glow() : null,
      ),
      child: child,
    );
  }
}

/// Judul bagian kecil (13 w500) + teks kanan opsional.
class EnFxLabel extends StatelessWidget {
  final String text;
  final String? trailing;
  const EnFxLabel(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: EnFx.h(13, w: FontWeight.w500)),
        ),
        if (trailing != null) Text(trailing!, style: EnFx.t(11)),
      ],
    ),
  );
}

/// Tombol: utama (isi biru langit) atau sekunder (isi permukaan).
class EnFxButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool primary;
  final double height;
  final bool expand;
  const EnFxButton(this.label, {super.key, this.icon, this.onTap, this.primary = false, this.height = 44, this.expand = false});
  @override
  Widget build(BuildContext context) {
    final Color fg = primary ? EnFx.onGrad : EnFx.ink;
    final Widget content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 7)],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, fontWeight: primary ? FontWeight.w600 : FontWeight.w500, color: fg),
          ),
        ),
      ],
    );
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Material(
        color: primary ? EnFx.sky : EnFx.surface2,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: content),
          ),
        ),
      ),
    );
  }
}

/// Tombol ikon bulat-kotak (dengan tooltip).
class EnFxIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  final double size;
  const EnFxIconBtn(this.icon, {super.key, required this.tooltip, this.onTap, this.active = false, this.size = 40});
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? EnFx.selFill : EnFx.surface2,
        borderRadius: BorderRadius.circular(size * 0.34),
        child: InkWell(
          borderRadius: BorderRadius.circular(size * 0.34),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: math.min(20, size * 0.48), color: active ? EnFx.cyanInk : EnFx.body),
          ),
        ),
      ),
    );
  }
}

/// Chip pilihan; terpilih = isi biru langit lembut (tanpa garis).
class EnFxChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool mono;
  final IconData? icon;
  const EnFxChip(this.label, {super.key, this.selected = false, this.onTap, this.mono = false, this.icon});
  @override
  Widget build(BuildContext context) {
    final Color fg = selected ? EnFx.cyanStrong : EnFx.body;
    return Material(
      color: selected ? EnFx.selFill : EnFx.surface2,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 5)],
              Text(
                label,
                style: mono ? EnFx.mono(12, fg) : TextStyle(fontSize: 12.5, color: fg, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Label kecil (mis. "V2", "on · 2/27").
class EnFxTag extends StatelessWidget {
  final String text;
  final Color? color;
  const EnFxTag(this.text, {super.key, this.color});
  @override
  Widget build(BuildContext context) {
    final Color c = color ?? EnFx.cyanInk;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withOpacity(0.13), borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: EnFx.mono(10, c)),
    );
  }
}

/// Pil info mengambang (skor, nyawa, posisi) — untuk tampilan layar penuh.
class EnFxPill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? color;
  const EnFxPill(this.text, {super.key, this.icon, this.color});
  @override
  Widget build(BuildContext context) {
    final Color c = color ?? EnFx.cyanInk;
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: EnFx.surface2, borderRadius: BorderRadius.circular(16)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: c), const SizedBox(width: 5)],
          Text(
            text,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c),
          ),
        ],
      ),
    );
  }
}

/// Tab bergaris bawah (bisa digulir ke samping).
class EnFxTabs extends StatelessWidget {
  final List<String> tabs;
  final ValueNotifier<int> index;
  final ValueChanged<int>? onChanged;
  const EnFxTabs({super.key, required this.tabs, required this.index, this.onChanged});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ValueListenableBuilder<int>(
        valueListenable: index,
        builder: (_, cur, __) => ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 2),
          itemCount: tabs.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) => EnFxChip(
            tabs[i],
            selected: i == cur,
            onTap: () {
              index.value = i;
              onChanged?.call(i);
            },
          ),
        ),
      ),
    );
  }
}

/// Pilihan bersegmen (mis. V1 | V2 | V3 | V-ing | V-s).
class EnFxSegment extends StatelessWidget {
  final List<String> items;
  final int value;
  final ValueChanged<int> onChanged;
  final bool mono;
  const EnFxSegment({super.key, required this.items, required this.value, required this.onChanged, this.mono = true});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: EnFx.surface2, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          for (int i = 0; i < items.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 36,
                  margin: EdgeInsets.only(right: i == items.length - 1 ? 0 : 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: i == value ? EnFx.sky : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    items[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: mono ? EnFx.mono(12, i == value ? EnFx.onGrad : EnFx.sub) : TextStyle(fontSize: 12.5, color: i == value ? EnFx.onGrad : EnFx.sub, fontWeight: i == value ? FontWeight.w600 : FontWeight.w400),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// (Dulu grid titik.) Kini tidak menggambar apa-apa — ringan untuk HP lemah.
class EnFxDots extends CustomPainter {
  final Color color;
  final double gap;
  const EnFxDots(this.color, {this.gap = 16});
  @override
  void paint(Canvas canvas, Size size) {
    if (color.alpha == 0) return;
    final Paint p = Paint()..color = color;
    for (double y = gap / 2; y < size.height; y += gap) {
      for (double x = gap / 2; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 0.9, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant EnFxDots o) => o.color != color || o.gap != gap;
}

/// Tombol dengar dengan gelombang suara yang bergerak saat berbicara.
class EnFxSpeakButton extends StatefulWidget {
  final String text;
  final double size;
  final double? speed;
  const EnFxSpeakButton(this.text, {super.key, this.size = 44, this.speed});
  @override
  State<EnFxSpeakButton> createState() => _EnFxSpeakButtonState();
}

class _EnFxSpeakButtonState extends State<EnFxSpeakButton> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  final ValueNotifier<bool> _mine = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    EnglishVoice.instance.speaking.addListener(_sync);
  }

  void _sync() {
    final bool on = _mine.value && EnglishVoice.instance.speaking.value;
    if (!EnglishVoice.instance.speaking.value) _mine.value = false;
    if (on && !_a.isAnimating) {
      _a.repeat();
    } else if (!on && _a.isAnimating) {
      _a.stop();
      _a.value = 0;
    }
  }

  @override
  void dispose() {
    EnglishVoice.instance.speaking.removeListener(_sync);
    _a.dispose();
    _mine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Dengarkan',
      child: GestureDetector(
        onTap: () {
          _mine.value = true;
          EnglishVoice.instance.speak(widget.text, speed: widget.speed);
          _sync();
        },
        child: Container(
          width: widget.size + 6,
          height: widget.size,
          decoration: BoxDecoration(color: EnFx.sky, borderRadius: BorderRadius.circular(widget.size * 0.32)),
          child: AnimatedBuilder(
            animation: _a,
            builder: (_, __) => CustomPaint(painter: _WavePainter(_a.value, _a.isAnimating)),
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  final double t;
  final bool live;
  _WavePainter(this.t, this.live);
  static const List<double> _base = [0.35, 0.75, 0.5, 0.9, 0.4];
  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()
      ..color = EnFx.onGrad
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(2, size.height * 0.07);
    final double cx = size.width / 2, cy = size.height / 2;
    final double gap = size.height * 0.14;
    for (int i = 0; i < 5; i++) {
      final double k = live ? (0.35 + 0.65 * (0.5 + 0.5 * math.sin((t * 2 * math.pi) + i * 1.3)).abs()) : _base[i];
      final double h = size.height * 0.42 * k;
      final double x = cx + (i - 2) * gap;
      canvas.drawLine(Offset(x, cy - h / 2), Offset(x, cy + h / 2), p);
    }
  }

  @override
  bool shouldRepaint(covariant _WavePainter o) => o.t != t || o.live != live;
}

/// Kepala alat lama (dipertahankan untuk kompatibilitas).
class EnFxToolHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;
  const EnFxToolHeader({super.key, required this.title, this.subtitle, this.onBack, this.actions = const []});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Row(
        children: [
          if (onBack != null) ...[EnFxIconBtn(Icons.arrow_back_rounded, tooltip: 'Kembali', onTap: onBack), const SizedBox(width: 10)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.h(16)),
                if (subtitle != null) Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.t(11)),
              ],
            ),
          ),
          for (final Widget a in actions) Padding(padding: const EdgeInsets.only(left: 6), child: a),
        ],
      ),
    );
  }
}

/// Pilihan jawaban kuis (tanpa garis; status lewat warna isi).
class EnFxOption extends StatelessWidget {
  final String label;
  final bool? state; // null belum; true benar; false salah dipilih
  final bool reveal;
  final VoidCallback? onTap;
  const EnFxOption(this.label, {super.key, this.state, this.reveal = false, this.onTap});
  @override
  Widget build(BuildContext context) {
    Color bg = EnFx.surface2;
    final Color fg = EnFx.ink;
    if (state == true || reveal) {
      bg = EnFx.good.withOpacity(EnFx.dark ? 0.22 : 0.16);
    } else if (state == false) {
      bg = EnFx.bad.withOpacity(EnFx.dark ? 0.22 : 0.14);
    }
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: fg),
                ),
              ),
              if (state == true || reveal) const Icon(Icons.check_circle_rounded, size: 18, color: EnFx.good),
              if (state == false) const Icon(Icons.cancel_rounded, size: 18, color: EnFx.bad),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kalimat dengan kata kunci disorot, tanpa membedakan huruf besar.
class EnFxHighlight extends StatelessWidget {
  final String text;
  final String key_;
  final double size;
  const EnFxHighlight(this.text, this.key_, {super.key, this.size = 17});
  @override
  Widget build(BuildContext context) {
    final TextStyle base = TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: EnFx.ink, height: 1.3);
    final int i = key_.isEmpty ? -1 : text.toLowerCase().indexOf(RegExp('\\b${RegExp.escape(key_.toLowerCase())}\\b'));
    if (i < 0) return Text(text, style: base);
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: text.substring(0, i)),
          TextSpan(
            text: text.substring(i, i + key_.length),
            style: TextStyle(color: EnFx.cyanInk),
          ),
          TextSpan(text: text.substring(i + key_.length)),
        ],
      ),
    );
  }
}

// ============================================================================
// LAYAR PENUH + BOTTOM SHEET
// ============================================================================

/// Bottom sheet pengaturan (bawaan Flutter — bukan GetX).
class EnFxSheet {
  static Future<void> show(BuildContext context, {required String title, required WidgetBuilder builder, bool voice = true}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.4),
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (ctx) {
        final double maxH = MediaQuery.sizeOf(ctx).height * 0.82;
        return Theme(
          data: ProTokens.materialTheme(ProTokens.t),
          child: Container(
            constraints: BoxConstraints(maxHeight: maxH),
            decoration: BoxDecoration(
              color: EnFx.sheet,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 6),
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(color: EnFx.sub.withOpacity(0.35), borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 4, 10, 6),
                    child: Row(
                      children: [
                        Expanded(child: Text(title, style: EnFx.h(16))),
                        EnFxIconBtn(Icons.close_rounded, tooltip: 'Tutup', size: 36, onTap: () => Navigator.of(ctx).pop()),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          builder(ctx),
                          if (voice) ...[const SizedBox(height: 18), const EnFxVoiceSettings()],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Bagian kecil dalam bottom sheet: judul + isi.
class EnFxSheetSection extends StatelessWidget {
  final String title;
  final Widget child;
  final String? trailing;
  const EnFxSheetSection(this.title, {super.key, required this.child, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EnFxLabel(title, trailing: trailing),
        child,
      ],
    ),
  );
}

/// Pengaturan suara bersama (logat, pelan) — muncul di setiap bottom sheet.
class EnFxVoiceSettings extends StatefulWidget {
  const EnFxVoiceSettings({super.key});
  @override
  State<EnFxVoiceSettings> createState() => _EnFxVoiceSettingsState();
}

class _EnFxVoiceSettingsState extends State<EnFxVoiceSettings> {
  final ValueNotifier<int> _tick = ValueNotifier<int>(0);
  @override
  void dispose() {
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _tick,
      builder: (_, __, ___) {
        final EnglishVoice v = EnglishVoice.instance;
        return EnFxSheetSection(
          'Suara',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              EnFxChip(
                'Logat Amerika',
                selected: v.accent == 'en-US',
                onTap: () {
                  v.accent = 'en-US';
                  _tick.value++;
                },
              ),
              EnFxChip(
                'Logat Inggris',
                selected: v.accent == 'en-GB',
                onTap: () {
                  v.accent = 'en-GB';
                  _tick.value++;
                },
              ),
              EnFxChip(
                'Pelan',
                icon: Icons.slow_motion_video_rounded,
                selected: v.slow,
                onTap: () {
                  v.slow = !v.slow;
                  _tick.value++;
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Alat layar penuh: tombol mengambang kembali (kiri) · info (tengah/kanan) ·
/// atur (kanan, membuka bottom sheet). Isi memenuhi sisa layar.
class EnFxStage extends StatelessWidget {
  final Widget body;
  final String title;
  final VoidCallback? onBack;
  final List<Widget> hud;
  final WidgetBuilder? sheet;
  final String? sheetTitle;
  final List<Widget> actions;
  final Widget? bottom;
  final bool showTitle;

  /// Pilihan yang SELALU tampil di bawah judul (kelompok, deretan kata, mode).
  /// Yang jarang diganti masuk [sheet].
  final List<Widget> controls;
  const EnFxStage({super.key, required this.body, required this.title, this.onBack, this.hud = const [], this.sheet, this.sheetTitle, this.actions = const [], this.bottom, this.showTitle = true, this.controls = const []});

  void openSheet(BuildContext context) {
    if (sheet == null) return;
    EnFxSheet.show(context, title: sheetTitle ?? 'Atur · $title', builder: sheet!);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
          child: Row(
            children: [
              if (onBack != null) EnFxIconBtn(Icons.arrow_back_rounded, tooltip: 'Kembali', size: 40, onTap: onBack),
              const SizedBox(width: 10),
              Expanded(
                child: showTitle ? Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: EnFx.h(15)) : const SizedBox.shrink(),
              ),
              for (final Widget h in hud) Padding(padding: const EdgeInsets.only(left: 6), child: h),
              for (final Widget a in actions) Padding(padding: const EdgeInsets.only(left: 6), child: a),
              if (sheet != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Builder(
                    builder: (ctx) => EnFxIconBtn(Icons.tune_rounded, tooltip: 'Atur', size: 40, onTap: () => openSheet(ctx)),
                  ),
                ),
            ],
          ),
        ),
        for (final Widget c in controls) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 8), child: c),
        Expanded(child: body),
        if (bottom != null) bottom!,
      ],
    );
  }
}

/// Bar kelompok bersegmen (mis. Tempat · Gerak · Waktu). Selalu tampil.
/// Bila tidak muat, bisa digeser ke samping.
class EnFxGroupBar extends StatelessWidget {
  final List<String> items;
  final ValueListenable<int> value;
  final ValueChanged<int> onChanged;
  const EnFxGroupBar({super.key, required this.items, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: value,
      builder: (_, cur, __) => LayoutBuilder(
        builder: (_, box) {
          final bool fit = items.length * 78.0 <= box.maxWidth;
          Widget seg(int i) {
            final bool on = i == cur;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (!on) {
                  HapticFeedback.selectionClick();
                  onChanged(i);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: on ? EnFx.surface : Colors.transparent, borderRadius: BorderRadius.circular(10), boxShadow: on ? EnFx.glow() : null),
                alignment: Alignment.center,
                child: Text(
                  items[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? EnFx.cyanInk : EnFx.sub),
                ),
              ),
            );
          }

          final List<Widget> row = [for (int i = 0; i < items.length; i++) fit ? Expanded(child: seg(i)) : seg(i)];
          return Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: EnFx.surface2, borderRadius: BorderRadius.circular(13)),
            child: fit
                ? Row(children: row)
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: row),
                  ),
          );
        },
      ),
    );
  }
}

/// Deretan pilihan yang bisa digeser (mis. in · on · under …). Selalu tampil;
/// item terpilih otomatis digulir agar terlihat.
class EnFxStrip extends StatefulWidget {
  final List<String> items;
  final ValueListenable<int> selected;
  final ValueChanged<int> onTap;
  final bool mono;
  const EnFxStrip({super.key, required this.items, required this.selected, required this.onTap, this.mono = false});
  @override
  State<EnFxStrip> createState() => _EnFxStripState();
}

class _EnFxStripState extends State<EnFxStrip> {
  late List<GlobalKey> _keys = _make();

  List<GlobalKey> _make() => List<GlobalKey>.generate(widget.items.length, (_) => GlobalKey());

  @override
  void initState() {
    super.initState();
    widget.selected.addListener(_reveal);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(animate: false));
  }

  @override
  void didUpdateWidget(EnFxStrip old) {
    super.didUpdateWidget(old);
    if (old.items.length != widget.items.length) _keys = _make();
    if (old.selected != widget.selected) {
      old.selected.removeListener(_reveal);
      widget.selected.addListener(_reveal);
    }
    if (old.items != widget.items) WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(animate: false));
  }

  @override
  void dispose() {
    widget.selected.removeListener(_reveal);
    super.dispose();
  }

  void _reveal({bool animate = true}) {
    final int i = widget.selected.value;
    if (!mounted || i < 0 || i >= _keys.length) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? c = _keys[i].currentContext;
      if (c != null) Scrollable.ensureVisible(c, alignment: 0.5, duration: animate ? const Duration(milliseconds: 240) : Duration.zero, curve: Curves.easeOutCubic);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ValueListenableBuilder<int>(
        valueListenable: widget.selected,
        builder: (_, cur, __) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (int i = 0; i < widget.items.length; i++)
                Padding(
                  key: _keys[i],
                  padding: EdgeInsets.only(right: i == widget.items.length - 1 ? 0 : 6),
                  child: EnFxChip(widget.items[i], mono: widget.mono, selected: i == cur, onTap: () => widget.onTap(i)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bilah aksi bawah yang ringkas (tanpa garis atas).
class EnFxBottomBar extends StatelessWidget {
  final List<Widget> children;
  const EnFxBottomBar({super.key, required this.children});
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Row(
        children: [
          for (int i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: 8), children[i]],
        ],
      ),
    ),
  );
}
