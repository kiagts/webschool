import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class OnlineExamQuestionManagementController extends GetxController {
  final BuildContext context;
  final dbRefs = Get.find<FirestoreReferences>();
  UserModel? get user => Get.find<UserController>().userData.value;

  // --- Added Questions State ---
  final RxList<String> addedQuestionIds = <String>[].obs;
  final RxList<QuestionModel> addedQuestions = <QuestionModel>[].obs;
  final RxList<QuestionModel> displayAddedQuestions = <QuestionModel>[].obs;
  final RxInt totalAddedItems = 0.obs;

  // --- Folder Navigation State (Drive-style) ---
  final breadcrumbs = RxList<QuestionGroupModel>([]);
  String? get currentParentId => breadcrumbs.isEmpty ? null : breadcrumbs.last.id;
  QuestionGroupModel? get currentActiveGroup => breadcrumbs.isEmpty ? null : breadcrumbs.last;
  List<QuestionGroupModel> allFetchedGroups = [];
  final currentGroups = RxList<QuestionGroupModel>([]);

  // --- Available Questions State ---
  final RxList<QuestionModel> availableQuestions = <QuestionModel>[].obs;
  final RxList<QuestionModel> displayQuestions = <QuestionModel>[].obs;
  final RxList<QuestionGroupModel> allReferencedGroups = <QuestionGroupModel>[].obs;

  final RxBool isLoading = false.obs;
  final RxBool isAddingFolder = false.obs;
  final RxInt totalItems = 0.obs;

  final RxInt currentPage = 1.obs;
  final RxInt currentAddedPage = 1.obs;
  final RxBool hasMorePages = false.obs;
  final RxBool hasMoreAddedPages = false.obs;

  final int pageSize = 50;
  final int addedPageSize = 50;

  final RxString searchQuery = ''.obs;
  final RxString selectedTypeFilter = 'all'.obs;
  String _lastSearchQuery = '';

  OnlineExamQuestionManagementController({required this.context});

  @override
  void onInit() {
    super.onInit();
    debounce(searchQuery, (String query) {
      final normalized = query.trim();
      if (normalized != _lastSearchQuery) {
        _lastSearchQuery = normalized;
        currentPage.value = 1;
        currentAddedPage.value = 1;
        updateDisplayQuestions();
        updateDisplayAddedQuestions();
      }
    }, time: const Duration(milliseconds: 300));
  }

  void clearSearch() {
    _lastSearchQuery = '';
    if (searchQuery.value.isNotEmpty) {
      searchQuery.value = '';
    }
    currentPage.value = 1;
    currentAddedPage.value = 1;
  }

  void setTypeFilter(String filter) {
    selectedTypeFilter.value = filter;
    currentPage.value = 1;
    currentAddedPage.value = 1;
    updateDisplayQuestions();
    updateDisplayAddedQuestions();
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
      breadcrumbs.assignAll(breadcrumbs.sublist(0, index + 1));
    }
    refreshDirectory();
  }

  Future<void> refreshDirectory() async {
    if (isLoading.value) return;
    isLoading.value = true;

    // Kosongkan pencarian setiap pindah folder / refresh direktori
    clearSearch();
    updateDisplayAddedQuestions();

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

      // Filter author_id hanya di root; di dalam folder tampilkan semua sub-folder berdasarkan parent_id
      if (currentParentId == null) {
        if (user?.role == 'teacher') {
          groupQuery = groupQuery.where('author_id', isEqualTo: user?.id);
        }
      } else {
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

      // Filter author_id hanya di root; di dalam folder jangan filter userId/author_id lagi
      if (currentParentId == null) {
        questionQuery = questionQuery.where('group_id', isNull: true);
        if (user?.role == 'teacher') {
          questionQuery = questionQuery.where('author_id', isEqualTo: user?.id);
        }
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

  bool _matchesTypeAndSearch(QuestionModel item, String query, String typeFilter) {
    if (typeFilter != 'all') {
      if (typeFilter == 'single' && item.questionType != QuestionType.mcqSingleAnswer) return false;
      if (typeFilter == 'multiple' && item.questionType != QuestionType.mcqMultipleAnswer) return false;
      if (typeFilter == 'subjective' && item.questionType != QuestionType.subjective) return false;
    }

    if (query.isEmpty) return true;
    if ((item.prompt ?? '').toLowerCase().contains(query)) return true;
    final questionContent = item.questionContent ?? [];
    for (var content in questionContent) {
      if (content is Map && (content['type'] == 'text' || content['type'] == 'markdown')) {
        final data = content['data']?.toString() ?? '';
        if (data.toLowerCase().contains(query)) return true;
      }
    }
    return false;
  }

  void updateDisplayQuestions() {
    final query = searchQuery.value.trim().toLowerCase();
    final typeFilter = selectedTypeFilter.value;

    final List<QuestionModel> filteredQuestions = availableQuestions.where((item) => _matchesTypeAndSearch(item, query, typeFilter)).toList();

    if (query.isNotEmpty) {
      currentGroups.assignAll(
        allFetchedGroups.where((g) => (g.title ?? '').toLowerCase().contains(query)).toList(),
      );
    } else {
      currentGroups.assignAll(allFetchedGroups);
    }

    final int endIndex = currentPage.value * pageSize;
    final Set<String> seenIds = <String>{};
    final List<QuestionModel> pagedItems = [];

    for (final item in filteredQuestions) {
      if (pagedItems.length >= endIndex) break;
      final String? id = item.id;
      if (id == null || seenIds.add(id)) {
        pagedItems.add(item);
      }
    }

    displayQuestions.assignAll(pagedItems);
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
      final existingGroupIds = allReferencedGroups.map((group) => group.id).toSet();
      final newGroupIds = groupIds.where((id) => !existingGroupIds.contains(id)).toList();

      if (newGroupIds.isNotEmpty) {
        await _fetchMissingQuestionGroupsBatch(newGroupIds);
      }
    }
  }

  void updateDisplayAddedQuestions() {
    final query = searchQuery.value.trim().toLowerCase();
    final typeFilter = selectedTypeFilter.value;

    final filtered = addedQuestions.where((item) => _matchesTypeAndSearch(item, query, typeFilter)).toList();

    final int endIndex = currentAddedPage.value * addedPageSize;
    final Set<String> seenIds = <String>{};
    final List<QuestionModel> pagedItems = [];

    for (final item in filtered) {
      if (pagedItems.length >= endIndex) break;
      final String? id = item.id;
      if (id == null || seenIds.add(id)) {
        pagedItems.add(item);
      }
    }

    displayAddedQuestions.assignAll(pagedItems);
    hasMoreAddedPages.value = endIndex < filtered.length;
  }

  void loadMore() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      updateDisplayQuestions();
    }
  }

  void loadMoreAddedQuestions() {
    if (hasMoreAddedPages.value && !isLoading.value) {
      currentAddedPage.value++;
      updateDisplayAddedQuestions();
    }
  }

  // --- CREATE FOLDER DIRECTLY FROM MANAGEMENT SCREEN ---
  Future<void> createGroup(String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty || user?.id == null) return;
    try {
      final newGroup = QuestionGroupModel(
        id: dbRefs.questionGroupRef.doc().id,
        parentId: currentParentId,
        authorId: currentActiveGroup?.authorId?.isNotEmpty == true ? currentActiveGroup!.authorId : user!.id,
        authorName: currentActiveGroup?.authorName ?? user!.name,
        authorisedUsers: [currentActiveGroup?.authorId?.isNotEmpty == true ? currentActiveGroup!.authorId : user!.id],
        title: trimmed,
        createdAt: Timestamp.now(),
      );

      await dbRefs.questionGroupRef.doc(newGroup.id).set(newGroup.toFirestore());
      allFetchedGroups.insert(0, newGroup);
      updateDisplayQuestions();
      if (context.mounted) {
        AppSnackbar.success(context, 'Folder "$trimmed" berhasil dibuat.');
      }
    } catch (e) {
      debugPrint('Error creating group: $e');
      if (context.mounted) {
        AppSnackbar.error(context, 'Gagal membuat folder: $e');
      }
    }
  }

  // --- SELECTION ACTIONS ---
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

      if (question.groupId != null && question.groupId!.isNotEmpty && !allReferencedGroups.any((group) => group.id == question.groupId)) {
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

  Future<void> _fetchMissingQuestionGroupsBatch(List<String> groupIds) async {
    if (groupIds.isEmpty) return;
    try {
      final newGroups = await FirebaseService.getItemsByListId<QuestionGroupModel>(
        collectionRef: dbRefs.questionGroupRef,
        listIds: groupIds,
        fromFirestore: (doc) => QuestionGroupModel.fromFirestore(doc),
      );
      allReferencedGroups.addAll(newGroups);
      allReferencedGroups.refresh();
    } catch (e) {
      debugPrint('Error batch fetching missing question groups: $e');
    }
  }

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

  /// Menambahkan SEMUA soal yang ada di folder/direktori aktif saat ini (seluruh availableQuestions)
  void addAllQuestionsInCurrentFolder() {
    int addedCount = 0;
    final Set<String> missingGroupIds = {};

    for (final question in availableQuestions) {
      if (!addedQuestionIds.contains(question.id)) {
        addedQuestionIds.add(question.id);
        addedQuestions.add(question);
        addedCount++;

        if (question.groupId != null && question.groupId!.isNotEmpty && !allReferencedGroups.any((group) => group.id == question.groupId)) {
          missingGroupIds.add(question.groupId!);
        }
      }
    }

    if (missingGroupIds.isNotEmpty) {
      _fetchMissingQuestionGroupsBatch(missingGroupIds.toList());
    }

    if (addedCount > 0) {
      totalAddedItems.value = addedQuestions.length;
      updateDisplayAddedQuestions();
      if (context.mounted) {
        AppSnackbar.success(context, '$addedCount soal berhasil ditambahkan.');
      }
    } else if (context.mounted) {
      AppSnackbar.success(context, 'Semua soal di folder ini sudah ditambahkan.');
    }
  }

  /// Menambahkan SEMUA soal di dalam 1 folder tertentu langsung dari kartu folder (tanpa filter author_id)
  Future<void> addAllQuestionsFromFolder(QuestionGroupModel group) async {
    if (isAddingFolder.value) return;
    isAddingFolder.value = true;

    try {
      final snap = await dbRefs.questionRef.where('group_id', isEqualTo: group.id).get();
      if (snap.docs.isEmpty) {
        if (context.mounted) {
          AppSnackbar.error(context, 'Folder "${group.title ?? ''}" belum memiliki soal.');
        }
        return;
      }

      if (!allReferencedGroups.any((g) => g.id == group.id)) {
        allReferencedGroups.add(group);
        allReferencedGroups.refresh();
      }

      int addedCount = 0;
      for (final doc in snap.docs) {
        final q = QuestionModel.fromFirestore(doc);
        if (!addedQuestionIds.contains(q.id)) {
          addedQuestionIds.add(q.id);
          addedQuestions.add(q);
          addedCount++;
        }
      }

      if (addedCount > 0) {
        totalAddedItems.value = addedQuestions.length;
        updateDisplayAddedQuestions();
        if (context.mounted) {
          AppSnackbar.success(
            context,
            '$addedCount soal dari folder "${group.title ?? ''}" berhasil ditambahkan.',
          );
        }
      } else if (context.mounted) {
        AppSnackbar.success(
          context,
          'Semua soal di folder "${group.title ?? ''}" sudah ditambahkan.',
        );
      }
    } catch (e) {
      debugPrint('Error adding all questions from folder: $e');
      if (context.mounted) {
        AppSnackbar.error(context, 'Gagal menambahkan soal dari folder: $e');
      }
    } finally {
      isAddingFolder.value = false;
    }
  }
}
