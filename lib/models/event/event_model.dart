// event_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class EventModel {
  final String? id;
  String? title;
  List<Map<String, dynamic>> body;
  String? image;
  Timestamp? createdAt;
  Timestamp? startAt;
  Timestamp? endAt;
  String? status;
  List<dynamic>? searchIndex;
  bool? isHoliday;

  /// If true, daily check-in/out attendance is still allowed during this event.
  final bool? allowDailyAttendance;

  /// If true, the event itself supports check-in/out (e.g., sports day).
  final bool? allowEventAttendance;

  /// Participant scope:
  /// - "all"       → all teachers and students
  /// - "teacher"   → all teachers
  /// - "student"   → all students
  /// - "classroom" → specific classrooms or groups
  ///
  /// Rules:
  /// - If participantType == "teacher" and participantIds empty → applies to all teachers.
  /// - If participantType == "student" and participantIds empty → applies to all students.
  /// - If participantType == "classroom" and participantIds empty → applies to all classrooms.
  final String? participantType;

  /// IDs of specific classrooms, teachers, or students involved.
  /// Can be null or empty to apply globally to the participant type.
  final List<String>? participantIds;

  /// Geo configuration:
  /// - "none"    → no location restriction
  /// - "polygon" → limited to polygon area
  /// - "radius"  → limited to circular area
  final String? geoType;

  final List<GeoPoint>? polygonPoints; // For polygon area
  final GeoPoint? centerPoint; // For radius center
  final double? radiusMeters; // For radius distance

  EventModel({
    this.id,
    this.title,
    required this.body,
    this.image,
    this.createdAt,
    this.startAt,
    this.endAt,
    this.status,
    this.searchIndex,
    this.isHoliday,
    this.allowDailyAttendance,
    this.allowEventAttendance,
    this.participantType,
    this.participantIds,
    this.geoType,
    this.polygonPoints,
    this.centerPoint,
    this.radiusMeters,
  });

  factory EventModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};

    return EventModel(
      id: data['id'] as String? ?? '',
      title: data['title'] as String? ?? '',
      body: data['body'] is List ? List<Map<String, dynamic>>.from(data['body'].map((e) => Map<String, dynamic>.from(e as Map))) : [],
      image: data['image'] as String?,
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
      startAt: data['start_at'] is Timestamp ? data['start_at'] as Timestamp : null,
      endAt: data['end_at'] is Timestamp ? data['end_at'] as Timestamp : null,
      status: data['status'] as String? ?? '',
      searchIndex: data['search_index'] is List ? List<dynamic>.from(data['search_index']) : [],
      isHoliday: data['is_holiday'] is bool ? data['is_holiday'] as bool : false,

      allowDailyAttendance: data['allow_daily_attendance'] as bool?,
      allowEventAttendance: data['allow_event_attendance'] as bool?,
      participantType: data['participant_type'] as String?,
      participantIds: data['participant_ids'] is List ? List<String>.from(data['participant_ids']) : [],
      geoType: data['geo_type'] as String?,
      polygonPoints: data['polygon_points'] is List ? List<GeoPoint>.from(data['polygon_points']) : [],
      centerPoint: data['center_point'] is GeoPoint ? data['center_point'] as GeoPoint : null,
      radiusMeters: (data['radius_meters'] is num) ? (data['radius_meters'] as num).toDouble() : null,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'title': title,
      'body': body,
      'image': image,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'start_at': startAt,
      'end_at': endAt,
      'status': status,
      'search_index': searchIndex,
      'is_holiday': isHoliday,
      'allow_daily_attendance': allowDailyAttendance,
      'allow_event_attendance': allowEventAttendance,
      'participant_type': participantType,
      'participant_ids': participantIds,
      'geo_type': geoType,
      'polygon_points': polygonPoints,
      'center_point': centerPoint,
      'radius_meters': radiusMeters,
    };

    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }

    return jsonMap;
  }

  /// Helper getters
  bool get hasGeo => geoType != 'none';
  bool get isPolygon => geoType == 'polygon';
  bool get isRadius => geoType == 'radius';

  bool get isForAllTeachers => participantType == 'teacher' && (participantIds == null || participantIds!.isEmpty);

  bool get isForAllStudents => participantType == 'student' && (participantIds == null || participantIds!.isEmpty);

  bool get isForAllClassrooms => participantType == 'classroom' && (participantIds == null || participantIds!.isEmpty);

  /// Quick check: whether check-in/out is allowed during this event
  bool get isCheckInAllowed => (allowDailyAttendance == true || allowEventAttendance == true);
}
