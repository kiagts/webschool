import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_answer_model.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/user/user_profile.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';

class ForumBookmarkController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;

  final bookmarkedItems = RxList<Map<String, dynamic>>([]);
  final authors = RxList<UserModel>([]);
  final isLoading = false.obs;
  final firstLoading = true.obs;
  final currentPage = 1.obs;
  final totalPages = 1.obs;
  final pageSize = 10; // 10 items per page

  @override
  void onReady() {
    super.onReady();
    fetchBookmarkedItems(page: 1);
  }

  Future<void> fetchBookmarkedItems({int page = 1}) async {
    if (userId == null) {
      debugPrint('User not authenticated');
      return;
    }

    try {
      isLoading.value = true;
      currentPage.value = page;

      // Fetch user profile to get bookmarked posts and answers
      DocumentSnapshot userDoc = await dbRefs.userProfilesRef.doc(userId).get();
      if (!userDoc.exists) {
        bookmarkedItems.clear();
        totalPages.value = 1;
        return;
      }
      UserProfileModel userProfile = UserProfileModel.fromFirestore(userDoc);

      print('bookmark ${userProfile.bookmarkedPosts}');

      // Combine bookmarked posts and answers
      List<String> bookmarkedPostIds = userProfile.bookmarkedPosts;
      List<String> bookmarkedAnswerIds = userProfile.bookmarkedAnswers;

      // Calculate pagination
      int totalItems = bookmarkedPostIds.length + bookmarkedAnswerIds.length;
      totalPages.value = (totalItems / pageSize).ceil();

      // Determine items for the current page
      int startIndex = (page - 1) * pageSize;
      int endIndex = startIndex + pageSize;
      List<String> pageItemIds = [];
      List<String> itemTypes = [];

      // Combine posts and answers, sorted by bookmark order
      List<Map<String, String>> allItems = [];
      allItems.addAll(bookmarkedPostIds.map((id) => {'id': id, 'type': 'post'}));
      allItems.addAll(bookmarkedAnswerIds.map((id) => {'id': id, 'type': 'answer'}));

      // Slice for current page
      if (startIndex < allItems.length) {
        var pageItems = allItems.sublist(startIndex, endIndex.clamp(0, allItems.length));
        pageItemIds = pageItems.map((item) => item['id']!).toList();
        itemTypes = pageItems.map((item) => item['type']!).toList();
      }

      // Fetch items using whereIn with chunking
      List<Map<String, dynamic>> items = [];
      List<String> authorIdsToFetch = [];

      // Separate post and answer IDs
      List<String> postIds = pageItemIds.asMap().entries.where((entry) => itemTypes[entry.key] == 'post').map((entry) => entry.value).toList();
      List<String> answerIds = pageItemIds.asMap().entries.where((entry) => itemTypes[entry.key] == 'answer').map((entry) => entry.value).toList();

      // Fetch posts in chunks of 10
      if (postIds.isNotEmpty) {
        for (int i = 0; i < postIds.length; i += 10) {
          List<String> chunk = postIds.sublist(i, (i + 10).clamp(0, postIds.length));
          QuerySnapshot postDocs = await dbRefs.forumPostsRef.where('id', whereIn: chunk).get();
          print(chunk);
          print(postDocs.size);

          for (var doc in postDocs.docs) {
            ForumPostModel post = ForumPostModel.fromFirestore(doc);
            items.add({'type': 'post', 'data': post});
            if (!authors.any((author) => author.id == post.authorId) && !authorIdsToFetch.contains(post.authorId)) {
              authorIdsToFetch.add(post.authorId);
            }
          }
        }
      }

      // Fetch answers in chunks of 10
      if (answerIds.isNotEmpty) {
        for (int i = 0; i < answerIds.length; i += 10) {
          List<String> chunk = answerIds.sublist(i, (i + 10).clamp(0, answerIds.length));
          QuerySnapshot answerDocs = await dbRefs.forumAnswersRef.where('id', whereIn: chunk).get();
          for (var doc in answerDocs.docs) {
            ForumAnswerModel answer = ForumAnswerModel.fromFirestore(doc);
            items.add({'type': 'answer', 'data': answer});
            if (!authors.any((author) => author.id == answer.authorId) && !authorIdsToFetch.contains(answer.authorId)) {
              authorIdsToFetch.add(answer.authorId);
            }
            // Fetch parent post for context
            DocumentSnapshot postDoc = await dbRefs.forumPostsRef.doc(answer.postId).get();
            if (postDoc.exists) {
              ForumPostModel post = ForumPostModel.fromFirestore(postDoc);
              items.last['post'] = post;
              if (!authors.any((author) => author.id == post.authorId) && !authorIdsToFetch.contains(post.authorId)) {
                authorIdsToFetch.add(post.authorId);
              }
            }
          }
        }
      }

      // Sort items to match the order of pageItemIds
      items.sort((a, b) {
        int indexA = pageItemIds.indexOf(a['data'].id);
        int indexB = pageItemIds.indexOf(b['data'].id);
        return indexA.compareTo(indexB);
      });

      // Fetch authors
      if (authorIdsToFetch.isNotEmpty) {
        List<UserModel> fetchedAuthors = await UserService.getUserByListId(authorIdsToFetch);
        authors.addAll(fetchedAuthors);
      }

      bookmarkedItems.value = items;
    } catch (e) {
      debugPrint('Error fetching bookmarked items: $e');
      bookmarkedItems.clear();
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  Future<void> unbookmarkItem(String itemId, String type, BuildContext context) async {
    if (userId == null) {
      debugPrint('User not authenticated');
      return;
    }

    try {
      // Optimistically update UI
      bookmarkedItems.removeWhere((item) => item['data'].id == itemId);

      // Update Firestore
      DocumentReference userProfileRef = dbRefs.userProfilesRef.doc(userId);
      String field = type == 'post' ? 'bookmarked_posts' : 'bookmarked_answers';
      await userProfileRef.update({
        field: FieldValue.arrayRemove([itemId]),
      });

      // Refresh the list to ensure pagination is correct
      await fetchBookmarkedItems(page: currentPage.value);
    } catch (e) {
      debugPrint('Error unbookmarking item: $e');
      // Revert UI if update fails
      await fetchBookmarkedItems(page: currentPage.value);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to remove bookmark'),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  UserModel? getAuthorById(String authorId) {
    return authors.firstWhereOrNull((author) => author.id == authorId);
  }
}
