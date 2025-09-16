import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class StudyProgramListController extends GetxController {
  final BuildContext context;
  StudyProgramListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<StudyProgram>([]);
  final displayItems = RxList<StudyProgram>([]);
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
      QuerySnapshot querySnapshot = await dbRefs.studyProgramRef.get();
      items.assignAll(querySnapshot.docs.map<StudyProgram>((doc) => StudyProgram.fromFirestore(doc)).toList());

      // Sort items by name in ascending order
      items.sort((a, b) => a.name.compareTo(b.name));

      totalItems.value = items.length;

      // Update displayed items for client-side pagination
      updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching study programs: $e');
    } finally {
      isLoading.value = false;
      update(); // Trigger GetX rebuild
    }
  }

  // Update displayed items based on search and pagination
  void updateDisplayItems() {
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

    update(); // Trigger GetX rebuild
  }

  // Refresh data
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
}
