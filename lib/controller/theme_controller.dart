import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';

class ThemeController extends GetxController {
  RxBool isDark = false.obs;

  ThemeData get theme => isDark.value ? AppTheme.dark : AppTheme.light;

  final String _key = 'isDarkMode';

  @override
  void onInit() {
    super.onInit();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    isDark.value = prefs.getBool(_key) ?? false;

    // Set warna navigation bar pertama kali
    final context = AppRoutes.rootNavigatorKey.currentContext;
    if (context != null && context.mounted) {
      AppTheme.setNavigationBarTheme(context);
    }
  }

  Future<void> swapTheme() async {
    isDark.value = !isDark.value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, isDark.value);

    // Set warna navigation bar pertama kali
    final context = AppRoutes.rootNavigatorKey.currentContext;
    if (context != null && context.mounted) {
      AppTheme.setNavigationBarTheme(context);
    }
  }
}
