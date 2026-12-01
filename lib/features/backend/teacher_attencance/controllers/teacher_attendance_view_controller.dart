import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/teacher_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/helpers/app_helper.dart'; // Import AppHelper
import 'package:skulhub/utils/helpers/capitalize.dart'; // Import Capitalize Extension

class AttendanceRecord {
  final String date;
  final String subjectName;
  final String classroomName;
  final String status;
  final String? note;
  final String slotInfo;
  final List<int> slotNumbers;

  AttendanceRecord({
    required this.date,
    required this.subjectName,
    required this.classroomName,
    required this.status,
    this.note,
    this.slotInfo = '',
    this.slotNumbers = const [],
  });
}

class TeacherAttendanceViewController extends GetxController {
  final firestoreRefs = FirestoreReferences.instance;

  // Data
  final RxList<Map<String, List<AttendanceRecord>>> groupedAttendance = <Map<String, List<AttendanceRecord>>>[].obs;
  final RxList<AttendanceRecord> allRecords = <AttendanceRecord>[].obs;

  final RxMap<String, String> classroomNames = <String, String>{}.obs;
  final RxMap<String, String> subjectNames = <String, String>{}.obs;

  // State
  final RxBool isLoading = true.obs;
  final RxnString errorMessage = RxnString();
  final Rx<DateTime> selectedMonth = DateTime.now().obs;

  // View Mode
  final RxBool isCalendarView = false.obs;
  final Rx<DateTime> calendarSelectedDay = DateTime.now().obs;

  // Statistics
  final RxInt statTotalClasses = 0.obs;
  final RxInt statPresent = 0.obs;
  final RxInt statAbsent = 0.obs;
  final RxInt statSick = 0.obs;
  final RxInt statPermission = 0.obs;

  Rxn<UserModel> user = Get.find<UserController>().userData;
  String? teacherId;

  @override
  void onInit() {
    super.onInit();
    teacherId = user.value?.id;
    calendarSelectedDay.value = DateTime.now();
    fetchAttendance();
  }

  void selectMonth(DateTime date) {
    selectedMonth.value = date;
    calendarSelectedDay.value = date; // Reset selection to start of new month
    fetchAttendance();
  }

  void changeMonth(int offset) {
    final current = selectedMonth.value;
    final newDate = DateTime(current.year, current.month + offset, 1);
    selectMonth(newDate);
  }

  void toggleViewMode() {
    isCalendarView.value = !isCalendarView.value;
  }

  void selectCalendarDay(DateTime date) {
    calendarSelectedDay.value = date;
  }

  int getDaysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  List<AttendanceRecord> getRecordsForSelectedDay() {
    final dateStr = DateFormat('yyyy-MM-dd').format(calendarSelectedDay.value);
    return allRecords.where((r) => r.date == dateStr).toList();
  }

  List<AttendanceRecord> getAttendanceForDate(DateTime date) {
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    return allRecords.where((r) => r.date == dateStr).toList();
  }

  void _calculateStatistics(List<AttendanceRecord> records) {
    int total = 0;
    int present = 0;
    int absent = 0;
    int sick = 0;
    int permission = 0;

    for (var record in records) {
      total++;
      switch (record.status.toLowerCase()) {
        case 'present':
          present++;
          break;
        case 'absent':
          absent++;
          break;
        case 'sick':
          sick++;
          break;
        case 'permission':
          permission++;
          break;
      }
    }

    statTotalClasses.value = total;
    statPresent.value = present;
    statAbsent.value = absent;
    statSick.value = sick;
    statPermission.value = permission;
  }

  Future<void> fetchAttendance() async {
    try {
      isLoading.value = true;
      errorMessage.value = null;

      // 1. Fetch Metadata
      if (classroomNames.isEmpty) {
        List<ClassroomModel> classroomData = await AcademyService.getClassroom();
        classroomNames.value = {for (var doc in classroomData) doc.id!: doc.name ?? AppHelper.translate('unknown').toSentenceCase()};
        List<SubjectModel> subjectData = await AcademyService.getSubject('');
        subjectNames.value = {for (var doc in subjectData) doc.id!: doc.name ?? AppHelper.translate('unknown').toSentenceCase()};
      }

      // 2. Date Filter
      final startOfMonth = DateTime(selectedMonth.value.year, selectedMonth.value.month, 1);
      final endOfMonth = DateTime(selectedMonth.value.year, selectedMonth.value.month + 1, 0);

      final startStr = DateFormat('yyyy-MM-dd').format(startOfMonth);
      final endStr = DateFormat('yyyy-MM-dd').format(endOfMonth);

      if (teacherId == null) {
        isLoading.value = false;
        return;
      }

      QuerySnapshot attendanceSnapshot = await firestoreRefs.teacherAttendanceRef.where('teacherId', isEqualTo: teacherId).where('date', isGreaterThanOrEqualTo: startStr).where('date', isLessThanOrEqualTo: endStr).orderBy('date', descending: true).get();

      List<AttendanceRecord> records = attendanceSnapshot.docs.map((doc) {
        final data = TeacherAttendanceModel.fromFirestore(doc);
        final slots = (data.slotNumbers ?? [])..sort();
        final slotStr = slots.join(", ");

        final subjectName = subjectNames[data.subjectId] ?? AppHelper.translate('unknown_subject').toSentenceCase();
        final classroomName = classroomNames[data.classroomId] ?? AppHelper.translate('unknown_class').toSentenceCase();
        final slotLabel = AppHelper.translate('slot').toSentenceCase();

        return AttendanceRecord(
          date: data.date ?? '',
          subjectName: subjectName,
          classroomName: classroomName,
          status: data.status ?? 'unknown',
          note: data.note,
          slotInfo: slots.isNotEmpty ? "$slotLabel $slotStr" : "",
          slotNumbers: slots,
        );
      }).toList();

      // 5. Client-Side Sorting
      records.sort((a, b) {
        int dateComp = b.date.compareTo(a.date);
        if (dateComp != 0) return dateComp;
        int slotA = a.slotNumbers.isNotEmpty ? a.slotNumbers.first : 999;
        int slotB = b.slotNumbers.isNotEmpty ? b.slotNumbers.first : 999;
        return slotA.compareTo(slotB);
      });

      allRecords.value = records;
      _calculateStatistics(records);

      Map<String, List<AttendanceRecord>> groupedByDate = {};
      for (var record in records) {
        if (!groupedByDate.containsKey(record.date)) {
          groupedByDate[record.date] = [];
        }
        groupedByDate[record.date]!.add(record);
      }

      groupedAttendance.value = groupedByDate.entries.map((entry) {
        return {entry.key: entry.value};
      }).toList();
    } catch (e) {
      debugPrint('Error fetching teacher attendance: $e');
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }
}
