import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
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

  /// Menghapus seluruh dokumen dalam suatu koleksi secara bertahap (maks 400 dokumen per WriteBatch)
  Future<void> _deleteCollectionDocsInBatches(
    CollectionReference collectionRef,
  ) async {
    while (true) {
      final snap = await collectionRef.limit(400).get();
      if (snap.docs.isEmpty) break;

      final batch = FirebaseFirestore.instance.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      if (snap.docs.length < 400) break;
    }
  }

  /// Menghapus sesi Custom Attendance SEKALIGUS seluruh subcollection records-nya:
  /// 1. Subcollection `custom_attendances/{id}/records` (untuk tipe Satu Tanggal / Single Date).
  /// 2. Subcollection `custom_attendances/{id}/daily_records/{dd-MM-yyyy}/records`
  ///    (untuk tipe Rentang Tanggal / Date Range maupun Jadwal Rutin / Recurring).
  /// 3. Dokumen tanggal perantara `daily_records/{dateId}` dan dokumen induk `custom_attendances/{id}`
  ///    dihapus bersamaan dalam batch commit terakhir (atomic & efisien).
  Future<void> deleteEvent(String id) async {
    isLoading.value = true;
    try {
      final sessionModel = items.firstWhereOrNull((e) => e.id == id);
      final eventDocRef = dbRefs.customAttendancesRef.doc(id);

      // 1. Hapus semua dokumen di subcollection `records` (Single Date)
      await _deleteCollectionDocsInBatches(
        dbRefs.customAttendanceRecordsRef(sessionId: id),
      );

      // 2. Kumpulkan seluruh dateId yang ada di subcollection `daily_records`
      final Set<String> dateIdsToDelete = {};

      final dailyDatesSnap = await eventDocRef.collection('daily_records').get();
      for (final doc in dailyDatesSnap.docs) {
        dateIdsToDelete.add(doc.id);
      }

      // Jika sesi bertipe Date Range, pastikan semua tanggal dalam rentang juga ikut dibersihkan
      // meskipun dokumen perantara `daily_records/{dateId}` sebelumnya berstatus virtual
      if (sessionModel != null && sessionModel.isDateRange && sessionModel.endDate != null) {
        final start = sessionModel.date.toDate();
        final end = sessionModel.endDate!.toDate();
        final startOnly = DateTime(start.year, start.month, start.day);
        final endOnly = DateTime(end.year, end.month, end.day);
        final int days = endOnly.difference(startOnly).inDays + 1;
        if (days > 0 && days <= 366) {
          final fmt = DateFormat('dd-MM-yyyy');
          for (int i = 0; i < days; i++) {
            dateIdsToDelete.add(fmt.format(startOnly.add(Duration(days: i))));
          }
        }
      }

      // Hapus seluruh subcollection `records` di setiap tanggal pada `daily_records/{dateId}/records`
      for (final dateId in dateIdsToDelete) {
        final dateDocRef = eventDocRef.collection('daily_records').doc(dateId);
        await _deleteCollectionDocsInBatches(dateDocRef.collection('records'));
      }

      // 3. Terakhir, hapus seluruh dokumen tanggal `daily_records/{dateId}` dan dokumen induk `custom_attendances/{id}`
      // dalam batch commit (atomik, cepat, & tanpa round-trip network terpisah per dokumen)
      final List<DocumentReference> parentDocsToDelete = [
        for (final dateId in dateIdsToDelete) eventDocRef.collection('daily_records').doc(dateId),
        eventDocRef,
      ];

      WriteBatch finalBatch = FirebaseFirestore.instance.batch();
      int opCount = 0;
      for (final docRef in parentDocsToDelete) {
        finalBatch.delete(docRef);
        opCount++;
        if (opCount == 400) {
          await finalBatch.commit();
          finalBatch = FirebaseFirestore.instance.batch();
          opCount = 0;
        }
      }
      if (opCount > 0) {
        await finalBatch.commit();
      }

      items.removeWhere((element) => element.id == id);
      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate("event_deleted_successfully"),
        );
      }
    } catch (e) {
      debugPrint('Error deleting event and its records: $e');
      if (context.mounted) {
        AppSnackbar.error(
          context,
          AppHelper.translate("failed_to_delete_event"),
        );
      }
    } finally {
      isLoading.value = false;
    }
  }
}
