import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/backend/widget/custom_tag_editor.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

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
  final FocusNode _tagsFocusNode = FocusNode();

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
  }

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      formController.titleController.dispose();
      _tagsFocusNode.dispose();
      Get.delete<PostFormController>(tag: widget.postId ?? 'new_post');
    });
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
                        contents: formController.contents,
                        isEditing: RxBool(false),
                        onSaveContent: formController.onContentSaved,
                        submit: formController.saveData,
                        hintText: AppHelper.translate('type_your_question_here'),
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
}
