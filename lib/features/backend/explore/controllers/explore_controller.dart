import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class ExploreController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();

  final searchController = TextEditingController();

  // State Loading & Pagination (Infinite Scroll)
  final firstLoading = true.obs;
  final isFetchingMore = false.obs;
  final hasMore = true.obs;
  final int pageSize = 12;
  DocumentSnapshot? lastDocument; // Cursor untuk infinite scroll

  // Filter & Category States
  final selectedCategory = 'all'.obs; // 'all', 'competition', 'exam', 'ebook', 'course'
  final selectedSort = 'all'.obs; // 'all', 'popular', 'free', 'featured'

  // Data Lists
  final competitionItems = <PublicCompetitionModel>[].obs;
  final popularCompetitions = <PublicCompetitionModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    fetchExploreItems(isRefresh: true);
    fetchPopularItems();
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }

  /// Memuat items dari Firestore (Dukungan Infinite Scroll & Server-side Search)
  Future<void> fetchExploreItems({bool isRefresh = false}) async {
    // Cegah overlapping requests
    if (isFetchingMore.value) return;

    if (isRefresh) {
      firstLoading.value = true;
      hasMore.value = true;
      lastDocument = null;
      competitionItems.clear();
    } else {
      if (!hasMore.value) return; // Sudah mencapai batas akhir data
      isFetchingMore.value = true;
    }

    try {
      final category = selectedCategory.value;

      // 1. Fetch Competitions (Jika tab 'all' atau 'competition')
      if (category == 'all' || category == 'competition') {
        await _fetchCompetitions(isRefresh: isRefresh);
      }

      // 2. Fetch Exams (TODO)
      if (category == 'all' || category == 'exam') {}

      // 3. Fetch E-Books (TODO)
      if (category == 'all' || category == 'ebook') {}

      // 4. Fetch Courses (TODO)
      if (category == 'all' || category == 'course') {}
    } catch (e) {
      debugPrint("Error fetching explore items: $e");
    } finally {
      firstLoading.value = false;
      isFetchingMore.value = false;
    }
  }

  Future<void> _fetchCompetitions({required bool isRefresh}) async {
    // Pastikan hanya menampilkan yang statusnya 'published'
    Query query = dbRefs.publicCompetitionRef.where('status', isEqualTo: 'published');

    // 🔹 Server-Side Search (Mencocokkan search_index Array)
    if (searchController.text.trim().isNotEmpty) {
      // Pecah kalimat pencarian menjadi array kata (token)
      List<String> searchTerms = searchController.text.toLowerCase().trim().split(' ').where((term) => term.isNotEmpty).toList();

      // Firestore membatasi in/arrayContainsAny maksimal 10 elemen
      if (searchTerms.length > 10) {
        searchTerms = searchTerms.sublist(0, 10);
      }

      // Filter Firestore level server
      query = query.where('search_index', arrayContainsAny: searchTerms);
    }

    // 🔹 Filter Berdasarkan Tab Sort
    if (selectedSort.value == 'free') {
      query = query.where('is_free', isEqualTo: true);
      // Agar Firebase tidak komplain index, biasakan sort by created_at setelah where yang lain
      query = query.orderBy('created_at', descending: true);
    } else if (selectedSort.value == 'featured') {
      query = query.where('is_premium', isEqualTo: true);
      query = query.orderBy('created_at', descending: true);
    } else if (selectedSort.value == 'popular') {
      query = query.orderBy('total_registered', descending: true);
    } else {
      query = query.orderBy('created_at', descending: true);
    }

    // 🔹 Terapkan Cursor Pagination
    if (lastDocument != null) {
      query = query.startAfterDocument(lastDocument!);
    }

    // Batasi jumlah pengambilan
    query = query.limit(pageSize);

    // Eksekusi Query
    QuerySnapshot snapshot = await query.get();

    print(snapshot.size);

    if (snapshot.docs.isNotEmpty) {
      // Simpan cursor dokumen terakhir untuk fetch selanjutnya
      lastDocument = snapshot.docs.last;

      final fetched = snapshot.docs.map((doc) => PublicCompetitionModel.fromFirestore(doc)).toList();

      // Tambahkan ke List UI
      if (isRefresh) {
        competitionItems.assignAll(fetched);
      } else {
        competitionItems.addAll(fetched);
      }

      // Jika data yang ditarik kurang dari batas pageSize, berarti sudah habis
      if (snapshot.docs.length < pageSize) {
        hasMore.value = false;
      }
    } else {
      hasMore.value = false;
    }
  }

  /// Memuat items paling populer untuk sidebar kanan pada Desktop Layout
  Future<void> fetchPopularItems() async {
    try {
      final snapshot = await dbRefs.publicCompetitionRef.where('status', isEqualTo: 'published').orderBy('total_registered', descending: true).limit(5).get();

      popularCompetitions.assignAll(
        snapshot.docs.map((doc) => PublicCompetitionModel.fromFirestore(doc)).toList(),
      );
    } catch (e) {
      debugPrint("Error fetching popular explore items: $e");
    }
  }
}
