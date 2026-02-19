import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;

// Import your actual models
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';

class SubjectAttendanceStudentReportController extends GetxController {
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  final firestoreRefs = FirestoreReferences.instance;

  String? runningYear;

  // --- Reactive State ---
  final isLoading = false.obs;
  final isFetchingData = false.obs;

  // Filters
  final selectedClassroom = Rxn<ClassroomModel>();
  final selectedSubject = Rxn<SubjectModel>();
  final selectedDateRange = Rxn<drp.DateRange>();

  // Master Data
  final classrooms = <ClassroomModel>[].obs;
  final subjects = <SubjectModel>[].obs;
  final students = <UserModel>[].obs;

  // --- Processed Data for UI ---
  // Structure: Map<StudentId, Map<DateString, List<AttendanceInfo>>>
  final studentAttendanceMap = <String, Map<String, List<AttendanceInfo>>>{}.obs;

  // Structure: Map<StudentId, StudentStats>
  final studentStatsCache = <String, StudentStats>{}.obs;

  // ✅ FIX B: Structure: Map<SubjectId, SubjectGlobalStats>
  final subjectGlobalStats = <String, SubjectGlobalStats>{}.obs;

  final dateHeaders = <DateTime>[].obs;

  // Caches
  final Map<String, String> _subjectIdToCode = {};
  final Map<String, String> _subjectIdToName = {};

  @override
  void onInit() {
    super.onInit();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '';
    _fetchClassrooms();

    final now = DateTime.now();
    selectedDateRange.value = drp.DateRange(now.subtract(const Duration(days: 30)), now);
  }

  // --- Master Data Fetching ---

  Future<void> _fetchClassrooms() async {
    try {
      final list = await AcademyService.getClassroom();
      list.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      classrooms.assignAll(list);
    } catch (e) {
      debugPrint("Error fetching classrooms: $e");
    }
  }

  Future<void> onClassroomChanged(ClassroomModel? val) async {
    if (val == null) return;
    selectedClassroom.value = val;
    selectedSubject.value = null;

    isLoading.value = true;
    try {
      await Future.wait([
        _fetchSubjectsAndMap(val.id ?? ''),
        _fetchStudents(val.id ?? ''),
      ]);

      await generateReport();
    } catch (e) {
      debugPrint("Error loading class data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchSubjectsAndMap(String classroomId) async {
    final list = await AcademyService.getSubjectTAByClass(classId: classroomId);
    list.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
    subjects.assignAll(list);

    _subjectIdToCode.clear();
    _subjectIdToName.clear();
    for (var s in list) {
      if (s.id == null) continue;
      _subjectIdToName[s.id!] = s.name ?? 'Unknown';

      String code = s.code ?? '';
      if (code.isEmpty || code == '-') {
        code = (s.name != null && s.name!.length > 2) ? s.name!.substring(0, 3).toUpperCase() : 'SUB';
      }
      _subjectIdToCode[s.id!] = code;
    }
  }

  Future<void> _fetchStudents(String classroomId) async {
    final list = await UserService.getStudentByClass(classroomId);
    list.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
    students.assignAll(list);
  }

  void onSubjectChanged(SubjectModel? val) {
    selectedSubject.value = val;
    generateReport();
  }

  void setDateRange(drp.DateRange val) {
    selectedDateRange.value = val;
    generateReport();
  }

  // --- Core Logic: Report Generation ---

  Future<void> generateReport() async {
    final classId = selectedClassroom.value?.id;
    final range = selectedDateRange.value;
    if (classId == null || range == null) return;

    isFetchingData.value = true;

    // 1. Prepare Headers (Dates)
    dateHeaders.clear();
    DateTime current = range.start;
    final end = range.end;
    while (current.isBefore(end) || current.isAtSameMomentAs(end)) {
      dateHeaders.add(current);
      current = current.add(const Duration(days: 1));
    }

    // 2. Clear previous data
    studentAttendanceMap.clear();
    studentStatsCache.clear();
    subjectGlobalStats.clear();

    // Initialize stats for all students
    for (var s in students) {
      if (s.id != null) studentStatsCache[s.id!] = StudentStats();
    }

    try {
      Query query = firestoreRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classId).where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(range.start)).where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(range.end.add(const Duration(days: 1))));

      query = query.where('running_year', isEqualTo: runningYear);

      if (selectedSubject.value != null) {
        query = query.where('subject_id', isEqualTo: selectedSubject.value!.id);
      }

      final snapshot = await query.get();

      // Process Batch
      final tempAttendanceMap = <String, Map<String, List<AttendanceInfo>>>{};

      // ✅ FIX B: subjectId keyed map
      final tempSubjectStats = <String, SubjectGlobalStats>{};

      // ✅ Prefill all classroom subjects (or only selected subject if filter applied)
      final List<SubjectModel> subjectSeedList = (selectedSubject.value != null) ? [selectedSubject.value!] : subjects;

      for (final s in subjectSeedList) {
        final sid = s.id;
        if (sid == null || sid.isEmpty) continue;

        final name = _subjectIdToName[sid] ?? s.name ?? 'Unknown';
        final code = _subjectIdToCode[sid] ?? s.code ?? 'SUB';

        tempSubjectStats[sid] = SubjectGlobalStats(
          subjectId: sid,
          subjectName: name,
          subjectCode: code,
        );
      }

      for (var docSnapshot in snapshot.docs) {
        final doc = SubjectAttendanceModel.fromFirestore(docSnapshot);

        final subjId = doc.subjectId ?? '';
        if (subjId.isEmpty) continue;

        final subjName = _subjectIdToName[subjId] ?? 'Unknown';
        final subjCode = _subjectIdToCode[subjId] ?? '??';

        final dateKey = DateFormat('yyyy-MM-dd').format(doc.dateTime?.toDate() ?? DateTime.now());

        // Ensure subject exists even if not in current subject list
        tempSubjectStats.putIfAbsent(
          subjId,
          () => SubjectGlobalStats(
            subjectId: subjId,
            subjectName: subjName,
            subjectCode: subjCode,
          ),
        );

        tempSubjectStats[subjId]!.totalSessions++;

        String slotStr = _parseSlots(doc.slotNumbers);

        if (doc.attendanceData != null) {
          doc.attendanceData!.forEach((studentId, data) {
            // Handle both String "Present" and Map {"status": "Present", "note": "..."}
            String statusRaw = '';
            String? note;

            if (data is Map) {
              statusRaw = data['status']?.toString() ?? '-';
              note = data['note']?.toString();
            } else {
              statusRaw = data.toString();
            }

            final statusShort = _mapStatusToShort(statusRaw);

            tempAttendanceMap.putIfAbsent(studentId, () => {});
            tempAttendanceMap[studentId]!.putIfAbsent(dateKey, () => []);

            tempAttendanceMap[studentId]![dateKey]!.add(
              AttendanceInfo(
                status: statusShort,
                subjectCode: subjCode,
                subjectName: subjName,
                slot: slotStr,
                rawStatus: statusRaw,
                note: note,
                dateTime: doc.dateTime?.toDate(),
              ),
            );

            if (studentStatsCache.containsKey(studentId)) {
              studentStatsCache[studentId]!.increment(statusShort);
            }

            tempSubjectStats[subjId]!.increment(statusShort);
          });
        }
      }

      studentAttendanceMap.assignAll(tempAttendanceMap);
      subjectGlobalStats.assignAll(tempSubjectStats);
    } catch (e) {
      debugPrint("Error generating report: $e");
    } finally {
      isFetchingData.value = false;
    }
  }

  // --- Helpers ---

  String getDateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  String _parseSlots(List<dynamic>? slots) {
    if (slots == null || slots.isEmpty) return '-';
    final sorted = List<int>.from(
      slots.map((e) => int.tryParse(e.toString()) ?? 0),
    )..sort();
    return sorted.join(',');
  }

  String _mapStatusToShort(String raw) {
    final r = raw.toLowerCase();
    if (r == 'present') return 'P';
    if (r == 'absent') return 'A';
    if (r == 'sick') return 'S';
    if (r == 'permission') return 'Pe';
    return '-';
  }

  StudentStats getStudentStats(String studentId) {
    return studentStatsCache[studentId] ?? StudentStats();
  }
}

// --- Logic Models ---

class AttendanceInfo {
  final String status;
  final String subjectCode;
  final String subjectName;
  final String slot;
  final String rawStatus;
  final String? note;
  final DateTime? dateTime;

  AttendanceInfo({
    required this.status,
    required this.subjectCode,
    required this.subjectName,
    required this.slot,
    required this.rawStatus,
    this.note,
    this.dateTime,
  });
}

class StudentStats {
  int present = 0;
  int absent = 0;
  int sick = 0;
  int permission = 0;
  int total = 0;

  void increment(String status) {
    if (status == 'P') {
      present++;
    } else if (status == 'A') {
      absent++;
    } else if (status == 'S') {
      sick++;
    } else if (status == 'Pe') {
      permission++;
    }

    if (status != '-') total++;
  }

  double get percent => total == 0 ? 0.0 : (present / total) * 100;
}

class SubjectGlobalStats {
  final String subjectId; // ✅ ADDED
  final String subjectName;
  final String subjectCode;

  int present = 0;
  int absent = 0;
  int sick = 0;
  int permission = 0;
  int totalSessions = 0;

  SubjectGlobalStats({
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
  });

  void increment(String status) {
    if (status == 'P') {
      present++;
    } else if (status == 'A') {
      absent++;
    } else if (status == 'S') {
      sick++;
    } else if (status == 'Pe') {
      permission++;
    }
  }

  int get totalStudentLog => present + absent + sick + permission;

  double get presencePercentage => totalStudentLog == 0 ? 0.0 : present / totalStudentLog;
}
