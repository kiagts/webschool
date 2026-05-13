import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class StudyProgramListController extends GetxController {
  final BuildContext context;
  StudyProgramListController({required this.context});

  Rxn<UserModel> user = Get.find<UserController>().userData;
  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<StudyProgram>([]);
  final displayItems = RxList<StudyProgram>([]);

  final isLoading = RxBool(false);
  final totalItems = RxInt(0);
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  int pageSize = 20;

  final searchQuery = ''.obs;
  String _lastSearchQuery = '';

  @override
  void onInit() {
    super.onInit();
    getData();
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query;
      query = dbRefs.studyProgramRef;

      if (user.value?.role != 'admin') {
        query = query.where('userId', isEqualTo: user.value?.id ?? 'xxx');
      }

      QuerySnapshot querySnapshot = await query.get();
      List<StudyProgram> fetchedItems = querySnapshot.docs.map<StudyProgram>((doc) => StudyProgram.fromFirestore(doc)).toList();

      // --- PROSES MIGRASI DENORMALISASI & SEARCH INDEX ---
      bool needsMigration = fetchedItems.any((item) => item.authorName == null || item.subjectName == null || item.searchIndex == null || (item.searchIndex ?? []).isEmpty);

      if (needsMigration) {
        await _runDenormalizationBatch(fetchedItems);
      }

      items.assignAll(fetchedItems);
      items.sort((a, b) => a.name.compareTo(b.name));
      totalItems.value = items.length;

      updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching study programs: $e');
    } finally {
      isLoading.value = false;
      update();
    }
  }

  // --- BATCH PROCESS UNTUK DENORMALISASI (Self-Healing) ---
  Future<void> _runDenormalizationBatch(List<StudyProgram> currentList) async {
    final userIdsToFetch = currentList.where((p) => p.authorName == null).map((p) => p.userId).toSet().toList();
    final subjectIdsToFetch = currentList.where((p) => p.subjectName == null).map((p) => p.subjectId).toSet().toList();

    List<UserModel> fetchedUsers = [];
    if (userIdsToFetch.isNotEmpty) {
      fetchedUsers = await UserService.getUserByListId(userIdsToFetch.cast<String>());
    }
    Map<String, String> userMap = {for (var u in fetchedUsers) u.id!: u.name ?? 'Unknown User'};

    List<SubjectModel> fetchedSubjects = [];
    if (subjectIdsToFetch.isNotEmpty) {
      fetchedSubjects = await AcademyService.getSubjectByListId(subjectIdsToFetch.cast<String>());
    }
    Map<String, String> subjectMap = {for (var s in fetchedSubjects) s.id!: s.name ?? 'Unknown Subject'};

    var batch = FirebaseFirestore.instance.batch();
    int count = 0;

    for (int i = 0; i < currentList.length; i++) {
      var p = currentList[i];
      bool changed = false;

      String newAuthor = p.authorName ?? userMap[p.userId] ?? 'Unknown User';
      String newSubject = p.subjectName ?? subjectMap[p.subjectId] ?? 'Unknown Subject';

      if (p.authorName == null || p.subjectName == null) changed = true;

      List<String> newIndex = _generateSearchIndex('${p.name} ${p.academicYear} $newAuthor $newSubject');
      if (p.searchIndex == null || p.searchIndex!.isEmpty) changed = true;

      if (changed) {
        currentList[i] = p.copyWith(authorName: newAuthor, subjectName: newSubject, searchIndex: newIndex);

        batch.update(dbRefs.studyProgramRef.doc(p.id), {
          'authorName': newAuthor,
          'subjectName': newSubject,
          'searchIndex': newIndex,
        });
        count++;
      }

      if (count >= 400) {
        await batch.commit();
        batch = FirebaseFirestore.instance.batch();
        count = 0;
      }
    }

    if (count > 0) {
      await batch.commit();
    }
  }

  List<String> _generateSearchIndex(String text) {
    final Set<String> index = {};
    final words = text.toLowerCase().split(RegExp(r'\s+'));

    for (var word in words) {
      word = word.replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (word.isEmpty) continue;

      index.add(word);
      if (word.length >= 3) {
        for (int i = 3; i <= word.length; i++) {
          index.add(word.substring(0, i));
        }
      }
    }
    return index.toList();
  }

  // --- UPDATE DATA LOKAL SECARA INSTAN ---
  void updateDisplayItems() {
    if (_lastSearchQuery != searchQuery.value) {
      currentPage.value = 1;
      _lastSearchQuery = searchQuery.value;
    }

    List<StudyProgram> filteredItems = items;

    if (searchQuery.value.trim().isNotEmpty) {
      final query = searchQuery.value.trim().toLowerCase();
      filteredItems = items.where((item) {
        return item.searchIndex?.contains(query) ?? false;
      }).toList();
    }

    final int itemsToShow = currentPage.value * pageSize;
    final newDisplayList = filteredItems.take(itemsToShow).toList();

    hasMorePages.value = itemsToShow < filteredItems.length;

    displayItems.assignAll(newDisplayList);
    update();
  }

  Future<Map<String, dynamic>> checkAssociatedData(String studyProgramId) async {
    try {
      final moduleSnapshot = await dbRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final learningUnitSnapshot = await dbRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final activitySnapshot = await dbRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).get();

      return {
        'modules': moduleSnapshot.docs,
        'learningUnits': learningUnitSnapshot.docs,
        'activities': activitySnapshot.docs,
      };
    } catch (e) {
      debugPrint('Error checking associated data: $e');
      return {'modules': [], 'learningUnits': [], 'activities': []};
    }
  }

  Future<void> deleteStudyProgram(String studyProgramId, BuildContext context) async {
    AppDialog.show(
      context: context,
      title: 'Confirm Deletion',
      content: 'Do you really want to delete this study program? All associated data will be deleted and this action is permanent.',
      confirmText: 'Yes',
      cancelText: 'No',
      onConfirm: () async {
        final associatedData = await checkAssociatedData(studyProgramId);

        final modules = associatedData['modules'] as List<QueryDocumentSnapshot>;
        final learningUnits = associatedData['learningUnits'] as List<QueryDocumentSnapshot>;
        final activities = associatedData['activities'] as List<QueryDocumentSnapshot>;

        if (activities.isNotEmpty) {
          AppSnackbar.error(context, 'Cannot delete study program because it has active activities.');
          return;
        }

        AppDialog.show(
          context: context,
          title: 'Final Confirmation',
          content: 'Are you sure you want to delete this study program and its associated modules and learning units? This action cannot be undone.',
          confirmText: 'Delete',
          cancelText: 'Cancel',
          onConfirm: () async {
            try {
              isLoading.value = true;
              final batch = FirebaseFirestore.instance.batch();

              batch.delete(dbRefs.studyProgramRef.doc(studyProgramId));
              for (var module in modules) batch.delete(dbRefs.learningModuleRef.doc(module.id));
              for (var unit in learningUnits) batch.delete(dbRefs.learningUnitRef.doc(unit.id));

              await batch.commit();
              isLoading.value = false;
              await refreshData();
              AppSnackbar.success(context, 'Study program and associated data deleted successfully.');
            } catch (e) {
              debugPrint('Error deleting study program: $e');
              AppSnackbar.error(context, 'Failed to delete study program: $e');
            } finally {
              isLoading.value = false;
            }
          },
        );
      },
    );
  }

  Future<void> refreshData() async {
    currentPage.value = 1;
    items.clear();
    displayItems.clear();
    await getData();
  }

  void loadMore() {
    if (hasMorePages.value) {
      currentPage.value++;
      updateDisplayItems();
    }
  }
}
