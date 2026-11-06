import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/quill_helper.dart';
import 'package:translator/translator.dart';

import 'loading_animation_widget.dart';

class HtmlTextWidget extends StatefulWidget {
  final String text;
  final double? fontSize;

  /// If true, user can select text and translate the exact selection.
  final bool isTranslatable;

  /// Source language code (e.g., 'en', 'de').
  final String sourceLang;

  /// Target language code (e.g., 'id', 'en').
  final String targetLang;

  const HtmlTextWidget({
    super.key,
    required this.text,
    this.fontSize,
    this.isTranslatable = false,
    this.sourceLang = 'en',
    this.targetLang = 'id',
  });

  @override
  State<HtmlTextWidget> createState() => _HtmlTextWidgetState();
}

class _HtmlTextWidgetState extends State<HtmlTextWidget> {
  final GoogleTranslator _translator = GoogleTranslator();
  late String _processedMarkdown;

  // Selection & Pointer state
  Timer? _selectionDebounce;
  String _selectedText = '';
  String _lastShownSelectionText = '';
  bool _isPointerDown = false;
  bool _menuOpen = false;
  Offset? _lastTapGlobalPos;

  @override
  void initState() {
    super.initState();
    _processedMarkdown = _prepareContent(widget.text);
  }

  @override
  void didUpdateWidget(covariant HtmlTextWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.isTranslatable != widget.isTranslatable || oldWidget.sourceLang != widget.sourceLang || oldWidget.targetLang != widget.targetLang) {
      setState(() {
        _processedMarkdown = _prepareContent(widget.text);
        _selectedText = '';
        _lastShownSelectionText = '';
      });
    }
  }

  @override
  void dispose() {
    _selectionDebounce?.cancel();
    super.dispose();
  }

  String _prepareContent(String rawDelta) {
    final trimmed = rawDelta.trim();
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
      try {
        jsonDecode(trimmed);
        return QuillHelper.deltaStringToMarkdown(rawDelta);
      } catch (_) {
        return rawDelta;
      }
    }
    return rawDelta;
  }

  /// Schedules the Translate/Copy popup ONLY after the user has released their pointer/finger.
  /// Never fires while [_isPointerDown] is true, preventing premature popups during long selections.
  void _scheduleTranslatePopupIfSelected() {
    if (!widget.isTranslatable) return;
    _selectionDebounce?.cancel();

    if (_isPointerDown || _menuOpen) return;
    if (_selectedText.trim().isEmpty) return;

    _selectionDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted || _isPointerDown || _menuOpen) return;
      final selected = _selectedText.trim();
      if (selected.isEmpty) return;
      if (selected == _lastShownSelectionText) return;

      _lastShownSelectionText = selected;
      _showTranslateMenu(context, selected);
    });
  }

  @override
  Widget build(BuildContext context) {
    final markdownBody = MarkdownBody(
      data: _processedMarkdown,
      selectable: false,
      fitContent: false,
      builders: {
        'latex': LatexElementBuilder(),
      },
      extensionSet: md.ExtensionSet(
        [
          ...md.ExtensionSet.gitHubFlavored.blockSyntaxes,
          LatexBlockSyntax(),
        ],
        [
          ...md.ExtensionSet.gitHubFlavored.inlineSyntaxes,
          LatexInlineSyntax(),
        ],
      ),
      styleSheet: _buildModernMinimalistStyleSheet(context),
    );

    if (!widget.isTranslatable) {
      return SizedBox(
        width: double.infinity,
        child: markdownBody,
      );
    }

    return SizedBox(
      width: double.infinity,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (event) {
          _isPointerDown = true;
          _lastTapGlobalPos = event.position;
          // Cancel any pending popup while user is pressing/dragging
          _selectionDebounce?.cancel();
        },
        onPointerMove: (event) {
          _isPointerDown = true;
          _lastTapGlobalPos = event.position;
          // Keep cancelling while dragging so popup never interrupts active selection
          _selectionDebounce?.cancel();
        },
        onPointerUp: (event) {
          _isPointerDown = false;
          _lastTapGlobalPos = event.position;
          // User finished selecting and lifted finger/mouse button -> trigger popup
          _scheduleTranslatePopupIfSelected();
        },
        onPointerCancel: (_) {
          _isPointerDown = false;
          _selectionDebounce?.cancel();
        },
        child: SelectionArea(
          // Suppress default browser/system context menu so only our custom Translate/Copy popup appears
          contextMenuBuilder: (_, __) => const SizedBox.shrink(),
          onSelectionChanged: (content) {
            if (!widget.isTranslatable) return;
            final exactSelected = content?.plainText.trim() ?? '';
            _selectedText = exactSelected;

            if (exactSelected.isEmpty) {
              _selectionDebounce?.cancel();
              _lastShownSelectionText = '';
              return;
            }

            // Only schedule if pointer is already up (e.g. mobile handle release or double-tap)
            if (!_isPointerDown) {
              _scheduleTranslatePopupIfSelected();
            }
          },
          child: markdownBody,
        ),
      ),
    );
  }

  // =====================================================================
  // MODERN MINIMALIST EDITORIAL MARKDOWN STYLESHEET
  // =====================================================================
  MarkdownStyleSheet _buildModernMinimalistStyleSheet(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.primaryColor;
    final double baseSize = widget.fontSize ?? 13.5;

    final Color textMain = isDark ? Colors.white.withOpacity(0.92) : theme.colorScheme.onSurface.withOpacity(0.88);
    final Color textStrong = isDark ? Colors.white : theme.colorScheme.onSurface;
    final Color textMuted = isDark ? Colors.white.withOpacity(0.62) : theme.colorScheme.onSurface.withOpacity(0.60);
    final Color borderColor = isDark ? Colors.white.withOpacity(0.08) : theme.dividerColor.withOpacity(0.12);
    final Color surfaceSubtle = isDark
        ? const Color(0xFF161C2A)
        : Color.alphaBlend(
            primaryColor.withOpacity(0.035),
            theme.scaffoldBackgroundColor,
          );
    final Color codeBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
    final Color codeBlockBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    return MarkdownStyleSheet(
      // Paragraph
      p: TextStyle(
        fontSize: baseSize,
        height: 1.72,
        letterSpacing: 0.1,
        fontWeight: FontWeight.w400,
        color: textMain,
      ),
      pPadding: const EdgeInsets.only(bottom: 10),

      // Inline formatting
      strong: TextStyle(
        fontSize: baseSize,
        fontWeight: FontWeight.w700,
        color: textStrong,
      ),
      em: TextStyle(
        fontSize: baseSize,
        fontStyle: FontStyle.italic,
        color: textMain,
      ),
      del: TextStyle(
        fontSize: baseSize,
        decoration: TextDecoration.lineThrough,
        color: textMuted,
      ),
      a: TextStyle(
        fontSize: baseSize,
        fontWeight: FontWeight.w600,
        color: primaryColor,
        decoration: TextDecoration.underline,
        decorationColor: primaryColor.withOpacity(0.45),
      ),

      // Editorial Headings
      h1: TextStyle(
        fontSize: baseSize + 7,
        fontWeight: FontWeight.w800,
        height: 1.3,
        letterSpacing: -0.4,
        color: textStrong,
      ),
      h1Padding: const EdgeInsets.only(top: 14, bottom: 8),
      h2: TextStyle(
        fontSize: baseSize + 4.5,
        fontWeight: FontWeight.w800,
        height: 1.35,
        letterSpacing: -0.3,
        color: textStrong,
      ),
      h2Padding: const EdgeInsets.only(top: 12, bottom: 6),
      h3: TextStyle(
        fontSize: baseSize + 2.5,
        fontWeight: FontWeight.w700,
        height: 1.4,
        letterSpacing: -0.2,
        color: textStrong,
      ),
      h3Padding: const EdgeInsets.only(top: 10, bottom: 4),
      h4: TextStyle(
        fontSize: baseSize + 1,
        fontWeight: FontWeight.w700,
        height: 1.45,
        color: textStrong,
      ),
      h4Padding: const EdgeInsets.only(top: 8, bottom: 4),
      h5: TextStyle(
        fontSize: baseSize,
        fontWeight: FontWeight.w700,
        color: textStrong,
      ),
      h6: TextStyle(
        fontSize: baseSize - 0.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: textMuted,
      ),

      // Lists
      listIndent: 20.0,
      listBulletPadding: const EdgeInsets.only(right: 6),
      listBullet: TextStyle(
        fontSize: baseSize,
        fontWeight: FontWeight.w700,
        height: 1.65,
        color: primaryColor,
      ),
      blockSpacing: 12.0,

      // Modern Minimalist Blockquote
      blockquote: TextStyle(
        fontSize: baseSize - 0.2,
        height: 1.65,
        fontStyle: FontStyle.italic,
        color: textMuted,
      ),
      blockquotePadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 12,
      ),
      blockquoteDecoration: BoxDecoration(
        color: surfaceSubtle,
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(12),
          bottomRight: Radius.circular(12),
          topLeft: Radius.circular(4),
          bottomLeft: Radius.circular(4),
        ),
        border: Border(
          left: BorderSide(
            color: primaryColor,
            width: 3.5,
          ),
        ),
      ),

      // Inline Code & Code Blocks
      code: TextStyle(
        fontSize: baseSize * 0.88,
        fontFamily: 'monospace',
        fontWeight: FontWeight.w600,
        backgroundColor: codeBg,
        color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF),
      ),
      codeblockPadding: const EdgeInsets.all(14),
      codeblockDecoration: BoxDecoration(
        color: codeBlockBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),

      // Clean Minimalist Tables
      tableHead: TextStyle(
        fontSize: baseSize - 1,
        fontWeight: FontWeight.w700,
        color: textStrong,
      ),
      tableBody: TextStyle(
        fontSize: baseSize - 1,
        height: 1.5,
        color: textMain,
      ),
      tableCellsPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 9,
      ),
      tableBorder: TableBorder.all(
        color: borderColor,
        width: 1,
        borderRadius: BorderRadius.circular(10),
      ),
      tableCellsDecoration: BoxDecoration(
        color: isDark ? Colors.transparent : theme.cardColor,
      ),

      // Horizontal Rule Divider
      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: borderColor,
            width: 1,
          ),
        ),
      ),
    );
  }

  // =====================================================================
  // POPUP MENU NEAR SELECTION (FIRES ONLY AFTER POINTER RELEASE)
  // =====================================================================
  Future<void> _showTranslateMenu(
    BuildContext context,
    String exactSelectedText,
  ) async {
    final selected = exactSelectedText.trim();
    if (selected.isEmpty) return;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.primaryColor;

    final fallback = Offset(MediaQuery.of(context).size.width / 2, 120);
    final pos = _lastTapGlobalPos ?? fallback;

    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;

    final position = RelativeRect.fromRect(
      Rect.fromCenter(center: pos, width: 12, height: 12),
      Offset.zero & overlay.size,
    );

    _menuOpen = true;
    try {
      final result = await showMenu<String>(
        context: context,
        position: position,
        color: isDark ? const Color(0xFF1E2638) : Colors.white,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isDark ? Colors.white.withOpacity(0.1) : theme.dividerColor.withOpacity(0.12),
          ),
        ),
        items: [
          PopupMenuItem<String>(
            value: 'translate',
            height: 40,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Remix.translate_2,
                    size: 14,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  AppHelper.translate('translate_label'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: 'copy',
            height: 40,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Remix.file_copy_line,
                    size: 14,
                    color: theme.colorScheme.onSurface.withOpacity(0.75),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  AppHelper.translate('copy_label'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      );

      if (!mounted) return;

      // Use the latest exact selection if the user adjusted it, otherwise the captured selection
      final targetText = _selectedText.trim().isNotEmpty ? _selectedText.trim() : selected;

      if (result == 'translate') {
        // Translate ONLY the exact selected text (never expand to whole paragraph!)
        await _translateAndShow(context, targetText);
      } else if (result == 'copy') {
        await Clipboard.setData(ClipboardData(text: targetText));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppHelper.translate('copied_to_clipboard')),
              duration: const Duration(seconds: 1),
            ),
          );
        }
      }
    } finally {
      _menuOpen = false;
      // Allow re-triggering if user selects again
      _lastShownSelectionText = '';
    }
  }

  // =====================================================================
  // TRANSLATION EXECUTION (TRANSLATES ONLY THE EXACT SELECTED TEXT)
  // =====================================================================
  Future<void> _translateAndShow(BuildContext context, String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.28),
      builder: (ctx) => const Center(
        child: SizedBox(
          width: 48,
          height: 48,
          child: LoadingAnimationWidget(),
        ),
      ),
    );

    try {
      final translation = await _translator.translate(
        clean,
        from: widget.sourceLang,
        to: widget.targetLang,
      );

      if (mounted) {
        Navigator.pop(context); // Close loader
        _showModernDialog(clean, translation.text.trim());
      }
    } catch (_) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppHelper.translate('connection_failed'))),
        );
      }
    }
  }

  // =====================================================================
  // MODERN MINIMALIST TRANSLATION DIALOG (DARK & LIGHT MODE)
  // =====================================================================
  void _showModernDialog(String original, String translated) {
    final String langLabel = '${widget.sourceLang.toUpperCase()} → ${widget.targetLang.toUpperCase()}';

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = theme.primaryColor;

    final Color bgColor = isDark ? const Color(0xFF161C2A) : Colors.white;
    final Color surfaceBox = isDark ? const Color(0xFF0F1522) : const Color(0xFFF8FAFC);
    final Color borderColor = isDark ? Colors.white.withOpacity(0.08) : theme.dividerColor.withOpacity(0.12);
    final Color textMain = theme.colorScheme.onSurface;
    final Color textSub = theme.colorScheme.onSurface.withOpacity(0.62);

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Colors.black.withOpacity(0.55),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, anim1, anim2) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 500),
              margin: const EdgeInsets.all(kSpacing),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(isDark ? 0.4 : 0.16),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Bar: Language Pair Badge + Copy + Close
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: primaryColor.withOpacity(0.28),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Remix.translate_2,
                              size: 13,
                              color: primaryColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              langLabel,
                              style: TextStyle(
                                color: primaryColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () async {
                          await Clipboard.setData(
                            ClipboardData(text: translated),
                          );
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppHelper.translate('copied_to_clipboard'),
                                ),
                                duration: const Duration(seconds: 1),
                              ),
                            );
                          }
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: surfaceBox,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Remix.file_copy_line,
                                size: 13,
                                color: textSub,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                AppHelper.translate('copy_label'),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: textMain,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.all(5.5),
                          decoration: BoxDecoration(
                            color: surfaceBox,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor),
                          ),
                          child: Icon(
                            Remix.close_line,
                            color: textSub,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Scrollable Original & Translated Content
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Original Selected Text Box
                          Text(
                            AppHelper.translate('original_text').toUpperCase(),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: textSub,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: surfaceBox,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: SelectableText(
                              original,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.55,
                                fontWeight: FontWeight.w500,
                                color: textSub,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Translated Result Box
                          Text(
                            AppHelper.translate('translated_text').toUpperCase(),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: primaryColor.withOpacity(
                                isDark ? 0.12 : 0.06,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: primaryColor.withOpacity(0.28),
                              ),
                            ),
                            child: SelectableText(
                              translated,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.6,
                                fontWeight: FontWeight.w700,
                                color: textMain,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim1, anim2, child) {
        return Transform.scale(
          scale: Curves.easeOutBack.transform(anim1.value),
          child: Opacity(opacity: anim1.value, child: child),
        );
      },
    );
  }
}
