import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/user/user_face_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../views/face_registration_view.dart';

// DTO Wrapper
class UserBiometricItem {
  final String userId;
  final String name;
  final String role;
  final String? classId;
  final String? className;
  final String? imageUrl;
  final UserFaceModel? faceData;

  UserBiometricItem({
    required this.userId,
    required this.name,
    required this.role,
    this.classId,
    this.className,
    this.imageUrl,
    this.faceData,
  });

  String get currentStatus => faceData != null ? faceData!.status.name : 'unregistered';
}

class BiometricListController extends GetxController {
  final BuildContext context;
  BiometricListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final settingCtrl = Get.find<InstitutionSettingController>();

  // Data State
  final _allItems = <UserBiometricItem>[]; // Master data (Semua User + Face)
  final items = RxList<UserBiometricItem>([]); // Data yang dirender (Setelah di-filter)

  // Filter State
  final filterRole = 'student'.obs;
  final filterStatus = 'all'.obs;
  final filterYear = ''.obs;
  final selectedClassroom = Rxn<ClassroomModel>();

  // Stats State
  final totalFaces = 0.obs;
  final totalPending = 0.obs;
  final totalConfirmed = 0.obs;
  final totalRejected = 0.obs;

  // UI State
  final firstLoading = true.obs;
  final isLoading = false.obs;
  final isBulkActionLoading = false.obs;

  final searchText = TextEditingController();
  final selectedFaces = <String>[].obs;
  final availableYears = <String>[].obs;

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    final currentYear = settingCtrl.schoolSetting.value?.runningYear ?? '';
    filterYear.value = currentYear.isNotEmpty ? currentYear : 'all';

    getData();
  }

  void _generateRunningYears() {
    availableYears.add('all');
    final currentYear = DateTime.now().year;
    for (int i = -4; i <= 4; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      availableYears.add('$startYear-$endYear');
    }
    final dbYear = settingCtrl.schoolSetting.value?.runningYear ?? '';
    if (dbYear.isNotEmpty && !availableYears.contains(dbYear)) {
      availableYears.insert(1, dbYear);
    }
  }

  // --- FETCH ALL DATA (SEKALI TARIK) ---
  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;
    if (_allItems.isEmpty) firstLoading.value = true;

    try {
      await dbRefs.waitForInitialization();
      final currentSchoolYear = settingCtrl.schoolSetting.value?.runningYear ?? '';

      // 1. Fetch All Active Students in Current Year
      final studentFuture = dbRefs.studentAdmissionRef.where('running_year', isEqualTo: currentSchoolYear).where('admission_status', isEqualTo: 'active').get();

      // 2. Fetch All Non-Student Users (Tarik semua user, kita filter lokal agar bebas index)
      final userFuture = dbRefs.userRef.where('role', whereIn: ['teacher', 'staff']).get();

      // 3. Fetch All Face Models
      Query faceQuery = dbRefs.userFacesRef;
      if (filterYear.value != 'all' && filterYear.value.isNotEmpty) {
        faceQuery = faceQuery.where('running_year', isEqualTo: filterYear.value);
      }
      final faceFuture = faceQuery.get();

      // Run Queries Secara Paralel (Lebih cepat)
      final results = await Future.wait([studentFuture, userFuture, faceFuture]);
      final studentSnap = results[0];
      final userSnap = results[1];
      final faceSnap = results[2];

      // Build Face Map untuk matching cepat O(1)
      Map<String, UserFaceModel> faceMap = {};
      for (var doc in faceSnap.docs) {
        faceMap[doc.id] = UserFaceModel.fromFirestore(doc);
      }

      _allItems.clear();

      // Mapping Student ke DTO
      for (var doc in studentSnap.docs) {
        var adm = StudentAdmissionModel.fromFirestore(doc);
        if (adm.userId != null) {
          _allItems.add(
            UserBiometricItem(
              userId: adm.userId!,
              name: adm.name ?? AppHelper.translate("unknown_name_fallback"),
              role: 'student',
              classId: adm.classroomId,
              className: adm.className,
              imageUrl: adm.studentImage,
              faceData: faceMap[adm.userId!],
            ),
          );
        }
      }

      // Mapping Staff/Teacher ke DTO
      for (var doc in userSnap.docs) {
        var usr = UserModel.fromFirestore(doc);
        // Lewati jika role adalah student (sudah dihandle) atau parent
        if (usr.id != null && usr.role != 'student' && usr.role != 'parent' && usr.role != null) {
          _allItems.add(
            UserBiometricItem(
              userId: usr.id!,
              name: usr.name ?? AppHelper.translate("unknown_name_fallback"),
              role: usr.role!,
              imageUrl: usr.image,
              faceData: faceMap[usr.id!],
            ),
          );
        }
      }

      // Hitung statistik secara lokal
      _calculateLocalStatistics();

      // Terapkan filter untuk merender list
      applyFilters();
    } catch (e) {
      debugPrint('Error fetching biometric data: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_fetch_biometric_data"));
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  // --- CLIENT-SIDE FILTERING (SANGAT CEPAT) ---
  void applyFilters() {
    List<UserBiometricItem> filtered = _allItems.toList();

    // 1. Filter Role
    if (filterRole.value != 'all') {
      filtered = filtered.where((e) => e.role == filterRole.value).toList();
    }

    // 2. Filter Class (Hanya untuk Student)
    if (filterRole.value == 'student' && selectedClassroom.value != null) {
      filtered = filtered.where((e) => e.classId == selectedClassroom.value!.id).toList();
    }

    // 3. Filter Status Wajah
    if (filterStatus.value != 'all') {
      filtered = filtered.where((e) => e.currentStatus == filterStatus.value).toList();
    }

    // 4. Search Text (Bisa mencari penggalan kata tanpa index search Firestore)
    final query = searchText.text.trim().toLowerCase();
    if (query.isNotEmpty) {
      filtered = filtered.where((e) => e.name.toLowerCase().contains(query)).toList();
    }

    // 5. Sort berdasarkan nama (A-Z)
    filtered.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    items.assignAll(filtered);
    clearSelection();
  }

  void updateFilter({String? role, String? status, String? year, ClassroomModel? classroom, bool clearClass = false}) {
    bool needDbRefetch = false;

    if (year != null && filterYear.value != year) {
      filterYear.value = year;
      needDbRefetch = true; // Hanya perubahan tahun yang butuh panggil database ulang
    }

    if (role != null) {
      filterRole.value = role;
      if (role != 'student') selectedClassroom.value = null;
    }
    if (status != null) filterStatus.value = status;
    if (classroom != null) selectedClassroom.value = classroom;
    if (clearClass) selectedClassroom.value = null;

    if (needDbRefetch) {
      getData();
    } else {
      applyFilters(); // Instant render tanpa database
    }
  }

  void _calculateLocalStatistics() {
    int total = 0, pending = 0, confirmed = 0, rejected = 0;

    for (var item in _allItems) {
      if (item.faceData != null) {
        total++;
        if (item.faceData!.status == FaceStatus.pending)
          pending++;
        else if (item.faceData!.status == FaceStatus.confirmed)
          confirmed++;
        else if (item.faceData!.status == FaceStatus.rejected)
          rejected++;
      }
    }

    totalFaces.value = total;
    totalPending.value = pending;
    totalConfirmed.value = confirmed;
    totalRejected.value = rejected;
  }

  Future<void> refreshData() async {
    await getData();
  }

  // --- ACTIONS ---
  Future<void> updateFaceStatus(UserBiometricItem item, FaceStatus newStatus) async {
    if (item.faceData == null) return;
    try {
      await dbRefs.userFacesRef.doc(item.userId).update({
        'status': newStatus.name,
        'updated_at': FieldValue.serverTimestamp(),
      });
      if (context.mounted) AppSnackbar.success(context, AppHelper.translate("face_status_updated_successfully"));
      await refreshData();
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_update_status"));
    }
  }

  Future<bool> deleteData(UserBiometricItem item) async {
    if (item.faceData == null) return false;
    try {
      await dbRefs.userFacesRef.doc(item.userId).delete();
      if ((item.faceData!.faceImageUrl ?? '').isNotEmpty) {
        try {
          await FirebaseStorage.instance.refFromURL(item.faceData!.faceImageUrl!).delete();
        } catch (_) {}
      }
      return true;
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_delete_face_data"));
      return false;
    }
  }

  void toggleSelection(String userId) {
    if (selectedFaces.contains(userId)) {
      selectedFaces.remove(userId);
    } else {
      selectedFaces.add(userId);
    }
  }

  void clearSelection() => selectedFaces.clear();

  Future<void> bulkUpdateStatus(FaceStatus newStatus) async {
    if (selectedFaces.isEmpty || isBulkActionLoading.value) return;

    isBulkActionLoading.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      int updateCount = 0; // Menghitung data yang valid untuk di-update

      for (final uid in selectedFaces) {
        // Cari item dari list lokal
        final item = _allItems.firstWhereOrNull((e) => e.userId == uid);

        // Hanya update jika faceData ada DAN statusnya belum sama dengan newStatus
        if (item != null && item.faceData != null && item.currentStatus != newStatus.name) {
          final ref = dbRefs.userFacesRef.doc(uid);
          batch.update(ref, {'status': newStatus.name, 'updated_at': FieldValue.serverTimestamp()});
          updateCount++;
        }
      }

      if (updateCount > 0) {
        await batch.commit();
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate("data_approved_count", args: [updateCount.toString()]));
        await refreshData();
      } else {
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate("no_data_needs_approval"));
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_bulk_update", args: [e.toString()]));
    } finally {
      isBulkActionLoading.value = false;
      clearSelection(); // Otomatis hilangkan centang setelah proses
    }
  }

  Future<void> registerFaceForAdmin(UserBiometricItem item, BuildContext context) async {
    // Arahkan ke FaceRegistrationView dengan mode Admin = true
    final result = await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (context) => const FaceRegistrationView(isAdmin: true),
      ),
    );

    if (result != null && result is Map && result['success'] == true) {
      // Tampilkan Loading Transparan
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const Center(child: LoadingAnimationWidget()),
      );

      try {
        List<double> embedding = result['embedding'];
        Uint8List imageBytes = result['imageBytes'];

        String userId = item.userId;
        String schoolId = settingCtrl.schoolSetting.value?.id ?? 'unknown';
        String role = item.role;

        // 1. Upload Gambar ke Firebase Storage
        Reference storageRef = FirebaseStorage.instance.ref().child('user_faces').child(schoolId).child(role).child('$userId.jpg');
        UploadTask uploadTask = storageRef.putData(imageBytes, SettableMetadata(contentType: 'image/jpeg'));
        String downloadUrl = await (await uploadTask).ref.getDownloadURL();

        // 2. Susun Model (Langsung Confirmed!)
        String? currentRunningYear = settingCtrl.schoolSetting.value?.runningYear;
        UserFaceModel newFace = UserFaceModel(
          userId: userId,
          schoolId: schoolId,
          name: item.name,
          role: role,
          embedding: embedding,
          faceImageUrl: downloadUrl,
          status: FaceStatus.confirmed,
          runningYear: currentRunningYear,
          searchIndex: AppHelper.searchIndexGenerator(item.name),
        );

        // 3. Simpan ke Firestore Database
        await dbRefs.userFacesRef.doc(userId).set(newFace.toFirestore());

        Navigator.pop(context); // Tutup Loading
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate("face_recorded_verified", args: [item.name]));

        await refreshData(); // Refresh UI List
      } catch (e) {
        Navigator.pop(context); // Tutup Loading
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_save_face", args: [e.toString()]));
      }
    }
  }

  Future<void> bulkDeleteSelected() async {
    if (selectedFaces.isEmpty || isBulkActionLoading.value) return;

    isBulkActionLoading.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      int deleteCount = 0;

      for (final uid in selectedFaces) {
        final item = _allItems.firstWhereOrNull((e) => e.userId == uid);

        // Pastikan user memiliki data wajah
        if (item != null && item.faceData != null) {
          final ref = dbRefs.userFacesRef.doc(uid);
          batch.delete(ref);

          // Hapus foto dari Firebase Storage jika ada
          if ((item.faceData!.faceImageUrl ?? '').isNotEmpty) {
            try {
              await FirebaseStorage.instance.refFromURL(item.faceData!.faceImageUrl!).delete();
            } catch (_) {
              debugPrint("Foto Storage gagal dihapus/tidak ditemukan.");
            }
          }
          deleteCount++;
        }
      }

      if (deleteCount > 0) {
        await batch.commit();
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate("face_data_deleted_count", args: [deleteCount.toString()]));
        await refreshData();
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_bulk_delete", args: [e.toString()]));
    } finally {
      isBulkActionLoading.value = false;
      clearSelection();
    }
  }

  Future<void> bulkUpdateRunningYear(String targetYear) async {
    if (selectedFaces.isEmpty || isBulkActionLoading.value) return;

    isBulkActionLoading.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      int updateCount = 0;

      for (final uid in selectedFaces) {
        final item = _allItems.firstWhereOrNull((e) => e.userId == uid);

        // Pastikan user memiliki data wajah DAN tahun ajarannya berbeda dengan target
        if (item != null && item.faceData != null && item.faceData!.runningYear != targetYear) {
          final ref = dbRefs.userFacesRef.doc(uid);
          batch.update(ref, {'running_year': targetYear, 'updated_at': FieldValue.serverTimestamp()});
          updateCount++;
        }
      }

      if (updateCount > 0) {
        await batch.commit();
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate("face_data_moved_year_count", args: [updateCount.toString(), targetYear]));
        await refreshData();
      } else {
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate("all_selected_data_already_in_year", args: [targetYear]));
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_move_academic_year", args: [e.toString()]));
    } finally {
      isBulkActionLoading.value = false;
      clearSelection();
    }
  }
}
