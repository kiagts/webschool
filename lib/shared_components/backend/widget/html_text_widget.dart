import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Clipboard
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_markdown_plus_latex/flutter_markdown_plus_latex.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/quill_helper.dart';
import 'package:translator/translator.dart';

import 'loading_animation_widget.dart';

class HtmlTextWidget extends StatefulWidget {
  final String text;
  final double? fontSize;

  /// If true, user can select text and translate selection.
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

  // ✅ Cached plain text version of markdown (used when fullText == null)
  late String _plainMarkdownText;

  // Selection state
  Timer? _selectionDebounce;
  String _selectedText = "";
  String _fullSelectableText = "";
  TextSelection? _lastSelection;

  // Popup menu state
  bool _menuOpen = false;
  String _lastShownSelectionKey = "";
  Offset? _lastTapGlobalPos;

  @override
  void initState() {
    super.initState();
    _processedMarkdown = _prepareContent(widget.text);
    _plainMarkdownText = _markdownToPlainText(_processedMarkdown);
  }

  @override
  void didUpdateWidget(covariant HtmlTextWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.isTranslatable != widget.isTranslatable || oldWidget.sourceLang != widget.sourceLang || oldWidget.targetLang != widget.targetLang) {
      setState(() {
        _processedMarkdown = _prepareContent(widget.text);
        _plainMarkdownText = _markdownToPlainText(_processedMarkdown);
      });
    }
  }

  @override
  void dispose() {
    _selectionDebounce?.cancel();
    super.dispose();
  }

  String _prepareContent(String rawDelta) {
    // Cek apakah string ini adalah JSON array (Delta format lama)
    if (rawDelta.trim().startsWith('[') && rawDelta.trim().endsWith(']')) {
      try {
        // Coba validasi apakah ini benar-benar JSON
        jsonDecode(rawDelta);
        return QuillHelper.deltaStringToMarkdown(rawDelta);
      } catch (e) {
        // Jika gagal decode, berarti ini murni Markdown. Langsung kembalikan.
        return rawDelta;
      }
    }

    // Jika bukan array, berarti ini format Markdown baru kita. Langsung kembalikan!
    return rawDelta;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Theme.of(context).colorScheme.onSurface;

    return SizedBox(
      width: double.infinity,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapDown: (d) => _lastTapGlobalPos = d.globalPosition,
        onLongPressStart: (d) => _lastTapGlobalPos = d.globalPosition,
        onPanDown: (d) => _lastTapGlobalPos = d.globalPosition,
        child: MarkdownBody(
          data: _processedMarkdown,

          // ✅ Use Markdown selectable mode (more reliable than SelectionArea for markdown)
          selectable: widget.isTranslatable,

          // ✅ Fires continuously while dragging selection handles; we debounce.
          onSelectionChanged: (String? fullText, TextSelection selection, SelectionChangedCause? cause) {
            if (!widget.isTranslatable) return;

            // ✅ When markdown contains rich spans (bold, italic, links), some builds return null.
            final effectiveFullText = fullText ?? _plainMarkdownText;
            if (effectiveFullText.isEmpty) return;

            _fullSelectableText = effectiveFullText;
            _lastSelection = selection;

            if (selection.isCollapsed) {
              _selectionDebounce?.cancel();
              _selectedText = "";
              _lastShownSelectionKey = "";
              return;
            }

            // Optional: filter causes (still allow drag; longPress alone is not enough)
            final allowed = cause == null || cause == SelectionChangedCause.longPress || cause == SelectionChangedCause.drag || cause == SelectionChangedCause.doubleTap || cause == SelectionChangedCause.tap;
            if (!allowed) return;

            final start = selection.start;
            final end = selection.end;
            if (start < 0 || end < 0 || start >= effectiveFullText.length || end > effectiveFullText.length) {
              return;
            }

            _selectedText = effectiveFullText.substring(start, end).trim();
            if (_selectedText.isEmpty) return;

            // ✅ "User finished selecting" == selection didn't change for 350ms
            _selectionDebounce?.cancel();
            _selectionDebounce = Timer(const Duration(milliseconds: 800), () {
              if (!mounted) return;
              if (_menuOpen) return;

              final s = _lastSelection;
              if (s == null || s.isCollapsed) return;

              final key = "${s.start}:${s.end}";
              if (key == _lastShownSelectionKey) return; // don't reopen for same selection

              _lastShownSelectionKey = key;
              _showTranslateMenu(context);
            });
          },
          builders: {
            'latex': LatexElementBuilder(),
          },
          extensionSet: md.ExtensionSet(
            [LatexBlockSyntax()],
            [LatexInlineSyntax()],
          ),
          styleSheet: MarkdownStyleSheet(
            p: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: widget.fontSize ?? 13,
              height: 1.6,
              color: textColor,
            ),
            a: TextStyle(color: textColor),
            h1: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textColor),
            h2: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textColor),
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
        ),
      ),
    );
  }

  // ---------------------------
  // Markdown -> Plain Text (robust for bold/italic/links)
  // ---------------------------

  String _markdownToPlainText(String markdownText) {
    final doc = md.Document(encodeHtml: false);
    final nodes = doc.parseLines(markdownText.split('\n'));

    final buffer = StringBuffer();

    void addSpaceIfNeeded() {
      if (buffer.isEmpty) return;
      final s = buffer.toString();
      if (s.isNotEmpty && !s.endsWith(' ') && !s.endsWith('\n')) buffer.write(' ');
    }

    void addNewlineIfNeeded() {
      if (buffer.isEmpty) return;
      final s = buffer.toString();
      if (!s.endsWith('\n')) buffer.write('\n');
    }

    bool isBlockTag(String tag) {
      return tag == 'p' || tag == 'li' || tag == 'h1' || tag == 'h2' || tag == 'h3' || tag == 'h4' || tag == 'h5' || tag == 'h6' || tag == 'blockquote' || tag == 'pre';
    }

    void walk(List<md.Node> list) {
      for (final node in list) {
        if (node is md.Text) {
          // md.Text can include multiple spaces; keep as-is
          buffer.write(node.text);
        } else if (node is md.Element) {
          final tag = node.tag;

          // Handle common structure with spacing
          if (tag == 'br') {
            buffer.write('\n');
            continue;
          }

          if (tag == 'li') {
            addNewlineIfNeeded();
            buffer.write('• ');
          } else if (isBlockTag(tag)) {
            addNewlineIfNeeded();
          } else {
            // inline element: ensure separation when needed
            addSpaceIfNeeded();
          }

          walk(node.children ?? const []);

          if (tag == 'li' || isBlockTag(tag)) {
            addNewlineIfNeeded();
          }
        }
      }
    }

    walk(nodes);

    // Normalize big gaps, keep indices fairly stable, and trim end only
    return buffer.toString().replaceAll(RegExp(r'\n{3,}'), '\n\n').trimRight();
  }

  // ---------------------------
  // Popup Menu near selection
  // ---------------------------

  Future<void> _showTranslateMenu(BuildContext context) async {
    final selected = _selectedText.trim();
    if (selected.isEmpty) return;

    // Best-effort anchor position.
    final fallback = Offset(MediaQuery.of(context).size.width / 2, 100);
    final pos = _lastTapGlobalPos ?? fallback;

    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final position = RelativeRect.fromRect(
      Rect.fromCenter(center: pos, width: 12, height: 12),
      Offset.zero & overlay.size,
    );

    _menuOpen = true;
    try {
      final result = await showMenu<String>(
        context: context,
        position: position,
        items: [
          PopupMenuItem(value: "translate", child: Text(AppHelper.translate("translate_label"))),
          PopupMenuItem(value: "copy", child: Text(AppHelper.translate("copy_label"))),
        ],
      );

      if (!mounted) return;

      if (result == "translate") {
        final toTranslate = _expandSelectionToSentenceBestEffort(
          fullText: _fullSelectableText,
          selection: _lastSelection,
          fallbackSelected: selected,
        );
        await _translateAndShow(context, toTranslate);
      } else if (result == "copy") {
        await Clipboard.setData(ClipboardData(text: selected));
      }
    } finally {
      _menuOpen = false;
    }
  }

  /// Expands selection to nearest sentence boundaries using indices.
  String _expandSelectionToSentenceBestEffort({
    required String fullText,
    required TextSelection? selection,
    required String fallbackSelected,
  }) {
    if (selection == null || selection.isCollapsed) return fallbackSelected;

    int start = selection.start;
    int end = selection.end;

    if (start < 0 || end < 0 || start >= fullText.length || end > fullText.length) {
      return fallbackSelected;
    }

    const boundaries = ['.', '!', '?', '。', '！', '？', '\n'];

    while (start > 0 && !boundaries.contains(fullText[start - 1])) {
      start--;
    }
    while (end < fullText.length && !boundaries.contains(fullText[end])) {
      end++;
    }
    if (end < fullText.length && boundaries.contains(fullText[end])) end++;

    final expanded = fullText.substring(start, end).trim();
    return expanded.isEmpty ? fallbackSelected : expanded;
  }

  // ---------------------------
  // Translation Logic
  // ---------------------------

  Future<void> _translateAndShow(BuildContext context, String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;

    // Loading
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.3),
      builder: (ctx) => const Center(
        child: SizedBox(
          width: 50,
          height: 50,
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
        Navigator.pop(context); // Close Loader
        _showModernDialog(clean, translation.text);
      }
    } catch (_) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppHelper.translate("connection_failed"))),
        );
      }
    }
  }

  // --- MODERN POPUP (Dark Mode Supported) ---
  void _showModernDialog(String original, String translated) {
    final String langLabel = "${widget.sourceLang.toUpperCase()} → ${widget.targetLang.toUpperCase()}";

    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bgColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textPrimary = isDark ? Colors.grey.shade300 : Colors.grey.shade600;
    final iconColor = isDark ? Colors.grey.shade500 : Colors.grey;

    final pillBg = isDark ? Colors.indigo.shade900.withOpacity(0.5) : Colors.indigo.shade50;
    final pillText = isDark ? Colors.indigo.shade100 : Colors.indigo.shade700;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "Close",
      barrierColor: Colors.black.withOpacity(0.6),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (ctx, anim1, anim2) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 500),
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
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          Text(
                            original.toSentenceCase(),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Icon(Icons.arrow_downward_rounded, color: iconColor.withOpacity(0.5), size: 24),
                          const SizedBox(height: 12),
                          Text(
                            translated.toSentenceCase(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFF6C63FF), fontStyle: FontStyle.italic),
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
