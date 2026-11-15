import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum StudentAdmissionStatus { active, inactive, graduated, terminated }

class StudentAdmissionModel {
  final String? id;
  String? userId;
  String? classroomId;
  String? runningYear;
  String? admissionStatus;
  String? note;
  String? name;
  String? className;
  String? studentImage; // --- DENORMALIZED FIELD ---
  List<String>? searchIndex;
  String? facultyId;
  String? departmentId;
  String? trackMajorId;
  String? studyYearId;
  String? sectionId;
  String? learningMode;

  StudentAdmissionModel({
    this.id,
    this.userId,
    this.classroomId,
    this.runningYear,
    this.admissionStatus,
    this.note,
    this.name,
    this.className,
    this.studentImage,
    this.searchIndex,
    this.facultyId,
    this.departmentId,
    this.trackMajorId,
    this.studyYearId,
    this.sectionId,
    this.learningMode,
  });

  /// Mengecek apakah data denormalisasi siswa sudah cukup untuk ditampilkan tanpa perlu fetch ulang dokumen UserModel
  bool get hasDenormalizedProfile => (userId != null && userId!.trim().isNotEmpty) && (name != null && name!.trim().isNotEmpty);

  factory StudentAdmissionModel.fromFirestore(DocumentSnapshot document) {
    final Map<String, dynamic> data = document.exists ? (document.data() as Map<String, dynamic>? ?? {}) : {};
    return StudentAdmissionModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : document.id,
      userId: data['user_id'] as String? ?? '',
      classroomId: data['classroom_id'] as String? ?? '',
      runningYear: data['running_year'] as String? ?? '',
      admissionStatus: data['admission_status'] as String? ?? studentAdmissionStatusString(StudentAdmissionStatus.active),
      note: data['note'] as String?,
      name: data['name'] as String?,
      className: data['className'] as String?,
      studentImage: data['student_image'] as String?,
      searchIndex: (data['search_index'] as List<dynamic>?)?.map((e) => e.toString()).toList(),
      facultyId: data['faculty_id'] as String?,
      departmentId: data['department_id'] as String?,
      trackMajorId: data['track_major_id'] as String?,
      studyYearId: data['study_year_id'] as String?,
      sectionId: data['section_id'] as String?,
      learningMode: data['learning_mode'] as String?,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = true}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'user_id': userId,
      'classroom_id': classroomId,
      'running_year': runningYear,
      'admission_status': admissionStatus,
      'note': note,
      'name': name,
      'className': className,
      'student_image': studentImage,
      'search_index': searchIndex,
      'faculty_id': facultyId,
      'department_id': departmentId,
      'track_major_id': trackMajorId,
      'study_year_id': studyYearId,
      'section_id': sectionId,
      'learning_mode': learningMode,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  static StudentAdmissionStatus? studentAdmissionStatusEnum(String? value) {
    final Map data = EnumHelper.mapStringKey(StudentAdmissionStatus.values);
    return data[value];
  }

  static String? studentAdmissionStatusString(StudentAdmissionStatus? value) {
    final Map data = EnumHelper.mapEnumKey(StudentAdmissionStatus.values);
    return data[value];
  }

  StudentAdmissionModel copyWith({
    String? id,
    String? userId,
    String? classroomId,
    String? runningYear,
    String? admissionStatus,
    String? note,
    String? name,
    String? className,
    String? studentImage,
    List<String>? searchIndex,
    String? facultyId,
    String? departmentId,
    String? trackMajorId,
    String? studyYearId,
    String? sectionId,
    String? learningMode,
  }) {
    return StudentAdmissionModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      classroomId: classroomId ?? this.classroomId,
      runningYear: runningYear ?? this.runningYear,
      admissionStatus: admissionStatus ?? this.admissionStatus,
      note: note ?? this.note,
      name: name ?? this.name,
      className: className ?? this.className,
      studentImage: studentImage ?? this.studentImage,
      searchIndex: searchIndex ?? this.searchIndex,
      facultyId: facultyId ?? this.facultyId,
      departmentId: departmentId ?? this.departmentId,
      trackMajorId: trackMajorId ?? this.trackMajorId,
      studyYearId: studyYearId ?? this.studyYearId,
      sectionId: sectionId ?? this.sectionId,
      learningMode: learningMode ?? this.learningMode,
    );
  }
}
