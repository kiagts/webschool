// comment_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_comment_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class CommentController extends GetxController {
  final String answerId;
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final comments = RxList<ForumCommentModel>([]);
  // Map authors dan getAuthorById sudah dihapus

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

      // OPTIMASI: Hitung total (count) HANYA pada load pertama
      // Jangan hitung ulang jika hanya melakukan "Load More" agar hemat read operations.
      if (!loadMore) {
        AggregateQuerySnapshot countSnapshot = await query.count().get();
        totalComments.value = countSnapshot.count ?? 0;
      }

      // Terapkan Paginasi
      if (loadMore && lastCommentDoc != null) {
        query = query.startAfterDocument(lastCommentDoc!);
      }

      Query limitedQuery = query.limit(pageSize);
      QuerySnapshot querySnapshot = await limitedQuery.get();

      // Render data instan dari dokumen Firestore (karena sudah didenormalisasi)
      final newComments = querySnapshot.docs.map((doc) => ForumCommentModel.fromFirestore(doc)).toList();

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
    final userData = userController.userData.value;
    if (commentText.trim().isEmpty || userData?.id == null) {
      return;
    }

    try {
      // Siapkan data denormalisasi
      String authorName = userData?.name ?? 'Unknown';
      String? authorAvatar = userData?.image;
      String? schoolId = userData?.schoolId;

      if (commentId == null) {
        // --- BUAT KOMENTAR BARU ---
        final commentRef = dbRefs.forumCommentsRef.doc();
        final newComment = ForumCommentModel(
          id: commentRef.id,
          answerId: answerId,
          authorId: userData!.id!,
          schoolId: schoolId ?? '',
          authorName: authorName, // Disematkan langsung ke dokumen
          authorAvatar: authorAvatar, // Disematkan langsung ke dokumen
          body: commentText.trim(),
          createdAt: Timestamp.now(),
          updatedAt: Timestamp.now(),
        );

        await commentRef.set(newComment.toFirestore());
        comments.insert(0, newComment);
        totalComments.value++;
      } else {
        // --- UPDATE KOMENTAR (EDIT) ---
        final commentRef = dbRefs.forumCommentsRef.doc(commentId);
        await commentRef.update({
          'body': commentText.trim(),
          'author_name': authorName, // Timpa dengan data profil terbaru jika berubah
          'author_avatar': authorAvatar,
          'updated_at': Timestamp.now(),
        });

        // Update state lokal (UI) tanpa fetch ulang ke database
        final index = comments.indexWhere((comment) => comment.id == commentId);
        if (index != -1) {
          final updatedComment = comments[index].copyWith(
            body: commentText.trim(),
            authorName: authorName,
            authorAvatar: authorAvatar,
            updatedAt: Timestamp.now(),
          );
          comments[index] = updatedComment;
        }
      }
    } catch (e) {
      debugPrint('Error submitting/editing comment for answer $answerId: $e');
      throw e; // Biarkan UI/View yang menampilkan feedback error
    }
  }

  Future<void> deleteComment(String commentId) async {
    try {
      await dbRefs.forumCommentsRef.doc(commentId).delete();

      // Update state lokal (UI)
      final index = comments.indexWhere((comment) => comment.id == commentId);
      if (index != -1) {
        comments.removeAt(index);
        totalComments.value--;
      }
    } catch (e) {
      debugPrint('Error deleting comment $commentId: $e');
      throw e;
    }
  }
}
