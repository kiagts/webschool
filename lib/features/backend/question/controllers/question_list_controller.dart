import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../views/question_form_screen.dart';

class QuestionListController extends GetxController {
  final BuildContext context;
  QuestionListController({required this.context});

  UserModel? get user => Get.find<UserController>().userData.value;
  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<QuestionModel>([]);
  final displayItems = RxList<QuestionModel>([]);
  final selectedQuestionGroup = Rxn<QuestionGroupModel>();
  final teachers = RxList<UserModel>([]);
  final selectedTeacher = Rxn<UserModel>();
  final isLoading = RxBool(false);
  final totalItems = RxInt(0);
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  int pageSize = 20;
  final searchQuery = ''.obs; // Reactive variable for search query
  String _lastSearchQuery = ''; // Track last search query to detect changes

  // --- Bulk Selection State ---
  final selectedQuestions = <String>{}.obs;

  @override
  void onInit() {
    super.onInit();
    // Listen for search query changes to reset pagination
    searchQuery.listen((query) {
      if (query != _lastSearchQuery) {
        _lastSearchQuery = query;
        currentPage.value = 1;
        displayItems.clear(); // Clear displayItems when search query changes
        updateDisplayItems();
      }
    });
    getData();
  }

  // Fetch all questions for the selected group
  Future<void> getData() async {
    if (isLoading.value || selectedQuestionGroup.value == null) return;
    isLoading.value = true;
    selectedQuestions.clear(); // Clear selection on new fetch

    try {
      Query query = dbRefs.questionRef;

      // Filter by selected question group
      query = query.where('group_id', isEqualTo: selectedQuestionGroup.value!.id);

      // Apply teacher filter for admins
      if (user?.role == 'admin' && selectedTeacher.value != null) {
        query = query.where('author_id', isEqualTo: selectedTeacher.value!.id);
      } else if (user?.role == 'teacher') {
        query = query.where('author_id', isEqualTo: user?.id);
      }

      QuerySnapshot querySnapshot = await query.get();
      items.assignAll(querySnapshot.docs.map<QuestionModel>((doc) => QuestionModel.fromFirestore(doc)).toList());
      // Sort items by createdAt in descending order
      items.sort((a, b) {
        final aTime = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final bTime = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return bTime.compareTo(aTime); // Descending order
      });
      totalItems.value = items.length;

      // Update displayed items for client-side pagination
      await updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching questions: $e');
    } finally {
      isLoading.value = false;
      update(); // Trigger GetX rebuild
    }
  }

  // Update displayed items based on search and pagination
  Future<void> updateDisplayItems() async {
    List<QuestionModel> filteredItems = items;
    if (searchQuery.value.trim().isNotEmpty) {
      final query = searchQuery.value.trim().toLowerCase();
      filteredItems = items.where((item) {
        final questionContent = item.questionContent ?? [];
        for (var content in questionContent) {
          if (content is Map<String, dynamic> && content['type'] == 'text') {
            final data = content['data'] as String? ?? '';
            if (data.toLowerCase().contains(query)) {
              return true;
            }
          }
        }
        return false;
      }).toList();
    }

    // Apply client-side pagination
    final startIndex = (currentPage.value - 1) * pageSize;
    final endIndex = startIndex + pageSize;
    final newItems = filteredItems.take(endIndex).skip(startIndex).toList();

    // Append new items for infinite pagination, replace only on first page or search query change
    if (currentPage.value == 1) {
      displayItems.assignAll(newItems); // Replace items on first page
    } else {
      displayItems.addAll(newItems); // Append items for infinite pagination
    }
    hasMorePages.value = endIndex < filteredItems.length;

    // Get unique teacher IDs from displayItems, excluding null or empty IDs
    List<String> teacherIds = displayItems.map((item) => item.authorId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();

    if (teacherIds.isNotEmpty) {
      final existingTeacherIds = teachers.map((teacher) => teacher.id).toSet();
      final newTeacherIds = teacherIds.where((id) => !existingTeacherIds.contains(id)).toList();
      if (newTeacherIds.isNotEmpty) {
        final newTeachers = await UserService.getUserByListId(newTeacherIds);
        teachers.addAll(newTeachers); // Append new teachers
      }
    }

    update(); // Trigger GetX rebuild
  }

  // Refresh data when group or teacher changes
  Future<void> refreshData() async {
    currentPage.value = 1;
    items.clear();
    displayItems.clear();
    teachers.clear();
    await getData();
  }

  // Load more items for infinite pagination
  void loadMore() {
    if (hasMorePages.value) {
      currentPage.value++;
      updateDisplayItems();
    }
  }

  // --- Bulk Selection ---
  void toggleSelection(String id) {
    if (selectedQuestions.contains(id)) {
      selectedQuestions.remove(id);
    } else {
      selectedQuestions.add(id);
    }
  }

  void toggleSelectAll() {
    if (selectedQuestions.length == displayItems.length) {
      selectedQuestions.clear();
    } else {
      selectedQuestions.addAll(displayItems.map((e) => e.id));
    }
  }

  // Delete Multiple items locally & in DB
  Future<void> deleteBulk() async {
    if (selectedQuestions.isEmpty) return;
    AppDialog.show(
      context: context,
      title: AppHelper.translate('delete_confirmation').toSentenceCase(),
      content: 'Are you sure you want to delete ${selectedQuestions.length} selected questions?',
      onConfirm: () async {
        isLoading.value = true;
        try {
          final batch = FirebaseFirestore.instance.batch();
          for (String id in selectedQuestions) {
            batch.delete(dbRefs.questionRef.doc(id));
          }
          await batch.commit();

          // Client-Side Remove for Speed
          items.removeWhere((q) => selectedQuestions.contains(q.id));
          selectedQuestions.clear();
          totalItems.value = items.length;

          // Re-apply display items logic locally
          await updateDisplayItems();
          AppSnackbar.success(context, 'Questions deleted successfully.');
        } catch (e) {
          debugPrint(e.toString());
          AppSnackbar.error(context, 'Failed to delete questions: $e');
        } finally {
          isLoading.value = false;
        }
      },
    );
  }

  // Edit a question with Client-Side update
  void edit(QuestionModel item) async {
    final result = await AppRoutes.pushGlobalScreen(
      child: QuestionFormScreen(question: item),
    );

    if (result != null) {
      if (result is QuestionModel) {
        // Fast Client-Side Replace
        int index = items.indexWhere((q) => q.id == item.id);
        if (index != -1) {
          items[index] = result;
          await updateDisplayItems(); // Refresh view instantly
        } else {
          await refreshData();
        }
      } else {
        // Fallback
        await refreshData();
      }
    }
  }

  // Delete a single question with Client-Side update
  void delete(QuestionModel item) async {
    AppDialog.show(
      context: context,
      title: AppHelper.translate('delete_confirmation').toSentenceCase(),
      content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
      onConfirm: () async {
        await deleteData(data: item);

        // Fast Client-Side Remove
        items.removeWhere((q) => q.id == item.id);
        selectedQuestions.remove(item.id);
        totalItems.value = items.length;
        await updateDisplayItems();

        AppSnackbar.success(context, 'Question deleted successfully.');
      },
    );
  }

  // Delete a question from Firestore
  Future<void> deleteData({required QuestionModel data}) async {
    await dbRefs.questionRef.doc(data.id).delete();
  }
}
