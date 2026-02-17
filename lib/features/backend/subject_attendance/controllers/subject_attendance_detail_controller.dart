import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';

class SubjectAttendanceDetailController extends GetxController {
  final FirestoreReferences firestoreRefs = FirestoreReferences.instance;

  // Passed via Constructor
  final SubjectAttendanceModel attendanceRecord;

  SubjectAttendanceDetailController({required this.attendanceRecord});

  // Observable Data
  final isLoading = false.obs;
  final subject = Rxn<SubjectModel>();
  final classroom = Rxn<ClassroomModel>();
  final teacher = Rxn<UserModel>();

  // List of students combined with their status
  final studentList = <StudentAttendanceStatus>[].obs;

  // Stats for this specific session
  final stats = <String, int>{
    'present': 0,
    'absent': 0,
    'sick': 0,
    'permission': 0,
    'unknown': 0,
  }.obs;

  @override
  void onInit() {
    super.onInit();
    _initData();
  }

  void _initData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchSubject(),
        _fetchClassroom(),
        _fetchTeacher(),
      ]);

      await _fetchStudentsAndMapStatus();
      _calculateStats();
    } catch (e) {
      print("Error loading detail: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchSubject() async {
    if ((attendanceRecord.subjectId ?? '').isEmpty) return;
    try {
      final doc = await firestoreRefs.subjectRef.doc(attendanceRecord.subjectId).get();
      if (doc.exists) {
        subject.value = SubjectModel.fromFirestore(doc);
      }
    } catch (e) {
      print("Error fetching subject: $e");
    }
  }

  Future<void> _fetchClassroom() async {
    if ((attendanceRecord.classroomId ?? '').isEmpty) return;
    try {
      final doc = await firestoreRefs.classroomRef.doc(attendanceRecord.classroomId).get();
      if (doc.exists) {
        classroom.value = ClassroomModel.fromFirestore(doc);
      }
    } catch (e) {
      print("Error fetching classroom: $e");
    }
  }

  Future<void> _fetchTeacher() async {
    if ((attendanceRecord.teacherId ?? '').isEmpty) return;
    try {
      final user = await UserService.getUserById(attendanceRecord.teacherId!);
      teacher.value = user;
    } catch (e) {
      print("Error fetching teacher: $e");
    }
  }

  Future<void> _fetchStudentsAndMapStatus() async {
    if ((attendanceRecord.classroomId ?? '').isEmpty) return;

    try {
      List<UserModel> students = await UserService.getStudentByClass(attendanceRecord.classroomId!);

      // Sort: Name A-Z
      students.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

      final attData = attendanceRecord.attendanceData ?? {};

      final List<StudentAttendanceStatus> mapped = students.map((student) {
        final uid = student.id;

        String status = 'unknown';
        String note = '';

        if (uid != null && attData.containsKey(uid)) {
          final data = attData[uid];
          if (data is Map) {
            status = data['status']?.toString() ?? 'unknown';
            note = data['note']?.toString() ?? '';
          } else if (data is String) {
            status = data;
          }
        }

        return StudentAttendanceStatus(
          student: student,
          status: status.toLowerCase(),
          note: note,
        );
      }).toList();

      studentList.assignAll(mapped);
    } catch (e) {
      print("Error fetching students: $e");
    }
  }

  void _calculateStats() {
    int p = 0, a = 0, s = 0, per = 0, u = 0;
    for (var item in studentList) {
      switch (item.status) {
        case 'present':
          p++;
          break;
        case 'absent':
          a++;
          break;
        case 'sick':
          s++;
          break;
        case 'permission':
          per++;
          break;
        default:
          u++;
          break;
      }
    }
    stats.assignAll({
      'present': p,
      'absent': a,
      'sick': s,
      'permission': per,
      'unknown': u,
    });
  }

  String getSlotText() {
    final slots = attendanceRecord.slotNumbers;
    if (slots == null || slots.isEmpty) return 'General';
    final sorted = List.from(slots)..sort();
    return sorted.join(', ');
  }
}

class StudentAttendanceStatus {
  final UserModel student;
  final String status;
  final String note;

  StudentAttendanceStatus({required this.student, required this.status, required this.note});
}
