import 'package:cloud_firestore/cloud_firestore.dart';

class TeacherAttendanceModel {
  final String? id;
  final String? teacherId;
  final String? date;
  final String? classroomId;
  final String? subjectId;
  final String? status;
  final String? note;
  final Timestamp? recordedAt;
  final String runningYear;
  final List<int>? slotNumbers;

  TeacherAttendanceModel({
    this.id,
    this.teacherId,
    this.date,
    this.classroomId,
    this.subjectId,
    this.status,
    this.note,
    this.recordedAt,
    required this.runningYear,
    this.slotNumbers,
  });

  factory TeacherAttendanceModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return TeacherAttendanceModel(
      id: data['id'] as String? ?? '',
      teacherId: data['teacherId'] as String? ?? '',
      date: data['date'] as String? ?? '',
      classroomId: data['classroomId'] as String? ?? '',
      subjectId: data['subjectId'] as String? ?? '',
      status: data['status'] as String? ?? '',
      note: data['note'] as String? ?? '',
      recordedAt: data['recordedAt'] is Timestamp ? data['recordedAt'] as Timestamp : Timestamp.now(),
      runningYear: data['running_year'] as String? ?? '2024-2025',
      slotNumbers: data['slot_numbers'] is List ? List<int>.from(data['slot_numbers'].map((e) => int.tryParse('$e') ?? 0)) : [],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'teacherId': teacherId,
      'date': date,
      'classroomId': classroomId,
      'subjectId': subjectId,
      'status': status,
      'note': note,
      'recordedAt': recordedAt ?? FieldValue.serverTimestamp(),
      'running_year': runningYear,
      'slot_numbers': slotNumbers,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }
}
