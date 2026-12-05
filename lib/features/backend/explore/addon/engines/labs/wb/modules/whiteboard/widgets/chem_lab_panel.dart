// ============================================================================
// LAB KIMIA VIRTUAL — layar penuh
// ----------------------------------------------------------------------------
// Rak zat → pilih Zat A & Zat B (+ kondisi) → "Reaksikan".
// Tampilan Lab (labu, gelembung, endapan, api, sensor suhu/pH) atau tampilan
// Partikel (atom menyusun ulang ikatan). Panel hasil menjelaskan apa yang
// terbentuk — atau MENGAPA tidak bereaksi — lalu bisa dimasukkan ke papan.
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../theme/board_theme.dart';
import '../../../utils/chem/chem_lab_engine.dart';
import '../controllers/whiteboard_controller.dart';
import '../controllers/whiteboard_pro_extensions.dart';
import 'chem_lab_scene.dart';
import '../../../theme/lab_controls.dart';

class ChemLabPanel {
  static Future<void> open(BuildContext context, WhiteboardController controller, {String? a, String? b, String conditions = '', bool autoRun = false}) {
    final Size screen = MediaQuery.of(context).size;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup lab',
      barrierColor: Colors.black.withOpacity(0.55),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, a1, a2) => ChemLabScreen(controller: controller, boardSize: screen, initialA: a, initialB: b, initialConditions: conditions, autoRun: autoRun),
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

class ChemLabScreen extends StatefulWidget {
  final WhiteboardController controller;
  final Size boardSize;
  final String? initialA;
  final String? initialB;
  final String initialConditions;
  final bool autoRun;
  const ChemLabScreen({super.key, required this.controller, required this.boardSize, this.initialA, this.initialB, this.initialConditions = '', this.autoRun = false});

  @override
  State<ChemLabScreen> createState() => _ChemLabScreenState();
}

class _ChemLabScreenState extends State<ChemLabScreen> with TickerProviderStateMixin {
  LabSpecies? _a;
  LabSpecies? _b;
  final Set<LabCondition> _cond = <LabCondition>{};
  LabResult? _result;
  ParticleScene? _scene;
  String _group = 'Semua';
  String _query = '';
  final TextEditingController _searchCtrl = TextEditingController();
  bool _particles = false;
  int _mobileTab = 0; // HP: 0 = Rak Zat, 1 = Suhu & Kondisi, 2 = Hasil
  int _showcaseIdx = 0;
  double _temp = 25.0; // suhu percobaan (°C)
  bool _dropHover = false;

  late final AnimationController _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 4600));
  late final Ticker _ticker;
  final ValueNotifier<double> _timeN = ValueNotifier<double>(0);
  double get _time => _timeN.value;
  Duration _lastTick = Duration.zero;
  final ValueNotifier<int> _ui = ValueNotifier<int>(0); // susunan panel (tanpa setState)

  void _set(VoidCallback f) {
    f();
    if (mounted) _ui.value++;
  }

  Duration get _runDuration => Duration(milliseconds: (4600 / LabSpeed.v).round().clamp(1200, 20000));

  /// Kecepatan diubah saat animasi reaksi berjalan → lanjutkan dari posisi yang sama.
  void _onSpeed() {
    if (!mounted) return;
    final bool going = _run.isAnimating;
    final double cur = _run.value;
    _run.duration = _runDuration;
    if (going) _run.forward(from: cur);
  }

  @override
  void initState() {
    super.initState();
    // hanya panggung yang digambar ulang tiap frame (bukan seluruh layar)
    // waktu animasi ikut kecepatan pilihan siswa (0,25× – 2×)
    _ticker = createTicker((d) {
      final double dt = ((d - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.1);
      _lastTick = d;
      _timeN.value += dt * LabSpeed.v;
    })..start();
    _run.duration = _runDuration;
    LabSpeed.value.addListener(_onSpeed);
    _run.addStatusListener((st) {
      if (st == AnimationStatus.completed) _ui.value++;
    });
    if (widget.initialA != null) _a = LabShelf.find(widget.initialA!);
    if (widget.initialB != null) _b = LabShelf.find(widget.initialB!);
    _applySetup(widget.initialConditions);
    _rebuildScene();
    if (widget.autoRun && _a != null) {
      _mobileTab = 2;
      WidgetsBinding.instance.addPostFrameCallback((_) => _react());
    }
  }

  @override
  void dispose() {
    LabSpeed.value.removeListener(_onSpeed);
    _ticker.dispose();
    _run.dispose();
    _ui.dispose();
    _timeN.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _rebuildScene() {
    try {
      _scene = ParticleScene.build(_result, _a, _b);
    } catch (e) {
      debugPrint('ParticleScene: $e');
      _scene = null;
    }
  }

  /// Terapkan teks kondisi ("percikan", "katalis", "t=900"). Kondisi "panas" lama diubah menjadi suhu.
  void _applySetup(String setup) {
    final Set<LabCondition> c = ChemLab.parseConditions(setup);
    final double? t = ChemLab.parseTemperature(setup);
    _temp = t ?? (c.contains(LabCondition.panas) ? 150.0 : 25.0);
    c.remove(LabCondition.panas);
    _cond
      ..clear()
      ..addAll(c);
  }

  void _resetResult() {
    _result = null;
    _run.value = 0;
    _rebuildScene();
  }

  void _pick(LabSpecies s) {
    _set(() {
      if (_a == null) {
        _a = s;
      } else if (s.id == _a!.id || s.id == _b?.id) {
        return; // sudah dipilih
      } else {
        _b = s;
      }
      _resetResult();
    });
  }

  void _react() {
    if (_a == null) return;
    HapticFeedback.lightImpact();
    LabResult r;
    try {
      r = ChemLab.react(_a!, _b, conditions: _cond, temperatureC: _temp);
    } catch (e, st) {
      debugPrint('ChemLab.react: $e\n$st');
      r = LabResult(
        reacts: false,
        title: 'Kombinasi ini belum bisa disimulasikan',
        type: 'Galat',
        reactants: [_a!, if (_b != null) _b!],
        reactantFormulas: [_a!.formula, if (_b != null) _b!.formula],
        explanation: 'Mesin reaksi mengalami galat ($e). Mohon laporkan kombinasi zat & kondisi ini.',
      );
    }
    _run.stop();
    _run.value = 0;
    _set(() {
      _result = r;
      _mobileTab = 2;
      _rebuildScene();
    });
    _run.forward(from: 0);
  }

  void _loadShowcase(List<String> ex) {
    _set(() {
      _a = LabShelf.find(ex[0]);
      _b = ex[1].isEmpty ? null : LabShelf.find(ex[1]);
      _applySetup(ex[2]);
      _resetResult();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _react();
    });
  }

  // --------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(valueListenable: _ui, builder: (c, _, __) => _build(c));

  Widget _build(BuildContext context) {
    ProTokens.syncApp(context);
    final BoardTheme t = ProTokens.t;
    final Size sz = MediaQuery.of(context).size;
    final bool wide = sz.width >= 1080;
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
          child: wide
              ? Column(
                  children: [
                    header,
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(width: 290, child: _shelf(t)),
                          VerticalDivider(width: 1, color: t.surfaceBorder),
                          Expanded(child: _center(t)),
                          VerticalDivider(width: 1, color: t.surfaceBorder),
                          SizedBox(width: 380, child: _resultPanel(t)),
                        ],
                      ),
                    ),
                  ],
                )
              // HP & tablet: labu + tombol Reaksikan menempel + 3 tab (tanpa nested scroll)
              : ProSmartLabLayout(
                  header: header,
                  stage: _stage(t),
                  stageMax: math.min(440.0, sz.height * 0.44),
                  stageMin: math.min(200.0, sz.height * 0.25),
                  controls: _actions(t, bar: true),
                  children: [
                    _mobileTabs(t),
                    const SizedBox(height: 10),
                    if (_mobileTab == 0) ...[
                      _slotsRow(t),
                      const SizedBox(height: 10),
                      _shelfInline(t),
                    ] else if (_mobileTab == 1) ...[
                      _controls(t, withActions: false),
                    ] else ...[
                      _resultBody(t),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _mobileTabs(BoardTheme t) {
    const List<(String, IconData)> tabs = [
      ('Rak Zat', Icons.inventory_2_outlined),
      ('Suhu & Kondisi', Icons.thermostat_rounded),
      ('Hasil', Icons.science_rounded),
    ];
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
                      Icon(tabs[i].$2, size: 14, color: _mobileTab == i ? const Color(0xFF10B981) : t.textSecondary),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          tabs[i].$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, fontWeight: _mobileTab == i ? FontWeight.w600 : FontWeight.w500, color: _mobileTab == i ? t.textPrimary : t.textSecondary),
                        ),
                      ),
                      if (i == 2 && _result != null) ...[
                        const SizedBox(width: 4),
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(color: _result!.reacts ? const Color(0xFF10B981) : const Color(0xFFF59E0B), shape: BoxShape.circle),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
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
            decoration: BoxDecoration(color: const Color(0xFF10B981).withOpacity(0.16), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.science_rounded, color: Color(0xFF10B981), size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Lab Kimia', maxLines: 1, overflow: TextOverflow.ellipsis, style: ProTokens.title(context)),
                Text(
                  wide ? 'Seret zat ke labu, atur suhu & kondisi, lihat apa yang terbentuk' : 'Pilih zat, atur suhu & kondisi',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: t.textSecondary),
                ),
              ],
            ),
          ),
          _Segmented(
            items: const ['Lab', 'Partikel'],
            icons: const [Icons.science_outlined, Icons.bubble_chart_outlined],
            index: _particles ? 1 : 0,
            onChanged: (i) => _set(() => _particles = i == 1),
          ),
          const SizedBox(width: 6),
          ProIconButton(icon: Icons.close_rounded, tooltip: 'Tutup', onTap: () => Navigator.of(context).pop(), size: 38),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // RAK ZAT
  List<LabSpecies> _filteredShelf() {
    final String q = _query.trim().toLowerCase();
    return LabShelf.all.where((s) {
      if (_group != 'Semua' && s.group != _group) return false;
      if (q.isEmpty) return true;
      return s.name.toLowerCase().contains(q) || s.formula.toLowerCase().contains(q);
    }).toList();
  }

  Widget _shelfSearchAndGroups(BoardTheme t) {
    final List<String> groups = <String>['Semua', ...LabShelf.groups];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ProSectionHeader('Rak Zat', subtitle: 'Ketuk untuk mengisi Zat A, lalu Zat B'),
        TextField(
          controller: _searchCtrl,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
            hintText: 'Cari: HCl, tembaga, cuka…',
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Bersihkan',
                    icon: const Icon(Icons.close_rounded, size: 16),
                    onPressed: () {
                      _searchCtrl.clear();
                      _set(() => _query = '');
                    },
                  ),
          ),
          onChanged: (v) => _set(() => _query = v),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: groups.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) => ProChip(label: groups[i], selected: _group == groups[i], onTap: () => _set(() => _group = groups[i])),
          ),
        ),
      ],
    );
  }

  Widget _speciesTile(BoardTheme t, LabSpecies s, {required bool compact}) {
    final bool isA = _a?.id == s.id, isB = _b?.id == s.id;
    return _draggable(
      s,
      compact,
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Material(
          color: isA || isB ? t.accent.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _pick(s),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: compact ? 8 : 7),
              child: Row(
                children: [
                  _SpeciesSwatch(species: s, size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.pretty,
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: t.textPrimary),
                        ),
                        Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: t.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (s.hazard != 'aman')
                    Tooltip(
                      message: s.hazard,
                      child: const Icon(Icons.warning_amber_rounded, size: 15, color: Color(0xFFF59E0B)),
                    ),
                  if (isA) const _SlotTag('A'),
                  if (isB) const _SlotTag('B'),
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(Icons.drag_indicator_rounded, size: 16, color: t.textSecondary.withOpacity(0.6)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _shelf(BoardTheme t, {bool compact = false}) {
    final List<LabSpecies> items = _filteredShelf();
    return Padding(
      padding: EdgeInsets.all(compact ? 0 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _shelfSearchAndGroups(t),
          const SizedBox(height: 8),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Text('Zat tidak ditemukan', style: TextStyle(color: t.textSecondary, fontSize: 12.5)),
                  )
                : ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (_, i) => _speciesTile(t, items[i], compact: compact),
                  ),
          ),
        ],
      ),
    );
  }

  /// Rak zat versi inline untuk HP (mengikuti guliran utama tanpa nested ListView).
  Widget _shelfInline(BoardTheme t) {
    final List<LabSpecies> items = _filteredShelf();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _shelfSearchAndGroups(t),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text('Zat tidak ditemukan', style: TextStyle(color: t.textSecondary, fontSize: 12.5)),
            ),
          )
        else
          for (final LabSpecies s in items) _speciesTile(t, s, compact: true),
      ],
    );
  }

  /// Zat di rak bisa diseret ke labu atau ke kotak Zat A / Zat B.
  Widget _draggable(LabSpecies s, bool compact, Widget child) {
    final Widget feedback = Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A).withOpacity(0.92),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFF34D399), width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SpeciesSwatch(species: s, size: 26),
            const SizedBox(width: 8),
            Text(
              s.pretty,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ],
        ),
      ),
    );
    final Widget ghost = Opacity(opacity: 0.35, child: child);
    if (compact) {
      return LongPressDraggable<LabSpecies>(data: s, feedback: feedback, childWhenDragging: ghost, dragAnchorStrategy: pointerDragAnchorStrategy, child: child);
    }
    // seret mendatar ke kanan (ke labu); geser vertikal tetap menggulir daftar
    return Draggable<LabSpecies>(data: s, affinity: Axis.horizontal, feedback: feedback, childWhenDragging: ghost, dragAnchorStrategy: pointerDragAnchorStrategy, child: child);
  }

  /// Zat dijatuhkan ke labu: isi A dulu, lalu B — dan langsung direaksikan seperti menuang sungguhan.
  void _dropOnFlask(LabSpecies s) {
    bool run = false;
    _set(() {
      _dropHover = false;
      if (_a == null) {
        _a = s;
      } else if (s.id == _a!.id) {
        return;
      } else {
        _b = s;
        run = true;
      }
      _resetResult();
    });
    if (run) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _react();
      });
    }
  }

  void _dropOnSlot(bool slotA, LabSpecies s) {
    _set(() {
      if (slotA) {
        if (_b?.id == s.id) _b = _a;
        _a = s;
      } else {
        if (_a == null) {
          _a = s;
        } else if (_a!.id != s.id) {
          _b = s;
        }
      }
      _resetResult();
    });
  }

  // --------------------------------------------------------------------------
  // PANGGUNG TENGAH
  Widget _center(BoardTheme t) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Expanded(child: _stage(t)),
          const SizedBox(height: 10),
          _controls(t),
        ],
      ),
    );
  }

  Widget _stage(BoardTheme t) {
    return DragTarget<LabSpecies>(
      onWillAcceptWithDetails: (d) {
        if (!_dropHover) _set(() => _dropHover = true);
        return true;
      },
      onLeave: (_) => _set(() => _dropHover = false),
      onAcceptWithDetails: (d) => _dropOnFlask(d.data),
      builder: (ctx, cand, rej) => _stageInner(t),
    );
  }

  Widget _stageInner(BoardTheme t) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AnimatedBuilder(
        animation: Listenable.merge([_run, _timeN]),
        builder: (_, __) {
          final double rt = _run.value;
          return Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: _particles
                    ? (_scene != null
                          ? CustomPaint(
                              painter: MoleculeMorphPainter(scene: _scene!, t: _result == null ? 0 : rt, time: _time),
                            )
                          : _stageMessage(t, Icons.bubble_chart_outlined, _a == null ? 'Pilih zat untuk melihat partikelnya' : 'Tampilan partikel tidak tersedia untuk zat campuran ini (mis. reagen uji makanan).'))
                    : CustomPaint(
                        painter: ChemBenchPainter(a: _a, b: _b, cond: _cond, result: _result, t: _result == null ? 0 : rt, time: _time, temperature: _temp, dropHover: _dropHover),
                      ),
              ),
              Positioned(left: 12, top: 12, right: 12, child: _stageBanner(t, rt)),
              if (!_particles && _a != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 10,
                  child: Center(
                    child: _GlassPill(
                      child: Text(
                        '${_b == null ? 'Labu: ${_a!.name}' : 'Labu: ${_a!.pretty}  +  ${_b!.pretty}'}  ·  ${_temp.round()} °C',
                        style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              if (_particles && _scene != null && _result != null && _result!.reacts && rt > 0.95)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 10,
                  child: Center(
                    child: _GlassPill(
                      child: Text(
                        'Atom tidak hilang — hanya ikatannya yang disusun ulang (Hukum Kekekalan Massa)',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _stageMessage(BoardTheme t, IconData icon, String msg) {
    return Container(
      color: const Color(0xFF0F172A),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white38, size: 40),
          const SizedBox(height: 10),
          Text(
            msg,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _stageBanner(BoardTheme t, double rt) {
    String text;
    Color col = Colors.white;
    IconData icon = Icons.info_outline_rounded;
    if (_dropHover) {
      text = _a == null ? 'Lepaskan untuk memasukkan ke labu' : 'Lepaskan untuk menuang & mereaksikan';
      icon = Icons.download_rounded;
      col = const Color(0xFF6EE7B7);
    } else if (_a == null) {
      text = 'Ketuk atau seret zat dari rak ke labu';
    } else if (_result == null) {
      text = _b == null ? 'Pilih/seret Zat B, atau langsung reaksikan (atur suhu, listrik, katalis)' : 'Siap — tekan "Reaksikan"';
    } else if (rt < 0.34) {
      text = _b == null ? 'Memberi perlakuan…' : 'Mencampurkan ${_b!.pretty} ke dalam labu…';
      icon = Icons.water_drop_outlined;
    } else if (rt < 0.9) {
      text = _result!.reacts ? 'Reaksi berlangsung…' : 'Mengamati…';
      icon = Icons.hourglass_top_rounded;
    } else {
      text = _result!.reacts ? 'Terbentuk: ${_result!.products.map((p) => p.pretty).join(' + ')}' : 'TIDAK BEREAKSI';
      col = _result!.reacts ? const Color(0xFF6EE7B7) : const Color(0xFFFCA5A5);
      icon = _result!.reacts ? Icons.check_circle_rounded : Icons.block_rounded;
    }
    return Align(
      alignment: Alignment.topCenter,
      child: _GlassPill(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: col),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: TextStyle(color: col, fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _slotsRow(BoardTheme t) {
    return Row(
      children: [
        Expanded(
          child: _slotTarget(
            true,
            _SlotCard(
              label: 'Zat A',
              species: _a,
              onClear: () => _set(() {
                _a = _b;
                _b = null;
                _resetResult();
              }),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: IconButton(
            tooltip: 'Tukar A ↔ B',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.swap_horiz_rounded, color: t.textSecondary),
            onPressed: _b == null
                ? null
                : () => _set(() {
                    final LabSpecies? x = _a;
                    _a = _b;
                    _b = x;
                    _resetResult();
                  }),
          ),
        ),
        Expanded(
          child: _slotTarget(
            false,
            _SlotCard(
              label: 'Zat B',
              species: _b,
              onClear: () => _set(() {
                _b = null;
                _resetResult();
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _controls(BoardTheme t, {bool withActions = true}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _slotsRow(t),
        const SizedBox(height: 10),
        _temperatureControl(t),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Kondisi:',
              style: TextStyle(color: t.textSecondary, fontSize: 12, fontWeight: FontWeight.w700),
            ),
            for (final LabCondition c in LabCondition.values.where((x) => x != LabCondition.panas))
              ProChip(
                label: c.label,
                icon: _condIcon[c],
                selected: _cond.contains(c),
                color: _condColor[c],
                onTap: () => _set(() {
                  if (!_cond.remove(c)) _cond.add(c);
                  _resetResult();
                }),
              ),
          ],
        ),
        if (withActions) ...[const SizedBox(height: 10), _actions(t)],
      ],
    );
  }

  /// Tombol aksi lab. [bar] = bilah ringkas yang menempel di HP.
  Widget _actions(BoardTheme t, {bool bar = false}) {
    final Widget react = ProButton.filled(
      style: FilledButton.styleFrom(
        padding: EdgeInsets.symmetric(vertical: bar ? 10 : 13, horizontal: 14),
        backgroundColor: const Color(0xFF10B981),
        foregroundColor: Colors.white,
      ),
      onPressed: _a == null ? null : _react,
      icon: const Icon(Icons.play_arrow_rounded),
      label: Text(_result == null ? 'Reaksikan' : 'Ulangi', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      iconOnly: false,
    );
    return Row(
      children: [
        Expanded(
          child: SizedBox(height: bar ? 40 : null, child: react),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: bar ? 40 : null,
          child: ProButton.outlined(
            iconOnly: false,
            style: bar ? OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12)) : null,
            onPressed: () {
              final List<String> ex = ChemLab.showcase[_showcaseIdx % ChemLab.showcase.length];
              _showcaseIdx++;
              _loadShowcase(ex);
            },
            icon: const Icon(Icons.auto_awesome_rounded, size: 17),
            label: Text(bar ? 'Contoh' : 'Contoh reaksi'),
          ),
        ),
        const SizedBox(width: 6),
        const LabSpeedPill(color: Color(0xFF10B981)),
        const SizedBox(width: 6),
        ProButton.outlined(
          iconOnly: true,
          onPressed: () => _set(() {
            _a = null;
            _b = null;
            _cond.clear();
            _resetResult();
          }),
          icon: const Icon(Icons.restart_alt_rounded, size: 18),
          label: const Text('Kosongkan'),
        ),
      ],
    );
  }

  Widget _slotTarget(bool slotA, Widget child) {
    return DragTarget<LabSpecies>(
      onAcceptWithDetails: (d) => _dropOnSlot(slotA, d.data),
      builder: (ctx, cand, rej) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: cand.isNotEmpty ? const [BoxShadow(color: Color(0x8834D399), blurRadius: 12, spreadRadius: 1)] : const [],
        ),
        child: child,
      ),
    );
  }

  // ---------------------------------------------------------------- SUHU
  // slider tidak linear: -40…150 °C halus (bagian kiri), 150…1200 °C (bagian kanan)
  static double _sliderToTemp(double v) => v <= 0.6 ? -40 + v / 0.6 * 190 : 150 + (v - 0.6) / 0.4 * 1050;
  static double _tempToSlider(double t) => t <= 150 ? ((t + 40) / 190 * 0.6).clamp(0.0, 0.6) : (0.6 + (t - 150) / 1050 * 0.4).clamp(0.6, 1.0);

  static Color _tempColor(double t) {
    if (t <= 0) return const Color(0xFF60A5FA);
    if (t < 40) return const Color(0xFF34D399);
    if (t < 100) return const Color(0xFFFBBF24);
    if (t < 480) return const Color(0xFFF97316);
    return Color(LabPhysics.glowColor(t) | 0xFF000000);
  }

  void _setTemp(double v) {
    _set(() {
      _temp = v;
      _resetResult();
    });
  }

  Widget _temperatureControl(BoardTheme t) {
    final Color tc = _tempColor(_temp);
    const List<MapEntry<String, double>> presets = [
      MapEntry('Beku −10', -10),
      MapEntry('Kamar 25', 25),
      MapEntry('Hangat 80', 80),
      MapEntry('Didih 100', 100),
      MapEntry('300', 300),
      MapEntry('600', 600),
      MapEntry('900', 900),
    ];
    Widget nudge(IconData ic, String tip, double d) => SizedBox(
          width: 32,
          height: 32,
          child: IconButton(
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            tooltip: tip,
            onPressed: () => _setTemp((_temp + d).clamp(-40.0, 1200.0)),
            icon: Icon(ic, size: 17, color: t.textSecondary),
          ),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: Color.alphaBlend(tc.withOpacity(0.07), t.surface)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.thermostat_rounded, color: tc, size: 17),
              const SizedBox(width: 6),
              Text(
                '${_temp.round()} °C',
                style: TextStyle(color: t.textPrimary, fontSize: 14, fontWeight: FontWeight.w600, fontFeatures: const [ui.FontFeature.tabularFigures()]),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _tempLabel(_temp),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.textSecondary, fontSize: 11.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              nudge(Icons.remove_rounded, 'Turunkan 5 °C', -5),
              Expanded(
                child: LabTrack(
                  value: _tempToSlider(_temp),
                  min: 0,
                  max: 1,
                  color: tc,
                  label: 'Suhu',
                  valueText: '${_temp.round()} °C',
                  onChanged: (v) {
                    final double raw = _sliderToTemp(v);
                    _setTemp(raw.abs() < 150 ? raw.roundToDouble() : (raw / 10).roundToDouble() * 10);
                  },
                ),
              ),
              nudge(Icons.add_rounded, 'Naikkan 5 °C', 5),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: presets.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) => Center(
                child: ProChip(label: presets[i].key, selected: (_temp - presets[i].value).abs() < 0.5, color: _tempColor(presets[i].value), onTap: () => _setTemp(presets[i].value)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _tempLabel(double t) {
    if (t <= -3) return 'larutan & air membeku';
    if (t <= 0) return 'air membeku (titik beku 0 °C)';
    if (t < 40) return 'suhu ruang';
    if (t < 100) return 'hangat — dipanaskan';
    if (t < 110) return 'air mendidih (titik didih 100 °C)';
    if (t < 480) return 'panas — pembakar Bunsen';
    return 'benda berpijar ${LabPhysics.glowName(t)}';
  }

  static const Map<LabCondition, IconData> _condIcon = {
    LabCondition.panas: Icons.local_fire_department_rounded,
    LabCondition.percikan: Icons.flash_on_rounded,
    LabCondition.cahaya: Icons.wb_sunny_rounded,
    LabCondition.katalis: Icons.speed_rounded,
    LabCondition.listrik: Icons.electric_bolt_rounded,
  };
  static const Map<LabCondition, Color> _condColor = {
    LabCondition.panas: Color(0xFFF97316),
    LabCondition.percikan: Color(0xFF60A5FA),
    LabCondition.cahaya: Color(0xFFEAB308),
    LabCondition.katalis: Color(0xFFA78BFA),
    LabCondition.listrik: Color(0xFF22D3EE),
  };

  // --------------------------------------------------------------------------
  // HASIL
  Widget _resultPanel(BoardTheme t) => ListView(padding: const EdgeInsets.all(14), children: [_resultBody(t)]);

  /// Kartu "Pada suhu ini": wujud & warna tiap zat pada suhu yang diatur.
  Widget _physicsCard(BoardTheme t, {LabResult? r}) {
    final List<Widget> rows = <Widget>[];
    void addRow(String formula, LabPhase ph) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 22,
                height: 22,
                margin: const EdgeInsets.only(top: 1),
                decoration: BoxDecoration(
                  color: Color(ph.color).withOpacity(Color(ph.color).opacity < 0.3 ? 0.35 : 1),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: t.surfaceBorder),
                  boxShadow: ph.glow > 0.05 ? [BoxShadow(color: Color(LabPhysics.glowColor(_temp)).withOpacity(0.8 * ph.glow), blurRadius: 10)] : null,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$formula · ${ph.label}\n',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: t.textPrimary),
                      ),
                      TextSpan(
                        text: ph.note,
                        style: TextStyle(fontSize: 12, height: 1.35, color: t.textSecondary),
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

    for (final LabSpecies? s in [_a, _b]) {
      if (s != null) addRow(s.pretty, LabPhysics.of(s, _temp));
    }
    if (r != null && r.reacts && _run.value > 0.9) {
      for (final LabProduct p in r.products) {
        addRow('${p.pretty} (hasil)', LabPhysics.ofFormula(p.formula, p.state, _temp, baseColor: p.color, aqueous: p.state == 'aq', name: p.name));
      }
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    final Color tc = _tempColor(_temp);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tc.withOpacity(0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tc.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.thermostat_rounded, size: 17, color: tc),
              const SizedBox(width: 6),
              Text(
                'Pada ${_temp.round()} °C',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: tc),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...rows,
          if (r != null && r.reacts)
            Text(
              LabPhysics.rateNote(_temp),
              style: TextStyle(fontSize: 11.5, height: 1.35, fontStyle: FontStyle.italic, color: t.textSecondary),
            ),
        ],
      ),
    );
  }

  Widget _resultBody(BoardTheme t) {
    final LabResult? r = _result;
    if (r != null && _run.value < 0.92) {
      // hasil baru ditampilkan setelah animasi selesai (tidak "membocorkan" jawaban)
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ProSectionHeader('Mengamati percobaan…'),
          AnimatedBuilder(
            animation: _run,
            builder: (_, __) => ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: _run.value, minHeight: 6, color: const Color(0xFF10B981)),
            ),
          ),
          const SizedBox(height: 10),
          Text('Perhatikan labu: warna larutan, gelembung gas, endapan, nyala, dan suhu pada sensor.', style: TextStyle(color: t.textSecondary, fontSize: 12.5, height: 1.4)),
          _physicsCard(t),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(onPressed: () => _set(() => _run.value = 1.0), icon: const Icon(Icons.fast_forward_rounded, size: 18), label: const Text('Lewati animasi')),
          ),
        ],
      );
    }
    if (r == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _physicsCard(t),
          if (_a != null) const SizedBox(height: 12),
          const ProSectionHeader('Hasil Pengamatan', subtitle: 'Muncul setelah zat direaksikan'),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: t.surfaceBorder),
            ),
            child: Text('Lab ini memprediksi reaksi berdasarkan deret keaktifan logam, aturan kelarutan, pembentukan gas/air, serta energi aktivasi. Jika dua zat tidak bereaksi, alasannya dijelaskan.', style: TextStyle(color: t.textSecondary, fontSize: 12.5, height: 1.45)),
          ),
          const SizedBox(height: 14),
          const ProSectionHeader('Coba percobaan ini'),
          for (final List<String> ex in ChemLab.showcase)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _ExampleTile(ex: ex, onTap: () => _loadShowcase(ex)),
            ),
        ],
      );
    }
    final bool ok = r.reacts;
    final Color badge = ok ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: badge.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  ok ? 'Bereaksi' : 'Tidak bereaksi',
                  style: TextStyle(color: badge, fontWeight: FontWeight.w600, fontSize: 11.5),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  r.type,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            r.title,
            style: TextStyle(color: t.textPrimary, fontSize: 18, fontWeight: FontWeight.w600, height: 1.25),
          ),
          const SizedBox(height: 12),
          _EquationBox(equation: r.equation, ok: ok),
          if (ok && r.products.isNotEmpty) ...[
            const SizedBox(height: 12),
            const ProSectionHeader('Zat yang terbentuk'),
            for (final LabProduct p in r.products) _ProductRow(product: p),
          ],
          if (r.netIonic != null) ...[
            const SizedBox(height: 10),
            _InfoBlock(icon: Icons.bolt_rounded, title: 'Persamaan ion bersih', body: r.netIonic!, color: const Color(0xFF38BDF8)),
          ],
          if (r.deltaH.isNotEmpty || r.heat != 0) ...[
            const SizedBox(height: 8),
            _InfoBlock(
              icon: r.heat >= 0 ? Icons.local_fire_department_rounded : Icons.ac_unit_rounded,
              title: r.heat > 0 ? 'Eksoterm (melepas panas)' : (r.heat < 0 ? 'Endoterm (menyerap panas)' : 'Perubahan entalpi'),
              body: r.deltaH.isEmpty ? (r.heat > 0 ? 'Suhu campuran naik.' : 'Perlu energi terus-menerus.') : r.deltaH,
              color: r.heat >= 0 ? const Color(0xFFF97316) : const Color(0xFF38BDF8),
            ),
          ],
          const SizedBox(height: 12),
          const ProSectionHeader('Pengamatan'),
          for (final String o in r.observations)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(Icons.visibility_outlined, size: 15, color: t.accent),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(o, style: TextStyle(color: t.textPrimary, fontSize: 13, height: 1.35)),
                  ),
                ],
              ),
            ),
          if (!r.phBefore.isNaN && !r.phAfter.isNaN && (r.phBefore - r.phAfter).abs() > 0.2)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: _PhBar(before: r.phBefore, after: r.phAfter),
            ),
          _physicsCard(t, r: r),
          const SizedBox(height: 10),
          const ProSectionHeader('Penjelasan'),
          Text(r.explanation, style: TextStyle(color: t.textPrimary, fontSize: 13.5, height: 1.5)),
          if (r.tip != null) ...[
            const SizedBox(height: 10),
            _InfoBlock(icon: Icons.lightbulb_outline_rounded, title: 'Coba ini', body: r.tip!, color: const Color(0xFFEAB308)),
          ],
          if (r.safety.isNotEmpty) ...[
            const SizedBox(height: 8),
            _InfoBlock(icon: Icons.health_and_safety_outlined, title: 'Keselamatan', body: r.safety, color: const Color(0xFFEF4444)),
          ],
          const SizedBox(height: 16),
          const ProSectionHeader('Simpan hasil'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ProButton.filled(onPressed: () => _toBoard(card: true), icon: const Icon(Icons.note_add_outlined, size: 18), label: const Text('Salin kartu reaksi')),
              ProButton.outlined(onPressed: () => _toBoard(image: true), icon: const Icon(Icons.image_outlined, size: 18), label: const Text('Simpan gambar')),
              if (ok && widget.controller.canInsertToBoard && widget.controller.proChem3DKeyFor(r) != null) ProButton.outlined(onPressed: () => _toBoard(model3d: true), icon: const Icon(Icons.view_in_ar_rounded, size: 18), label: const Text('Model 3D produk')),
              ProButton.outlined(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: r.equation));
                  widget.controller.showCustomNotification('Persamaan reaksi disalin.');
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Salin'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _toBoard({bool card = false, bool image = false, bool model3d = false}) async {
    final LabResult? r = _result;
    if (r == null) return;
    final WhiteboardController c = widget.controller;
    if (card) c.proInsertChemLabCard(r, widget.boardSize);
    if (model3d) c.proSpawnChemProduct3D(r, widget.boardSize);
    if (image) {
      final ui.Image img = await _renderSnapshot(r);
      await c.proInsertImage(img, widget.boardSize, displayScale: 0.55, message: 'Gambar percobaan siap disimpan.');
    }
  }

  /// Render keadaan akhir meja lab + judul & persamaan menjadi gambar.
  Future<ui.Image> _renderSnapshot(LabResult r) async {
    const double w = 1280, h = 860, head = 120;
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Canvas c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
    c.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF0B1120));
    c.save();
    c.translate(0, head);
    ChemBenchPainter(a: _a, b: _b, cond: _cond, result: r, t: 1.0, time: 2.4, temperature: _temp).paint(c, const Size(w, h - head));
    c.restore();
    void txt(String s, double x, double y, double size, Color col, {FontWeight wt = FontWeight.w700, double maxW = w - 80}) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(fontSize: size, color: col, fontWeight: wt),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: maxW);
      tp.paint(c, Offset(x, y));
    }

    txt(r.reacts ? 'BEREAKSI · ${r.type.toUpperCase()}' : 'TIDAK BEREAKSI', 40, 18, 18, r.reacts ? const Color(0xFF34D399) : const Color(0xFFF87171), wt: FontWeight.w700);
    txt(r.title, 40, 42, 28, Colors.white, wt: FontWeight.w600);
    txt('${r.equation}   ·   ${_temp.round()} °C', 40, 80, 24, const Color(0xFFBAE6FD));
    return rec.endRecording().toImage(w.toInt(), h.toInt());
  }
}

// ============================================================================
// KOMPONEN
// ============================================================================
class _Segmented extends StatelessWidget {
  final List<String> items;
  final List<IconData> icons;
  final int index;
  final ValueChanged<int> onChanged;
  const _Segmented({required this.items, required this.icons, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final bool compact = ProTokens.compact(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: t.isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.045)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < items.length; i++)
            Tooltip(
              message: items[i],
              child: Material(
                color: i == index ? t.accent.withOpacity(0.18) : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => onChanged(i),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: compact ? 9 : 12, vertical: 7),
                    child: Row(
                      children: [
                        Icon(icons[i], size: 16, color: i == index ? t.accent : t.textSecondary),
                        if (!compact) ...[
                          const SizedBox(width: 6),
                          Text(
                            items[i],
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: i == index ? t.accent : t.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  final Widget child;
  const _GlassPill({required this.child});
  @override
  Widget build(BuildContext context) {
    // tanpa BackdropFilter: blur latar di dalam dialog bisa membuat panggung kosong/berkedip di web
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withOpacity(0.82),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
      ),
      child: child,
    );
  }
}

class _SpeciesSwatch extends StatelessWidget {
  final LabSpecies species;
  final double size;
  const _SpeciesSwatch({required this.species, this.size = 28});
  @override
  Widget build(BuildContext context) {
    final Color c = Color(species.color);
    IconData icon = Icons.circle;
    if (species.state == 'g') icon = Icons.cloud_outlined;
    if (species.state == 'aq' || species.state == 'l') icon = Icons.water_drop_rounded;
    if (species.state == 's') icon = species.kind == 'metal' ? Icons.hexagon_rounded : Icons.grain_rounded;
    final Color iconColor = c.opacity < 0.3 ? const Color(0xFF7DD3FC) : (c.computeLuminance() > 0.8 ? const Color(0xFFCBD5E1) : c.withOpacity(1));
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: iconColor.withOpacity(0.14), borderRadius: BorderRadius.circular(size * 0.3)),
      child: Icon(icon, size: size * 0.6, color: iconColor),
    );
  }
}

class _SlotTag extends StatelessWidget {
  final String s;
  const _SlotTag(this.s);
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: ProTokens.t.accent, borderRadius: BorderRadius.circular(8)),
      child: Text(
        s,
        style: TextStyle(color: ProTokens.t.isDark ? const Color(0xFF0B1220) : Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _SlotCard extends StatelessWidget {
  final String label;
  final LabSpecies? species;
  final VoidCallback onClear;
  const _SlotCard({required this.label, required this.species, required this.onClear});
  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final LabSpecies? s = species;
    return Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: s == null ? t.surfaceBorder : t.accent.withOpacity(0.55), width: s == null ? 1 : 1.4),
        color: s == null ? Colors.transparent : t.accent.withOpacity(0.06),
      ),
      child: Row(
        children: [
          if (s != null) _SpeciesSwatch(species: s, size: 32) else Icon(Icons.add_circle_outline_rounded, color: t.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: t.textSecondary),
                ),
                Text(
                  s == null ? 'Kosong' : '${s.pretty} · ${s.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: s == null ? t.textSecondary : t.textPrimary),
                ),
              ],
            ),
          ),
          if (s != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Kosongkan',
              onPressed: onClear,
              icon: Icon(Icons.close_rounded, size: 18, color: t.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _EquationBox extends StatelessWidget {
  final String equation;
  final bool ok;
  const _EquationBox({required this.equation, required this.ok});
  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: t.isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
        border: Border.all(color: (ok ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withOpacity(0.35)),
      ),
      child: SelectableText(
        equation,
        style: TextStyle(fontSize: 17, height: 1.4, fontWeight: FontWeight.w700, color: t.textPrimary, fontFeatures: const [ui.FontFeature.tabularFigures()]),
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  final LabProduct product;
  const _ProductRow({required this.product});
  static const Map<String, String> _stateName = {'s': 'padatan / endapan', 'l': 'cairan', 'g': 'gas', 'aq': 'larutan'};
  static const Map<String, IconData> _stateIcon = {'s': Icons.grain_rounded, 'l': Icons.water_drop_rounded, 'g': Icons.cloud_outlined, 'aq': Icons.opacity_rounded};
  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final Color c = Color(product.color);
    final Color shown = c.opacity < 0.3 ? t.accent : c.withOpacity(1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: shown.withOpacity(0.16), borderRadius: BorderRadius.circular(8)),
            child: Icon(_stateIcon[product.state] ?? Icons.circle, size: 17, color: shown),
          ),
          const SizedBox(width: 10),
          Text(
            product.pretty,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: t.textPrimary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text('${product.name} · ${_stateName[product.state] ?? product.state}', maxLines: 2, style: TextStyle(fontSize: 12, color: t.textSecondary)),
          ),
        ],
      ),
    );
  }
}

class _InfoBlock extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final Color color;
  const _InfoBlock({required this.icon, required this.title, required this.body, required this.color});
  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: color),
                ),
                const SizedBox(height: 3),
                Text(body, style: TextStyle(fontSize: 12.8, height: 1.42, color: t.textPrimary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhBar extends StatelessWidget {
  final double before;
  final double after;
  const _PhBar({required this.before, required this.after});
  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return LayoutBuilder(
      builder: (ctx, cons) {
        final double w = cons.maxWidth;
        double xOf(double ph) => (ph.clamp(0, 14) / 14) * (w - 12) + 6;
        return SizedBox(
          height: 46,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 16,
                height: 10,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    gradient: const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFFF97316), Color(0xFFFACC15), Color(0xFF22C55E), Color(0xFF14B8A6), Color(0xFF2563EB), Color(0xFF7C3AED)]),
                  ),
                ),
              ),
              Positioned(left: xOf(before) - 6, top: 10, child: _marker(Colors.white54)),
              Positioned(left: xOf(after) - 6, top: 10, child: _marker(Colors.white)),
              Positioned(
                left: 0,
                top: 30,
                child: Text(
                  'pH ${before.toStringAsFixed(1)} → ${after.toStringAsFixed(1)}  (${after < 7 ? 'asam' : (after > 7 ? 'basa' : 'netral')})',
                  style: TextStyle(fontSize: 11.5, color: t.textSecondary, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _marker(Color c) => Container(
    width: 12,
    height: 22,
    decoration: BoxDecoration(
      color: c,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: Colors.black54),
    ),
  );
}

class _ExampleTile extends StatelessWidget {
  final List<String> ex;
  final VoidCallback onTap;
  const _ExampleTile({required this.ex, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final LabSpecies? a = LabShelf.find(ex[0]);
    final LabSpecies? b = ex[1].isEmpty ? null : LabShelf.find(ex[1]);
    final String setup = ChemLab.describeSetup(ex[2]);
    final String label = '${a?.pretty ?? ex[0]}${b != null ? ' + ${b.pretty}' : ''}';
    return Material(
      color: t.isDark ? Colors.white.withOpacity(0.03) : Colors.black.withOpacity(0.03),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Icon(Icons.science_outlined, size: 16, color: t.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: t.textPrimary),
                ),
              ),
              if (setup.isNotEmpty) Text(setup, style: TextStyle(fontSize: 11, color: t.textSecondary)),
              const SizedBox(width: 6),
              Icon(Icons.play_circle_outline_rounded, size: 18, color: t.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
