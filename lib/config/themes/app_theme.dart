import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:skulhub/constans/assets_path.dart';

class AppTheme {
  static const Color _primary = Color(0xFF806DFF); // Ungu utama
  static const Color _primaryDark = Color(0xFF6F58FF);
  static const Color _primaryLight = Color(0xFF9F54FC);

  static const Color _secondary = Color(0xFF1E293B);
  static const Color _tertiary = Color(0xFF4ADE80);

  /// 🔹 Custom MaterialColor untuk warna ungu
  static const MaterialColor _primarySwatch = MaterialColor(
    0xFF806DFF,
    <int, Color>{
      50: Color(0xFFF5F2FF),
      100: Color(0xFFE6E0FF),
      200: Color(0xFFD0C6FF),
      300: Color(0xFFB1A1FF),
      400: Color(0xFF9884FF),
      500: Color(0xFF806DFF), // warna utama
      600: Color(0xFF735FF8),
      700: Color(0xFF624DF0),
      800: Color(0xFF503BDB),
      900: Color(0xFF3923C2),
    },
  );

  /// 🔹 Elevated Button Theme (dipakai di light & dark)
  static ElevatedButtonThemeData get _elevatedButtonTheme => ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: _primary,
      foregroundColor: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
      textStyle: const TextStyle(
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  /// DARK THEME
  static ThemeData get dark => ThemeData(
    brightness: Brightness.dark,
    fontFamily: Font.poppins,

    primaryColor: _primary,
    primaryColorDark: _primaryDark,
    primaryColorLight: _primaryLight,
    primarySwatch: _primarySwatch,
    elevatedButtonTheme: _elevatedButtonTheme,
    scaffoldBackgroundColor: const Color(0xFF1F1D2C),
    appBarTheme: AppBarTheme(
      color: const Color(0xFF262837),
      scrolledUnderElevation: 0,
      elevation: 0,
    ),
    colorScheme: const ColorScheme.dark(
      primary: _primary,
      secondary: _secondary,
      tertiary: _tertiary,
      surface: Color(0xFF262837),
      background: Color(0xFF1F1D2C),
    ),
    canvasColor: const Color(0xFF1F1D2C),
    cardColor: const Color(0xFF262837),
  );

  /// LIGHT THEME
  static ThemeData get light => ThemeData(
    brightness: Brightness.light,
    fontFamily: Font.poppins,
    primaryColor: _primary,
    primaryColorDark: _primaryDark,
    primaryColorLight: _primaryLight,
    primarySwatch: _primarySwatch,
    scaffoldBackgroundColor: const Color(0xFFF5F5F5),
    elevatedButtonTheme: _elevatedButtonTheme,
    appBarTheme: AppBarTheme(
      color: Colors.white,
      scrolledUnderElevation: 0,
      elevation: 0,
    ),
    colorScheme: const ColorScheme.light(
      primary: _primary,
      secondary: _secondary,
      tertiary: _tertiary,
      surface: Colors.white,
      background: Color(0xFFF5F5F5),
    ),
    canvasColor: Color(0xFFF5F5F5),
    cardColor: Colors.white,
    cardTheme: const CardThemeData(
      elevation: 0.5,
      color: Colors.white,
      surfaceTintColor: Colors.white,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.white,
    ),
  );

  static ThemeData get basic => light;

  /// NEW: Dynamic Navigation Bar Setter
  static void setNavigationBarTheme(BuildContext context, bool isDark) {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        systemNavigationBarColor: isDark ? Color(0xFF262837) : Colors.white, // ✅ corrected
        systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
    );
  }

  // static void setNavigationBarTheme(BuildContext context) {
  //   final theme = Theme.of(context);
  //   final isDark = theme.brightness == Brightness.dark;
  //
  //   SystemChrome.setSystemUIOverlayStyle(
  //     SystemUiOverlayStyle(
  //       systemNavigationBarColor: theme.cardColor,
  //       systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
  //       systemNavigationBarDividerColor: Colors.transparent,
  //     ),
  //   );
  // }
}
