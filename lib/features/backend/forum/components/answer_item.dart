import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/comment_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/reply_controller.dart';
import 'package:skulhub/models/forum/forum_answer_model.dart';
import 'package:skulhub/models/forum/forum_comment_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
// ADDED: Import ResponsiveBuilder
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AnswerItem extends StatefulWidget {
  final ForumAnswerModel reply;
  final ReplyController replyController;
  final String userRole;
  final String postAuthorId;
  final bool isPostLocked;
  final VoidCallback onEdit;

  const AnswerItem({
    super.key,
    required this.reply,
    required this.replyController,
    required this.userRole,
    required this.postAuthorId,
    required this.isPostLocked,
    required this.onEdit,
  });

  @override
  _AnswerItemState createState() => _AnswerItemState();
}

class _AnswerItemState extends State<AnswerItem> {
  late final CommentController commentController;
  final user = Get.find<UserController>().userData;
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();
  final GlobalKey<FormBuilderState> _formKey = GlobalKey<FormBuilderState>();

  // Visual getters for consistency
  Color get primary => Theme.of(context).colorScheme.primary;
  Color get onSurface => Theme.of(context).colorScheme.onSurface;
  TextStyle get bodyStyle => Theme.of(context).textTheme.bodyMedium!;

  @override
  void initState() {
    super.initState();
    commentController = Get.put(CommentController(widget.reply.id!), tag: widget.reply.id);
    commentController.fetchComments(loadMore: false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<CommentController>(tag: widget.reply.id);
    });
    super.dispose();
  }

  // ... [Dialog Methods: showDeleteConfirmationDialog, showCommentDialog remain unchanged] ...
  void showDeleteConfirmationDialog(String commentId, int index) {
    AppDialog.show(
      context: context,
      title: AppHelper.translate('confirm_delete_comment').toSentenceCase(),
      content: AppHelper.translate('are_you_sure_delete_comment').toSentenceCase(),
      cancelText: AppHelper.translate('cancel').toSentenceCase(),
      confirmText: AppHelper.translate('yes').toSentenceCase(),
      onConfirm: () async {
        try {
          await commentController.deleteComment(commentId);
          _listKey.currentState?.removeItem(
            index,
            (context, animation) => _buildCommentItem(commentController.comments[index], index, animation),
            duration: const Duration(milliseconds: 300),
          );
          if (mounted) AppSnackbar.success(context, AppHelper.translate('comment_deleted'));
        } catch (e) {
          if (mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_delete_comment'));
        }
        if (mounted) Navigator.pop(context);
      },
    );
  }

  void showCommentDialog({String? existingComment, String? commentId}) {
    AppModal.show(
      context: context,
      builder: (modalContext) => Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20, offset: const Offset(0, 10))],
          ),
          constraints: const BoxConstraints(minWidth: 350, maxWidth: 500),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      existingComment == null ? 'Add Comment' : 'Edit Comment',
                      style: bodyStyle.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(modalContext).pop(),
                      icon: Icon(EvaIcons.close, color: onSurface.withOpacity(0.5)),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FormBuilder(
                  key: _formKey,
                  child: FormBuilderTextField(
                    name: 'comment',
                    initialValue: existingComment,
                    decoration: InputDecoration(
                      hintText: AppHelper.translate('enter_your_comment').toSentenceCase(),
                      hintStyle: bodyStyle.copyWith(color: onSurface.withOpacity(0.4)),
                      filled: true,
                      fillColor: Theme.of(context).scaffoldBackgroundColor,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.all(16),
                    ),
                    maxLines: 5,
                    style: bodyStyle.copyWith(fontSize: 14),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(foregroundColor: onSurface.withOpacity(0.6)),
                      child: Text(AppHelper.translate('cancel').toSentenceCase()),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: () async {
                        final formState = _formKey.currentState;
                        if (formState != null && formState.saveAndValidate()) {
                          try {
                            await commentController.submitComment(formState.value['comment'], commentId: commentId);
                            if (commentId == null) {
                              _listKey.currentState?.insertItem(0, duration: const Duration(milliseconds: 300));
                            }
                            if (mounted) AppSnackbar.success(context, commentId == null ? AppHelper.translate('comment_added').toSentenceCase() : AppHelper.translate('comment_updated').toSentenceCase());
                            if (mounted) Navigator.pop(context);
                          } catch (e) {
                            if (mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_submit_comment').toSentenceCase());
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
                      child: Text(AppHelper.translate('save').toSentenceCase()),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCommentItem(ForumCommentModel comment, int index, Animation<double> animation) {
    return Obx(() {
      final commentAuthor = commentController.getAuthorById(comment.authorId);
      final commentAuthorName = commentAuthor?.name ?? (commentController.isLoadingComments.value ? 'Loading...' : 'Unknown');

      return SizeTransition(
        sizeFactor: animation,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    commentAuthorName,
                    style: bodyStyle.copyWith(fontWeight: FontWeight.w700, fontSize: 12, color: primary),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 3,
                    height: 3,
                    decoration: BoxDecoration(color: onSurface.withOpacity(0.3), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    formatDate(comment.createdAt),
                    style: bodyStyle.copyWith(fontSize: 11, color: onSurface.withOpacity(0.4)),
                  ),
                  const Spacer(),
                  if (comment.authorId == user.value?.id) ...[
                    _iconAction(EvaIcons.editOutline, () => showCommentDialog(existingComment: comment.body, commentId: comment.id)),
                    const SizedBox(width: 8),
                    _iconAction(EvaIcons.trash2Outline, () => showDeleteConfirmationDialog(comment.id!, index), color: Colors.red.withOpacity(0.6)),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                comment.body,
                style: bodyStyle.copyWith(fontSize: 13, color: onSurface.withOpacity(0.8), height: 1.4),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _iconAction(IconData icon, VoidCallback onTap, {Color? color}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(icon, size: 14, color: color ?? onSurface.withOpacity(0.4)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBookmarked = widget.replyController.userAnswerBookmarks[widget.reply.id] ?? false;
    final isPostAuthor = widget.replyController.userId == widget.postAuthorId;
    final canAccept = widget.userRole == 'admin' || widget.replyController.isModerator.value || isPostAuthor;
    final isAdminOrModerator = widget.userRole == 'admin' || widget.replyController.isModerator.value;
    final author = widget.replyController.getAuthorById(widget.reply.authorId);

    // UPDATED: Check for mobile
    final bool isMobile = ResponsiveBuilder.isMobile(context);

    // DEFINE ACTIONS (Reusable)
    final List<Widget> actionButtons = [
      _actionLink(
        icon: isBookmarked ? EvaIcons.bookmark : EvaIcons.bookmarkOutline,
        label: isBookmarked ? 'Saved' : 'Save',
        color: isBookmarked ? primary : null,
        onTap: widget.replyController.isBookmarking.value ? null : () => widget.replyController.toggleAnswerBookmark(widget.reply.id!, isBookmarked, context),
      ),
      if (author?.id == user.value?.id && !widget.isPostLocked)
        _actionLink(
          icon: EvaIcons.edit2Outline,
          label: 'Edit',
          onTap: widget.onEdit,
        ),
      if (canAccept && !widget.reply.isAccepted)
        _actionLink(
          icon: EvaIcons.checkmarkCircle2Outline,
          label: 'Accept',
          color: onSurface.withOpacity(0.5),
          hoverColor: Colors.green,
          onTap: () => widget.replyController.toggleAcceptReply(widget.reply.id!, !widget.reply.isAccepted, widget.reply.postId, context),
        ),
      if (isAdminOrModerator && widget.reply.isAccepted)
        _actionLink(
          icon: EvaIcons.closeCircleOutline,
          label: 'Unaccept',
          color: Colors.red.withOpacity(0.6),
          onTap: () => widget.replyController.toggleAcceptReply(widget.reply.id!, !widget.reply.isAccepted, widget.reply.postId, context),
        ),
    ];

    // DEFINE AUTHOR CARD (Reusable)
    final Widget authorCard = Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: primary.withOpacity(0.04),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ImageWidget(
            bgColor: AppHelper.getBgImageColor(author?.id),
            initial: AppHelper.getInitials(author?.name),
            imageUrl: author?.image ?? '',
            width: 32,
            height: 32,
            borderRadius: 8,
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                author?.name ?? 'Unknown',
                style: bodyStyle.copyWith(fontSize: 12, fontWeight: FontWeight.bold, color: primary),
              ),
              Text(
                formatDate(widget.reply.createdAt),
                style: bodyStyle.copyWith(fontSize: 10, color: onSurface.withOpacity(0.5)),
              ),
            ],
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- Left Column: Voting ---
          Column(
            children: [
              _voteButton(
                context: context,
                isActive: widget.replyController.userVotes[widget.reply.id] == 'upvote',
                icon: EvaIcons.arrowUp,
                onTap: () => widget.replyController.voteReply(widget.reply.id!, 'upvote', widget.reply.postId, context),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    '${widget.reply.upvotes - widget.reply.downvotes}',
                    key: ValueKey('${widget.reply.upvotes - widget.reply.downvotes}'),
                    style: bodyStyle.copyWith(fontSize: 16, fontWeight: FontWeight.bold, color: onSurface.withOpacity(0.7)),
                  ),
                ),
              ),
              _voteButton(
                context: context,
                isActive: widget.replyController.userVotes[widget.reply.id] == 'downvote',
                icon: EvaIcons.arrowDown,
                onTap: () => widget.replyController.voteReply(widget.reply.id!, 'downvote', widget.reply.postId, context),
              ),
              const SizedBox(height: 16),
              if (widget.reply.isAccepted)
                Tooltip(
                  message: 'Accepted Answer',
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: Colors.green.withOpacity(0.1), shape: BoxShape.circle),
                    child: const Icon(EvaIcons.checkmark, size: 20, color: Colors.green),
                  ),
                ),
            ],
          ),

          const SizedBox(width: 20),

          // --- Right Column: Content & Details ---
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Content Body
                ...widget.reply.body.map(
                  (content) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: CustomContentWidget(data: content, fontSize: 13),
                  ),
                ),

                const SizedBox(height: 20),

                // UPDATED: Footer Layout (Dynamic based on mobile/desktop)
                if (isMobile)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Scrollable actions row for mobile to save space and prevent overlap
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(children: actionButtons),
                      ),
                      const SizedBox(height: 12),
                      // Align Author card to right
                      Align(
                        alignment: Alignment.centerRight,
                        child: authorCard,
                      ),
                    ],
                  )
                else
                  // Desktop Row Layout
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: actionButtons,
                        ),
                      ),
                      authorCard,
                    ],
                  ),

                // Divider before comments
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Divider(color: onSurface.withOpacity(0.05), height: 1),
                ),

                // Comments Section
                Obx(
                  () => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Comments List
                      if (commentController.isLoadingComments.value && commentController.comments.isEmpty)
                        const LoadingAnimationWidget(height: 20)
                      else if (commentController.comments.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 8), // Indent comments slightly
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border(left: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1), width: 2)),
                            ),
                            padding: const EdgeInsets.only(left: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AnimatedList(
                                  key: _listKey,
                                  initialItemCount: commentController.comments.length,
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  padding: EdgeInsets.zero,
                                  itemBuilder: (context, index, animation) {
                                    return _buildCommentItem(commentController.comments[index], index, animation);
                                  },
                                ),
                                if (commentController.comments.length < commentController.totalComments.value)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: InkWell(
                                      onTap: commentController.isLoadingMoreComments.value ? null : () => commentController.fetchComments(loadMore: true),
                                      child: Text(
                                        'Show ${commentController.totalComments.value - commentController.comments.length} more comments',
                                        style: bodyStyle.copyWith(fontSize: 12, fontWeight: FontWeight.bold, color: primary),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),

                      // Add Comment Input Button
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: () => showCommentDialog(),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            // Clean background on mobile
                            color: isMobile ? Colors.transparent : Theme.of(context).cardColor,
                            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Icon(EvaIcons.messageCircleOutline, size: 18, color: onSurface.withOpacity(0.4)),
                              const SizedBox(width: 10),
                              Text(
                                'Add a comment...',
                                style: bodyStyle.copyWith(color: onSurface.withOpacity(0.4), fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Helper Widgets ---

  Widget _voteButton({
    required BuildContext context,
    required bool isActive,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isActive ? primary.withOpacity(0.1) : Colors.transparent,
          shape: BoxShape.circle,
          border: isActive ? Border.all(color: primary.withOpacity(0.2)) : Border.all(color: Colors.transparent),
        ),
        child: Icon(
          icon,
          size: 26,
          color: isActive ? primary : onSurface.withOpacity(0.3),
        ),
      ),
    );
  }

  Widget _actionLink({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    Color? color,
    Color? hoverColor,
  }) {
    final finalColor = color ?? onSurface.withOpacity(0.5);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: finalColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: bodyStyle.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: finalColor),
            ),
          ],
        ),
      ),
    );
  }

  String formatDate(Timestamp timestamp) {
    // You can also use timeago package here for "2 hours ago" format if preferred
    final dateTime = timestamp.toDate();
    return DateFormat('MMM d, yyyy').format(dateTime);
  }
}
