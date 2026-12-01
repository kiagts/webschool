import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class UserListController extends GetxController {
  final RxString filter;
  final BuildContext context;
  UserListController({required String initialFilter, required this.context}) : filter = initialFilter.obs;

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<UserModel>([]);

  // --- State Statistik (Ditambahkan totalPrincipals & totalStaff) ---
  final totalPrincipals = 0.obs; // 🔹 Tambahan untuk Kepala Sekolah (Principal)
  final totalTeachers = 0.obs;
  final totalStudents = 0.obs;
  final totalParents = 0.obs;
  final totalStaff = 0.obs; // 🔹 Tambahan untuk staf (TU, dll)

  // Pagination Database-Level
  DocumentSnapshot? _lastDocument; // Menyimpan dokumen terakhir untuk titik mulai halaman berikutnya
  int pageSize = 20;
  final currentPage = 1.obs;
  final hasMorePages = false.obs;
  final firstLoading = true.obs;
  final isLoading = false.obs;

  final searchText = TextEditingController();
  final selectedUsers = <String>[].obs;
  final isBulkDeleting = false.obs;
  final maxSelection = 20;

  @override
  void onInit() {
    super.onInit();
    fetchStatistics();
    getData();
  }

  // --- MENGAMBIL STATISTIK DENGAN AGGREGATE QUERY PARALEL (SANGAT MURAH & CEPAT) ---
  Future<void> fetchStatistics() async {
    try {
      final schoolId = dbRefs.schoolId.value;

      final results = await Future.wait([
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'principal').count().get(),
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'teacher').count().get(),
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'student').count().get(),
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'parent').count().get(),
        dbRefs.userRef.where('schoolId', isEqualTo: schoolId).where('role', isEqualTo: 'staff').count().get(),
      ]);

      totalPrincipals.value = results[0].count ?? 0;
      totalTeachers.value = results[1].count ?? 0;
      totalStudents.value = results[2].count ?? 0;
      totalParents.value = results[3].count ?? 0;
      totalStaff.value = results[4].count ?? 0;
    } catch (e) {
      debugPrint('Error fetching stats: $e');
    }
  }

  void updateFilter(String newFilter) {
    if (filter.value != newFilter) {
      filter.value = newFilter;
      refreshData();
    }
  }

  // --- SERVER-SIDE INFINITE PAGINATION ---
  Future<void> getData({bool isLoadMore = false}) async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      // Jika ini refresh atau pencarian baru, bersihkan data lama
      if (!isLoadMore) {
        items.clear();
        _lastDocument = null;
        currentPage.value = 1;
      }

      Query query = dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value);

      if (filter.value != 'all') {
        query = query.where('role', isEqualTo: filter.value);
      }

      if (searchText.text.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchText.text.toLowerCase().trim());
      } else {
        // Hanya di-order jika tidak sedang arrayContains untuk mencegah isu Composite Index Firestore
        query = query.orderBy('name');
      }

      query = query.limit(pageSize);

      // Mulai dari dokumen terakhir jika ini adalah Load More
      if (isLoadMore && _lastDocument != null) {
        // [WORKAROUND WASM] Ambil snapshot dokumen baru agar referensi JS Interop tidak terputus
        final freshLastDoc = await dbRefs.userRef.doc(_lastDocument!.id).get();
        query = query.startAfterDocument(freshLastDoc);
      }

      QuerySnapshot querySnapshot = await query.get();

      if (querySnapshot.docs.isNotEmpty) {
        _lastDocument = querySnapshot.docs.last; // Simpan cursor terakhir
        hasMorePages.value = querySnapshot.docs.length == pageSize;

        List<UserModel> tmpData = [];
        for (var document in querySnapshot.docs) {
          UserModel data = UserModel.fromFirestore(document);
          // Jangan tampilkan Super Admin sistem
          if (data.role != 'admin') {
            tmpData.add(data);
          }
        }

        // APPEND DATA, BUKAN REPLACE
        items.addAll(tmpData);
      } else {
        hasMorePages.value = false;
      }
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) {
        AppSnackbar.error(context, '${AppHelper.translate('error_fetching_data').toSentenceCase()}: $e');
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    clearSelection();
    fetchStatistics(); // Update statistik saat direfresh
    await getData(isLoadMore: false);
  }

  void loadMore() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      getData(isLoadMore: true);
    }
  }

  Future<bool> deleteData({required UserModel data, required BuildContext context}) async {
    try {
      QuerySnapshot admissionSnapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: data.id).get();

      if (admissionSnapshot.size > 0) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('student_has_active_admission').toSentenceCase());
        }
        return false;
      }

      await dbRefs.userRef.doc(data.id).delete();
      if ((data.image ?? '') != '') {
        await FirebaseStorage.instance.refFromURL(data.image!).delete();
      }

      // Kurangi statistik secara lokal agar UI cepat update
      if (data.role == 'principal') totalPrincipals.value--;
      if (data.role == 'teacher') totalTeachers.value--;
      if (data.role == 'student') totalStudents.value--;
      if (data.role == 'parent') totalParents.value--;
      if (data.role == 'staff') totalStaff.value--;

      return true;
    } catch (e) {
      debugPrint('Error deleting user: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_user').toSentenceCase());
      }
      return false;
    }
  }

  void toggleSelection(String userId) {
    if (selectedUsers.contains(userId)) {
      selectedUsers.remove(userId);
    } else if (selectedUsers.length < maxSelection) {
      selectedUsers.add(userId);
    }
  }

  void clearSelection() => selectedUsers.clear();

  Future<void> bulkDeleteSelected(BuildContext ctx) async {
    if (selectedUsers.isEmpty || isBulkDeleting.value) return;

    isBulkDeleting.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();

      for (final uid in selectedUsers) {
        final admissionSnap = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: uid).limit(1).get();
        if (admissionSnap.docs.isNotEmpty) {
          if (ctx.mounted) {
            AppSnackbar.error(ctx, AppHelper.translate('bulk_delete_admission_error').toSentenceCase());
          }
          isBulkDeleting.value = false;
          return;
        }
      }

      for (final uid in selectedUsers) {
        final userRef = dbRefs.userRef.doc(uid);
        final userSnap = await userRef.get();
        if (userSnap.exists) {
          final user = UserModel.fromFirestore(userSnap);
          batch.delete(userRef);
          if ((user.image ?? '').isNotEmpty) {
            try {
              await FirebaseStorage.instance.refFromURL(user.image!).delete();
            } catch (_) {}
          }
        }
      }

      await batch.commit();

      if (ctx.mounted) {
        AppSnackbar.success(ctx, AppHelper.translate('bulk_delete_success', args: [selectedUsers.length.toString()]).toSentenceCase());
      }

      await refreshData();
    } catch (e) {
      debugPrint('Bulk delete error: $e');
      if (ctx.mounted) {
        AppSnackbar.error(ctx, '$e');
      }
    } finally {
      isBulkDeleting.value = false;
    }
  }
}
