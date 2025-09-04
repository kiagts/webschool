import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/models/learning_center/learning_center_feed_post_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:url_launcher/url_launcher.dart';

import '../components/post_item.dart';
import '../controllers/learning_center_detail_controller.dart';

// Define class at the top level
abstract class ListItem {}

class PostItem implements ListItem {
  final LearningCenterFeedPost post;
  PostItem(this.post);
}

class LearningCenterDetailScreen extends StatefulWidget {
  final String learningCenterId;
  const LearningCenterDetailScreen({super.key, required this.learningCenterId});

  @override
  State<LearningCenterDetailScreen> createState() => _LearningCenterDetailScreenState();
}

class _LearningCenterDetailScreenState extends State<LearningCenterDetailScreen> {
  LearningCenterDetailController get _controller => Get.put(LearningCenterDetailController(), tag: widget.learningCenterId);
  GlobalController globalController = Get.find<GlobalController>();
  final GlobalKey _inputKey = GlobalKey();
  final ItemScrollController _itemScrollController = ItemScrollController();
  bool _hasScrolledToBottom = false;

  toggleNavbar(bool hide) {
    globalController.hideBottomNavbar.value = hide;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      toggleNavbar(true);
    });

    _controller.setLearningCenterId(widget.learningCenterId);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      toggleNavbar(false);
    });
    Get.delete<LearningCenterDetailController>(tag: widget.learningCenterId);
    super.dispose();
  }

  void _scrollToInput() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_inputKey.currentContext != null) {
        final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;
        debugPrint('Scrolling to input: keyboardHeight=$keyboardHeight');
        Scrollable.ensureVisible(_inputKey.currentContext!, alignment: 0.0, duration: const Duration(milliseconds: 500), curve: Curves.easeInOut);
      }
    });
  }

  void _scrollToPost(String postId) {
    final items = _buildListItems(_controller.posts);
    final index = items.indexWhere((item) => item is PostItem && item.post.id == postId);
    if (index == -1) return;
    debugPrint('Scrolling to postId: $postId, original index: $index');
    _itemScrollController.scrollTo(index: index, duration: const Duration(milliseconds: 500), curve: Curves.easeInOut, alignment: 0.5);
  }

  void _scrollToBottom() {
    final items = _buildListItems(_controller.posts);
    if (items.isEmpty) return;
    debugPrint('Scrolling to bottom, itemCount: ${items.length}');
    _itemScrollController.scrollTo(index: 0, duration: const Duration(milliseconds: 100), curve: Curves.easeInOut);
  }

  Future<void> _showDeleteConfirmationDialog(BuildContext context, String postId) async {
    return AppDialog.show(
      context: context,
      title: tr('confirm_delete'),
      content: tr('are_you_sure'),
      confirmText: tr('delete'),
      cancelText: tr('cancel'),
      onConfirm: () async {
        await Get.find<FirestoreReferences>().learningCentersRef.doc(_controller.learningCenterId).collection('posts').doc(postId).delete();
      },
    );
  }

  void _showFilterModal() {
    SideSheet.right(
      context: context,
      useRootNavigator: false,
      sheetColor: Theme.of(context).cardColor,
      width: ResponsiveBuilder.isDesktop(context) ? 260 : MediaQuery.of(context).size.width * 0.8,
      body: (BuildContext modalContext) => Container(
        padding: EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppHelper.translate('filter').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w600)),
            SizedBox(height: 16),
            ListTile(
              leading: Icon(EvaIcons.funnelOutline),
              title: Text(AppHelper.translate('all').toTitleCase()),
              onTap: () {
                _controller.setFilter('all');
                Navigator.pop(modalContext);
              },
            ),
            ListTile(
              leading: Icon(EvaIcons.bulbOutline),
              title: Text(AppHelper.translate('quizzes').toTitleCase()),
              onTap: () {
                _controller.setFilter('quiz');
                Navigator.pop(modalContext);
              },
            ),
            ListTile(
              leading: Icon(EvaIcons.bookOutline),
              title: Text(AppHelper.translate('lessons').toTitleCase()),
              onTap: () {
                _controller.setFilter('material');
                Navigator.pop(modalContext);
              },
            ),
            ListTile(
              leading: Icon(EvaIcons.messageCircleOutline),
              title: Text(AppHelper.translate('feed').toTitleCase()),
              onTap: () {
                _controller.setFilter('message');
                Navigator.pop(modalContext);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _postContent({bool isParent = false, required LearningCenterFeedPost post}) {
    return (post.type == 'message' || post.type == 'comment')
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: post.content?.map((content) => CustomContentWidget(data: content, fontSize: 14, imageHeight: 100)).toList() ?? [],
          )
        : (post.type == 'quiz')
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(post.contentData!.title, style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.bold, fontSize: 16)),
              if (post.contentData!.startDate != null && post.contentData!.dueDate != null) ...[
                Text('${tr('start_at')}: ${DateFormat('dd/MM/yyyy HH:mm a').format(post.contentData!.startDate!.toDate())}', style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                Text('${tr('end_at')}: ${DateFormat('dd/MM/yyyy HH:mm a').format(post.contentData!.dueDate!.toDate())}', style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              ],
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: ElevatedButton(
                  onPressed: () {
                    // Navigate to quiz page
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary, foregroundColor: Colors.white),
                  child: Text(_controller.isTutor || _controller.userRole == 'admin' ? tr('manage_quiz').toTitleCase() : tr('take_quiz').toTitleCase()),
                ),
              ),
            ],
          )
        : (post.type == 'material')
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(post.contentData!.title, style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.bold, fontSize: 16)),
              Text('${tr('type')}: ${post.contentData!.contentType?.toUpperCase() ?? 'UNKNOWN'}', style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              ElevatedButton(
                onPressed: () async {
                  if (post.contentData!.url != null && await canLaunchUrl(Uri.parse(post.contentData!.url!))) {
                    await launchUrl(Uri.parse(post.contentData!.url!), mode: LaunchMode.externalApplication);
                  } else if (context.mounted) {
                    AppSnackbar.error(context, tr('failed_to_open_material'));
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary, foregroundColor: Colors.white),
                child: Text(tr('view').toTitleCase()),
              ),
            ],
          )
        : SizedBox();
  }

  List<ListItem> _buildListItems(List<LearningCenterFeedPost> posts) {
    // Implementation of _buildListItems (omitted for brevity, assumed unchanged)
    return posts.map((post) => PostItem(post)).toList();
  }

  Widget _buildFeed() {
    // Implementation of _buildFeed (omitted for brevity, assumed unchanged)
    return ScrollablePositionedList.builder(
      itemScrollController: _itemScrollController,
      reverse: true,
      itemCount: _buildListItems(_controller.posts).length,
      itemBuilder: (context, index) {
        final item = _buildListItems(_controller.posts)[index];
        if (item is PostItem) {
          return PostItemWidget(
            post: item.post,
            controller: _controller,
            scrollToInput: _scrollToInput,
            scrollToPost: _scrollToPost,
            showDeleteConfirmationDialog: _showDeleteConfirmationDialog,
            postContent: _postContent,
          );
        }
        return SizedBox.shrink();
      },
    );
  }

  Widget _buildInputArea() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? 10 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            LearningCenterFeedPost? post = _controller.posts.firstWhereOrNull((e) => e.id == _controller.replyTo.value);
            UserModel? author = _controller.authors.firstWhereOrNull((e) => e.id == post?.senderId);
            return _controller.replyTo.value != null
                ? Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (post != null)
                          Container(
                            padding: EdgeInsets.all(10),
                            constraints: BoxConstraints(maxHeight: 100),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              color: Theme.of(context).cardColor,
                              boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.primary, offset: Offset(-3, 0), spreadRadius: 0)],
                              border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), width: 0.2),
                            ),
                            child: ListView(
                              shrinkWrap: true,
                              physics: NeverScrollableScrollPhysics(),
                              children: [_postContent(post: post)],
                            ),
                          ),
                        SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              '${tr('replying_to')} ${author?.name ?? ''}',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8), fontSize: 13),
                            ),
                            SizedBox(width: 8),
                            TextButton(
                              onPressed: () => _controller.replyTo.value = null,
                              child: Text(
                                tr('cancel'),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.primary, fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : SizedBox();
          }),
          CustomTextArea(
            key: _inputKey,
            contents: _controller.contents,
            isEditing: _controller.isEditing,
            onSaveContent: (content) async {
              debugPrint('Content saved: $content');
            },
            submit: () => _controller.submitPost(context, parentId: _controller.replyTo.value),
            hintText: AppHelper.translate('type_your_message_here'),
          ),
        ],
      ),
    );
  }

  void _showMaterialForm() {
    AppModal.show(
      context: context,
      alignment: Alignment.bottomCenter,
      builder: (modalContext) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('add_material'), style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.bold, fontSize: 18)),
              SizedBox(height: 16),
              FormBuilderTextField(
                name: 'material_title',
                controller: _controller.materialTitleController,
                decoration: InputDecoration(
                  hintText: tr('material_title'),
                  border: OutlineInputBorder(),
                  labelText: tr('material_title'),
                ),
              ),
              SizedBox(height: 16),
              FormBuilderTextField(
                name: 'material_url',
                controller: _controller.materialUrlController,
                decoration: InputDecoration(
                  hintText: tr('material_url'),
                  border: OutlineInputBorder(),
                  labelText: tr('material_url'),
                ),
              ),
              SizedBox(height: 16),
              Text(tr('or_upload_file'), style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14)),
              SizedBox(height: 8),
              DynamicButton(
                onTap: () async {
                  final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
                  if (result != null && context.mounted) {
                    await _controller.addMaterial(context, file: result.files.first).then((_) => Navigator.pop(modalContext));
                  }
                },
                builder: (isHovered) => Text(
                  tr('upload_pdf').toTitleCase(),
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
                ),
                backgroundColor: Theme.of(context).colorScheme.primary,
                hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
              ),
              SizedBox(height: 16),
              DynamicButton(
                onTap: () => _controller.addMaterial(context, url: _controller.materialUrlController.text).then((_) => Navigator.pop(modalContext)),
                builder: (isHovered) => Text(
                  tr('add_link').toTitleCase(),
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
                ),
                backgroundColor: Theme.of(context).colorScheme.primary,
                hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
              ),
              SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _showSettingsPage() {
    // Navigate to settings page
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          leading: ResponsiveBuilder.isDesktop(context)
              ? null
              : IconButton(
                  onPressed: () => context.go(AppUrl.community),
                  icon: const Icon(EvaIcons.arrowBackOutline),
                ),
          leadingWidth: 40,
          title: Row(
            children: [
              ((_controller.learningCenter.value?.image ?? '') != '')
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: ImageWidget(borderRadius: 5, width: 35, height: 35, imageUrl: _controller.learningCenter.value!.image!),
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: Image.asset('assets/images/raster/learning_center.png', width: 35, height: 35),
                      ),
                    ),
              SizedBox(width: 10),
              Text(_controller.learningCenter.value?.name ?? tr('learning_center'), style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w600, fontSize: 15)),
            ],
          ),
          centerTitle: false,
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: MenuAnchor(
                style: MenuStyle(
                  shape: WidgetStateProperty.all(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(kBorderRadius),
                      side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), width: 1),
                    ),
                  ),
                  padding: WidgetStateProperty.all(EdgeInsets.all(kSpacing)),
                  elevation: WidgetStateProperty.all(0),
                  backgroundColor: WidgetStateProperty.all(
                    Theme.of(context).cardColor,
                  ),
                ),
                menuChildren: [
                  MenuItemButton(
                    onPressed: _controller.refreshFeed,
                    child: Row(
                      children: [Icon(EvaIcons.refreshOutline, size: 18), SizedBox(width: 8), Text(AppHelper.translate('refresh').toTitleCase())],
                    ),
                  ),
                  MenuItemButton(
                    onPressed: _showFilterModal,
                    child: Row(
                      children: [Icon(EvaIcons.funnelOutline, size: 18), SizedBox(width: 8), Text(AppHelper.translate('filter').toTitleCase())],
                    ),
                  ),
                  if (_controller.isTutor || _controller.userRole == 'admin')
                    MenuItemButton(
                      onPressed: () {
                        // Navigate to quiz creation page
                      },
                      child: Row(
                        children: [Icon(EvaIcons.bulbOutline, size: 18), SizedBox(width: 8), Text(AppHelper.translate('attach_quiz').toTitleCase())],
                      ),
                    ),
                  if (_controller.isTutor || _controller.userRole == 'admin')
                    MenuItemButton(
                      onPressed: _showMaterialForm,
                      child: Row(
                        children: [Icon(EvaIcons.bookOpenOutline, size: 18), SizedBox(width: 8), Text(AppHelper.translate('attach_material').toTitleCase())],
                      ),
                    ),
                  if (_controller.isTutor || _controller.userRole == 'admin')
                    MenuItemButton(
                      onPressed: _showSettingsPage,
                      child: Row(
                        children: [Icon(EvaIcons.settingsOutline, size: 18), SizedBox(width: 8), Text(AppHelper.translate('setting').toTitleCase())],
                      ),
                    ),
                ],
                builder: (context, controller, child) {
                  return IconButton(onPressed: () => controller.isOpen ? controller.close() : controller.open(), icon: Icon(EvaIcons.moreVertical, size: 20));
                },
              ),
            ),
          ],
        ),
        body: Obx(
          () => _controller.isLoading.value
              ? LoadingAnimationWidget()
              : _controller.learningCenter.value == null
              ? Center(
                  child: Text(tr('learning_center_not_found'), style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                )
              : Column(
                  children: [
                    Expanded(child: _buildFeed()),
                    _buildInputArea(),
                  ],
                ),
        ),
      ),
    );
  }
}
