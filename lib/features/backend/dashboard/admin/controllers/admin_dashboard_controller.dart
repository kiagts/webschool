// admin_dashboard_controller.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class AdminDashboardController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();

  InstitutionSettingController? get institutionSettingController {
    if (Get.isRegistered<InstitutionSettingController>()) {
      return Get.find<InstitutionSettingController>();
    }
    return null;
  }

  // --- UI & Loading State (Mengacu pada PrincipalDashboardController) ---
  final isLoading = true.obs;
  // 0: Tren Harian (Stacked/Spline), 1: Akumulasi Bulanan
  final activeAttendanceTab = 0.obs;
  // 0: Demografi Gender, 1: Status Admisi
  final activeProfileTab = 0.obs;
  // false: Stacked Bar, true: Smooth Spline Area
  final isSplineTrendMode = false.obs;

  // --- Filter Waktu ---
  final selectedAttendanceDate = DateTime.now().obs; // Untuk Chart Harian
  final selectedAttendanceMonth =
      DateTime.now().obs; // Untuk Chart Bulanan & Overall

  // --- Internal Cache ---
  List<InstitutionAttendanceRecapModel> _cachedRecapList = [];
  final Map<String, ClassroomModel> _classrooms = {};
  final Map<String, String> _studentToClassroom = {};

  // --- Summary KPI Stats ---
  final totalStudents = 0.obs;
  final totalTeachers = 0.obs;
  final totalClassrooms = 0.obs;
  final totalSubjects = 0.obs;

  // --- Distribusi & Demografi Siswa ---
  final admissionStatusDistribution = <String, double>{}.obs;

  final studentDemographics = <String, double>{
    'male': 0.0,
    'female': 0.0,
    'unspecified': 0.0,
  }.obs;

  // --- Analitik Kehadiran Bulanan ---
  final attendanceOverview = <String, double>{
    'present': 0.0,
    'late': 0.0,
    'absent': 0.0,
    'sick': 0.0,
    'permission': 0.0,
  }.obs;

  // Data tren harian di dalam bulan terpilih (Key: Tanggal 1-31)
  final monthlyAttendanceTrend = <int, Map<String, double>>{}.obs;

  // --- Analitik Kehadiran Harian ---
  final dailyAttendancePercentage = <String, double>{
    'present': 0.0,
    'late': 0.0,
    'absent': 0.0,
    'sick': 0.0,
    'permission': 0.0,
  }.obs;

  final dailyAttendanceClassroomData = <Map<String, dynamic>>[].obs;

  // --- Executive Computed Getters (One-Stop Insights) ---

  String get runningYear =>
      institutionSettingController?.schoolSetting.value?.runningYear ??
          '2024-2025';

  String get studentTeacherRatioText {
    if (totalTeachers.value <= 0) {
      return AppHelper.translate("educators_label");
    }
    final ratio = (totalStudents.value / totalTeachers.value).round();
    return '${AppHelper.translate("ratio_short")} 1 : $ratio';
  }

  String get averageClassSizeText {
    if (totalClassrooms.value <= 0) {
      return AppHelper.translate("learning_rooms_label");
    }
    final avg = (totalStudents.value / totalClassrooms.value).round();
    return '~$avg ${AppHelper.translate("students_per_class_short")}';
  }

  String get activeStudentsBadgeText {
    final active = (admissionStatusDistribution['active'] ?? 0).toInt();
    if (active <= 0) return AppHelper.translate("registered_students_label");
    return '$active ${AppHelper.translate("active_status")}';
  }

  String get curriculumBadgeText {
    if (totalClassrooms.value <= 0) {
      return AppHelper.translate("active_curriculum_label");
    }
    return '${AppHelper.translate("academic_year_short")} $runningYear';
  }

  double get dailyPresentAndLateRate {
    final present = dailyAttendancePercentage['present'] ?? 0.0;
    final lateCount = dailyAttendancePercentage['late'] ?? 0.0;
    return (present + lateCount).clamp(0.0, 100.0);
  }

  double get monthlyPresentAndLateRate {
    final present = attendanceOverview['present'] ?? 0.0;
    final lateCount = attendanceOverview['late'] ?? 0.0;
    final total = attendanceOverview.values.fold(0.0, (sum, val) => sum + val);
    if (total <= 0) return 0.0;
    return ((present + lateCount) / total * 100).clamp(0.0, 100.0);
  }

  double get monthlyTotalRecords {
    return attendanceOverview.values.fold(0.0, (sum, val) => sum + val);
  }

  Map<String, dynamic>? get highestAttendanceClass {
    if (dailyAttendanceClassroomData.isEmpty) return null;
    return dailyAttendanceClassroomData.reduce((a, b) {
      final aVal = double.tryParse(a['presentPercentage'].toString()) ?? 0.0;
      final bVal = double.tryParse(b['presentPercentage'].toString()) ?? 0.0;
      return aVal >= bVal ? a : b;
    });
  }

  Map<String, dynamic>? get lowestAttendanceClass {
    if (dailyAttendanceClassroomData.isEmpty) return null;
    return dailyAttendanceClassroomData.reduce((a, b) {
      final aVal = double.tryParse(a['presentPercentage'].toString()) ?? 0.0;
      final bVal = double.tryParse(b['presentPercentage'].toString()) ?? 0.0;
      return aVal <= bVal ? a : b;
    });
  }

  int get lowAttendanceClassCount {
    return dailyAttendanceClassroomData.where((c) {
      final val = double.tryParse(c['presentPercentage'].toString()) ?? 0.0;
      return val < 80.0;
    }).length;
  }

  @override
  void onReady() {
    super.onReady();
    fetchDashboardData();
  }

  void setAttendanceTab(int index) {
    activeAttendanceTab.value = index;
  }

  void setProfileTab(int index) {
    activeProfileTab.value = index;
  }

  void toggleTrendMode() {
    isSplineTrendMode.value = !isSplineTrendMode.value;
  }

  Future<void> updateSelectedDate(DateTime newDate) async {
    final current = selectedAttendanceDate.value;
    if (newDate.day != current.day ||
        newDate.month != current.month ||
        newDate.year != current.year) {
      selectedAttendanceDate.value = newDate;
      await _fetchDailyAttendance();
    }
  }

  Future<void> updateAttendanceMonth(DateTime newMonth) async {
    selectedAttendanceMonth.value = newMonth;
    await _fetchInstitutionAttendanceAnalytics();
  }

  Future<void> fetchDashboardData() async {
    isLoading.value = true;
    final currentRunningYear = runningYear;

    try {
      await _fetchClassrooms(currentRunningYear);
      await Future.wait([
        _fetchSummaryStats(currentRunningYear),
        _fetchStudentDemographics(),
        _fetchAdmissionStatsWithCount(currentRunningYear),
        _buildStudentClassroomMapping(currentRunningYear),
      ]);
      await Future.wait([
        _fetchInstitutionAttendanceAnalytics(),
        _fetchDailyAttendance(),
      ]);
    } catch (e) {
      debugPrint("Error loading admin dashboard data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchSummaryStats(String currentRunningYear) async {
    try {
      final studentQuery = dbRefs.studentAdmissionRef
          .where('running_year', isEqualTo: currentRunningYear)
          .count()
          .get();
      final teacherQuery = dbRefs.userRef
          .where('schoolId', isEqualTo: dbRefs.schoolId.value)
          .where('role', isEqualTo: 'teacher')
          .count()
          .get();
      final classroomQuery = dbRefs.classroomRef
          .where('running_year', isEqualTo: currentRunningYear)
          .count()
          .get();
      final subjectQuery = dbRefs.subjectRef
          .where('running_year', isEqualTo: currentRunningYear)
          .count()
          .get();

      final results = await Future.wait([
        studentQuery,
        teacherQuery,
        classroomQuery,
        subjectQuery,
      ]);

      totalStudents.value = results[0].count ?? 0;
      totalTeachers.value = results[1].count ?? 0;
      totalClassrooms.value = results[2].count ?? 0;
      totalSubjects.value = results[3].count ?? 0;
    } catch (e) {
      debugPrint('Error fetching summary stats: $e');
    }
  }

  Future<void> _fetchStudentDemographics() async {
    try {
      final maleFuture = dbRefs.userRef
          .where('schoolId', isEqualTo: dbRefs.schoolId.value)
          .where('role', isEqualTo: 'student')
          .where('gender', isEqualTo: 'male')
          .count()
          .get();
      final femaleFuture = dbRefs.userRef
          .where('schoolId', isEqualTo: dbRefs.schoolId.value)
          .where('role', isEqualTo: 'student')
          .where('gender', isEqualTo: 'female')
          .count()
          .get();
      final totalFuture = dbRefs.userRef
          .where('schoolId', isEqualTo: dbRefs.schoolId.value)
          .where('role', isEqualTo: 'student')
          .count()
          .get();

      final results =
      await Future.wait([maleFuture, femaleFuture, totalFuture]);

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

  Future<void> _fetchAdmissionStatsWithCount(String currentRunningYear) async {
    try {
      final statuses = ['active', 'inactive', 'graduated', 'terminated'];
      final futures = statuses.map(
            (status) => dbRefs.studentAdmissionRef
            .where('running_year', isEqualTo: currentRunningYear)
            .where('admission_status', isEqualTo: status)
            .count()
            .get(),
      );

      final results = await Future.wait(futures);
      final Map<String, double> statusCounts = {};

      for (int i = 0; i < statuses.length; i++) {
        final count = results[i].count ?? 0;
        if (count > 0) {
          statusCounts[statuses[i]] = count.toDouble();
        }
      }

      admissionStatusDistribution.value = statusCounts;
    } catch (e) {
      debugPrint('Error fetching admission stats: $e');
    }
  }

  Future<void> _fetchClassrooms(String currentRunningYear) async {
    try {
      final snapshot = await dbRefs.classroomRef
          .where('running_year', isEqualTo: currentRunningYear)
          .get();
      _classrooms.clear();
      for (var doc in snapshot.docs) {
        final c = ClassroomModel.fromFirestore(doc);
        if (c.id != null) {
          _classrooms[c.id!] = c;
        }
      }
    } catch (e) {
      debugPrint('Error fetching classrooms: $e');
    }
  }

  Future<void> _buildStudentClassroomMapping(String currentRunningYear) async {
    try {
      final snapshot = await dbRefs.studentAdmissionRef
          .where('running_year', isEqualTo: currentRunningYear)
          .where('admission_status', isEqualTo: 'active')
          .get();

      _studentToClassroom.clear();
      for (var doc in snapshot.docs) {
        final student = StudentAdmissionModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        );
        if (student.userId != null && student.classroomId != null) {
          _studentToClassroom[student.userId!] = student.classroomId!;
        }
      }
    } catch (e) {
      debugPrint('Error building student classroom mapping: $e');
    }
  }

  Future<void> _fetchInstitutionAttendanceAnalytics() async {
    try {
      final year = selectedAttendanceMonth.value.year;
      final month = selectedAttendanceMonth.value.month;

      final startTs = Timestamp.fromDate(DateTime(year, month, 1, 0, 0, 0));
      final lastDay = DateTime(year, month + 1, 0).day;
      final endTs =
      Timestamp.fromDate(DateTime(year, month, lastDay, 23, 59, 59));

      final snapshot = await dbRefs.institutionAttendanceRecapRef
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThanOrEqualTo: endTs)
          .get();

      _cachedRecapList = snapshot.docs
          .map(
            (doc) => InstitutionAttendanceRecapModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        ),
      )
          .toList();

      _calculateAttendanceAnalytics();
    } catch (e) {
      debugPrint('Error fetching institution attendance analytics: $e');
    }
  }

  void _calculateAttendanceAnalytics() {
    double present = 0, lateCount = 0, absent = 0, sick = 0, permission = 0;
    final Map<int, Map<String, double>> dailyCounts = {};

    for (var recap in _cachedRecapList) {
      final day = recap.date.toDate().day;

      dailyCounts.putIfAbsent(
        day,
            () => {
          'present': 0.0,
          'late': 0.0,
          'absent': 0.0,
          'sick': 0.0,
          'permission': 0.0,
        },
      );

      recap.attendanceData.forEach((studentId, detail) {
        final status = detail.finalStatus.toLowerCase();
        if (status == 'present' || status == 'early') {
          present++;
          dailyCounts[day]!['present'] =
              (dailyCounts[day]!['present'] ?? 0) + 1;
        } else if (status == 'late') {
          lateCount++;
          dailyCounts[day]!['late'] = (dailyCounts[day]!['late'] ?? 0) + 1;
        } else if (status == 'absent') {
          absent++;
          dailyCounts[day]!['absent'] = (dailyCounts[day]!['absent'] ?? 0) + 1;
        } else if (status == 'sick') {
          sick++;
          dailyCounts[day]!['sick'] = (dailyCounts[day]!['sick'] ?? 0) + 1;
        } else if (status == 'permission') {
          permission++;
          dailyCounts[day]!['permission'] =
              (dailyCounts[day]!['permission'] ?? 0) + 1;
        }
      });
    }

    attendanceOverview.value = {
      'present': present,
      'late': lateCount,
      'absent': absent,
      'sick': sick,
      'permission': permission,
    };
    monthlyAttendanceTrend.value = dailyCounts;
  }

  Future<void> _fetchDailyAttendance() async {
    try {
      final selectedDate = selectedAttendanceDate.value;
      final startTs = Timestamp.fromDate(
        DateTime(selectedDate.year, selectedDate.month, selectedDate.day, 0, 0, 0),
      );
      final endTs = Timestamp.fromDate(
        DateTime(
          selectedDate.year,
          selectedDate.month,
          selectedDate.day,
          23,
          59,
          59,
        ),
      );

      final snapshot = await dbRefs.institutionAttendanceRecapRef
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThanOrEqualTo: endTs)
          .get();

      final targetRecaps = snapshot.docs
          .map(
            (doc) => InstitutionAttendanceRecapModel.fromFirestore(
          doc as DocumentSnapshot<Map<String, dynamic>>,
        ),
      )
          .toList();

      final Map<String, Map<String, double>> classroomAttendance = {};
      _classrooms.forEach((id, _) {
        classroomAttendance[id] = {'present_or_late': 0.0, 'total': 0.0};
      });

      double overallPresent = 0,
          overallLate = 0,
          overallAbsent = 0,
          overallSick = 0,
          overallPermission = 0,
          overallGrandTotal = 0;

      for (var recap in targetRecaps) {
        recap.attendanceData.forEach((studentId, detail) {
          final classId = _studentToClassroom[studentId];
          final status = detail.finalStatus.toLowerCase();

          overallGrandTotal++;
          if (status == 'present' || status == 'early') {
            overallPresent++;
          } else if (status == 'late') {
            overallLate++;
          } else if (status == 'absent') {
            overallAbsent++;
          } else if (status == 'sick') {
            overallSick++;
          } else if (status == 'permission') {
            overallPermission++;
          }

          if (classId != null && classroomAttendance.containsKey(classId)) {
            classroomAttendance[classId]!['total'] =
                (classroomAttendance[classId]!['total'] ?? 0) + 1;
            if (status == 'present' || status == 'early' || status == 'late') {
              classroomAttendance[classId]!['present_or_late'] =
                  (classroomAttendance[classId]!['present_or_late'] ?? 0) + 1;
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

      classroomDataList.sort(
            (a, b) => a['classCode'].toString().compareTo(b['classCode'].toString()),
      );
      dailyAttendanceClassroomData.value = classroomDataList;

      if (overallGrandTotal > 0) {
        dailyAttendancePercentage.value = {
          'present': (overallPresent / overallGrandTotal) * 100,
          'late': (overallLate / overallGrandTotal) * 100,
          'absent': (overallAbsent / overallGrandTotal) * 100,
          'sick': (overallSick / overallGrandTotal) * 100,
          'permission': (overallPermission / overallGrandTotal) * 100,
        };
      } else {
        dailyAttendancePercentage.value = {
          'present': 0.0,
          'late': 0.0,
          'absent': 0.0,
          'sick': 0.0,
          'permission': 0.0,
        };
      }
    } catch (e) {
      debugPrint('Error fetching daily attendance: $e');
    }
  }
}