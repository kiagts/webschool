import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/forum/forum_topic_model.dart';
import 'package:skulhub/models/forum/tag_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/user/user_profile.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';

class ForumController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;
  final posts = RxList<ForumPostModel>([]);
  final topics = RxList<ForumTopicModel>([]);
  final authors = RxMap<String, UserModel>({});
  final totalPosts = 0.obs;
  final selectedTopicId = ''.obs;
  final selectedTag = ''.obs;
  final isLoading = false.obs;
  final firstLoading = true.obs;
  final currentPage = 1.obs;
  final totalPages = 1.obs;
  final pageSize = 15.obs;
  final userVotes = RxMap<String, String>({});
  final filters = RxList<String>([]);
  final tagFilterType = 'my_tags'.obs;
  final popularPosts = RxList<ForumPostModel>([]);
  final dailyTags = RxList<Map<String, dynamic>>([]);
  final weeklyTags = RxList<Map<String, dynamic>>([]);
  final monthlyTags = RxList<Map<String, dynamic>>([]);
  TextEditingController specificTagsController = TextEditingController();
  TextEditingController searchController = TextEditingController();

  @override
  void onReady() {
    super.onReady();
    _initializeData();
  }

  @override
  void onClose() {
    specificTagsController.dispose();
    searchController.dispose();
    super.onClose();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    await Future.wait([
      fetchTopics(),
      fetchPosts(),
      fetchPopularPosts(),
      fetchTrendingTags(),
      _fetchUserVotes(),
    ]);
    isLoading.value = false;
    firstLoading.value = false;
  }

  Future<void> _fetchUserVotes() async {
    if (userId == null) return;
    try {
      QuerySnapshot query = await dbRefs.userProfilesRef.doc(userId).collection('votes').get();
      userVotes.value = {for (var doc in query.docs) doc.id: doc['vote_type'] as String};
    } catch (e) {
      debugPrint('Error fetching user votes: $e');
    }
  }

  Future<void> fetchTopics() async {
    try {
      QuerySnapshot query = await dbRefs.forumTopicRef.where('status', isEqualTo: 'active').get();
      topics.value = query.docs.map((doc) => ForumTopicModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Error fetching topics: $e');
    }
  }

  Future<void> fetchPopularPosts() async {
    try {
      Query query = dbRefs.forumPostsRef.where('type', isEqualTo: 'question').orderBy('views', descending: true).limit(5);
      QuerySnapshot snapshot = await query.get();
      List<ForumPostModel> fetchedPosts = snapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList();

      await _fetchAuthorsForPosts(fetchedPosts);
      popularPosts.value = fetchedPosts;
    } catch (e) {
      debugPrint('Error fetching popular posts: $e');
      popularPosts.clear();
    }
  }

  Future<void> fetchTrendingTags() async {
    try {
      DateTime now = DateTime.now();
      int dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays + 1;
      String dailyId = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      String weeklyId = '${now.year}-${(dayOfYear / 7).ceil()}';
      String monthlyId = '${now.year}-${now.month.toString().padLeft(2, '0')}';

      // Fetch all tags in parallel
      final [dailySnapshot, weeklySnapshot, monthlySnapshot] = await Future.wait([
        dbRefs.tagMetricsRef.where('timeframe', isEqualTo: 'daily').where('period', isEqualTo: dailyId).get(),
        dbRefs.tagMetricsRef.where('timeframe', isEqualTo: 'weekly').where('period', isEqualTo: weeklyId).get(),
        dbRefs.tagMetricsRef.where('timeframe', isEqualTo: 'monthly').where('period', isEqualTo: monthlyId).get(),
      ]);

      // Process daily tags
      List<Map<String, dynamic>> dailyTagsList = dailySnapshot.docs.map((doc) {
        final metric = TagMetric.fromFirestore(doc);
        return {
          'tag': metric.tag,
          'count': metric.postCount,
          'score': metric.score ?? 0.0, // Default to 0.0 if null
          'totalUpvotes': metric.upvotes,
          'totalViews': metric.views,
          'totalReplies': metric.replies,
        };
      }).toList()..sort((a, b) => (b['score'] as double).compareTo(a['score'] as double));
      dailyTags.value = dailyTagsList.take(5).toList();

      // Process weekly tags
      List<Map<String, dynamic>> weeklyTagsList = weeklySnapshot.docs.map((doc) {
        final metric = TagMetric.fromFirestore(doc);
        return {
          'tag': metric.tag,
          'count': metric.postCount,
          'score': metric.score ?? 0.0, // Default to 0.0 if null
          'totalUpvotes': metric.upvotes,
          'totalViews': metric.views,
          'totalReplies': metric.replies,
        };
      }).toList()..sort((a, b) => (b['score'] as double).compareTo(a['score'] as double));
      weeklyTags.value = weeklyTagsList.take(5).toList();

      // Process monthly tags
      List<Map<String, dynamic>> monthlyTagsList = monthlySnapshot.docs.map((doc) {
        final metric = TagMetric.fromFirestore(doc);
        return {
          'tag': metric.tag,
          'count': metric.postCount,
          'score': metric.score ?? 0.0, // Default to 0.0 if null
          'totalUpvotes': metric.upvotes,
          'totalViews': metric.views,
          'totalReplies': metric.replies,
        };
      }).toList()..sort((a, b) => (b['score'] as double).compareTo(a['score'] as double));
      monthlyTags.value = monthlyTagsList.take(5).toList();

      debugPrint('Fetched ${dailyTags.length} daily tags: ${dailyTags.map((t) => t['tag']).toList()}');
      debugPrint('Fetched ${weeklyTags.length} weekly tags: ${weeklyTags.map((t) => t['tag']).toList()}');
      debugPrint('Fetched ${monthlyTags.length} monthly tags: ${monthlyTags.map((t) => t['tag']).toList()}');
    } catch (e) {
      debugPrint('Error fetching tags: $e');
      dailyTags.clear();
      weeklyTags.clear();
      monthlyTags.clear();
    }
  }

  Future<void> _fetchAuthorsForPosts(List<ForumPostModel> posts) async {
    final authorIdsToFetch = posts.map((post) => post.authorId).where((id) => id.isNotEmpty && !authors.containsKey(id)).toSet().toList();

    if (authorIdsToFetch.isNotEmpty) {
      List<UserModel> fetchedAuthors = await UserService.getUserByListId(authorIdsToFetch);
      authors.addAll({
        for (var author in fetchedAuthors)
          if (author.id != null) author.id!: author,
      });
    }
  }

  Future<List<ForumPostModel>> _fetchPostsWithQuery(Query query, {required int pageSize}) async {
    Query limitedQuery = query.limit(pageSize);
    QuerySnapshot querySnapshot = await limitedQuery.get();
    List<ForumPostModel> fetchedPosts = querySnapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList();

    await _fetchAuthorsForPosts(fetchedPosts);
    return fetchedPosts;
  }

  Future<List<String>> _getWatchedTags() async {
    if (userId == null) return [];
    try {
      DocumentSnapshot userDoc = await dbRefs.userProfilesRef.doc(userId).get();
      if (!userDoc.exists) return [];
      UserProfileModel userProfile = UserProfileModel.fromFirestore(userDoc);
      return userProfile.watchedTags;
    } catch (e) {
      debugPrint('Error fetching watched tags: $e');
      return [];
    }
  }

  Future<List<ForumPostModel>> _fetchRecommendedPosts({required int pageSize}) async {
    List<String> watchedTags = await _getWatchedTags();
    if (watchedTags.isEmpty) return [];

    // Firestore allows up to 10 tags in arrayContainsAny, so use all tags if <= 10, else split
    Query query = dbRefs.forumPostsRef.where('type', isEqualTo: 'question').where('tags', arrayContainsAny: watchedTags.length > 10 ? watchedTags.sublist(0, 10) : watchedTags).orderBy('created_at', descending: true).limit(pageSize);

    List<ForumPostModel> recommendedPosts = await _fetchPostsWithQuery(query, pageSize: pageSize);

    // If more posts are needed and there are more tags, fetch additional posts
    if (recommendedPosts.length < pageSize && watchedTags.length > 10) {
      Query additionalQuery = dbRefs.forumPostsRef.where('type', isEqualTo: 'question').where('tags', arrayContainsAny: watchedTags.sublist(10)).orderBy('created_at', descending: true).limit(pageSize - recommendedPosts.length);

      List<ForumPostModel> additionalPosts = await _fetchPostsWithQuery(additionalQuery, pageSize: pageSize - recommendedPosts.length);
      recommendedPosts.addAll(additionalPosts);
    }

    return recommendedPosts.toSet().toList();
  }

  Future<void> fetchPosts({String? topicId, String? tag, String? sortBy, String? searchQuery, int page = 1}) async {
    try {
      isLoading.value = true;
      selectedTopicId.value = topicId ?? '';
      selectedTag.value = tag ?? '';
      currentPage.value = page;

      Query query = dbRefs.forumPostsRef.where('type', isEqualTo: 'question');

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

      if (tagFilterType.value == 'specific_tags' && specificTagsController.text.isNotEmpty) {
        var tags = specificTagsController.text.toLowerCase().trim().split(' or ');
        if (tags.length > 10) tags = tags.sublist(0, 10);
        if (tags.isNotEmpty) {
          query = query.where('tags', arrayContainsAny: tags);
        }
      }

      if (searchQuery != null && searchQuery.isNotEmpty) {
        List<String> searchTerms = searchQuery.toLowerCase().trim().split(' ').where((term) => term.isNotEmpty).toList();
        if (searchTerms.length > 10) searchTerms = searchTerms.sublist(0, 10);
        query = query.where('search_index', arrayContainsAny: searchTerms);
      }

      switch (sortBy) {
        case 'newest':
          query = query.orderBy('created_at', descending: true);
          break;
        case 'active':
          query = query.where('is_locked', isEqualTo: false).orderBy('created_at', descending: true);
          break;
        case 'recent_activity':
          query = query.orderBy('updated_at', descending: true);
          break;
        case 'unanswered':
          query = query.where('replies', isEqualTo: 0).orderBy('created_at', descending: true);
          break;
        case 'highest_score':
          query = query.orderBy('upvotes', descending: true);
          break;
        case 'most_frequent':
        case 'most_activity':
          query = query.orderBy('views', descending: true);
          break;
        case 'trending':
          query = query.orderBy('upvotes', descending: true);
          break;
        case 'bounty_ending_soon':
          query = query.orderBy('updated_at', descending: true);
          break;
        default:
          query = query.orderBy('created_at', descending: true);
      }

      AggregateQuerySnapshot countSnapshot = await query.count().get();
      totalPosts.value = countSnapshot.count ?? 0;
      totalPages.value = (totalPosts.value / pageSize.value).ceil();

      if (page > 1) {
        Query prevPageQuery = query.limit(pageSize.value * (page - 1));
        QuerySnapshot prevSnapshot = await prevPageQuery.get();
        if (prevSnapshot.docs.isNotEmpty) {
          DocumentSnapshot lastDoc = prevSnapshot.docs.last;
          query = query.startAfterDocument(lastDoc);
        }
      }

      List<ForumPostModel> mainPosts = await _fetchPostsWithQuery(query, pageSize: pageSize.value);
      List<ForumPostModel> recommendedPosts = tagFilterType.value == 'my_tags' ? await _fetchRecommendedPosts(pageSize: pageSize.value) : [];

      List<ForumPostModel> combinedPosts = [];
      int mainIndex = 0;
      int recIndex = 0;

      while (mainIndex < mainPosts.length || recIndex < recommendedPosts.length) {
        if (mainIndex < mainPosts.length) {
          combinedPosts.add(mainPosts[mainIndex]);
          mainIndex++;
        }

        if (recIndex < recommendedPosts.length && combinedPosts.length > 0 && combinedPosts.length % 3 == 0) {
          combinedPosts.add(recommendedPosts[recIndex]);
          recIndex++;
        }

        if (mainIndex >= mainPosts.length && recIndex < recommendedPosts.length) {
          combinedPosts.add(recommendedPosts[recIndex]);
          recIndex++;
        }

        if (combinedPosts.length >= pageSize.value) break;
      }

      posts.value = combinedPosts;
    } catch (e) {
      debugPrint('Error fetching posts: $e');
      posts.clear();
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  void applyFilters({String? sortBy}) {
    fetchPosts(sortBy: sortBy, page: 1);
  }

  UserModel? getAuthorById(String authorId) {
    return authors[authorId];
  }

  Future<void> createTopic({
    required String name,
    required String description,
    String? coverImageUrl,
    required List<String> moderatorIds,
  }) async {
    if (userId == null) {
      debugPrint('User not authenticated');
      return;
    }

    try {
      final topicRef = dbRefs.forumTopicRef.doc();
      final newTopic = ForumTopicModel(
        id: topicRef.id,
        name: name,
        description: description,
        coverImage: coverImageUrl ?? '',
        moderatorIds: moderatorIds,
        status: 'active',
        createdAt: Timestamp.now(),
      );

      await topicRef.set(newTopic.toFirestore());
      topics.add(newTopic);
    } catch (e) {
      debugPrint('Error creating topic: $e');
      rethrow;
    }
  }
}
