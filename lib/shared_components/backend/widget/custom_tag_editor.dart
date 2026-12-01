import 'package:material_ui/material_ui.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';

class CustomTagEditor extends StatefulWidget {
  final List<String> initialTags;
  final List<String> suggestions;
  final bool showSuggestions;
  final int maxTags;
  final Function(List<String>) onChanged;
  final TextEditingController? controller;
  final List<String> delimiters;
  final String? hintText;
  final InputDecoration? inputDecoration;
  final TextStyle? textStyle;
  final bool Function(String tag)? onBeforeAdd;
  final Widget Function(
    BuildContext context,
    int index,
    String tag,
    VoidCallback onDelete,
  )?
  tagBuilder;

  const CustomTagEditor({
    super.key,
    required this.initialTags,
    required this.onChanged,
    this.suggestions = const [],
    this.showSuggestions = false,
    this.maxTags = 10,
    this.controller,
    this.delimiters = const [',', ' '],
    this.hintText,
    this.inputDecoration,
    this.textStyle,
    this.onBeforeAdd,
    this.tagBuilder,
  });

  @override
  State<CustomTagEditor> createState() => _CustomTagEditorState();
}

class _CustomTagEditorState extends State<CustomTagEditor> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  late List<String> _tags;

  bool get _ownsController => widget.controller == null;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _tags = List<String>.from(widget.initialTags);
  }

  @override
  void didUpdateWidget(covariant CustomTagEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_listEquals(_tags, widget.initialTags)) {
      _tags = List<String>.from(widget.initialTags);
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    _focusNode.dispose();
    super.dispose();
  }

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _addTag(String rawTag) {
    final String tag = rawTag.trim().toLowerCase();
    _controller.clear();
    if (tag.isEmpty) return;

    if (widget.onBeforeAdd != null) {
      if (!widget.onBeforeAdd!(tag)) return;
    }

    if (_tags.contains(tag) || _tags.length >= widget.maxTags) return;

    setState(() {
      _tags.add(tag);
    });
    widget.onChanged(List<String>.from(_tags));
  }

  void _removeTagAt(int index) {
    if (index < 0 || index >= _tags.length) return;
    setState(() {
      _tags.removeAt(index);
    });
    widget.onChanged(List<String>.from(_tags));
  }

  @override
  Widget build(BuildContext context) {
    final bool canAddMore = _tags.length < widget.maxTags;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_tags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              children: List.generate(_tags.length, (index) {
                final tag = _tags[index];
                if (widget.tagBuilder != null) {
                  return widget.tagBuilder!(
                    context,
                    index,
                    tag,
                    () => _removeTagAt(index),
                  );
                }
                return _buildTagChip(tag, index);
              }),
            ),
          ),
        TextField(
          controller: _controller,
          focusNode: _focusNode,
          enabled: canAddMore,
          style: widget.textStyle ?? Theme.of(context).textTheme.bodySmall,
          decoration:
              widget.inputDecoration ??
              AppDecoration.customInputDecoration(
                context,
                hintText: canAddMore ? (widget.hintText ?? 'Enter tags') : 'Tag limit reached',
              ),
          onChanged: (value) {
            for (final delimiter in widget.delimiters) {
              if (value.endsWith(delimiter)) {
                _addTag(value.substring(0, value.length - delimiter.length));
                break;
              }
            }
          },
          onSubmitted: _addTag,
        ),
        if (widget.showSuggestions && widget.suggestions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: widget.suggestions
                .where((s) => !_tags.contains(s.trim().toLowerCase()))
                .map(
                  (s) => ActionChip(
                    label: Text(s),
                    onPressed: canAddMore ? () => _addTag(s) : null,
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildTagChip(String tag, int index) {
    return Chip(
      backgroundColor: Theme.of(context).colorScheme.primary,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kBorderRadius),
      ),
      label: Text(
        tag,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Colors.white,
          fontSize: 12,
        ),
      ),
      deleteIcon: const Icon(Icons.close, size: 18, color: Colors.white),
      onDeleted: () => _removeTagAt(index),
    );
  }
}
