// admin_dashboard_controller.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart'; //[cite: 8]
import 'package:skulhub/reference/firebase_reference.dart';

class AdminDashboardController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();

  InstitutionSettingController? get institutionSettingController {
    if (Get.isRegistered<InstitutionSettingController>()) {
      return Get.find<InstitutionSettingController>();
    }
    return null;
  }

  // State Variables
  final isLoading = true.obs;

  final selectedAttendanceDate = DateTime.now().obs;
  final selectedAttendanceRange = Rxn<DateTimeRange>();

  List<InstitutionAttendanceRecapModel> _cachedRecapList = [];
  final Map<String, ClassroomModel> _classrooms = {};

  // Mapping untuk mengaitkan siswa dengan kelas saat kalkulasi kehadiran harian
  final Map<String, String> _studentToClassroom = {};

  // Summary Stats
  final totalStudents = 0.obs;
  final totalTeachers = 0.obs;
  final totalClassrooms = 0.obs;
  final totalSubjects = 0.obs;

  // Chart Data
  final admissionStatusDistribution = <String, double>{}.obs;

  final studentDemographics = <String, double>{
    'male': 0.0,
    'female': 0.0,
    'unspecified': 0.0,
  }.obs;

  final monthlyAttendanceTrend = <int, Map<String, double>>{}.obs;

  final dailyAttendancePercentage = <String, double>{
    'present': 0.0,
    'late': 0.0,
    'absent': 0.0,
    'sick': 0.0,
    'permission': 0.0,
  }.obs;

  final dailyAttendanceClassroomData = <Map<String, dynamic>>[].obs;

  @override
  void onReady() {
    super.onReady();
    fetchDashboardData();
  }

  void updateSelectedDate(DateTime newDate) async {
    if (newDate.day != selectedAttendanceDate.value.day || newDate.month != selectedAttendanceDate.value.month || newDate.year != selectedAttendanceDate.value.year) {
      selectedAttendanceDate.value = newDate;
      await _fetchDailyAttendance();
    }
  }

  void updateAttendanceFilter(DateTimeRange? range) async {
    selectedAttendanceRange.value = range;
    await _fetchInstitutionAttendanceAnalytics();
  }

  Future<void> fetchDashboardData() async {
    isLoading.value = true;
    final runningYear = institutionSettingController?.schoolSetting.value?.runningYear ?? '2024-2025';

    try {
      await _fetchClassrooms(runningYear);
      await Future.wait([
        _fetchSummaryStats(runningYear),
        _fetchStudentDemographics(),
        _fetchAdmissionStatsWithCount(runningYear),
        _buildStudentClassroomMapping(runningYear),
      ]);
      await Future.wait([
        _fetchInstitutionAttendanceAnalytics(),
        _fetchDailyAttendance(),
      ]);
    } catch (e) {
      debugPrint("Error loading dashboard data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // 🔹 FETCH DEMOGRAFI (MENGGUNAKAN COUNT UNTUK MENCARI SELISIH/UNSPECIFIED)
  Future<void> _fetchStudentDemographics() async {
    try {
      final maleFuture = dbRefs.userRef.where('role', isEqualTo: 'student').where('gender', isEqualTo: 'male').count().get();
      final femaleFuture = dbRefs.userRef.where('role', isEqualTo: 'student').where('gender', isEqualTo: 'female').count().get();
      final totalFuture = dbRefs.userRef.where('role', isEqualTo: 'student').count().get();

      final results = await Future.wait([maleFuture, femaleFuture, totalFuture]);

      final maleCount = results[0].count ?? 0;
      final femaleCount = results[1].count ?? 0;
      final totalCount = results[2].count ?? 0;

      final unspecifiedCount = totalCount - maleCount - femaleCount;

      studentDemographics.value = {
        'male': maleCount.toDouble(),
        'female': femaleCount.toDouble(),
        'unspecified': unspecifiedCount > 0 ? unspecifiedCount.toDouble() : 0.0,
      };
    } catch (e) {
      debugPrint('Error fetching student demographics: $e');
    }
  }

  // 🔹 FETCH ADMISSION BEHAVIOUR (MENGGUNAKAN COUNT SESUAI MODEL ENUM)
  Future<void> _fetchAdmissionStatsWithCount(String runningYear) async {
    try {
      // Menggunakan status yang didefinisikan dalam StudentAdmissionStatus enum[cite: 8]
      final activeFuture = dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').count().get();
      final inactiveFuture = dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'inactive').count().get();
      final graduatedFuture = dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'graduated').count().get();
      final terminatedFuture = dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'terminated').count().get();

      final results = await Future.wait([activeFuture, inactiveFuture, graduatedFuture, terminatedFuture]);

      final Map<String, double> statusCounts = {};
      if ((results[0].count ?? 0) > 0) statusCounts['active'] = (results[0].count ?? 0).toDouble();
      if ((results[1].count ?? 0) > 0) statusCounts['inactive'] = (results[1].count ?? 0).toDouble();
      if ((results[2].count ?? 0) > 0) statusCounts['graduated'] = (results[2].count ?? 0).toDouble();
      if ((results[3].count ?? 0) > 0) statusCounts['terminated'] = (results[3].count ?? 0).toDouble();

      admissionStatusDistribution.value = statusCounts;
    } catch (e) {
      debugPrint('Error fetching admission stats with count: $e');
    }
  }

  // 🔹 BUILD MAPPING ID SISWA KE KELAS UNTUK DAILY ATTENDANCE (Hanya siswa aktif)
  Future<void> _buildStudentClassroomMapping(String runningYear) async {
    try {
      final snapshot = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();

      _studentToClassroom.clear();
      for (var doc in snapshot.docs) {
        final student = StudentAdmissionModel.fromFirestore(doc as DocumentSnapshot<Map<String, dynamic>>); //[cite: 8]
        if (student.userId != null && student.classroomId != null) {
          _studentToClassroom[student.userId!] = student.classroomId!;
        }
      }
    } catch (e) {
      debugPrint('Error building student classroom mapping: $e');
    }
  }

  Future<void> _fetchClassrooms(String runningYear) async {
    try {
      final snapshot = await dbRefs.classroomRef.where('running_year', isEqualTo: runningYear).get();
      _classrooms.clear();
      for (var doc in snapshot.docs) {
        final c = ClassroomModel.fromFirestore(doc);
        if (c.id != null) {
          _classrooms[c.id!] = c;
        }
      }
    } catch (e) {
      debugPrint('Error fetching classroom names: $e');
    }
  }

  Future<void> _fetchSummaryStats(String runningYear) async {
    try {
      final studentQuery = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).count().get();
      totalStudents.value = studentQuery.count ?? 0;

      final teacherQuery = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'teacher').count().get();
      totalTeachers.value = teacherQuery.count ?? 0;

      final classroomQuery = await dbRefs.classroomRef.where('running_year', isEqualTo: runningYear).count().get();
      totalClassrooms.value = classroomQuery.count ?? 0;

      final subjectQuery = await dbRefs.subjectRef.where('running_year', isEqualTo: runningYear).count().get();
      totalSubjects.value = subjectQuery.count ?? 0;
    } catch (e) {
      debugPrint('Error fetching summary stats: $e');
    }
  }

  Future<void> _fetchInstitutionAttendanceAnalytics() async {
    try {
      DateTime startDate;
      DateTime endDate;

      if (selectedAttendanceRange.value != null) {
        startDate = selectedAttendanceRange.value!.start;
        endDate = selectedAttendanceRange.value!.end;
      } else {
        endDate = DateTime.now();
        startDate = endDate.subtract(const Duration(days: 180));
      }

      final startTs = Timestamp.fromDate(DateTime(startDate.year, startDate.month, startDate.day, 0, 0, 0));
      final endTs = Timestamp.fromDate(DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59));

      final snapshot = await dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: startTs).where('date', isLessThanOrEqualTo: endTs).get();

      _cachedRecapList = snapshot.docs.map((doc) => InstitutionAttendanceRecapModel.fromFirestore(doc as DocumentSnapshot<Map<String, dynamic>>)).toList();

      _calculateAttendanceAnalytics();
    } catch (e) {
      debugPrint('Error fetching institution attendance: $e');
    }
  }

  void _calculateAttendanceAnalytics() {
    final Map<int, Map<String, double>> monthlyCounts = {};

    for (var recap in _cachedRecapList) {
      final date = recap.date.toDate();

      if (selectedAttendanceRange.value != null) {
        final start = selectedAttendanceRange.value!.start;
        final end = selectedAttendanceRange.value!.end;
        if (date.isBefore(start) || date.isAfter(end.add(const Duration(days: 1)).subtract(const Duration(milliseconds: 1)))) {
          continue;
        }
      }

      final month = date.month;
      monthlyCounts.putIfAbsent(month, () => {'present': 0.0, 'late': 0.0, 'absent': 0.0, 'sick': 0.0, 'permission': 0.0});

      recap.attendanceData.forEach((studentId, detail) {
        final status = detail.finalStatus.toLowerCase();
        if (status == 'present' || status == 'early') {
          monthlyCounts[month]!['present'] = (monthlyCounts[month]!['present'] ?? 0) + 1;
        } else if (status == 'late') {
          monthlyCounts[month]!['late'] = (monthlyCounts[month]!['late'] ?? 0) + 1;
        } else if (status == 'absent') {
          monthlyCounts[month]!['absent'] = (monthlyCounts[month]!['absent'] ?? 0) + 1;
        } else if (status == 'sick') {
          monthlyCounts[month]!['sick'] = (monthlyCounts[month]!['sick'] ?? 0) + 1;
        } else if (status == 'permission') {
          monthlyCounts[month]!['permission'] = (monthlyCounts[month]!['permission'] ?? 0) + 1;
        }
      });
    }

    monthlyAttendanceTrend.value = monthlyCounts;
  }

  Future<void> _fetchDailyAttendance() async {
    try {
      final selectedDate = selectedAttendanceDate.value;
      final startTs = Timestamp.fromDate(DateTime(selectedDate.year, selectedDate.month, selectedDate.day, 0, 0, 0));
      final endTs = Timestamp.fromDate(DateTime(selectedDate.year, selectedDate.month, selectedDate.day, 23, 59, 59));

      final snapshot = await dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: startTs).where('date', isLessThanOrEqualTo: endTs).get();

      final targetRecaps = snapshot.docs.map((doc) => InstitutionAttendanceRecapModel.fromFirestore(doc as DocumentSnapshot<Map<String, dynamic>>)).toList();

      final Map<String, Map<String, double>> classroomAttendance = {};
      _classrooms.forEach((id, c) {
        classroomAttendance[id] = {'present_or_late': 0.0, 'total': 0.0};
      });

      double overallTotalPresent = 0, overallTotalLate = 0, overallTotalAbsent = 0;
      double overallTotalSick = 0, overallTotalPermission = 0, overallGrandTotal = 0;

      for (var recap in targetRecaps) {
        recap.attendanceData.forEach((studentId, detail) {
          final classId = _studentToClassroom[studentId];
          final status = detail.finalStatus.toLowerCase();

          overallGrandTotal++;
          if (status == 'present' || status == 'early') {
            overallTotalPresent++;
          } else if (status == 'late') {
            overallTotalLate++;
          } else if (status == 'absent') {
            overallTotalAbsent++;
          } else if (status == 'sick') {
            overallTotalSick++;
          } else if (status == 'permission') {
            overallTotalPermission++;
          }

          if (classId != null && classroomAttendance.containsKey(classId)) {
            classroomAttendance[classId]!['total'] = (classroomAttendance[classId]!['total'] ?? 0) + 1;
            if (status == 'present' || status == 'early' || status == 'late') {
              classroomAttendance[classId]!['present_or_late'] = (classroomAttendance[classId]!['present_or_late'] ?? 0) + 1;
            }
          }
        });
      }

      final List<Map<String, dynamic>> classroomDataList = [];
      classroomAttendance.forEach((classId, counts) {
        final c = _classrooms[classId];
        final className = c?.name ?? 'Unknown Class';
        final classCode = c?.code ?? '';

        final total = counts['total'] ?? 0.0;
        final present = counts['present_or_late'] ?? 0.0;

        if (total > 0) {
          classroomDataList.add({
            'classId': classId,
            'className': className,
            'classCode': classCode,
            'presentPercentage': (present / total) * 100,
          });
        }
      });

      classroomDataList.sort((a, b) => a['classCode'].toString().compareTo(b['classCode'].toString()));
      dailyAttendanceClassroomData.value = classroomDataList;

      if (overallGrandTotal > 0) {
        dailyAttendancePercentage.value = {
          'present': (overallTotalPresent / overallGrandTotal) * 100,
          'late': (overallTotalLate / overallGrandTotal) * 100,
          'absent': (overallTotalAbsent / overallGrandTotal) * 100,
          'sick': (overallTotalSick / overallGrandTotal) * 100,
          'permission': (overallTotalPermission / overallGrandTotal) * 100,
        };
      } else {
        dailyAttendancePercentage.value = {'present': 0.0, 'late': 0.0, 'absent': 0.0, 'sick': 0.0, 'permission': 0.0};
      }
    } catch (e) {
      debugPrint('Error fetching daily attendance: $e');
    }
  }
}
