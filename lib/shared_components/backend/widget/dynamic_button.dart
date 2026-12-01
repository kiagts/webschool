import 'package:material_ui/material_ui.dart';

import 'loading_animation_widget.dart';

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
    // Increased default size and radius for modern look
    this.minimumSize = const Size(45, 45),
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.isLoading = false,
    this.loadingColor = Colors.white,
    this.toolTip,
  });

  // Define a subtle, soft shadow
  static const List<BoxShadow> _softShadow = [
    BoxShadow(
      color: Color(0x15000000), // Very light black
      offset: Offset(0, 4),
      blurRadius: 8.0,
      spreadRadius: -2.0,
    ),
  ];

  // Define a slightly larger shadow for hover effect
  static const List<BoxShadow> _softHoverShadow = [
    BoxShadow(
      color: Color(0x20000000), // Slightly darker black
      offset: Offset(0, 6),
      blurRadius: 15.0,
      spreadRadius: -2.0,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final themePrimaryColor = Theme.of(context).colorScheme.primary;
    final defaultBgColor = backgroundColor ?? themePrimaryColor;
    final defaultHoverColor = hoverColor ?? themePrimaryColor.withOpacity(0.9);

    final ValueNotifier<bool> isHovered = ValueNotifier(false);

    return MouseRegion(
      onEnter: (_) => isHovered.value = true,
      onExit: (_) => isHovered.value = false,
      child: ValueListenableBuilder<bool>(
        valueListenable: isHovered,
        builder: (context, hovered, _) {
          final effectiveStrokeColor = hovered ? (hoverStrokeColor ?? strokeColor ?? Colors.transparent) : (strokeColor ?? Colors.transparent);

          // Use an AnimatedContainer to handle the transition between the BoxShadows
          return AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              boxShadow: hovered ? _softHoverShadow : _softShadow,
            ),
            child: Tooltip(
              message: toolTip ?? '',
              child: ElevatedButton(
                onPressed: isLoading ? null : onTap,
                style: ButtonStyle(
                  // 1. DIMENSIONS
                  minimumSize: WidgetStateProperty.all(minimumSize),
                  padding: WidgetStateProperty.all(padding ?? const EdgeInsets.symmetric(horizontal: 12, vertical: 12)),

                  // 2. COLORS & VISUALS
                  // Background/Foreground Colors: Uses state-driven approach
                  backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
                    if (states.contains(WidgetState.hovered)) {
                      return defaultHoverColor;
                    }
                    return defaultBgColor;
                  }),
                  foregroundColor: WidgetStateProperty.all(Colors.white), // Assuming the default content is white
                  // Elevation is always 0 because we control the shadow via AnimatedContainer
                  elevation: WidgetStateProperty.all(0),

                  // Overlay Color (Ripple/Splash)
                  overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
                    return defaultHoverColor.withOpacity(0.8);
                  }),

                  // 3. SHAPE & BORDER
                  shape: WidgetStateProperty.all(
                    RoundedRectangleBorder(
                      borderRadius: borderRadius,
                      // Border Side
                      side: BorderSide(
                        color: effectiveStrokeColor,
                        width: effectiveStrokeColor == Colors.transparent ? 0 : 1,
                      ),
                    ),
                  ),
                ),
                // Button Child Content
                child: isLoading ? SizedBox(height: 20, width: 20, child: LoadingAnimationWidget()) : builder(hovered),
              ),
            ),
          );
        },
      ),
    );
  }
}
