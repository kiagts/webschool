// forum_controller.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/forum/forum_topic_model.dart';
import 'package:skulhub/models/forum/tag_model.dart';
import 'package:skulhub/models/user/user_profile.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ForumController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;

  // Sorting and Filtering States
  final selectedSort = RxString('newest'); // 'newest', 'active', 'unanswered', 'highest_score', 'trending'
  final selectedTopicId = ''.obs;
  final selectedTag = ''.obs;
  final filters = RxList<String>([]); // 'no_answers', 'no_accepted_answer', 'has_bounty'
  final tagFilterType = 'my_tags'.obs;

  // Data Lists
  final posts = RxList<ForumPostModel>([]);
  final topics = RxList<ForumTopicModel>([]);
  final popularPosts = RxList<ForumPostModel>([]);
  final dailyTags = RxList<Map<String, dynamic>>([]);
  final weeklyTags = RxList<Map<String, dynamic>>([]);
  final monthlyTags = RxList<Map<String, dynamic>>([]);
  final userVotes = RxMap<String, String>({}); // postId -> 'upvote' | 'downvote'
  final postVoteDelta = RxMap<String, int>({}); // postId -> net vote adjustment

  // Loading & Pagination States
  final isLoading = false.obs;
  final firstLoading = true.obs;
  final isFetchingMore = false.obs;
  final hasMore = true.obs;
  final pageSize = 15.obs;
  DocumentSnapshot? lastDocument;

  // Text Controllers & Search
  final TextEditingController searchController = TextEditingController();
  final TextEditingController specificTagsController = TextEditingController();
  Timer? _searchDebounceTimer;

  // Local Memory Cache
  List<String> _cachedWatchedTags = [];
  bool _hasFetchedWatchedTags = false;

  @override
  void onReady() {
    super.onReady();
    _initializeData();
  }

  @override
  void onClose() {
    _searchDebounceTimer?.cancel();
    specificTagsController.dispose();
    searchController.dispose();
    super.onClose();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;

    // Run secondary tasks in background concurrently
    fetchTopics();
    fetchPopularPosts();
    fetchTrendingTags();
    _fetchUserVotes();

    // Primary task: fetch main feed
    await fetchPosts(isRefresh: true);

    isLoading.value = false;
    firstLoading.value = false;
  }

  // --- TOPICS ---
  Future<void> fetchTopics() async {
    try {
      final QuerySnapshot query = await dbRefs.forumTopicRef.where('status', isEqualTo: 'active').get();
      topics.value = query.docs.map((doc) => ForumTopicModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Error fetching topics: $e');
    }
  }

  void selectTopic(String topicId) {
    if (selectedTopicId.value != topicId) {
      selectedTopicId.value = topicId;
      fetchPosts(isRefresh: true);
    }
  }

  // --- USER VOTES ---
  Future<void> _fetchUserVotes() async {
    final uid = userId;
    if (uid == null) return;
    try {
      final QuerySnapshot query = await dbRefs.userProfilesRef.doc(uid).collection('votes').get();
      userVotes.value = {for (var doc in query.docs) doc.id: doc['vote_type'] as String};
    } catch (e) {
      debugPrint('Error fetching user votes: $e');
    }
  }

  // --- INTERACTIVE VOTING LOGIC ---
  Future<void> votePost(String? postId, String voteType) async {
    if (postId == null || postId.trim().isEmpty) return;
    final cleanId = postId.trim();

    final uid = userId;
    if (uid == null) {
      final ctx = Get.context;
      if (ctx != null) {
        AppSnackbar.warning(ctx, AppHelper.translate("please_login_to_vote"));
      }
      return;
    }

    final currentVote = userVotes[cleanId];
    int delta = postVoteDelta[cleanId] ?? 0;
    String? newVoteType;

    if (currentVote == voteType) {
      // Toggle off / cancel current vote
      newVoteType = null;
      if (voteType == 'upvote') {
        delta -= 1;
      } else {
        delta += 1;
      }
    } else {
      // New vote or switch vote
      newVoteType = voteType;
      if (voteType == 'upvote') {
        delta += (currentVote == 'downvote') ? 2 : 1;
      } else {
        delta -= (currentVote == 'upvote') ? 2 : 1;
      }
    }

    // Update local reactive states
    if (newVoteType == null) {
      userVotes.remove(cleanId);
    } else {
      userVotes[cleanId] = newVoteType;
    }
    postVoteDelta[cleanId] = delta;

    // Firestore batch update
    try {
      final postRef = dbRefs.forumPostsRef.doc(cleanId);
      final voteDocRef = dbRefs.userProfilesRef.doc(uid).collection('votes').doc(cleanId);

      final batch = FirebaseFirestore.instance.batch();

      if (newVoteType == 'upvote') {
        if (currentVote == 'downvote') {
          batch.update(postRef, {
            'upvotes': FieldValue.increment(1),
            'downvotes': FieldValue.increment(-1),
          });
        } else {
          batch.update(postRef, {
            'upvotes': FieldValue.increment(1),
          });
        }
      } else if (newVoteType == 'downvote') {
        if (currentVote == 'upvote') {
          batch.update(postRef, {
            'upvotes': FieldValue.increment(-1),
            'downvotes': FieldValue.increment(1),
          });
        } else {
          batch.update(postRef, {
            'downvotes': FieldValue.increment(1),
          });
        }
      } else {
        // Cancelled vote
        if (currentVote == 'upvote') {
          batch.update(postRef, {
            'upvotes': FieldValue.increment(-1),
          });
        } else if (currentVote == 'downvote') {
          batch.update(postRef, {
            'downvotes': FieldValue.increment(-1),
          });
        }
      }

      if (newVoteType == null) {
        batch.delete(voteDocRef);
      } else {
        batch.set(voteDocRef, {
          'vote_type': newVoteType,
          'updated_at': Timestamp.now(),
        });
      }

      await batch.commit();
    } catch (e) {
      debugPrint('Error updating post vote in Firestore: $e');
      // Revert on error
      if (currentVote == null) {
        userVotes.remove(cleanId);
      } else {
        userVotes[cleanId] = currentVote;
      }
      postVoteDelta.remove(cleanId);
    }
  }

  // --- POPULAR POSTS ---
  Future<void> fetchPopularPosts() async {
    try {
      final Query query = dbRefs.forumPostsRef.where('type', isEqualTo: 'question').orderBy('views', descending: true).limit(5);
      final QuerySnapshot snapshot = await query.get();
      popularPosts.value = snapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Error fetching popular posts: $e');
      popularPosts.clear();
    }
  }

  // --- TRENDING TAGS ---
  Future<void> fetchTrendingTags() async {
    try {
      final DateTime now = DateTime.now();
      final int dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays + 1;
      final String dailyId = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final String weeklyId = '${now.year}-${(dayOfYear / 7).ceil()}';
      final String monthlyId = '${now.year}-${now.month.toString().padLeft(2, '0')}';

      final [dailySnapshot, weeklySnapshot, monthlySnapshot] = await Future.wait([
        dbRefs.tagMetricsRef.where('timeframe', isEqualTo: 'daily').where('period', isEqualTo: dailyId).get(),
        dbRefs.tagMetricsRef.where('timeframe', isEqualTo: 'weekly').where('period', isEqualTo: weeklyId).get(),
        dbRefs.tagMetricsRef.where('timeframe', isEqualTo: 'monthly').where('period', isEqualTo: monthlyId).get(),
      ]);

      dailyTags.value = _processTags(dailySnapshot);
      weeklyTags.value = _processTags(weeklySnapshot);
      monthlyTags.value = _processTags(monthlySnapshot);
    } catch (e) {
      debugPrint('Error fetching tags: $e');
    }
  }

  List<Map<String, dynamic>> _processTags(QuerySnapshot snapshot) {
    var tags = snapshot.docs.map((doc) {
      final metric = TagMetric.fromFirestore(doc);
      return {
        'tag': metric.tag,
        'count': metric.postCount,
        'score': (metric.score as num?)?.toDouble() ?? 0.0,
        'totalUpvotes': metric.upvotes,
        'totalViews': metric.views,
        'totalReplies': metric.replies,
      };
    }).toList()..sort((a, b) => ((b['score'] as num?)?.toDouble() ?? 0.0).compareTo((a['score'] as num?)?.toDouble() ?? 0.0));
    return tags.take(6).toList();
  }

  // --- WATCHED TAGS LOCAL CACHE ---
  Future<List<String>> _getWatchedTags() async {
    final uid = userId;
    if (uid == null) return [];
    if (_hasFetchedWatchedTags) return _cachedWatchedTags;

    try {
      final DocumentSnapshot userDoc = await dbRefs.userProfilesRef.doc(uid).get();
      if (!userDoc.exists) return [];
      final UserProfileModel userProfile = UserProfileModel.fromFirestore(userDoc);
      _cachedWatchedTags = userProfile.watchedTags;
      _hasFetchedWatchedTags = true;
      return _cachedWatchedTags;
    } catch (e) {
      debugPrint('Error fetching watched tags: $e');
      return [];
    }
  }

  Future<List<ForumPostModel>> _fetchRecommendedPosts({
    required int pageSize,
  }) async {
    final List<String> watchedTags = await _getWatchedTags();
    if (watchedTags.isEmpty) return [];

    try {
      final Query query = dbRefs.forumPostsRef.where('type', isEqualTo: 'question').where('tags', arrayContainsAny: watchedTags.length > 10 ? watchedTags.sublist(0, 10) : watchedTags).orderBy('created_at', descending: true).limit(pageSize);

      final QuerySnapshot querySnapshot = await query.get();
      final List<ForumPostModel> recommendedPosts = querySnapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList();

      return recommendedPosts.toSet().toList();
    } catch (e) {
      debugPrint('Error fetching recommended posts: $e');
      return [];
    }
  }

  // --- FETCH MAIN POSTS FEED ---
  Future<void> fetchPosts({
    String? topicId,
    String? tag,
    bool isRefresh = false,
  }) async {
    if (isFetchingMore.value) return;

    try {
      if (isRefresh) {
        isLoading.value = true;
        hasMore.value = true;
        lastDocument = null;
        posts.clear();
      } else {
        if (!hasMore.value) return;
        isFetchingMore.value = true;
      }

      if (topicId != null) selectedTopicId.value = topicId;
      if (tag != null) selectedTag.value = tag;

      Query query = dbRefs.forumPostsRef.where('type', isEqualTo: 'question');

      // Filters
      if (selectedTopicId.value.isNotEmpty) {
        query = query.where('topic_id', isEqualTo: selectedTopicId.value);
      }
      if (filters.contains('no_answers')) {
        query = query.where('replies', isEqualTo: 0);
      }
      if (filters.contains('no_accepted_answer')) {
        query = query.where('is_accepted', isEqualTo: false);
      }
      if (filters.contains('has_bounty')) {
        query = query.where('bounty', isGreaterThan: 0);
      }

      // Tag Filter
      if (selectedTag.value.isNotEmpty) {
        query = query.where('tags', arrayContains: selectedTag.value.toLowerCase());
      } else if (tagFilterType.value == 'specific_tags' && specificTagsController.text.isNotEmpty) {
        var tags = specificTagsController.text.toLowerCase().trim().split(' or ');
        if (tags.length > 10) tags = tags.sublist(0, 10);
        if (tags.isNotEmpty) {
          query = query.where('tags', arrayContainsAny: tags);
        }
      }

      // Search Query
      if (searchController.text.trim().isNotEmpty) {
        List<String> searchTerms = searchController.text.toLowerCase().trim().split(' ').where((term) => term.isNotEmpty).toList();
        if (searchTerms.length > 10) searchTerms = searchTerms.sublist(0, 10);
        if (searchTerms.isNotEmpty) {
          query = query.where('search_index', arrayContainsAny: searchTerms);
        }
      }

      // Sorting
      switch (selectedSort.value) {
        case 'active':
          query = query.where('is_locked', isEqualTo: false).orderBy('created_at', descending: true);
          break;
        case 'recent_activity':
        case 'bounty_ending_soon':
          query = query.orderBy('updated_at', descending: true);
          break;
        case 'unanswered':
          query = query.where('replies', isEqualTo: 0).orderBy('created_at', descending: true);
          break;
        case 'highest_score':
        case 'trending':
          query = query.orderBy('upvotes', descending: true);
          break;
        case 'most_frequent':
        case 'most_activity':
          query = query.orderBy('views', descending: true);
          break;
        case 'newest':
        default:
          query = query.orderBy('created_at', descending: true);
      }

      // Cursor Pagination
      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument!);
      }

      // Execute Firestore query
      final QuerySnapshot querySnapshot = await query.limit(pageSize.value).get();
      final List<ForumPostModel> mainPosts = querySnapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList();

      if (querySnapshot.docs.isNotEmpty) {
        lastDocument = querySnapshot.docs.last;
        if (querySnapshot.docs.length < pageSize.value) {
          hasMore.value = false;
        }
      } else {
        hasMore.value = false;
      }

      // Recommend posts only on first page when 'my_tags' filter active
      List<ForumPostModel> recommendedPosts = (isRefresh && tagFilterType.value == 'my_tags' && selectedTag.value.isEmpty && searchController.text.trim().isEmpty) ? await _fetchRecommendedPosts(pageSize: pageSize.value) : [];

      List<ForumPostModel> combinedPosts = [];
      if (isRefresh && recommendedPosts.isNotEmpty) {
        int mainIndex = 0;
        int recIndex = 0;
        while (mainIndex < mainPosts.length || recIndex < recommendedPosts.length) {
          if (mainIndex < mainPosts.length) {
            combinedPosts.add(mainPosts[mainIndex]);
            mainIndex++;
          }
          if (recIndex < recommendedPosts.length && combinedPosts.isNotEmpty && combinedPosts.length % 3 == 0) {
            combinedPosts.add(recommendedPosts[recIndex]);
            recIndex++;
          }
          if (mainIndex >= mainPosts.length && recIndex < recommendedPosts.length) {
            combinedPosts.add(recommendedPosts[recIndex]);
            recIndex++;
          }
        }
      } else {
        combinedPosts = mainPosts;
      }

      if (isRefresh) {
        posts.assignAll(combinedPosts);
      } else {
        posts.addAll(combinedPosts);
      }
    } catch (e) {
      debugPrint('Error fetching posts: $e');
    } finally {
      isLoading.value = false;
      isFetchingMore.value = false;
      firstLoading.value = false;
    }
  }

  // --- FILTER & SEARCH HELPERS ---
  void filterByTag(String tag) {
    if (selectedTag.value == tag) {
      selectedTag.value = '';
    } else {
      selectedTag.value = tag;
    }
    fetchPosts(isRefresh: true);
  }

  void clearTagFilter() {
    if (selectedTag.value.isNotEmpty) {
      selectedTag.value = '';
      fetchPosts(isRefresh: true);
    }
  }

  void toggleFilter(String filter) {
    if (filters.contains(filter)) {
      filters.remove(filter);
    } else {
      filters.add(filter);
    }
    fetchPosts(isRefresh: true);
  }

  void onSearchChanged(String text) {
    _searchDebounceTimer?.cancel();
    _searchDebounceTimer = Timer(const Duration(milliseconds: 350), () {
      fetchPosts(isRefresh: true);
    });
  }

  void clearSearch() {
    searchController.clear();
    fetchPosts(isRefresh: true);
  }

  void setSort(String sort) {
    if (selectedSort.value != sort) {
      selectedSort.value = sort;
      fetchPosts(isRefresh: true);
    }
  }

  // --- SEEDING TOPICS HELPER ---
  Future<void> insertMultipleTopics(
    List<Map<String, dynamic>> topicsData,
  ) async {
    try {
      isLoading.value = true;
      final WriteBatch batch = FirebaseFirestore.instance.batch();
      final List<ForumTopicModel> newTopics = [];

      for (var data in topicsData) {
        final DocumentReference docRef = dbRefs.forumTopicRef.doc();
        final topic = ForumTopicModel(
          id: docRef.id,
          name: data['name'] ?? '',
          description: data['description'] ?? '',
          coverImage: data['coverImage'] ?? '',
          moderatorIds: List<String>.from(data['moderatorIds'] ?? []),
          status: 'active',
          createdAt: Timestamp.now(),
        );
        batch.set(docRef, topic.toFirestore());
        newTopics.add(topic);
      }

      await batch.commit();
      topics.addAll(newTopics);
    } catch (e) {
      debugPrint('Error inserting topics: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
