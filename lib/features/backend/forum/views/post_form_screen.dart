import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/html_text_widget.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/custom_tag_editor.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';

import '../controllers/post_form_controller.dart';

class PostFormScreen extends StatefulWidget {
  final String? postId;
  final String? topicId;
  const PostFormScreen({super.key, this.postId, this.topicId});

  @override
  State<PostFormScreen> createState() => _PostFormScreenState();
}

class _PostFormScreenState extends State<PostFormScreen> {
  late PostFormController formController;
  final ScrollController scrollController = ScrollController();
  final FocusNode focusNode = FocusNode();
  final FocusNode _tagsFocusNode = FocusNode();
  final ValueNotifier<bool> _isDocumentEmpty = ValueNotifier(true);

  @override
  void initState() {
    super.initState();
    formController = Get.put(
      PostFormController(postId: widget.postId, context: context),
      tag: widget.postId ?? 'new_post',
    );
    if (widget.topicId != null) {
      formController.selectedTopicId.value = widget.topicId;
    }
    _isDocumentEmpty.value = formController.quillController.document.isEmpty();
    formController.quillController.addListener(() {
      bool isEmpty = formController.quillController.document.isEmpty();
      if (_isDocumentEmpty.value != isEmpty) {
        _isDocumentEmpty.value = isEmpty;
      }
    });
  }

  @override
  void dispose() {
    formController.titleController.dispose();
    formController.quillController.dispose();
    scrollController.dispose();
    focusNode.dispose();
    _tagsFocusNode.dispose();
    _isDocumentEmpty.dispose();
    Get.delete<PostFormController>(tag: widget.postId ?? 'new_post');
    super.dispose();
  }

  void clearEditState() {
    formController.isLoading.value = false;
    formController.editingContentIndex.value = -1; // Reset editing content index
    formController.contents.clear();
    formController.quillController.document = quill.Document();
    formController.entryType.value = null;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(widget.postId == null ? 'add_post' : 'edit_post').toTitleCase(),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        body: formController.firstLoading.value
            ? LoadingAnimationWidget()
            : SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  vertical: kSpacing,
                  horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                ),
                child: Container(
                  padding: EdgeInsets.all(kSpacing),
                  width: double.infinity,
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      categoryMenu(),
                      SizedBox(height: 20),
                      TextField(
                        controller: formController.titleController,
                        decoration: AppDecoration.customInputDecoration(context, labelText: AppHelper.translate('title').toTitleCase(), hintText: AppHelper.translate('enter_title').toTitleCase()),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
                      ),
                      SizedBox(height: kSpacing),
                      CustomTagEditor(
                        initialTags: formController.tags,
                        maxTags: 3,
                        showSuggestions: false,
                        suggestions: [],
                        onChanged: (tags) {
                          formController.tags.assignAll(tags);
                        },
                      ),
                      SizedBox(height: kSpacing),
                      CustomTextArea(
                        quillController: formController.quillController,
                        quillFocusNode: focusNode,
                        contents: formController.contents,
                        entryType: formController.entryType,
                        contentImage: formController.contentImage,
                        isEditing: RxBool(false),
                        scrollController: scrollController,
                        saveContent: formController.saveContent,
                        submit: formController.saveData,
                        clearEditState: clearEditState,
                        editingContentIndex: formController.editingContentIndex,
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget categoryMenu() {
    return Obx(
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate('topic').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
          SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: formController.topics.map((topic) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      showCheckmark: false,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(kBorderRadius),
                        side: BorderSide(color: formController.selectedTopicId.value == topic.id ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                      ),
                      label: Text(
                        topic.name,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: formController.selectedTopicId.value == topic.id ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                        ),
                      ),
                      selected: formController.selectedTopicId.value == topic.id,
                      onSelected: (selected) {
                        if (selected) {
                          formController.selectedTopicId.value = topic.id;
                        }
                      },

                      selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                      backgroundColor: Theme.of(context).cardColor,
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget formPage({required String title}) {
    return Obx(
      () => Column(
        children: [
          Expanded(
            child: CustomScrollView(
              controller: scrollController,
              slivers: [
                SliverAppBar(
                  pinned: true,
                  actions: [
                    if (formController.entryType.value == 'text') ...[
                      IconButton(
                        onPressed: () => formController.entryType.value = null,
                        icon: Icon(Icons.cancel, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                      IconButton(
                        onPressed: () => formController.saveContent(),
                        icon: Icon(Icons.check, color: Theme.of(context).colorScheme.primary),
                      ),
                      const SizedBox(width: 10),
                    ] else ...[
                      Padding(
                        padding: const EdgeInsets.all(11),
                        child: DynamicButton(
                          onTap: formController.isLoading.value || formController.contents.isEmpty
                              ? null
                              : () async {
                                  var saveData = await formController.saveData();
                                  if (saveData && mounted) {
                                    final canPop = GoRouter.of(context).canPop();
                                    if (canPop) return context.pop();
                                    context.go(AppUrl.dashboard);
                                  }
                                },
                          backgroundColor: formController.contents.isEmpty ? Theme.of(context).colorScheme.primary.withOpacity(0.3) : Theme.of(context).colorScheme.primary,
                          hoverColor: Theme.of(context).colorScheme.primaryContainer,
                          strokeColor: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(8),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          builder: (isHovered) => Text(
                            tr('publish'),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: formController.contents.isEmpty
                                  ? Theme.of(context).colorScheme.onSurface.withOpacity(0.5)
                                  : isHovered
                                  ? Theme.of(context).colorScheme.onPrimaryContainer
                                  : Theme.of(context).colorScheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 10, horizontal: ResponsiveBuilder.isDesktop(context) ? 250 : 10),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: formController.topics.map((topic) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              showCheckmark: false,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(kBorderRadius),
                                side: BorderSide(color: formController.selectedTopicId.value == topic.id ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                              ),
                              label: Text(
                                topic.name,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: formController.selectedTopicId.value == topic.id ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                ),
                              ),
                              selected: formController.selectedTopicId.value == topic.id,
                              onSelected: (selected) {
                                if (selected) {
                                  formController.selectedTopicId.value = topic.id;
                                }
                              },

                              selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                              backgroundColor: Theme.of(context).cardColor,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 10, horizontal: ResponsiveBuilder.isDesktop(context) ? 250 : 10),
                    child: TextField(
                      controller: formController.titleController,
                      decoration: InputDecoration(
                        hintText: tr('title'),
                        hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.6),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                        ),
                      ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 10, horizontal: ResponsiveBuilder.isDesktop(context) ? 250 : 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // TextFieldTags<String>(
                        //   textfieldTagsController: _tagsController,
                        //   initialTags: formController.tags.toList(),
                        //   textSeparators: const [',', ' '],
                        //   letterCase: LetterCase.normal,
                        //   validator: (String tag) {
                        //     if (tag.trim().isEmpty) {
                        //       return tr('tag_cannot_be_empty');
                        //     }
                        //     if (tag.length > 20) {
                        //       return tr('tag_too_long');
                        //     }
                        //     if (formController.tags.length >= _maxTags) {
                        //       return tr('maximum_tags_allowed', args: ['$_maxTags']);
                        //     }
                        //     return null;
                        //   },
                        //   inputFieldBuilder: (context, inputFieldValues) {
                        //     return TextField(
                        //       controller: inputFieldValues.textEditingController,
                        //       focusNode: _tagsFocusNode,
                        //       enabled: formController.tags.length < _maxTags,
                        //       decoration: InputDecoration(
                        //         hintText: formController.tags.length < _maxTags ? tr('enter_tags') : tr('tag_limit_reached'),
                        //         hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        //           color: formController.tags.length < _maxTags ? Theme.of(context).colorScheme.onSurfaceVariant : Theme.of(context).colorScheme.error,
                        //         ),
                        //         border: OutlineInputBorder(
                        //           borderRadius: BorderRadius.circular(8),
                        //           borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                        //         ),
                        //         enabledBorder: OutlineInputBorder(
                        //           borderRadius: BorderRadius.circular(8),
                        //           borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                        //         ),
                        //         focusedBorder: OutlineInputBorder(
                        //           borderRadius: BorderRadius.circular(8),
                        //           borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                        //         ),
                        //         disabledBorder: OutlineInputBorder(
                        //           borderRadius: BorderRadius.circular(8),
                        //           borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                        //         ),
                        //         prefixIcon: inputFieldValues.tags.isNotEmpty
                        //             ? SingleChildScrollView(
                        //                 scrollDirection: Axis.horizontal,
                        //                 child: Row(
                        //                   children: inputFieldValues.tags.map((String tag) {
                        //                     return Container(
                        //                       decoration: BoxDecoration(
                        //                         borderRadius: BorderRadius.circular(12),
                        //                         color: Theme.of(context).colorScheme.outlineVariant,
                        //                       ),
                        //                       margin: const EdgeInsets.symmetric(horizontal: 4),
                        //                       padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        //                       child: Row(
                        //                         mainAxisSize: MainAxisSize.min,
                        //                         children: [
                        //                           Text(
                        //                             tag,
                        //                             style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        //                               fontSize: 14,
                        //                               color: Theme.of(context).colorScheme.onSurface,
                        //                             ),
                        //                           ),
                        //                           const SizedBox(width: 4),
                        //                           GestureDetector(
                        //                             onTap: () {
                        //                               inputFieldValues.onTagRemoved(tag);
                        //                               formController.tags.remove(tag);
                        //                               setState(() {});
                        //                             },
                        //                             child: Icon(
                        //                               Icons.close,
                        //                               size: 16,
                        //                               color: Theme.of(context).colorScheme.onSurfaceVariant,
                        //                             ),
                        //                           ),
                        //                         ],
                        //                       ),
                        //                     );
                        //                   }).toList(),
                        //                 ),
                        //               )
                        //             : null,
                        //       ),
                        //       onChanged: (value) {
                        //         _filterSuggestions(value);
                        //         _handleDelimiterInput(value);
                        //       },
                        //       onSubmitted: (value) {
                        //         if (formController.tags.length >= _maxTags) {
                        //           return;
                        //         }
                        //         if (value.trim().isNotEmpty && value.length <= 20) {
                        //           if (!formController.tags.contains(value.trim().toLowerCase())) {
                        //             _tagsController.onTagSubmitted(value.trim().toLowerCase());
                        //             formController.tags.add(value.trim().toLowerCase());
                        //           }
                        //           setState(() {
                        //             _showSuggestions = false;
                        //             _currentInput = '';
                        //             inputFieldValues.textEditingController.clear();
                        //           });
                        //         }
                        //       },
                        //     );
                        //   },
                        // ),
                        // if (_showSuggestions && formController.tags.length < _maxTags)
                        //   Container(
                        //     constraints: const BoxConstraints(maxHeight: 150),
                        //     decoration: BoxDecoration(
                        //       color: Theme.of(context).colorScheme.surface,
                        //       border: Border.all(color: Theme.of(context).colorScheme.outline),
                        //       borderRadius: BorderRadius.circular(8),
                        //     ),
                        //     child: ListView.builder(
                        //       shrinkWrap: true,
                        //       itemCount: _filteredSuggestions.length,
                        //       itemBuilder: (context, index) {
                        //         final suggestion = _filteredSuggestions[index];
                        //         return ListTile(
                        //           title: Text(
                        //             suggestion,
                        //             style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        //               color: Theme.of(context).colorScheme.onSurface,
                        //             ),
                        //           ),
                        //           onTap: () {
                        //             if (formController.tags.length < _maxTags) {
                        //               if (!formController.tags.contains(suggestion.trim().toLowerCase())) {
                        //                 _tagsController.onTagSubmitted(suggestion.trim().toLowerCase());
                        //                 formController.tags.add(suggestion.trim().toLowerCase());
                        //               }
                        //               setState(() {
                        //                 _showSuggestions = false;
                        //                 _currentInput = '';
                        //                 _tagsController.getTextEditingController?.clear();
                        //               });
                        //             }
                        //           },
                        //         );
                        //       },
                        //     ),
                        //   ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: ReorderableListView(
                    shrinkWrap: true,
                    padding: EdgeInsets.symmetric(vertical: 10, horizontal: ResponsiveBuilder.isDesktop(context) ? 250 : 10),
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      ...formController.contents.map((c) {
                        int index = formController.contents.indexOf(c);
                        return Stack(
                          key: ValueKey(c),
                          alignment: Alignment.topLeft,
                          children: [
                            Container(
                              padding: const EdgeInsets.fromLTRB(35, 10, 10, 10),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                                ),
                              ),
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  if (c['type'] == 'text') return HtmlTextWidget(text: c['content'] ?? '', fontSize: 13);
                                  if (c['type'] == 'image') return ImageWidget(imageUrl: c['content'] ?? '', width: 150, height: 200, borderRadius: 15);
                                  return const SizedBox();
                                },
                              ),
                            ),
                            IconButton(
                              onPressed: () => formController.contents.removeAt(index),
                              icon: const Icon(Icons.cancel),
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ],
                        );
                      }),
                    ],
                    onReorder: (oldIndex, newIndex) {
                      if (newIndex > oldIndex) newIndex--;
                      final item = formController.contents.removeAt(oldIndex);
                      formController.contents.insert(newIndex, item);
                    },
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 10, horizontal: ResponsiveBuilder.isDesktop(context) ? 250 : 10),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: formController.entryType.value == 'text' ? 1 : 0,
                      child: Stack(
                        children: [
                          quill.QuillEditor(
                            controller: formController.quillController,
                            focusNode: focusNode,
                            config: const quill.QuillEditorConfig(
                              autoFocus: true,
                              padding: EdgeInsets.all(16),
                              enableSelectionToolbar: true,
                              scrollable: false,
                            ),
                            scrollController: ScrollController(),
                          ),
                          ValueListenableBuilder<bool>(
                            valueListenable: _isDocumentEmpty,
                            builder: (context, isEmpty, child) {
                              return Visibility(
                                visible: isEmpty,
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(
                                    tr('type_here'),
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontSize: 16,
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? 250 : 10),
            height: 45,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
              ),
            ),
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                scrollbars: false,
                dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
              ),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  IconButton(
                    onPressed: () {
                      if (formController.entryType.value == 'text') {
                        formController.entryType.value = null;
                      } else {
                        formController.entryType.value = 'text';
                        double bottomPosition = scrollController.position.maxScrollExtent;
                        scrollController.animateTo(
                          bottomPosition < 0 ? 0 : bottomPosition,
                          duration: const Duration(seconds: 1),
                          curve: Curves.easeInOut,
                        );
                        if (!focusNode.hasFocus) focusNode.requestFocus();
                      }
                    },
                    icon: const Icon(Icons.text_fields),
                    color: formController.entryType.value == 'text' ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface,
                  ),
                  IconButton(
                    onPressed: formController.entryType.value == 'text'
                        ? null
                        : () async {
                            formController.entryType.value = 'image';
                            var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
                            if (getImage == null) return;
                            formController.contentImage.value = getImage;
                            formController.saveContent();
                          },
                    icon: const Icon(Icons.image),
                    color: formController.entryType.value == 'text' ? Theme.of(context).colorScheme.onSurfaceVariant : Theme.of(context).colorScheme.onSurface,
                  ),
                  IconButton(
                    onPressed: formController.entryType.value == 'text'
                        ? null
                        : () async {
                            formController.entryType.value = 'image';
                            var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
                            if (getImage == null) return;
                            formController.contentImage.value = getImage;
                            formController.saveContent();
                          },
                    icon: const Icon(Icons.camera_alt),
                    color: formController.entryType.value == 'text' ? Theme.of(context).colorScheme.onSurfaceVariant : Theme.of(context).colorScheme.onSurface,
                  ),
                  if (formController.entryType.value == 'text') ...[
                    const VerticalDivider(endIndent: 10, indent: 10),
                    quill.QuillSimpleToolbar(
                      controller: formController.quillController,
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
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
