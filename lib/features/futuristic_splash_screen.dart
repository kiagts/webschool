import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';

class FuturisticSplashScreen extends StatefulWidget {
  const FuturisticSplashScreen({super.key});

  @override
  State<FuturisticSplashScreen> createState() => _FuturisticSplashScreenState();
}

class _FuturisticSplashScreenState extends State<FuturisticSplashScreen> with TickerProviderStateMixin {
  late AnimationController _spinController;
  late AnimationController _pulseController;
  late AnimationController _progressController;

  int _textIndex = 0;
  Timer? _textTimer;
  bool _isTurboMode = false;

  final List<String> _loadingMessages = ["INITIALIZING SYSTEM...", "CONNECTING TO NEURAL NET...", "CALIBRATING AI TUTORS...", "DECRYPTING KNOWLEDGE...", "ACCESS GRANTED."];

  @override
  void initState() {
    super.initState();

    // 1. Spin Controller (Drivers the rotation of colors)
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3), // Faster to see flow
    )..repeat();

    // 2. Pulse Controller (Core breathing)
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    // 3. Progress Bar
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );

    _startLoadingSequence();
  }

  void _startLoadingSequence() {
    _progressController.forward();
    _progressController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _finishLoading();
      }
    });

    _textTimer = Timer.periodic(const Duration(milliseconds: 1500), (timer) {
      if (!mounted) return;
      setState(() => _textIndex = (_textIndex + 1) % _loadingMessages.length);
    });
  }

  void _finishLoading() {
    _textTimer?.cancel();
    context.go(AppUrl.dashboard); // Uncomment this to navigate
  }

  void _setTurboMode(bool enable) {
    if (_isTurboMode == enable) return;
    setState(() => _isTurboMode = enable);

    if (enable) {
      _spinController.duration = const Duration(milliseconds: 800);
      _spinController.repeat();
      _progressController.duration = const Duration(milliseconds: 800);
      _progressController.forward(from: _progressController.value);
    } else {
      _spinController.duration = const Duration(seconds: 3);
      _spinController.repeat();
    }
  }

  @override
  void dispose() {
    _spinController.dispose();
    _pulseController.dispose();
    _progressController.dispose();
    _textTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryColor = Colors.blueAccent;
    const Color secondaryColor = Colors.cyanAccent;
    const Color bgColor = Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      body: GestureDetector(
        onTapDown: (_) => _setTurboMode(true),
        onTapUp: (_) => _setTurboMode(false),
        onTapCancel: () => _setTurboMode(false),
        child: Container(
          width: double.infinity,
          height: double.infinity,
          // decoration: BoxDecoration(
          //   gradient: RadialGradient(
          //     center: Alignment.center,
          //     radius: 1.2,
          //     colors: [Colors.white, Colors.blueGrey.shade50],
          //   ),
          // ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              // --- 3D ATOM ---
              RepaintBoundary(
                child: SizedBox(
                  width: 200,
                  height: 200, // 1:1 Aspect Ratio container
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // CORE
                      AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, child) {
                          return Transform.scale(
                            scale: 0.8 + (_pulseController.value * 0.3),
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: primaryColor,
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: primaryColor.withOpacity(0.6), blurRadius: 20, spreadRadius: 5)],
                              ),
                            ),
                          );
                        },
                      ),

                      // RING 1: Blue/Cyan
                      _buildGradientRing(
                        size: 100,
                        colors: [Colors.blue, Colors.cyan, Colors.transparent, Colors.blue],
                        tiltX: 0.5, // Less tilt = Rounder
                        tiltY: -0.5,
                        controller: _spinController,
                        isReverse: false,
                      ),

                      // RING 2: Indigo/Blue
                      _buildGradientRing(
                        size: 140,
                        colors: [Colors.indigo, Colors.blueAccent, Colors.transparent, Colors.indigo],
                        tiltX: 0.8,
                        tiltY: 0.2,
                        controller: _spinController,
                        isReverse: true,
                      ),

                      // RING 3: Purple/Sky
                      _buildGradientRing(
                        size: 180,
                        colors: [Colors.purpleAccent, Colors.lightBlueAccent, Colors.transparent, Colors.purpleAccent],
                        tiltX: 0.3,
                        tiltY: 0.8,
                        controller: _spinController,
                        isReverse: false,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 60),

              // --- PROGRESS BAR ---
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 50.0),
                child: Column(
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Text(
                        _loadingMessages[_textIndex],
                        key: ValueKey<int>(_textIndex),
                        style: TextStyle(fontFamily: 'Courier', fontWeight: FontWeight.bold, color: Colors.blueGrey.shade700, letterSpacing: 1.5, fontSize: 13),
                        maxLines: 1,
                      ),
                    ),
                    const SizedBox(height: 15),
                    Container(
                      height: 6,
                      width: double.infinity,
                      decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(3)),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AnimatedBuilder(
                          animation: _progressController,
                          builder: (context, child) {
                            return Container(
                              width: (MediaQuery.of(context).size.width - 100) * _progressController.value,
                              height: 6,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: _isTurboMode ? [Colors.orange, Colors.red] : [primaryColor, secondaryColor]),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGradientRing({
    required double size,
    required List<Color> colors,
    required double tiltX,
    required double tiltY,
    required AnimationController controller,
    required bool isReverse,
  }) {
    // 1. TILT: Applied to the static container
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.001) // Perspective
        ..rotateX(tiltX) // Static 3D Tilt
        ..rotateY(tiltY),
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          // 2. SPIN: Rotates the gradient ring itself
          return Transform.rotate(
            angle: controller.value * 2 * pi * (isReverse ? -1 : 1),
            child: SizedBox(
              width: size,
              height: size,
              // 3. GRADIENT PAINTER: Draws the actual flowing colors
              child: CustomPaint(
                painter: GradientRingPainter(
                  colors: colors,
                  strokeWidth: 4,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// --- PASTE THE GradientRingPainter CLASS HERE (from step 1) ---
class GradientRingPainter extends CustomPainter {
  final List<Color> colors;
  final double strokeWidth;
  GradientRingPainter({required this.colors, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(colors: colors).createShader(rect);
    canvas.drawOval(rect, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
