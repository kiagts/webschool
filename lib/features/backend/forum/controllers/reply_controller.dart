import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_answer_model.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/forum/forum_topic_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';

import 'discussion_controller.dart';

class ReplyController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;
  final authors = RxMap<String, UserModel>({});
  final userVotes = RxMap<String, String>({});
  final userAnswerBookmarks = RxMap<String, bool>({}); // Track answer bookmarks
  final replies = RxList<ForumAnswerModel>([]);
  final totalAnswers = 0.obs; // Added for pagination
  final currentPage = 1.obs; // Added for pagination
  final totalPages = 1.obs; // Added for pagination
  final isLoadingReplies = false.obs; // Added for pagination
  final sortOption = RxString('Highest score');
  final isBookmarking = RxBool(false); // Track bookmarking state
  final post = Rx<ForumPostModel?>(null); // Store post data
  final topic = Rx<ForumTopicModel?>(null); // Store topic data
  final isModerator = RxBool(false); // Tracks if user is a moderator
  DocumentSnapshot? lastDoc; // Added for pagination
  String? postId; // Store postId for onReady
  int limit = 10; // Store limit for onReady

  ReplyController({this.postId, this.limit = 10}); // Constructor to accept postId and limit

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
      replies.value = querySnapshot.docs.map((doc) => ForumAnswerModel.fromFirestore(doc)).toList();
      if (querySnapshot.docs.isNotEmpty) {
        lastDoc = querySnapshot.docs.last;
      }

      // Fetch authors for the replies
      final authorIdsToFetch = replies.map((reply) => reply.authorId).toSet().toList(); // Get unique author IDs

      print('comment author ID ${authorIdsToFetch}');
      if (authorIdsToFetch.isNotEmpty) {
        final newAuthorIds = authorIdsToFetch.where((id) => !authors.containsKey(id)).toList();
        if (newAuthorIds.isNotEmpty) {
          final List<UserModel> fetchedAuthors = await UserService.getUserByListId(newAuthorIds);
          print(fetchedAuthors.length);
          print('featch Author ${fetchedAuthors.map((e) => e.toMap())}');

          for (var author in fetchedAuthors) {
            authors[author.id ?? ''] = author;
          }
        }
      }

      if (userId != null) {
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
                debugPrint('User $userId isModerator for topic $topicId: ${isModerator.value}, moderatorIds=${topic.value!.moderatorIds}');
              } else {
                topic.value = null;
                isModerator.value = false;
                debugPrint('Topic $topicId not found for post $postId');
              }
            } else {
              topic.value = null;
              isModerator.value = false;
              debugPrint('No topic_id found for post $postId');
            }
          } else {
            post.value = null;
            topic.value = null;
            isModerator.value = false;
            debugPrint('Post $postId not found');
          }
        } catch (e) {
          debugPrint('Error fetching post/topic: $e');
        }
      }
    } catch (e) {
      debugPrint('Error fetching replies: $e');
    } finally {
      isLoadingReplies.value = false;
    }
  }

  Future<void> submitReply({required String postId, required List<Map<String, dynamic>> replyBody, required BuildContext context}) async {
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('please_login_to_reply')), backgroundColor: Colors.red),
      );
      return;
    }

    try {
      final replyRef = dbRefs.forumAnswersRef.doc();
      final newReply = ForumAnswerModel(
        id: replyRef.id,
        postId: postId,
        authorId: userId!,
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

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('reply_submitted')), backgroundColor: Colors.green),
      );
    } catch (e) {
      debugPrint('Error submitting reply: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('failed_to_submit_reply')), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> editReply({required String answerId, required String postId, required List<Map<String, dynamic>> replyBody, required BuildContext context}) async {
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('please_login_to_reply')), backgroundColor: Colors.red),
      );
      return;
    }

    try {
      final replyRef = dbRefs.forumAnswersRef.doc(answerId);
      await replyRef.update({
        'body': replyBody,
        'updated_at': Timestamp.now(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('reply_updated')), backgroundColor: Colors.green),
      );
    } catch (e) {
      debugPrint('Error editing reply: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('failed_to_update_reply')), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> voteReply(String replyId, String voteType, String postId, BuildContext context) async {
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('please_login_to_vote')), backgroundColor: Colors.red),
      );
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

      await fetchReplies(postId, page: currentPage.value, limit: 10);
    } catch (e) {
      debugPrint('Error voting on reply: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('failed_to_vote')), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> toggleAnswerBookmark(String replyId, bool isBookmarked, BuildContext context) async {
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('please_login_to_bookmark')), backgroundColor: Colors.red),
      );
      return;
    }

    isBookmarking.value = true;
    final reply = replies.firstWhereOrNull((r) => r.id == replyId);
    final currentBookmarks = reply?.bookmarks ?? 0;
    final bookmarkDelta = isBookmarked ? -1 : 1;

    try {
      // Update local state optimistically
      if (reply != null) {
        replies[replies.indexOf(reply)] = reply.copyWith(bookmarks: currentBookmarks + bookmarkDelta);
      }
      userAnswerBookmarks[replyId] = !isBookmarked;

      final answerRef = dbRefs.forumAnswersRef.doc(replyId);
      final userProfileRef = dbRefs.userProfilesRef.doc(userId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        DocumentSnapshot answerSnapshot = await transaction.get(answerRef);
        if (!answerSnapshot.exists) throw Exception('Answer not found');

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
      // Revert local state on failure
      if (reply != null) {
        replies[replies.indexOf(reply)] = reply.copyWith(bookmarks: currentBookmarks);
      }
      userAnswerBookmarks[replyId] = isBookmarked;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('failed_to_toggle_bookmark')),
          backgroundColor: Colors.red,
          action: SnackBarAction(
            label: tr('retry'),
            textColor: Colors.white,
            onPressed: () => toggleAnswerBookmark(replyId, isBookmarked, context),
          ),
        ),
      );
    } finally {
      isBookmarking.value = false;
    }
  }

  Future<void> toggleAcceptReply(String replyId, bool isAccepted, String postId, BuildContext context) async {
    try {
      final replyRef = dbRefs.forumAnswersRef.doc(replyId);
      final postRef = dbRefs.forumPostsRef.doc(postId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final postDoc = await transaction.get(postRef);
        if (!postDoc.exists) throw Exception('Post not found');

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

      await fetchReplies(postId, page: currentPage.value, limit: 10);
      await Get.find<DiscussionController>().fetchPost(postId);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isAccepted ? tr('answer_accepted') : tr('answer_unaccepted')),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      debugPrint('Error toggling accept reply: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('failed_to_toggle_accept')), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> togglePinAnswer(String replyId, bool isPinned, String postId, BuildContext context) async {
    try {
      final replyRef = dbRefs.forumAnswersRef.doc(replyId);
      await replyRef.update({
        'is_pinned': isPinned,
        'updated_at': Timestamp.now(),
      });

      await fetchReplies(postId, page: currentPage.value, limit: 10);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isPinned ? tr('answer_pinned') : tr('answer_unpinned')),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      debugPrint('Error toggling pin answer: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('failed_to_toggle_pin')), backgroundColor: Colors.red),
      );
    }
  }

  UserModel? getAuthorById(String authorId) {
    return authors[authorId];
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
