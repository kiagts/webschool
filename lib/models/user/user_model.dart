import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum UserType { principal, teacher, student, parent, adminDepartment, staff, public }

enum UserStatus { active, inactive }

// ==========================================
// KELAS SUBSCRIPTION DETAILS (Nested Object)
// ==========================================
class UserSubscriptionDetails {
  final String packageId;
  final String packageName;
  final Timestamp startDate;

  UserSubscriptionDetails({
    required this.packageId,
    required this.packageName,
    required this.startDate,
  });

  factory UserSubscriptionDetails.fromMap(Map<String, dynamic> data) {
    return UserSubscriptionDetails(
      packageId: data['package_id'] ?? '',
      packageName: data['package_name'] ?? '',
      startDate: data['start_date'] is int ? Timestamp.fromMillisecondsSinceEpoch(data['start_date']) : (data['start_date'] is Timestamp ? data['start_date'] as Timestamp : Timestamp.now()),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'package_id': packageId,
      'package_name': packageName,
      'start_date': startDate.millisecondsSinceEpoch,
    };
  }

  Map<String, dynamic> toFirestore() {
    return {
      'package_id': packageId,
      'package_name': packageName,
      'start_date': startDate,
    };
  }
}

// ==========================================
// USER MODEL UTAMA
// ==========================================
class UserModel {
  final String? id;
  final String? schoolId;
  final String? agencyId;
  final String? image;
  final Timestamp? createdAt; // 🔹 Diubah dari joinedAt ke createdAt
  final String? name;
  final String? gender;
  final Timestamp? lastActivity;
  final Timestamp? birthdate;
  final String? email;
  final String? phone;
  final String? regId;
  final String? teacherCode;
  final String? role;
  final List<String>? searchIndex;
  final bool online;
  final String? occupation;
  final String? description;
  final String? address;
  final UserStatus? status;
  final Map<String, dynamic>? fatherDetail;
  final Map<String, dynamic>? motherDetail;
  final Map<String, dynamic>? guardianDetail;

  // 🔹 ROOT LEVEL SUBSCRIPTION FIELDS (Untuk Kemudahan Query & Scheduler)
  final String subscriptionTier; // 'free' atau 'premium'
  final Timestamp? subscriptionEndDate; // Null jika 'free' selamanya
  final UserSubscriptionDetails? subscriptionDetails; // Detail tambahan paket
  final String? activeSubscriptionId;
  // New Permission Fields
  final bool canManageTeacherAttendance;
  final bool canShowTeacherAttendaceReport;
  final bool isCounselor;
  final bool canAccessReport;
  final bool canManageFacilities;

  UserModel({
    this.id,
    this.schoolId,
    this.agencyId,
    this.image,
    this.createdAt,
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
    this.subscriptionTier = 'free',
    this.subscriptionEndDate,
    this.subscriptionDetails,
    this.activeSubscriptionId,
    this.canManageTeacherAttendance = false,
    this.canShowTeacherAttendaceReport = false,
    this.isCounselor = false,
    this.canAccessReport = false,
    this.canManageFacilities = false,
  });

  /// 🔹 Konstruktor ringan dari `StudentAdmissionModel` (Denormalisasi)
  /// Menghindari pembacaan dokumen `users` penuh saat memuat daftar siswa kelas untuk absensi.
  factory UserModel.fromStudentAdmission(StudentAdmissionModel admission) {
    return UserModel(
      id: admission.userId,
      name: admission.name,
      image: admission.studentImage,
      role: 'student',
      status: UserStatus.active,
    );
  }

  /// 🔹 Helper internal untuk cek status aktif secara real-time di aplikasi
  bool get isPremiumActive {
    if (subscriptionTier != 'premium') return false;
    if (subscriptionEndDate == null) return false;
    return subscriptionEndDate!.toDate().isAfter(DateTime.now());
  }

  /// 🔹 Helper untuk cek apakah user adalah Kepala Sekolah (Principal)
  bool get isPrincipal => role == 'principal';

  /// 🔹 Helper untuk cek apakah user adalah pengguna umum (tanpa sekolah)
  bool get isPublic => role == 'public' || role == 'general' || schoolId == null || schoolId!.trim().isEmpty;

  static Timestamp? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value;
    if (value is int) return Timestamp.fromMillisecondsSinceEpoch(value);
    return null;
  }

  /// 🔹 Firestore → Model
  factory UserModel.fromFirestore(DocumentSnapshot document) {
    final data = document.data() as Map<String, dynamic>? ?? {};

    return UserModel(
      id: data['id'] as String? ?? document.id,
      schoolId: data['schoolId'] as String?,
      agencyId: data['agencyId'] as String?,
      image: data['image'] as String?,
      createdAt: _parseTimestamp(data['created_at']),
      name: data['name'] as String?,
      gender: data['gender'] as String?,
      lastActivity: _parseTimestamp(data['last_activity']),
      birthdate: _parseTimestamp(data['birthdate']),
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
      subscriptionTier: data['subscription_tier'] as String? ?? 'free',
      subscriptionEndDate: _parseTimestamp(data['subscription_end_date']),
      subscriptionDetails: data['subscription_details'] != null ? UserSubscriptionDetails.fromMap(Map<String, dynamic>.from(data['subscription_details'])) : null,
      activeSubscriptionId: data['active_subscription_id'] as String?,
      canManageTeacherAttendance: data['can_manage_teacher_attendance'] ?? false,
      canShowTeacherAttendaceReport: data['can_show_teacher_attendance_report'] ?? false,
      isCounselor: data['is_counselor'] ?? false,
      canAccessReport: data['can_access_report'] ?? false,
      canManageFacilities: data['can_manage_facilities'] ?? false,
    );
  }

  /// 🔹 Convert to Map (for SharedPreferences, JSON-safe)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'schoolId': schoolId,
      'agencyId': agencyId,
      'image': image,
      'created_at': createdAt?.millisecondsSinceEpoch,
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
      'subscription_tier': subscriptionTier,
      'subscription_end_date': subscriptionEndDate?.millisecondsSinceEpoch,
      'subscription_details': subscriptionDetails?.toMap(),
      'active_subscription_id': activeSubscriptionId,
      'can_manage_teacher_attendance': canManageTeacherAttendance,
      'can_show_teacher_attendance_report': canShowTeacherAttendaceReport,
      'is_counselor': isCounselor,
      'can_access_report': canAccessReport,
      'can_manage_facilities': canManageFacilities,
    }..removeWhere((_, v) => v == null);
  }

  /// 🔹 Convert to Firestore Map (preserves Timestamp)
  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'schoolId': schoolId,
      'agencyId': agencyId,
      'image': image,
      'created_at': createdAt,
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
      'subscription_tier': subscriptionTier,
      'subscription_end_date': subscriptionEndDate,
      'subscription_details': subscriptionDetails?.toFirestore(),
      'active_subscription_id': activeSubscriptionId,
      'can_manage_teacher_attendance': canManageTeacherAttendance,
      'can_show_teacher_attendance_report': canShowTeacherAttendaceReport,
      'is_counselor': isCounselor,
      'can_access_report': canAccessReport,
      'can_manage_facilities': canManageFacilities,
    }..removeWhere((_, v) => v == null);
  }

  /// 🔹 Create from Map (Firestore / JSON)
  factory UserModel.fromMap(Map<String, dynamic> data) {
    return UserModel(
      id: data['id'],
      schoolId: data['schoolId'],
      agencyId: data['agencyId'],
      image: data['image'],
      createdAt: _parseTimestamp(data['created_at']),
      name: data['name'],
      gender: data['gender'],
      lastActivity: _parseTimestamp(data['last_activity']),
      birthdate: _parseTimestamp(data['birthdate']),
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
      fatherDetail: data['father_detail'] is Map ? Map<String, dynamic>.from(data['father_detail']) : null,
      motherDetail: data['mother_detail'] is Map ? Map<String, dynamic>.from(data['mother_detail']) : null,
      guardianDetail: data['guardian_detail'] is Map ? Map<String, dynamic>.from(data['guardian_detail']) : null,
      subscriptionTier: data['subscription_tier'] ?? 'free',
      subscriptionEndDate: _parseTimestamp(data['subscription_end_date']),
      subscriptionDetails: data['subscription_details'] != null ? UserSubscriptionDetails.fromMap(Map<String, dynamic>.from(data['subscription_details'])) : null,
      activeSubscriptionId: data['active_subscription_id'],
      canManageTeacherAttendance: data['can_manage_teacher_attendance'] ?? false,
      canShowTeacherAttendaceReport: data['can_show_teacher_attendance_report'] ?? false,
      isCounselor: data['is_counselor'] ?? false,
      canAccessReport: data['can_access_report'] ?? false,
      canManageFacilities: data['can_manage_facilities'] ?? false,
    );
  }

  /// 🔹 Copy with updated values
  UserModel copyWith({
    String? id,
    String? schoolId,
    String? agencyId,
    String? image,
    Timestamp? createdAt,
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
    String? subscriptionTier,
    Timestamp? subscriptionEndDate,
    UserSubscriptionDetails? subscriptionDetails,
    String? activeSubscriptionId,
    bool? canManageTeacherAttendance,
    bool? canShowTeacherAttendaceReport,
    bool? isCounselor,
    bool? canAccessReport,
    bool? canManageFacilities,
  }) {
    return UserModel(
      id: id ?? this.id,
      schoolId: schoolId ?? this.schoolId,
      agencyId: agencyId ?? this.agencyId,
      image: image ?? this.image,
      createdAt: createdAt ?? this.createdAt,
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
      subscriptionTier: subscriptionTier ?? this.subscriptionTier,
      subscriptionEndDate: subscriptionEndDate ?? this.subscriptionEndDate,
      subscriptionDetails: subscriptionDetails ?? this.subscriptionDetails,
      activeSubscriptionId: activeSubscriptionId ?? this.activeSubscriptionId,
      canManageTeacherAttendance: canManageTeacherAttendance ?? this.canManageTeacherAttendance,
      canShowTeacherAttendaceReport: canShowTeacherAttendaceReport ?? this.canShowTeacherAttendaceReport,
      isCounselor: isCounselor ?? this.isCounselor,
      canAccessReport: canAccessReport ?? this.canAccessReport,
      canManageFacilities: canManageFacilities ?? this.canManageFacilities,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory UserModel.fromJson(String source) => UserModel.fromMap(jsonDecode(source));

  static UserType? userTypeEnum(String? value) => EnumHelper.mapStringKey(UserType.values)[value];
  static String? userTypeString(UserType? value) => EnumHelper.mapEnumKey(UserType.values)[value];
  static UserStatus? userStatusEnum(String? value) => EnumHelper.mapStringKey(UserStatus.values)[value];
  static String? userStatusString(UserStatus? value) => EnumHelper.mapEnumKey(UserStatus.values)[value];
}
