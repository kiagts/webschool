// ============================================================================
// LAB SEJARAH (engine "history_globe")
// Globe 3D mandiri: permukaan Bumi per zaman (benua bergeser, lautan magma,
// bola salju, zaman es) dari Dynamic3DLoader + batas & nama wilayah per tahun
// dari ProGlobeOverlay (kode papan tulis). Peta dunia dibaca dari
// Firebase Storage lab_assets/sejarah/ (lihat lab_assets.dart).
// Materi tambahan guru: history_event (penanda peristiwa) & territory (GeoJSON).
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_notify.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import '../engine_api.dart';
import '../games/edu_games_engine.dart';
import '../games/game_kit.dart';
import 'lab_assets.dart';
import 'lab_catalog.dart';
import 'history_topics.dart';
import 'lab_home.dart';
import 'wb/models/object_3d_models.dart';
import 'wb/modules/whiteboard/controllers/whiteboard_controller.dart';
import 'wb/modules/whiteboard/widgets/pro_globe_overlay.dart';
import 'wb/utils/geo/earth_timeline.dart';
import 'wb/theme/board_theme.dart';
import 'wb/utils/geo/geo_data.dart';

class HistoryLabEngine extends StatelessWidget {
  final AddonEngineContext ctx;
  const HistoryLabEngine({super.key, required this.ctx});

  static const LabSpec spec = LabSpec(
    engine: 'history_globe',
    title: 'Lab Sejarah',
    subtitle: 'Globe 3D: geser waktu dari Bumi lahir hingga kini — benua, zaman es, dan wilayah ±45 kerajaan',
    icon: Icons.public_rounded,
    color: Color(0xFFD97706),
    categoryColors: {
      'Sejarah Bumi': Color(0xFFEA580C),
      'Prasejarah': Color(0xFF0EA5E9),
      'Dunia Kuno': Color(0xFFCA8A04),
      'Nusantara': Color(0xFF16A34A),
      'Kolonial': Color(0xFF9333EA),
      'Indonesia Modern': Color(0xFFDC2626),
      'Peta': Color(0xFF0F766E),
    },
    categoryIcons: {
      'Sejarah Bumi': Icons.volcano_rounded,
      'Prasejarah': Icons.ac_unit_rounded,
      'Dunia Kuno': Icons.account_balance_rounded,
      'Nusantara': Icons.sailing_rounded,
      'Kolonial': Icons.flag_rounded,
      'Indonesia Modern': Icons.emoji_flags_rounded,
      'Peta': Icons.map_rounded,
    },
  );

  /// Tahun awal untuk tiap materi bawaan (urutan sama dengan EarthTimeline.eras).
  static double yearFor(String id) {
    if (id == 'wilayah') return 1350;
    final List<LabItem> items = LabCatalog.of('history_globe').where((i) => i.id != 'wilayah').toList();
    final int i = items.indexWhere((x) => x.id == id);
    if (i < 0 || i >= EarthTimeline.eras.length) return 2025;
    final EraInfo e = EarthTimeline.eras[i];
    if (e.from < -2.6e6) return -math.exp((math.log(-e.from) + math.log(-e.to)) / 2); // tengah skala log
    return (e.from + e.to) / 2;
  }

  /// Tahun awal: peristiwa pertama di konten topik; kalau tidak ada, tengah zamannya.
  static double _startYear(String id) {
    final HTopic? t = HistoryTopics.of(id);
    if (t != null && t.events.isNotEmpty && id != 'wilayah') return t.events.first.year;
    return yearFor(id);
  }

  Future<void> _openQuiz(BuildContext context, Map<String, dynamic> m) async {
    final GameDef? d = EduGames.of('quiz');
    if (d == null || GameQuestion.list(m['quiz']).isEmpty) return;
    await GamePlayPage.open(context, def: d, data: {'title': 'Kuis: ${gStr(m['title'])}', 'questions': m['quiz']}, pack: ctx.pack, onOutcome: (o) => ctx.onScore('${gStr(m['id'])}:quiz', o.score, o.total));
  }

  @override
  Widget build(BuildContext context) => LabHome(
        ctx: ctx,
        spec: spec,
        open: (c, wb, i) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => LabSoftTheme(color: spec.color, child: HistoryGlobePage(pack: ctx, initialYear: _startYear(i.id), showTerritories: i.id == 'wilayah', title: i.title, topicId: i.id)))),
        openCustom: (c, wb, m) async {
          final String type = gStr(m['type']);
          if (type == 'history_event') {
            await Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => LabSoftTheme(color: spec.color, child: HistoryGlobePage(pack: ctx, initialYear: gDouble(m['year'], 2025), event: m, title: gStr(m['title']), onQuiz: () => _openQuiz(c, m)))));
            return true;
          }
          if (type == 'territory') {
            final List<Map<String, dynamic>> k = gMaps(m['keyframes']);
            await Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => LabSoftTheme(color: spec.color, child: HistoryGlobePage(pack: ctx, initialYear: k.isEmpty ? 2025 : gDouble(k.first['year'], 2025), territory: m, title: gStr(m['title'])))));
            return true;
          }
          return false;
        },
      );
}

// ============================================================================
// PENAMPIL GLOBE
// ============================================================================
class HistoryGlobePage extends StatefulWidget {
  final AddonEngineContext pack;
  final double initialYear;
  final bool showTerritories;
  final String title;
  final String? topicId;
  final Map<String, dynamic>? event, territory;
  final VoidCallback? onQuiz;
  const HistoryGlobePage({super.key, required this.pack, required this.initialYear, this.showTerritories = false, this.title = 'Lab Sejarah', this.topicId, this.event, this.territory, this.onQuiz});

  @override
  State<HistoryGlobePage> createState() => _HistoryGlobePageState();
}

/// Tanpa setState:
///  • waktu (slider/putar) → [_pN]; hanya kontrol & panel info yang mendengarkan
///  • rotasi/zoom globe → [_repaint]; hanya kanvas yang digambar ulang
///  • sakelar kecil (label, status peta) → [mutate]
class _HistoryGlobePageState extends State<HistoryGlobePage> with SingleTickerProviderStateMixin, ReactiveState<HistoryGlobePage> {
  late final ValueNotifier<double> _pN = ValueNotifier<double>(EarthTimeline.progressOf(widget.initialYear));
  double get _p => _pN.value;
  late final Object3DElement earth = Dynamic3DLoader.createEarthHistoryGlobeModel(initialTimeline: _p);
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  final ValueNotifier<bool> _playing = ValueNotifier<bool>(false);
  final SmartStickyController _sticky = SmartStickyController();
  bool _wide = false;
  double _yaw = -118 * math.pi / 180, _pitch = 2 * math.pi / 180, _zoom = 1;
  double _baseZoom = 1;
  bool _labels = true, _loadingMap = true, _mapMissing = false;
  Timer? _play;
  late final AnimationController _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  double _fy0 = 0, _fp0 = 0, _fy1 = 0, _fp1 = 0;
  List<GeoFeature> _terr = const <GeoFeature>[];
  int _terrYear = -99999;

  HTopic? get topic => widget.topicId == null ? null : HistoryTopics.of(widget.topicId!);
  double get year => EarthTimeline.yearOf(_p);
  Color get accent => HistoryLabEngine.spec.color;

  @override
  void initState() {
    super.initState();
    LabAssets.install();
    ProGlobeOverlay.onNeedsRepaint = _bump;
    Dynamic3DLoader.onEarthSurfaceChanged = _bump;
    EarthTextureService.instance.addListener(_onTexture);
    _fly.addListener(() {
      final double t = Curves.easeInOutCubic.transform(_fly.value);
      _yaw = _fy0 + (_fy1 - _fy0) * t;
      _pitch = _fp0 + (_fp1 - _fp0) * t;
      _bump();
    });
    final Map<String, dynamic>? ev = widget.event;
    if (ev != null && ev['location'] is Map) {
      final Map loc = ev['location'] as Map;
      _yaw = -gDouble(loc['lng'] ?? loc['lon'], 118) * math.pi / 180;
      _pitch = -gDouble(loc['lat'], 0) * math.pi / 180;
    } else {
      // arahkan globe ke peristiwa pertama yang punya lokasi
      HEv? first;
      for (final HEv e in topic?.events ?? const <HEv>[]) {
        if (e.hasPlace) {
          first = e;
          break;
        }
      }
      if (first != null) {
        _yaw = -first.lon! * math.pi / 180;
        _pitch = (-first.lat! * math.pi / 180).clamp(-1.3, 1.3);
      }
    }
    _loadMap();
    _syncTerritory();
  }

  @override
  void dispose() {
    _play?.cancel();
    _fly.dispose();
    EarthTextureService.instance.removeListener(_onTexture);
    if (ProGlobeOverlay.onNeedsRepaint == _bump) ProGlobeOverlay.onNeedsRepaint = null;
    if (Dynamic3DLoader.onEarthSurfaceChanged == _bump) Dynamic3DLoader.onEarthSurfaceChanged = null;
    _repaint.dispose();
    _pN.dispose();
    _tab.dispose();
    _playing.dispose();
    _sticky.dispose();
    super.dispose();
  }

  void _bump() {
    if (mounted) _repaint.value++;
  }

  void _onTexture() {
    final SubComponent3D? s = earth.getComponentById('earth_surface');
    if (s != null && !EarthTimeline.lookOf(year).procedural) Dynamic3DLoader.attachEarthTextureIfReady(s);
    _bump();
  }

  Future<void> _loadMap() async {
    final GeoDataset? ds = await GeoRepository.instance.load(GeoAssets.worldCountries);
    if (!mounted) return;
    mutate(() {
      _loadingMap = false;
      _mapMissing = ds == null;
    });
    unawaited(EarthTextureService.instance.ensureLoaded());
    _bump();
  }

  /// Muat GeoJSON keyframe wilayah guru yang paling dekat (≤ tahun sekarang).
  Future<void> _syncTerritory() async {
    final Map<String, dynamic>? t = widget.territory;
    if (t == null) return;
    final List<Map<String, dynamic>> ks = gMaps(t['keyframes'])..sort((a, b) => gDouble(a['year'], 0).compareTo(gDouble(b['year'], 0)));
    Map<String, dynamic>? pick;
    for (final Map<String, dynamic> k in ks) {
      if (gDouble(k['year'], 0) <= year) pick = k;
    }
    pick ??= ks.isEmpty ? null : ks.first;
    if (pick == null) return;
    final int y = gInt(pick['year'], 0);
    if (y == _terrYear) return;
    _terrYear = y;
    final String src = gStr(pick['geojson']);
    String? text;
    final Uint8List? b = widget.pack.pack.asset(src);
    if (b != null) {
      text = utf8.decode(b, allowMalformed: true);
    } else {
      final String? url = src.startsWith('http') ? src : widget.pack.pack.assetUrl(src);
      if (url != null) {
        try {
          final ByteData d = await NetworkAssetBundle(Uri.parse(url)).load(url);
          text = utf8.decode(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes), allowMalformed: true);
        } catch (_) {}
      }
    }
    if (text == null || !mounted) return;
    _terr = parseGeoJsonFeatures(text);
    _bump();
  }

  void _setProgress(double p) {
    _pN.value = p.clamp(0.0, 1.0);
    Dynamic3DLoader.applyEarthHistoryTimeline(earth, _p);
    if (widget.territory != null) _syncTerritory();
    _bump();
  }

  void _setYear(double y) => _setProgress(EarthTimeline.progressOf(y));

  void _togglePlay() {
    if (_play != null) {
      _play!.cancel();
      _play = null;
      _playing.value = false;
      return;
    }
    if (_p >= 0.999) _setProgress(0);
    _playing.value = true;
    _play = Timer.periodic(const Duration(milliseconds: 60), (_) {
      if (_p >= 1) {
        _play?.cancel();
        _play = null;
        _playing.value = false;
        return;
      }
      _setProgress(_p + 0.0016);
    });
  }

  void flyTo(double lat, double lon) {
    _fy0 = _yaw;
    _fp0 = _pitch;
    double target = -lon * math.pi / 180;
    while (target - _yaw > math.pi) {
      target -= 2 * math.pi;
    }
    while (target - _yaw < -math.pi) {
      target += 2 * math.pi;
    }
    _fy1 = target;
    _fp1 = (-lat * math.pi / 180).clamp(-1.3, 1.3);
    _fly.forward(from: 0);
  }

  void _zoomBy(double k) {
    _zoom = (_zoom * k).clamp(0.6, 4.0);
    _bump();
  }

  void _goEvent(HEv e) {
    _setYear(e.year);
    if (e.hasPlace) {
      if (!_wide) _sticky.show(); // tampilkan globe sebentar untuk melihat lokasinya
      flyTo(e.lat!, e.lon!);
    }
  }

  Future<void> _openTopicQuiz() async {
    final HTopic? t = topic;
    final GameDef? d = EduGames.of('quiz');
    if (t == null || d == null || t.quiz.isEmpty) return;
    await GamePlayPage.open(
      context,
      def: d,
      data: {'title': 'Kuis: ${widget.title}', 'questions': [for (final HQ q in t.quiz) q.toJson()]},
      pack: widget.pack.pack,
      onOutcome: (o) => widget.pack.onScore('${widget.topicId}:quiz', o.score, o.total),
    );
  }

  // ======================================================================= build
  @override
  Widget build(BuildContext context) => reactive(_build);

  Widget _build(BuildContext context) {
    LabSoft.sync(context);
    final Size sz = MediaQuery.of(context).size;
    final bool wide = sz.width >= 900;
    _wide = wide;
    final Widget globe = _globeCard();
    final Widget controls = _controls();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        actions: [
          if (!wide)
            ValueListenableBuilder<double>(
              valueListenable: _sticky.collapse,
              builder: (_, v, __) => IconButton(
                tooltip: v > 0.5 ? 'Lihat globe' : 'Fokus baca',
                icon: Icon(v > 0.5 ? Icons.public_rounded : Icons.chrome_reader_mode_outlined, size: 20),
                onPressed: _sticky.toggle,
              ),
            ),
          IconButton(
            tooltip: _labels ? 'Sembunyikan nama wilayah' : 'Tampilkan nama wilayah',
            icon: Icon(_labels ? Icons.label_rounded : Icons.label_off_rounded, size: 20),
            onPressed: () {
              mutate(() => _labels = !_labels);
              _bump();
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(children: [
        if (_loadingMap || _mapMissing) _mapBanner(),
        Expanded(
          child: wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: Column(children: [Expanded(child: globe), controls])),
                  SizedBox(width: 390, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_tabsBar(), Expanded(child: _tabBody())])),
                ])
              // HP: globe sembunyi saat membaca; slider & tab selalu menempel
              : SmartStickyLayout(
                  controller: _sticky,
                  visual: globe,
                  visualMax: math.min(380.0, sz.height * 0.40),
                  visualMin: 0,
                  sticky: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [controls, _tabsBar()]),
                  body: _tabBody(),
                ),
        ),
      ]),
    );
  }

  Widget _mapBanner() => ValueListenableBuilder<Map<String, double>>(
        valueListenable: LabAssets.progress,
        builder: (_, pr, __) {
          final double? v = pr['sejarah/world_countries.geojson'];
          final Color c = _mapMissing ? const Color(0xFFF59E0B) : const Color(0xFF3B82F6);
          return Container(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: c.withOpacity(0.10), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              if (_loadingMap) SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: c)) else Icon(Icons.map_outlined, color: c, size: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _loadingMap ? 'Menyiapkan peta dunia${v != null && v >= 0 ? ' ${(v * 100).round()}%' : '…'}' : 'Peta wilayah belum tersedia — zaman geologi tetap bisa dijelajahi.',
                  style: TextStyle(fontSize: 11.5, color: LabSoft.ink(c)),
                ),
              ),
            ]),
          );
        },
      );

  // ---------------------------------------------------------------- globe (latar antariksa)
  Widget _globeCard() {
    Widget zb(IconData ic, String tip, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Tooltip(
            message: tip,
            child: Material(
              color: Colors.white.withOpacity(0.12),
              shape: const CircleBorder(),
              child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Padding(padding: const EdgeInsets.all(7), child: Icon(ic, size: 18, color: Colors.white))),
            ),
          ),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: const Color(0xFF050816), borderRadius: BorderRadius.circular(16)),
      child: Stack(fit: StackFit.expand, children: [
        LayoutBuilder(builder: (context, c) {
          return GestureDetector(
            onScaleStart: (_) {
              _fly.stop();
              _baseZoom = _zoom;
            },
            onScaleUpdate: (d) {
              _yaw += d.focalPointDelta.dx * 0.006 / _zoom;
              _pitch = (_pitch - d.focalPointDelta.dy * 0.006 / _zoom).clamp(-1.35, 1.35);
              if (d.pointerCount > 1) _zoom = (_baseZoom * d.scale).clamp(0.6, 4.0);
              _bump();
            },
            child: RepaintBoundary(child: CustomPaint(size: Size(c.maxWidth, c.maxHeight), painter: _GlobePainter(this, _repaint))),
          );
        }),
        Positioned(
          right: 8,
          bottom: 8,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            zb(Icons.add_rounded, 'Perbesar', () => _zoomBy(1.25)),
            zb(Icons.remove_rounded, 'Perkecil', () => _zoomBy(1 / 1.25)),
          ]),
        ),
        // tahun mengambang di pojok globe
        Positioned(
          left: 10,
          top: 10,
          child: ValueListenableBuilder<double>(
            valueListenable: _pN,
            builder: (_, __, ___) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: Colors.black.withOpacity(0.45), borderRadius: BorderRadius.circular(20)),
              child: Text(EarthTimeline.formatYear(year), style: const TextStyle(color: Color(0xFFFCD34D), fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      ]),
    );
  }

  // ---------------------------------------------------------------- kontrol waktu
  Widget _controls() {
    final Color c = accent;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: LabSoft.card(c, radius: 14),
      child: ValueListenableBuilder<double>(
        valueListenable: _pN,
        builder: (context, p, _) {
          final EraInfo era = EarthTimeline.eraOf(year);
          return Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              ValueListenableBuilder<bool>(
                valueListenable: _playing,
                builder: (_, on, __) => Tooltip(
                  message: on ? 'Jeda' : 'Putar perjalanan waktu',
                  child: Material(
                    color: c,
                    shape: const CircleBorder(),
                    child: InkWell(customBorder: const CircleBorder(), onTap: _togglePlay, child: Padding(padding: const EdgeInsets.all(8), child: Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 22))),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(EarthTimeline.formatYear(year), style: TextStyle(color: LabSoft.ink(c), fontWeight: FontWeight.w600, fontSize: 14)),
                  Text(era.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: LabSoft.sub, fontSize: 11)),
                ]),
              ),
            ]),
            Row(children: [
              Expanded(child: Slider(value: p, onChanged: _setProgress)),
              if (!_wide)
                ValueListenableBuilder<double>(
                  valueListenable: _sticky.collapse,
                  builder: (_, v, __) => AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: v > 0.5
                        ? Tooltip(
                            key: const ValueKey('g'),
                            message: 'Lihat globe',
                            child: Material(
                              color: const Color(0xFF050816),
                              shape: const CircleBorder(),
                              child: InkWell(customBorder: const CircleBorder(), onTap: _sticky.show, child: const Padding(padding: EdgeInsets.all(7), child: Icon(Icons.public_rounded, size: 18, color: Color(0xFF7DD3FC)))),
                            ),
                          )
                        : const SizedBox.shrink(key: ValueKey('n')),
                  ),
                ),
            ]),
            // chip zaman hanya saat globe terlihat (HP), agar area baca lebih lega
            ValueListenableBuilder<double>(
              valueListenable: _sticky.collapse,
              child: SizedBox(
              height: 32,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final List<Object> pr in EarthTimeline.presets)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _presetChip(pr[0] as String, Color(pr[2] as int), () => _setYear((pr[1] as num).toDouble())),
                  ),
              ]),
            ),
              builder: (_, v, child) => AnimatedSize(
                duration: const Duration(milliseconds: 200),
                child: !_wide && v > 0.5 ? const SizedBox(width: double.infinity) : child,
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _presetChip(String label, Color c, VoidCallback onTap) => Material(
        color: LabSoft.surface,
        shape: StadiumBorder(side: BorderSide(color: LabSoft.line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: LabSoft.ink(c))),
            ]),
          ),
        ),
      );

  // ---------------------------------------------------------------- panel info bertab
  List<(String, IconData)> get _tabs {
    final HTopic? t = topic;
    return [
      ('Cerita', Icons.auto_stories_rounded),
      if (t != null && t.figures.isNotEmpty) ('Tokoh', Icons.person_rounded),
      ('Wilayah', Icons.public_rounded),
      if ((t != null && t.quiz.isNotEmpty) || (widget.onQuiz != null && GameQuestion.list(widget.event?['quiz']).isNotEmpty)) ('Kuis', Icons.quiz_rounded),
    ];
  }

  Widget _tabsBar() {
    final List<(String, IconData)> tabs = _tabs;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
      child: ValueListenableBuilder<int>(
        valueListenable: _tab,
        builder: (_, i, __) => Container(
          height: 40,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: LabSoft.dark ? const Color(0xFF1C2030) : const Color(0xFFF1F3F7), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            for (int k = 0; k < tabs.length; k++)
              Expanded(
                child: GestureDetector(
                  onTap: () => _tab.value = k,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: k == i ? LabSoft.surface : Colors.transparent, borderRadius: BorderRadius.circular(9), border: k == i ? Border.all(color: LabSoft.line) : null),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(tabs[k].$2, size: 14, color: k == i ? accent : LabSoft.sub),
                      const SizedBox(width: 4),
                      Flexible(child: Text(tabs[k].$1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: k == i ? FontWeight.w600 : FontWeight.w400, color: k == i ? LabSoft.ink(accent) : LabSoft.sub))),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _tabBody() {
    final List<(String, IconData)> tabs = _tabs;
    final HTopic? t = topic;
    return ValueListenableBuilder<int>(
      valueListenable: _tab,
      builder: (_, i, __) {
        final String id = tabs[i.clamp(0, tabs.length - 1)].$1;
        return switch (id) {
          'Tokoh' => _figuresTab(t!),
          'Wilayah' => ValueListenableBuilder<double>(valueListenable: _pN, builder: (_, __, ___) => _regionsTab()),
          'Kuis' => _quizTab(t),
          _ => ValueListenableBuilder<double>(valueListenable: _pN, builder: (_, __, ___) => _storyTab(t)),
        };
      },
    );
  }

  Widget _card({required List<Widget> children, Color? tint}) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: LabSoft.card(tint ?? accent, tint: tint == null ? 0 : 0.06, radius: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  Widget _label(String t, IconData ic, Color c) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [Icon(ic, size: 14, color: c), const SizedBox(width: 6), Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: LabSoft.ink(c)))]),
      );

  Widget _storyTab(HTopic? t) {
    final EraInfo era = EarthTimeline.eraOf(year);
    final Map<String, dynamic>? ev = widget.event;
    // peristiwa "saat ini" = peristiwa terakhir yang tahunnya ≤ tahun slider
    int cur = -1;
    if (t != null) {
      for (int i = 0; i < t.events.length; i++) {
        if (t.events[i].year <= year + 0.5) cur = i;
      }
    }
    return ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 24), children: [
      if (ev != null)
        _card(children: [
          Text(gStr(ev['title']), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text([if (gStr(ev['date']).isNotEmpty) gStr(ev['date']) else EarthTimeline.formatYear(gDouble(ev['year'], 0)), if (ev['location'] is Map) gStr((ev['location'] as Map)['name'])].where((e) => e.isNotEmpty).join(' · '), style: TextStyle(fontSize: 11.5, color: LabSoft.ink(accent), fontWeight: FontWeight.w500)),
          if (gStr(ev['image']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: GameMedia(gStr(ev['image']), widget.pack.pack, height: 140, fit: BoxFit.cover, radius: BorderRadius.circular(10))),
          const SizedBox(height: 8),
          Text(gStr(ev['description']), style: const TextStyle(fontSize: 12.5, height: 1.55)),
        ]),
      if (t != null) ...[
        _card(children: [
          _label('Ringkasan', Icons.menu_book_rounded, accent),
          Text(t.summary, style: const TextStyle(fontSize: 12.5, height: 1.6)),
          if (t.why.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFF10B981).withOpacity(0.08), borderRadius: BorderRadius.circular(10)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.lightbulb_outline_rounded, size: 15, color: Color(0xFF10B981)),
                const SizedBox(width: 8),
                Expanded(child: Text(t.why, style: TextStyle(fontSize: 12, height: 1.5, color: LabSoft.ink(const Color(0xFF10B981))))),
              ]),
            ),
          ],
        ]),
        if (t.events.isNotEmpty)
          _card(children: [
            _label('Linimasa — ketuk untuk menuju', Icons.timeline_rounded, accent),
            for (int i = 0; i < t.events.length; i++) _eventRow(t.events[i], i == cur, i == t.events.length - 1),
          ]),
      ],
      _card(children: [
        _label('Zaman pada ${EarthTimeline.formatYear(year)}', Icons.history_edu_rounded, const Color(0xFF6366F1)),
        Text(era.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(era.summary, style: TextStyle(fontSize: 12, height: 1.55, color: LabSoft.sub)),
        if (era.extra.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('• ${era.extra}', style: TextStyle(fontSize: 12, color: LabSoft.ink(const Color(0xFF6366F1))))),
      ]),
    ]);
  }

  Widget _eventRow(HEv e, bool current, bool last) {
    final Color c = accent;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _goEvent(e),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 22,
            child: Column(children: [
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: current ? 14 : 10,
                height: current ? 14 : 10,
                decoration: BoxDecoration(color: current ? c : LabSoft.surface, shape: BoxShape.circle, border: Border.all(color: c, width: 2)),
              ),
              if (!last) Expanded(child: Container(width: 2, color: c.withOpacity(0.18))),
            ]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(e.when, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: LabSoft.ink(c)))),
                  if (e.hasPlace) ...[const SizedBox(width: 6), Icon(Icons.place_rounded, size: 12, color: LabSoft.sub)],
                ]),
                const SizedBox(height: 1),
                Text(e.title, style: TextStyle(fontSize: 13, fontWeight: current ? FontWeight.w600 : FontWeight.w500)),
                const SizedBox(height: 2),
                Text(e.desc, style: TextStyle(fontSize: 11.5, height: 1.45, color: LabSoft.sub)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _figuresTab(HTopic t) => ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 24), children: [
        for (final String f in t.figures)
          Builder(builder: (_) {
            final List<String> p = f.split(' — ');
            final String name = p.first;
            final String role = p.length > 1 ? p.sublist(1).join(' — ') : '';
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: LabSoft.card(accent, radius: 14),
              child: Row(children: [
                CircleAvatar(radius: 18, backgroundColor: accent.withOpacity(0.14), child: Text(name.characters.first.toUpperCase(), style: TextStyle(fontWeight: FontWeight.w600, color: LabSoft.ink(accent)))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    if (role.isNotEmpty) Text(role, style: TextStyle(fontSize: 11.5, height: 1.4, color: LabSoft.sub)),
                  ]),
                ),
              ]),
            );
          }),
      ]);

  Widget _regionsTab() {
    final List<Map<String, dynamic>> active = year >= -3200 ? EarthTimeline.activeAt(year) : const <Map<String, dynamic>>[];
    return ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 24), children: [
      if (active.isEmpty)
        _card(children: [
          _label('Belum ada kerajaan', Icons.info_outline_rounded, LabSoft.sub),
          Text('Geser waktu ke 3000 SM atau sesudahnya untuk melihat kerajaan dan negara di peta.', style: TextStyle(fontSize: 12, height: 1.5, color: LabSoft.sub)),
        ])
      else
        _card(children: [
          _label('${active.length} kerajaan & negara pada ${EarthTimeline.formatYear(year)}', Icons.flag_rounded, accent),
          for (final Map<String, dynamic> e in active)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                if (!_wide) _sticky.show();
                flyTo((e['centerLat'] as num).toDouble(), (e['centerLon'] as num).toDouble());
                AddonDialog.show<void>(context, title: gStr(e['name']), message: '${gStr(e['period'])}\n\n${gStr(e['desc'])}', icon: Icons.flag_rounded, color: e['color'] as Color);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  Container(width: 9, height: 9, decoration: BoxDecoration(color: e['color'] as Color, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(gStr(e['name']), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500))),
                  Text(gStr(e['period']), style: TextStyle(fontSize: 10.5, color: LabSoft.sub)),
                ]),
              ),
            ),
        ]),
      if (widget.showTerritories)
        _card(children: [
          _label('Semua wilayah di lab ini', Icons.travel_explore_rounded, accent),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final HistEntity h in EarthTimeline.entities)
              _presetChip(h.name, Color(h.color), () {
                _setYear(((h.from + h.to) / 2).clamp(-3000, 2025).toDouble());
                flyTo(h.capLat, h.capLon);
              }),
          ]),
        ]),
    ]);
  }

  Widget _quizTab(HTopic? t) {
    final bool teacher = widget.onQuiz != null && GameQuestion.list(widget.event?['quiz']).isNotEmpty;
    final int n = teacher ? GameQuestion.list(widget.event?['quiz']).length : (t?.quiz.length ?? 0);
    return ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 24), children: [
      _card(children: [
        _label('Uji pemahamanmu', Icons.quiz_rounded, accent),
        Text('$n soal pilihan ganda tentang "${widget.title}". Skor tersimpan di progres belajarmu.', style: TextStyle(fontSize: 12, height: 1.5, color: LabSoft.sub)),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: teacher ? widget.onQuiz : _openTopicQuiz,
            icon: const Icon(Icons.play_arrow_rounded, size: 18),
            label: const Text('Mulai kuis'),
          ),
        ),
      ]),
    ]);
  }
}

// ============================================================================
// PENGGAMBAR GLOBE (proyeksi ortografis, sama dengan papan tulis)
// ============================================================================
class _GlobePainter extends CustomPainter {
  final _HistoryGlobePageState s;
  _GlobePainter(this.s, Listenable repaint) : super(repaint: repaint);

  static const double surfaceR = 94.0;
  static Float32List? _stars;
  Float32List _pos = Float32List(0), _tex = Float32List(0);
  Int32List _col = Int32List(0);
  Float32List _z = Float32List(0);

  static vm.Vector3 unit(double lat, double lon) {
    final double th = (90.0 - lat) * math.pi / 180.0, ph = lon * math.pi / 180.0;
    return vm.Vector3(math.sin(th) * math.sin(ph), -math.cos(th), math.sin(th) * math.cos(ph));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2 + 14);
    final double R = math.min(size.width, size.height - 40) * 0.40 * s._zoom;
    // bintang
    _stars ??= Float32List.fromList([for (int i = 0; i < 260; i++) math.Random(i * 31 + 7).nextDouble()]);
    final Paint star = Paint()..color = Colors.white.withOpacity(0.55);
    for (int i = 0; i + 1 < _stars!.length; i += 2) {
      canvas.drawCircle(Offset(_stars![i] * size.width, _stars![i + 1] * size.height), 0.6 + (i % 5) * 0.18, star);
    }
    // atmosfer
    canvas.drawCircle(c, R * 1.09, Paint()..shader = RadialGradient(colors: const [Color(0x663B82F6), Color(0x003B82F6)], stops: const [0.88, 1]).createShader(Rect.fromCircle(center: c, radius: R * 1.09)));

    final vm.Matrix4 m = vm.Matrix4.identity()
      ..scale(R / surfaceR)
      ..rotateX(s._pitch)
      ..rotateY(s._yaw);
    final Float64List st = m.storage;
    final SubComponent3D? surf = s.earth.getComponentById('earth_surface');
    if (surf == null || surf.vertexCoords.isEmpty) {
      canvas.drawCircle(c, R, Paint()..color = const Color(0xFF0369A1));
    } else {
      _drawSurface(canvas, c, R, st, surf);
    }
    // batas, nama wilayah, zaman es, label geologi (kode papan tulis)
    ProGlobeOverlay.paint(
      canvas,
      m: st,
      origin: c,
      canvasScale: 1,
      timeline: s._p,
      empires: Dynamic3DLoader.getEarthHistoricalEmpires(s._p),
      eraTitle: EarthTimeline.eraOf(s.year).title,
      eraPeriod: EarthTimeline.formatYear(s.year),
      radius: 93.6,
      showTerritoryLabels: s._labels,
    );
    if (s._terr.isNotEmpty) _drawTerritory(canvas, c, st);
    final Map<String, dynamic>? ev = s.widget.event;
    if (ev != null && ev['location'] is Map) {
      final Map loc = ev['location'] as Map;
      final vm.Vector3 u = unit(gDouble(loc['lat'], 0), gDouble(loc['lng'] ?? loc['lon'], 0)) * 95;
      final double wx = st[0] * u.x + st[4] * u.y + st[8] * u.z, wy = st[1] * u.x + st[5] * u.y + st[9] * u.z, wz = st[2] * u.x + st[6] * u.y + st[10] * u.z;
      if (wz > 0) {
        final Offset o = c + Offset(wx, wy);
        canvas.drawCircle(o, 16, Paint()..color = const Color(0xFFEF4444).withOpacity(0.25));
        canvas.drawCircle(o, 7, Paint()..color = const Color(0xFFEF4444));
        canvas.drawCircle(o, 7, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white);
        final TextPainter tp = TextPainter(text: TextSpan(text: gStr(ev['title']), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, shadows: [Shadow(blurRadius: 4)])), textDirection: TextDirection.ltr)..layout(maxWidth: 200);
        tp.paint(canvas, o + const Offset(12, -8));
      }
    }
  }

  void _drawSurface(Canvas canvas, Offset c, double R, Float64List st, SubComponent3D surf) {
    final Float32List v = surf.vertexCoords;
    final int n = v.length ~/ 3;
    if (_pos.length != n * 2) {
      _pos = Float32List(n * 2);
      _col = Int32List(n);
      _z = Float32List(n);
    }
    final ui.Image? img = surf.textureImage;
    final bool textured = img != null && surf.uvCoords.length == n * 2;
    if (textured && _tex.length != n * 2) _tex = Float32List(n * 2);
    final Int32List? vc = surf.vertexColors;
    const double lx = -0.42, ly = -0.48, lz = 0.77;
    for (int i = 0; i < n; i++) {
      final double x = v[i * 3], y = v[i * 3 + 1], z = v[i * 3 + 2];
      final double wx = st[0] * x + st[4] * y + st[8] * z;
      final double wy = st[1] * x + st[5] * y + st[9] * z;
      final double wz = st[2] * x + st[6] * y + st[10] * z;
      _pos[i * 2] = c.dx + wx;
      _pos[i * 2 + 1] = c.dy + wy;
      _z[i] = wz / R;
      final double shade = (0.38 + 0.72 * math.max(0.0, (wx * lx + wy * ly + wz * lz) / R)).clamp(0.0, 1.0);
      if (textured) {
        final int g = (shade * 255).round();
        _col[i] = 0xFF000000 | (g << 16) | (g << 8) | g;
        _tex[i * 2] = surf.uvCoords[i * 2] * img.width;
        _tex[i * 2 + 1] = surf.uvCoords[i * 2 + 1] * img.height;
      } else {
        final int base = (vc != null && i < vc.length) ? vc[i] : 0xFF0369A1;
        final int r = (((base >> 16) & 0xFF) * shade).round(), gg = (((base >> 8) & 0xFF) * shade).round(), b = ((base & 0xFF) * shade).round();
        _col[i] = 0xFF000000 | (r << 16) | (gg << 8) | b;
      }
    }
    final Int32List tri = surf.triangleIndices;
    final List<int> idx = <int>[];
    for (int t = 0; t + 2 < tri.length; t += 3) {
      final int a = tri[t], b = tri[t + 1], d = tri[t + 2];
      if (a >= n || b >= n || d >= n) continue;
      if (_z[a] + _z[b] + _z[d] > -0.06) idx
        ..add(a)
        ..add(b)
        ..add(d);
    }
    final ui.Vertices vx = ui.Vertices.raw(VertexMode.triangles, _pos, colors: _col, textureCoordinates: textured ? _tex : null, indices: Uint16List.fromList(idx));
    final Paint p = Paint()..isAntiAlias = true;
    if (textured) p.shader = ui.ImageShader(img, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage, filterQuality: FilterQuality.medium);
    canvas.drawVertices(vx, textured ? BlendMode.modulate : BlendMode.dst, p);
    vx.dispose();
    // bayangan tepi agar terlihat bulat
    canvas.drawCircle(c, R, Paint()..shader = RadialGradient(colors: const [Color(0x00000000), Color(0x00000000), Color(0x66000000)], stops: const [0, 0.82, 1]).createShader(Rect.fromCircle(center: c, radius: R)));
  }

  void _drawTerritory(Canvas canvas, Offset c, Float64List st) {
    final String hex = gStr(s.widget.territory?['color'], '#C2410C').replaceFirst('#', '');
    final Color col = Color(int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16) ?? 0xFFC2410C);
    final Path path = Path()..fillType = PathFillType.evenOdd;
    for (final GeoFeature f in s._terr) {
      for (final List<Float32List> poly in f.polygons) {
        for (final Float32List r in poly) {
          bool started = false;
          for (int i = 0; i + 1 < r.length; i += 2) {
            final vm.Vector3 u = unit(r[i + 1], r[i]) * 94.5;
            final double wz = st[2] * u.x + st[6] * u.y + st[10] * u.z;
            if (wz < 0) continue;
            final Offset o = c + Offset(st[0] * u.x + st[4] * u.y + st[8] * u.z, st[1] * u.x + st[5] * u.y + st[9] * u.z);
            if (!started) {
              path.moveTo(o.dx, o.dy);
              started = true;
            } else {
              path.lineTo(o.dx, o.dy);
            }
          }
          if (started) path.close();
        }
      }
    }
    canvas.drawPath(path, Paint()..color = col.withOpacity(0.45));
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = col);
  }

  @override
  bool shouldRepaint(covariant _GlobePainter o) => true;
}
