import 'package:flutter/material.dart';

class TagChipWidget extends StatelessWidget {
  const TagChipWidget({
    super.key,
    required this.label,
    required this.onDeleted,
    required this.index,
  });

  final String label;
  final ValueChanged<int> onDeleted;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Chip(
      backgroundColor: Theme.of(context).colorScheme.primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      labelPadding: const EdgeInsets.only(left: 8.0),
      label: Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white)),
      deleteIcon: const Icon(Icons.highlight_remove, size: 18, color: Colors.white),
      onDeleted: () {
        onDeleted(index);
      },
    );
  }
}
