import 'package:cloud_firestore/cloud_firestore.dart';

class InstitutionSettingModel {
  final String? id;
  final String? name;
  final String? logo;
  final String? logo192; // [ADDED]
  final String? logo512; // [ADDED]
  final String? textLogo;
  final String? backgroundImage;
  final String? email;
  final String? phone;
  final String? address;
  final String? description;
  final String? runningYear;
  final String? semester; // [ADDED]
  final String? gptApiKey;
  final String? pexelApiKey;
  final String? agencyId;
  final String? type; // "school" or "university"
  final bool? supportsDualPaths; // Enable dual tracks/majors
  final bool? allowStudentViewMark; // [ADDED]
  final String? whatsappUrl;
  final String? facebookUrl;
  final String? instagramUrl;
  final String? youtubeUrl;
  final String? institutionCode;
  final String? domain; // [ADDED]

  // === [ADDED for Dynamic Timezone] ===
  final int? gmtOffset;
  final String? timezoneName;

  // === [ADDED for Superadmin Sync] ===
  final String? packageId;
  final Timestamp? packageExpireTimestamp;
  final Timestamp? packageUpdateTimestamp;
  final Timestamp? createdAt;
  final List? searchIndex;
  // ===================================

  InstitutionSettingModel({
    this.id,
    this.name,
    this.logo,
    this.logo192,
    this.logo512,
    this.textLogo,
    this.backgroundImage,
    this.email,
    this.phone,
    this.address,
    this.description,
    String? runningYear,
    this.semester,
    this.gptApiKey,
    this.pexelApiKey,
    this.agencyId,
    this.type = 'school',
    this.supportsDualPaths = false,
    this.allowStudentViewMark = false,
    this.whatsappUrl,
    this.facebookUrl,
    this.instagramUrl,
    this.youtubeUrl,
    this.institutionCode,
    this.domain,
    this.gmtOffset = 7,
    this.timezoneName = 'WIB (Asia/Jakarta) - GMT+7',

    // Superadmin Fields
    this.packageId,
    this.packageExpireTimestamp,
    this.packageUpdateTimestamp,
    this.createdAt,
    this.searchIndex,
  }) : runningYear = runningYear ?? _getDefaultRunningYear();

  static String _getDefaultRunningYear() {
    final now = DateTime.now();
    final currentYear = now.year;
    return now.month >= 7 ? '$currentYear-${currentYear + 1}' : '${currentYear - 1}-$currentYear';
  }

  factory InstitutionSettingModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};

    // Helper anti-crash untuk membaca format waktu (Timestamp, String, atau Int)
    Timestamp? safeTimestamp(dynamic value) {
      if (value is Timestamp) return value;
      if (value is int) return Timestamp.fromMillisecondsSinceEpoch(value);
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null) return Timestamp.fromMillisecondsSinceEpoch(parsed);
      }
      return null;
    }

    return InstitutionSettingModel(
      id: data['id'] as String? ?? '',
      name: data['name'] as String? ?? '',
      logo: data['logo'] as String? ?? '',
      logo192: data['logo_192'] as String?,
      logo512: data['logo_512'] as String?,
      textLogo: data['text_logo'] as String? ?? '',
      backgroundImage: data['background_image'] as String?,
      email: data['email'] as String?,
      phone: data['phone'] as String?,
      address: data['address'] as String?,
      description: data['description'] as String?,
      runningYear: data['running_year'] as String? ?? _getDefaultRunningYear(),
      semester: data['semester'] as String?,
      gptApiKey: data['gpt_api_key'] as String?,
      pexelApiKey: data['pexel_api_key'] as String?,
      agencyId: data['agency_id'] as String?,
      type: data['type'] as String? ?? 'school',
      supportsDualPaths: data['supports_dual_paths'] as bool? ?? false,
      allowStudentViewMark: data['allow_student_view_mark'] as bool? ?? false,
      whatsappUrl: data['whatsapp_url'] as String?,
      facebookUrl: data['facebook_url'] as String?,
      instagramUrl: data['instagram_url'] as String?,
      youtubeUrl: data['youtube_url'] as String?,
      institutionCode: data['institution_code'] as String?,
      domain: data['domain'] as String?,
      gmtOffset: data['gmt_offset'] as int? ?? 7,
      timezoneName: data['timezone_name'] as String? ?? 'WIB (Asia/Jakarta) - GMT+7',

      // Data Superadmin
      packageId: data['package_id'] as String?,
      packageExpireTimestamp: safeTimestamp(data['package_expire_timestamp']),
      packageUpdateTimestamp: safeTimestamp(data['package_update_timestamp']),
      createdAt: safeTimestamp(data['created_at']),
      searchIndex: data['search_index'] as List?,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'logo': logo,
      'logo_192': logo192,
      'logo_512': logo512,
      'text_logo': textLogo,
      'background_image': backgroundImage,
      'email': email,
      'phone': phone,
      'address': address,
      'description': description,
      'running_year': runningYear,
      'semester': semester,
      'gpt_api_key': gptApiKey,
      'pexel_api_key': pexelApiKey,
      'agency_id': agencyId,
      'type': type,
      'supports_dual_paths': supportsDualPaths,
      'allow_student_view_mark': allowStudentViewMark,
      'whatsapp_url': whatsappUrl,
      'facebook_url': facebookUrl,
      'instagram_url': instagramUrl,
      'youtube_url': youtubeUrl,
      'institution_code': institutionCode,
      'domain': domain,
      'gmt_offset': gmtOffset,
      'timezone_name': timezoneName,

      // Data Superadmin
      'package_id': packageId,
      'package_expire_timestamp': packageExpireTimestamp,
      'package_update_timestamp': packageUpdateTimestamp,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'search_index': searchIndex,
    };

    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  InstitutionSettingModel copyWith({
    String? id,
    String? name,
    String? logo,
    String? logo192,
    String? logo512,
    String? textLogo,
    String? backgroundImage,
    String? email,
    String? phone,
    String? address,
    String? description,
    String? runningYear,
    String? semester,
    String? gptApiKey,
    String? pexelApiKey,
    String? agencyId,
    String? type,
    bool? supportsDualPaths,
    bool? allowStudentViewMark,
    String? whatsappUrl,
    String? facebookUrl,
    String? instagramUrl,
    String? youtubeUrl,
    String? institutionCode,
    String? domain,
    int? gmtOffset,
    String? timezoneName,

    String? packageId,
    Timestamp? packageExpireTimestamp,
    Timestamp? packageUpdateTimestamp,
    Timestamp? createdAt,
    List? searchIndex,
  }) {
    return InstitutionSettingModel(
      id: id ?? this.id,
      name: name ?? this.name,
      logo: logo ?? this.logo,
      logo192: logo192 ?? this.logo192,
      logo512: logo512 ?? this.logo512,
      textLogo: textLogo ?? this.textLogo,
      backgroundImage: backgroundImage ?? this.backgroundImage,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      description: description ?? this.description,
      runningYear: runningYear ?? this.runningYear,
      semester: semester ?? this.semester,
      gptApiKey: gptApiKey ?? this.gptApiKey,
      pexelApiKey: pexelApiKey ?? this.pexelApiKey,
      agencyId: agencyId ?? this.agencyId,
      type: type ?? this.type,
      supportsDualPaths: supportsDualPaths ?? this.supportsDualPaths,
      allowStudentViewMark: allowStudentViewMark ?? this.allowStudentViewMark,
      whatsappUrl: whatsappUrl ?? this.whatsappUrl,
      facebookUrl: facebookUrl ?? this.facebookUrl,
      instagramUrl: instagramUrl ?? this.instagramUrl,
      youtubeUrl: youtubeUrl ?? this.youtubeUrl,
      institutionCode: institutionCode ?? this.institutionCode,
      domain: domain ?? this.domain,
      gmtOffset: gmtOffset ?? this.gmtOffset,
      timezoneName: timezoneName ?? this.timezoneName,

      packageId: packageId ?? this.packageId,
      packageExpireTimestamp: packageExpireTimestamp ?? this.packageExpireTimestamp,
      packageUpdateTimestamp: packageUpdateTimestamp ?? this.packageUpdateTimestamp,
      createdAt: createdAt ?? this.createdAt,
      searchIndex: searchIndex ?? this.searchIndex,
    );
  }
}
