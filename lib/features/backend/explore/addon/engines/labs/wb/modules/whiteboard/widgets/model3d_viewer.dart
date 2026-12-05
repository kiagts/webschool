// ============================================================================
// [PRO] PENAMPIL MODEL 3D (.GLB / .GLTF / .OBJ) UNTUK DI DALAM LAB
// ----------------------------------------------------------------------------
// • Memuat model dari katalog (aset lokal → GitHub → CDN) atau dari file perangkat
// • Putar (seret), perbesar (cubit/scroll), urai bagian (explode), putar otomatis
// • Ketuk bagian di model atau di daftar → sorot + nama & fungsi (bahasa Indonesia)
// • "Taruh di papan" memindahkan model yang sama ke kanvas utama
// Pencahayaan memakai ProLighting yang sama dengan kanvas (warna akurat).
// ============================================================================

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import '../../../models/object_3d_models.dart';
import '../../../theme/board_theme.dart';
import '../../../theme/lab_controls.dart';
import '../../../utils/render3d/pro_lighting.dart';
import '../controllers/whiteboard_controller.dart';
import '../../../../model3d_library.dart';

class Model3DViewer extends StatefulWidget {
  final WhiteboardController controller;
  final List<Remote3DModelEntry> entries;
  final String? initialId;

  /// Dipanggil setelah model ditaruh di papan (mis. untuk menutup lab).
  final VoidCallback? onInserted;
  final Color accent;

  /// Langsung buka pemilih file saat penampil dibuka (Pustaka → "Buka file dari perangkat").
  final bool pickOnOpen;

  /// Mode layar penuh (daftar bagian tersembunyi sampai dibuka).
  final bool fullscreen;

  const Model3DViewer({super.key, required this.controller, required this.entries, this.initialId, this.onInserted, this.accent = const Color(0xFF10B981), this.pickOnOpen = false, this.fullscreen = false});

  /// Buka penampil yang sama dalam layar penuh.
  static Future<void> openFullscreen(BuildContext context, {required WhiteboardController controller, required List<Remote3DModelEntry> entries, String? initialId, Color accent = const Color(0xFF10B981)}) {
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => Theme(
        data: ProTokens.materialTheme(ProTokens.t),
        child: Scaffold(
          backgroundColor: const Color(0xFF0A0F1A),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Model3DViewer(controller: controller, entries: entries, initialId: initialId, accent: accent, fullscreen: true),
            ),
          ),
        ),
      ),
    ));
  }

  @override
  State<Model3DViewer> createState() => _Model3DViewerState();
}

class _Model3DViewerState extends State<Model3DViewer> with SingleTickerProviderStateMixin {
  static final Map<String, Object3DElement> _cache = <String, Object3DElement>{};

  Object3DElement? _model;
  String? _currentId;
  bool _loading = false;
  String? _error;
  double _yaw = 0.6, _pitch = -0.25, _zoom = 1.0;
  double _zoomStart = 1.0;
  // nilai yang sering berubah memakai ValueNotifier → hanya bagian kecil yang dibangun ulang
  final ValueNotifier<double> _explodeN = ValueNotifier<double>(0);
  // putar otomatis mati sejak awal: saat diam model digambar penuh (paling jelas)
  final ValueNotifier<bool> _autoN = ValueNotifier<bool>(false);
  late final ValueNotifier<bool> _partsOpen = ValueNotifier<bool>(!widget.fullscreen);

  // ---- kualitas adaptif (dibagi semua penampil): anggaran segitiga saat bergerak
  static double _perf = 1.0;
  double _ema = 0;
  int _emaN = 0, _adjusts = 0;
  int get _budget => ((kIsWeb ? 90000 : 160000) * _perf).round();

  /// Dicatat pelukis tiap frame bergerak (ms).
  void _noteMotionFrame(double ms) {
    _ema = _emaN == 0 ? ms : _ema * 0.85 + ms * 0.15;
    _emaN++;
  }

  /// Dipanggil saat model berhenti bergerak: sesuaikan anggaran dengan kecepatan perangkat.
  void _tunePerf() {
    final Object3DElement? m = _model;
    if (m == null || _emaN < 12 || _adjusts >= 4) return;
    double next = _perf;
    if (_ema > 26 && _perf > 0.25) next = math.max(0.25, _perf * 0.7);
    if (_ema < 9 && _perf < 1.6) next = math.min(1.6, _perf * 1.3);
    _emaN = 0;
    if ((next - _perf).abs() < 0.01) return;
    _perf = next;
    _adjusts++;
    _prepare(m);
  }

  // ---- pencahayaan
  late final ProLightingPreset _prevPreset = Pro3DRenderSettings.preset;
  static const List<ProLightingPreset> _lights = [ProLightingPresets.studio, ProLightingPresets.anatomy, ProLightingPresets.soft, ProLightingPresets.natural];
  final ValueNotifier<int> _light = ValueNotifier<int>(0);

  void _applyLight(int i) {
    _light.value = i % _lights.length;
    Pro3DRenderSettings.setPreset(_lights[_light.value]);
    _moved();
  }

  /// Organ: kilap basah; benda lain: studio.
  void _autoLight(Object3DElement m) {
    final String c = '${m.category.value} ${m.name.value}'.toLowerCase();
    final bool organ = c.contains('anatom') || c.contains('jantung') || c.contains('heart') || c.contains('paru') || c.contains('otak') || c.contains('brain') || c.contains('organ') || c.contains('cardio') || c.contains('digest') || c.contains('renal');
    _applyLight(organ ? 1 : 0);
  }
  int _selected = -1;
  double get _explode => _explodeN.value;
  bool get _auto => _autoN.value;
  // kualitas adaptif: saat bergerak pakai mesh ringan (LOD), saat diam gambar penuh
  bool _hq = false;
  double _idle = 0, _frameAcc = 0;
  int _prepToken = 0;
  ({Object3DElement model, double cx, double cy, double cz, double radius})? _stats;
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final _ViewProjection _proj = _ViewProjection();
  final ValueNotifier<int> _ui = ValueNotifier<int>(0); // susunan (tanpa setState)

  void _set(VoidCallback f) {
    f();
    if (mounted) _ui.value++;
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    _prevPreset; // simpan cahaya semula (dikembalikan saat ditutup)
    if (widget.pickOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickFile();
      });
      return;
    }
    final String? id = widget.initialId ?? (widget.entries.isNotEmpty ? widget.entries.first.id : null);
    if (id != null) _loadEntry(id);
  }

  @override
  void didUpdateWidget(covariant Model3DViewer old) {
    super.didUpdateWidget(old);
    if (widget.initialId != null && widget.initialId != old.initialId) _loadEntry(widget.initialId!);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    _explodeN.dispose();
    _autoN.dispose();
    _partsOpen.dispose();
    _light.dispose();
    _ui.dispose();
    Pro3DRenderSettings.setPreset(_prevPreset);
    super.dispose();
  }

  void _tick(Duration e) {
    final double dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = e;
    if (_model == null) return;
    if (_auto) {
      _yaw += dt * 0.45 * LabSpeed.v;
      // putar otomatis cukup ±30 fps di web (hemat CPU, tetap halus)
      _frameAcc += dt;
      if (_frameAcc >= (kIsWeb ? 1 / 30 : 1 / 60)) {
        _frameAcc = 0;
        _hq = false;
        _repaint.value++;
      }
      return;
    }
    if (!_hq) {
      _idle += dt;
      if (_idle > 0.22) {
        _hq = true; // berhenti bergerak → gambar sekali dengan mesh penuh
        _repaint.value++;
        _tunePerf();
      }
    }
  }

  /// Dipanggil setiap ada gerakan (seret, zoom, urai).
  void _moved() {
    _hq = false;
    _idle = 0;
    _repaint.value++;
  }

  /// Siapkan mesh ringan (LOD) untuk saat bergerak, bertahap agar UI tidak membeku.
  /// Model kecil tidak disederhanakan sama sekali; bagian kecil juga dibiarkan penuh
  /// supaya bentuk tipis (untaian DNA, katup, saraf) tetap utuh.
  Future<void> _prepare(Object3DElement m) async {
    final int token = ++_prepToken;
    final int budget = _budget;
    int total = 0;
    for (final SubComponent3D c in m.components) {
      total += c.triangleIndices.length ~/ 3;
    }
    for (final SubComponent3D c in m.components) {
      if (!mounted || token != _prepToken) return;
      final _MeshCache mc = _MeshCache.of(c);
      final int tri = c.triangleIndices.length ~/ 3;
      final int target = total <= budget ? tri : math.max(math.min(tri, 3000), (budget * tri / total).round());
      if (mc.lodTarget != target) {
        mc.buildLod(target);
        if (mc.lod != null) await Future<void>.delayed(Duration.zero);
      }
    }
    if (mounted && token == _prepToken) _repaint.value++;
  }

  Future<void> _loadEntry(String id) async {
    Remote3DModelEntry? entry;
    for (final Remote3DModelEntry e in widget.entries) {
      if (e.id == id) entry = e;
    }
    if (entry == null) return;
    _set(() {
      _currentId = id;
      _loading = true;
      _error = null;
      _selected = -1;
    });
    try {
      final Object3DElement m = _cache[id] ?? await widget.controller.proLoadModelForPreview(entry);
      _cache[id] = m;
      if (!mounted || _currentId != id) return;
      _set(() {
        _model = m;
        _loading = false;
      });
      _explodeN.value = 0;
      _autoLight(m);
      _prepare(m);
    } catch (e) {
      if (!mounted) return;
      _set(() {
        _loading = false;
        // pesan ramah — detail teknis cukup di log
        debugPrint('[Model3D] $id: $e');
        _error = '$e'.contains('belum diunggah') ? 'Model ini belum tersedia di server.' : 'Model gagal dimuat. Periksa koneksi internet lalu coba lagi.';
      });
    }
  }

  Future<void> _pickFile() async {
    _set(() {
      _loading = true;
      _error = null;
    });
    try {
      final Object3DElement? m = await widget.controller.proPickModelForPreview();
      if (!mounted) return;
      _set(() {
        _loading = false;
        if (m != null) {
          _model = m;
          _currentId = null;
          _selected = -1;
        }
      });
      if (m != null) {
        _explodeN.value = 0;
        _autoLight(m);
        _prepare(m);
      }
    } catch (e) {
      if (!mounted) return;
      _set(() {
        _loading = false;
        _error = 'Gagal membuka file: $e';
      });
    }
  }

  void _insert() {
    final Object3DElement? m = _model;
    if (m == null) return;
    if (_currentId != null) _cache.remove(_currentId); // objek berpindah ke papan
    _model = null;
    widget.controller.proInsertPreviewModel(m);
    widget.onInserted?.call();
  }

  void _pick(Offset p) {
    final int hit = _proj.pick(p);
    if (hit == -1 && _selected == -1) return;
    _set(() => _selected = hit == _selected ? -1 : hit);
    _moved();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(valueListenable: _ui, builder: (c, _, __) => _build(c));

  Widget _build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return LayoutBuilder(
      builder: (ctx, cons) {
        final bool wide = cons.maxWidth >= 720;
        // area sangat pendek: daftar bagian disembunyikan agar model tetap lega
        final bool short = !wide && cons.maxHeight < 340;
        final Widget stage = Stack(
          fit: StackFit.expand,
          children: [
            _stage(t),
            Positioned(top: 8, right: 8, child: _tools(t)),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.entries.length > 1 || widget.fullscreen) _toolbar(t),
            if (widget.entries.length > 1 || widget.fullscreen) const SizedBox(height: 6),
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: stage),
                        const SizedBox(width: 8),
                        ValueListenableBuilder<bool>(
                          valueListenable: _partsOpen,
                          builder: (_, open, __) => open ? SizedBox(width: 240, child: _parts(t)) : const SizedBox.shrink(),
                        ),
                      ],
                    )
                  : short
                  ? stage
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: stage),
                        const SizedBox(height: 6),
                        _partsBar(t),
                        ValueListenableBuilder<bool>(
                          valueListenable: _partsOpen,
                          builder: (_, open, __) => open
                              ? ConstrainedBox(constraints: BoxConstraints(maxHeight: cons.maxHeight * 0.34), child: _parts(t, header: false))
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  /// HP: bilah tipis "Bagian (n)" untuk membuka/menutup daftar bagian.
  Widget _partsBar(BoardTheme t) {
    final Object3DElement? m = _model;
    if (m == null) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: _partsOpen,
      builder: (_, open, __) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _partsOpen.value = !open,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(children: [
            Expanded(
              child: Text(
                '${_short(m.name.value)} · ${m.components.length} bagian',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: t.textPrimary),
              ),
            ),
            Text(open ? 'Tutup' : 'Lihat bagian', style: TextStyle(fontSize: 12, color: widget.accent)),
            Icon(open ? Icons.expand_more_rounded : Icons.expand_less_rounded, size: 18, color: widget.accent),
          ]),
        ),
      ),
    );
  }

  /// Daftar model: satu baris yang bisa digeser (tidak pernah meluap).
  Widget _toolbar(BoardTheme t) {
    return SizedBox(
      height: 34,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final Remote3DModelEntry e in widget.entries)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Center(
                child: ProChip(label: _short(Model3DLibrary.titleOf(e)), icon: Icons.view_in_ar_rounded, selected: e.id == _currentId, color: widget.accent, onTap: () => _loadEntry(e.id)),
              ),
            ),
        ],
      ),
    );
  }

  /// Alat kecil melayang di pojok model (ikon + tooltip).
  Widget _tools(BoardTheme t) {
    Widget b(IconData ic, String tip, VoidCallback onTap, {bool on = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Tooltip(
        message: tip,
        child: Material(
          color: on ? widget.accent : t.surface.withOpacity(0.92),
          shape: const CircleBorder(),
          elevation: 0,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(ic, size: 17, color: on ? Colors.white : t.textPrimary),
            ),
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: _autoN,
          builder: (ctx, auto, _) => b(Icons.threesixty_rounded, auto ? 'Putar otomatis: aktif' : 'Putar otomatis: mati', () {
            _autoN.value = !auto;
            _moved();
          }, on: auto),
        ),
        b(Icons.center_focus_strong_rounded, 'Atur ulang tampilan', () {
          _set(() {
            _yaw = 0.6;
            _pitch = -0.25;
            _zoom = 1;
            _selected = -1;
          });
          _explodeN.value = 0;
          _moved();
        }),
        ValueListenableBuilder<int>(
          valueListenable: _light,
          builder: (ctx, li, _) => b(Icons.wb_sunny_outlined, 'Cahaya: ${_lights[li].name}', () => _applyLight(li + 1)),
        ),
        if (!widget.fullscreen && _model != null)
          b(Icons.fullscreen_rounded, 'Layar penuh', () => Model3DViewer.openFullscreen(context, controller: widget.controller, entries: widget.entries, initialId: _currentId, accent: widget.accent)),
        if (widget.fullscreen) b(Icons.close_rounded, 'Tutup layar penuh', () => Navigator.of(context).maybePop()),
        if (MediaQuery.of(context).size.width >= 720 && _model != null)
          ValueListenableBuilder<bool>(
            valueListenable: _partsOpen,
            builder: (ctx, open, _) => b(Icons.view_sidebar_outlined, open ? 'Sembunyikan daftar bagian' : 'Tampilkan daftar bagian', () => _partsOpen.value = !open, on: open),
          ),
        if (widget.controller.canPickFiles) b(Icons.folder_open_rounded, 'Buka file dari perangkat', _pickFile),
        if (_model != null && widget.controller.canInsertToBoard) b(Icons.add_to_photos_rounded, 'Taruh di papan', _insert),
      ],
    );
  }

  static String _short(String s) {
    final int i = s.indexOf(' (');
    return i > 0 ? s.substring(0, i) : s;
  }

  Widget _stage(BoardTheme t) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -0.2), colors: [Color(0xFF2A3A52), Color(0xFF141C2B), Color(0xFF0A0F1A)], stops: [0.0, 0.55, 1.0], radius: 1.05)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_model != null)
              Listener(
                onPointerSignal: (ev) {
                  if (ev is PointerScrollEvent) {
                    _zoom = (_zoom * (ev.scrollDelta.dy > 0 ? 0.9 : 1.1)).clamp(0.3, 6.0);
                    _moved();
                  }
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: (_) {
                    _zoomStart = _zoom;
                    _autoN.value = false;
                  },
                  onScaleUpdate: (d) {
                    if (d.pointerCount > 1) {
                      _zoom = (_zoomStart * d.scale).clamp(0.3, 6.0);
                    } else {
                      _yaw += d.focalPointDelta.dx * 0.01;
                      _pitch = (_pitch + d.focalPointDelta.dy * 0.01).clamp(-1.5, 1.5);
                    }
                    _moved();
                  },
                  onTapUp: (d) => _pick(d.localPosition),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _ModelPainter(model: _model!, view: this, proj: _proj, repaint: _repaint),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
            if (_loading) const Center(child: CircularProgressIndicator()),
            if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_rounded, size: 26, color: Color(0xFFFCA5A5)),
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12.5),
                      ),
                      if (_currentId != null) ...[
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white.withOpacity(0.14),
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 36),
                            textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                          onPressed: () => _loadEntry(_currentId!),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Coba lagi'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (_model == null && !_loading && _error == null)
              const Center(
                child: Text('Pilih model di atas untuk melihat anatomi 3D', style: TextStyle(color: Colors.white70)),
              ),
            if (_model != null)
              Positioned(
                left: 10,
                right: 10,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.45),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ValueListenableBuilder<double>(
                    valueListenable: _explodeN,
                    builder: (ctx, v, _) => LabSlider(
                      label: 'Urai',
                      icon: Icons.open_with_rounded,
                      valueText: '${(v * 100).round()}%',
                      value: v,
                      min: 0,
                      max: 1,
                      color: widget.accent,
                      onDark: true,
                      stacked: false,
                      labelWidth: 58,
                      onChanged: (x) {
                        _explodeN.value = x;
                        _moved();
                      },
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _parts(BoardTheme t, {bool header = true}) {
    final Object3DElement? m = _model;
    if (m == null) return const SizedBox.shrink();
    final List<SubComponent3D> comps = m.components;
    return Container(
      decoration: BoxDecoration(color: t.isDark ? Colors.white.withOpacity(0.03) : Colors.black.withOpacity(0.03), borderRadius: BorderRadius.circular(12)),
      child: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          if (header) ...[
            Text(
              _short(m.name.value),
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: t.textPrimary),
            ),
            Text('${comps.length} bagian · ketuk untuk menyorot', style: TextStyle(fontSize: 10.5, color: t.textSecondary)),
            const SizedBox(height: 6),
          ] else
            Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('Ketuk bagian untuk menyorot', style: TextStyle(fontSize: 10.5, color: t.textSecondary))),
          if (_selected >= 0 && _selected < comps.length)
            Container(
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: widget.accent.withOpacity(0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: widget.accent.withOpacity(0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    comps[_selected].name.value,
                    style: TextStyle(fontWeight: FontWeight.w700, color: t.textPrimary),
                  ),
                  if (comps[_selected].roleDescription.value.isNotEmpty) Text(comps[_selected].roleDescription.value, style: TextStyle(fontSize: 11.5, height: 1.35, color: t.textSecondary)),
                ],
              ),
            ),
          for (int i = 0; i < comps.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                _set(() => _selected = _selected == i ? -1 : i);
                _repaint.value++;
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(color: comps[i].color.value, borderRadius: BorderRadius.circular(3)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        comps[i].name.value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, fontWeight: i == _selected ? FontWeight.w700 : FontWeight.w500, color: t.textPrimary),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        _set(() => comps[i].isVisible.value = !comps[i].isVisible.value);
                        _repaint.value++;
                      },
                      child: Icon(comps[i].isVisible.value ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 16, color: t.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Hasil proyeksi frame terakhir (untuk memilih bagian dengan ketukan).
class _ViewProjection {
  final List<Float32List> pos = <Float32List>[];
  final List<Float32List> depth = <Float32List>[];
  final List<int> compIndex = <int>[];

  void clear() {
    pos.clear();
    depth.clear();
    compIndex.clear();
  }

  int pick(Offset p) {
    int best = -1;
    double bestZ = -double.infinity;
    for (int k = 0; k < pos.length; k++) {
      final Float32List xy = pos[k];
      final Float32List z = depth[k];
      final int n = z.length;
      final int stride = n > 6000 ? n ~/ 6000 : 1;
      for (int i = 0; i < n; i += stride) {
        final double dx = xy[i * 2] - p.dx, dy = xy[i * 2 + 1] - p.dy;
        if (dx * dx + dy * dy < 100 && z[i] > bestZ) {
          bestZ = z[i];
          best = compIndex[k];
        }
      }
    }
    return best;
  }
}

/// Buffer per bagian yang dipakai ulang setiap frame (tanpa alokasi baru) + mesh ringan.
class _Geo {
  final Float32List vc, vn;
  final Int32List? rgb; // warna per-verteks (0xRRGGBB) atau null
  final Int32List tris;
  final int vCount, triCount;
  late final Float32List p2 = Float32List(vCount * 2);
  late final Float32List zz = Float32List(vCount);
  late final Int32List col = Int32List(vCount);
  late final Float32List tz = Float32List(triCount);
  late final Int32List bucketOf = Int32List(triCount);
  Uint16List? idx16;
  Float32List? ep;
  Int32List? ec;
  _Geo(this.vc, this.vn, this.rgb, this.tris) : vCount = vc.length ~/ 3, triCount = tris.length ~/ 3;
}

class _MeshCache {
  static final Expando<_MeshCache> _all = Expando<_MeshCache>('mesh3d');
  final Float32List src;
  final _Geo full;
  _Geo? lod;
  int lodTarget = -1; // anggaran LOD terakhir (-1 = belum)
  _MeshCache._(this.src, this.full);

  static _MeshCache of(SubComponent3D c) {
    final _MeshCache? hit = _all[c];
    if (hit != null && identical(hit.src, c.vertexCoords)) return hit;
    final Float32List vc = c.vertexCoords;
    final Int32List? vcol = c.vertexColors;
    final int n = vc.length ~/ 3;
    final _MeshCache mc = _MeshCache._(vc, _Geo(vc, c.vertexNormals.length == vc.length ? c.vertexNormals : Float32List(0), vcol != null && vcol.length == n ? vcol : null, c.triangleIndices));
    _all[c] = mc;
    return mc;
  }

  /// Penyederhanaan "vertex clustering" (verteks dalam satu sel grid digabung).
  /// Kerapatan grid dicari agar hasilnya mendekati [target], tetapi tidak pernah
  /// lebih kasar dari 24 sel per sisi — bentuk tipis (untaian, katup) tetap terbaca.
  void buildLod(int target) {
    lodTarget = target;
    final _Geo g = full;
    if (g.triCount <= target * 1.15 || g.vCount < 64) {
      lod = null;
      return;
    }
    final Float32List vc = g.vc;
    double minX = double.infinity, minY = double.infinity, minZ = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity, maxZ = -double.infinity;
    for (int i = 0; i < vc.length; i += 3) {
      final double x = vc[i], y = vc[i + 1], z = vc[i + 2];
      if (x < minX) minX = x;
      if (y < minY) minY = y;
      if (z < minZ) minZ = z;
      if (x > maxX) maxX = x;
      if (y > maxY) maxY = y;
      if (z > maxZ) maxZ = z;
    }
    final double ext = math.max(1e-9, math.max(maxX - minX, math.max(maxY - minY, maxZ - minZ)));
    const int minGrid = 24, maxGrid = 640;
    int lo = minGrid, hi = maxGrid;
    int grid = math.sqrt(target / 1.5).round().clamp(minGrid, maxGrid);
    _Geo? best;
    for (int step = 0; step < 6; step++) {
      final _Geo? r = _cluster(g, grid, minX, minY, minZ, ext);
      if (r == null) break;
      // simpan hasil terbaik: paling dekat target dari bawah, atau yang paling ringan bila semua di atas
      if (best == null || (r.triCount <= target * 1.3 && (best.triCount > target * 1.3 || r.triCount > best.triCount)) || (best.triCount > target * 1.3 && r.triCount < best.triCount)) best = r;
      if (r.triCount > target * 1.3) {
        hi = grid;
        if (grid <= lo) break;
        grid = ((lo + grid) / 2).floor();
      } else if (r.triCount < target * 0.7) {
        lo = grid;
        if (grid >= hi) break;
        grid = ((grid + hi) / 2).ceil();
      } else {
        break;
      }
      if (hi - lo <= 2) break;
    }
    // LOD yang hampir sama berat dengan mesh penuh tidak ada gunanya
    lod = (best != null && best.triCount < g.triCount * 0.85) ? best : null;
  }

  static _Geo? _cluster(_Geo g, int grid, double minX, double minY, double minZ, double ext) {
    final Float32List vc = g.vc, vn = g.vn;
    final bool hasN = vn.length == vc.length;
    final Map<int, int> cells = <int, int>{};
    final Int32List remap = Int32List(g.vCount);
    final List<double> acc = <double>[]; // x, y, z, nx, ny, nz, count
    final List<int> firstV = <int>[];
    final double k = grid / ext;
    for (int i = 0; i < g.vCount; i++) {
      final int b = i * 3;
      final int ix = ((vc[b] - minX) * k).floor().clamp(0, grid - 1);
      final int iy = ((vc[b + 1] - minY) * k).floor().clamp(0, grid - 1);
      final int iz = ((vc[b + 2] - minZ) * k).floor().clamp(0, grid - 1);
      final int key = (ix * grid + iy) * grid + iz;
      int? id = cells[key];
      if (id == null) {
        id = firstV.length;
        cells[key] = id;
        firstV.add(i);
        acc.addAll(const [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]);
      }
      remap[i] = id;
      final int a = id * 7;
      acc[a] += vc[b];
      acc[a + 1] += vc[b + 1];
      acc[a + 2] += vc[b + 2];
      if (hasN) {
        acc[a + 3] += vn[b];
        acc[a + 4] += vn[b + 1];
        acc[a + 5] += vn[b + 2];
      }
      acc[a + 6] += 1;
    }
    final int n = firstV.length;
    if (n > 65535 * 4) return null;
    final Float32List nvc = Float32List(n * 3), nvn = Float32List(hasN ? n * 3 : 0);
    final Int32List? nrgb = g.rgb == null ? null : Int32List(n);
    for (int j = 0; j < n; j++) {
      final int a = j * 7;
      final double cnt = acc[a + 6];
      nvc[j * 3] = acc[a] / cnt;
      nvc[j * 3 + 1] = acc[a + 1] / cnt;
      nvc[j * 3 + 2] = acc[a + 2] / cnt;
      if (hasN) {
        double nx = acc[a + 3], ny = acc[a + 4], nz = acc[a + 5];
        double l = math.sqrt(nx * nx + ny * ny + nz * nz);
        if (l < 1e-9) {
          final int f = firstV[j] * 3;
          nx = vn[f];
          ny = vn[f + 1];
          nz = vn[f + 2];
          l = 1;
        }
        nvn[j * 3] = nx / l;
        nvn[j * 3 + 1] = ny / l;
        nvn[j * 3 + 2] = nz / l;
      }
      if (nrgb != null) nrgb[j] = g.rgb![firstV[j]];
    }
    final Int32List src = g.tris;
    final Int32List out = Int32List(src.length);
    int m = 0;
    for (int t = 0; t < src.length; t += 3) {
      final int a = remap[src[t]], b = remap[src[t + 1]], c = remap[src[t + 2]];
      if (a == b || b == c || a == c) continue;
      out[m] = a;
      out[m + 1] = b;
      out[m + 2] = c;
      m += 3;
    }
    return _Geo(nvc, nvn, nrgb, Int32List.fromList(out.sublist(0, m)));
  }
}

class _ModelPainter extends CustomPainter {
  final Object3DElement model;
  final _Model3DViewerState view;
  final _ViewProjection proj;
  _ModelPainter({required this.model, required this.view, required this.proj, required Listenable repaint}) : super(repaint: repaint);

  static const int _buckets = 4096;
  static final Int32List _counts = Int32List(_buckets + 1);

  @override
  void paint(Canvas canvas, Size size) {
    final Stopwatch sw = Stopwatch()..start();
    try {
      _paint(canvas, size);
    } catch (e) {
      debugPrint('Model3DViewer: $e');
    }
    // waktu gambar saat bergerak → dasar penyesuaian kualitas otomatis
    if (!view._hq) view._noteMotionFrame(sw.elapsedMicroseconds / 1000);
  }

  void _paint(Canvas canvas, Size size) {
    proj.clear();
    final List<SubComponent3D> comps = model.components;
    if (comps.isEmpty) return;
    // pusat & jari-jari seluruh model (dihitung sekali per model)
    var st = view._stats;
    if (st == null || !identical(st.model, model)) {
      double cx = 0, cy = 0, cz = 0, wsum = 0;
      for (final SubComponent3D c in comps) {
        final double w = math.max(1, c.vertexCoords.length ~/ 3).toDouble();
        cx += c.localCentroid.x * w;
        cy += c.localCentroid.y * w;
        cz += c.localCentroid.z * w;
        wsum += w;
      }
      cx /= wsum;
      cy /= wsum;
      cz /= wsum;
      double radius = 1e-6;
      for (final SubComponent3D c in comps) {
        final double dx = c.localCentroid.x - cx, dy = c.localCentroid.y - cy, dz = c.localCentroid.z - cz;
        final double d = math.sqrt(dx * dx + dy * dy + dz * dz) + c.boundingRadius;
        if (d > radius) radius = d;
      }
      st = (model: model, cx: cx, cy: cy, cz: cz, radius: radius);
      view._stats = st;
    }
    final double cx = st.cx, cy = st.cy, cz = st.cz, radius = st.radius;
    final double scale = math.min(size.width, size.height) * 0.42 / radius * view._zoom;
    final double ox = size.width / 2, oy = size.height * 0.48;
    final vm.Matrix4 rot = vm.Matrix4.identity()
      ..rotateX(view._pitch)
      ..rotateY(view._yaw);
    final Float64List m = rot.storage;
    final double m0 = m[0], m1 = m[1], m2 = m[2], m4 = m[4], m5 = m[5], m6 = m[6], m8 = m[8], m9 = m[9], m10 = m[10];
    final int sel = view._selected;
    final bool hq = view._hq;
    final double explode = view._explode;
    final Paint white = Paint()..color = Colors.white;
    // bayangan kontak lembut agar model terasa "berdiri" di ruang
    ProLighting.paintContactShadow(canvas, Offset(ox, oy), radius * scale * (1 + explode * 0.35), opacity: 0.42);

    // ---- 1. geometri yang dipakai tiap bagian (penuh saat diam, LOD saat bergerak)
    final List<int> vis = <int>[];
    final List<_Geo> geos = <_Geo>[];
    int vTotal = 0, tTotal = 0;
    for (int k = 0; k < comps.length; k++) {
      final SubComponent3D c = comps[k];
      if (!c.isVisible.value || c.triangleIndices.isEmpty) continue;
      final _MeshCache mc = _MeshCache.of(c);
      final _Geo g = (!hq && mc.lod != null) ? mc.lod! : mc.full;
      if (g.vCount == 0 || g.triCount == 0) continue;
      vis.add(k);
      geos.add(g);
      vTotal += g.vCount;
      tTotal += g.triCount;
    }
    if (vis.isEmpty) return;
    _ensure(vTotal, tTotal);
    final Float32List gp = _gp, gz = _gz, gnz = _gnz, gtz = _gtz;
    final Int32List gc = _gc, gt = _gt;

    // ---- 2. proyeksi + warna per verteks, digabung ke satu buffer seluruh model
    int vOff = 0, triN = 0;
    for (int n = 0; n < vis.length; n++) {
      final int k = vis[n];
      final SubComponent3D c = comps[k];
      final _Geo g = geos[n];
      final int vCount = g.vCount;
      final Float32List vc = g.vc, vn = g.vn;
      final bool hasN = vn.length == vc.length;
      // arah urai
      double ex = c.localCentroid.x - cx, ey = c.localCentroid.y - cy, ez = c.localCentroid.z - cz;
      final double el = math.sqrt(ex * ex + ey * ey + ez * ez);
      if (el > 1e-6 && explode > 0) {
        final double f = radius * 0.7 * explode / el;
        ex *= f;
        ey *= f;
        ez *= f;
      } else {
        ex = 0.0;
        ey = 0.0;
        ez = 0.0;
      }
      final Float32List p2 = g.p2, zz = g.zz;
      final Int32List col = g.col;
      final Color base = (sel == k) ? Color.alphaBlend(const Color(0xFFFDE047).withOpacity(0.45), c.color.value) : c.color.value;
      final int br = base.red, bg = base.green, bb = base.blue;
      final Int32List? rgb = sel != k ? g.rgb : null;
      final double alpha = (sel >= 0 && sel != k) ? 0.28 : c.opacity.value.clamp(0.05, 1.0).toDouble();
      final int a8 = (alpha * 255).round() << 24;
      final double ls = c.localScale.value;
      final double ccx = c.localCentroid.x, ccy = c.localCentroid.y, ccz = c.localCentroid.z;
      final double tx = ccx * (1 - ls) - cx + ex, ty = ccy * (1 - ls) - cy + ey, tzz = ccz * (1 - ls) - cz + ez;
      for (int i = 0; i < vCount; i++) {
        final int b3 = i * 3;
        final double lx = vc[b3] * ls + tx;
        final double ly = vc[b3 + 1] * ls + ty;
        final double lz = vc[b3 + 2] * ls + tzz;
        final double sx = ox + (m0 * lx + m4 * ly + m8 * lz) * scale;
        final double sy = oy - (m1 * lx + m5 * ly + m9 * lz) * scale; // y model ke atas, layar ke bawah
        final double z = m2 * lx + m6 * ly + m10 * lz;
        p2[i * 2] = sx;
        p2[i * 2 + 1] = sy;
        zz[i] = z;
        double nx = 0, ny = 0, nz = 1;
        if (hasN) {
          final double qx = vn[b3], qy = vn[b3 + 1], qz = vn[b3 + 2];
          nx = m0 * qx + m4 * qy + m8 * qz;
          ny = -(m1 * qx + m5 * qy + m9 * qz);
          nz = m2 * qx + m6 * qy + m10 * qz;
        }
        int r = br, gg = bg, b = bb;
        if (rgb != null) {
          final int v = rgb[i];
          r = (v >> 16) & 0xFF;
          gg = (v >> 8) & 0xFF;
          b = v & 0xFF;
        }
        final int cl = a8 | ProLighting.shade(nx, ny, nz, r, gg, b);
        col[i] = cl;
        final int gi = vOff + i;
        gp[gi * 2] = sx;
        gp[gi * 2 + 1] = sy;
        gz[gi] = z;
        gnz[gi] = hasN ? nz : 1;
        gc[gi] = cl;
      }
      proj.pos.add(p2);
      proj.depth.add(zz);
      proj.compIndex.add(k);
      // segitiga: buang yang jelas membelakangi kamera (ketiga normal menjauh) → lebih ringan & rapi
      final Int32List tris = g.tris;
      final bool cull = hasN && alpha >= 0.99;
      for (int tIdx = 0; tIdx < g.triCount; tIdx++) {
        final int tb = tIdx * 3;
        final int ia = vOff + tris[tb], ib = vOff + tris[tb + 1], ic = vOff + tris[tb + 2];
        if (cull && gnz[ia] < -0.12 && gnz[ib] < -0.12 && gnz[ic] < -0.12) continue;
        final int o = triN * 3;
        gt[o] = ia;
        gt[o + 1] = ib;
        gt[o + 2] = ic;
        gtz[triN] = gz[ia] + gz[ib] + gz[ic];
        triN++;
      }
      vOff += vCount;
    }
    if (triN == 0) return;

    // ---- 3. urutkan SEMUA segitiga model belakang → depan (bagian yang saling menembus tetap benar)
    double minZ = double.infinity, maxZ = -double.infinity;
    for (int t = 0; t < triN; t++) {
      final double z = gtz[t];
      if (z < minZ) minZ = z;
      if (z > maxZ) maxZ = z;
    }
    final Int32List counts = _counts;
    counts.fillRange(0, counts.length, 0);
    final Int32List gb = _gb;
    final double inv = (_buckets - 1) / math.max(1e-6, maxZ - minZ);
    for (int t = 0; t < triN; t++) {
      int bk = ((gtz[t] - minZ) * inv).toInt();
      if (bk < 0) bk = 0;
      if (bk > _buckets - 1) bk = _buckets - 1;
      gb[t] = bk;
      counts[bk + 1]++;
    }
    for (int i = 1; i <= _buckets; i++) {
      counts[i] += counts[i - 1];
    }

    // ---- 4. gambar sekali
    if (vTotal <= 65535) {
      final Uint16List idx = _gi;
      for (int t = 0; t < triN; t++) {
        final int dst = counts[gb[t]]++ * 3;
        final int src = t * 3;
        idx[dst] = gt[src];
        idx[dst + 1] = gt[src + 1];
        idx[dst + 2] = gt[src + 2];
      }
      canvas.drawVertices(
        ui.Vertices.raw(ui.VertexMode.triangles, Float32List.sublistView(gp, 0, vTotal * 2), colors: Int32List.sublistView(gc, 0, vTotal), indices: Uint16List.sublistView(idx, 0, triN * 3)),
        BlendMode.modulate,
        white,
      );
    } else {
      final Float32List ep = _ep;
      final Int32List ec = _ec;
      for (int t = 0; t < triN; t++) {
        final int dst = counts[gb[t]]++;
        for (int j = 0; j < 3; j++) {
          final int vi = gt[t * 3 + j];
          ep[dst * 6 + j * 2] = gp[vi * 2];
          ep[dst * 6 + j * 2 + 1] = gp[vi * 2 + 1];
          ec[dst * 3 + j] = gc[vi];
        }
      }
      canvas.drawVertices(ui.Vertices.raw(ui.VertexMode.triangles, Float32List.sublistView(ep, 0, triN * 6), colors: Int32List.sublistView(ec, 0, triN * 3)), BlendMode.modulate, white);
    }
  }

  // ---- buffer gabungan (dipakai ulang antarframe, hanya membesar bila perlu)
  static Float32List _gp = Float32List(0), _gz = Float32List(0), _gnz = Float32List(0), _gtz = Float32List(0), _ep = Float32List(0);
  static Int32List _gc = Int32List(0), _gt = Int32List(0), _gb = Int32List(0), _ec = Int32List(0);
  static Uint16List _gi = Uint16List(0);

  static void _ensure(int v, int t) {
    if (_gz.length < v) {
      final int n = (v * 1.25).ceil();
      _gp = Float32List(n * 2);
      _gz = Float32List(n);
      _gnz = Float32List(n);
      _gc = Int32List(n);
    }
    if (_gtz.length < t) {
      final int n = (t * 1.25).ceil();
      _gt = Int32List(n * 3);
      _gtz = Float32List(n);
      _gb = Int32List(n);
      _gi = Uint16List(n * 3);
      _ep = Float32List(0);
      _ec = Int32List(0);
    }
    if (v > 65535 && _ec.length < _gtz.length * 3) {
      _ep = Float32List(_gtz.length * 6);
      _ec = Int32List(_gtz.length * 3);
    }
  }

  @override
  bool shouldRepaint(covariant _ModelPainter old) => old.model != model;
}
