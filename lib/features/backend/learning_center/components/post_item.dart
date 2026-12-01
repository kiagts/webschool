import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/learning_center/learning_center_feed_post_model.dart';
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
  State<PostItemWidget> createState() => _PostItemWidgetState();
}

class _PostItemWidgetState extends State<PostItemWidget> {
  bool _isHovered = false;

  bool get isHoveredOrPressed => _isHovered || widget.controller.activePostId.value == widget.post.id;
  bool get isMe => widget.controller.userId == widget.post.senderId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: () {
          if (widget.controller.activePostId.value == widget.post.id) {
            widget.controller.setActivePost(null);
          } else {
            widget.controller.setActivePost(widget.post.id);
          }
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          color: isHoveredOrPressed ? theme.colorScheme.onSurface.withOpacity(0.02) : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Obx(() {
            final user = widget.controller.getUser(widget.post.senderId);
            final String firstName = user?.name?.split(' ').first ?? 'Unknown';

            return LayoutBuilder(
              builder: (context, constraints) {
                return Row(
                  mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (!isMe) ...[
                      ImageWidget(
                        imageUrl: user?.image,
                        width: 32,
                        height: 32,
                        borderRadius: 16,
                        bgColor: AppHelper.getBgImageColor(user?.id),
                        initial: AppHelper.getInitials(user?.name ?? ''),
                      ),
                      const SizedBox(width: 8),
                    ],

                    Flexible(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // 1. CHAT BUBBLE KONTEN
                          Container(
                            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.75),
                            padding: const EdgeInsets.only(left: 12, right: 12, top: 10, bottom: 6),
                            decoration: BoxDecoration(
                              color: isMe ? theme.primaryColor.withOpacity(0.12) : theme.cardColor,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft: isMe ? const Radius.circular(16) : const Radius.circular(4),
                                bottomRight: isMe ? const Radius.circular(4) : const Radius.circular(16),
                              ),
                              border: isMe ? null : Border.all(color: theme.dividerColor.withOpacity(0.05), width: 1),
                            ),
                            // MENGGUNAKAN IntrinsicWidth AGAR BUBBLE MENGECIL MENGIKUTI KONTEN
                            child: IntrinsicWidth(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch, // Bikin semua merapat
                                mainAxisSize: MainAxisSize.min, // Hug content secara vertikal
                                children: [
                                  if (!isMe)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(
                                        firstName,
                                        style: theme.textTheme.bodySmall?.copyWith(color: theme.primaryColor, fontWeight: FontWeight.bold, fontSize: 12),
                                        textAlign: TextAlign.left,
                                      ),
                                    ),

                                  // Parent Post (Reply Bubble)
                                  if (widget.post.parentId != null)
                                    Obx(() {
                                      final parentPost = widget.controller.getParentPost(widget.post.parentId!);
                                      final parentUser = widget.controller.getUser(parentPost?.senderId ?? '');
                                      final String parentFirstName = parentUser?.name?.split(' ').first ?? 'Unknown';

                                      return GestureDetector(
                                        onTap: () => widget.scrollToPost(widget.post.parentId!),
                                        child: Container(
                                          margin: const EdgeInsets.only(bottom: 6),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: Container(
                                              padding: const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color: theme.scaffoldBackgroundColor.withOpacity(0.5),
                                                border: Border(
                                                  left: BorderSide(color: isMe ? theme.primaryColor : const Color(0xFFE56A63), width: 4),
                                                ),
                                              ),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    isMe && parentPost?.senderId == widget.controller.userId ? AppHelper.translate('you') : parentFirstName,
                                                    style: theme.textTheme.bodySmall?.copyWith(color: isMe ? theme.primaryColor : const Color(0xFFE56A63), fontWeight: FontWeight.w600, fontSize: 11),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    textAlign: TextAlign.left,
                                                  ),
                                                  const SizedBox(height: 4),
                                                  if (parentPost != null)
                                                    ConstrainedBox(
                                                      constraints: const BoxConstraints(maxHeight: 45),
                                                      child: ClipRect(
                                                        child: SingleChildScrollView(
                                                          physics: const NeverScrollableScrollPhysics(),
                                                          child: IgnorePointer(
                                                            child: Opacity(opacity: 0.8, child: widget.postContent(post: parentPost)),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }),

                                  // Post Content (Rich Text / Material / Quiz)
                                  widget.postContent(post: widget.post),

                                  const SizedBox(height: 2),
                                  // MENGGANTI WIDGET ALIGN DENGAN TEXTALIGN AGAR TIDAK MEMAKSA LEBAR MAKSIMAL
                                  Text(
                                    DateFormat('hh:mm a').format(widget.post.timestamp.toDate()),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontSize: 10,
                                      color: theme.disabledColor,
                                    ),
                                    textAlign: TextAlign.right, // Mengarahkan jam ke kanan tanpa merusak constraints
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // 2. FLOATING ACTION BUTTON (Presisi dengan PopupMenuButton Asli)
                          if (widget.controller.activePostId.value == widget.post.id || _isHovered)
                            Positioned(
                              left: isMe ? -12 : null,
                              right: isMe ? null : -12,
                              top: -12,
                              child: Container(
                                height: 34,
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                decoration: BoxDecoration(
                                  color: theme.cardColor,
                                  border: Border.all(color: theme.dividerColor.withOpacity(0.08), width: 1),
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [BoxShadow(offset: const Offset(0, 4), color: theme.shadowColor.withOpacity(0.08), blurRadius: 10)],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: Icon(Remix.reply_line, size: 16, color: theme.colorScheme.onSurface.withOpacity(0.6)),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 32),
                                      splashRadius: 16,
                                      onPressed: () {
                                        widget.controller.replyTo.value = widget.post.id;
                                        widget.scrollToInput();
                                        widget.controller.setActivePost(null);
                                      },
                                      tooltip: AppHelper.translate('reply'),
                                    ),
                                    Container(width: 1, height: 14, color: theme.dividerColor.withOpacity(0.1)),
                                    PopupMenuButton<String>(
                                      tooltip: AppHelper.translate('more'),
                                      padding: EdgeInsets.zero,
                                      offset: const Offset(0, 36),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        side: BorderSide(color: theme.dividerColor.withOpacity(0.04), width: 1),
                                      ),
                                      color: theme.cardColor,
                                      elevation: 0,
                                      onOpened: () => widget.controller.setActivePost(widget.post.id),
                                      onCanceled: () => widget.controller.setActivePost(null),
                                      onSelected: (value) {
                                        if (value == 'reply') {
                                          widget.controller.replyTo.value = widget.post.id;
                                          widget.scrollToInput();
                                        } else if (value == 'edit') {
                                          widget.controller.handleEditPost(widget.post);
                                          widget.scrollToInput();
                                        } else if (value == 'delete') {
                                          widget.showDeleteConfirmationDialog(context, widget.post.id!);
                                        }
                                        widget.controller.setActivePost(null);
                                      },
                                      itemBuilder: (context) => [
                                        PopupMenuItem(
                                          value: 'reply',
                                          height: 42,
                                          child: Row(
                                            children: [
                                              Icon(Remix.reply_line, size: 18, color: theme.colorScheme.onSurface.withOpacity(0.7)),
                                              const SizedBox(width: 12),
                                              Text(AppHelper.translate('reply'), style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500)),
                                            ],
                                          ),
                                        ),
                                        if (widget.controller.isTutor || isMe)
                                          PopupMenuItem(
                                            value: 'edit',
                                            height: 42,
                                            child: Row(
                                              children: [
                                                Icon(Remix.edit_line, size: 18, color: theme.colorScheme.onSurface.withOpacity(0.7)),
                                                const SizedBox(width: 12),
                                                Text(AppHelper.translate('edit'), style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500)),
                                              ],
                                            ),
                                          ),
                                        if (widget.controller.isTutor || isMe)
                                          PopupMenuItem(
                                            value: 'delete',
                                            height: 42,
                                            child: Row(
                                              children: [
                                                const Icon(Remix.delete_bin_line, size: 18, color: Colors.redAccent),
                                                const SizedBox(width: 12),
                                                Text(
                                                  AppHelper.translate('delete'),
                                                  style: theme.textTheme.bodySmall?.copyWith(color: Colors.redAccent, fontWeight: FontWeight.w500),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                      child: Container(
                                        width: 32,
                                        height: 32,
                                        alignment: Alignment.center,
                                        child: Icon(Remix.more_2_line, size: 16, color: theme.colorScheme.onSurface.withOpacity(0.6)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          }),
        ),
      ),
    );
  }
}
