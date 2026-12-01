import 'package:material_ui/material_ui.dart';

class Language {
  final int id;
  final String flag;
  final String name;
  final String languageCode;

  Language(this.id, this.flag, this.name, this.languageCode);

  static List<Language> languageList() {
    return <Language>[
      Language(1, "🇬🇧", "English", "en"),
      Language(2, "🇮🇩", "Indonesia", "id"),
      Language(3, "🇲🇾", "Malaysia", "ms"),

      // Language(4, "🇸🇦", "Arabic", "ar"),
      // Language(5, "🇫🇷", "French", "fr"),
    ];
  }

  static List<Locale> supportedLocales() {
    return languageList().map((lang) => Locale(lang.languageCode)).toList();
  }
}
