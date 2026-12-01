// article_list_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/article/article_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ArticleController extends GetxController {
  final BuildContext context;
  ArticleController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();

  // -----------------------------------------------------------------
  // Data
  // -----------------------------------------------------------------
  final items = <ArticleModel>[].obs; // All fetched articles
  final filteredItems = <ArticleModel>[].obs; // Filtered + sorted
  final visibleItems = <ArticleModel>[].obs; // Currently visible (for pagination)

  // -----------------------------------------------------------------
  // Pagination
  // -----------------------------------------------------------------
  static const int pageSize = 12;
  final hasMore = true.obs;

  // -----------------------------------------------------------------
  // UI State
  // -----------------------------------------------------------------
  final isLoading = false.obs;
  final firstLoading = true.obs;
  final isLoadingMore = false.obs;

  // -----------------------------------------------------------------
  // Search
  // -----------------------------------------------------------------
  final searchController = TextEditingController();
  final searchQuery = ''.obs;

  @override
  void onInit() {
    super.onInit();

    searchController.addListener(() {
      searchQuery.value = searchController.text.trim().toLowerCase();
      _applySearchAndSort();
    });

    loadAll(); // Still loads all (client-side), but we paginate display
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }

  Future<void> loadAll() async {
    firstLoading.value = true;
    isLoading.value = true;

    try {
      final snapshot = await dbRefs.articlesRef.orderBy('published_at', descending: true).get();

      final List<ArticleModel> fetched = snapshot.docs.map((doc) => ArticleModel.fromFirestore(doc)).toList();

      items.assignAll(fetched);
      _applySearchAndSort(); // This will also reset visible items
    } catch (e) {
      debugPrint('Error loading articles: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('load_failed'));
      }
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  void _applySearchAndSort() {
    final query = searchQuery.value;
    List<ArticleModel> result = items;

    if (query.isNotEmpty) {
      result = items.where((article) {
        final title = (article.title ?? '').toLowerCase();
        final tags = article.tags.map((t) => t.toLowerCase());
        return title.contains(query) || tags.any((tag) => tag.contains(query));
      }).toList();
    }

    // Sort newest first
    result.sort((a, b) {
      final dateA = a.publishedAt ?? Timestamp.fromDate(DateTime(1970));
      final dateB = b.publishedAt ?? Timestamp.fromDate(DateTime(1970));
      return dateB.compareTo(dateA);
    });

    filteredItems.assignAll(result);
    _applyPagination(); // Reset visible items on filter change
  }

  void _applyPagination() {
    final total = filteredItems.length;
    final currentCount = visibleItems.length;

    if (currentCount >= total) {
      visibleItems.assignAll(filteredItems);
      hasMore.value = false;
    } else {
      final nextItems = filteredItems.skip(currentCount).take(pageSize).toList();
      visibleItems.addAll(nextItems);
      hasMore.value = currentCount + nextItems.length < total;
    }
  }

  void loadMore() {
    if (isLoadingMore.value || !hasMore.value) return;

    isLoadingMore.value = true;
    Future.delayed(const Duration(milliseconds: 300), () {
      _applyPagination();
      isLoadingMore.value = false;
    });
  }

  Future<void> refreshData() async {
    visibleItems.clear();
    hasMore.value = true;
    await loadAll();
  }
}
