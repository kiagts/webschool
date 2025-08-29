import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';

class TagPostsController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final String tag; // The tag to filter posts by
  final posts = RxList<ForumPostModel>([]);
  final List<UserModel> authors = [];
  final totalPosts = 0.obs;
  final isLoading = false.obs;
  final currentPage = 1.obs;
  final totalPages = 1.obs;
  final pageSize = 15.obs; // Default page size

  TagPostsController({required this.tag});

  @override
  void onInit() {
    super.onInit();
    fetchPostsForTag();
  }

  Future<void> fetchPostsForTag({int page = 1}) async {
    try {
      isLoading.value = true;
      currentPage.value = page;

      debugPrint('tag $tag');

      // Build the query to fetch posts with the specific tag
      Query query = dbRefs.forumPostsRef.where('type', isEqualTo: 'question').where('tags', arrayContains: tag).orderBy('created_at', descending: true);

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

      // Fetch authors for the posts
      List<String> authorIdsToFetch = [];
      for (var post in fetchedPosts) {
        if (!authors.any((author) => author.id == post.authorId) && !authorIdsToFetch.contains(post.authorId)) {
          authorIdsToFetch.add(post.authorId);
        }
      }

      if (authorIdsToFetch.isNotEmpty) {
        List<UserModel> fetchedAuthors = await UserService.getUserByListId(authorIdsToFetch);
        authors.addAll(fetchedAuthors);
      }

      posts.clear();
      posts.addAll(fetchedPosts);
    } catch (e) {
      debugPrint('Error fetching posts for tag "$tag": $e');
      posts.clear();
    } finally {
      isLoading.value = false;
    }
  }

  void changePageSize(int newSize) {
    pageSize.value = newSize;
    fetchPostsForTag(page: 1); // Reset to first page when page size changes
  }

  void goToPage(int page) {
    if (page < 1 || page > totalPages.value) return;
    fetchPostsForTag(page: page);
  }

  UserModel? getAuthorById(String authorId) {
    return authors.firstWhereOrNull((author) => author.id == authorId);
  }
}
