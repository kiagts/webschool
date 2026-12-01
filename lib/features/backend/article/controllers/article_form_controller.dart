// article_form_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/article/article_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ArticleFormController extends GetxController {
  final String? articleId;
  final BuildContext context;
  ArticleFormController({this.articleId, required this.context});

  final userController = Get.find<UserController>();
  String? get userId => userController.userData.value?.id;

  final dbRefs = Get.find<FirestoreReferences>();

  final TextEditingController titleController = TextEditingController();

  final article = Rxn<ArticleModel>();
  final tags = RxList<String>([]);
  final contents = RxList<Map<String, dynamic>>([]);
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);

  @override
  void onReady() {
    initData();
    super.onReady();
  }

  Future<void> initData() async {
    await initValueEditForm();
    firstLoading.value = false;
  }

  Future<void> onContentSaved(Map<String, dynamic> content) async {
    debugPrint('Article content saved: $content');
  }

  Future<bool> saveData() async {
    if (titleController.text.trim().isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('title_required'));
      return false;
    }
    if (contents.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('body_required'));
      return false;
    }

    isLoading.value = true;

    try {
      if (articleId == null) {
        await addArticle();
      } else {
        await updateArticle();
      }

      isLoading.value = false;
      return true;
    } catch (e) {
      debugPrint('Error saving article: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_save_article'));
      }
      isLoading.value = false;
      return false;
    }
  }

  Future<void> addArticle() async {
    final ref = dbRefs.articlesRef.doc(); // make sure you have this collection ref

    final newArticle = ArticleModel(
      id: ref.id,
      title: titleController.text.trim(),
      body: contents.toList(),
      tags: tags.map((t) => t.trim().toLowerCase()).toList(),
      searchIndex: AppHelper.searchIndexGenerator(titleController.text).whereType<String>().toList(),
      publishedAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    );

    await ref.set(newArticle.toFirestore());

    if (context.mounted) {
      AppSnackbar.success(context, AppHelper.translate('article_published_successfully'));
      Future.delayed(const Duration(seconds: 1), () {
        if (context.mounted) AppRoutes.goBack(context: context);
      });
    }
  }

  Future<void> updateArticle() async {
    if (article.value == null) return;

    final updatedArticle = article.value!.copyWith(
      title: titleController.text.trim(),
      body: contents.toList(),
      tags: tags.map((t) => t.trim().toLowerCase()).toList(),
      searchIndex: AppHelper.searchIndexGenerator(titleController.text).whereType<String>().toList(),
      updatedAt: Timestamp.now(),
    );

    await dbRefs.articlesRef
        .doc(articleId)
        .set(
          updatedArticle.toFirestore(forUpdate: true),
          SetOptions(merge: true),
        );

    if (context.mounted) {
      AppSnackbar.success(context, AppHelper.translate('article_updated_successfully'));
      Future.delayed(const Duration(seconds: 1), () {
        if (context.mounted) AppRoutes.goBack(context: context);
      });
    }
  }

  Future<void> initValueEditForm() async {
    if (articleId == null) return;

    try {
      final doc = await dbRefs.articlesRef.doc(articleId).get();
      if (!doc.exists) return;

      article.value = ArticleModel.fromFirestore(doc);
      titleController.text = article.value!.title;
      tags.assignAll(article.value!.tags);
      contents.assignAll(article.value!.body);
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_load_article'));
      }
    }
  }
}
