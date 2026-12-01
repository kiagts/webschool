import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart';

class QuillEditorWidget extends StatelessWidget {
  final QuillController controller;
  final FocusNode? focusNode;
  const QuillEditorWidget({super.key, required this.controller, this.focusNode});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse}),
          child: QuillSimpleToolbar(
            controller: controller,
            config: const QuillSimpleToolbarConfig(
              multiRowsDisplay: false,
              showAlignmentButtons: true,
              // showRedo: false,
              // showUndo: false,
              showClipboardCopy: false,
              showClipboardPaste: false,
            ),
          ),
        ),
        Container(
          height: 250,
          padding: const EdgeInsets.all(10),
          color: Theme.of(context).cardColor,
          child: QuillEditor.basic(focusNode: focusNode, controller: controller, config: const QuillEditorConfig()),
        ),
      ],
    );
  }
}
