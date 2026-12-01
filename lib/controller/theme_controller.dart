import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';

class ThemeController extends GetxController {
  RxBool isDark = false.obs;

  ThemeData get theme => isDark.value ? AppTheme.dark : AppTheme.light;

  final String _key = 'isDarkMode';

  Future<void> loadTheme(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    isDark.value = prefs.getBool(_key) ?? false;
    // if (context.mounted) {
    //   AppTheme.setNavigationBarTheme(context, isDark.value);
    // }
  }

  Future<void> swapTheme(BuildContext context) async {
    isDark.value = !isDark.value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, isDark.value);
    // if (context.mounted) {
    //   AppTheme.setNavigationBarTheme(context, isDark.value);
    // }
  }
}
