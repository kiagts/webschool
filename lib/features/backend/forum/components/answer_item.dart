import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:easy_separator/easy_separator.dart';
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

  @override
  void initState() {
    super.initState();
    commentController = Get.put(CommentController(widget.reply.id!), tag: widget.reply.id);
    commentController.fetchComments(loadMore: false);
  }

  @override
  void dispose() {
    Get.delete<CommentController>(tag: widget.reply.id);
    super.dispose();
  }

  void showDeleteConfirmationDialog(String commentId, int index) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          backgroundColor: Theme.of(context).cardColor,
          surfaceTintColor: Theme.of(context).cardColor,
          title: Text(
            tr('confirm_delete_comment'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          content: Text(
            tr('are_you_sure_delete_comment'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          actions: [
            DynamicButton(
              onTap: () => Navigator.pop(context),
              backgroundColor: Theme.of(context).colorScheme.surface,
              hoverColor: Theme.of(context).colorScheme.surfaceTint.withOpacity(0.1),
              strokeColor: Theme.of(context).colorScheme.outline,
              hoverStrokeColor: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(8),
              builder: (isHovered) => Text(
                tr('cancel'),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: isHovered ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            DynamicButton(
              onTap: () async {
                try {
                  await commentController.deleteComment(commentId);
                  _listKey.currentState?.removeItem(
                    index,
                    (context, animation) => _buildCommentItem(commentController.comments[index], index, animation),
                    duration: const Duration(milliseconds: 300),
                  );
                  AppSnackbar.success(context, tr('comment_deleted'));
                } catch (e) {
                  AppSnackbar.error(context, tr('failed_to_delete_comment'));
                }
                Navigator.pop(context);
              },
              backgroundColor: Theme.of(context).colorScheme.errorContainer,
              hoverColor: Theme.of(context).colorScheme.error.withOpacity(0.1),
              strokeColor: Theme.of(context).colorScheme.error,
              hoverStrokeColor: Theme.of(context).colorScheme.error,
              borderRadius: BorderRadius.circular(8),
              builder: (isHovered) => Text(
                tr('delete'),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: isHovered ? Theme.of(context).colorScheme.onErrorContainer : Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void showCommentDialog({String? existingComment, String? commentId}) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          backgroundColor: Theme.of(context).cardColor,
          surfaceTintColor: Theme.of(context).cardColor,
          title: Text(
            commentId == null ? tr('add_comment') : tr('edit_comment'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: FormBuilder(
                key: _formKey,
                child: FormBuilderTextField(
                  name: 'comment',
                  initialValue: existingComment,
                  decoration: InputDecoration(
                    hintText: tr('enter_your_comment'),
                    hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.6),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.primary,
                        width: 2,
                      ),
                    ),
                    filled: true,
                    fillColor: Theme.of(context).colorScheme.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  maxLines: 5,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
          actions: [
            DynamicButton(
              onTap: () => Navigator.pop(context),
              backgroundColor: Theme.of(context).colorScheme.surface,
              hoverColor: Theme.of(context).colorScheme.surfaceTint.withOpacity(0.1),
              strokeColor: Theme.of(context).colorScheme.outline,
              hoverStrokeColor: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(8),
              builder: (isHovered) => Text(
                tr('cancel'),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: isHovered ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            DynamicButton(
              onTap: () async {
                final formState = _formKey.currentState;
                if (formState != null && formState.saveAndValidate()) {
                  try {
                    await commentController.submitComment(formState.value['comment'], commentId: commentId);
                    if (commentId == null) {
                      _listKey.currentState?.insertItem(0, duration: const Duration(milliseconds: 300));
                    }
                    AppSnackbar.success(context, commentId == null ? tr('comment_added') : tr('comment_updated'));
                    Navigator.pop(context);
                  } catch (e) {
                    AppSnackbar.error(context, tr('failed_to_submit_comment'));
                  }
                }
              },
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              strokeColor: Theme.of(context).colorScheme.primary,
              hoverStrokeColor: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(8),
              builder: (isHovered) => Text(
                tr('save'),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: isHovered ? Theme.of(context).colorScheme.onPrimaryContainer : Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCommentItem(ForumCommentModel comment, int index, Animation<double> animation) {
    return Obx(
      () {
        final commentAuthor = commentController.getAuthorById(comment.authorId);
        final commentAuthorName = commentAuthor?.name ?? (commentController.isLoadingComments.value ? 'Loading author...' : 'Unknown');
        return SizeTransition(
          sizeFactor: animation,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: comment.body,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        TextSpan(
                          text: ' – ',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        TextSpan(
                          text: commentAuthorName,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        TextSpan(
                          text: ' ${formatDate(comment.createdAt)}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (comment.authorId == user.value?.id) ...[
                          WidgetSpan(
                            child: InkWell(
                              hoverColor: Colors.transparent,
                              splashColor: Colors.transparent,
                              onTap: () => showCommentDialog(existingComment: comment.body, commentId: comment.id),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                child: Icon(
                                  Icons.edit,
                                  size: 16,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                          WidgetSpan(
                            child: InkWell(
                              hoverColor: Colors.transparent,
                              splashColor: Colors.transparent,
                              onTap: () => showDeleteConfirmationDialog(comment.id!, index),
                              child: Padding(
                                padding: const EdgeInsets.only(left: 8.0),
                                child: Icon(
                                  Icons.delete,
                                  size: 16,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBookmarked = widget.replyController.userAnswerBookmarks[widget.reply.id] ?? false;
    final isPostAuthor = widget.replyController.userId == widget.postAuthorId;
    final canAccept = widget.userRole == 'admin' || widget.replyController.isModerator.value || isPostAuthor;
    final isAdminOrModerator = widget.userRole == 'admin' || widget.replyController.isModerator.value;
    final author = widget.replyController.getAuthorById(widget.reply.authorId);
    final authorName = author?.name ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Obx(
                () => EasySeparatedColumn(
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  children: [
                    DynamicButton(
                      onTap: () => widget.replyController.voteReply(widget.reply.id!, 'upvote', widget.reply.postId, context),
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                      strokeColor: Theme.of(context).colorScheme.outline,
                      borderRadius: BorderRadius.circular(50),
                      minimumSize: const Size(40, 40),
                      padding: const EdgeInsets.all(8),
                      builder: (isHovered) => Tooltip(
                        message: tr('upvote_answer'),
                        child: Icon(
                          Icons.arrow_drop_up_sharp,
                          size: 30,
                          color: widget.replyController.userVotes[widget.reply.id] == 'upvote' ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Text(
                      '${widget.reply.upvotes - widget.reply.downvotes}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    DynamicButton(
                      onTap: () => widget.replyController.voteReply(widget.reply.id!, 'downvote', widget.reply.postId, context),
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                      strokeColor: Theme.of(context).colorScheme.outline,
                      borderRadius: BorderRadius.circular(50),
                      minimumSize: const Size(40, 40),
                      padding: const EdgeInsets.all(8),
                      builder: (isHovered) => Tooltip(
                        message: tr('downvote_answer'),
                        child: Icon(
                          Icons.arrow_drop_down_sharp,
                          size: 30,
                          color: widget.replyController.userVotes[widget.reply.id] == 'downvote' ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    DynamicButton(
                      onTap: widget.replyController.isBookmarking.value ? null : () => widget.replyController.toggleAnswerBookmark(widget.reply.id!, isBookmarked, context),
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                      strokeColor: Theme.of(context).colorScheme.outline,
                      borderRadius: BorderRadius.circular(50),
                      minimumSize: const Size(40, 40),
                      padding: const EdgeInsets.all(8),
                      builder: (isHovered) => Tooltip(
                        message: isBookmarked ? tr('remove_bookmark') : tr('bookmark'),
                        child: Icon(
                          isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                          size: 24,
                          color: isBookmarked ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (widget.reply.isAccepted) ...[
                      DynamicButton(
                        onTap: canAccept ? () => widget.replyController.toggleAcceptReply(widget.reply.id!, false, widget.reply.postId, context) : null,
                        backgroundColor: Theme.of(context).colorScheme.surface,
                        hoverColor: Colors.green.withOpacity(0.1),
                        strokeColor: Theme.of(context).colorScheme.outline,
                        borderRadius: BorderRadius.circular(50),
                        minimumSize: const Size(40, 40),
                        padding: const EdgeInsets.all(8),
                        builder: (isHovered) => Tooltip(
                          message: canAccept ? tr('unaccept_answer') : null,
                          child: Icon(
                            Icons.check,
                            size: 34,
                            color: Colors.green,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...widget.reply.body.map(
                      (content) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: CustomContentWidget(data: content, fontSize: 14),
                      ),
                    ),
                    Wrap(
                      runSpacing: 5,
                      spacing: 5,
                      children: [
                        if (author?.id == user.value?.id)
                          DynamicButton(
                            onTap: widget.isPostLocked ? null : () => widget.onEdit(),
                            backgroundColor: Theme.of(context).colorScheme.surface,
                            hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                            strokeColor: Theme.of(context).colorScheme.outline,
                            hoverStrokeColor: Theme.of(context).colorScheme.primary,
                            borderRadius: BorderRadius.circular(8),
                            builder: (isHovered) => Text(
                              tr('edit'),
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: widget.isPostLocked
                                    ? Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.5)
                                    : isHovered
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        if (isAdminOrModerator) ...[
                          DynamicButton(
                            onTap: widget.isPostLocked ? null : () => widget.replyController.toggleAcceptReply(widget.reply.id!, !widget.reply.isAccepted, widget.reply.postId, context),
                            backgroundColor: Theme.of(context).colorScheme.surface,
                            hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                            strokeColor: Theme.of(context).colorScheme.outline,
                            hoverStrokeColor: Theme.of(context).colorScheme.primary,
                            borderRadius: BorderRadius.circular(8),
                            builder: (isHovered) => Text(
                              widget.reply.isAccepted ? tr('unaccept_answer') : tr('accept_answer'),
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: widget.isPostLocked
                                    ? Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.5)
                                    : isHovered
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Align(
                      alignment: Alignment.topRight,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Answered ${formatDate(widget.reply.createdAt)}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                                height: 2,
                              ),
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ImageWidget(imageUrl: author?.image ?? '', width: 36, height: 36, borderRadius: 5),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    authorName,
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).colorScheme.primary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Obx(
                      () => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (commentController.isLoadingComments.value && commentController.comments.isEmpty)
                            LoadingAnimationWidget(height: 20)
                          else
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (commentController.comments.isNotEmpty)
                                    Divider(
                                      color: Theme.of(context).colorScheme.outlineVariant,
                                      thickness: 0.5,
                                      height: 20,
                                    ),
                                  AnimatedList(
                                    key: _listKey,
                                    initialItemCount: commentController.comments.length,
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    itemBuilder: (context, index, animation) {
                                      return _buildCommentItem(commentController.comments[index], index, animation);
                                    },
                                  ),
                                  if (commentController.comments.length < commentController.totalComments.value) ...[
                                    const SizedBox(height: 8),
                                    DynamicButton(
                                      onTap: commentController.isLoadingMoreComments.value ? null : () => commentController.fetchComments(loadMore: true),
                                      backgroundColor: Theme.of(context).colorScheme.surface,
                                      hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                                      strokeColor: Theme.of(context).colorScheme.outline,
                                      hoverStrokeColor: Theme.of(context).colorScheme.primary,
                                      borderRadius: BorderRadius.circular(8),
                                      builder: (isHovered) => Text(
                                        tr('show_more_comments', args: [(commentController.totalComments.value - commentController.comments.length).toString()]),
                                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: isHovered ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (commentController.isLoadingMoreComments.value) const LoadingAnimationWidget(height: 20),
                                ],
                              ),
                            ),
                          const SizedBox(height: 20),
                          Padding(
                            padding: const EdgeInsets.only(left: 8.0),
                            child: DynamicButton(
                              onTap: () => showCommentDialog(),
                              backgroundColor: Theme.of(context).colorScheme.surface,
                              hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                              strokeColor: Theme.of(context).colorScheme.outline,
                              hoverStrokeColor: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(8),
                              builder: (isHovered) => Text(
                                tr('add_comment'),
                                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                  color: isHovered ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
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
        ],
      ),
    );
  }

  String formatDate(Timestamp timestamp) {
    final dateTime = timestamp.toDate();
    final formatter = DateFormat('MMM d, yyyy \'at\' HH:mm');
    return formatter.format(dateTime);
  }
}
