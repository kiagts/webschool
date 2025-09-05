import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';

class CustomTextArea extends StatelessWidget {
  final RxList<Map<String, dynamic>> contents;
  final RxBool isEditing; // Kept as parameter for submit/update button logic
  final Future<void> Function(Map<String, dynamic>) onSaveContent;
  final Future<void> Function() submit;
  final String hintText;
  final double? borderRadius;
  final dbRefs = Get.find<FirestoreReferences>();

  CustomTextArea({super.key, required this.contents, required this.isEditing, required this.onSaveContent, required this.submit, required this.hintText, this.borderRadius});

  // Internal state management
  final quillController = quill.QuillController.basic();
  final quillFocusNode = FocusNode();
  final entryType = RxnString();
  final contentImage = Rxn<XFile>();
  final scrollController = ScrollController();
  final editingContentIndex = RxInt(-1);

  // Internal clearEditState logic
  void clearEditState() {
    isEditing.value = false;
    editingContentIndex.value = -1;
    contents.clear();
    entryType.value = null;
    quillController.document = quill.Document();
  }

  Future<void> saveContent() async {
    if (entryType.value == 'text' && quillController.document.toPlainText().isNotEmpty) {
      final newContent = {
        'type': 'text',
        'content': AppHelper.jsonEncodeHelper(quillController.document.toDelta().toJson()),
      };
      if (editingContentIndex.value >= 0) {
        contents[editingContentIndex.value] = newContent;
        editingContentIndex.value = -1;
      } else {
        contents.add(newContent);
      }
      await onSaveContent(newContent);
      quillController.document = quill.Document();
      entryType.value = null;
    } else if (entryType.value == 'image' && contentImage.value != null) {
      try {
        final uploadTask = await StorageService.uploadFile(
          path: '${dbRefs.schoolId.value}/content_image/${DateTime.now().millisecondsSinceEpoch}',
          file: contentImage.value!,
        );
        if (uploadTask == null) throw Exception('Upload failed');
        final newContent = {'type': 'image', 'content': await uploadTask.ref.getDownloadURL()};
        contents.add(newContent);
        await onSaveContent(newContent);
        contentImage.value = null;
        entryType.value = null;
      } catch (e) {
        debugPrint('Error uploading image: $e');
      }
    }
  }

  void handleEditText(int index, Map<String, dynamic> content) {
    if (content['type'] == 'text') {
      entryType.value = 'text';
      editingContentIndex.value = index;
      final jsonContent = jsonDecode(content['content']);
      quillController.document = quill.Document.fromJson(jsonContent);
      quillFocusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 5),
      decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(borderRadius ?? kBorderRadius)),
      child: SingleChildScrollView(
        child: Column(
          children: [
            Obx(
              () => ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: contents
                    .asMap()
                    .entries
                    .map(
                      (entry) => Stack(
                        clipBehavior: Clip.none,
                        key: ValueKey(entry.key),
                        children: [
                          Container(
                            padding: const EdgeInsets.fromLTRB(10, 10, 10, 20),
                            decoration: BoxDecoration(
                              border: Border(bottom: entry.key + 1 >= contents.length ? BorderSide.none : BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05))),
                            ),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                if (entry.value['type'] == 'text') {
                                  return CustomContentWidget(data: entry.value, fontSize: 13);
                                }
                                if (entry.value['type'] == 'image') {
                                  return ImageWidget(imageUrl: entry.value['content'] ?? '', width: 150, height: 200, borderRadius: 5);
                                }
                                return const SizedBox();
                              },
                            ),
                          ),
                          Positioned(
                            top: -17,
                            right: -17,
                            child: Row(
                              children: [
                                if (entry.value['type'] == 'text')
                                  IconButton(
                                    onPressed: () => handleEditText(entry.key, entry.value),
                                    icon: const Icon(Icons.edit, size: 20),
                                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                    visualDensity: VisualDensity(horizontal: -2),
                                  ),
                                IconButton(
                                  onPressed: () => contents.removeAt(entry.key),
                                  icon: const Icon(Icons.cancel, size: 20),
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                  visualDensity: VisualDensity(horizontal: -2),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                    .toList(),
                onReorder: (oldIndex, newIndex) {
                  if (newIndex > oldIndex) newIndex--;
                  final item = contents.removeAt(oldIndex);
                  contents.insert(newIndex, item);
                },
              ),
            ),
            Obx(
              () => entryType.value == 'text'
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        quill.QuillEditor(
                          controller: quillController,
                          focusNode: quillFocusNode,
                          config: quill.QuillEditorConfig(
                            autoFocus: true,
                            padding: const EdgeInsets.all(8),
                            enableSelectionToolbar: true,
                            maxHeight: 200,
                            placeholder: hintText,
                            customStyles: quill.DefaultStyles(
                              paragraph: quill.DefaultTextBlockStyle(
                                Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13, letterSpacing: 0.1),
                                const quill.HorizontalSpacing(0, 0),
                                const quill.VerticalSpacing(8, 0),
                                const quill.VerticalSpacing(0, 0),
                                null,
                              ),
                              placeHolder: quill.DefaultTextBlockStyle(
                                Theme.of(context).textTheme.bodyMedium!.copyWith(
                                  fontSize: 13,
                                  letterSpacing: 0.1,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                ),
                                const quill.HorizontalSpacing(0, 0),
                                const quill.VerticalSpacing(8, 0),
                                const quill.VerticalSpacing(0, 0),
                                null,
                              ),
                              italic: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                fontSize: 13,
                                letterSpacing: 0.1,
                                fontStyle: FontStyle.italic,
                              ),
                              lists: quill.DefaultListBlockStyle(
                                Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13, letterSpacing: 0.1),
                                const quill.HorizontalSpacing(0, 0),
                                const quill.VerticalSpacing(8, 0),
                                const quill.VerticalSpacing(0, 4),
                                null,
                                null,
                                numberPointWidthBuilder: quill.TextBlockUtils.defaultNumberPointWidthBuilder,
                              ),
                            ),
                          ),
                          scrollController: ScrollController(),
                        ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: quill.QuillSimpleToolbar(
                            controller: quillController,
                            config: const quill.QuillSimpleToolbarConfig(
                              showFontFamily: false,
                              showFontSize: false,
                              showBackgroundColorButton: false,
                              showSearchButton: false,
                              showRedo: false,
                              showUndo: false,
                              showClipboardCopy: false,
                              showClipboardCut: false,
                              showClipboardPaste: false,
                              showAlignmentButtons: true,
                            ),
                          ),
                        ),
                      ],
                    )
                  : const SizedBox(height: 30),
            ),
            const SizedBox(height: 8),
            Obx(
              () => Container(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                height: 45,
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05))),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        if (entryType.value == 'text') {
                          entryType.value = null;
                          editingContentIndex.value = -1;
                        } else {
                          entryType.value = 'text';
                          editingContentIndex.value = -1;
                          if (!quillFocusNode.hasFocus) quillFocusNode.requestFocus();
                        }
                      },
                      icon: const Icon(Icons.text_fields, size: 20),
                      color: entryType.value == 'text' ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface,
                    ),
                    IconButton(
                      onPressed: entryType.value == 'text'
                          ? null
                          : () async {
                              entryType.value = 'image';
                              var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
                              if (getImage == null) return;
                              contentImage.value = getImage;
                              await saveContent();
                            },
                      icon: const Icon(Icons.image, size: 20),
                      color: entryType.value == 'text' ? Theme.of(context).colorScheme.onSurface.withOpacity(0.4) : Theme.of(context).colorScheme.onSurface,
                    ),
                    IconButton(
                      onPressed: entryType.value == 'text'
                          ? null
                          : () async {
                              entryType.value = 'image';
                              var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
                              if (getImage == null) return;
                              contentImage.value = getImage;
                              await saveContent();
                            },
                      icon: const Icon(Icons.camera_alt, size: 20),
                      color: entryType.value == 'text' ? Theme.of(context).colorScheme.onSurface.withOpacity(0.4) : Theme.of(context).colorScheme.onSurface,
                    ),
                    if (entryType.value == 'text') ...[
                      const Spacer(),
                      IconButton(
                        onPressed: () {
                          entryType.value = null;
                          editingContentIndex.value = -1;
                          quillController.document = quill.Document();
                        },
                        icon: Icon(Icons.cancel, color: Theme.of(context).colorScheme.onSurface, size: 20),
                      ),
                      IconButton(
                        onPressed: () => saveContent(),
                        icon: Icon(Icons.check, color: Theme.of(context).colorScheme.primary, size: 20),
                      ),
                    ],
                    if (entryType.value == null) ...[
                      const Spacer(),
                      if (isEditing.value) ...[
                        IconButton(
                          onPressed: clearEditState,
                          icon: Icon(Icons.cancel),
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                        ),
                        ElevatedButton(
                          onPressed: contents.isEmpty ? null : submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: Text(AppHelper.translate('update').toSentenceCase(), style: const TextStyle(fontSize: 13)),
                        ),
                      ],
                      if (!isEditing.value)
                        ElevatedButton(
                          onPressed: contents.isEmpty ? null : submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: Text(AppHelper.translate('submit'), style: const TextStyle(fontSize: 13)),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
