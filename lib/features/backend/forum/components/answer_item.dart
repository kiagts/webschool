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
          if (mounted) AppSnackbar.success(context, tr('comment_deleted'));
        } catch (e) {
          if (mounted) AppSnackbar.error(context, tr('failed_to_delete_comment'));
        }
        if (mounted) Navigator.pop(context);
      },
    );
  }

  void showCommentDialog({String? existingComment, String? commentId}) {
    AppModal.show(
      context: context,
      child: Center(
        child: Container(
          padding: EdgeInsets.all(15),
          margin: EdgeInsets.all(10),
          decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(10)),
          constraints: BoxConstraints(
            minWidth: 400,
            maxWidth: 600,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.close,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                  ],
                ),
                FormBuilder(
                  key: _formKey,
                  child: FormBuilderTextField(
                    name: 'comment',
                    initialValue: existingComment,
                    decoration: InputDecoration(
                      hintText: AppHelper.translate('enter_your_comment').toSentenceCase(),
                      hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.6),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.outline.withOpacity(0.1),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      filled: true,
                      fillColor: Theme.of(context).canvasColor,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                    maxLines: 8,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                    ),
                  ),
                ),
                SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    DynamicButton(
                      onTap: () => Navigator.pop(context),
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      hoverColor: Colors.transparent,
                      strokeColor: Colors.transparent,
                      hoverStrokeColor: Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      builder: (isHovered) => Text(
                        AppHelper.translate('cancel').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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
                            if (mounted) AppSnackbar.success(context, commentId == null ? AppHelper.translate('comment_added').toSentenceCase() : AppHelper.translate('comment_updated').toSentenceCase());
                            if (mounted) Navigator.pop(context);
                          } catch (e) {
                            if (mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_submit_comment').toSentenceCase());
                          }
                        }
                      },
                      backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                      hoverColor: Theme.of(context).colorScheme.primary,
                      strokeColor: Colors.transparent,

                      hoverStrokeColor: Colors.transparent,
                      borderRadius: BorderRadius.circular(5),
                      builder: (isHovered) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Text(
                          AppHelper.translate('save').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // showDialog(
    //   context: context,
    //   builder: (context) {
    //     return AlertDialog(
    //       insetPadding: const EdgeInsets.all(16),
    //       shape: RoundedRectangleBorder(
    //         borderRadius: BorderRadius.circular(8),
    //       ),
    //       backgroundColor: Theme.of(context).cardColor,
    //       surfaceTintColor: Theme.of(context).cardColor,
    //       title: Text(
    //         commentId == null ? tr('add_comment') : tr('edit_comment'),
    //         style: Theme.of(context).textTheme.titleMedium?.copyWith(
    //           fontWeight: FontWeight.bold,
    //           color: Theme.of(context).colorScheme.onSurface,
    //         ),
    //       ),
    //       content: SizedBox(
    //         width: 400,
    //         child: SingleChildScrollView(
    //           child: FormBuilder(
    //             key: _formKey,
    //             child: FormBuilderTextField(
    //               name: 'comment',
    //               initialValue: existingComment,
    //               decoration: InputDecoration(
    //                 hintText: tr('enter_your_comment'),
    //                 hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
    //                   color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.6),
    //                 ),
    //                 border: OutlineInputBorder(
    //                   borderRadius: BorderRadius.circular(8),
    //                   borderSide: BorderSide(
    //                     color: Theme.of(context).colorScheme.outline,
    //                   ),
    //                 ),
    //                 enabledBorder: OutlineInputBorder(
    //                   borderRadius: BorderRadius.circular(8),
    //                   borderSide: BorderSide(
    //                     color: Theme.of(context).colorScheme.outline,
    //                   ),
    //                 ),
    //                 focusedBorder: OutlineInputBorder(
    //                   borderRadius: BorderRadius.circular(8),
    //                   borderSide: BorderSide(
    //                     color: Theme.of(context).colorScheme.primary,
    //                     width: 2,
    //                   ),
    //                 ),
    //                 filled: true,
    //                 fillColor: Theme.of(context).colorScheme.surface,
    //                 contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    //               ),
    //               maxLines: 5,
    //               style: Theme.of(context).textTheme.bodyMedium?.copyWith(
    //                 color: Theme.of(context).colorScheme.onSurface,
    //               ),
    //             ),
    //           ),
    //         ),
    //       ),
    //       actions: [
    //         DynamicButton(
    //           onTap: () => Navigator.pop(context),
    //           backgroundColor: Theme.of(context).colorScheme.surface,
    //           hoverColor: Theme.of(context).colorScheme.surfaceTint.withOpacity(0.1),
    //           strokeColor: Theme.of(context).colorScheme.outline,
    //           hoverStrokeColor: Theme.of(context).colorScheme.primary,
    //           borderRadius: BorderRadius.circular(8),
    //           builder: (isHovered) => Text(
    //             tr('cancel'),
    //             style: Theme.of(context).textTheme.labelLarge?.copyWith(
    //               color: isHovered ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
    //             ),
    //           ),
    //         ),
    //         DynamicButton(
    //           onTap: () async {
    //             final formState = _formKey.currentState;
    //             if (formState != null && formState.saveAndValidate()) {
    //               try {
    //                 await commentController.submitComment(formState.value['comment'], commentId: commentId);
    //                 if (commentId == null) {
    //                   _listKey.currentState?.insertItem(0, duration: const Duration(milliseconds: 300));
    //                 }
    //                 AppSnackbar.success(context, commentId == null ? tr('comment_added') : tr('comment_updated'));
    //                 Navigator.pop(context);
    //               } catch (e) {
    //                 AppSnackbar.error(context, tr('failed_to_submit_comment'));
    //               }
    //             }
    //           },
    //           backgroundColor: Theme.of(context).colorScheme.primaryContainer,
    //           hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
    //           strokeColor: Theme.of(context).colorScheme.primary,
    //           hoverStrokeColor: Theme.of(context).colorScheme.primary,
    //           borderRadius: BorderRadius.circular(8),
    //           builder: (isHovered) => Text(
    //             tr('save'),
    //             style: Theme.of(context).textTheme.labelLarge?.copyWith(
    //               color: isHovered ? Theme.of(context).colorScheme.onPrimaryContainer : Theme.of(context).colorScheme.primary,
    //             ),
    //           ),
    //         ),
    //       ],
    //     );
    //   },
    // );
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
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
                        ),
                        TextSpan(
                          text: ' – ',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
                        ),
                        TextSpan(
                          text: commentAuthorName,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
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
                    voteButton(
                      context: context,
                      isVoting: false,
                      userVote: 'upvote',
                      isActive: widget.replyController.userVotes[widget.reply.id] == 'upvote',
                      onPressed: () => widget.replyController.voteReply(widget.reply.id!, 'upvote', widget.reply.postId, context),
                      tooltipMessage: AppHelper.translate('upvote_answer').toSentenceCase(),
                      icon: Icons.arrow_drop_up_sharp,
                      primary: Theme.of(context).colorScheme.primary,
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                      child: Text(
                        '${widget.reply.upvotes - widget.reply.downvotes}',
                        key: ValueKey('${widget.reply.upvotes - widget.reply.downvotes}'),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),

                    voteButton(
                      context: context,
                      isVoting: false,
                      isActive: widget.replyController.userVotes[widget.reply.id] == 'downvote',
                      userVote: 'downvote',
                      onPressed: () => widget.replyController.voteReply(widget.reply.id!, 'downvote', widget.reply.postId, context),
                      tooltipMessage: AppHelper.translate('downvote_answer').toSentenceCase(),
                      icon: Icons.arrow_drop_down_sharp,
                      primary: Theme.of(context).colorScheme.primary,
                    ),

                    IconButton(
                      icon: Icon(isBookmarked ? Icons.bookmark : Icons.bookmark_border, size: 24, color: isBookmarked ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                      onPressed: widget.replyController.isBookmarking.value ? null : () => widget.replyController.toggleAnswerBookmark(widget.reply.id!, isBookmarked, context),
                      tooltip: isBookmarked ? AppHelper.translate('remove_bookmark').toSentenceCase() : AppHelper.translate('bookmark').toSentenceCase(),
                    ),
                    if (widget.reply.isAccepted)
                      IconButton(
                        icon: Icon(Icons.check, size: 24, color: Colors.green),
                        onPressed: canAccept ? () => widget.replyController.toggleAcceptReply(widget.reply.id!, false, widget.reply.postId, context) : null,
                        tooltip: AppHelper.translate('accept_answer').toSentenceCase(),
                      ),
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
                        child: CustomContentWidget(data: content, fontSize: 13),
                      ),
                    ),
                    Wrap(
                      runSpacing: 10,
                      spacing: 10,
                      children: [
                        if (author?.id == user.value?.id)
                          TextButton.icon(
                            onPressed: widget.isPostLocked ? null : () => widget.onEdit(),
                            style: textButtonStyle(),
                            label: Text(AppHelper.translate('edit').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                            icon: Icon(Icons.edit, color: Theme.of(context).colorScheme.onSurface),
                          ),

                        if (isAdminOrModerator) ...[
                          TextButton.icon(
                            onPressed: widget.isPostLocked ? null : () => widget.replyController.toggleAcceptReply(widget.reply.id!, !widget.reply.isAccepted, widget.reply.postId, context),
                            style: textButtonStyle(),
                            label: Text(
                              AppHelper.translate(widget.reply.isAccepted ? 'unaccept_answer' : 'accept_answer').toSentenceCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Align(
                      alignment: Alignment.topRight,
                      child: Container(
                        margin: EdgeInsets.only(top: 10),
                        constraints: BoxConstraints(maxWidth: 220, minWidth: 100),
                        padding: EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(5)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Answered ${formatDate(widget.reply.createdAt)}', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12)),
                            SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ImageWidget(imageUrl: author?.image ?? '', width: 36, height: 36, borderRadius: 5),
                                SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    authorName ?? '',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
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
                                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2),
                                      thickness: 0.5,
                                      height: 20,
                                    ),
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
                                  if (commentController.comments.length < commentController.totalComments.value) ...[
                                    const SizedBox(height: 8),
                                    TextButton(
                                      onPressed: commentController.isLoadingMoreComments.value ? null : () => commentController.fetchComments(loadMore: true),
                                      child: Text(
                                        AppHelper.translate('show_more_comments', args: [(commentController.totalComments.value - commentController.comments.length).toString()]).toSentenceCase(),
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (commentController.isLoadingMoreComments.value) const LoadingAnimationWidget(height: 20),
                                ],
                              ),
                            ),
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: () => showCommentDialog(),
                            hoverColor: Colors.transparent,
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              decoration: BoxDecoration(
                                color: Theme.of(context).canvasColor,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                '${AppHelper.translate('add_comment').toSentenceCase()}...',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                  fontSize: 13,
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

  Widget voteButton({
    required BuildContext context,
    required bool isVoting,
    required String userVote, // 'upvote', 'downvote', or ''
    required VoidCallback onPressed,
    required String tooltipMessage,
    required IconData icon,
    required Color primary,
    bool isActive = false,
  }) {
    return OutlinedButton(
      onPressed: isVoting ? null : onPressed,
      style: OutlinedButton.styleFrom(
        shape: const CircleBorder(),
        side: BorderSide(
          color: isActive ? primary.withOpacity(0.5) : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
          width: 1,
        ),
        padding: const EdgeInsets.all(8),
        backgroundColor: isActive ? primary.withOpacity(0.2) : Colors.transparent,
      ),
      child: Tooltip(
        message: tooltipMessage,
        child: Icon(
          icon,
          size: 30,
          color: isActive ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
        ),
      ),
    );
  }

  ButtonStyle textButtonStyle() => TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size(50, 20), tapTargetSize: MaterialTapTargetSize.shrinkWrap, alignment: Alignment.center);

  String formatDate(Timestamp timestamp) {
    final dateTime = timestamp.toDate();
    final formatter = DateFormat('MMM d, yyyy \'at\' HH:mm');
    return formatter.format(dateTime);
  }
}
