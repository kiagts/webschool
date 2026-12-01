import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/language/language.dart';
import 'package:skulhub/config/language/language_bottomsheet.dart';
import 'package:skulhub/features/frontend/text_style.dart';

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => showModalBottomSheet(
        context: context,
        builder: (context) => const LanguageBottomSheet(),
      ),

      icon: Icon(Remix.emphasis_cn, color: Colors.white),
      label: Text(Language.languageList().firstWhere((element) => Locale(element.languageCode) == context.locale).name, style: bodyMedium(color: Colors.white)),
    );
  }
}
