import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/global_controller.dart';
import 'package:skulhub/features/backend/learning_center/views/learning_center_settings_screen.dart';
import 'package:skulhub/features/backend/learning_center/views/lesson_material_form.dart';
import 'package:skulhub/features/backend/learning_center/views/post_quiz_detail_screen.dart';
import 'package:skulhub/features/backend/learning_center/views/quiz_creation_screen.dart';
import 'package:skulhub/models/learning_center/learning_center_feed_post_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:url_launcher/url_launcher.dart';

import '../components/post_item.dart';
import '../controllers/learning_center_detail_controller.dart';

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
  LearningCenterDetailController get _controller => Get.put(LearningCenterDetailController(learningCenterId: widget.learningCenterId), tag: widget.learningCenterId);
  GlobalController globalController = Get.find<GlobalController>();
  final GlobalKey _inputKey = GlobalKey();
  final ItemScrollController _itemScrollController = ItemScrollController();

  toggleNavbar(bool hide) {
    globalController.hideBottomNavbar.value = hide;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      toggleNavbar(true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      toggleNavbar(false);
      Get.delete<LearningCenterDetailController>(tag: widget.learningCenterId);
    });
    super.dispose();
  }

  void _scrollToInput() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_inputKey.currentContext != null) {
        Scrollable.ensureVisible(_inputKey.currentContext!, alignment: 0.0, duration: const Duration(milliseconds: 500), curve: Curves.easeInOut);
      }
    });
  }

  void _scrollToPost(String postId) {
    final items = _buildListItems(_controller.posts);
    final index = items.indexWhere((item) => item is PostItem && item.post.id == postId);
    if (index == -1) return;
    _itemScrollController.scrollTo(index: index, duration: const Duration(milliseconds: 500), curve: Curves.easeInOut, alignment: 0.5);
  }

  Future<void> _showDeleteConfirmationDialog(BuildContext context, String postId) async {
    return AppDialog.show(
      context: context,
      title: AppHelper.translate('confirm_delete'),
      content: AppHelper.translate('are_you_sure'),
      confirmText: AppHelper.translate('delete'),
      cancelText: AppHelper.translate('cancel'),
      onConfirm: () async {
        await Get.find<FirestoreReferences>().learningCentersRef.doc(_controller.learningCenterId).collection('posts').doc(postId).delete();
      },
    );
  }

  // MODERN BOTTOM SHEET FILTER DENGAN WARNA-WARNI
  void _showFilterModal() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) => Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: theme.shadowColor.withOpacity(0.1),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  AppHelper.translate('filter').toTitleCase(),
                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 16),

              // KUNCI PERUBAHAN: Menambahkan warna spesifik pada setiap opsi
              _buildFilterOption(modalContext, 'all', AppHelper.translate('all'), EvaIcons.funnelOutline, Colors.blueAccent),
              _buildFilterOption(modalContext, 'quiz', AppHelper.translate('quizzes'), EvaIcons.bulbOutline, Colors.orangeAccent),
              _buildFilterOption(modalContext, 'material', AppHelper.translate('lessons'), EvaIcons.bookOutline, Colors.teal),
              _buildFilterOption(modalContext, 'message', AppHelper.translate('feed'), EvaIcons.messageCircleOutline, const Color(0xFFE56A63)),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // WIDGET ITEM UNTUK FILTER BOTTOM SHEET (Penerima Warna)
  Widget _buildFilterOption(BuildContext modalContext, String filterValue, String title, IconData icon, Color iconColor) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: () {
        _controller.setFilter(filterValue);
        Navigator.pop(modalContext);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.12), // Background warna transparan mengikuti icon
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: iconColor), // Warna icon
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title.toTitleCase(),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
            Icon(EvaIcons.arrowIosForwardOutline, size: 18, color: theme.disabledColor.withOpacity(0.5)),
          ],
        ),
      ),
    );
  }

  Widget _postContent({bool isParent = false, required LearningCenterFeedPost post}) {
    return (post.type == 'message' || post.type == 'comment')
        ? Column(
            spacing: kSpacing,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: post.content?.map((content) => CustomContentWidget(data: content, fontSize: 13, imageHeight: 100)).toList() ?? [],
          )
        : (post.type == 'quiz')
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(post.contentData!.title, style: Theme.of(context).textTheme.bodySmall!.copyWith(fontWeight: FontWeight.w600, fontSize: 13)),
              if (post.contentData!.startDate != null && post.contentData!.dueDate != null) ...[
                Text('${AppHelper.translate('start_at')}: ${DateFormat('dd/MM/yyyy HH:mm a').format(post.contentData!.startDate!.toDate())}', style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                Text('${AppHelper.translate('end_at')}: ${DateFormat('dd/MM/yyyy HH:mm a').format(post.contentData!.dueDate!.toDate())}', style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              ],
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: ElevatedButton(
                  onPressed: () => AppRoutes.pushGlobalScreen(
                    child: PostQuizDetailScreen(post: post, isTutor: _controller.isTutor || _controller.userRole == 'admin', controller: _controller),
                  ),
                  style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary, foregroundColor: Colors.white),
                  child: Text(_controller.isTutor || _controller.userRole == 'admin' ? AppHelper.translate('manage_quiz').toTitleCase() : AppHelper.translate('take_quiz').toTitleCase()),
                ),
              ),
            ],
          )
        : (post.type == 'material')
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(post.contentData!.title, style: Theme.of(context).textTheme.bodySmall!.copyWith(fontWeight: FontWeight.bold, fontSize: 16)),
              Text('${AppHelper.translate('type')}: ${post.contentData!.contentType?.toUpperCase() ?? 'UNKNOWN'}', style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              ElevatedButton(
                onPressed: () async {
                  if (post.contentData!.url != null && await canLaunchUrl(Uri.parse(post.contentData!.url!))) {
                    await launchUrl(Uri.parse(post.contentData!.url!), mode: LaunchMode.externalApplication);
                  } else if (context.mounted) {
                    AppSnackbar.error(context, AppHelper.translate('failed_to_open_material'));
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary, foregroundColor: Colors.white),
                child: Text(AppHelper.translate('view').toTitleCase()),
              ),
            ],
          )
        : const SizedBox();
  }

  List<ListItem> _buildListItems(List<LearningCenterFeedPost> posts) {
    return posts.map((post) => PostItem(post)).toList();
  }

  String _getDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final postDate = DateTime(date.year, date.month, date.day);

    if (postDate == today) {
      return AppHelper.translate('today').toTitleCase();
    } else if (postDate == yesterday) {
      return AppHelper.translate('yesterday').toTitleCase();
    } else {
      return DateFormat('dd/MM/yyyy').format(date);
    }
  }

  Widget _buildFeed() {
    return ScrollablePositionedList.builder(
      itemScrollController: _itemScrollController,
      reverse: true,
      padding: const EdgeInsets.only(top: 16, bottom: 24),
      itemCount: _buildListItems(_controller.posts).length,
      itemBuilder: (context, index) {
        final items = _buildListItems(_controller.posts);
        final item = items[index];
        bool showDateSeparator = false;

        if (index == items.length - 1) {
          showDateSeparator = true;
        } else if (item is PostItem && items[index + 1] is PostItem) {
          final currentDate = item.post.timestamp.toDate();
          final previousDate = (items[index + 1] as PostItem).post.timestamp.toDate();

          if (currentDate.day != previousDate.day || currentDate.month != previousDate.month || currentDate.year != previousDate.year) {
            showDateSeparator = true;
          }
        }

        if (item is PostItem) {
          final postWidget = PostItemWidget(
            post: item.post,
            controller: _controller,
            scrollToInput: _scrollToInput,
            scrollToPost: _scrollToPost,
            showDeleteConfirmationDialog: _showDeleteConfirmationDialog,
            postContent: _postContent,
          );

          if (showDateSeparator) {
            return Column(
              children: [
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
                  ),
                  child: Text(
                    _getDateLabel(item.post.timestamp.toDate()),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                  ),
                ),
                postWidget,
              ],
            );
          }

          return postWidget;
        }
        return const SizedBox.shrink();
      },
    );
  }

  Widget _buildInputArea() {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(top: BorderSide(color: theme.dividerColor.withOpacity(0.06), width: 1.5)),
      ),
      child: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Obx(() {
              LearningCenterFeedPost? post = _controller.posts.firstWhereOrNull((e) => e.id == _controller.replyTo.value);
              UserModel? author = _controller.authors.firstWhereOrNull((e) => e.id == post?.senderId);
              final String authorFirstName = author?.name?.split(' ').first ?? 'Unknown';

              return _controller.replyTo.value != null
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                            border: Border(
                              left: BorderSide(color: theme.primaryColor, width: 4),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${AppHelper.translate('replying_to')} $authorFirstName',
                                    style: theme.textTheme.bodySmall?.copyWith(color: theme.primaryColor, fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                  InkWell(
                                    onTap: () => _controller.replyTo.value = null,
                                    borderRadius: BorderRadius.circular(20),
                                    child: Icon(EvaIcons.closeCircle, size: 16, color: theme.disabledColor),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              if (post != null)
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxHeight: 45),
                                  child: ClipRect(
                                    child: SingleChildScrollView(
                                      physics: const NeverScrollableScrollPhysics(),
                                      child: IgnorePointer(
                                        child: Opacity(
                                          opacity: 0.7,
                                          child: _postContent(post: post),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : const SizedBox();
            }),
            Padding(
              padding: const EdgeInsets.only(top: 8.0, bottom: 4.0),
              child: CustomTextArea(
                key: _inputKey,
                contents: _controller.contents,
                isEditing: _controller.isEditing,
                borderRadius: 0,
                maxHeight: MediaQuery.of(context).size.height * 0.7,
                onSaveContent: (content) async {
                  debugPrint('Content saved: $content');
                },
                submit: () => _controller.submitPost(context, parentId: _controller.replyTo.value),
                hintText: AppHelper.translate('type_your_message_here'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMaterialForm() {
    AppModal.show(
      context: context,
      alignment: Alignment.bottomCenter,
      useRootNavigator: false,
      builder: (modalContext) => LessonMaterialForm(controller: _controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBuilder.isMobile(context);
    final theme = Theme.of(context);

    return Obx(() {
      Widget content = Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: isMobile ? theme.scaffoldBackgroundColor : Colors.transparent,
        appBar: AppBar(
          primary: isMobile,
          automaticallyImplyLeading: false,
          elevation: 0,
          toolbarHeight: 65,
          backgroundColor: theme.cardColor,
          titleSpacing: isMobile ? 8 : 24,
          shape: Border(
            bottom: BorderSide(
              color: theme.dividerColor.withOpacity(0.06),
              width: 1.5,
            ),
          ),
          leading: isMobile
              ? IconButton(
                  onPressed: () => context.pop(),
                  icon: const Icon(EvaIcons.arrowBackOutline),
                  splashRadius: 24,
                )
              : null,
          title: Row(
            children: [
              ((_controller.learningCenter.value?.image ?? '') != '')
                  ? Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: ImageWidget(borderRadius: 10, width: 40, height: 40, imageUrl: _controller.learningCenter.value!.image!),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset('assets/images/raster/learning_center.png', width: 40, height: 40),
                      ),
                    ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _controller.learningCenter.value?.name ?? AppHelper.translate('learning_center'),
                      style: theme.textTheme.bodySmall!.copyWith(fontWeight: FontWeight.bold, fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (_controller.learningCenter.value?.visibility != null)
                      Text(
                        _controller.learningCenter.value!.visibility!.toTitleCase(),
                        style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w500),
                      ),
                  ],
                ),
              ),
            ],
          ),
          centerTitle: false,
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: MenuAnchor(
                style: MenuStyle(
                  shape: WidgetStateProperty.all(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: theme.dividerColor.withOpacity(0.06), width: 1),
                    ),
                  ),
                  padding: WidgetStateProperty.all(const EdgeInsets.all(kSpacing)),
                  elevation: WidgetStateProperty.all(4),
                  shadowColor: WidgetStateProperty.all(theme.shadowColor.withOpacity(0.05)),
                  backgroundColor: WidgetStateProperty.all(theme.cardColor),
                ),
                menuChildren: [
                  MenuItemButton(
                    onPressed: _controller.refreshFeed,
                    child: Row(
                      children: [const Icon(EvaIcons.refreshOutline, size: 18), const SizedBox(width: 10), Text(AppHelper.translate('refresh').toTitleCase())],
                    ),
                  ),
                  MenuItemButton(
                    onPressed: _showFilterModal,
                    child: Row(
                      children: [const Icon(EvaIcons.funnelOutline, size: 18), const SizedBox(width: 10), Text(AppHelper.translate('filter').toTitleCase())],
                    ),
                  ),
                  if (_controller.isTutor || _controller.userRole == 'admin')
                    MenuItemButton(
                      onPressed: () => AppRoutes.pushGlobalScreen(child: QuizCreationScreen(controller: _controller)),
                      child: Row(
                        children: [const Icon(EvaIcons.bulbOutline, size: 18), const SizedBox(width: 10), Text(AppHelper.translate('attach_quiz').toTitleCase())],
                      ),
                    ),
                  if (_controller.isTutor || _controller.userRole == 'admin')
                    MenuItemButton(
                      onPressed: _showMaterialForm,
                      child: Row(
                        children: [const Icon(EvaIcons.bookOpenOutline, size: 18), const SizedBox(width: 10), Text(AppHelper.translate('attach_material').toTitleCase())],
                      ),
                    ),
                  if (_controller.isTutor || _controller.userRole == 'admin')
                    MenuItemButton(
                      onPressed: _controller.learningCenter.value == null ? null : () => AppRoutes.pushGlobalScreen(child: LearningCenterSettingsScreen(learningCenter: _controller.learningCenter.value!)),
                      child: Row(
                        children: [const Icon(EvaIcons.settingsOutline, size: 18), const SizedBox(width: 10), Text(AppHelper.translate('setting').toTitleCase())],
                      ),
                    ),
                ],
                builder: (context, controller, child) {
                  return IconButton(
                    onPressed: () => controller.isOpen ? controller.close() : controller.open(),
                    icon: const Icon(EvaIcons.moreVertical, size: 20),
                    splashRadius: 20,
                  );
                },
              ),
            ),
          ],
        ),
        body: _controller.isLoading.value
            ? const LoadingAnimationWidget()
            : _controller.learningCenter.value == null
            ? Center(
                child: Text(AppHelper.translate('learning_center_not_found'), style: theme.textTheme.bodySmall!.copyWith(fontSize: 16, color: theme.colorScheme.onSurface.withOpacity(0.5))),
              )
            : Column(
                children: [
                  Expanded(child: _buildFeed()),
                  _buildInputArea(),
                ],
              ),
      );

      return MediaQuery.removePadding(
        context: context,
        removeTop: !isMobile,
        child: content,
      );
    });
  }
}
