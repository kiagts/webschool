import 'package:cloud_firestore/cloud_firestore.dart';

class InstitutionSettingModel {
  final String? id;
  final String? name;
  final String? logo;
  final String? textLogo;
  final String? backgroundImage;
  final String? email;
  final String? phone;
  final String? address;
  final String? description;
  final String? runningYear;
  final String? gptApiKey;
  final String? pexelApiKey;
  final String? agencyId;
  final String? type; // "school" or "university"
  final bool? supportsDualPaths; // Enable dual tracks/majors
  final String? whatsappUrl;
  final String? facebookUrl;
  final String? instagramUrl;
  final String? youtubeUrl;
  final String? institutionCode;
  final String? domain; // [ADDED]

  InstitutionSettingModel({
    this.id,
    this.name,
    this.logo,
    this.textLogo,
    this.backgroundImage,
    this.email,
    this.phone,
    this.address,
    this.description,
    String? runningYear,
    this.gptApiKey,
    this.pexelApiKey,
    this.agencyId,
    this.type = 'school',
    this.supportsDualPaths = false,
    this.whatsappUrl,
    this.facebookUrl,
    this.instagramUrl,
    this.youtubeUrl,
    this.institutionCode,
    this.domain, // [ADDED]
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
      textLogo: data['text_logo'] as String? ?? '',
      backgroundImage: data['background_image'] as String?,
      email: data['email'] as String?,
      phone: data['phone'] as String?,
      address: data['address'] as String?,
      description: data['description'] as String?,
      runningYear: data['running_year'] as String? ?? _getDefaultRunningYear(),
      gptApiKey: data['gpt_api_key'] as String?,
      pexelApiKey: data['pexel_api_key'] as String?,
      agencyId: data['agency_id'] as String?,
      type: data['type'] as String? ?? 'school',
      supportsDualPaths: data['supports_dual_paths'] as bool? ?? false,
      whatsappUrl: data['whatsapp_url'] as String?,
      facebookUrl: data['facebook_url'] as String?,
      instagramUrl: data['instagram_url'] as String?,
      youtubeUrl: data['youtube_url'] as String?,
      institutionCode: data['institution_code'] as String?,
      domain: data['domain'] as String?, // [ADDED]
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'logo': logo,
      'text_logo': textLogo,
      'background_image': backgroundImage,
      'email': email,
      'phone': phone,
      'address': address,
      'description': description,
      'running_year': runningYear,
      'gpt_api_key': gptApiKey,
      'pexel_api_key': gptApiKey,
      'agency_id': agencyId,
      'type': type,
      'supports_dual_paths': supportsDualPaths,
      'whatsapp_url': whatsappUrl,
      'facebook_url': facebookUrl,
      'instagram_url': instagramUrl,
      'youtube_url': youtubeUrl,
      'institution_code': institutionCode,
      'domain': domain, // [ADDED]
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
    String? textLogo,
    String? backgroundImage,
    String? email,
    String? phone,
    String? address,
    String? description,
    String? runningYear,
    String? gptApiKey,
    String? pexelApiKey,
    String? agencyId,
    String? type,
    bool? supportsDualPaths,
    String? whatsappUrl,
    String? facebookUrl,
    String? instagramUrl,
    String? youtubeUrl,
    String? institutionCode,
    String? domain, // [ADDED]
  }) {
    return InstitutionSettingModel(
      id: id ?? this.id,
      name: name ?? this.name,
      logo: logo ?? this.logo,
      textLogo: textLogo ?? this.textLogo,
      backgroundImage: backgroundImage ?? this.backgroundImage,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      description: description ?? this.description,
      runningYear: runningYear ?? this.runningYear,
      gptApiKey: gptApiKey ?? this.gptApiKey,
      pexelApiKey: pexelApiKey ?? this.pexelApiKey,
      agencyId: agencyId ?? this.agencyId,
      type: type ?? this.type,
      supportsDualPaths: supportsDualPaths ?? this.supportsDualPaths,
      whatsappUrl: whatsappUrl ?? this.whatsappUrl,
      facebookUrl: facebookUrl ?? this.facebookUrl,
      instagramUrl: instagramUrl ?? this.instagramUrl,
      youtubeUrl: youtubeUrl ?? this.youtubeUrl,
      institutionCode: institutionCode ?? this.institutionCode,
      domain: domain ?? this.domain, // [ADDED]
    );
  }
}
