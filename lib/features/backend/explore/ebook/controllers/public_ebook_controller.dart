import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_category_model.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/models/marketplace/ebook/user_ebook_relation_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class PublicEbookController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  final searchController = TextEditingController();
  final searchQuery = ''.obs;

  final firstLoading = true.obs;
  final isFetchingMore = false.obs;
  final hasMore = true.obs;
  final int pageSize = 16;

  DocumentSnapshot? lastDoc;
  final ebookList = <PublicEbookModel>[].obs;
  final categories = <PublicEbookCategoryModel>[].obs;

  // 🔹 Map Relasi Baca User: ebookId -> UserEbookRelationModel
  final userReadersMap = <String, UserEbookRelationModel>{}.obs;
  StreamSubscription? _userReadersSubscription;

  final selectedCategoryId = 'all'.obs;
  // 🔹 Opsi Filter: 'all', 'my_books', 'free', 'premium'
  final selectedFilter = 'all'.obs;

  int get activeFilterCount {
    int count = 0;
    if (selectedFilter.value != 'all') count++;
    if (selectedCategoryId.value != 'all') count++;
    return count;
  }

  String get selectedCategoryName {
    if (selectedCategoryId.value == 'all') return 'Semua Kategori';
    final cat = categories.firstWhereOrNull((c) => c.id == selectedCategoryId.value);
    return cat?.name ?? 'Kategori';
  }

  @override
  void onInit() {
    super.onInit();
    _listenToUserReaders();
    fetchCategories();
    fetchEbooks(isRefresh: true);
  }

  @override
  void onClose() {
    _userReadersSubscription?.cancel();
    searchController.dispose();
    super.onClose();
  }

  // 🔹 Stream semua relasi pembaca milik user yang login dari koleksi top-level 'ebook_readers'
  void _listenToUserReaders() {
    if (userId == null) {
      userReadersMap.clear();
      return;
    }
    _userReadersSubscription?.cancel();
    _userReadersSubscription = dbRefs.publicEbookReaderRef.where('user_id', isEqualTo: userId).snapshots().listen(
      (snap) {
        final map = <String, UserEbookRelationModel>{};
        for (var doc in snap.docs) {
          final rel = UserEbookRelationModel.fromFirestore(doc);
          if (rel.ebookId != null && rel.ebookId!.isNotEmpty) {
            map[rel.ebookId!] = rel;
          }
        }
        userReadersMap.assignAll(map);
      },
      onError: (e) => debugPrint("Error listening to user readers: $e"),
    );
  }

  Future<void> fetchCategories() async {
    try {
      final snap = await dbRefs.publicEbookCategoryRef.orderBy('name').get();
      categories.assignAll(snap.docs.map((d) => PublicEbookCategoryModel.fromFirestore(d)).toList());
    } catch (e) {
      debugPrint("Error fetching ebook categories: $e");
    }
  }

  void onSearch(String q) {
    searchQuery.value = q.trim().toLowerCase();
    fetchEbooks(isRefresh: true);
  }

  void selectCategory(String catId) {
    if (selectedCategoryId.value == catId) return;
    selectedCategoryId.value = catId;
    fetchEbooks(isRefresh: true);
  }

  void applyFilter(String filter) {
    if (selectedFilter.value == filter) return;
    selectedFilter.value = filter;
    fetchEbooks(isRefresh: true);
  }

  void resetFilters() {
    selectedCategoryId.value = 'all';
    selectedFilter.value = 'all';
    searchController.clear();
    searchQuery.value = '';
    fetchEbooks(isRefresh: true);
  }

  Future<void> fetchEbooks({bool isRefresh = false}) async {
    if (isFetchingMore.value) return;

    if (isRefresh) {
      firstLoading.value = true;
      hasMore.value = true;
      lastDoc = null;
      ebookList.clear();
    } else {
      if (!hasMore.value) return;
      isFetchingMore.value = true;
    }

    try {
      Query q = dbRefs.publicEbookRef.where('status', isEqualTo: 'published');

      if (selectedCategoryId.value != 'all') {
        q = q.where('category_id', isEqualTo: selectedCategoryId.value);
      }

      if (selectedFilter.value == 'free') {
        q = q.where('is_free', isEqualTo: true);
      } else if (selectedFilter.value == 'premium') {
        q = q.where('is_premium', isEqualTo: true);
      }

      if (searchQuery.value.isNotEmpty) {
        List<String> terms = searchQuery.value.split(' ').where((t) => t.isNotEmpty).toList();
        if (terms.length > 10) terms = terms.sublist(0, 10);
        q = q.where('search_index', arrayContainsAny: terms);
      }

      q = q.orderBy('created_at', descending: true);

      if (lastDoc != null) {
        q = q.startAfterDocument(lastDoc!);
      }
      q = q.limit(pageSize);

      final snap = await q.get();
      if (snap.docs.isNotEmpty) {
        List<PublicEbookModel> items = snap.docs.map((d) => PublicEbookModel.fromFirestore(d)).toList();

        // 🔹 Jika filter 'Buku Saya' aktif, saring hanya buku yang ada di userReadersMap
        if (selectedFilter.value == 'my_books') {
          items = items.where((b) => userReadersMap.containsKey(b.id)).toList();
        }

        lastDoc = snap.docs.last;
        isRefresh ? ebookList.assignAll(items) : ebookList.addAll(items);
        if (snap.docs.length < pageSize) hasMore.value = false;
      } else {
        hasMore.value = false;
      }
    } catch (e) {
      debugPrint("Error fetching public ebooks: $e");
    } finally {
      firstLoading.value = false;
      isFetchingMore.value = false;
    }
  }
}
