import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/youtube_video_player.dart';
import 'package:skulhub/utils/helpers/api_helper.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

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
    this.enableYoutube = true,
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

  TextEditingController videoUrlText = TextEditingController();
  final savingContent = RxBool(false);
  final validVideoUrl = RxnString();
  final validatingVideo = RxBool(false);
  final isVideoValid = RxnBool();
  final videoDuration = RxnString();

  bool get _isQuillContentNotEmpty => quillController.document.toPlainText().trim().isNotEmpty;

  void clearEditState() {
    widget.isEditing.value = false;
    editingContentIndex.value = -1;
    widget.contents.clear();
    quillController.document = quill.Document();
    isQuillContentNotEmpty.value = false;
  }

  // --- MANUAL SORTING LOGIC ---
  void moveContent(int index, bool up) {
    if (up) {
      if (index > 0) {
        final item = widget.contents.removeAt(index);
        widget.contents.insert(index - 1, item);
        widget.contents.refresh();
      }
    } else {
      if (index < widget.contents.length - 1) {
        final item = widget.contents.removeAt(index);
        widget.contents.insert(index + 1, item);
        widget.contents.refresh();
      }
    }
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
    } else if (entryType == 'youtube') {
      try {
        if ((isVideoValid.value ?? false) == false) {
          AppSnackbar.error(context, AppHelper.translate('please_validate_video_link'));
          savingContent.value = false;
          return;
        }
        widget.contents.add({'type': 'youtube', 'content': validVideoUrl.value, 'duration': videoDuration.value});
        isVideoValid.value = null;
        videoDuration.value = null;
        videoUrlText.text = '';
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
      isQuillContentNotEmpty.value = _isQuillContentNotEmpty;
    }
  }

  Future<void> validateVideoUrl() async {
    validatingVideo.value = true;
    String? duration = await ApiHelper.getVideoDuration(videoUrl: videoUrlText.text.trim());
    validatingVideo.value = false;

    if (duration == null) {
      isVideoValid.value = false;
      return;
    }

    validVideoUrl.value = videoUrlText.text.trim();
    videoDuration.value = duration;
    isVideoValid.value = true;
  }

  void _showYouTubeModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('enter_youtube_url').toSentenceCase(),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: videoUrlText,
                style: AppDecoration.inputTextStyle(context),
                decoration: AppDecoration.customInputDecoration(
                  context,
                  hintText: AppHelper.translate('youtube_url').toSentenceCase(),
                ),
                onSubmitted: (value) async {
                  videoUrlText.text = value;
                  await validateVideoUrl();
                  if (isVideoValid.value == true) {
                    await saveContent('youtube');
                    if (context.mounted) Navigator.pop(context);
                  } else {
                    if (context.mounted) AppSnackbar.error(context, AppHelper.translate('invalid_youtube_url'));
                  }
                },
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(AppHelper.translate('cancel').toSentenceCase()),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () async {
                      videoUrlText.text = videoUrlText.text.trim();
                      await validateVideoUrl();
                      if (isVideoValid.value == true) {
                        await saveContent('youtube');
                        if (context.mounted) Navigator.pop(context);
                      } else {
                        if (context.mounted) AppSnackbar.error(context, AppHelper.translate('invalid_youtube_url'));
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Obx(
                      () => validatingVideo.value
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(AppHelper.translate('validate').toSentenceCase()),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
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

  // --- TOOLBAR HELPER METHODS ---

  // FIXED: Now checks VALUE (ordered vs bullet) instead of just KEY (list)
  bool _isAttributeActive(quill.Attribute attribute) {
    final style = quillController.getSelectionStyle();
    final attributeInSelection = style.attributes[attribute.key];
    if (attributeInSelection == null) return false;
    return attributeInSelection.value == attribute.value;
  }

  void _toggleAttribute(quill.Attribute attribute) {
    final isToggled = _isAttributeActive(attribute);
    if (isToggled) {
      quillController.formatSelection(quill.Attribute.clone(attribute, null));
    } else {
      quillController.formatSelection(attribute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cardColor = Theme.of(context).cardColor;
    final shadowColor = Theme.of(context).shadowColor.withOpacity(0.08);

    return Container(
      margin: EdgeInsets.zero,
      constraints: BoxConstraints(maxHeight: widget.maxHeight ?? double.infinity),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(widget.borderRadius ?? 20),
        // boxShadow: [
        //   BoxShadow(
        //     color: shadowColor,
        //     blurRadius: 15,
        //     offset: const Offset(0, 4),
        //   ),
        // ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Content List
          _buildContentList(context),

          // 2. Editor + Unified Toolbar
          _buildEditorArea(context),

          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildContentList(BuildContext context) {
    return Obx(() {
      // Listening to this ensures the list rebuilds when editing starts/stops
      final editingIndex = editingContentIndex.value;

      return Flexible(
        child: ListView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.only(top: 10, left: 10, right: 10),
          itemCount: widget.contents.length,
          itemBuilder: (context, index) {
            return _buildContentItem(context, index, widget.contents[index]);
          },
        ),
      );
    });
  }

  Widget _buildContentItem(BuildContext context, int index, Map<String, dynamic> content) {
    if (index == editingContentIndex.value) {
      return const SizedBox.shrink();
    }

    final bool canMoveUp = index > 0;
    final bool canMoveDown = index < widget.contents.length - 1;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (content['type'] == 'text' || content['type'] == 'image') {
                    return CustomContentWidget(data: content, fontSize: 13);
                  } else if (content['type'] == 'youtube') {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: YoutubeVideoPlayerWidget(youtubeUrl: content['content'] ?? '', maxHeight: 200),
                    );
                  }
                  return const SizedBox();
                },
              ),
            ),

            // --- ACTION MENU ---
            Positioned(
              top: 4,
              right: 4,
              child: PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (value) {
                  if (value == 'edit') {
                    handleEditText(index, content);
                  } else if (value == 'delete') {
                    widget.contents.removeAt(index);
                    widget.contents.refresh();
                  } else if (value == 'up') {
                    moveContent(index, true);
                  } else if (value == 'down') {
                    moveContent(index, false);
                  }
                },
                itemBuilder: (context) => [
                  if (content['type'] == 'text')
                    PopupMenuItem(
                      value: 'edit',
                      child: _buildPopupItem(context, Remix.edit_line, 'Edit', null),
                    ),

                  PopupMenuItem(
                    value: 'delete',
                    child: _buildPopupItem(context, Remix.delete_bin_line, 'Delete', Colors.red),
                  ),

                  if (canMoveUp || canMoveDown)
                    PopupMenuItem(
                      enabled: false,
                      height: 1,
                      padding: EdgeInsets.zero,
                      child: Divider(
                        color: Theme.of(context).dividerColor.withOpacity(0.1),
                        height: 1,
                        thickness: 1,
                      ),
                    ),

                  if (canMoveUp)
                    PopupMenuItem(
                      value: 'up',
                      child: _buildPopupItem(context, Remix.arrow_up_line, 'Move Up', null),
                    ),
                  if (canMoveDown)
                    PopupMenuItem(
                      value: 'down',
                      child: _buildPopupItem(context, Remix.arrow_down_line, 'Move Down', null),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPopupItem(BuildContext context, IconData icon, String text, Color? color) {
    final finalColor = color ?? Theme.of(context).colorScheme.onSurface;
    return Row(
      children: [
        Icon(icon, size: 18, color: finalColor),
        const SizedBox(width: 12),
        Text(text, style: TextStyle(color: finalColor, fontSize: 13)),
      ],
    );
  }

  // --- UNIFIED EDITOR & TOOLBAR AREA ---
  Widget _buildEditorArea(BuildContext context) {
    return Container(
      //margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.primary.withOpacity(0.1), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          quill.QuillEditor(
            controller: quillController,
            focusNode: quillFocusNode,
            config: quill.QuillEditorConfig(
              autoFocus: false,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              enableSelectionToolbar: true,
              maxHeight: 180,
              minHeight: 60,
              placeholder: widget.hintText.toSentenceCase(),
              customStyles: quill.DefaultStyles(
                paragraph: quill.DefaultTextBlockStyle(
                  Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 13, height: 1.5, letterSpacing: 0.1),
                  const quill.HorizontalSpacing(0, 0),
                  const quill.VerticalSpacing(8, 0),
                  const quill.VerticalSpacing(0, 0),
                  null,
                ),
                placeHolder: quill.DefaultTextBlockStyle(
                  Theme.of(context).textTheme.bodySmall!.copyWith(
                    fontSize: 13,
                    letterSpacing: 0.1,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                  ),
                  const quill.HorizontalSpacing(0, 0),
                  const quill.VerticalSpacing(8, 0),
                  const quill.VerticalSpacing(0, 0),
                  null,
                ),
              ),
            ),
            scrollController: ScrollController(),
          ),

          Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.2)),
          const SizedBox(height: 8),

          _buildUnifiedToolbar(context),
        ],
      ),
    );
  }

  Widget _buildUnifiedToolbar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ListenableBuilder(
                listenable: quillController,
                builder: (context, child) {
                  return Row(
                    children: [
                      // GROUP 1: Text Styles
                      _buildFormatButton(context, Remix.bold, quill.Attribute.bold),
                      _buildFormatButton(context, Remix.italic, quill.Attribute.italic),
                      _buildFormatButton(context, Remix.underline, quill.Attribute.underline),
                      _buildFormatButton(context, Remix.strikethrough, quill.Attribute.strikeThrough),

                      _buildDivider(context),

                      // GROUP 2: Lists
                      _buildFormatButton(context, Remix.list_unordered, quill.Attribute.ul),
                      _buildFormatButton(context, Remix.list_ordered, quill.Attribute.ol),

                      _buildDivider(context),

                      // GROUP 3: Sub/Super
                      _buildFormatButton(context, Icons.subscript, quill.Attribute.subscript),
                      _buildFormatButton(context, Icons.superscript, quill.Attribute.superscript),

                      _buildDivider(context),

                      // GROUP 4: Media
                      if (widget.enableImageButtons) ...[
                        _buildMediaButton(
                          context: context,
                          icon: Remix.image_add_fill,
                          color: Colors.blueAccent,
                          onTap: () async {
                            var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
                            if (getImage == null) return;
                            contentImage.value = getImage;
                            await saveContent('image');
                          },
                        ),
                        const SizedBox(width: 4),
                        _buildMediaButton(
                          context: context,
                          icon: Remix.camera_fill,
                          color: Colors.teal,
                          onTap: () async {
                            var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
                            if (getImage == null) return;
                            contentImage.value = getImage;
                            await saveContent('image');
                          },
                        ),
                        const SizedBox(width: 4),
                      ],
                      if (widget.enableYoutube)
                        _buildMediaButton(
                          context: context,
                          icon: Remix.youtube_fill,
                          color: Colors.redAccent,
                          onTap: () => _showYouTubeModal(context),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),

          const SizedBox(width: 8),

          _buildActionOrSubmitButton(context),
        ],
      ),
    );
  }

  Widget _buildActionOrSubmitButton(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: isQuillContentNotEmpty,
      builder: (context, isNotEmpty, child) {
        if (isNotEmpty) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildCircleAction(
                context: context,
                icon: Remix.close_line,
                color: Theme.of(context).disabledColor,
                onTap: () {
                  editingContentIndex.value = -1;
                  quillController.document = quill.Document();
                },
              ),
              const SizedBox(width: 8),
              _buildCircleAction(
                context: context,
                icon: Remix.check_line,
                color: Theme.of(context).colorScheme.primary,
                isFilled: true,
                onTap: () => saveContent('text'),
              ),
            ],
          );
        }

        if (widget.submit == null) return const SizedBox();

        return Obx(() {
          final isEditing = widget.isEditing.value;
          final isEmpty = widget.contents.isEmpty;
          final color = isEmpty ? Theme.of(context).disabledColor.withOpacity(0.5) : Theme.of(context).colorScheme.primary;

          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: isEmpty ? null : widget.submit,
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: isEmpty ? [] : [BoxShadow(color: color.withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 2))],
                ),
                child: Row(
                  children: [
                    if (isEditing)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Icon(Remix.save_line, size: 16, color: Colors.white),
                      ),
                    Text(
                      isEditing ? AppHelper.translate('update').toSentenceCase() : AppHelper.translate('submit').toSentenceCase(),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    if (!isEditing) ...[const SizedBox(width: 6), const Icon(Remix.send_plane_fill, size: 16, color: Colors.white)],
                  ],
                ),
              ),
            ),
          );
        });
      },
    );
  }

  Widget _buildFormatButton(BuildContext context, IconData icon, quill.Attribute attribute) {
    final bool isActive = _isAttributeActive(attribute);
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _toggleAttribute(attribute),
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isActive ? colorScheme.primary.withOpacity(0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 20,
            color: isActive ? colorScheme.primary : colorScheme.onSurface.withOpacity(0.5),
          ),
        ),
      ),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Container(
      height: 20,
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: Theme.of(context).dividerColor.withOpacity(0.5),
    );
  }

  Widget _buildMediaButton({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 20, color: color),
        ),
      ),
    );
  }

  Widget _buildCircleAction({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    bool isFilled = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isFilled ? color : color.withOpacity(0.1),
          ),
          child: Icon(icon, size: 18, color: isFilled ? Colors.white : color),
        ),
      ),
    );
  }
}
