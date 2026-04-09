import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:easy_separator/easy_separator.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_answer_model.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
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
  final ScrollController _scrollController = ScrollController();

  final contents = RxList<Map<String, dynamic>>([]);
  final hasEngaged = RxBool(false);
  final selectedSort = RxString('Highest score');
  final List<String> _sortOptions = ['Highest score', 'Oldest', 'Newest'];
  final int _answersPerPage = 10;

  // UPDATED: Track if AppBar title should be shown
  final showAppBarTitle = RxBool(false);

  final isEditing = RxBool(false);
  final editingAnswerId = RxnString();
  Timer? _engagementTimer;

  // Visual Getters
  Color get primary => Theme.of(context).colorScheme.primary;
  Color get surface => Theme.of(context).colorScheme.surface;
  Color get cardColor => Theme.of(context).cardColor;
  Color get textMuted => Theme.of(context).textTheme.bodySmall!.color!.withOpacity(0.6);
  TextStyle get body => Theme.of(context).textTheme.bodySmall!;

  // Dynamic decoration based on device
  BoxDecoration _getCardDecoration(bool isMobile) {
    if (isMobile) {
      // Clean, flat look for mobile
      return const BoxDecoration(
        color: Colors.transparent,
      );
    }
    // Card look for desktop
    return BoxDecoration(
      color: cardColor,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.05)),
      boxShadow: [
        BoxShadow(
          color: Theme.of(context).shadowColor.withOpacity(0.04),
          blurRadius: 20,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    discussionController = Get.put(DiscussionController(postId: widget.postId), tag: widget.postId);
    replyController = Get.put(
      ReplyController(postId: widget.postId, limit: _answersPerPage),
      tag: widget.postId,
    );

    // UPDATED: Add listener to toggle app bar title on scroll
    _scrollController.addListener(() {
      if (_scrollController.hasClients) {
        // Show title if scrolled past 100 pixels (approx height of header title area)
        bool shouldShow = _scrollController.offset > 100;
        if (showAppBarTitle.value != shouldShow) {
          showAppBarTitle.value = shouldShow;
        }
      }
    });

    _engagementTimer = Timer(const Duration(seconds: 30), () {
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
    contents.clear();
  }

  String _formatViews(int views) => views >= 1000000
      ? '${(views / 1000000).toStringAsFixed(1)}m'
      : views >= 1000
      ? '${(views / 1000).toStringAsFixed(1)}k'
      : '$views';

  String _timeAgo(Timestamp timestamp) {
    final difference = DateTime.now().difference(timestamp.toDate());
    if (difference.inDays > 365) {
      return '${(difference.inDays / 365).floor()}y ago';
    }
    if (difference.inDays > 30) {
      return '${(difference.inDays / 30).floor()}mo ago';
    }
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
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_toggle_follow').toSentenceCase());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (hasEngaged.value) {
        discussionController.incrementPostViews(widget.postId, context, hasEngaged.value);
      }
      _engagementTimer?.cancel();
      _scrollController.dispose();
      Get.delete<DiscussionController>(tag: widget.postId);
      Get.delete<ReplyController>(tag: widget.postId);
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final Color scaffoldBg = isMobile ? Theme.of(context).cardColor : Theme.of(context).scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: Obx(() {
        if (discussionController.post.value != null && discussionController.post.value!.tags.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              discussionController.addWatchedTags(discussionController.post.value!.tags, context);
            }
          });
        }

        return CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverAppBar(
              backgroundColor: scaffoldBg,
              surfaceTintColor: Colors.transparent,
              floating: true,
              pinned: false, // User requested floating behavior
              centerTitle: true,
              elevation: 0,
              automaticallyImplyLeading: false,
              titleSpacing: 0,
              leadingWidth: 48,
              leading: IconButton(
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppUrl.forum);
                  }
                },
                icon: Icon(Remix.close_line, color: Theme.of(context).colorScheme.onSurface, size: 28),
                tooltip: AppHelper.translate('close').toTitleCase(),
              ),
              // UPDATED: Title appears only when scrolled
              title: Obx(
                () => AnimatedOpacity(
                  opacity: showAppBarTitle.value ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Text(
                      discussionController.post.value?.title ?? '',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 16, fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ResponsiveBuilder(
                mobileBuilder: (context, constraints) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        buildContent(),
                        const SizedBox(height: 10),
                        if (!discussionController.isLoadingPost.value) ...[
                          _buildSidebarCard(child: relatedPost()),
                          const SizedBox(height: 10),
                          _buildSidebarCard(child: popularTags()),
                          const SizedBox(height: 40),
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
                        const SizedBox(width: 24),
                        SizedBox(
                          width: 340,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSidebarCard(child: relatedPost()),
                              const SizedBox(height: 24),
                              _buildSidebarCard(child: popularTags()),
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
      }),
    );
  }

  Widget _buildSidebarCard({required Widget child}) {
    final isMobile = ResponsiveBuilder.isMobile(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      decoration: _getCardDecoration(isMobile),
      child: child,
    );
  }

  Widget buildContent() {
    String userRole = Get.find<UserController>().userData.value?.role ?? 'student';
    final userId = discussionController.userId;
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    final double contentFontSize = isMobile ? 13.0 : 14.0;

    return Obx(() {
      if (discussionController.isLoadingPost.value) {
        return const SizedBox(height: 300, child: LoadingAnimationWidget());
      }
      if (discussionController.post.value == null) {
        return SizedBox(
          height: 300,
          child: Center(child: Text(AppHelper.translate('post_not_found').toSentenceCase(), style: body)),
        );
      }

      final post = discussionController.post.value!;
      final isAuthor = userId == post.authorId;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(isMobile ? 12 : 24),
            decoration: _getCardDecoration(isMobile),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPostHeader(post),

                SizedBox(height: isMobile ? 10 : 15),
                Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor),
                SizedBox(height: isMobile ? 10 : 15),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildVoteColumn(post),
                    SizedBox(width: isMobile ? 12 : 20),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ...post.body.map(
                            (content) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: CustomContentWidget(
                                data: content,
                                fontSize: contentFontSize,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: post.tags.map((tag) => _buildTagChip(tag)).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 30),
                _buildFooterActions(post, isAuthor, userRole),
              ],
            ),
          ),
          SizedBox(height: isMobile ? 12 : 24),
          _buildAnswersSection(post, userRole),
          if (!post.isLocked) textArea(),
        ],
      );
    });
  }

  Widget _buildPostHeader(ForumPostModel post) {
    final bool isMobile = ResponsiveBuilder.isMobile(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          post.title,
          style: body.copyWith(fontSize: isMobile ? 18 : 22, fontWeight: FontWeight.w700, height: 1.3),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _buildMetaChip(EvaIcons.clockOutline, 'Asked ${_timeAgo(post.createdAt ?? Timestamp.now())}'),
              const SizedBox(width: 16),
              _buildMetaChip(EvaIcons.refreshOutline, 'Modified ${_timeAgo((post.updatedAt ?? post.createdAt) ?? Timestamp.now())}'),
              const SizedBox(width: 16),
              _buildMetaChip(EvaIcons.eyeOutline, '${_formatViews(post.views ?? 0)} views'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVoteColumn(ForumPostModel post) {
    final userVote = discussionController.userVotes[post.id];
    return Column(
      children: [
        voteButton(
          context: context,
          isVoting: discussionController.isVoting.value,
          userVote: 'upvote',
          primary: primary,
          isActive: userVote == 'upvote',
          tooltipMessage: AppHelper.translate('upvote_question').toSentenceCase(),
          icon: EvaIcons.arrowUp,
          onPressed: () => discussionController.votePost(post.id!, 'upvote', context),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            '${post.upvotes - post.downvotes}',
            style: body.copyWith(fontSize: 18, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
          ),
        ),
        voteButton(
          context: context,
          isVoting: discussionController.isVoting.value,
          userVote: 'downvote',
          primary: primary,
          isActive: userVote == 'downvote',
          tooltipMessage: AppHelper.translate('downvote_question').toSentenceCase(),
          icon: EvaIcons.arrowDown,
          onPressed: () => discussionController.votePost(post.id!, 'downvote', context),
        ),
        const SizedBox(height: 16),
        Obx(
          () => IconButton(
            icon: Icon(
              discussionController.userBookmarks.contains(post.id) ? EvaIcons.bookmark : EvaIcons.bookmarkOutline,
              size: 24,
              color: discussionController.userBookmarks.contains(post.id) ? primary : textMuted,
            ),
            onPressed: discussionController.isBookmarking.value ? null : () => discussionController.togglePostBookmark(post.id!, discussionController.userBookmarks.contains(post.id), context),
            tooltip: discussionController.userBookmarks.contains(post.id) ? AppHelper.translate('remove_bookmark').toSentenceCase() : AppHelper.translate('bookmark').toSentenceCase(),
            style: IconButton.styleFrom(padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          ),
        ),
      ],
    );
  }

  Widget _buildFooterActions(ForumPostModel post, bool isAuthor, String userRole) {
    return Builder(
      builder: (context) {
        final actionButtons = [
          _buildMinimalActionButton(
            icon: EvaIcons.undoOutline,
            label: 'Share',
            color: Colors.blueAccent,
            onPressed: _sharePost,
          ),
          if (isAuthor)
            _buildMinimalActionButton(
              icon: EvaIcons.editOutline,
              label: 'Edit',
              color: Colors.orange,
              onPressed: () => AppRoutes.pushScreen(
                context: context,
                child: PostFormScreen(postId: widget.postId),
              ),
            ),
          _buildMinimalActionButton(
            icon: EvaIcons.bellOutline,
            label: 'Follow',
            color: Colors.teal,
            onPressed: _followPost,
          ),
          if (userRole == 'admin' || discussionController.isModerator.value)
            _buildMinimalActionButton(
              icon: post.isLocked ? EvaIcons.lock : EvaIcons.unlockOutline,
              label: post.isLocked ? 'Locked' : 'Lock',
              color: Colors.redAccent,
              onPressed: () => discussionController.toggleLockPost(post.id!, !post.isLocked, context),
            ),
        ];

        if (ResponsiveBuilder.isMobile(context)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(children: actionButtons),
              ),
              const SizedBox(height: 20),
              Align(alignment: Alignment.centerRight, child: _buildAuthorCard(post.createdAt ?? Timestamp.now())),
            ],
          );
        } else {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Wrap(spacing: 8, runSpacing: 8, children: actionButtons)),
              _buildAuthorCard(post.createdAt ?? Timestamp.now()),
            ],
          );
        }
      },
    );
  }

  Widget _buildAnswersSection(ForumPostModel post, String userRole) {
    final bool isMobile = ResponsiveBuilder.isMobile(context);

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Padding(
              padding: EdgeInsets.only(left: isMobile ? 12.0 : 0),
              child: Obx(() => Text('${replyController.totalAnswers.value} Answers', style: body.copyWith(fontSize: 18, fontWeight: FontWeight.bold))),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: isMobile ? Colors.transparent : cardColor,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                boxShadow: isMobile ? [] : [BoxShadow(color: Theme.of(context).shadowColor.withOpacity(0.03), blurRadius: 10)],
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: selectedSort.value,
                  icon: Icon(EvaIcons.chevronDown, size: 20, color: primary),
                  style: body.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                  dropdownColor: cardColor,
                  isDense: true,
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      selectedSort.value = newValue;
                      replyController.setSortOption(newValue);
                      replyController.fetchReplies(widget.postId, page: 1, limit: _answersPerPage);
                    }
                  },
                  items: _sortOptions.map((String value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Obx(() {
          if (replyController.isLoadingReplies.value && replyController.replies.isEmpty) return const LoadingAnimationWidget();
          if (replyController.replies.isEmpty) {
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(40),
              decoration: _getCardDecoration(isMobile).copyWith(
                color: Colors.transparent,
                border: Border.all(style: BorderStyle.none),
                boxShadow: [],
              ),
              child: Center(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Theme.of(context).disabledColor.withOpacity(0.1), shape: BoxShape.circle),
                      child: Icon(EvaIcons.messageCircleOutline, size: 32, color: Theme.of(context).disabledColor),
                    ),
                    const SizedBox(height: 12),
                    Text(AppHelper.translate('no_replies').toSentenceCase(), style: body.copyWith(color: textMuted)),
                  ],
                ),
              ),
            );
          }
          final sortedReplies = replyController.getSortedReplies(post.acceptedAnswerId ?? '');
          return Column(
            children: [
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                itemCount: sortedReplies.length,
                separatorBuilder: (context, index) {
                  if (isMobile) {
                    return Divider(height: 16, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.05));
                  }
                  return const SizedBox(height: 16);
                },
                itemBuilder: (context, index) {
                  final reply = sortedReplies[index];
                  return Container(
                    padding: EdgeInsets.all(isMobile ? 12 : 20),
                    decoration: _getCardDecoration(isMobile),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: AnswerItem(
                        key: ValueKey('${reply.id}-${reply.isAccepted}-${reply.isPinned}-${selectedSort.value}'),
                        reply: reply,
                        replyController: replyController,
                        userRole: userRole,
                        postAuthorId: post.authorId,
                        isPostLocked: post.isLocked,
                        onEdit: () => handleEditAnswer(reply),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
              if (replyController.totalPages > 1) Center(child: _buildPagination(isMobile: isMobile)),
            ],
          );
        }),
      ],
    );
  }

  // --- Helpers ---

  Widget _buildMetaChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: textMuted),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(color: textMuted, fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildTagChip(String tag) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.go('${AppUrl.forum}/tags?value=$tag'),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondary.withOpacity(0.08),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '#$tag',
            style: body.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.secondary),
          ),
        ),
      ),
    );
  }

  Widget _buildMinimalActionButton({required IconData icon, required String label, required Color color, required VoidCallback onPressed}) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.8)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthorCard(Timestamp createdAt) {
    return Obx(
      () => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                discussionController.author.value?.name ?? 'Unknown',
                style: body.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: Theme.of(context).textTheme.bodyLarge?.color),
              ),
              const SizedBox(height: 2),
              Text('Asked ${formatDate(createdAt)}', style: body.copyWith(fontSize: 11, color: textMuted)),
            ],
          ),
          const SizedBox(width: 12),
          ImageWidget(
            bgColor: AppHelper.getBgImageColor(discussionController.author.value?.id),
            initial: AppHelper.getInitials(discussionController.author.value?.name),
            imageUrl: discussionController.author.value?.image ?? '',
            width: 40,
            height: 40,
            borderRadius: 20,
          ),
        ],
      ),
    );
  }

  Widget voteButton({required BuildContext context, required bool isVoting, required String userVote, required VoidCallback onPressed, required String tooltipMessage, required IconData icon, required Color primary, bool isActive = false}) {
    return InkWell(
      onTap: isVoting ? null : onPressed,
      borderRadius: BorderRadius.circular(30),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isActive ? primary.withOpacity(0.1) : Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(color: isActive ? primary.withOpacity(0.3) : Colors.transparent),
        ),
        child: Tooltip(
          message: tooltipMessage,
          child: Icon(icon, size: 28, color: isActive ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
      ),
    );
  }

  Widget textArea() {
    final bool isMobile = ResponsiveBuilder.isMobile(context);
    return Container(
      margin: EdgeInsets.symmetric(vertical: isMobile ? 12 : 24),
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      decoration: _getCardDecoration(isMobile),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: primary.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Icon(EvaIcons.edit2Outline, color: primary, size: 20),
              ),
              const SizedBox(width: 12),
              Obx(() => Text(isEditing.value ? AppHelper.translate('edit_your_answer').toSentenceCase() : AppHelper.translate('your_answer').toSentenceCase(), style: body.copyWith(fontSize: 16, fontWeight: FontWeight.w700))),
            ],
          ),
          const SizedBox(height: 20),
          CustomTextArea(
            contents: contents,
            isEditing: isEditing,
            onSaveContent: (content) async => debugPrint('Content saved: $content'),
            submit: () async {
              if (contents.isEmpty) return;
              try {
                if (isEditing.value && editingAnswerId.value != null) {
                  await replyController.editReply(answerId: editingAnswerId.value!, postId: widget.postId, replyBody: contents.toList(), context: context);
                  clearEditState();
                } else {
                  await replyController.submitReply(postId: widget.postId, replyBody: contents.toList(), context: context);
                }
                contents.clear();
                replyController.fetchReplies(widget.postId, page: 1, limit: _answersPerPage);
              } catch (e) {
                if (context.mounted) AppSnackbar.error(context, AppHelper.translate('failed_to_submit_reply').toSentenceCase());
              }
            },
            hintText: AppHelper.translate('type_your_answer_here'),
          ),
        ],
      ),
    );
  }

  Widget relatedPost() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: Colors.blueAccent.withOpacity(0.1), shape: BoxShape.circle),
              child: const Icon(EvaIcons.link2Outline, color: Colors.blueAccent, size: 16),
            ),
            const SizedBox(width: 10),
            Text(AppHelper.translate('related_posts').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ],
        ),
        const SizedBox(height: 24),
        Obx(() {
          if (discussionController.relatedPosts.isEmpty) return Text(AppHelper.translate('no_related_posts').toSentenceCase(), style: body.copyWith(color: textMuted));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: discussionController.relatedPosts.asMap().entries.map((entry) {
              final post = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: InkWell(
                  onTap: () => context.go('${AppUrl.forum}/details?id=${post.id}'),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(EvaIcons.arrowRight, size: 20, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          post.title,
                          style: body.copyWith(fontSize: 13, fontWeight: FontWeight.w500, height: 1.4),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        }),
      ],
    );
  }

  Widget popularTags() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: Colors.purple.withOpacity(0.1), shape: BoxShape.circle),
            child: const Icon(EvaIcons.hashOutline, color: Colors.purple, size: 16),
          ),
          const SizedBox(width: 10),
          Text(AppHelper.translate('popular_tags').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ],
      ),
      const SizedBox(height: 20),
      Obx(() {
        if (discussionController.popularTags.isEmpty) return Text(AppHelper.translate('no_tags_available').toSentenceCase(), style: body.copyWith(color: textMuted));
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: discussionController.popularTags.map((tagData) {
            return InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => context.go('${AppUrl.forum}/tags?value=${tagData['tag']}'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondary.withOpacity(0.08), borderRadius: BorderRadius.circular(20)),
                child: Text(
                  '#${tagData['tag']}',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.w700),
                ),
              ),
            );
          }).toList(),
        );
      }),
    ],
  );

  Widget _buildPagination({required bool isMobile}) {
    return Obx(
      () => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: replyController.currentPage.value > 1 ? () => replyController.fetchReplies(widget.postId, page: replyController.currentPage.value - 1, limit: _answersPerPage) : null,
            icon: const Icon(EvaIcons.chevronLeft),
            color: primary,
            disabledColor: Colors.grey.shade300,
          ),
          if (!isMobile) _buildPageNumbers(),
          if (isMobile) Text('${replyController.currentPage.value} / ${replyController.totalPages.value}', style: body),
          IconButton(
            onPressed: replyController.currentPage.value < replyController.totalPages.value ? () => replyController.fetchReplies(widget.postId, page: replyController.currentPage.value + 1, limit: _answersPerPage) : null,
            icon: const Icon(EvaIcons.chevronRight),
            color: primary,
            disabledColor: Colors.grey.shade300,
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
    if (endPage == totalPages) startPage = (endPage - maxVisiblePages + 1).clamp(1, totalPages);

    if (startPage > 1) {
      pageButtons.add(_buildPageButton(1));
      if (startPage > 2) pageButtons.add(const Text('...', style: TextStyle(color: Colors.grey)));
    }
    for (int i = startPage; i <= endPage; i++) {
      pageButtons.add(_buildPageButton(i));
    }
    if (endPage < totalPages) {
      if (endPage < totalPages - 1) pageButtons.add(const Text('...', style: TextStyle(color: Colors.grey)));
      pageButtons.add(_buildPageButton(totalPages));
    }
    return Row(children: pageButtons);
  }

  Widget _buildPageButton(int page) {
    return Obx(() {
      bool isSelected = replyController.currentPage.value == page;
      return InkWell(
        onTap: () => replyController.fetchReplies(widget.postId, page: page, limit: _answersPerPage),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: isSelected ? primary : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: isSelected ? null : Border.all(color: Colors.grey.shade300),
          ),
          alignment: Alignment.center,
          child: Text(
            page.toString(),
            style: body.copyWith(fontSize: 13, color: isSelected ? Colors.white : Colors.black87, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
          ),
        ),
      );
    });
  }

  void _scrollToAnswerForm() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      double bottomPosition = _scrollController.position.maxScrollExtent;
      _scrollController.animateTo(bottomPosition < 0 ? 0 : bottomPosition, duration: const Duration(milliseconds: 500), curve: Curves.easeInOut);
    });
  }

  String formatDate(Timestamp timestamp) {
    final dateTime = timestamp.toDate();
    final formatter = DateFormat('MMM d, yyyy \'at\' HH:mm');
    return formatter.format(dateTime);
  }
}
