// study_program_list_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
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

  // --- FILTER STATE (MODULAR) ---
  final selectedTeacherFilter = Rxn<UserModel>();
  final selectedSubjectFilter = Rxn<SubjectModel>();
  final filterSubjects = <SubjectModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    getData();
    _loadFilterSubjects();
  }

  // Mengambil daftar Subject untuk filter BottomSheet
  Future<void> _loadFilterSubjects() async {
    try {
      if (user.value?.role == 'admin') {
        // Admin bisa memilih semua subject tanpa batasan teacher
        final subs = await AcademyService.getSubject('');
        filterSubjects.assignAll(subs);
      } else {
        // Teacher hanya filter subject yang ditugaskan kepada mereka
        final teacherId = user.value?.id ?? '';
        final assignments = await dbRefs.teachingAssignmentRef.where('teacher_id', isEqualTo: teacherId).get();
        final subjectIds = assignments.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc).subjectId).where((id) => id != null).cast<String>().toSet().toList();

        if (subjectIds.isNotEmpty) {
          final subs = await AcademyService.getSubjectByListId(subjectIds);
          filterSubjects.assignAll(subs);
        }
      }
    } catch (e) {
      debugPrint('Error loading filter subjects: $e');
    }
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

      bool needsMigration = fetchedItems.any((item) => item.authorName == null || item.subjectName == null || item.searchIndex == null || (item.searchIndex ?? []).isEmpty);
      if (needsMigration) await _runDenormalizationBatch(fetchedItems);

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

  Future<void> _runDenormalizationBatch(List<StudyProgram> currentList) async {
    final userIdsToFetch = currentList.where((p) => p.authorName == null).map((p) => p.userId).toSet().toList();
    final subjectIdsToFetch = currentList.where((p) => p.subjectName == null).map((p) => p.subjectId).toSet().toList();

    List<UserModel> fetchedUsers = [];
    if (userIdsToFetch.isNotEmpty) fetchedUsers = await UserService.getUserByListId(userIdsToFetch.cast<String>());
    Map<String, String> userMap = {for (var u in fetchedUsers) u.id!: u.name ?? 'Unknown User'};

    List<SubjectModel> fetchedSubjects = [];
    if (subjectIdsToFetch.isNotEmpty) fetchedSubjects = await AcademyService.getSubjectByListId(subjectIdsToFetch.cast<String>());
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
        batch.update(dbRefs.studyProgramRef.doc(p.id), {'authorName': newAuthor, 'subjectName': newSubject, 'searchIndex': newIndex});
        count++;
      }

      if (count >= 400) {
        await batch.commit();
        batch = FirebaseFirestore.instance.batch();
        count = 0;
      }
    }
    if (count > 0) await batch.commit();
  }

  List<String> _generateSearchIndex(String text) {
    final Set<String> index = {};
    final words = text.toLowerCase().split(RegExp(r'\s+'));
    for (var word in words) {
      word = word.replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (word.isEmpty) continue;
      index.add(word);
      if (word.length >= 3) {
        for (int i = 3; i <= word.length; i++) index.add(word.substring(0, i));
      }
    }
    return index.toList();
  }

  void updateDisplayItems() {
    if (_lastSearchQuery != searchQuery.value) {
      currentPage.value = 1;
      _lastSearchQuery = searchQuery.value;
    }

    List<StudyProgram> filteredItems = items;

    if (searchQuery.value.trim().isNotEmpty) {
      final query = searchQuery.value.trim().toLowerCase();
      filteredItems = items.where((item) => item.searchIndex?.contains(query) ?? false).toList();
    }

    // Terapkan Filter Berdasarkan Model Tersimpan
    if (selectedTeacherFilter.value != null) {
      filteredItems = filteredItems.where((item) => item.userId == selectedTeacherFilter.value!.id || item.authorName == selectedTeacherFilter.value!.name).toList();
    }
    if (selectedSubjectFilter.value != null) {
      filteredItems = filteredItems.where((item) => item.subjectId == selectedSubjectFilter.value!.id || item.subjectName == selectedSubjectFilter.value!.name).toList();
    }

    // 1. Update jumlah total item berdasarkan hasil filter
    totalItems.value = filteredItems.length;

    // 2. Gunakan logika Pagination (Skip & Take)
    int start = (currentPage.value - 1) * pageSize;
    final newDisplayList = filteredItems.skip(start).take(pageSize).toList();

    hasMorePages.value = (start + pageSize) < filteredItems.length;

    displayItems.assignAll(newDisplayList);
    update();
  }

  Future<Map<String, dynamic>> checkAssociatedData(String studyProgramId) async {
    try {
      final moduleSnapshot = await dbRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final learningUnitSnapshot = await dbRefs.learningUnitRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      final activitySnapshot = await dbRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).get();

      return {'modules': moduleSnapshot.docs, 'learningUnits': learningUnitSnapshot.docs, 'activities': activitySnapshot.docs};
    } catch (e) {
      return {'modules': [], 'learningUnits': [], 'activities': []};
    }
  }

  // --- FUNGSI HAPUS STUDY PROGRAM ---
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
          if (!context.mounted) return;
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

              // PERBAIKAN: Tampilkan Snackbar sebelum melakukan refreshData agar konteks tetap aman
              if (!context.mounted) return;
              AppSnackbar.success(context, 'Study program deleted successfully.');
              isLoading.value = false;
              await refreshData();
            } catch (e) {
              if (!context.mounted) return;
              AppSnackbar.error(context, 'Failed to delete: $e');
            } finally {
              isLoading.value = false;
            }
          },
        );
      },
    );
  }

  // --- FUNGSI SHARE STUDY PROGRAM ---
  Future<void> shareStudyProgram({
    required StudyProgram sourceProgram,
    required UserModel targetTeacher,
    required SubjectModel targetSubject,
    required List<String> selectedClassIds,
    required BuildContext context,
  }) async {
    isLoading.value = true;

    try {
      final batch = FirebaseFirestore.instance.batch();
      final now = Timestamp.now();

      // 1. Buat referensi ID baru untuk Study Program hasil share
      final newProgramRef = dbRefs.studyProgramRef.doc();
      final newProgramId = newProgramRef.id;

      // 2. Duplikasi Study Program Utama
      final duplicatedProgram = sourceProgram.copyWith(
        id: newProgramId,
        userId: targetTeacher.id,
        authorName: targetTeacher.name,
        subjectId: targetSubject.id,
        subjectName: targetSubject.name,
        assignedClassIds: selectedClassIds,
        createdAt: now,
        updatedAt: now,
        searchIndex: _generateSearchIndex('${sourceProgram.name} ${sourceProgram.academicYear} ${targetTeacher.name} ${targetSubject.name}'),
      );
      batch.set(newProgramRef, duplicatedProgram.toFirestore());

      // 3. Ambil dan Duplikasi Modules
      final moduleSnapshot = await dbRefs.learningModuleRef.where('studyProgramId', isEqualTo: sourceProgram.id).get();
      Map<String, String> moduleIdMap = {};

      for (var modDoc in moduleSnapshot.docs) {
        final newModRef = dbRefs.learningModuleRef.doc();
        moduleIdMap[modDoc.id] = newModRef.id;

        final modData = modDoc.data() as Map<String, dynamic>;
        modData['id'] = newModRef.id;
        modData['studyProgramId'] = newProgramId;
        modData['userId'] = targetTeacher.id;
        modData['assignedClassIds'] = selectedClassIds;
        modData['createdAt'] = now;
        modData['updatedAt'] = now;

        batch.set(newModRef, modData);
      }

      // 4. Ambil dan Duplikasi Learning Units
      final unitSnapshot = await dbRefs.learningUnitRef.where('studyProgramId', isEqualTo: sourceProgram.id).get();
      Map<String, String> unitIdMap = {};

      for (var unitDoc in unitSnapshot.docs) {
        final newUnitRef = dbRefs.learningUnitRef.doc();
        unitIdMap[unitDoc.id] = newUnitRef.id;

        final unitData = unitDoc.data() as Map<String, dynamic>;
        unitData['id'] = newUnitRef.id;
        unitData['studyProgramId'] = newProgramId;
        unitData['userId'] = targetTeacher.id;
        unitData['assignedClassIds'] = selectedClassIds;
        unitData['createdAt'] = now;
        unitData['updatedAt'] = now;

        if (unitData['moduleId'] != null && unitData['moduleId'] != '') {
          unitData['moduleId'] = moduleIdMap[unitData['moduleId']] ?? '';
        }

        batch.set(newUnitRef, unitData);
      }

      // 5. Ambil dan Duplikasi Activities
      final activitySnapshot = await dbRefs.activityRef.where('studyProgramId', isEqualTo: sourceProgram.id).get();

      for (var actDoc in activitySnapshot.docs) {
        final newActRef = dbRefs.activityRef.doc();
        final actData = actDoc.data() as Map<String, dynamic>;

        final String activityType = actData['type'] ?? '';

        actData['id'] = newActRef.id;
        actData['studyProgramId'] = newProgramId;
        actData['userId'] = targetTeacher.id;
        actData['createdAt'] = now;
        actData['updatedAt'] = now;

        // PERBAIKAN: Reset konfigurasi kelas
        actData['settingsByClass'] = {};
        actData['classSchedules'] = {}; // Reset schedule kuis/tugas
        actData['taskIsGroupTask'] = {}; // Reset group mapping
        actData['taskGroups'] = {}; // Reset anggota grup lama jika ada

        // PERBAIKAN: Kosongkan assignedClassIds khusus untuk Task dan Quiz
        if (activityType == 'task' || activityType == 'quiz') {
          actData['assignedClassIds'] = [];
        } else {
          actData['assignedClassIds'] = selectedClassIds;
        }

        // Mapping hierarki Parent
        if (actData['moduleId'] != null && actData['moduleId'] != '') {
          actData['moduleId'] = moduleIdMap[actData['moduleId']] ?? '';
        }
        if (actData['unitId'] != null && actData['unitId'] != '') {
          actData['unitId'] = unitIdMap[actData['unitId']] ?? '';
        }

        batch.set(newActRef, actData);
      }

      // 6. Eksekusi Batch
      await batch.commit();

      if (!context.mounted) return;
      AppSnackbar.success(context, 'Study Program berhasil dibagikan ke ${targetTeacher.name}');
    } catch (e) {
      debugPrint('Error sharing study program: $e');
      if (!context.mounted) return;
      AppSnackbar.error(context, 'Gagal membagikan Study Program: $e');
    } finally {
      isLoading.value = false;
      await refreshData();
    }
  }

  Future<void> refreshData() async {
    currentPage.value = 1;
    selectedTeacherFilter.value = null;
    selectedSubjectFilter.value = null;
    items.clear();
    displayItems.clear();
    isLoading.value = false;
    await getData();
  }

  void loadMore() {
    if (hasMorePages.value) {
      currentPage.value++;
      updateDisplayItems();
    }
  }
}
