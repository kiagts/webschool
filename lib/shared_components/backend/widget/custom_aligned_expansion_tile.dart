import 'package:flutter/material.dart';

class CustomAlignedExpansionTile extends StatelessWidget {
  final Widget Function(bool expanded)? leadingBuilder;
  final Widget Function(bool expanded) titleBuilder;
  final Widget Function(bool expanded)? trailingBuilder;
  final List<Widget> children;
  final ValueNotifier<bool> isExpanded;
  final ValueChanged<bool>? onExpansionChanged;

  CustomAlignedExpansionTile({
    super.key,
    this.leadingBuilder,
    required this.titleBuilder,
    this.trailingBuilder,
    required this.children,
    ValueNotifier<bool>? isExpanded,
    this.onExpansionChanged,
  }) : isExpanded = isExpanded ?? ValueNotifier<bool>(true); // default true

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: isExpanded,
      builder: (context, expanded, _) {
        return Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey(isExpanded),
            initiallyExpanded: expanded,
            onExpansionChanged: (bool value) {
              isExpanded.value = value; // update notifier
              onExpansionChanged?.call(value); // external callback
            },
            //trailing: const SizedBox.shrink(), // we override with builder below
            showTrailingIcon: false,
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(left: 28),
            iconColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            collapsedIconColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            title: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (leadingBuilder != null) ...[
                  leadingBuilder!(expanded),
                  const SizedBox(width: 10),
                ],
                Expanded(child: titleBuilder(expanded)),
                const SizedBox(width: 10),
                if (trailingBuilder != null) ...[
                  trailingBuilder!(expanded),
                ] else ...[
                  Icon(expanded ? Icons.expand_less : Icons.expand_more, size: 20),
                ],
              ],
            ),

            children: children,
          ),
        );
      },
    );
  }
}
