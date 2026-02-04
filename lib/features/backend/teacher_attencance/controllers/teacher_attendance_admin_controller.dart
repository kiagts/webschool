import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/attendance/teacher_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/schedule/teacher_schedule_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

class AdminScheduleEntry {
  final String teacherId;
  final String teacherName;
  final String day;
  final int slotNumber;
  final String classroomId;
  final String classroomName;
  final String subjectId;
  final String subjectName;
  final TimeRange timeRange;
  final bool hasSetAttendance;
  final String? adminAttendanceStatus;
  final String? adminAttendanceNote;
  final String? adminAttendanceDocId;
  final String uniqueKey;
  final bool existsInSubjectAttendance;
  final String date;

  AdminScheduleEntry({
    required this.teacherId,
    required this.teacherName,
    required this.day,
    required this.slotNumber,
    required this.classroomId,
    required this.classroomName,
    required this.subjectId,
    required this.subjectName,
    required this.timeRange,
    required this.hasSetAttendance,
    this.adminAttendanceStatus,
    this.adminAttendanceNote,
    this.adminAttendanceDocId,
    required this.uniqueKey,
    required this.existsInSubjectAttendance,
    required this.date,
  });

  AdminScheduleEntry copyWith({
    String? adminAttendanceStatus,
    String? adminAttendanceNote,
    String? adminAttendanceDocId,
  }) {
    return AdminScheduleEntry(
      teacherId: teacherId,
      teacherName: teacherName,
      day: day,
      slotNumber: slotNumber,
      classroomId: classroomId,
      classroomName: classroomName,
      subjectId: subjectId,
      subjectName: subjectName,
      timeRange: timeRange,
      hasSetAttendance: hasSetAttendance,
      adminAttendanceStatus: adminAttendanceStatus ?? this.adminAttendanceStatus,
      adminAttendanceNote: adminAttendanceNote ?? this.adminAttendanceNote,
      adminAttendanceDocId: adminAttendanceDocId ?? this.adminAttendanceDocId,
      uniqueKey: uniqueKey,
      existsInSubjectAttendance: existsInSubjectAttendance,
      date: date,
    );
  }

  AdminScheduleEntry clearAdminData() {
    return AdminScheduleEntry(
      teacherId: teacherId,
      teacherName: teacherName,
      day: day,
      slotNumber: slotNumber,
      classroomId: classroomId,
      classroomName: classroomName,
      subjectId: subjectId,
      subjectName: subjectName,
      timeRange: timeRange,
      hasSetAttendance: hasSetAttendance,
      adminAttendanceStatus: null,
      adminAttendanceNote: null,
      adminAttendanceDocId: null,
      uniqueKey: uniqueKey,
      existsInSubjectAttendance: existsInSubjectAttendance,
      date: date,
    );
  }
}

class TeacherAttendanceAdminController extends GetxController {
  final firestoreRefs = FirestoreReferences.instance;
  final InstitutionSettingController schoolSettingController = Get.find<InstitutionSettingController>();

  final Rx<DateTime> selectedDate = DateTime.now().obs;
  final RxString selectedDay = ''.obs;
  final RxList<DayConfig> dayConfigs = <DayConfig>[].obs;

  final RxList<String> teachers = <String>[].obs;
  final RxMap<String, String> teacherNames = <String, String>{}.obs;
  final RxMap<String, String> teacherCodes = <String, String>{}.obs;
  final RxMap<String, String> classroomNames = <String, String>{}.obs;
  final RxMap<String, String> subjectNames = <String, String>{}.obs;

  // Loading States
  final RxBool bodyLoading = true.obs; // For Page Load
  final RxBool isLoading = false.obs; // For Save Button

  final RxList<List<AdminScheduleEntry?>> scheduleGrid = <List<AdminScheduleEntry?>>[].obs;
  final RxMap<String, String> teacherAttendanceStatus = <String, String>{}.obs;
  final RxMap<String, String> teacherAttendanceNotes = <String, String>{}.obs;
  final RxMap<String, List<int>> teacherAttendanceSlots = <String, List<int>>{}.obs;

  final Set<String> _pendingDeletions = <String>{};

  final RxString filterStatus = 'All'.obs;

  final RxInt statTotalTeachers = 0.obs;
  final RxInt statTotalPresent = 0.obs;
  final RxInt statTotalAbsent = 0.obs;
  final RxInt statTotalSick = 0.obs;
  final RxInt statTotalPermission = 0.obs;

  String? institutionId;
  String? runningYear;

  @override
  void onInit() {
    super.onInit();
    updateSelectedDay();
    fetchData();
  }

  void updateSelectedDay() {
    final formatter = DateFormat('EEEE', 'en_US');
    selectedDay.value = formatter.format(selectedDate.value);
  }

  void selectDate(DateTime date) {
    selectedDate.value = date;
    updateSelectedDay();
    fetchScheduleForDay();
  }

  int get maxSlots {
    int max = 0;
    for (var config in dayConfigs) {
      if (config.day == selectedDay.value && config.isActive) {
        if (config.slots > max) max = config.slots;
      }
    }
    return max;
  }

  TimeRange getTimeRangeForSlot(int slotNumber) {
    try {
      final dayConfig = dayConfigs.firstWhere((config) => config.day == selectedDay.value && config.isActive);
      dayConfig.ensureTimeRanges();
      if (slotNumber - 1 < dayConfig.timeRanges.length) {
        return dayConfig.timeRanges[slotNumber - 1];
      }
    } catch (e) {
      debugPrint('Error getting time range: $e');
    }
    return TimeRange(startTime: const TimeOfDay(hour: 0, minute: 0), endTime: const TimeOfDay(hour: 0, minute: 0));
  }

  String getEffectiveStatus(AdminScheduleEntry entry) {
    if (entry.adminAttendanceDocId != null) {
      return teacherAttendanceStatus[entry.uniqueKey] ?? 'absent';
    } else if (entry.hasSetAttendance) {
      return 'present';
    } else {
      return 'unmarked';
    }
  }

  List<int> getFilteredTeacherIndices() {
    final indices = <int>[];
    for (int i = 0; i < teachers.length; i++) {
      final hasSlots = scheduleGrid[i].any((element) => element != null);
      if (!hasSlots) continue;

      if (filterStatus.value == 'All') {
        indices.add(i);
      } else {
        final targetStatus = filterStatus.value.toLowerCase();
        final matches = scheduleGrid[i].any((entry) {
          if (entry == null) return false;
          final status = getEffectiveStatus(entry);
          return status == targetStatus;
        });
        if (matches) indices.add(i);
      }
    }
    return indices;
  }

  void calculateStatistics() {
    int tTeachers = 0;
    int tPresent = 0;
    int tAbsent = 0;
    int tSick = 0;
    int tPermission = 0;

    for (var row in scheduleGrid) {
      bool teacherHasSlot = false;
      for (var entry in row) {
        if (entry != null) {
          teacherHasSlot = true;
          final status = getEffectiveStatus(entry);

          if (status == 'present')
            tPresent++;
          else if (status == 'absent')
            tAbsent++;
          else if (status == 'sick')
            tSick++;
          else if (status == 'permission')
            tPermission++;
        }
      }
      if (teacherHasSlot) tTeachers++;
    }

    statTotalTeachers.value = tTeachers;
    statTotalPresent.value = tPresent;
    statTotalAbsent.value = tAbsent;
    statTotalSick.value = tSick;
    statTotalPermission.value = tPermission;
  }

  Future<void> fetchData() async {
    try {
      bodyLoading.value = true;
      runningYear = schoolSettingController.schoolSetting.value?.runningYear;
      institutionId ??= 'default';
      runningYear ??= '2024-2025';

      DocumentSnapshot settingsDoc = await firestoreRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          List<dynamic> configs = data['dayConfigs'];
          dayConfigs.value = configs.map((json) => DayConfig.fromJson(json)).toList();
          for (var config in dayConfigs) {
            config.ensureTimeRanges();
          }
        } else {
          _loadFallbackDayConfigs();
        }
      } else {
        _loadFallbackDayConfigs();
      }

      List<UserModel> teacherData = await UserService.getUserByType('teacher');

      teacherData.sort((a, b) {
        final codeA = a.teacherCode;
        final codeB = b.teacherCode;
        if (codeA == null && codeB == null) return 0;
        if (codeA == null) return 1;
        if (codeB == null) return -1;
        final intA = int.tryParse(codeA);
        final intB = int.tryParse(codeB);
        if (intA != null && intB != null) return intA.compareTo(intB);
        return codeA.toLowerCase().compareTo(codeB.toLowerCase());
      });

      teachers.value = teacherData.map((doc) => doc.id!).toList();
      teacherNames.value = {for (var doc in teacherData) doc.id!: doc.name ?? 'Unknown'};
      teacherCodes.value = {for (var doc in teacherData) doc.id!: doc.teacherCode ?? ''};

      List<ClassroomModel> classroomData = await AcademyService.getClassroom();
      classroomNames.value = {for (var doc in classroomData) doc.id!: doc.name ?? 'Unknown'};

      List<SubjectModel> subjectData = await AcademyService.getSubject('');
      subjectNames.value = {for (var doc in subjectData) doc.id!: doc.name ?? 'Unknown'};

      await fetchScheduleForDay();
    } catch (e) {
      debugPrint('Error fetching admin data: $e');
    } finally {
      bodyLoading.value = false;
    }
  }

  void _loadFallbackDayConfigs() {
    dayConfigs.value = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'].map((day) => DayConfig(day: day)).toList();
    for (var config in dayConfigs) config.ensureTimeRanges();
  }

  Future<void> fetchScheduleForDay() async {
    try {
      bodyLoading.value = true;
      _pendingDeletions.clear();

      final maxSlotsForDay = maxSlots;
      scheduleGrid.value = List.generate(teachers.length, (_) => List.generate(maxSlotsForDay, (__) => null));

      teacherAttendanceStatus.clear();
      teacherAttendanceNotes.clear();
      teacherAttendanceSlots.clear();

      final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate.value);

      QuerySnapshot teacherAttendanceSnapshot = await firestoreRefs.teacherAttendanceRef.where('date', isEqualTo: dateStr).get();
      final adminAttendanceRecords = <String, Map<String, dynamic>>{};

      for (var doc in teacherAttendanceSnapshot.docs) {
        final data = TeacherAttendanceModel.fromFirestore(doc);
        if (data.teacherId == null || data.subjectId == null) continue;

        final teacherId = data.teacherId!;
        final subjectId = data.subjectId!;
        final date = data.date!;
        final slotNumbers = data.slotNumbers ?? [];

        for (var slotNumber in slotNumbers) {
          final uniqueKey = '$teacherId-$subjectId-$date-$slotNumber';
          adminAttendanceRecords[uniqueKey] = {
            'teacherId': teacherId,
            'subjectId': subjectId,
            'date': date,
            'status': data.status,
            'note': data.note,
            'docId': doc.id,
            'slotNumbers': slotNumbers,
          };
        }
      }

      final scheduleSnapshots = await _fetchInBatches('teacherId', teachers, firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot'), {'day': selectedDay.value});

      final Map<String, List<ScheduleSlot>> teacherSchedules = {};
      for (var snapshot in scheduleSnapshots) {
        for (var doc in snapshot.docs) {
          final slot = ScheduleSlot.fromJson(doc.data() as Map<String, dynamic>);
          teacherSchedules.putIfAbsent(slot.teacherId ?? '', () => []).add(slot);
        }
      }

      final dayStart = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day);
      final dayEnd = DateTime(selectedDate.value.year, selectedDate.value.month, selectedDate.value.day, 23, 59, 59);
      final subjectAttendanceSnapshots = await _fetchInBatches('teacher_id', teachers, firestoreRefs.subjectAttendanceRef, {
        'date_time': {'isGreaterThanOrEqualTo': Timestamp.fromDate(dayStart), 'isLessThanOrEqualTo': Timestamp.fromDate(dayEnd)},
      });

      final Map<String, List<int>> subjectAttendanceSlots = {};
      for (var snapshot in subjectAttendanceSnapshots) {
        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final teacherId = data['teacher_id'] as String;
          final subjectId = data['subject_id'] as String;
          final slotNumbers = (data['slot_numbers'] as List<dynamic>?)?.cast<int>() ?? [];
          final key = '$teacherId-$subjectId';
          subjectAttendanceSlots.update(key, (value) => [...value, ...slotNumbers].toSet().toList(), ifAbsent: () => slotNumbers);
        }
      }

      for (int teacherIndex = 0; teacherIndex < teachers.length; teacherIndex++) {
        final teacherId = teachers[teacherIndex];
        final teacherSlots = teacherSchedules[teacherId] ?? [];
        teacherSlots.sort((a, b) => (a.slotNumber ?? 0).compareTo(b.slotNumber ?? 0));

        final dayConfig = dayConfigs.firstWhereOrNull((config) => config.day == selectedDay.value && config.isActive);
        if (dayConfig == null) continue;

        for (var slot in teacherSlots) {
          if (slot.slotNumber == null || slot.classroomId == null || slot.subjectId == null) continue;

          final slotNumber = slot.slotNumber!;
          final classroomId = slot.classroomId!;
          final subjectId = slot.subjectId!;
          final uniqueKey = '$teacherId-$subjectId-$dateStr-$slotNumber';
          final attendanceKey = '$teacherId-$subjectId';

          final hasSetAttendance = subjectAttendanceSlots[attendanceKey]?.contains(slotNumber) ?? false;
          final existsInSubjectAttendance = hasSetAttendance;

          String? adminAttendanceStatus;
          String? adminAttendanceNote;
          String? adminAttendanceDocId;
          List<int> adminSlotNumbers = [];

          final record = adminAttendanceRecords[uniqueKey];
          if (record != null) {
            adminAttendanceStatus = record['status'] as String?;
            adminAttendanceNote = record['note'] as String?;
            adminAttendanceDocId = record['docId'] as String?;
            adminSlotNumbers = (record['slotNumbers'] as List<int>);
          }

          if (adminAttendanceDocId != null) {
            teacherAttendanceStatus[uniqueKey] = adminAttendanceStatus ?? 'absent';
            teacherAttendanceNotes[uniqueKey] = adminAttendanceNote ?? '';
            teacherAttendanceSlots[uniqueKey] = adminSlotNumbers;
          } else if (hasSetAttendance) {
            teacherAttendanceStatus[uniqueKey] = 'present';
            teacherAttendanceNotes[uniqueKey] = '';
            teacherAttendanceSlots[uniqueKey] = [slotNumber];
          }

          final classroomName = classroomNames[classroomId] ?? 'Unknown';
          final subjectName = subjectNames[subjectId] ?? 'Unknown';
          final slotTimeRange = getTimeRangeForSlot(slotNumber);

          if (teacherIndex >= 0 && teacherIndex < teachers.length && slotNumber - 1 < maxSlotsForDay) {
            scheduleGrid[teacherIndex][slotNumber - 1] = AdminScheduleEntry(
              teacherId: teacherId,
              teacherName: teacherNames[teacherId] ?? 'Unknown',
              day: selectedDay.value,
              slotNumber: slotNumber,
              classroomId: classroomId,
              classroomName: classroomName,
              subjectId: subjectId,
              subjectName: subjectName,
              timeRange: slotTimeRange,
              hasSetAttendance: hasSetAttendance,
              adminAttendanceStatus: adminAttendanceStatus,
              adminAttendanceNote: adminAttendanceNote,
              adminAttendanceDocId: adminAttendanceDocId,
              uniqueKey: uniqueKey,
              existsInSubjectAttendance: existsInSubjectAttendance,
              date: dateStr,
            );
          }
        }
      }

      calculateStatistics();
    } catch (e) {
      debugPrint('Error fetching schedule for day: $e');
    } finally {
      bodyLoading.value = false;
    }
  }

  Future<List<QuerySnapshot>> _fetchInBatches(String field, List<String> values, CollectionReference ref, [Map<String, dynamic> additionalFilters = const {}]) async {
    if (values.isEmpty) return [];
    const batchSize = 10;
    final List<QuerySnapshot> results = [];
    for (int i = 0; i < values.length; i += batchSize) {
      final batch = values.sublist(i, i + batchSize > values.length ? values.length : i + batchSize);
      Query query = ref.where(field, whereIn: batch);
      additionalFilters.forEach((key, value) {
        if (value is Map) {
          value.forEach((condition, val) {
            if (condition == 'isEqualTo') query = query.where(key, isEqualTo: val);
            if (condition == 'isGreaterThanOrEqualTo') query = query.where(key, isGreaterThanOrEqualTo: val);
            if (condition == 'isLessThanOrEqualTo') query = query.where(key, isLessThanOrEqualTo: val);
          });
        } else {
          query = query.where(key, isEqualTo: value);
        }
      });
      final snapshot = await query.get();
      results.add(snapshot);
    }
    return results;
  }

  Future<List<Map<String, dynamic>>> getAvailableSlotsForEntry(AdminScheduleEntry entry) async {
    try {
      final allSlots = <Map<String, dynamic>>[];
      final teacherRow = scheduleGrid.firstWhereOrNull((row) => row.isNotEmpty && row.any((e) => e?.teacherId == entry.teacherId));

      if (teacherRow == null) return [];

      final relevantSlots = teacherRow.where((e) => e != null && e.teacherId == entry.teacherId && e.subjectId == entry.subjectId).toList();

      for (var slot in relevantSlots) {
        if (slot == null) continue;

        bool isAlreadyMarkedInOtherRecord = false;
        if (slot.adminAttendanceDocId != null && slot.adminAttendanceDocId != entry.adminAttendanceDocId) {
          isAlreadyMarkedInOtherRecord = true;
        }

        bool isSubjectAttendance = slot.existsInSubjectAttendance;

        if (!isAlreadyMarkedInOtherRecord) {
          allSlots.add({
            'slotNumber': slot.slotNumber,
            'timeRange': slot.timeRange,
            'classroomName': slot.classroomName,
            'isSubjectAttendance': isSubjectAttendance,
          });
        }
      }

      allSlots.sort((a, b) => (a['slotNumber'] as int).compareTo(b['slotNumber'] as int));
      return allSlots;
    } catch (e) {
      return [];
    }
  }

  Future<void> updateTeacherAttendance({
    required String uniqueKey,
    required String teacherId,
    required String subjectId,
    required String classroomId,
    required String status,
    required String note,
    required List<int> slotNumbers,
    required BuildContext context,
    String? existingDocId,
  }) async {
    try {
      final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate.value);
      final docId = existingDocId ?? firestoreRefs.teacherAttendanceRef.doc().id;

      for (var slotNumber in slotNumbers) {
        final slotUniqueKey = '$teacherId-$subjectId-$dateStr-$slotNumber';
        teacherAttendanceStatus[slotUniqueKey] = status;
        teacherAttendanceNotes[slotUniqueKey] = note;
        teacherAttendanceSlots[slotUniqueKey] = slotNumbers;
      }

      for (var i = 0; i < scheduleGrid.length; i++) {
        final row = scheduleGrid[i];
        for (var j = 0; j < row.length; j++) {
          final entry = row[j];
          if (entry != null && entry.teacherId == teacherId && entry.subjectId == subjectId && slotNumbers.contains(entry.slotNumber)) {
            scheduleGrid[i][j] = entry.copyWith(
              adminAttendanceDocId: docId,
              adminAttendanceStatus: status,
              adminAttendanceNote: note,
            );
          }
        }
      }

      scheduleGrid.refresh();
      calculateStatistics();

      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('local_change_saved_click_save_to_commit').toSentenceCase())));
    } catch (e) {
      debugPrint('Error updating local state: $e');
    }
  }

  void autoMarkAttendance(BuildContext context) {
    try {
      int updatedCount = 0;

      for (var i = 0; i < scheduleGrid.length; i++) {
        final row = scheduleGrid[i];
        for (var j = 0; j < row.length; j++) {
          final entry = row[j];
          if (entry == null) continue;

          String? newStatus;
          if (entry.hasSetAttendance) {
            newStatus = 'present';
          } else if (entry.adminAttendanceDocId == null) {
            newStatus = 'absent';
          }

          if (newStatus == null) continue;
          if (entry.adminAttendanceDocId != null && entry.adminAttendanceStatus == newStatus) continue;

          final docId = entry.adminAttendanceDocId ?? firestoreRefs.teacherAttendanceRef.doc().id;
          final uniqueKey = entry.uniqueKey;

          teacherAttendanceStatus[uniqueKey] = newStatus;
          teacherAttendanceNotes[uniqueKey] = 'Auto-marked';
          teacherAttendanceSlots[uniqueKey] = [entry.slotNumber];

          scheduleGrid[i][j] = entry.copyWith(
            adminAttendanceDocId: docId,
            adminAttendanceStatus: newStatus,
            adminAttendanceNote: 'Auto-marked',
          );

          updatedCount++;
        }
      }

      if (updatedCount > 0) {
        scheduleGrid.refresh();
        calculateStatistics();
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("${AppHelper.translate('auto_marked').toSentenceCase()} ($updatedCount). ${AppHelper.translate('click_save_to_commit').toSentenceCase()}")));
      } else {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('no_changes_needed').toSentenceCase())));
      }
    } catch (e) {
      debugPrint("Auto mark error: $e");
    }
  }

  Future<void> resetAttendance(BuildContext context) async {
    try {
      bodyLoading.value = true;
      await fetchScheduleForDay();
      _pendingDeletions.clear();

      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('local_changes_discarded').toSentenceCase())));
    } finally {
      bodyLoading.value = false;
    }
  }

  Future<void> saveAllTeacherAttendance(BuildContext context) async {
    try {
      isLoading.value = true;
      final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate.value);
      final batch = FirebaseFirestore.instance.batch();

      for (final docId in _pendingDeletions) {
        batch.delete(firestoreRefs.teacherAttendanceRef.doc(docId));
      }

      final processedDocIds = <String>{};
      int updatesCount = 0;

      for (var row in scheduleGrid) {
        for (var entry in row) {
          if (entry != null && entry.adminAttendanceDocId != null) {
            final docId = entry.adminAttendanceDocId!;

            if (processedDocIds.contains(docId)) continue;
            processedDocIds.add(docId);

            final uniqueKey = entry.uniqueKey;
            final status = teacherAttendanceStatus[uniqueKey];
            final note = teacherAttendanceNotes[uniqueKey];
            final slotNumbers = teacherAttendanceSlots[uniqueKey];

            if (status != null && slotNumbers != null) {
              final docRef = firestoreRefs.teacherAttendanceRef.doc(docId);
              final teacherAttendance = TeacherAttendanceModel(
                id: docId,
                teacherId: entry.teacherId,
                date: dateStr,
                classroomId: entry.classroomId,
                subjectId: entry.subjectId,
                status: status,
                note: note,
                recordedAt: Timestamp.now(),
                runningYear: schoolSettingController.schoolSetting.value?.runningYear ?? '',
                slotNumbers: slotNumbers,
              );
              batch.set(docRef, teacherAttendance.toFirestore(), SetOptions(merge: true));
              updatesCount++;
            }
          }
        }
      }

      if (updatesCount > 0 || _pendingDeletions.isNotEmpty) {
        await batch.commit();
        _pendingDeletions.clear();
        isLoading.value = false;
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('attendance_synced').toSentenceCase())));
      } else {
        isLoading.value = false;
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('no_changes_to_save').toSentenceCase())));
      }
    } catch (e) {
      debugPrint('Error saving: $e');
      isLoading.value = false;
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('error_saving_attendance').toSentenceCase())));
    }
  }

  Future<void> deleteTeacherAttendance({
    required String docId,
    required String uniqueKey,
    required BuildContext context,
  }) async {
    try {
      _pendingDeletions.add(docId);

      for (var i = 0; i < scheduleGrid.length; i++) {
        for (var j = 0; j < scheduleGrid[i].length; j++) {
          final entry = scheduleGrid[i][j];
          if (entry?.adminAttendanceDocId == docId) {
            scheduleGrid[i][j] = entry!.clearAdminData();
            teacherAttendanceStatus.remove(entry.uniqueKey);
            teacherAttendanceNotes.remove(entry.uniqueKey);
            teacherAttendanceSlots.remove(entry.uniqueKey);
          }
        }
      }
      scheduleGrid.refresh();
      calculateStatistics();

      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('local_delete_click_save').toSentenceCase())));
    } catch (e) {
      debugPrint('Error: $e');
    }
  }
}
