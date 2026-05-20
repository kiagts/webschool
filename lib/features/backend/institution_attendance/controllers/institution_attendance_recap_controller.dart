import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AttendanceSessionItem {
  final String? id;
  final String title;
  final String type;
  AttendanceSessionItem({this.id, required this.title, required this.type});
}

class InstitutionAttendanceRecapController extends GetxController {
  final BuildContext context;
  InstitutionAttendanceRecapController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  final isLoading = true.obs;
  final isProcessingRecap = false.obs;
  final selectedDate = DateTime.now().obs;

  final availableSessions = RxList<AttendanceSessionItem>([]);
  final selectedSessionId = RxnString();

  final currentRecap = Rxn<InstitutionAttendanceRecapModel>();
  final filteredStudentDetails = RxList<MapEntry<String, AttendanceStudentDetail>>([]);

  final hasUnsavedChanges = false.obs;

  final filterMode = 'all'.obs;
  final searchQuery = ''.obs;
  final selectedClassFilter = 'Semua Kelas'.obs;
  final availableClasses = RxList<String>(['Semua Kelas']);

  @override
  void onInit() {
    super.onInit();
    debounce(searchQuery, (_) => applyFilters(), time: const Duration(milliseconds: 200));
    fetchInitialData();
  }

  Future<void> fetchInitialData() async {
    isLoading.value = true;
    try {
      await _fetchClasses();
      await _fetchSessions();
      await _fetchRecapDataOnly();
      hasUnsavedChanges.value = false;
    } catch (e) {
      debugPrint("Error fetching initial data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchClasses() async {
    try {
      final classrooms = await AcademyService.getClassroom();
      final classNames = classrooms.map((c) => c.name ?? 'Unknown').toSet().toList();
      classNames.sort();
      availableClasses.assignAll(['Semua Kelas', ...classNames]);
    } catch (e) {
      availableClasses.assignAll(['Semua Kelas']);
    }
  }

  Future<void> changeDate(DateTime date) async {
    if (hasUnsavedChanges.value) {
      AppSnackbar.warning(context, "Simpan perubahan terlebih dahulu!");
      return;
    }
    selectedDate.value = date;
    await fetchInitialData();
  }

  Future<void> changeSession(String? sessionId) async {
    if (hasUnsavedChanges.value) {
      AppSnackbar.warning(context, "Simpan perubahan terlebih dahulu!");
      return;
    }
    selectedSessionId.value = sessionId;
    await _fetchRecapDataOnly();
  }

  void changeFilter(String mode) {
    filterMode.value = mode;
    applyFilters();
  }

  Future<void> _fetchSessions() async {
    final start = Timestamp.fromDate(DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day));
    final end = Timestamp.fromDate(DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day, 23, 59, 59));

    List<AttendanceSessionItem> items = [AttendanceSessionItem(id: null, title: "Absensi Harian", type: "daily")];

    final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: start).where('date', isLessThanOrEqualTo: end).get();
    for (var doc in eventSnap.docs) {
      final ev = CustomAttendanceSessionModel.fromFirestore(doc);
      items.add(AttendanceSessionItem(id: ev.id, title: ev.title, type: "event"));
    }
    availableSessions.assignAll(items);
  }

  Future<void> _fetchRecapDataOnly() async {
    final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
    final docId = selectedSessionId.value == null ? dateStr : "${dateStr}_${selectedSessionId.value}";

    final docSnap = await dbRefs.institutionAttendanceRecapRef.doc(docId).get();
    if (docSnap.exists) {
      currentRecap.value = InstitutionAttendanceRecapModel.fromFirestore(docSnap);
    } else {
      currentRecap.value = null;
    }
    hasUnsavedChanges.value = false;
    applyFilters();
  }

  void applyFilters() {
    if (currentRecap.value == null) {
      filteredStudentDetails.clear();
      return;
    }

    final query = searchQuery.value.toLowerCase().trim();
    final classFilter = selectedClassFilter.value;
    final mode = filterMode.value;

    final results = currentRecap.value!.attendanceData.entries.where((entry) {
      final detail = entry.value;
      if (query.isNotEmpty && !detail.name.toLowerCase().contains(query)) return false;
      if (classFilter != 'Semua Kelas' && detail.className != classFilter) return false;

      if (mode == 'present' && detail.finalStatus != 'present') return false;
      if (mode == 'late' && detail.finalStatus != 'late') return false;
      if (mode == 'absent' && detail.finalStatus != 'absent') return false;
      if (mode == 'sick' && detail.finalStatus != 'sick') return false;
      if (mode == 'permission' && detail.finalStatus != 'permission') return false;
      if (mode == 'early' && detail.finalStatus != 'early') return false;

      return true;
    }).toList();

    results.sort((a, b) => a.value.name.compareTo(b.value.name));
    filteredStudentDetails.assignAll(results);
  }

  Future<void> updateStudentStatus(String studentId, String newStatus, String? notes) async {
    if (currentRecap.value == null) return;

    try {
      var currentData = Map<String, AttendanceStudentDetail>.from(currentRecap.value!.attendanceData);
      if (currentData.containsKey(studentId)) {
        final oldDetail = currentData[studentId]!;
        currentData[studentId] = AttendanceStudentDetail(
          name: oldDetail.name,
          className: oldDetail.className,
          classroomId: oldDetail.classroomId,
          checkIn: oldDetail.checkIn,
          checkOut: oldDetail.checkOut,
          finalStatus: newStatus,
          notes: notes?.trim().isEmpty == true ? null : notes,
        );
      }

      int present = 0, late = 0, sick = 0, permit = 0, absent = 0, early = 0;
      currentData.forEach((_, detail) {
        if (detail.finalStatus == 'present')
          present++;
        else if (detail.finalStatus == 'late')
          late++;
        else if (detail.finalStatus == 'sick')
          sick++;
        else if (detail.finalStatus == 'permission')
          permit++;
        else if (detail.finalStatus == 'absent')
          absent++;
        else if (detail.finalStatus == 'early')
          early++;
      });

      currentRecap.value = currentRecap.value!.copyWith(
        attendanceData: currentData,
        presentCount: present,
        lateCount: late,
        sickCount: sick,
        permitCount: permit,
        absentCount: absent,
        earlyCount: early,
      );

      hasUnsavedChanges.value = true;
      applyFilters();
    } catch (e) {
      AppSnackbar.error(context, "Gagal mengubah status: $e");
    }
  }

  Future<void> saveLocalChanges() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final docId = selectedSessionId.value == null ? dateStr : "${dateStr}_${selectedSessionId.value}";

      await dbRefs.institutionAttendanceRecapRef.doc(docId).set(currentRecap.value!.toFirestore(exceptNull: true));

      hasUnsavedChanges.value = false;
      AppSnackbar.success(context, "Perubahan berhasil disimpan!");
    } catch (e) {
      AppSnackbar.error(context, "Gagal menyimpan perubahan: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }

  Future<void> unfinalizeRecap() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final docId = selectedSessionId.value == null ? dateStr : "${dateStr}_${selectedSessionId.value}";

      final updatedRecap = currentRecap.value!.copyWith(isFinalized: false);
      await dbRefs.institutionAttendanceRecapRef.doc(docId).set(updatedRecap.toFirestore(exceptNull: true));

      currentRecap.value = updatedRecap;
      AppSnackbar.success(context, "Status finalisasi dibatalkan. Anda bisa mengedit rekap kembali.");
    } catch (e) {
      AppSnackbar.error(context, "Gagal membatalkan finalisasi: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }

  Future<void> finalizeRecap() async {
    if (currentRecap.value == null) return;
    isProcessingRecap.value = true;
    try {
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final docId = selectedSessionId.value == null ? dateStr : "${dateStr}_${selectedSessionId.value}";

      final updatedRecap = currentRecap.value!.copyWith(isFinalized: true);
      await dbRefs.institutionAttendanceRecapRef.doc(docId).set(updatedRecap.toFirestore(exceptNull: true));

      currentRecap.value = updatedRecap;
      hasUnsavedChanges.value = false;
      AppSnackbar.success(context, "Data absensi berhasil difinalisasi! Proses rekap selesai.");
    } catch (e) {
      AppSnackbar.error(context, "Gagal memfinalisasi rekap: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }

  // --- LOGIKA SOFT SYNC & HARD SYNC DITERAPKAN ---
  Future<void> compileAndSaveRecap({required bool isFinal, required bool isHardSync}) async {
    isProcessingRecap.value = true;
    try {
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final docId = selectedSessionId.value == null ? dateStr : "${dateStr}_${selectedSessionId.value}";

      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final admissionSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
      final activeStudents = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

      Map<String, AttendanceStudentDetail> compiledData = {};
      if (currentRecap.value != null) {
        compiledData = Map<String, AttendanceStudentDetail>.from(currentRecap.value!.attendanceData);
      }

      QuerySnapshot recordsSnap;
      if (selectedSessionId.value == null) {
        recordsSnap = await dbRefs.dailyAttendanceRecordsRef(dateId: dateStr).get();
      } else {
        recordsSnap = await dbRefs.customAttendanceRecordsRef(sessionId: selectedSessionId.value!).get();
      }

      final recordsMap = {for (var d in recordsSnap.docs) d.id: d.data() as Map<String, dynamic>};

      for (var student in activeStudents) {
        final rec = recordsMap[student.userId];
        final existingDetail = compiledData[student.userId];

        String finalStatus = 'absent';
        Timestamp? inTime, outTime;
        String inStatus = 'none', outStatus = 'none';

        if (rec != null) {
          finalStatus = rec['status'] ?? 'absent';
          inTime = rec['check_in_time'];
          outTime = rec['check_out_time'];
          inStatus = rec['check_in_status'] ?? 'none';
          outStatus = rec['check_out_status'] ?? 'none';
        }

        // --- SMART MERGE LOGIC UNTUK SOFT SYNC ---
        if (!isHardSync && existingDetail != null) {
          // Hanya timpa finalStatus jika sebelumnya absent dan sekarang ada check-in
          if (existingDetail.finalStatus != 'absent') {
            finalStatus = existingDetail.finalStatus; // Pertahankan manual edit (sakit/izin/dsb)
          }
        }

        compiledData[student.userId!] = AttendanceStudentDetail(
          name: student.name ?? existingDetail?.name ?? 'Unknown',
          className: student.className ?? existingDetail?.className ?? '-',
          classroomId: student.classroomId ?? existingDetail?.classroomId ?? '',
          checkIn: CheckProcessDetail(time: inTime ?? existingDetail?.checkIn.time, status: inStatus != 'none' ? inStatus : (existingDetail?.checkIn.status ?? 'none')),
          checkOut: CheckProcessDetail(time: outTime ?? existingDetail?.checkOut.time, status: outStatus != 'none' ? outStatus : (existingDetail?.checkOut.status ?? 'none')),
          finalStatus: finalStatus,
          notes: existingDetail?.notes, // Catatan tidak pernah dihapus kecuali Hard Sync
        );
      }

      int present = 0, late = 0, sick = 0, permit = 0, absent = 0, early = 0;
      compiledData.forEach((_, detail) {
        if (detail.finalStatus == 'present')
          present++;
        else if (detail.finalStatus == 'late')
          late++;
        else if (detail.finalStatus == 'sick')
          sick++;
        else if (detail.finalStatus == 'permission')
          permit++;
        else if (detail.finalStatus == 'absent')
          absent++;
        else if (detail.finalStatus == 'early')
          early++;
      });

      final recapModel = InstitutionAttendanceRecapModel(
        id: docId,
        title: selectedSessionId.value == null ? "Rekap Harian" : "Rekap Event",
        date: Timestamp.fromDate(selectedDate.value),
        attendanceType: selectedSessionId.value == null ? 'daily' : 'event',
        isFinalized: isFinal || (currentRecap.value?.isFinalized ?? false),
        totalStudents: activeStudents.length,
        presentCount: present,
        lateCount: late,
        sickCount: sick,
        permitCount: permit,
        absentCount: absent,
        earlyCount: early,
        attendanceData: compiledData,
        listStudentId: activeStudents.map((s) => s.userId!).toList(),
        recapLogs: [RecapLog(action: isFinal ? 'final_recap' : 'initial_recap', userId: dbRefs.auth.currentUser?.uid ?? 'sys', userName: 'Admin/Petugas', timestamp: Timestamp.now())],
      );

      await dbRefs.institutionAttendanceRecapRef.doc(docId).set(recapModel.toFirestore(exceptNull: true));
      hasUnsavedChanges.value = false;
      await _fetchRecapDataOnly();
      AppSnackbar.success(context, isHardSync ? "Hard Sync Berhasil!" : "Data jam masuk/pulang berhasil disinkronkan!");
    } catch (e) {
      AppSnackbar.error(context, "Gagal memproses sinkronisasi: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }

  // --- FUNGSI HAPUS REKAP ---
  Future<void> deleteRecap() async {
    if (currentRecap.value == null) return;

    isProcessingRecap.value = true;
    try {
      // Bentuk docId sesuai dengan struktur penyimpanan (Harian / Event)
      final dateStr = DateFormat('dd-MM-yyyy').format(selectedDate.value);
      final docId = selectedSessionId.value == null ? dateStr : "${dateStr}_${selectedSessionId.value}";

      // Hapus HANYA dokumen rekap, bukan records absen mentah
      await dbRefs.institutionAttendanceRecapRef.doc(docId).delete();

      // Kosongkan state lokal
      currentRecap.value = null;
      filteredStudentDetails.clear();
      hasUnsavedChanges.value = false;

      AppSnackbar.success(context, "Data rekap berhasil dihapus!");
    } catch (e) {
      AppSnackbar.error(context, "Gagal menghapus data rekap: $e");
    } finally {
      isProcessingRecap.value = false;
    }
  }
}
