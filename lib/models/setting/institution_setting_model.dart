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
  // ====================================

  InstitutionSettingModel({
    this.id,
    this.name,
    this.logo,
    this.logo192, // [ADDED]
    this.logo512, // [ADDED]
    this.textLogo,
    this.backgroundImage,
    this.email,
    this.phone,
    this.address,
    this.description,
    String? runningYear,
    this.semester, // [ADDED]
    this.gptApiKey,
    this.pexelApiKey,
    this.agencyId,
    this.type = 'school',
    this.supportsDualPaths = false,
    this.allowStudentViewMark = false, // [ADDED]
    this.whatsappUrl,
    this.facebookUrl,
    this.instagramUrl,
    this.youtubeUrl,
    this.institutionCode,
    this.domain, // [ADDED]
    this.gmtOffset = 7, // Default ke WIB (GMT+7)
    this.timezoneName = 'WIB (Asia/Jakarta) - GMT+7',
  }) : runningYear = runningYear ?? _getDefaultRunningYear();

  static String _getDefaultRunningYear() {
    final now = DateTime.now();
    final currentYear = now.year;
    return now.month >= 7 ? '$currentYear-${currentYear + 1}' : '${currentYear - 1}-$currentYear';
  }

  factory InstitutionSettingModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return InstitutionSettingModel(
      id: data['id'] as String? ?? '',
      name: data['name'] as String? ?? '',
      logo: data['logo'] as String? ?? '',
      logo192: data['logo_192'] as String?, // [ADDED]
      logo512: data['logo_512'] as String?, // [ADDED]
      textLogo: data['text_logo'] as String? ?? '',
      backgroundImage: data['background_image'] as String?,
      email: data['email'] as String?,
      phone: data['phone'] as String?,
      address: data['address'] as String?,
      description: data['description'] as String?,
      runningYear: data['running_year'] as String? ?? _getDefaultRunningYear(),
      semester: data['semester'] as String?, // [ADDED]
      gptApiKey: data['gpt_api_key'] as String?,
      pexelApiKey: data['pexel_api_key'] as String?,
      agencyId: data['agency_id'] as String?,
      type: data['type'] as String? ?? 'school',
      supportsDualPaths: data['supports_dual_paths'] as bool? ?? false,
      allowStudentViewMark: data['allow_student_view_mark'] as bool? ?? false, // [ADDED]
      whatsappUrl: data['whatsapp_url'] as String?,
      facebookUrl: data['facebook_url'] as String?,
      instagramUrl: data['instagram_url'] as String?,
      youtubeUrl: data['youtube_url'] as String?,
      institutionCode: data['institution_code'] as String?,
      domain: data['domain'] as String?, // [ADDED]
      gmtOffset: data['gmt_offset'] as int? ?? 7,
      timezoneName: data['timezone_name'] as String? ?? 'WIB (Asia/Jakarta) - GMT+7',
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'logo': logo,
      'logo_192': logo192, // [ADDED]
      'logo_512': logo512, // [ADDED]
      'text_logo': textLogo,
      'background_image': backgroundImage,
      'email': email,
      'phone': phone,
      'address': address,
      'description': description,
      'running_year': runningYear,
      'semester': semester, // [ADDED]
      'gpt_api_key': gptApiKey,
      'pexel_api_key': pexelApiKey, // Fixed to match property name
      'agency_id': agencyId,
      'type': type,
      'supports_dual_paths': supportsDualPaths,
      'allow_student_view_mark': allowStudentViewMark, // [ADDED]
      'whatsapp_url': whatsappUrl,
      'facebook_url': facebookUrl,
      'instagram_url': instagramUrl,
      'youtube_url': youtubeUrl,
      'institution_code': institutionCode,
      'domain': domain, // [ADDED]
      'gmt_offset': gmtOffset,
      'timezone_name': timezoneName,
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
    String? logo192, // [ADDED]
    String? logo512, // [ADDED]
    String? textLogo,
    String? backgroundImage,
    String? email,
    String? phone,
    String? address,
    String? description,
    String? runningYear,
    String? semester, // [ADDED]
    String? gptApiKey,
    String? pexelApiKey,
    String? agencyId,
    String? type,
    bool? supportsDualPaths,
    bool? allowStudentViewMark, // [ADDED]
    String? whatsappUrl,
    String? facebookUrl,
    String? instagramUrl,
    String? youtubeUrl,
    String? institutionCode,
    String? domain, // [ADDED]
    int? gmtOffset,
    String? timezoneName,
  }) {
    return InstitutionSettingModel(
      id: id ?? this.id,
      name: name ?? this.name,
      logo: logo ?? this.logo,
      logo192: logo192 ?? this.logo192, // [ADDED]
      logo512: logo512 ?? this.logo512, // [ADDED]
      textLogo: textLogo ?? this.textLogo,
      backgroundImage: backgroundImage ?? this.backgroundImage,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      description: description ?? this.description,
      runningYear: runningYear ?? this.runningYear,
      semester: semester ?? this.semester, // [ADDED]
      gptApiKey: gptApiKey ?? this.gptApiKey,
      pexelApiKey: pexelApiKey ?? this.pexelApiKey,
      agencyId: agencyId ?? this.agencyId,
      type: type ?? this.type,
      supportsDualPaths: supportsDualPaths ?? this.supportsDualPaths,
      allowStudentViewMark: allowStudentViewMark ?? this.allowStudentViewMark, // [ADDED]
      whatsappUrl: whatsappUrl ?? this.whatsappUrl,
      facebookUrl: facebookUrl ?? this.facebookUrl,
      instagramUrl: instagramUrl ?? this.instagramUrl,
      youtubeUrl: youtubeUrl ?? this.youtubeUrl,
      institutionCode: institutionCode ?? this.institutionCode,
      domain: domain ?? this.domain, // [ADDED]
      gmtOffset: gmtOffset ?? this.gmtOffset,
      timezoneName: timezoneName ?? this.timezoneName,
    );
  }
}
