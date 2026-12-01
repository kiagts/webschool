// post_form_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/forum/forum_post_model.dart';
import 'package:skulhub/models/forum/forum_topic_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/fcm_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../config/routes/app_url.dart';

class PostFormController extends GetxController {
  final String? postId;
  final BuildContext context;
  PostFormController({this.postId, required this.context});

  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;
  final dbRefs = Get.find<FirestoreReferences>();
  final TextEditingController titleController = TextEditingController();
  final TextEditingController tagsController = TextEditingController();

  final post = Rxn<ForumPostModel>();
  final topics = RxList<ForumTopicModel>([]);
  final selectedTopicId = RxnString();
  final tags = RxList<String>([]);
  final contents = RxList<Map<String, dynamic>>([]);
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);

  int _dayOfYear(DateTime date) {
    final yearStart = DateTime(date.year, 1, 1);
    return date.difference(yearStart).inDays + 1;
  }

  @override
  void onReady() {
    initData();
    super.onReady();
  }

  Future<void> initData() async {
    await fetchTopics();
    await initValueEditForm();
    firstLoading.value = false;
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

  Future<void> onContentSaved(Map<String, dynamic> content) async {
    debugPrint('Content saved: $content');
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

    try {
      if (postId == null) {
        await addData();
      } else {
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

    // --- PENERAPAN DENORMALISASI ---
    // Mencari nama topik dari list topics berdasarkan id yang dipilih
    String topicName = '';
    for (var t in topics) {
      if (t.id == selectedTopicId.value) {
        topicName = t.name;
        break;
      }
    }

    // Mengambil profil pembuat (author) dari userController
    String authorName = userController.userData.value?.name ?? 'Unknown';
    String? authorAvatar = userController.userData.value?.image;
    String? schoolId = userController.userData.value?.schoolId;
    // ---------------------------------

    final postData = ForumPostModel(
      id: ref.id,
      topicId: selectedTopicId.value!,
      schoolId: schoolId ?? '',
      topicName: topicName, // Denormalisasi disematkan
      authorId: userId!,
      authorName: authorName, // Denormalisasi disematkan
      authorAvatar: authorAvatar, // Denormalisasi disematkan
      type: 'question',
      title: titleController.text,
      body: contents,
      tags: normalizedTags,
      searchIndex: AppHelper.searchIndexGenerator(titleController.text).whereType<String>().toList(),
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

    FcmService.sendBroadcastNotification(
      topic: 'forum_global',
      title: '$authorName: ${titleController.text}',
      message: titleController.text,
      routes: '${AppUrl.forum}/details?id=${ref.id}',
    );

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

    // --- PENERAPAN DENORMALISASI SAAT UPDATE ---
    String topicName = '';
    for (var t in topics) {
      if (t.id == selectedTopicId.value) {
        topicName = t.name;
        break;
      }
    }

    // Gunakan data pembuat aslinya (berjaga-jaga jika admin yang edit),
    // jika null, perbarui dengan data pengguna saat ini.
    String authorName = userController.userData.value?.name ?? post.value?.authorName ?? 'Unknown';
    String? authorAvatar = userController.userData.value?.image ?? post.value?.authorAvatar;
    // ---------------------------------------------

    final updatedPost = post.value!
      ..id = postId
      ..topicId = selectedTopicId.value!
      ..topicName =
          topicName // Denormalisasi diperbarui
      ..authorName =
          authorName // Denormalisasi diperbarui
      ..authorAvatar =
          authorAvatar // Denormalisasi diperbarui
      ..title = titleController.text
      ..body = contents
      ..tags = normalizedTags
      ..searchIndex = AppHelper.searchIndexGenerator(titleController.text).whereType<String>().toList()
      ..updatedAt = Timestamp.now();

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      transaction.set(ref, updatedPost.toFirestore(add: false), SetOptions(merge: true));

      DateTime now = DateTime.now();
      String dailyId = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      String weeklyId = '${now.year}-${(_dayOfYear(now) / 7).ceil()}';
      String monthlyId = '${now.year}-${now.month.toString().padLeft(2, '0')}';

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
}
