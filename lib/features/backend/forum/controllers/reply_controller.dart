// reply_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_answer_model.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/forum/forum_topic_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ReplyController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;

  final userVotes = RxMap<String, String>({});
  final userAnswerBookmarks = RxMap<String, bool>({});
  final replies = RxList<ForumAnswerModel>([]);
  final totalAnswers = 0.obs;
  final currentPage = 1.obs;
  final totalPages = 1.obs;
  final isLoadingReplies = false.obs;
  final sortOption = RxString('Highest score');
  final isBookmarking = RxBool(false);
  final post = Rx<ForumPostModel?>(null);
  final topic = Rx<ForumTopicModel?>(null);
  final isModerator = RxBool(false);

  DocumentSnapshot? lastDoc;
  String? postId;
  int limit = 10;

  ReplyController({this.postId, this.limit = 10});

  @override
  void onReady() {
    super.onReady();
    _fetchUserVotes();
    _fetchUserAnswerBookmarks();
    if (postId != null) {
      fetchReplies(postId!, page: 1, limit: limit);
    }
  }

  Future<void> _fetchUserVotes() async {
    if (userId == null) return;
    try {
      QuerySnapshot query = await dbRefs.userProfilesRef.doc(userId).collection('votes').get();
      for (var doc in query.docs) {
        userVotes[doc.id] = doc['vote_type'] as String;
      }
    } catch (e) {
      debugPrint('Error fetching user votes: $e');
    }
  }

  Future<void> _fetchUserAnswerBookmarks() async {
    if (userId == null) return;
    try {
      DocumentSnapshot profileSnapshot = await dbRefs.userProfilesRef.doc(userId).get();
      if (profileSnapshot.exists) {
        List<String> bookmarkedAnswers = List<String>.from((profileSnapshot.data() as Map<String, dynamic>)['bookmarked_answers'] ?? []);
        for (var answerId in bookmarkedAnswers) {
          userAnswerBookmarks[answerId] = true;
        }
      }
    } catch (e) {
      debugPrint('Error fetching user answer bookmarks: $e');
    }
  }

  Future<void> fetchReplies(String postId, {required int page, required int limit}) async {
    try {
      isLoadingReplies.value = true;
      currentPage.value = page;

      Query query = dbRefs.forumAnswersRef.where('post_id', isEqualTo: postId);

      switch (sortOption.value) {
        case 'Highest score':
          query = query.orderBy('upvotes', descending: true).orderBy('created_at', descending: true);
          break;
        case 'Oldest':
          query = query.orderBy('created_at', descending: false);
          break;
        case 'Newest':
          query = query.orderBy('created_at', descending: true);
          break;
        default:
          query = query.orderBy('upvotes', descending: true);
      }

      AggregateQuerySnapshot countSnapshot = await query.count().get();
      totalAnswers.value = countSnapshot.count ?? 0;
      totalPages.value = (totalAnswers.value / limit).ceil();

      if (page > 1 && lastDoc != null) {
        query = query.startAfterDocument(lastDoc!);
      } else {
        lastDoc = null;
      }

      Query limitedQuery = query.limit(limit);
      QuerySnapshot querySnapshot = await limitedQuery.get();

      // Data balasan langsung diset ke state (Sangat cepat karena tidak menunggu fetch user)
      replies.value = querySnapshot.docs.map((doc) => ForumAnswerModel.fromFirestore(doc)).toList();

      if (querySnapshot.docs.isNotEmpty) {
        lastDoc = querySnapshot.docs.last;
      }

      // BACKGROUND FETCH: Mengambil status moderator (tanpa menahan render balasan)
      _fetchTopicDataForModeration(postId);
    } catch (e) {
      debugPrint('Error fetching replies: $e');
    } finally {
      isLoadingReplies.value = false;
    }
  }

  // Dipisah agar tidak mem-blokir proses render list balasan
  Future<void> _fetchTopicDataForModeration(String postId) async {
    if (userId == null) return;
    try {
      final postSnapshot = await dbRefs.forumPostsRef.doc(postId).get();
      if (postSnapshot.exists) {
        post.value = ForumPostModel.fromFirestore(postSnapshot);
        final topicId = post.value?.topicId;
        if (topicId != null) {
          final topicSnapshot = await dbRefs.forumTopicRef.doc(topicId).get();
          if (topicSnapshot.exists) {
            topic.value = ForumTopicModel.fromFirestore(topicSnapshot);
            isModerator.value = topic.value!.moderatorIds.contains(userId);
          } else {
            topic.value = null;
            isModerator.value = false;
          }
        }
      }
    } catch (e) {
      debugPrint('Error fetching post/topic for moderation check: $e');
    }
  }

  Future<void> submitReply({required String postId, required List<Map<String, dynamic>> replyBody, required BuildContext context}) async {
    if (userId == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('please_login_to_reply').toSentenceCase());
      }
      return;
    }

    try {
      final replyRef = dbRefs.forumAnswersRef.doc();

      // PENERAPAN DENORMALISASI
      String authorName = userController.userData.value?.name ?? 'Unknown';
      String? authorAvatar = userController.userData.value?.image;
      String? schoolId = userController.userData.value?.schoolId;

      final newReply = ForumAnswerModel(
        id: replyRef.id,
        postId: postId,
        authorId: userId!,
        schoolId: schoolId ?? '',
        authorName: authorName, // Disematkan saat buat
        authorAvatar: authorAvatar, // Disematkan saat buat
        body: replyBody,
        createdAt: Timestamp.now(),
        updatedAt: Timestamp.now(),
        upvotes: 0,
        downvotes: 0,
        isAccepted: false,
        isPinned: false,
      );

      await replyRef.set(newReply.toFirestore());

      dbRefs.forumPostsRef.doc(postId).set({'replies': FieldValue.increment(1)}, SetOptions(merge: true));

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('reply_submitted').toSentenceCase());
      }
    } catch (e) {
      debugPrint('Error submitting reply: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_submit_reply').toSentenceCase());
      }
    }
  }

  Future<void> editReply({required String answerId, required String postId, required List<Map<String, dynamic>> replyBody, required BuildContext context}) async {
    if (userId == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('please_login_to_reply').toSentenceCase());
      }
      return;
    }

    try {
      final replyRef = dbRefs.forumAnswersRef.doc(answerId);

      // Opsional: Perbarui juga data nama/avatar jika user sempat mengubah profilnya
      String authorName = userController.userData.value?.name ?? 'Unknown';
      String? authorAvatar = userController.userData.value?.image;

      await replyRef.update({
        'body': replyBody,
        'author_name': authorName,
        'author_avatar': authorAvatar,
        'updated_at': Timestamp.now(),
      });

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('reply_updated').toSentenceCase());
      }
    } catch (e) {
      debugPrint('Error editing reply: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_update_reply').toSentenceCase());
      }
    }
  }

  Future<void> voteReply(String replyId, String voteType, String postId, BuildContext context) async {
    if (userId == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('please_login_to_vote').toSentenceCase());
      }
      return;
    }

    try {
      final replyRef = dbRefs.forumAnswersRef.doc(replyId);
      final userVoteRef = dbRefs.userProfilesRef.doc(userId).collection('votes').doc(replyId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final replyDoc = await transaction.get(replyRef);
        if (!replyDoc.exists) throw Exception('Reply not found');

        final currentVote = userVotes[replyId];
        int upvotes = replyDoc['upvotes'] ?? 0;
        int downvotes = replyDoc['downvotes'] ?? 0;

        if (currentVote == voteType) {
          if (voteType == 'upvote') upvotes--;
          if (voteType == 'downvote') downvotes--;
          transaction.delete(userVoteRef);
          userVotes.remove(replyId);
        } else {
          if (currentVote == 'upvote') upvotes--;
          if (currentVote == 'downvote') downvotes--;
          if (voteType == 'upvote') upvotes++;
          if (voteType == 'downvote') downvotes++;
          transaction.set(userVoteRef, {'vote_type': voteType, 'updated_at': Timestamp.now()});
          userVotes[replyId] = voteType;
        }

        transaction.update(replyRef, {
          'upvotes': upvotes,
          'downvotes': downvotes,
          'updated_at': Timestamp.now(),
        });
      });

      // Refresh list
      await fetchReplies(postId, page: currentPage.value, limit: limit);
    } catch (e) {
      debugPrint('Error voting on reply: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_vote').toSentenceCase());
      }
    }
  }

  Future<void> toggleAnswerBookmark(String replyId, bool isBookmarked, BuildContext context) async {
    if (userId == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('please_login_to_bookmark').toSentenceCase());
      }
      return;
    }

    isBookmarking.value = true;
    final reply = replies.firstWhereOrNull((r) => r.id == replyId);
    final currentBookmarks = reply?.bookmarks ?? 0;
    final bookmarkDelta = isBookmarked ? -1 : 1;

    try {
      if (reply != null) {
        replies[replies.indexOf(reply)] = reply.copyWith(bookmarks: currentBookmarks + bookmarkDelta);
      }
      userAnswerBookmarks[replyId] = !isBookmarked;

      final answerRef = dbRefs.forumAnswersRef.doc(replyId);
      final userProfileRef = dbRefs.userProfilesRef.doc(userId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        DocumentSnapshot profileSnapshot = await transaction.get(userProfileRef);
        List<String> bookmarkedAnswers = profileSnapshot.exists ? List<String>.from((profileSnapshot.data() as Map<String, dynamic>)['bookmarked_answers'] ?? []) : [];

        transaction.update(answerRef, {
          'bookmarks': FieldValue.increment(bookmarkDelta),
          'updated_at': Timestamp.now(),
        });

        if (isBookmarked) {
          bookmarkedAnswers.remove(replyId);
        } else {
          if (!bookmarkedAnswers.contains(replyId)) {
            bookmarkedAnswers.add(replyId);
          }
        }

        transaction.update(userProfileRef, {
          'bookmarked_answers': bookmarkedAnswers,
          'updated_at': Timestamp.now(),
        });
      });
    } catch (e) {
      debugPrint('Error toggling answer bookmark: $e');
      if (reply != null) {
        replies[replies.indexOf(reply)] = reply.copyWith(bookmarks: currentBookmarks);
      }
      userAnswerBookmarks[replyId] = isBookmarked;
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('failed_to_toggle_bookmark').toSentenceCase(),
        );
      }
    } finally {
      isBookmarking.value = false;
    }
  }

  Future<void> toggleAcceptReply(String replyId, bool isAccepted, String postId, BuildContext context) async {
    try {
      final replyRef = dbRefs.forumAnswersRef.doc(replyId);
      final postRef = dbRefs.forumPostsRef.doc(postId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        transaction.update(replyRef, {
          'is_accepted': isAccepted,
          'updated_at': Timestamp.now(),
        });

        transaction.update(postRef, {
          'accepted_answer_id': isAccepted ? replyId : null,
          'is_accepted': isAccepted ? true : false,
          'updated_at': Timestamp.now(),
        });
      });

      await fetchReplies(postId, page: currentPage.value, limit: limit);

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate(isAccepted ? 'answer_accepted' : 'answer_unaccepted').toSentenceCase());
      }
    } catch (e) {
      debugPrint('Error toggling accept reply: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_toggle_accept').toSentenceCase());
      }
    }
  }

  Future<void> togglePinAnswer(String replyId, bool isPinned, String postId, BuildContext context) async {
    try {
      final replyRef = dbRefs.forumAnswersRef.doc(replyId);
      await replyRef.update({
        'is_pinned': isPinned,
        'updated_at': Timestamp.now(),
      });

      await fetchReplies(postId, page: currentPage.value, limit: limit);

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate(isPinned ? 'answer_pinned' : 'answer_unpinned').toSentenceCase());
      }
    } catch (e) {
      debugPrint('Error toggling pin answer: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_toggle_pin').toSentenceCase());
      }
    }
  }

  List<ForumAnswerModel> getSortedReplies(String acceptedAnswerId) {
    List<ForumAnswerModel> sortedReplies = List.from(replies);
    sortedReplies.sort((a, b) {
      if (a.id == acceptedAnswerId) return -1;
      if (b.id == acceptedAnswerId) return 1;
      if (a.isPinned && !b.isPinned) return -1;
      if (!a.isPinned && b.isPinned) return 1;
      return 0;
    });
    return sortedReplies;
  }

  void setSortOption(String option) {
    sortOption.value = option;
  }
}
