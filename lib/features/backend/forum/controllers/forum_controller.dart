// forum_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/forum/forum_topic_model.dart';
import 'package:skulhub/models/forum/tag_model.dart';
import 'package:skulhub/models/user/user_profile.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class ForumController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;

  final selectedSort = RxString('newest');
  final posts = RxList<ForumPostModel>([]);
  final topics = RxList<ForumTopicModel>([]);
  final totalPosts = 0.obs;

  final selectedTopicId = ''.obs;
  final selectedTag = ''.obs;

  // State Loading & Pagination (Infinite Scroll)
  final isLoading = false.obs;
  final firstLoading = true.obs;
  final isFetchingMore = false.obs;
  final hasMore = true.obs;
  final pageSize = 15.obs;
  DocumentSnapshot? lastDocument; // Cursor untuk infinite scroll

  final userVotes = RxMap<String, String>({});
  final filters = RxList<String>([]);
  final tagFilterType = 'my_tags'.obs;
  final popularPosts = RxList<ForumPostModel>([]);
  final dailyTags = RxList<Map<String, dynamic>>([]);
  final weeklyTags = RxList<Map<String, dynamic>>([]);
  final monthlyTags = RxList<Map<String, dynamic>>([]);

  TextEditingController specificTagsController = TextEditingController();
  TextEditingController searchController = TextEditingController();

  // Cache lokal untuk optimasi memori (mencegah redundant query)
  List<String> _cachedWatchedTags = [];
  bool _hasFetchedWatchedTags = false;

  Future<void> insertMultipleTopics(List<Map<String, dynamic>> topicsData) async {
    try {
      isLoading.value = true;

      // Inisialisasi Firestore Batch
      WriteBatch batch = FirebaseFirestore.instance.batch();

      List<ForumTopicModel> newTopics = [];

      for (var data in topicsData) {
        // Buat referensi dokumen baru untuk mendapatkan ID otomatis
        DocumentReference docRef = dbRefs.forumTopicRef.doc();

        // Buat objek model
        final topic = ForumTopicModel(
          id: docRef.id,
          name: data['name'] ?? '',
          description: data['description'] ?? '',
          coverImage: data['coverImage'] ?? '',
          moderatorIds: List<String>.from(data['moderatorIds'] ?? []),
          status: 'active',
          createdAt: Timestamp.now(),
        );

        // Tambahkan operasi set ke dalam batch
        batch.set(docRef, topic.toFirestore());
        newTopics.add(topic);
      }

      // Eksekusi semua operasi write sekaligus
      await batch.commit();

      // Tambahkan ke state UI agar langsung muncul tanpa perlu refresh dari server
      topics.addAll(newTopics);

      debugPrint('Berhasil menambahkan ${newTopics.length} topik baru!');

      // Opsional: tampilkan snackbar sukses jika diperlukan
      // Get.snackbar('Sukses', 'Berhasil menambahkan topik forum');
    } catch (e) {
      debugPrint('Error inserting multiple topics: $e');
      // Get.snackbar('Error', 'Gagal menambahkan topik: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// Contoh fungsi pemanggil untuk melakukan seeding data default
  Future<void> seedDefaultTopics() async {
    List<Map<String, dynamic>> defaultTopics = [
      {
        'name': 'General Discussion',
        'description': 'Tempat untuk berdiskusi topik umum dan bersosialisasi.',
        'coverImage': '',
        'moderatorIds': [],
      },
      {
        'name': 'Homework Help',
        'description': 'Bantuan dan diskusi seputar tugas sekolah dan pelajaran.',
        'coverImage': '',
        'moderatorIds': [],
      },
      {
        'name': 'Announcements',
        'description': 'Pengumuman resmi dan informasi penting.',
        'coverImage': '',
        'moderatorIds': [],
      },
      {
        'name': 'Technology & IT',
        'description': 'Diskusi seputar programming, gadget, dan teknologi.',
        'coverImage': '',
        'moderatorIds': [],
      },
    ];

    await insertMultipleTopics(defaultTopics);
  }

  @override
  void onReady() {
    super.onReady();
    //seedDefaultTopics();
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

    // 1. Jalankan proses pendukung di background TANPA ditunggu (tanpa await)
    fetchTopics();
    fetchPopularPosts();
    fetchTrendingTags();
    _fetchUserVotes();

    // 2. HANYA tunggu data utama selesai ditarik (isRefresh = true agar reset list)
    await fetchPosts(isRefresh: true);

    // 3. Matikan shimmer loading utama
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
      popularPosts.value = snapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList();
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
        'score': metric.score ?? 0.0,
        'totalUpvotes': metric.upvotes,
        'totalViews': metric.views,
        'totalReplies': metric.replies,
      };
    }).toList()..sort((a, b) => (b['score'] as double).compareTo(a['score'] as double));
    return tags.take(5).toList();
  }

  // --- Optimasi Local Cache ---
  Future<List<String>> _getWatchedTags() async {
    if (userId == null) return [];
    if (_hasFetchedWatchedTags) return _cachedWatchedTags; // Instan dari memori RAM

    try {
      DocumentSnapshot userDoc = await dbRefs.userProfilesRef.doc(userId).get();
      if (!userDoc.exists) return [];
      UserProfileModel userProfile = UserProfileModel.fromFirestore(userDoc);
      _cachedWatchedTags = userProfile.watchedTags;
      _hasFetchedWatchedTags = true;
      return _cachedWatchedTags;
    } catch (e) {
      debugPrint('Error fetching watched tags: $e');
      return [];
    }
  }

  Future<List<ForumPostModel>> _fetchRecommendedPosts({required int pageSize}) async {
    List<String> watchedTags = await _getWatchedTags();
    if (watchedTags.isEmpty) return [];

    Query query = dbRefs.forumPostsRef.where('type', isEqualTo: 'question').where('tags', arrayContainsAny: watchedTags.length > 10 ? watchedTags.sublist(0, 10) : watchedTags).orderBy('created_at', descending: true).limit(pageSize);

    QuerySnapshot querySnapshot = await query.get();
    List<ForumPostModel> recommendedPosts = querySnapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList();

    // Fallback if needed
    if (recommendedPosts.length < pageSize && watchedTags.length > 10) {
      Query additionalQuery = dbRefs.forumPostsRef.where('type', isEqualTo: 'question').where('tags', arrayContainsAny: watchedTags.sublist(10)).orderBy('created_at', descending: true).limit(pageSize - recommendedPosts.length);

      QuerySnapshot additionalSnapshot = await additionalQuery.get();
      recommendedPosts.addAll(additionalSnapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList());
    }

    return recommendedPosts.toSet().toList();
  }

  Future<void> fetchPosts({String? topicId, String? tag, bool isRefresh = false}) async {
    // Cegah overlapping requests
    if (isFetchingMore.value) return;

    try {
      if (isRefresh) {
        isLoading.value = true;
        hasMore.value = true;
        lastDocument = null;
        posts.clear();
      } else {
        if (!hasMore.value) return; // Sudah mencapai batas akhir
        isFetchingMore.value = true;
      }

      if (topicId != null) selectedTopicId.value = topicId;
      if (tag != null) selectedTag.value = tag;

      Query query = dbRefs.forumPostsRef.where('type', isEqualTo: 'question');

      // Filters
      if (selectedTopicId.value.isNotEmpty) query = query.where('topic_id', isEqualTo: selectedTopicId.value);
      if (filters.contains('no_answers')) query = query.where('replies', isEqualTo: 0);
      if (filters.contains('no_accepted_answer')) query = query.where('is_accepted', isEqualTo: false);
      if (filters.contains('has_bounty')) query = query.where('bounty', isGreaterThan: 0);

      // Search & Tag Filter
      if (tagFilterType.value == 'specific_tags' && specificTagsController.text.isNotEmpty) {
        var tags = specificTagsController.text.toLowerCase().trim().split(' or ');
        if (tags.length > 10) tags = tags.sublist(0, 10);
        if (tags.isNotEmpty) query = query.where('tags', arrayContainsAny: tags);
      }
      if (searchController.text.isNotEmpty) {
        List<String> searchTerms = searchController.text.toLowerCase().trim().split(' ').where((term) => term.isNotEmpty).toList();
        if (searchTerms.length > 10) searchTerms = searchTerms.sublist(0, 10);
        query = query.where('search_index', arrayContainsAny: searchTerms);
      }

      // Sort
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

      // Terapkan Cursor Paginasi
      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument!);
      }

      // Eksekusi Query
      QuerySnapshot querySnapshot = await query.limit(pageSize.value).get();
      List<ForumPostModel> mainPosts = querySnapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList();

      // Update Cursor & Status HasMore
      if (querySnapshot.docs.isNotEmpty) {
        lastDocument = querySnapshot.docs.last;
        if (querySnapshot.docs.length < pageSize.value) hasMore.value = false;
      } else {
        hasMore.value = false;
      }

      // Hanya selipkan Recommended Posts di halaman pertama (isRefresh = true)
      // agar tidak ada duplikasi post rekomendasi saat scroll ke bawah
      List<ForumPostModel> recommendedPosts = (isRefresh && tagFilterType.value == 'my_tags') ? await _fetchRecommendedPosts(pageSize: pageSize.value) : [];

      List<ForumPostModel> combinedPosts = [];
      if (isRefresh && recommendedPosts.isNotEmpty) {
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
        }
      } else {
        combinedPosts = mainPosts;
      }

      // Tambahkan ke list UI
      if (isRefresh) {
        posts.value = combinedPosts;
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

  void applyFilters({String? sortBy}) {
    fetchPosts(isRefresh: true);
  }
}
