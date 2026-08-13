import 'package:cloud_firestore/cloud_firestore.dart';

enum CoCurriculumMemberStatus { active, inactive, alumni }

enum CoCurriculumRole { member, president, vice_president, secretary, treasurer }

class CoCurriculumMemberModel {
  final String? id;

  // --- Relational IDs ---
  String? coCurriculumId;
  String? userId;

  // --- Denormalized User Data ---
  String? userName;
  String? userImage;
  String? userClass; // Misalnya: "10-A" atau "Grade 10"
  String? studentIdNumber; // NIS / NISN

  // --- Denormalized Co-Curriculum Data ---
  String? coCurriculumName;

  // --- Member Specific Data ---
  String? role;
  String? status;
  Timestamp? joinAt;
  String? note;

  CoCurriculumMemberModel({
    this.id,
    this.coCurriculumId,
    this.userId,
    this.userName,
    this.userImage,
    this.userClass,
    this.studentIdNumber,
    this.coCurriculumName,
    this.role,
    this.status,
    this.joinAt,
    this.note,
  });

  factory CoCurriculumMemberModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return CoCurriculumMemberModel(
      id: document.id,
      coCurriculumId: data['co_curriculum_id'] as String? ?? '',
      userId: data['user_id'] as String? ?? '',

      // Mengambil data denormalisasi
      userName: data['user_name'] as String?,
      userImage: data['user_image'] as String?,
      userClass: data['user_class'] as String?,
      studentIdNumber: data['student_id_number'] as String?,
      coCurriculumName: data['co_curriculum_name'] as String?,

      role: data['role'] as String? ?? memberRoleString(CoCurriculumRole.member),
      status: data['status'] as String? ?? memberStatusString(CoCurriculumMemberStatus.active),
      joinAt: data['join_at'] is Timestamp ? data['join_at'] as Timestamp : Timestamp.now(),
      note: data['note'] as String?,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'co_curriculum_id': coCurriculumId,
      'user_id': userId,

      // Menyimpan data denormalisasi
      'user_name': userName,
      'user_image': userImage,
      'user_class': userClass,
      'student_id_number': studentIdNumber,
      'co_curriculum_name': coCurriculumName,

      'role': role,
      'status': status,
      'join_at': joinAt ?? FieldValue.serverTimestamp(),
      'note': note,
    };

    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  // --- Helpers Enum (Sama seperti sebelumnya) ---
  static CoCurriculumMemberStatus? memberStatusEnum(String? value) {
    return CoCurriculumMemberStatus.values.firstWhere((e) => e.name == value, orElse: () => CoCurriculumMemberStatus.active);
  }

  static String? memberStatusString(CoCurriculumMemberStatus? value) {
    return value?.name;
  }

  static CoCurriculumRole? memberRoleEnum(String? value) {
    return CoCurriculumRole.values.firstWhere((e) => e.name == value, orElse: () => CoCurriculumRole.member);
  }

  static String? memberRoleString(CoCurriculumRole? value) {
    return value?.name;
  }
}
