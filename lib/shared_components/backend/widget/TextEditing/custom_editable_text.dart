import 'dart:ui';

import 'package:material_ui/material_ui.dart';

class CustomEditableText extends EditableText {
  CustomEditableText({
    super.key,
    required super.controller,
    required super.focusNode,
    super.readOnly,
    super.obscureText,
    super.autocorrect,
    super.smartDashesType,
    super.smartQuotesType,
    super.enableSuggestions,
    required super.style,
    super.strutStyle,
    super.cursorColor = Colors.blue,
    super.backgroundCursorColor = Colors.grey,
    super.textAlign,
    super.textDirection,
    super.locale,
    super.textScaleFactor,
    super.maxLines = null,
    super.minLines,
    super.expands,
    super.forceLine,
    super.textWidthBasis,
    super.autofocus,
    super.showCursor,
    super.showSelectionHandles,
    super.selectionColor,
    super.selectionControls,
    TextInputType super.keyboardType = TextInputType.multiline,
    super.textInputAction,
    super.textCapitalization = TextCapitalization.sentences,
    super.onChanged,
    super.onEditingComplete,
    super.onSubmitted,
    super.onSelectionChanged,
    super.onSelectionHandleTapped,
    super.inputFormatters,
    super.rendererIgnoresPointer = true,
    super.cursorWidth,
    Radius super.cursorRadius = const Radius.circular(2.0),
    super.cursorOpacityAnimates,
    super.cursorOffset,
    super.paintCursorAboveText,
    super.selectionHeightStyle = BoxHeightStyle.strut,
    super.selectionWidthStyle,
    super.scrollPadding = const EdgeInsets.all(64.0),
    super.keyboardAppearance,
    super.dragStartBehavior,
    bool super.enableInteractiveSelection = true,
    super.scrollController,
    super.scrollPhysics,
    ToolbarOptions super.toolbarOptions = const ToolbarOptions(
      copy: true,
      cut: true,
      paste: true,
      selectAll: true,
    ),
  });

  @override
  RequestEditableTextState createState() => RequestEditableTextState();
}

class RequestEditableTextState extends EditableTextState {}
