import 'dart:convert';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';

class CustomTextArea extends StatelessWidget {
  final quill.QuillController quillController;
  final FocusNode quillFocusNode;
  final RxList<Map<String, dynamic>> contents;
  final RxnString entryType;
  final Rxn<XFile> contentImage;
  final RxBool isEditing;
  final ScrollController scrollController;
  final Future<void> Function() saveContent;
  final Future<void> Function() submit;
  final VoidCallback clearEditState;
  final RxInt editingContentIndex; // New: Track the index of the content being edited

  const CustomTextArea({
    super.key,
    required this.quillController,
    required this.quillFocusNode,
    required this.contents,
    required this.entryType,
    required this.contentImage,
    required this.isEditing,
    required this.scrollController,
    required this.saveContent,
    required this.submit,
    required this.clearEditState,
    required this.editingContentIndex, // New: Add to constructor
  });

  // New: Function to handle editing a text content item
  void handleEditText(int index, Map<String, dynamic> content) {
    if (content['type'] == 'text') {
      entryType.value = 'text';
      editingContentIndex.value = index;
      final jsonContent = jsonDecode(content['content']);
      quillController.document = quill.Document.fromJson(jsonContent);
      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: const Duration(seconds: 1),
        curve: Curves.easeInOut,
      );
      quillFocusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                        key: ValueKey(entry.value),

                        children: [
                          Container(
                            padding: const EdgeInsets.fromLTRB(10, 10, 10, 20),
                            decoration: BoxDecoration(
                              border: Border(bottom: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1))),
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
                                if (entry.value['type'] == 'text') // New: Edit button for text content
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
                            placeholder: 'Type your answer here...',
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
                  border: Border(top: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1))),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        if (entryType.value == 'text') {
                          entryType.value = null;
                          editingContentIndex.value = -1; // Reset editing index
                        } else {
                          entryType.value = 'text';
                          editingContentIndex.value = -1; // Reset editing index for new text
                          double bottomPosition = scrollController.position.maxScrollExtent;
                          scrollController.animateTo(
                            bottomPosition < 0 ? 0 : bottomPosition,
                            duration: const Duration(seconds: 1),
                            curve: Curves.easeInOut,
                          );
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
                      const VerticalDivider(endIndent: 10, indent: 10),
                      const Spacer(),
                      IconButton(
                        onPressed: () {
                          entryType.value = null;
                          editingContentIndex.value = -1; // Reset editing index
                          quillController.document = quill.Document(); // Clear editor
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
                        IconButton(onPressed: clearEditState, icon: Icon(Icons.cancel), color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                        // ElevatedButton(
                        //   onPressed: clearEditState,
                        //
                        //   style: ElevatedButton.styleFrom(
                        //     backgroundColor: Colors.grey[400],
                        //     foregroundColor: Colors.white,
                        //     elevation: 0,
                        //     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        //   ),
                        //   child: Text(AppHelper.translate('cancel').toSentenceCase(), style: const TextStyle(fontSize: 13)),
                        // ),
                        // const SizedBox(width: 8),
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
