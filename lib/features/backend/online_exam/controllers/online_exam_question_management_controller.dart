import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

class OnlineExamQuestionManagementController extends GetxController {
  final BuildContext context;
  final dbRefs = Get.find<FirestoreReferences>();
  final UserModel? user = Get.find<UserController>().userData.value;

  // --- Added Questions State ---
  final RxList<String> addedQuestionIds = <String>[].obs;
  final RxList<QuestionModel> addedQuestions = <QuestionModel>[].obs;
  final RxList<QuestionModel> displayAddedQuestions = <QuestionModel>[].obs;
  final RxInt totalAddedItems = 0.obs;

  // --- Folder Navigation State (Drive-style) ---
  final breadcrumbs = RxList<QuestionGroupModel>([]);
  String? get currentParentId => breadcrumbs.isEmpty ? null : breadcrumbs.last.id;
  List<QuestionGroupModel> allFetchedGroups = [];
  final currentGroups = RxList<QuestionGroupModel>([]);

  // --- Available Questions State ---
  final RxList<QuestionModel> availableQuestions = <QuestionModel>[].obs;
  final RxList<QuestionModel> displayQuestions = <QuestionModel>[].obs;
  final RxList<QuestionGroupModel> allReferencedGroups = <QuestionGroupModel>[].obs;

  final RxBool isLoading = false.obs;
  final RxInt totalItems = 0.obs;

  final RxInt currentPage = 1.obs;
  final RxInt currentAddedPage = 1.obs;
  final RxBool hasMorePages = false.obs;
  final RxBool hasMoreAddedPages = false.obs;

  final int pageSize = 50;
  final int addedPageSize = 50;

  final RxString searchQuery = ''.obs;
  String _lastSearchQuery = '';

  OnlineExamQuestionManagementController({required this.context});

  @override
  void onInit() {
    super.onInit();
    searchQuery.listen((query) {
      if (query != _lastSearchQuery) {
        _lastSearchQuery = query;
        currentPage.value = 1;
        displayQuestions.clear();
        updateDisplayQuestions();
      }
    });
  }

  void initializeQuestions(List<dynamic> questionIds) {
    addedQuestionIds.assignAll(questionIds.whereType<String>().toList());
    _fetchAllDataFirstTime();
  }

  Future<void> _fetchAllDataFirstTime() async {
    if (isLoading.value) return;
    Future.microtask(() => isLoading.value = true);

    try {
      await Future.wait([
        _taskFetchAddedQuestions(),
        _taskLoadDirectoryContents(),
      ]);
    } catch (e) {
      debugPrint('Error during initial fetch: $e');
    } finally {
      isLoading.value = false;
      update();
    }
  }

  void enterGroup(QuestionGroupModel group) {
    if (isLoading.value) return;
    if (breadcrumbs.isNotEmpty && breadcrumbs.last.id == group.id) return;
    breadcrumbs.add(group);
    refreshDirectory();
  }

  void goToBreadcrumb(int index) {
    if (isLoading.value) return;
    if (index == -1) {
      if (breadcrumbs.isEmpty) return;
      breadcrumbs.clear();
    } else {
      if (index >= breadcrumbs.length - 1) return;
      breadcrumbs.value = breadcrumbs.sublist(0, index + 1);
    }
    refreshDirectory();
  }

  Future<void> refreshDirectory() async {
    if (isLoading.value) return;
    isLoading.value = true;

    currentPage.value = 1;
    availableQuestions.clear();
    displayQuestions.clear();
    currentGroups.clear();
    allFetchedGroups.clear();

    try {
      await _taskLoadDirectoryContents();
    } finally {
      isLoading.value = false;
      update();
    }
  }

  Future<void> _taskLoadDirectoryContents() async {
    Future<List<QuestionGroupModel>> fetchGroups() async {
      Query groupQuery = dbRefs.questionGroupRef;
      if (user?.role == 'teacher') groupQuery = groupQuery.where('author_id', isEqualTo: user?.id);

      if (currentParentId != null) {
        groupQuery = groupQuery.where('parent_id', isEqualTo: currentParentId);
      }

      final snap = await groupQuery.get();
      List<QuestionGroupModel> fetchedGroups = snap.docs.map((doc) => QuestionGroupModel.fromFirestore(doc)).toList();

      if (currentParentId == null) {
        fetchedGroups = fetchedGroups.where((g) => g.parentId == null || g.parentId!.isEmpty).toList();
      }
      fetchedGroups.sort((a, b) => (a.title ?? '').toLowerCase().compareTo((b.title ?? '').toLowerCase()));
      return fetchedGroups;
    }

    Future<List<QuestionModel>> fetchQuestions() async {
      Query questionQuery = dbRefs.questionRef;
      if (user?.role == 'teacher') questionQuery = questionQuery.where('author_id', isEqualTo: user?.id);

      if (currentParentId == null) {
        questionQuery = questionQuery.where('group_id', isNull: true);
      } else {
        questionQuery = questionQuery.where('group_id', isEqualTo: currentParentId);
      }

      final snap = await questionQuery.get();
      List<QuestionModel> fetchedQuestions = snap.docs.map<QuestionModel>((doc) => QuestionModel.fromFirestore(doc)).toList();

      fetchedQuestions.sort((a, b) {
        final aTime = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final bTime = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return bTime.compareTo(aTime);
      });
      return fetchedQuestions;
    }

    final results = await Future.wait([fetchGroups(), fetchQuestions()]);

    allFetchedGroups = results[0] as List<QuestionGroupModel>;
    availableQuestions.assignAll(results[1] as List<QuestionModel>);
    totalItems.value = availableQuestions.length;

    updateDisplayQuestions();
  }

  void updateDisplayQuestions() {
    List<QuestionModel> filteredQuestions = availableQuestions;

    if (searchQuery.value.trim().isNotEmpty) {
      final query = searchQuery.value.trim().toLowerCase();

      filteredQuestions = availableQuestions.where((item) {
        if ((item.prompt ?? '').toLowerCase().contains(query)) return true;
        final questionContent = item.questionContent ?? [];
        for (var content in questionContent) {
          if (content is Map<String, dynamic> && content['type'] == 'text') {
            final data = content['data'] as String? ?? '';
            if (data.toLowerCase().contains(query)) return true;
          }
        }
        return false;
      }).toList();

      currentGroups.value = allFetchedGroups.where((g) {
        return (g.title ?? '').toLowerCase().contains(query);
      }).toList();
    } else {
      currentGroups.value = allFetchedGroups;
    }

    final startIndex = (currentPage.value - 1) * pageSize;
    final endIndex = startIndex + pageSize;
    final newItems = filteredQuestions.take(endIndex).skip(startIndex).toList();

    if (currentPage.value == 1) {
      displayQuestions.assignAll(newItems);
    } else {
      displayQuestions.addAll(newItems);
    }
    hasMorePages.value = endIndex < filteredQuestions.length;
  }

  Future<void> _taskFetchAddedQuestions() async {
    addedQuestions.clear();
    allReferencedGroups.clear();

    if (addedQuestionIds.isNotEmpty) {
      addedQuestions.assignAll(
        await FirebaseService.getItemsByListId<QuestionModel>(
          collectionRef: dbRefs.questionRef,
          listIds: addedQuestionIds,
          fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
        ),
      );
    }
    totalAddedItems.value = addedQuestions.length;
    updateDisplayAddedQuestions();

    List<String> groupIds = addedQuestions.map((question) => question.groupId ?? '').where((id) => id.isNotEmpty).toSet().toList();
    if (groupIds.isNotEmpty) {
      // Data grup yang belum ada di referensi lokal
      final existingGroupIds = allReferencedGroups.map((group) => group.id).toSet();
      final newGroupIds = groupIds.where((id) => !existingGroupIds.contains(id)).toList();

      if (newGroupIds.isNotEmpty) {
        await _fetchMissingQuestionGroupsBatch(newGroupIds);
      }
    }
  }

  void updateDisplayAddedQuestions() {
    final startIndex = (currentAddedPage.value - 1) * addedPageSize;
    final endIndex = startIndex + addedPageSize;
    final newItems = addedQuestions.take(endIndex).skip(startIndex).toList();

    if (currentAddedPage.value == 1) {
      displayAddedQuestions.assignAll(newItems);
    } else {
      displayAddedQuestions.addAll(newItems);
    }
    hasMoreAddedPages.value = endIndex < addedQuestions.length;
  }

  void loadMore() {
    if (hasMorePages.value) {
      currentPage.value++;
      updateDisplayQuestions();
    }
  }

  void loadMoreAddedQuestions() {
    if (hasMoreAddedPages.value) {
      currentAddedPage.value++;
      updateDisplayAddedQuestions();
    }
  }

  void toggleQuestionSelection(QuestionModel question) {
    if (addedQuestionIds.contains(question.id)) {
      removeQuestion(question.id);
    } else {
      addQuestion(question);
    }
  }

  void addQuestion(QuestionModel question) {
    if (!addedQuestionIds.contains(question.id)) {
      addedQuestionIds.add(question.id);
      addedQuestions.add(question);
      totalAddedItems.value = addedQuestions.length;
      updateDisplayAddedQuestions();

      if (question.groupId != null && !allReferencedGroups.any((group) => group.id == question.groupId)) {
        _fetchMissingQuestionGroupsBatch([question.groupId!]);
      }
    }
  }

  void removeQuestion(String questionId) {
    addedQuestionIds.remove(questionId);
    addedQuestions.removeWhere((q) => q.id == questionId);
    totalAddedItems.value = addedQuestions.length;
    updateDisplayAddedQuestions();
  }

  // --- BATCH FETCH GROUP ---
  Future<void> _fetchMissingQuestionGroupsBatch(List<String> groupIds) async {
    if (groupIds.isEmpty) return;
    try {
      final newGroups = await FirebaseService.getItemsByListId<QuestionGroupModel>(
        collectionRef: dbRefs.questionGroupRef,
        listIds: groupIds,
        fromFirestore: (doc) => QuestionGroupModel.fromFirestore(doc),
      );
      allReferencedGroups.addAll(newGroups);
      allReferencedGroups.refresh(); // Memicu update pada Obx yang mendengarkan state grup
    } catch (e) {
      debugPrint('Error batch fetching missing question groups: $e');
    }
  }

  // Helper untuk mendapatkan nama grup dari referensi lokal
  String getGroupName(String? groupId) {
    if (groupId == null || groupId.isEmpty) return 'Root';
    try {
      return allReferencedGroups.firstWhere((g) => g.id == groupId).title ?? 'Unknown Folder';
    } catch (e) {
      return 'Loading...';
    }
  }

  // --- BATCH ACTIONS ---

  void removeAllAddedQuestions() {
    addedQuestionIds.clear();
    addedQuestions.clear();
    totalAddedItems.value = 0;
    displayAddedQuestions.clear();
    currentAddedPage.value = 1;
    hasMoreAddedPages.value = false;
  }

  void addAllDisplayedQuestions() {
    bool isAnyNewAdded = false;
    Set<String> missingGroupIds = {};

    for (var question in displayQuestions) {
      if (!addedQuestionIds.contains(question.id)) {
        addedQuestionIds.add(question.id);
        addedQuestions.add(question);
        isAnyNewAdded = true;

        if (question.groupId != null && !allReferencedGroups.any((group) => group.id == question.groupId)) {
          missingGroupIds.add(question.groupId!);
        }
      }
    }

    // Fetch batch semua folder yang belum ada datanya di state
    if (missingGroupIds.isNotEmpty) {
      _fetchMissingQuestionGroupsBatch(missingGroupIds.toList());
    }

    if (isAnyNewAdded) {
      totalAddedItems.value = addedQuestions.length;
      updateDisplayAddedQuestions();
    }
  }
}
