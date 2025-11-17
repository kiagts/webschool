import 'dart:convert';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/audio_player_widget.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/html_text_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/shared_components/backend/widget/youtube_video_player.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/question_form_controller.dart';

class QuestionTextArea extends StatefulWidget {
  final QuestionFormController controller;
  final String hintText;
  final double? borderRadius;
  final double? maxHeight;

  const QuestionTextArea({
    super.key,
    required this.controller,
    required this.hintText,
    this.borderRadius,
    this.maxHeight,
  });

  @override
  State<QuestionTextArea> createState() => _QuestionTextAreaState();
}

class _QuestionTextAreaState extends State<QuestionTextArea> {
  final dbRefs = Get.find<FirestoreReferences>();
  final quillController = quill.QuillController.basic();
  final quillFocusNode = FocusNode();
  final scrollController = ScrollController();
  final editingContentIndex = RxInt(-1);
  final isQuillContentNotEmpty = ValueNotifier<bool>(false);
  final TextEditingController videoUrlText = TextEditingController();

  // Check if Quill editor content is not empty
  bool get _isQuillContentNotEmpty => quillController.document.toPlainText().trim().isNotEmpty;

  // Show modal for YouTube URL input
  void _showYouTubeModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('enter_youtube_url').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: videoUrlText,
                style: AppDecoration.inputTextStyle(context),
                decoration: AppDecoration.customInputDecoration(
                  context,
                  hintText: AppHelper.translate('youtube_url').toSentenceCase(),
                ),
                onSubmitted: (value) async {
                  widget.controller.videoUrlText.text = value;
                  await widget.controller.validateVideoUrl();
                  if (widget.controller.isVideoValid.value == true) {
                    widget.controller.entryType.value = 'youtube';
                    await widget.controller.saveContent();
                    videoUrlText.text = '';
                    Navigator.pop(context);
                  } else {
                    AppSnackbar.error(context, AppHelper.translate('invalid_youtube_url'));
                  }
                },
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(AppHelper.translate('cancel').toSentenceCase()),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      widget.controller.videoUrlText.text = videoUrlText.text.trim();
                      await widget.controller.validateVideoUrl();
                      if (widget.controller.isVideoValid.value == true) {
                        widget.controller.entryType.value = 'youtube';
                        await widget.controller.saveContent();
                        Navigator.pop(context);
                      } else {
                        AppSnackbar.error(context, AppHelper.translate('invalid_youtube_url'));
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(AppHelper.translate('validate').toSentenceCase()),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // Handle saving content
  Future<void> saveContent(String entryType) async {
    if (widget.controller.savingContent.value) return;

    if (entryType == 'text' && _isQuillContentNotEmpty) {
      final newContent = {
        'type': 'text',
        'data': AppHelper.jsonEncodeHelper(quillController.document.toDelta().toJson()),
      };
      if (editingContentIndex.value >= 0) {
        widget.controller.questionContent[editingContentIndex.value] = newContent;
        editingContentIndex.value = -1;
      } else {
        widget.controller.questionContent.add(newContent);
      }
      await widget.controller.saveContent();
      quillController.document = quill.Document();
      isQuillContentNotEmpty.value = false;
    } else if (entryType == 'image' && widget.controller.fileImage.value != null) {
      try {
        widget.controller.entryType.value = 'image';
        await widget.controller.saveContent();
        widget.controller.questionContent.refresh();
      } catch (e) {
        debugPrint('Error uploading image: $e');
        AppSnackbar.error(context, AppHelper.translate('image_upload_failed'));
      }
    } else if (entryType == 'audio' && widget.controller.pickedFile.value != null) {
      try {
        widget.controller.entryType.value = 'audio';
        await widget.controller.saveContent();
        widget.controller.questionContent.refresh();
      } catch (e) {
        debugPrint('Error uploading audio: $e');
        AppSnackbar.error(context, AppHelper.translate('audio_upload_failed'));
      }
    }
  }

  // Handle editing existing text content
  void handleEditText(int index, Map<String, dynamic> content) {
    if (content['type'] == 'text') {
      editingContentIndex.value = index;
      final jsonContent = jsonDecode(content['data']);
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
    videoUrlText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),
      constraints: BoxConstraints(maxHeight: widget.maxHeight ?? 400),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(widget.borderRadius ?? kBorderRadius),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(
            () => Flexible(
              child: ReorderableListView(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                children: widget.controller.questionContent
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
                                if (entry.value['type'] == 'text') {
                                  return HtmlTextWidget(text: entry.value['data'] ?? '', fontSize: 13);
                                }

                                if (entry.value['type'] == 'image') {
                                  return SizedBox(
                                    height: 120,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(kBorderRadius),
                                      child: PhotoViewerImage(
                                        placeholder: (p0, p1) {
                                          return LoadingAnimationWidget();
                                        },
                                        imageUrl: entry.value['data'] ?? '',
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  );
                                }

                                if (entry.value['type'] == 'audio') return AudioPlayerWidget(url: entry.value['data'] ?? '');
                                if (entry.value['type'] == 'youtube') return YoutubeVideoPlayerWidget(youtubeUrl: entry.value['data'] ?? '', maxHeight: 100);

                                return CustomContentWidget(data: entry.value, fontSize: 13);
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
                                  if (value == 'edit' && entry.value['type'] == 'text') {
                                    handleEditText(entry.key, entry.value);
                                  } else if (value == 'delete') {
                                    widget.controller.questionContent.removeAt(entry.key);
                                    widget.controller.questionContent.refresh();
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
                                          Text(AppHelper.translate('edit').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium),
                                        ],
                                      ),
                                    ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(Icons.cancel, size: 20, color: Theme.of(context).colorScheme.error),
                                        const SizedBox(width: 8),
                                        Text(AppHelper.translate('delete').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium),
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
                  final item = widget.controller.questionContent.removeAt(oldIndex);
                  widget.controller.questionContent.insert(newIndex, item);
                  widget.controller.questionContent.refresh();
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
                IconButton(
                  onPressed: () async {
                    var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
                    if (getImage == null) return;
                    widget.controller.fileImage.value = getImage;
                    await saveContent('image');
                  },
                  icon: const Icon(Icons.image, size: 20),
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                IconButton(
                  onPressed: () async {
                    var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
                    if (getImage == null) return;
                    widget.controller.fileImage.value = getImage;
                    await saveContent('image');
                  },
                  icon: const Icon(Icons.camera_alt, size: 20),
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                IconButton(
                  onPressed: () async {
                    var pickFile = await StorageService.pickFile(allowedType: ['wav', 'mp3', 'aac', 'ogg', 'wma']);
                    if (pickFile != null) {
                      if (AppHelper.biteToKiloBite(pickFile.size) > 10240) {
                        if (mounted) AppSnackbar.error(context, AppHelper.translate('file_size_exceeded').toSentenceCase());
                        return;
                      }
                      widget.controller.pickedFile.value = pickFile;
                      await saveContent('audio');
                    }
                  },
                  icon: const Icon(Icons.audiotrack, size: 20),
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                IconButton(
                  onPressed: () => _showYouTubeModal(context),
                  icon: const Icon(Icons.video_library, size: 20),
                  color: Theme.of(context).colorScheme.onSurface,
                ),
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
                    return const SizedBox();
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
