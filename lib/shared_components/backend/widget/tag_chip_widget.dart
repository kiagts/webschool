import 'package:material_ui/material_ui.dart';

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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Chip(
      // Use primaryContainer for a soft, subtle background color
      backgroundColor: colorScheme.primary.withOpacity(0.1),

      // Remove the default border for a cleaner look
      side: BorderSide.none,

      // Slightly softer rounded corners (8-12 is usually the sweet spot for minimalist squares)
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),

      // Reduce internal padding for a tighter, minimal footprint
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      labelPadding: const EdgeInsets.only(left: 8.0, right: 4.0),

      label: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 13,
          // Use the primary color for text to match the subtle background
          color: colorScheme.primary,
          fontWeight: FontWeight.w500,
        ),
      ),

      // Use the standard 'close' icon which is thinner and cleaner
      deleteIcon: Icon(
        Icons.close,
        size: 16,
        color: colorScheme.primary.withOpacity(0.7),
      ),
      onDeleted: () => onDeleted(index),
    );
  }
}
