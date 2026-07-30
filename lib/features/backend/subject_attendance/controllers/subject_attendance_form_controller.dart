import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:intl/intl.dart';

import 'package:skulhub/models/institution_attendance/attendance_record_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';

import '../../../../models/permission/student_permission_model.dart';

class SubjectAttendanceFormController extends GetxController {
  final ClassroomModel classroom;
  final SubjectModel subject;
  final SubjectAttendanceModel? attendance;
  final String teacherId;
  final BuildContext context;

  SubjectAttendanceFormController({
    required this.classroom,
    required this.subject,
    this.attendance,
    required this.context,
    required this.teacherId,
  });

  final firestoreRefs = FirestoreReferences.instance;
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  String? runningYear;
  Rxn<UserModel> get user => Get.find<UserController>().userData;

  final listStudent = RxList<UserModel>();
  final titleTX = TextEditingController();
  final attNoteTX = TextEditingController();
  final singleNoteTX = TextEditingController();
  final bulkStatus = RxString('present');

  final studentAttendanceStatus = RxMap<String, Map<String, String>>();

  final isLoading = RxBool(false);
  final saving = RxBool(false);
  final firstLoading = RxBool(true);
  final dateTime = Rxn<Timestamp>();
  final teacherSlots = RxList<ScheduleSlot>();
  final dayConfigs = RxList<DayConfig>();
  final canEditAttendance = RxBool(false);
  final isAdmin = RxBool(false);
  final hasExistingAttendance = RxBool(false);
  final availableSlots = RxList<Map<String, dynamic>>([]);
  final selectedSlotNumbers = RxList<int>([]);
  final noSlotsScheduled = RxBool(false);
  final slotsExhausted = RxBool(false);
  final hasInvalidSlots = RxBool(false);

  Future<void> fetchDayConfigs() async {
    if (runningYear == null) return;
    try {
      isLoading.value = true;
      DocumentSnapshot settingsDoc = await firestoreRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          List<dynamic> configs = data['dayConfigs'];
          dayConfigs.value = configs.map((json) => DayConfig.fromJson(json)).toList();
          for (var config in dayConfigs) {
            config.ensureTimeRanges();
          }
        }
      }
      if (dayConfigs.isEmpty) {
        dayConfigs.value = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'].map((day) => DayConfig(day: day)).toList();
        for (var config in dayConfigs) {
          config.ensureTimeRanges();
        }
      }
    } catch (e) {
      debugPrint('Error fetching day configs: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchTeacherSchedule() async {
    if (runningYear == null) return;
    try {
      isLoading.value = true;
      QuerySnapshot scheduleSnapshot = await firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot').where('teacherId', isEqualTo: teacherId).get();
      teacherSlots.value = scheduleSnapshot.docs.map((doc) => ScheduleSlot.fromJson(doc.data() as Map<String, dynamic>)).toList();
    } catch (e) {
      debugPrint('Error fetching teacher schedule: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchAvailableSlots(String currentDay, DateTime attendanceDate) async {
    try {
      isLoading.value = true;
      availableSlots.clear();
      noSlotsScheduled.value = false;
      slotsExhausted.value = false;

      final dayConfig = dayConfigs.firstWhereOrNull((config) => config.day == currentDay && config.isActive);
      if (dayConfig == null) {
        debugPrint('No active DayConfig found for $currentDay');
        noSlotsScheduled.value = true;
        return;
      }

      final attendanceDateOnly = DateTime(attendanceDate.year, attendanceDate.month, attendanceDate.day);
      final startOfDay = Timestamp.fromDate(attendanceDateOnly);
      final endOfDay = Timestamp.fromDate(attendanceDateOnly.add(const Duration(days: 1)));

      Query query = firestoreRefs.subjectAttendanceRef
          .where('teacher_id', isEqualTo: teacherId)
          .where('classroom_id', isEqualTo: classroom.id)
          .where('subject_id', isEqualTo: subject.id)
          .where('running_year', isEqualTo: runningYear)
          .where('date_time', isGreaterThanOrEqualTo: startOfDay)
          .where('date_time', isLessThan: endOfDay);

      QuerySnapshot existingAttendance = await query.get();
      List<int> usedSlots = [];
      for (var doc in existingAttendance.docs) {
        if (attendance != null && doc.id == attendance!.id) continue;
        SubjectAttendanceModel att = SubjectAttendanceModel.fromFirestore(doc);
        if (att.slotNumbers != null) {
          usedSlots.addAll(att.slotNumbers!);
        }
      }

      final validSlots = teacherSlots.where((slot) => slot.day == currentDay && slot.classroomId == classroom.id && slot.subjectId == subject.id && slot.slotNumber != null).toList();

      validSlots.sort((a, b) => a.slotNumber!.compareTo(b.slotNumber!));

      if (validSlots.isEmpty) {
        noSlotsScheduled.value = true;
        return;
      }

      availableSlots.value = validSlots.map((slot) {
        final slotIndex = slot.slotNumber! - 1;
        final timeRange = dayConfig.timeRanges[slotIndex];
        return {
          'slotNumber': slot.slotNumber,
          'timeRange': timeRange,
          'isAvailable': !usedSlots.contains(slot.slotNumber),
        };
      }).toList();

      if (attendance != null && attendance!.slotNumbers != null) {
        hasInvalidSlots.value = attendance!.slotNumbers!.any((slotNumber) => !validSlots.any((slot) => slot.slotNumber == slotNumber));
      }

      if (availableSlots.isEmpty && attendance == null) {
        slotsExhausted.value = true;
      }
    } catch (e) {
      debugPrint('Error fetching available slots: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> applyAttendanceValidation() async {
    if (dateTime.value == null) return;
    isLoading.value = true;

    try {
      final dateOnly = dateTime.value!.toDate();
      final dateStr = DateFormat('dd-MM-yyyy').format(dateOnly);
      final recapDocId = "${dateStr}_${classroom.id}";

      // 1. Ambil Data Recap
      final recapSnap = await firestoreRefs.institutionAttendanceRecapRef.doc(recapDocId).get();
      InstitutionAttendanceRecapModel? recapData;
      if (recapSnap.exists) {
        recapData = InstitutionAttendanceRecapModel.fromFirestore(recapSnap);
      }

      // 2. Ambil Data Record Mesin Absen
      final recordsSnap = await firestoreRefs.dailyAttendanceRecordsRef(dateId: dateStr).get();
      final Map<String, AttendanceRecordModel> recordsMap = {for (var doc in recordsSnap.docs) doc.id: AttendanceRecordModel.fromFirestore(doc)};
      final bool isMachineWorking = recordsSnap.docs.isNotEmpty;

      // 3. Ambil Data Student Permission (Surat Izin)
      final attendanceDateOnly = DateTime(dateOnly.year, dateOnly.month, dateOnly.day);
      final startOfDay = Timestamp.fromDate(attendanceDateOnly);

      final permissionSnap = await firestoreRefs.studentPermissionRef.where('classroom_id', isEqualTo: classroom.id).where('end_date', isGreaterThanOrEqualTo: startOfDay).get();

      Map<String, StudentPermissionModel> activePermissions = {};
      for (var doc in permissionSnap.docs) {
        final perm = StudentPermissionModel.fromFirestore(doc);
        final permStart = perm.startDate.toDate();
        final permEnd = perm.endDate.toDate();

        final start = DateTime(permStart.year, permStart.month, permStart.day);
        final end = DateTime(permEnd.year, permEnd.month, permEnd.day, 23, 59, 59);

        if (attendanceDateOnly.isAfter(start.subtract(const Duration(seconds: 1))) && attendanceDateOnly.isBefore(end.add(const Duration(seconds: 1)))) {
          activePermissions[perm.studentId] = perm;
        }
      }

      // 4. Kumpulkan daftar Slot yang relevan dengan form absensi guru saat ini
      List<int> currentFormSlots = availableSlots.map((s) => s['slotNumber'] as int).toList();
      if (attendance != null && attendance!.slotNumbers != null) {
        for (var sn in attendance!.slotNumbers!) {
          if (!currentFormSlots.contains(sn)) currentFormSlots.add(sn);
        }
      }

      for (var student in listStudent) {
        String computedStatus = 'present';
        String computedNote = '';
        String systemStatus = 'not_set';
        bool needsWarning = false;
        String warningReason = '';

        final recapDetail = recapData?.attendanceData[student.id];
        final permDetail = activePermissions[student.id];

        // Cek apakah ada Slot yang di-override khusus untuk siswa ini
        List<SlotAttendanceDetail> overriddenSlots = [];
        if (recapDetail != null) {
          for (var sn in currentFormSlots) {
            final slotData = recapDetail.slots[sn.toString()];
            if (slotData != null && slotData.isManualOverride) {
              overriddenSlots.add(slotData);
            }
          }
        }

        bool hasSlotConflict = false;
        SlotAttendanceDetail? primaryOverride;
        String conflictDetails = "";
        String majorityStatus = 'present';

        if (overriddenSlots.isNotEmpty) {
          primaryOverride = overriddenSlots.first;
          List<String> slotDetails = [];
          Map<String, int> statusCounts = {};

          for (var slot in overriddenSlots) {
            String translatedStatus = AppHelper.translate(slot.status).toUpperCase();

            // Format: Slot 1 (SAKIT oleh Budi Santoso)
            slotDetails.add("Slot ${slot.slotNumber} ($translatedStatus)");

            // Hitung frekuensi status untuk mencari mayoritas
            statusCounts[slot.status] = (statusCounts[slot.status] ?? 0) + 1;

            if (slot.status != primaryOverride.status) {
              hasSlotConflict = true;
            }
          }

          conflictDetails = slotDetails.join(', ');

          // Menentukan status terbanyak (mayoritas)
          int maxCount = 0;
          statusCounts.forEach((status, count) {
            if (count > maxCount) {
              maxCount = count;
              majorityStatus = status;
            }
          });
        }

        // --- HIERARKI KEPUTUSAN STATUS (0 - 5) ---
        if (hasSlotConflict) {
          // PRIORITAS 0: Benturan multi-slot terdeteksi.
          systemStatus = 'conflict';
          computedStatus = majorityStatus; // Menerapkan status mayoritas terbanyak
          needsWarning = true;
          warningReason = "Perhatian: Terdapat perbedaan status izin oleh petugas pada tiap slot: [$conflictDetails]. Jika Anda mengubah status di sini, SEMUA slot tersebut akan ditimpa menjadi seragam";
        } else if (primaryOverride != null) {
          // PRIORITAS 1: Manual Override per Slot Mapel di Layar Recap (Seragam)
          systemStatus = primaryOverride.status;
          if (primaryOverride.notes != null) computedNote = primaryOverride.notes!;
          computedStatus = systemStatus;
          needsWarning = true;
          warningReason = "Status Mapel (Slot ${overriddenSlots.map((e) => e.slotNumber).join(', ')}) diedit khusus oleh ${primaryOverride.editedByName ?? 'Admin/BK'}";
        } else if (recapDetail != null && recapDetail.isManualOverride) {
          // PRIORITAS 2: Manual Override Global (Harian) di Layar Recap
          systemStatus = recapDetail.finalStatus;
          if (recapDetail.notes != null) computedNote = recapDetail.notes!;
          computedStatus = systemStatus;
          needsWarning = true;
          warningReason = "Status Harian Global di-set manual oleh ${recapDetail.editedByName ?? 'Admin/BK'}";
        } else if (permDetail != null) {
          // PRIORITAS 3: Data Surat Izin Resmi dari Database Perijinan
          systemStatus = permDetail.attendanceStatus; // sick / permission / absent
          computedNote = permDetail.reason;
          computedStatus = systemStatus;
          needsWarning = true;
          warningReason = "Surat Izin diproses resmi oleh ${permDetail.issuerName}";
        } else if (recapDetail != null) {
          // PRIORITAS 4: Data Recap Otomatis (Hasil Sync Mesin)
          systemStatus = recapDetail.finalStatus;
          if (recapDetail.notes != null) computedNote = recapDetail.notes!;

          if (systemStatus == 'sick' || systemStatus == 'permission') {
            computedStatus = systemStatus;
            needsWarning = true;
            warningReason = systemStatus == 'sick' ? AppHelper.translate('confirmed_sick_by_system') : AppHelper.translate('confirmed_permission_by_system');
          } else if (systemStatus == 'absent') {
            computedStatus = 'absent';
            needsWarning = true;
            warningReason = AppHelper.translate('recorded_absent_in_recap');
          }
        } else {
          // PRIORITAS 5: Belum ada Recap, gunakan data raw Mesin Absen
          if (isMachineWorking) {
            final record = recordsMap[student.id];
            if (record != null) {
              systemStatus = record.status;
              if (systemStatus == 'sick' || systemStatus == 'permission') {
                computedStatus = systemStatus;
                needsWarning = true;
                warningReason = systemStatus == 'sick' ? AppHelper.translate('recorded_sick_in_machine') : AppHelper.translate('recorded_permission_in_machine');
              } else if (systemStatus == 'absent') {
                computedStatus = 'absent';
                needsWarning = true;
                warningReason = AppHelper.translate('indicated_absent_in_machine');
              }
            } else {
              systemStatus = 'absent';
              computedStatus = 'absent';
              needsWarning = true;
              warningReason = AppHelper.translate('indicated_absent_no_tap');
            }
          } else {
            computedStatus = 'present';
            systemStatus = 'present';
            needsWarning = false;
          }
        }

        // --- MENGHORMATI DATA LAMA (JIKA GURU SEDANG MODE EDIT) ---
        if (attendance != null && attendance!.attendanceData != null && attendance!.attendanceData![student.id] != null) {
          final oldData = attendance!.attendanceData![student.id];
          computedStatus = oldData['status'] ?? 'present';
          if (oldData['note'] != null && oldData['note']!.isNotEmpty) {
            computedNote = oldData['note']!;
          } else if (oldData['notes'] != null && oldData['notes']!.isNotEmpty) {
            computedNote = oldData['notes']!;
          }
        }

        // Terapkan ke state UI
        studentAttendanceStatus[student.id!] = {
          'status': computedStatus,
          'note': computedNote,
          'system_status': systemStatus,
          'needs_warning': needsWarning ? 'true' : 'false',
          'warning_reason': warningReason,
        };
      }
      studentAttendanceStatus.refresh();
    } catch (e) {
      debugPrint("Gagal menerapkan validasi absen: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> checkCurrentSlot(BuildContext context) async {
    try {
      isLoading.value = true;
      final serverTime = await AppService.getInternetTime() ?? DateTime.now();
      final now = serverTime;
      final currentDay = DateFormat('EEEE', 'en_US').format(now);

      if (attendance != null) {
        final attendanceDate = attendance!.dateTime!.toDate();
        final attendanceDay = DateFormat('EEEE', 'en_US').format(attendanceDate);

        if (attendance!.slotNumbers != null && attendance!.slotNumbers!.isNotEmpty) {
          final currentSlotNumbers = attendance!.slotNumbers!;
          final validSlots = teacherSlots.where((slot) => slot.day == attendanceDay && slot.classroomId == classroom.id && slot.subjectId == subject.id && slot.slotNumber != null && currentSlotNumbers.contains(slot.slotNumber)).map((slot) => slot.slotNumber!).toSet();

          if (currentSlotNumbers.any((slotNumber) => !validSlots.contains(slotNumber))) {
            hasInvalidSlots.value = true;
            canEditAttendance.value = false;
            AppSnackbar.error(context, AppHelper.translate('invalid_slots_detected'));
            return;
          }
        }
        await fetchAvailableSlots(attendanceDay, attendanceDate);
        canEditAttendance.value = true;
        return;
      }

      await fetchAvailableSlots(currentDay, now);
      dateTime.value = Timestamp.fromDate(serverTime);
      canEditAttendance.value = true;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteAttendance(BuildContext context) async {
    if (attendance == null || saving.value) return;
    try {
      saving.value = true;
      await firestoreRefs.subjectAttendanceRef.doc(attendance!.id).delete();
      AppSnackbar.success(context, AppHelper.translate('attendance_deleted'));
      Navigator.pop(context);
    } catch (e) {
      debugPrint('Error deleting attendance: $e');
      AppSnackbar.error(context, AppHelper.translate('error_deleting_attendance'));
    } finally {
      saving.value = false;
    }
  }

  void editTitle(BuildContext context) {
    AppModal.show(
      context: context,
      builder: (p0) => inputSheet(title: AppHelper.translate('attendance_title'), controller: titleTX, onSubmit: () => Navigator.pop(context)),
    );
  }

  void editNote(BuildContext context) {
    AppModal.show(
      context: context,
      builder: (p0) => inputSheet(title: AppHelper.translate('attendance_note'), controller: attNoteTX, onSubmit: () => Navigator.pop(context)),
    );
  }

  Future<void> selectDateTime(BuildContext context) async {
    final now = dateTime.value?.toDate() ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null) return;

    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(now));
    if (time == null) return;

    final newDateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    dateTime.value = Timestamp.fromDate(newDateTime);
    final currentDay = DateFormat('EEEE', 'en_US').format(newDateTime);

    await fetchAvailableSlots(currentDay, newDateTime);
    await applyAttendanceValidation();
  }

  void changeStatusAll(String status) {
    bool hasWarning = false;

    for (var student in listStudent) {
      if (studentAttendanceStatus[student.id]?['needs_warning'] == 'true' && status != studentAttendanceStatus[student.id]?['system_status']) {
        hasWarning = true;
        break;
      }
    }

    if (hasWarning) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 28),
              const SizedBox(width: 8),
              // Tambahkan Expanded agar judul tidak terpotong (overflow) pada layar sempit
              Expanded(
                child: Text(AppHelper.translate('authority_warning'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ],
          ),
          // BUNGKUS DENGAN SIZED BOX WIDTH 500 UNTUK FULL WIDTH RESPONSIVE
          content: SizedBox(
            width: 500,
            child: Text("${AppHelper.translate('bulk_override_warning_desc')} ${AppHelper.translate(status).toUpperCase()}?"),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppHelper.translate('cancel'), style: const TextStyle(color: Colors.grey)),
            ),
            DynamicButton(
              onTap: () {
                Navigator.pop(ctx);
                _applyBulkStatus(status);
              },
              backgroundColor: Colors.orange,
              borderRadius: BorderRadius.circular(8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              builder: (_) => Text(
                AppHelper.translate('yes_override_all'),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    } else {
      _applyBulkStatus(status);
    }
  }

  void _applyBulkStatus(String status) {
    for (var student in listStudent) {
      studentAttendanceStatus[student.id ?? '']!['status'] = status;
    }
    studentAttendanceStatus.refresh();
  }

  void changeAttendanceStatus(String? studentId, String status) {
    if (studentId == null) return;
    final currentData = studentAttendanceStatus[studentId];

    final sysStatus = currentData?['system_status'];
    final needsWarn = currentData?['needs_warning'] == 'true';
    final reason = currentData?['warning_reason'] ?? AppHelper.translate('system_info');

    if (needsWarn && status != sysStatus && currentData?['status'] != status) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 28),
              const SizedBox(width: 8),
              // Tambahkan Expanded agar judul tidak terpotong (overflow) pada layar sempit
              Expanded(
                child: Text(AppHelper.translate('teacher_authority_confirmation'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ],
          ),
          // BUNGKUS DENGAN SIZED BOX WIDTH 500 UNTUK FULL WIDTH RESPONSIVE
          content: SizedBox(
            width: 500,
            child: Text("$reason.\n\n${AppHelper.translate('single_override_warning_desc')} ${AppHelper.translate(status).toUpperCase()}?"),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppHelper.translate('cancel'), style: const TextStyle(color: Colors.grey)),
            ),
            DynamicButton(
              onTap: () {
                Navigator.pop(ctx);
                _applyStatus(studentId, status);
              },
              backgroundColor: Colors.orange,
              borderRadius: BorderRadius.circular(8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              builder: (_) => Text(
                AppHelper.translate('yes_change_status'),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ],
        ),
      );
      return;
    }

    _applyStatus(studentId, status);
  }

  void _applyStatus(String studentId, String status) {
    studentAttendanceStatus[studentId]!['status'] = status;
    studentAttendanceStatus.refresh();
  }

  void changeAttendanceNotes(BuildContext parentContext, String? studentId, String note) {
    if (studentId == null) return;
    if (studentAttendanceStatus[studentId]?['status'] == null) {
      AppSnackbar.error(parentContext, AppHelper.translate('attendance_for_this_student_not_set'));
      return;
    }

    studentAttendanceStatus[studentId]!['note'] = note;
    studentAttendanceStatus.refresh();
  }

  Future<void> saveAttendance(BuildContext context) async {
    if (!canEditAttendance.value || saving.value) return;

    if (titleTX.text == '') {
      AppSnackbar.error(context, AppHelper.translate('title_is_required'));
      return;
    }
    if (studentAttendanceStatus.values.length < listStudent.length) {
      AppSnackbar.error(context, AppHelper.translate('select_student_attendance_status'));
      return;
    }
    if (selectedSlotNumbers.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('select_at_least_one_slot'));
      return;
    }

    try {
      isLoading.value = true;
      saving.value = true;

      Map<String, dynamic> cleanAttendanceData = {};
      studentAttendanceStatus.forEach((key, value) {
        cleanAttendanceData[key] = {
          'status': value['status'],
          'note': value['note'],
        };
      });

      DocumentReference ref = firestoreRefs.subjectAttendanceRef.doc(attendance?.id);
      SubjectAttendanceModel data = SubjectAttendanceModel(
        id: ref.id,
        title: titleTX.text,
        listStudentId: listStudent.map((element) => element.id!).toSet().toList(),
        classroomId: classroom.id,
        attendanceData: cleanAttendanceData,
        subjectId: subject.id ?? '',
        note: attNoteTX.text,
        teacherId: teacherId,
        dateTime: dateTime.value,
        runningYear: institutionSettingController.schoolSetting.value?.runningYear ?? '',
        slotNumbers: selectedSlotNumbers.toList(),
      );

      await ref.set(data.toFirestore(), SetOptions(merge: true));
      Navigator.pop(context, data);
    } finally {
      isLoading.value = false;
      saving.value = false;
    }
  }

  Future<void> getStudent() async {
    try {
      isLoading.value = true;
      listStudent.value = await UserService.getStudentByClass(classroom.id ?? 'xxx');
      listStudent.sort((a, b) => (a.name?.toLowerCase() ?? '').compareTo(b.name?.toLowerCase() ?? ''));
      if (attendance == null) {
        for (var student in listStudent) {
          studentAttendanceStatus[student.id ?? ''] = {'status': 'present', 'note': '', 'system_status': 'not_set', 'needs_warning': 'false', 'warning_reason': ''};
        }
      }
    } catch (e) {
      debugPrint('Error fetching students: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void initData() async {
    try {
      isLoading.value = true;
      runningYear = institutionSettingController.schoolSetting.value?.runningYear;
      isAdmin.value = user.value?.role == 'admin';

      await getStudent();
      await fetchDayConfigs();
      await fetchTeacherSchedule();

      if (attendance != null) {
        titleTX.text = attendance!.title ?? '';
        attNoteTX.text = attendance!.note ?? '';
        dateTime.value = attendance!.dateTime;

        selectedSlotNumbers.assignAll(attendance!.slotNumbers ?? []);
        selectedSlotNumbers.sort();

        if (attendance!.attendanceData != null && attendance!.attendanceData is Map) {
          studentAttendanceStatus.value = Map<String, Map<String, String>>.from(
            attendance!.attendanceData!.map(
              (key, value) => MapEntry(
                key,
                value is Map
                    ? {'status': value['status']?.toString() ?? 'present', 'note': value['note']?.toString() ?? '', 'system_status': 'not_set', 'needs_warning': 'false', 'warning_reason': ''}
                    : {'status': 'present', 'note': '', 'system_status': 'not_set', 'needs_warning': 'false', 'warning_reason': ''},
              ),
            ),
          );
        }
      } else {
        dateTime.value = Timestamp.fromDate((await AppService.getInternetTime() ?? DateTime.now()));
      }

      await checkCurrentSlot(context);
      await applyAttendanceValidation();
    } catch (e) {
      debugPrint('Error in initData: $e');
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  String timestampToString(Timestamp? timestamp) {
    return AppHelper.dateFormat(timestamp: timestamp ?? Timestamp.now(), format: 'yyyy-MM-dd hh:mm a');
  }

  Widget inputSheet({VoidCallback? onSubmit, required TextEditingController controller, required String title}) => Container(
    constraints: const BoxConstraints(maxWidth: 500),
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(kBorderRadius),
    ),
    margin: EdgeInsets.all(kSpacing),
    padding: const EdgeInsets.all(kSpacing),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: kSpacing * 2,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        TextField(
          style: AppDecoration.inputTextStyle(context),
          decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate('type_here')),
          controller: controller,
          maxLines: 3,
        ),

        Align(
          alignment: Alignment.topRight,
          child: DynamicButton(
            onTap: () async {
              isLoading.value = true;
              if (onSubmit == null) return;
              onSubmit();
              isLoading.value = false;
            },
            isLoading: isLoading.value,
            builder: (isHovered) {
              return Text(
                AppHelper.translate('save'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, color: Colors.white),
              );
            },
          ),
        ),
      ],
    ),
  );
}
