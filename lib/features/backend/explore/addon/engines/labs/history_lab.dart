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

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:skulhub/features/backend/explore/addon/widgets/addon_notify.dart';
import 'package:vector_math/vector_math_64.dart' as vm;

import '../engine_api.dart';
import '../games/edu_games_engine.dart';
import '../games/game_kit.dart';
import 'atlas/atlas_data.dart';
import 'atlas/atlas_globe.dart';
import 'atlas/atlas_texture.dart';
import 'atlas/atlas_ui.dart';
import 'atlas/deep_earth.dart';
import 'atlas/deep_globe.dart';
import 'atlas/deep_fx.dart';
import 'lab_assets.dart';
import 'lab_catalog.dart';
import 'history_topics.dart';
import 'lab_home.dart';
import 'wb/models/object_3d_models.dart';
import 'wb/modules/whiteboard/controllers/whiteboard_controller.dart';
import 'wb/modules/whiteboard/widgets/pro_globe_overlay.dart';
import 'wb/utils/geo/earth_timeline.dart';
import 'wb/theme/board_theme.dart';
import 'wb/theme/lab_controls.dart';
import 'wb/utils/geo/geo_data.dart';
import 'package:skulhub/features/backend/explore/addon/services/net_bytes.dart';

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
class _HistoryGlobePageState extends State<HistoryGlobePage> with TickerProviderStateMixin, ReactiveState<HistoryGlobePage> {
  late final ValueNotifier<double> _pN = ValueNotifier<double>(EarthTimeline.progressOf(widget.initialYear));
  double get _p => _pN.value;
  late final Object3DElement earth = Dynamic3DLoader.createEarthHistoryGlobeModel(initialTimeline: _p);
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  final ValueNotifier<bool> _playing = ValueNotifier<bool>(false);
  static const List<double> _speeds = <double>[0.25, 0.5, 1.0, 2.0, 4.0];
  // kecepatan animasi bersama semua lab (diatur sekali, berlaku di mana-mana)
  ValueNotifier<double> get _speed => LabSpeed.value;

  // ---- Rentang materi: linimasa hanya meliputi masa materi yang dibuka
  late final (double, double)? _win = _computeWindow();
  late final List<_Mark> _marks = _computeMarks();
  final ValueNotifier<bool> _focus = ValueNotifier<bool>(true);
  bool get _focusOn => _win != null && _focus.value;
  // lembar info (HP) gaya peta: intip · setengah · penuh
  static const double _kSheetMin = 0.29, _kSheetMid = 0.45, _kSheetMax = 0.90;
  final DraggableScrollableController _sheet = DraggableScrollableController();
  final ValueNotifier<double> _sheetSize = ValueNotifier<double>(_kSheetMid);
  bool _wide = false;
  double _yaw = -118 * math.pi / 180, _pitch = 2 * math.pi / 180, _zoom = 1;
  double _baseZoom = 1;
  Offset _pan = Offset.zero; // geser globe (dua jari)
  bool _full = false; // HP: globe di belakang lembar
  bool _labels = true, _loadingMap = true, _mapMissing = false;
  Timer? _play;
  late final AnimationController _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  double _fy0 = 0, _fp0 = 0, _fy1 = 0, _fp1 = 0;
  List<GeoFeature> _terr = const <GeoFeature>[];
  int _terrYear = -99999;

  // ---- Atlas (wilayah kerajaan Cliopatria)
  final AtlasTextures _atlasTex = AtlasTextures();
  final AtlasGlobe _atlasGlobe = AtlasGlobe();
  final AtlasView _view = AtlasView();
  final ValueNotifier<int?> _pick = ValueNotifier<int?>(null); // indeks bentuk terpilih
  late final ValueNotifier<bool> _deep = ValueNotifier<bool>(widget.initialYear < AtlasEra.human.first.from);
  late final ValueNotifier<double> _yearN = ValueNotifier<double>(widget.initialYear.toDouble());
  Timer? _regionTimer;
  // inersia putaran
  late final AnimationController _spin = AnimationController.unbounded(vsync: this);
  double _vYaw = 0, _vPitch = 0;
  Duration _spinLast = Duration.zero;
  AtlasData? get _atlas => AtlasData.current.value;
  /// Atlas dipakai bila datanya ada & tahun masuk rentang sejarah manusia.
  bool get _atlasOn {
    final AtlasData? d = _atlas;
    return d != null && _atlasTex.year != null && year >= d.minYear - 1 && year <= d.maxYear + 1;
  }
  double get _maxZoom => _atlas != null && !_deep.value ? 8.0 : 4.0;

  // ---- Bumi purba (zaman geologi)
  final DeepGlobe _deepTex = DeepGlobe();
  late final AnimationController _fx = AnimationController.unbounded(vsync: this); // detak animasi awan/lava/pin
  late final AnimationController _theia = AnimationController(vsync: this, duration: const Duration(milliseconds: 10000));
  late final AnimationController _impact = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  DeepEvent? _impactEv;
  final ValueNotifier<DeepEvent?> _ev = ValueNotifier<DeepEvent?>(null);
  final ValueNotifier<bool> _clouds = ValueNotifier<bool>(false); // awan tipis di atlas
  List<DeepPinHit> _pins = const <DeepPinHit>[];
  int _fxLast = 0;
  bool _deepReady = false;
  static const double _humanStart = -3400;

  /// Tampilan bumi purba dipakai sebelum 3400 SM (atau bila atlas tidak ada).
  bool get _deepOn => !_atlasOn && _deepTex.ready && year < _humanStart;

  /// Globe lama (cadangan) dipakai bila atlas & bumi purba tidak tersedia.
  bool get _useLegacy => !_atlasOn && !(year < _humanStart && _deepTex.ready);

  // isi lembar/panel diperbarui paling sering ±7× per detik saat slider digeser
  final ValueNotifier<int> _tabTick = ValueNotifier<int>(0);
  Timer? _tabTimer;
  int _tabLast = 0;
  void _scheduleTabs() {
    final int now = DateTime.now().millisecondsSinceEpoch;
    _tabTimer?.cancel();
    if (now - _tabLast > 140) {
      _tabLast = now;
      _tabTick.value++;
    } else {
      _tabTimer = Timer(const Duration(milliseconds: 150), () {
        if (!mounted) return;
        _tabLast = DateTime.now().millisecondsSinceEpoch;
        _tabTick.value++;
      });
    }
  }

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
    _fly.addStatusListener((st) {
      if (st == AnimationStatus.completed) _scheduleRegion();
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
    // lembar bergerak → pusat globe ikut menyesuaikan area yang terlihat
    _sheetSize.addListener(_bump);
    _atlasTex.version.addListener(_onAtlasTex);
    _spin.addListener(_onSpin);
    _deepTex.version.addListener(_onDeepTex);
    _fx.addListener(_onFx);
    _theia.addListener(_bump);
    _impact.addListener(_bump);
    _theia.addStatusListener((_) => _syncFx());
    _impact.addStatusListener((_) => _syncFx());
    _loadMap();
    _syncTerritory();
    _loadAtlas();
    _syncDeep();
    LabSpeed.value.addListener(_applySpeed);
  }

  /// Rentang waktu materi dari peristiwa-peristiwanya (diberi ruang di kiri-kanan).
  (double, double)? _computeWindow() {
    if (widget.showTerritories) return null;
    final List<double> ys = <double>[];
    if (widget.event != null) ys.add(widget.initialYear);
    final Map<String, dynamic>? terr = widget.territory;
    if (terr != null) {
      for (final Map<String, dynamic> k in gMaps(terr['keyframes'])) {
        ys.add(gDouble(k['year'], widget.initialYear));
      }
    }
    for (final HEv e in topic?.events ?? const <HEv>[]) {
      ys.add(e.year);
    }
    if (ys.isEmpty) return null;
    double a = ys.reduce(math.min), b = ys.reduce(math.max);
    // ruang minimum sesuai skala zamannya
    final double floor = a >= 1000 ? 12 : (a >= -12000 ? 60 : a.abs() * 0.03);
    final double pad = math.max((b - a) * 0.10, floor);
    a -= pad;
    b += pad;
    final double lo = EarthTimeline.yearOf(0), hi = EarthTimeline.yearOf(1);
    a = math.max(lo, a);
    b = math.min(hi, b);
    if (b - a <= 1e-6) return null;
    return (a, b);
  }

  /// Titik peristiwa di linimasa materi.
  List<_Mark> _computeMarks() {
    final List<_Mark> out = <_Mark>[];
    final Map<String, dynamic>? ev = widget.event;
    if (ev != null) {
      final Map? loc = ev['location'] is Map ? ev['location'] as Map : null;
      out.add(_Mark(widget.initialYear, gStr(ev['title']), loc == null ? null : gDouble(loc['lat'], 0), loc == null ? null : gDouble(loc['lng'] ?? loc['lon'], 0)));
    }
    for (final HEv e in topic?.events ?? const <HEv>[]) {
      out.add(_Mark(e.year, e.title, e.lat, e.lon));
    }
    out.sort((x, y) => x.year.compareTo(y.year));
    return out;
  }

  void _openMark(_Mark m) {
    _setYear(m.year);
    if (m.lat != null && m.lon != null) flyTo(m.lat!, m.lon!);
    HapticFeedback.selectionClick();
  }

  void _setFocus(bool v) {
    _focus.value = v;
    final (double, double)? w = _win;
    if (v && w != null && (year < w.$1 || year > w.$2)) _setYear(year.clamp(w.$1, w.$2).toDouble());
    if (!v) _deep.value = year < AtlasEra.human.first.from;
    mutate();
    _bump();
  }

  void _onDeepTex() {
    _bump();
    if (!_deepReady && _deepTex.ready) {
      _deepReady = true;
      mutate();
    }
    if (_useLegacy) Dynamic3DLoader.applyEarthHistoryTimeline(earth, _p);
  }

  /// Detak animasi: 60 fps saat animasi tabrakan, ±15 fps untuk efek santai
  /// (awan, denyut lava, pin) agar CPU tetap lega untuk slider.
  void _onFx() {
    final int now = _deepTex.clockMs;
    final int gap = _theia.isAnimating || _impact.isAnimating ? 15 : 66;
    if (now - _fxLast < gap) return;
    _fxLast = now;
    _bump();
  }

  void _syncFx() {
    if (!mounted) return;
    final bool need = year < _humanStart || (_clouds.value && _atlasOn) || _theia.isAnimating || _impact.isAnimating;
    if (need && !_fx.isAnimating) {
      _fx.repeat(min: 0, max: 1, period: const Duration(seconds: 1));
    } else if (!need && _fx.isAnimating) {
      _fx.stop();
    }
  }

  /// Siapkan tekstur zaman purba hanya bila memang dibutuhkan.
  void _syncDeep() {
    if (year < _humanStart) {
      unawaited(_deepTex.ensureFx());
      _deepTex.update(year);
    }
    final DeepEvent? e = _ev.value;
    if (e != null && !e.activeAt(year)) _ev.value = null;
    _syncFx();
  }

  /// Posisi peristiwa pada tahun sekarang (ikut bergeser bersama lempengnya).
  (double, double) _evPos(DeepEvent e) {
    final double ma = year < 0 ? -year / 1e6 : 0;
    return ma > 0.5 ? DeepPlates.move(DeepPlates.matricesAt(ma), e.plate, e.lat, e.lon) : (e.lat, e.lon);
  }

  void _openEvent(DeepEvent e, {bool jump = false}) {
    if (jump) _setYear(e.year);
    _ev.value = e;
    final (double, double) p = _evPos(e);
    if (!_wide) _sheetTo(_kSheetMin);
    flyTo(p.$1, p.$2);
  }

  void _playEvent(DeepEvent e) {
    final (double, double) p = _evPos(e);
    flyTo(p.$1, p.$2);
    _impactEv = e;
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      _impact.duration = Duration(milliseconds: (3200 / _speed.value).round().clamp(400, 16000));
      _impact.forward(from: 0);
      _syncFx();
    });
  }

  void _playTheia() {
    _ev.value = null;
    _theia.duration = Duration(milliseconds: (10000 / _speed.value).round().clamp(1500, 40000));
    _theia.forward(from: 0);
    _syncFx();
  }

  int _atlasTries = 0;
  Timer? _atlasRetryT;
  Future<void> _loadAtlas({bool retry = false}) async {
    _atlasTries++;
    final AtlasData? d = retry ? await AtlasData.retry() : await AtlasData.ensure();
    if (!mounted) return;
    if (d == null) {
      // koneksi sering putus sesaat → coba sekali lagi otomatis
      if (_atlasTries == 1 && AtlasData.failure.value != LabAssetError.missing) {
        _atlasRetryT = Timer(const Duration(seconds: 5), () {
          if (mounted) _loadAtlas(retry: true);
        });
      }
      return;
    }
    _atlasTex.requestYear(d, year);
    mutate();
  }

  // --- peta dunia: bisa dicoba ulang (+1× otomatis)
  static const String _worldRel = 'sejarah/world_countries.geojson';
  int _mapTries = 0;
  Timer? _mapRetryT;

  bool _atlasReady = false;
  void _onAtlasTex() {
    _bump();
    if (!_atlasReady && _atlasTex.year != null) {
      _atlasReady = true;
      mutate(); // pil zaman, tab Wilayah & kontrol beralih ke mode atlas
    }
  }

  /// Inersia: kecepatan putar meluruh perlahan setelah jari dilepas.
  void _onSpin() {
    final Duration now = _spin.lastElapsedDuration ?? Duration.zero;
    final double dt = ((now - _spinLast).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _spinLast = now;
    final double k = math.pow(0.04, dt).toDouble(); // ~96% hilang per detik
    _vYaw *= k;
    _vPitch *= k;
    _yaw += _vYaw * dt;
    _pitch = (_pitch + _vPitch * dt).clamp(-1.35, 1.35);
    if (_vYaw.abs() < 0.02 && _vPitch.abs() < 0.02) {
      _spin.stop();
      _scheduleRegion();
    }
    _bump();
  }

  void _startSpin(Velocity v) {
    _vYaw = v.pixelsPerSecond.dx * 0.006 / _zoom;
    _vPitch = -v.pixelsPerSecond.dy * 0.006 / _zoom;
    if (_vYaw.abs() + _vPitch.abs() < 0.15) {
      _scheduleRegion();
      return;
    }
    _vYaw = _vYaw.clamp(-6.0, 6.0);
    _vPitch = _vPitch.clamp(-6.0, 6.0);
    _spinLast = Duration.zero;
    _spin.repeat(min: 0, max: 1, period: const Duration(seconds: 1));
  }

  /// Detail tajam untuk area yang di-zoom — dibuat setelah layar diam sebentar.
  void _scheduleRegion() {
    _regionTimer?.cancel();
    final AtlasData? d = _atlas;
    if (d == null) return;
    if (_zoom < 2.2 || !_atlasOn) {
      _atlasTex.clearRegion();
      return;
    }
    _regionTimer = Timer(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      final List<double>? b = _view.visibleBox();
      if (b == null) {
        _atlasTex.clearRegion();
        return;
      }
      _atlasTex.requestRegion(d, year, b[0], b[1], b[2], b[3]);
    });
  }

  /// Ketuk globe → kerajaan di titik itu.
  void _tapAt(Offset p) {
    if (_deepOn) {
      DeepEvent? best;
      double bd = 26;
      for (final DeepPinHit h in _pins) {
        final double dd = (h.at - p).distance;
        if (dd < bd) {
          bd = dd;
          best = h.event;
        }
      }
      _ev.value = best == null || best == _ev.value ? null : best;
      if (best != null) HapticFeedback.selectionClick();
      _bump();
      return;
    }
    final AtlasData? d = _atlas;
    if (d == null || !_atlasOn) return;
    final (double, double)? ll = _view.lonLatAt(p);
    if (ll == null) {
      _pick.value = null;
      _bump();
      return;
    }
    final int? i = d.pick(year, ll.$1, ll.$2);
    _pick.value = i == _pick.value ? null : i;
    if (i != null) HapticFeedback.selectionClick();
    _bump();
  }

  /// Saat tahun berganti, pertahankan kerajaan yang sama bila masih ada.
  void _keepPick() {
    final int? i = _pick.value;
    final AtlasData? d = _atlas;
    if (i == null || d == null) return;
    final AtlasShape s = d.shapes[i];
    if (s.activeAt(year)) return;
    int? next;
    for (final int k in d.activeAt(year)) {
      if (d.shapes[k].polity == s.polity) {
        next = k;
        break;
      }
    }
    _pick.value = next;
  }

  String? _descOf(AtlasPolity p) {
    final String a = p.name.toLowerCase(), b = p.nameEn.toLowerCase();
    for (final HistEntity e in EarthTimeline.entities) {
      final String n = e.name.toLowerCase();
      if (n == a || n == b || a.contains(n) || n.contains(a)) return e.desc;
    }
    return null;
  }

  void _focusShape(AtlasShape s) {
    if (!_wide) _sheetTo(_kSheetMin);
    flyTo(s.labelLat, s.labelLon);
  }

  @override
  void dispose() {
    _play?.cancel();
    _regionTimer?.cancel();
    _mapRetryT?.cancel();
    _atlasRetryT?.cancel();
    _fly.dispose();
    _spin.dispose();
    _fx.dispose();
    _theia.dispose();
    _impact.dispose();
    _deepTex.dispose();
    _tabTimer?.cancel();
    _tabTick.dispose();
    _ev.dispose();
    _clouds.dispose();
    _atlasTex.dispose();
    _atlasGlobe.dispose();
    _pick.dispose();
    _deep.dispose();
    _yearN.dispose();
    EarthTextureService.instance.removeListener(_onTexture);
    if (ProGlobeOverlay.onNeedsRepaint == _bump) ProGlobeOverlay.onNeedsRepaint = null;
    if (Dynamic3DLoader.onEarthSurfaceChanged == _bump) Dynamic3DLoader.onEarthSurfaceChanged = null;
    _repaint.dispose();
    _pN.dispose();
    _tab.dispose();
    _playing.dispose();
    LabSpeed.value.removeListener(_applySpeed);
    _focus.dispose();
    _sheet.dispose();
    _sheetSize.dispose();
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

  Future<void> _loadMap({bool retry = false}) async {
    _mapRetryT?.cancel();
    _mapTries++;
    if (retry) {
      mutate(() {
        _loadingMap = true;
        _mapMissing = false;
      });
      GeoRepository.instance.forget(GeoAssets.worldCountries);
      await LabAssets.retry(_worldRel);
      if (!mounted) return;
    }
    final GeoDataset? ds = await GeoRepository.instance.load(GeoAssets.worldCountries);
    if (!mounted) return;
    _atlasTex.setLand(ds);
    unawaited(_deepTex.setLand(ds));
    mutate(() {
      _loadingMap = false;
      _mapMissing = ds == null;
    });
    if (ds == null && _mapTries == 1 && LabAssets.errorOf(_worldRel) != LabAssetError.missing) {
      _mapRetryT = Timer(const Duration(seconds: 4), () {
        if (mounted) _loadMap(retry: true);
      });
    }
    if (ds != null && _atlasReady) _bump();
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
          text = utf8.decode(await netBytes(url), allowMalformed: true);
        } catch (_) {}
      }
    }
    if (text == null || !mounted) return;
    _terr = parseGeoJsonFeatures(text);
    _bump();
  }

  void _setProgress(double p) {
    _pN.value = p.clamp(0.0, 1.0);
    _yearN.value = year;
    // globe lama hanya dihitung bila memang dipakai (perhitungannya berat)
    if (_useLegacy) Dynamic3DLoader.applyEarthHistoryTimeline(earth, _p);
    _scheduleTabs();
    if (widget.territory != null) _syncTerritory();
    final AtlasData? d = _atlas;
    if (d != null) {
      _atlasTex.requestYear(d, year);
      _keepPick();
    }
    _syncDeep();
    if (_zoom > _maxZoom) _zoom = _maxZoom;
    _bump();
  }

  void _setYear(double y) => _setProgress(EarthTimeline.progressOf(y));

  /// Kecepatan berubah → animasi tabrakan yang sedang berjalan menyesuaikan tanpa melompat.
  void _applySpeed() {
    if (!mounted) return;
    final double clamped = _speed.value.clamp(0.25, 4.0).toDouble();
    if (_theia.isAnimating) {
      final double cur = _theia.value;
      _theia.duration = Duration(milliseconds: (10000 / clamped).round().clamp(1500, 40000));
      _theia.forward(from: cur);
    }
    if (_impact.isAnimating) {
      final double cur = _impact.value;
      _impact.duration = Duration(milliseconds: (3200 / clamped).round().clamp(400, 16000));
      _impact.forward(from: cur);
    }
  }

  void _stopPlay() {
    _play?.cancel();
    _play = null;
    _playing.value = false;
  }

  void _togglePlay() {
    if (_play != null) {
      _stopPlay();
      return;
    }
    final (double, double)? w = _focusOn ? _win : null;
    if (w != null) {
      // putar hanya di rentang materi
      final double span = w.$2 - w.$1;
      if (year >= w.$2 - span * 0.005 || year < w.$1) _setYear(w.$1);
      _playing.value = true;
      _play = Timer.periodic(const Duration(milliseconds: 60), (_) {
        final double x = (year - w.$1) / span + 0.0022 * _speed.value;
        if (x >= 1) {
          _setYear(w.$2);
          _stopPlay();
          return;
        }
        _setYear(w.$1 + x * span);
      });
      return;
    }
    // linimasa lengkap: ikut mode yang sedang tampil (sejarah manusia / zaman geologi).
    // Dulu atlas yang belum termuat membuat linimasa geologi dipakai → tahun 1350 dianggap
    // "sudah di ujung" lalu diulang dari Bumi lahir.
    final bool deep = _deep.value;
    final List<AtlasEra> segs = deep ? AtlasEra.deep : AtlasEra.human;
    if (AtlasEra.xOf(year, segs) >= 0.995) _setYear(segs.first.from);
    _playing.value = true;
    _play = Timer.periodic(const Duration(milliseconds: 60), (_) {
      final double x = AtlasEra.xOf(year, segs) + (deep ? 0.0012 : 0.0022) * _speed.value;
      if (x >= 1) {
        _setYear(segs.last.to);
        _stopPlay();
        return;
      }
      _setYear(AtlasEra.yearAt(x, segs));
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

  void _sheetTo(double v) {
    if (_sheet.isAttached) _sheet.animateTo(v, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  void _recenter() {
    _pan = Offset.zero;
    _zoom = 1;
    _atlasTex.clearRegion();
    _bump();
  }

  /// Area globe yang terlihat (di bawah chip zaman, di atas lembar) — dipakai painter.
  Rect visibleRect(Size size) {
    if (!_full) return Offset.zero & size;
    const double top = 44; // baris chip zaman
    final double bottom = size.height * (1 - _sheetSize.value);
    return Rect.fromLTRB(0, top, size.width, math.max(top + 120, bottom));
  }

  void _zoomBy(double k) {
    _zoom = (_zoom * k).clamp(0.6, _maxZoom);
    _scheduleRegion();
    _bump();
  }

  void _goEvent(HEv e) {
    _setYear(e.year);
    if (e.hasPlace) {
      if (!_wide) _sheetTo(_kSheetMin); // turunkan lembar agar lokasi di globe terlihat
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
    _full = !wide;
    final Widget globe = _globeCard();
    final Widget controls = _controls();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        actions: [
          if (!wide)
            ValueListenableBuilder<double>(
              valueListenable: _sheetSize,
              builder: (_, v, __) => IconButton(
                tooltip: v > 0.7 ? 'Lihat globe' : 'Fokus baca',
                icon: Icon(v > 0.7 ? Icons.public_rounded : Icons.chrome_reader_mode_outlined, size: 20),
                onPressed: () => _sheetTo(v > 0.7 ? _kSheetMin : _kSheetMax),
              ),
            ),
          if (_atlas != null)
            ValueListenableBuilder<bool>(
              valueListenable: _clouds,
              builder: (_, on, __) => IconButton(
                tooltip: on ? 'Sembunyikan awan' : 'Tampilkan awan',
                icon: Icon(on ? Icons.cloud_rounded : Icons.cloud_outlined, size: 20),
                onPressed: () {
                  _clouds.value = !on;
                  if (!on) unawaited(_deepTex.ensureFx());
                  _syncFx();
                  _bump();
                },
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
              // HP: gaya peta — globe penuh, info di lembar yang bisa ditarik
              : _mapLayout(),
        ),
      ]),
    );
  }

  Widget _mapBanner() => ValueListenableBuilder<Map<String, double>>(
        valueListenable: LabAssets.progress,
        builder: (_, pr, __) {
          final double? v = pr[_worldRel];
          final LabAssetError? err = LabAssets.errorOf(_worldRel);
          final bool failed = !_loadingMap && _mapMissing;
          final Color c = failed ? const Color(0xFFF59E0B) : const Color(0xFF3B82F6);
          final String msg = _loadingMap
              ? 'Menyiapkan peta dunia${v != null && v >= 0 ? ' ${(v * 100).round()}%' : '…'}'
              : err == LabAssetError.missing
                  ? 'Peta dunia belum tersedia di server. Zaman geologi tetap bisa dijelajahi.'
                  : LabAssets.messageOf(err ?? LabAssetError.other);
          return Container(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            padding: EdgeInsets.fromLTRB(12, failed ? 4 : 8, failed ? 4 : 12, failed ? 4 : 8),
            decoration: BoxDecoration(color: c.withOpacity(0.10), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              if (_loadingMap) SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: c)) else Icon(err == LabAssetError.offline ? Icons.wifi_off_rounded : Icons.map_outlined, color: c, size: 16),
              const SizedBox(width: 10),
              Expanded(child: Text(msg, style: TextStyle(fontSize: 11.5, color: LabSoft.ink(c)))),
              if (failed)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: LabSoft.ink(c), padding: const EdgeInsets.symmetric(horizontal: 10), minimumSize: const Size(0, 34), textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  onPressed: () => _loadMap(retry: true),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Coba lagi'),
                ),
            ]),
          );
        },
      );

  // ---------------------------------------------------------------- globe (latar antariksa)
  Widget _globeCard({bool full = false}) {
    if (full) _full = true;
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
      margin: full ? EdgeInsets.zero : const EdgeInsets.fromLTRB(12, 8, 12, 0),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: const Color(0xFF050816), borderRadius: BorderRadius.circular(full ? 0 : 16)),
      child: Stack(fit: StackFit.expand, children: [
        LayoutBuilder(builder: (context, c) {
          return GestureDetector(
            onScaleStart: (_) {
              _fly.stop();
              _spin.stop();
              _regionTimer?.cancel();
              _baseZoom = _zoom;
            },
            onScaleEnd: (d) {
              if (d.pointerCount == 0 && _baseZoom == _zoom) {
                _startSpin(d.velocity);
              } else {
                _scheduleRegion();
              }
            },
            onTapUp: (d) => _tapAt(d.localPosition),
            onScaleUpdate: (d) {
              if (d.pointerCount > 1) {
                // dua jari: geser posisi globe + cubit untuk zoom
                _pan = Offset((_pan.dx + d.focalPointDelta.dx).clamp(-c.maxWidth * 0.6, c.maxWidth * 0.6), (_pan.dy + d.focalPointDelta.dy).clamp(-c.maxHeight * 0.6, c.maxHeight * 0.6));
                _zoom = (_baseZoom * d.scale).clamp(0.6, _maxZoom);
              } else {
                // satu jari: putar globe
                _yaw += d.focalPointDelta.dx * 0.006 / _zoom;
                _pitch = (_pitch - d.focalPointDelta.dy * 0.006 / _zoom).clamp(-1.35, 1.35);
              }
              _bump();
            },
            onDoubleTap: _recenter,
            child: RepaintBoundary(child: CustomPaint(size: Size(c.maxWidth, c.maxHeight), painter: _GlobePainter(this, _repaint))),
          );
        }),
        Positioned(
          right: full ? 10 : 8,
          top: full ? 50 : null,
          bottom: full ? null : 8,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            zb(Icons.add_rounded, 'Perbesar', () => _zoomBy(1.25)),
            zb(Icons.remove_rounded, 'Perkecil', () => _zoomBy(1 / 1.25)),
            zb(Icons.center_focus_strong_rounded, 'Pusatkan globe (atau ketuk dua kali)', _recenter),
          ]),
        ),
        // HP: chip zaman di atas globe; tahun ada di kepala lembar
        if (full) Positioned(top: 8, left: 0, right: 0, height: 32, child: _presetRow(padLeft: 10)),
        // pil zaman mengambang (kaca)
        Positioned(
          top: full ? 46 : 10,
          left: full ? 0 : 10,
          right: full ? 0 : null,
          child: IgnorePointer(
            child: Center(
              child: ValueListenableBuilder<double>(
                valueListenable: _yearN,
                builder: (_, y, __) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: full ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
                  if (_atlasOn)
                    AtlasEraPill(year: y)
                  else if (y < _humanStart)
                    AtlasEraPill(year: y, segs: AtlasEra.deep, yearText: EarthTimeline.formatYear(y))
                  else
                    AtlasEraPill(year: y, deepTitle: EarthTimeline.eraOf(y).title.split(' — ').first),
                  if (_atlasOn) const Padding(padding: EdgeInsets.only(top: 4), child: AtlasCredit()),
                  if (!_atlasOn && y < -1e6 && y > -1.3e9)
                    Padding(padding: const EdgeInsets.only(top: 4), child: Text('Posisi benua: rekonstruksi perkiraan', style: TextStyle(fontSize: 8.5, color: Colors.white.withOpacity(0.45)))),
                  if (_atlas == null)
                    ValueListenableBuilder<Map<String, double>>(
                      valueListenable: LabAssets.progress,
                      builder: (_, pr, __) {
                        final double? v = pr[AtlasData.assetPath];
                        if (v == null || v >= 1) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text('Menyiapkan peta kerajaan${v >= 0 ? ' ${(v * 100).round()}%' : '…'}', style: TextStyle(fontSize: 9.5, color: Colors.white.withOpacity(0.6))),
                        );
                      },
                    ),
                ]),
              ),
            ),
          ),
        ),
        // tombol animasi tabrakan Theia (zaman Hadean)
        ValueListenableBuilder<double>(
          valueListenable: _yearN,
          builder: (_, y, __) {
            if (y > -4.35e9 || _atlasOn) return const SizedBox.shrink();
            final Widget chip = Material(
              color: const Color(0xFFEA580C),
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: _playTheia,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.play_circle_fill_rounded, size: 16, color: Colors.white),
                    SizedBox(width: 6),
                    Text('Lihat tabrakan Theia', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            );
            // sembunyikan selama animasi berjalan
            return AnimatedBuilder(
              animation: _theia,
              builder: (_, __) => _theia.isAnimating
                  ? const SizedBox.shrink()
                  : full
                      ? Positioned(top: 84, left: 0, right: 0, child: Center(child: chip))
                      : Positioned(top: 46, left: 10, child: chip),
            );
          },
        ),
        // kartu peristiwa zaman purba
        ValueListenableBuilder<DeepEvent?>(
          valueListenable: _ev,
          builder: (_, e, __) {
            if (e == null) return const SizedBox.shrink();
            final Widget card = DeepEventCard(
              title: e.title,
              when: e.when,
              desc: e.desc,
              color: e.color,
              icon: e.icon,
              dark: LabSoft.dark,
              action: switch (e.fx) {
                DeepFx.impact => 'Lihat hantaman',
                DeepFx.eruption => 'Lihat letusan',
                _ => null,
              },
              onAction: () => _playEvent(e),
              onClose: () {
                _ev.value = null;
                _bump();
              },
            );
            return full
                ? Positioned(top: 84, left: 10, right: 54, child: Align(alignment: Alignment.topLeft, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360), child: card)))
                : Positioned(left: 10, bottom: 10, width: 330, child: card);
          },
        ),
        // atlas kerajaan gagal dimuat → chip "Coba lagi" (hanya di zaman sejarah manusia)
        ValueListenableBuilder<LabAssetError?>(
          valueListenable: AtlasData.failure,
          builder: (_, err, __) => ValueListenableBuilder<bool>(
            valueListenable: AtlasData.loading,
            builder: (_, busy, __) => ValueListenableBuilder<double>(
              valueListenable: _yearN,
              builder: (_, y, __) {
                if (_atlas != null || y < _humanStart || (err == null && !busy) || err == LabAssetError.missing) return const SizedBox.shrink();
                final Widget chip = Material(
                  color: Colors.black.withOpacity(0.45),
                  shape: const StadiumBorder(),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: busy ? null : () => _loadAtlas(retry: true),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (busy)
                          const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.8, color: Colors.white))
                        else
                          Icon(err == LabAssetError.offline ? Icons.wifi_off_rounded : Icons.refresh_rounded, size: 14, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(busy ? 'Memuat peta kerajaan…' : 'Peta kerajaan gagal dimuat · Coba lagi', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                );
                return full ? Positioned(top: 82, left: 0, right: 0, child: Center(child: chip)) : Positioned(top: 44, left: 10, child: chip);
              },
            ),
          ),
        ),
        // kartu kerajaan yang diketuk
        ValueListenableBuilder<int?>(
          valueListenable: _pick,
          builder: (_, i, __) {
            final AtlasData? d = _atlas;
            if (i == null || d == null || i >= d.shapes.length) return const SizedBox.shrink();
            final AtlasShape sh = d.shapes[i];
            final AtlasPolity pl = d.polities[sh.polity];
            final Widget card = AtlasInfoCard(
              polity: pl,
              desc: _descOf(pl),
              dark: LabSoft.dark,
              onClose: () {
                _pick.value = null;
                _bump();
              },
              onFocus: () => _focusShape(sh),
            );
            return full
                ? Positioned(top: 84, left: 10, right: 54, child: Align(alignment: Alignment.topLeft, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360), child: card)))
                : Positioned(left: 10, bottom: 10, width: 330, child: card);
          },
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
                  Text(_eraLabel(era), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: LabSoft.sub, fontSize: 11)),
                ]),
              ),
              _speedStrip(),
              const SizedBox(width: 6),
              _rangeToggle(),
            ]),
            const SizedBox(height: 4),
            _timeSlider(p),
            _presetRow(),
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

  /// Isi tab aktif sebagai daftar item (dipakai ListView & sliver).
  List<Widget> _tabItems(String id) {
    final HTopic? t = topic;
    return switch (id) {
      'Tokoh' => _figuresTab(t!),
      'Wilayah' => _regionsTab(),
      'Kuis' => _quizTab(t),
      _ => _storyTab(t),
    };
  }

  String _tabId(int i) {
    final List<(String, IconData)> tabs = _tabs;
    return tabs[i.clamp(0, tabs.length - 1)].$1;
  }

  /// Layar lebar: panel kanan berupa ListView biasa.
  Widget _tabBody() => ValueListenableBuilder<int>(
        valueListenable: _tab,
        builder: (_, i, __) => ValueListenableBuilder<int>(
          valueListenable: _tabTick,
          builder: (_, __, ___) => ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 24), children: _tabItems(_tabId(i))),
        ),
      );

  /// HP: isi tab sebagai sliver di dalam lembar.
  Widget _tabSliver() => ValueListenableBuilder<int>(
        valueListenable: _tab,
        builder: (_, i, __) => ValueListenableBuilder<int>(
          valueListenable: _tabTick,
          builder: (_, __, ___) => SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 28),
            sliver: SliverList(delegate: SliverChildListDelegate(_tabItems(_tabId(i)))),
          ),
        ),
      );

  /// Pintasan waktu: peristiwa materi (rentang materi) atau zaman-zaman penting (semua zaman).
  Widget _presetRow({double padLeft = 0}) => ValueListenableBuilder<bool>(
        valueListenable: _focus,
        builder: (_, focus, __) => SizedBox(
          height: 32,
          child: ListView(scrollDirection: Axis.horizontal, padding: EdgeInsets.symmetric(horizontal: padLeft), children: [
            if (_win != null && focus && _marks.isNotEmpty)
              for (final _Mark m in _marks)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _presetChip(m.title, accent, () => _openMark(m)),
                )
            else
              for (final List<Object> pr in EarthTimeline.presets)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _presetChip(pr[0] as String, Color(pr[2] as int), () => _setYear((pr[1] as num).toDouble())),
                ),
          ]),
        ),
      );

  String _eraLabel(EraInfo era) => !_deep.value && year >= AtlasEra.human.first.from ? AtlasEra.of(year).name : AtlasEra.of(year, AtlasEra.deep).name;

  /// Linimasa materi (rentang & titik peristiwanya) atau linimasa lengkap semua zaman.
  Widget _timeSlider(double p) => ValueListenableBuilder<bool>(
        valueListenable: _focus,
        builder: (_, focus, __) {
          final (double, double)? w = _win;
          if (w != null && focus) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _TopicTimeline(year: _yearN, from: w.$1, to: w.$2, marks: _marks, color: accent, dark: LabSoft.dark, onYear: _setYear, onMark: _openMark),
            );
          }
          return ValueListenableBuilder<bool>(
            valueListenable: _deep,
            builder: (_, deep, __) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: AtlasTimeline(year: _yearN, onYear: _setYear, dark: LabSoft.dark, segs: deep ? AtlasEra.deep : AtlasEra.human),
            ),
          );
        },
      );

  /// Tombol rentang: "Semua zaman" ↔ "Materi" (+ tombol zaman geologi saat linimasa lengkap).
  Widget _rangeToggle() => ValueListenableBuilder<bool>(
        valueListenable: _focus,
        builder: (_, focus, __) {
          if (_win == null) return _deepToggle();
          final Color c = accent;
          return Row(mainAxisSize: MainAxisSize.min, children: [
            if (!focus) _deepToggle(),
            Tooltip(
              message: focus ? 'Tampilkan linimasa semua zaman' : 'Kembali ke rentang materi',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _setFocus(!focus),
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: focus ? (LabSoft.dark ? Colors.white.withOpacity(0.06) : const Color(0xFFF1F3F7)) : LabSoft.tint(c, 0.16), borderRadius: BorderRadius.circular(15)),
                  child: Text(focus ? 'Semua zaman' : 'Materi', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: focus ? LabSoft.sub : LabSoft.ink(c))),
                ),
              ),
            ),
          ]);
        },
      );

  Widget _deepToggle() => ValueListenableBuilder<bool>(
        valueListenable: _deep,
        builder: (_, deep, __) => IconButton(
                tooltip: deep ? 'Kembali ke sejarah manusia' : 'Waktu dalam (zaman geologi)',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                iconSize: 18,
                onPressed: _toggleDeep,
                icon: Icon(deep ? Icons.account_balance_rounded : Icons.landscape_rounded, color: deep ? accent : LabSoft.sub),
              ),
      );

  Widget _speedStrip() => LabSpeedPill(color: accent, options: _speeds);

  Widget _speedPill() => LabSpeedPill(color: accent, options: _speeds);

  void _toggleDeep() {
    final bool v = !_deep.value;
    _deep.value = v;
    _pick.value = null;
    if (v) {
      _atlasTex.clearRegion();
      if (_zoom > 4) _zoom = 4;
    } else if (year < AtlasEra.human.first.from) {
      _setYear(-3000);
    }
    mutate();
    _bump();
  }

  /// Kontrol waktu dua baris (kepala lembar di HP): tombol & info di atas, linimasa selebar penuh di bawah.
  Widget _controlsCompact() {
    final Color c = accent;
    return ValueListenableBuilder<double>(
      valueListenable: _pN,
      builder: (context, p, _) => Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 36,
            child: Row(children: [
              ValueListenableBuilder<bool>(
                valueListenable: _playing,
                builder: (_, on, __) => Tooltip(
                  message: on ? 'Jeda' : 'Putar perjalanan waktu',
                  child: Material(
                    color: c,
                    shape: const CircleBorder(),
                    child: InkWell(customBorder: const CircleBorder(), onTap: _togglePlay, child: Padding(padding: const EdgeInsets.all(7), child: Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 20))),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(EarthTimeline.formatYear(year), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: LabSoft.ink(c), fontWeight: FontWeight.w600, fontSize: 13)),
                  Text(_eraLabel(EarthTimeline.eraOf(year)), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: LabSoft.sub, fontSize: 10.5)),
                ]),
              ),
              const SizedBox(width: 6),
              _speedPill(),
              const SizedBox(width: 4),
              _rangeToggle(),
            ]),
          ),
          const SizedBox(height: 4),
          _timeSlider(p),
        ],
      ),
    );
  }

  /// HP: globe memenuhi layar, info di lembar yang bisa ditarik (gaya peta).
  Widget _mapLayout() {
    const double headH = 16 + 84 + 50; // pegangan + kontrol 2 baris + tab
    return Stack(children: [
      Positioned.fill(child: _globeCard(full: true)),
      NotificationListener<DraggableScrollableNotification>(
        onNotification: (n) {
          _sheetSize.value = n.extent;
          return false;
        },
        child: DraggableScrollableSheet(
          controller: _sheet,
          initialChildSize: _kSheetMid,
          minChildSize: _kSheetMin,
          maxChildSize: _kSheetMax,
          snap: true,
          snapSizes: const [_kSheetMid],
          builder: (context, sc) => DecoratedBox(
            decoration: BoxDecoration(
              color: LabSoft.dark ? LabSoft.base : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(LabSoft.dark ? 0.5 : 0.18), blurRadius: 20, offset: const Offset(0, -4))],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              child: CustomScrollView(
                controller: sc,
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _SheetHeaderDelegate(
                      headH,
                      ColoredBox(
                        color: LabSoft.dark ? LabSoft.base : Colors.white,
                        child: Column(children: [
                          // pegangan — ketuk untuk berpindah penuh/intip
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _sheetTo(_sheetSize.value > 0.7 ? _kSheetMin : _kSheetMax),
                            child: SizedBox(height: 16, width: double.infinity, child: Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: LabSoft.sub.withOpacity(0.35), borderRadius: BorderRadius.circular(2))))),
                          ),
                          SizedBox(height: 84, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _controlsCompact())),
                          SizedBox(height: 50, child: _tabsBar()),
                        ]),
                      ),
                    ),
                  ),
                  _tabSliver(),
                ],
              ),
            ),
          ),
        ),
      ),
    ]);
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

  List<Widget> _storyTab(HTopic? t) {
    final EraInfo era = EarthTimeline.eraOf(year);
    final Map<String, dynamic>? ev = widget.event;
    // peristiwa "saat ini" = peristiwa terakhir yang tahunnya ≤ tahun slider
    int cur = -1;
    if (t != null) {
      for (int i = 0; i < t.events.length; i++) {
        if (t.events[i].year <= year + 0.5) cur = i;
      }
    }
    final AtlasEra seg = AtlasEra.of(year, AtlasEra.deep);
    final List<DeepEvent> deepEv = year < _humanStart ? DeepEvent.within(seg.from, seg.to) : const <DeepEvent>[];
    return [
      if (!_wide)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _presetRow(),
        ),
      if (deepEv.isNotEmpty)
        _card(children: [
          _label('Peristiwa besar · ${seg.name}', Icons.auto_awesome_rounded, Color(seg.color)),
          for (final DeepEvent d in deepEv)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _openEvent(d, jump: true),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Container(width: 26, height: 26, decoration: BoxDecoration(color: Color(d.color).withOpacity(0.14), borderRadius: BorderRadius.circular(7)), child: Icon(d.icon, size: 14, color: Color(d.color))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(d.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
                      Text(d.when, style: TextStyle(fontSize: 10.5, color: LabSoft.sub)),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 18, color: LabSoft.sub),
                ]),
              ),
            ),
        ]),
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
    ];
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

  List<Widget> _figuresTab(HTopic t) => [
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
      ];

  /// Daftar kerajaan dari atlas (terbesar dulu).
  List<Widget> _atlasRegions(AtlasData d) {
    final List<int> act = d.activeAt(year)..sort((a, b) => d.shapes[b].area.compareTo(d.shapes[a].area));
    final Set<int> seen = <int>{};
    final List<int> rows = <int>[];
    for (final int i in act) {
      if (seen.add(d.shapes[i].polity)) rows.add(i);
    }
    final int shown = math.min(rows.length, 60);
    return [
      _card(children: [
        _label('${rows.length} kerajaan & negara pada ${EarthTimeline.formatYear(year)}', Icons.flag_rounded, accent),
        Text('Ketuk wilayah di globe atau nama di bawah untuk melihat detailnya.', style: TextStyle(fontSize: 11, color: LabSoft.sub)),
        const SizedBox(height: 6),
        for (final int i in rows.take(shown))
          Builder(builder: (context) {
            final AtlasShape sh = d.shapes[i];
            final AtlasPolity pl = d.polities[sh.polity];
            return InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                _pick.value = i;
                _focusShape(sh);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  Container(width: 9, height: 9, decoration: BoxDecoration(color: Color(pl.color), borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 10),
                  Expanded(child: Text(pl.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500))),
                  Text('${atlasYear(pl.from)} – ${atlasYear(pl.to)}', style: TextStyle(fontSize: 10.5, color: LabSoft.sub)),
                ]),
              ),
            );
          }),
        if (rows.length > shown) Padding(padding: const EdgeInsets.only(top: 4), child: Text('+${rows.length - shown} wilayah kecil lainnya di peta', style: TextStyle(fontSize: 10.5, color: LabSoft.sub))),
      ]),
      Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text(AtlasData.credit, style: TextStyle(fontSize: 9.5, color: LabSoft.sub))),
    ];
  }

  List<Widget> _regionsTab() {
    final AtlasData? ad = _atlas;
    if (ad != null && _atlasOn) return _atlasRegions(ad);
    final List<Map<String, dynamic>> active = year >= -3200 ? EarthTimeline.activeAt(year) : const <Map<String, dynamic>>[];
    return [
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
                if (!_wide) _sheetTo(_kSheetMin);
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
    ];
  }

  List<Widget> _quizTab(HTopic? t) {
    final bool teacher = widget.onQuiz != null && GameQuestion.list(widget.event?['quiz']).isNotEmpty;
    final int n = teacher ? GameQuestion.list(widget.event?['quiz']).length : (t?.quiz.length ?? 0);
    return [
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
    ];
  }
}

class _SheetHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double h;
  final Widget child;
  _SheetHeaderDelegate(this.h, this.child);
  @override
  double get maxExtent => h;
  @override
  double get minExtent => h;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => SizedBox.expand(child: child);
  @override
  bool shouldRebuild(covariant _SheetHeaderDelegate o) => o.h != h || o.child != child;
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
    final Rect vis = s.visibleRect(size);
    final Offset c = vis.center + Offset(0, s._full ? 0 : 14) + s._pan;
    final double R = math.min(vis.width, vis.height - (s._full ? 24 : 40)) * (s._full ? 0.44 : 0.40) * s._zoom;
    // bintang
    _stars ??= Float32List.fromList([for (int i = 0; i < 260; i++) math.Random(i * 31 + 7).nextDouble()]);
    final Paint star = Paint()..color = Colors.white.withOpacity(0.55);
    for (int i = 0; i + 1 < _stars!.length; i += 2) {
      canvas.drawCircle(Offset(_stars![i] * size.width, _stars![i + 1] * size.height), 0.6 + (i % 5) * 0.18, star);
    }
    // atmosfer (zaman purba punya pendar sendiri)
    if (!s._deepOn) canvas.drawCircle(c, R * 1.09, Paint()..shader = RadialGradient(colors: const [Color(0x663B82F6), Color(0x003B82F6)], stops: const [0.88, 1]).createShader(Rect.fromCircle(center: c, radius: R * 1.09)));

    final vm.Matrix4 m = vm.Matrix4.identity()
      ..scale(R / surfaceR)
      ..rotateX(s._pitch)
      ..rotateY(s._yaw);
    final Float64List st = m.storage;
    final AtlasData? ad = s._atlas;
    final ui.Image? atlasImg = s._atlasTex.year;
    if (s._atlasOn && ad != null && atlasImg != null) {
      // ---- Atlas: tekstur wilayah kerajaan + label + sorotan
      final vm.Matrix4 am = vm.Matrix4.identity()
        ..scale(R)
        ..rotateX(s._pitch)
        ..rotateY(s._yaw);
      final Float64List ast = am.storage;
      s._view
        ..c = c
        ..R = R
        ..st = ast
        ..visible = vis
        ..valid = true;
      s._atlasGlobe.drawSurface(canvas, c, R, ast, atlasImg);
      final AtlasRegion? rg = s._atlasTex.region;
      if (rg != null && rg.yearKey == s._atlasTex.yearKey && s._zoom >= 2.0) s._atlasGlobe.drawRegion(canvas, c, R, ast, rg);
      final ui.Image? cl = s._deepTex.clouds;
      if (s._clouds.value && cl != null) _paintClouds(canvas, c, R, cl, 0.3);
      AtlasGlobe.drawRim(canvas, c, R);
      final int? pick = s._pick.value;
      if (pick != null && pick < ad.shapes.length) s._atlasGlobe.drawOutline(canvas, c, ast, ad.shapes[pick], Color(ad.polities[ad.shapes[pick].polity].color), R);
      if (s._labels) s._atlasGlobe.drawLabels(canvas, c, R, ast, ad, s._atlasTex.active, vis.deflate(6), selected: pick);
    } else if (s._deepOn) {
      _paintDeep(canvas, c, R, vis);
    } else {
      s._view.valid = false;
      final SubComponent3D? surf = s.earth.getComponentById('earth_surface');
      if (surf == null || surf.vertexCoords.isEmpty) {
        canvas.drawCircle(c, R, Paint()..color = const Color(0xFF0369A1));
      } else {
        _drawSurface(canvas, c, R, st, surf);
      }
    }
    // batas, nama wilayah, zaman es, label geologi (kode papan tulis)
    if (!s._atlasOn && !s._deepOn) ProGlobeOverlay.paint(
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

  /// Awan berputar pelan di atas permukaan (BlendMode.screen: hitam = tembus).
  void _paintClouds(Canvas canvas, Offset c, double R, ui.Image img, double gain, {double yawExtra = 0}) {
    final double t = s._deepTex.clockMs / 1000.0;
    final double r = R * 1.012;
    final vm.Matrix4 m = vm.Matrix4.identity()
      ..scale(r)
      ..rotateX(s._pitch)
      ..rotateY(s._yaw + yawExtra + t * 0.012);
    s._atlasGlobe.drawSurface(canvas, c, r, m.storage, img, gain: gain, night: 0.06, blend: BlendMode.screen);
  }

  /// Zaman purba: benua digambar langsung per lempeng (tanpa tekstur baru saat slider
  /// digeser), awan, pin peristiwa, dan animasi tabrakan dengan kamera bergerak.
  void _paintDeep(Canvas canvas, Offset c0, double R0, Rect vis) {
    final DeepGlobe dg = s._deepTex;
    final DeepLook lk = dg.look;
    final double t = dg.clockMs / 1000.0;
    final double pulse = lk.lava > 0.3 ? 0.5 + 0.5 * math.sin(t * 2.2) : 0.0;
    final double th = s._theia.value;
    final bool theia = th > 0 && th < 1;
    // kamera & reaksi Bumi saat tabrakan Theia
    double R = R0, squash = 0, spin = 0;
    Offset c = c0, earth = c0;
    if (theia) {
      final cam = DeepFxPainter.theiaCam(th);
      R = R0 * cam.zoom;
      c = c0 + cam.offset * R0;
      earth = c + cam.recoil * R;
      squash = cam.squash;
      spin = cam.spin;
    }
    final Offset shake = theia ? DeepFxPainter.theiaShake(th) : Offset.zero;
    canvas.save();
    canvas.translate(shake.dx, shake.dy);
    DeepFxPainter.paintAtmosphere(canvas, earth, R, dg.atmosphere, lavaPulse: pulse);
    if (theia) DeepFxPainter.paintTheiaBack(canvas, earth, R, th);
    final vm.Matrix4 am = vm.Matrix4.identity()
      ..scale(R)
      ..rotateX(s._pitch)
      ..rotateY(s._yaw + spin);
    final Float64List ast = am.storage;
    s._view
      ..c = earth
      ..R = R
      ..st = ast
      ..visible = vis
      ..valid = !theia;
    final Float64List mats = DeepPlates.matricesAt(s.year < 0 ? -s.year / 1e6 : 0);
    // Bumi (bisa gepeng sesaat ketika ditabrak)
    canvas.save();
    if (squash.abs() > 0.002) {
      const double a = -2.30;
      canvas.translate(earth.dx, earth.dy);
      canvas.rotate(a);
      canvas.scale(1 - squash, 1 + squash * 0.5);
      canvas.rotate(-a);
      canvas.translate(-earth.dx, -earth.dy);
    }
    dg.paint(canvas, earth, R, ast, mats, pulse: pulse);
    final ui.Image? cl = dg.clouds;
    if (cl != null && lk.lava < 0.6) _paintClouds(canvas, earth, R, cl, 0.5 * (1 - lk.lava) * (1 - 0.6 * lk.snowball), yawExtra: spin);
    AtlasGlobe.drawRim(canvas, earth, R);
    canvas.restore();
    if (!theia) {
      s._pins = DeepFxPainter.paintPins(canvas, earth, ast, s.year, mats, labels: s._labels, clockMs: dg.clockMs, selected: s._ev.value?.id);
    } else {
      s._pins = const <DeepPinHit>[];
    }
    final double it = s._impact.value;
    final DeepEvent? ie = s._impactEv;
    if (ie != null && it > 0 && it < 1) {
      final (double, double) ll = s.year < -0.5e6 ? DeepPlates.move(mats, ie.plate, ie.lat, ie.lon) : (ie.lat, ie.lon);
      DeepFxPainter.paintImpact(canvas, earth, ast, R, ll, it, eruption: ie.fx == DeepFx.eruption);
    }
    if (theia) DeepFxPainter.paintTheia(canvas, earth, R, th, caption: vis);
    canvas.restore();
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

// ============================================================================
// LINIMASA MATERI: hanya rentang masa materi + titik peristiwanya
// ============================================================================
class _Mark {
  final double year;
  final String title;
  final double? lat, lon;
  const _Mark(this.year, this.title, [this.lat, this.lon]);
}

class _TopicTimeline extends StatelessWidget {
  final ValueListenable<double> year;
  final double from, to;
  final List<_Mark> marks;
  final Color color;
  final bool dark;
  final ValueChanged<double> onYear;
  final ValueChanged<_Mark> onMark;
  const _TopicTimeline({required this.year, required this.from, required this.to, required this.marks, required this.color, required this.dark, required this.onYear, required this.onMark});

  static const double inset = 12;

  double _x(double y, double w) => inset + ((y - from) / (to - from)).clamp(0.0, 1.0) * (w - inset * 2);
  double _y(double x, double w) => from + ((x - inset) / math.max(1, w - inset * 2)).clamp(0.0, 1.0) * (to - from);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final double w = c.maxWidth.isFinite ? c.maxWidth : 320;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            // ketuk dekat titik peristiwa → lompat ke peristiwa itu
            _Mark? best;
            double bd = 16;
            for (final _Mark m in marks) {
              final double dd = (_x(m.year, w) - d.localPosition.dx).abs();
              if (dd < bd) {
                bd = dd;
                best = m;
              }
            }
            if (best != null) {
              onMark(best);
            } else {
              onYear(_y(d.localPosition.dx, w));
            }
          },
          onHorizontalDragStart: (d) => onYear(_y(d.localPosition.dx, w)),
          onHorizontalDragUpdate: (d) => onYear(_y(d.localPosition.dx, w)),
          child: Semantics(
            slider: true,
            label: 'Linimasa materi',
            child: CustomPaint(size: Size(w, 42), painter: _TopicTimelinePainter(this, w)),
          ),
        );
      },
    );
  }
}

class _TopicTimelinePainter extends CustomPainter {
  final _TopicTimeline tl;
  final double w;
  _TopicTimelinePainter(this.tl, this.w) : super(repaint: tl.year);

  String _short(double y) {
    final String s = EarthTimeline.formatYear(y);
    return s.replaceAll(' tahun lalu', ' th lalu');
  }

  @override
  void paint(Canvas canvas, Size size) {
    const double cy = 13, h = 4;
    final Color c = tl.color;
    final Color rest = tl.dark ? Colors.white.withOpacity(0.12) : const Color(0xFF0F172A).withOpacity(0.08);
    final Color sub = tl.dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final double y = tl.year.value;
    final double x0 = _TopicTimeline.inset, x1 = size.width - _TopicTimeline.inset;
    final double x = tl._x(y, size.width);
    canvas.drawRRect(RRect.fromLTRBR(x0 - 2, cy - h / 2, x1 + 2, cy + h / 2, const Radius.circular(h)), Paint()..color = rest);
    canvas.drawRRect(RRect.fromLTRBR(x0 - 2, cy - h / 2, x, cy + h / 2, const Radius.circular(h)), Paint()..color = c.withOpacity(0.85));
    // titik peristiwa
    final Paint passed = Paint()..color = c;
    final Paint ahead = Paint()..color = tl.dark ? const Color(0xFF475569) : const Color(0xFFCBD5E1);
    final Paint hole = Paint()..color = tl.dark ? const Color(0xFF1C2030) : Colors.white;
    _Mark? near;
    double nd = double.infinity;
    for (final _Mark m in tl.marks) {
      final double mx = tl._x(m.year, size.width);
      final bool done = m.year <= y + (tl.to - tl.from) * 0.002;
      canvas.drawCircle(Offset(mx, cy), 4.2, hole);
      canvas.drawCircle(Offset(mx, cy), 3.2, done ? passed : ahead);
      final double d = (m.year - y).abs();
      if (d < nd) {
        nd = d;
        near = m;
      }
    }
    // ibu jari
    canvas.drawCircle(Offset(x, cy + 1), 8, Paint()
      ..color = Colors.black.withOpacity(0.16)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    canvas.drawCircle(Offset(x, cy), 8, hole);
    canvas.drawCircle(Offset(x, cy), 5, Paint()..color = c);
    // label: awal · peristiwa terdekat · akhir
    void label(String s, double at, TextAlign align, Color col, {FontWeight fw = FontWeight.w400, double maxW = 120}) {
      final TextPainter tp = TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontSize: 9.5, color: col, fontWeight: fw)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxW);
      double lx = align == TextAlign.left ? at : (align == TextAlign.right ? at - tp.width : at - tp.width / 2);
      lx = lx.clamp(0.0, math.max(0.0, size.width - tp.width));
      tp.paint(canvas, Offset(lx, cy + 11));
    }

    final double third = size.width / 3.4;
    label(_short(tl.from), 0, TextAlign.left, sub, maxW: third);
    label(_short(tl.to), size.width, TextAlign.right, sub, maxW: third);
    final _Mark? n = near;
    if (n != null && (n.year - y).abs() <= (tl.to - tl.from) * 0.03) {
      label(n.title, tl._x(n.year, size.width), TextAlign.center, tl.dark ? const Color(0xFFE5E9F0) : const Color(0xFF1F2937), fw: FontWeight.w500, maxW: third * 1.1);
    }
  }

  @override
  bool shouldRepaint(covariant _TopicTimelinePainter o) => o.tl.from != tl.from || o.tl.to != tl.to || o.tl.dark != tl.dark || o.w != w || o.tl.marks != tl.marks;
}
