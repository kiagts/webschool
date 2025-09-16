import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_separator/easy_separator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

class QuestionGroupController extends GetxController {
  final BuildContext context;
  QuestionGroupController({required this.context});

  UserModel? get user => Get.find<UserController>().userData.value;
  TextEditingController searchText = TextEditingController();
  TextEditingController titleController = TextEditingController();
  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<QuestionGroupModel>([]);
  final displayItems = RxList<QuestionGroupModel>([]);
  final selectedTeacher = Rxn<UserModel>();
  final teachers = RxList<UserModel>([]);
  final isLoading = RxBool(false);
  final formLoading = RxBool(false);
  final totalItems = RxInt(0);
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  final sortOption = 'created_at'.obs;

  int pageSize = 20;

  @override
  void onReady() {
    super.onReady();
    searchText.addListener(() {
      updateDisplayItems();
    });
  }

  @override
  void onClose() {
    searchText.dispose();
    titleController.dispose();
    super.onClose();
  }

  // Fetch all question groups
  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    Query query = dbRefs.questionGroupRef;

    // Apply teacher filter for admins
    if (user?.role == 'admin' && selectedTeacher.value != null) {
      query = query.where('author_id', isEqualTo: selectedTeacher.value!.id);
    } else if (user?.role == 'teacher') {
      query = query.where('author_id', isEqualTo: user?.id);
    }

    QuerySnapshot querySnapshot = await query.get();
    items.assignAll(querySnapshot.docs.map<QuestionGroupModel>((doc) => QuestionGroupModel.fromFirestore(doc)).toList());

    // Sort items based on sortOption
    sortItems();

    totalItems.value = items.length;

    // Update displayed items for client-side pagination
    updateDisplayItems();

    // Fetch teachers for author information
    List<String> teacherIds = items.map((item) => item.authorId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();
    if (teacherIds.isNotEmpty) {
      teachers.assignAll(await UserService.getUserByListId(teacherIds));
    }

    isLoading.value = false;

    update();
  }

  // Sort items based on sortOption
  void sortItems() {
    items.sort((a, b) {
      if (sortOption.value == 'created_at') {
        final aTime = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final bTime = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return bTime.compareTo(aTime); // Descending order
      } else if (sortOption.value == 'name_asc') {
        return (a.title ?? '').compareTo(b.title ?? '');
      } else {
        return (b.title ?? '').compareTo(a.title ?? ''); // name_desc
      }
    });
  }

  // Update displayed items based on search and pagination
  void updateDisplayItems() {
    List<QuestionGroupModel> filteredItems = items;
    if (searchText.text.trim().isNotEmpty) {
      final searchQuery = searchText.text.trim().toLowerCase();
      filteredItems = items.where((item) {
        final title = item.title?.toLowerCase() ?? '';
        return title.contains(searchQuery);
      }).toList();
    }

    // Apply client-side pagination
    final startIndex = (currentPage.value - 1) * pageSize;
    final endIndex = startIndex + pageSize;
    displayItems.assignAll(filteredItems.take(endIndex).skip(startIndex).toList());
    hasMorePages.value = endIndex < filteredItems.length;
  }

  // Refresh data when teacher or sort option changes
  Future<void> refreshData() async {
    currentPage.value = 1;
    items.clear();
    displayItems.clear();
    await getData();
  }

  // Load more items for infinite pagination
  void loadMore() {
    if (hasMorePages.value) {
      currentPage.value++;
      updateDisplayItems();
    }
  }

  // Clear form fields
  void clearForm() {
    titleController.clear();
    selectedTeacher.value = null;
  }

  // Form widget for creating or editing a question group
  Widget groupForm({QuestionGroupModel? group}) {
    if (group != null) {
      titleController.text = group.title ?? '';
      if (group.authorId != null && group.authorId!.isNotEmpty) {
        UserService.getUserById(group.authorId!).then((user) {
          selectedTeacher.value = user;
        });
      }
    }

    return SingleChildScrollView(
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(15),
        child: EasySeparatedColumn(
          crossAxisAlignment: CrossAxisAlignment.start,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                child: Text(
                  AppHelper.translate('question_group').toTitleCase(),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            FormBuilderTextField(
              name: 'title',
              controller: titleController,
              decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate('title').toSentenceCase()),
              style: AppDecoration.inputTextStyle(context),
            ),
            if (user?.role == 'admin')
              DropdownSearchFieldWidget<UserModel>(
                labelText: '${AppHelper.translate('select_teacher').toTitleCase()}*',
                hintText: AppHelper.translate('select_teacher').toSentenceCase(),
                selectedValue: selectedTeacher.value,
                asyncItems: (p0) async => await UserService.getUserByType('teacher'),
                itemAsString: (UserModel item) => item.name ?? item.id ?? '',
                onChanged: (item) => selectedTeacher.value = item,
                compareFn: (i, s) => i.id == s.id,
              ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.topRight,
              child: DynamicButton(
                onTap: () async {
                  if (!formLoading.value) {
                    await (group == null ? addData() : updateData(group: group));
                    Navigator.pop(context);
                  }
                },
                backgroundColor: Theme.of(context).colorScheme.primary,
                hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                builder: (isHovered) => Obx(
                  () => formLoading.value
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          AppHelper.translate('save').toTitleCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isHovered ? Colors.white70 : Colors.white,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Add a new question group
  Future<void> addData() async {
    if (titleController.text.trim().isEmpty) {
      debugPrint('Title is required');
      return;
    }
    formLoading.value = true;
    try {
      final newGroup = QuestionGroupModel(
        id: dbRefs.questionGroupRef.doc().id,
        authorId: user?.role == 'admin' && selectedTeacher.value != null ? selectedTeacher.value!.id : user?.id,
        authorisedUsers: user?.role == 'admin' && selectedTeacher.value != null ? [selectedTeacher.value!.id] : [user?.id ?? ''],
        title: titleController.text.trim(),
        createdAt: Timestamp.now(),
      );
      await dbRefs.questionGroupRef.doc(newGroup.id).set(newGroup.toFirestore());
      clearForm();
      await refreshData();
    } catch (e) {
      debugPrint('Error adding question group: $e');
    } finally {
      formLoading.value = false;
    }
  }

  // Update an existing question group
  Future<void> updateData({required QuestionGroupModel group}) async {
    if (titleController.text.trim().isEmpty) {
      debugPrint('Title is required');
      return;
    }
    formLoading.value = true;
    try {
      final updatedGroup = QuestionGroupModel(
        id: group.id,
        authorId: user?.role == 'admin' && selectedTeacher.value != null ? selectedTeacher.value!.id : group.authorId,
        authorisedUsers: user?.role == 'admin' && selectedTeacher.value != null ? [selectedTeacher.value!.id] : group.authorisedUsers,
        title: titleController.text.trim(),
        createdAt: group.createdAt,
      );
      await dbRefs.questionGroupRef.doc(group.id).update(updatedGroup.toFirestore());
      clearForm();
      await refreshData();
    } catch (e) {
      debugPrint('Error updating question group: $e');
    } finally {
      formLoading.value = false;
    }
  }

  // Delete a question group with confirmation
  void delete(QuestionGroupModel item) async {
    AppDialog.show(
      context: context,
      title: AppHelper.translate('delete_confirmation').toSentenceCase(),
      content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
      onConfirm: () async {
        await deleteData(data: item);
        await refreshData();
      },
    );
  }

  // Delete a question group from Firestore
  Future<void> deleteData({required QuestionGroupModel data}) async {
    await dbRefs.questionGroupRef.doc(data.id).delete();
  }
}
