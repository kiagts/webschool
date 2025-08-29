import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:easy_separator/easy_separator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_answer_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import '../components/answer_item.dart';
import '../controllers/discussion_controller.dart';
import '../controllers/reply_controller.dart';
import 'post_form_screen.dart';

class ForumDetailScreen extends StatefulWidget {
  final String postId;
  const ForumDetailScreen({super.key, required this.postId});

  @override
  State<ForumDetailScreen> createState() => _ForumDetailScreenState();
}

class _ForumDetailScreenState extends State<ForumDetailScreen> {
  late final DiscussionController discussionController;
  late final ReplyController replyController;
  final quill.QuillController _replyController = quill.QuillController.basic();
  final FocusNode _replyFocusNode = FocusNode();
  final ValueNotifier<bool> _isReplyEmpty = ValueNotifier(true);
  final ScrollController _scrollController = ScrollController();

  final entryType = RxnString();
  final contentImage = Rxn<XFile>();
  final contents = RxList<Map<String, dynamic>>([]);
  final savingContent = RxBool(false);
  final hasEngaged = RxBool(false);
  final selectedSort = RxString('Highest score');
  final List<String> _sortOptions = ['Highest score', 'Oldest', 'Newest'];
  final int _answersPerPage = 10;

  final isEditing = RxBool(false);
  final editingAnswerId = RxnString();
  final editingContentIndex = RxInt(-1); // New: Track the index of the content being edited
  Timer? _engagementTimer;

  Color get primary => Theme.of(context).colorScheme.primary;
  TextStyle get body => Theme.of(context).textTheme.bodyMedium!;

  @override
  void initState() {
    super.initState();
    discussionController = Get.put(DiscussionController(postId: widget.postId), tag: widget.postId);
    replyController = Get.put(
      ReplyController(postId: widget.postId, limit: _answersPerPage),
      tag: widget.postId,
    );
    _replyController.addListener(() => _isReplyEmpty.value = _replyController.document.isEmpty());

    debugPrint('Starting engagement timer for post ${widget.postId}');
    _engagementTimer = Timer(const Duration(seconds: 30), () {
      debugPrint('Engagement timer completed for post ${widget.postId}');
      hasEngaged.value = true;
      discussionController.incrementPostViews(widget.postId, context, hasEngaged.value);
    });
  }

  void handleEditAnswer(ForumAnswerModel answer) {
    isEditing.value = true;
    editingAnswerId.value = answer.id;
    contents.clear();
    contents.addAll(answer.body);
    _scrollToAnswerForm();
  }

  void clearEditState() {
    isEditing.value = false;
    editingAnswerId.value = null;
    editingContentIndex.value = -1; // Reset editing content index
    contents.clear();
    _replyController.document = quill.Document();
    entryType.value = null;
  }

  Future<void> saveContent() async {
    if (savingContent.value) return;
    savingContent.value = true;

    if (entryType.value == 'text' && _replyController.document.toPlainText().isNotEmpty) {
      final newContent = {'type': 'text', 'content': AppHelper.jsonEncodeHelper(_replyController.document.toDelta().toJson())};
      if (editingContentIndex.value >= 0) {
        // Update existing content
        contents[editingContentIndex.value] = newContent;
        editingContentIndex.value = -1; // Reset editing index
      } else {
        // Add new content
        contents.add(newContent);
      }
      _replyController.document = quill.Document();
      entryType.value = null;
    } else if (entryType.value == 'image' && contentImage.value != null) {
      try {
        final uploadTask = await StorageService.uploadFile(
          path: 'forum/reply_image/${DateTime.now().millisecondsSinceEpoch}',
          file: contentImage.value!,
        );
        if (uploadTask == null) throw Exception('Upload failed');
        contents.add({'type': 'image', 'content': await uploadTask.ref.getDownloadURL()});
        contentImage.value = null;
        entryType.value = null;
      } catch (e) {
        debugPrint('Error uploading image: $e');
      }
    }
    savingContent.value = false;
  }

  Future<void> _submitReply() async {
    if (contents.isEmpty) return;
    try {
      if (isEditing.value && editingAnswerId.value != null) {
        await replyController.editReply(
          answerId: editingAnswerId.value!,
          postId: widget.postId,
          replyBody: contents.toList(),
          context: context,
        );
        clearEditState();
      } else {
        await replyController.submitReply(
          postId: widget.postId,
          replyBody: contents.toList(),
          context: context,
        );
      }
      contents.clear();
      replyController.fetchReplies(widget.postId, page: 1, limit: _answersPerPage);
    } catch (e) {
      debugPrint('Error submitting/editing reply: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_submit_reply').toSentenceCase());
      }
    }
  }

  String _formatViews(int views) => views >= 1000000
      ? '${(views / 1000000).toStringAsFixed(1)}m'
      : views >= 1000
      ? '${(views / 1000).toStringAsFixed(1)}k'
      : '$views';

  String _timeAgo(Timestamp timestamp) {
    final difference = DateTime.now().difference(timestamp.toDate());
    if (difference.inDays > 365) return '${(difference.inDays / 365).floor()}y ago';
    if (difference.inDays > 30) return '${(difference.inDays / 30).floor()}mo ago';
    if (difference.inDays > 0) return '${difference.inDays}d ago';
    if (difference.inHours > 0) return '${difference.inHours}h ago';
    if (difference.inMinutes > 0) return '${difference.inMinutes}m ago';
    return '${difference.inSeconds}s ago';
  }

  Future<void> _sharePost() async {
    final post = discussionController.post.value;
    if (post == null) return;

    final url = '${AppHelper.getFullDomainSchema()}/forum/details?id=${widget.postId}';
    final subject = post.title;
    await Share.share('Check out this post: $subject\n$url', subject: subject);
  }

  Future<void> _followPost() async {
    final userId = discussionController.userId;
    if (userId == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('please_login_to_follow').toSentenceCase());
      }
      return;
    }

    try {
      final followRef = discussionController.dbRefs.forumPostsRef.doc(widget.postId).collection('followed_users').doc('followers');

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final doc = await transaction.get(followRef);
        List<String> followers = doc.exists ? List<String>.from(doc.data()!['user_ids'] ?? []) : [];

        if (followers.contains(userId)) {
          followers.remove(userId);
        } else {
          followers.add(userId);
        }

        transaction.set(followRef, {'user_ids': followers, 'updated_at': Timestamp.now()});

        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate(followers.contains(userId) ? 'followed_post' : 'unfollowed_post').toSentenceCase());
        }
      });
    } catch (e) {
      debugPrint('Error toggling follow: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_toggle_follow').toSentenceCase());
      }
    }
  }

  Widget _buildPagination({required bool isMobile}) {
    final primary = Theme.of(context).colorScheme.primary;
    final body = Theme.of(context).textTheme.bodyMedium;

    return Obx(
      () => Row(
        children: [
          TextButton(
            onPressed: replyController.currentPage.value > 1
                ? () {
                    replyController.fetchReplies(widget.postId, page: replyController.currentPage.value - 1, limit: _answersPerPage);
                  }
                : null,
            child: Text(
              AppHelper.translate('prev').toSentenceCase(),
              style: body?.copyWith(fontSize: 14, color: replyController.currentPage.value > 1 ? primary : Colors.grey.shade400),
            ),
          ),
          const SizedBox(width: 8),
          if (!isMobile) ...[_buildPageNumbers(), const SizedBox(width: 8)],
          TextButton(
            onPressed: replyController.currentPage.value < replyController.totalPages.value
                ? () {
                    replyController.fetchReplies(widget.postId, page: replyController.currentPage.value + 1, limit: _answersPerPage);
                  }
                : null,
            child: Text(
              AppHelper.translate('next').toSentenceCase(),
              style: body?.copyWith(
                fontSize: 14,
                color: replyController.currentPage.value < replyController.totalPages.value ? primary : Colors.grey.shade400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageNumbers() {
    const int maxVisiblePages = 5;
    List<Widget> pageButtons = [];
    int currentPage = replyController.currentPage.value;
    int totalPages = replyController.totalPages.value;

    int startPage = (currentPage - maxVisiblePages ~/ 2).clamp(1, totalPages);
    int endPage = (startPage + maxVisiblePages - 1).clamp(1, totalPages);

    if (endPage == totalPages) {
      startPage = (endPage - maxVisiblePages + 1).clamp(1, totalPages);
    }

    if (startPage > 1) {
      pageButtons.add(_buildPageButton(1));
      if (startPage > 2) {
        pageButtons.add(const Text('...', style: TextStyle(fontSize: 14)));
      }
    }

    for (int i = startPage; i <= endPage; i++) {
      pageButtons.add(_buildPageButton(i));
    }

    if (endPage < totalPages) {
      if (endPage < totalPages - 1) {
        pageButtons.add(const Text('...', style: TextStyle(fontSize: 14)));
      }
      pageButtons.add(_buildPageButton(totalPages));
    }

    return Row(children: pageButtons);
  }

  Widget _buildPageButton(int page) {
    return Obx(
      () => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: GestureDetector(
          onTap: () {
            replyController.fetchReplies(widget.postId, page: page, limit: _answersPerPage);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: replyController.currentPage.value == page ? primary : Colors.transparent,
              border: Border.all(color: replyController.currentPage.value == page ? primary : Colors.grey.shade300),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              page.toString(),
              style: body.copyWith(fontSize: 14, color: replyController.currentPage.value == page ? Colors.white : Colors.black87),
            ),
          ),
        ),
      ),
    );
  }

  void _scrollToAnswerForm() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      double bottomPosition = _scrollController.position.maxScrollExtent;
      _scrollController.animateTo(
        bottomPosition < 0 ? 0 : bottomPosition,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    debugPrint('Disposing DiscussionPage for post ${widget.postId}, hasEngaged=${hasEngaged.value}');
    if (hasEngaged.value) {
      discussionController.incrementPostViews(widget.postId, context, hasEngaged.value);
    }
    _engagementTimer?.cancel();
    _replyController.dispose();
    _replyFocusNode.dispose();
    _isReplyEmpty.dispose();
    _scrollController.dispose();
    Get.delete<DiscussionController>(tag: widget.postId);
    Get.delete<ReplyController>(tag: widget.postId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      body: Obx(
        () {
          if (discussionController.post.value != null && discussionController.post.value!.tags.isNotEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              discussionController.addWatchedTags(discussionController.post.value!.tags, context);
            });
          }

          return CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverAppBar(
                backgroundColor: Theme.of(context).cardColor,
                scrolledUnderElevation: 0,
              ),
              SliverToBoxAdapter(
                child: ResponsiveBuilder(
                  mobileBuilder: (context, constraints) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          buildContent(),
                          SizedBox(height: 30),
                          if (!discussionController.isLoadingPost.value) ...[
                            relatedPost(),
                            SizedBox(height: 30),
                            popularTags(),
                            SizedBox(height: 30),
                          ],
                        ],
                      ),
                    );
                  },
                  desktopBuilder: (context, constraints) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: desktopContentPadding),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: buildContent()),
                          SizedBox(width: 20),
                          SizedBox(
                            width: 260,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                relatedPost(),
                                SizedBox(height: 30),
                                popularTags(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget buildContent() {
    String userRole = Get.find<UserController>().userData.value?.role ?? 'student';
    final userId = discussionController.userId;
    return Obx(() {
      if (discussionController.isLoadingPost.value) return SizedBox(height: 300, child: LoadingAnimationWidget());
      if (discussionController.post.value == null) {
        return SizedBox(
          height: 300,
          child: Center(child: Text(AppHelper.translate('post_not_found').toSentenceCase(), style: body)),
        );
      }

      final post = discussionController.post.value!;
      final userVote = discussionController.userVotes[post.id];

      final isAuthor = userId == post.authorId;

      Color textLightColor = Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            post.title,
            style: body.copyWith(fontSize: ResponsiveBuilder.isDesktop(context) ? 22 : 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('Asked ${_timeAgo(post.createdAt ?? Timestamp.now())}', style: TextStyle(color: textLightColor, fontSize: 12)),
              const SizedBox(width: 16),
              Text('Modified ${_timeAgo((post.updatedAt ?? post.createdAt) ?? Timestamp.now())}', style: TextStyle(color: textLightColor, fontSize: 12)),
              const SizedBox(width: 16),
              Text('Viewed ${_formatViews(post.views ?? 0)} times', style: TextStyle(color: textLightColor, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Obx(
                () => EasySeparatedColumn(
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  children: [
                    voteButton(
                      context: context,
                      isVoting: discussionController.isVoting.value,
                      userVote: 'upvote',
                      primary: primary,
                      isActive: userVote == 'upvote',
                      tooltipMessage: AppHelper.translate('upvote_question').toSentenceCase(),
                      icon: Icons.arrow_drop_up_sharp,
                      onPressed: () => discussionController.votePost(post.id!, 'upvote', context),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                      child: Text(
                        '${post.upvotes - post.downvotes}',
                        key: ValueKey('${post.upvotes - post.downvotes}'),
                        style: body.copyWith(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ),
                    voteButton(
                      context: context,
                      isVoting: discussionController.isVoting.value,
                      userVote: 'downvote',
                      primary: primary,
                      isActive: userVote == 'downvote',
                      tooltipMessage: AppHelper.translate('downvote_question').toSentenceCase(),
                      icon: Icons.arrow_drop_down_sharp,
                      onPressed: () => discussionController.votePost(post.id!, 'downvote', context),
                    ),
                    Obx(
                      () => IconButton(
                        icon: Icon(
                          discussionController.userBookmarks.contains(post.id) ? Icons.bookmark : Icons.bookmark_border,
                          size: 24,
                          color: discussionController.userBookmarks.contains(post.id) ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        ),
                        onPressed: discussionController.isBookmarking.value ? null : () => discussionController.togglePostBookmark(post.id!, discussionController.userBookmarks.contains(post.id), context),
                        tooltip: discussionController.userBookmarks.contains(post.id) ? AppHelper.translate('remove_bookmark').toSentenceCase() : AppHelper.translate('bookmark').toSentenceCase(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...post.body.map(
                      (content) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: CustomContentWidget(data: content, fontSize: 13),
                      ),
                    ),
                    Wrap(
                      spacing: 10,
                      children: post.tags
                          .map(
                            (tag) => Text(
                              tag,
                              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              TextButton.icon(
                                onPressed: _sharePost,
                                style: textButtonStyle(),
                                label: Text(AppHelper.translate('share').toSentenceCase(), style: body.copyWith(fontWeight: FontWeight.w700)),
                                icon: Transform(
                                  transform: Matrix4.identity()..scale(-1.0, 1.0, 1.0),
                                  alignment: Alignment.center,
                                  child: Icon(Icons.reply, color: Theme.of(context).colorScheme.onSurface),
                                ),
                              ),
                              if (isAuthor)
                                TextButton.icon(
                                  style: textButtonStyle(),
                                  onPressed: () => AppRoutes.pushScreen(
                                    context: context,
                                    child: PostFormScreen(postId: widget.postId),
                                  ),
                                  label: Text(AppHelper.translate('edit').toSentenceCase(), style: body.copyWith(fontWeight: FontWeight.w700)),
                                ),
                              TextButton(
                                onPressed: _followPost,
                                style: textButtonStyle(),
                                child: Text(AppHelper.translate('follow').toSentenceCase(), style: body.copyWith(fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 10),
                        IconButton(
                          icon: Icon(post.isLocked ? Icons.lock : Icons.lock_open, color: post.isLocked ? Colors.red : Colors.grey[400]),
                          onPressed: (userRole == 'admin' || discussionController.isModerator.value)
                              ? () {
                                  discussionController.toggleLockPost(post.id!, !post.isLocked, context);
                                }
                              : null,
                          tooltip: post.isLocked ? AppHelper.translate('unlock').toSentenceCase() : AppHelper.translate('lock').toSentenceCase(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.topRight,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: 220, minWidth: 100),
                        padding: EdgeInsets.all(10),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(5)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Asked ${formatDate(post.createdAt ?? Timestamp.now())}', style: body.copyWith(fontSize: 12)),
                            SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ImageWidget(imageUrl: discussionController.author.value?.image ?? '', width: 36, height: 36, borderRadius: 5),
                                SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    discussionController.author.value?.name ?? '',
                                    style: body.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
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
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Obx(() => Text('${replyController.totalAnswers.value} Answers', style: body.copyWith(fontSize: 14, fontWeight: FontWeight.bold))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).canvasColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Theme.of(context).canvasColor),
                  boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 4, offset: const Offset(0, 2))],
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: selectedSort.value,
                    icon: const Icon(Icons.arrow_drop_down, size: 20),
                    elevation: 0,
                    style: body,
                    borderRadius: BorderRadius.circular(5),
                    padding: EdgeInsets.zero,
                    onChanged: (String? newValue) {
                      if (newValue != null) {
                        selectedSort.value = newValue;
                        replyController.setSortOption(newValue);
                        replyController.fetchReplies(widget.postId, page: 1, limit: _answersPerPage);
                      }
                    },
                    items: _sortOptions.map<DropdownMenuItem<String>>((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(value, style: body),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Obx(() {
            if (replyController.isLoadingReplies.value && replyController.replies.isEmpty) {
              return LoadingAnimationWidget();
            }
            if (replyController.replies.isEmpty) {
              return Text(AppHelper.translate('no_replies').toSentenceCase(), style: body);
            }
            final sortedReplies = replyController.getSortedReplies(post.acceptedAnswerId ?? '');
            return Column(
              children: [
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: sortedReplies.length,
                  separatorBuilder: (context, index) => Divider(color: Colors.grey.shade400, thickness: 0.5),
                  itemBuilder: (context, index) {
                    final reply = sortedReplies[index];
                    return FadeTransition(
                      opacity: CurvedAnimation(
                        parent: ModalRoute.of(context)!.animation ?? const AlwaysStoppedAnimation(1.0),
                        curve: Curves.easeInOut,
                      ),
                      child: AnswerItem(
                        key: ValueKey('${reply.id}-${reply.isAccepted}-${reply.isPinned}-${selectedSort.value}'),
                        reply: reply,
                        replyController: replyController,
                        userRole: userRole,
                        postAuthorId: post.authorId,
                        isPostLocked: post.isLocked,
                        onEdit: () => handleEditAnswer(reply),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                if (replyController.totalPages > 1) _buildPagination(isMobile: ResponsiveBuilder.isMobile(context)),
              ],
            );
          }),
          if (!post.isLocked) textArea(),
        ],
      );
    });
  }

  Widget voteButton({required BuildContext context, required bool isVoting, required String userVote, required VoidCallback onPressed, required String tooltipMessage, required IconData icon, required Color primary, bool isActive = false}) {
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

  String formatDate(Timestamp timestamp) {
    final dateTime = timestamp.toDate();
    final formatter = DateFormat('MMM d, yyyy \'at\' HH:mm');
    return formatter.format(dateTime);
  }

  Widget textArea() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Obx(
          () => Text(
            isEditing.value ? AppHelper.translate('edit_your_answer').toSentenceCase() : AppHelper.translate('your_answer').toSentenceCase(),
            style: body.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 8),
        CustomTextArea(
          quillController: _replyController,
          quillFocusNode: _replyFocusNode,
          contents: contents,
          entryType: entryType,
          contentImage: contentImage,
          isEditing: isEditing,
          scrollController: _scrollController,
          saveContent: saveContent,
          submit: _submitReply,
          clearEditState: clearEditState,
          editingContentIndex: editingContentIndex, // Pass the new property
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget relatedPost() {
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate('related_posts').toSentenceCase(), style: body.copyWith(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Obx(() {
            if (discussionController.relatedPosts.isEmpty) {
              return Text(AppHelper.translate('no_related_posts').toSentenceCase(), style: body);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: discussionController.relatedPosts.map((post) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    hoverColor: Colors.transparent,
                    onTap: () {
                      context.go('${AppUrl.forum}/details?id=${post.id}');
                    },
                    child: Text(
                      post.title,
                      style: body.copyWith(fontSize: 13, color: primary, fontWeight: FontWeight.w600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                );
              }).toList(),
            );
          }),
        ],
      ),
    );
  }

  Widget popularTags() => SizedBox(
    width: double.infinity,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppHelper.translate('popular_tags').toSentenceCase(), style: body.copyWith(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Obx(() {
          if (discussionController.popularTags.isEmpty) {
            return Text(AppHelper.translate('no_tags_available').toSentenceCase(), style: body);
          }
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: discussionController.popularTags.map((tagData) {
              return InkWell(
                onTap: () => context.go('${AppUrl.forum}/tags?value=${tagData['tag']}'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(tagData['tag'], style: body.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withOpacity(0.4), borderRadius: BorderRadius.circular(10)),
                        child: Text('${tagData['count']}', style: body.copyWith(fontSize: 11, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        }),
      ],
    ),
  );

  ButtonStyle textButtonStyle() => TextButton.styleFrom(
    padding: EdgeInsets.zero,
    minimumSize: Size(50, 20),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    alignment: Alignment.center,
  );
}
