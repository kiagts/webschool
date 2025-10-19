import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/learning_center/learning_center_feed_post_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_pop_up_menu.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/learning_center_detail_controller.dart';

class PostItemWidget extends StatefulWidget {
  final LearningCenterFeedPost post;
  final LearningCenterDetailController controller;
  final VoidCallback scrollToInput;
  final Function(String) scrollToPost;
  final Future<void> Function(BuildContext, String) showDeleteConfirmationDialog;
  final Widget Function({bool isParent, required LearningCenterFeedPost post}) postContent;

  const PostItemWidget({super.key, required this.post, required this.controller, required this.scrollToInput, required this.scrollToPost, required this.showDeleteConfirmationDialog, required this.postContent});

  @override
  _PostItemWidgetState createState() => _PostItemWidgetState();
}

class _PostItemWidgetState extends State<PostItemWidget> {
  final CustomPopupMenuController _menuController = CustomPopupMenuController();
  bool _isHovered = false;

  @override
  void dispose() {
    _menuController.dispose();
    super.dispose();
  }

  bool get isHoveredOrPressed => _isHovered || widget.controller.activePostId.value == widget.post.id;

  Widget _buildMenu() {
    return Container(
      width: 150,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [BoxShadow(color: Theme.of(context).canvasColor, spreadRadius: 2, blurRadius: 5, offset: Offset(0, 3))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: Icon(Remix.reply_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
            title: Text(AppHelper.translate('reply'), style: Theme.of(context).textTheme.bodyMedium),
            onTap: () {
              debugPrint('Reply pressed for post: ${widget.post.id}');
              widget.controller.replyTo.value = widget.post.id;
              widget.scrollToInput();
              _menuController.hideMenu();
              widget.controller.setActivePost(null);
            },
          ),
          if (widget.controller.isTutor || widget.post.senderId == widget.controller.userId)
            ListTile(
              leading: Icon(Remix.edit_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
              title: Text(AppHelper.translate('edit'), style: Theme.of(context).textTheme.bodyMedium),
              onTap: () {
                debugPrint('Edit pressed for post: ${widget.post.id}');
                widget.controller.handleEditPost(widget.post);
                widget.scrollToInput();
                _menuController.hideMenu();
                widget.controller.setActivePost(null);
              },
            ),
          if (widget.controller.isTutor || widget.post.senderId == widget.controller.userId)
            ListTile(
              leading: Icon(Remix.delete_bin_line, color: Colors.red),
              title: Text(AppHelper.translate('delete'), style: Theme.of(context).textTheme.bodyMedium),
              onTap: () {
                debugPrint('Delete pressed for post: ${widget.post.id}');
                widget.showDeleteConfirmationDialog(context, widget.post.id!);
                _menuController.hideMenu();
                widget.controller.setActivePost(null);
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) {
        if (!_menuController.menuIsShowing) {
          setState(() => _isHovered = false);
        }
      },
      child: GestureDetector(
        onTap: () {
          if (widget.controller.activePostId.value == widget.post.id) {
            widget.controller.setActivePost(null);
          } else {
            widget.controller.setActivePost(widget.post.id);
          }
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Obx(() {
              final user = widget.controller.getUser(widget.post.senderId);
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: isHoveredOrPressed ? Theme.of(context).colorScheme.onSurface.withOpacity(0.05) : Theme.of(context).cardColor, borderRadius: BorderRadius.circular(8)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ImageWidget(
                      imageUrl: user?.image,
                      width: 40,
                      height: 40,
                      borderRadius: 20,
                      bgColor: AppHelper.getBgImageColor(user?.id),
                      initial: AppHelper.getInitials(user?.name ?? ''),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RichText(
                            text: TextSpan(
                              text: user?.name ?? '',
                              style: Theme.of(context).textTheme.bodyMedium,
                              children: [
                                WidgetSpan(child: SizedBox(width: 10)),
                                TextSpan(
                                  text: DateFormat('dd/MM/yyyy HH:mm a').format(widget.post.timestamp.toDate()),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                ),
                              ],
                            ),
                          ),
                          if (widget.post.parentId != null)
                            Obx(() {
                              final parentPost = widget.controller.getParentPost(widget.post.parentId!);
                              final parentUser = widget.controller.getUser(parentPost?.senderId ?? '');
                              return GestureDetector(
                                onTap: () => widget.scrollToPost(widget.post.parentId!),
                                child: Container(
                                  margin: EdgeInsets.symmetric(vertical: 8),
                                  padding: EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(5),
                                    color: Theme.of(context).cardColor,
                                    boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), offset: Offset(-3, 0), spreadRadius: 0)],
                                    border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), width: 0.2),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(parentUser?.name ?? 'Unknown', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                                      SizedBox(height: 8),
                                      if (parentPost != null) widget.postContent(post: parentPost),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          widget.postContent(post: widget.post),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
            Obx(
              () => widget.controller.activePostId.value == widget.post.id || _isHovered
                  ? Positioned(
                      right: 10,
                      top: -10,
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor,
                          border: Border.all(color: Theme.of(context).canvasColor, width: 0.6),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [BoxShadow(offset: Offset(0, 0), color: Theme.of(context).canvasColor, blurRadius: 5)],
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: Icon(Remix.reply_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              onPressed: () {
                                debugPrint('Reply pressed for post: ${widget.post.id}');
                                widget.controller.replyTo.value = widget.post.id;
                                widget.scrollToInput();
                                _menuController.hideMenu();
                                widget.controller.setActivePost(null);
                              },
                              tooltip: AppHelper.translate('reply'),
                            ),
                            CustomPopupMenu(
                              controller: _menuController,
                              pressType: PressType.singleClick,
                              showArrow: true,
                              menuBuilder: _buildMenu,
                              child: IconButton(
                                icon: Icon(Remix.more_2_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                onPressed: () {
                                  _menuController.showMenu();
                                },
                                tooltip: AppHelper.translate('more'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
