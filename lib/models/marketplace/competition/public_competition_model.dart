import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

// 🔹 Definisikan Enum untuk status kompetisi
enum CompetitionStatus { registration, draft, published, completed, cancelled }

class PublicCompetitionModel {
  final String? id;
  final String? userId; // Creator / Pemilik Utama
  final List<String>? adminIds; // 🔹 Daftar User ID yang menjadi Admin / Panitia
  final String? title;
  final String? description;
  final String? bannerImage;
  final String? registrationLink;
  final double? fee;
  final bool? isFree;
  final bool? isPremium;
  final double? prizePool;
  final List<String>? targetAudience;
  final bool? isRestrictedToSchools;
  final List<String>? allowedSchoolIds;

  // 🔹 WAKTU PENDAFTARAN 🔹
  final Timestamp? registrationStartDate;
  final Timestamp? registrationEndDate;

  // 🔹 WAKTU PELAKSANAAN 🔹
  final Timestamp? startDate;
  final Timestamp? endDate;

  final String? organizer;
  final int? maxParticipants;
  final int? totalRegistered;
  final int? aliveParticipants;
  final int? currentActiveStage;

  // 🔹 Aksesibilitas: 'public' (bebas daftar) atau 'private' (hanya voucher/admin)
  final String? accessibility;

  // 🔹 Status kompetisi menggunakan Enum
  final CompetitionStatus? status;

  final Timestamp? createdAt;
  final Timestamp? updatedAt;
  final List? searchIndex;

  PublicCompetitionModel({
    this.id,
    this.userId,
    this.adminIds = const [], // 🔹 Default list kosong
    this.title,
    this.description,
    this.bannerImage,
    this.registrationLink,
    this.fee,
    this.isFree = false,
    this.isPremium = false,
    this.prizePool,
    this.targetAudience,
    this.isRestrictedToSchools = false,
    this.allowedSchoolIds,
    this.registrationStartDate, // +
    this.registrationEndDate, // +
    this.startDate,
    this.endDate,
    this.organizer,
    this.maxParticipants,
    this.totalRegistered = 0,
    this.aliveParticipants = 0,
    this.currentActiveStage = 0,
    this.accessibility = 'public', // Default public
    this.status = CompetitionStatus.registration,
    this.createdAt,
    this.updatedAt,
    this.searchIndex,
  });

  /// 🔹 Helper praktis untuk mengecek apakah user adalah admin atau pembuat kompetisi
  bool isUserAdmin(String? currentUserId) {
    if (currentUserId == null || currentUserId.isEmpty) return false;
    if (userId == currentUserId) return true; // Creator otomatis adalah admin
    return adminIds?.contains(currentUserId) ?? false;
  }

  factory PublicCompetitionModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};

    Timestamp? safeTimestamp(dynamic value) {
      if (value is Timestamp) return value;
      if (value is int) return Timestamp.fromMillisecondsSinceEpoch(value);
      if (value is String) return Timestamp.fromMillisecondsSinceEpoch(int.parse(value));
      return null;
    }

    return PublicCompetitionModel(
      id: data['id'] as String? ?? document.id,
      userId: data['user_id'] as String?,
      adminIds: (data['admin_ids'] as List?)?.map((e) => e.toString()).toList() ?? (data['adminIds'] as List?)?.map((e) => e.toString()).toList() ?? [],
      title: data['title'] as String?,
      description: data['description'] as String?,
      bannerImage: data['banner_image'] as String?,
      registrationLink: data['registration_link'] as String?,
      fee: (data['fee'] as num?)?.toDouble(),
      isFree: data['is_free'] as bool? ?? false,
      isPremium: data['is_premium'] as bool? ?? false,
      prizePool: (data['prize_pool'] as num?)?.toDouble(),
      targetAudience: (data['target_audience'] as List?)?.map((e) => e.toString()).toList() ?? [],
      isRestrictedToSchools: data['is_restricted_to_schools'] as bool? ?? false,
      allowedSchoolIds: (data['allowed_school_ids'] as List?)?.map((e) => e.toString()).toList() ?? [],

      registrationStartDate: safeTimestamp(data['registration_start_date']), // +
      registrationEndDate: safeTimestamp(data['registration_end_date']), // +
      startDate: safeTimestamp(data['start_date']),
      endDate: safeTimestamp(data['end_date']),

      organizer: data['organizer'] as String?,
      maxParticipants: data['max_participants'] as int?,
      totalRegistered: data['total_registered'] as int? ?? 0,
      aliveParticipants: data['alive_participants'] as int? ?? 0,
      currentActiveStage: data['current_active_stage'] as int? ?? 0,

      accessibility: data['accessibility'] as String? ?? 'public', // Parse accessibility

      status: competitionStatusEnum(data['status'] as String?) ?? CompetitionStatus.registration,
      createdAt: safeTimestamp(data['created_at']),
      updatedAt: safeTimestamp(data['updated_at']),
      searchIndex: data['search_index'] as List?,
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'user_id': userId,
      'admin_ids': adminIds ?? [],
      'title': title,
      'description': description,
      'banner_image': bannerImage,
      'registration_link': registrationLink,
      'fee': fee,
      'is_free': isFree,
      'is_premium': isPremium,
      'prize_pool': prizePool,
      'target_audience': targetAudience,
      'is_restricted_to_schools': isRestrictedToSchools,
      'allowed_school_ids': allowedSchoolIds,

      'registration_start_date': registrationStartDate, // +
      'registration_end_date': registrationEndDate, // +
      'start_date': startDate,
      'end_date': endDate,

      'organizer': organizer,
      'max_participants': maxParticipants,
      'total_registered': totalRegistered,
      'alive_participants': aliveParticipants,
      'current_active_stage': currentActiveStage,

      'accessibility': accessibility, // Simpan accessibility

      'status': competitionStatusString(status),
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'updated_at': updatedAt ?? FieldValue.serverTimestamp(),
      'search_index': searchIndex,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  PublicCompetitionModel copyWith({
    String? id,
    String? userId,
    List<String>? adminIds,
    String? title,
    String? description,
    String? bannerImage,
    String? registrationLink,
    double? fee,
    bool? isFree,
    bool? isPremium,
    double? prizePool,
    List<String>? targetAudience,
    bool? isRestrictedToSchools,
    List<String>? allowedSchoolIds,
    Timestamp? registrationStartDate, // +
    Timestamp? registrationEndDate, // +
    Timestamp? startDate,
    Timestamp? endDate,
    String? organizer,
    int? maxParticipants,
    int? totalRegistered,
    int? aliveParticipants,
    int? currentActiveStage,
    String? accessibility, // Parameter copyWith untuk accessibility
    CompetitionStatus? status,
    Timestamp? createdAt,
    Timestamp? updatedAt,
    List? searchIndex,
  }) {
    return PublicCompetitionModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      adminIds: adminIds ?? this.adminIds,
      title: title ?? this.title,
      description: description ?? this.description,
      bannerImage: bannerImage ?? this.bannerImage,
      registrationLink: registrationLink ?? this.registrationLink,
      fee: fee ?? this.fee,
      isFree: isFree ?? this.isFree,
      isPremium: isPremium ?? this.isPremium,
      prizePool: prizePool ?? this.prizePool,
      targetAudience: targetAudience ?? this.targetAudience,
      isRestrictedToSchools: isRestrictedToSchools ?? this.isRestrictedToSchools,
      allowedSchoolIds: allowedSchoolIds ?? this.allowedSchoolIds,
      registrationStartDate: registrationStartDate ?? this.registrationStartDate, // +
      registrationEndDate: registrationEndDate ?? this.registrationEndDate, // +
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      organizer: organizer ?? this.organizer,
      maxParticipants: maxParticipants ?? this.maxParticipants,
      totalRegistered: totalRegistered ?? this.totalRegistered,
      aliveParticipants: aliveParticipants ?? this.aliveParticipants,
      currentActiveStage: currentActiveStage ?? this.currentActiveStage,
      accessibility: accessibility ?? this.accessibility, // Terapkan update
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      searchIndex: searchIndex ?? this.searchIndex,
    );
  }

  // 🔹 Static helper functions terhubung ke EnumHelper
  static CompetitionStatus? competitionStatusEnum(String? value) => EnumHelper.mapStringKey(CompetitionStatus.values)[value];
  static String? competitionStatusString(CompetitionStatus? value) => EnumHelper.mapEnumKey(CompetitionStatus.values)[value];
}
