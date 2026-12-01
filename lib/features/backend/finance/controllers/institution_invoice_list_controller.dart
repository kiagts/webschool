// controllers/finance/institution_invoice_list_controller.dart
import 'dart:async'; // Required for Timer

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/user/user_model.dart'; //
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart'; //
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class InstitutionInvoiceListController extends GetxController {
  final BuildContext context;
  InstitutionInvoiceListController({required this.context});

  final InstitutionSettingController setting = Get.find();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  // --- Core Data State (All items fetched from Firestore) ---
  final items = <InstitutionInvoiceModel>[].obs; // Holds all fetched invoices

  // --- Display/UI State (Filtered & Paginated) ---
  final displayItems = <InstitutionInvoiceModel>[].obs; // Holds displayed invoices
  final classroomMap = <String, ClassroomModel>{}.obs;
  final studentMap = <String, UserModel>{}.obs; // Added for student details

  // --- Filter State ---
  final runningYears = <String>[].obs;
  final selectedRunningYear = Rxn<String>();
  final selectedClassroom = Rxn<ClassroomModel>();
  final searchQuery = ''.obs; // Reactive variable for search query (updated from screen)

  // --- Pagination & Loading State ---
  final totalInvoices = 0.obs; // Total count after filtering
  final currentPage = 1.obs;
  final hasMorePages = false.obs;
  final firstLoading = true.obs; // Initial global load flag
  final isLoading = false.obs; // Operation loading flag (fetch/process)

  final pageSize = 20;

  // Debounce timer (manual)
  Timer? _searchDebounceTimer;

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    selectedRunningYear.value = setting.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();

    // Initial load: Fetch all data first
    getData();
  }

  @override
  void onClose() {
    _searchDebounceTimer?.cancel();
    super.onClose();
  }

  // --- Helper Methods ---

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -3; i <= 2; i++) {
      final start = currentYear + i;
      runningYears.add('$start-${start + 1}');
    }
    runningYears.sort((a, b) => b.compareTo(a));
  }

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  Future<void> _loadMissingClassrooms(List<String> requiredIds) async {
    final missingIds = requiredIds.toSet().difference(classroomMap.keys.toSet()).toList();
    if (missingIds.isNotEmpty) {
      try {
        final classrooms = await AcademyService.getClassroomByListId(missingIds);
        classroomMap.addAll({for (var c in classrooms) c.id!: c});
      } catch (e) {
        debugPrint('Error loading missing classrooms: $e');
      }
    }
  }

  // Added: Fetch missing students
  Future<void> _loadMissingStudents(List<String> requiredIds) async {
    final missingIds = requiredIds.toSet().difference(studentMap.keys.toSet()).toList();
    if (missingIds.isNotEmpty) {
      try {
        final users = await UserService.getUserByListId(missingIds);
        studentMap.addAll({for (var u in users) u.id!: u});
      } catch (e) {
        debugPrint('Error loading missing students: $e');
      }
    }
  }

  // --- Core Data Fetcher (fetches ALL data from Firestore) ---
  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;
    firstLoading.value = true;

    try {
      // Order by issued_at to ensure consistent in-memory sorting
      Query query = dbRefs.institutionInvoicesRef;

      final snapshot = await query.get();

      final allInvoices = snapshot.docs.map((doc) => InstitutionInvoiceModel.fromFirestore(doc)).toList();

      // Final client-side sort: newest first
      allInvoices.sort((a, b) => b.issuedAt.compareTo(a.issuedAt));

      items.assignAll(allInvoices);
      totalInvoices.value = items.length;
      currentPage.value = 1;

      await updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching all invoices: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
      }
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  // --- Client-Side Filter and Paginator ---
  Future<void> updateDisplayItems() async {
    isLoading.value = true;

    // 1. FILTERING
    List<InstitutionInvoiceModel> filteredItems = List.from(items);
    final currentQuery = searchQuery.value.trim().toLowerCase();

    // Filter by Running Year
    if (selectedRunningYear.value != null) {
      filteredItems = filteredItems.where((item) => item.runningYear == selectedRunningYear.value).toList();
    }

    // Filter by Classroom
    if (selectedClassroom.value != null) {
      final classroomId = selectedClassroom.value!.id;
      if (classroomId != null) {
        filteredItems = filteredItems.where((item) => item.targetClassroomIds.contains(classroomId)).toList();
      }
    }

    // Filter by Search Query (Title/Description)
    if (currentQuery.isNotEmpty) {
      filteredItems = filteredItems.where((item) {
        final title = item.title.toLowerCase();
        final description = item.description.toLowerCase();
        return title.contains(currentQuery) || description.contains(currentQuery);
      }).toList();
    }

    // Update total count after filtering
    totalInvoices.value = filteredItems.length;

    // 2. PAGINATION
    final startIndex = (currentPage.value - 1) * pageSize;
    final endIndex = startIndex + pageSize;

    // Get the paginated subset
    final paginatedItems = filteredItems.take(endIndex).skip(startIndex).toList();

    // Update state
    displayItems.assignAll(paginatedItems);
    hasMorePages.value = endIndex < filteredItems.length;

    // 3. Load Dependencies (Classrooms AND Students)
    final displayedClassroomIds = paginatedItems.expand((i) => i.targetClassroomIds).toSet().toList();

    final displayedStudentIds = paginatedItems.where((i) => i.targetType == InvoiceTargetType.byStudent).expand((i) => i.targetStudentIds).toSet().toList();

    // Fetch both in parallel
    await Future.wait([
      _loadMissingClassrooms(displayedClassroomIds),
      _loadMissingStudents(displayedStudentIds),
    ]);

    isLoading.value = false;
    update(); // Force GetX update
  }

  // --- Public Filter Methods (Called from Screen) ---

  // Manual search with debounce logic
  void onSearchChanged(String query) {
    searchQuery.value = query; // Update the reactive query

    _searchDebounceTimer?.cancel(); // Cancel previous timer
    _searchDebounceTimer = Timer(const Duration(milliseconds: 600), () {
      currentPage.value = 1; // Reset page on new search
      updateDisplayItems(); // Trigger filter/pagination
    });
  }

  void onRunningYearChanged(String? year) {
    searchQuery.value = '';
    _searchDebounceTimer?.cancel();
    currentPage.value = 1;
    selectedRunningYear.value = year;
    updateDisplayItems();
  }

  void onClassroomChanged(ClassroomModel? classroom) {
    searchQuery.value = '';
    _searchDebounceTimer?.cancel();
    currentPage.value = 1;
    selectedClassroom.value = classroom;
    updateDisplayItems();
  }

  // Full refresh and data re-fetch
  Future<void> refreshData() async {
    currentPage.value = 1;
    searchQuery.value = '';
    selectedClassroom.value = null;
    items.clear();
    displayItems.clear();
    classroomMap.clear();
    studentMap.clear(); // Clear student cache
    await getData();
  }

  // --- DELETE INVOICE METHOD ---
  Future<bool> deleteInvoice({required InstitutionInvoiceModel data}) async {
    try {
      await dbRefs.institutionInvoicesRef.doc(data.id).delete();
      return true;
    } catch (e) {
      debugPrint('Error deleting invoice: $e');
      return false;
    }
  }

  // --- Pagination Controls ---

  void nextPage() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      updateDisplayItems();
    }
  }

  void previousPage() {
    if (currentPage.value > 1 && !isLoading.value) {
      currentPage.value--;
      updateDisplayItems();
    }
  }
}
