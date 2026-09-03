import 'package:flutter/material.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:material_ui/material_ui.dart' as mui;

class AppDecoration {
  static InputDecoration customInputDecoration(
    BuildContext context, {
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    String? labelText,
    double? borderRadius,
    Color? bgColor,
  }) {
    return InputDecoration(
      hintText: hintText,
      label: labelText == null ? null : Text(labelText, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
      hintStyle: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      floatingLabelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: bgColor ?? Theme.of(context).canvasColor.withOpacity(0.4),
      contentPadding: const EdgeInsets.all(kSpacing),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(borderRadius ?? 10),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.02), width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(borderRadius ?? 10),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.02), width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(borderRadius ?? 10),
        borderSide: BorderSide(color: Theme.of(context).primaryColor, width: 1),
      ),
    );
  }

  static mui.InputDecoration muiCustomInputDecoration(
    BuildContext context, {
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    String? labelText,
    double? borderRadius,
    Color? bgColor,
  }) {
    return mui.InputDecoration(
      hintText: hintText,
      label: labelText == null ? null : Text(labelText, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
      hintStyle: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
      floatingLabelBehavior: mui.FloatingLabelBehavior.always,
      floatingLabelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: bgColor ?? Theme.of(context).canvasColor.withOpacity(0.4),
      contentPadding: const EdgeInsets.all(kSpacing),
      border: mui.OutlineInputBorder(
        borderRadius: BorderRadius.circular(borderRadius ?? 10),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.02), width: 1),
      ),
      enabledBorder: mui.OutlineInputBorder(
        borderRadius: BorderRadius.circular(borderRadius ?? 10),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.02), width: 1),
      ),
      focusedBorder: mui.OutlineInputBorder(
        borderRadius: BorderRadius.circular(borderRadius ?? 10),
        borderSide: BorderSide(color: Theme.of(context).primaryColor, width: 1),
      ),
    );
  }

  static TextStyle? inputTextStyle(BuildContext context) => Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12);
}
