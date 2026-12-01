import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/institution_attendance_recap_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';

// --- DATA CLASS UNTUK RIWAYAT PER SESI ---
class SessionAttendanceDetail {
  final DateTime date;
  final String title;
  final String type;
  final String finalStatus;
  final String? notes;
  final DateTime? inTime;
  final DateTime? outTime;
  final Map<String, SlotAttendanceDetail>? slots;
  final Map<String, ClassSlotMetadata>? slotMetadata;

  SessionAttendanceDetail({
    required this.date,
    required this.title,
    required this.type,
    required this.finalStatus,
    this.notes,
    this.inTime,
    this.outTime,
    this.slots,
    this.slotMetadata,
  });
}

// --- STRUKTUR STATISTIK PER SISWA (Dengan History & Slot Stats) ---
class StudentInstStats {
  // Global Stats
  int present = 0;
  int early = 0;
  int late = 0;
  int lateAndEarly = 0;
  int sick = 0;
  int permit = 0;
  int absent = 0;
  int totalSessions = 0;

  // Slot Stats
  int slotPresent = 0;
  int slotSick = 0;
  int slotPermit = 0;
  int slotAbsent = 0;

  List<SessionAttendanceDetail> history = [];

  void incrementGlobal(String finalStatus) {
    if (finalStatus == 'present') {
      present++;
    } else if (finalStatus == 'early') {
      early++;
    } else if (finalStatus == 'late') {
      late++;
    } else if (finalStatus == 'late_and_early') {
      lateAndEarly++;
    } else if (finalStatus == 'sick') {
      sick++;
    } else if (finalStatus == 'permission') {
      permit++;
    } else if (finalStatus == 'absent') {
      absent++;
    }

    if (finalStatus != 'none' && finalStatus != '-') {
      totalSessions++;
    }
  }

  void incrementSlot(String status) {
    if (status == 'present' || status == 'late' || status == 'early' || status == 'late_and_early') {
      slotPresent++;
    } else if (status == 'sick') {
      slotSick++;
    } else if (status == 'permission') {
      slotPermit++;
    } else if (status == 'absent') {
      slotAbsent++;
    }
  }

  int get totalSlots => slotPresent + slotSick + slotPermit + slotAbsent;

  int get totalLateCombined => late + lateAndEarly;

  int get totalEarlyCombined => early + lateAndEarly;

  double get percent => totalSessions == 0 ? 0.0 : ((present + early + late + lateAndEarly) / totalSessions) * 100;

  double get slotPercent => totalSlots == 0 ? 0.0 : (slotPresent / totalSlots) * 100;

  /// Skor kedisiplinan gabungan (0 - 100) untuk peringkat Siswa Rajin
  double get diligenceScore {
    if (totalSessions == 0 && totalSlots == 0) return 0.0;
    final double exactPresentRate = totalSessions > 0 ? (present / totalSessions) * 100 : 100.0;
    final double slotRate = totalSlots > 0 ? slotPercent : exactPresentRate;
    final double penalty = (absent * 12.0) + (slotAbsent * 3.0) + (totalLateCombined * 2.5);
    return (exactPresentRate * 0.55 + slotRate * 0.45 - penalty).clamp(0.0, 100.0);
  }

  /// Skor indeks bolos/rawan untuk mengurutkan siswa yang paling butuh pembinaan
  double get truancyScore {
    return (absent * 10.0) + (slotAbsent * 2.5) + (totalLateCombined * 1.5) + (totalEarlyCombined * 1.0);
  }

  /// Kode singkat 1 huruf untuk status slot:
  /// P = Present (Hadir), I = Izin (Permission), S = Sakit (Sick), A = Absent (Alpa)
  static String toSlotCode(String rawStatus) {
    switch (rawStatus) {
      case 'present':
      case 'late':
      case 'early':
      case 'late_and_early':
        return 'P';
      case 'permission':
        return 'I';
      case 'sick':
        return 'S';
      case 'absent':
        return 'A';
      default:
        return '-';
    }
  }

  /// Merangkum khusus ketidak-hadiran (selain Present: I, S, A) per jam pelajaran untuk kolom J1..JN di PDF
  /// agar sel J1..JN tetap ringkas, tidak penuh, dan mudah memindai jam pelajaran yang bermasalah.
  String summarizeSlotNonPresentOnly(int slotNum) {
    int i = 0, s = 0, a = 0;

    for (final sess in history) {
      final sd = sess.slots?[slotNum.toString()];
      if (sd == null) continue;
      final eff = (sd.status == 'none' || sd.status == 'not_set' || sd.status.trim().isEmpty) ? sess.finalStatus : sd.status;
      final code = toSlotCode(eff);
      if (code == 'I') {
        i++;
      } else if (code == 'S') {
        s++;
      } else if (code == 'A') {
        a++;
      }
    }

    if (i == 0 && s == 0 && a == 0) return '-';

    final parts = <String>[
      if (i > 0) '${i}I',
      if (s > 0) '${s}S',
      if (a > 0) '${a}A',
    ];
    return parts.join(',');
  }

  /// Menghasilkan format slot per tanggal untuk Excel sesuai permintaan:
  /// contoh: "1A,2I,4P,5P"
  String formatSlotsForDateKey(String dateKey) {
    final matchingSessions = history.where((h) => DateFormat('yyyy-MM-dd').format(h.date) == dateKey).toList();
    if (matchingSessions.isEmpty) return '-';

    final List<String> sessionStrings = [];
    for (final sess in matchingSessions) {
      if (sess.slots == null || sess.slots!.isEmpty) continue;
      final sortedSlots = sess.slots!.values.toList()..sort((a, b) => a.slotNumber.compareTo(b.slotNumber));

      final List<String> codes = [];
      for (final sl in sortedSlots) {
        final eff = (sl.status == 'none' || sl.status == 'not_set' || sl.status.trim().isEmpty) ? sess.finalStatus : sl.status;
        final code = toSlotCode(eff);
        if (code != '-') {
          codes.add('${sl.slotNumber}$code');
        }
      }
      if (codes.isNotEmpty) {
        sessionStrings.add(codes.join(','));
      }
    }

    return sessionStrings.isEmpty ? '-' : sessionStrings.join(' | ');
  }
}

/// Ringkasan rata-rata & akumulasi per kelas
class ClassGroupReportSummary {
  final String className;
  final int studentCount;
  final int totalPresent;
  final int totalEarly;
  final int totalLate;
  final int totalLateAndEarly;
  final int totalPermit;
  final int totalSick;
  final int totalAbsent;
  final int totalSlotPresent;
  final int totalSlotPermit;
  final int totalSlotSick;
  final int totalSlotAbsent;
  final double avgDailyPercent;
  final double avgSlotPercent;
  final int diligentCount;
  final int truantCount;

  ClassGroupReportSummary({
    required this.className,
    required this.studentCount,
    required this.totalPresent,
    required this.totalEarly,
    required this.totalLate,
    required this.totalLateAndEarly,
    required this.totalPermit,
    required this.totalSick,
    required this.totalAbsent,
    required this.totalSlotPresent,
    required this.totalSlotPermit,
    required this.totalSlotSick,
    required this.totalSlotAbsent,
    required this.avgDailyPercent,
    required this.avgSlotPercent,
    required this.diligentCount,
    required this.truantCount,
  });
}

class InstitutionAttendanceReportController extends GetxController {
  final BuildContext context;
  InstitutionAttendanceReportController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final settingController = Get.find<InstitutionSettingController>();
  final userController = Get.find<UserController>();

  final isLoading = true.obs;
  final isExporting = false.obs;
  final isExportingPdf = false.obs;
  final exportStatusMessage = ''.obs;

  // Filter Data
  final selectedDateRange = Rxn<drp.DateRange>();
  final availableClassrooms = RxList<String>([AppHelper.translate('all_classes')]);
  final selectedClassroom = AppHelper.translate('all_classes').obs;
  final searchQuery = ''.obs;

  // Smart View Mode ('compact' | 'by_class' | 'insights')
  final smartViewMode = 'compact'.obs;
  final expandedClassGroups = <String>{}.obs;

  // Multiple Select Filters
  final activeFilters = <String>{}.obs;

  // Data
  List<InstitutionAttendanceRecapModel> fetchedRecaps = [];
  List<StudentAdmissionModel> activeStudents = [];
  Map<StudentAdmissionModel, StudentInstStats> rawStudentStats = {};

  final filteredStudentDetails = RxList<MapEntry<StudentAdmissionModel, StudentInstStats>>([]);
  final summarizedSessions = RxList<Map<String, dynamic>>([]);

  // --- STATISTIK GLOBAL ---
  final totalPresent = 0.obs;
  final totalEarly = 0.obs;
  final totalLate = 0.obs;
  final totalLateAndEarly = 0.obs;
  final totalPermission = 0.obs;
  final totalSick = 0.obs;
  final totalAbsent = 0.obs;

  // --- STATISTIK SLOT ---
  final totalSlotPresent = 0.obs;
  final totalSlotPermission = 0.obs;
  final totalSlotSick = 0.obs;
  final totalSlotAbsent = 0.obs;

  double get overallGlobalRate {
    final attended = totalPresent.value + totalEarly.value + totalLate.value + totalLateAndEarly.value;
    final total = attended + totalPermission.value + totalSick.value + totalAbsent.value;
    if (total == 0) return 0.0;
    return (attended / total) * 100;
  }

  double get overallSlotRate {
    final total = totalSlotPresent.value + totalSlotPermission.value + totalSlotSick.value + totalSlotAbsent.value;
    if (total == 0) return 0.0;
    return (totalSlotPresent.value / total) * 100;
  }

  /// Mendeteksi jumlah slot jam pelajaran tertinggi (max slot) secara dinamis dari data rekap
  int get detectedMaxSlotNumber {
    int maxSlot = 0;
    for (final recap in fetchedRecaps) {
      for (final k in recap.slotMetadata.keys) {
        final parsed = int.tryParse(k);
        if (parsed != null && parsed > maxSlot) {
          maxSlot = parsed;
        }
      }
      for (final detail in recap.attendanceData.values) {
        for (final s in detail.slots.values) {
          if (s.slotNumber > maxSlot) {
            maxSlot = s.slotNumber;
          }
        }
      }
    }
    return maxSlot > 0 ? maxSlot : 1;
  }

  /// Pengelompokan data per kelas untuk Smart View, Excel, dan PDF
  Map<String, List<MapEntry<StudentAdmissionModel, StudentInstStats>>> get groupedByClass {
    final map = <String, List<MapEntry<StudentAdmissionModel, StudentInstStats>>>{};
    for (final entry in filteredStudentDetails) {
      final cls = (entry.key.className != null && entry.key.className!.trim().isNotEmpty) ? entry.key.className!.trim() : AppHelper.translate('unassigned_class');
      map.putIfAbsent(cls, () => []).add(entry);
    }
    final sortedKeys = map.keys.toList()..sort();
    for (final k in sortedKeys) {
      map[k]!.sort((a, b) => (a.key.name ?? '').compareTo(b.key.name ?? ''));
    }
    return {for (final k in sortedKeys) k: map[k]!};
  }

  /// Menghitung ringkasan total & rata-rata untuk satu kelas
  ClassGroupReportSummary computeClassSummary(
    String className,
    List<MapEntry<StudentAdmissionModel, StudentInstStats>> entries,
  ) {
    int p = 0, e = 0, l = 0, le = 0, perm = 0, s = 0, a = 0;
    int sp = 0, sperm = 0, ss = 0, sa = 0;
    int diligent = 0, truant = 0;
    double sumDailyPct = 0.0;
    double sumSlotPct = 0.0;
    int activeDailyCount = 0;
    int activeSlotCount = 0;

    for (final item in entries) {
      final st = item.value;
      p += st.present;
      e += st.early;
      l += st.late;
      le += st.lateAndEarly;
      perm += st.permit;
      s += st.sick;
      a += st.absent;

      sp += st.slotPresent;
      sperm += st.slotPermit;
      ss += st.slotSick;
      sa += st.slotAbsent;

      if (st.totalSessions > 0) {
        sumDailyPct += st.percent;
        activeDailyCount++;
      }
      if (st.totalSlots > 0) {
        sumSlotPct += st.slotPercent;
        activeSlotCount++;
      }
      if (st.totalSessions > 0 && st.absent == 0 && st.slotAbsent == 0 && st.percent >= 85.0) {
        diligent++;
      }
      if (st.absent > 0 || st.slotAbsent > 0 || st.totalLateCombined >= 2 || st.totalEarlyCombined >= 2) {
        truant++;
      }
    }

    return ClassGroupReportSummary(
      className: className,
      studentCount: entries.length,
      totalPresent: p,
      totalEarly: e,
      totalLate: l,
      totalLateAndEarly: le,
      totalPermit: perm,
      totalSick: s,
      totalAbsent: a,
      totalSlotPresent: sp,
      totalSlotPermit: sperm,
      totalSlotSick: ss,
      totalSlotAbsent: sa,
      avgDailyPercent: activeDailyCount > 0 ? sumDailyPct / activeDailyCount : 0.0,
      avgSlotPercent: activeSlotCount > 0 ? sumSlotPct / activeSlotCount : 0.0,
      diligentCount: diligent,
      truantCount: truant,
    );
  }

  /// Daftar Siswa Paling Rajin / Teladan
  List<MapEntry<StudentAdmissionModel, StudentInstStats>> get diligentStudentsList {
    final candidates = filteredStudentDetails.where((e) => e.value.totalSessions > 0 && e.value.absent == 0 && e.value.slotAbsent == 0 && e.value.percent >= 85.0).toList();

    candidates.sort((a, b) {
      final cmpScore = b.value.diligenceScore.compareTo(a.value.diligenceScore);
      if (cmpScore != 0) return cmpScore;
      final cmpSlot = b.value.slotPresent.compareTo(a.value.slotPresent);
      if (cmpSlot != 0) return cmpSlot;
      return (a.key.name ?? '').compareTo(b.key.name ?? '');
    });
    return candidates;
  }

  /// Daftar Siswa Sering Bolos / Rawan
  List<MapEntry<StudentAdmissionModel, StudentInstStats>> get truantStudentsList {
    final candidates = filteredStudentDetails.where((e) => e.value.absent > 0 || e.value.slotAbsent > 0 || e.value.totalLateCombined >= 2 || e.value.totalEarlyCombined >= 2).toList();

    candidates.sort((a, b) {
      final cmpTruancy = b.value.truancyScore.compareTo(a.value.truancyScore);
      if (cmpTruancy != 0) return cmpTruancy;
      return a.value.percent.compareTo(b.value.percent);
    });
    return candidates;
  }

  void toggleClassGroup(String className) {
    if (expandedClassGroups.contains(className)) {
      expandedClassGroups.remove(className);
    } else {
      expandedClassGroups.add(className);
    }
  }

  /// Data tren per tanggal/sesi untuk grafik visual
  List<
    ({
      String label,
      double globalPresentRatio,
      double globalPermitSickRatio,
      double slotPresentRatio,
      double slotPermitSickRatio,
    })
  >
  get sessionTrendBars {
    if (summarizedSessions.isEmpty) return const [];
    final list = summarizedSessions.length > 10 ? summarizedSessions.sublist(summarizedSessions.length - 10) : summarizedSessions.toList();

    return list.map((s) {
      final stats = s['stats'] as Map<String, dynamic>;
      final slotStats = s['slot_stats'] as Map<String, dynamic>;

      final int gp = (stats['present'] as int? ?? 0) + (stats['early'] as int? ?? 0) + (stats['late'] as int? ?? 0) + (stats['late_and_early'] as int? ?? 0);
      final int gps = (stats['permission'] as int? ?? 0) + (stats['sick'] as int? ?? 0);
      final int ga = stats['absent'] as int? ?? 0;
      final int gTotal = gp + gps + ga;

      final int sp = slotStats['present'] as int? ?? 0;
      final int sps = (slotStats['permission'] as int? ?? 0) + (slotStats['sick'] as int? ?? 0);
      final int sa = slotStats['absent'] as int? ?? 0;
      final int sTotal = sp + sps + sa;

      final String rawDate = (s['date'] ?? '').toString();
      final String shortLabel = rawDate.length >= 6 ? rawDate.substring(0, 6).trim() : rawDate;

      return (
        label: shortLabel,
        globalPresentRatio: gTotal > 0 ? gp / gTotal : 0.0,
        globalPermitSickRatio: gTotal > 0 ? gps / gTotal : 0.0,
        slotPresentRatio: sTotal > 0 ? sp / sTotal : 0.0,
        slotPermitSickRatio: sTotal > 0 ? sps / sTotal : 0.0,
      );
    }).toList();
  }

  @override
  void onInit() {
    super.onInit();
    final today = DateTime.now();
    selectedDateRange.value = drp.DateRange(today, today);
    debounce(
      searchQuery,
      (_) => applyFilters(),
      time: const Duration(milliseconds: 250),
    );
    _fetchInitialData();
  }

  String _toTitleCase(String text) {
    if (text.isEmpty) return text;
    return text
        .toLowerCase()
        .split(' ')
        .map((word) {
          if (word.isEmpty) return word;
          return word[0].toUpperCase() + word.substring(1);
        })
        .join(' ');
  }

  Future<void> _fetchInitialData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchClassrooms(),
        _fetchStudents(),
      ]);
      await fetchReportData();
    } catch (e) {
      debugPrint("Error fetching initial data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchClassrooms() async {
    try {
      final classrooms = await AcademyService.getClassroom();
      final classNames = classrooms.map((c) => c.name ?? 'Unknown').toSet().toList()..sort();
      availableClassrooms.assignAll([AppHelper.translate('all_classes'), ...classNames]);
    } catch (e) {
      availableClassrooms.assignAll([AppHelper.translate('all_classes')]);
    }
  }

  Future<void> _fetchStudents() async {
    final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
    final snap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
    activeStudents = snap.docs.map((d) => StudentAdmissionModel.fromFirestore(d)).toList();
  }

  void updateDateRange(drp.DateRange range) {
    selectedDateRange.value = range;
    fetchReportData();
  }

  void updateClassFilter(String className) {
    selectedClassroom.value = className;
    activeFilters.clear();
    applyFilters();
  }

  void toggleFilter(String mode) {
    if (mode == 'all') {
      activeFilters.clear();
    } else if (activeFilters.contains(mode)) {
      activeFilters.remove(mode);
    } else {
      activeFilters.add(mode);
    }
    applyFilters();
  }

  Future<void> fetchReportData() async {
    if (selectedDateRange.value == null) return;
    isLoading.value = true;
    try {
      final DateTime start = selectedDateRange.value!.start;
      final DateTime end = selectedDateRange.value!.end;
      final startTs = Timestamp.fromDate(
        DateTime(start.year, start.month, start.day, 0, 0, 0),
      );
      final endTs = Timestamp.fromDate(
        DateTime(end.year, end.month, end.day, 23, 59, 59),
      );

      final snap = await dbRefs.institutionAttendanceRecapRef.where('date', isGreaterThanOrEqualTo: startTs).where('date', isLessThanOrEqualTo: endTs).get();

      // Hanya tampilkan rekap kehadiran harian institusi ('daily'),
      // karena Custom Attendance sudah memiliki laporan & rekap terpisah.
      fetchedRecaps = snap.docs.map((d) => InstitutionAttendanceRecapModel.fromFirestore(d)).where((r) => r.attendanceType == 'daily' && r.isFinalized).toList();
      fetchedRecaps.sort((a, b) => a.date.compareTo(b.date));

      _calculateStats();
    } catch (e) {
      debugPrint("Fetch Report Error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  void _calculateStats() {
    rawStudentStats.clear();

    final Map<String, StudentAdmissionModel> studentMap = {};
    for (var student in activeStudents) {
      rawStudentStats[student] = StudentInstStats();
      if (student.userId != null) {
        studentMap[student.userId!] = student;
      }
    }

    final sessions = <Map<String, dynamic>>[];

    for (var recap in fetchedRecaps) {
      int p = 0, e = 0, l = 0, le = 0, s = 0, perm = 0, a = 0;
      int sp = 0, ss = 0, sperm = 0, sa = 0;

      final String formattedTitle = _toTitleCase(recap.title);

      recap.attendanceData.forEach((studentId, detail) {
        final studentModel = studentMap[studentId];

        if (studentModel != null) {
          rawStudentStats[studentModel]?.incrementGlobal(detail.finalStatus);

          if (detail.slots.isNotEmpty) {
            for (var slot in detail.slots.values) {
              String effectiveSlotStatus = slot.status;
              if (effectiveSlotStatus == 'none' || effectiveSlotStatus == 'not_set' || effectiveSlotStatus.trim().isEmpty) {
                effectiveSlotStatus = detail.finalStatus;
              }

              rawStudentStats[studentModel]?.incrementSlot(effectiveSlotStatus);

              if (effectiveSlotStatus == 'present' || effectiveSlotStatus == 'late' || effectiveSlotStatus == 'early' || effectiveSlotStatus == 'late_and_early') {
                sp++;
              } else if (effectiveSlotStatus == 'sick') {
                ss++;
              } else if (effectiveSlotStatus == 'permission') {
                sperm++;
              } else if (effectiveSlotStatus == 'absent') {
                sa++;
              }
            }
          }

          rawStudentStats[studentModel]?.history.add(
            SessionAttendanceDetail(
              date: recap.date.toDate(),
              title: formattedTitle,
              type: recap.attendanceType,
              finalStatus: detail.finalStatus,
              notes: detail.notes,
              inTime: detail.checkIn.time?.toDate(),
              outTime: detail.checkOut.time?.toDate(),
              slots: detail.slots,
              slotMetadata: recap.slotMetadata,
            ),
          );
        }

        if (detail.finalStatus == 'present') {
          p++;
        } else if (detail.finalStatus == 'early') {
          e++;
        } else if (detail.finalStatus == 'late') {
          l++;
        } else if (detail.finalStatus == 'late_and_early') {
          le++;
        } else if (detail.finalStatus == 'sick') {
          s++;
        } else if (detail.finalStatus == 'permission') {
          perm++;
        } else if (detail.finalStatus == 'absent') {
          a++;
        }
      });

      sessions.add({
        'date': DateFormat('dd MMM yyyy').format(recap.date.toDate()),
        'title': formattedTitle,
        'type': recap.attendanceType,
        'stats': {
          'present': p,
          'early': e,
          'late': l,
          'late_and_early': le,
          'sick': s,
          'permission': perm,
          'absent': a,
        },
        'slot_stats': {
          'present': sp,
          'sick': ss,
          'permission': sperm,
          'absent': sa,
        },
      });
    }

    summarizedSessions.assignAll(sessions);
    activeFilters.clear();
    applyFilters();
  }

  void applyFilters() {
    final query = searchQuery.value.toLowerCase().trim();
    final classFilter = selectedClassroom.value;

    final baseResults = rawStudentStats.entries.where((entry) {
      final student = entry.key;
      if (query.isNotEmpty && !(student.name?.toLowerCase().contains(query) ?? false) && !(student.className?.toLowerCase().contains(query) ?? false)) {
        return false;
      }
      if (classFilter != AppHelper.translate('all_classes') && classFilter != 'Semua Kelas' && classFilter != 'All Classes' && student.className != classFilter) {
        return false;
      }
      return true;
    }).toList();

    int p = 0, e = 0, l = 0, le = 0, s = 0, perm = 0, a = 0;
    int sp = 0, ss = 0, sperm = 0, sa = 0;

    for (var entry in baseResults) {
      p += entry.value.present;
      e += entry.value.early;
      l += entry.value.late;
      le += entry.value.lateAndEarly;
      s += entry.value.sick;
      perm += entry.value.permit;
      a += entry.value.absent;

      sp += entry.value.slotPresent;
      ss += entry.value.slotSick;
      sperm += entry.value.slotPermit;
      sa += entry.value.slotAbsent;
    }

    totalPresent.value = p;
    totalEarly.value = e;
    totalLate.value = l;
    totalLateAndEarly.value = le;
    totalSick.value = s;
    totalPermission.value = perm;
    totalAbsent.value = a;

    totalSlotPresent.value = sp;
    totalSlotSick.value = ss;
    totalSlotPermission.value = sperm;
    totalSlotAbsent.value = sa;

    var finalResults = baseResults;
    if (activeFilters.isNotEmpty) {
      finalResults = baseResults.where((entry) {
        bool match = false;
        if (activeFilters.contains('present') && entry.value.present > 0) {
          match = true;
        }
        if (activeFilters.contains('early') && entry.value.early > 0) {
          match = true;
        }
        if (activeFilters.contains('late') && entry.value.late > 0) {
          match = true;
        }
        if (activeFilters.contains('late_and_early') && entry.value.lateAndEarly > 0) {
          match = true;
        }
        if (activeFilters.contains('permission') && entry.value.permit > 0) {
          match = true;
        }
        if (activeFilters.contains('sick') && entry.value.sick > 0) {
          match = true;
        }
        if (activeFilters.contains('absent') && entry.value.absent > 0) {
          match = true;
        }

        if (activeFilters.contains('slot_present') && entry.value.slotPresent > 0) {
          match = true;
        }
        if (activeFilters.contains('slot_permission') && entry.value.slotPermit > 0) {
          match = true;
        }
        if (activeFilters.contains('slot_sick') && entry.value.slotSick > 0) {
          match = true;
        }
        if (activeFilters.contains('slot_absent') && entry.value.slotAbsent > 0) {
          match = true;
        }
        return match;
      }).toList();
    }

    finalResults.sort((a, b) => (a.key.name ?? '').compareTo(b.key.name ?? ''));
    filteredStudentDetails.assignAll(finalResults);

    if (expandedClassGroups.isEmpty && finalResults.isNotEmpty) {
      final classes = finalResults.map((e) => e.key.className ?? '-').toSet().toList()..sort();
      expandedClassGroups.addAll(classes.take(2));
    }
  }

  /// Membuat grafik bar teks minimalis untuk sel Excel (contoh: "████████░░ 82%")
  String _buildUnicodeBar(double percent, {int width = 10}) {
    final clamped = percent.clamp(0.0, 100.0);
    final filled = ((clamped / 100.0) * width).round().clamp(0, width);
    final empty = width - filled;
    return '${'█' * filled}${'░' * empty} ${clamped.toStringAsFixed(1)}%';
  }

  // ===========================================================================
  // 1. EXPORT EXCEL (4 SHEET: STATISTIK PER KELAS, REKAP PER KELAS,
  //    MATRIKS SLOT GROUPING BY TANGGAL [1A,2I,4P,5P], & ANALITIK RAJIN/BOLOS)
  // ===========================================================================
  Future<void> exportToExcel() async {
    if (isExporting.value || isExportingPdf.value) return;
    if (filteredStudentDetails.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppHelper.translate("no_data_to_export"))),
        );
      }
      return;
    }

    isExporting.value = true;
    exportStatusMessage.value = AppHelper.translate('preparing_sheet_1_class_stats');
    await Future.delayed(const Duration(milliseconds: 80));

    try {
      final excel = excel_package.Excel.createExcel();
      const String classStatSheetName = 'Statistik_Per_Kelas';
      const String summarySheetName = 'Rekap_Siswa_Per_Kelas';
      const String slotMatrixSheetName = 'Absen_Slot_Per_Tanggal';
      const String insightSheetName = 'Analitik_Rajin_&_Bolos';

      final excel_package.Sheet statSheet = excel[classStatSheetName];
      final excel_package.Sheet sheet = excel[summarySheetName];
      final excel_package.Sheet slotSheet = excel[slotMatrixSheetName];
      final excel_package.Sheet insightSheet = excel[insightSheetName];

      excel.setDefaultSheet(classStatSheetName);
      if (excel.tables.keys.contains('Sheet1')) {
        excel.delete('Sheet1');
      }

      final titleStyle = excel_package.CellStyle(
        bold: true,
        fontSize: 15,
        fontColorHex: excel_package.ExcelColor.fromHexString('#1E293B'),
      );
      final sectionStyle = excel_package.CellStyle(
        bold: true,
        fontSize: 12,
        fontColorHex: excel_package.ExcelColor.fromHexString('#312E81'),
      );
      final hintBannerStyle = excel_package.CellStyle(
        bold: true,
        fontSize: 10,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#FEF3C7'),
        fontColorHex: excel_package.ExcelColor.fromHexString('#92400E'),
      );
      final metaLabelStyle = excel_package.CellStyle(
        bold: true,
        fontColorHex: excel_package.ExcelColor.fromHexString('#475569'),
      );
      final headerStyle = excel_package.CellStyle(
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#4F46E5'),
        fontColorHex: excel_package.ExcelColor.white,
      );
      final classBannerStyle = excel_package.CellStyle(
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#EEF2FF'),
        fontColorHex: excel_package.ExcelColor.fromHexString('#312E81'),
      );
      final classAverageStyle = excel_package.CellStyle(
        bold: true,
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#F1F5F9'),
        fontColorHex: excel_package.ExcelColor.fromHexString('#0F172A'),
      );
      final centerDataStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Center,
        verticalAlign: excel_package.VerticalAlign.Center,
      );
      final leftDataStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
      );
      final greenGraphStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
        fontColorHex: excel_package.ExcelColor.fromHexString('#059669'),
        bold: true,
      );
      final amberGraphStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
        fontColorHex: excel_package.ExcelColor.fromHexString('#D97706'),
        bold: true,
      );
      final redGraphStyle = excel_package.CellStyle(
        horizontalAlign: excel_package.HorizontalAlign.Left,
        verticalAlign: excel_package.VerticalAlign.Center,
        fontColorHex: excel_package.ExcelColor.fromHexString('#E11D48'),
        bold: true,
      );

      // Cell styles untuk Heatmap Bar Graph 10 Kolom (10%..100%)
      final filledGreenBarCell = excel_package.CellStyle(
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#10B981'),
        fontColorHex: excel_package.ExcelColor.white,
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );
      final filledAmberBarCell = excel_package.CellStyle(
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#F59E0B'),
        fontColorHex: excel_package.ExcelColor.white,
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );
      final filledRedBarCell = excel_package.CellStyle(
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#F43F5E'),
        fontColorHex: excel_package.ExcelColor.white,
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );
      final emptyBarCell = excel_package.CellStyle(
        backgroundColorHex: excel_package.ExcelColor.fromHexString('#F1F5F9'),
        horizontalAlign: excel_package.HorizontalAlign.Center,
      );

      final String dateRangeStr = selectedDateRange.value != null ? "${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.end)}" : AppHelper.translate('all_time');
      final String printedAtStr = DateFormat('dd MMM yyyy HH:mm').format(DateTime.now());

      final grouped = groupedByClass;
      final List<ClassGroupReportSummary> classSummaries = grouped.entries.map((e) => computeClassSummary(e.key, e.value)).toList();

      // -----------------------------------------------------------------------
      // SHEET 1: STATISTIK PER KELAS & GRAFIK BAR SEL BERWARNA
      // -----------------------------------------------------------------------
      statSheet.setColumnWidth(0, 6.0);
      statSheet.setColumnWidth(1, 20.0);
      for (int c = 2; c <= 17; c++) {
        statSheet.setColumnWidth(c, 13.0);
      }
      statSheet.setColumnWidth(18, 22.0);
      for (int c = 19; c <= 28; c++) {
        statSheet.setColumnWidth(c, 4.5);
      }

      statSheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue(
        "LAPORAN STATISTIK & GRAFIK KEHADIRAN PER KELAS",
      );
      statSheet.cell(excel_package.CellIndex.indexByString("A1")).cellStyle = titleStyle;

      statSheet.cell(excel_package.CellIndex.indexByString("A3")).value = excel_package.TextCellValue(AppHelper.translate('period_label'));
      statSheet.cell(excel_package.CellIndex.indexByString("B3")).value = excel_package.TextCellValue(": $dateRangeStr");
      statSheet.cell(excel_package.CellIndex.indexByString("A3")).cellStyle = metaLabelStyle;

      statSheet.cell(excel_package.CellIndex.indexByString("A4")).value = excel_package.TextCellValue(AppHelper.translate('institution_average_label'));
      statSheet.cell(excel_package.CellIndex.indexByString("B4")).value = excel_package.TextCellValue(
        ": ${AppHelper.translate('daily_short')} ${overallGlobalRate.toStringAsFixed(1)}%  |  ${AppHelper.translate('per_subject_slot_tab')} ${overallSlotRate.toStringAsFixed(1)}%",
      );
      statSheet.cell(excel_package.CellIndex.indexByString("A4")).cellStyle = metaLabelStyle;

      statSheet.cell(excel_package.CellIndex.indexByString("A5")).value = excel_package.TextCellValue("Dicetak Pada");
      statSheet.cell(excel_package.CellIndex.indexByString("B5")).value = excel_package.TextCellValue(": $printedAtStr");
      statSheet.cell(excel_package.CellIndex.indexByString("A5")).cellStyle = metaLabelStyle;

      int sRow = 7;
      final List<String> statHeaders = [
        'No',
        AppHelper.translate('class_name_col'),
        AppHelper.translate('student_count_col'),
        AppHelper.translate('present_p_col'),
        AppHelper.translate('early_short'),
        AppHelper.translate('late_short'),
        'T&C',
        AppHelper.translate('permit_i_col'),
        AppHelper.translate('sick_s_col'),
        AppHelper.translate('absent_a_col'),
        AppHelper.translate('avg_daily_pct_col'),
        'Slot P',
        'Slot I',
        'Slot S',
        'Slot A',
        'Rata2 % Slot',
        AppHelper.translate('diligent_students_col'),
        AppHelper.translate('truant_risk_col'),
        AppHelper.translate('daily_bar_chart_col'),
        '10%',
        '20%',
        '30%',
        '40%',
        '50%',
        '60%',
        '70%',
        '80%',
        '90%',
        '100%',
      ];

      for (int c = 0; c < statHeaders.length; c++) {
        final cell = statSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: c,
            rowIndex: sRow,
          ),
        );
        cell.value = excel_package.TextCellValue(statHeaders[c]);
        cell.cellStyle = headerStyle;
      }
      sRow++;

      for (int i = 0; i < classSummaries.length; i++) {
        final cs = classSummaries[i];
        final List<dynamic> baseVals = [
          (i + 1).toString(),
          cs.className,
          cs.studentCount,
          cs.totalPresent,
          cs.totalEarly,
          cs.totalLate,
          cs.totalLateAndEarly,
          cs.totalPermit,
          cs.totalSick,
          cs.totalAbsent,
          '${cs.avgDailyPercent.toStringAsFixed(1)}%',
          cs.totalSlotPresent,
          cs.totalSlotPermit,
          cs.totalSlotSick,
          cs.totalSlotAbsent,
          '${cs.avgSlotPercent.toStringAsFixed(1)}%',
          cs.diligentCount,
          cs.truantCount,
          _buildUnicodeBar(cs.avgDailyPercent),
        ];

        for (int c = 0; c < baseVals.length; c++) {
          final cell = statSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: sRow,
            ),
          );
          cell.value = excel_package.TextCellValue(baseVals[c].toString());
          if (c == 18) {
            cell.cellStyle = cs.avgDailyPercent >= 80 ? greenGraphStyle : (cs.avgDailyPercent >= 60 ? amberGraphStyle : redGraphStyle);
          } else {
            cell.cellStyle = (c == 1) ? leftDataStyle : centerDataStyle;
          }
        }

        final int activeBlocks = ((cs.avgDailyPercent / 10.0).round()).clamp(0, 10);
        final activeStyle = cs.avgDailyPercent >= 80 ? filledGreenBarCell : (cs.avgDailyPercent >= 60 ? filledAmberBarCell : filledRedBarCell);

        for (int b = 0; b < 10; b++) {
          final barCell = statSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: 19 + b,
              rowIndex: sRow,
            ),
          );
          barCell.value = excel_package.TextCellValue(b < activeBlocks ? '■' : '');
          barCell.cellStyle = b < activeBlocks ? activeStyle : emptyBarCell;
        }

        sRow++;
      }

      final int totStudentsAll = classSummaries.fold(0, (a, b) => a + b.studentCount);
      final int totDiligentAll = classSummaries.fold(0, (a, b) => a + b.diligentCount);
      final int totTruantAll = classSummaries.fold(0, (a, b) => a + b.truantCount);

      final List<dynamic> totalInstRow = [
        '',
        'TOTAL / RATA-RATA SEKOLAH',
        totStudentsAll,
        totalPresent.value,
        totalEarly.value,
        totalLate.value,
        totalLateAndEarly.value,
        totalPermission.value,
        totalSick.value,
        totalAbsent.value,
        '${overallGlobalRate.toStringAsFixed(1)}%',
        totalSlotPresent.value,
        totalSlotPermission.value,
        totalSlotSick.value,
        totalSlotAbsent.value,
        '${overallSlotRate.toStringAsFixed(1)}%',
        totDiligentAll,
        totTruantAll,
        _buildUnicodeBar(overallGlobalRate),
      ];
      for (int c = 0; c < totalInstRow.length; c++) {
        final cell = statSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: c,
            rowIndex: sRow,
          ),
        );
        cell.value = excel_package.TextCellValue(totalInstRow[c].toString());
        cell.cellStyle = classAverageStyle;
      }

      exportStatusMessage.value = AppHelper.translate('preparing_sheet_2_student_recap');
      await Future.delayed(const Duration(milliseconds: 40));

      // -----------------------------------------------------------------------
      // SHEET 2: REKAP SISWA DIKELOMPOKKAN PER KELAS + RATA-RATA KELAS
      // -----------------------------------------------------------------------
      sheet.setColumnWidth(0, 6.0);
      sheet.setColumnWidth(1, 32.0);
      sheet.setColumnWidth(2, 14.0);
      for (int i = 3; i <= 15; i++) {
        sheet.setColumnWidth(i, 12.0);
      }
      sheet.setColumnWidth(16, 22.0);

      sheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue(
        "REKAPITULASI KEHADIRAN SISWA (GROUPING PER KELAS)",
      );
      sheet.cell(excel_package.CellIndex.indexByString("A1")).cellStyle = titleStyle;

      int rowIndex = 3;
      final List<String> headers = [
        'No',
        AppHelper.translate('student_name'),
        AppHelper.translate('class_label'),
        AppHelper.translate('present_p_col'),
        AppHelper.translate('early_short'),
        AppHelper.translate('late_short'),
        AppHelper.translate('late_and_early_short'),
        AppHelper.translate('permit_i_col'),
        AppHelper.translate('sick_s_col'),
        AppHelper.translate('absent_a_col'),
        AppHelper.translate('daily_pct_col'),
        'Slot P',
        'Slot I',
        'Slot S',
        'Slot A',
        '% Slot',
        'Grafik Kehadiran',
      ];

      for (final cs in classSummaries) {
        final entries = grouped[cs.className]!;

        final bannerCell = sheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: 0,
            rowIndex: rowIndex,
          ),
        );
        bannerCell.value = excel_package.TextCellValue(
          "${AppHelper.translate('class_label').toUpperCase()}: ${cs.className} (${cs.studentCount} ${AppHelper.translate('students')})  |  ${AppHelper.translate('avg_daily_pct_col')}: ${cs.avgDailyPercent.toStringAsFixed(1)}%  |  ${AppHelper.translate('avg_slot_pct_col')}: ${cs.avgSlotPercent.toStringAsFixed(1)}%",
        );
        for (int c = 0; c < headers.length; c++) {
          sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIndex)).cellStyle = classBannerStyle;
        }
        rowIndex++;

        for (int i = 0; i < headers.length; i++) {
          final cell = sheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: i,
              rowIndex: rowIndex,
            ),
          );
          cell.value = excel_package.TextCellValue(headers[i]);
          cell.cellStyle = headerStyle;
        }
        rowIndex++;

        int no = 1;
        for (final entry in entries) {
          final student = entry.key;
          final stats = entry.value;

          final List<dynamic> rowData = [
            no.toString(),
            student.name ?? '-',
            student.className ?? '-',
            stats.present,
            stats.early,
            stats.late,
            stats.lateAndEarly,
            stats.permit,
            stats.sick,
            stats.absent,
            "${stats.percent.toStringAsFixed(1)}%",
            stats.slotPresent,
            stats.slotPermit,
            stats.slotSick,
            stats.slotAbsent,
            "${stats.slotPercent.toStringAsFixed(1)}%",
            _buildUnicodeBar(stats.percent),
          ];

          for (int colIndex = 0; colIndex < rowData.length; colIndex++) {
            final cell = sheet.cell(
              excel_package.CellIndex.indexByColumnRow(
                columnIndex: colIndex,
                rowIndex: rowIndex,
              ),
            );
            cell.value = excel_package.TextCellValue(rowData[colIndex].toString());
            if (colIndex == 16) {
              cell.cellStyle = stats.percent >= 80 ? greenGraphStyle : (stats.percent >= 60 ? amberGraphStyle : redGraphStyle);
            } else {
              cell.cellStyle = (colIndex == 1) ? leftDataStyle : centerDataStyle;
            }
          }
          rowIndex++;
          no++;
        }

        final List<dynamic> avgRow = [
          '',
          'TOTAL & RATA-RATA KELAS ${cs.className}',
          '${cs.studentCount} ${AppHelper.translate('students')}',
          cs.totalPresent,
          cs.totalEarly,
          cs.totalLate,
          cs.totalLateAndEarly,
          cs.totalPermit,
          cs.totalSick,
          cs.totalAbsent,
          '${cs.avgDailyPercent.toStringAsFixed(1)}%',
          cs.totalSlotPresent,
          cs.totalSlotPermit,
          cs.totalSlotSick,
          cs.totalSlotAbsent,
          '${cs.avgSlotPercent.toStringAsFixed(1)}%',
          _buildUnicodeBar(cs.avgDailyPercent),
        ];

        for (int c = 0; c < avgRow.length; c++) {
          final cell = sheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: rowIndex,
            ),
          );
          cell.value = excel_package.TextCellValue(avgRow[c].toString());
          cell.cellStyle = classAverageStyle;
        }
        rowIndex += 2;
      }

      exportStatusMessage.value = 'Menyusun Sheet 3: Absen Slot Grouping per Tanggal (1A,2I,4P,5P)...';
      await Future.delayed(const Duration(milliseconds: 40));

      // -----------------------------------------------------------------------
      // SHEET 3: ABSENSI SLOT GROUPING BY TANGGAL (1 SISWA = 1 BARIS,
      //          KOLOM TANGGAL BERISI FORMAT "1A,2I,4P,5P")
      // -----------------------------------------------------------------------
      final Set<String> distinctDateKeysSet = {};
      for (final recap in fetchedRecaps) {
        distinctDateKeysSet.add(
          DateFormat('yyyy-MM-dd').format(recap.date.toDate()),
        );
      }
      final List<String> sortedDateKeys = distinctDateKeysSet.toList()..sort();

      slotSheet.setColumnWidth(0, 6.0);
      slotSheet.setColumnWidth(1, 32.0);
      slotSheet.setColumnWidth(2, 14.0);
      for (int c = 3; c <= 7; c++) {
        slotSheet.setColumnWidth(c, 11.0);
      }
      slotSheet.setColumnWidth(8, 20.0); // Grafik Slot
      for (int dIdx = 0; dIdx < sortedDateKeys.length; dIdx++) {
        slotSheet.setColumnWidth(9 + dIdx, 24.0); // Kolom Tanggal (1A,2I,4P,5P)
      }

      slotSheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue(
        "MATRIKS ABSENSI SLOT JAM PELAJARAN PER TANGGAL (1 SISWA = 1 BARIS)",
      );
      slotSheet.cell(excel_package.CellIndex.indexByString("A1")).cellStyle = titleStyle;

      final hintCell = slotSheet.cell(excel_package.CellIndex.indexByString("A2"));
      hintCell.value = excel_package.TextCellValue(
        AppHelper.translate('slot_code_guide_desc'),
      );
      hintCell.cellStyle = hintBannerStyle;

      final List<String> slotDateHeaders = [
        'No',
        AppHelper.translate('student_name'),
        AppHelper.translate('class_label'),
        'Tot P',
        'Tot I',
        'Tot S',
        'Tot A',
        '% Slot',
        'Grafik Slot',
        for (final dk in sortedDateKeys) DateFormat('dd MMM yyyy').format(DateTime.parse(dk)),
      ];

      int slotRowIdx = 4;

      for (final cs in classSummaries) {
        final entries = grouped[cs.className]!;

        final bannerCell = slotSheet.cell(
          excel_package.CellIndex.indexByColumnRow(
            columnIndex: 0,
            rowIndex: slotRowIdx,
          ),
        );
        bannerCell.value = excel_package.TextCellValue(
          "${AppHelper.translate('class_label').toUpperCase()}: ${cs.className} (${cs.studentCount} ${AppHelper.translate('students')})  |  ${AppHelper.translate('avg_slot_pct_col')}: ${cs.avgSlotPercent.toStringAsFixed(1)}%",
        );
        for (int c = 0; c < slotDateHeaders.length; c++) {
          slotSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: slotRowIdx)).cellStyle = classBannerStyle;
        }
        slotRowIdx++;

        for (int i = 0; i < slotDateHeaders.length; i++) {
          final cell = slotSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: i,
              rowIndex: slotRowIdx,
            ),
          );
          cell.value = excel_package.TextCellValue(slotDateHeaders[i]);
          cell.cellStyle = headerStyle;
        }
        slotRowIdx++;

        int studentNo = 1;
        for (final entry in entries) {
          final student = entry.key;
          final stats = entry.value;

          final List<String> perDateSlotStrings = [
            for (final dk in sortedDateKeys) stats.formatSlotsForDateKey(dk),
          ];

          final List<dynamic> rowValues = [
            studentNo.toString(),
            student.name ?? '-',
            student.className ?? '-',
            stats.slotPresent,
            stats.slotPermit,
            stats.slotSick,
            stats.slotAbsent,
            '${stats.slotPercent.toStringAsFixed(1)}%',
            _buildUnicodeBar(stats.slotPercent),
            ...perDateSlotStrings,
          ];

          for (int c = 0; c < rowValues.length; c++) {
            final cell = slotSheet.cell(
              excel_package.CellIndex.indexByColumnRow(
                columnIndex: c,
                rowIndex: slotRowIdx,
              ),
            );
            final String valStr = rowValues[c].toString();
            cell.value = excel_package.TextCellValue(valStr);
            if (c == 8) {
              cell.cellStyle = stats.slotPercent >= 80 ? greenGraphStyle : (stats.slotPercent >= 60 ? amberGraphStyle : redGraphStyle);
            } else if (c >= 9) {
              // Beri warna teks pada sel tanggal jika ada Alpa (A) atau Izin/Sakit (I/S)
              if (valStr.contains('A')) {
                cell.cellStyle = redGraphStyle;
              } else if (valStr.contains('I') || valStr.contains('S')) {
                cell.cellStyle = amberGraphStyle;
              } else {
                cell.cellStyle = centerDataStyle;
              }
            } else {
              cell.cellStyle = (c == 1) ? leftDataStyle : centerDataStyle;
            }
          }

          slotRowIdx++;
          studentNo++;
        }

        final List<dynamic> classSlotAvgRow = [
          '',
          'TOTAL & RATA-RATA SLOT KELAS ${cs.className}',
          '${cs.studentCount} ${AppHelper.translate('students')}',
          cs.totalSlotPresent,
          cs.totalSlotPermit,
          cs.totalSlotSick,
          cs.totalSlotAbsent,
          '${cs.avgSlotPercent.toStringAsFixed(1)}%',
          _buildUnicodeBar(cs.avgSlotPercent),
          for (int d = 0; d < sortedDateKeys.length; d++) '-',
        ];

        for (int c = 0; c < classSlotAvgRow.length; c++) {
          final cell = slotSheet.cell(
            excel_package.CellIndex.indexByColumnRow(
              columnIndex: c,
              rowIndex: slotRowIdx,
            ),
          );
          cell.value = excel_package.TextCellValue(classSlotAvgRow[c].toString());
          cell.cellStyle = classAverageStyle;
        }

        slotRowIdx += 2;
      }

      exportStatusMessage.value = AppHelper.translate('preparing_sheet_4_insights');
      await Future.delayed(const Duration(milliseconds: 40));

      // -----------------------------------------------------------------------
      // SHEET 4: ANALITIK & LAPORAN SISWA RAJIN (TELADAN) VS SERING BOLOS/RAWAN
      // -----------------------------------------------------------------------
      insightSheet.setColumnWidth(0, 6.0);
      insightSheet.setColumnWidth(1, 32.0);
      insightSheet.setColumnWidth(2, 14.0);
      for (int c = 3; c <= 10; c++) {
        insightSheet.setColumnWidth(c, 15.0);
      }
      insightSheet.setColumnWidth(11, 22.0);
      insightSheet.setColumnWidth(12, 26.0);

      insightSheet.cell(excel_package.CellIndex.indexByString("A1")).value = excel_package.TextCellValue(
        "LAPORAN ANALITIK KEDISIPLINAN: SISWA TELADAN (RAJIN) & SISWA RAWAN BOLOS",
      );
      insightSheet.cell(excel_package.CellIndex.indexByString("A1")).cellStyle = titleStyle;

      final int totalS = filteredStudentDetails.length;
      int catTeladan = 0, catBaik = 0, catPerhatian = 0, catRawan = 0;
      for (final e in filteredStudentDetails) {
        final st = e.value;
        if (st.absent == 0 && st.slotAbsent == 0 && st.percent >= 95) {
          catTeladan++;
        } else if (st.percent >= 80 && st.absent <= 1) {
          catBaik++;
        } else if (st.percent >= 60 && st.absent <= 2) {
          catPerhatian++;
        } else {
          catRawan++;
        }
      }

      int iRow = 4;
      insightSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: iRow)).value = excel_package.TextCellValue(
        "I. STATISTIK & GRAFIK DISTRIBUSI KEDISIPLINAN SISWA",
      );
      insightSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: iRow)).cellStyle = sectionStyle;
      iRow++;

      final distHeaders = [
        'No',
        'Kategori Kedisiplinan',
        AppHelper.translate('student_count_col'),
        'Persentase',
        'Grafik Distribusi',
      ];
      for (int c = 0; c < distHeaders.length; c++) {
        final cell = insightSheet.cell(
          excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: iRow),
        );
        cell.value = excel_package.TextCellValue(distHeaders[c]);
        cell.cellStyle = headerStyle;
      }
      iRow++;

      final distRows = [
        ('1', AppHelper.translate('tier_exemplary_desc'), catTeladan, greenGraphStyle),
        ('2', 'Disiplin Baik (80-94%)', catBaik, greenGraphStyle),
        ('3', 'Perlu Perhatian (60-79%)', catPerhatian, amberGraphStyle),
        ('4', AppHelper.translate('tier_truant_desc'), catRawan, redGraphStyle),
      ];

      for (final dr in distRows) {
        final double pct = totalS > 0 ? (dr.$3 / totalS) * 100 : 0.0;
        final vals = [
          dr.$1,
          dr.$2,
          '${dr.$3} ${AppHelper.translate('students')}',
          '${pct.toStringAsFixed(1)}%',
          _buildUnicodeBar(pct),
        ];
        for (int c = 0; c < vals.length; c++) {
          final cell = insightSheet.cell(
            excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: iRow),
          );
          cell.value = excel_package.TextCellValue(vals[c]);
          cell.cellStyle = c == 4 ? dr.$4 : (c == 1 ? leftDataStyle : centerDataStyle);
        }
        iRow++;
      }

      iRow += 2;

      insightSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: iRow)).value = excel_package.TextCellValue(
        "II. DAFTAR SISWA PALING RAJIN / TELADAN (0 ALPA HARIAN & 0 SLOT BOLOS)",
      );
      insightSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: iRow)).cellStyle = sectionStyle;
      iRow++;

      final diligentHeaders = [
        'Peringkat',
        AppHelper.translate('student_name'),
        AppHelper.translate('class_label'),
        AppHelper.translate('present_p_col'),
        AppHelper.translate('late_short'),
        AppHelper.translate('absent_a_col'),
        'Slot P',
        'Slot A',
        AppHelper.translate('daily_pct_col'),
        '% Slot',
        'Skor Disiplin',
        'Grafik Kerajinan',
        'Predikat',
      ];
      for (int c = 0; c < diligentHeaders.length; c++) {
        final cell = insightSheet.cell(
          excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: iRow),
        );
        cell.value = excel_package.TextCellValue(diligentHeaders[c]);
        cell.cellStyle = headerStyle;
      }
      iRow++;

      final diligentList = diligentStudentsList;
      if (diligentList.isEmpty) {
        insightSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: iRow)).value = excel_package.TextCellValue(
          AppHelper.translate('no_exemplary_students_in_period'),
        );
        iRow++;
      } else {
        for (int i = 0; i < diligentList.length; i++) {
          final st = diligentList[i].key;
          final s = diligentList[i].value;
          final String predikat = (s.totalLateCombined == 0 && s.percent == 100) ? AppHelper.translate('predicate_perfect_exemplary') : AppHelper.translate('predicate_very_diligent');
          final vals = [
            '${i + 1}',
            st.name ?? '-',
            st.className ?? '-',
            s.present,
            s.totalLateCombined,
            s.absent,
            s.slotPresent,
            s.slotAbsent,
            '${s.percent.toStringAsFixed(1)}%',
            '${s.slotPercent.toStringAsFixed(1)}%',
            s.diligenceScore.toStringAsFixed(1),
            _buildUnicodeBar(s.diligenceScore),
            predikat,
          ];
          for (int c = 0; c < vals.length; c++) {
            final cell = insightSheet.cell(
              excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: iRow),
            );
            cell.value = excel_package.TextCellValue(vals[c].toString());
            cell.cellStyle = c == 11 ? greenGraphStyle : (c == 1 ? leftDataStyle : centerDataStyle);
          }
          iRow++;
        }
      }

      iRow += 2;

      insightSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: iRow)).value = excel_package.TextCellValue(
        "III. DAFTAR SISWA SERING BOLOS & TERLAMBAT (PRIORITAS PEMBINAAN / BK)",
      );
      insightSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: iRow)).cellStyle = sectionStyle;
      iRow++;

      final truantHeaders = [
        'Prioritas',
        AppHelper.translate('student_name'),
        AppHelper.translate('class_label'),
        AppHelper.translate('daily_absent_a_col'),
        AppHelper.translate('slot_truant_a_col'),
        AppHelper.translate('late_frequency_col'),
        AppHelper.translate('early_leave'),
        AppHelper.translate('permit_or_sick_col'),
        AppHelper.translate('daily_pct_col'),
        '% Slot',
        'Indeks Rawan',
        'Grafik Kehadiran',
        'Rekomendasi Tindak Lanjut',
      ];
      for (int c = 0; c < truantHeaders.length; c++) {
        final cell = insightSheet.cell(
          excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: iRow),
        );
        cell.value = excel_package.TextCellValue(truantHeaders[c]);
        cell.cellStyle = headerStyle;
      }
      iRow++;

      final truants = truantStudentsList;
      if (truants.isEmpty) {
        insightSheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: iRow)).value = excel_package.TextCellValue(
          "Tidak ditemukan siswa dengan indikasi bolos atau alpa pada periode ini.",
        );
        iRow++;
      } else {
        for (int i = 0; i < truants.length; i++) {
          final st = truants[i].key;
          final s = truants[i].value;
          String rekomendasi = AppHelper.translate('homeroom_monitoring_tag');
          if (s.absent >= 3 || s.slotAbsent >= 6) {
            rekomendasi = AppHelper.translate('counseling_and_parent_call_tag');
          } else if (s.absent >= 1 || s.slotAbsent >= 3) {
            rekomendasi = AppHelper.translate('homeroom_coaching_tag');
          }

          final vals = [
            '${i + 1}',
            st.name ?? '-',
            st.className ?? '-',
            s.absent,
            s.slotAbsent,
            s.totalLateCombined,
            s.totalEarlyCombined,
            '${s.permit + s.sick}',
            '${s.percent.toStringAsFixed(1)}%',
            '${s.slotPercent.toStringAsFixed(1)}%',
            s.truancyScore.toStringAsFixed(1),
            _buildUnicodeBar(s.percent),
            rekomendasi,
          ];
          for (int c = 0; c < vals.length; c++) {
            final cell = insightSheet.cell(
              excel_package.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: iRow),
            );
            cell.value = excel_package.TextCellValue(vals[c].toString());
            cell.cellStyle = c == 11 ? (s.percent < 60 ? redGraphStyle : amberGraphStyle) : ((c == 1 || c == 12) ? leftDataStyle : centerDataStyle);
          }
          iRow++;
        }
      }

      exportStatusMessage.value = 'Menyimpan file Excel (.xlsx)...';
      await Future.delayed(const Duration(milliseconds: 40));

      final fileBytes = excel.save();
      if (fileBytes != null) {
        final String safeClassName = selectedClassroom.value.replaceAll(' ', '_');
        final String safeDate = DateFormat('dd-MM-yyyy').format(DateTime.now());
        final String fileName = 'Laporan_Absensi_${safeClassName}_$safeDate';
        final Uint8List uint8list = Uint8List.fromList(fileBytes);

        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: fileName,
            bytes: uint8list,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        } else {
          await FileSaver.instance.saveAs(
            name: fileName,
            bytes: uint8list,
            fileExtension: 'xlsx',
            mimeType: MimeType.microsoftExcel,
          );
        }
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppHelper.translate("excel_exported_successfully"),
              ),
              backgroundColor: const Color(0xFF10B981),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Export Excel Error: $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppHelper.translate("failed_export_excel")),
            backgroundColor: const Color(0xFFF43F5E),
          ),
        );
      }
    } finally {
      isExporting.value = false;
      exportStatusMessage.value = '';
    }
  }

  // ===========================================================================
  // 2. EXPORT / PRINT PDF:
  //    - GRAFIK VEKTOR RESOLUSI INFINITE (DONUT BEZIER + BAR CHART SEMUA KELAS)
  //    - TABEL STATISTIK MENCAKUP 100% SEMUA KELAS (AUTO-PAGINATED)
  //    - MATRIKS SLOT PER SISWA DINAMIS (J1..J10+, TANPA RINCIAN TANGGAL)
  // ===========================================================================
  Future<void> exportToPdf() async {
    if (isExporting.value || isExportingPdf.value) return;
    if (filteredStudentDetails.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppHelper.translate("no_data_to_export"))),
        );
      }
      return;
    }

    isExportingPdf.value = true;
    exportStatusMessage.value = AppHelper.translate("compiling_vector_graphics_and_layout");
    await Future.delayed(const Duration(milliseconds: 80));

    try {
      final String dateRangeStr = selectedDateRange.value != null ? "${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.start)} - ${DateFormat('dd MMM yyyy').format(selectedDateRange.value!.end)}" : AppHelper.translate('all_time');
      final String printedAtStr = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

      final grouped = groupedByClass;
      final classSummaries = grouped.entries.map((e) => computeClassSummary(e.key, e.value)).toList();

      final Uint8List pdfBytes = _PureDartAttendancePdfBuilder.buildReportPdf(
        schoolName: settingController.schoolSetting.value?.name ?? AppHelper.translate('attendance_report_label'),
        periodLabel: dateRangeStr,
        classFilterLabel: selectedClassroom.value,
        printedAtLabel: printedAtStr,
        overallGlobalRate: overallGlobalRate,
        overallSlotRate: overallSlotRate,
        presentCount: totalPresent.value + totalEarly.value + totalLate.value + totalLateAndEarly.value,
        permitCount: totalPermission.value,
        sickCount: totalSick.value,
        absentCount: totalAbsent.value,
        slotPresent: totalSlotPresent.value,
        slotPermit: totalSlotPermission.value,
        slotSick: totalSlotSick.value,
        slotAbsent: totalSlotAbsent.value,
        maxSlotCount: detectedMaxSlotNumber,
        groupedByClass: grouped,
        classSummaries: classSummaries,
        diligentStudents: diligentStudentsList,
        truantStudents: truantStudentsList,
      );

      exportStatusMessage.value = AppHelper.translate("saving_pdf_document");
      await Future.delayed(const Duration(milliseconds: 40));

      final String safeClassName = selectedClassroom.value.replaceAll(' ', '_');
      final String safeDate = DateFormat('dd-MM-yyyy').format(DateTime.now());
      final String fileName = 'Laporan_Absensi_PDF_${safeClassName}_$safeDate';

      if (kIsWeb) {
        await FileSaver.instance.saveFile(
          name: fileName,
          bytes: pdfBytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
      } else {
        await FileSaver.instance.saveAs(
          name: fileName,
          bytes: pdfBytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppHelper.translate("pdf_report_printed_successfully"),
            ),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      debugPrint("Export PDF Error: $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal membuat dokumen PDF.'),
            backgroundColor: Color(0xFFF43F5E),
          ),
        );
      }
    } finally {
      isExportingPdf.value = false;
      exportStatusMessage.value = '';
    }
  }
}

// =============================================================================
// PURE DART VECTOR PDF 1.4 BUILDER (INFINITE RESOLUTION - 100% VECTOR CHARTS):
// - Menggambar Donut Chart & Bar Chart menggunakan Cubic Bezier Vector PDF (`c`).
// - Mencakup 100% SEMUA KELAS pada grafik & tabel statistik (auto-paginated).
// - Matriks Slot Per Siswa di PDF mendukung jumlah slot dinamis (J1..J10+)
//   tanpa kolom Rincian Tanggal.
// =============================================================================
class _PureDartAttendancePdfBuilder {
  static const double pageW = 841.89; // A4 Landscape width (pt)
  static const double pageH = 595.28; // A4 Landscape height (pt)
  static const double margin = 32.0;

  static String _esc(String input) {
    final sanitized = input.replaceAll('–', '-').replaceAll('—', '-').replaceAll('•', '|').replaceAll(RegExp(r'[^\x20-\x7E]'), '');
    return sanitized.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
  }

  static String _clip(String text, int maxChars) {
    if (text.length <= maxChars) return text;
    return '${text.substring(0, maxChars - 2)}..';
  }

  static void _drawTopReportBanner(
    StringBuffer sb, {
    required String schoolName,
    required String subtitle,
    required String periodLabel,
    required String classFilterLabel,
    required String printedAtLabel,
    required double overallGlobalRate,
    required double overallSlotRate,
  }) {
    final double curY = pageH - margin;
    sb.writeln('0.96 0.97 0.99 rg');
    sb.writeln('$margin ${curY - 46} ${pageW - margin * 2} 46 re f');
    sb.writeln('0.31 0.27 0.90 rg');
    sb.writeln('$margin ${curY - 46} 4 46 re f');

    sb.writeln('0.12 0.16 0.23 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 11.5,
      x: margin + 14,
      y: curY - 15,
      text: '$schoolName - $subtitle',
    );
    sb.writeln('0.39 0.45 0.55 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 8.0,
      x: margin + 14,
      y: curY - 28,
      text: '${AppHelper.translate('period_label')}: $periodLabel   |   ${AppHelper.translate('class_label')}: $classFilterLabel   |   ${AppHelper.translate('printed_label')}: $printedAtLabel',
    );
    _drawText(
      sb,
      font: 'F2',
      size: 8.0,
      x: margin + 14,
      y: curY - 40,
      text: '${AppHelper.translate('avg_daily_pct_col')}: ${overallGlobalRate.toStringAsFixed(1)}%   |   ${AppHelper.translate('avg_slot_pct_col')}: ${overallSlotRate.toStringAsFixed(1)}%',
    );
  }

  static void _drawVectorArc(
    StringBuffer sb, {
    required double cx,
    required double cy,
    required double r,
    required double startAngle,
    required double sweepAngle,
    required double strokeWidth,
    required String rgbStroke,
  }) {
    if (sweepAngle.abs() < 0.001) return;
    sb.writeln('$rgbStroke RG ${strokeWidth.toStringAsFixed(2)} w 0 J');

    final int segments = (sweepAngle.abs() / (math.pi / 2)).ceil().clamp(1, 16);
    final double segAngle = sweepAngle / segments;
    final double k = (4.0 / 3.0) * math.tan(segAngle / 4.0);

    double a1 = startAngle;
    final double xStart = cx + r * math.cos(a1);
    final double yStart = cy + r * math.sin(a1);
    sb.write('${xStart.toStringAsFixed(2)} ${yStart.toStringAsFixed(2)} m ');

    for (int i = 0; i < segments; i++) {
      final double a2 = a1 + segAngle;
      final double cos1 = math.cos(a1);
      final double sin1 = math.sin(a1);
      final double cos2 = math.cos(a2);
      final double sin2 = math.sin(a2);

      final double x0 = cx + r * cos1;
      final double y0 = cy + r * sin1;
      final double x3 = cx + r * cos2;
      final double y3 = cy + r * sin2;

      final double x1 = x0 - k * r * sin1;
      final double y1 = y0 + k * r * cos1;
      final double x2 = x3 + k * r * sin2;
      final double y2 = y3 - k * r * cos2;

      sb.write(
        '${x1.toStringAsFixed(2)} ${y1.toStringAsFixed(2)} '
        '${x2.toStringAsFixed(2)} ${y2.toStringAsFixed(2)} '
        '${x3.toStringAsFixed(2)} ${y3.toStringAsFixed(2)} c ',
      );
      a1 = a2;
    }
    sb.writeln('S');
  }

  static void _drawVectorDonutCard(
    StringBuffer sb, {
    required double x,
    required double y,
    required double w,
    required double h,
    required String title,
    required String centerMain,
    required String centerSub,
    required List<({String label, int count, String rgb})> segments,
  }) {
    sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.8 w');
    sb.writeln(
      '${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${w.toStringAsFixed(1)} ${h.toStringAsFixed(1)} re B',
    );

    sb.writeln('0.15 0.20 0.28 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 8.5,
      x: x + 12,
      y: y + h - 16,
      text: title,
    );

    final double ringCx = x + 56;
    final double ringCy = y + (h - 14) / 2;
    const double ringR = 32.0;
    const double strokeW = 9.5;

    _drawVectorArc(
      sb,
      cx: ringCx,
      cy: ringCy,
      r: ringR,
      startAngle: 0,
      sweepAngle: math.pi * 2,
      strokeWidth: strokeW,
      rgbStroke: '0.90 0.92 0.95',
    );

    final int total = segments.fold(0, (a, b) => a + b.count);
    if (total > 0) {
      double angle = math.pi / 2;
      for (final seg in segments) {
        if (seg.count <= 0) continue;
        final double sweep = -(seg.count / total) * math.pi * 2;
        _drawVectorArc(
          sb,
          cx: ringCx,
          cy: ringCy,
          r: ringR,
          startAngle: angle,
          sweepAngle: sweep,
          strokeWidth: strokeW,
          rgbStroke: seg.rgb,
        );
        angle += sweep;
      }
    }

    sb.writeln('0.08 0.12 0.20 rg');
    _drawText(
      sb,
      font: 'F2',
      size: 11,
      x: ringCx - 14,
      y: ringCy + 1,
      text: centerMain,
    );
    sb.writeln('0.45 0.50 0.58 rg');
    _drawText(
      sb,
      font: 'F1',
      size: 6.8,
      x: ringCx - 14,
      y: ringCy - 9,
      text: centerSub,
    );

    double legY = y + h - 36;
    for (final seg in segments) {
      final double pct = total > 0 ? (seg.count / total) * 100 : 0.0;
      sb.writeln('${seg.rgb} rg');
      sb.writeln(
        '${(x + 106).toStringAsFixed(1)} ${(legY + 1).toStringAsFixed(1)} 6 6 re f',
      );
      sb.writeln('0.18 0.23 0.31 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 7.5,
        x: x + 116,
        y: legY + 1,
        text: '${seg.label}: ${seg.count} (${pct.toStringAsFixed(0)}%)',
      );
      legY -= 16;
    }
  }

  static void _drawInlineVectorBar(
    StringBuffer sb, {
    required double x,
    required double y,
    required double width,
    required double height,
    required double percent,
    String? customRgb,
  }) {
    final double clamped = percent.clamp(0.0, 100.0);
    sb.writeln('0.90 0.92 0.95 rg');
    sb.writeln(
      '${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${width.toStringAsFixed(1)} ${height.toStringAsFixed(1)} re f',
    );

    if (customRgb != null) {
      sb.writeln('$customRgb rg');
    } else if (clamped >= 80) {
      sb.writeln('0.06 0.73 0.51 rg');
    } else if (clamped >= 60) {
      sb.writeln('0.96 0.62 0.04 rg');
    } else {
      sb.writeln('0.96 0.25 0.37 rg');
    }

    final double fillW = (width * (clamped / 100.0)).clamp(0.0, width);
    if (fillW > 0.5) {
      sb.writeln(
        '${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} ${fillW.toStringAsFixed(1)} ${height.toStringAsFixed(1)} re f',
      );
    }
  }

  static Uint8List buildReportPdf({
    required String schoolName,
    required String periodLabel,
    required String classFilterLabel,
    required String printedAtLabel,
    required double overallGlobalRate,
    required double overallSlotRate,
    required int presentCount,
    required int permitCount,
    required int sickCount,
    required int absentCount,
    required int slotPresent,
    required int slotPermit,
    required int slotSick,
    required int slotAbsent,
    required int maxSlotCount,
    required Map<String, List<MapEntry<StudentAdmissionModel, StudentInstStats>>> groupedByClass,
    required List<ClassGroupReportSummary> classSummaries,
    required List<MapEntry<StudentAdmissionModel, StudentInstStats>> diligentStudents,
    required List<MapEntry<StudentAdmissionModel, StudentInstStats>> truantStudents,
  }) {
    final List<String> pageStreams = [];

    // =========================================================================
    // BAGIAN 1: HALAMAN STATISTIK & GRAFIK VEKTOR SELURUH KELAS (AUTO-PAGINATED)
    // =========================================================================
    final List<({String title, double width})> classCols = [
      (title: 'No', width: 22),
      (title: AppHelper.translate('class_name_col'), width: 82),
      (title: AppHelper.translate('students'), width: 34),
      (title: AppHelper.translate('present_p_col'), width: 38),
      (title: AppHelper.translate('early_short'), width: 32),
      (title: AppHelper.translate('late_short'), width: 32),
      (title: AppHelper.translate('permit_i_col'), width: 32),
      (title: AppHelper.translate('sick_s_col'), width: 34),
      (title: AppHelper.translate('absent_a_col'), width: 34),
      (title: AppHelper.translate('daily_pct_col'), width: 46),
      (title: 'Slot P', width: 36),
      (title: 'Slot I', width: 34),
      (title: 'Slot S', width: 34),
      (title: 'Slot A', width: 34),
      (title: '% Slot', width: 44),
      (title: 'Rajin', width: 32),
      (title: 'Rawan', width: 34),
      (title: AppHelper.translate('daily_and_slot_chart_col'), width: 143),
    ];

    int classIdx = 0;
    bool isFirstStatPage = true;

    while (classIdx < classSummaries.length || isFirstStatPage) {
      final sb = StringBuffer();
      _drawTopReportBanner(
        sb,
        schoolName: schoolName,
        subtitle: 'DASHBOARD STATISTIK & GRAFIK KEHADIRAN PER KELAS (${classSummaries.length} KELAS)',
        periodLabel: periodLabel,
        classFilterLabel: classFilterLabel,
        printedAtLabel: printedAtLabel,
        overallGlobalRate: overallGlobalRate,
        overallSlotRate: overallSlotRate,
      );

      double curY = pageH - margin - 56;

      if (isFirstStatPage) {
        const double cardH = 112.0;
        const double gap = 12.0;
        final double cardW = (pageW - margin * 2 - gap * 2) / 3;

        _drawVectorDonutCard(
          sb,
          x: margin,
          y: curY - cardH,
          w: cardW,
          h: cardH,
          title: '1. GRAFIK KEHADIRAN HARIAN',
          centerMain: '${overallGlobalRate.toStringAsFixed(0)}%',
          centerSub: AppHelper.translate('daily_short'),
          segments: [
            (label: AppHelper.translate('present_p_col'), count: presentCount, rgb: '0.06 0.73 0.51'),
            (label: AppHelper.translate('permit_i_col'), count: permitCount, rgb: '0.23 0.51 0.96'),
            (label: AppHelper.translate('sick_s_col'), count: sickCount, rgb: '0.96 0.62 0.04'),
            (label: AppHelper.translate('absent_a_col'), count: absentCount, rgb: '0.96 0.25 0.37'),
          ],
        );

        _drawVectorDonutCard(
          sb,
          x: margin + cardW + gap,
          y: curY - cardH,
          w: cardW,
          h: cardH,
          title: '2. GRAFIK JAM PELAJARAN (SLOT)',
          centerMain: '${overallSlotRate.toStringAsFixed(0)}%',
          centerSub: 'Slot Mapel',
          segments: [
            (label: 'Slot P', count: slotPresent, rgb: '0.31 0.27 0.90'),
            (label: 'Slot I', count: slotPermit, rgb: '0.23 0.51 0.96'),
            (label: 'Slot S', count: slotSick, rgb: '0.96 0.62 0.04'),
            (label: 'Slot A', count: slotAbsent, rgb: '0.96 0.25 0.37'),
          ],
        );

        final double c3X = margin + (cardW + gap) * 2;
        final double c3Y = curY - cardH;
        sb.writeln('0.98 0.99 1.00 rg 0.88 0.91 0.95 RG 0.8 w');
        sb.writeln(
          '${c3X.toStringAsFixed(1)} ${c3Y.toStringAsFixed(1)} ${cardW.toStringAsFixed(1)} ${cardH.toStringAsFixed(1)} re B',
        );
        sb.writeln('0.15 0.20 0.28 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 8.5,
          x: c3X + 12,
          y: c3Y + cardH - 16,
          text: '3. PROPORSI KEDISIPLINAN SISWA',
        );

        final int totalStudentsAll = classSummaries.fold(0, (a, b) => a + b.studentCount);
        final int totalDiligentAll = diligentStudents.length;
        final int totalTruantAll = truantStudents.length;
        final int totalNormalAll = math.max(
          0,
          totalStudentsAll - totalDiligentAll - totalTruantAll,
        );

        final double pctDiligent = totalStudentsAll > 0 ? (totalDiligentAll / totalStudentsAll) * 100 : 0.0;
        final double pctNormal = totalStudentsAll > 0 ? (totalNormalAll / totalStudentsAll) * 100 : 0.0;
        final double pctTruant = totalStudentsAll > 0 ? (totalTruantAll / totalStudentsAll) * 100 : 0.0;

        double barY = c3Y + cardH - 36;
        final catItems = [
          (AppHelper.translate('exemplary_zero_absent_label'), totalDiligentAll, pctDiligent, '0.06 0.73 0.51'),
          ('Disiplin Reguler', totalNormalAll, pctNormal, '0.23 0.51 0.96'),
          (AppHelper.translate('truant_risk_col'), totalTruantAll, pctTruant, '0.96 0.25 0.37'),
        ];

        for (final item in catItems) {
          sb.writeln('0.18 0.23 0.31 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 7.3,
            x: c3X + 12,
            y: barY + 7,
            text: '${item.$1}: ${item.$2} ${AppHelper.translate('students')} (${item.$3.toStringAsFixed(0)}%)',
          );
          _drawInlineVectorBar(
            sb,
            x: c3X + 12,
            y: barY - 1,
            width: cardW - 24,
            height: 5.5,
            percent: item.$3,
            customRgb: item.$4,
          );
          barY -= 25;
        }

        curY -= (cardH + 14);
      }

      sb.writeln('0.12 0.16 0.23 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 9.2,
        x: margin,
        y: curY,
        text: isFirstStatPage ? 'TABEL STATISTIK & GRAFIK PERBANDINGAN SELURUH KELAS (MENCAKUP SEMUA ${classSummaries.length} KELAS)' : 'LANJUTAN TABEL STATISTIK & GRAFIK PERBANDINGAN KELAS',
      );
      curY -= 7;

      const double headerH = 18.0;
      sb.writeln('0.31 0.27 0.90 rg');
      sb.writeln(
        '$margin ${curY - headerH} ${pageW - margin * 2} $headerH re f',
      );
      sb.writeln('1 1 1 rg');

      double colX = margin;
      for (final col in classCols) {
        _drawText(
          sb,
          font: 'F2',
          size: 7.0,
          x: colX + 2.5,
          y: curY - 12,
          text: col.title,
        );
        colX += col.width;
      }
      curY -= headerH;

      const double rowH = 17.5;
      while (classIdx < classSummaries.length && (curY - rowH) >= (margin + 32)) {
        final cs = classSummaries[classIdx];
        if (classIdx.isOdd) {
          sb.writeln('0.97 0.98 0.99 rg');
          sb.writeln(
            '$margin ${curY - rowH} ${pageW - margin * 2} $rowH re f',
          );
        }
        sb.writeln('0.89 0.91 0.94 RG 0.5 w');
        sb.writeln(
          '$margin ${curY - rowH} m ${pageW - margin} ${curY - rowH} l S',
        );

        final vals = [
          '${classIdx + 1}',
          _clip(cs.className, 14),
          '${cs.studentCount}',
          '${cs.totalPresent}',
          '${cs.totalEarly}',
          '${cs.totalLate + cs.totalLateAndEarly}',
          '${cs.totalPermit}',
          '${cs.totalSick}',
          '${cs.totalAbsent}',
          '${cs.avgDailyPercent.toStringAsFixed(1)}%',
          '${cs.totalSlotPresent}',
          '${cs.totalSlotPermit}',
          '${cs.totalSlotSick}',
          '${cs.totalSlotAbsent}',
          '${cs.avgSlotPercent.toStringAsFixed(1)}%',
          '${cs.diligentCount}',
          '${cs.truantCount}',
        ];

        sb.writeln('0.15 0.20 0.28 rg');
        double cx = margin;
        for (int c = 0; c < vals.length; c++) {
          _drawText(
            sb,
            font: (c == 1 || c == 9 || c == 14) ? 'F2' : 'F1',
            size: 7.1,
            x: cx + 2.5,
            y: curY - 11.5,
            text: vals[c],
          );
          cx += classCols[c].width;
        }

        final double barMaxW = classCols.last.width - 8;
        _drawInlineVectorBar(
          sb,
          x: cx + 3,
          y: curY - 7.5,
          width: barMaxW,
          height: 4.2,
          percent: cs.avgDailyPercent,
          customRgb: '0.06 0.73 0.51',
        );
        _drawInlineVectorBar(
          sb,
          x: cx + 3,
          y: curY - 13.5,
          width: barMaxW,
          height: 4.2,
          percent: cs.avgSlotPercent,
          customRgb: '0.31 0.27 0.90',
        );

        curY -= rowH;
        classIdx++;
      }

      if (classIdx >= classSummaries.length) {
        sb.writeln('0.92 0.94 0.97 rg');
        sb.writeln(
          '$margin ${curY - rowH} ${pageW - margin * 2} $rowH re f',
        );
        final int totSt = classSummaries.fold(0, (a, b) => a + b.studentCount);
        final int totDil = classSummaries.fold(0, (a, b) => a + b.diligentCount);
        final int totTru = classSummaries.fold(0, (a, b) => a + b.truantCount);

        final totVals = [
          '',
          'TOTAL / RATA2',
          '$totSt',
          '${classSummaries.fold(0, (a, b) => a + b.totalPresent)}',
          '${classSummaries.fold(0, (a, b) => a + b.totalEarly)}',
          '${classSummaries.fold(0, (a, b) => a + b.totalLate + b.totalLateAndEarly)}',
          '${classSummaries.fold(0, (a, b) => a + b.totalPermit)}',
          '${classSummaries.fold(0, (a, b) => a + b.totalSick)}',
          '${classSummaries.fold(0, (a, b) => a + b.totalAbsent)}',
          '${overallGlobalRate.toStringAsFixed(1)}%',
          '${classSummaries.fold(0, (a, b) => a + b.totalSlotPresent)}',
          '${classSummaries.fold(0, (a, b) => a + b.totalSlotPermit)}',
          '${classSummaries.fold(0, (a, b) => a + b.totalSlotSick)}',
          '${classSummaries.fold(0, (a, b) => a + b.totalSlotAbsent)}',
          '${overallSlotRate.toStringAsFixed(1)}%',
          '$totDil',
          '$totTru',
        ];

        sb.writeln('0.08 0.12 0.20 rg');
        double cx = margin;
        for (int c = 0; c < totVals.length; c++) {
          _drawText(
            sb,
            font: 'F2',
            size: 7.0,
            x: cx + 2.5,
            y: curY - 11.5,
            text: totVals[c],
          );
          cx += classCols[c].width;
        }
        final double barMaxW = classCols.last.width - 8;
        _drawInlineVectorBar(
          sb,
          x: cx + 3,
          y: curY - 7.5,
          width: barMaxW,
          height: 4.2,
          percent: overallGlobalRate,
          customRgb: '0.06 0.73 0.51',
        );
        _drawInlineVectorBar(
          sb,
          x: cx + 3,
          y: curY - 13.5,
          width: barMaxW,
          height: 4.2,
          percent: overallSlotRate,
          customRgb: '0.31 0.27 0.90',
        );
      }

      isFirstStatPage = false;
      pageStreams.add(sb.toString());
    }

    // =========================================================================
    // BAGIAN 2: LAPORAN ANALITIK SISWA PALING RAJIN VS SERING BOLOS / RAWAN
    // =========================================================================
    {
      final sb = StringBuffer();
      _drawTopReportBanner(
        sb,
        schoolName: schoolName,
        subtitle: 'LAPORAN ANALITIK KEDISIPLINAN: SISWA RAJIN & RAWAN BOLOS',
        periodLabel: periodLabel,
        classFilterLabel: classFilterLabel,
        printedAtLabel: printedAtLabel,
        overallGlobalRate: overallGlobalRate,
        overallSlotRate: overallSlotRate,
      );

      double curY = pageH - margin - 60;
      final double halfW = (pageW - margin * 2 - 18) / 2;
      final double leftX = margin;
      final double rightX = margin + halfW + 18;

      sb.writeln('0.05 0.55 0.38 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 9.5,
        x: leftX,
        y: curY,
        text: 'I. TOP SISWA PALING RAJIN / TELADAN (0 ALPA HARIAN & 0 SLOT BOLOS)',
      );

      sb.writeln('0.85 0.18 0.30 rg');
      _drawText(
        sb,
        font: 'F2',
        size: 9.5,
        x: rightX,
        y: curY,
        text: 'II. DAFTAR SISWA SERING BOLOS & TERLAMBAT (PRIORITAS BK)',
      );
      curY -= 7;

      const double subHeaderH = 18.0;
      sb.writeln('0.06 0.65 0.46 rg');
      sb.writeln('$leftX ${curY - subHeaderH} $halfW $subHeaderH re f');
      sb.writeln('1 1 1 rg');
      _drawText(sb, font: 'F2', size: 7.2, x: leftX + 4, y: curY - 12, text: '#');
      _drawText(sb, font: 'F2', size: 7.2, x: leftX + 22, y: curY - 12, text: AppHelper.translate('student_name'));
      _drawText(sb, font: 'F2', size: 7.2, x: leftX + 148, y: curY - 12, text: AppHelper.translate('class_label'));
      _drawText(sb, font: 'F2', size: 7.2, x: leftX + 198, y: curY - 12, text: AppHelper.translate('present_p_col'));
      _drawText(sb, font: 'F2', size: 7.2, x: leftX + 252, y: curY - 12, text: AppHelper.translate('present_pct_col'));
      _drawText(sb, font: 'F2', size: 7.2, x: leftX + 295, y: curY - 12, text: 'Grafik');

      sb.writeln('0.88 0.20 0.34 rg');
      sb.writeln('$rightX ${curY - subHeaderH} $halfW $subHeaderH re f');
      sb.writeln('1 1 1 rg');
      _drawText(sb, font: 'F2', size: 7.2, x: rightX + 4, y: curY - 12, text: '#');
      _drawText(sb, font: 'F2', size: 7.2, x: rightX + 22, y: curY - 12, text: AppHelper.translate('student_name'));
      _drawText(sb, font: 'F2', size: 7.2, x: rightX + 142, y: curY - 12, text: AppHelper.translate('class_label'));
      _drawText(sb, font: 'F2', size: 7.2, x: rightX + 188, y: curY - 12, text: AppHelper.translate('absent_a_col'));
      _drawText(sb, font: 'F2', size: 7.2, x: rightX + 242, y: curY - 12, text: AppHelper.translate('late_short'));
      _drawText(sb, font: 'F2', size: 7.2, x: rightX + 272, y: curY - 12, text: '% & Tindak Lanjut');

      curY -= subHeaderH;

      final topDiligent = diligentStudents.take(24).toList();
      final topTruant = truantStudents.take(24).toList();
      final int maxRows = math.max(
        math.max(topDiligent.length, topTruant.length),
        1,
      );

      const double rH = 16.0;
      for (int i = 0; i < maxRows && (curY - rH) >= (margin + 20); i++) {
        if (i.isOdd) {
          sb.writeln('0.97 0.98 0.99 rg');
          sb.writeln('$leftX ${curY - rH} $halfW $rH re f');
          sb.writeln('$rightX ${curY - rH} $halfW $rH re f');
        }

        sb.writeln('0.89 0.91 0.94 RG 0.5 w');
        sb.writeln('$leftX ${curY - rH} m ${leftX + halfW} ${curY - rH} l S');
        sb.writeln('$rightX ${curY - rH} m ${rightX + halfW} ${curY - rH} l S');

        if (i < topDiligent.length) {
          final st = topDiligent[i].key;
          final s = topDiligent[i].value;
          sb.writeln('0.15 0.20 0.28 rg');
          _drawText(sb, font: 'F1', size: 7.2, x: leftX + 4, y: curY - 11, text: '${i + 1}');
          _drawText(
            sb,
            font: 'F2',
            size: 7.2,
            x: leftX + 22,
            y: curY - 11,
            text: _clip(st.name ?? '-', 23),
          );
          _drawText(
            sb,
            font: 'F1',
            size: 7.2,
            x: leftX + 148,
            y: curY - 11,
            text: _clip(st.className ?? '-', 9),
          );
          _drawText(
            sb,
            font: 'F1',
            size: 7.2,
            x: leftX + 198,
            y: curY - 11,
            text: '${s.present}P / ${s.slotPresent}P',
          );
          _drawText(
            sb,
            font: 'F2',
            size: 7.2,
            x: leftX + 252,
            y: curY - 11,
            text: '${s.percent.toStringAsFixed(0)}%',
          );
          _drawInlineVectorBar(
            sb,
            x: leftX + 295,
            y: curY - 10.5,
            width: 75,
            height: 5.5,
            percent: s.percent,
          );
        }

        if (i < topTruant.length) {
          final st = topTruant[i].key;
          final s = topTruant[i].value;
          final String actionLbl = (s.absent >= 3 || s.slotAbsent >= 6) ? AppHelper.translate('bk_call_tag') : (s.absent >= 1 ? AppHelper.translate('homeroom_teacher_tag') : AppHelper.translate('monitoring_tag'));
          sb.writeln('0.15 0.20 0.28 rg');
          _drawText(sb, font: 'F1', size: 7.2, x: rightX + 4, y: curY - 11, text: '${i + 1}');
          _drawText(
            sb,
            font: 'F2',
            size: 7.2,
            x: rightX + 22,
            y: curY - 11,
            text: _clip(st.name ?? '-', 22),
          );
          _drawText(
            sb,
            font: 'F1',
            size: 7.2,
            x: rightX + 142,
            y: curY - 11,
            text: _clip(st.className ?? '-', 8),
          );
          sb.writeln('0.85 0.18 0.30 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 7.2,
            x: rightX + 188,
            y: curY - 11,
            text: '${s.absent}A / ${s.slotAbsent}A',
          );
          sb.writeln('0.15 0.20 0.28 rg');
          _drawText(
            sb,
            font: 'F1',
            size: 7.2,
            x: rightX + 242,
            y: curY - 11,
            text: '${s.totalLateCombined}x',
          );
          _drawText(
            sb,
            font: 'F2',
            size: 7.0,
            x: rightX + 272,
            y: curY - 11,
            text: '${s.percent.toStringAsFixed(0)}% ($actionLbl)',
          );
        }

        curY -= rH;
      }

      pageStreams.add(sb.toString());
    }

    // =========================================================================
    // BAGIAN 3: TABEL REKAPITULASI KEHADIRAN DIKELOMPOKKAN PER KELAS + RATA2
    // =========================================================================
    final List<({String title, double width})> summaryCols = [
      (title: 'No', width: 26),
      (title: AppHelper.translate('student_name'), width: 165),
      (title: AppHelper.translate('class_label'), width: 58),
      (title: AppHelper.translate('present_p_col'), width: 35),
      (title: AppHelper.translate('early_short'), width: 35),
      (title: AppHelper.translate('late_short'), width: 35),
      (title: 'T&C', width: 32),
      (title: AppHelper.translate('permit_i_col'), width: 32),
      (title: AppHelper.translate('sick_s_col'), width: 32),
      (title: AppHelper.translate('absent_a_col'), width: 32),
      (title: AppHelper.translate('daily_pct_col'), width: 46),
      (title: 'Slot P', width: 40),
      (title: 'Slot I', width: 38),
      (title: 'Slot S', width: 38),
      (title: 'Slot A', width: 38),
      (title: '% Slot', width: 44),
      (title: 'Grafik', width: 51),
    ];

    for (final cs in classSummaries) {
      final entries = groupedByClass[cs.className] ?? const [];
      int idxInClass = 0;

      while (idxInClass < entries.length) {
        final sb = StringBuffer();
        _drawTopReportBanner(
          sb,
          schoolName: schoolName,
          subtitle: 'REKAPITULASI KEHADIRAN PER KELAS: ${cs.className}',
          periodLabel: periodLabel,
          classFilterLabel: cs.className,
          printedAtLabel: printedAtLabel,
          overallGlobalRate: cs.avgDailyPercent,
          overallSlotRate: cs.avgSlotPercent,
        );

        double curY = pageH - margin - 58;

        sb.writeln('0.93 0.95 1.00 rg');
        sb.writeln('$margin ${curY - 20} ${pageW - margin * 2} 20 re f');
        sb.writeln('0.19 0.18 0.51 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 8.8,
          x: margin + 8,
          y: curY - 13,
          text:
              '${AppHelper.translate('class_label').toUpperCase()}: ${cs.className} (${cs.studentCount} ${AppHelper.translate('students')})   |   ${AppHelper.translate('avg_daily_pct_col')}: ${cs.avgDailyPercent.toStringAsFixed(1)}%   |   ${AppHelper.translate('avg_slot_pct_col')}: ${cs.avgSlotPercent.toStringAsFixed(1)}%',
        );
        _drawInlineVectorBar(
          sb,
          x: pageW - margin - 110,
          y: curY - 13,
          width: 100,
          height: 6,
          percent: cs.avgDailyPercent,
        );
        curY -= 24;

        const double headerH = 19.0;
        sb.writeln('0.31 0.27 0.90 rg');
        sb.writeln(
          '$margin ${curY - headerH} ${pageW - margin * 2} $headerH re f',
        );
        sb.writeln('1 1 1 rg');

        double colX = margin;
        for (final col in summaryCols) {
          _drawText(
            sb,
            font: 'F2',
            size: 7.1,
            x: colX + 3,
            y: curY - 12.5,
            text: col.title,
          );
          colX += col.width;
        }
        curY -= headerH;

        const double rowH = 16.0;
        while (idxInClass < entries.length && (curY - rowH) >= (margin + 38)) {
          final entry = entries[idxInClass];
          final st = entry.key;
          final stats = entry.value;

          if (idxInClass.isOdd) {
            sb.writeln('0.97 0.98 0.99 rg');
            sb.writeln(
              '$margin ${curY - rowH} ${pageW - margin * 2} $rowH re f',
            );
          }

          sb.writeln('0.89 0.91 0.94 RG 0.5 w');
          sb.writeln(
            '$margin ${curY - rowH} m ${pageW - margin} ${curY - rowH} l S',
          );

          final List<String> vals = [
            '${idxInClass + 1}',
            _clip(st.name ?? '-', 30),
            _clip(st.className ?? '-', 10),
            '${stats.present}',
            '${stats.early}',
            '${stats.late}',
            '${stats.lateAndEarly}',
            '${stats.permit}',
            '${stats.sick}',
            '${stats.absent}',
            '${stats.percent.toStringAsFixed(0)}%',
            '${stats.slotPresent}',
            '${stats.slotPermit}',
            '${stats.slotSick}',
            '${stats.slotAbsent}',
            '${stats.slotPercent.toStringAsFixed(0)}%',
          ];

          sb.writeln('0.15 0.20 0.28 rg');
          double cx = margin;
          for (int c = 0; c < vals.length; c++) {
            _drawText(
              sb,
              font: (c == 1 || c == 10 || c == 15) ? 'F2' : 'F1',
              size: 7.3,
              x: cx + 3,
              y: curY - 11,
              text: vals[c],
            );
            cx += summaryCols[c].width;
          }

          _drawInlineVectorBar(
            sb,
            x: cx + 3,
            y: curY - 10.5,
            width: summaryCols.last.width - 8,
            height: 5.5,
            percent: stats.percent,
          );

          curY -= rowH;
          idxInClass++;
        }

        if (idxInClass >= entries.length) {
          sb.writeln('0.92 0.94 0.97 rg');
          sb.writeln(
            '$margin ${curY - rowH} ${pageW - margin * 2} $rowH re f',
          );
          final List<String> avgVals = [
            '',
            'TOTAL & RATA-RATA KELAS ${cs.className}',
            '${cs.studentCount} ${AppHelper.translate('students')}',
            '${cs.totalPresent}',
            '${cs.totalEarly}',
            '${cs.totalLate}',
            '${cs.totalLateAndEarly}',
            '${cs.totalPermit}',
            '${cs.totalSick}',
            '${cs.totalAbsent}',
            '${cs.avgDailyPercent.toStringAsFixed(1)}%',
            '${cs.totalSlotPresent}',
            '${cs.totalSlotPermit}',
            '${cs.totalSlotSick}',
            '${cs.totalSlotAbsent}',
            '${cs.avgSlotPercent.toStringAsFixed(1)}%',
          ];

          sb.writeln('0.08 0.12 0.20 rg');
          double cx = margin;
          for (int c = 0; c < avgVals.length; c++) {
            _drawText(
              sb,
              font: 'F2',
              size: 7.3,
              x: cx + 3,
              y: curY - 11,
              text: avgVals[c],
            );
            cx += summaryCols[c].width;
          }
          _drawInlineVectorBar(
            sb,
            x: cx + 3,
            y: curY - 10.5,
            width: summaryCols.last.width - 8,
            height: 5.5,
            percent: cs.avgDailyPercent,
          );
        }

        pageStreams.add(sb.toString());
      }
    }

    // =========================================================================
    // BAGIAN 4: MATRIKS ABSENSI SLOT PER SISWA (GROUPING PER KELAS,
    //           1 SISWA = 1 BARIS, DINAMIS J1..J{maxSlotCount} SESUAI MAX SLOT!)
    // =========================================================================
    final int slotCount = math.max(1, maxSlotCount);
    const double totalTableW = pageW - margin * 2; // 777.89 pt
    const double fixedColsW = 24.0 + 165.0 + 32.0 + 30.0 + 30.0 + 30.0 + 42.0 + 58.0; // 411 pt
    final double singleSlotColW = (totalTableW - fixedColsW) / slotCount;

    final List<({String title, double width})> slotMatrixCols = [
      (title: 'No', width: 24),
      (title: AppHelper.translate('student_name'), width: 165),
      (title: 'Tot P', width: 32),
      (title: 'Tot I', width: 30),
      (title: 'Tot S', width: 30),
      (title: 'Tot A', width: 30),
      (title: '% Slot', width: 42),
      for (int s = 1; s <= slotCount; s++) (title: 'J$s', width: singleSlotColW),
      (title: 'Grafik', width: 58),
    ];

    for (final cs in classSummaries) {
      final entries = groupedByClass[cs.className] ?? const [];
      int idxInClass = 0;

      while (idxInClass < entries.length) {
        final sb = StringBuffer();
        _drawTopReportBanner(
          sb,
          schoolName: schoolName,
          subtitle: 'MATRIKS ABSENSI JAM PELAJARAN (SLOT J1..J$slotCount) PER SISWA - KELAS ${cs.className}',
          periodLabel: periodLabel,
          classFilterLabel: cs.className,
          printedAtLabel: printedAtLabel,
          overallGlobalRate: cs.avgDailyPercent,
          overallSlotRate: cs.avgSlotPercent,
        );

        double curY = pageH - margin - 56;

        // Hint Box / Legend untuk Kode P, I, S, A
        sb.writeln('1.00 0.97 0.88 rg 0.96 0.62 0.04 RG 0.6 w');
        sb.writeln('$margin ${curY - 17} ${pageW - margin * 2} 17 re B');
        sb.writeln('0.55 0.25 0.04 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 7.5,
          x: margin + 8,
          y: curY - 11.5,
          text: AppHelper.translate('slot_matrix_pdf_guide'),
        );
        curY -= 21;

        // Class Banner
        sb.writeln('0.93 0.95 1.00 rg');
        sb.writeln('$margin ${curY - 18} ${pageW - margin * 2} 18 re f');
        sb.writeln('0.19 0.18 0.51 rg');
        _drawText(
          sb,
          font: 'F2',
          size: 8.2,
          x: margin + 8,
          y: curY - 12,
          text: '${AppHelper.translate('class_label').toUpperCase()}: ${cs.className} (${cs.studentCount} ${AppHelper.translate('students')})   |   ${AppHelper.translate('avg_slot_pct_col')}: ${cs.avgSlotPercent.toStringAsFixed(1)}%',
        );
        _drawInlineVectorBar(
          sb,
          x: pageW - margin - 110,
          y: curY - 12,
          width: 100,
          height: 5.5,
          percent: cs.avgSlotPercent,
        );
        curY -= 22;

        const double headerH = 18.5;
        sb.writeln('0.15 0.23 0.38 rg');
        sb.writeln(
          '$margin ${curY - headerH} ${pageW - margin * 2} $headerH re f',
        );
        sb.writeln('1 1 1 rg');

        double colX = margin;
        for (final col in slotMatrixCols) {
          _drawText(
            sb,
            font: 'F2',
            size: 7.1,
            x: colX + 2.5,
            y: curY - 12,
            text: col.title,
          );
          colX += col.width;
        }
        curY -= headerH;

        const double rowH = 15.5;
        while (idxInClass < entries.length && (curY - rowH) >= (margin + 36)) {
          final entry = entries[idxInClass];
          final st = entry.key;
          final stats = entry.value;

          if (idxInClass.isOdd) {
            sb.writeln('0.97 0.98 0.99 rg');
            sb.writeln(
              '$margin ${curY - rowH} ${pageW - margin * 2} $rowH re f',
            );
          }

          sb.writeln('0.89 0.91 0.94 RG 0.5 w');
          sb.writeln(
            '$margin ${curY - rowH} m ${pageW - margin} ${curY - rowH} l S',
          );

          final vals = [
            '${idxInClass + 1}',
            _clip(st.name ?? '-', 29),
            '${stats.slotPresent}',
            '${stats.slotPermit}',
            '${stats.slotSick}',
            '${stats.slotAbsent}',
            '${stats.slotPercent.toStringAsFixed(0)}%',
            for (int s = 1; s <= slotCount; s++) _clip(stats.summarizeSlotNonPresentOnly(s), 7),
          ];

          sb.writeln('0.15 0.20 0.28 rg');
          double cx = margin;
          for (int c = 0; c < vals.length; c++) {
            _drawText(
              sb,
              font: (c == 1 || c == 6) ? 'F2' : 'F1',
              size: 7.0,
              x: cx + 2.5,
              y: curY - 11,
              text: vals[c],
            );
            cx += slotMatrixCols[c].width;
          }

          // Vector progress bar in the last column
          _drawInlineVectorBar(
            sb,
            x: cx + 3,
            y: curY - 10.5,
            width: slotMatrixCols.last.width - 8,
            height: 5.5,
            percent: stats.slotPercent,
          );

          curY -= rowH;
          idxInClass++;
        }

        if (idxInClass >= entries.length) {
          sb.writeln('0.92 0.94 0.97 rg');
          sb.writeln(
            '$margin ${curY - rowH} ${pageW - margin * 2} $rowH re f',
          );
          sb.writeln('0.08 0.12 0.20 rg');
          _drawText(
            sb,
            font: 'F2',
            size: 7.3,
            x: margin + 28,
            y: curY - 11,
            text: '${cs.className}:   P: ${cs.totalSlotPresent}  |  I: ${cs.totalSlotPermit}  |  S: ${cs.totalSlotSick}  |  A: ${cs.totalSlotAbsent}   |   ${AppHelper.translate('average_short')}: ${cs.avgSlotPercent.toStringAsFixed(1)}%',
          );
          _drawInlineVectorBar(
            sb,
            x: pageW - margin - slotMatrixCols.last.width + 3,
            y: curY - 10.5,
            width: slotMatrixCols.last.width - 8,
            height: 5.5,
            percent: cs.avgSlotPercent,
          );
        }

        pageStreams.add(sb.toString());
      }
    }

    // Add footer page numbers to all pages
    final int totalPages = pageStreams.length;
    for (int i = 0; i < totalPages; i++) {
      final footerSb = StringBuffer(pageStreams[i]);
      footerSb.writeln('0.45 0.50 0.58 rg');
      _drawText(
        footerSb,
        font: 'F1',
        size: 8,
        x: pageW - margin - 85,
        y: margin - 12,
        text: 'Halaman ${i + 1} dari $totalPages',
      );
      pageStreams[i] = footerSb.toString();
    }

    return _compilePdfDocument(pageStreams);
  }

  static void _drawText(
    StringBuffer sb, {
    required String font,
    required double size,
    required double x,
    required double y,
    required String text,
  }) {
    sb.writeln(
      'BT /$font $size Tf ${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} Td (${_esc(text)}) Tj ET',
    );
  }

  static Uint8List _compilePdfDocument(List<String> pageContents) {
    final out = StringBuffer();
    final List<int> offsets = [0];

    void writeObj(int id, String body) {
      offsets.add(out.length);
      out.write('$id 0 obj\n$body\nendobj\n');
    }

    out.write('%PDF-1.4\n');

    writeObj(1, '<< /Type /Catalog /Pages 2 0 R >>');

    final int pageCount = pageContents.length;
    final kids = List.generate(pageCount, (i) => '${5 + i * 2} 0 R').join(' ');
    writeObj(2, '<< /Type /Pages /Kids [$kids] /Count $pageCount >>');

    writeObj(
      3,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    );
    writeObj(
      4,
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    );

    for (int i = 0; i < pageCount; i++) {
      final int pageObjId = 5 + i * 2;
      final int contentObjId = pageObjId + 1;
      final String streamData = pageContents[i];

      writeObj(
        pageObjId,
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $pageW $pageH] '
        '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> '
        '/Contents $contentObjId 0 R >>',
      );
      writeObj(
        contentObjId,
        '<< /Length ${streamData.length} >>\nstream\n$streamData\nendstream',
      );
    }

    final int xrefOffset = out.length;
    final int totalObjs = offsets.length;
    out.write('xref\n0 $totalObjs\n');
    out.write('0000000000 65535 f \n');
    for (int i = 1; i < totalObjs; i++) {
      out.write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    out.write(
      'trailer\n<< /Size $totalObjs /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF',
    );

    return Uint8List.fromList(latin1.encode(out.toString()));
  }
}
