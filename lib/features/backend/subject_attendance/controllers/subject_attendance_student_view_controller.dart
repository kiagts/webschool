import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class SubjectAttendanceStudentViewController extends GetxController {
  final TickerProvider provider;
  final ClassroomModel classroom;
  SubjectAttendanceStudentViewController({required this.provider, required this.classroom});

  final dbRefs = Get.find<FirestoreReferences>();
  UserModel? get user => Get.find<UserController>().userData.value;

  final listData = RxList<SubjectAttendanceModel>([]);
  final selectedSubject = Rxn<SubjectModel>();
  final listSubject = RxList<SubjectModel>([]);
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);

  final startDate = Rxn<DateTime>();
  final endDate = Rxn<DateTime>();

  final currentPage = RxInt(1);
  final pageSize = RxInt(50);
  final totalPages = RxInt(1);
  TabController? tabController;

  // Calendar State
  final isCalendarView = RxBool(false);
  final focusedMonth = Rx<DateTime>(DateTime.now());

  @override
  void onInit() {
    super.onInit();
    ever(listData, (_) {
      if (listData.isNotEmpty && tabController == null) {
        tabController = TabController(length: listData.length, vsync: provider);
      }
    });
  }

  @override
  void onReady() {
    super.onReady();
    fetchAllSubjects();
    refreshData();
  }

  void changeMonth(int offset) {
    final current = focusedMonth.value;
    // Safely calculate new month
    focusedMonth.value = DateTime(current.year, current.month + offset, 1);
  }

  // 🔹 Manual helper to avoid 'DateUtils' import conflicts
  int getDaysInMonth(int year, int month) {
    // DateTime(year, month + 1, 0) gives the last day of the current month
    return DateTime(year, month + 1, 0).day;
  }

  List<SubjectAttendanceModel> getAttendanceForDate(DateTime date) {
    return listData.where((element) {
      if (element.dateTime == null) return false;
      return element.dateTime!.toDate().year == date.year && element.dateTime!.toDate().month == date.month && element.dateTime!.toDate().day == date.day;
    }).toList();
  }

  Future<void> fetchAllSubjects() async {
    try {
      listSubject.value = await AcademyService.getSubjectTAByClass(classId: classroom.id!);
    } catch (e) {
      debugPrint('Error fetching subjects: $e');
      listSubject.clear();
    }
  }

  Future<void> refreshData() async {
    currentPage.value = 1;
    await getAttendance();
  }

  Future<void> getAttendance({int? page}) async {
    if (isLoading.value) return;
    isLoading.value = true;
    if (page == null) firstLoading.value = true;

    try {
      if (user?.id == null) {
        listData.clear();
        totalPages.value = 1;
        return;
      }

      Query query = dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroom.id).where('list_student_id', arrayContains: user!.id);

      if (selectedSubject.value != null) {
        query = query.where('subject_id', isEqualTo: selectedSubject.value?.id);
      }

      if (startDate.value != null && endDate.value != null) {
        final startTimestamp = Timestamp.fromDate(startDate.value!);
        final endTimestamp = Timestamp.fromDate(endDate.value!.add(const Duration(days: 1)));
        query = query.where('date_time', isGreaterThanOrEqualTo: startTimestamp).where('date_time', isLessThan: endTimestamp);
      }

      query = query.orderBy('date_time', descending: true);

      QuerySnapshot countSnapshot = await query.get();
      int totalRecords = countSnapshot.docs.length;
      totalPages.value = (totalRecords / pageSize.value).ceil();
      if (totalPages.value < 1) totalPages.value = 1;

      int pageToFetch = page ?? currentPage.value;
      if (pageToFetch > 1) {
        final lastDoc = await _getLastDocument(pageToFetch);
        if (lastDoc != null) {
          query = query.startAfterDocument(lastDoc);
        } else {
          listData.clear();
          currentPage.value = pageToFetch;
          return;
        }
      }
      query = query.limit(pageSize.value);

      QuerySnapshot getAtt = await query.get();
      List<SubjectAttendanceModel> tmpList = [];

      for (var document in getAtt.docs) {
        try {
          SubjectAttendanceModel data = SubjectAttendanceModel.fromFirestore(document);
          if (data.attendanceData?.containsKey(user!.id) ?? false) {
            tmpList.add(data);
          }
        } catch (e) {
          debugPrint('Error parsing document: $e');
        }
      }

      listData.assignAll(tmpList);
      currentPage.value = pageToFetch;

      if (listData.isNotEmpty && (tabController == null || tabController!.length != listData.length)) {
        tabController?.dispose();
        tabController = TabController(length: listData.length, vsync: provider);
      }
    } catch (e) {
      debugPrint('Error fetching attendance: $e');
      listData.clear();
      totalPages.value = 1;
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  Future<DocumentSnapshot?> _getLastDocument(int page) async {
    int docsToSkip = (page - 1) * pageSize.value;
    if (docsToSkip < 0) return null;

    Query query = dbRefs.subjectAttendanceRef.where('classroom_id', isEqualTo: classroom.id).where('list_student_id', arrayContains: user?.id ?? '').orderBy('date_time', descending: true);

    if (selectedSubject.value != null) {
      query = query.where('subject_id', isEqualTo: selectedSubject.value?.id);
    }

    if (startDate.value != null && endDate.value != null) {
      final startTimestamp = Timestamp.fromDate(startDate.value!);
      final endTimestamp = Timestamp.fromDate(endDate.value!.add(const Duration(days: 1)));
      query = query.where('date_time', isGreaterThanOrEqualTo: startTimestamp).where('date_time', isLessThan: endTimestamp);
    }

    query = query.limit(docsToSkip);
    QuerySnapshot snapshot = await query.get();
    return snapshot.docs.isNotEmpty ? snapshot.docs.last : null;
  }

  void clearDateRange() {
    startDate.value = null;
    endDate.value = null;
    refreshData();
  }

  Map<String, int> getAttendanceSummary({required String studentId}) {
    final summary = {
      'present': 0,
      'absent': 0,
      'permission': 0,
      'sick': 0,
      'total': 0,
    };

    for (var attendance in listData) {
      final status = attendance.attendanceData?[studentId]?['status'] ?? '';
      if (status.isNotEmpty) {
        summary['total'] = (summary['total'] ?? 0) + 1;
        if (summary.containsKey(status)) {
          summary[status] = (summary[status] ?? 0) + 1;
        }
      }
    }
    return summary;
  }

  @override
  void onClose() {
    tabController?.dispose();
    super.onClose();
  }
}
