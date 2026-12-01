import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_form_screen.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/schedule/academic_schedule_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class SessionTrendPoint {
  final SubjectAttendanceModel attendance;
  final String dateLabel;
  final int present;
  final int sick;
  final int permission;
  final int absent;
  final int totalStudents;

  SessionTrendPoint({
    required this.attendance,
    required this.dateLabel,
    required this.present,
    required this.sick,
    required this.permission,
    required this.absent,
    required this.totalStudents,
  });

  double get presentRate => totalStudents > 0 ? (present / totalStudents) * 100.0 : 0.0;
  int get nonPresentCount => sick + permission + absent;
}

/// Model ringkasan per siswa yang di-cache di memori (O(1) lookup saat render/sort/filter)
class StudentAttendanceMetrics {
  final int present;
  final int absent;
  final int permission;
  final int sick;
  final double rate;
  final List<double> trendPoints;

  const StudentAttendanceMetrics({
    this.present = 0,
    this.absent = 0,
    this.permission = 0,
    this.sick = 0,
    this.rate = 0.0,
    this.trendPoints = const [0.0],
  });
}

class SubjectAttendanceAdminViewController extends GetxController {
  final ClassroomModel classroom;
  SubjectAttendanceAdminViewController({required this.classroom});

  final firestoreRefs = FirestoreReferences.instance;
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();
  Rxn<UserModel> get user => Get.find<UserController>().userData;

  bool get isAdminOrPrincipal {
    final r = user.value?.role ?? '';
    return r == 'admin' || r == 'principal';
  }

  String? runningYear;
  final teachingAssignments = RxList<TeachingAssignmentModel>();
  final subjects = RxList<SubjectModel>();
  final listData = RxList<SubjectAttendanceModel>();
  final selectedSubject = Rxn<SubjectModel>();

  // Date Range Variable
  final selectedDateRange = Rxn<drp.DateRange>();

  final listStudent = RxList<UserModel>();
  final isLoading = RxBool(false);
  final gettingStudent = RxBool(false);
  final index = RxInt(0);
  final teacherSlots = RxList<ScheduleSlot>();
  final dayConfigs = RxList<DayConfig>();
  final canEditSelectedAttendance = RxBool(false);
  final invalidSlotsDetected = RxMap<String, bool>({});

  // --- Interactive UI State (Charts, Search, Filter, Sort) ---
  final selectedChartMode = 0.obs; // 0 = Distribusi Kehadiran (Donut), 1 = Tren per Pertemuan (Bar)
  final touchedPieIndex = (-1).obs;
  final studentSearchQuery = ''.obs;
  final studentFilterMode = 'all'.obs; // 'all' | 'warning' (<75% or has absent) | 'perfect' (100%)
  final studentSortMode = 'name'.obs; // 'name' | 'lowest' | 'highest'

  // --- In-Memory Cache untuk Kecepatan Instan & Penghematan Read Firestore ---
  final Map<String, List<SubjectAttendanceModel>> _subjectAttendanceCache = {};
  Map<String, int> _cachedAggregatedStats = const {
    'present': 0,
    'absent': 0,
    'permission': 0,
    'sick': 0,
    'na': 0,
  };
  List<SessionTrendPoint> _cachedSessionTrendPoints = const [];
  final Map<String, StudentAttendanceMetrics> _cachedStudentMetrics = {};

  String _buildCacheKey(String? subjectId) {
    final range = selectedDateRange.value;
    final rangeKey = range == null ? 'all' : '${DateUtils.dateOnly(range.start).millisecondsSinceEpoch}_${DateUtils.dateOnly(range.end).millisecondsSinceEpoch}';
    return '${subjectId ?? "none"}__$rangeKey';
  }

  @override
  void onReady() {
    super.onReady();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '';
    initData();
  }

  Future<void> initData() async {
    isLoading.value = true;
    try {
      await Future.wait<dynamic>([
        fetchSubjectsTeachingAssignments(),
        fetchDayConfigs(),
        fetchStudents(),
        fetchTeacherSlots(),
      ]);

      // Tidak melakukan auto-select mata pelajaran agar hemat pembacaan awal Firestore
      // dan pengguna dapat memilih mata pelajaran sesuai kebutuhan.
      _recomputeAnalyticsCache();
    } catch (e) {
      debugPrint('Error in SubjectAttendanceAdminViewController.initData: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchTeacherSlots() async {
    if (runningYear == null || runningYear!.isEmpty) return;
    try {
      Query<Map<String, dynamic>> q = firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot').where('classroomId', isEqualTo: classroom.id);
      if (!isAdminOrPrincipal && user.value?.id != null) {
        q = q.where('teacherId', isEqualTo: user.value!.id);
      }
      final snap = await q.get();
      teacherSlots.assignAll(
        snap.docs.map((doc) {
          final mapData = doc.data();
          final s = ScheduleSlot.fromJson(mapData);
          s.slotNumber = mapData['slotNumber'] is int ? mapData['slotNumber'] as int : int.tryParse(mapData['slotNumber']?.toString() ?? '');
          return s;
        }).toList(),
      );
    } catch (e) {
      debugPrint('Error fetching teacher slots: $e');
    }
  }

  /// Mengambil siswa langsung dari `studentAdmissionRef` menggunakan field denormalisasi (`name`, `studentImage`)
  /// untuk menghemat puluhan pembacaan dokumen `users`. Hanya fallback ke `UserService.getStudentByClass` jika nama kosong.
  Future<void> fetchStudents() async {
    gettingStudent.value = true;
    try {
      final String classId = classroom.id ?? '';
      if (classId.isEmpty) return;

      final QuerySnapshot admissionSnap = await firestoreRefs.studentAdmissionRef.where('classroom_id', isEqualTo: classId).where('admission_status', isEqualTo: 'active').get();

      List<UserModel> resolvedStudents = [];

      if (admissionSnap.docs.isNotEmpty) {
        final List<StudentAdmissionModel> admissions = admissionSnap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((adm) => runningYear == null || runningYear!.isEmpty || adm.runningYear == null || adm.runningYear!.isEmpty || adm.runningYear == runningYear).toList();

        if (admissions.isNotEmpty && admissions.every((a) => a.hasDenormalizedProfile)) {
          final Map<String, UserModel> uniqueMap = {};
          for (final adm in admissions) {
            uniqueMap[adm.userId!] = UserModel.fromStudentAdmission(adm);
          }
          resolvedStudents = uniqueMap.values.toList();
        } else {
          resolvedStudents = await UserService.getStudentByClass(classId);
        }
      } else {
        resolvedStudents = await UserService.getStudentByClass(classId);
      }

      resolvedStudents.sort((a, b) => ((a.name ?? '').trim().toLowerCase()).compareTo((b.name ?? '').trim().toLowerCase()));
      listStudent.assignAll(resolvedStudents);
    } catch (e) {
      debugPrint('Error fetching students: $e');
    } finally {
      gettingStudent.value = false;
    }
  }

  /// Menghitung seluruh statistik, tren sesi, dan metrik per siswa dalam 1 kali iterasi O(N x M)
  /// sehingga semua pembacaan UI/chart/filter/sort menjadi O(1) instan tanpa lag.
  void _recomputeAnalyticsCache() {
    int totalPresent = 0;
    int totalAbsent = 0;
    int totalPermission = 0;
    int totalSick = 0;
    int totalNa = 0;

    final int sessionCount = listData.length;
    final int totalStuds = listStudent.length;
    final List<SubjectAttendanceModel> chronological = listData.reversed.toList();

    final Map<String, int> pByStudent = {};
    final Map<String, int> aByStudent = {};
    final Map<String, int> permByStudent = {};
    final Map<String, int> sByStudent = {};
    final Map<String, List<double>> trendByStudent = {};

    for (final student in listStudent) {
      final sid = student.id ?? '';
      pByStudent[sid] = 0;
      aByStudent[sid] = 0;
      permByStudent[sid] = 0;
      sByStudent[sid] = 0;
      trendByStudent[sid] = sessionCount > 0 ? <double>[] : <double>[0.0];
    }

    final List<SessionTrendPoint> points = [];

    for (int sIdx = 0; sIdx < chronological.length; sIdx++) {
      final att = chronological[sIdx];
      final int currentSessionNumber = sIdx + 1;
      int sessionP = 0, sessionS = 0, sessionPerm = 0, sessionA = 0;

      for (final student in listStudent) {
        final sid = student.id ?? '';
        final raw = att.attendanceData?[sid];
        final String st = raw == null ? '' : SubjectAttendanceModel.parseStudentEntry(raw).status;

        switch (st) {
          case 'present':
            totalPresent++;
            sessionP++;
            pByStudent[sid] = (pByStudent[sid] ?? 0) + 1;
            break;
          case 'absent':
          case 'alpha':
            totalAbsent++;
            sessionA++;
            aByStudent[sid] = (aByStudent[sid] ?? 0) + 1;
            break;
          case 'permission':
            totalPermission++;
            sessionPerm++;
            permByStudent[sid] = (permByStudent[sid] ?? 0) + 1;
            break;
          case 'sick':
            totalSick++;
            sessionS++;
            sByStudent[sid] = (sByStudent[sid] ?? 0) + 1;
            break;
          default:
            totalNa++;
            break;
        }

        trendByStudent[sid]!.add((pByStudent[sid] ?? 0) / currentSessionNumber);
      }

      final dt = att.dateTime?.toDate() ?? DateTime.now();
      points.add(
        SessionTrendPoint(
          attendance: att,
          dateLabel: DateFormat('d MMM').format(dt),
          present: sessionP,
          sick: sessionS,
          permission: sessionPerm,
          absent: sessionA,
          totalStudents: totalStuds,
        ),
      );
    }

    _cachedAggregatedStats = {
      'present': totalPresent,
      'absent': totalAbsent,
      'permission': totalPermission,
      'sick': totalSick,
      'na': totalNa,
    };
    _cachedSessionTrendPoints = points;

    _cachedStudentMetrics.clear();
    for (final student in listStudent) {
      final sid = student.id ?? '';
      final int p = pByStudent[sid] ?? 0;
      final int a = aByStudent[sid] ?? 0;
      final int perm = permByStudent[sid] ?? 0;
      final int s = sByStudent[sid] ?? 0;
      final double rate = sessionCount > 0 ? (p / sessionCount) : 0.0;
      _cachedStudentMetrics[sid] = StudentAttendanceMetrics(
        present: p,
        absent: a,
        permission: perm,
        sick: s,
        rate: rate,
        trendPoints: trendByStudent[sid] ?? const [0.0],
      );
    }
  }

  Map<String, int> getAggregatedStats() => _cachedAggregatedStats;

  List<SessionTrendPoint> get sessionTrendPoints => _cachedSessionTrendPoints;

  double getStudentAttendanceRate(String studentId) {
    return _cachedStudentMetrics[studentId]?.rate ?? 0.0;
  }

  int getStudentStatusCount(String studentId, String status) {
    final m = _cachedStudentMetrics[studentId];
    if (m == null) return 0;
    switch (status) {
      case 'present':
        return m.present;
      case 'absent':
      case 'alpha':
        return m.absent;
      case 'permission':
        return m.permission;
      case 'sick':
        return m.sick;
      default:
        return 0;
    }
  }

  List<double> getStudentTrendData(String studentId) {
    return _cachedStudentMetrics[studentId]?.trendPoints ?? const [0.0];
  }

  List<UserModel> get filteredStudents {
    final q = studentSearchQuery.value.trim().toLowerCase();
    final filter = studentFilterMode.value;
    final sort = studentSortMode.value;

    final List<UserModel> result = listStudent.where((s) {
      final sid = s.id ?? '';
      if (q.isNotEmpty && !(s.name ?? '').toLowerCase().contains(q)) {
        return false;
      }
      if (filter == 'warning') {
        final rate = getStudentAttendanceRate(sid);
        final absentCnt = getStudentStatusCount(sid, 'absent');
        return rate < 0.75 || absentCnt > 0;
      }
      if (filter == 'perfect') {
        final rate = getStudentAttendanceRate(sid);
        return rate >= 0.999;
      }
      return true;
    }).toList();

    if (sort == 'lowest') {
      result.sort((a, b) => getStudentAttendanceRate(a.id ?? '').compareTo(getStudentAttendanceRate(b.id ?? '')));
    } else if (sort == 'highest') {
      result.sort((a, b) => getStudentAttendanceRate(b.id ?? '').compareTo(getStudentAttendanceRate(a.id ?? '')));
    } else {
      result.sort((a, b) => ((a.name ?? '').trim().toLowerCase()).compareTo((b.name ?? '').trim().toLowerCase()));
    }

    return result;
  }

  Future<void> fetchSubjectsTeachingAssignments() async {
    final String? teacherId = isAdminOrPrincipal ? null : user.value?.id;
    Query query = firestoreRefs.teachingAssignmentRef;
    if (teacherId != null && teacherId.isNotEmpty) {
      query = query.where('teacher_id', isEqualTo: teacherId);
    }
    query = query.where('classroom_id', isEqualTo: classroom.id ?? 'xxx');
    query = query.where('running_year', isEqualTo: runningYear);
    final QuerySnapshot snapshot = await query.get();

    teachingAssignments.assignAll(
      snapshot.docs.map<TeachingAssignmentModel>((document) => TeachingAssignmentModel.fromFirestore(document)),
    );
    final subjectIds = teachingAssignments.map((e) => e.subjectId).toSet().toList();
    if (subjectIds.isNotEmpty) {
      final fetchedSubjects = await AcademyService.getSubjectByListId(subjectIds);
      fetchedSubjects.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      subjects.assignAll(fetchedSubjects);
    } else {
      subjects.clear();
    }
  }

  Future<void> getAttendance({bool forceRefresh = false}) async {
    if (selectedSubject.value == null) {
      listData.clear();
      _recomputeAnalyticsCache();
      return;
    }

    final String cacheKey = _buildCacheKey(selectedSubject.value!.id);
    if (!forceRefresh && _subjectAttendanceCache.containsKey(cacheKey)) {
      listData.assignAll(_subjectAttendanceCache[cacheKey]!);
      index.value = 0;
      _recomputeAnalyticsCache();
      await validateAllAttendanceSlots();
      return;
    }

    isLoading.value = true;
    index.value = 0;

    try {
      Query query = firestoreRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroom.id).where('subject_id', isEqualTo: selectedSubject.value!.id).where('running_year', isEqualTo: runningYear);

      if (selectedDateRange.value != null) {
        final DateTime start = DateUtils.dateOnly(selectedDateRange.value!.start);
        final DateTime end = DateUtils.dateOnly(selectedDateRange.value!.end).add(const Duration(days: 1));

        query = query.where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(start)).where('date_time', isLessThan: Timestamp.fromDate(end));
      }

      final QuerySnapshot snapshot = await query.get();

      final List<SubjectAttendanceModel> fetched = snapshot.docs.map((doc) => SubjectAttendanceModel.fromFirestore(doc)).toList()..sort((a, b) => (b.dateTime ?? Timestamp.now()).compareTo(a.dateTime ?? Timestamp.now()));

      _subjectAttendanceCache[cacheKey] = List<SubjectAttendanceModel>.from(fetched);
      listData.assignAll(fetched);
      _recomputeAnalyticsCache();

      await validateAllAttendanceSlots();
    } catch (e) {
      debugPrint("Error fetching attendance: $e");
    } finally {
      isLoading.value = false;
    }
  }

  void _syncCacheForCurrentSubject() {
    if (selectedSubject.value == null) return;
    final String cacheKey = _buildCacheKey(selectedSubject.value!.id);
    _subjectAttendanceCache[cacheKey] = List<SubjectAttendanceModel>.from(listData);
  }

  void getToAdd(BuildContext context) async {
    if (selectedSubject.value == null) {
      AppSnackbar.error(context, AppHelper.translate('select_subject').toSentenceCase());
      isLoading.value = false;
      return;
    }
    final String? teacherId = teachingAssignments.firstWhereOrNull((e) => e.subjectId == selectedSubject.value?.id)?.teacherId ?? user.value?.id;
    if (teacherId == null) return;

    final add = await AppRoutes.pushGlobalScreen(
      child: SubjectAttendanceFormScreen(
        classroom: classroom,
        subject: selectedSubject.value!,
        teacherId: teacherId,
        initialStudents: listStudent.toList(),
        initialDayConfigs: dayConfigs.toList(),
        initialTeacherSlots: teacherSlots.toList(),
        existingSubjectAttendances: listData.toList(),
      ),
    );
    if (add is SubjectAttendanceModel) {
      final List<SubjectAttendanceModel> updated = List<SubjectAttendanceModel>.from(listData)..add(add);
      updated.sort((a, b) => (b.dateTime ?? Timestamp.now()).compareTo(a.dateTime ?? Timestamp.now()));
      listData.assignAll(updated);
      _syncCacheForCurrentSubject();
      _recomputeAnalyticsCache();

      final newIdx = listData.indexWhere((element) => element.id == add.id);
      index.value = newIdx != -1 ? newIdx : 0;
      await validateAllAttendanceSlots();
    }
  }

  void getToEdit(BuildContext context) async {
    if (listData.isEmpty || index.value < 0 || index.value >= listData.length) {
      AppSnackbar.error(context, AppHelper.translate('value_is_empty').toSentenceCase());
      isLoading.value = false;
      return;
    }

    final attendance = listData[index.value];
    final String? teacherId = teachingAssignments.firstWhereOrNull((e) => e.subjectId == selectedSubject.value?.id)?.teacherId ?? attendance.teacherId;
    if (teacherId == null) return;

    final edit = await AppRoutes.pushGlobalScreen(
      child: SubjectAttendanceFormScreen(
        classroom: classroom,
        subject: selectedSubject.value!,
        teacherId: teacherId,
        attendance: attendance,
        initialStudents: listStudent.toList(),
        initialDayConfigs: dayConfigs.toList(),
        initialTeacherSlots: teacherSlots.toList(),
        existingSubjectAttendances: listData.toList(),
      ),
    );

    if (edit == 'deleted') {
      listData.removeWhere((att) => att.id == attendance.id);
      invalidSlotsDetected.remove(attendance.id);
      if (index.value >= listData.length) {
        index.value = listData.isNotEmpty ? listData.length - 1 : 0;
      }
      _syncCacheForCurrentSubject();
      _recomputeAnalyticsCache();
      await checkSelectedAttendanceSlot();
      return;
    }

    if (edit is SubjectAttendanceModel) {
      final List<SubjectAttendanceModel> updated = List<SubjectAttendanceModel>.from(listData);
      final editIndex = updated.indexWhere((att) => att.id == edit.id);
      if (editIndex != -1) {
        updated[editIndex] = edit;
      } else {
        updated.add(edit);
      }
      updated.sort((a, b) => (b.dateTime ?? Timestamp.now()).compareTo(a.dateTime ?? Timestamp.now()));
      listData.assignAll(updated);
      _syncCacheForCurrentSubject();
      _recomputeAnalyticsCache();

      final newIdx = listData.indexWhere((element) => element.id == edit.id);
      index.value = newIdx != -1 ? newIdx : 0;
      await validateAllAttendanceSlots();
    }
  }

  Future<Timestamp> getServerTime() async {
    try {
      final result = await AppService.getInternetTime().timeout(const Duration(milliseconds: 1200));
      if (result == null) {
        throw Exception('Failed to parse server time');
      }
      return Timestamp.fromDate(result);
    } catch (e) {
      debugPrint('Error fetching server time: $e');
      return Timestamp.now();
    }
  }

  Future<void> fetchDayConfigs() async {
    if (runningYear == null || runningYear!.isEmpty) return;
    try {
      final DocumentSnapshot settingsDoc = await firestoreRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          final List<dynamic> configs = data['dayConfigs'];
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
    }
  }

  Future<void> validateAllAttendanceSlots() async {
    if (listData.isEmpty) {
      invalidSlotsDetected.clear();
      return;
    }
    final Map<String, bool> nextInvalid = {};
    if (isAdminOrPrincipal || teacherSlots.isEmpty) {
      for (var attendance in listData) {
        nextInvalid[attendance.id!] = false;
      }
      invalidSlotsDetected.assignAll(nextInvalid);
      await checkSelectedAttendanceSlot();
      return;
    }
    for (var attendance in listData) {
      if (attendance.slotNumbers != null && attendance.slotNumbers!.isNotEmpty) {
        final attendanceDate = attendance.dateTime!.toDate();
        final currentDay = DateFormat('EEEE', 'en_US').format(attendanceDate);
        final currentSlotNumbers = attendance.slotNumbers!;
        final validSlots = teacherSlots.where((slot) => slot.day == currentDay && slot.classroomId == attendance.classroomId && slot.subjectId == attendance.subjectId && slot.slotNumber != null && currentSlotNumbers.contains(slot.slotNumber)).map((slot) => slot.slotNumber!).toSet();
        nextInvalid[attendance.id!] = currentSlotNumbers.any((slotNumber) => !validSlots.contains(slotNumber));
      } else {
        nextInvalid[attendance.id!] = false;
      }
    }
    invalidSlotsDetected.assignAll(nextInvalid);
    await checkSelectedAttendanceSlot();
  }

  Future<void> checkSelectedAttendanceSlot() async {
    if (listData.isEmpty || index.value < 0 || index.value >= listData.length) {
      canEditSelectedAttendance.value = false;
      return;
    }
    if (isAdminOrPrincipal || user.value?.role == 'teacher') {
      canEditSelectedAttendance.value = true;
      return;
    }
  }

  void deleteAttendance(BuildContext context, String attendanceId) async {
    if (isLoading.value) return;
    final attendance = listData.firstWhereOrNull((att) => att.id == attendanceId);
    if (attendance == null) return;

    if (!isAdminOrPrincipal && user.value?.id != attendance.teacherId) {
      AppSnackbar.error(context, AppHelper.translate('permission_denied'));
      return;
    }

    isLoading.value = true;
    try {
      await firestoreRefs.subjectAttendanceRef.doc(attendanceId).delete();
      listData.removeWhere((att) => att.id == attendanceId);
      invalidSlotsDetected.remove(attendanceId);
      if (index.value >= listData.length) {
        index.value = listData.isNotEmpty ? listData.length - 1 : 0;
      }
      _syncCacheForCurrentSubject();
      _recomputeAnalyticsCache();
      await checkSelectedAttendanceSlot();
      AppSnackbar.success(context, AppHelper.translate('attendance_deleted').toSentenceCase());
    } catch (e) {
      debugPrint('Error deleting attendance: $e');
      AppSnackbar.error(context, AppHelper.translate('error_deleting_attendance').toSentenceCase());
    } finally {
      isLoading.value = false;
    }
  }

  String getTotalAttendance({required String status, required String studentId}) {
    return getStudentStatusCount(studentId, status).toString();
  }

  String formatSlots(SubjectAttendanceModel attendance, BuildContext context) {
    if (attendance.slotNumbers == null || attendance.slotNumbers!.isEmpty) {
      return '';
    }
    return attendance.slotNumbers!.join(', ');
  }
}
