import 'package:flutter_quill/quill_delta.dart';
import 'package:markdown_quill/markdown_quill.dart';
import 'package:vsc_quill_delta_to_html/vsc_quill_delta_to_html.dart';

import 'app_helper.dart';

class QuillHelper {
  static final RegExp _htmlTagRegex = RegExp(r"<[^>]*>", multiLine: true, caseSensitive: true);
  static final RegExp _latexSpanRegex = RegExp(
    r'\$\$[\s\S]*?\$\$|\$[^$\n]+?\$|\\\[[\s\S]*?\\\]|\\\([\s\S]*?\\\)',
  );
  static final RegExp _literalNewlineRegex = RegExp(
    r'\\+n(?!(?:eq|e|u|abla|ot|otin|eg|i|atural|less|gtr|leq|geq|mid|parallel|vdash|warrow|ewline|oindent|ormalsize|onumber)(?![a-zA-Z]))',
  );
  static final RegExp _escapedSlashDoubleNewlineRegex = RegExp(r'(?:\\*/n){2,}');
  static final RegExp _slashNewlineRegex = RegExp(
    r'(?<!://)(?<!\b[a-zA-Z0-9])\\*/n(?![a-z])',
  );
  static final RegExp _strayLeadingBackslashRegex = RegExp(
    r'(^|\n)[ \t]*\\+(?=[ \t]*(?:\n|$)|[ \t]+|[^a-z\\])',
  );
  static final RegExp _strayTrailingBackslashRegex = RegExp(r'\\+(?=[ \t]*\n)');
  static final RegExp _inlineParenLatexRegex = RegExp(r'\\\(\s*([\s\S]*?)\s*\\\)');
  static final RegExp _blockBracketLatexRegex = RegExp(r'\\\[\s*([\s\S]*?)\s*\\\]');
  static final RegExp _parenTemplateLatexRegex = RegExp(r'\(\s*\$\{\s*([^}\$\n]+?)\s*\}\$?\s*\)');
  static final RegExp _bareTemplateLatexRegex = RegExp(r'\$\{\s*([^}\$\n]+?)\s*\}(?!\$)');
  static final RegExp _parenWrappedLatexRegex = RegExp(r'\(\s*\$([^$\n]+?)\$\s*\)');
  static final RegExp _tableSeparatorRegex = RegExp(r'\|\s*:?-{2,}:?\s*(?:\|\s*:?-{2,}:?\s*)+\|');
  static final RegExp _beforeTableSepPipesRegex = RegExp(r'\|\s*\|\s*(?=:?-{2,})');
  static final RegExp _afterTableSepPipesRegex = RegExp(r'(:?-{2,}:?\s*\|)\s*\|');
  static final RegExp _collapsedRowPipesRegex = RegExp(r'\|\s+\|');

  // Regexes for stripping leading question numbers & option prefixes (for randomizable questions/options)
  static final RegExp _standaloneQuestionHeaderLineRegex = RegExp(
    r'^(?:\*{1,2})?(?:(?:Soal|Nomor|No\.?|Question|Pertanyaan|Q)\s*(?:No\.?\s*)?)(?:\(\d{1,3}\)|\[\d{1,3}\]|\d{1,3}[\.\)\-:]?)(?:\*{1,2})?\s*$',
    caseSensitive: false,
  );
  static final RegExp _leadingQuestionNumberPrefixRegex = RegExp(
    r'^(?:\*{1,2})?(?:(?:Soal|Nomor|No\.?|Question|Pertanyaan|Q)\s*(?:No\.?\s*)?)?(?:\(\d{1,3}\)|\[\d{1,3}\]|\d{1,3}\s*[\.\)\-:])(?:\*{1,2})?\s+',
    caseSensitive: false,
  );
  static final RegExp _statementTwoLineRegex = RegExp(r'^\s*2[\)\.]\s+');
  static final RegExp _statementOneStartRegex = RegExp(r'^1[\)\.]\s+');
  static final RegExp _statementPairStartRegex = RegExp(
    r'^\d+[\.\)]\s*(?:dan|and|atau|or|,|&)\b',
    caseSensitive: false,
  );
  static final RegExp _optionPairGuardRegex = RegExp(
    r'^[A-Fa-f]\s+(?:dan|and|atau|or|&)\s+[A-Fa-f]\b',
    caseSensitive: false,
  );
  static final RegExp _leadingOptionPrefixRegex = RegExp(
    r'^(?:\*{1,2})?(?:(?:Opsi|Option|Pilihan)\s+)?(?:\([A-Fa-f]\)|\[[A-Fa-f]\]|[A-Fa-f]\s*[\.\)\-:])(?:\*{1,2})?\s*',
    caseSensitive: false,
  );
  static final RegExp _trailingKeyMarkerRegex = RegExp(
    r'(?:\s*(?:\[KEY\]|\[KUNCI\]))|\*+$',
    caseSensitive: false,
  );

  static String deltaStringToHTML(String text) {
    final decoded = AppHelper.jsonDecodeHelper(text);
    final isValid = isQuillDeltaValid(decoded);
    if (!isValid) {
      return text.replaceAll(_htmlTagRegex, '');
    }
    final deltaOps = (decoded as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final converter = QuillDeltaToHtmlConverter(deltaOps);
    return converter.convert();
  }

  static String deltaStringToMarkdown(String text) {
    if (text.trim().isEmpty) return "";

    final decoded = AppHelper.jsonDecodeHelper(text);
    final isValid = isQuillDeltaValid(decoded);
    if (!isValid) return sanitizeMarkdownAndLatex(text);

    try {
      final List<dynamic> jsonList = decoded;
      final delta = Delta.fromJson(jsonList);
      final converter = DeltaToMarkdown();
      return sanitizeMarkdownAndLatex(converter.convert(delta));
    } catch (e) {
      return sanitizeMarkdownAndLatex(text);
    }
  }

  /// Strips leading question numbers (e.g. "6. ...", "Soal No. 6: ...", "(6) ...")
  /// so question stems are 100% pure and safe for random question shuffling.
  /// Preserves numbered statement lists (e.g. "1) ...\n2) ...").
  static String stripLeadingQuestionNumber(String raw) {
    if (raw.trim().isEmpty) return raw;

    String s = raw.trim();
    List<String> lines = s.split('\n');
    while (lines.isNotEmpty && lines.first.trim().isEmpty) {
      lines.removeAt(0);
    }
    if (lines.isEmpty) return '';

    // If the first line is a standalone header like "Soal 6" or "Nomor 6:", remove that header line
    if (lines.length > 1 && _standaloneQuestionHeaderLineRegex.hasMatch(lines.first.trim())) {
      lines.removeAt(0);
      while (lines.isNotEmpty && lines.first.trim().isEmpty) {
        lines.removeAt(0);
      }
      if (lines.isEmpty) return '';
    }

    final String firstLine = lines.first.trim();

    // Preserve if it is a statement pair like "1) dan 2)"
    if (_statementPairStartRegex.hasMatch(firstLine)) {
      return lines.join('\n').trim();
    }

    // Preserve if the question starts directly with a numbered statement list "1) ... \n 2) ..."
    final bool hasSecondStatement = lines.skip(1).any((l) => _statementTwoLineRegex.hasMatch(l));
    if (hasSecondStatement && _statementOneStartRegex.hasMatch(firstLine)) {
      return lines.join('\n').trim();
    }

    String cleanedFirst = firstLine.replaceFirst(_leadingQuestionNumberPrefixRegex, '');
    // In case of double prefix like "Soal 6. 6. ...", strip once more if not a statement list
    if (cleanedFirst != firstLine && !_statementOneStartRegex.hasMatch(cleanedFirst)) {
      cleanedFirst = cleanedFirst.replaceFirst(_leadingQuestionNumberPrefixRegex, '');
    }

    lines[0] = cleanedFirst;
    return lines.join('\n').trim();
  }

  /// Strips leading option letters (e.g. "A. ...", "b) ...", "(C) ...", "**D.** ...")
  /// and trailing key markers so options are 100% pure and safe for option shuffling.
  static String stripLeadingOptionPrefix(String raw) {
    if (raw.trim().isEmpty) return raw;

    String s = raw.trim().replaceAll(_trailingKeyMarkerRegex, '').trim();
    if (_optionPairGuardRegex.hasMatch(s) || _statementPairStartRegex.hasMatch(s)) {
      return s;
    }

    String cleaned = s.replaceFirst(_leadingOptionPrefixRegex, '').trim();
    // Strip second time if option had duplicate prefix like "A. A. ..."
    if (cleaned != s && !_optionPairGuardRegex.hasMatch(cleaned)) {
      cleaned = cleaned.replaceFirst(_leadingOptionPrefixRegex, '').trim();
    }
    return cleaned;
  }

  /// Converts literal \n, \\n, /n, \/n, and /n/n into real newlines outside LaTeX spans
  /// and cleans stray backslashes at line/paragraph boundaries without corrupting LaTeX commands.
  static String _convertLiteralNewlinesOutsideLatex(String input) {
    final StringBuffer out = StringBuffer();
    int lastEnd = 0;

    for (final match in _latexSpanRegex.allMatches(input)) {
      if (match.start > lastEnd) {
        out.write(_replaceNewlineTokens(input.substring(lastEnd, match.start)));
      }
      out.write(match.group(0));
      lastEnd = match.end;
    }

    if (lastEnd < input.length) {
      out.write(_replaceNewlineTokens(input.substring(lastEnd)));
    }
    return out.toString();
  }

  static String _replaceNewlineTokens(String segment) {
    String s = segment.replaceAll(_literalNewlineRegex, '\n').replaceAll(_escapedSlashDoubleNewlineRegex, '\n\n').replaceAll(_slashNewlineRegex, '\n').replaceAll(_strayTrailingBackslashRegex, '');
    s = s.replaceAllMapped(_strayLeadingBackslashRegex, (m) => m.group(1)!);
    return s;
  }

  /// Normalizes collapsed single-line Markdown tables (`| A | B | |---|---| | 1 | 2 |`)
  /// into multi-line GFM tables and cleans problematic parenthesized/template LaTeX like `(${k})`.
  static String sanitizeMarkdownAndLatex(
    String raw, {
    bool isQuestionStem = false,
    bool isOption = false,
  }) {
    if (raw.trim().isEmpty) return raw;

    String s = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    // 1. Convert literal \n, \\n, /n, \/n, and /n/n outside LaTeX spans without corrupting LaTeX commands
    s = _convertLiteralNewlinesOutsideLatex(s);

    // 2. Fix LaTeX inside parentheses or template braces e.g. (${k}), ${k}, ($k$), \(...\)
    s = s.replaceAllMapped(_inlineParenLatexRegex, (m) => '\$${m.group(1)}\$');
    s = s.replaceAllMapped(_blockBracketLatexRegex, (m) => '\$\$${m.group(1)}\$\$');
    s = s.replaceAllMapped(_parenTemplateLatexRegex, (m) => '\$${m.group(1)!.trim()}\$');
    s = s.replaceAllMapped(_bareTemplateLatexRegex, (m) => '\$${m.group(1)!.trim()}\$');
    s = s.replaceAllMapped(_parenWrappedLatexRegex, (m) => '\$${m.group(1)!.trim()}\$');

    if (isQuestionStem) {
      s = stripLeadingQuestionNumber(s);
    } else if (isOption) {
      s = stripLeadingOptionPrefix(s);
    }

    // 3. Repair Markdown tables (escaped pipes/dashes, collapsed rows, & Quill double-newlines)
    if (!s.contains('|')) {
      return s.trim();
    }

    final List<String> lines = s.split('\n').map((line) {
      final String t = line.trim();
      if (t.startsWith('|') || t.startsWith(r'\|')) {
        return line.replaceAll(r'\|', '|').replaceAll(r'\-', '-');
      }
      return line;
    }).toList();

    if (!lines.any((l) => _tableSeparatorRegex.hasMatch(l))) {
      return s.trim();
    }

    final List<String> outLines = [];

    for (int i = 0; i < lines.length; i++) {
      final String line = lines[i];
      final bool isSepLine = _tableSeparatorRegex.hasMatch(line);
      final bool isCollapsedDataLine = line.trim().startsWith('|') && _collapsedRowPipesRegex.hasMatch(line);

      if (isSepLine || isCollapsedDataLine) {
        String fixed = line.replaceAll(_beforeTableSepPipesRegex, '|\n|').replaceAllMapped(_afterTableSepPipesRegex, (m) => '${m.group(1)}\n|').replaceAll(_collapsedRowPipesRegex, '|\n|');

        final List<String> sublines = fixed.split('\n');
        final List<String> cleanedSub = [];

        for (final sl in sublines) {
          String st = sl.trim();
          if (st.isEmpty) continue;

          if (!st.startsWith('|') && st.contains('|')) {
            final int firstPipe = st.indexOf('|');
            final String lead = st.substring(0, firstPipe).trim();
            final String rest = st.substring(firstPipe).trim();
            if (lead.isNotEmpty) {
              cleanedSub.add(lead);
              cleanedSub.add('');
            }
            st = rest;
          }

          if (st.startsWith('|') && !st.endsWith('|') && st.substring(1).contains('|')) {
            final int lastPipe = st.lastIndexOf('|');
            final String tblPart = st.substring(0, lastPipe + 1).trim();
            final String trail = st.substring(lastPipe + 1).trim();
            cleanedSub.add(tblPart);
            if (trail.isNotEmpty) {
              cleanedSub.add('');
              cleanedSub.add(trail);
            }
          } else {
            cleanedSub.add(st);
          }
        }

        if (outLines.isNotEmpty && outLines.last.trim().isNotEmpty && !outLines.last.trim().startsWith('|')) {
          outLines.add('');
        }
        outLines.addAll(cleanedSub);
      } else {
        outLines.add(line);
      }
    }

    // 4. Remove blank lines sandwiched between consecutive table rows (caused by DeltaToMarkdown)
    final List<String> finalLines = [];
    for (int i = 0; i < outLines.length; i++) {
      final String curr = outLines[i];
      if (curr.trim().isEmpty) {
        String prevNonEmpty = '';
        for (int p = finalLines.length - 1; p >= 0; p--) {
          if (finalLines[p].trim().isNotEmpty) {
            prevNonEmpty = finalLines[p].trim();
            break;
          }
        }
        String nextNonEmpty = '';
        for (int n = i + 1; n < outLines.length; n++) {
          if (outLines[n].trim().isNotEmpty) {
            nextNonEmpty = outLines[n].trim();
            break;
          }
        }
        if (prevNonEmpty.startsWith('|') && nextNonEmpty.startsWith('|')) {
          continue;
        }
      }
      finalLines.add(curr);
    }

    return finalLines.join('\n').trim();
  }

  static bool isQuillDeltaValid(dynamic delta) {
    if (delta is List) {
      for (var entry in delta) {
        if (entry is Map && entry.containsKey('insert')) {
          // Valid Quill op
        } else {
          return false;
        }
      }
      return true;
    }
    return false;
  }
}
