import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/institution_attendance/attendance_officer_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AttendanceOfficerController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();

  final isLoading = true.obs;
  final isSaving = false.obs;
  final officers = <AttendanceOfficerModel>[].obs;

  // --- State untuk Form Tambah Petugas ---
  final selectedUser = Rxn<UserModel>();
  final gateController = TextEditingController();
  final canScanStudent = true.obs;
  final canScanTeacher = false.obs;
  final canScanStaff = false.obs;
  final canRecapAttendance = false.obs; // ---> STATE BARU UNTUK IZIN REKAP <---

  // --- State untuk BottomSheet Picker ---
  final isFetchingUsers = false.obs;
  final availableUsers = <UserModel>[].obs;
  final filteredUsers = <UserModel>[].obs;
  final searchController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    fetchOfficers();
  }

  @override
  void onClose() {
    gateController.dispose();
    searchController.dispose();
    super.onClose();
  }

  Future<void> fetchOfficers() async {
    isLoading.value = true;
    try {
      final snapshot = await dbRefs.attendanceOfficerRef.orderBy('created_at', descending: true).get();
      officers.assignAll(snapshot.docs.map((doc) => AttendanceOfficerModel.fromFirestore(doc)).toList());
    } catch (e) {
      debugPrint('Error fetch officers: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // --- FUNGSI UNTUK BOTTOM SHEET PICKER ---
  Future<void> loadAvailableUsers() async {
    if (availableUsers.isNotEmpty) return;

    isFetchingUsers.value = true;
    try {
      final teacherSnap = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'teacher').get();
      final staffSnap = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'staff').get();

      List<UserModel> tempList = [];
      tempList.addAll(teacherSnap.docs.map((doc) => UserModel.fromFirestore(doc)));
      tempList.addAll(staffSnap.docs.map((doc) => UserModel.fromFirestore(doc)));

      final existingIds = officers.map((o) => o.userId).toSet();
      tempList.removeWhere((user) => existingIds.contains(user.id));

      tempList.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

      availableUsers.assignAll(tempList);
      filteredUsers.assignAll(tempList);
    } catch (e) {
      debugPrint("Error loading users: $e");
    } finally {
      isFetchingUsers.value = false;
    }
  }

  void searchUsers(String query) {
    if (query.isEmpty) {
      filteredUsers.assignAll(availableUsers);
    } else {
      filteredUsers.assignAll(availableUsers.where((u) => (u.name ?? '').toLowerCase().contains(query.toLowerCase())).toList());
    }
  }

  Future<void> addOfficer(BuildContext context) async {
    if (selectedUser.value == null) {
      AppSnackbar.error(context, 'Silakan pilih user terlebih dahulu');
      return;
    }

    isSaving.value = true;
    try {
      final user = selectedUser.value!;
      final ref = dbRefs.attendanceOfficerRef.doc(user.id);

      final newOfficer = AttendanceOfficerModel(
        id: user.id!,
        institutionId: dbRefs.schoolId.value ?? '',
        userId: user.id!,
        officerName: user.name ?? 'No Name',
        officerImage: user.image,
        assignedGate: gateController.text.trim().isEmpty ? 'Gerbang Utama' : gateController.text.trim(),
        canScanStudent: canScanStudent.value,
        canScanTeacher: canScanTeacher.value,
        canScanStaff: canScanStaff.value,
        canRecapAttendance: canRecapAttendance.value, // ---> SIMPAN KE DATABASE <---
        createdAt: Timestamp.now(),
        updatedAt: Timestamp.now(),
      );

      await ref.set(newOfficer.toFirestore(), SetOptions(merge: true));

      selectedUser.value = null;
      gateController.clear();
      canScanStudent.value = true;
      canScanTeacher.value = false;
      canScanStaff.value = false;
      canRecapAttendance.value = false; // Reset nilai default
      availableUsers.clear();

      await fetchOfficers();
      if (context.mounted) {
        Navigator.pop(context);
        AppSnackbar.success(context, 'Petugas absensi berhasil ditambahkan!');
      }
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal menambahkan petugas: $e');
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> deleteOfficer(BuildContext context, String officerId) async {
    try {
      await dbRefs.attendanceOfficerRef.doc(officerId).delete();
      availableUsers.clear();
      fetchOfficers();
      if (context.mounted) AppSnackbar.success(context, 'Petugas berhasil dihapus');
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Gagal menghapus petugas');
    }
  }
}
