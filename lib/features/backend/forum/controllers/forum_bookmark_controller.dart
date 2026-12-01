// forum_bookmark_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_answer_model.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/user/user_profile.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class ForumBookmarkController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;

  final bookmarkedItems = RxList<Map<String, dynamic>>([]);
  final isLoading = false.obs;
  final firstLoading = true.obs;
  final currentPage = 1.obs;
  final totalPages = 1.obs;
  final pageSize = RxInt(10); // 10 items per page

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

      // Fetch user profile untuk mendapatkan ID post/answer yang di-bookmark
      DocumentSnapshot userDoc = await dbRefs.userProfilesRef.doc(userId).get();
      if (!userDoc.exists) {
        bookmarkedItems.clear();
        totalPages.value = 1;
        return;
      }
      UserProfileModel userProfile = UserProfileModel.fromFirestore(userDoc);

      List<String> bookmarkedPostIds = userProfile.bookmarkedPosts;
      List<String> bookmarkedAnswerIds = userProfile.bookmarkedAnswers;

      // Kalkulasi paginasi
      int totalItems = bookmarkedPostIds.length + bookmarkedAnswerIds.length;
      totalPages.value = (totalItems / pageSize.value).ceil();

      int startIndex = (page - 1) * pageSize.value;
      int endIndex = startIndex + pageSize.value;
      List<String> pageItemIds = [];
      List<String> itemTypes = [];

      // Gabungkan ID post dan answer
      List<Map<String, String>> allItems = [];
      allItems.addAll(bookmarkedPostIds.map((id) => {'id': id, 'type': 'post'}));
      allItems.addAll(bookmarkedAnswerIds.map((id) => {'id': id, 'type': 'answer'}));

      // Potong sesuai limit halaman (slice)
      if (startIndex < allItems.length) {
        var pageItems = allItems.sublist(startIndex, endIndex.clamp(0, allItems.length));
        pageItemIds = pageItems.map((item) => item['id']!).toList();
        itemTypes = pageItems.map((item) => item['type']!).toList();
      }

      List<Map<String, dynamic>> items = [];

      // Pisahkan ID Post dan Answer untuk batching whereIn
      List<String> postIds = pageItemIds.asMap().entries.where((entry) => itemTypes[entry.key] == 'post').map((entry) => entry.value).toList();
      List<String> answerIds = pageItemIds.asMap().entries.where((entry) => itemTypes[entry.key] == 'answer').map((entry) => entry.value).toList();

      // Fetch Posts dalam chunk maksimal 10
      if (postIds.isNotEmpty) {
        for (int i = 0; i < postIds.length; i += 10) {
          List<String> chunk = postIds.sublist(i, (i + 10).clamp(0, postIds.length));
          QuerySnapshot postDocs = await dbRefs.forumPostsRef.where(FieldPath.documentId, whereIn: chunk).get();

          for (var doc in postDocs.docs) {
            ForumPostModel post = ForumPostModel.fromFirestore(doc);
            items.add({'type': 'post', 'data': post});
          }
        }
      }

      // Fetch Answers dalam chunk maksimal 10
      if (answerIds.isNotEmpty) {
        for (int i = 0; i < answerIds.length; i += 10) {
          List<String> chunk = answerIds.sublist(i, (i + 10).clamp(0, answerIds.length));
          QuerySnapshot answerDocs = await dbRefs.forumAnswersRef.where(FieldPath.documentId, whereIn: chunk).get();
          for (var doc in answerDocs.docs) {
            ForumAnswerModel answer = ForumAnswerModel.fromFirestore(doc);
            items.add({'type': 'answer', 'data': answer});

            // Ambil Parent Post untuk konteks di UI bookmark
            DocumentSnapshot postDoc = await dbRefs.forumPostsRef.doc(answer.postId).get();
            if (postDoc.exists) {
              ForumPostModel post = ForumPostModel.fromFirestore(postDoc);
              items.last['post'] = post;
            }
          }
        }
      }

      // Urutkan ulang sesuai urutan awal array bookmark di Profil User
      items.sort((a, b) {
        int indexA = pageItemIds.indexOf(a['data'].id);
        int indexB = pageItemIds.indexOf(b['data'].id);
        return indexA.compareTo(indexB);
      });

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
      // Optimistic update pada UI
      bookmarkedItems.removeWhere((item) => item['data'].id == itemId);

      // Update Firestore
      DocumentReference userProfileRef = dbRefs.userProfilesRef.doc(userId);
      String field = type == 'post' ? 'bookmarked_posts' : 'bookmarked_answers';
      await userProfileRef.update({
        field: FieldValue.arrayRemove([itemId]),
      });

      // Refresh list agar paginasi tetap akurat
      await fetchBookmarkedItems(page: currentPage.value);
    } catch (e) {
      debugPrint('Error unbookmarking item: $e');
      // Revert UI jika gagal
      await fetchBookmarkedItems(page: currentPage.value);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppHelper.translate("failed_remove_bookmark")),
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }
}
