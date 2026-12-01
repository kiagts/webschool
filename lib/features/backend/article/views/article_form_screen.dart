// article_form_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/custom_tag_editor.dart';
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/article_form_controller.dart';

class ArticleFormScreen extends StatefulWidget {
  final String? articleId;
  const ArticleFormScreen({super.key, this.articleId});

  @override
  State<ArticleFormScreen> createState() => _ArticleFormScreenState();
}

class _ArticleFormScreenState extends State<ArticleFormScreen> {
  late ArticleFormController formController;
  final FocusNode _tagsFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    formController = Get.put(
      ArticleFormController(articleId: widget.articleId, context: context),
      tag: widget.articleId ?? 'new_article',
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      formController.titleController.dispose();
      _tagsFocusNode.dispose();
      Get.delete<ArticleFormController>(tag: widget.articleId ?? 'new_article');
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate(widget.articleId == null ? 'add_article' : 'edit_article').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall!.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: formController.firstLoading.value
            ? const LoadingAnimationWidget()
            : SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  vertical: kSpacing,
                  horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                ),
                child: Container(
                  padding: EdgeInsets.all(kSpacing),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(kBorderRadius),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 12),
                      TextField(
                        controller: formController.titleController,
                        decoration: AppDecoration.customInputDecoration(
                          context,
                          labelText: AppHelper.translate('title').toTitleCase(),
                          hintText: AppHelper.translate('enter_article_title').toTitleCase(),
                        ),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: kSpacing),
                      CustomTagEditor(
                        initialTags: formController.tags,
                        maxTags: 5,
                        showSuggestions: true,
                        suggestions: const ['tutorial', 'news', 'update', 'guide', 'announcement'],
                        onChanged: (tags) {
                          formController.tags.assignAll(tags);
                        },
                      ),
                      const SizedBox(height: kSpacing),
                      CustomTextArea(
                        contents: formController.contents,
                        isEditing: RxBool(false),
                        onSaveContent: formController.onContentSaved,
                        submit: formController.saveData,
                        hintText: AppHelper.translate('write_your_article_here'),
                      ),
                      const SizedBox(height: kSpacing * 2),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
