import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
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
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../views/question_form_screen.dart';

class FolderNode {
  final QuestionGroupModel group;
  final int depth;
  FolderNode(this.group, this.depth);
}

class QuestionListController extends GetxController {
  final BuildContext context;
  QuestionListController({required this.context});

  UserModel? get user => Get.find<UserController>().userData.value;
  final dbRefs = Get.find<FirestoreReferences>();

  // --- Folder System State ---
  List<QuestionGroupModel> allFetchedGroups = [];
  final currentGroups = RxList<QuestionGroupModel>([]);
  final breadcrumbs = RxList<QuestionGroupModel>([]);
  String? get currentParentId => breadcrumbs.isEmpty ? null : breadcrumbs.last.id;
  QuestionGroupModel? get currentActiveGroup => breadcrumbs.isEmpty ? null : breadcrumbs.last;

  // --- Question System State ---
  final items = RxList<QuestionModel>([]);
  final displayItems = RxList<QuestionModel>([]);
  final teachers = RxList<UserModel>([]);
  final selectedTeacher = Rxn<UserModel>();

  final isLoading = RxBool(false);
  final totalItems = RxInt(0);
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  int pageSize = 20;
  final searchQuery = ''.obs;
  String _lastSearchQuery = '';
  int _updateSeq = 0;

  final selectedQuestions = <String>{}.obs;

  // --- GRID COLUMN TOGGLE STATE SEPARATED ---
  final RxInt folderMobileCols = 2.obs; // Default 2 di Mobile (Bisa di-toggle jadi 1)
  final RxInt folderDesktopCols = 4.obs; // Default 4 di Desktop (Bisa di-toggle jadi 6)
  final RxInt questionDesktopCols = 2.obs; // Default 2 di Desktop (Bisa di-toggle jadi 3)

  @override
  void onInit() {
    super.onInit();

    debounce(searchQuery, (String query) {
      final normalized = query.trim();
      if (normalized != _lastSearchQuery) {
        _lastSearchQuery = normalized;
        currentPage.value = 1;
        updateDisplayItems();
      }
    }, time: const Duration(milliseconds: 300));

    getData();
  }

  void toggleFolderColumns(bool isMobile) {
    if (isMobile) {
      folderMobileCols.value = folderMobileCols.value == 2 ? 1 : 2;
    } else {
      folderDesktopCols.value = folderDesktopCols.value == 4 ? 6 : 4;
    }
  }

  void toggleQuestionColumns(bool isMobile) {
    if (!isMobile) {
      questionDesktopCols.value = questionDesktopCols.value == 2 ? 3 : 2;
    }
  }

  void enterGroup(QuestionGroupModel group) {
    if (isLoading.value) return;
    if (breadcrumbs.isNotEmpty && breadcrumbs.last.id == group.id) return;

    breadcrumbs.add(group);
    refreshData();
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
    refreshData();
  }

  bool goBack() {
    if (isLoading.value) return false;

    if (breadcrumbs.isNotEmpty) {
      breadcrumbs.removeLast();
      refreshData();
      return true;
    }
    return false;
  }

  Future<void> getData({bool force = false}) async {
    if (isLoading.value && !force) return;

    isLoading.value = true;
    selectedQuestions.clear();

    try {
      Future<List<QuestionGroupModel>> fetchGroups() async {
        Query groupQuery = dbRefs.questionGroupRef;

        if (user?.role == 'admin' && selectedTeacher.value != null) {
          groupQuery = groupQuery.where('author_id', isEqualTo: selectedTeacher.value!.id);
        } else if (user?.role == 'teacher') {
          groupQuery = groupQuery.where('author_id', isEqualTo: user?.id);
        }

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

        if (currentParentId == null) {
          questionQuery = questionQuery.where('group_id', isNull: true);

          if (user?.role == 'admin' && selectedTeacher.value != null) {
            questionQuery = questionQuery.where('author_id', isEqualTo: selectedTeacher.value!.id);
          } else if (user?.role == 'teacher') {
            questionQuery = questionQuery.where('author_id', isEqualTo: user?.id);
          }
        } else {
          // Di dalam folder, cukup filter berdasarkan group_id agar semua soal di folder tampil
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
      items.assignAll(results[1] as List<QuestionModel>);

      totalItems.value = items.length;

      await updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching contents: $e');
    } finally {
      isLoading.value = false;
      update();
    }
  }

  Future<void> updateDisplayItems() async {
    final int seq = ++_updateSeq;

    List<QuestionModel> filteredItems = items;
    final String query = searchQuery.value.trim().toLowerCase();

    if (query.isNotEmpty) {
      filteredItems = items.where((item) {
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

      currentGroups.assignAll(
        allFetchedGroups.where((g) {
          return (g.title ?? '').toLowerCase().contains(query);
        }).toList(),
      );
    } else {
      // Gunakan assignAll agar RxList selalu memicu rebuild Obx saat allFetchedGroups berubah
      currentGroups.assignAll(allFetchedGroups);
    }

    // Selalu ambil slice 0..endIndex dengan deduplikasi ID dan assignAll
    // agar tidak pernah terjadi double result meski dipanggil berulang atau bersamaan.
    final int endIndex = currentPage.value * pageSize;
    final Set<String> seenIds = <String>{};
    final List<QuestionModel> pagedItems = [];

    for (final item in filteredItems) {
      if (pagedItems.length >= endIndex) break;
      final String? id = item.id;
      if (id == null || seenIds.add(id)) {
        pagedItems.add(item);
      }
    }

    displayItems.assignAll(pagedItems);
    hasMorePages.value = endIndex < filteredItems.length;

    final List<String> teacherIds = displayItems.map((item) => item.authorId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();

    if (teacherIds.isNotEmpty) {
      final existingTeacherIds = teachers.map((teacher) => teacher.id).toSet();
      final newTeacherIds = teacherIds.where((id) => !existingTeacherIds.contains(id)).toList();
      if (newTeacherIds.isNotEmpty) {
        final newTeachers = await UserService.getUserByListId(newTeacherIds);
        if (seq != _updateSeq) return;
        teachers.addAll(newTeachers);
      }
    }

    if (seq == _updateSeq) {
      update();
    }
  }

  Future<void> refreshData() async {
    isLoading.value = true;
    currentPage.value = 1;

    _lastSearchQuery = '';
    if (searchQuery.value.isNotEmpty) {
      searchQuery.value = '';
    }

    items.clear();
    displayItems.clear();
    teachers.clear();
    currentGroups.clear();
    allFetchedGroups.clear();
    await getData(force: true);
  }

  void loadMore() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      updateDisplayItems();
    }
  }

  Future<void> migrateGroupAuthorNames() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      final snap = await dbRefs.questionGroupRef.get();
      final groups = snap.docs;

      Set<String> uniqueAuthorIds = {};
      for (var doc in groups) {
        final data = doc.data() as Map<String, dynamic>;
        if (data['author_id'] != null && data['author_id'].toString().isNotEmpty) {
          uniqueAuthorIds.add(data['author_id']);
        }
      }

      Map<String, String> authorNamesMap = {};
      if (uniqueAuthorIds.isNotEmpty) {
        final users = await UserService.getUserByListId(uniqueAuthorIds.toList());
        for (var u in users) {
          authorNamesMap[u.id!] = u.name ?? 'Unknown';
        }
      }

      final batch = FirebaseFirestore.instance.batch();
      int updatedCount = 0;

      for (var doc in groups) {
        final data = doc.data() as Map<String, dynamic>;
        final authorId = data['author_id'];
        final currentName = data['author_name'];

        if (authorId != null && authorNamesMap.containsKey(authorId)) {
          if (currentName != authorNamesMap[authorId]) {
            batch.update(doc.reference, {'author_name': authorNamesMap[authorId]});
            updatedCount++;
          }
        }
      }

      if (updatedCount > 0) {
        await batch.commit();
        AppSnackbar.success(context, 'Success! $updatedCount folders have been updated with author names.');
        await refreshData();
      } else {
        AppSnackbar.success(context, 'All folders are already up to date.');
      }
    } catch (e) {
      debugPrint("Migration Error: $e");
      AppSnackbar.error(context, 'Failed to run migration: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> createGroup(String title, {UserModel? teacher}) async {
    if (title.isEmpty || user?.id == null) return;
    try {
      final targetAuthor = (user?.role == 'admin' && teacher != null) ? teacher : user!;

      final newGroup = QuestionGroupModel(
        id: dbRefs.questionGroupRef.doc().id,
        parentId: currentParentId,
        authorId: targetAuthor.id,
        authorName: targetAuthor.name,
        authorisedUsers: [targetAuthor.id],
        title: title,
        createdAt: Timestamp.now(),
      );

      await dbRefs.questionGroupRef.doc(newGroup.id).set(newGroup.toFirestore());

      if (selectedTeacher.value == null || selectedTeacher.value?.id == targetAuthor.id) {
        allFetchedGroups.insert(0, newGroup);
        await updateDisplayItems();
      }
    } catch (e) {
      debugPrint("Error creating group: $e");
    }
  }

  Future<void> updateGroup(String groupId, String newTitle, {UserModel? teacher}) async {
    if (newTitle.isEmpty) return;
    try {
      int index = allFetchedGroups.indexWhere((g) => g.id == groupId);
      final Map<String, dynamic> updateData = {'title': newTitle};

      if (user?.role == 'admin') {
        final targetAuthorId = teacher?.id ?? user?.id;
        final targetAuthorName = teacher?.name ?? user?.name;

        updateData['author_id'] = targetAuthorId;
        updateData['author_name'] = targetAuthorName;
        if (targetAuthorId != null) {
          updateData['authorised_users'] = [targetAuthorId];
        }
      }

      if (index != -1) {
        final oldGroup = allFetchedGroups[index];
        final newAuthorId = (user?.role == 'admin') ? (teacher?.id ?? user?.id) : oldGroup.authorId;
        final newAuthorName = (user?.role == 'admin') ? (teacher?.name ?? user?.name) : oldGroup.authorName;

        allFetchedGroups[index] = QuestionGroupModel(
          id: oldGroup.id,
          parentId: oldGroup.parentId,
          authorId: newAuthorId,
          authorName: newAuthorName,
          authorisedUsers: (user?.role == 'admin' && newAuthorId != null) ? [newAuthorId] : oldGroup.authorisedUsers,
          title: newTitle,
          description: oldGroup.description,
          order: oldGroup.order,
          createdAt: oldGroup.createdAt,
        );

        if (selectedTeacher.value != null && selectedTeacher.value?.id != newAuthorId) {
          allFetchedGroups.removeAt(index);
        }
        await updateDisplayItems();
      }
      await dbRefs.questionGroupRef.doc(groupId).update(updateData);
    } catch (e) {
      debugPrint("Error updating group: $e");
    }
  }

  Future<void> confirmDeleteGroup(QuestionGroupModel group) async {
    isLoading.value = true;
    try {
      final qSnap = await dbRefs.questionRef.where('group_id', isEqualTo: group.id).get();
      final fSnap = await dbRefs.questionGroupRef.where('parent_id', isEqualTo: group.id).get();

      int questionCount = qSnap.docs.length;
      int folderCount = fSnap.docs.length;

      isLoading.value = false;

      String contentMessage = "Are you sure you want to delete the folder '${group.title}'?";
      if (questionCount > 0 || folderCount > 0) {
        contentMessage += "\n\nThis folder contains:";
        if (folderCount > 0) contentMessage += "\n• $folderCount sub-folders";
        if (questionCount > 0) contentMessage += "\n• $questionCount questions";
        contentMessage += "\n\nDeleting this folder will ALSO permanently delete all contents inside it.";
      }

      showDialog(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(AppHelper.translate("delete_folder"), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          content: Text(contentMessage, style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(
                AppHelper.translate("cancel"),
                style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.bold),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dialogCtx);

                isLoading.value = true;
                try {
                  final batch = FirebaseFirestore.instance.batch();
                  batch.delete(dbRefs.questionGroupRef.doc(group.id));
                  for (var qDoc in qSnap.docs) batch.delete(qDoc.reference);
                  for (var fDoc in fSnap.docs) batch.delete(fDoc.reference);

                  await batch.commit();

                  allFetchedGroups.removeWhere((g) => g.id == group.id);
                  await updateDisplayItems();
                  AppSnackbar.success(context, 'Folder and its contents deleted successfully.');
                } catch (e) {
                  debugPrint("Error executing batch delete: $e");
                  AppSnackbar.error(context, 'Failed to delete folder.');
                } finally {
                  isLoading.value = false;
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(
                AppHelper.translate("delete_label"),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    } catch (e) {
      isLoading.value = false;
      debugPrint("Error checking group contents: $e");
      AppSnackbar.error(context, "An error occurred while preparing to delete.");
    }
  }

  Future<void> moveGroup(String groupId, String? newParentId) async {
    try {
      allFetchedGroups.removeWhere((g) => g.id == groupId);
      await updateDisplayItems();
      await dbRefs.questionGroupRef.doc(groupId).update({'parent_id': newParentId});
    } catch (e) {
      debugPrint("Error moving group: $e");
      refreshData();
    }
  }

  Future<List<FolderNode>> getAllPotentialParents([String? currentGroupId]) async {
    try {
      Query query = dbRefs.questionGroupRef;
      if (user?.role == 'teacher') {
        query = query.where('author_id', isEqualTo: user?.id);
      }

      final snap = await query.get();
      List<QuestionGroupModel> allGroups = snap.docs.map((doc) => QuestionGroupModel.fromFirestore(doc)).toList();

      Map<String?, List<QuestionGroupModel>> childrenMap = {};
      for (var g in allGroups) {
        childrenMap.putIfAbsent(g.parentId, () => []).add(g);
      }

      List<FolderNode> result = [];
      void traverse(String? parentId, int depth) {
        final children = childrenMap[parentId] ?? [];
        children.sort((a, b) => (a.title ?? '').toLowerCase().compareTo((b.title ?? '').toLowerCase()));
        for (var child in children) {
          if (currentGroupId != null && child.id == currentGroupId) continue;
          result.add(FolderNode(child, depth));
          traverse(child.id, depth + 1);
        }
      }

      traverse(null, 0);
      return result;
    } catch (e) {
      debugPrint("Error fetching potential parents: $e");
      return [];
    }
  }

  Future<void> moveQuestion(String questionId, String? newGroupId) async {
    try {
      items.removeWhere((q) => q.id == questionId);
      totalItems.value = items.length;
      await updateDisplayItems();

      await dbRefs.questionRef.doc(questionId).update({'group_id': newGroupId});
      AppSnackbar.success(context, 'Question moved successfully.');
    } catch (e) {
      debugPrint("Error moving question: $e");
      refreshData();
    }
  }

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

  Future<void> deleteBulk() async {
    if (selectedQuestions.isEmpty) return;

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppHelper.translate('delete_confirmation').toSentenceCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text(
          AppHelper.translate("delete_selected_questions_confirm", args: [selectedQuestions.length.toString()]),
          style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              AppHelper.translate("cancel"),
              style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.bold),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogCtx);
              isLoading.value = true;
              try {
                final batch = FirebaseFirestore.instance.batch();
                for (String id in selectedQuestions) {
                  batch.delete(dbRefs.questionRef.doc(id));
                }
                await batch.commit();

                items.removeWhere((q) => selectedQuestions.contains(q.id));
                selectedQuestions.clear();
                totalItems.value = items.length;

                await updateDisplayItems();
                AppSnackbar.success(context, 'Questions deleted successfully.');
              } catch (e) {
                AppSnackbar.error(context, 'Failed to delete questions: $e');
              } finally {
                isLoading.value = false;
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              AppHelper.translate("delete_label"),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void edit(QuestionModel item) async {
    final result = await AppRoutes.pushGlobalScreen(
      child: QuestionFormScreen(question: item, initialGroup: currentActiveGroup),
    );

    if (result != null) {
      if (result is QuestionModel) {
        int index = items.indexWhere((q) => q.id == item.id);
        if (index != -1) {
          items[index] = result;
          await updateDisplayItems();
        } else {
          await refreshData();
        }
      } else {
        await refreshData();
      }
    }
  }

  void delete(QuestionModel item) async {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppHelper.translate('delete_confirmation').toSentenceCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text(AppHelper.translate('delete_item_confirmation').toSentenceCase(), style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              AppHelper.translate("cancel"),
              style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.bold),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogCtx);
              await dbRefs.questionRef.doc(item.id).delete();
              items.removeWhere((q) => q.id == item.id);
              selectedQuestions.remove(item.id);
              totalItems.value = items.length;
              await updateDisplayItems();
              AppSnackbar.success(context, 'Question deleted successfully.');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              AppHelper.translate("delete_label"),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
