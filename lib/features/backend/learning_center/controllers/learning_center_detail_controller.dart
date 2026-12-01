import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/learning_center/learning_center_content_model.dart';
import 'package:skulhub/models/learning_center/learning_center_feed_post_model.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/fcm_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../helpers/learning_center_helper.dart';

class LearningCenterDetailController extends GetxController {
  final String learningCenterId;
  LearningCenterDetailController({required this.learningCenterId});

  final UserController _userController = Get.find<UserController>();
  final Rx<LearningCenter?> learningCenter = Rx<LearningCenter?>(null);
  final RxBool isLoading = true.obs;
  final RxString filterType = 'all'.obs;
  final replyTo = RxnString();
  final RxList<QuizQuestion> quizQuestions = <QuizQuestion>[].obs;
  final TextEditingController quizTitleController = TextEditingController();
  final TextEditingController materialTitleController = TextEditingController();
  final TextEditingController materialUrlController = TextEditingController();
  final RxBool showQuizForm = false.obs;
  final RxBool showMaterialForm = false.obs;

  // Rich content input
  final RxList<Map<String, dynamic>> contents = RxList<Map<String, dynamic>>([]);
  final RxBool isEditing = RxBool(false);
  final editingPostId = RxnString();

  // Pagination, streaming, and scrolling
  final RxBool firstLoading = RxBool(true);
  final RxBool isLoadingMore = RxBool(false);
  final RxList<LearningCenterFeedPost> posts = RxList<LearningCenterFeedPost>([]);
  final RxList<LearningCenterFeedPost> parentPosts = RxList<LearningCenterFeedPost>([]);
  final authors = RxList<UserModel>([]);
  final moderators = RxList<UserModel>([]);
  final members = RxList<UserModel>([]);
  final Set<String> processedParentIds = <String>{};
  final Set<String> processedUserIds = <String>{};
  final ScrollController scrollController = ScrollController();
  DocumentSnapshot? lastDocument;
  List<DocumentSnapshot> listDocument = [];
  StreamSubscription? messageStream;
  bool allFetched = false;
  static const int pageSize = 50;

  // Track the active post ID for menu visibility
  final activePostId = RxnString();

  String get userId => _userController.userData.value?.id ?? 'xxx';
  String get userName => _userController.userData.value?.name ?? 'Unknown';
  String get userRole => _userController.userData.value?.role ?? '';
  bool get isTutor => learningCenter.value?.adminIds.contains(userId) ?? false;

  @override
  void onReady() {
    super.onReady();
    fetchLearningCenter();
    quizQuestions.add(QuizQuestion(question: '', options: ['', ''], correctOptionIndex: -1));
  }

  @override
  void onClose() {
    quizTitleController.dispose();
    materialTitleController.dispose();
    materialUrlController.dispose();
    messageStream?.cancel();
    scrollController.dispose();
    processedParentIds.clear();
    processedUserIds.clear();
    authors.clear();
    super.onClose();
  }

  void scrollToBottom() {
    if (scrollController.hasClients) {
      scrollController.animateTo(
        0, // Since reverse: true, 0 is the bottom
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> fetchLearningCenter() async {
    try {
      isLoading.value = true;
      final center = await FirebaseService.getItemById<LearningCenter>(
        collectionRef: Get.find<FirestoreReferences>().learningCentersRef,
        id: learningCenterId,
        fromFirestore: (doc) => LearningCenter.fromFirestore(doc),
      );
      learningCenter.value = center;
      instance();
    } catch (e) {
      debugPrint('Error fetching learning center: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void instance() {
    messageStream?.cancel();
    if (learningCenter.value == null) {
      posts.clear();
      parentPosts.clear();
      authors.clear();
      processedParentIds.clear();
      processedUserIds.clear();
      lastDocument = null;
      listDocument.clear();
      allFetched = false;
      firstLoading.value = true;
      isLoadingMore.value = false;
    } else {
      readAllMessages();
      streamPosts();
      getPosts();
      getMembersAndModerators();
    }
  }

  void streamPosts() {
    messageStream?.cancel();
    if (learningCenterId == null) return;

    var query = Get.find<FirestoreReferences>().learningCentersRef.doc(learningCenterId).collection('posts').orderBy('timestamp', descending: true).limit(pageSize);
    if (filterType.value != 'all') {
      query = query.where('type', isEqualTo: filterType.value);
    }

    messageStream = query.snapshots().listen((QuerySnapshot snapshot) async {
      if (firstLoading.value) return getPosts();

      snapshot.docChanges.forEach((change) async {
        if (!change.doc.exists) return;
        final post = LearningCenterFeedPost.fromFirestore(change.doc);
        List<LearningCenterFeedPost> tmpPosts = [...posts];

        if (change.type == DocumentChangeType.added) {
          if (!tmpPosts.any((p) => p.id == post.id)) {
            tmpPosts.insert(0, post);
            listDocument.insert(0, change.doc);
            posts.value = tmpPosts;

            // Collect user IDs to fetch
            final allUserIds = [post.senderId];
            if (post.parentId != null && !processedParentIds.contains(post.parentId)) {
              await fetchParentPosts([post.parentId!]);
              processedParentIds.add(post.parentId!);
              final parentPost = parentPosts.firstWhereOrNull((p) => p.id == post.parentId);
              if (parentPost != null) allUserIds.add(parentPost.senderId);
            }

            // Fetch users if not already processed
            final userIdsToFetch = allUserIds.where((id) => !processedUserIds.contains(id)).toList();
            if (userIdsToFetch.isNotEmpty) {
              await fetchUsers(userIdsToFetch);
              processedUserIds.addAll(userIdsToFetch);
            }
          }
        } else if (change.type == DocumentChangeType.modified) {
          int postIndex = tmpPosts.indexWhere((p) => p.id == post.id);
          if (postIndex != -1) {
            tmpPosts[postIndex] = post;
            posts.value = tmpPosts;
            final docIndex = listDocument.indexWhere((doc) => doc.id == post.id);
            if (docIndex != -1) listDocument[docIndex] = change.doc;
          }
        } else if (change.type == DocumentChangeType.removed) {
          int postIndex = tmpPosts.indexWhere((p) => p.id == post.id);
          if (postIndex != -1) {
            tmpPosts.removeAt(postIndex);
            posts.value = tmpPosts;
            final docIndex = listDocument.indexWhere((doc) => doc.id == post.id);
            if (docIndex != -1) {
              listDocument.removeAt(docIndex);
              if (listDocument.isEmpty) {
                lastDocument = null;
              } else {
                lastDocument = listDocument.last;
              }
            }
          }
        }
      });
    });
  }

  Future<void> getPosts() async {
    if (learningCenterId == null || isLoadingMore.value || allFetched) return;
    isLoadingMore.value = true;

    var query = Get.find<FirestoreReferences>().learningCentersRef.doc(learningCenterId).collection('posts').orderBy('timestamp', descending: true).limit(pageSize);
    if (filterType.value != 'all') {
      query = query.where('type', isEqualTo: filterType.value);
    }
    if (lastDocument != null) {
      query = query.startAfterDocument(lastDocument!);
    }

    try {
      final snapshot = await query.get();
      if (snapshot.docs.isEmpty) {
        allFetched = true;
      } else {
        lastDocument = snapshot.docs.last;
        final newPosts = snapshot.docs.map<LearningCenterFeedPost>((doc) => LearningCenterFeedPost.fromFirestore(doc)).toList();
        listDocument.addAll(snapshot.docs);
        posts.addAll(newPosts);

        // Collect all parent IDs and user IDs from new posts
        final allParentIds = newPosts.where((post) => post.parentId != null).map((post) => post.parentId!).toList();
        final allUserIds = newPosts.map((post) => post.senderId).toList();

        // Fetch parent posts and their user IDs
        final parentIdsToFetch = allParentIds.where((id) => !processedParentIds.contains(id)).toList();
        if (parentIdsToFetch.isNotEmpty) {
          await fetchParentPosts(parentIdsToFetch);
          processedParentIds.addAll(parentIdsToFetch);
          final newParentUserIds = parentPosts.where((p) => parentIdsToFetch.contains(p.id)).map((p) => p.senderId).toList();
          allUserIds.addAll(newParentUserIds);
        }

        // Fetch users if not already processed
        final userIdsToFetch = allUserIds.where((id) => !processedUserIds.contains(id)).toList();
        if (userIdsToFetch.isNotEmpty) {
          await fetchUsers(userIdsToFetch);
          processedUserIds.addAll(userIdsToFetch);
        }

        if (snapshot.docs.length < pageSize) {
          allFetched = true;
        }
      }
    } catch (e) {
      debugPrint('Error fetching posts: $e');
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
      isLoadingMore.value = false;
    }
  }

  Future<void> fetchParentPosts(List<String> parentIds) async {
    debugPrint('parentId $parentIds');
    if (parentIds.isEmpty) return;
    try {
      final newParents = await FirebaseService.getItemsByListId<LearningCenterFeedPost>(
        collectionRef: Get.find<FirestoreReferences>().learningCentersRef.doc(learningCenterId).collection('posts'),
        listIds: parentIds,
        fromFirestore: (doc) => LearningCenterFeedPost.fromFirestore(doc),
      );

      debugPrint('new parent ${newParents.length}');
      for (var parent in newParents) {
        if (!parentPosts.any((p) => p.id == parent.id)) {
          parentPosts.add(parent);
        }
      }
    } catch (e) {
      debugPrint('Error fetching parent posts: $e');
    }
  }

  Future<void> getMembersAndModerators() async {
    if (learningCenter.value == null) return;
    moderators.value = [...await UserService.getUserByListId(learningCenter.value!.adminIds)];
    members.value = [...await LearningCenterHelper.getStudentByLearningCenters(learningCenter.value!.id ?? '')];
  }

  Future<void> fetchUsers(List<String> userIds) async {
    if (userIds.isEmpty) return;
    try {
      final newUsers = await UserService.getUserByListId(userIds);
      for (var user in newUsers) {
        if (!authors.any((u) => u.id == user.id)) {
          authors.add(user);
        }
      }
    } catch (e) {
      debugPrint('Error fetching users: $e');
    }
  }

  LearningCenterFeedPost? getParentPost(String parentId) {
    return parentPosts.firstWhereOrNull((post) => post.id == parentId);
  }

  UserModel? getUser(String userId) {
    return authors.firstWhereOrNull((user) => user.id == userId);
  }

  void loadMorePosts() {
    if (!allFetched && !isLoadingMore.value) {
      getPosts();
    }
  }

  void setFilter(String type) {
    filterType.value = type;
    posts.clear();
    parentPosts.clear();
    authors.clear();
    processedParentIds.clear();
    processedUserIds.clear();
    lastDocument = null;
    listDocument.clear();
    allFetched = false;
    firstLoading.value = true;
    instance();
  }

  void setActivePost(String? postId) {
    activePostId.value = postId;
  }

  Future<void> updateLearningCenterMetadata(BuildContext context, String action, {List<String> texts = const [], List<String> images = const []}) async {
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final docRef = Get.find<FirestoreReferences>().learningCentersRef.doc(learningCenterId);

        // Read the current document
        final docSnapshot = await transaction.get(docRef);
        if (!docSnapshot.exists) {
          throw Exception('Learning center does not exist');
        }

        // Get current unread_messages map or initialize empty
        final data = docSnapshot.data() as Map<String, dynamic>;
        final Map<String, int> currentUnreadMessages = (data['unread_messages'] as Map?)?.map((key, value) => MapEntry(key as String, value as int)) ?? {};

        // Combine moderators and members IDs, excluding the sender
        final userIds = <dynamic>{
          ...moderators.map((m) => m.id!).where((id) => id != userId),
          ...members.map((m) => m.id!).where((id) => id != userId),
        }.toList();

        // Increment unread_messages for each user
        final updatedUnreadMessages = Map<String, int>.from(currentUnreadMessages);
        for (final id in userIds) {
          updatedUnreadMessages[id] = (updatedUnreadMessages[id] ?? 0) + 1;
        }

        // Determine last_message based on action
        String lastMessage;
        switch (action) {
          case 'message':
            lastMessage = images.length > 1 ? 'image' : texts.join('\n\n').trim();
            break;
          case 'quiz':
            lastMessage = 'quiz';
            break;
          case 'material':
            lastMessage = 'material 📄';
            break;
          default:
            throw Exception('Invalid action: $action');
        }

        // Prepare the update data
        final updateData = {
          'unread_messages': updatedUnreadMessages,
          'last_activity': FieldValue.serverTimestamp(),
          'last_sender_id': userId,
          'last_message': lastMessage,
        };

        // Update the document within the transaction
        transaction.set(docRef, updateData, SetOptions(merge: true));

        //Send Notification
        //Send Notification
        final recipientUsers = <String>{
          ...authors.map((a) => a.id ?? ''),
          ...moderators.map((m) => m.id ?? ''),
          ...members.map((m) => m.id ?? ''),
        }.toList();

        recipientUsers.remove(userId);

        final fcmTokens = await FcmService.getTokensByUsers(recipientUsers);

        FcmService.sendMultipleNotifications(
          title: '$userName add new $action',
          message: lastMessage,
          tokens: fcmTokens.map((fcmToken) => fcmToken.token ?? '').toList(),
          routes: '${AppUrl.community}/$learningCenterId',
          bigPictureUrl: '',
          largeIconUrl: learningCenter.value?.image ?? '',
        );
      });
    } catch (e) {
      debugPrint('Error updating learning center metadata: $e');
    }
  }

  Future<void> readAllMessages() async {
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final docRef = Get.find<FirestoreReferences>().learningCentersRef.doc(learningCenterId);

        // Read the current document
        final docSnapshot = await transaction.get(docRef);
        if (!docSnapshot.exists) {
          throw Exception('Learning center does not exist');
        }

        // Get current unread_messages map or initialize empty
        final data = docSnapshot.data() as Map<String, dynamic>;
        final currentUnreadMessages = (data['unread_messages'] as Map<String, dynamic>?)?.cast<String, int>() ?? {};

        // Set unread_messages for the current user to 0
        final updatedUnreadMessages = Map<String, int>.from(currentUnreadMessages);
        updatedUnreadMessages[userId] = 0;

        // Prepare the update data
        final updateData = {
          'unread_messages': updatedUnreadMessages,
        };

        // Update the document within the transaction
        transaction.set(docRef, updateData, SetOptions(merge: true));
      });
    } catch (e) {
      debugPrint('Error resetting unread messages: $e');
    }
  }

  Future<void> submitPost(BuildContext context, {String? parentId}) async {
    if (contents.isEmpty) return;
    try {
      DocumentReference ref = Get.find<FirestoreReferences>().learningCentersRef.doc(learningCenterId).collection('posts').doc(editingPostId.value);
      if (isEditing.value && editingPostId.value != null) {
        await Get.find<FirestoreReferences>().learningCentersRef.doc(learningCenterId).collection('posts').doc(ref.id).update(
          {
            'id': ref.id,
            'content': contents.toList(),
          },
        );
      } else {
        final post = LearningCenterFeedPost(
          id: ref.id,
          type: parentId != null ? 'comment' : 'message',
          content: contents.toList(),
          senderId: userId,
          timestamp: Timestamp.now(),
          parentId: parentId,
        );
        await LearningCenterHelper.addFeedPost(learningCenterId, post);

        // Add the current user to authors if not already present
        final currentUser = _userController.userData.value;
        if (currentUser != null && !authors.any((u) => u.id == currentUser.id)) {
          authors.add(currentUser);
          processedUserIds.add(currentUser.id!);
        }

        List<Map<String, dynamic>> images = contents.where((e) => e['type'] == 'image').toList();
        List<String> texts = contents.where((e) => e['type'] == 'text').map((e) => AppHelper.deltaStringToPlain(e['content'] ?? '')).toList();

        updateLearningCenterMetadata(context, 'message', texts: texts, images: images.map((e) => e['content'].toString()).toList());
      }

      contents.clear();
      isEditing.value = false;
      editingPostId.value = null;
      replyTo.value = null;
      scrollToBottom();
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_send_message').toSentenceCase());
      }
      debugPrint('Error sending post: $e');
    }
  }

  void handleEditPost(LearningCenterFeedPost post) {
    debugPrint('handle edit');
    isEditing.value = true;
    editingPostId.value = post.id;
    contents.clear();
    contents.addAll(post.content ?? []);
    replyTo.value = null;
  }

  Future<void> createQuiz(BuildContext context, {Timestamp? startDate, Timestamp? dueDate}) async {
    if (quizTitleController.text.trim().isEmpty || quizQuestions.isEmpty || learningCenterId == null) return;
    DocumentReference ref = Get.find<FirestoreReferences>().learningCentersRef.doc(learningCenterId).collection('posts').doc(editingPostId.value);

    try {
      // Validate quiz questions
      for (var question in quizQuestions) {
        if (question.question.trim().isEmpty || question.options.any((option) => option.trim().isEmpty)) {
          throw Exception('All questions and options must be filled.');
        }
        if (question.correctOptionIndex == -1) {
          throw Exception('Each question must have a correct answer selected.');
        }
      }

      final content = LearningCenterContent(
        type: 'quiz',
        title: quizTitleController.text.trim(),
        questions: quizQuestions.toList(),
        createdBy: userId,
        createdAt: Timestamp.now(),
        startDate: startDate,
        dueDate: dueDate,
      );
      final post = LearningCenterFeedPost(
        id: ref.id,
        type: 'quiz',
        contentData: content,
        senderId: userId,
        timestamp: Timestamp.now(),
      );
      await LearningCenterHelper.addFeedPost(learningCenterId!, post);

      // Add the current user to authors if not already present
      final currentUser = _userController.userData.value;
      if (currentUser != null && !authors.any((u) => u.id == currentUser.id)) {
        authors.add(currentUser);
        processedUserIds.add(currentUser.id!);
      }

      //Update Metadata
      updateLearningCenterMetadata(context, 'quiz');

      quizTitleController.clear();
      quizQuestions.clear();
      quizQuestions.add(QuizQuestion(question: '', options: ['', ''], correctOptionIndex: -1));
      showQuizForm.value = false;
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('quiz_created_successfully').toSentenceCase());
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
      debugPrint('Error creating quiz: $e');
    }
  }

  Future<void> addMaterial(BuildContext context, {PlatformFile? file, String? url}) async {
    if (materialTitleController.text.trim().isEmpty || (file == null && url == null) || learningCenterId == null) return;
    DocumentReference ref = Get.find<FirestoreReferences>().learningCentersRef.doc(learningCenterId).collection('posts').doc(editingPostId.value);

    try {
      String? materialUrl = url;
      String contentType = url != null ? 'link' : 'pdf';

      if (file != null) {
        materialUrl = await LearningCenterHelper.uploadMaterial(learningCenterId!, file);
      }
      final content = LearningCenterContent(
        type: 'material',
        title: materialTitleController.text.trim(),
        url: materialUrl,
        contentType: contentType,
        createdBy: userId,
        createdAt: Timestamp.now(),
      );
      final post = LearningCenterFeedPost(
        id: ref.id,
        type: 'material',
        contentData: content,
        senderId: userId,
        timestamp: Timestamp.now(),
      );
      await LearningCenterHelper.addFeedPost(learningCenterId!, post);

      // Add the current user to authors if not already present
      final currentUser = _userController.userData.value;
      if (currentUser != null && !authors.any((u) => u.id == currentUser.id)) {
        authors.add(currentUser);
        processedUserIds.add(currentUser.id!);
      }

      updateLearningCenterMetadata(context, 'material');

      materialTitleController.clear();
      materialUrlController.clear();
      showMaterialForm.value = false;
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate('material_added_successfully').toSentenceCase());
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_add_material').toSentenceCase());
      }
      debugPrint('Error adding material: $e');
    }
  }

  void refreshFeed() {
    fetchLearningCenter();
  }
}
