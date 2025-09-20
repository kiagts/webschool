import 'package:flutter/material.dart';

class DynamicButton extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget Function(bool isHovered) builder;
  final Color backgroundColor;
  final Color hoverColor;
  final Color? strokeColor;
  final Color? hoverStrokeColor;
  final EdgeInsets padding;
  final Size minimumSize;
  final BorderRadius borderRadius;
  final bool isLoading;
  final Color loadingColor;

  const DynamicButton({
    super.key,
    required this.onTap,
    required this.builder,
    required this.backgroundColor,
    required this.hoverColor,
    this.strokeColor,
    this.hoverStrokeColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
    this.minimumSize = const Size(10, 10),
    this.borderRadius = const BorderRadius.all(Radius.circular(5)),
    this.isLoading = false,
    this.loadingColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    final ValueNotifier<bool> isHovered = ValueNotifier(false);

    return MouseRegion(
      onEnter: (_) => isHovered.value = true,
      onExit: (_) => isHovered.value = false,
      child: ValueListenableBuilder<bool>(
        valueListenable: isHovered,
        builder: (context, hovered, _) {
          return ElevatedButton(
            onPressed: isLoading ? null : onTap,
            style: ButtonStyle(
              minimumSize: WidgetStateProperty.all(minimumSize),
              backgroundColor: WidgetStateProperty.all(hovered ? hoverColor : backgroundColor),
              elevation: WidgetStateProperty.all(0),
              overlayColor: WidgetStateProperty.resolveWith<Color?>(
                (states) {
                  return hoverColor;
                },
              ),
              shape: WidgetStateProperty.all(
                RoundedRectangleBorder(
                  borderRadius: borderRadius,
                  side: strokeColor == null && hoverStrokeColor == null ? BorderSide.none : BorderSide(color: (hovered ? (hoverStrokeColor ?? strokeColor ?? Colors.white) : (strokeColor ?? Colors.white)), width: 1),
                ),
              ),
              padding: WidgetStateProperty.all(padding),
            ),
            child: isLoading ? SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: loadingColor, strokeWidth: 2)) : builder(hovered),
          );
        },
      ),
    );
  }
}
