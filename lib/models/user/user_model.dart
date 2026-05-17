import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

// 🔹 Ditambahkan 'staff' untuk mencakup TU, Satpam, dan pegawai non-guru lainnya
enum UserType { teacher, student, parent, adminDepartment, staff }

enum UserStatus { active, inactive }

class UserModel {
  final String? id;
  final String? schoolId;
  final String? image;
  final Timestamp? joinedAt;
  final String? name;
  final String? gender;
  final Timestamp? lastActivity;
  final Timestamp? birthdate;
  final String? email;
  final String? phone;
  final String? regId;
  final String? teacherCode;
  final String? role; // Disarankan diisi dengan 'staff' untuk TU/Satpam
  final List<String>? searchIndex;
  final bool online;
  final String? occupation;
  final String? description;
  final String? address;
  final UserStatus? status;
  final Map<String, dynamic>? fatherDetail;
  final Map<String, dynamic>? motherDetail;
  final Map<String, dynamic>? guardianDetail;

  // New Permission Fields
  final bool canManageTeacherAttendance;
  final bool canShowTeacherAttendaceReport;

  UserModel({
    this.id,
    this.schoolId, // 🔹 Added to constructor
    this.image,
    this.joinedAt,
    this.name,
    this.gender,
    this.lastActivity,
    this.birthdate,
    this.email,
    this.phone,
    this.regId,
    this.teacherCode,
    this.role,
    this.searchIndex,
    this.online = false,
    this.occupation,
    this.description,
    this.address,
    this.status,
    this.fatherDetail,
    this.motherDetail,
    this.guardianDetail,
    this.canManageTeacherAttendance = false,
    this.canShowTeacherAttendaceReport = false,
  });

  /// 🔹 Firestore → Model
  factory UserModel.fromFirestore(DocumentSnapshot document) {
    final data = document.data() as Map<String, dynamic>? ?? {};

    return UserModel(
      id: data['id'] as String? ?? document.id,
      schoolId: data['schoolId'] as String?, // 🔹 Read from Firestore
      image: data['image'] as String?,
      joinedAt: data['joined_at'] is int ? Timestamp.fromMillisecondsSinceEpoch(data['joined_at']) : data['joined_at'] as Timestamp?,
      name: data['name'] as String?,
      gender: data['gender'] as String?,
      lastActivity: data['last_activity'] is int ? Timestamp.fromMillisecondsSinceEpoch(data['last_activity']) : data['last_activity'] as Timestamp?,
      birthdate: data['birthdate'] is int ? Timestamp.fromMillisecondsSinceEpoch(data['birthdate']) : data['birthdate'] as Timestamp?,
      email: data['email'] as String?,
      phone: data['phone'] as String?,
      regId: data['reg_id'] as String?,
      teacherCode: data['teacher_code'] as String?,
      role: data['role'] as String?,
      searchIndex: (data['search_index'] as List?)?.map((e) => e.toString()).toList(),
      online: data['online'] as bool? ?? false,
      occupation: data['occupation'] as String?,
      description: data['description'] as String?,
      address: data['address'] as String?,
      status: userStatusEnum(data['status'] as String?),
      fatherDetail: data['father_detail'] is Map ? Map<String, dynamic>.from(data['father_detail']) : null,
      motherDetail: data['mother_detail'] is Map ? Map<String, dynamic>.from(data['mother_detail']) : null,
      guardianDetail: data['guardian_detail'] is Map ? Map<String, dynamic>.from(data['guardian_detail']) : null,
      canManageTeacherAttendance: data['can_manage_teacher_attendance'] ?? false,
      canShowTeacherAttendaceReport: data['can_show_teacher_attendance_report'] ?? false,
    );
  }

  /// 🔹 Convert to Map (for SharedPreferences, JSON-safe)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'schoolId': schoolId, // 🔹 Added to Map
      'image': image,
      'joined_at': joinedAt?.millisecondsSinceEpoch,
      'name': name,
      'gender': gender,
      'last_activity': lastActivity?.millisecondsSinceEpoch,
      'birthdate': birthdate?.millisecondsSinceEpoch,
      'email': email,
      'phone': phone,
      'reg_id': regId,
      'teacher_code': teacherCode,
      'role': role,
      'search_index': searchIndex,
      'online': online,
      'occupation': occupation,
      'description': description,
      'address': address,
      'status': userStatusString(status),
      'father_detail': fatherDetail,
      'mother_detail': motherDetail,
      'guardian_detail': guardianDetail,
      'can_manage_teacher_attendance': canManageTeacherAttendance,
      'can_show_teacher_attendance_report': canShowTeacherAttendaceReport,
    }..removeWhere((_, v) => v == null);
  }

  /// 🔹 Convert to Firestore Map (preserves Timestamp)
  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'schoolId': schoolId, // 🔹 Added to Firestore Map
      'image': image,
      'joined_at': joinedAt,
      'name': name,
      'gender': gender,
      'last_activity': lastActivity,
      'birthdate': birthdate,
      'email': email,
      'phone': phone,
      'reg_id': regId,
      'teacher_code': teacherCode,
      'role': role,
      'search_index': searchIndex,
      'online': online,
      'occupation': occupation,
      'description': description,
      'address': address,
      'status': userStatusString(status),
      'father_detail': fatherDetail,
      'mother_detail': motherDetail,
      'guardian_detail': guardianDetail,
      'can_manage_teacher_attendance': canManageTeacherAttendance,
      'can_show_teacher_attendance_report': canShowTeacherAttendaceReport,
    }..removeWhere((_, v) => v == null);
  }

  /// 🔹 Create from Map (Firestore / JSON)
  factory UserModel.fromMap(Map<String, dynamic> data) {
    return UserModel(
      id: data['id'],
      schoolId: data['schoolId'], // 🔹 Added here
      image: data['image'],
      joinedAt: data['joined_at'] != null ? Timestamp.fromMillisecondsSinceEpoch(data['joined_at']) : null,
      name: data['name'],
      gender: data['gender'],
      lastActivity: data['last_activity'] != null ? Timestamp.fromMillisecondsSinceEpoch(data['last_activity']) : null,
      birthdate: data['birthdate'] != null ? Timestamp.fromMillisecondsSinceEpoch(data['birthdate']) : null,
      email: data['email'],
      phone: data['phone'],
      regId: data['reg_id'],
      teacherCode: data['teacher_code'],
      role: data['role'],
      searchIndex: (data['search_index'] as List?)?.map((e) => e.toString()).toList(),
      online: data['online'] ?? false,
      occupation: data['occupation'],
      description: data['description'],
      address: data['address'],
      status: userStatusEnum(data['status']),
      fatherDetail: data['father_detail'],
      motherDetail: data['mother_detail'],
      guardianDetail: data['guardian_detail'],
      canManageTeacherAttendance: data['can_manage_teacher_attendance'] ?? false,
      canShowTeacherAttendaceReport: data['can_show_teacher_attendance_report'] ?? false,
    );
  }

  /// 🔹 Copy with updated values
  UserModel copyWith({
    String? id,
    String? schoolId, // 🔹 Added parameter
    String? image,
    Timestamp? joinedAt,
    String? name,
    String? gender,
    Timestamp? lastActivity,
    Timestamp? birthdate,
    String? email,
    String? phone,
    String? regId,
    String? teacherCode,
    String? role,
    List<String>? searchIndex,
    bool? online,
    String? occupation,
    String? description,
    String? address,
    UserStatus? status,
    Map<String, dynamic>? fatherDetail,
    Map<String, dynamic>? motherDetail,
    Map<String, dynamic>? guardianDetail,
    String? password,
    bool? canManageTeacherAttendance,
    bool? canShowTeacherAttendaceReport,
  }) {
    return UserModel(
      id: id ?? this.id,
      schoolId: schoolId ?? this.schoolId, // 🔹 Added assignment
      image: image ?? this.image,
      joinedAt: joinedAt ?? this.joinedAt,
      name: name ?? this.name,
      gender: gender ?? this.gender,
      lastActivity: lastActivity ?? this.lastActivity,
      birthdate: birthdate ?? this.birthdate,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      regId: regId ?? this.regId,
      teacherCode: teacherCode ?? this.teacherCode,
      role: role ?? this.role,
      searchIndex: searchIndex ?? this.searchIndex,
      online: online ?? this.online,
      occupation: occupation ?? this.occupation,
      description: description ?? this.description,
      address: address ?? this.address,
      status: status ?? this.status,
      fatherDetail: fatherDetail ?? this.fatherDetail,
      motherDetail: motherDetail ?? this.motherDetail,
      guardianDetail: guardianDetail ?? this.guardianDetail,
      canManageTeacherAttendance: canManageTeacherAttendance ?? this.canManageTeacherAttendance,
      canShowTeacherAttendaceReport: canShowTeacherAttendaceReport ?? this.canShowTeacherAttendaceReport,
    );
  }

  /// 🔹 JSON Encoding (for SharedPreferences)
  String toJson() => jsonEncode(toMap());
  factory UserModel.fromJson(String source) => UserModel.fromMap(jsonDecode(source));

  /// 🔹 Enum helpers
  static UserType? userTypeEnum(String? value) {
    final data = EnumHelper.mapStringKey(UserType.values);
    return data[value];
  }

  static String? userTypeString(UserType? value) {
    final data = EnumHelper.mapEnumKey(UserType.values);
    return data[value];
  }

  static UserStatus? userStatusEnum(String? value) {
    final data = EnumHelper.mapStringKey(UserStatus.values);
    return data[value];
  }

  static String? userStatusString(UserStatus? value) {
    final data = EnumHelper.mapEnumKey(UserStatus.values);
    return data[value];
  }
}
