// teacher_attendance_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/teacher_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class AttendanceRecord {
  final String date;
  final String subjectName;
  final String classroomName;
  final String status;
  final String? note;

  AttendanceRecord({
    required this.date,
    required this.subjectName,
    required this.classroomName,
    required this.status,
    this.note,
  });
}

class TeacherAttendanceViewController extends GetxController {
  final BuildContext context;

  TeacherAttendanceViewController({required this.context});

  final firestoreRefs = FirestoreReferences.instance;
  final RxList<Map<String, List<AttendanceRecord>>> groupedAttendance = <Map<String, List<AttendanceRecord>>>[].obs;
  Rxn<UserModel> user = Get.find<UserController>().userData;
  final RxMap<String, String> classroomNames = <String, String>{}.obs;
  final RxMap<String, String> subjectNames = <String, String>{}.obs;
  final RxBool isLoading = true.obs;
  String? institutionId;
  String? teacherId; // This should be set based on the logged-in user

  @override
  void onReady() {
    super.onReady();
    // In a real app, teacherId would come from the authenticated user
    teacherId = user.value?.id;
    fetchAttendance();
  }

  Future<void> fetchAttendance() async {
    try {
      isLoading.value = true;

      // Fetch classrooms
      List<ClassroomModel> classroomData = await AcademyService.getClassroom();
      classroomNames.value = {for (var doc in classroomData) doc.id!: doc.name ?? 'Unknown'};

      // Fetch subjects
      List<SubjectModel> subjectData = await AcademyService.getSubject('');
      subjectNames.value = {for (var doc in subjectData) doc.id!: doc.name ?? 'Unknown'};

      // Fetch teacher's attendance records
      QuerySnapshot attendanceSnapshot = await firestoreRefs.teacherAttendanceRef.where('teacherId', isEqualTo: teacherId).orderBy('date', descending: true).get();

      // Convert to AttendanceRecord objects
      List<AttendanceRecord> records = attendanceSnapshot.docs.map((doc) {
        final data = TeacherAttendanceModel.fromFirestore(doc);
        // Debug log to verify the note field
        debugPrint('Fetched record for ${data.date}: subject=${data.subjectId}, note=${data.note}');
        return AttendanceRecord(
          date: data.date ?? '',
          subjectName: subjectNames[data.subjectId] ?? 'Unknown',
          classroomName: classroomNames[data.classroomId] ?? 'Unknown',
          status: data.status ?? 'unknown',
          note: data.note,
        );
      }).toList();

      // Group records by date
      Map<String, List<AttendanceRecord>> groupedByDate = {};
      for (var record in records) {
        if (!groupedByDate.containsKey(record.date)) {
          groupedByDate[record.date] = [];
        }
        groupedByDate[record.date]!.add(record);
      }

      // Convert to a list for the UI, sorted by date (descending)
      groupedAttendance.value = groupedByDate.entries.map((entry) {
        // Debug log to verify notes after grouping
        debugPrint('Grouped records for ${entry.key}: ${entry.value.map((r) => r.note).toList()}');
        return {entry.key: entry.value};
      }).toList();
    } catch (e) {
      debugPrint('Error fetching teacher attendance: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load attendance: $e')),
      );
    } finally {
      isLoading.value = false;
    }
  }
}
