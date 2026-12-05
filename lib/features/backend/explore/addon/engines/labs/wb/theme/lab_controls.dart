// ============================================================================
// KONTROL LAB RINGAN (dipakai semua lab)
//  • LabSlider       — slider ringkas; di layar sempit nama & nilai di atas,
//                      jalur selebar penuh di bawah (tidak terpotong widget lain)
//  • LabSliderGroup  — ≥3 parameter di HP: chip a · b · c + satu slider
//  • LabSpeed        — kecepatan animasi bersama (0,25× – 2×) untuk semua lab
//  • LabSpeedPill    — pil kecil "1×" yang membuka pilihan kecepatan
// Tanpa setState: status sentuh memakai ValueNotifier.
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Warna dasar kontrol lab, ikut terang/gelap tema aktif.
class LabTone {
  final bool dark;
  const LabTone(this.dark);

  factory LabTone.of(BuildContext context) {
    final ThemeData th = Theme.of(context);
    final bool d = th.brightness == Brightness.dark || th.scaffoldBackgroundColor.computeLuminance() < 0.18;
    return LabTone(d);
  }

  Color get text => dark ? const Color(0xFFE5E9F0) : const Color(0xFF1F2937);
  Color get sub => dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  Color get soft => dark ? Colors.white.withOpacity(0.06) : const Color(0xFF0F172A).withOpacity(0.045);
  Color get surface => dark ? const Color(0xFF1C2030) : Colors.white;

  /// Campuran warna aksen dengan permukaan (tanpa Color.lerp!).
  Color tint(Color c, double a) => Color.alphaBlend(c.withOpacity(a.clamp(0.0, 1.0)), surface);

  /// Warna teks yang serasi dengan aksen.
  Color ink(Color c) => Color.alphaBlend(c.withOpacity(dark ? 0.30 : 0.22), text);
}

// ---------------------------------------------------------------------------
// LabSlider
// ---------------------------------------------------------------------------
class LabSlider extends StatelessWidget {
  final String? label;
  final String? valueText;
  final double value, min, max;

  /// Langkah (0 / null = halus).
  final double? step;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final Color color;

  /// null = otomatis (bertumpuk bila lebar < [stackBelow]).
  final bool? stacked;
  final double stackBelow;

  /// Gaya di atas latar gelap (overlay penampil 3D).
  final bool onDark;
  final IconData? icon;
  final bool italicLabel;

  /// Lebar label saat sebaris (null = otomatis).
  final double? labelWidth;

  const LabSlider({
    super.key,
    this.label,
    this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onChangeEnd,
    this.step,
    this.color = const Color(0xFF6366F1),
    this.stacked,
    this.stackBelow = 440,
    this.onDark = false,
    this.icon,
    this.italicLabel = false,
    this.labelWidth,
  });

  @override
  Widget build(BuildContext context) {
    final LabTone tone = onDark ? const LabTone(true) : LabTone.of(context);
    final Color textC = onDark ? Colors.white : tone.text;
    final Color subC = onDark ? Colors.white70 : tone.sub;
    final Widget track = LabTrack(value: value, min: min, max: max, step: step, color: color, onChanged: onChanged, onChangeEnd: onChangeEnd, onDark: onDark, label: label, valueText: valueText);
    final bool hasHead = label != null || valueText != null;
    if (!hasHead) return track;

    Widget labelW() => Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: subC), const SizedBox(width: 5)],
          Flexible(
            child: Text(
              label ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textC, fontStyle: italicLabel ? FontStyle.italic : FontStyle.normal),
            ),
          ),
        ]);

    Widget valueW() => valueText == null
        ? const SizedBox.shrink()
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(color: onDark ? Colors.white.withOpacity(0.12) : tone.tint(color, 0.12), borderRadius: BorderRadius.circular(7)),
            child: Text(
              valueText!,
              maxLines: 1,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: onDark ? Colors.white : tone.ink(color), fontFeatures: const [ui.FontFeature.tabularFigures()]),
            ),
          );

    return LayoutBuilder(
      builder: (context, c) {
        final double w = c.maxWidth.isFinite ? c.maxWidth : 360;
        final bool stack = stacked ?? (w < stackBelow);
        if (stack) {
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Row(children: [Expanded(child: labelW()), const SizedBox(width: 8), valueW()]),
            ),
            track,
          ]);
        }
        final double lw = labelWidth ?? math.min(150, w * 0.30);
        return Row(children: [
          SizedBox(width: lw, child: labelW()),
          const SizedBox(width: 6),
          Expanded(child: track),
          const SizedBox(width: 6),
          ConstrainedBox(constraints: const BoxConstraints(minWidth: 44), child: Align(alignment: Alignment.centerRight, widthFactor: 1, child: valueW())),
        ]);
      },
    );
  }
}

/// Jalur slider murni: ibu jari selalu di dalam batas (tidak pernah terpotong).
class LabTrack extends StatefulWidget {
  final double value, min, max;
  final double? step;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final Color color;
  final bool onDark;
  final double height;
  final String? label, valueText;
  const LabTrack({super.key, required this.value, required this.min, required this.max, required this.onChanged, this.onChangeEnd, this.step, required this.color, this.onDark = false, this.height = 32, this.label, this.valueText});

  @override
  State<LabTrack> createState() => _LabTrackState();
}

class _LabTrackState extends State<LabTrack> {
  static const double _r = 8; // jari-jari ibu jari
  static const double _inset = _r + 3;
  final ValueNotifier<bool> _active = ValueNotifier<bool>(false);
  double _last = double.nan;

  @override
  void dispose() {
    _active.dispose();
    super.dispose();
  }

  double get _span => (widget.max - widget.min).abs() < 1e-12 ? 1 : widget.max - widget.min;

  double _snap(double v) {
    final double? s = widget.step;
    double out = v.clamp(math.min(widget.min, widget.max), math.max(widget.min, widget.max)).toDouble();
    if (s != null && s > 0) out = (widget.min + ((out - widget.min) / s).round() * s).clamp(math.min(widget.min, widget.max), math.max(widget.min, widget.max)).toDouble();
    return out;
  }

  void _at(double dx, double width) {
    final double usable = math.max(1, width - _inset * 2);
    final double f = ((dx - _inset) / usable).clamp(0.0, 1.0);
    final double v = _snap(widget.min + f * _span);
    if (v == _last) return;
    if (widget.step != null && widget.step! > 0 && !_last.isNaN) HapticFeedback.selectionClick();
    _last = v;
    widget.onChanged(v);
  }

  void _end() {
    _active.value = false;
    if (!_last.isNaN) widget.onChangeEnd?.call(_last);
    _last = double.nan;
  }

  void _nudge(int dir) {
    final double s = (widget.step != null && widget.step! > 0) ? widget.step! : _span / 20;
    final double v = _snap(widget.value + s * dir);
    widget.onChanged(v);
    widget.onChangeEnd?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    final LabTone tone = widget.onDark ? const LabTone(true) : LabTone.of(context);
    return Semantics(
      slider: true,
      label: widget.label,
      value: widget.valueText ?? widget.value.toStringAsFixed(2),
      onIncrease: () => _nudge(1),
      onDecrease: () => _nudge(-1),
      child: LayoutBuilder(
        builder: (context, c) {
          final double w = c.maxWidth.isFinite ? c.maxWidth : 240;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              _active.value = true;
              _at(d.localPosition.dx, w);
            },
            onTapUp: (_) => _end(),
            onTapCancel: () => _active.value = false,
            onHorizontalDragStart: (d) {
              _active.value = true;
              _at(d.localPosition.dx, w);
            },
            onHorizontalDragUpdate: (d) => _at(d.localPosition.dx, w),
            onHorizontalDragEnd: (_) => _end(),
            onHorizontalDragCancel: _end,
            child: ValueListenableBuilder<bool>(
              valueListenable: _active,
              builder: (_, on, __) => CustomPaint(
                size: Size(w, widget.height),
                painter: _TrackPainter(
                  f: ((widget.value - widget.min) / _span).clamp(0.0, 1.0),
                  color: widget.color,
                  rest: widget.onDark ? Colors.white.withOpacity(0.20) : tone.tint(widget.color, tone.dark ? 0.22 : 0.16),
                  thumb: widget.onDark ? Colors.white : tone.surface,
                  active: on,
                  inset: _inset,
                  r: _r,
                  ticks: _ticks(),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Titik langkah hanya bila jumlahnya sedikit (≤ 12), agar tetap tenang.
  int _ticks() {
    final double? s = widget.step;
    if (s == null || s <= 0) return 0;
    final int n = (_span / s).round();
    return n >= 2 && n <= 12 ? n : 0;
  }
}

class _TrackPainter extends CustomPainter {
  final double f, inset, r;
  final Color color, rest, thumb;
  final bool active;
  final int ticks;
  _TrackPainter({required this.f, required this.color, required this.rest, required this.thumb, required this.active, required this.inset, required this.r, required this.ticks});

  @override
  void paint(Canvas canvas, Size size) {
    final double cy = size.height / 2;
    final double x0 = inset, x1 = size.width - inset;
    final double x = x0 + (x1 - x0) * f;
    const double h = 4;
    canvas.drawRRect(RRect.fromLTRBR(x0 - 2, cy - h / 2, x1 + 2, cy + h / 2, const Radius.circular(h)), Paint()..color = rest);
    canvas.drawRRect(RRect.fromLTRBR(x0 - 2, cy - h / 2, x, cy + h / 2, const Radius.circular(h)), Paint()..color = color);
    if (ticks > 0) {
      final Paint tp = Paint()..color = color.withOpacity(0.35);
      for (int i = 1; i < ticks; i++) {
        final double tx = x0 + (x1 - x0) * i / ticks;
        if ((tx - x).abs() < r + 2) continue;
        canvas.drawCircle(Offset(tx, cy), 1.3, tp);
      }
    }
    final double rr = active ? r + 1.5 : r;
    if (active) canvas.drawCircle(Offset(x, cy), rr + 6, Paint()..color = color.withOpacity(0.14));
    canvas.drawCircle(Offset(x, cy + 1), rr, Paint()
      ..color = Colors.black.withOpacity(0.14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    canvas.drawCircle(Offset(x, cy), rr, Paint()..color = thumb);
    canvas.drawCircle(Offset(x, cy), rr - 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TrackPainter o) => o.f != f || o.active != active || o.color != color || o.rest != rest || o.thumb != thumb || o.ticks != ticks;
}

// ---------------------------------------------------------------------------
// LabSliderGroup: banyak parameter tanpa memenuhi layar
// ---------------------------------------------------------------------------
class LabSliderSpec {
  final String label;

  /// Teks chip (mis. "a"). Kosong → pakai [label].
  final String? short;
  final String? valueText;
  final double value, min, max;
  final double? step;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  const LabSliderSpec({required this.label, this.short, this.valueText, required this.value, required this.min, required this.max, this.step, required this.onChanged, this.onChangeEnd});
}

class LabSliderGroup extends StatefulWidget {
  final List<LabSliderSpec> items;
  final Color color;

  /// Mulai jumlah berapa parameter diringkas jadi chip + satu slider di layar sempit.
  final int chipsFrom;
  final double narrowBelow;
  final bool italic;
  const LabSliderGroup({super.key, required this.items, this.color = const Color(0xFF6366F1), this.chipsFrom = 3, this.narrowBelow = 600, this.italic = false});

  @override
  State<LabSliderGroup> createState() => _LabSliderGroupState();
}

class _LabSliderGroupState extends State<LabSliderGroup> {
  final ValueNotifier<int> _sel = ValueNotifier<int>(0);

  @override
  void dispose() {
    _sel.dispose();
    super.dispose();
  }

  Widget _one(LabSliderSpec s, {bool? stacked}) => LabSlider(
        label: s.label,
        valueText: s.valueText,
        value: s.value,
        min: s.min,
        max: s.max,
        step: s.step,
        color: widget.color,
        onChanged: s.onChanged,
        onChangeEnd: s.onChangeEnd,
        stacked: stacked,
        italicLabel: widget.italic,
      );

  @override
  Widget build(BuildContext context) {
    final List<LabSliderSpec> items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, c) {
        final bool narrow = MediaQuery.of(context).size.width < widget.narrowBelow;
        if (!narrow || items.length < widget.chipsFrom) {
          return Column(mainAxisSize: MainAxisSize.min, children: [
            for (final LabSliderSpec s in items) Padding(padding: const EdgeInsets.only(bottom: 2), child: _one(s)),
          ]);
        }
        final LabTone tone = LabTone.of(context);
        return ValueListenableBuilder<int>(
          valueListenable: _sel,
          builder: (_, sel, __) {
            final int i = sel.clamp(0, items.length - 1);
            final LabSliderSpec s = items[i];
            return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                height: 30,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, k) {
                    final bool on = k == i;
                    final LabSliderSpec it = items[k];
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _sel.value = k,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: on ? tone.tint(widget.color, 0.16) : tone.soft, borderRadius: BorderRadius.circular(15)),
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: it.short ?? it.label, style: TextStyle(fontStyle: widget.italic ? FontStyle.italic : FontStyle.normal, fontWeight: on ? FontWeight.w600 : FontWeight.w500)),
                            if (it.valueText != null) TextSpan(text: '  ${it.valueText}', style: TextStyle(color: on ? tone.ink(widget.color) : tone.sub, fontFeatures: const [ui.FontFeature.tabularFigures()])),
                          ]),
                          style: TextStyle(fontSize: 12, color: on ? tone.ink(widget.color) : tone.text),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 2),
              LabTrack(value: s.value, min: s.min, max: s.max, step: s.step, color: widget.color, onChanged: s.onChanged, onChangeEnd: s.onChangeEnd, label: s.label, valueText: s.valueText),
            ]);
          },
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Kecepatan animasi bersama
// ---------------------------------------------------------------------------
class LabSpeed {
  LabSpeed._();

  /// Satu nilai untuk semua lab selama aplikasi terbuka: siswa cukup mengatur sekali.
  static final ValueNotifier<double> value = ValueNotifier<double>(1.0);
  static const List<double> options = <double>[0.25, 0.5, 1.0, 2.0];

  static double get v => value.value;

  static String label(double s) {
    final double r = (s * 4).round() / 4;
    if (r == r.roundToDouble()) return '${r.round()}×';
    String txt = r.toStringAsFixed(2);
    if (txt.endsWith('0')) txt = txt.substring(0, txt.length - 1);
    return '${txt.replaceAll('.', ',')}×';
  }

  static void set(double s) {
    final double c = s.clamp(0.1, 4.0).toDouble();
    if ((value.value - c).abs() < 1e-6) return;
    value.value = c;
    HapticFeedback.selectionClick();
  }
}

/// Pil kecil berisi kecepatan saat ini; ketuk untuk memilih 0,25× – 2×.
class LabSpeedPill extends StatefulWidget {
  final Color color;
  final bool onDark;
  final ValueNotifier<double>? notifier;
  final List<double> options;
  const LabSpeedPill({super.key, this.color = const Color(0xFF6366F1), this.onDark = false, this.notifier, this.options = LabSpeed.options});

  @override
  State<LabSpeedPill> createState() => _LabSpeedPillState();
}

class _LabSpeedPillState extends State<LabSpeedPill> {
  final MenuController _menu = MenuController();

  ValueNotifier<double> get _n => widget.notifier ?? LabSpeed.value;

  void _pick(double v) {
    if (widget.notifier != null) {
      widget.notifier!.value = v;
      HapticFeedback.selectionClick();
    } else {
      LabSpeed.set(v);
    }
    _menu.close();
  }

  @override
  Widget build(BuildContext context) {
    final LabTone tone = widget.onDark ? const LabTone(true) : LabTone.of(context);
    final Color c = widget.color;
    return ValueListenableBuilder<double>(
      valueListenable: _n,
      builder: (context, sp, _) {
        final bool custom = (sp - 1).abs() > 0.01;
        final Color fg = widget.onDark ? Colors.white : (custom ? tone.ink(c) : tone.sub);
        return MenuAnchor(
          controller: _menu,
          alignmentOffset: const Offset(0, 6),
          style: MenuStyle(
            backgroundColor: MaterialStatePropertyAll(tone.surface),
            surfaceTintColor: const MaterialStatePropertyAll(Colors.transparent),
            elevation: const MaterialStatePropertyAll(6),
            shadowColor: MaterialStatePropertyAll(Colors.black.withOpacity(0.25)),
            padding: const MaterialStatePropertyAll(EdgeInsets.all(6)),
            shape: MaterialStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          ),
          menuChildren: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
              child: Text('Kecepatan animasi', style: TextStyle(fontSize: 11, color: tone.sub)),
            ),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (final double v in widget.options)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _pick(v),
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 46, minHeight: 34),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(color: (sp - v).abs() < 0.01 ? c : tone.soft, borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        LabSpeed.label(v),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: (sp - v).abs() < 0.01 ? Colors.white : tone.text),
                      ),
                    ),
                  ),
                ),
            ]),
          ],
          builder: (context, ctrl, _) => Tooltip(
            message: 'Kecepatan animasi',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => ctrl.isOpen ? ctrl.close() : ctrl.open(),
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: widget.onDark ? Colors.white.withOpacity(0.14) : (custom ? tone.tint(c, 0.14) : tone.soft),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.speed_rounded, size: 15, color: fg),
                  const SizedBox(width: 4),
                  Text(LabSpeed.label(sp), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg, fontFeatures: const [ui.FontFeature.tabularFigures()])),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}
