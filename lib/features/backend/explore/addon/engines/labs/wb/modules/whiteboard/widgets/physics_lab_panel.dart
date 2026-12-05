// ============================================================================
// LAB FISIKA VIRTUAL — layar penuh
// ----------------------------------------------------------------------------
// Kiri  : daftar 17 percobaan per bab
// Tengah: meja lab beranimasi (bisa diseret pada percobaan tertentu),
//         tombol jalan/jeda/ulangi/kecepatan, pengatur besaran
// Kanan : alat ukur, grafik langsung, rumus dengan angka, teori,
//         tombol bawa ke papan (gambar, grafik, kartu data)
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import '../../../theme/board_theme.dart';
import '../controllers/whiteboard_controller.dart';
import '../controllers/whiteboard_pro_extensions.dart';
import '../../../models/object_3d_models.dart';
import 'model3d_viewer.dart';
import 'physics_lab_catalog.dart';
import '../../../theme/lab_controls.dart';

/// Model 3D yang bisa disisipkan dari dalam lab (mis. Lab Biologi).
class SciLabModel {
  final String title;
  final String subtitle;
  final IconData icon;
  final void Function(WhiteboardController controller, Size screen) insert;
  const SciLabModel(this.title, this.subtitle, this.icon, this.insert);
}

/// Konfigurasi layar lab (dipakai Lab Fisika & Lab Biologi).
class SciLabConfig {
  final String title;
  final IconData icon;
  final Color accent;
  final List<PhysExperiment> Function() create;
  final Map<String, Color> categoryColors;
  final String formulasTitle;
  final String searchHint;
  final String cardEmoji;
  final List<SciLabModel> models;

  /// [PRO] Model 3D realistis yang bisa dibuka di dalam lab (penampil GLB).
  final List<Remote3DModelEntry> viewerEntries;

  /// id kegiatan → id model di [viewerEntries] yang relevan (tombol "Model 3D").
  final Map<String, List<String>> models3DByExperiment;
  const SciLabConfig({
    required this.title,
    required this.icon,
    required this.accent,
    required this.create,
    required this.categoryColors,
    this.formulasTitle = 'Rumus (dengan nilai saat ini)',
    this.searchHint = 'Cari percobaan…',
    this.cardEmoji = '🔬',
    this.models = const <SciLabModel>[],
    this.viewerEntries = const <Remote3DModelEntry>[],
    this.models3DByExperiment = const <String, List<String>>{},
  });

  static final SciLabConfig physics = SciLabConfig(
    title: 'Lab Fisika Virtual',
    icon: Icons.speed_rounded,
    accent: const Color(0xFF3B82F6),
    create: PhysicsLab.createAll,
    categoryColors: const {
      'Mekanika': Color(0xFF60A5FA),
      'Gelombang & Optik': Color(0xFF22D3EE),
      'Termodinamika': Color(0xFFF97316),
      'Listrik & Magnet': Color(0xFFFBBF24),
      'Fisika Modern': Color(0xFFA78BFA),
    },
    searchHint: 'Cari: bandul, lensa, ohm…',
  );
}

class SciLabPanel {
  static Future<void> open(BuildContext context, WhiteboardController controller, SciLabConfig config, {String? experimentId}) {
    final Size screen = MediaQuery.of(context).size;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup ${config.title}',
      barrierColor: Colors.black.withOpacity(0.55),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, a1, a2) => PhysicsLabScreen(controller: controller, boardSize: screen, initialId: experimentId, config: config),
      transitionBuilder: (ctx, anim, a2, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.97, end: 1).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    );
  }
}

class PhysicsLabPanel {
  static Future<void> open(BuildContext context, WhiteboardController controller, {String? experimentId}) => SciLabPanel.open(context, controller, SciLabConfig.physics, experimentId: experimentId);
}

class PhysicsLabScreen extends StatefulWidget {
  final WhiteboardController controller;
  final Size boardSize;
  final String? initialId;
  final SciLabConfig config;
  const PhysicsLabScreen({super.key, required this.controller, required this.boardSize, this.initialId, required this.config});

  @override
  State<PhysicsLabScreen> createState() => _PhysicsLabScreenState();
}

class _PhysicsLabScreenState extends State<PhysicsLabScreen> with SingleTickerProviderStateMixin {
  // [SKULHUB] materi bawaan yang disembunyikan superadmin tidak ditampilkan
  late final List<PhysExperiment> _exps = () {
    final List<PhysExperiment> all = widget.config.create();
    final List<PhysExperiment> vis = all.where((e) => widget.controller.labItemVisible(e.id)).toList();
    return vis.isEmpty ? all : vis;
  }();
  int _sel = 0;
  int _mobileTab = 0; // HP: 0 = Parameter & Ukur, 1 = Grafik & Teori
  bool _playing = true;
  String _query = '';

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final ValueNotifier<int> _frame = ValueNotifier<int>(0); // tiap frame (panggung)
  final ValueNotifier<int> _ui = ValueNotifier<int>(0); // susunan panel (tanpa setState)
  final ValueNotifier<bool> _full = ValueNotifier<bool>(false); // HP: panggung layar penuh

  void _set(VoidCallback f) {
    f();
    if (mounted) _ui.value++;
  }
  final ValueNotifier<int> _info = ValueNotifier<int>(0); // ±8×/detik (angka & grafik)
  double _infoAcc = 0;
  String? _error;

  PhysExperiment get _exp => _exps[_sel];

  // [PRO] mode penampil 3D: null = animasi; selain itu = daftar model yang ditampilkan
  List<Remote3DModelEntry>? _viewer;

  List<Remote3DModelEntry> get _expModels {
    final List<String> ids = widget.config.models3DByExperiment[_exp.id] ?? const <String>[];
    return [
      for (final String id in ids)
        for (final Remote3DModelEntry e in widget.config.viewerEntries)
          if (e.id == id) e,
    ];
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialId != null) {
      final int i = _exps.indexWhere((e) => e.id == widget.initialId);
      if (i >= 0) _sel = i;
    }
    // [SKULHUB] preset percobaan dari materi tambahan (experiment_preset.params)
    final Map<String, double> pre = widget.controller.initialParams;
    if (pre.isNotEmpty) {
      for (final PhysParam p in _exp.params) {
        final double? v = pre[p.key];
        if (v != null) p.value = v.clamp(p.min, p.max).toDouble();
      }
      try {
        _exp.reset();
      } catch (_) {}
    }
    _ticker = createTicker(_tick)..start();
    widget.controller.labPauseDepth++;
  }

  @override
  void dispose() {
    widget.controller.labPauseDepth = math.max(0, widget.controller.labPauseDepth - 1);
    _ticker.dispose();
    _frame.dispose();
    _info.dispose();
    _ui.dispose();
    _full.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final double dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    // penampil 3D sedang tampil → simulasi & panel info dijeda (tidak membebani frame 3D)
    if (_viewer != null) return;
    if (_playing && dt > 0) {
      final double sim = dt * LabSpeed.v;
      final int n = (sim / (1 / 240)).ceil().clamp(1, 60);
      try {
        for (int i = 0; i < n; i++) {
          _exp.step(sim / n);
        }
        _error = null;
      } catch (e, st) {
        debugPrint('PhysExperiment.step: $e\n$st');
        _error = '$e';
        _playing = false;
        _set(() {});
      }
    }
    _frame.value++;
    _infoAcc += dt;
    if (_infoAcc > 0.12) {
      _infoAcc = 0;
      _info.value++;
    }
  }

  void _select(int i) {
    _set(() {
      _sel = i;
      _viewer = null;
      _playing = true;
      _error = null;
      _exp.reset();
    });
  }

  void _restart() {
    _set(() {
      _exp.reset();
      _playing = true;
      _error = null;
    });
  }

  // --------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: _full,
        builder: (c, full, _) => ValueListenableBuilder<int>(valueListenable: _ui, builder: (c2, __, ___) => _build(c2, full)),
      );

  Widget _build(BuildContext context, bool full) {
    ProTokens.syncApp(context);
    final BoardTheme t = ProTokens.t;
    final Size sz = MediaQuery.of(context).size;
    final bool wide = sz.width >= 1100;
    final Widget header = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _header(t, wide),
        Divider(height: 1, color: t.surfaceBorder),
      ],
    );
    return Theme(
      data: ProTokens.materialTheme(t),
      child: Material(
        type: MaterialType.transparency,
        child: ProFullScreen(
          child: full && !wide && _viewer == null
              ? _fullStage(t)
              : wide
              ? Column(
                  children: [
                    header,
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(width: 260, child: _list(t)),
                          VerticalDivider(width: 1, color: t.surfaceBorder),
                          Expanded(child: _center(t, wide)),
                          VerticalDivider(width: 1, color: t.surfaceBorder),
                          SizedBox(
                            width: 380,
                            child: ListView(padding: const EdgeInsets.all(14), children: _side(t)),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : _viewer != null
              // HP & tablet mode Penampil 3D: gunakan layar penuh agar model & daftar organ lega
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          ProChip(label: 'Animasi', icon: Icons.play_circle_outline_rounded, selected: false, onTap: () => _set(() => _viewer = null)),
                          ProChip(label: 'Model 3D realistis', icon: Icons.view_in_ar_rounded, selected: true, color: widget.config.accent, onTap: () {}),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: Model3DViewer(
                          key: ValueKey<String>('viewer_mobile_${_viewer!.map((e) => e.id).join()}'),
                          controller: widget.controller,
                          entries: _viewer!,
                          accent: widget.config.accent,
                          onInserted: () {
                            if (mounted) Navigator.of(context).pop();
                          },
                        ),
                      ),
                    ),
                  ],
                )
              // HP & tablet: panggung + kontrol menempel + tab Parameter & Ukur / Grafik & Teori
              : ProSmartLabLayout(
                  header: header,
                  stage: _stage(t),
                  stageMax: math.min(460.0, sz.height * 0.46),
                  stageMin: math.min(210.0, sz.height * 0.26),
                  controls: _transport(t, bar: true, fullBtn: true),
                  children: [
                    _mobileTabs(t),
                    const SizedBox(height: 10),
                    if (_mobileTab == 0) ...[
                      if (_exps.length > 1) ...[
                        SizedBox(height: 36, child: _chipList(t)),
                        const SizedBox(height: 10),
                      ],
                      if ((widget.config.viewerEntries.isNotEmpty && widget.controller.labItemVisible('anatomi_3d')) || widget.config.models.isNotEmpty) ...[
                        SizedBox(
                          height: 36,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              if (widget.config.viewerEntries.isNotEmpty && widget.controller.labItemVisible('anatomi_3d'))
                                Center(
                                  child: ProChip(
                                    label: 'Penampil Model 3D',
                                    icon: Icons.view_in_ar_rounded,
                                    color: widget.config.accent,
                                    onTap: () => _set(() => _viewer = _expModels.isNotEmpty ? _expModels : widget.config.viewerEntries),
                                  ),
                                ),
                              for (final SciLabModel m in widget.config.models)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Center(
                                    child: ProChip(label: '3D: ${m.title}', icon: m.icon, onTap: () => _insertModel(m)),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      _params(t),
                      const SizedBox(height: 14),
                      ..._readoutsSection(t),
                    ] else
                      ..._graphTheorySection(t),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _mobileTabs(BoardTheme t) {
    const List<(String, IconData)> tabs = [('Parameter & Ukur', Icons.tune_rounded), ('Grafik & Teori', Icons.show_chart_rounded)];
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: t.isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.045),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (int i = 0; i < tabs.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _set(() => _mobileTab = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _mobileTab == i ? t.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    border: _mobileTab == i ? Border.all(color: t.surfaceBorder) : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(tabs[i].$2, size: 15, color: _mobileTab == i ? widget.config.accent : t.textSecondary),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          tabs[i].$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, fontWeight: _mobileTab == i ? FontWeight.w600 : FontWeight.w500, color: _mobileTab == i ? t.textPrimary : t.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openPicker(BoardTheme t) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: t.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Theme(
        data: ProTokens.materialTheme(t),
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.78,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
                child: Row(
                  children: [
                    Icon(widget.config.icon, color: widget.config.accent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Pilih Percobaan', style: ProTokens.title(ctx))),
                    ProIconButton(icon: Icons.close_rounded, tooltip: 'Tutup', onTap: () => Navigator.of(ctx).pop(), size: 36),
                  ],
                ),
              ),
              Divider(height: 1, color: t.surfaceBorder),
              Expanded(
                child: ValueListenableBuilder<int>(
                  valueListenable: _ui,
                  builder: (_, __, ___) => _list(
                    t,
                    onPick: (i) {
                      Navigator.of(ctx).pop();
                      _select(i);
                    },
                    onOpen3D: () {
                      Navigator.of(ctx).pop();
                      _set(() => _viewer = widget.config.viewerEntries);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BoardTheme t, bool wide) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: widget.config.accent.withOpacity(0.16), borderRadius: BorderRadius.circular(10)),
            child: Icon(widget.config.icon, color: widget.config.accent, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(wide ? widget.config.title : _exp.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ProTokens.title(context)),
                Text(
                  wide ? '${_exp.category} · ${_exp.title}' : '${widget.config.title} · ${_exp.category}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: t.textSecondary),
                ),
              ],
            ),
          ),
          if (!wide && _exps.length > 1)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: ProChip(label: 'Daftar', icon: Icons.list_rounded, color: widget.config.accent, onTap: () => _openPicker(t)),
            ),
          ProIconButton(icon: Icons.close_rounded, tooltip: 'Tutup', onTap: () => Navigator.of(context).pop(), size: 38),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // DAFTAR PERCOBAAN
  Map<String, Color> get _catColor => widget.config.categoryColors;

  Widget _list(BoardTheme t, {VoidCallback? onSearchChanged, ValueChanged<int>? onPick, VoidCallback? onOpen3D}) {
    final String q = _query.toLowerCase();
    final List<Widget> rows = <Widget>[];
    String? cat;
    for (int i = 0; i < _exps.length; i++) {
      final PhysExperiment e = _exps[i];
      if (q.isNotEmpty && !e.title.toLowerCase().contains(q) && !e.subtitle.toLowerCase().contains(q) && !e.category.toLowerCase().contains(q)) continue;
      if (e.category != cat) {
        cat = e.category;
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
            child: Text(
              e.category,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _catColor[e.category] ?? t.textSecondary),
            ),
          ),
        );
      }
      final bool on = i == _sel;
      final Color cc = _catColor[e.category] ?? t.accent;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Material(
            color: on ? cc.withOpacity(0.14) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onPick != null ? onPick(i) : _select(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(color: cc.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                      child: Icon(e.icon, size: 17, color: cc),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.8, color: t.textPrimary),
                          ),
                          Text(
                            e.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 10.8, color: t.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (widget.config.viewerEntries.isNotEmpty && widget.controller.labItemVisible('anatomi_3d')) {
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
          child: Text(
            'Model 3D',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: widget.config.accent),
          ),
        ),
      );
      if (widget.config.viewerEntries.isNotEmpty) {
        rows.add(
          _modelTile(
            t,
            SciLabModel('Penampil 3D di lab', 'Model anatomi realistis', Icons.threed_rotation_rounded, (c, s) {}),
            onTap: onOpen3D ?? () => _set(() => _viewer = widget.config.viewerEntries),
          ),
        );
      }
      for (final SciLabModel m in widget.config.models) {
        if (q.isNotEmpty && !m.title.toLowerCase().contains(q) && !m.subtitle.toLowerCase().contains(q)) continue;
        rows.add(_modelTile(t, m));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded, size: 18), hintText: widget.config.searchHint),
            onChanged: (v) {
              _set(() => _query = v);
              onSearchChanged?.call();
            },
          ),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(10, 0, 10, 12), children: rows),
        ),
      ],
    );
  }

  Widget _modelTile(BoardTheme t, SciLabModel m, {VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap ?? () => _insertModel(m),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(color: widget.config.accent.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                  child: Icon(m.icon, size: 17, color: widget.config.accent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.8, color: t.textPrimary),
                      ),
                      Text(
                        m.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10.8, color: t.textSecondary),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.add_circle_outline_rounded, size: 18, color: t.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _insertModel(SciLabModel m) {
    final WhiteboardController c = widget.controller;
    final Size screen = widget.boardSize;
    Navigator.of(context).pop();
    try {
      m.insert(c, screen);
    } catch (e) {
      c.showCustomNotification('Gagal menyisipkan model: $e', isError: true);
    }
  }

  Widget _chipList(BoardTheme t) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: _exps.length,
      separatorBuilder: (_, __) => const SizedBox(width: 6),
      itemBuilder: (_, i) => Center(
        child: ProChip(label: _exps[i].title, icon: _exps[i].icon, selected: i == _sel, color: _catColor[_exps[i].category], onTap: () => _select(i)),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // PANGGUNG
  Widget _center(BoardTheme t, bool wide) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _stage(t)),
          const SizedBox(height: 8),
          _transport(t),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 250),
            child: SingleChildScrollView(child: _params(t)),
          ),
        ],
      ),
    );
  }

  Widget _stage(BoardTheme t) {
    final List<Remote3DModelEntry> em = _expModels;
    final Widget body = _viewer != null
        ? Padding(
            padding: EdgeInsets.zero,
            child: Model3DViewer(
              key: ValueKey<String>('viewer_${_viewer!.map((e) => e.id).join()}'),
              controller: widget.controller,
              entries: _viewer!,
              accent: widget.config.accent,
              onInserted: () {
                if (mounted) Navigator.of(context).pop();
              },
            ),
          )
        : _animStage(t);
    if (em.isEmpty && _viewer == null) return body;
    // pilihan tampilan di atas panggung (tidak menutupi animasi / pengatur waktu)
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ProChip(label: 'Animasi', icon: Icons.play_circle_outline_rounded, selected: _viewer == null, color: widget.config.accent, onTap: () => _set(() => _viewer = null)),
                const SizedBox(width: 6),
                if (em.isNotEmpty) ProChip(label: 'Model 3D realistis', icon: Icons.view_in_ar_rounded, selected: _viewer != null, color: widget.config.accent, onTap: () => _set(() => _viewer = em)),
              ],
            ),
          ),
        ),
        Expanded(child: body),
      ],
    );
  }

  Widget _animStage(BoardTheme t) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: LayoutBuilder(
        builder: (ctx, cons) {
          final Size size = Size(cons.maxWidth, cons.maxHeight);
          return Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) => _exp.hitTest(d.localPosition, size),
                onPanUpdate: (d) {
                  _exp.drag(d.localPosition, size);
                  _info.value++;
                },
                onPanEnd: (_) {
                  _exp.endDrag();
                  _set(() {});
                },
                onTapDown: (d) {
                  if (_exp.hitTest(d.localPosition, size)) {
                    _exp.drag(d.localPosition, size);
                    _exp.endDrag();
                    _set(() {});
                  }
                },
                child: RepaintBoundary(
                  child: CustomPaint(painter: _StagePainter(_exp, _frame), size: size),
                ),
              ),
              if (_exp.hint != null)
                Positioned(
                  left: 10,
                  bottom: 10,
                  child: _Pill(icon: Icons.pan_tool_alt_rounded, text: _exp.hint!),
                ),
              if (_error != null)
                Positioned(
                  left: 10,
                  right: 10,
                  top: 10,
                  child: _Pill(icon: Icons.error_outline_rounded, text: 'Simulasi berhenti karena galat: $_error', color: const Color(0xFFF87171)),
                ),
              Positioned(
                right: 10,
                top: 10,
                child: ValueListenableBuilder<int>(
                  valueListenable: _info,
                  builder: (_, __, ___) => _Pill(icon: Icons.timer_outlined, text: '${_exp.clock}${_exp.finished ? ' · selesai' : ''}'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _transport(BoardTheme t, {bool bar = false, bool fullBtn = false}) {
    final List<PhysAction> acts = _exp.actions();
    final Color accent = widget.config.accent;
    final List<Widget> items = [
      ProButton.filled(
        iconOnly: bar ? true : false,
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          padding: EdgeInsets.symmetric(horizontal: bar ? 12 : 14, vertical: bar ? 8 : 10),
        ),
        onPressed: () => _set(() => _playing = !_playing),
        icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 18),
        label: Text(_playing ? 'Jeda' : 'Jalan', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
      ),
      ProButton.outlined(iconOnly: bar ? true : null, onPressed: _restart, icon: const Icon(Icons.replay_rounded, size: 18), label: const Text('Ulangi')),
      if (!_playing)
        ProButton.outlined(
          iconOnly: bar ? true : null,
          onPressed: () {
            for (int i = 0; i < 12; i++) {
              _exp.step(1 / 240);
            }
            _info.value++;
          },
          icon: const Icon(Icons.skip_next_rounded, size: 18),
          label: const Text('Langkah'),
        ),
      for (final PhysAction a in acts)
        ProButton.outlined(
          iconOnly: bar ? (a.label.length > 10) : null,
          onPressed: () {
            a.onTap();
            _set(() => _playing = true);
          },
          icon: Icon(a.icon, size: 18),
          label: Text(a.label),
        ),
    ];
    final Widget speed = LabSpeedPill(color: accent, onDark: false);
    if (bar) {
      return SizedBox(
        height: 40,
        child: Row(
          children: [
            Expanded(
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [for (final Widget w in items) Padding(padding: const EdgeInsets.only(right: 6), child: w)],
              ),
            ),
            const SizedBox(width: 6),
            speed,
            if (fullBtn) ...[
              const SizedBox(width: 4),
              ProIconButton(icon: Icons.fullscreen_rounded, tooltip: 'Layar penuh', onTap: () => _full.value = true, size: 36),
            ],
          ],
        ),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [...items, const SizedBox(width: 4), speed],
    );
  }

  /// HP: panggung memenuhi layar, kontrol & parameter ringkas di bawah.
  Widget _fullStage(BoardTheme t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 8, 2),
          child: Row(
            children: [
              Expanded(child: Text(_exp.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ProTokens.title(context))),
              ProIconButton(icon: Icons.fullscreen_exit_rounded, tooltip: 'Keluar layar penuh', onTap: () => _full.value = false, size: 36),
            ],
          ),
        ),
        Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(8, 4, 8, 6), child: _animStage(t))),
        Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 6), child: _transport(t, bar: true)),
        Padding(
          padding: EdgeInsets.fromLTRB(14, 0, 14, 10 + MediaQuery.of(context).padding.bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.26),
            child: SingleChildScrollView(child: _params(t, group: true, flat: true)),
          ),
        ),
      ],
    );
  }

  /// Parameter percobaan. [group] = ringkas (chip + satu slider) untuk layar penuh di HP.
  Widget _params(BoardTheme t, {bool group = false, bool flat = false}) {
    if (_exp.params.isEmpty) return const SizedBox.shrink();
    final Color accent = widget.config.accent;
    void changed(PhysParam prm, double v) {
      prm.value = v;
      _exp.onParamChanged(prm);
      if (!_playing) {
        _set(() => _playing = true);
      } else {
        _ui.value++;
      }
    }

    final List<PhysParam> choices = _exp.params.where((p) => p.isChoice).toList();
    final List<PhysParam> nums = _exp.params.where((p) => !p.isChoice).toList();
    final List<Widget> out = <Widget>[];
    for (final PhysParam prm in choices) {
      out.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(prm.label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: t.textSecondary)),
              const SizedBox(height: 6),
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: prm.choices!.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) => Center(
                    child: ProChip(label: prm.choices![i], selected: prm.index == i, color: accent, onTap: () => changed(prm, i.toDouble())),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (nums.isNotEmpty) {
      out.add(
        LabSliderGroup(
          color: accent,
          chipsFrom: group ? 2 : 99,
          items: [
            for (final PhysParam prm in nums)
              LabSliderSpec(
                label: prm.label,
                valueText: prm.display,
                value: prm.value.clamp(prm.min, prm.max).toDouble(),
                min: prm.min,
                max: prm.max,
                step: prm.step > 0 ? prm.step : null,
                onChanged: (v) => changed(prm, v),
              ),
          ],
        ),
      );
    }
    final Widget body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: out);
    if (flat) return body;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(14)),
      child: body,
    );
  }

  // --------------------------------------------------------------------------
  // PANEL KANAN (desktop) & TAB BAWAH (HP)
  List<Widget> _readoutsSection(BoardTheme t) {
    return [
      const ProSectionHeader('Alat ukur'),
      ValueListenableBuilder<int>(
        valueListenable: _info,
        builder: (_, __, ___) {
          List<PhysReadout> rs;
          try {
            rs = _exp.readouts();
          } catch (e) {
            rs = [PhysReadout('Galat', '$e')];
          }
          return LayoutBuilder(
            builder: (_, c) {
              const double gap = 6;
              final double maxW = c.maxWidth.isFinite ? c.maxWidth : 352;
              final int cols = maxW >= 280 ? 2 : 1;
              final double half = (maxW - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final PhysReadout r in rs) _ReadoutTile(r: r, width: r.value.length > 14 ? maxW : half),
                ],
              );
            },
          );
        },
      ),
    ];
  }

  List<Widget> _graphTheorySection(BoardTheme t) {
    return [
      if (_exp.series.isNotEmpty) ...[
        ProSectionHeader('Grafik', subtitle: '${_exp.graphY} terhadap ${_exp.graphX}'),
        Container(
          height: 220,
          decoration: BoxDecoration(
            color: const Color(0xFF0B1120),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.surfaceBorder),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ValueListenableBuilder<int>(
              valueListenable: _info,
              builder: (_, v, __) => CustomPaint(
                painter: PhysGraphPainter(series: _exp.series, xLabel: _exp.graphX, yLabel: _exp.graphY, version: v),
                size: Size.infinite,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
      ProSectionHeader(widget.config.formulasTitle),
      ValueListenableBuilder<int>(
        valueListenable: _info,
        builder: (_, __, ___) {
          List<String> fs;
          try {
            fs = _exp.formulas();
          } catch (e) {
            fs = ['$e'];
          }
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: t.isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: t.surfaceBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final String f in fs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      f,
                      style: TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w600, color: t.textPrimary, fontFeatures: const [ui.FontFeature.tabularFigures()]),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
      const SizedBox(height: 14),
      const ProSectionHeader('Konsep'),
      Text(_exp.theory, style: TextStyle(fontSize: 13, height: 1.5, color: t.textPrimary)),
      const SizedBox(height: 16),
      const ProSectionHeader('Simpan hasil'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ProButton.filled(onPressed: () => _toBoard(image: true), icon: const Icon(Icons.image_outlined, size: 18), label: const Text('Simpan gambar')),
          if (_exp.series.isNotEmpty) ProButton.outlined(onPressed: () => _toBoard(graph: true), icon: const Icon(Icons.show_chart_rounded, size: 18), label: const Text('Simpan grafik')),
          ProButton.outlined(onPressed: () => _toBoard(card: true), icon: const Icon(Icons.note_add_outlined, size: 18), label: const Text('Salin data & rumus')),
        ],
      ),
      const SizedBox(height: 8),
    ];
  }

  List<Widget> _side(BoardTheme t) => [
    ..._readoutsSection(t),
    const SizedBox(height: 14),
    ..._graphTheorySection(t),
  ];

  // --------------------------------------------------------------------------
  // KE PAPAN
  static String _wrap(String text, int width) {
    final StringBuffer out = StringBuffer();
    for (final String para in text.split('\n')) {
      int col = 0;
      final List<String> words = para.split(' ');
      for (int i = 0; i < words.length; i++) {
        final String w = words[i];
        if (col > 0 && col + 1 + w.length > width) {
          out.write('\n');
          col = 0;
        } else if (i > 0) {
          out.write(' ');
          col++;
        }
        out.write(w);
        col += w.length;
      }
      out.write('\n');
    }
    return out.toString().trimRight();
  }

  Future<void> _toBoard({bool image = false, bool graph = false, bool card = false}) async {
    final WhiteboardController c = widget.controller;
    final PhysExperiment e = _exp;
    try {
      if (image) {
        const double w = 1280, h = 800;
        final ui.PictureRecorder rec = ui.PictureRecorder();
        final Canvas cv = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
        e.paint(cv, const Size(w, h));
        PD.pill(cv, e.title, const Offset(w / 2, h - 24), size: 16);
        final ui.Image img = await rec.endRecording().toImage(w.toInt(), h.toInt());
        await c.proInsertImage(img, widget.boardSize, displayScale: 0.5, message: 'Gambar percobaan siap disimpan.');
      }
      if (graph && e.series.isNotEmpty) {
        const double w = 900, h = 520;
        final ui.PictureRecorder rec = ui.PictureRecorder();
        final Canvas cv = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
        cv.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF0B1120));
        PD.text(cv, 'Grafik ${e.graphY} terhadap ${e.graphX} — ${e.title}', const Offset(20, 12), size: 18, bold: true);
        cv.save();
        cv.translate(10, 44);
        PhysGraphPainter(series: e.series, xLabel: e.graphX, yLabel: e.graphY).paint(cv, const Size(w - 20, h - 54));
        cv.restore();
        final ui.Image img = await rec.endRecording().toImage(w.toInt(), h.toInt());
        await c.proInsertImage(img, widget.boardSize, displayScale: 0.6, message: 'Grafik siap disimpan.');
      }
      if (card) {
        final StringBuffer b = StringBuffer();
        b.writeln('${widget.config.cardEmoji} ${e.title}');
        b.writeln(e.params.map((p) => '${p.label}: ${p.display}').join(' · '));
        b.writeln('');
        for (final PhysReadout r in e.readouts()) {
          b.writeln('• ${r.label}: ${r.value} ${r.unit}'.trimRight());
        }
        b.writeln('');
        for (final String f in e.formulas()) {
          b.writeln(f);
        }
        c.proInsertText(_wrap(b.toString().trim(), 64), widget.boardSize, color: const Color(0xFF93C5FD));
      }
    } catch (err) {
      c.showCustomNotification('Gagal menyimpan: $err', isError: true);
    }
  }
}

// ============================================================================
// KOMPONEN
// ============================================================================
class _StagePainter extends CustomPainter {
  final PhysExperiment exp;
  _StagePainter(this.exp, Listenable repaint) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    try {
      exp.paint(canvas, size);
    } catch (e, st) {
      debugPrint('PhysExperiment.paint(${exp.id}): $e\n$st');
      canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0F172A));
      PD.text(canvas, 'Gagal menggambar percobaan: $e', Offset(20, size.height / 2), size: 13, color: Colors.white70, maxWidth: size.width - 40);
    }
  }

  @override
  bool shouldRepaint(covariant _StagePainter old) => old.exp != exp;
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Pill({required this.icon, required this.text, this.color = Colors.white});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withOpacity(0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadoutTile extends StatelessWidget {
  final PhysReadout r;
  final double? width;
  const _ReadoutTile({required this.r, this.width});
  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final Color c = r.color ?? t.textPrimary;
    final bool long = r.value.length > 14;
    return Container(
      width: width ?? (long ? 352 : 172),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: (r.color ?? t.surfaceBorder).withOpacity(r.color == null ? 1 : 0.45)),
        color: (r.color ?? Colors.transparent).withOpacity(0.06),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            r.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: t.textSecondary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: r.value,
                  style: TextStyle(fontSize: long ? 13 : 16, fontWeight: FontWeight.w700, color: c, fontFeatures: const [ui.FontFeature.tabularFigures()]),
                ),
                if (r.unit.isNotEmpty)
                  TextSpan(
                    text: ' ${r.unit}',
                    style: TextStyle(fontSize: 11, color: t.textSecondary, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
