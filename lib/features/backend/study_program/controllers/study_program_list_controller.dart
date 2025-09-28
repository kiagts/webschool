import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/study_program.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

class StudyProgramListController extends GetxController {
  final BuildContext context;
  StudyProgramListController({required this.context});

  Rxn<UserModel> user = Get.find<UserController>().userData;
  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<StudyProgram>([]);
  final displayItems = RxList<StudyProgram>([]);
  final authors = RxList<UserModel>([]); // Store user data
  final subjects = RxList<SubjectModel>([]); // Store subject data
  final isLoading = RxBool(false);
  final totalItems = RxInt(0);
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  int pageSize = 20;
  final searchQuery = ''.obs; // Reactive variable for search query

  @override
  void onInit() {
    super.onInit();
    getData();
  }

  // Fetch all study programs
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

      items.assignAll(querySnapshot.docs.map<StudyProgram>((doc) => StudyProgram.fromFirestore(doc)).toList());

      // Sort items by name in ascending order
      items.sort((a, b) => a.name.compareTo(b.name));

      totalItems.value = items.length;

      // Update displayed items and fetch users and subjects for the initial page
      await updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching study programs: $e');
    } finally {
      isLoading.value = false;
      update(); // Trigger GetX rebuild
    }
  }

  // Update displayed items based on search and pagination
  Future<void> updateDisplayItems() async {
    List<StudyProgram> filteredItems = items;
    if (searchQuery.value.trim().isNotEmpty) {
      final query = searchQuery.value.trim().toLowerCase();
      filteredItems = items.where((item) {
        final name = item.name.toLowerCase();
        final academicYear = item.academicYear.toLowerCase();
        return name.contains(query) || academicYear.contains(query);
      }).toList();
    }

    // Apply client-side pagination
    final startIndex = (currentPage.value - 1) * pageSize;
    final endIndex = startIndex + pageSize;
    displayItems.assignAll(filteredItems.take(endIndex).skip(startIndex).toList());
    hasMorePages.value = endIndex < filteredItems.length;

    // Fetch users and subjects for the current page
    await fetchUsersForDisplayItems();
    await fetchSubjectsForDisplayItems();

    update(); // Trigger GetX rebuild
  }

  // Fetch users for the currently displayed study programs
  Future<void> fetchUsersForDisplayItems() async {
    // Get existing author IDs
    final existingAuthorIds = authors.map((author) => author.id).toSet();
    // Only fetch userIds that are not already in authors
    final userIds = displayItems.map((program) => program.userId).toSet().where((id) => !existingAuthorIds.contains(id)).toList();
    if (userIds.isNotEmpty) {
      final newUsers = await UserService.getUserByListId(userIds);
      authors.addAll(newUsers); // Add new users to the authors list
    }
  }

  // Fetch subjects for the currently displayed study programs
  Future<void> fetchSubjectsForDisplayItems() async {
    // Get existing subject IDs
    final existingSubjectIds = subjects.map((subject) => subject.id).toSet();
    // Only fetch subjectIds that are not already in subjects
    final subjectIds = displayItems.map((program) => program.subjectId).toSet().where((id) => !existingSubjectIds.contains(id)).toList();
    if (subjectIds.isNotEmpty) {
      final newSubjects = await AcademyService.getSubjectByListId(subjectIds);
      subjects.addAll(newSubjects); // Add new subjects to the subjects list
    }
  }

  // Refresh data
  Future<void> refreshData() async {
    currentPage.value = 1;
    items.clear();
    displayItems.clear();
    authors.clear(); // Clear authors list on refresh
    subjects.clear(); // Clear subjects list on refresh
    await getData();
  }

  // Load more items for infinite pagination
  void loadMore() {
    if (hasMorePages.value) {
      currentPage.value++;
      updateDisplayItems();
    }
  }
}
