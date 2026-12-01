import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:material_ui/material_ui.dart';

class AppSnackbar {
  static void show(
    BuildContext context, {
    required String title,
    required String message,
    required ContentType type, // success, failure, warning, help
    SnackBarAction? action,
  }) {
    final snackBar = SnackBar(
      elevation: 0,

      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      content: AwesomeSnackbarContent(
        title: title,

        message: message,
        contentType: type,
      ),
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }

  static void success(BuildContext context, String message) => show(context, title: "Success", message: message, type: ContentType.success);

  static void error(BuildContext context, String message) => show(context, title: "Error", message: message, type: ContentType.failure);

  static void warning(BuildContext context, String message) => show(context, title: "Warning", message: message, type: ContentType.warning);

  static void info(BuildContext context, String message) => show(context, title: "Info", message: message, type: ContentType.help);
}
