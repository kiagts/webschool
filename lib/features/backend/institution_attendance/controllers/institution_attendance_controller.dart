import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../models/institution_attendance/daily_attendance_model.dart';

class InstitutionAttendanceController extends GetxController {
  final RxString filter;
  final BuildContext context;

  InstitutionAttendanceController({required String initialFilter, required this.context}) : filter = initialFilter.obs;

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<DailyAttendanceModel>([]);

  // Statistics
  final totalDays = 0.obs;
  final totalOpenDays = 0.obs;
  final totalClosedDays = 0.obs;

  // Pagination
  DocumentSnapshot? _lastDocument;
  int pageSize = 20;
  final currentPage = 1.obs;
  final hasMorePages = false.obs;
  final firstLoading = true.obs;
  final isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    fetchStatistics();
    getData();
  }

  Future<void> fetchStatistics() async {
    try {
      // Using aggregate queries for fast counting
      final totalSnap = await dbRefs.dailyAttendanceRef.count().get();
      final openSnap = await dbRefs.dailyAttendanceRef.where('is_closed', isEqualTo: false).count().get();
      final closedSnap = await dbRefs.dailyAttendanceRef.where('is_closed', isEqualTo: true).count().get();

      totalDays.value = totalSnap.count ?? 0;
      totalOpenDays.value = openSnap.count ?? 0;
      totalClosedDays.value = closedSnap.count ?? 0;
    } catch (e) {
      debugPrint('Error fetching attendance stats: $e');
    }
  }

  void updateFilter(String newFilter) {
    if (filter.value != newFilter) {
      filter.value = newFilter;
      refreshData();
    }
  }

  Future<void> getData({bool isLoadMore = false}) async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      if (!isLoadMore) {
        items.clear();
        _lastDocument = null;
        currentPage.value = 1;
      }

      Query query = dbRefs.dailyAttendanceRef;

      // Filter by open/closed status
      if (filter.value == 'open') {
        query = query.where('is_closed', isEqualTo: false);
      } else if (filter.value == 'closed') {
        query = query.where('is_closed', isEqualTo: true);
      }

      // Order by date descending (newest first)
      query = query.orderBy('date', descending: true).limit(pageSize);

      if (isLoadMore && _lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }

      QuerySnapshot querySnapshot = await query.get();

      if (querySnapshot.docs.isNotEmpty) {
        _lastDocument = querySnapshot.docs.last;
        hasMorePages.value = querySnapshot.docs.length == pageSize;

        List<DailyAttendanceModel> tmpData = querySnapshot.docs.map((doc) => DailyAttendanceModel.fromFirestore(doc)).toList();

        items.addAll(tmpData);
      } else {
        hasMorePages.value = false;
      }
    } catch (e) {
      debugPrint('Error fetching daily attendance data: $e');
      if (context.mounted) {
        AppSnackbar.error(context, 'Error fetching attendance records.');
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    fetchStatistics();
    await getData(isLoadMore: false);
  }

  void loadMore() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      getData(isLoadMore: true);
    }
  }

  Future<void> toggleDayStatus(DailyAttendanceModel day) async {
    try {
      final newStatus = !day.isClosed;
      await dbRefs.dailyAttendanceRef.doc(day.id).update({
        'is_closed': newStatus,
        'updated_at': FieldValue.serverTimestamp(),
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Attendance for ${day.id} is now ${newStatus ? "Closed" : "Open"}.');
      }

      // Update local item list to reflect changes immediately
      final index = items.indexWhere((element) => element.id == day.id);
      if (index != -1) {
        items[index] = DailyAttendanceModel(
          id: day.id,
          date: day.date,
          totalExpected: day.totalExpected,
          presentCount: day.presentCount,
          lateCount: day.lateCount,
          isClosed: newStatus,
          createdAt: day.createdAt,
          updatedAt: Timestamp.now(),
        );
      }
      fetchStatistics();
    } catch (e) {
      debugPrint('Error toggling day status: $e');
      if (context.mounted) {
        AppSnackbar.error(context, 'Failed to update status.');
      }
    }
  }
}
