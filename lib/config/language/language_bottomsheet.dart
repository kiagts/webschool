import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import 'language.dart';

class LanguageBottomSheet extends StatelessWidget {
  const LanguageBottomSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: Language.languageList().map((language) {
          return ListTile(
            leading: Text(language.flag, style: const TextStyle(fontSize: 24)),
            title: Text(language.name),
            onTap: () {
              context.setLocale(Locale(language.languageCode));
              Navigator.pop(context);
            },
          );
        }).toList(),
      ),
    );
  }
}
