import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/forum/forum_post_view_model.dart';
import 'package:skulhub/models/forum/forum_topic_model.dart';
import 'package:skulhub/models/forum/tag_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/user/user_profile.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class DiscussionController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;
  final Rxn<UserModel> author = Rxn<UserModel>(); // Changed to Rxn<UserModel> for single author
  final userVotes = RxMap<String, String>({});
  final userBookmarks = RxList(); // Post bookmarks
  final post = Rx<ForumPostModel?>(null);
  final topic = Rx<ForumTopicModel?>(null); // Store topic data
  final relatedPosts = RxList<ForumPostModel>([]); // Store related posts
  final popularTags = RxList<Map<String, dynamic>>([]); // Store popular tags with counts
  final isLoadingPost = RxBool(true);
  final RxBool isVoting = RxBool(false);
  final RxBool isBookmarking = RxBool(false);
  final RxBool isModerator = RxBool(false); // Tracks if user is a moderator
  final Map<String, DateTime> _viewTimestamps = {};
  String? postId; // Store postId for onReady

  DiscussionController({this.postId}); // Constructor to accept postId

  @override
  void onReady() {
    super.onReady();
    _fetchUserVotes();
    _fetchUserBookmarks();
    fetchPopularTags();
    if (postId != null) {
      fetchPost(postId!);
    }
  }

  Future<void> _fetchUserVotes() async {
    if (userId == null) return;
    try {
      QuerySnapshot query = await dbRefs.userProfilesRef.doc(userId).collection('votes').get();
      for (var doc in query.docs) {
        userVotes[doc.id] = doc['vote_type'] as String;
      }
    } catch (e) {
      debugPrint('Error fetching user votes: $e');
    }
  }

  Future<void> _fetchUserBookmarks() async {
    if (userId == null) return;
    try {
      DocumentSnapshot snapshot = await dbRefs.userProfilesRef.doc(userId).get();
      if (snapshot.exists) {
        UserProfileModel profile = UserProfileModel.fromFirestore(snapshot);
        userBookmarks.value = [...profile.bookmarkedPosts];
      }

      debugPrint('User bookmarks: $userBookmarks');
    } catch (e) {
      debugPrint('Error fetching user bookmarks: $e');
    }
  }

  Future<void> fetchPost(String postId) async {
    try {
      isLoadingPost.value = true;
      DocumentSnapshot postDoc = await dbRefs.forumPostsRef.doc(postId).get();
      if (!postDoc.exists) {
        post.value = null;
        topic.value = null;
        isModerator.value = false;
        relatedPosts.clear();
        isLoadingPost.value = false;
        return;
      }

      isLoadingPost.value = false; // Set loading to false right after post fetch
      post.value = ForumPostModel.fromFirestore(postDoc);

      // Fetch the post's author
      if (post.value != null && post.value!.authorId.isNotEmpty && author.value == null) {
        List<UserModel> fetchedAuthors = await UserService.getUserByListId([post.value!.authorId]);
        if (fetchedAuthors.isNotEmpty) {
          author.value = fetchedAuthors.first;
        }
      }

      // Fetch topic and related posts concurrently
      await Future.wait([
        // Fetch topic if topicId exists
        if (userId != null && post.value?.topicId != null)
          dbRefs.forumTopicRef
              .doc(post.value!.topicId)
              .get()
              .then((topicSnapshot) {
                if (topicSnapshot.exists) {
                  topic.value = ForumTopicModel.fromFirestore(topicSnapshot);
                  isModerator.value = topic.value!.moderatorIds.contains(userId);
                  debugPrint('User $userId isModerator for topic ${post.value!.topicId}: ${isModerator.value}, moderatorIds=${topic.value!.moderatorIds}');
                } else {
                  topic.value = null;
                  isModerator.value = false;
                  debugPrint('Topic ${post.value!.topicId} not found for post $postId');
                }
              })
              .catchError((e) {
                debugPrint('Error fetching topic for post $postId: $e');
                topic.value = null;
                isModerator.value = false;
              }),

        // Fetch related posts and their authors
        fetchRelatedPosts(postId, post.value?.tags ?? []),
      ]);
    } catch (e) {
      debugPrint('Error fetching post: $e');
      post.value = null;
      topic.value = null;
      isModerator.value = false;
      relatedPosts.clear();
      isLoadingPost.value = false;
    }
  }

  Future<void> fetchRelatedPosts(String currentPostId, List<String> tags, {BuildContext? context}) async {
    if (context != null && context.mounted && relatedPosts.isEmpty) {
      AppSnackbar.warning(context, AppHelper.translate('fetching_related_posts').toSentenceCase());
    }

    relatedPosts.clear();

    try {
      // First, fetch posts matching tags, excluding the current post
      Query query = dbRefs.forumPostsRef.where('id', isNotEqualTo: currentPostId).orderBy('views', descending: true).limit(10);

      if (tags.isNotEmpty) {
        query = query.where('tags', arrayContainsAny: tags);
      }

      QuerySnapshot snapshot = await query.get();
      relatedPosts.addAll(snapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList());
      debugPrint('Fetched ${relatedPosts.length} related/popular posts');

      // If fewer than 10 posts, fetch additional popular posts
      if (relatedPosts.length < 10) {
        int remainingPostsNeeded = 10 - relatedPosts.length;
        // Fetch more posts than needed to account for filtering
        Query additionalQuery = dbRefs.forumPostsRef.orderBy('views', descending: true).limit(remainingPostsNeeded + 10); // Fetch extra to ensure enough valid posts

        QuerySnapshot additionalSnapshot = await additionalQuery.get();
        // Filter out currentPostId and already included posts in the application layer
        var additionalPosts = additionalSnapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).where((post) => post.id != currentPostId && !relatedPosts.any((p) => p.id == post.id)).take(remainingPostsNeeded).toList();

        relatedPosts.addAll(additionalPosts);
        debugPrint('Added ${additionalPosts.length} popular posts, total now: ${relatedPosts.length}');
      }
    } catch (e) {
      debugPrint('Error fetching related posts: $e');
      relatedPosts.clear();
      if (context != null && context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_fetch_related_posts').toSentenceCase());
      }
    }
  }

  Future<void> fetchPopularTags({BuildContext? context}) async {
    if (context != null && context.mounted && popularTags.isEmpty) {
      AppSnackbar.warning(context, AppHelper.translate('fetching_popular_tags').toSentenceCase());
    }

    popularTags.clear();
    DateTime now = DateTime.now();
    int dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays + 1;
    String weeklyId = '${now.year}-${(dayOfYear / 7).ceil()}';
    String monthlyId = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    try {
      // Fetch weekly, monthly, and yearly tags concurrently
      final results = await Future.wait([
        // Weekly tags
        dbRefs.tagMetricsRef.where('timeframe', isEqualTo: 'weekly').where('period', isEqualTo: weeklyId).get().then((snapshot) {
          return snapshot.docs.map((doc) {
            final metric = TagMetric.fromFirestore(doc);
            return {
              'tag': metric.tag,
              'count': metric.postCount,
              'score': metric.score,
              'totalUpvotes': metric.upvotes,
              'totalViews': metric.views,
              'totalReplies': metric.replies,
            };
          }).toList();
        }),

        // Monthly tags
        dbRefs.tagMetricsRef.where('timeframe', isEqualTo: 'monthly').where('period', isEqualTo: monthlyId).get().then((snapshot) {
          return snapshot.docs.map((doc) {
            final metric = TagMetric.fromFirestore(doc);
            return {
              'tag': metric.tag,
              'count': metric.postCount,
              'score': metric.score,
              'totalUpvotes': metric.upvotes,
              'totalViews': metric.views,
              'totalReplies': metric.replies,
            };
          }).toList();
        }),

        // Yearly tags
        dbRefs.tagsRef.get().then((snapshot) {
          return snapshot.docs.map((doc) {
            final tag = TagModel.fromFirestore(doc);
            double score = ((tag.totalUpvotes * 2) + tag.totalViews + tag.totalReplies).toDouble();
            return {
              'tag': tag.id,
              'count': tag.postCount,
              'score': score,
              'totalUpvotes': tag.totalUpvotes,
              'totalViews': tag.totalViews,
              'totalReplies': tag.totalReplies,
            };
          }).toList();
        }),
      ]);

      // Combine tags, prioritizing weekly, then monthly, then yearly
      final allTags = <Map<String, dynamic>>[];
      allTags.addAll(results[0]); // Weekly
      for (var tagData in results[1]) {
        // Monthly, avoid duplicates
        if (!allTags.any((existing) => existing['tag'] == tagData['tag'])) {
          allTags.add(tagData);
        }
      }
      for (var tagData in results[2]) {
        // Yearly, avoid duplicates
        if (!allTags.any((existing) => existing['tag'] == tagData['tag'])) {
          allTags.add(tagData);
        }
      }

      // Sort by score and take top 10
      allTags.sort((a, b) => b['score'].compareTo(a['score']));
      popularTags.value = allTags.take(10).toList();
      debugPrint('Fetched ${popularTags.length} popular tags');
    } catch (e) {
      debugPrint('Error fetching popular tags: $e');
      popularTags.clear();
      if (context != null && context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_fetch_popular_tags').toSentenceCase());
      }
    }
  }

  Future<void> incrementPostViews(String postId, BuildContext context, bool hasEngaged) async {
    if (userId == null) {
      debugPrint('View skipped for post $postId: Unauthenticated user');
      return; // Skip for unauthenticated users
    }

    final now = DateTime.now();
    final viewKey = '$userId-$postId';
    final lastView = _viewTimestamps[viewKey];

    // Check local timestamp for 5-hour cooldown
    if (lastView != null && now.difference(lastView).inHours < 5) {
      debugPrint('View skipped for post $postId: Recent view within 5 hours');
      return;
    }

    // Skip if user hasn't engaged for 30 seconds
    if (!hasEngaged) {
      debugPrint('View skipped for post $postId: User has not engaged for 30 seconds');
      return;
    }

    try {
      // Check Firestore for user's view document
      final viewsRef = dbRefs.forumPostsRef.doc(postId).collection('views');
      final viewDocRef = viewsRef.doc(userId);
      final doc = await viewDocRef.get();

      // Check 5-hour cooldown from Firestore
      if (doc.exists) {
        final viewModel = ForumPostViewModel.fromFirestore(doc);
        if (now.difference(viewModel.viewedAt.toDate()).inHours < 5) {
          debugPrint('View skipped for post $postId: Firestore recent view within 5 hours');
          return;
        }
      }

      // Optimistic update
      if (post.value != null) {
        post.value = post.value!.copyWith(views: (post.value!.views ?? 0) + 1);
        debugPrint('Optimistic view increment for post $postId');
      }
      _viewTimestamps[viewKey] = now;

      // Update Firestore: Set/Update view document and increment post views
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final newView = ForumPostViewModel(
          id: userId,
          userId: userId!,
          viewedAt: Timestamp.now(),
        );
        transaction.set(viewDocRef, newView.toFirestore(), SetOptions(merge: true));
        transaction.update(dbRefs.forumPostsRef.doc(postId), {
          'views': FieldValue.increment(1),
        });
      });

      debugPrint('View incremented for post $postId by user $userId');
    } catch (e, stackTrace) {
      debugPrint('Failed to increment views for post $postId: $e\nStack trace: $stackTrace');
      // Revert optimistic update
      if (post.value != null) {
        post.value = post.value!.copyWith(views: (post.value!.views ?? 0) - 1);
      }
      _viewTimestamps.remove(viewKey);
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('failed_to_increment_views').toSentenceCase(),
        );
      }
    }
  }

  Future<void> votePost(String postId, String voteType, BuildContext context) async {
    if (userId == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('please_login_to_vote').toSentenceCase());
      }
      return;
    }

    isVoting.value = true;
    final currentPost = post.value;
    final currentVote = userVotes[postId];
    int upvotesDelta = 0;
    int downvotesDelta = 0;

    try {
      if (currentVote == null || currentVote.isEmpty) {
        if (voteType == 'upvote') {
          upvotesDelta = 1;
        } else if (voteType == 'downvote') {
          downvotesDelta = 1;
        }
      } else if (currentVote == 'upvote') {
        upvotesDelta = -1;
        if (voteType == 'downvote') {
          downvotesDelta = 1;
        }
      } else if (currentVote == 'downvote') {
        downvotesDelta = -1;
        if (voteType == 'upvote') {
          upvotesDelta = 1;
        }
      }

      if (post.value != null) {
        post.value = post.value!.copyWith(
          upvotes: post.value!.upvotes + upvotesDelta,
          downvotes: post.value!.downvotes + downvotesDelta,
        );
      }
      userVotes[postId] = currentVote == voteType ? '' : voteType;

      final postRef = dbRefs.forumPostsRef.doc(postId);
      final voteRef = dbRefs.userProfilesRef.doc(userId).collection('votes').doc(postId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        DocumentSnapshot postSnapshot = await transaction.get(postRef);
        if (!postSnapshot.exists) throw Exception('Post not found');

        transaction.update(postRef, {
          'upvotes': FieldValue.increment(upvotesDelta),
          'downvotes': FieldValue.increment(downvotesDelta),
        });

        if (currentVote == voteType) {
          transaction.delete(voteRef);
        } else {
          transaction.set(voteRef, {'vote_type': voteType});
        }
      });
    } catch (e) {
      debugPrint('Error voting on post: $e');
      if (post.value != null) {
        post.value = post.value!.copyWith(
          upvotes: post.value!.upvotes - upvotesDelta,
          downvotes: post.value!.downvotes + downvotesDelta,
        );
      }
      userVotes[postId] = currentVote ?? '';
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('failed_to_vote').toSentenceCase(),
        );
      }
    } finally {
      isVoting.value = false;
    }
  }

  Future<void> togglePostBookmark(String postId, bool isBookmarked, BuildContext context) async {
    if (userId == null) {
      if (context.mounted) {
        AppSnackbar.show(context, title: AppHelper.translate('login_required').toSentenceCase(), message: AppHelper.translate('please_login_to_bookmark').toSentenceCase(), type: ContentType.failure);
      }
      return;
    }

    isBookmarking.value = true;
    final currentBookmarks = post.value?.bookmarks ?? 0;
    final bookmarkDelta = isBookmarked ? -1 : 1;

    try {
      if (post.value != null) {
        post.value = post.value!.copyWith(bookmarks: currentBookmarks + bookmarkDelta);
      }
      if (isBookmarked) {
        userBookmarks.remove(postId);
      } else {
        userBookmarks.add(postId);
      }

      final postRef = dbRefs.forumPostsRef.doc(postId);
      final userProfileRef = dbRefs.userProfilesRef.doc(userId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        DocumentSnapshot postSnapshot = await transaction.get(postRef);
        if (!postSnapshot.exists) throw Exception('Post not found');

        DocumentSnapshot profileSnapshot = await transaction.get(userProfileRef);
        List<String> bookmarkedPosts = profileSnapshot.exists ? List<String>.from((profileSnapshot.data() as Map<String, dynamic>)['bookmarked_posts'] ?? []) : [];

        transaction.update(postRef, {
          'bookmarks': FieldValue.increment(bookmarkDelta),
        });

        if (isBookmarked) {
          bookmarkedPosts.remove(postId);
        } else {
          if (!bookmarkedPosts.contains(postId)) {
            bookmarkedPosts.add(postId);
          }
        }

        transaction.update(userProfileRef, {
          'bookmarked_posts': bookmarkedPosts,
          'updated_at': Timestamp.now(),
        });
      });
    } catch (e) {
      debugPrint('Error toggling post bookmark: $e');
      if (post.value != null) {
        post.value = post.value!.copyWith(bookmarks: currentBookmarks);
      }
      if (!isBookmarked) {
        userBookmarks.remove(postId);
      } else {
        userBookmarks.add(postId);
      }

      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('failed_to_toggle_bookmark').toSentenceCase(),
        );
      }
    } finally {
      isBookmarking.value = false;
    }
  }

  Future<void> addWatchedTags(List<String> tags, BuildContext context) async {
    if (userId == null || tags.isEmpty) return;

    try {
      final userProfileRef = dbRefs.userProfilesRef.doc(userId);
      DocumentSnapshot profileSnapshot = await userProfileRef.get();
      List<String> currentWatchedTags = profileSnapshot.exists ? List<String>.from((profileSnapshot.data() as Map<String, dynamic>)['watched_tags'] ?? []) : [];

      final newTags = tags.where((tag) => !currentWatchedTags.contains(tag)).toList();
      final updatedTags = [...newTags, ...currentWatchedTags];

      if (updatedTags.length > 100) {
        updatedTags.removeRange(100, updatedTags.length);
      }

      await userProfileRef.set({
        'watched_tags': updatedTags,
        'updated_at': Timestamp.now(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error updating watched tags: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_update_watched_tags').toSentenceCase());
      }
    }
  }

  Future<void> toggleLockPost(String postId, bool isLocked, BuildContext context) async {
    if (userId == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('please_login_to_lock').toSentenceCase());
      }
      return;
    }

    final userRole = userController.userData.value?.role ?? 'student';
    bool isAuthorized = userRole == 'admin';

    // Check if user is in moderatorIds using stored topic
    if (!isAuthorized) {
      if (topic.value == null || post.value?.topicId == null) {
        debugPrint('No topic data available for post $postId');
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('no_topic_associated').toSentenceCase());
        }
        return;
      }

      isAuthorized = topic.value!.moderatorIds.contains(userId);
      debugPrint('User $userId authorization check for topic ${post.value!.topicId}: isAuthorized=$isAuthorized, moderatorIds=${topic.value!.moderatorIds}');
    }

    if (!isAuthorized) {
      debugPrint('User $userId not authorized to lock post $postId: role=$userRole');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('not_authorized_to_lock').toSentenceCase());
      }
      return;
    }

    try {
      final postRef = dbRefs.forumPostsRef.doc(postId);

      // Optimistic update
      if (post.value != null) {
        post.value = post.value!.copyWith(isLocked: isLocked);
        debugPrint('Optimistic update for post $postId: isLocked=$isLocked');
      }

      // Update Firestore
      await postRef.set(
        {
          'is_locked': isLocked,
          'updated_at': Timestamp.now(),
        },
        SetOptions(merge: true),
      );

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate(isLocked ? 'post_locked' : 'post_unlocked').toSentenceCase());
      }
    } catch (e, stackTrace) {
      debugPrint('Error toggling lock status for post $postId: $e\nStack trace: $stackTrace');
      // Revert optimistic update
      if (post.value != null) {
        post.value = post.value!.copyWith(isLocked: !isLocked);
      }
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_toggle_lock').toSentenceCase());
      }
    }
  }

  UserModel? getAuthorById(String authorId) {
    return author.value?.id == authorId ? author.value : null;
  }
}
