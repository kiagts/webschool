// ============================================================================
// HALAMAN LAB DINAMIS
// Membuka satu resep "lab_scene": panggung animasi (seret objek), kontrol
// jalan/jeda/ulang/aksi/kecepatan, parameter (slider ringkas), alat ukur,
// grafik langsung, serta tujuan, teori, rumus, dan langkah kerja.
// HP: panggung besar + tombol layar penuh. Tablet/desktop: panel di kanan.
// Tanpa setState: semua status memakai ValueNotifier.
// ============================================================================

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:skulhub/models/marketplace/addon/lab_scene_format.dart';

import '../../../services/addon_assets.dart';
import '../lab_home.dart';
import '../wb/theme/lab_controls.dart';
import 'lab_scene_assets.dart';
import 'lab_scene_painter.dart';
import 'lab_scene_sim.dart';

class LabScenePage extends StatefulWidget {
  final Map<String, dynamic> module;
  final AddonPack pack;
  final Color? accent;
  const LabScenePage({super.key, required this.module, required this.pack, this.accent});

  static Future<void> open(BuildContext context, {required Map<String, dynamic> module, required AddonPack pack, Color? accent}) {
    final LabRecipe r = LabRecipe.build(module);
    final Color c = accent ?? Color(r.accent);
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LabSoftTheme(color: c, child: LabScenePage(module: module, pack: pack, accent: c))));
  }

  @override
  State<LabScenePage> createState() => _LabScenePageState();
}

class _LabScenePageState extends State<LabScenePage> with SingleTickerProviderStateMixin {
  late final LabRecipe r = LabRecipe.build(widget.module);
  late final LabSim sim = LabSim(r);
  final LabSceneImages images = LabSceneImages();
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  final ValueNotifier<int> _frame = ValueNotifier<int>(0); // tiap frame (panggung, grafik)
  final ValueNotifier<int> _slow = ValueNotifier<int>(0); // ±10× per detik (alat ukur)
  final ValueNotifier<int> _ui = ValueNotifier<int>(0); // tombol, parameter
  final ValueNotifier<bool> _playing = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _ready = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _full = ValueNotifier<bool>(false);
  final ValueNotifier<String?> _toast = ValueNotifier<String?>(null);
  late final Listenable _repaint = Listenable.merge(<Listenable>[_frame, _slow]);
  final List<LabHandle> _handles = <LabHandle>[];
  LabHandle? _active;
  bool _wasPlaying = false;
  double _slowAcc = 0;
  Timer? _toastTimer;

  Color get accent => widget.accent ?? Color(r.accent);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    _load();
  }

  Future<void> _load() async {
    if (r.assets.isNotEmpty) {
      try {
        await AddonAssets.instance.prepare(widget.pack, r.assets);
      } catch (_) {/* gambar yang gagal diunduh dilewati */}
      await images.load(widget.pack, r.assets);
    }
    if (!mounted) return;
    _ready.value = true;
    if (r.autoplay && !r.hasErrors) _playing.value = true;
    _ui.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _toastTimer?.cancel();
    images.dispose();
    for (final ChangeNotifier n in <ChangeNotifier>[_frame, _slow, _ui, _playing, _ready, _full, _toast]) {
      n.dispose();
    }
    super.dispose();
  }

  // ------------------------------------------------------------------ waktu
  void _tick(Duration now) {
    final double dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    if (_playing.value && _active == null && !r.hasErrors) {
      sim.step(dt * LabSpeed.v);
      if (sim.finished) {
        _playing.value = false;
        _ui.value++;
      }
    }
    if (sim.messages.isNotEmpty) {
      _say(sim.messages.last);
      sim.messages.clear();
    }
    // diam (jeda & tidak diseret) → tidak menggambar ulang tiap frame, hemat baterai
    final bool live = (_playing.value && !r.hasErrors) || _active != null;
    if (!live) return;
    _frame.value++;
    _slowAcc += dt;
    if (_slowAcc >= 0.1) {
      _slowAcc = 0;
      _slow.value++;
    }
  }

  void _say(String m) {
    if (m.isEmpty) return;
    _toast.value = m;
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) _toast.value = null;
    });
  }

  void _togglePlay() {
    if (sim.finished) sim.reset();
    _playing.value = !_playing.value;
    _ui.value++;
  }

  void _restart() {
    sim.reset();
    _playing.value = r.autoplay;
    _ui.value++;
    _slow.value++;
  }

  void _stepOnce() {
    for (int i = 0; i < 4; i++) {
      sim.step(1 / 60);
    }
    _slow.value++;
  }

  void _param(LabParam p, double v) {
    sim.setParam(p, v);
    _ui.value++;
    _slow.value++;
  }

  void _action(LabAction a) {
    sim.action(a);
    if (a.play) _playing.value = true;
    _ui.value++;
    _slow.value++;
  }

  // ------------------------------------------------------------------ seret
  Offset _toWorld(Offset p, Size size) {
    final double ox = size.width * r.view.ox, oy = size.height * r.view.oy;
    final double sc = sim.scale;
    return Offset((p.dx - ox) / sc, r.view.yUp ? (oy - p.dy) / sc : (p.dy - oy) / sc);
  }

  void _dragStart(Offset p, Size size) {
    LabHandle? best;
    double bd = double.infinity;
    for (final LabHandle h in _handles) {
      final double d = (h.pos - p).distance;
      if (d <= math.max(18, h.drag.hit) && d < bd) {
        bd = d;
        best = h;
      }
    }
    if (best == null) return;
    _active = best;
    _wasPlaying = _playing.value;
    if (best.drag.pause) _playing.value = false;
    HapticFeedback.selectionClick();
    _dragTo(p, size);
  }

  void _dragTo(Offset p, Size size) {
    final LabHandle? h = _active;
    if (h == null) return;
    if (h.repeatSlot >= 0) sim.s[h.repeatSlot] = h.repeatValue;
    final Offset w = _toWorld(p, size);
    sim.drag(h.drag, w.dx, w.dy);
    _slow.value++;
  }

  void _dragEnd() {
    final LabHandle? h = _active;
    if (h == null) return;
    if (h.repeatSlot >= 0) sim.s[h.repeatSlot] = h.repeatValue;
    sim.release(h.drag);
    _active = null;
    if (h.drag.pause) _playing.value = _wasPlaying || r.autoplay;
    _ui.value++;
    _slow.value++;
  }

  // ------------------------------------------------------------------ tampilan
  @override
  Widget build(BuildContext context) {
    LabSoft.sync(context);
    return Scaffold(
      backgroundColor: LabSoft.dark ? LabSoft.base : const Color(0xFFF7F8FB),
      body: SafeArea(
        child: r.hasErrors
            ? _errors()
            : ValueListenableBuilder<bool>(
                valueListenable: _full,
                builder: (context, full, _) => LayoutBuilder(builder: (context, c) {
                  final bool wide = c.maxWidth >= 900;
                  if (full && !wide) return _fullView(c);
                  return wide ? _wideView(c) : _narrowView(c);
                }),
              ),
      ),
    );
  }

  Widget _header({bool compact = false}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
        child: Row(children: [
          IconButton(tooltip: 'Kembali', icon: const Icon(Icons.arrow_back_rounded, size: 21), onPressed: () => Navigator.of(context).maybePop()),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: LabSoft.ink(accent))),
              if (!compact && (r.category.isNotEmpty || r.description.isNotEmpty))
                Text(r.category.isNotEmpty ? r.category : r.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: LabSoft.sub)),
            ]),
          ),
          if (_hasInfo) IconButton(tooltip: 'Teori & langkah', icon: Icon(Icons.menu_book_outlined, size: 20, color: LabSoft.sub), onPressed: _openInfo),
        ]),
      );

  bool get _hasInfo => r.objective.isNotEmpty || r.theory.isNotEmpty || r.formulas.isNotEmpty || r.steps.isNotEmpty;

  Widget _narrowView(BoxConstraints c) {
    final double stageH = (c.maxHeight * 0.46).clamp(220.0, 480.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: SizedBox(height: stageH, child: _stage())),
      Padding(padding: const EdgeInsets.fromLTRB(10, 8, 10, 4), child: _controls(fullBtn: true)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 6, 12, 24), children: [
          if (r.params.isNotEmpty) _card(child: _params()),
          if (r.readouts.isNotEmpty) ...[const SizedBox(height: 10), _card(child: _readoutGrid())],
          if (r.graph != null) ...[const SizedBox(height: 10), _card(child: _graph(height: 170))],
          if (_hasInfo) ...[const SizedBox(height: 10), _card(child: _info())],
        ]),
      ),
    ]);
  }

  Widget _wideView(BoxConstraints c) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _stage()),
                const SizedBox(height: 10),
                _controls(),
                if (r.graph != null) ...[const SizedBox(height: 10), _card(child: _graph(height: math.min(200, c.maxHeight * 0.24)))],
              ]),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 360,
              child: ListView(children: [
                if (r.params.isNotEmpty) _card(child: _params()),
                if (r.readouts.isNotEmpty) ...[const SizedBox(height: 10), _card(child: _readoutGrid())],
                if (_hasInfo) ...[const SizedBox(height: 10), _card(child: _info())],
              ]),
            ),
          ]),
        ),
      ),
    ]);
  }

  /// HP: panggung memenuhi layar, kontrol & parameter ringkas di bawah.
  Widget _fullView(BoxConstraints c) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 6, 2),
        child: Row(children: [
          Expanded(child: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: LabSoft.ink(accent)))),
          IconButton(tooltip: 'Keluar layar penuh', icon: const Icon(Icons.fullscreen_exit_rounded, size: 21), onPressed: () => _full.value = false),
        ]),
      ),
      Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _stage())),
      Padding(padding: const EdgeInsets.fromLTRB(10, 8, 10, 6), child: _controls()),
      if (r.params.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: ConstrainedBox(constraints: BoxConstraints(maxHeight: c.maxHeight * 0.26), child: SingleChildScrollView(child: _params(group: true))),
        ),
    ]);
  }

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: LabSoft.surface, borderRadius: BorderRadius.circular(16), boxShadow: LabSoft.shadow(accent)),
        child: child,
      );

  // ------------------------------------------------------------------ panggung
  Widget _stage() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: LayoutBuilder(builder: (context, c) {
        final Size size = Size(c.maxWidth, c.maxHeight);
        return Stack(fit: StackFit.expand, children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (d) => _dragStart(d.localPosition, size),
            onPanUpdate: (d) => _dragTo(d.localPosition, size),
            onPanEnd: (_) => _dragEnd(),
            onPanCancel: _dragEnd,
            child: RepaintBoundary(
              child: ValueListenableBuilder<bool>(
                valueListenable: _ready,
                builder: (_, ready, __) => CustomPaint(
                  painter: LabScenePainter(sim: sim, images: images, handles: _handles, repaint: _repaint, activeOf: () => _active, hint: ready),
                  child: Semantics(label: 'Animasi percobaan ${r.title}', child: const SizedBox.expand()),
                ),
              ),
            ),
          ),
          // alat ukur ringkas di pojok kiri atas
          if (r.readouts.isNotEmpty)
            Positioned(
              left: 8,
              top: 8,
              right: 64,
              child: IgnorePointer(child: ValueListenableBuilder<int>(valueListenable: _slow, builder: (_, __, ___) => _readoutPills())),
            ),
          // pesan kejadian
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: IgnorePointer(
              child: ValueListenableBuilder<String?>(
                valueListenable: _toast,
                builder: (_, m, __) => AnimatedOpacity(
                  opacity: m == null ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(color: const Color(0xCC0F172A), borderRadius: BorderRadius.circular(14)),
                      child: Text(m ?? '', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.white)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: _ready,
            builder: (_, ready, __) => ready ? const SizedBox.shrink() : const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
          ),
        ]);
      }),
    );
  }

  Widget _readoutPills() {
    final bool dark = LabScenePainter.backgroundIsDark(r.background);
    final List<Widget> pills = <Widget>[];
    for (final LabReadout o in r.readouts.take(4)) {
      if (o.show != null && o.show!(sim.s) == 0) continue;
      pills.add(Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: dark ? const Color(0x8C0F172A) : const Color(0xCCFFFFFF), borderRadius: BorderRadius.circular(10)),
        child: Text.rich(
          TextSpan(children: [
            if (o.label.isNotEmpty) TextSpan(text: '${o.label}  ', style: TextStyle(color: dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B))),
            TextSpan(text: _readText(o), style: TextStyle(fontWeight: FontWeight.w600, color: o.color != null ? Color(o.color!.eval(sim.s)) : (dark ? Colors.white : const Color(0xFF1F2937)))),
          ]),
          style: const TextStyle(fontSize: 11, fontFeatures: [FontFeature.tabularFigures()]),
        ),
      ));
    }
    return Wrap(spacing: 6, runSpacing: 6, children: pills);
  }

  String _readText(LabReadout o) {
    if (o.text != null) return o.text!.eval(sim.s, sim.choiceLabel);
    final String v = LabScene.format(o.value(sim.s), o.decimals);
    return o.unit.isEmpty ? v : '$v ${o.unit}';
  }

  // ------------------------------------------------------------------ kontrol
  static const Map<String, IconData> _icons = {
    'play': Icons.play_arrow_rounded,
    'launch': Icons.rocket_launch_rounded,
    'shoot': Icons.sports_baseball_rounded,
    'drop': Icons.south_rounded,
    'push': Icons.east_rounded,
    'pull': Icons.west_rounded,
    'up': Icons.north_rounded,
    'heat': Icons.local_fire_department_rounded,
    'cool': Icons.ac_unit_rounded,
    'pour': Icons.water_drop_rounded,
    'mix': Icons.blender_rounded,
    'power': Icons.power_settings_new_rounded,
    'light': Icons.lightbulb_outline_rounded,
    'bolt': Icons.bolt_rounded,
    'stop': Icons.stop_rounded,
    'reset': Icons.replay_rounded,
    'add': Icons.add_rounded,
    'remove': Icons.remove_rounded,
    'swap': Icons.swap_horiz_rounded,
    'flip': Icons.flip_rounded,
    'touch': Icons.touch_app_rounded,
  };

  Widget _controls({bool fullBtn = false}) {
    return ValueListenableBuilder<int>(
      valueListenable: _ui,
      builder: (context, _, __) {
        final bool playing = _playing.value;
        final List<Widget> items = <Widget>[
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: accent, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), minimumSize: const Size(44, 38)),
            onPressed: _togglePlay,
            child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 20),
          ),
          _iconBtn(Icons.replay_rounded, 'Ulangi', _restart),
          if (!playing) _iconBtn(Icons.skip_next_rounded, 'Langkah', _stepOnce),
          for (final LabAction a in r.actions)
            if (a.show == null || a.show!(sim.s) != 0)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), minimumSize: const Size(0, 38)),
                onPressed: () => _action(a),
                icon: Icon(_icons[a.icon] ?? Icons.play_arrow_rounded, size: 17),
                label: Text(a.label, style: const TextStyle(fontSize: 12.5)),
              ),
        ];
        return SizedBox(
          height: 40,
          child: Row(children: [
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) => Center(child: items[i]),
              ),
            ),
            const SizedBox(width: 6),
            LabSpeedPill(color: accent),
            if (fullBtn) ...[const SizedBox(width: 2), _iconBtn(Icons.fullscreen_rounded, 'Layar penuh', () => _full.value = true)],
          ]),
        );
      },
    );
  }

  Widget _iconBtn(IconData icon, String tip, VoidCallback onTap) => SizedBox(
        width: 38,
        height: 38,
        child: IconButton(
          tooltip: tip,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(backgroundColor: LabSoft.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: onTap,
          icon: Icon(icon, size: 19, color: LabSoft.ink(accent)),
        ),
      );

  // ------------------------------------------------------------------ parameter
  Widget _params({bool group = false}) {
    return ValueListenableBuilder<int>(
      valueListenable: _ui,
      builder: (context, _, __) {
        final List<LabParam> nums = r.params.where((p) => !p.isChoice && !p.toggle).toList();
        final List<LabParam> others = r.params.where((p) => p.isChoice || p.toggle).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          for (final LabParam p in others) Padding(padding: const EdgeInsets.only(bottom: 8), child: p.toggle ? _toggle(p) : _choices(p)),
          if (nums.isNotEmpty)
            LabSliderGroup(
              color: accent,
              chipsFrom: group ? 2 : 99,
              items: [
                for (final LabParam p in nums)
                  LabSliderSpec(
                    label: p.label,
                    valueText: p.display(sim.paramValue(p)),
                    value: sim.paramValue(p).clamp(math.min(p.min, p.max), math.max(p.min, p.max)).toDouble(),
                    min: p.min,
                    max: p.max,
                    step: p.step > 0 ? p.step : null,
                    onChanged: (v) => _param(p, v),
                  ),
              ],
            ),
        ]);
      },
    );
  }

  Widget _choices(LabParam p) {
    final int sel = sim.paramValue(p).round();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(p.label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: LabSoft.sub)),
      const SizedBox(height: 6),
      SizedBox(
        height: 32,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: p.choices.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) => _chip(p.choices[i], i == sel, () => _param(p, i.toDouble())),
        ),
      ),
    ]);
  }

  Widget _toggle(LabParam p) {
    final bool on = sim.paramValue(p) != 0;
    return Row(children: [
      Expanded(child: Text(p.label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: LabSoft.ink(accent)))),
      Switch(value: on, onChanged: (v) => _param(p, v ? 1 : 0)),
    ]);
  }

  Widget _chip(String label, bool on, VoidCallback onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? accent : LabSoft.tint(accent, 0.08), borderRadius: BorderRadius.circular(16)),
          child: Text(label, style: TextStyle(fontSize: 12, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? Colors.white : LabSoft.ink(accent))),
        ),
      );

  // ------------------------------------------------------------------ alat ukur
  Widget _readoutGrid() {
    return ValueListenableBuilder<int>(
      valueListenable: _slow,
      builder: (context, _, __) => LayoutBuilder(builder: (context, c) {
        final int cols = c.maxWidth >= 300 ? 2 : 1;
        final double w = (c.maxWidth - (cols - 1) * 8) / cols;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final LabReadout o in r.readouts)
            if (o.show == null || o.show!(sim.s) != 0)
              Container(
                width: w,
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                decoration: BoxDecoration(color: LabSoft.tint(o.color != null ? Color(o.color!.eval(sim.s)) : accent, 0.07), borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: LabSoft.sub)),
                  const SizedBox(height: 2),
                  Text(_readText(o), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: LabSoft.ink(accent), fontFeatures: const [FontFeature.tabularFigures()])),
                ]),
              ),
        ]);
      }),
    );
  }

  // ------------------------------------------------------------------ grafik
  static const List<Color> _palette = [Color(0xFF3B82F6), Color(0xFFF59E0B), Color(0xFF10B981), Color(0xFFEC4899)];

  Color _seriesColor(int i) {
    final LabColor? c = r.graph!.series[i].color;
    if (c != null) return Color(c.eval(sim.s));
    return i == 0 ? accent : _palette[i % _palette.length];
  }

  Widget _graph({required double height}) {
    final LabGraph g = r.graph!;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(child: Text(g.title.isNotEmpty ? g.title : 'Grafik', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: LabSoft.ink(accent)))),
        if (g.series.length > 1 || g.series.first.label.isNotEmpty)
          Flexible(
            child: Wrap(alignment: WrapAlignment.end, spacing: 10, children: [
              for (int i = 0; i < g.series.length; i++)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 10, height: 3, decoration: BoxDecoration(color: _seriesColor(i), borderRadius: BorderRadius.circular(2))),
                  const SizedBox(width: 4),
                  Text(g.series[i].label, style: TextStyle(fontSize: 11, color: LabSoft.sub)),
                ]),
            ]),
          ),
      ]),
      const SizedBox(height: 6),
      SizedBox(
        height: height,
        child: RepaintBoundary(
          child: CustomPaint(painter: _GraphPainter(sim: sim, graph: g, colors: [for (int i = 0; i < g.series.length; i++) _seriesColor(i)], dark: LabSoft.dark, repaint: _repaint)),
        ),
      ),
    ]);
  }

  // ------------------------------------------------------------------ teori
  Widget _info() {
    final TextStyle head = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: LabSoft.ink(accent));
    final TextStyle body = TextStyle(fontSize: 12.5, height: 1.5, color: LabSoft.dark ? const Color(0xFFCBD5E1) : const Color(0xFF374151));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (r.objective.isNotEmpty) ...[Text('Tujuan', style: head), const SizedBox(height: 3), Text(r.objective, style: body), const SizedBox(height: 10)],
      if (r.formulas.isNotEmpty) ...[
        Text('Rumus', style: head),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final String f in r.formulas)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: LabSoft.tint(accent, 0.08), borderRadius: BorderRadius.circular(10)),
              child: Text(f, style: TextStyle(fontSize: 13, color: LabSoft.ink(accent))),
            ),
        ]),
        const SizedBox(height: 10),
      ],
      if (r.theory.isNotEmpty) ...[Text('Dasar teori', style: head), const SizedBox(height: 3), Text(r.theory, style: body), const SizedBox(height: 10)],
      if (r.steps.isNotEmpty) ...[
        Text('Langkah kerja', style: head),
        const SizedBox(height: 3),
        for (int i = 0; i < r.steps.length; i++) Padding(padding: const EdgeInsets.only(bottom: 3), child: Text('${i + 1}. ${r.steps[i]}', style: body)),
      ],
    ]);
  }

  void _openInfo() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.8),
          child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: _info()),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ resep salah
  Widget _errors() {
    final List<AddonIssue> errs = r.issues.where((i) => i.error).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(compact: true),
      Expanded(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Percobaan ini belum bisa dibuka karena resepnya masih ada yang salah.', style: TextStyle(fontSize: 13.5, color: LabSoft.ink(accent))),
          const SizedBox(height: 4),
          Text('Beri tahu guru atau admin. Rinciannya:', style: TextStyle(fontSize: 12, color: LabSoft.sub)),
          const SizedBox(height: 12),
          for (final AddonIssue e in errs.take(20))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: LabSoft.tint(const Color(0xFFEF4444), 0.07), borderRadius: BorderRadius.circular(12)),
                child: Text('${e.path}\n${e.message}', style: TextStyle(fontSize: 12, height: 1.4, color: LabSoft.ink(const Color(0xFFEF4444)))),
              ),
            ),
          if (errs.length > 20) Text('…dan ${errs.length - 20} lainnya', style: TextStyle(fontSize: 12, color: LabSoft.sub)),
        ]),
      ),
    ]);
  }
}

// ============================================================================
// GRAFIK LANGSUNG
// ============================================================================
class _GraphPainter extends CustomPainter {
  final LabSim sim;
  final LabGraph graph;
  final List<Color> colors;
  final bool dark;
  _GraphPainter({required this.sim, required this.graph, required this.colors, required this.dark, required Listenable repaint}) : super(repaint: repaint);

  @override
  void paint(Canvas c, Size size) {
    final List<double> xs = sim.gx;
    final Color axis = dark ? const Color(0x33FFFFFF) : const Color(0x220F172A);
    final Color label = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const double left = 38, bottom = 18, top = 4, right = 6;
    final Rect plot = Rect.fromLTRB(left, top, size.width - right, size.height - bottom);
    if (plot.width <= 10 || plot.height <= 10) return;

    // rentang data
    int start = 0;
    if (!graph.xy && graph.window > 0 && xs.isNotEmpty) {
      final double from = xs.last - graph.window;
      while (start < xs.length - 1 && xs[start] < from) {
        start++;
      }
    }
    double x0 = double.infinity, x1 = -double.infinity, y0 = double.infinity, y1 = -double.infinity;
    for (int i = start; i < xs.length; i++) {
      x0 = math.min(x0, xs[i]);
      x1 = math.max(x1, xs[i]);
      for (final List<double> l in sim.gy) {
        final double v = i < l.length ? l[i] : double.nan;
        if (v.isNaN) continue;
        y0 = math.min(y0, v);
        y1 = math.max(y1, v);
      }
    }
    if (!x0.isFinite) {
      x0 = 0;
      x1 = 1;
    }
    if (!graph.xy && graph.window > 0) x0 = math.max(x0, x1 - graph.window);
    if (graph.yMin != null) y0 = graph.yMin!;
    if (graph.yMax != null) y1 = graph.yMax!;
    if (!y0.isFinite || !y1.isFinite) {
      y0 = -1;
      y1 = 1;
    }
    if ((x1 - x0).abs() < 1e-9) x1 = x0 + 1;
    if ((y1 - y0).abs() < 1e-9) {
      y0 -= 1;
      y1 += 1;
    } else if (graph.yMin == null || graph.yMax == null) {
      final double pad = (y1 - y0) * 0.08;
      if (graph.yMin == null) y0 -= pad;
      if (graph.yMax == null) y1 += pad;
    }
    double px(double x) => plot.left + (x - x0) / (x1 - x0) * plot.width;
    double py(double y) => plot.bottom - (y - y0) / (y1 - y0) * plot.height;

    // kisi & angka
    final Paint gp = Paint()
      ..color = axis
      ..strokeWidth = 1;
    for (int i = 0; i <= 4; i++) {
      final double y = plot.top + plot.height * i / 4;
      c.drawLine(Offset(plot.left, y), Offset(plot.right, y), gp);
      _text(c, LabScene.format(y1 - (y1 - y0) * i / 4, (y1 - y0).abs() >= 20 ? 0 : ((y1 - y0).abs() >= 2 ? 1 : 2)), Offset(plot.left - 4, y), label, TextAlign.right);
    }
    if (y0 < 0 && y1 > 0) {
      c.drawLine(Offset(plot.left, py(0)), Offset(plot.right, py(0)), Paint()
        ..color = axis.withOpacity(math.min(1.0, axis.opacity * 2.5))
        ..strokeWidth = 1);
    }
    _text(c, LabScene.format(x0, (x1 - x0).abs() >= 20 ? 0 : 1), Offset(plot.left, plot.bottom + 9), label, TextAlign.left);
    _text(c, LabScene.format(x1, (x1 - x0).abs() >= 20 ? 0 : 1), Offset(plot.right, plot.bottom + 9), label, TextAlign.right);
    _text(c, graph.xLabel, Offset(plot.center.dx, plot.bottom + 9), label, TextAlign.center);

    // garis data
    for (int k = 0; k < sim.gy.length; k++) {
      final List<double> l = sim.gy[k];
      final Path path = Path();
      bool pen = false;
      for (int i = start; i < xs.length && i < l.length; i++) {
        final double v = l[i];
        if (v.isNaN) {
          pen = false;
          continue;
        }
        final Offset q = Offset(px(xs[i]), py(v.clamp(y0 - (y1 - y0), y1 + (y1 - y0))));
        if (!pen) {
          path.moveTo(q.dx, q.dy);
          pen = true;
        } else {
          path.lineTo(q.dx, q.dy);
        }
      }
      final Color col = k < colors.length ? colors[k] : const Color(0xFF3B82F6);
      c.save();
      c.clipRect(plot.inflate(2));
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round
            ..color = col);
      if (xs.isNotEmpty && l.isNotEmpty && !l.last.isNaN) c.drawCircle(Offset(px(xs.last), py(l.last)), 3, Paint()..color = col);
      c.restore();
    }
  }

  void _text(Canvas c, String s, Offset at, Color col, TextAlign al) {
    final TextPainter tp = TextPainter(text: TextSpan(text: s, style: TextStyle(fontSize: 9.5, color: col)), textDirection: TextDirection.ltr)..layout();
    final double x = al == TextAlign.right ? at.dx - tp.width : (al == TextAlign.center ? at.dx - tp.width / 2 : at.dx);
    tp.paint(c, Offset(x, at.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _GraphPainter o) => true;
}
