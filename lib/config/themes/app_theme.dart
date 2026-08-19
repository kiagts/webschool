import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppTheme {
  // --- MAIN BRAND COLORS (Updated to match Dashboard Harmony) ---
  static const Color _primary = Color(0xFF6A82FB); // Soft Royal Blue
  static const Color _secondary = Color(0xFFFC5C7D); // Soft Pink/Red
  static const Color _tertiary = Color(0xFF11998e); // Teal Green
  static const Color _background = Color(0xFFF4F7FC); // Light Blue-Grey Background

  static const Color successColor = Color(0xFF10B981);

  // --- HARMONY COLOR PALETTE (Static Access) ---
  static const Color purple = Color(0xFF8E2DE2);
  static const Color deepBlue = Color(0xFF4A00E0);
  static const Color cyan = Color(0xFF00B4DB);
  static const Color blue = Color(0xFF0083B0);
  static const Color orange = Color(0xFFFF9966);
  static const Color red = Color(0xFFFF5E62);
  static const Color green = Color(0xFF10B981);

  // --- BEAUTIFUL GRADIENTS ---
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF6A82FB), Color(0xFFFC5C7D)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient blueCyanGradient = LinearGradient(
    colors: [Color(0xFF00B4DB), Color(0xFF0083B0)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient purpleGradient = LinearGradient(
    colors: [Color(0xFF8E2DE2), Color(0xFF4A00E0)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient orangeRedGradient = LinearGradient(
    colors: [Color(0xFFFF9966), Color(0xFFFF5E62)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient greenTealGradient = LinearGradient(
    colors: [Color(0xFF11998e), Color(0xFF38ef7d)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // --- GRADIENT LIST (For Loop/Grid usage) ---
  static const List<LinearGradient> harmonyGradients = [
    primaryGradient, // Blue -> Pink
    greenTealGradient, // Teal -> Green
    orangeRedGradient, // Orange -> Red
    blueCyanGradient, // Cyan -> Blue
    purpleGradient, // Purple -> Deep Blue
  ];

  /// 🔹 Custom MaterialColor based on Primary
  static const MaterialColor _primarySwatch = MaterialColor(
    0xFF6A82FB,
    <int, Color>{
      50: Color(0xFFF0F3FF),
      100: Color(0xFFD9E0FF),
      200: Color(0xFFB3C2FF),
      300: Color(0xFF8DA3FF),
      400: Color(0xFF6A82FB), // Primary
      500: Color(0xFF5068F0),
      600: Color(0xFF4055E0),
      700: Color(0xFF3042D0),
      800: Color(0xFF2030C0),
      900: Color(0xFF1020B0),
    },
  );

  /// 🔹 Elevated Button Theme
  static ElevatedButtonThemeData get _elevatedButtonTheme => ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: _primary,
      foregroundColor: Colors.white,
      elevation: 4,
      shadowColor: _primary.withOpacity(0.4),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
    ),
  );

  /// 🔹 Input Decoration Theme
  static InputDecorationTheme get _inputDecorationTheme => InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.grey.shade200),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.grey.shade200),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: _primary, width: 2),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFFF5E62), width: 1.5),
    ),
    hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
  );

  // ================= LIGHT THEME =================
  static final ThemeData light = ThemeData(
    useMaterial3: true,
    fontFamily: 'Poppins', // Assuming you use a modern font like Urbanist or Poppins
    brightness: Brightness.light,
    primaryColor: _primary,
    primarySwatch: _primarySwatch,
    scaffoldBackgroundColor: _background,
    dividerColor: Colors.grey.withOpacity(0.3),

    dialogTheme: DialogThemeData(
      insetPadding: EdgeInsets.symmetric(horizontal: 15, vertical: 20),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),

    colorScheme: const ColorScheme.light(
      primary: _primary,
      secondary: _secondary,
      tertiary: _tertiary,
      surface: Colors.white,
      onSurface: Colors.black87,
      background: _background,
      error: Color(0xFFFF5E62),
    ),

    // Components
    canvasColor: _background,
    cardColor: Colors.white,
    cardTheme: const CardThemeData(
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.white,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: Colors.black87),
      titleTextStyle: TextStyle(color: Colors.black87, fontSize: 18, fontWeight: FontWeight.bold),
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    elevatedButtonTheme: _elevatedButtonTheme,
    inputDecorationTheme: _inputDecorationTheme,
    popupMenuTheme: const PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.white,
    ),
  );

  // ================= DARK THEME (Optional Update) =================
  static final ThemeData dark = ThemeData(
    useMaterial3: true,
    fontFamily: 'Poppins',
    brightness: Brightness.dark,
    primaryColor: _primary,
    primarySwatch: _primarySwatch,
    scaffoldBackgroundColor: const Color(0xFF1A1C28), // Deep Blue Grey
    dividerColor: Colors.grey.withOpacity(0.1),
    colorScheme: const ColorScheme.dark(
      primary: _primary,
      secondary: _secondary,
      surface: Color(0xFF262837),
      background: Color(0xFF1A1C28),
    ),
    dialogTheme: DialogThemeData(
      insetPadding: EdgeInsets.symmetric(horizontal: 15, vertical: 20),
    ),
    cardColor: const Color(0xFF262837),
    canvasColor: const Color(0xFF1A1C28),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    elevatedButtonTheme: _elevatedButtonTheme,
    inputDecorationTheme: _inputDecorationTheme.copyWith(
      fillColor: const Color(0xFF262837),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF35384B)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF35384B)),
      ),
      hintStyle: TextStyle(color: Colors.grey.shade600),
    ),
  );

  static ThemeData get basic => light;

  /// Helper for Navigation Bar Color
  // static void setNavigationBarTheme(BuildContext context, bool isDark) {
  //   SystemChrome.setSystemUIOverlayStyle(
  //     SystemUiOverlayStyle(
  //       // Use transparent to let the Scaffold color show through
  //       systemNavigationBarColor: Colors.transparent,
  //       systemNavigationBarDividerColor: Colors.transparent,
  //
  //       // THIS IS THE KEY: Swap icon brightness so they are visible
  //       systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
  //
  //       // Optional: Match the status bar at the top
  //       statusBarColor: Colors.transparent,
  //       statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
  //     ),
  //   );
  // }
}
