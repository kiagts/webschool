// discussion_controller.dart
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/forum/forum_post_view_model.dart';
import 'package:skulhub/models/forum/forum_topic_model.dart';
import 'package:skulhub/models/forum/tag_model.dart';
import 'package:skulhub/models/user/user_profile.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class DiscussionController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;

  final userVotes = RxMap<String, String>({});
  final userBookmarks = RxList();
  final post = Rx<ForumPostModel?>(null);
  final topic = Rx<ForumTopicModel?>(null);
  final relatedPosts = RxList<ForumPostModel>([]);
  final popularTags = RxList<Map<String, dynamic>>([]);

  // Reaktif state untuk data pembuat yang mutakhir (Stale-While-Revalidate)
  final latestAuthorName = ''.obs;
  final latestAuthorAvatar = ''.obs;

  final isLoadingPost = RxBool(true);
  final RxBool isVoting = RxBool(false);
  final RxBool isBookmarking = RxBool(false);
  final RxBool isModerator = RxBool(false);

  final Map<String, DateTime> _viewTimestamps = {};
  String? postId;

  DiscussionController({this.postId});

  @override
  void onReady() {
    super.onReady();
    // Jalankan semua data pendukung di latar belakang (Lazy Load)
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

      // 1. PRIORITAS UTAMA: Set data post & Placeholder Denormalisasi
      post.value = ForumPostModel.fromFirestore(postDoc);
      latestAuthorName.value = post.value!.authorName;
      latestAuthorAvatar.value = post.value!.authorAvatar ?? '';

      // Matikan loading agar UI langsung tampil instan!
      isLoadingPost.value = false;

      // 2. BACKGROUND TASKS: Fetch Data Segar & Komponen Pendukung
      _fetchFreshAuthorData(post.value!.authorId);
      if (post.value?.topicId != null) {
        _fetchTopicData(post.value!.topicId);
      }
      fetchRelatedPosts(postId, post.value?.tags ?? []);
    } catch (e) {
      debugPrint('Error fetching post: $e');
      post.value = null;
      topic.value = null;
      isModerator.value = false;
      relatedPosts.clear();
      isLoadingPost.value = false;
    }
  }

  // Fetch profil asli user dari database (Bukan dari loop, hanya 1 query)
  Future<void> _fetchFreshAuthorData(String authorId) async {
    try {
      DocumentSnapshot userDoc = await dbRefs.userRef.doc(authorId).get();
      if (userDoc.exists) {
        final userData = userDoc.data() as Map<String, dynamic>;

        // Timpa nilai placeholder dengan data mutakhir. UI akan otomatis merender ulang bagian namanya saja.
        latestAuthorName.value = userData['name'] ?? latestAuthorName.value;
        latestAuthorAvatar.value = userData['image'] ?? latestAuthorAvatar.value;
      }
    } catch (e) {
      debugPrint('Error fetching fresh author data: $e');
    }
  }

  // Dipisah agar berjalan asinkron di background tanpa menghambat post utama
  Future<void> _fetchTopicData(String topicId) async {
    if (userId == null) return;
    try {
      DocumentSnapshot topicSnapshot = await dbRefs.forumTopicRef.doc(topicId).get();
      if (topicSnapshot.exists) {
        topic.value = ForumTopicModel.fromFirestore(topicSnapshot);
        isModerator.value = topic.value!.moderatorIds.contains(userId);
      } else {
        topic.value = null;
        isModerator.value = false;
      }
    } catch (e) {
      debugPrint('Error fetching topic for background mod check: $e');
      topic.value = null;
      isModerator.value = false;
    }
  }

  Future<void> fetchRelatedPosts(String currentPostId, List<String> tags, {BuildContext? context}) async {
    relatedPosts.clear();

    try {
      Query query = dbRefs.forumPostsRef.where('id', isNotEqualTo: currentPostId).orderBy('views', descending: true).limit(10);
      if (tags.isNotEmpty) query = query.where('tags', arrayContainsAny: tags);

      QuerySnapshot snapshot = await query.get();
      relatedPosts.addAll(snapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList());

      if (relatedPosts.length < 10) {
        int remainingPostsNeeded = 10 - relatedPosts.length;
        Query additionalQuery = dbRefs.forumPostsRef.orderBy('views', descending: true).limit(remainingPostsNeeded + 10);
        QuerySnapshot additionalSnapshot = await additionalQuery.get();

        var additionalPosts = additionalSnapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).where((post) => post.id != currentPostId && !relatedPosts.any((p) => p.id == post.id)).take(remainingPostsNeeded).toList();

        relatedPosts.addAll(additionalPosts);
      }
    } catch (e) {
      debugPrint('Error fetching related posts: $e');
      relatedPosts.clear();
    }
  }

  Future<void> fetchPopularTags({BuildContext? context}) async {
    popularTags.clear();
    DateTime now = DateTime.now();
    int dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays + 1;
    String weeklyId = '${now.year}-${(dayOfYear / 7).ceil()}';
    String monthlyId = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    try {
      final results = await Future.wait([
        dbRefs.tagMetricsRef.where('timeframe', isEqualTo: 'weekly').where('period', isEqualTo: weeklyId).get().then((snapshot) {
          return snapshot.docs.map((doc) {
            final metric = TagMetric.fromFirestore(doc);
            return {'tag': metric.tag, 'count': metric.postCount, 'score': metric.score, 'totalUpvotes': metric.upvotes, 'totalViews': metric.views, 'totalReplies': metric.replies};
          }).toList();
        }),
        dbRefs.tagMetricsRef.where('timeframe', isEqualTo: 'monthly').where('period', isEqualTo: monthlyId).get().then((snapshot) {
          return snapshot.docs.map((doc) {
            final metric = TagMetric.fromFirestore(doc);
            return {'tag': metric.tag, 'count': metric.postCount, 'score': metric.score, 'totalUpvotes': metric.upvotes, 'totalViews': metric.views, 'totalReplies': metric.replies};
          }).toList();
        }),
        dbRefs.tagsRef.get().then((snapshot) {
          return snapshot.docs.map((doc) {
            final tag = TagModel.fromFirestore(doc);
            double score = ((tag.totalUpvotes * 2) + tag.totalViews + tag.totalReplies).toDouble();
            return {'tag': tag.id, 'count': tag.postCount, 'score': score, 'totalUpvotes': tag.totalUpvotes, 'totalViews': tag.totalViews, 'totalReplies': tag.totalReplies};
          }).toList();
        }),
      ]);

      final allTags = <Map<String, dynamic>>[];
      allTags.addAll(results[0]);
      for (var tagData in results[1]) {
        if (!allTags.any((existing) => existing['tag'] == tagData['tag'])) allTags.add(tagData);
      }
      for (var tagData in results[2]) {
        if (!allTags.any((existing) => existing['tag'] == tagData['tag'])) allTags.add(tagData);
      }

      allTags.sort((a, b) => b['score'].compareTo(a['score']));
      popularTags.value = allTags.take(10).toList();
    } catch (e) {
      debugPrint('Error fetching popular tags: $e');
      popularTags.clear();
    }
  }

  Future<void> incrementPostViews(String postId, BuildContext context, bool hasEngaged) async {
    if (userId == null) return;
    final now = DateTime.now();
    final viewKey = '$userId-$postId';
    final lastView = _viewTimestamps[viewKey];

    if (lastView != null && now.difference(lastView).inHours < 5) return;
    if (!hasEngaged) return;

    try {
      final viewsRef = dbRefs.forumPostsRef.doc(postId).collection('views');
      final viewDocRef = viewsRef.doc(userId);
      final doc = await viewDocRef.get();

      if (doc.exists) {
        final viewModel = ForumPostViewModel.fromFirestore(doc);
        if (now.difference(viewModel.viewedAt.toDate()).inHours < 5) return;
      }

      if (post.value != null) {
        post.value = post.value!.copyWith(views: (post.value!.views ?? 0) + 1);
      }
      _viewTimestamps[viewKey] = now;

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final newView = ForumPostViewModel(id: userId, userId: userId!, viewedAt: Timestamp.now());
        transaction.set(viewDocRef, newView.toFirestore(), SetOptions(merge: true));
        transaction.update(dbRefs.forumPostsRef.doc(postId), {'views': FieldValue.increment(1)});
      });
    } catch (e) {
      debugPrint('Failed to increment views: $e');
      if (post.value != null) post.value = post.value!.copyWith(views: (post.value!.views ?? 0) - 1);
      _viewTimestamps.remove(viewKey);
    }
  }

  Future<void> votePost(String postId, String voteType, BuildContext context) async {
    if (userId == null) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('please_login_to_vote').toSentenceCase());
      return;
    }
    isVoting.value = true;
    final currentVote = userVotes[postId];
    int upvotesDelta = 0;
    int downvotesDelta = 0;

    try {
      if (currentVote == null || currentVote.isEmpty) {
        if (voteType == 'upvote')
          upvotesDelta = 1;
        else if (voteType == 'downvote')
          downvotesDelta = 1;
      } else if (currentVote == 'upvote') {
        upvotesDelta = -1;
        if (voteType == 'downvote') downvotesDelta = 1;
      } else if (currentVote == 'downvote') {
        downvotesDelta = -1;
        if (voteType == 'upvote') upvotesDelta = 1;
      }

      if (post.value != null) {
        post.value = post.value!.copyWith(upvotes: post.value!.upvotes + upvotesDelta, downvotes: post.value!.downvotes + downvotesDelta);
      }
      userVotes[postId] = currentVote == voteType ? '' : voteType;

      final postRef = dbRefs.forumPostsRef.doc(postId);
      final voteRef = dbRefs.userProfilesRef.doc(userId).collection('votes').doc(postId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        transaction.update(postRef, {'upvotes': FieldValue.increment(upvotesDelta), 'downvotes': FieldValue.increment(downvotesDelta)});
        if (currentVote == voteType)
          transaction.delete(voteRef);
        else
          transaction.set(voteRef, {'vote_type': voteType});
      });
    } catch (e) {
      debugPrint('Error voting on post: $e');
      if (post.value != null) post.value = post.value!.copyWith(upvotes: post.value!.upvotes - upvotesDelta, downvotes: post.value!.downvotes + downvotesDelta);
      userVotes[postId] = currentVote ?? '';
    } finally {
      isVoting.value = false;
    }
  }

  Future<void> togglePostBookmark(String postId, bool isBookmarked, BuildContext context) async {
    if (userId == null) return;
    isBookmarking.value = true;
    final currentBookmarks = post.value?.bookmarks ?? 0;
    final bookmarkDelta = isBookmarked ? -1 : 1;

    try {
      if (post.value != null) post.value = post.value!.copyWith(bookmarks: currentBookmarks + bookmarkDelta);
      if (isBookmarked)
        userBookmarks.remove(postId);
      else
        userBookmarks.add(postId);

      final postRef = dbRefs.forumPostsRef.doc(postId);
      final userProfileRef = dbRefs.userProfilesRef.doc(userId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        DocumentSnapshot profileSnapshot = await transaction.get(userProfileRef);
        List<String> bookmarkedPosts = profileSnapshot.exists ? List<String>.from((profileSnapshot.data() as Map<String, dynamic>)['bookmarked_posts'] ?? []) : [];
        transaction.update(postRef, {'bookmarks': FieldValue.increment(bookmarkDelta)});

        if (isBookmarked)
          bookmarkedPosts.remove(postId);
        else if (!bookmarkedPosts.contains(postId))
          bookmarkedPosts.add(postId);

        transaction.update(userProfileRef, {'bookmarked_posts': bookmarkedPosts, 'updated_at': Timestamp.now()});
      });
    } catch (e) {
      debugPrint('Error toggling bookmark: $e');
      if (post.value != null) post.value = post.value!.copyWith(bookmarks: currentBookmarks);
      if (!isBookmarked)
        userBookmarks.remove(postId);
      else
        userBookmarks.add(postId);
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
      if (updatedTags.length > 100) updatedTags.removeRange(100, updatedTags.length);

      await userProfileRef.set({'watched_tags': updatedTags, 'updated_at': Timestamp.now()}, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error updating watched tags: $e');
    }
  }

  Future<void> toggleLockPost(String postId, bool isLocked, BuildContext context) async {
    if (userId == null) return;
    final userRole = userController.userData.value?.role ?? 'student';
    bool isAuthorized = userRole == 'admin' || isModerator.value;

    if (!isAuthorized) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate('not_authorized_to_lock').toSentenceCase());
      return;
    }

    try {
      final postRef = dbRefs.forumPostsRef.doc(postId);
      if (post.value != null) post.value = post.value!.copyWith(isLocked: isLocked);
      await postRef.set({'is_locked': isLocked, 'updated_at': Timestamp.now()}, SetOptions(merge: true));
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate(isLocked ? 'post_locked' : 'post_unlocked').toSentenceCase());
    } catch (e) {
      debugPrint('Error toggling lock status: $e');
      if (post.value != null) post.value = post.value!.copyWith(isLocked: !isLocked);
    }
  }
}
