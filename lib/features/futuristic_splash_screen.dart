// futuristic_splash_screen.dart
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class FuturisticSplashScreen extends StatefulWidget {
  /// URL tujuan setelah splash selesai (otomatis diisi oleh GoRouter redirect saat deep linking)
  final String? redirectTo;

  const FuturisticSplashScreen({
    super.key,
    this.redirectTo,
  });

  @override
  State<FuturisticSplashScreen> createState() => _FuturisticSplashScreenState();
}

class _FuturisticSplashScreenState extends State<FuturisticSplashScreen> with TickerProviderStateMixin {
  /// Mengatur progres timeline perpindahan 6 tahap materi secara tenang & elegan
  late final AnimationController _stageController;

  /// Mengatur rotasi 3D & gelombang secara lambat, halus, dan independen dari pergantian tahap
  late final AnimationController _motionController;

  /// Mengatur pendaran latar belakang (ambient glow)
  late final AnimationController _ambientController;

  bool _isNavigating = false;

  static const List<String> _disciplineLabels = [
    "LITERATURE & ACADEMICS",
    "MATHEMATICS & GEOMETRY",
    "CHEMISTRY & MOLECULAR SCIENCE",
    "BIOLOGY & LIFE SCIENCES",
    "PHYSICS & ASTRONOMY",
    "GEOGRAPHY & GLOBAL TECH",
  ];

  @override
  void initState() {
    super.initState();

    // 1. Timeline utama 9.6 detik (1.6 detik per bidang studi) agar setiap objek 3D
    //    tampil tenang, tidak terburu-buru, dan transisi morph terlihat sangat halus.
    _stageController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 9600),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            _finishSplashAndNavigate();
          }
        });

    // 2. Controller gerak 3D yang lambat & tenang (7.2 detik per siklus penuh)
    //    sehingga rotasi objek 3D tidak berputar cepat saat berganti tahap.
    _motionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 7200),
    )..repeat();

    // 3. Ambient glow backdrop yang bernapas perlahan
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat(reverse: true);

    _stageController.forward();
  }

  Future<void> _finishSplashAndNavigate() async {
    if (_isNavigating || !mounted) return;
    _isNavigating = true;

    // Pastikan inisialisasi FirestoreReferences & UserController sudah siap sebelum masuk ke route tujuan
    int retries = 0;
    while (mounted && retries < 20) {
      final bool dbReady = !Get.isRegistered<FirestoreReferences>() || Get.find<FirestoreReferences>().isInitialized.value;
      final bool authReady = !Get.isRegistered<UserController>() || !Get.find<UserController>().isLoading.value;
      if (dbReady && authReady) break;
      await Future.delayed(const Duration(milliseconds: 100));
      retries++;
    }

    if (!mounted) return;
    AppRoutes.completeSplash(
      context,
      redirectFromQuery: widget.redirectTo,
    );
  }

  @override
  void dispose() {
    _stageController.dispose();
    _motionController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    final Color primaryColor = theme.primaryColor;
    final Color bgColor = isDark ? const Color(0xFF0B0F17) : const Color(0xFFF6F9FC);
    final Color textColor = theme.colorScheme.onSurface;
    final Color subTextColor = theme.hintColor;

    final List<Color> stagePalette = [
      primaryColor, // 0: Literature (Primary Blue)
      const Color(0xFF8B5CF6), // 1: Mathematics (Violet)
      const Color(0xFF0EA5E9), // 2: Chemistry (Cyan)
      const Color(0xFF10B981), // 3: Biology (Emerald)
      const Color(0xFFF59E0B), // 4: Physics (Amber)
      const Color(0xFF6366F1), // 5: Geography (Indigo)
    ];

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        children: [
          // 1. Subtle Futuristic Dot-Matrix & Radial Glow Backdrop
          Positioned.fill(
            child: AnimatedBuilder(
              animation: Listenable.merge([_ambientController, _stageController]),
              builder: (context, _) {
                final double t = _stageController.value;
                final double scaled = (t * _disciplineLabels.length).clamp(0.0, _disciplineLabels.length - 0.0001);
                final int idx = scaled.floor();
                final int nextIdx = (idx + 1) % _disciplineLabels.length;
                final Color activeAccent = Color.lerp(
                  stagePalette[idx],
                  stagePalette[nextIdx],
                  scaled - idx,
                )!;

                return CustomPaint(
                  painter: _SplashBackdropPainter(
                    ambientValue: _ambientController.value,
                    primaryColor: activeAccent,
                    isDark: isDark,
                  ),
                );
              },
            ),
          ),

          // 2. Main Choreographed Center Stage
          SafeArea(
            child: SizedBox(
              width: double.infinity,
              height: double.infinity,
              child: AnimatedBuilder(
                animation: Listenable.merge([_stageController, _motionController]),
                builder: (context, _) {
                  final double t = _stageController.value;
                  final double motionPhase = _motionController.value;

                  // Smooth & unhurried entrance scale & fade (first 10% of timeline)
                  final double entranceProgress = (t / 0.10).clamp(0.0, 1.0);
                  final double entranceScale = Tween<double>(
                    begin: 0.90,
                    end: 1.0,
                  ).transform(Curves.easeOutCubic.transform(entranceProgress));
                  final double entranceFade = Curves.easeOut.transform(entranceProgress);

                  // Calm exit fade at the very end (last 6% of timeline)
                  final double exitProgress = ((t - 0.94) / 0.06).clamp(0.0, 1.0);
                  final double exitOpacity = 1.0 - Curves.easeInOut.transform(exitProgress);
                  final double exitScale = 1.0 + (0.04 * Curves.easeInOut.transform(exitProgress));

                  final int stageIndex = ((t * _disciplineLabels.length).floor()).clamp(0, _disciplineLabels.length - 1);
                  final Color currentAccent = stagePalette[stageIndex];

                  return Opacity(
                    opacity: (entranceFade * exitOpacity).clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: entranceScale * exitScale,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Top Bar with Subtle Skip Action (appears calmly after 15% progress)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                AnimatedOpacity(
                                  duration: const Duration(milliseconds: 500),
                                  opacity: t > 0.12 && t < 0.92 ? 1.0 : 0.0,
                                  child: TextButton(
                                    onPressed: _finishSplashAndNavigate,
                                    style: TextButton.styleFrom(
                                      foregroundColor: subTextColor,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          AppHelper.translate("skip"),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: subTextColor.withOpacity(0.8),
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.arrow_forward_ios_rounded,
                                          size: 11,
                                          color: subTextColor.withOpacity(0.7),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const Spacer(flex: 2),

                          // 6-Stage 3D Multi-Subject Morphing Canvas
                          SizedBox(
                            width: 320,
                            height: 240,
                            child: CustomPaint(
                              size: const Size(320, 240),
                              painter: _MultiSubjectMorphPainter(
                                cycle: t,
                                motionPhase: motionPhase,
                                primaryColor: primaryColor,
                                isDark: isDark,
                              ),
                            ),
                          ),

                          const SizedBox(height: 20),

                          // Dynamic Discipline Pill Badge (Unhurried 450ms transition)
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 450),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 0.15),
                                  end: Offset.zero,
                                ).animate(anim),
                                child: child,
                              ),
                            ),
                            child: Container(
                              key: ValueKey<int>(stageIndex),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: currentAccent.withOpacity(isDark ? 0.14 : 0.08),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: currentAccent.withOpacity(0.24),
                                ),
                              ),
                              child: Text(
                                _disciplineLabels[stageIndex],
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: currentAccent,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Welcome Title & Subtitle
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 40.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  AppHelper.translate("welcome"),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w600,
                                    color: textColor,
                                    letterSpacing: -0.3,
                                    height: 1.3,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  "Your intelligent learning journey begins here.",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    color: subTextColor,
                                    letterSpacing: 0.3,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const Spacer(flex: 3),

                          // Sleek Minimalist Timeline Progress Line at Bottom
                          Padding(
                            padding: const EdgeInsets.only(bottom: 36),
                            child: SizedBox(
                              width: 140,
                              height: 3,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  value: Curves.easeInOut.transform(t),
                                  backgroundColor: (isDark ? Colors.white : Colors.black).withOpacity(0.07),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    currentAccent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// CUSTOM PAINTER 1: 6-STAGE MULTI-SUBJECT 3D MORPHING ENGINE (CALM & FLUID)
//   0: Literature & Academics (3D Isometric Open Book)
//   1: Mathematics & Geometry (3D Rotating Octahedron + Cartesian Parabola)
//   2: Chemistry & Science (3D Atomic Orbitals & Molecular Rings)
//   3: Biology & Genetics (3D Rotating Double-Helix DNA Strand)
//   4: Physics & Astronomy (3D Relativistic Gyroscope & Harmonic Sine Wave)
//   5: Geography & Global Tech (3D Rotating Latitude/Longitude Globe & Orbit)
// =============================================================================
class _MultiSubjectMorphPainter extends CustomPainter {
  /// Progres perpindahan 6 tahap (0.0 -> 1.0)
  final double cycle;

  /// Siklus gerak kontinu yang tenang & lambat (0.0 -> 1.0 setiap 7.2 detik)
  final double motionPhase;

  final Color primaryColor;
  final bool isDark;

  _MultiSubjectMorphPainter({
    required this.cycle,
    required this.motionPhase,
    required this.primaryColor,
    required this.isDark,
  });

  static const int stageCount = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width * 0.5;
    final double cy = size.height * 0.50;
    final double scale = math.min(size.width / 290.0, size.height / 210.0);

    // Gerak mengambang vertikal yang lembut (2 siklus halus per 7.2 detik)
    final double floatY = math.sin(motionPhase * math.pi * 4) * 3.8 * scale;

    // Menentukan bobot tahap aktif & tahap berikutnya
    final double scaled = (cycle * stageCount).clamp(0.0, stageCount - 0.0001);
    final int currentStage = scaled.floor();
    final int nextStage = (currentStage + 1) % stageCount;
    final double local = scaled - currentStage; // 0.0 -> 1.0 dalam 1 tahap (1.6 detik)

    // Tahan bentuk objek dengan tenang selama 58% waktu tahap, lalu morph perlahan selama 42% sisanya
    double morphT = 0.0;
    if (local > 0.58 && currentStage < stageCount - 1) {
      morphT = Curves.easeInOutSine.transform((local - 0.58) / 0.42);
    }

    final List<double> weights = List<double>.filled(stageCount, 0.0);
    weights[currentStage] = 1.0 - morphT;
    if (morphT > 0.0) {
      weights[nextStage] = morphT;
    }

    final List<Color> stageColors = [
      primaryColor, // 0: Book (Blue)
      const Color(0xFF8B5CF6), // 1: Math (Violet)
      const Color(0xFF0EA5E9), // 2: Chemistry (Cyan)
      const Color(0xFF10B981), // 3: Biology (Emerald)
      const Color(0xFFF59E0B), // 4: Physics (Amber)
      const Color(0xFF6366F1), // 5: Geography/Tech (Indigo)
    ];

    final Color activeColor = Color.lerp(
      stageColors[currentStage],
      stageColors[nextStage],
      morphT,
    )!;

    // 1. Ambient Pedestal Shadow beneath the floating 3D object
    final double shadowPulse = 1.0 - (math.sin(motionPhase * math.pi * 4) * 0.05);
    final Rect shadowRect = Rect.fromCenter(
      center: Offset(cx, cy + 72 * scale),
      width: 148 * scale * shadowPulse,
      height: 24 * scale * shadowPulse,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = ui.Gradient.radial(
          shadowRect.center,
          shadowRect.width * 0.55,
          [
            activeColor.withOpacity(isDark ? 0.28 : 0.18),
            activeColor.withOpacity(0.0),
          ],
        ),
    );

    // 2. Soft Core Glow Aura
    final Offset coreCenter = Offset(cx, cy + floatY - 4 * scale);
    canvas.drawCircle(
      coreCenter,
      84 * scale,
      Paint()
        ..shader = ui.Gradient.radial(
          coreCenter,
          84 * scale,
          [
            activeColor.withOpacity(isDark ? 0.22 : 0.13),
            activeColor.withOpacity(0.0),
          ],
        ),
    );

    canvas.save();
    canvas.translate(cx, cy + floatY);

    // Render tahap aktif dengan transisi skala & rotasi yang halus dan tenang
    for (int st = 0; st < stageCount; st++) {
      final double w = weights[st];
      if (w <= 0.01) continue;

      canvas.save();
      final double stScale = 0.84 + 0.16 * w;
      canvas.scale(stScale, stScale);
      canvas.rotate((1.0 - w) * (st.isEven ? 0.12 : -0.12));

      switch (st) {
        case 0:
          _draw3DBookStage(canvas, scale, motionPhase, w, stageColors[0]);
          break;
        case 1:
          _drawMathGeometryStage(canvas, scale, motionPhase, w, stageColors[1]);
          break;
        case 2:
          _drawChemistryAtomStage(canvas, scale, motionPhase, w, stageColors[2]);
          break;
        case 3:
          _drawBiologyDnaStage(canvas, scale, motionPhase, w, stageColors[3]);
          break;
        case 4:
          _drawPhysicsWaveStage(canvas, scale, motionPhase, w, stageColors[4]);
          break;
        case 5:
          _drawGeographyGlobeStage(canvas, scale, motionPhase, w, stageColors[5]);
          break;
      }
      canvas.restore();
    }

    // 3. Shared 14 Morphing Energy Particles that interpolate calmly
    _drawMorphingParticles(
      canvas,
      scale: scale,
      phase: motionPhase,
      currentStage: currentStage,
      nextStage: nextStage,
      morphT: morphT,
      activeColor: activeColor,
    );

    canvas.restore();

    // 4. Minimal 6-Dot Stage Progress Indicator at Bottom of Canvas
    _drawStageDots(
      canvas,
      center: Offset(cx, size.height - 6 * scale),
      scale: scale,
      weights: weights,
      activeColor: activeColor,
    );
  }

  // ---------------------------------------------------------------------------
  // STAGE 0: 3D ISOMETRIC OPEN BOOK (LITERATURE & ACADEMICS)
  // ---------------------------------------------------------------------------
  void _draw3DBookStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    final double bw = 84.0 * scale;
    final double bh = 50.0 * scale;
    final double pageThickness = 9.5 * scale;

    final Color coverDark = Color.lerp(color, const Color(0xFF1E1B4B), 0.45)!.withOpacity(alpha);
    final Color coverLight = Color.lerp(color, const Color(0xFF6366F1), 0.35)!.withOpacity(alpha);

    final Path coverPath = Path()
      ..moveTo(0, 14 * scale + pageThickness)
      ..lineTo(-bw - 5 * scale, -3 * scale + pageThickness)
      ..lineTo(-bw + 12 * scale, -bh - 5 * scale)
      ..lineTo(0, -bh + 12 * scale)
      ..lineTo(bw - 12 * scale, -bh - 5 * scale)
      ..lineTo(bw + 5 * scale, -3 * scale + pageThickness)
      ..close();

    canvas.drawPath(
      coverPath,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-bw, 0),
          Offset(bw, 0),
          [coverDark, coverLight, coverDark],
          [0.0, 0.5, 1.0],
        ),
    );

    final Path leftPage = Path()
      ..moveTo(0, 11 * scale)
      ..quadraticBezierTo(-bw * 0.45, -2 * scale, -bw, -3 * scale)
      ..lineTo(-bw + 12 * scale, -bh - 2 * scale)
      ..quadraticBezierTo(-bw * 0.38, -bh - 4 * scale, 0, -bh + 11 * scale)
      ..close();

    final Path rightPage = Path()
      ..moveTo(0, 11 * scale)
      ..quadraticBezierTo(bw * 0.45, -2 * scale, bw, -3 * scale)
      ..lineTo(bw - 12 * scale, -bh - 2 * scale)
      ..quadraticBezierTo(bw * 0.38, -bh - 4 * scale, 0, -bh + 11 * scale)
      ..close();

    canvas.drawPath(leftPage, Paint()..color = Colors.white.withOpacity(0.96 * alpha));
    canvas.drawPath(
      rightPage,
      Paint()..color = const Color(0xFFF1F5F9).withOpacity(0.96 * alpha),
    );

    // Calm, unhurried page turn (2 gentle turns per 7.2s motion cycle)
    final double rawFlip = (phase * 2.0) % 1.0;
    final double flip = Curves.easeInOutSine.transform(rawFlip);
    final double a = flip * math.pi;
    final double cosA = math.cos(a);
    final double sinA = math.sin(a);
    final Path flipPage = Path()
      ..moveTo(0, 11 * scale)
      ..quadraticBezierTo(
        cosA * bw * 0.35,
        4 * scale - sinA * 26 * scale,
        cosA * bw * 0.90,
        -3 * scale - sinA * 35 * scale,
      )
      ..lineTo(
        cosA * (bw - 12 * scale) * 0.90,
        -bh - 2 * scale - sinA * 32 * scale,
      )
      ..quadraticBezierTo(
        cosA * bw * 0.30,
        -bh + 6 * scale - sinA * 22 * scale,
        0,
        -bh + 11 * scale,
      )
      ..close();
    canvas.drawPath(flipPage, Paint()..color = Colors.white.withOpacity(alpha));
    canvas.drawPath(
      flipPage,
      Paint()
        ..color = color.withOpacity(0.22 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0 * scale,
    );
  }

  // ---------------------------------------------------------------------------
  // STAGE 1: 3D MATHEMATICS & GEOMETRY (ROTATING 3D OCTAHEDRON + PARABOLA)
  // ---------------------------------------------------------------------------
  void _drawMathGeometryStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    final double r = 64.0 * scale;
    final double rotY = phase * math.pi * 2;
    final double rotX = 0.42 + math.sin(phase * math.pi * 2) * 0.16;

    // 1. Subtle Cartesian Coordinate Axes & Parabolic Function Curve (y = a*x^2)
    final Paint axisPaint = Paint()
      ..color = color.withOpacity(0.22 * alpha)
      ..strokeWidth = 1.1 * scale;
    canvas.drawLine(Offset(-78 * scale, 0), Offset(78 * scale, 0), axisPaint);
    canvas.drawLine(Offset(0, -68 * scale), Offset(0, 68 * scale), axisPaint);

    final Path parabola = Path();
    for (int i = -30; i <= 30; i++) {
      final double nx = i / 30.0;
      final double px = nx * 72 * scale;
      final double py = 36 * scale - (nx * nx * 64 * scale);
      if (i == -30) {
        parabola.moveTo(px, py);
      } else {
        parabola.lineTo(px, py);
      }
    }
    canvas.drawPath(
      parabola,
      Paint()
        ..color = const Color(0xFF38BDF8).withOpacity(0.45 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * scale
        ..strokeCap = StrokeCap.round,
    );

    // 2. 3D Octahedron Vertices Projected in 3D Space
    Offset project3D(double x, double y, double z) {
      final double x1 = x * math.cos(rotY) + z * math.sin(rotY);
      final double z1 = -x * math.sin(rotY) + z * math.cos(rotY);
      final double y2 = y * math.cos(rotX) - z1 * math.sin(rotX);
      final double z2 = y * math.sin(rotX) + z1 * math.cos(rotX);
      final double perspective = 260.0 / (260.0 + z2);
      return Offset(x1 * r * perspective, y2 * r * perspective);
    }

    final Offset top = project3D(0, -1.05, 0);
    final Offset bottom = project3D(0, 1.05, 0);
    final List<Offset> eq = [
      project3D(1, 0, 0),
      project3D(0, 0, 1),
      project3D(-1, 0, 0),
      project3D(0, 0, -1),
    ];

    for (int i = 0; i < 4; i++) {
      final Offset p1 = eq[i];
      final Offset p2 = eq[(i + 1) % 4];

      final Path upperFace = Path()
        ..moveTo(top.dx, top.dy)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..close();
      canvas.drawPath(
        upperFace,
        Paint()..color = color.withOpacity((0.10 + (i % 2) * 0.08) * alpha),
      );

      final Path lowerFace = Path()
        ..moveTo(bottom.dx, bottom.dy)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..close();
      canvas.drawPath(
        lowerFace,
        Paint()..color = color.withOpacity((0.07 + (i % 2) * 0.06) * alpha),
      );
    }

    final Paint edgePaint = Paint()
      ..color = color.withOpacity(0.90 * alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * scale
      ..strokeJoin = StrokeJoin.round;

    for (int i = 0; i < 4; i++) {
      final Offset p1 = eq[i];
      final Offset p2 = eq[(i + 1) % 4];
      canvas.drawLine(top, p1, edgePaint);
      canvas.drawLine(bottom, p1, edgePaint);
      canvas.drawLine(p1, p2, edgePaint);
    }

    for (final v in [top, bottom, ...eq]) {
      canvas.drawCircle(v, 3.8 * scale, Paint()..color = Colors.white.withOpacity(alpha));
      canvas.drawCircle(v, 2.5 * scale, Paint()..color = color.withOpacity(alpha));
    }
  }

  // ---------------------------------------------------------------------------
  // STAGE 2: 3D CHEMISTRY ATOM & MOLECULAR RINGS
  // ---------------------------------------------------------------------------
  void _drawChemistryAtomStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    final double rx = 82.0 * scale;
    final double ry = 28.0 * scale;

    for (int i = 0; i < 3; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 3);
      final Rect orbitRect = Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2);

      canvas.drawOval(
        orbitRect,
        Paint()
          ..color = color.withOpacity(0.35 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5 * scale,
      );

      // Smooth orbital motion (2 revolutions per 7.2s cycle)
      final double eAngle = (phase * math.pi * 4) + (i * 2.1);
      final Offset ePos = Offset(math.cos(eAngle) * rx, math.sin(eAngle) * ry);

      canvas.drawArc(
        orbitRect,
        eAngle - 0.55,
        0.55,
        false,
        Paint()
          ..color = color.withOpacity(0.75 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * scale
          ..strokeCap = StrokeCap.round,
      );

      canvas.drawCircle(ePos, 4.2 * scale, Paint()..color = Colors.white.withOpacity(alpha));
      canvas.drawCircle(ePos, 2.8 * scale, Paint()..color = color.withOpacity(alpha));
      canvas.restore();
    }

    for (int n = 0; n < 5; n++) {
      final double a = n * (math.pi * 2 / 5) + phase * math.pi * 2;
      final Offset pos = n == 4 ? Offset.zero : Offset(math.cos(a) * 5 * scale, math.sin(a) * 5 * scale);
      canvas.drawCircle(
        pos,
        7.0 * scale,
        Paint()..color = (n.isEven ? color : primaryColor).withOpacity(alpha),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // STAGE 3: 3D BIOLOGY ROTATING DOUBLE-HELIX DNA STRAND
  // ---------------------------------------------------------------------------
  void _drawBiologyDnaStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    const Color secondaryBio = Color(0xFF0EA5E9);
    final double heightSpan = 124.0 * scale;
    final double radiusX = 42.0 * scale;
    const int rungs = 11;

    canvas.save();
    canvas.rotate(0.32);

    final Path strand1 = Path();
    final Path strand2 = Path();

    for (int i = 0; i <= 36; i++) {
      final double norm = i / 36.0;
      final double y = (norm - 0.5) * heightSpan;
      final double angle = (norm * math.pi * 3.0) + (phase * math.pi * 4);
      final double x1 = math.sin(angle) * radiusX;
      final double x2 = math.sin(angle + math.pi) * radiusX;

      if (i == 0) {
        strand1.moveTo(x1, y);
        strand2.moveTo(x2, y);
      } else {
        strand1.lineTo(x1, y);
        strand2.lineTo(x2, y);
      }
    }

    for (int r = 0; r < rungs; r++) {
      final double norm = (r + 0.5) / rungs;
      final double y = (norm - 0.5) * heightSpan;
      final double angle = (norm * math.pi * 3.0) + (phase * math.pi * 4);
      final double x1 = math.sin(angle) * radiusX;
      final double x2 = math.sin(angle + math.pi) * radiusX;
      final double zDepth = math.cos(angle);

      final Offset p1 = Offset(x1, y);
      final Offset p2 = Offset(x2, y);
      final Offset mid = Offset((x1 + x2) * 0.5, y);

      canvas.drawLine(
        p1,
        mid,
        Paint()
          ..color = color.withOpacity(0.65 * alpha)
          ..strokeWidth = 2.0 * scale
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        mid,
        p2,
        Paint()
          ..color = secondaryBio.withOpacity(0.65 * alpha)
          ..strokeWidth = 2.0 * scale
          ..strokeCap = StrokeCap.round,
      );

      final double r1 = (3.4 + zDepth * 1.1) * scale;
      final double r2 = (3.4 - zDepth * 1.1) * scale;

      canvas.drawCircle(p1, r1, Paint()..color = color.withOpacity(alpha));
      canvas.drawCircle(p2, r2, Paint()..color = secondaryBio.withOpacity(alpha));
    }

    canvas.drawPath(
      strand1,
      Paint()
        ..color = color.withOpacity(0.92 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * scale
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      strand2,
      Paint()
        ..color = secondaryBio.withOpacity(0.92 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * scale
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  // ---------------------------------------------------------------------------
  // STAGE 4: 3D PHYSICS GYROSCOPE & HARMONIC QUANTUM WAVE
  // ---------------------------------------------------------------------------
  void _drawPhysicsWaveStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    final double baseR = 64.0 * scale;
    for (int ring = 0; ring < 3; ring++) {
      final double r = baseR * (1.0 - ring * 0.16);
      final double squash = (0.32 + 0.55 * math.sin(phase * math.pi * 2 + ring).abs()).clamp(0.25, 0.92);

      canvas.save();
      canvas.rotate((phase * math.pi * 2 * (ring.isEven ? 1 : -1)) + ring * 0.8);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 2 * squash),
        Paint()
          ..color = color.withOpacity((0.45 - ring * 0.08) * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 * scale,
      );
      canvas.restore();
    }

    final Path wave1 = Path();
    final Path wave2 = Path();
    const int pts = 44;
    for (int i = 0; i <= pts; i++) {
      final double n = i / pts;
      final double x = (n - 0.5) * 150 * scale;
      final double env = math.sin(n * math.pi);
      final double y1 = math.sin((n * math.pi * 4) - (phase * math.pi * 4)) * 24 * scale * env;
      final double y2 = math.cos((n * math.pi * 4) + (phase * math.pi * 4)) * 17 * scale * env;

      if (i == 0) {
        wave1.moveTo(x, y1);
        wave2.moveTo(x, y2);
      } else {
        wave1.lineTo(x, y1);
        wave2.lineTo(x, y2);
      }
    }

    canvas.drawPath(
      wave2,
      Paint()
        ..color = primaryColor.withOpacity(0.55 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * scale,
    );
    canvas.drawPath(
      wave1,
      Paint()
        ..color = color.withOpacity(0.95 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * scale
        ..strokeCap = StrokeCap.round,
    );
  }

  // ---------------------------------------------------------------------------
  // STAGE 5: 3D GEOGRAPHY & GLOBAL TECH WIREFRAME GLOBE
  // ---------------------------------------------------------------------------
  void _drawGeographyGlobeStage(
    Canvas canvas,
    double scale,
    double phase,
    double alpha,
    Color color,
  ) {
    final double r = 60.0 * scale;

    canvas.save();
    canvas.rotate(-0.22);

    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..color = color.withOpacity(0.10 * alpha)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..color = color.withOpacity(0.80 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * scale,
    );

    for (final double latFactor in [-0.55, 0.0, 0.55]) {
      final double y = latFactor * r;
      final double halfChord = math.sqrt(math.max(0.0, r * r - y * y));
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, y),
          width: halfChord * 2,
          height: halfChord * 0.36,
        ),
        Paint()
          ..color = color.withOpacity(0.38 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * scale,
      );
    }

    for (int m = 0; m < 4; m++) {
      final double lonAngle = ((phase * math.pi * 2) + (m * math.pi / 4)) % math.pi;
      final double widthRatio = math.cos(lonAngle).abs();
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: (r * 2 * widthRatio).clamp(2.0, r * 2),
          height: r * 2,
        ),
        Paint()
          ..color = color.withOpacity(0.42 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3 * scale,
      );
    }

    final Rect satOrbit = Rect.fromCenter(center: Offset.zero, width: r * 2.65, height: r * 0.72);
    canvas.drawOval(
      satOrbit,
      Paint()
        ..color = const Color(0xFF0EA5E9).withOpacity(0.55 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * scale,
    );
    final double satA = phase * math.pi * 4;
    final Offset satPos = Offset(
      math.cos(satA) * r * 1.325,
      math.sin(satA) * r * 0.36,
    );
    canvas.drawCircle(satPos, 4.2 * scale, Paint()..color = Colors.white.withOpacity(alpha));
    canvas.drawCircle(
      satPos,
      2.8 * scale,
      Paint()..color = const Color(0xFF0EA5E9).withOpacity(alpha),
    );

    canvas.restore();
  }

  // ---------------------------------------------------------------------------
  // SHARED MORPHING PARTICLES
  // ---------------------------------------------------------------------------
  Offset _pointForStage(int stage, int index, int total, double scale, double phase) {
    final double norm = index / total;
    final double angle = norm * math.pi * 2 + (phase * math.pi * 2);

    switch (stage) {
      case 0:
        return Offset(
          math.cos(angle) * 66 * scale,
          -20 * scale + math.sin(angle * 2) * 26 * scale,
        );
      case 1:
        final double r = (index.isEven ? 62.0 : 42.0) * scale;
        return Offset(math.cos(angle) * r, math.sin(angle) * r);
      case 2:
        final double tilt = (index % 3) * (math.pi / 3);
        final double rx = math.cos(angle) * 78 * scale;
        final double ry = math.sin(angle) * 26 * scale;
        return Offset(
          rx * math.cos(tilt) - ry * math.sin(tilt),
          rx * math.sin(tilt) + ry * math.cos(tilt),
        );
      case 3:
        final double y = (norm - 0.5) * 116 * scale;
        final double x = math.sin(norm * math.pi * 3 + phase * math.pi * 4 + (index.isEven ? 0 : math.pi)) * 40 * scale;
        return Offset(x, y);
      case 4:
        return Offset(
          (norm - 0.5) * 145 * scale,
          math.sin((norm * math.pi * 4) - (phase * math.pi * 4)) * 30 * scale,
        );
      default:
        return Offset(
          math.cos(angle) * 74 * scale,
          math.sin(angle) * 28 * scale,
        );
    }
  }

  void _drawMorphingParticles(
    Canvas canvas, {
    required double scale,
    required double phase,
    required int currentStage,
    required int nextStage,
    required double morphT,
    required Color activeColor,
  }) {
    const int count = 14;
    for (int i = 0; i < count; i++) {
      final Offset p1 = _pointForStage(currentStage, i, count, scale, phase);
      final Offset p2 = _pointForStage(nextStage, i, count, scale, phase);
      final Offset pos = Offset.lerp(p1, p2, morphT)!;

      final double r = (2.2 + (i % 3) * 0.75) * scale;
      canvas.drawCircle(pos, r * 2.1, Paint()..color = activeColor.withOpacity(0.16));
      canvas.drawCircle(pos, r, Paint()..color = activeColor.withOpacity(0.82));
    }
  }

  void _drawStageDots(
    Canvas canvas, {
    required Offset center,
    required double scale,
    required List<double> weights,
    required Color activeColor,
  }) {
    const double spacing = 5.5;
    final List<double> widths = weights.map((w) => (4.5 + 11.0 * w) * scale).toList();
    final double totalWidth = widths.fold(0.0, (a, b) => a + b) + (spacing * (stageCount - 1) * scale);

    double currentX = center.dx - totalWidth * 0.5;
    for (int i = 0; i < stageCount; i++) {
      final double w = widths[i];
      final RRect pill = RRect.fromRectAndRadius(
        Rect.fromLTWH(currentX, center.dy - 2 * scale, w, 4 * scale),
        Radius.circular(2 * scale),
      );
      canvas.drawRRect(
        pill,
        Paint()
          ..color = Color.lerp(
            (isDark ? Colors.white : Colors.black).withOpacity(0.14),
            activeColor,
            weights[i],
          )!,
      );
      currentX += w + spacing * scale;
    }
  }

  @override
  bool shouldRepaint(covariant _MultiSubjectMorphPainter oldDelegate) {
    return oldDelegate.cycle != cycle || oldDelegate.motionPhase != motionPhase || oldDelegate.isDark != isDark || oldDelegate.primaryColor != primaryColor;
  }
}

// =============================================================================
// CUSTOM PAINTER 2: SUBTLE DOT-MATRIX & AMBIENT GLOW BACKDROP
// =============================================================================
class _SplashBackdropPainter extends CustomPainter {
  final double ambientValue;
  final Color primaryColor;
  final bool isDark;

  _SplashBackdropPainter({
    required this.ambientValue,
    required this.primaryColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width * 0.5, size.height * 0.45);
    final double radius = size.shortestSide * (0.48 + ambientValue * 0.06);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          radius,
          [
            primaryColor.withOpacity(isDark ? 0.14 : 0.08),
            primaryColor.withOpacity(0.0),
          ],
        ),
    );

    final Paint dotPaint = Paint()..color = (isDark ? Colors.white : Colors.black).withOpacity(isDark ? 0.035 : 0.028);
    const double step = 36.0;
    for (double x = step; x < size.width; x += step) {
      for (double y = step; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SplashBackdropPainter oldDelegate) {
    return oldDelegate.ambientValue != ambientValue || oldDelegate.primaryColor != primaryColor || oldDelegate.isDark != isDark;
  }
}
