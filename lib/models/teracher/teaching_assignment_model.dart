import 'package:cloud_firestore/cloud_firestore.dart';

class TeachingAssignmentModel {
  final String? id;
  String? teacherId;
  String? classroomId;
  String? subjectId;
  String? runningYear;
  int? weeklyMeetings;
  String? name;

  // --- FIELD DENORMALISASI ---
  String? teacherName;
  String? subjectName;
  String? className;

  List<String>? searchIndex;

  TeachingAssignmentModel({
    this.id,
    this.teacherId,
    this.classroomId,
    this.subjectId,
    this.runningYear,
    this.weeklyMeetings,
    this.name,
    this.teacherName,
    this.subjectName,
    this.className,
    this.searchIndex,
  });

  factory TeachingAssignmentModel.fromFirestore(DocumentSnapshot document) {
    final data = document.exists ? document.data() as Map<String, dynamic> : {};

    return TeachingAssignmentModel(
      id: data['id']?.toString() ?? '',
      teacherId: data['teacher_id']?.toString() ?? '',
      classroomId: data['classroom_id']?.toString() ?? '',
      subjectId: data['subject_id']?.toString() ?? '',
      runningYear: data['running_year']?.toString() ?? '',
      weeklyMeetings: int.tryParse('${data['weekly_meetings']}'),
      name: data['name']?.toString(),
      teacherName: data['teacherName']?.toString(),
      subjectName: data['subjectName']?.toString(),
      className: data['className']?.toString(),
      searchIndex: (data['search_index'] is List) ? List<String>.from((data['search_index'] as List).where((e) => e != null).map((e) => e.toString())) : [],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'teacher_id': teacherId,
      'classroom_id': classroomId,
      'subject_id': subjectId,
      'running_year': runningYear,
      'weekly_meetings': weeklyMeetings,
      'name': name,
      'teacherName': teacherName,
      'subjectName': subjectName,
      'className': className,
      'search_index': searchIndex,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  TeachingAssignmentModel copyWith({
    String? id,
    String? teacherId,
    String? classroomId,
    String? subjectId,
    String? runningYear,
    int? weeklyMeetings,
    String? name,
    String? teacherName,
    String? subjectName,
    String? className,
    List<String>? searchIndex,
  }) {
    return TeachingAssignmentModel(
      id: id ?? this.id,
      teacherId: teacherId ?? this.teacherId,
      classroomId: classroomId ?? this.classroomId,
      subjectId: subjectId ?? this.subjectId,
      runningYear: runningYear ?? this.runningYear,
      weeklyMeetings: weeklyMeetings ?? this.weeklyMeetings,
      name: name ?? this.name,
      teacherName: teacherName ?? this.teacherName,
      subjectName: subjectName ?? this.subjectName,
      className: className ?? this.className,
      searchIndex: searchIndex ?? this.searchIndex,
    );
  }
}
