import 'package:cloud_firestore/cloud_firestore.dart';

/// 1. Detail proses masuk atau pulang (Check-in/Check-out)
class CheckProcessDetail {
  final Timestamp? time;
  final String status;
  final bool scanned;

  CheckProcessDetail({this.time, required this.status, this.scanned = false});

  factory CheckProcessDetail.fromMap(Map<String, dynamic> map) => CheckProcessDetail(
    time: map['time'],
    status: map['status'] ?? 'none',
    scanned: map['scanned'] ?? false,
  );

  Map<String, dynamic> toMap() => {'time': time, 'status': status, 'scanned': scanned};
}

/// 2. Detail kehadiran per siswa di dalam satu sesi
class AttendanceStudentDetail {
  final String name;
  final String className;
  final String classroomId; // <--- BARU: Menyimpan ID Kelas
  final CheckProcessDetail checkIn;
  final CheckProcessDetail checkOut;
  final String finalStatus;
  final String? notes;

  AttendanceStudentDetail({
    required this.name,
    required this.className,
    required this.classroomId, // <--- BARU
    required this.checkIn,
    required this.checkOut,
    required this.finalStatus,
    this.notes,
  });

  factory AttendanceStudentDetail.fromMap(Map<String, dynamic> map) => AttendanceStudentDetail(
    name: map['name'] ?? 'Unknown',
    className: map['class'] ?? '-',
    classroomId: map['classroom_id'] ?? '', // <--- BARU
    checkIn: CheckProcessDetail.fromMap(map['check_in'] ?? {}),
    checkOut: CheckProcessDetail.fromMap(map['check_out'] ?? {}),
    finalStatus: map['final_status'] ?? 'absent',
    notes: map['notes'],
  );

  Map<String, dynamic> toMap() => {
    'name': name,
    'class': className,
    'classroom_id': classroomId, // <--- BARU
    'check_in': checkIn.toMap(),
    'check_out': checkOut.toMap(),
    'final_status': finalStatus,
    'notes': notes,
  };
}

/// 3. Log aktivitas rekapitulasi (Audit Trail)
class RecapLog {
  final String action;
  final String userId;
  final String userName;
  final Timestamp timestamp;

  RecapLog({required this.action, required this.userId, required this.userName, required this.timestamp});

  factory RecapLog.fromMap(Map<String, dynamic> map) => RecapLog(
    action: map['action'] ?? '',
    userId: map['user_id'] ?? '',
    userName: map['user_name'] ?? '',
    timestamp: map['timestamp'] ?? Timestamp.now(),
  );

  Map<String, dynamic> toMap() => {
    'action': action,
    'user_id': userId,
    'user_name': userName,
    'timestamp': timestamp,
  };
}

/// 4. MODEL UTAMA: Buku Besar Rekapitulasi Kehadiran Sekolah
class InstitutionAttendanceRecapModel {
  final String id;
  final String title;
  final Timestamp date;
  final String attendanceType;
  final bool isFinalized;
  final int totalStudents;
  final int presentCount;
  final int lateCount;
  final int sickCount;
  final int permitCount;
  final int absentCount;

  final Map<String, AttendanceStudentDetail> attendanceData;
  final List<String> listStudentId;
  final List<RecapLog> recapLogs;

  InstitutionAttendanceRecapModel({
    required this.id,
    required this.title,
    required this.date,
    required this.attendanceType,
    this.isFinalized = false,
    this.totalStudents = 0,
    this.presentCount = 0,
    this.lateCount = 0,
    this.sickCount = 0,
    this.permitCount = 0,
    this.absentCount = 0,
    required this.attendanceData,
    required this.listStudentId,
    required this.recapLogs,
  });

  factory InstitutionAttendanceRecapModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    Map<String, AttendanceStudentDetail> convertedData = {};
    if (data['attendance_data'] != null) {
      (data['attendance_data'] as Map<String, dynamic>).forEach((key, value) {
        convertedData[key] = AttendanceStudentDetail.fromMap(value);
      });
    }

    return InstitutionAttendanceRecapModel(
      id: doc.id,
      title: data['title'] ?? '',
      date: data['date'] ?? Timestamp.now(),
      attendanceType: data['attendance_type'] ?? 'daily',
      isFinalized: data['is_finalized'] ?? false,
      totalStudents: data['total_students'] ?? 0,
      presentCount: data['present_count'] ?? 0,
      lateCount: data['late_count'] ?? 0,
      sickCount: data['sick_count'] ?? 0,
      permitCount: data['permit_count'] ?? 0,
      absentCount: data['absent_count'] ?? 0,
      attendanceData: convertedData,
      listStudentId: List<String>.from(data['list_student_id'] ?? []),
      recapLogs: (data['recap_logs'] as List? ?? []).map((e) => RecapLog.fromMap(e)).toList(),
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final map = {
      'title': title,
      'date': date,
      'attendance_type': attendanceType,
      'is_finalized': isFinalized,
      'total_students': totalStudents,
      'present_count': presentCount,
      'late_count': lateCount,
      'sick_count': sickCount,
      'permit_count': permitCount,
      'absent_count': absentCount,
      'attendance_data': attendanceData.map((k, v) => MapEntry(k, v.toMap())),
      'list_student_id': listStudentId,
      'recap_logs': recapLogs.map((e) => e.toMap()).toList(),
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }
}
