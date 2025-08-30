import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:get/get.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/forum/forum_topic_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class PostFormController extends GetxController {
  final String? postId;
  final BuildContext context;
  PostFormController({this.postId, required this.context});

  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;
  final dbRefs = Get.find<FirestoreReferences>();
  final TextEditingController titleController = TextEditingController();
  final TextEditingController tagsController = TextEditingController();
  final QuillController quillController = QuillController.basic();

  final post = Rxn<ForumPostModel>();
  final topics = RxList<ForumTopicModel>([]);
  final selectedTopicId = RxnString();
  final tags = RxList<String>([]);

  final contentImage = Rxn<XFile>();
  final contents = RxList<Map<String, dynamic>>([]);
  final entryType = RxnString();
  final editingContentIndex = RxInt(-1);
  final isLoading = RxBool(false);
  final savingContent = RxBool(false);
  final firstLoading = RxBool(true);

  int _dayOfYear(DateTime date) {
    final yearStart = DateTime(date.year, 1, 1);
    return date.difference(yearStart).inDays + 1;
  }

  Future<void> fetchTopics() async {
    try {
      QuerySnapshot query = await dbRefs.forumTopicRef.where('status', isEqualTo: 'active').get();
      topics.value = query.docs.map((doc) => ForumTopicModel.fromFirestore(doc)).toList();
      debugPrint(query.size.toString());
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('failed_to_load_topics'),
        );
      }
    }
  }

  Future<void> saveContent() async {
    if (savingContent.value) return;
    savingContent.value = true;

    if (entryType.value == 'text' && quillController.document.toPlainText().isNotEmpty) {
      final newContent = {'type': 'text', 'content': AppHelper.jsonEncodeHelper(quillController.document.toDelta().toJson())};
      if (editingContentIndex.value >= 0) {
        // Update existing content
        contents[editingContentIndex.value] = newContent;
        editingContentIndex.value = -1; // Reset editing index
      } else {
        // Add new content
        contents.add(newContent);
      }
      quillController.document = quill.Document();
      entryType.value = null;
    } else if (entryType.value == 'image' && contentImage.value != null) {
      try {
        final uploadTask = await StorageService.uploadFile(
          path: 'forum/reply_image/${DateTime.now().millisecondsSinceEpoch}',
          file: contentImage.value!,
        );
        if (uploadTask == null) throw Exception('Upload failed');
        contents.add({'type': 'image', 'content': await uploadTask.ref.getDownloadURL()});
        contentImage.value = null;
        entryType.value = null;
      } catch (e) {
        debugPrint('Error uploading image: $e');
      }
    }
    savingContent.value = false;
  }

  Future<bool> saveData() async {
    if (selectedTopicId.value == null) {
      AppSnackbar.error(context, AppHelper.translate('topic_required'));
      return false;
    }
    if (titleController.text.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('title_required'));
      return false;
    }
    if (contents.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('body_required'));
      return false;
    }
    if (userId == null) {
      AppSnackbar.error(context, AppHelper.translate('user_not_authenticated'));
      return false;
    }

    isLoading.value = true;

    print('saveData');

    try {
      if (postId == null) {
        await addData();
      } else {
        print('updateData');
        await updateData();
      }
      isLoading.value = false;
      return true;
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_save_post'));
      }
      isLoading.value = false;
      return false;
    }
  }

  Future<void> addData() async {
    final ref = dbRefs.forumPostsRef.doc();
    final normalizedTags = tags.map((tag) => tag.trim().toLowerCase()).toList();
    final postData = ForumPostModel(
      id: ref.id,
      topicId: selectedTopicId.value!,
      authorId: userId!,
      type: 'question',
      title: titleController.text,
      body: contents,
      tags: normalizedTags,
      searchIndex: AppHelper.searchIndexGenerator(titleController.text).cast<String>(),
    );

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      transaction.set(ref, postData.toFirestore(), SetOptions(merge: true));

      DateTime now = DateTime.now();
      String dailyId = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      String weeklyId = '${now.year}-${(_dayOfYear(now) / 7).ceil()}';
      String monthlyId = '${now.year}-${now.month.toString().padLeft(2, '0')}';

      for (String tag in normalizedTags) {
        DocumentReference tagRef = dbRefs.tagsRef.doc(tag);
        transaction.set(
          tagRef,
          {
            'post_count': FieldValue.increment(1),
            'total_upvotes': FieldValue.increment(postData.upvotes),
            'total_views': FieldValue.increment(postData.views ?? 0),
            'total_replies': FieldValue.increment(postData.replies ?? 0),
            'last_updated': Timestamp.now(),
          },
          SetOptions(merge: true),
        );

        DocumentReference dailyRef = dbRefs.tagMetricsRef.doc('${tag}_daily_$dailyId');
        transaction.set(
          dailyRef,
          {
            'tag': tag,
            'timeframe': 'daily',
            'period': dailyId,
            'post_count': FieldValue.increment(1),
            'upvotes': FieldValue.increment(postData.upvotes),
            'views': FieldValue.increment(postData.views ?? 0),
            'replies': FieldValue.increment(postData.replies ?? 0),
          },
          SetOptions(merge: true),
        );

        DocumentReference weeklyRef = dbRefs.tagMetricsRef.doc('${tag}_weekly_$weeklyId');
        transaction.set(
          weeklyRef,
          {
            'tag': tag,
            'timeframe': 'weekly',
            'period': weeklyId,
            'post_count': FieldValue.increment(1),
            'upvotes': FieldValue.increment(postData.upvotes),
            'views': FieldValue.increment(postData.views ?? 0),
            'replies': FieldValue.increment(postData.replies ?? 0),
          },
          SetOptions(merge: true),
        );

        DocumentReference monthlyRef = dbRefs.tagMetricsRef.doc('${tag}_monthly_$monthlyId');
        transaction.set(
          monthlyRef,
          {
            'tag': tag,
            'timeframe': 'monthly',
            'period': monthlyId,
            'post_count': FieldValue.increment(1),
            'upvotes': FieldValue.increment(postData.upvotes),
            'views': FieldValue.increment(postData.views ?? 0),
            'replies': FieldValue.increment(postData.replies ?? 0),
          },
          SetOptions(merge: true),
        );
      }
    });

    increaseUserReputation();

    if (context.mounted) {
      AppSnackbar.success(context, AppHelper.translate('post_added_successfully'));
      Future.delayed(Duration(seconds: 2)).then((e) {
        if (context.mounted) AppRoutes.goBack(context: context);
      });
    }
  }

  Future<void> updateData() async {
    final ref = dbRefs.forumPostsRef.doc(postId);
    final normalizedTags = tags.map((tag) => tag.trim().toLowerCase()).toList();
    final oldTags = post.value!.tags;

    final updatedPost = post.value!
      ..id = postId
      ..topicId = selectedTopicId.value!
      ..title = titleController.text
      ..body = contents
      ..tags = normalizedTags
      ..searchIndex = AppHelper.searchIndexGenerator(titleController.text).cast<String>()
      ..updatedAt = Timestamp.now();

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      transaction.set(ref, updatedPost.toFirestore(add: false), SetOptions(merge: true));

      DateTime now = DateTime.now();
      String dailyId = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      String weeklyId = '${now.year}-${(_dayOfYear(now) / 7).ceil()}';
      String monthlyId = '${now.year}-${now.month.toString().padLeft(2, '0')}';

      // Handle removed tags
      for (String oldTag in oldTags) {
        if (!normalizedTags.contains(oldTag)) {
          DocumentReference tagRef = dbRefs.tagsRef.doc(oldTag);
          transaction.set(
            tagRef,
            {
              'post_count': FieldValue.increment(-1),
              'total_upvotes': FieldValue.increment(-post.value!.upvotes),
              'total_views': FieldValue.increment(-(post.value!.views ?? 0)),
              'total_replies': FieldValue.increment(-(post.value!.replies ?? 0)),
              'last_updated': Timestamp.now(),
            },
            SetOptions(merge: true),
          );

          transaction.set(
            dbRefs.tagMetricsRef.doc('${oldTag}_daily_$dailyId'),
            {
              'post_count': FieldValue.increment(-1),
              'upvotes': FieldValue.increment(-post.value!.upvotes),
              'views': FieldValue.increment(-(post.value!.views ?? 0)),
              'replies': FieldValue.increment(-(post.value!.replies ?? 0)),
            },
            SetOptions(merge: true),
          );

          transaction.set(
            dbRefs.tagMetricsRef.doc('${oldTag}_weekly_$weeklyId'),
            {
              'post_count': FieldValue.increment(-1),
              'upvotes': FieldValue.increment(-post.value!.upvotes),
              'views': FieldValue.increment(-(post.value!.views ?? 0)),
              'replies': FieldValue.increment(-(post.value!.replies ?? 0)),
            },
            SetOptions(merge: true),
          );

          transaction.set(
            dbRefs.tagMetricsRef.doc('${oldTag}_monthly_$monthlyId'),
            {
              'post_count': FieldValue.increment(-1),
              'upvotes': FieldValue.increment(-post.value!.upvotes),
              'views': FieldValue.increment(-(post.value!.views ?? 0)),
              'replies': FieldValue.increment(-(post.value!.replies ?? 0)),
            },
            SetOptions(merge: true),
          );
        }
      }

      // Handle added/existing tags
      for (String tag in normalizedTags) {
        DocumentReference tagRef = dbRefs.tagsRef.doc(tag);
        transaction.set(
          tagRef,
          {
            'post_count': FieldValue.increment(oldTags.contains(tag) ? 0 : 1),
            'total_upvotes': FieldValue.increment(updatedPost.upvotes - (oldTags.contains(tag) ? post.value!.upvotes : 0)),
            'total_views': FieldValue.increment((updatedPost.views ?? 0) - (oldTags.contains(tag) ? (post.value!.views ?? 0) : 0)),
            'total_replies': FieldValue.increment((updatedPost.replies ?? 0) - (oldTags.contains(tag) ? (post.value!.replies ?? 0) : 0)),
            'last_updated': Timestamp.now(),
          },
          SetOptions(merge: true),
        );

        transaction.set(
          dbRefs.tagMetricsRef.doc('${tag}_daily_$dailyId'),
          {
            'tag': tag,
            'timeframe': 'daily',
            'period': dailyId,
            'post_count': FieldValue.increment(oldTags.contains(tag) ? 0 : 1),
            'upvotes': FieldValue.increment(updatedPost.upvotes - (oldTags.contains(tag) ? post.value!.upvotes : 0)),
            'views': FieldValue.increment((updatedPost.views ?? 0) - (oldTags.contains(tag) ? (post.value!.views ?? 0) : 0)),
            'replies': FieldValue.increment((updatedPost.replies ?? 0) - (oldTags.contains(tag) ? (post.value!.replies ?? 0) : 0)),
          },
          SetOptions(merge: true),
        );

        transaction.set(
          dbRefs.tagMetricsRef.doc('${tag}_weekly_$weeklyId'),
          {
            'tag': tag,
            'timeframe': 'weekly',
            'period': weeklyId,
            'post_count': FieldValue.increment(oldTags.contains(tag) ? 0 : 1),
            'upvotes': FieldValue.increment(updatedPost.upvotes - (oldTags.contains(tag) ? post.value!.upvotes : 0)),
            'views': FieldValue.increment((updatedPost.views ?? 0) - (oldTags.contains(tag) ? (post.value!.views ?? 0) : 0)),
            'replies': FieldValue.increment((updatedPost.replies ?? 0) - (oldTags.contains(tag) ? (post.value!.replies ?? 0) : 0)),
          },
          SetOptions(merge: true),
        );

        transaction.set(
          dbRefs.tagMetricsRef.doc('${tag}_monthly_$monthlyId'),
          {
            'tag': tag,
            'timeframe': 'monthly',
            'period': monthlyId,
            'post_count': FieldValue.increment(oldTags.contains(tag) ? 0 : 1),
            'upvotes': FieldValue.increment(updatedPost.upvotes - (oldTags.contains(tag) ? post.value!.upvotes : 0)),
            'views': FieldValue.increment((updatedPost.views ?? 0) - (oldTags.contains(tag) ? (post.value!.views ?? 0) : 0)),
            'replies': FieldValue.increment((updatedPost.replies ?? 0) - (oldTags.contains(tag) ? (post.value!.replies ?? 0) : 0)),
          },
          SetOptions(merge: true),
        );
      }
    });

    if (context.mounted) {
      AppSnackbar.success(context, AppHelper.translate('post_updated_successfully'));
      Future.delayed(Duration(seconds: 2)).then((e) {
        if (context.mounted) AppRoutes.goBack(context: context);
      });
    }
  }

  Future<void> initValueEditForm() async {
    if (postId == null) return;
    try {
      final doc = await dbRefs.forumPostsRef.doc(postId).get();
      if (!doc.exists) return;
      post.value = ForumPostModel.fromFirestore(doc);
      titleController.text = post.value!.title;
      tags.value = post.value!.tags;

      print('tags ${tags.value}');
      selectedTopicId.value = post.value!.topicId;
      contents.value = post.value!.body;
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate('failed_to_load_post'),
        );
      }
    }
  }

  void increaseUserReputation() {
    dbRefs.userProfilesRef.doc(userId).set(
      {'reputation_points': FieldValue.increment(10)},
      SetOptions(merge: true),
    );
  }

  Future<void> initData() async {
    await fetchTopics();
    await initValueEditForm();
    firstLoading.value = false;
  }

  @override
  void onReady() {
    initData();
    super.onReady();
  }
}
