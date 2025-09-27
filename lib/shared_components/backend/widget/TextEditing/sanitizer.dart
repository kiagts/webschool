import 'package:characters/characters.dart';

class Sanitizer {
  static const blacklistRegex = r'[^\p{L}\p{M}\p{N}\p{P}\p{Sm}\p{Sc}\s$^=+~`|<>]';
  static const whitelistRegex = r'[\p{L}\p{M}\p{N}\p{P}\p{Sm}\p{Sc}\s$^=+~`|<>]';

  static String sanitizeUserInputExcerpt(String? input) {
    if (input == null) {
      return '';
    }

    var output = Sanitizer.sanitizeUserInput(input).replaceAll('\n', ' ');

    // Ensure the text has the right length limit
    if (output.characters.length > 50) {
      output = output.characters.take(50).toString();
    }

    return output;
  }

  static String sanitizeUserInput(String? input) {
    if (input == null) {
      return '';
    }

    return input.trim().replaceAll(RegExp(blacklistRegex, unicode: true), '');
  }
}
