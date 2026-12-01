import 'package:material_ui/material_ui.dart';

class AppDialog {
  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    required String content,
    String confirmText = "OK",
    String? cancelText,
    VoidCallback? onConfirm,
    VoidCallback? onCancel,
  }) {
    return showDialog<T>(
      barrierDismissible: false,
      context: context,

      builder: (ctx) {
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 500),
            child: AlertDialog(
              backgroundColor: Theme.of(context).canvasColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(title, style: Theme.of(context).textTheme.titleMedium),
              content: Text(content, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13)),
              actions: [
                if (cancelText != null)
                  TextButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      onCancel?.call();
                    },
                    child: Text(cancelText),
                  ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    onConfirm?.call();
                  },
                  child: Text(confirmText),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
