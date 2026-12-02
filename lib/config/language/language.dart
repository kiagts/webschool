import 'package:material_ui/material_ui.dart';

// Jika CupertinoLocalizations muncul error merah (tidak ditemukan di material_ui),
// uncomment baris di bawah ini:
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoLocalizations, DefaultCupertinoLocalizations;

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

  static bool isSupportedLanguageCode(String languageCode) {
    return languageList().any((lang) => lang.languageCode == languageCode);
  }
}

class FallbackMaterialLocalizationsDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const FallbackMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => Language.isSupportedLanguageCode(locale.languageCode);

  @override
  Future<MaterialLocalizations> load(Locale locale) => DefaultMaterialLocalizations.load(locale);

  @override
  bool shouldReload(FallbackMaterialLocalizationsDelegate old) => false;
}

class FallbackCupertinoLocalizationsDelegate extends LocalizationsDelegate<CupertinoLocalizations> {
  const FallbackCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => Language.isSupportedLanguageCode(locale.languageCode);

  @override
  Future<CupertinoLocalizations> load(Locale locale) => DefaultCupertinoLocalizations.load(locale);

  @override
  bool shouldReload(FallbackCupertinoLocalizationsDelegate old) => false;
}
