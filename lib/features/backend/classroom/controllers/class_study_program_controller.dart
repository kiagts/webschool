import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/curriculum/student_study_program_relation.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

class ClassStudyProgramController extends GetxController {
  final BuildContext context;
  final String classroomId;
  ClassStudyProgramController({required this.context, required this.classroomId});

  Rxn<UserModel> user = Get.find<UserController>().userData;
  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<StudyProgram>([]);
  final displayItems = RxList<StudyProgram>([]);
  final authors = RxList<UserModel>([]);
  final subjects = RxList<SubjectModel>([]);
  final isLoading = RxBool(false);
  final isLoadingProgress = RxBool(false);
  final totalItems = RxInt(0);
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  final pageSize = 20;
  final searchQuery = ''.obs;
  final selectedTab = 'all'.obs;
  final RxMap<String, double> studyProgramProgress = <String, double>{}.obs; // studyProgramId -> progress
  late TextEditingController searchTextController;
  Timer? _debounceTimer;

  @override
  void onInit() {
    super.onInit();
    searchTextController = TextEditingController();
    getData();
  }

  void onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    searchQuery.value = text;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      updateDisplayItems();
    });
  }

  @override
  void onClose() {
    _debounceTimer?.cancel();
    searchTextController.dispose();
    super.onClose();
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      // Fetch subjects for the classroom
      List<SubjectModel> classroomSubjects = user.value?.role == 'teacher' ? await AcademyService.getSubjectTAByClass(classId: classroomId, teacherId: user.value?.id ?? 'xxx') : await AcademyService.getSubjectTAByClass(classId: classroomId);
      subjects.assignAll(classroomSubjects);

      Query query = dbRefs.studyProgramRef.where('assignedClassIds', arrayContains: classroomId);

      if (user.value?.role == 'teacher') {
        query = query.where('userId', isEqualTo: user.value?.id ?? 'xxx');
      }

      QuerySnapshot querySnapshot = await query.get();

      items.assignAll(querySnapshot.docs.map<StudyProgram>((doc) => StudyProgram.fromFirestore(doc)).toList());
      items.sort((a, b) => a.name.compareTo(b.name));
      totalItems.value = items.length;

      // Load progress if student
      if (user.value?.role == 'student') {
        await loadStudentProgress();
      }

      await updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching study programs for class: $e');
    } finally {
      isLoading.value = false;
      update();
    }
  }

  Future<void> loadStudentProgress() async {
    if (user.value?.role != 'student') return;

    isLoadingProgress.value = true;
    studyProgramProgress.clear();

    try {
      final studentId = user.value!.id!;
      final programIds = items.map((p) => p.id).toList();
      if (programIds.isEmpty) return;

      // Chunk IDs (Firestore whereIn limit: 10)
      final chunks = <List<String>>[];
      for (var i = 0; i < programIds.length; i += 10) {
        chunks.add(programIds.sublist(i, i + 10 > programIds.length ? programIds.length : i + 10));
      }

      final List<StudentStudyProgramRelation> relations = [];

      for (final chunk in chunks) {
        final snapshot = await dbRefs.studentStudyProgramRelationRef.where('studentId', isEqualTo: studentId).where('classroomId', isEqualTo: classroomId).where('studyProgramId', whereIn: chunk).get();

        relations.addAll(
          snapshot.docs.map((doc) => StudentStudyProgramRelation.fromFirestore(doc)),
        );
      }

      // Count total activities per program
      final Map<String, int> totalActivitiesMap = {};
      for (final program in items) {
        final count = await _countTotalActivities(program.id);
        totalActivitiesMap[program.id] = count;
      }

      // Calculate progress
      for (final rel in relations) {
        final total = totalActivitiesMap[rel.studyProgramId] ?? 1;
        final learned = rel.activityProgress.where((p) => p.isLearned).length;
        final progress = total > 0 ? learned / total : 0.0;
        studyProgramProgress[rel.studyProgramId] = progress;
      }

      // Set 0% for programs with no relation
      for (final program in items) {
        if (!studyProgramProgress.containsKey(program.id)) {
          studyProgramProgress[program.id] = 0.0;
        }
      }
    } catch (e) {
      debugPrint('Error loading student progress: $e');
    } finally {
      isLoadingProgress.value = false;
      update();
    }
  }

  Future<int> _countTotalActivities(String studyProgramId) async {
    try {
      final snapshot = await dbRefs.activityRef.where('studyProgramId', isEqualTo: studyProgramId).where('assignedClassIds', arrayContains: classroomId).get();
      return snapshot.size;
    } catch (e) {
      return 0;
    }
  }

  Future<void> filterList() async {
    await updateDisplayItems();
  }

  Future<void> updateDisplayItems() async {
    List<StudyProgram> filteredItems = items;

    // Apply subject filter
    if (selectedTab.value != 'all') {
      filteredItems = filteredItems.where((item) => item.subjectId == selectedTab.value).toList();
    }

    // Apply search filter
    if (searchQuery.value.trim().isNotEmpty) {
      final query = searchQuery.value.trim().toLowerCase();
      filteredItems = filteredItems.where((item) {
        final name = item.name.toLowerCase();
        final academicYear = item.academicYear.toLowerCase();
        return name.contains(query) || academicYear.contains(query);
      }).toList();
    }

    final startIndex = (currentPage.value - 1) * pageSize;
    final endIndex = startIndex + pageSize;
    displayItems.assignAll(filteredItems.take(endIndex).skip(startIndex).toList());
    hasMorePages.value = endIndex < filteredItems.length;

    await fetchUsersForDisplayItems();
    await fetchSubjectsForDisplayItems();

    update();
  }

  Future<void> fetchUsersForDisplayItems() async {
    final existingAuthorIds = authors.map((author) => author.id).toSet();
    final userIds = displayItems.map((program) => program.userId).toSet().where((id) => !existingAuthorIds.contains(id)).toList();
    if (userIds.isNotEmpty) {
      final newUsers = await UserService.getUserByListId(userIds);
      authors.addAll(newUsers);
    }
  }

  Future<void> fetchSubjectsForDisplayItems() async {
    final existingSubjectIds = subjects.map((subject) => subject.id).toSet();
    final subjectIds = displayItems.map((program) => program.subjectId).toSet().where((id) => !existingSubjectIds.contains(id)).toList();
    if (subjectIds.isNotEmpty) {
      final newSubjects = await AcademyService.getSubjectByListId(subjectIds);
      subjects.addAll(newSubjects);
    }
  }

  Future<void> refreshData() async {
    currentPage.value = 1;
    items.clear();
    displayItems.clear();
    authors.clear();
    subjects.clear();
    studyProgramProgress.clear();
    await getData();
  }

  void loadMore() {
    if (hasMorePages.value) {
      currentPage.value++;
      updateDisplayItems();
    }
  }
}
