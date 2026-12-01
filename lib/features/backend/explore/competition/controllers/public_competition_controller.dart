import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class PublicCompetitionController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();

  final searchController = TextEditingController();
  final searchQuery = ''.obs;

  final firstLoading = true.obs;
  final isFetchingMore = false.obs;
  final hasMore = true.obs;
  final int pageSize = 12;

  DocumentSnapshot? lastDoc;
  final competitionList = <PublicCompetitionModel>[].obs;

  // Filter Tipe: 'all', 'free', 'premium'
  final selectedFilter = 'all'.obs;

  // Urutan / Sort: 'newest', 'popular', 'prize'
  final selectedSort = 'newest'.obs;

  int get activeFilterCount {
    int count = 0;
    if (selectedFilter.value != 'all') count++;
    if (selectedSort.value != 'newest') count++;
    return count;
  }

  String get currentSortLabel {
    switch (selectedSort.value) {
      case 'popular':
        return 'Paling Populer';
      case 'prize':
        return 'Hadiah Terbesar';
      default:
        return 'Terbaru';
    }
  }

  @override
  void onInit() {
    super.onInit();
    fetchCompetitions(isRefresh: true);
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }

  void onSearch(String q) {
    searchQuery.value = q.trim().toLowerCase();
    fetchCompetitions(isRefresh: true);
  }

  void applyFilter(String filter) {
    if (selectedFilter.value == filter) return;
    selectedFilter.value = filter;
    fetchCompetitions(isRefresh: true);
  }

  void applySort(String sort) {
    if (selectedSort.value == sort) return;
    selectedSort.value = sort;
    fetchCompetitions(isRefresh: true);
  }

  void resetFilters() {
    selectedFilter.value = 'all';
    selectedSort.value = 'newest';
    searchController.clear();
    searchQuery.value = '';
    fetchCompetitions(isRefresh: true);
  }

  Future<void> fetchCompetitions({bool isRefresh = false}) async {
    if (isFetchingMore.value) return;

    if (isRefresh) {
      firstLoading.value = true;
      hasMore.value = true;
      lastDoc = null;
      competitionList.clear();
    } else {
      if (!hasMore.value) return;
      isFetchingMore.value = true;
    }

    try {
      Query q = dbRefs.publicCompetitionRef.where('status', isEqualTo: 'published');

      // Filter Biaya / Akses
      if (selectedFilter.value == 'free') {
        q = q.where('is_free', isEqualTo: true);
      } else if (selectedFilter.value == 'premium') {
        q = q.where('is_premium', isEqualTo: true);
      }

      // Keyword Search
      if (searchQuery.value.isNotEmpty) {
        List<String> terms = searchQuery.value.split(' ').where((t) => t.isNotEmpty).toList();
        if (terms.length > 10) terms = terms.sublist(0, 10);
        q = q.where('search_index', arrayContainsAny: terms);
      }

      // Sorting
      if (selectedSort.value == 'popular') {
        q = q.orderBy('total_registered', descending: true);
      } else if (selectedSort.value == 'prize') {
        q = q.orderBy('prize_pool', descending: true);
      } else {
        q = q.orderBy('created_at', descending: true);
      }

      if (lastDoc != null) {
        q = q.startAfterDocument(lastDoc!);
      }
      q = q.limit(pageSize);

      final snap = await q.get();
      if (snap.docs.isNotEmpty) {
        final items = snap.docs.map((d) => PublicCompetitionModel.fromFirestore(d)).toList();
        lastDoc = snap.docs.last;
        isRefresh ? competitionList.assignAll(items) : competitionList.addAll(items);
        if (snap.docs.length < pageSize) hasMore.value = false;
      } else {
        hasMore.value = false;
      }
    } catch (e) {
      debugPrint("Error fetching competitions: $e");
    } finally {
      firstLoading.value = false;
      isFetchingMore.value = false;
    }
  }
}
