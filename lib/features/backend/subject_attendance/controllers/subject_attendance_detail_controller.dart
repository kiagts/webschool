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

  final SubjectAttendanceModel attendanceRecord;

  SubjectAttendanceDetailController({required this.attendanceRecord});

  final isLoading = false.obs;
  final subject = Rxn<SubjectModel>();
  final classroom = Rxn<ClassroomModel>();
  final teacher = Rxn<UserModel>();

  final studentList = <StudentAttendanceStatus>[].obs;

  // Interactive UI State
  final selectedFilter = 'all'.obs; // 'all' | 'attention' | 'present' | 'absent' | 'sick' | 'permission'
  final searchQuery = ''.obs;
  final touchedPieIndex = (-1).obs;

  final stats = <String, int>{
    'present': 0,
    'absent': 0,
    'sick': 0,
    'permission': 0,
    'unknown': 0,
  }.obs;

  int get nonPresentCount => (stats['absent'] ?? 0) + (stats['sick'] ?? 0) + (stats['permission'] ?? 0);

  double get attendancePercentage {
    final total = studentList.length;
    if (total == 0) return 0.0;
    return ((stats['present'] ?? 0) / total) * 100.0;
  }

  List<StudentAttendanceStatus> get filteredStudentList {
    final q = searchQuery.value.trim().toLowerCase();
    final f = selectedFilter.value;

    return studentList.where((item) {
      if (q.isNotEmpty) {
        final nameMatch = (item.student.name ?? '').toLowerCase().contains(q);
        final noteMatch = item.note.toLowerCase().contains(q);
        if (!nameMatch && !noteMatch) return false;
      }

      if (f == 'attention') {
        return item.status == 'absent' || item.status == 'sick' || item.status == 'permission';
      }
      if (f != 'all') {
        return item.status == f;
      }
      return true;
    }).toList();
  }

  void toggleFilter(String filterKey) {
    if (selectedFilter.value == filterKey) {
      selectedFilter.value = 'all';
    } else {
      selectedFilter.value = filterKey;
    }
  }

  @override
  void onInit() {
    super.onInit();
    _initData();
  }

  Future<void> _initData() async {
    isLoading.value = true;
    try {
      // Execute all 4 fetches concurrently in a single network round-trip
      await Future.wait([
        _fetchSubject(),
        _fetchClassroom(),
        _fetchTeacher(),
        _fetchStudentsAndMapStatus(),
      ]);

      _calculateStats();
    } catch (e) {
      // ignore: avoid_print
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
      // ignore: avoid_print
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
      // ignore: avoid_print
      print("Error fetching classroom: $e");
    }
  }

  Future<void> _fetchTeacher() async {
    if ((attendanceRecord.teacherId ?? '').isEmpty) return;
    try {
      final user = await UserService.getUserById(attendanceRecord.teacherId!);
      teacher.value = user;
    } catch (e) {
      // ignore: avoid_print
      print("Error fetching teacher: $e");
    }
  }

  Future<void> _fetchStudentsAndMapStatus() async {
    if ((attendanceRecord.classroomId ?? '').isEmpty) return;

    try {
      final List<UserModel> students = await UserService.getStudentByClass(attendanceRecord.classroomId!);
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
            note = (data['note'] ?? data['notes'] ?? '')?.toString() ?? '';
          } else if (data is String) {
            status = data;
          }
        }

        final normalized = status.toLowerCase() == 'alpha' ? 'absent' : status.toLowerCase();

        return StudentAttendanceStatus(
          student: student,
          status: normalized,
          note: note,
        );
      }).toList();

      studentList.assignAll(mapped);
    } catch (e) {
      // ignore: avoid_print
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
    if (slots == null || slots.isEmpty) return 'Umum';
    final sorted = List.from(slots)..sort();
    return sorted.join(', ');
  }
}

class StudentAttendanceStatus {
  final UserModel student;
  final String status;
  final String note;

  StudentAttendanceStatus({
    required this.student,
    required this.status,
    required this.note,
  });
}
