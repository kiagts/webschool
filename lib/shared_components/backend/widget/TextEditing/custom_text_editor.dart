import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import 'auto_font_sizer.dart';
import 'custom_editable_text.dart';
import 'custom_input_formatters.dart';
import 'text_field_selection_gesture_detector_builder.dart';

import 'dart:math';

class CustomTextEditor extends StatefulWidget {
  final TextEditingController textController;
  final FocusNode focusNode;
  final TextStyle textStyle;
  final int maxLength;
  final int maxNewLines;
  final String placeholder;
  final GlobalKey<EditableTextState> editableTextKey;
  final ValueChanged<String>? onChanged;
  final double multiplier;

  const CustomTextEditor({
    super.key,
    required this.textController,
    required this.focusNode,
    required this.textStyle,
    required this.maxLength,
    required this.maxNewLines,
    required this.placeholder,
    required this.editableTextKey,
    this.onChanged,
    this.multiplier = 200,
  }) : assert(maxLength > 0),
       assert(maxNewLines > 0);

  @override
  CustomTextEditorState createState() => CustomTextEditorState();
}

class CustomTextEditorState extends State<CustomTextEditor> implements TextSelectionGestureDetectorBuilderDelegate {
  TextEditingController get _effectiveController => widget.textController;
  FocusNode get _effectiveFocusNode => widget.focusNode;
  bool _showSelectionHandles = false;
  TextFieldSelectionGestureDetectorBuilder? _selectionGestureDetectorBuilder;
  int get _currentLength => _effectiveController.value.text.characters.length;
  EditableTextState get _editableText => editableTextKey.currentState!;

  @override
  bool forcePressEnabled = false;

  @override
  GlobalKey<EditableTextState> get editableTextKey => widget.editableTextKey;

  @override
  bool get selectionEnabled => true;

  @override
  void initState() {
    super.initState();
    _selectionGestureDetectorBuilder = TextFieldSelectionGestureDetectorBuilder(state: this);
    _effectiveFocusNode.canRequestFocus = true;
    // Listen to text changes and call onChanged
    _effectiveController.addListener(() {
      if (widget.onChanged != null) {
        widget.onChanged!(_effectiveController.text);
      }
    });
  }

  void requestKeyboard() {
    _editableText.requestKeyboard();
  }

  bool _shouldShowSelectionHandles(SelectionChangedCause? cause) {
    if (!_selectionGestureDetectorBuilder!.shouldShowSelectionToolbar) {
      return false;
    }
    if (cause == SelectionChangedCause.keyboard) return false;
    if (cause == SelectionChangedCause.longPress) return true;
    if (_effectiveController.text.isNotEmpty) return true;
    return false;
  }

  void _handleSelectionChanged(TextSelection selection, SelectionChangedCause? cause) {
    final willShowSelectionHandles = _shouldShowSelectionHandles(cause);
    if (willShowSelectionHandles != _showSelectionHandles) {
      setState(() {
        _showSelectionHandles = willShowSelectionHandles;
      });
    }

    switch (Theme.of(context).platform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        if (cause == SelectionChangedCause.longPress) {
          _editableText?.bringIntoView(selection.base);
        }
        return;
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
      // Do nothing.
    }
  }

  void _handleSelectionHandleTapped() {
    if (_effectiveController.selection.isCollapsed) {
      _editableText.toggleToolbar();
    }
  }

  Widget _addTextDependentAttachments(Widget editableText) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _effectiveController,
      builder: (context, value, child) {
        return Row(
          children: <Widget>[
            Expanded(
              child: Stack(
                children: <Widget>[
                  if (value.text.isEmpty)
                    SizedBox(
                      width: double.infinity,
                      child: Text(
                        widget.placeholder,
                        style: widget.textStyle.copyWith(),
                      ),
                    ),
                  child!,
                ],
              ),
            ),
          ],
        );
      },
      child: editableText,
    );
  }

  // double calculateFontSize({
  //   required String text,
  //   required BoxConstraints constraints,
  //   required double baseFontSize,
  //   required double minFontSize,
  //   required double maxFontSize,
  //   required double textScaleFactor,
  //   required double multiplier,
  // }) {
  //   final textLength = text.isEmpty ? 1 : text.length; // Avoid division by zero
  //   final area = constraints.maxWidth * constraints.maxHeight;
  //   final scaleFactor = sqrt(area / (textLength * multiplier));
  //   final scaledFontSize = baseFontSize * scaleFactor * textScaleFactor;
  //   return scaledFontSize.clamp(minFontSize, maxFontSize);
  // }

  @override
  Widget build(BuildContext context) {
    final themeData = Theme.of(context);
    final keyboardAppearance = themeData.brightness;

    TextSelectionControls textSelectionControls;
    bool paintCursorAboveText;
    bool cursorOpacityAnimates;
    Offset cursorOffset = Offset(0, 0);

    switch (themeData.platform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        forcePressEnabled = true;
        textSelectionControls = cupertinoTextSelectionControls;
        paintCursorAboveText = true;
        cursorOpacityAnimates = true;
        cursorOffset = Offset(iOSHorizontalOffset / MediaQuery.of(context).devicePixelRatio, 0);
        break;
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        forcePressEnabled = false;
        textSelectionControls = materialTextSelectionControls;
        paintCursorAboveText = false;
        cursorOpacityAnimates = false;
        break;
    }

    return LayoutBuilder(
      builder: (context, size) {
        final fontSize = AppHelper.calculateFontSize(
          text: _effectiveController.value.text ?? '',
          constraints: size,
          baseFontSize: 18, // Larger base for titles
          minFontSize: 10.0,
          maxFontSize: 48.0,
          textScaleFactor: MediaQuery.textScaleFactorOf(context).clamp(0.8, 1.2),
          multiplier: widget.multiplier, // Smaller multiplier for titles to allow larger fonts
        );
        // final fontSize = AutoFontSizer.calculateFontSizeForEditableArea(
        //   constraints: size,
        //   style: widget.textStyle,
        //   text: _effectiveController.value.text,
        //   userScale: MediaQuery.textScaleFactorOf(context),
        //   minFontSize: 0.0,
        //   maxFontSize: widget.textStyle.fontSize!,
        // );

        final adjustedTextStyle = widget.textStyle.copyWith(fontSize: fontSize);

        final Widget child = RepaintBoundary(
          child: CustomEditableText(
            key: editableTextKey,
            showSelectionHandles: _showSelectionHandles,
            controller: _effectiveController,
            focusNode: _effectiveFocusNode,
            style: adjustedTextStyle,
            selectionColor: themeData.primaryColor,
            selectionControls: textSelectionControls,
            onSelectionChanged: _handleSelectionChanged,
            onSelectionHandleTapped: _handleSelectionHandleTapped,
            inputFormatters: <TextInputFormatter>[
              CustomWhitelistTextInputFormatter(),
              CustomLengthLimitingTextInputFormatter(widget.maxLength),
              NewLineLimitingTextInputFormatter(widget.maxNewLines),
              NoStartingWhitespaceTextInputFormatter(),
            ],
            cursorOpacityAnimates: cursorOpacityAnimates,
            cursorOffset: cursorOffset,
            paintCursorAboveText: paintCursorAboveText,
            keyboardAppearance: keyboardAppearance,
          ),
        );

        return AnimatedBuilder(
          animation: _effectiveController,
          builder: (BuildContext context, Widget? child) {
            return Semantics(
              maxValueLength: null, // TODO: Handle this max length value in semantics
              currentValueLength: _currentLength,
              onTap: () {
                if (!_effectiveController.selection.isValid) {
                  _effectiveController.selection = TextSelection.collapsed(offset: _effectiveController.text.length);
                }
                requestKeyboard();
              },
              child: child,
            );
          },
          child: _selectionGestureDetectorBuilder!.buildGestureDetector(
            behavior: HitTestBehavior.translucent,
            child: _addTextDependentAttachments(child),
          ),
        );
      },
    );
  }
}
