import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_comment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';

class CommentController extends GetxController {
  final String answerId;
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  final comments = RxList<ForumCommentModel>([]);
  final authors = RxMap<String, UserModel>({});
  final isLoadingComments = false.obs;
  final isLoadingMoreComments = false.obs;
  final totalComments = 0.obs;
  final pageSize = 10;
  DocumentSnapshot? lastCommentDoc;

  CommentController(this.answerId);

  Future<void> fetchComments({required bool loadMore}) async {
    try {
      if (loadMore) {
        isLoadingMoreComments.value = true;
      } else {
        isLoadingComments.value = true;
        comments.clear();
        lastCommentDoc = null;
      }

      Query query = dbRefs.forumCommentsRef.where('answer_id', isEqualTo: answerId).orderBy('created_at', descending: true);

      // Fetch total count
      AggregateQuerySnapshot countSnapshot = await query.count().get();
      totalComments.value = countSnapshot.count ?? 0;

      // Apply pagination
      if (loadMore && lastCommentDoc != null) {
        query = query.startAfterDocument(lastCommentDoc!);
      }

      Query limitedQuery = query.limit(pageSize);
      QuerySnapshot querySnapshot = await limitedQuery.get();
      final newComments = querySnapshot.docs.map((doc) => ForumCommentModel.fromFirestore(doc)).toList();

      // Fetch authors for new comments
      final authorIdsToFetch = newComments.map((comment) => comment.authorId).toSet().toList();
      if (authorIdsToFetch.isNotEmpty) {
        final newAuthorIds = authorIdsToFetch.where((id) => !authors.containsKey(id)).toList();
        if (newAuthorIds.isNotEmpty) {
          final List<UserModel> fetchedAuthors = await UserService.getUserByListId(newAuthorIds);
          authors.addAll({for (var author in fetchedAuthors) author.id ?? '': author});
        }
      }

      if (loadMore) {
        comments.addAll(newComments);
      } else {
        comments.assignAll(newComments);
      }

      if (querySnapshot.docs.isNotEmpty) {
        lastCommentDoc = querySnapshot.docs.last;
      }
    } catch (e) {
      debugPrint('Error fetching comments for answer $answerId: $e');
    } finally {
      isLoadingComments.value = false;
      isLoadingMoreComments.value = false;
    }
  }

  Future<void> submitComment(String commentText, {String? commentId}) async {
    if (commentText.trim().isEmpty || userController.userData.value?.id == null) {
      return;
    }

    try {
      if (commentId == null) {
        final commentRef = dbRefs.forumCommentsRef.doc();
        final newComment = ForumCommentModel(
          id: commentRef.id,
          answerId: answerId,
          authorId: userController.userData.value!.id!,
          body: commentText.trim(),
          createdAt: Timestamp.now(),
          updatedAt: Timestamp.now(),
        );
        await commentRef.set(newComment.toFirestore());
        comments.insert(0, newComment);
        totalComments.value++;
      } else {
        final commentRef = dbRefs.forumCommentsRef.doc(commentId);
        await commentRef.update({
          'body': commentText.trim(),
          'updated_at': Timestamp.now(),
        });

        final index = comments.indexWhere((comment) => comment.id == commentId);
        if (index != -1) {
          final updatedComment = comments[index].copyWith(
            body: commentText.trim(),
            updatedAt: Timestamp.now(),
          );
          comments[index] = updatedComment;
        }
      }
    } catch (e) {
      debugPrint('Error submitting/editing comment for answer $answerId: $e');
      throw e; // Let the caller handle the error for UI feedback
    }
  }

  Future<void> deleteComment(String commentId) async {
    try {
      await dbRefs.forumCommentsRef.doc(commentId).delete();
      final index = comments.indexWhere((comment) => comment.id == commentId);
      if (index != -1) {
        comments.removeAt(index);
        totalComments.value--;
      }
    } catch (e) {
      debugPrint('Error deleting comment $commentId: $e');
      throw e; // Let the caller handle the error for UI feedback
    }
  }

  UserModel? getAuthorById(String authorId) {
    return authors[authorId];
  }
}
