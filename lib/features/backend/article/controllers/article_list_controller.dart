import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/article/article_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ArticleListController extends GetxController {
  final BuildContext context;
  ArticleListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();

  final searchQuery = ''.obs;
  String _lastSearchQuery = '';

  final displayItems = RxList<ArticleModel>([]);
  DocumentSnapshot? _lastDocument;
  final totalArticles = RxInt(0);
  int pageSize = 20;
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);

  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);

  final searchController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    searchQuery.listen((query) {
      if (query != _lastSearchQuery) {
        _lastSearchQuery = query;
        currentPage.value = 1;
        _lastDocument = null;
        displayItems.clear();
        firstLoading.value = true;
        getData();
      }
    });
    getData();
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.articlesRef.orderBy('published_at', descending: true);

      if (searchQuery.value.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchQuery.value.trim().toLowerCase());
      }

      // Hitung total hanya di halaman pertama untuk optimasi performa
      if (currentPage.value == 1) {
        QuerySnapshot totalSnapshot = await query.get();
        totalArticles.value = totalSnapshot.size;
      }

      // Pagination
      query = query.limit(pageSize);
      if (_lastDocument != null && currentPage.value > 1) {
        query = query.startAfterDocument(_lastDocument!);
      }

      QuerySnapshot querySnapshot = await query.get();
      List<ArticleModel> newItems = querySnapshot.docs.map((doc) => ArticleModel.fromFirestore(doc)).toList();

      if (querySnapshot.docs.isNotEmpty) {
        _lastDocument = querySnapshot.docs.last;
        hasMorePages.value = querySnapshot.docs.length == pageSize;
      } else {
        if (currentPage.value == 1) _lastDocument = null;
        hasMorePages.value = false;
      }

      // Infinite Pagination
      if (currentPage.value == 1) {
        displayItems.assignAll(newItems);
      } else {
        displayItems.addAll(newItems);
      }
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

  void loadMore() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      getData();
    }
  }

  Future<void> refreshData({bool reset = false}) async {
    firstLoading.value = true;
    isLoading.value = false;
    currentPage.value = 1;
    _lastDocument = null;
    displayItems.clear();
    if (reset) {
      searchQuery.value = '';
      searchController.clear();
    }
    await getData();
  }

  Future<bool> deleteData({
    required ArticleModel article,
    required BuildContext context,
  }) async {
    if (article.id == null) return false;

    try {
      await dbRefs.articlesRef.doc(article.id).delete();
      displayItems.removeWhere((item) => item.id == article.id);

      AppSnackbar.success(context, AppHelper.translate('article_deleted'));
      return true;
    } catch (e) {
      debugPrint('Delete article failed: $e');
      AppSnackbar.error(context, AppHelper.translate('delete_failed'));
      return false;
    }
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }
}
