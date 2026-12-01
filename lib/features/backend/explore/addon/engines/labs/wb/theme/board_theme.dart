// ============================================================================
// BOARD THEME — tema papan profesional, pola latar, dan token desain UI
// ----------------------------------------------------------------------------
//  • 7 tema papan (Slate, Grafit, Papan Kapur, Cetak Biru, Kertas, Krem, Kontras Tinggi)
//  • 10 pola latar tak terbatas (titik, kotak, kertas milimeter, bergaris, garis tegak
//    bersambung 4 garis, isometrik, polar, bidang kartesius bernomor, heksagon, polos)
//  • Ink adaptif: tinta putih otomatis menjadi gelap di papan terang
//  • Token desain + widget kecil (ProPanel, ProIconButton, ProChip, ProSectionHeader)
// ============================================================================

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

// ----------------------------------------------------------------------------
// TEMA PAPAN
// ----------------------------------------------------------------------------
class BoardTheme {
  final String id;
  final String name;
  final bool isDark;
  final Color background;
  final Color backgroundEdge; // warna tepi (vinyet)
  final Color gridMinor;
  final Color gridMajor;
  final Color axis;
  final Color ink; // tinta default
  final Color accent;
  final Color surface; // panel / dok
  final Color surfaceBorder;
  final Color textPrimary;
  final Color textSecondary;
  final bool chalkTexture;

  const BoardTheme({
    required this.id,
    required this.name,
    required this.isDark,
    required this.background,
    required this.backgroundEdge,
    required this.gridMinor,
    required this.gridMajor,
    required this.axis,
    required this.ink,
    required this.accent,
    required this.surface,
    required this.surfaceBorder,
    required this.textPrimary,
    required this.textSecondary,
    this.chalkTexture = false,
  });

  /// Palet tinta yang serasi dengan tema (ditampilkan di pemilih warna).
  List<Color> get inkPalette => isDark
      ? const [Color(0xFFF8FAFC), Color(0xFFFDE047), Color(0xFF38BDF8), Color(0xFF4ADE80), Color(0xFFF87171), Color(0xFFFB923C), Color(0xFFC084FC), Color(0xFFF472B6)]
      : const [Color(0xFF0F172A), Color(0xFF1D4ED8), Color(0xFFB91C1C), Color(0xFF15803D), Color(0xFFC2410C), Color(0xFF7E22CE), Color(0xFF0E7490), Color(0xFF64748B)];
}

class BoardThemes {
  static const BoardTheme slate = BoardTheme(
    id: 'slate',
    name: 'Slate',
    isDark: true,
    background: Color(0xFF0F172A),
    backgroundEdge: Color(0xFF0A0F1D),
    gridMinor: Color(0x14FFFFFF),
    gridMajor: Color(0x29FFFFFF),
    axis: Color(0x8C38BDF8),
    ink: Color(0xFFF8FAFC),
    accent: Color(0xFF38BDF8),
    surface: Color(0xF0111827),
    surfaceBorder: Color(0x1FFFFFFF),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFF94A3B8),
  );

  static const BoardTheme graphite = BoardTheme(
    id: 'graphite',
    name: 'Grafit',
    isDark: true,
    background: Color(0xFF16181D),
    backgroundEdge: Color(0xFF0C0D10),
    gridMinor: Color(0x12FFFFFF),
    gridMajor: Color(0x24FFFFFF),
    axis: Color(0x80A3E635),
    ink: Color(0xFFF5F5F5),
    accent: Color(0xFFA3E635),
    surface: Color(0xF01C1E24),
    surfaceBorder: Color(0x1AFFFFFF),
    textPrimary: Color(0xFFF5F5F5),
    textSecondary: Color(0xFF9CA3AF),
  );

  static const BoardTheme chalkboard = BoardTheme(
    id: 'chalk',
    name: 'Papan Kapur',
    isDark: true,
    background: Color(0xFF1F3A2E),
    backgroundEdge: Color(0xFF14261E),
    gridMinor: Color(0x14FFFFFF),
    gridMajor: Color(0x26FFFFFF),
    axis: Color(0x99FEF08A),
    ink: Color(0xFFF3F4EE),
    accent: Color(0xFFFDE68A),
    surface: Color(0xF0182C23),
    surfaceBorder: Color(0x1FFFFFFF),
    textPrimary: Color(0xFFF3F4EE),
    textSecondary: Color(0xFFB7C7BC),
    chalkTexture: true,
  );

  static const BoardTheme blueprint = BoardTheme(
    id: 'blueprint',
    name: 'Cetak Biru',
    isDark: true,
    background: Color(0xFF0B3B75),
    backgroundEdge: Color(0xFF072A55),
    gridMinor: Color(0x1FBFDBFE),
    gridMajor: Color(0x40BFDBFE),
    axis: Color(0xCCFFFFFF),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFF93C5FD),
    surface: Color(0xF00A2F5E),
    surfaceBorder: Color(0x33BFDBFE),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFBFDBFE),
  );

  static const BoardTheme paper = BoardTheme(
    id: 'paper',
    name: 'Kertas Putih',
    isDark: false,
    background: Color(0xFFFCFCFA),
    backgroundEdge: Color(0xFFF1F1EC),
    gridMinor: Color(0x140F172A),
    gridMajor: Color(0x260F172A),
    axis: Color(0xB32563EB),
    ink: Color(0xFF0F172A),
    accent: Color(0xFF2563EB),
    surface: Color(0xF5FFFFFF),
    surfaceBorder: Color(0x1F0F172A),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF64748B),
  );

  static const BoardTheme cream = BoardTheme(
    id: 'cream',
    name: 'Krem (nyaman di mata)',
    isDark: false,
    background: Color(0xFFF7F2E7),
    backgroundEdge: Color(0xFFEDE5D3),
    gridMinor: Color(0x1A5B4636),
    gridMajor: Color(0x2E5B4636),
    axis: Color(0xB3B45309),
    ink: Color(0xFF292524),
    accent: Color(0xFFB45309),
    surface: Color(0xF5FFFBF2),
    surfaceBorder: Color(0x24292524),
    textPrimary: Color(0xFF292524),
    textSecondary: Color(0xFF78716C),
  );

  static const BoardTheme highContrast = BoardTheme(
    id: 'contrast',
    name: 'Kontras Tinggi',
    isDark: true,
    background: Color(0xFF000000),
    backgroundEdge: Color(0xFF000000),
    gridMinor: Color(0x1FFFFFFF),
    gridMajor: Color(0x40FFFFFF),
    axis: Color(0xFFFFFF00),
    ink: Color(0xFFFFFFFF),
    accent: Color(0xFFFFFF00),
    surface: Color(0xFF0A0A0A),
    surfaceBorder: Color(0x66FFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFD4D4D4),
  );

  /// Tema lembut untuk Skulhub — mengikuti mode terang aplikasi.
  static const BoardTheme skulLight = BoardTheme(
    id: 'skul_light',
    name: 'Skulhub Terang',
    isDark: false,
    background: Color(0xFFF5F7FB),
    backgroundEdge: Color(0xFFEEF2F8),
    gridMinor: Color(0x0F0F172A),
    gridMajor: Color(0x1F0F172A),
    axis: Color(0x99475569),
    ink: Color(0xFF1F2937),
    accent: Color(0xFF4F6BED),
    surface: Color(0xFFFFFFFF),
    surfaceBorder: Color(0x120F172A),
    textPrimary: Color(0xFF1F2937),
    textSecondary: Color(0xFF64748B),
  );

  /// Tema lembut untuk Skulhub — mengikuti mode gelap aplikasi.
  static const BoardTheme skulDark = BoardTheme(
    id: 'skul_dark',
    name: 'Skulhub Gelap',
    isDark: true,
    background: Color(0xFF12141C),
    backgroundEdge: Color(0xFF0D0F15),
    gridMinor: Color(0x12FFFFFF),
    gridMajor: Color(0x24FFFFFF),
    axis: Color(0x8C94A3B8),
    ink: Color(0xFFF1F5F9),
    accent: Color(0xFF7C93F5),
    surface: Color(0xFF1C2030),
    surfaceBorder: Color(0x14FFFFFF),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFF94A3B8),
  );

  static const List<BoardTheme> all = [slate, graphite, chalkboard, blueprint, paper, cream, highContrast];

  static BoardTheme byId(String id) => all.firstWhere((t) => t.id == id, orElse: () => slate);
}

// ----------------------------------------------------------------------------
// POLA LATAR
// ----------------------------------------------------------------------------
enum BoardPattern { none, dots, grid, graphPaper, ruled, handwriting, isometric, polar, cartesian, hexagon }

extension BoardPatternInfo on BoardPattern {
  static const Map<BoardPattern, String> _labels = {
    BoardPattern.none: 'Polos',
    BoardPattern.dots: 'Titik',
    BoardPattern.grid: 'Kotak',
    BoardPattern.graphPaper: 'Kertas Milimeter',
    BoardPattern.ruled: 'Bergaris (Buku Tulis)',
    BoardPattern.handwriting: 'Garis Tegak Bersambung',
    BoardPattern.isometric: 'Isometrik (Bangun Ruang)',
    BoardPattern.polar: 'Koordinat Polar',
    BoardPattern.cartesian: 'Bidang Kartesius',
    BoardPattern.hexagon: 'Heksagon (Kimia)',
  };
  static const Map<BoardPattern, IconData> _icons = {
    BoardPattern.none: Icons.crop_square_rounded,
    BoardPattern.dots: Icons.more_horiz_rounded,
    BoardPattern.grid: Icons.grid_on_rounded,
    BoardPattern.graphPaper: Icons.grid_4x4_rounded,
    BoardPattern.ruled: Icons.notes_rounded,
    BoardPattern.handwriting: Icons.edit_note_rounded,
    BoardPattern.isometric: Icons.change_history_rounded,
    BoardPattern.polar: Icons.track_changes_rounded,
    BoardPattern.cartesian: Icons.show_chart_rounded,
    BoardPattern.hexagon: Icons.hexagon_outlined,
  };
  static const Map<BoardPattern, String> _suggest = {
    BoardPattern.graphPaper: 'Matematika & Fisika',
    BoardPattern.cartesian: 'Matematika & Fisika',
    BoardPattern.polar: 'Matematika & Fisika',
    BoardPattern.ruled: 'Bahasa',
    BoardPattern.handwriting: 'Bahasa',
    BoardPattern.isometric: 'Geometri ruang',
    BoardPattern.hexagon: 'Kimia organik',
  };

  String get label => _labels[this] ?? name;
  IconData get icon => _icons[this] ?? Icons.crop_square_rounded;

  /// Mapel yang paling cocok (ditampilkan sebagai petunjuk).
  String get suggestedFor => _suggest[this] ?? 'Semua mapel';
}

// ----------------------------------------------------------------------------
// PENGATURAN PAPAN (GetX)
// ----------------------------------------------------------------------------
class BoardSettings extends GetxController {
  static BoardSettings get to => Get.isRegistered<BoardSettings>() ? Get.find<BoardSettings>() : Get.put(BoardSettings(), permanent: true);

  final Rx<BoardTheme> theme = BoardThemes.slate.obs;
  final Rx<BoardPattern> pattern = BoardPattern.dots.obs;

  /// Jarak dasar pola (piksel dunia). 20 px = 1 satuan grafik di GeometryHelper.
  final RxDouble spacing = 20.0.obs;
  final RxBool vignette = true.obs;
  final RxBool adaptiveInk = true.obs;

  /// Satuan yang ditampilkan pada bidang kartesius (1 satuan = 20 px).
  final RxDouble unitPx = 20.0.obs;

  void applyTheme(BoardTheme t) => theme.value = t;
  void applyPattern(BoardPattern p) => pattern.value = p;

  Map<String, dynamic> toJson() => {'theme': theme.value.id, 'pattern': pattern.value.name, 'spacing': spacing.value, 'vignette': vignette.value, 'adaptiveInk': adaptiveInk.value};

  void loadJson(Map<String, dynamic>? json) {
    if (json == null) return;
    theme.value = BoardThemes.byId((json['theme'] ?? 'slate').toString());
    final String pn = (json['pattern'] ?? 'dots').toString();
    pattern.value = BoardPattern.values.firstWhere((p) => p.name == pn, orElse: () => BoardPattern.dots);
    spacing.value = (json['spacing'] as num? ?? 20).toDouble();
    vignette.value = json['vignette'] as bool? ?? true;
    adaptiveInk.value = json['adaptiveInk'] as bool? ?? true;
  }
}

// ----------------------------------------------------------------------------
// TINTA ADAPTIF
// ----------------------------------------------------------------------------
class BoardInk {
  /// Di papan terang, tinta yang terlalu terang (mis. putih default) diganti tinta tema
  /// agar tulisan lama tetap terbaca. Di papan gelap, tinta yang terlalu gelap dicerahkan.
  static Color adapt(Color c) {
    if (!Get.isRegistered<BoardSettings>()) return c;
    final BoardSettings s = Get.find<BoardSettings>();
    if (!s.adaptiveInk.value) return c;
    final BoardTheme t = s.theme.value;
    final double lum = c.computeLuminance();
    if (!t.isDark && lum > 0.80) {
      return t.ink.withAlpha(c.alpha);
    }
    if (t.isDark && lum < 0.035) {
      return t.ink.withAlpha(c.alpha);
    }
    return c;
  }
}

// ----------------------------------------------------------------------------
// PAINTER LATAR (ruang layar, tak terbatas, dengan level-of-detail)
// ----------------------------------------------------------------------------
class BoardBackgroundPainter extends CustomPainter {
  final BoardTheme theme;
  final BoardPattern pattern;
  final Offset canvasOffset;
  final double canvasScale;
  final double spacing;
  final bool vignette;
  final double unitPx;

  BoardBackgroundPainter({required this.theme, required this.pattern, required this.canvasOffset, required this.canvasScale, this.spacing = 20, this.vignette = true, this.unitPx = 20});

  // Koordinat dunia -> layar
  double _sx(double wx) => wx * canvasScale + canvasOffset.dx;
  double _sy(double wy) => wy * canvasScale + canvasOffset.dy;
  double _wx(double sx) => (sx - canvasOffset.dx) / canvasScale;
  double _wy(double sy) => (sy - canvasOffset.dy) / canvasScale;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect full = Offset.zero & size;
    canvas.drawRect(full, Paint()..color = theme.background);
    if (theme.chalkTexture) _paintChalkTexture(canvas, size);

    switch (pattern) {
      case BoardPattern.none:
        break;
      case BoardPattern.dots:
        _paintDots(canvas, size);
        break;
      case BoardPattern.grid:
        _paintGrid(canvas, size, spacing, 5);
        break;
      case BoardPattern.graphPaper:
        _paintGrid(canvas, size, spacing / 4, 4, extraMajorEvery: 20);
        break;
      case BoardPattern.ruled:
        _paintRuled(canvas, size);
        break;
      case BoardPattern.handwriting:
        _paintHandwriting(canvas, size);
        break;
      case BoardPattern.isometric:
        _paintIsometric(canvas, size);
        break;
      case BoardPattern.polar:
        _paintPolar(canvas, size);
        break;
      case BoardPattern.cartesian:
        _paintGrid(canvas, size, spacing, 5);
        _paintCartesianAxes(canvas, size);
        break;
      case BoardPattern.hexagon:
        _paintHexagon(canvas, size);
        break;
    }

    if (vignette) {
      final double r = math.sqrt(size.width * size.width + size.height * size.height) * 0.62;
      canvas.drawRect(
        full,
        Paint()..shader = ui.Gradient.radial(full.center, r, [theme.background.withOpacity(0.0), theme.backgroundEdge.withOpacity(theme.isDark ? 0.85 : 0.6)], const [0.55, 1.0]),
      );
    }
  }

  void _paintChalkTexture(Canvas canvas, Size size) {
    // Noda kapur halus yang menempel pada dunia (ikut bergeser saat pan)
    final Paint p = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28);
    const double tile = 900;
    final double s = tile * canvasScale;
    if (s < 50) return;
    final int ix0 = (_wx(0) / tile).floor() - 1, ix1 = (_wx(size.width) / tile).ceil();
    final int iy0 = (_wy(0) / tile).floor() - 1, iy1 = (_wy(size.height) / tile).ceil();
    for (int ix = ix0; ix <= ix1; ix++) {
      for (int iy = iy0; iy <= iy1; iy++) {
        final math.Random r2 = math.Random(ix * 73856093 ^ iy * 19349663);
        for (int k = 0; k < 5; k++) {
          final double wx = (ix + r2.nextDouble()) * tile;
          final double wy = (iy + r2.nextDouble()) * tile;
          final double rad = (80 + r2.nextDouble() * 220) * canvasScale;
          p.color = Colors.white.withOpacity(0.012 + r2.nextDouble() * 0.018);
          canvas.drawCircle(Offset(_sx(wx), _sy(wy)), rad, p);
        }
      }
    }
  }

  /// Menentukan jarak efektif (menggandakan bila terlalu rapat di layar).
  double _lod(double step, {double minPx = 9}) {
    double s = step;
    while (s * canvasScale < minPx) {
      s *= 2;
    }
    return s;
  }

  void _paintDots(Canvas canvas, Size size) {
    final double step = _lod(spacing, minPx: 12);
    final int ix0 = (_wx(0) / step).floor(), ix1 = (_wx(size.width) / step).ceil();
    final int iy0 = (_wy(0) / step).floor(), iy1 = (_wy(size.height) / step).ceil();
    final List<Offset> minor = <Offset>[];
    final List<Offset> major = <Offset>[];
    for (int ix = ix0; ix <= ix1; ix++) {
      final bool mx = ix % 5 == 0;
      final double sx = _sx(ix * step);
      for (int iy = iy0; iy <= iy1; iy++) {
        final bool my = iy % 5 == 0;
        (mx && my ? major : minor).add(Offset(sx, _sy(iy * step)));
      }
    }
    final double dotR = (1.15 * math.sqrt(canvasScale)).clamp(0.8, 2.2);
    canvas.drawPoints(
      ui.PointMode.points,
      minor,
      Paint()
        ..color = theme.gridMajor
        ..strokeWidth = dotR * 2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPoints(
      ui.PointMode.points,
      major,
      Paint()
        ..color = theme.gridMajor.withOpacity((theme.gridMajor.opacity * 1.8).clamp(0.0, 1.0))
        ..strokeWidth = dotR * 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintGrid(Canvas canvas, Size size, double baseStep, int majorEvery, {int? extraMajorEvery}) {
    final double step = _lod(baseStep, minPx: 7);
    final int ix0 = (_wx(0) / step).floor(), ix1 = (_wx(size.width) / step).ceil();
    final int iy0 = (_wy(0) / step).floor(), iy1 = (_wy(size.height) / step).ceil();
    final Paint minor = Paint()
      ..color = theme.gridMinor
      ..strokeWidth = 1;
    final Paint major = Paint()
      ..color = theme.gridMajor
      ..strokeWidth = 1.1;
    final Paint extra = Paint()
      ..color = theme.gridMajor.withOpacity((theme.gridMajor.opacity * 1.7).clamp(0.0, 1.0))
      ..strokeWidth = 1.4;
    final double majorStep = baseStep * majorEvery;
    final double extraStep = extraMajorEvery != null ? baseStep * extraMajorEvery : double.infinity;
    bool isMultiple(double v, double of) => of.isFinite && ((v / of) - (v / of).roundToDouble()).abs() < 1e-6;
    for (int ix = ix0; ix <= ix1; ix++) {
      final double wx = ix * step;
      final double sx = _sx(wx).roundToDouble() + 0.5;
      final Paint p = isMultiple(wx, extraStep) ? extra : (isMultiple(wx, majorStep) ? major : minor);
      canvas.drawLine(Offset(sx, 0), Offset(sx, size.height), p);
    }
    for (int iy = iy0; iy <= iy1; iy++) {
      final double wy = iy * step;
      final double sy = _sy(wy).roundToDouble() + 0.5;
      final Paint p = isMultiple(wy, extraStep) ? extra : (isMultiple(wy, majorStep) ? major : minor);
      canvas.drawLine(Offset(0, sy), Offset(size.width, sy), p);
    }
  }

  void _paintRuled(Canvas canvas, Size size) {
    final double step = spacing * 1.6;
    if (step * canvasScale < 5) return;
    final double y0 = (_wy(0) / step).floorToDouble() * step;
    final double y1 = _wy(size.height);
    final Paint line = Paint()
      ..color = theme.isDark ? const Color(0x3360A5FA) : const Color(0x552563EB)
      ..strokeWidth = 1;
    for (double wy = y0; wy <= y1; wy += step) {
      final double sy = _sy(wy).roundToDouble() + 0.5;
      canvas.drawLine(Offset(0, sy), Offset(size.width, sy), line);
    }
    // garis margin merah setiap 1200 px dunia
    final Paint margin = Paint()
      ..color = const Color(0x66EF4444)
      ..strokeWidth = 1.4;
    const double page = 1200;
    final int i0 = (_wx(0) / page).floor(), i1 = (_wx(size.width) / page).ceil();
    for (int i = i0; i <= i1; i++) {
      final double sx = _sx(i * page + 80);
      canvas.drawLine(Offset(sx, 0), Offset(sx, size.height), margin);
    }
  }

  /// Buku "garis tegak bersambung" (4 garis: atas, tengah atas, tengah bawah/garis dasar, bawah).
  void _paintHandwriting(Canvas canvas, Size size) {
    final double band = spacing * 0.9; // tinggi tiap pita
    final double groupH = band * 3 + band * 1.6; // 3 pita + spasi antar baris
    if (band * canvasScale < 3) return;
    final double y0 = (_wy(0) / groupH).floorToDouble() * groupH;
    final double y1 = _wy(size.height);
    final Paint outer = Paint()
      ..color = theme.isDark ? const Color(0x4D93C5FD) : const Color(0x662563EB)
      ..strokeWidth = 1;
    final Paint base = Paint()
      ..color = theme.isDark ? const Color(0x80F87171) : const Color(0x99DC2626)
      ..strokeWidth = 1.2;
    final Paint mid = Paint()
      ..color = theme.isDark ? const Color(0x3393C5FD) : const Color(0x4D2563EB)
      ..strokeWidth = 1;
    for (double g = y0; g <= y1; g += groupH) {
      final double top = g;
      final List<double> ys = [top, top + band, top + band * 2, top + band * 3];
      for (int k = 0; k < 4; k++) {
        final double sy = _sy(ys[k]).roundToDouble() + 0.5;
        canvas.drawLine(Offset(0, sy), Offset(size.width, sy), k == 2 ? base : (k == 1 ? mid : outer));
      }
    }
    // garis miring bantu 65° untuk huruf tegak bersambung (sangat tipis)
    if (band * canvasScale > 10) {
      final Paint slant = Paint()
        ..color = theme.gridMinor
        ..strokeWidth = 1;
      final double dxStep = band * 2.2 * canvasScale;
      final double h = size.height;
      final double shift = h / math.tan(65 * math.pi / 180);
      for (double sx = (canvasOffset.dx % dxStep) - shift; sx < size.width + shift; sx += dxStep) {
        canvas.drawLine(Offset(sx, h), Offset(sx + shift, 0), slant);
      }
    }
  }

  void _paintIsometric(Canvas canvas, Size size) {
    final double step = _lod(spacing * 1.5, minPx: 10);
    final Paint p = Paint()
      ..color = theme.gridMinor
      ..strokeWidth = 1;
    final Paint pv = Paint()
      ..color = theme.gridMajor
      ..strokeWidth = 1;
    final double h = step * math.sqrt(3) / 2; // jarak antar garis sejajar 30°
    final double x0 = _wx(0), x1 = _wx(size.width), y0 = _wy(0), y1 = _wy(size.height);
    // garis tegak
    final double colStep = h;
    for (double wx = (x0 / colStep).floorToDouble() * colStep; wx <= x1; wx += colStep) {
      canvas.drawLine(Offset(_sx(wx), 0), Offset(_sx(wx), size.height), pv);
    }
    // garis miring ±30°: y = ±tan30·x + k·step
    final double t30 = math.tan(math.pi / 6);
    for (final double sign in const [1.0, -1.0]) {
      final double kMin = ((y0 - sign * t30 * (sign > 0 ? x1 : x0)) / step).floorToDouble() - 1;
      final double kMax = ((y1 - sign * t30 * (sign > 0 ? x0 : x1)) / step).ceilToDouble() + 1;
      for (double k = kMin; k <= kMax; k++) {
        final double c = k * step;
        canvas.drawLine(Offset(_sx(x0), _sy(sign * t30 * x0 + c)), Offset(_sx(x1), _sy(sign * t30 * x1 + c)), p);
      }
    }
  }

  void _paintPolar(Canvas canvas, Size size) {
    final Offset o = Offset(_sx(0), _sy(0));
    final double ringStep = _lod(spacing * 2, minPx: 14);
    final double maxR = [o, o - Offset(size.width, 0), o - Offset(0, size.height), o - Offset(size.width, size.height)].map((v) => v.distance).reduce((a, b) => math.max(a, b)) / canvasScale;
    final Paint ring = Paint()
      ..color = theme.gridMinor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final Paint ringMajor = Paint()
      ..color = theme.gridMajor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    int i = 1;
    for (double r = ringStep; r <= maxR; r += ringStep, i++) {
      canvas.drawCircle(o, r * canvasScale, i % 5 == 0 ? ringMajor : ring);
    }
    for (int deg = 0; deg < 360; deg += 15) {
      final double a = deg * math.pi / 180;
      final Offset end = o + Offset(math.cos(a), -math.sin(a)) * (maxR * canvasScale);
      canvas.drawLine(
        o,
        end,
        deg % 90 == 0
            ? (Paint()
                ..color = theme.axis
                ..strokeWidth = 1.4)
            : (deg % 30 == 0 ? ringMajor : ring),
      );
      if (deg % 30 == 0) {
        final Offset lp = o + Offset(math.cos(a), -math.sin(a)) * (ringStep * 5.6 * canvasScale);
        _label(canvas, '$deg°', lp, theme.textSecondary, 10);
      }
    }
  }

  void _paintCartesianAxes(Canvas canvas, Size size) {
    final double ox = _sx(0), oy = _sy(0);
    final Paint axis = Paint()
      ..color = theme.axis
      ..strokeWidth = 1.6;
    if (ox >= -2 && ox <= size.width + 2) canvas.drawLine(Offset(ox, 0), Offset(ox, size.height), axis);
    if (oy >= -2 && oy <= size.height + 2) canvas.drawLine(Offset(0, oy), Offset(size.width, oy), axis);
    // label angka adaptif
    final double unitScreen = unitPx * canvasScale;
    double labelEvery = 1;
    while (labelEvery * unitScreen < 42) {
      labelEvery = labelEvery == 1 ? 2 : (labelEvery == 2 ? 5 : labelEvery * 2);
    }
    final double xStart = (_wx(0) / unitPx / labelEvery).floorToDouble() * labelEvery;
    final double xEnd = _wx(size.width) / unitPx;
    final double lblY = oy.clamp(14.0, size.height - 6.0).toDouble();
    for (double u = xStart; u <= xEnd; u += labelEvery) {
      if (u.abs() < 1e-9) continue;
      final double sx = _sx(u * unitPx);
      canvas.drawLine(Offset(sx, lblY - 4), Offset(sx, lblY + 4), axis);
      _label(canvas, _fmt(u), Offset(sx, lblY + 12), theme.textSecondary, 10.5);
    }
    final double yStart = (_wy(0) / unitPx / labelEvery).floorToDouble() * labelEvery;
    final double yEnd = _wy(size.height) / unitPx;
    final double lblX = ox.clamp(18.0, size.width - 18.0).toDouble();
    for (double u = yStart; u <= yEnd; u += labelEvery) {
      if (u.abs() < 1e-9) continue;
      final double sy = _sy(u * unitPx);
      canvas.drawLine(Offset(lblX - 4, sy), Offset(lblX + 4, sy), axis);
      _label(canvas, _fmt(-u), Offset(lblX - 16, sy), theme.textSecondary, 10.5);
    }
    if (ox > 0 && ox < size.width && oy > 0 && oy < size.height) {
      _label(canvas, 'O', Offset(ox - 10, oy + 11), theme.textSecondary, 11);
      _label(canvas, 'x', Offset(size.width - 12, oy - 12), theme.axis, 13);
      _label(canvas, 'y', Offset(ox + 12, 12), theme.axis, 13);
    }
  }

  void _paintHexagon(Canvas canvas, Size size) {
    final double r = _lod(spacing * 1.2, minPx: 9);
    final double w = r * math.sqrt(3);
    final double vStep = r * 1.5;
    final Paint p = Paint()
      ..color = theme.gridMinor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final int row0 = (_wy(0) / vStep).floor() - 1, row1 = (_wy(size.height) / vStep).ceil() + 1;
    final int col0 = (_wx(0) / w).floor() - 1, col1 = (_wx(size.width) / w).ceil() + 1;
    final Path path = Path();
    for (int row = row0; row <= row1; row++) {
      final double offX = row.isOdd ? w / 2 : 0;
      for (int col = col0; col <= col1; col++) {
        final double cx = col * w + offX, cy = row * vStep;
        for (int k = 0; k < 6; k++) {
          final double a = math.pi / 6 + k * math.pi / 3;
          final Offset pt = Offset(_sx(cx + r * math.cos(a)), _sy(cy + r * math.sin(a)));
          if (k == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
      }
    }
    canvas.drawPath(path, p);
  }

  String _fmt(double v) {
    if ((v - v.roundToDouble()).abs() < 1e-9) return v.round().toString();
    return v.toStringAsFixed(1);
  }

  void _label(Canvas canvas, String text, Offset center, Color color, double size) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w600, fontFeatures: const [ui.FontFeature.tabularFigures()]),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant BoardBackgroundPainter o) => o.theme.id != theme.id || o.pattern != pattern || o.canvasOffset != canvasOffset || o.canvasScale != canvasScale || o.spacing != spacing || o.vignette != vignette || o.unitPx != unitPx;
}

/// Widget latar siap pakai: taruh paling bawah di Stack (di luar Transform kanvas).
class BoardBackground extends StatelessWidget {
  final Offset canvasOffset;
  final double canvasScale;
  const BoardBackground({super.key, required this.canvasOffset, required this.canvasScale});

  @override
  Widget build(BuildContext context) {
    final BoardSettings s = BoardSettings.to;
    return Obx(
      () => RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: BoardBackgroundPainter(theme: s.theme.value, pattern: s.pattern.value, canvasOffset: canvasOffset, canvasScale: canvasScale, spacing: s.spacing.value, vignette: s.vignette.value, unitPx: s.unitPx.value),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------------
// TOKEN DESAIN & WIDGET UI PROFESIONAL
// ----------------------------------------------------------------------------
class ProTokens {
  static const double radiusS = 8;
  static const double radiusM = 12;
  static const double radiusL = 18;
  static const double gap = 8;

  /// Di aplikasi whiteboard: tema papan pilihan guru. Di Skulhub (tanpa
  /// BoardSettings): mengikuti tema terang/gelap aplikasi lewat [appDark].
  static BoardTheme get t => Get.isRegistered<BoardSettings>() ? Get.find<BoardSettings>().theme.value : (appDark ? BoardThemes.skulDark : BoardThemes.skulLight);

  /// Diisi otomatis dari tema aplikasi (LabSoft.sync / ProFullScreen).
  static bool appDark = false;

  /// Deteksi gelap dari tema aktif; juga memeriksa kecerahan latar, untuk
  /// berjaga-jaga bila tema gelap aplikasi tidak menyetel `brightness`.
  static bool isDarkTheme(ThemeData th) => th.brightness == Brightness.dark || th.scaffoldBackgroundColor.computeLuminance() < 0.18;

  static void syncApp(BuildContext context) => appDark = isDarkTheme(Theme.of(context));

  /// Layar sempit (HP) → tampilan ringkas.
  static bool compact(BuildContext context) => MediaQuery.of(context).size.width < 600;

  static TextStyle title(BuildContext c) => TextStyle(color: t.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w600);
  static TextStyle body(BuildContext c) => TextStyle(color: t.textPrimary, fontSize: 13, height: 1.4);
  static TextStyle caption(BuildContext c) => TextStyle(color: t.textSecondary, fontSize: 11.5, height: 1.35);
  static TextStyle mono(BuildContext c) => TextStyle(color: t.textPrimary, fontSize: 13, fontFamily: 'monospace', fontFeatures: const [ui.FontFeature.tabularFigures()]);

  /// ThemeData Material 3 yang serasi dengan tema papan — bungkus panel/dialog dengan Theme(data: ...)
  static ThemeData materialTheme(BoardTheme bt) {
    final ColorScheme scheme = ColorScheme.fromSeed(seedColor: bt.accent, brightness: bt.isDark ? Brightness.dark : Brightness.light).copyWith(surface: bt.surface.withOpacity(1), primary: bt.accent, onSurface: bt.textPrimary);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bt.background,
      dividerColor: bt.surfaceBorder,
      textTheme: Typography.material2021(platform: TargetPlatform.android).englishLike.apply(bodyColor: bt.textPrimary, displayColor: bt.textPrimary),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bt.isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(radiusM), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(radiusM), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusM),
          borderSide: BorderSide(color: bt.accent.withOpacity(0.5), width: 1.2),
        ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        hintStyle: TextStyle(fontSize: 12.5, color: bt.textSecondary.withOpacity(0.8)),
        labelStyle: TextStyle(fontSize: 12.5, color: bt.textSecondary),
      ),
      sliderTheme: SliderThemeData(activeTrackColor: bt.accent, thumbColor: bt.accent, inactiveTrackColor: bt.accent.withOpacity(0.18), overlayColor: bt.accent.withOpacity(0.12), trackHeight: 3),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: bt.accent,
          foregroundColor: bt.isDark ? const Color(0xFF0B1220) : Colors.white,
          elevation: 0,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusM)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: bt.textPrimary,
          backgroundColor: bt.surface,
          side: BorderSide(color: bt.isDark ? Colors.white.withOpacity(0.10) : const Color(0x1A0F172A)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusM)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: bt.accent,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: bt.surface,
        selectedColor: bt.accent.withOpacity(0.2),
        labelStyle: TextStyle(color: bt.textPrimary, fontSize: 12),
        side: BorderSide.none,
        shape: const StadiumBorder(),
      ),
      dividerTheme: DividerThemeData(color: bt.surfaceBorder, thickness: 1, space: 1),
    );
  }
}

/// Kartu panel kaca-buram minimalis.
class ProPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;
  const ProPanel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.width, this.height});

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return ClipRRect(
      borderRadius: BorderRadius.circular(ProTokens.radiusL),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(ProTokens.radiusL),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(t.isDark ? 0.40 : 0.08), blurRadius: 30, offset: const Offset(0, 12))],
          ),
          child: child,
        ),
      ),
    );
  }
}

class ProIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  final double size;
  const ProIconButton({super.key, required this.icon, required this.tooltip, this.onTap, this.active = false, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: Material(
        color: active ? t.accent.withOpacity(0.18) : Colors.transparent,
        borderRadius: BorderRadius.circular(ProTokens.radiusM),
        child: InkWell(
          borderRadius: BorderRadius.circular(ProTokens.radiusM),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: size * 0.5, color: active ? t.accent : t.textPrimary.withOpacity(0.86)),
          ),
        ),
      ),
    );
  }
}

class ProChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;
  const ProChip({super.key, required this.label, this.selected = false, this.onTap, this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final Color c = color ?? t.accent;
    return Material(
      color: selected ? c.withOpacity(0.18) : (t.isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.035)),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 14, color: selected ? c : t.textSecondary), const SizedBox(width: 6)],
              Text(
                label,
                style: TextStyle(color: selected ? c : t.textPrimary, fontSize: 12, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const ProSectionHeader(this.title, {super.key, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: t.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: TextStyle(color: t.textSecondary.withOpacity(0.8), fontSize: 11)),
                  ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// ============================================================================
// LAYAR PENUH, TOMBOL RINGKAS, TATA LETAK "SMART STICKY"
// ============================================================================

/// Latar layar penuh untuk lab (menggantikan panel melayang). Ikut tema aplikasi.
class ProFullScreen extends StatelessWidget {
  final Widget child;
  const ProFullScreen({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return ColoredBox(
      color: t.background,
      child: SafeArea(bottom: false, child: child),
    );
  }
}

/// Tombol yang otomatis ringkas: di HP, tombol berteks panjang menjadi tombol
/// ikon dengan tooltip. Parameter sama dengan FilledButton.icon / OutlinedButton.icon.
class ProButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget icon;
  final Widget label;
  final ButtonStyle? style;
  final bool filled;

  /// Paksa ikon saja (mis. di bilah kontrol yang sempit).
  final bool? iconOnly;
  const ProButton.filled({super.key, required this.onPressed, required this.icon, required this.label, this.style, this.iconOnly}) : filled = true;
  const ProButton.outlined({super.key, required this.onPressed, required this.icon, required this.label, this.style, this.iconOnly}) : filled = false;

  /// Teks > 9 huruf dianggap panjang di layar HP.
  static const int maxChars = 9;

  String? get _text => label is Text ? (label as Text).data : null;

  @override
  Widget build(BuildContext context) {
    final String? text = _text;
    final bool small = iconOnly ?? (ProTokens.compact(context) && text != null && text.length > maxChars);
    if (!small) {
      return filled ? FilledButton.icon(onPressed: onPressed, style: style, icon: icon, label: label) : OutlinedButton.icon(onPressed: onPressed, style: style, icon: icon, label: label);
    }
    final BoardTheme t = ProTokens.t;
    final ThemeData th = Theme.of(context);
    final Set<MaterialState> st = onPressed == null ? {MaterialState.disabled} : <MaterialState>{};
    Color? bg = style?.backgroundColor?.resolve(st);
    Color? fg = style?.foregroundColor?.resolve(st);
    if (filled) {
      bg ??= th.filledButtonTheme.style?.backgroundColor?.resolve(st) ?? t.accent;
      fg ??= th.filledButtonTheme.style?.foregroundColor?.resolve(st) ?? Colors.white;
    } else {
      bg ??= t.surface;
      fg ??= t.textPrimary;
    }
    if (onPressed == null) {
      bg = bg.withOpacity(0.35);
      fg = fg.withOpacity(0.5);
    }
    return Tooltip(
      message: text ?? '',
      waitDuration: const Duration(milliseconds: 300),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ProTokens.radiusM),
          side: filled ? BorderSide.none : BorderSide(color: t.isDark ? Colors.white.withOpacity(0.10) : const Color(0x1A0F172A)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(ProTokens.radiusM),
          onTap: onPressed,
          child: SizedBox(
            width: 42,
            height: 40,
            child: Center(
              child: IconTheme.merge(
                data: IconThemeData(color: fg, size: 19),
                child: icon,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tata letak lab untuk HP berbasis **CustomScrollView** (mulus, native):
///  • daftar gulir memesan ruang kosong yang menyusut (sliver pinned)
///    dari [visualMax] ke [visualMin];
///  • [visual] (grafik/simulasi) digambar DI ATAS ruang itu, tingginya dibaca
///    langsung dari posisi gulir → tinggi viewport tidak pernah berubah,
///    jadi tidak ada umpan balik/pantulan;
///  • sentuhan yang dimulai di visual sepenuhnya milik visual (putar, seret,
///    perbesar) — daftar di belakangnya tidak menerimanya;
///  • [sticky] (kontrol utama) menempel tepat di bawah visual;
///  • saat jari dilepas di tengah, gulir melanjut halus ke posisi terdekat.
/// Tanpa setState: tinggi visual = ValueNotifier dari ScrollController.
class LabScrollLayout extends StatefulWidget {
  final Widget visual;
  final double visualMax;
  final double visualMin;
  final Widget? sticky;
  final double stickyHeight;
  final Color? stickyColor;
  final List<Widget> children;
  final EdgeInsets padding;
  final EdgeInsets visualPadding;
  const LabScrollLayout({
    super.key,
    required this.visual,
    required this.visualMax,
    required this.visualMin,
    this.sticky,
    this.stickyHeight = 0,
    this.stickyColor,
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(12, 12, 12, 28),
    this.visualPadding = EdgeInsets.zero,
  });

  @override
  State<LabScrollLayout> createState() => _LabScrollLayoutState();
}

class _LabScrollLayoutState extends State<LabScrollLayout> {
  final ScrollController _sc = ScrollController();
  late final ValueNotifier<double> _h = ValueNotifier<double>(widget.visualMax);
  bool _snapping = false;

  double get _range => math.max(0.0, widget.visualMax - widget.visualMin);

  @override
  void initState() {
    super.initState();
    _sc.addListener(_sync);
  }

  @override
  void didUpdateWidget(covariant LabScrollLayout old) {
    super.didUpdateWidget(old);
    if (old.visualMax != widget.visualMax || old.visualMin != widget.visualMin) _sync();
  }

  void _sync() {
    final double o = _sc.hasClients ? _sc.offset : 0;
    _h.value = (widget.visualMax - o).clamp(widget.visualMin, widget.visualMax).toDouble();
  }

  @override
  void dispose() {
    _sc.dispose();
    _h.dispose();
    super.dispose();
  }

  bool _onEnd(ScrollEndNotification n) {
    if (n.metrics.axis != Axis.vertical || _snapping || !_sc.hasClients) return false;
    final double o = _sc.offset;
    if (o > 0.5 && o < _range - 0.5) {
      _snapping = true;
      final double to = o > _range * 0.45 ? _range : 0;
      Future<void>.microtask(() => _sc.animateTo(to, duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic).whenComplete(() => _snapping = false));
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    final Color bg = widget.stickyColor ?? Theme.of(context).scaffoldBackgroundColor;
    return Stack(
      children: [
        NotificationListener<ScrollEndNotification>(
          onNotification: _onEnd,
          child: CustomScrollView(
            controller: _sc,
            physics: const ClampingScrollPhysics(),
            slivers: [
              SliverPersistentHeader(pinned: true, delegate: _SpaceDelegate(widget.visualMax, widget.visualMin)),
              if (widget.sticky != null)
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _FixedDelegate(
                    widget.stickyHeight,
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: bg,
                        border: Border(bottom: BorderSide(color: t.surfaceBorder)),
                      ),
                      child: widget.sticky,
                    ),
                  ),
                ),
              SliverPadding(
                padding: widget.padding,
                sliver: SliverList(delegate: SliverChildListDelegate(widget.children)),
              ),
            ],
          ),
        ),
        // visual di atas ruang yang dipesan — tingginya mengikuti posisi gulir
        ValueListenableBuilder<double>(
          valueListenable: _h,
          child: Padding(padding: widget.visualPadding, child: widget.visual),
          builder: (_, h, child) => Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: h,
            child: ColoredBox(color: bg, child: child),
          ),
        ),
      ],
    );
  }
}

class _SpaceDelegate extends SliverPersistentHeaderDelegate {
  final double max, min;
  _SpaceDelegate(this.max, this.min);
  @override
  double get maxExtent => max;
  @override
  double get minExtent => math.min(min, max);
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => const SizedBox.expand();
  @override
  bool shouldRebuild(covariant _SpaceDelegate o) => o.max != max || o.min != min;
}

class _FixedDelegate extends SliverPersistentHeaderDelegate {
  final double h;
  final Widget child;
  _FixedDelegate(this.h, this.child);
  @override
  double get maxExtent => h;
  @override
  double get minExtent => h;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => SizedBox.expand(child: child);
  @override
  bool shouldRebuild(covariant _FixedDelegate o) => o.h != h || o.child != child;
}

/// Tata letak lab simulasi di HP (Fisika/Biologi/Kimia) memakai [LabScrollLayout]:
///  • [header] tetap di atas (ringkas)
///  • [stage] menyusut halus sampai ukuran mini [stageMin], lalu menempel
///  • [controls] (jalan/jeda, kecepatan, Reaksikan) SELALU menempel di bawahnya
///  • [bar] (pilihan percobaan) + [children] digulir dan memakai hampir seluruh layar
class ProSmartLabLayout extends StatelessWidget {
  final Widget header;
  final Widget? bar;
  final Widget stage;
  final Widget? controls;
  final double controlsHeight;
  final List<Widget> children;
  final double stageMax;
  final double stageMin;
  const ProSmartLabLayout({super.key, required this.header, this.bar, required this.stage, this.controls, this.controlsHeight = 56, required this.children, required this.stageMax, required this.stageMin});

  @override
  Widget build(BuildContext context) {
    final BoardTheme t = ProTokens.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Expanded(
          child: LabScrollLayout(
            visual: stage,
            visualMax: stageMax,
            visualMin: stageMin,
            visualPadding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
            stickyColor: t.background,
            sticky: controls == null ? null : Padding(padding: const EdgeInsets.fromLTRB(10, 8, 10, 8), child: controls!),
            stickyHeight: controls == null ? 0 : controlsHeight,
            children: [
              if (bar != null) ...[bar!, const SizedBox(height: 8)],
              ...children,
            ],
          ),
        ),
      ],
    );
  }
}
