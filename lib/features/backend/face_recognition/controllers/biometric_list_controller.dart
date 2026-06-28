import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/user/user_face_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class BiometricListController extends GetxController {
  final BuildContext context;
  BiometricListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final settingCtrl = Get.find<InstitutionSettingController>();
  final items = RxList<UserFaceModel>([]);

  // --- Filter State ---
  final filterRole = 'all'.obs;
  final filterStatus = 'pending'.obs;
  final filterYear = ''.obs;

  // --- State Statistik ---
  final totalFaces = 0.obs;
  final totalPending = 0.obs;
  final totalConfirmed = 0.obs;
  final totalRejected = 0.obs;

  // Pagination Database-Level
  DocumentSnapshot? _lastDocument;
  int pageSize = 20;
  final currentPage = 1.obs;
  final hasMorePages = false.obs;
  final firstLoading = true.obs;
  final isLoading = false.obs;

  final searchText = TextEditingController();
  final selectedFaces = <String>[].obs;
  final isBulkActionLoading = false.obs;
  final maxSelection = 20;

  // 🔹 Daftar Tahun Ajaran Dinamis
  final availableYears = <String>[].obs;

  @override
  void onInit() {
    super.onInit();

    _generateRunningYears();

    // Set default running_year dari setting institusi aktif, fallback ke 'all' jika kosong
    final currentYear = settingCtrl.schoolSetting.value?.runningYear ?? '';
    filterYear.value = currentYear.isNotEmpty ? currentYear : 'all';

    fetchStatistics();
    getData();
  }

  // 🔹 Membuat daftar tahun secara dinamis (-4 sampai +4 dari tahun ini)
  void _generateRunningYears() {
    availableYears.add('all'); // Selalu ada opsi 'all'

    final currentYear = DateTime.now().year;

    for (int i = -4; i <= 4; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      availableYears.add('$startYear-$endYear');
    }

    // Pastikan tahun yang ada di database institusi juga masuk ke dalam list
    final dbYear = settingCtrl.schoolSetting.value?.runningYear ?? '';
    if (dbYear.isNotEmpty && !availableYears.contains(dbYear)) {
      availableYears.insert(1, dbYear);
    }
  }

  // --- FETCH STATISTIK ---
  Future<void> fetchStatistics() async {
    try {
      await dbRefs.waitForInitialization();
      Query baseQuery = dbRefs.userFacesRef;

      // Filter tahun ajaran jika bukan 'all'
      if (filterYear.value != 'all' && filterYear.value.isNotEmpty) {
        baseQuery = baseQuery.where('running_year', isEqualTo: filterYear.value);
      }

      final totalSnap = await baseQuery.count().get();
      final pendingSnap = await baseQuery.where('status', isEqualTo: FaceStatus.pending.name).count().get();
      final confirmedSnap = await baseQuery.where('status', isEqualTo: FaceStatus.confirmed.name).count().get();
      final rejectedSnap = await baseQuery.where('status', isEqualTo: FaceStatus.rejected.name).count().get();

      totalFaces.value = totalSnap.count ?? 0;
      totalPending.value = pendingSnap.count ?? 0;
      totalConfirmed.value = confirmedSnap.count ?? 0;
      totalRejected.value = rejectedSnap.count ?? 0;
    } catch (e) {
      debugPrint('Error fetching biometric stats: $e');
    }
  }

  void updateFilter({String? role, String? status, String? year}) {
    bool isChanged = false;
    if (role != null && filterRole.value != role) {
      filterRole.value = role;
      isChanged = true;
    }
    if (status != null && filterStatus.value != status) {
      filterStatus.value = status;
      isChanged = true;
    }
    if (year != null && filterYear.value != year) {
      filterYear.value = year;
      isChanged = true;
    }
    if (isChanged) refreshData();
  }

  // --- FETCH DATA LIST ---
  Future<void> getData({bool isLoadMore = false}) async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      await dbRefs.waitForInitialization();

      if (!isLoadMore) {
        items.clear();
        _lastDocument = null;
        currentPage.value = 1;
      }

      Query query = dbRefs.userFacesRef;

      if (filterYear.value != 'all' && filterYear.value.isNotEmpty) {
        query = query.where('running_year', isEqualTo: filterYear.value);
      }
      if (filterRole.value != 'all') {
        query = query.where('role', isEqualTo: filterRole.value);
      }
      if (filterStatus.value != 'all') {
        query = query.where('status', isEqualTo: filterStatus.value);
      }

      if (searchText.text.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchText.text.toLowerCase().trim());
      } else {
        query = query.orderBy('registered_at', descending: true);
      }

      query = query.limit(pageSize);
      if (isLoadMore && _lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }

      QuerySnapshot querySnapshot = await query.get();

      if (querySnapshot.docs.isNotEmpty) {
        _lastDocument = querySnapshot.docs.last;
        hasMorePages.value = querySnapshot.docs.length == pageSize;

        List<UserFaceModel> tmpData = querySnapshot.docs.map((doc) => UserFaceModel.fromFirestore(doc)).toList();
        items.addAll(tmpData);
      } else {
        hasMorePages.value = false;
      }
    } catch (e) {
      debugPrint('Error fetching biometric data: $e');
      if (context.mounted) AppSnackbar.error(context, 'Gagal mengambil data biometrik');
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    clearSelection();
    fetchStatistics();
    await getData(isLoadMore: false);
  }

  void loadMore() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      getData(isLoadMore: true);
    }
  }

  // --- SINGLE ACTIONS ---
  Future<void> updateFaceStatus(UserFaceModel face, FaceStatus newStatus) async {
    try {
      await dbRefs.userFacesRef.doc(face.userId).update({
        'status': newStatus.name,
        'updated_at': FieldValue.serverTimestamp(),
      });
      await refreshData();
      if (context.mounted) AppSnackbar.success(context, 'Status wajah berhasil diperbarui');
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal memperbarui status');
    }
  }

  Future<bool> deleteData(UserFaceModel face) async {
    try {
      await dbRefs.userFacesRef.doc(face.userId).delete();
      if ((face.faceImageUrl ?? '').isNotEmpty) {
        try {
          await FirebaseStorage.instance.refFromURL(face.faceImageUrl!).delete();
        } catch (_) {}
      }
      return true;
    } catch (e) {
      debugPrint('Error deleting face: $e');
      if (context.mounted) AppSnackbar.error(context, 'Gagal menghapus data wajah');
      return false;
    }
  }

  // --- BULK ACTIONS ---
  void toggleSelection(String userId) {
    if (selectedFaces.contains(userId)) {
      selectedFaces.remove(userId);
    } else if (selectedFaces.length < maxSelection) {
      selectedFaces.add(userId);
    }
  }

  void clearSelection() => selectedFaces.clear();

  Future<void> bulkUpdateStatus(FaceStatus newStatus) async {
    if (selectedFaces.isEmpty || isBulkActionLoading.value) return;

    isBulkActionLoading.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final uid in selectedFaces) {
        final ref = dbRefs.userFacesRef.doc(uid);
        batch.update(ref, {'status': newStatus.name, 'updated_at': FieldValue.serverTimestamp()});
      }
      await batch.commit();
      if (context.mounted) AppSnackbar.success(context, '${selectedFaces.length} data berhasil di-update');
      await refreshData();
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal update massal: $e');
    } finally {
      isBulkActionLoading.value = false;
    }
  }

  Future<void> bulkDeleteSelected() async {
    if (selectedFaces.isEmpty || isBulkActionLoading.value) return;

    isBulkActionLoading.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final uid in selectedFaces) {
        final ref = dbRefs.userFacesRef.doc(uid);
        batch.delete(ref);
      }
      await batch.commit();
      if (context.mounted) AppSnackbar.success(context, '${selectedFaces.length} data berhasil dihapus');
      await refreshData();
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal menghapus data massal: $e');
    } finally {
      isBulkActionLoading.value = false;
    }
  }

  Future<void> bulkMigrateYear(String targetYear) async {
    if (selectedFaces.isEmpty || isBulkActionLoading.value) return;

    isBulkActionLoading.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final uid in selectedFaces) {
        final ref = dbRefs.userFacesRef.doc(uid);
        batch.update(ref, {
          'running_year': targetYear,
          'updated_at': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
      if (context.mounted) AppSnackbar.success(context, '${selectedFaces.length} wajah berhasil dipindahkan ke $targetYear');
      await refreshData();
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal memigrasi data: $e');
    } finally {
      isBulkActionLoading.value = false;
    }
  }
}
