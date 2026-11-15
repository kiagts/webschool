import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

/// Kebijakan Induk Sistem Poin Siswa di Level Institusi (`GlobalPointPolicyConfig`).
/// Disimpan di dalam `InstitutionSettingModel` (`school/{schoolId}`).
/// Mengatur kebijakan global lintas modul (mode perhitungan saldo serta ambang batas
/// penghargaan & sanksi SP1/SP2/SP3).
class GlobalPointPolicyConfig {
  final bool enableStudentPointSystem;

  /// Mode perhitungan saldo poin siswa:
  /// - `'separate'`: Menampilkan kantong Poin Positif (`+`) dan Poin Negatif (`-`) secara terpisah.
  /// - `'net_offset'`: Poin Positif (`+`) dapat menebus/mengurangi Poin Negatif (`-`).
  /// - `'credit_score'`: Siswa memulai dengan skor kredit awal ([initialCreditScore], misal 100.0),
  ///   ditambah poin positif dan dikurangi poin negatif.
  final String pointCalculationMode;

  /// Skor kredit awal jika [pointCalculationMode] == `'credit_score'` (default: 100.0)
  final double initialCreditScore;

  /// Ambang batas Poin Negatif (`-`) untuk status Pembinaan / Peringatan Dini (default: 25.0)
  final double warningThreshold;

  /// Ambang batas Poin Negatif (`-`) untuk Surat Peringatan 1 / SP1 (default: 50.0)
  final double sp1Threshold;

  /// Ambang batas Poin Negatif (`-`) untuk Surat Peringatan 2 / SP2 (default: 75.0)
  final double sp2Threshold;

  /// Ambang batas Poin Negatif (`-`) untuk Surat Peringatan 3 / SP3 / Skorsing (default: 100.0)
  final double sp3Threshold;

  /// Ambang batas Poin Positif (`+`) untuk predikat Bintang Disiplin (default: 50.0)
  final double rewardTier1Threshold;

  /// Ambang batas Poin Positif (`+`) untuk predikat Siswa Teladan / Piagam (default: 100.0)
  final double rewardTier2Threshold;

  const GlobalPointPolicyConfig({
    this.enableStudentPointSystem = true,
    this.pointCalculationMode = 'separate',
    this.initialCreditScore = 100.0,
    this.warningThreshold = 25.0,
    this.sp1Threshold = 50.0,
    this.sp2Threshold = 75.0,
    this.sp3Threshold = 100.0,
    this.rewardTier1Threshold = 50.0,
    this.rewardTier2Threshold = 100.0,
  });

  factory GlobalPointPolicyConfig.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const GlobalPointPolicyConfig();
    double p(dynamic val, double fallback) {
      if (val is num) return val.toDouble();
      if (val != null) return double.tryParse(val.toString()) ?? fallback;
      return fallback;
    }

    return GlobalPointPolicyConfig(
      enableStudentPointSystem: map['enable_student_point_system'] ?? true,
      pointCalculationMode: map['point_calculation_mode']?.toString() ?? 'separate',
      initialCreditScore: p(map['initial_credit_score'], 100.0),
      warningThreshold: p(map['warning_threshold'], 25.0),
      sp1Threshold: p(map['sp1_threshold'], 50.0),
      sp2Threshold: p(map['sp2_threshold'], 75.0),
      sp3Threshold: p(map['sp3_threshold'], 100.0),
      rewardTier1Threshold: p(map['reward_tier1_threshold'], 50.0),
      rewardTier2Threshold: p(map['reward_tier2_threshold'], 100.0),
    );
  }

  Map<String, dynamic> toMap() => {
    'enable_student_point_system': enableStudentPointSystem,
    'point_calculation_mode': pointCalculationMode,
    'initial_credit_score': initialCreditScore,
    'warning_threshold': warningThreshold,
    'sp1_threshold': sp1Threshold,
    'sp2_threshold': sp2Threshold,
    'sp3_threshold': sp3Threshold,
    'reward_tier1_threshold': rewardTier1Threshold,
    'reward_tier2_threshold': rewardTier2Threshold,
  };

  /// Menentukan status disiplin / penghargaan siswa berdasarkan akumulasi poin positif & negatif.
  ({String code, String label}) evaluateStudentStatus({
    required double totalPositivePoints,
    required double totalNegativePoints,
  }) {
    final double effectiveNegative = pointCalculationMode == 'net_offset' ? (totalNegativePoints - totalPositivePoints).clamp(0.0, double.infinity) : totalNegativePoints;

    if (effectiveNegative >= sp3Threshold && sp3Threshold > 0) {
      return (code: 'sp3', label: AppHelper.translate('status_sp3_label'));
    }
    if (effectiveNegative >= sp2Threshold && sp2Threshold > 0) {
      return (code: 'sp2', label: AppHelper.translate('status_sp2_label'));
    }
    if (effectiveNegative >= sp1Threshold && sp1Threshold > 0) {
      return (code: 'sp1', label: AppHelper.translate('status_sp1_label'));
    }
    if (effectiveNegative >= warningThreshold && warningThreshold > 0) {
      return (
        code: 'warning',
        label: AppHelper.translate('status_warning_coaching_label'),
      );
    }
    if (totalPositivePoints >= rewardTier2Threshold && rewardTier2Threshold > 0) {
      return (
        code: 'exemplary',
        label: AppHelper.translate('status_exemplary_student_label'),
      );
    }
    if (totalPositivePoints >= rewardTier1Threshold && rewardTier1Threshold > 0) {
      return (
        code: 'discipline_star',
        label: AppHelper.translate('status_discipline_star_label'),
      );
    }
    return (code: 'safe', label: AppHelper.translate('status_safe_normal_label'));
  }
}

class InstitutionSettingModel {
  final String? id;
  final String? name;
  final String? logo;
  final String? logo192;
  final String? logo512;
  final String? textLogo;
  final String? backgroundImage;
  final String? email;
  final String? phone;
  final String? address;
  final String? description;
  final String? runningYear;
  final String? semester;
  final String? gptApiKey;
  final String? pexelApiKey;
  final String? agencyId;
  final String? type; // "school" or "university"
  final bool? supportsDualPaths;
  final bool? allowStudentViewMark;
  final String? whatsappUrl;
  final String? facebookUrl;
  final String? instagramUrl;
  final String? youtubeUrl;
  final String? institutionCode;
  final String? domain;

  // === Dynamic Timezone ===
  final int? gmtOffset;
  final String? timezoneName;

  // === Global Student Point & Discipline Policy ===
  final GlobalPointPolicyConfig pointPolicyConfig;

  // === Superadmin Sync ===
  final String? packageId;
  final Timestamp? packageExpireTimestamp;
  final Timestamp? packageUpdateTimestamp;
  final Timestamp? createdAt;
  final List? searchIndex;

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
    this.pointPolicyConfig = const GlobalPointPolicyConfig(),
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

    Timestamp? safeTimestamp(dynamic value) {
      if (value is Timestamp) return value;
      if (value is int) return Timestamp.fromMillisecondsSinceEpoch(value);
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null) return Timestamp.fromMillisecondsSinceEpoch(parsed);
      }
      return null;
    }

    final rawPointPolicy = data['point_policy_config'] is Map ? Map<String, dynamic>.from(data['point_policy_config'] as Map) : null;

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
      pointPolicyConfig: GlobalPointPolicyConfig.fromMap(rawPointPolicy),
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
      'point_policy_config': pointPolicyConfig.toMap(),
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
    GlobalPointPolicyConfig? pointPolicyConfig,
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
      pointPolicyConfig: pointPolicyConfig ?? this.pointPolicyConfig,
      packageId: packageId ?? this.packageId,
      packageExpireTimestamp: packageExpireTimestamp ?? this.packageExpireTimestamp,
      packageUpdateTimestamp: packageUpdateTimestamp ?? this.packageUpdateTimestamp,
      createdAt: createdAt ?? this.createdAt,
      searchIndex: searchIndex ?? this.searchIndex,
    );
  }
}
