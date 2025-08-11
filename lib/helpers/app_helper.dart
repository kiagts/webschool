import 'package:easy_localization/easy_localization.dart';

class AppHelper {
  static String translate(String text) {
    return tr(text).replaceAll('_', ' ');
  }
}
