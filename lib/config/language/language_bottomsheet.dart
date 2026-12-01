// language_bottomsheet.dart
import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'language.dart';

class LanguageBottomSheet extends StatelessWidget {
  const LanguageBottomSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final currentLocale = context.locale;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).primaryColor;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // --- Drag Handle Pill ---
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 16),
                height: 4,
                width: 40,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),

            // --- Header Title ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Icon(EvaIcons.globe2Outline, color: primaryColor, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate("select_language"),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // --- Compact Language List ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: Language.languageList().map((language) {
                  final isSelected = currentLocale.languageCode == language.languageCode;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          context.setLocale(Locale(language.languageCode));
                          Navigator.pop(context);
                        },
                        borderRadius: BorderRadius.circular(12),
                        hoverColor: primaryColor.withOpacity(0.05),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: isSelected ? primaryColor.withOpacity(0.08) : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? primaryColor.withOpacity(0.3) : (isDark ? Colors.white10 : Colors.grey.shade200),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(language.flag, style: const TextStyle(fontSize: 20)),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Text(
                                  language.name,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                    color: isSelected ? primaryColor : Theme.of(context).colorScheme.onSurface,
                                  ),
                                ),
                              ),
                              if (isSelected) Icon(EvaIcons.checkmarkCircle2, color: primaryColor, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16), // Bottom breathing room
          ],
        ),
      ),
    );
  }
}
