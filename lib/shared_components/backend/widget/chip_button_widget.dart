import 'package:material_ui/material_ui.dart';

class ChipButtonWidget extends StatefulWidget {
  final Function() onTap;
  final List<Widget> children;
  final Color? bgColor;
  final Color? hoverBgColor;
  final Color? strokeColor;
  final Color? hoverStrokeColor;
  const ChipButtonWidget({super.key, required this.onTap, required this.children, this.bgColor, this.hoverBgColor, this.strokeColor, this.hoverStrokeColor});

  @override
  State<ChipButtonWidget> createState() => _ChipButtonWidgetState();
}

class _ChipButtonWidgetState extends State<ChipButtonWidget> {
  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: widget.onTap, //
      style: ButtonStyle(
        minimumSize: WidgetStateProperty.all(const Size(30, 50)),

        backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
          return states.contains(WidgetState.hovered) ? (widget.hoverBgColor ?? (widget.bgColor ?? Theme.of(context).cardColor)) : (widget.bgColor ?? Theme.of(context).cardColor);
        }),
        elevation: WidgetStateProperty.all(0),
        overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.pressed)) {
            return (widget.hoverBgColor ?? Colors.grey).withOpacity(0.2);
          }
          if (states.contains(WidgetState.hovered)) {
            return (widget.hoverBgColor ?? Colors.grey).withOpacity(0.1);
          }
          return null; // default splash
        }),
        shape: WidgetStateProperty.resolveWith<OutlinedBorder>((states) {
          return RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
            side: states.contains(WidgetState.hovered)
                ? (widget.hoverStrokeColor != null
                      ? BorderSide(color: widget.hoverStrokeColor!, width: 1.5)
                      : BorderSide(
                          color: widget.strokeColor ?? Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                          width: widget.strokeColor != null ? 1.5 : 0,
                        ))
                : BorderSide.none,
          );
        }),
        padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: widget.children),
    );
  }
}
