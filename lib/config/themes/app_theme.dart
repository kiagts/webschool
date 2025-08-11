import 'package:flutter/material.dart';
import 'package:skulhub/constans/assets_path.dart';

/// all custom application theme
class AppTheme {
  /// default application theme (dark)
  static ThemeData get dark => ThemeData(
    fontFamily: Font.poppins,
    primaryColorDark: const Color.fromRGBO(111, 88, 255, 1),
    primaryColor: const Color.fromRGBO(128, 109, 255, 1),
    primaryColorLight: const Color.fromRGBO(159, 84, 252, 1),
    brightness: Brightness.dark,
    primarySwatch: Colors.deepPurple,
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(backgroundColor: const Color.fromRGBO(128, 109, 255, 1)).merge(ButtonStyle(elevation: WidgetStateProperty.all(0))),
    ),

    canvasColor: const Color.fromRGBO(31, 29, 44, 1),
    cardColor: const Color.fromRGBO(38, 40, 55, 1),
  );

  /// light application theme
  static ThemeData get light => ThemeData(
    fontFamily: Font.poppins,
    primaryColorDark: const Color.fromRGBO(92, 64, 255, 1.0),
    primaryColor: const Color.fromRGBO(113, 84, 255, 1.0),
    primaryColorLight: const Color.fromRGBO(149, 58, 252, 1.0),
    scaffoldBackgroundColor: const Color.fromRGBO(245, 245, 245, 1.0),
    brightness: Brightness.light,
    primarySwatch: Colors.deepPurple,
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(backgroundColor: const Color.fromRGBO(128, 109, 255, 1)).merge(ButtonStyle(elevation: WidgetStateProperty.all(0))),
    ),
    canvasColor: const Color.fromRGBO(255, 255, 255, 1.0),
    cardColor: const Color.fromRGBO(255, 255, 255, 1.0),
    cardTheme: CardThemeData(
      elevation: 0.5,
      color: const Color.fromRGBO(255, 255, 255, 1.0),
      surfaceTintColor: const Color.fromRGBO(255, 255, 255, 1.0),
    ),
  );

  /// dark application theme (alias for basic)
  static ThemeData get basic => light;
}
