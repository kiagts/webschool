import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class QuestionGroupDialog extends StatefulWidget {
  final String? authorId;
  final Function(QuestionGroupModel) onGroupSelected;

  const QuestionGroupDialog({super.key, required this.onGroupSelected, this.authorId});

  @override
  State<QuestionGroupDialog> createState() => _QuestionGroupDialogState();
}

class _QuestionGroupDialogState extends State<QuestionGroupDialog> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final dbRefs = Get.find<FirestoreReferences>();
  final questionGroups = RxList<QuestionGroupModel>([]);
  final isLoading = RxBool(true);
  List<QuestionGroupModel> _filteredGroups = [];
  UserModel? get user => Get.find<UserController>().userData.value;

  @override
  void initState() {
    super.initState();
    fetchQuestionGroups();
    _filteredGroups = questionGroups.toList();
    _searchController.addListener(() {
      setState(() {
        _filteredGroups = questionGroups.where((group) {
          final title = group.title?.toLowerCase() ?? '';
          return title.contains(_searchController.text.toLowerCase());
        }).toList();
      });
    });
  }

  // Fetch all question groups and sort by title ascending on client side
  Future<void> fetchQuestionGroups() async {
    isLoading.value = true;
    Query query = dbRefs.questionGroupRef;
    if ((widget.authorId ?? '') != '') {
      query = query.where('author_id', isEqualTo: widget.authorId);
    }
    final groupSnapshot = await query.get();
    questionGroups.assignAll(groupSnapshot.docs.map((doc) => QuestionGroupModel.fromFirestore(doc)).toList());
    // Sort groups by title in ascending order
    questionGroups.sort((a, b) => (a.title ?? '').compareTo(b.title ?? ''));
    _filteredGroups = questionGroups.toList();
    isLoading.value = false;
    setState(() {});
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).cardColor,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchController,
            style: AppDecoration.inputTextStyle(context),
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate('search').toSentenceCase(),
              borderRadius: 30,
              prefixIcon: Icon(
                EvaIcons.searchOutline,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Obx(
            () => isLoading.value
                ? const LoadingAnimationWidget()
                : SizedBox(
                    height: 300,
                    child: Scrollbar(
                      controller: _scrollController,
                      thumbVisibility: true,
                      child: ListView.separated(
                        controller: _scrollController,
                        itemCount: _filteredGroups.length,
                        separatorBuilder: (context, index) => Divider(height: 1, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                        itemBuilder: (context, index) {
                          final group = _filteredGroups[index];
                          return ListTile(
                            contentPadding: EdgeInsets.symmetric(horizontal: kSpacing),
                            title: Text(
                              group.title ?? AppHelper.translate('unknown'),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              widget.onGroupSelected(group);
                            },
                          );
                        },
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
