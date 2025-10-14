import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:markdown/markdown.dart' as md;
import 'package:markdown_quill/markdown_quill.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class SlideDescriptionWidget extends StatefulWidget {
  final String description;
  final TextEditingController textController;
  final FocusNode focusNode;
  final GlobalKey<EditableTextState> editableTextKey;
  final VoidCallback onToggleEditing;
  final bool isEditing;

  const SlideDescriptionWidget({
    super.key,
    required this.description,
    required this.textController,
    required this.focusNode,
    required this.editableTextKey,
    required this.onToggleEditing,
    required this.isEditing,
  });

  @override
  SlideDescriptionWidgetState createState() => SlideDescriptionWidgetState();
}

class SlideDescriptionWidgetState extends State<SlideDescriptionWidget> {
  late quill.QuillController _quillController;
  late MarkdownToDelta _mdToDelta;
  late DeltaToMarkdown _deltaToMd;

  @override
  void initState() {
    super.initState();
    // Configure markdown parser
    final mdDocument = md.Document(
      encodeHtml: false,
      extensionSet: md.ExtensionSet.gitHubFlavored,
    );

    _mdToDelta = MarkdownToDelta(
      markdownDocument: mdDocument,
    );

    _deltaToMd = DeltaToMarkdown();

    // Initialize QuillController with empty document
    _quillController = quill.QuillController(
      document: quill.Document(),
      selection: const TextSelection.collapsed(offset: 0),
    );

    // If starting in editing mode, convert markdown to Delta
    if (widget.isEditing) {
      _convertMarkdownToDelta();
      widget.focusNode.requestFocus();
    }
  }

  void _convertMarkdownToDelta() {
    final delta = _mdToDelta.convert(widget.textController.text);
    _quillController = quill.QuillController(
      document: quill.Document.fromDelta(delta),
      selection: const TextSelection.collapsed(offset: 0),
    );
  }

  // Custom indentWidthBuilder function
  quill.HorizontalSpacing customIndentWidthBuilder(
    quill.Block block,
    BuildContext context,
    int indentLevel,
    double Function(double, int) fontSizeBuilder,
  ) {
    // Custom indentation: 30 pixels per indent level
    return const quill.HorizontalSpacing(30, 10);
  }

  @override
  void dispose() {
    _quillController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FocusScope(
      child: Focus(
        onFocusChange: (hasFocus) {
          if (!hasFocus && widget.isEditing) {
            // Convert Delta back to markdown when focus is lost
            widget.textController.text = _deltaToMd.convert(_quillController.document.toDelta());
            widget.onToggleEditing();
          }
        },
        child: MouseRegion(
          onExit: (_) {
            if (widget.isEditing) {
              // Convert Delta back to markdown when mouse exits
              widget.textController.text = _deltaToMd.convert(_quillController.document.toDelta());
              widget.onToggleEditing();
            }
          },
          child: GestureDetector(
            onTap: widget.isEditing
                ? null
                : () {
                    _convertMarkdownToDelta();
                    widget.onToggleEditing();
                  },
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.1),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final fontSize = AppHelper.calculateFontSize(
                    text: widget.textController.text,
                    constraints: constraints,
                    baseFontSize: 18.0,
                    minFontSize: 4.0,
                    maxFontSize: 24.0,
                    textScaleFactor: MediaQuery.textScaleFactorOf(context).clamp(0.4, 1.2),
                    multiplier: 300,
                  );

                  return Container(
                    key: ValueKey(widget.isEditing ? 'editor' : 'markdown'),
                    padding: EdgeInsets.zero,
                    child: widget.isEditing
                        ? quill.QuillEditor(
                            controller: _quillController,
                            focusNode: widget.focusNode,
                            scrollController: ScrollController(),
                            config: quill.QuillEditorConfig(
                              scrollable: true,
                              padding: EdgeInsets.zero,
                              autoFocus: false,
                              expands: false,
                              textCapitalization: TextCapitalization.sentences,
                              customStyles: quill.DefaultStyles(
                                paragraph: quill.DefaultTextBlockStyle(
                                  Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: fontSize, letterSpacing: 0.1, color: Colors.black87),
                                  const quill.HorizontalSpacing(0, 0),
                                  const quill.VerticalSpacing(8, 0),
                                  const quill.VerticalSpacing(0, 0),
                                  null,
                                ),
                                italic: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: fontSize, letterSpacing: 0.1, fontStyle: FontStyle.italic, color: Colors.black87),
                                lists: quill.DefaultListBlockStyle(
                                  Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: fontSize, letterSpacing: 0.1, color: Colors.black87),
                                  const quill.HorizontalSpacing(0, 0),
                                  const quill.VerticalSpacing(8, 0),
                                  const quill.VerticalSpacing(0, 4),
                                  null,
                                  CustomQuillCheckboxBuilder(),
                                  indentWidthBuilder: customIndentWidthBuilder,
                                  numberPointWidthBuilder: quill.TextBlockUtils.defaultNumberPointWidthBuilder,
                                ),
                              ),
                            ),
                          )
                        : Markdown(
                            data: widget.textController.text,
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
                              p: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: fontSize, color: Colors.black87),
                              listBullet: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: fontSize, color: Colors.black87),
                              strong: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: fontSize, fontWeight: FontWeight.w700, color: Colors.black87),
                              em: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: fontSize, fontStyle: FontStyle.italic, color: Colors.black87),
                            ),
                          ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CustomQuillCheckboxBuilder extends quill.QuillCheckboxBuilder {
  @override
  Widget build({
    required BuildContext context,
    required bool isChecked,
    required ValueChanged<bool> onChanged,
  }) {
    final theme = Theme.of(context);
    const double size = 18.0; // Match default checkbox size
    final fillColor = isChecked ? theme.colorScheme.primary : theme.colorScheme.surface;
    final borderColor = isChecked ? theme.colorScheme.primary : theme.colorScheme.onSurface.withOpacity(0.5);

    return Container(
      alignment: AlignmentDirectional.centerEnd,
      padding: const EdgeInsetsDirectional.only(end: size / 2),
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: fillColor,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: borderColor),
            borderRadius: BorderRadius.circular(2),
          ),
          child: InkWell(
            onTap: () => onChanged(!isChecked),
            child: isChecked
                ? Icon(
                    Icons.check,
                    size: size,
                    color: theme.colorScheme.onPrimary,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
