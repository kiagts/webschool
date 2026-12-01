// my_posts_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class MyPostsController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final posts = RxList<ForumPostModel>([]);
  // HAPUS: final authors = <UserModel>[].obs;

  final totalPosts = 0.obs;
  final isLoading = false.obs;
  final currentPage = 1.obs;
  final totalPages = 1.obs;
  final pageSize = 10.obs; // Default page size

  // Cache cursor paginasi agar tidak query ulang dokumen yang sama
  final Map<int, DocumentSnapshot> pageCursors = {};

  @override
  void onInit() {
    super.onInit();
    fetchMyPosts();
  }

  Future<void> fetchMyPosts({int page = 1}) async {
    try {
      isLoading.value = true;
      currentPage.value = page;

      // Get the current user's ID
      final userId = userController.userData.value?.id;
      if (userId == null) {
        debugPrint('User ID not found.');
        posts.clear();
        return;
      }

      // Build the query to fetch the user's posts
      Query query = dbRefs.forumPostsRef.where('author_id', isEqualTo: userId).where('type', isEqualTo: 'question').orderBy('created_at', descending: true);

      // Hitung total untuk paginasi (hanya dihitung ulang jika refresh dari hal 1)
      if (page == 1) {
        pageCursors.clear();
        AggregateQuerySnapshot countSnapshot = await query.count().get();
        totalPosts.value = countSnapshot.count ?? 0;
        totalPages.value = (totalPosts.value / pageSize.value).ceil();
      }

      // [OPTIMASI PAGINASI CURSOR]
      if (page > 1) {
        if (pageCursors.containsKey(page)) {
          // Sangat cepat: Gunakan cursor yang sudah di-cache
          query = query.startAfterDocument(pageCursors[page]!);
        } else {
          // Fallback: Jika user melompat halaman
          Query prevPageQuery = query.limit(pageSize.value * (page - 1));
          QuerySnapshot prevSnapshot = await prevPageQuery.get();
          if (prevSnapshot.docs.isNotEmpty) {
            query = query.startAfterDocument(prevSnapshot.docs.last);
            pageCursors[page] = prevSnapshot.docs.last;
          }
        }
      }

      // Ambil data halaman saat ini
      QuerySnapshot querySnapshot = await query.limit(pageSize.value).get();
      List<ForumPostModel> fetchedPosts = querySnapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList();

      // Simpan dokumen terakhir untuk cursor halaman berikutnya
      if (querySnapshot.docs.isNotEmpty) {
        pageCursors[page + 1] = querySnapshot.docs.last;
      }

      // Data langsung diset (sangat cepat)
      posts.value = fetchedPosts;
    } catch (e) {
      debugPrint('Error fetching my posts: $e');
      posts.clear();
    } finally {
      isLoading.value = false;
    }
  }

  void changePageSize(int newSize) {
    pageSize.value = newSize;
    fetchMyPosts(page: 1); // Reset to first page when page size changes
  }

  void goToPage(int page) {
    if (page < 1 || page > totalPages.value) return;
    fetchMyPosts(page: page);
  }
}
