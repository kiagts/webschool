import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

enum AppStatusTone { success, info, warning, danger, neutral }

class AppTheme {
  // --- FUTURISTIC FLAT BRAND & SEMANTIC PALETTE (Modern Sapphire & Cool Slate) ---
  static const Color _primary = Color(0xFF2563EB); // Crisp Modern Sapphire
  static const Color _primaryDarkMode = Color(0xFF3B82F6); // Luminous Sapphire
  static const Color _secondary = Color(0xFF0284C7); // Nordic Ocean Blue
  static const Color _tertiary = Color(0xFF0D9488); // Cool Jade Teal
  static const Color _background = Color(0xFFF8FAFC); // Clean Cool Slate 50
  static const Color _darkBackground = Color(0xFF0F172A); // Deep Slate 900
  static const Color _darkSurface = Color(0xFF1E293B); // Elevated Slate 800

  static const Color successColor = Color(0xFF10B981);
  static const Color infoColor = Color(0xFF0284C7);
  static const Color warningColor = Color(0xFFD97706);
  static const Color dangerColor = Color(0xFFEF4444);
  static const Color neutralColor = Color(0xFF64748B);

  // --- HARMONY COLOR PALETTE (Static Backward-Compatible Access) ---
  static const Color purple = Color(0xFF4F46E5); // Deep Indigo
  static const Color deepBlue = Color(0xFF1D4ED8); // Deep Sapphire
  static const Color cyan = Color(0xFF0284C7); // Nordic Ocean
  static const Color blue = Color(0xFF2563EB); // Modern Sapphire
  static const Color orange = Color(0xFFD97706); // Muted Amber
  static const Color red = Color(0xFFEF4444);
  static const Color green = Color(0xFF10B981);

  // --- CONTEXT-AWARE SURFACE & TEXT TOKENS ---
  static bool isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

  static Color primary(BuildContext context) => Theme.of(context).colorScheme.primary;

  static Color scaffoldBg(BuildContext context) => Theme.of(context).scaffoldBackgroundColor;

  static Color cardBg(BuildContext context) => Theme.of(context).cardColor;

  static Color subtleBg(BuildContext context) => isDark(context) ? _darkBackground : _background;

  static Color borderColor(BuildContext context) => isDark(context) ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

  static Color textMain(BuildContext context) => isDark(context) ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);

  static Color textSub(BuildContext context) => isDark(context) ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  // --- GOOGLE CLASSROOM INSPIRED FLAT BANNER PALETTES (Cohesive Cool-Blue Spectrum) ---
  static const List<List<Color>> flatBannerPalettes = [
    [Color(0xFF2563EB), Color(0xFF1D4ED8)], // 1. Modern Sapphire
    [Color(0xFF0284C7), Color(0xFF0369A1)], // 2. Nordic Ocean Blue
    [Color(0xFF4F46E5), Color(0xFF4338CA)], // 3. Deep Indigo
    [Color(0xFF0D9488), Color(0xFF0F766E)], // 4. Cool Jade Teal
    [Color(0xFF1E40AF), Color(0xFF1E3A8A)], // 5. Midnight Navy
    [Color(0xFF334155), Color(0xFF1E293B)], // 6. Graphite Slate
  ];

  static List<Color> flatBannerPair(String seed, {int fallbackIndex = 0}) {
    final hash = seed.isNotEmpty ? seed.hashCode.abs() : fallbackIndex;
    return flatBannerPalettes[hash % flatBannerPalettes.length];
  }

  // --- SOFT SEMANTIC STATUS BADGE TOKENS ---
  static ({Color bg, Color border, Color text, Color dot}) softBadge(
    BuildContext context,
    AppStatusTone tone,
  ) {
    final dark = isDark(context);
    switch (tone) {
      case AppStatusTone.success:
        return (
          bg: dark ? const Color(0xFF064E3B).withOpacity(0.45) : const Color(0xFFECFDF5),
          border: dark ? const Color(0xFF059669).withOpacity(0.40) : const Color(0xFFA7F3D0),
          text: dark ? const Color(0xFF34D399) : const Color(0xFF047857),
          dot: successColor,
        );
      case AppStatusTone.info:
        return (
          bg: dark ? const Color(0xFF0C4A6E).withOpacity(0.45) : const Color(0xFFF0F9FF),
          border: dark ? const Color(0xFF0284C7).withOpacity(0.40) : const Color(0xFFBAE6FD),
          text: dark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1),
          dot: infoColor,
        );
      case AppStatusTone.warning:
        return (
          bg: dark ? const Color(0xFF78350F).withOpacity(0.45) : const Color(0xFFFFFBEB),
          border: dark ? const Color(0xFFD97706).withOpacity(0.40) : const Color(0xFFFDE68A),
          text: dark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
          dot: warningColor,
        );
      case AppStatusTone.danger:
        return (
          bg: dark ? const Color(0xFF7F1D1D).withOpacity(0.45) : const Color(0xFFFFF1F2),
          border: dark ? const Color(0xFFEF4444).withOpacity(0.40) : const Color(0xFFFECDD3),
          text: dark ? const Color(0xFFFCA5A5) : const Color(0xFFBE123C),
          dot: dangerColor,
        );
      case AppStatusTone.neutral:
        return (
          bg: dark ? _darkSurface : const Color(0xFFF1F5F9),
          border: dark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          text: dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
          dot: dark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
        );
    }
  }

  static ({Color bg, Color border, Color text, Color dot}) statusBadge(
    BuildContext context,
    String statusKey,
  ) {
    switch (statusKey.toUpperCase()) {
      case 'ONGOING':
      case 'ACTIVE':
      case 'PASSED':
      case 'SUBMITTED':
      case 'AUTO_SUBMITTED':
        return softBadge(context, AppStatusTone.success);
      case 'UPCOMING':
      case 'WORKING':
        return softBadge(context, AppStatusTone.info);
      case 'PAUSED':
      case 'WARNING':
        return softBadge(context, AppStatusTone.warning);
      case 'FAILED':
      case 'DISCONNECTED':
      case 'SUSPENDED':
      case 'ISSUES':
        return softBadge(context, AppStatusTone.danger);
      case 'FINISHED':
      case 'COMPLETED':
      case 'PENDING':
      default:
        return softBadge(context, AppStatusTone.neutral);
    }
  }

  // --- CLEAN FLAT GRADIENTS (Backward-Compatible) ---
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient blueCyanGradient = LinearGradient(
    colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient purpleGradient = LinearGradient(
    colors: [Color(0xFF4F46E5), Color(0xFF4338CA)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient orangeRedGradient = LinearGradient(
    colors: [Color(0xFFD97706), Color(0xFFB45309)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient greenTealGradient = LinearGradient(
    colors: [Color(0xFF0D9488), Color(0xFF0F766E)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const List<LinearGradient> harmonyGradients = [
    primaryGradient,
    blueCyanGradient,
    purpleGradient,
    greenTealGradient,
    orangeRedGradient,
  ];

  /// Custom MaterialColor based on Modern Sapphire Primary
  static const MaterialColor _primarySwatch = MaterialColor(
    0xFF2563EB,
    <int, Color>{
      50: Color(0xFFEFF6FF),
      100: Color(0xFFDBEAFE),
      200: Color(0xFFBFDBFE),
      300: Color(0xFF93C5FD),
      400: Color(0xFF60A5FA),
      500: Color(0xFF3B82F6),
      600: Color(0xFF2563EB),
      700: Color(0xFF1D4ED8),
      800: Color(0xFF1E40AF),
      900: Color(0xFF1E3A8A),
    },
  );

  static ElevatedButtonThemeData _buildElevatedButtonTheme(Color bgColor) => ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: bgColor,
      foregroundColor: Colors.white,
      elevation: 0,
      shadowColor: Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
    ),
  );

  static InputDecorationTheme _buildInputDecorationTheme({
    required bool dark,
  }) => InputDecorationTheme(
    filled: true,
    fillColor: dark ? _darkBackground : _background,
    contentPadding: const EdgeInsets.symmetric(
      horizontal: 14,
      vertical: 12,
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(
        color: dark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        width: 0.8,
      ),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(
        color: dark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        width: 0.8,
      ),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(
        color: dark ? _primaryDarkMode : _primary,
        width: 1.0,
      ),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: dangerColor, width: 1.0),
    ),
    hintStyle: TextStyle(
      color: dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
      fontSize: 12,
    ),
  );

  // ================= LIGHT THEME =================
  static final ThemeData light = ThemeData(
    useMaterial3: true,
    fontFamily: 'Poppins',
    brightness: Brightness.light,
    primaryColor: _primary,
    primarySwatch: _primarySwatch,
    scaffoldBackgroundColor: _background,
    dividerColor: const Color(0xFFE2E8F0),
    dividerTheme: const DividerThemeData(
      color: Color(0xFFE2E8F0),
      thickness: 0.6,
      space: 1,
    ),
    dialogTheme: DialogThemeData(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0), width: 0.8),
      ),
    ),
    colorScheme: const ColorScheme.light(
      primary: _primary,
      secondary: _secondary,
      tertiary: _tertiary,
      surface: Colors.white,
      onSurface: Color(0xFF0F172A),
      background: _background,
      error: dangerColor,
    ),
    canvasColor: _background,
    cardColor: Colors.white,
    cardTheme: const CardThemeData(
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: Color(0xFF0F172A)),
      titleTextStyle: TextStyle(
        color: Color(0xFF0F172A),
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    elevatedButtonTheme: _buildElevatedButtonTheme(_primary),
    inputDecorationTheme: _buildInputDecorationTheme(dark: false),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0xFFE2E8F0), width: 0.8),
      ),
    ),
  );

  // ================= DARK THEME =================
  static final ThemeData dark = ThemeData(
    useMaterial3: true,
    fontFamily: 'Poppins',
    brightness: Brightness.dark,
    primaryColor: _primaryDarkMode,
    primarySwatch: _primarySwatch,
    scaffoldBackgroundColor: _darkBackground,
    dividerColor: const Color(0xFF334155),
    dividerTheme: const DividerThemeData(
      color: Color(0xFF334155),
      thickness: 0.6,
      space: 1,
    ),
    colorScheme: const ColorScheme.dark(
      primary: _primaryDarkMode,
      secondary: _secondary,
      tertiary: _tertiary,
      surface: _darkSurface,
      onSurface: Color(0xFFF8FAFC),
      background: _darkBackground,
      error: dangerColor,
    ),
    dialogTheme: DialogThemeData(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      backgroundColor: _darkSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFF334155), width: 0.8),
      ),
    ),
    cardColor: _darkSurface,
    cardTheme: const CardThemeData(
      elevation: 0,
      color: _darkSurface,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
    ),
    canvasColor: _darkBackground,
    appBarTheme: const AppBarTheme(
      backgroundColor: _darkSurface,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: Color(0xFFF8FAFC)),
      titleTextStyle: TextStyle(
        color: Color(0xFFF8FAFC),
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    elevatedButtonTheme: _buildElevatedButtonTheme(_primaryDarkMode),
    inputDecorationTheme: _buildInputDecorationTheme(dark: true),
    popupMenuTheme: PopupMenuThemeData(
      color: _darkSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0xFF334155), width: 0.8),
      ),
    ),
  );

  static ThemeData get basic => light;
}
