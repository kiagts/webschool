import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class MyPostsController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  final posts = RxList<ForumPostModel>([]);
  final authors = <UserModel>[].obs; // Store authors for display
  final totalPosts = 0.obs;
  final isLoading = false.obs;
  final currentPage = 1.obs;
  final totalPages = 1.obs;
  final pageSize = 10.obs; // Default page size, matching ForumPage options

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
        isLoading.value = false;
        return;
      }

      // Build the query to fetch the user's posts
      Query query = dbRefs.forumPostsRef.where('author_id', isEqualTo: userId).where('type', isEqualTo: 'question').orderBy('created_at', descending: true);

      // Get total count of posts for pagination
      AggregateQuerySnapshot countSnapshot = await query.count().get();
      totalPosts.value = countSnapshot.count ?? 0;
      totalPages.value = (totalPosts.value / pageSize.value).ceil();

      // Implement pagination
      if (page > 1) {
        Query prevPageQuery = query.limit(pageSize.value * (page - 1));
        QuerySnapshot prevSnapshot = await prevPageQuery.get();
        if (prevSnapshot.docs.isNotEmpty) {
          DocumentSnapshot lastDoc = prevSnapshot.docs.last;
          query = query.startAfterDocument(lastDoc);
        }
      }

      Query limitedQuery = query.limit(pageSize.value);
      QuerySnapshot querySnapshot = await limitedQuery.get();
      List<ForumPostModel> fetchedPosts = querySnapshot.docs.map((doc) => ForumPostModel.fromFirestore(doc)).toList();

      // Update authors list (though in this case, the author is the current user)
      authors.clear();
      if (userController.userData.value != null) {
        authors.add(userController.userData.value!);
      }

      posts.clear();
      posts.addAll(fetchedPosts);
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

  UserModel? getAuthorById(String authorId) {
    return authors.firstWhereOrNull((author) => author.id == authorId);
  }
}
