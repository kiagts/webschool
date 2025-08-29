import 'package:flutter/material.dart';
import 'package:material_tag_editor/tag_editor.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';

class CustomTagEditor extends StatefulWidget {
  final List<String> initialTags;
  final List<String> suggestions;
  final bool showSuggestions;
  final int maxTags;
  final Function(List<String>) onChanged;

  const CustomTagEditor({
    Key? key,
    required this.initialTags,
    required this.onChanged,
    this.suggestions = const [],
    this.showSuggestions = false,
    this.maxTags = 10,
  }) : super(key: key);

  @override
  State<CustomTagEditor> createState() => _CustomTagEditorState();
}

class _CustomTagEditorState extends State<CustomTagEditor> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late List<String> _tags;

  @override
  void initState() {
    super.initState();
    _tags = List.from(widget.initialTags);
  }

  void _addTag(String tag) {
    if (tag.trim().isNotEmpty && !_tags.contains(tag.trim()) && _tags.length < widget.maxTags) {
      setState(() {
        _tags.add(tag.trim().toLowerCase());
        widget.onChanged(_tags);
      });
      _controller.clear();
    }
  }

  void _removeTag(String tag) {
    setState(() {
      _tags.remove(tag);
      widget.onChanged(_tags);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TagEditor(
          length: _tags.length,
          controller: _controller,
          focusNode: _focusNode,
          delimiters: [',', ' '],
          hasAddButton: false,
          resetTextOnSubmitted: true,
          textStyle: Theme.of(context).textTheme.bodyMedium,
          inputDecoration: AppDecoration.customInputDecoration(
            context,
            hintText: _tags.length < widget.maxTags ? 'Enter tags' : 'Tag limit reached',
          ),

          // inputDecoration: InputDecoration(
          //   hintText: _tags.length < widget.maxTags ? 'Enter tags' : 'Tag limit reached',
          //   border: OutlineInputBorder(
          //     borderRadius: BorderRadius.circular(8),
          //   ),
          // ),
          onSubmitted: (value) => _addTag(value),
          onTagChanged: (newValue) => _addTag(newValue),
          tagBuilder: (context, index) => _buildTagChip(_tags[index]),
        ),
        if (widget.showSuggestions && widget.suggestions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: widget.suggestions
                .where((s) => !_tags.contains(s))
                .map(
                  (s) => ActionChip(
                    label: Text(s),
                    onPressed: () => _addTag(s),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildTagChip(String tag) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Chip(
        backgroundColor: Theme.of(context).colorScheme.primary,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
        label: Text(tag, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white, fontSize: 12)),
        deleteIcon: const Icon(Icons.close, size: 18, color: Colors.white),
        onDeleted: () => _removeTag(tag),
      ),
    );
  }
}
