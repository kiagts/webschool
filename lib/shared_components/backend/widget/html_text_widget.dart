import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:translator/translator.dart';
import 'package:skulhub/utils/helpers/quill_helper.dart';

import 'loading_animation_widget.dart';

class HtmlTextWidget extends StatefulWidget {
  final String text;
  final double? fontSize;

  /// If true, words are wrapped in links to allow tapping.
  final bool isTranslatable;

  /// Source language code (e.g., 'en', 'de').
  final String sourceLang;

  /// Target language code (e.g., 'id', 'en').
  final String targetLang;

  const HtmlTextWidget({
    super.key,
    required this.text,
    this.fontSize,
    this.isTranslatable = false, // Default is false
    this.sourceLang = 'en',
    this.targetLang = 'id',
  });

  @override
  State<HtmlTextWidget> createState() => _HtmlTextWidgetState();
}

class _HtmlTextWidgetState extends State<HtmlTextWidget> {
  final GoogleTranslator _translator = GoogleTranslator();
  late String _processedMarkdown;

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
      });
    }
  }

  String _prepareContent(String rawDelta) {
    String markdown = QuillHelper.deltaStringToMarkdown(rawDelta);

    if (!widget.isTranslatable) return markdown;

    // Wraps words in links for tapping
    // unicode: true supports foreign characters (German, French, etc.)
    final regex = RegExp(r'\b([\p{L}]+)\b', unicode: true);

    return markdown.replaceAllMapped(regex, (match) {
      final word = match.group(0);
      return '[$word](translate:$word)';
    });
  }

  @override
  Widget build(BuildContext context) {
    // 1. Get Theme Colors
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).textTheme.bodyMedium?.color ?? (isDark ? Colors.white : Colors.black);

    return SizedBox(
      width: double.infinity,
      child: MarkdownBody(
        data: _processedMarkdown,
        selectable: false,
        styleSheet: MarkdownStyleSheet(
          p: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: widget.fontSize ?? 14,
            height: 1.6,
            color: textColor,
          ),
          // Links look like normal text
          a: TextStyle(
            color: textColor,
            //decoration: TextDecoration.none,
          ),
          h1: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: textColor),
          h2: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: textColor),
          blockquote: TextStyle(
            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            fontStyle: FontStyle.italic,
          ),
          code: TextStyle(
            backgroundColor: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
            fontFamily: 'monospace',
            color: isDark ? Colors.white : Colors.black,
          ),
        ),

        onTapLink: (text, href, title) {
          if (href != null && href.startsWith('translate:')) {
            final wordToTranslate = href.substring(10);
            _translateAndShow(context, wordToTranslate);
          }
        },
      ),
    );
  }

  // --- Translation Logic ---

  Future<void> _translateAndShow(BuildContext context, String text) async {
    // Loading
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.3),
      builder: (ctx) => const Center(
        child: SizedBox(
          width: 50,
          height: 50,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      ),
    );

    try {
      var translation = await _translator.translate(
        text,
        from: widget.sourceLang,
        to: widget.targetLang,
      );

      if (mounted) {
        Navigator.pop(context); // Close Loader
        _showModernDialog(text, translation.text);
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Connection failed.")),
        );
      }
    }
  }

  // --- MODERN POPUP (Dark Mode Supported) ---
  void _showModernDialog(String original, String translated) {
    final String langLabel = "${widget.sourceLang.toUpperCase()} → ${widget.targetLang.toUpperCase()}";

    // 1. Determine Colors based on Theme
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Background Color
    final bgColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    // Primary Text Color (Original word)
    final textPrimary = isDark ? Colors.grey.shade300 : Colors.grey.shade600;
    // Header/Close Icon
    final iconColor = isDark ? Colors.grey.shade500 : Colors.grey;

    // "Pill" Colors (Language Label)
    final pillBg = isDark ? Colors.indigo.shade900.withOpacity(0.5) : Colors.indigo.shade50;
    final pillText = isDark ? Colors.indigo.shade100 : Colors.indigo.shade700;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "Close",
      barrierColor: Colors.black.withOpacity(0.6), // Slightly darker blur for dark mode
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (ctx, anim1, anim2) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(maxWidth: 500),
              margin: const EdgeInsets.all(kSpacing),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 1. Header (Language Direction)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          langLabel,
                          style: TextStyle(
                            color: pillText,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        borderRadius: BorderRadius.circular(20),
                        child: Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: Icon(Icons.close, color: iconColor, size: 20),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // 2. Original Word
                  Text(
                    original.toSentenceCase(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: textPrimary,
                    ),
                  ),

                  const SizedBox(height: 12),
                  Icon(Icons.arrow_downward_rounded, color: iconColor.withOpacity(0.5), size: 24),
                  const SizedBox(height: 12),

                  // 3. Translated Word
                  Text(
                    translated.toSentenceCase(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF6C63FF), // Keeps the signature violet (pops on black too)
                      letterSpacing: -0.5,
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
