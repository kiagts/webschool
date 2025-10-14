import 'dart:convert';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';

class CustomTextArea extends StatefulWidget {
  final RxList<Map<String, dynamic>> contents;
  final RxBool isEditing;
  final Future<void> Function(Map<String, dynamic>) onSaveContent;
  final Future<void> Function()? submit;
  final String hintText;
  final double? borderRadius;
  final double? maxHeight;
  final bool enableYoutube;
  final bool enableAudio;
  final bool enableImageButtons;

  const CustomTextArea({
    super.key,
    required this.contents,
    required this.isEditing,
    required this.onSaveContent,
    this.submit,
    required this.hintText,
    this.borderRadius,
    this.maxHeight,
    this.enableYoutube = false,
    this.enableAudio = false,
    this.enableImageButtons = true,
  });

  @override
  State<CustomTextArea> createState() => _CustomTextAreaState();
}

class _CustomTextAreaState extends State<CustomTextArea> {
  final dbRefs = Get.find<FirestoreReferences>();
  final quillController = quill.QuillController.basic();
  final quillFocusNode = FocusNode();
  final contentImage = Rxn<XFile>();
  final scrollController = ScrollController();
  final editingContentIndex = RxInt(-1);
  final isQuillContentNotEmpty = ValueNotifier<bool>(false);

  // Check if Quill editor content is not empty
  bool get _isQuillContentNotEmpty => quillController.document.toPlainText().trim().isNotEmpty;

  // Internal clearEditState logic
  void clearEditState() {
    widget.isEditing.value = false;
    editingContentIndex.value = -1;
    widget.contents.clear();
    quillController.document = quill.Document();
    isQuillContentNotEmpty.value = false;
  }

  Future<void> saveContent(String entryType) async {
    if (entryType == 'text' && _isQuillContentNotEmpty) {
      final newContent = {
        'type': 'text',
        'content': AppHelper.jsonEncodeHelper(quillController.document.toDelta().toJson()),
      };
      if (editingContentIndex.value >= 0) {
        widget.contents[editingContentIndex.value] = newContent;
        editingContentIndex.value = -1;
      } else {
        widget.contents.add(newContent);
      }
      await widget.onSaveContent(newContent);
      quillController.document = quill.Document();
      isQuillContentNotEmpty.value = false;
    } else if (entryType == 'image' && contentImage.value != null) {
      try {
        final uploadTask = await StorageService.uploadFile(
          path: '${dbRefs.schoolId.value}/content_image/${DateTime.now().millisecondsSinceEpoch}',
          file: contentImage.value!,
        );
        if (uploadTask == null) throw Exception('Upload failed');
        final newContent = {'type': 'image', 'content': await uploadTask.ref.getDownloadURL()};
        widget.contents.add(newContent);
        await widget.onSaveContent(newContent);
        contentImage.value = null;
      } catch (e) {
        debugPrint('Error uploading image: $e');
      }
    }
  }

  void handleEditText(int index, Map<String, dynamic> content) {
    if (content['type'] == 'text') {
      editingContentIndex.value = index;
      final jsonContent = jsonDecode(content['content']);
      quillController.document = quill.Document.fromJson(jsonContent);
      //quillFocusNode.requestFocus();
      isQuillContentNotEmpty.value = _isQuillContentNotEmpty;
    }
  }

  @override
  void initState() {
    super.initState();
    // Ensure Quill editor is focused on initialization
    // Future.delayed(Duration(milliseconds: 50), () {
    //   if (quillFocusNode.context?.mounted ?? false) {
    //     if (!quillFocusNode.hasFocus) quillFocusNode.requestFocus();
    //   }
    // });
    // Update ValueNotifier when document changes
    quillController.addListener(() {
      isQuillContentNotEmpty.value = _isQuillContentNotEmpty;
    });
  }

  @override
  void dispose() {
    quillFocusNode.dispose();
    quillController.dispose();
    scrollController.dispose();
    isQuillContentNotEmpty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.zero,
      //padding: const EdgeInsets.all(16),
      constraints: BoxConstraints(maxHeight: widget.maxHeight ?? double.infinity),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(widget.borderRadius ?? kBorderRadius),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Obx(
            () => Flexible(
              child: ReorderableListView(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                children: widget.contents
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
                              border: Border(
                                bottom: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                              ),
                            ),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                if (entry.value['type'] == 'text' || entry.value['type'] == 'image') {
                                  return CustomContentWidget(data: entry.value, fontSize: 13);
                                }

                                return const SizedBox();
                              },
                            ),
                          ),
                          Positioned(
                            top: -10,
                            right: 10,
                            child: Container(
                              padding: EdgeInsets.symmetric(vertical: 5, horizontal: 10),
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor.withOpacity(0.8),
                                borderRadius: BorderRadius.circular(kBorderRadius),
                              ),
                              child: PopupMenuButton<String>(
                                icon: Icon(Icons.more_vert, size: 20, color: Theme.of(context).colorScheme.onSurface),
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    handleEditText(entry.key, entry.value);
                                  } else if (value == 'delete') {
                                    widget.contents.removeAt(entry.key);
                                    widget.contents.refresh();
                                  }
                                },
                                itemBuilder: (context) => [
                                  if (entry.value['type'] == 'text')
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit, size: 20, color: Theme.of(context).colorScheme.onSurface),
                                          const SizedBox(width: 8),
                                          Text('Edit', style: Theme.of(context).textTheme.bodyMedium),
                                        ],
                                      ),
                                    ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(Icons.cancel, size: 20, color: Theme.of(context).colorScheme.error),
                                        const SizedBox(width: 8),
                                        Text('Delete', style: Theme.of(context).textTheme.bodyMedium),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            top: -10,
                            right: -10,
                            child: ReorderableDragStartListener(
                              index: entry.key,
                              child: Padding(
                                padding: const EdgeInsets.all(15),
                                child: Icon(EvaIcons.moveOutline, size: 20),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                    .toList(),
                onReorder: (oldIndex, newIndex) {
                  if (newIndex > oldIndex) newIndex--;
                  final item = widget.contents.removeAt(oldIndex);
                  widget.contents.insert(newIndex, item);
                  widget.contents.refresh();
                },
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              quill.QuillEditor(
                controller: quillController,
                focusNode: quillFocusNode,
                config: quill.QuillEditorConfig(
                  autoFocus: false,
                  padding: const EdgeInsets.all(8),
                  enableSelectionToolbar: true,
                  maxHeight: 200,
                  placeholder: widget.hintText.toSentenceCase(),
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
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            height: 45,
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05))),
            ),
            child: Row(
              children: [
                if (widget.enableImageButtons) ...[
                  IconButton(
                    onPressed: () async {
                      var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
                      if (getImage == null) return;
                      contentImage.value = getImage;
                      await saveContent('image');
                    },
                    icon: const Icon(Icons.image, size: 20),
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  IconButton(
                    onPressed: () async {
                      var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
                      if (getImage == null) return;
                      contentImage.value = getImage;
                      await saveContent('image');
                    },
                    icon: const Icon(Icons.camera_alt, size: 20),
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ],
                if (widget.enableAudio) ...[
                  IconButton(
                    onPressed: () async {},
                    icon: const Icon(Icons.audio_file, size: 20),
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ],
                if (widget.enableYoutube) ...[
                  IconButton(
                    onPressed: () async {},
                    icon: const Icon(Icons.play_circle_outline, size: 20),
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ],

                const Spacer(),
                ValueListenableBuilder<bool>(
                  valueListenable: isQuillContentNotEmpty,
                  builder: (context, isNotEmpty, child) {
                    if (isNotEmpty) {
                      return Row(
                        children: [
                          IconButton(
                            onPressed: () {
                              editingContentIndex.value = -1;
                              quillController.document = quill.Document();
                            },
                            icon: Icon(Icons.cancel, color: Theme.of(context).colorScheme.onSurface, size: 20),
                          ),
                          IconButton(
                            onPressed: () => saveContent('text'),
                            icon: Icon(Icons.check, color: Theme.of(context).colorScheme.primary, size: 20),
                          ),
                        ],
                      );
                    }

                    if (widget.submit == null) return SizedBox();

                    return Obx(() {
                      if (widget.isEditing.value) {
                        return Row(
                          children: [
                            IconButton(
                              onPressed: clearEditState,
                              icon: Icon(Icons.cancel, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                            ),
                            Obx(
                              () => ElevatedButton(
                                onPressed: widget.contents.isEmpty ? null : widget.submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: widget.contents.isEmpty ? Theme.of(context).colorScheme.onSurface.withOpacity(0.4) : Theme.of(context).colorScheme.primary,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: Text(AppHelper.translate('update').toSentenceCase(), style: const TextStyle(fontSize: 13)),
                              ),
                            ),
                          ],
                        );
                      } else {
                        return Obx(
                          () => ElevatedButton(
                            onPressed: widget.contents.isEmpty ? null : widget.submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: widget.contents.isEmpty ? Theme.of(context).colorScheme.onSurface.withOpacity(0.4) : Theme.of(context).colorScheme.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            child: Text(AppHelper.translate('submit').toSentenceCase(), style: const TextStyle(fontSize: 13)),
                          ),
                        );
                      }
                    });
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
