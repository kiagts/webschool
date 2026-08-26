import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:get/get.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:signature/signature.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class StudentPermissionController extends GetxController {
  final BuildContext context;
  StudentPermissionController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  final isLoading = false.obs;
  final isLoadingClasses = false.obs;
  final isLoadingStudents = false.obs;
  final isSubmitting = false.obs;

  // --- LIST STATE ---
  final permissions = RxList<StudentPermissionModel>([]);
  final displayPermissions = RxList<StudentPermissionModel>([]);
  final searchQuery = ''.obs;

  // --- FORM STATE ---
  final editingId = RxnString();
  final selectedDateRange = Rxn<drp.DateRange>();
  final permissionType = 'permission'.obs;
  final attendanceStatus = 'permission'.obs;
  final notesController = TextEditingController();
  final errorMessage = ''.obs;

  final availableClasses = RxList<ClassroomModel>([]);
  final selectedClass = Rxn<ClassroomModel>();

  final availableStudents = RxList<StudentAdmissionModel>([]);
  final selectedStudent = Rxn<StudentAdmissionModel>();

  // 🔹 STATE FILE, GAMBAR, & SIGNATURE CONTROLLER
  final attachmentUrl = RxnString();
  final signatureUrl = RxnString();
  final attachmentFile = Rxn<XFile>();
  late SignatureController signatureController;

  @override
  void onInit() {
    super.onInit();
    // 🔹 Inisialisasi Signature Controller
    signatureController = SignatureController(
      penStrokeWidth: 3,
      penColor: Colors.black,
      exportBackgroundColor: Colors.white,
    );

    _fetchClasses();
    fetchPermissions();
  }

  @override
  void onClose() {
    notesController.dispose();
    signatureController.dispose();
    super.onClose();
  }

  // 🔹 CEK HAK AKSES
  bool get canManagePermission {
    final user = userController.userData.value;
    if (user == null) return false;

    final role = user.role?.toLowerCase() ?? '';
    final isCounselor = user.isCounselor == true;

    return role == 'admin' || role == 'admindepartment' || ((role == 'teacher' || role == 'staff') && isCounselor);
  }

  // ==========================================
  // LIST & DATA MANAGEMENT
  // ==========================================

  Future<void> fetchPermissions() async {
    isLoading.value = true;
    try {
      final snap = await dbRefs.studentPermissionRef.orderBy('created_at', descending: true).limit(100).get();
      final list = snap.docs.map((doc) => StudentPermissionModel.fromFirestore(doc)).toList();
      permissions.assignAll(list);
      updateDisplayItems();
    } catch (e) {
      debugPrint("Gagal load perizinan: $e");
    } finally {
      isLoading.value = false;
    }
  }

  void updateDisplayItems() {
    final query = searchQuery.value.toLowerCase().trim();
    if (query.isEmpty) {
      displayPermissions.assignAll(permissions);
    } else {
      final filtered = permissions.where((p) {
        return p.studentName.toLowerCase().contains(query) || p.className.toLowerCase().contains(query);
      }).toList();
      displayPermissions.assignAll(filtered);
    }
  }

  Future<void> deletePermission(String id) async {
    isLoading.value = true;
    try {
      await dbRefs.studentPermissionRef.doc(id).delete();
      AppSnackbar.success(context, AppHelper.translate("permission_data_deleted"));
      await fetchPermissions();
    } catch (e) {
      AppSnackbar.error(context, "Gagal menghapus data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // ==========================================
  // FORM MANAGEMENT (BOTTOM SHEET)
  // ==========================================

  void resetForm() {
    editingId.value = null;
    final today = DateTime.now();
    selectedDateRange.value = drp.DateRange(today, today);
    selectedClass.value = null;
    selectedStudent.value = null;
    permissionType.value = 'permission';
    attendanceStatus.value = 'permission';
    notesController.clear();
    errorMessage.value = '';

    attachmentUrl.value = null;
    signatureUrl.value = null;
    attachmentFile.value = null;
    signatureController.clear();
  }

  void changeDateRange(drp.DateRange range) {
    selectedDateRange.value = range;
    errorMessage.value = '';
  }

  Future<void> _fetchClasses() async {
    isLoadingClasses.value = true;
    try {
      final classrooms = await AcademyService.getClassroom();
      classrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      availableClasses.assignAll(classrooms);
    } catch (e) {
      debugPrint("Gagal load kelas: $e");
    } finally {
      isLoadingClasses.value = false;
    }
  }

  Future<void> onClassChanged(ClassroomModel? classroom) async {
    errorMessage.value = '';
    if (classroom == null) return;
    selectedClass.value = classroom;
    selectedStudent.value = null;

    isLoadingStudents.value = true;
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final snap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('classroom_id', isEqualTo: classroom.id).where('admission_status', isEqualTo: 'active').get();

      final students = snap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((s) => s.userId != null).toList();

      students.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      availableStudents.assignAll(students);
    } catch (e) {
      errorMessage.value = AppHelper.translate("failed_to_load_student_list");
    } finally {
      isLoadingStudents.value = false;
    }
  }

  Future<void> submitPermission(BuildContext sheetContext) async {
    errorMessage.value = '';

    if (selectedClass.value == null || selectedStudent.value == null) {
      errorMessage.value = "Pilih Kelas dan Siswa terlebih dahulu.";
      return;
    }
    if (notesController.text.trim().isEmpty) {
      errorMessage.value = AppHelper.translate("permission_reason_required");
      return;
    }
    if (selectedDateRange.value == null) {
      errorMessage.value = "Pilih rentang tanggal perijinan.";
      return;
    }

    isSubmitting.value = true;
    try {
      final student = selectedStudent.value!;
      final admin = userController.userData.value;

      // Ambil ID Sekolah saat ini dari FirestoreReferences
      final String currentSchoolId = dbRefs.schoolId.value ?? 'unknown_school';

      DateTime startDate = selectedDateRange.value!.start;
      DateTime endDate = selectedDateRange.value!.end;

      // 🔹 1. Handle Attachment Upload dengan flutter_image_compress
      if (attachmentFile.value != null) {
        // Baca raw bytes dari gambar asli
        Uint8List originalBytes = await attachmentFile.value!.readAsBytes();

        // Kompres gambar (Format default JPEG)
        Uint8List? compressedAttachment = await FlutterImageCompress.compressWithList(
          originalBytes,
          minWidth: 1024, // Resize proporsional jika lebar > 1024
          minHeight: 1024,
          quality: 80, // Kualitas 80%
          format: CompressFormat.jpeg,
        );

        // Fallback jika kompresi gagal, gunakan bytes asli
        Uint8List finalAttachmentBytes = compressedAttachment ?? originalBytes;

        String fileName = '${DateTime.now().millisecondsSinceEpoch}_attachment.jpg';
        String attachmentPath = '$currentSchoolId/student_permissions/attachments/$fileName';

        var uploadTask = await StorageService.uploadBytes(
          path: attachmentPath,
          bytes: finalAttachmentBytes,
          contentType: 'image/jpeg',
        );

        if (uploadTask != null) {
          attachmentUrl.value = await uploadTask.ref.getDownloadURL();
        }
      }

      // 🔹 2. Handle Signature Upload dengan flutter_image_compress (Format JPG)
      if (signatureController.isNotEmpty) {
        // signatureController menghasilkan PNG bytes. Background sudah tersetting putih di onInit.
        final signaturePngBytes = await signatureController.toPngBytes();

        if (signaturePngBytes != null) {
          // Kompres dan konversi secara on-the-fly dari PNG ke JPEG
          Uint8List? compressedSignature = await FlutterImageCompress.compressWithList(
            signaturePngBytes,
            quality: 90,
            format: CompressFormat.jpeg, // Otomatis mengubah format bytes menjadi JPG
          );

          if (compressedSignature != null) {
            String signatureFileName = 'signature_${DateTime.now().millisecondsSinceEpoch}.jpg';
            String signaturePath = 'school/$currentSchoolId/student_permissions/signatures/$signatureFileName';

            var signatureTask = await StorageService.uploadBytes(
              path: signaturePath,
              bytes: compressedSignature,
              contentType: 'image/jpeg',
            );

            if (signatureTask != null) {
              signatureUrl.value = await signatureTask.ref.getDownloadURL();
            }
          }
        }
      }

      final permissionData = StudentPermissionModel(
        studentId: student.userId!,
        studentName: student.name ?? 'Unknown',
        classroomId: selectedClass.value!.id!,
        className: selectedClass.value!.name ?? '-',
        permissionType: permissionType.value,
        attendanceStatus: attendanceStatus.value,
        reason: notesController.text.trim(),
        startDate: Timestamp.fromDate(startDate),
        endDate: Timestamp.fromDate(endDate),
        issuerId: admin?.id ?? 'sys',
        issuerName: admin?.name ?? AppHelper.translate("admin_counselor"),
        createdAt: Timestamp.now(),
        // Masukkan hasil URL dari proses Upload
        attachment: attachmentUrl.value,
        signature: signatureUrl.value,
      );

      // --- SIMPAN ATAU UPDATE KE FIRESTORE ---
      if (editingId.value != null) {
        final updateData = permissionData.toFirestore();
        updateData.remove('created_at');
        await dbRefs.studentPermissionRef.doc(editingId.value).update(updateData);
      } else {
        await dbRefs.studentPermissionRef.add(permissionData.toFirestore());
      }

      fetchPermissions();
      resetForm();

      if (sheetContext.mounted) {
        Navigator.pop(sheetContext);
      }

      if (context.mounted) {
        AppSnackbar.success(context, "Perijinan berhasil disimpan!");
      }
    } catch (e) {
      debugPrint("Error submit permission: $e");
      errorMessage.value = AppHelper.translate("failed_to_save_data_try_again");
    } finally {
      isSubmitting.value = false;
    }
  }
}
