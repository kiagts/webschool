import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a special attendance-related case such as early dismissal,
/// late start, or other exceptions to the normal attendance schedule.
class AttendanceSpecialCaseModel {
  final String id;
  final String? title;
  final String? description;

  final String type;
  final String participantType;
  final List<String>? participantIds;

  final Timestamp? startAt;
  final Timestamp? endAt;
  final Timestamp? date;
  final String? note;

  // --- 4 PARAMETER TOLERANSI (Dalam Menit) ---
  final int? checkInEarlyTolerance;
  final int? checkInLateTolerance;
  final int? checkOutEarlyTolerance;
  final int? checkOutLateTolerance;

  final Timestamp? createdAt;
  final Timestamp? updatedAt;
  final bool allowDailyAttendance;

  const AttendanceSpecialCaseModel({
    required this.id,
    required this.type,
    required this.participantType,
    this.participantIds,
    this.title,
    this.description,
    this.startAt,
    this.endAt,
    this.date,
    this.note,
    this.checkInEarlyTolerance,
    this.checkInLateTolerance,
    this.checkOutEarlyTolerance,
    this.checkOutLateTolerance,
    this.createdAt,
    this.updatedAt,
    this.allowDailyAttendance = true,
  });

  factory AttendanceSpecialCaseModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return AttendanceSpecialCaseModel(
      id: doc.id,
      title: data['title'],
      description: data['description'],
      type: data['type'] ?? 'other',
      participantType: data['participant_type'] ?? 'all',
      participantIds: (data['participant_ids'] as List?)?.map((e) => e.toString()).toList(),
      startAt: data['start_at'],
      endAt: data['end_at'],
      date: data['date'],
      note: data['note'],
      checkInEarlyTolerance: data['check_in_early_tolerance'],
      checkInLateTolerance: data['check_in_late_tolerance'],
      checkOutEarlyTolerance: data['check_out_early_tolerance'],
      checkOutLateTolerance: data['check_out_late_tolerance'],
      createdAt: data['created_at'],
      updatedAt: data['updated_at'],
      allowDailyAttendance: data['allow_daily_attendance'] ?? true,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final map = {
      'title': title,
      'description': description,
      'type': type,
      'participant_type': participantType,
      'participant_ids': participantIds,
      'start_at': startAt,
      'end_at': endAt,
      'date': date,
      'note': note,
      'check_in_early_tolerance': checkInEarlyTolerance,
      'check_in_late_tolerance': checkInLateTolerance,
      'check_out_early_tolerance': checkOutEarlyTolerance,
      'check_out_late_tolerance': checkOutLateTolerance,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'allow_daily_attendance': allowDailyAttendance,
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }

  bool get isEarlyDismissal => type == 'early_dismissal';
  bool get isLateStart => type == 'late_start';
  bool get isSpecialHours => type == 'special_hours';
  bool get isHoliday => type == 'holiday';
  bool get isOther => type == 'other';

  bool get isForAllTeachers => participantType == 'teacher' && (participantIds == null || participantIds!.isEmpty);
  bool get isForAllStudents => participantType == 'student' && (participantIds == null || participantIds!.isEmpty);
  bool get isForAllClassrooms => participantType == 'classroom' && (participantIds == null || participantIds!.isEmpty);
  bool get appliesGlobally => participantType == 'all';
}
