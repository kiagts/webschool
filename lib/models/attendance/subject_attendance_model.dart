import 'package:cloud_firestore/cloud_firestore.dart';

class SubjectAttendanceModel {
  final String? id;
  final String? title;
  final String? note;
  final String? teacherId;
  final String? subjectId;
  final String? classroomId;
  final String? lessonId;
  final Timestamp? dateTime;
  final Map<String, dynamic>? attendanceData;
  final List<String>? listStudentId;
  final String runningYear;
  final List<int>? slotNumbers;

  SubjectAttendanceModel({
    this.id,
    this.title,
    this.note,
    this.teacherId,
    this.subjectId,
    this.classroomId,
    this.lessonId,
    this.dateTime,
    this.attendanceData,
    this.listStudentId,
    required this.runningYear,
    this.slotNumbers,
  });

  /// Normalisasi kode status singkat maupun penuh agar kompatibel dengan data lama & baru
  static String normalizeStatus(dynamic rawStatus) {
    final String s = (rawStatus ?? '').toString().trim().toLowerCase();
    switch (s) {
      case 'p':
      case 'present':
        return 'present';
      case 's':
      case 'sick':
        return 'sick';
      case 'i':
      case 'perm':
      case 'permission':
        return 'permission';
      case 'a':
      case 'alpha':
      case 'absent':
        return 'absent';
      default:
        return s.isEmpty ? 'present' : s;
    }
  }

  /// Ekstrak status dan catatan dari entri `attendance_data` (mendukung Map penuh, Map ringkas, maupun String langsung)
  static ({String status, String note}) parseStudentEntry(dynamic raw) {
    if (raw is Map) {
      final status = normalizeStatus(raw['status'] ?? raw['s'] ?? 'present');
      final note = (raw['note'] ?? raw['notes'] ?? raw['n'] ?? '').toString().trim();
      return (status: status, note: note);
    } else if (raw is String) {
      return (status: normalizeStatus(raw), note: '');
    }
    return (status: 'present', note: '');
  }

  factory SubjectAttendanceModel.fromFirestore(DocumentSnapshot document) {
    final Map<String, dynamic> data = document.exists ? (document.data() as Map<String, dynamic>? ?? {}) : {};

    final List<String> studentIds = data['list_student_id'] is List ? List<String>.from((data['list_student_id'] as List).map((e) => e.toString())) : <String>[];

    final Map<String, dynamic> rawAttMap = data['attendance_data'] is Map ? Map<String, dynamic>.from(data['attendance_data'] as Map) : <String, dynamic>{};

    // Rekonstruksi penuh di memori agar seluruh screen (Detail, Admin View, Form, Excel)
    // tetap menerima struktur standar {'status': ..., 'note': ...} untuk setiap siswa,
    // meskipun di Firestore disimpan secara hemat (sparse/compact).
    final Map<String, dynamic> normalizedAttendanceData = <String, dynamic>{};

    for (final String sid in studentIds) {
      if (sid.isEmpty) continue;
      if (rawAttMap.containsKey(sid)) {
        final parsed = parseStudentEntry(rawAttMap[sid]);
        normalizedAttendanceData[sid] = <String, String>{
          'status': parsed.status,
          'note': parsed.note,
        };
      } else {
        // Siswa yang ada di list_student_id tetapi tidak ada di attendance_data (sparse) otomatis berstatus 'present'
        normalizedAttendanceData[sid] = <String, String>{
          'status': 'present',
          'note': '',
        };
      }
    }

    // Pastikan jika ada key tambahan di rawAttMap yang belum masuk ke list_student_id tetap terbaca
    rawAttMap.forEach((key, value) {
      if (!normalizedAttendanceData.containsKey(key)) {
        final parsed = parseStudentEntry(value);
        normalizedAttendanceData[key] = <String, String>{
          'status': parsed.status,
          'note': parsed.note,
        };
        if (key.isNotEmpty) {
          studentIds.add(key);
        }
      }
    });

    return SubjectAttendanceModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : document.id,
      title: data['title'] as String? ?? '',
      note: data['note'] as String? ?? '',
      teacherId: data['teacher_id'] as String? ?? '',
      subjectId: data['subject_id'] as String? ?? '',
      classroomId: data['classroom_id'] as String? ?? '',
      lessonId: data['lesson_id'] as String? ?? '',
      dateTime: data['date_time'] is Timestamp ? data['date_time'] as Timestamp : Timestamp.now(),
      attendanceData: normalizedAttendanceData,
      listStudentId: studentIds,
      runningYear: data['running_year'] as String? ?? '2024-2025',
      slotNumbers: data['slot_numbers'] is List ? List<int>.from((data['slot_numbers'] as List).map((e) => e is int ? e : (int.tryParse('$e') ?? 0))) : <int>[],
    );
  }

  /// Penyimpanan Hemat & Cepat ke Firestore:
  /// 1. Siswa yang berstatus 'present' tanpa catatan tidak perlu diduplikasi ke dalam `attendance_data`
  ///    jika sudah tercatat di `list_student_id` (menghemat hingga 80-90% ukuran map & index Firestore).
  /// 2. Siswa dengan status selain 'present' tanpa catatan disimpan sebagai String langsung (bukan nested Map).
  /// 3. Nested Map `{'status': ..., 'note': ...}` hanya disimpan jika siswa benar-benar memiliki catatan (`note`).
  Map<String, dynamic> toFirestore({
    bool exceptNull = false,
    bool compactStorage = true,
  }) {
    final Set<String> allStudentIds = <String>{
      if (listStudentId != null) ...listStudentId!.where((id) => id.isNotEmpty),
      if (attendanceData != null) ...attendanceData!.keys.where((id) => id.isNotEmpty),
    };

    final Map<String, dynamic> optimizedAttendanceData = <String, dynamic>{};

    if (attendanceData != null) {
      attendanceData!.forEach((studentId, rawValue) {
        if (studentId.isEmpty) return;
        final parsed = parseStudentEntry(rawValue);

        if (!compactStorage) {
          optimizedAttendanceData[studentId] = <String, String>{
            'status': parsed.status,
            if (parsed.note.isNotEmpty) 'note': parsed.note,
          };
          return;
        }

        if (parsed.note.isNotEmpty) {
          // Simpan Map hanya jika ada catatan khusus
          optimizedAttendanceData[studentId] = <String, String>{
            'status': parsed.status,
            'note': parsed.note,
          };
        } else if (parsed.status != 'present') {
          // Simpan String langsung jika tidak hadir (sick / permission / absent) tanpa catatan
          optimizedAttendanceData[studentId] = parsed.status;
        }
        // Jika status == 'present' dan note kosong, tidak perlu ditulis ke attendance_data
        // karena ID siswa sudah tersimpan di list_student_id.
      });
    }

    final Map<String, dynamic> jsonMap = <String, dynamic>{
      'id': id,
      'title': title,
      if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
      'teacher_id': teacherId,
      'subject_id': subjectId,
      'classroom_id': classroomId,
      if (lessonId != null && lessonId!.trim().isNotEmpty) 'lesson_id': lessonId!.trim(),
      'date_time': dateTime ?? FieldValue.serverTimestamp(),
      'attendance_data': optimizedAttendanceData,
      'list_student_id': allStudentIds.toList(),
      'running_year': runningYear,
      'slot_numbers': slotNumbers ?? <int>[],
    };

    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }
}
