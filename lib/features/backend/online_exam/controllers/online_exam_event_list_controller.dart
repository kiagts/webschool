import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart'; // Make sure this path exists
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class OnlineExamEventListController extends GetxController {
  final BuildContext context;
  OnlineExamEventListController({required this.context});

  Rxn<UserModel> user = Get.find<UserController>().userData;
  final dbRefs = Get.find<FirestoreReferences>();

  final items = RxList<ExamEventModel>([]);
  final displayItems = RxList<ExamEventModel>([]);

  // States
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true); // <-- Ditambahkan untuk initial loading state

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

  // Fetch all exam events
  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.onlineExamEventRef;

      // Filter by academic year or other logic if needed in the future
      // For now, fetch all sorted by startDate descending (newest first)
      query = query.orderBy('startDate', descending: true);

      QuerySnapshot querySnapshot = await query.get();

      items.assignAll(querySnapshot.docs.map<ExamEventModel>((doc) => ExamEventModel.fromSnapshot(doc)).toList());
      totalItems.value = items.length;

      updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching exam events: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_fetch_exam_events"));
      }
    } finally {
      firstLoading.value = false; // <-- Matikan skeleton/spinner pertama
      isLoading.value = false;
      update();
    }
  }

  // Update displayed items based on search and pagination
  void updateDisplayItems() {
    // Reset pagination jika query pencarian berubah
    if (_lastSearchQuery != searchQuery.value) {
      currentPage.value = 1;
      _lastSearchQuery = searchQuery.value;
    }

    List<ExamEventModel> filteredItems = items;
    if (searchQuery.value.trim().isNotEmpty) {
      final query = searchQuery.value.trim().toLowerCase();
      filteredItems = items.where((item) {
        final title = item.title.toLowerCase();
        final type = item.type.toLowerCase();
        final academicYear = item.academicYear.toLowerCase();
        return title.contains(query) || type.contains(query) || academicYear.contains(query);
      }).toList();
    }

    // Apply client-side pagination
    final int itemsToShow = currentPage.value * pageSize;
    final newDisplayList = filteredItems.take(itemsToShow).toList();

    hasMorePages.value = itemsToShow < filteredItems.length;
    displayItems.assignAll(newDisplayList);

    update();
  }

  // Check for associated exams before deletion
  Future<int> checkAssociatedExams(String eventId) async {
    try {
      // Assuming 'onlineExamRef' contains the individual exams and they have 'examEventId'
      final snapshot = await dbRefs.onlineExamRef
          .where('examEventId', isEqualTo: eventId)
          .limit(1) // We only need to know if ANY exist
          .get();

      return snapshot.size;
    } catch (e) {
      debugPrint('Error checking associated exams: $e');
      return 0;
    }
  }

  // Delete event with validation
  Future<void> deleteEvent(String eventId, BuildContext context) async {
    AppDialog.show(
      context: context,
      title: AppHelper.translate("confirm_deletion"),
      content: AppHelper.translate("confirm_delete_exam_event"),
      confirmText: 'Yes, Delete',
      cancelText: 'Cancel',
      onConfirm: () async {
        try {
          isLoading.value = true;

          // 1. Check if there are exams inside this event
          final associatedCount = await checkAssociatedExams(eventId);

          if (associatedCount > 0) {
            isLoading.value = false;
            if (context.mounted) {
              AppSnackbar.error(context, AppHelper.translate("cannot_delete_event_contains_exams"));
            }
            return;
          }

          // 2. Delete the event
          await dbRefs.onlineExamEventRef.doc(eventId).delete();

          // 3. Refresh
          isLoading.value = false;
          await refreshData();

          if (context.mounted) {
            AppSnackbar.success(context, AppHelper.translate("exam_event_deleted_successfully"));
          }
        } catch (e) {
          isLoading.value = false;
          debugPrint('Error deleting event: $e');
          if (context.mounted) {
            AppSnackbar.error(context, 'Failed to delete event: $e');
          }
        }
      },
    );
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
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
