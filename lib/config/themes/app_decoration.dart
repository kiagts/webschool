import 'package:flutter/material.dart';

class AppDecoration {
  static InputDecoration customInputDecoration(BuildContext context, {required String hintText, Widget? prefixIcon, Widget? suffixIcon, String? labelText}) {
    return InputDecoration(
      hintText: hintText,
      label: labelText == null ? null : Text(labelText, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
      hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
      alignLabelWithHint: true,
      floatingLabelBehavior: FloatingLabelBehavior.always,

      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Theme.of(context).cardColor,
      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: BorderSide(color: Theme.of(context).primaryColor, width: 1),
      ),
    );
  }
}
