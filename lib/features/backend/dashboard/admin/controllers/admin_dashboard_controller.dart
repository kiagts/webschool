// admin_dashboard_controller.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
// NOTE: Please verify the paths below are correct for your project structure
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class AdminDashboardController extends GetxController {
  // Initialize your Firestore references
  final dbRefs = Get.find<FirestoreReferences>();

  InstitutionSettingController? get institutionSettingController {
    if (Get.isRegistered<InstitutionSettingController>()) {
      return Get.find<InstitutionSettingController>();
    }
    return null;
  }

  // State Variables
  final isLoading = true.obs;

  // Dynamic Date for Daily Attendance (Bubble Chart)
  final selectedAttendanceDate = DateTime.now().obs;

  // --- NEW: Date Range Filter for Overall Attendance (Radar Chart) ---
  // Null means "All Time" / No Filter
  final selectedAttendanceRange = Rxn<DateTimeRange>();

  // Cache for attendance data to allow local filtering without re-fetching
  List<SubjectAttendanceModel> _cachedAttendanceList = [];

  // Summary Stats
  final totalStudents = 0.obs;
  final totalTeachers = 0.obs;
  final totalClassrooms = 0.obs;
  final totalSubjects = 0.obs;

  // Chart Data
  final admissionStatusDistribution = <String, double>{}.obs;

  // Overall Attendance Distribution (Present, Absent, Sick, Permission)
  final attendanceOverview = <String, double>{
    'Present': 0.0,
    'Absent': 0.0,
    'Sick': 0.0,
    'Permission': 0.0,
  }.obs;

  // Monthly Attendance Trends: Month (1-12) -> Map of Status -> Count
  final monthlyAttendanceTrend = <int, Map<String, double>>{}.obs;

  // Daily Attendance Percentage
  final dailyAttendancePercentage = <String, double>{
    'Present': 0.0,
    'Absent': 0.0,
    'Sick': 0.0,
    'Permission': 0.0,
  }.obs;

  // Daily Attendance by Classroom for Bubble Chart
  final dailyAttendanceClassroomData = <Map<String, dynamic>>[].obs;

  // Helper to map ID to Name
  final Map<String, String> _classroomNames = {};

  @override
  void onReady() {
    super.onReady();
    fetchDashboardData();
  }

  // --- Methods ---

  void updateSelectedDate(DateTime newDate) {
    if (newDate.day != selectedAttendanceDate.value.day || newDate.month != selectedAttendanceDate.value.month || newDate.year != selectedAttendanceDate.value.year) {
      selectedAttendanceDate.value = newDate;
      _fetchDailyAttendance(institutionSettingController?.schoolSetting.value?.runningYear ?? '2024-2025');
    }
  }

  // NEW: Update Date Range Filter
  void updateAttendanceFilter(DateTimeRange? range) {
    selectedAttendanceRange.value = range;
    // Recalculate stats using the cached data and the new filter
    _calculateAttendanceAnalytics();
  }

  Future<void> fetchDashboardData() async {
    isLoading.value = true;
    final runningYear = institutionSettingController?.schoolSetting.value?.runningYear ?? '2024-2025';

    try {
      await _fetchClassroomNames(runningYear);

      await Future.wait([
        _fetchSummaryStats(runningYear),
        _fetchStudentAnalytics(runningYear),
        _fetchAttendanceAnalytics(runningYear),
        _fetchDailyAttendance(runningYear),
      ]);
    } catch (e) {
      debugPrint("Error loading dashboard data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  String _getAttendanceStatus(dynamic rawValue) {
    if (rawValue is Map) {
      final statusMap = Map<String, dynamic>.from(rawValue);
      return statusMap['status'].toString().toLowerCase().trim();
    }
    return rawValue.toString().toLowerCase().trim();
  }

  Future<void> _fetchClassroomNames(String runningYear) async {
    try {
      final snapshot = await dbRefs.classroomRef.where('running_year', isEqualTo: runningYear).get();
      _classroomNames.clear();
      for (var doc in snapshot.docs) {
        final c = ClassroomModel.fromFirestore(doc);
        if (c.id != null && c.name != null) {
          _classroomNames[c.id!] = c.name!;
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

  Future<void> _fetchStudentAnalytics(String runningYear) async {
    try {
      final snapshot = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).get();
      final Map<String, double> statusCounts = {};

      for (var doc in snapshot.docs) {
        final student = StudentAdmissionModel.fromFirestore(doc);
        final status = student.admissionStatus ?? 'Unknown';
        statusCounts[status] = (statusCounts[status] ?? 0) + 1;
      }
      admissionStatusDistribution.value = statusCounts;
    } catch (e) {
      debugPrint('Error fetching student analytics: $e');
    }
  }

  // MODIFIED: Split into Fetch and Calculate
  Future<void> _fetchAttendanceAnalytics(String runningYear) async {
    try {
      // Fetch ALL attendance for the year and cache it
      final snapshot = await dbRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).get();

      _cachedAttendanceList = snapshot.docs.map((doc) => SubjectAttendanceModel.fromFirestore(doc)).toList();

      // Perform initial calculation (with no filter or default filter)
      _calculateAttendanceAnalytics();
    } catch (e) {
      debugPrint('Error fetching attendance analytics: $e');
    }
  }

  // NEW: Calculation Logic with Date Filtering
  void _calculateAttendanceAnalytics() {
    double present = 0;
    double absent = 0;
    double sick = 0;
    double permission = 0;

    final Map<int, Map<String, double>> monthlyCounts = {};

    for (var attendance in _cachedAttendanceList) {
      if (attendance.attendanceData != null && attendance.attendanceData!.isNotEmpty) {
        if (attendance.dateTime != null) {
          final date = attendance.dateTime!.toDate();

          // --- FILTER LOGIC ---
          if (selectedAttendanceRange.value != null) {
            final start = selectedAttendanceRange.value!.start;
            final end = selectedAttendanceRange.value!.end;
            // Check if date is strictly before start or after end
            // We use isBefore/isAfter but normalizing dates might be safer.
            // Assuming date has time, and range might vary.
            // Simplest: Check if date is within the range [start, end]
            // Adjust end to include the full end day if needed, but DateTimeRange typically covers it if constructed well.
            // Here we assume standard compare.
            if (date.isBefore(start) || date.isAfter(end.add(const Duration(days: 1)).subtract(const Duration(milliseconds: 1)))) {
              continue; // Skip this record
            }
          }
          // --------------------

          final month = date.month;
          monthlyCounts.putIfAbsent(month, () => {'Present': 0.0, 'Absent': 0.0, 'Sick': 0.0, 'Permission': 0.0});

          attendance.attendanceData!.forEach((studentId, rawStatus) {
            final status = _getAttendanceStatus(rawStatus);

            if (status == 'present') {
              present++;
              monthlyCounts[month]!['Present'] = (monthlyCounts[month]!['Present'] ?? 0) + 1;
            } else if (status == 'absent') {
              absent++;
              monthlyCounts[month]!['Absent'] = (monthlyCounts[month]!['Absent'] ?? 0) + 1;
            } else if (status == 'sick') {
              sick++;
              monthlyCounts[month]!['Sick'] = (monthlyCounts[month]!['Sick'] ?? 0) + 1;
            } else if (status == 'permission') {
              permission++;
              monthlyCounts[month]!['Permission'] = (monthlyCounts[month]!['Permission'] ?? 0) + 1;
            }
          });
        }
      }
    }

    attendanceOverview.value = {
      'Present': present,
      'Absent': absent,
      'Sick': sick,
      'Permission': permission,
    };

    monthlyAttendanceTrend.value = monthlyCounts;
  }

  Future<void> _fetchDailyAttendance(String runningYear) async {
    try {
      final selectedDate = selectedAttendanceDate.value;
      final startOfDay = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
      final endOfDay = DateTime(selectedDate.year, selectedDate.month, selectedDate.day, 23, 59, 59);

      final allClassroomSnapshot = await dbRefs.classroomRef.where('running_year', isEqualTo: runningYear).get();
      final Map<String, String> allClassroomsMap = {};
      final Map<String, Map<String, double>> classroomAttendance = {};

      for (var doc in allClassroomSnapshot.docs) {
        final c = ClassroomModel.fromFirestore(doc);
        if (c.id != null && c.name != null) {
          allClassroomsMap[c.id!] = c.name!;
          classroomAttendance[c.id!] = {'present': 0.0, 'total': 0.0};
        }
      }

      final attendanceSnapshot = await dbRefs.subjectAttendanceRef.where('running_year', isEqualTo: runningYear).where('date_time', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay)).where('date_time', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay)).get();

      double overallTotalPresent = 0;
      double overallTotalAbsent = 0;
      double overallTotalSick = 0;
      double overallTotalPermission = 0;
      double overallGrandTotal = 0;

      for (var doc in attendanceSnapshot.docs) {
        final attendance = SubjectAttendanceModel.fromFirestore(doc);
        final classId = attendance.classroomId;

        if (classId == null || attendance.attendanceData == null || !allClassroomsMap.containsKey(classId)) continue;

        attendance.attendanceData!.forEach((k, rawStatus) {
          final status = _getAttendanceStatus(rawStatus);

          overallGrandTotal++;
          classroomAttendance[classId]!['total'] = (classroomAttendance[classId]!['total'] ?? 0) + 1;

          if (status == 'present') {
            overallTotalPresent++;
            classroomAttendance[classId]!['present'] = (classroomAttendance[classId]!['present'] ?? 0) + 1;
          } else if (status == 'absent') {
            overallTotalAbsent++;
          } else if (status == 'sick') {
            overallTotalSick++;
          } else if (status == 'permission') {
            overallTotalPermission++;
          }
        });
      }

      final List<Map<String, dynamic>> classroomDataList = [];
      classroomAttendance.forEach((classId, counts) {
        final className = allClassroomsMap[classId] ?? 'Unknown Class';
        final total = counts['total'] ?? 0.0;
        final present = counts['present'] ?? 0.0;

        final presentPercentage = total > 0 ? (present / total) * 100 : 0.0;

        classroomDataList.add({
          'classId': classId,
          'className': className,
          'presentPercentage': presentPercentage,
          'totalStudents': total.toInt(),
        });
      });
      dailyAttendanceClassroomData.value = classroomDataList;

      if (overallGrandTotal > 0) {
        dailyAttendancePercentage.value = {
          'Present': (overallTotalPresent / overallGrandTotal) * 100,
          'Absent': (overallTotalAbsent / overallGrandTotal) * 100,
          'Sick': (overallTotalSick / overallGrandTotal) * 100,
          'Permission': (overallTotalPermission / overallGrandTotal) * 100,
        };
      } else {
        dailyAttendancePercentage.value = {'Present': 0.0, 'Absent': 0.0, 'Sick': 0.0, 'Permission': 0.0};
      }
    } catch (e) {
      dailyAttendanceClassroomData.value = [];
      dailyAttendancePercentage.value = {'Present': 0.0, 'Absent': 0.0, 'Sick': 0.0, 'Permission': 0.0};
      debugPrint('Error fetching daily attendance: $e');
    }
  }
}
