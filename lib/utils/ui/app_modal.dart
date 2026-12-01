import 'package:material_ui/material_ui.dart';

class AppModal {
  static Future<T?> show<T>({
    required BuildContext context,
    required Widget Function(BuildContext) builder,
    bool barrierDismissible = true,
    Color barrierColor = Colors.black54,
    Duration transitionDuration = const Duration(milliseconds: 250),
    Alignment alignment = Alignment.center,
    bool useRootNavigator = true,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: barrierColor,
      useRootNavigator: useRootNavigator,
      transitionDuration: transitionDuration,

      pageBuilder: (ctx, anim1, anim2) {
        return Align(
          alignment: alignment,
          child: Material(
            color: Colors.transparent,
            child: builder(ctx),
          ),
        );
      },
      transitionBuilder: (ctx, anim1, anim2, widget) {
        final curvedValue = Curves.easeOut.transform(anim1.value) - 1.0;
        return Transform(
          transform: Matrix4.translationValues(0.0, curvedValue * -50, 0.0),
          child: Opacity(
            opacity: anim1.value,
            child: widget,
          ),
        );
      },
    );
  }
}
