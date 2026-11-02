import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../models/institution_attendance/custom_attendance_session_model.dart';
import '../../../../utils/services/academy_service.dart';

class CustomAttendanceController extends GetxController {
  final BuildContext context;
  CustomAttendanceController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<CustomAttendanceSessionModel>([]);

  final firstLoading = true.obs;
  final isLoading = false.obs;
  final searchText = TextEditingController();

  // Filter Kategori ('all', 'prayer', 'routine', 'extracurricular', 'event') & Pencarian
  final selectedCategoryFilter = 'all'.obs;
  final searchQuery = ''.obs;

  // Map untuk menyimpan ID Kelas -> Nama Kelas
  final classMap = <String, String>{}.obs;

  @override
  void onInit() {
    super.onInit();
    searchText.addListener(() {
      searchQuery.value = searchText.text.trim();
    });
    fetchClasses();
    fetchEvents();
  }

  @override
  void onClose() {
    searchText.dispose();
    super.onClose();
  }

  /// Daftar kegiatan yang sudah difilter berdasarkan kategori & kata kunci pencarian
  List<CustomAttendanceSessionModel> get filteredItems {
    final cat = selectedCategoryFilter.value;
    final q = searchQuery.value.toLowerCase().trim();

    final list = items.where((item) {
      if (cat != 'all' && item.category != cat) {
        return false;
      }
      if (q.isNotEmpty) {
        final matchTitle = item.title.toLowerCase().contains(q);
        final matchDesc = item.description.toLowerCase().contains(q);
        if (!matchTitle && !matchDesc) return false;
      }
      return true;
    }).toList();

    // Urutkan kegiatan rutin aktif terlebih dahulu, lalu berdasarkan tanggal terbaru
    list.sort((a, b) {
      if (a.isClosed != b.isClosed) {
        return a.isClosed ? 1 : -1;
      }
      if (a.isRecurring != b.isRecurring) {
        return a.isRecurring ? -1 : 1;
      }
      return b.date.compareTo(a.date);
    });

    return list;
  }

  // --- MENGAMBIL DATA KELAS ---
  Future<void> fetchClasses() async {
    try {
      final classes = await AcademyService.getClassroom();
      for (var cls in classes) {
        classMap[cls.id ?? ''] = cls.name ?? '-';
      }
    } catch (e) {
      debugPrint('Error fetching classes: $e');
    }
  }

  Future<void> fetchEvents() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.customAttendancesRef.orderBy(
        'date',
        descending: true,
      );
      final snapshot = await query.get();
      items.value = snapshot.docs.map((doc) => CustomAttendanceSessionModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Error fetching events: $e');
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate("failed_to_load_event_list"),
        );
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  Future<void> deleteEvent(String id) async {
    try {
      await dbRefs.customAttendancesRef.doc(id).delete();
      items.removeWhere((element) => element.id == id);
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate("event_deleted_successfully"),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate("failed_to_delete_event"),
        );
      }
    }
  }
}
