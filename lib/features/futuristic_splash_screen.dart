import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:skulhub/config/routes/app_url.dart';

class FuturisticSplashScreen extends StatefulWidget {
  const FuturisticSplashScreen({super.key});

  @override
  State<FuturisticSplashScreen> createState() => _FuturisticSplashScreenState();
}

class _FuturisticSplashScreenState extends State<FuturisticSplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigateToDashboard();
  }

  void _navigateToDashboard() async {
    // Adjust the duration to match your Lottie animation length
    await Future.delayed(const Duration(seconds: 4));

    if (mounted) {
      context.go(AppUrl.dashboard);
    }
  }

  @override
  Widget build(BuildContext context) {
    // These colors will automatically adapt based on the active theme (light/dark)
    final Color bgColor = Theme.of(context).cardColor;
    final Color textColor = Theme.of(context).colorScheme.onSurface;

    return Scaffold(
      backgroundColor: bgColor,
      body: SizedBox(
        width: double.infinity,
        height: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(),

            // --- LOTTIE ANIMATION ---
            SizedBox(
              width: 250,
              height: 250,
              child: Lottie.asset(
                'assets/lottie/welcome.json',
                fit: BoxFit.contain,
              ),
            ),

            const SizedBox(height: 10),

            // --- DESCRIPTION TEXT ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40.0),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: "Welcome\n",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                        height: 1.5,
                      ),
                    ),
                    TextSpan(
                      text: "Your intelligent learning journey begins here.",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        // Adding opacity creates a softer, modern look for the subtitle
                        color: textColor.withOpacity(0.7),
                        letterSpacing: 1.2,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),

            const Spacer(),
          ],
        ),
      ),
    );
  }
}
