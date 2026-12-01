import 'package:material_ui/material_ui.dart';

/// A customizable card widget with a clean, flat shadow design.
class CustomCardWidget extends StatelessWidget {
  final Color? color; // Background color of the card
  final double? padding; // Inner padding of the card
  final double? margin; // Outer margin of the card
  final double? borderRadius; // Corner radius of the card
  final Widget child; // Content inside the card
  final Color? borderColor; // Custom shadow color

  const CustomCardWidget({
    super.key,
    this.color,
    this.padding = 15, // Default padding yang lebih modern
    this.margin = 0, // Default margin untuk jarak antar elemen
    this.borderRadius = 10, // Radius lebih besar untuk tampilan modern
    this.borderColor, // Opsional untuk custom shadow
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius!),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(padding!),
        margin: EdgeInsets.all(margin!),
        decoration: BoxDecoration(
          color: color ?? Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(borderRadius!),
          border: Border.all(color: borderColor?.withOpacity(0.3) ?? Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
        ),
        child: child,
      ),
    );
  }
}
