import 'package:flutter/material.dart';

class DynamicButton extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget Function(bool isHovered) builder;
  final Color? backgroundColor;
  final Color? hoverColor;
  final Color? strokeColor;
  final Color? hoverStrokeColor;
  final EdgeInsets? padding;
  final Size minimumSize;
  final BorderRadius borderRadius;
  final bool isLoading;
  final Color loadingColor;
  final String? toolTip;

  const DynamicButton({
    super.key,
    required this.onTap,
    required this.builder,
    this.backgroundColor,
    this.hoverColor,
    this.strokeColor,
    this.hoverStrokeColor,
    this.padding,
    this.minimumSize = const Size(40, 40),
    this.borderRadius = const BorderRadius.all(Radius.circular(5)),
    this.isLoading = false,
    this.loadingColor = Colors.white,
    this.toolTip = '',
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
          return Tooltip(
            message: toolTip,
            child: ElevatedButton(
              onPressed: isLoading ? null : onTap,
              style: ButtonStyle(
                minimumSize: WidgetStateProperty.all(minimumSize),
                backgroundColor: WidgetStateProperty.all(hovered ? hoverColor : (backgroundColor ?? Theme.of(context).colorScheme.primary)),
                elevation: WidgetStateProperty.all(0),
                overlayColor: WidgetStateProperty.resolveWith<Color?>(
                  (states) {
                    return hoverColor ?? Theme.of(context).colorScheme.primary.withOpacity(0.8);
                  },
                ),
                shape: WidgetStateProperty.all(
                  RoundedRectangleBorder(
                    borderRadius: borderRadius,
                    side: strokeColor == null && hoverStrokeColor == null ? BorderSide.none : BorderSide(color: (hovered ? (hoverStrokeColor ?? strokeColor ?? Colors.white) : (strokeColor ?? Colors.white)), width: 1),
                  ),
                ),
                padding: WidgetStateProperty.all(padding ?? EdgeInsets.all(10)),
              ),
              child: isLoading ? SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: loadingColor, strokeWidth: 2)) : builder(hovered),
            ),
          );
        },
      ),
    );
  }
}
