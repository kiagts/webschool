import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/article/article_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class ArticleDetailPage extends StatefulWidget {
  final String? id;
  const ArticleDetailPage({super.key, this.id});

  @override
  State<ArticleDetailPage> createState() => _ArticleDetailPageState();
}

class _ArticleDetailPageState extends State<ArticleDetailPage> {
  final FirestoreReferences _dbRefs = Get.find<FirestoreReferences>();
  final article = Rxn<ArticleModel>();
  final firstLoading = RxBool(true);

  @override
  void initState() {
    super.initState();
    getData();
  }

  void getData() async {
    if ((widget.id ?? '') == '') return;

    try {
      DocumentSnapshot documentSnapshot = await _dbRefs.articlesRef.doc(widget.id).get();
      if (documentSnapshot.exists) {
        article.value = ArticleModel.fromFirestore(documentSnapshot);
      }
    } catch (e) {
      debugPrint("Error fetching article: $e");
    } finally {
      firstLoading.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Determine responsive font sizes
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        automaticallyImplyLeading: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 16.0),
            child: IconButton(
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(AppUrl.article);
                }
              },
              icon: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Remix.close_line, color: Colors.black, size: 24),
              ),
              tooltip: AppHelper.translate('close').toTitleCase(),
            ),
          ),
        ],
      ),
      body: Obx(() {
        if (firstLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        if (article.value == null) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Remix.file_warning_line, size: 48, color: Colors.grey),
                const SizedBox(height: 16),
                Text(
                  AppHelper.translate('article_not_found').toSentenceCase(),
                  style: const TextStyle(fontSize: 16, color: Colors.grey),
                ),
              ],
            ),
          );
        }

        final item = article.value!;

        return Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 800),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Title
                  Text(
                    item.title,
                    style: TextStyle(
                      fontSize: isDesktop ? 28 : 22, // Adjusted size
                      fontWeight: FontWeight.w800,
                      color: Colors.black87,
                      height: 1.3,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 2. Date
                  Text(
                    item.publishedAt != null ? AppHelper.dateFormat(timestamp: item.publishedAt!, format: 'dd MMMM yyyy') : AppHelper.translate('draft'),
                    style: const TextStyle(fontSize: 15, color: Colors.black38),
                  ),

                  const SizedBox(height: 32),
                  const Divider(height: 1, color: Colors.black12),
                  const SizedBox(height: 32),

                  // 3. Body Content (Restored Mapping Logic)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: item.body.map((body) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: CustomContentWidget(data: body),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 32),

                  // 4. Tags (Restored Wrap Logic)
                  if (item.tags.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: item.tags
                          .where((t) => t.isNotEmpty)
                          .map(
                            (tag) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(25),
                                color: Colors.grey.shade50,
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Text(
                                tag.toTitleCase(),
                                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),

                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}
