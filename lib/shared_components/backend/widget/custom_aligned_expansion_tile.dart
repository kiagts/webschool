import 'package:flutter/material.dart';

class CustomAlignedExpansionTile extends StatefulWidget {
  final Widget? leading;
  final Widget title;
  final Widget? trailing;
  final List<Widget> children;

  const CustomAlignedExpansionTile({
    super.key,
    this.leading,
    required this.title,
    this.trailing,
    required this.children,
  });

  @override
  State<CustomAlignedExpansionTile> createState() => _CustomAlignedExpansionTileState();
}

class _CustomAlignedExpansionTileState extends State<CustomAlignedExpansionTile> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        // Set to null to fully customize the header
        trailing: const SizedBox(),
        iconColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
        collapsedIconColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
        tilePadding: EdgeInsets.zero, // Remove default padding
        childrenPadding: EdgeInsets.only(left: 25),
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Use the dynamic leading widget if provided
            if (widget.leading != null) ...[
              widget.leading!,
              const SizedBox(width: 10),
            ],
            // Use the dynamic title widget
            Expanded(
              child: widget.title,
            ),
            const SizedBox(width: 10),
            // Use the dynamic trailing widget if provided
            if (widget.trailing != null) ...[
              widget.trailing!,
            ] else ...[
              // Or use a default trailing icon if none is provided
              Icon(_isExpanded ? Icons.expand_less : Icons.expand_more),
            ],
          ],
        ),
        children: widget.children,
        onExpansionChanged: (bool value) {
          setState(() {
            _isExpanded = value;
          });
        },
      ),
    );
  }
}
