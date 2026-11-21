import 'package:cloud_firestore/cloud_firestore.dart';

/// ============================================================================
/// 1. STEP MATERI / SILABUS CO-CURRICULUM & EKSTRAKURIKULER
/// ============================================================================
class CoCurriculumStepModel {
  final String id;
  final String coCurriculumId;
  final int orderIndex;
  final String title;
  final String description;
  final String learningOutcome;
  final String materialUrl;
  final int scheduledDateMs;
  final int durationMinutes;
  final bool isCompleted;
  final int completedAtMs;
  final String createdById;
  final String createdByName;
  final int createdAtMs;
  final int updatedAtMs;

  const CoCurriculumStepModel({
    required this.id,
    required this.coCurriculumId,
    required this.orderIndex,
    required this.title,
    this.description = '',
    this.learningOutcome = '',
    this.materialUrl = '',
    this.scheduledDateMs = 0,
    this.durationMinutes = 90,
    this.isCompleted = false,
    this.completedAtMs = 0,
    this.createdById = '',
    this.createdByName = '',
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
  });

  factory CoCurriculumStepModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return CoCurriculumStepModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : doc.id,
      coCurriculumId: (data['co_curriculum_id'] ?? '').toString(),
      orderIndex: (data['order_index'] as num?)?.toInt() ?? 1,
      title: (data['title'] ?? '').toString(),
      description: (data['description'] ?? '').toString(),
      learningOutcome: (data['learning_outcome'] ?? '').toString(),
      materialUrl: (data['material_url'] ?? '').toString(),
      scheduledDateMs: (data['scheduled_date_ms'] as num?)?.toInt() ?? 0,
      durationMinutes: (data['duration_minutes'] as num?)?.toInt() ?? 90,
      isCompleted: data['is_completed'] == true,
      completedAtMs: (data['completed_at_ms'] as num?)?.toInt() ?? 0,
      createdById: (data['created_by_id'] ?? '').toString(),
      createdByName: (data['created_by_name'] ?? '').toString(),
      createdAtMs: (data['created_at_ms'] as num?)?.toInt() ?? 0,
      updatedAtMs: (data['updated_at_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'co_curriculum_id': coCurriculumId,
      'order_index': orderIndex,
      'title': title.trim(),
      'description': description.trim(),
      'learning_outcome': learningOutcome.trim(),
      'material_url': materialUrl.trim(),
      'scheduled_date_ms': scheduledDateMs,
      'duration_minutes': durationMinutes,
      'is_completed': isCompleted,
      'completed_at_ms': completedAtMs,
      'created_by_id': createdById,
      'created_by_name': createdByName,
      'created_at_ms': createdAtMs,
      'updated_at_ms': updatedAtMs,
    };
  }

  CoCurriculumStepModel copyWith({
    int? orderIndex,
    String? title,
    String? description,
    String? learningOutcome,
    String? materialUrl,
    int? scheduledDateMs,
    int? durationMinutes,
    bool? isCompleted,
    int? completedAtMs,
    int? updatedAtMs,
  }) {
    return CoCurriculumStepModel(
      id: id,
      coCurriculumId: coCurriculumId,
      orderIndex: orderIndex ?? this.orderIndex,
      title: title ?? this.title,
      description: description ?? this.description,
      learningOutcome: learningOutcome ?? this.learningOutcome,
      materialUrl: materialUrl ?? this.materialUrl,
      scheduledDateMs: scheduledDateMs ?? this.scheduledDateMs,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAtMs: completedAtMs ?? this.completedAtMs,
      createdById: createdById,
      createdByName: createdByName,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}

/// ============================================================================
/// 2. KEHADIRAN PER-MATERI (PER-STEP ATTENDANCE + PENILAIAN PARTISIPASI)
/// ============================================================================
class CoCurriculumStepAttendanceModel {
  final String id;
  final String coCurriculumId;

  /// ID Sesi Pertemuan unik (memungkinkan >1 kehadiran pada 1 materi yang sama, atau kehadiran umum tanpa materi)
  final String sessionId;
  final String sessionTitle;
  final int sessionDateMs;

  /// Opsional: kosong ('') jika pertemuan umum / latihan rutin tanpa terhubung ke step materi tertentu
  final String stepId;
  final String stepTitle;
  final String studentId;
  final String studentName;
  final String studentClass;
  final String studentIdNumber;

  /// 'present' | 'late' | 'excused' | 'sick' | 'absent'
  final String status;

  /// Nilai partisipasi / kompetensi opsional (0 - 100)
  final int score;
  final String notes;
  final String recordedById;
  final String recordedByName;
  final int recordedAtMs;

  const CoCurriculumStepAttendanceModel({
    required this.id,
    required this.coCurriculumId,
    this.sessionId = '',
    this.sessionTitle = '',
    this.sessionDateMs = 0,
    this.stepId = '',
    this.stepTitle = '',
    required this.studentId,
    required this.studentName,
    this.studentClass = '',
    this.studentIdNumber = '',
    this.status = 'present',
    this.score = 0,
    this.notes = '',
    this.recordedById = '',
    this.recordedByName = '',
    this.recordedAtMs = 0,
  });

  bool get isAttended => status == 'present' || status == 'late';

  factory CoCurriculumStepAttendanceModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final rawStepId = (data['step_id'] ?? '').toString();
    final rawSessionId = (data['session_id'] ?? '').toString();
    final recMs = (data['recorded_at_ms'] as num?)?.toInt() ?? 0;
    return CoCurriculumStepAttendanceModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : doc.id,
      coCurriculumId: (data['co_curriculum_id'] ?? '').toString(),
      sessionId: rawSessionId.isNotEmpty ? rawSessionId : (rawStepId.isNotEmpty ? 'STEP_$rawStepId' : 'GENERAL'),
      sessionTitle: (data['session_title'] ?? data['step_title'] ?? '').toString(),
      sessionDateMs: (data['session_date_ms'] as num?)?.toInt() ?? recMs,
      stepId: rawStepId,
      stepTitle: (data['step_title'] ?? '').toString(),
      studentId: (data['student_id'] ?? data['user_id'] ?? '').toString(),
      studentName: (data['student_name'] ?? data['user_name'] ?? '').toString(),
      studentClass: (data['student_class'] ?? '').toString(),
      studentIdNumber: (data['student_id_number'] ?? '').toString(),
      status: (data['status'] ?? 'present').toString(),
      score: (data['score'] as num?)?.toInt() ?? 0,
      notes: (data['notes'] ?? '').toString(),
      recordedById: (data['recorded_by_id'] ?? '').toString(),
      recordedByName: (data['recorded_by_name'] ?? '').toString(),
      recordedAtMs: (data['recorded_at_ms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'co_curriculum_id': coCurriculumId,
      'session_id': sessionId,
      'session_title': sessionTitle.trim(),
      'session_date_ms': sessionDateMs,
      'step_id': stepId,
      'step_title': stepTitle,
      'student_id': studentId,
      'user_id': studentId, // backward-compatible dengan query lama
      'student_name': studentName,
      'student_class': studentClass,
      'student_id_number': studentIdNumber,
      'status': status,
      'score': score,
      'notes': notes.trim(),
      'recorded_by_id': recordedById,
      'recorded_by_name': recordedByName,
      'recorded_at_ms': recordedAtMs,
    };
  }

  CoCurriculumStepAttendanceModel copyWith({
    String? status,
    int? score,
    String? notes,
    int? recordedAtMs,
  }) {
    return CoCurriculumStepAttendanceModel(
      id: id,
      coCurriculumId: coCurriculumId,
      sessionId: sessionId,
      sessionTitle: sessionTitle,
      sessionDateMs: sessionDateMs,
      stepId: stepId,
      stepTitle: stepTitle,
      studentId: studentId,
      studentName: studentName,
      studentClass: studentClass,
      studentIdNumber: studentIdNumber,
      status: status ?? this.status,
      score: score ?? this.score,
      notes: notes ?? this.notes,
      recordedById: recordedById,
      recordedByName: recordedByName,
      recordedAtMs: recordedAtMs ?? this.recordedAtMs,
    );
  }
}

/// ============================================================================
/// 3. ELEMEN VISUAL TEMPLATE SERTIFIKAT (MIRIP ID CARD GENERATOR)
///    Koordinat x, y dinormalisasi 0.0 - 1.0 terhadap kanvas A4 Landscape
/// ============================================================================
class CertificateElementConfig {
  final String key;
  final String label;
  final double x; // 0.0 = kiri, 0.5 = tengah, 1.0 = kanan
  final double y; // 0.0 = atas, 1.0 = bawah
  final double fontSize;
  final String colorHex;
  final bool isBold;
  final bool isItalic;
  final bool isVisible;
  final String textAlign; // 'left' | 'center' | 'right'

  /// Khusus elemen Custom Text layaknya ID Card Generator (mendukung placeholder {student_name}, {issue_date}, dll.)
  final String customText;

  /// Khusus elemen Gambar / Logo / TTD / Stempel (URL HTTPS atau data:image/png;base64,...)
  final String imageUrl;
  final double width;
  final double height;

  const CertificateElementConfig({
    required this.key,
    required this.label,
    required this.x,
    required this.y,
    required this.fontSize,
    required this.colorHex,
    this.isBold = false,
    this.isItalic = false,
    this.isVisible = true,
    this.textAlign = 'center',
    this.customText = '',
    this.imageUrl = '',
    this.width = 64,
    this.height = 64,
  });

  bool get isCustom => key.startsWith('custom_');
  bool get isCustomImage => key.startsWith('img_');
  bool get isSchoolLogo => key == 'school_logo';
  bool get isImageElement => isSchoolLogo || isCustomImage;

  factory CertificateElementConfig.fromMap(Map<String, dynamic> map) {
    double parseD(dynamic v, double fb) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? fb);
    return CertificateElementConfig(
      key: (map['key'] ?? '').toString(),
      label: (map['label'] ?? '').toString(),
      x: parseD(map['x'], 0.5).clamp(0.05, 0.95),
      y: parseD(map['y'], 0.5).clamp(0.05, 0.95),
      fontSize: parseD(map['font_size'], 14).clamp(7.0, 88.0),
      colorHex: (map['color_hex'] ?? '#1E293B').toString(),
      isBold: map['is_bold'] == true,
      isItalic: map['is_italic'] == true,
      isVisible: map['is_visible'] != false,
      textAlign: (map['text_align'] ?? 'center').toString(),
      customText: (map['custom_text'] ?? '').toString(),
      imageUrl: (map['image_url'] ?? '').toString(),
      width: parseD(map['width'], 64).clamp(18.0, 260.0),
      height: parseD(map['height'], 64).clamp(18.0, 260.0),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'key': key,
      'label': label,
      'x': x,
      'y': y,
      'font_size': fontSize,
      'color_hex': colorHex,
      'is_bold': isBold,
      'is_italic': isItalic,
      'is_visible': isVisible,
      'text_align': textAlign,
      if (customText.isNotEmpty) 'custom_text': customText,
      if (imageUrl.isNotEmpty) 'image_url': imageUrl,
      'width': width,
      'height': height,
    };
  }

  CertificateElementConfig copyWith({
    String? label,
    double? x,
    double? y,
    double? fontSize,
    String? colorHex,
    bool? isBold,
    bool? isItalic,
    bool? isVisible,
    String? textAlign,
    String? customText,
    String? imageUrl,
    double? width,
    double? height,
  }) {
    return CertificateElementConfig(
      key: key,
      label: label ?? this.label,
      x: x ?? this.x,
      y: y ?? this.y,
      fontSize: fontSize ?? this.fontSize,
      colorHex: colorHex ?? this.colorHex,
      isBold: isBold ?? this.isBold,
      isItalic: isItalic ?? this.isItalic,
      isVisible: isVisible ?? this.isVisible,
      textAlign: textAlign ?? this.textAlign,
      customText: customText ?? this.customText,
      imageUrl: imageUrl ?? this.imageUrl,
      width: width ?? this.width,
      height: height ?? this.height,
    );
  }
}

/// ============================================================================
/// 4. TEMPLATE SERTIFIKAT KELULUSAN (4 PRESET INTERNASIONAL + FULL EDITOR)
/// ============================================================================
class CoCurriculumCertificateTemplateModel {
  final String id;
  final String coCurriculumId;
  final String templateName;

  /// 'royal_gold' | 'modern_navy' | 'emerald_crest' | 'classic_ivory'
  final String presetKey;

  /// 'double_gold' | 'modern_accent' | 'classic_frame' | 'minimal_clean'
  final String borderStyle;
  final String bgColorHex;
  final String primaryColorHex;
  final String accentColorHex;

  final String headerTitle;
  final String subtitleText;
  final String bodyTemplate;
  final String signerLeftName;
  final String signerLeftTitle;
  final String signerRightName;
  final String signerRightTitle;
  final bool showSchoolLogo;
  final bool showQrVerification;
  final bool showIntegrityHash;
  final List<CertificateElementConfig> elements;
  final int updatedAtMs;

  const CoCurriculumCertificateTemplateModel({
    required this.id,
    required this.coCurriculumId,
    this.templateName = 'International Royal Gold',
    this.presetKey = 'royal_gold',
    this.borderStyle = 'double_gold',
    this.bgColorHex = '#FFFDF8',
    this.primaryColorHex = '#1B365D',
    this.accentColorHex = '#C89B3C',
    this.headerTitle = 'CERTIFICATE OF COMPLETION',
    this.subtitleText = 'THIS CERTIFICATE IS PROUDLY PRESENTED TO',
    this.bodyTemplate = 'For successfully completing the {program_name} ({category}) program with {attendance_rate}% attendance ({completed_steps}/{total_steps} modules) and achieving {predicate}.',
    this.signerLeftName = 'Kepala Sekolah',
    this.signerLeftTitle = 'Principal / Head of School',
    this.signerRightName = 'Guru Pembimbing',
    this.signerRightTitle = 'Program Mentor / Advisor',
    this.showSchoolLogo = true,
    this.showQrVerification = true,
    this.showIntegrityHash = true,
    required this.elements,
    this.updatedAtMs = 0,
  });

  static List<CertificateElementConfig> defaultElements({
    String primaryHex = '#1B365D',
    String accentHex = '#C89B3C',
  }) {
    return [
      CertificateElementConfig(key: 'school_logo', label: 'School Logo', x: 0.50, y: 0.11, fontSize: 12, colorHex: primaryHex, width: 46, height: 46),
      CertificateElementConfig(key: 'school_name', label: 'School Name', x: 0.50, y: 0.18, fontSize: 13, colorHex: primaryHex, isBold: true),
      CertificateElementConfig(key: 'cert_title', label: 'Certificate Title', x: 0.50, y: 0.24, fontSize: 30, colorHex: primaryHex, isBold: true),
      CertificateElementConfig(key: 'cert_number', label: 'Certificate No', x: 0.50, y: 0.30, fontSize: 10, colorHex: accentHex, isBold: true),
      CertificateElementConfig(key: 'cert_subtitle', label: 'Subtitle', x: 0.50, y: 0.38, fontSize: 10, colorHex: '#64748B', isBold: true),
      CertificateElementConfig(key: 'student_name', label: 'Student Name', x: 0.50, y: 0.48, fontSize: 28, colorHex: primaryHex, isBold: true),
      CertificateElementConfig(key: 'program_name', label: 'Program / Club', x: 0.50, y: 0.56, fontSize: 14, colorHex: accentHex, isBold: true),
      CertificateElementConfig(key: 'body_text', label: 'Achievement Body', x: 0.50, y: 0.65, fontSize: 11, colorHex: '#334155', isBold: false),
      CertificateElementConfig(key: 'issue_date', label: 'Issue Date', x: 0.50, y: 0.74, fontSize: 10.5, colorHex: '#475569', isBold: false),
      CertificateElementConfig(key: 'signer_left', label: 'Left Signature', x: 0.24, y: 0.85, fontSize: 11, colorHex: primaryHex, isBold: true),
      CertificateElementConfig(key: 'signer_right', label: 'Right Signature', x: 0.76, y: 0.85, fontSize: 11, colorHex: primaryHex, isBold: true),
      CertificateElementConfig(key: 'qr_verify', label: 'QR Verification', x: 0.50, y: 0.85, fontSize: 64, colorHex: '#0F172A', isBold: false),
    ];
  }

  factory CoCurriculumCertificateTemplateModel.fromPreset({
    required String coCurriculumId,
    required String presetKey,
    String? signerLeftName,
    String? signerRightName,
  }) {
    String name = 'International Royal Gold';
    String border = 'double_gold';
    String bg = '#FFFDF8';
    String primary = '#1B365D';
    String accent = '#C89B3C';

    switch (presetKey) {
      case 'modern_navy':
        name = 'Modern Executive Navy';
        border = 'modern_accent';
        bg = '#FFFFFF';
        primary = '#0F172A';
        accent = '#3B82F6';
        break;
      case 'emerald_crest':
        name = 'Academic Emerald Crest';
        border = 'classic_frame';
        bg = '#F7FCF9';
        primary = '#064E3B';
        accent = '#10B981';
        break;
      case 'classic_ivory':
        name = 'Classic Ivory Minimal';
        border = 'minimal_clean';
        bg = '#FAF8F5';
        primary = '#27272A';
        accent = '#A16207';
        break;
      default:
        presetKey = 'royal_gold';
    }

    return CoCurriculumCertificateTemplateModel(
      id: 'tpl_$coCurriculumId',
      coCurriculumId: coCurriculumId,
      templateName: name,
      presetKey: presetKey,
      borderStyle: border,
      bgColorHex: bg,
      primaryColorHex: primary,
      accentColorHex: accent,
      signerLeftName: signerLeftName?.isNotEmpty == true ? signerLeftName! : 'Kepala Sekolah',
      signerRightName: signerRightName?.isNotEmpty == true ? signerRightName! : 'Guru Pembimbing',
      elements: defaultElements(primaryHex: primary, accentHex: accent),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  factory CoCurriculumCertificateTemplateModel.fromMap(Map<String, dynamic> data, {String fallbackId = ''}) {
    final primary = (data['primary_color_hex'] ?? '#1B365D').toString();
    final accent = (data['accent_color_hex'] ?? '#C89B3C').toString();
    final rawEls = data['elements'];
    final List<CertificateElementConfig> parsedEls = rawEls is List && rawEls.isNotEmpty ? rawEls.whereType<Map>().map((e) => CertificateElementConfig.fromMap(Map<String, dynamic>.from(e))).toList() : defaultElements(primaryHex: primary, accentHex: accent);

    return CoCurriculumCertificateTemplateModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : fallbackId,
      coCurriculumId: (data['co_curriculum_id'] ?? '').toString(),
      templateName: (data['template_name'] ?? 'International Royal Gold').toString(),
      presetKey: (data['preset_key'] ?? 'royal_gold').toString(),
      borderStyle: (data['border_style'] ?? 'double_gold').toString(),
      bgColorHex: (data['bg_color_hex'] ?? '#FFFDF8').toString(),
      primaryColorHex: primary,
      accentColorHex: accent,
      headerTitle: (data['header_title'] ?? 'CERTIFICATE OF COMPLETION').toString(),
      subtitleText: (data['subtitle_text'] ?? 'THIS CERTIFICATE IS PROUDLY PRESENTED TO').toString(),
      bodyTemplate: (data['body_template'] ?? 'For successfully completing the {program_name} ({category}) program with {attendance_rate}% attendance ({completed_steps}/{total_steps} modules) and achieving {predicate}.').toString(),
      signerLeftName: (data['signer_left_name'] ?? 'Kepala Sekolah').toString(),
      signerLeftTitle: (data['signer_left_title'] ?? 'Principal / Head of School').toString(),
      signerRightName: (data['signer_right_name'] ?? 'Guru Pembimbing').toString(),
      signerRightTitle: (data['signer_right_title'] ?? 'Program Mentor / Advisor').toString(),
      showSchoolLogo: data['show_school_logo'] != false,
      showQrVerification: data['show_qr_verification'] != false,
      showIntegrityHash: data['show_integrity_hash'] != false,
      elements: parsedEls,
      updatedAtMs: (data['updated_at_ms'] as num?)?.toInt() ?? 0,
    );
  }

  factory CoCurriculumCertificateTemplateModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return CoCurriculumCertificateTemplateModel.fromMap(data, fallbackId: doc.id);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'co_curriculum_id': coCurriculumId,
      'template_name': templateName,
      'preset_key': presetKey,
      'border_style': borderStyle,
      'bg_color_hex': bgColorHex,
      'primary_color_hex': primaryColorHex,
      'accent_color_hex': accentColorHex,
      'header_title': headerTitle,
      'subtitle_text': subtitleText,
      'body_template': bodyTemplate,
      'signer_left_name': signerLeftName,
      'signer_left_title': signerLeftTitle,
      'signer_right_name': signerRightName,
      'signer_right_title': signerRightTitle,
      'show_school_logo': showSchoolLogo,
      'show_qr_verification': showQrVerification,
      'show_integrity_hash': showIntegrityHash,
      'elements': elements.map((e) => e.toMap()).toList(),
      'updated_at_ms': updatedAtMs,
    };
  }

  CertificateElementConfig elementByKey(String key) {
    return elements.firstWhere(
      (e) => e.key == key,
      orElse: () => defaultElements(primaryHex: primaryColorHex, accentHex: accentColorHex).firstWhere(
        (d) => d.key == key,
        orElse: () => CertificateElementConfig(key: key, label: key, x: 0.5, y: 0.5, fontSize: 12, colorHex: primaryColorHex),
      ),
    );
  }

  CoCurriculumCertificateTemplateModel copyWith({
    String? templateName,
    String? presetKey,
    String? borderStyle,
    String? bgColorHex,
    String? primaryColorHex,
    String? accentColorHex,
    String? headerTitle,
    String? subtitleText,
    String? bodyTemplate,
    String? signerLeftName,
    String? signerLeftTitle,
    String? signerRightName,
    String? signerRightTitle,
    bool? showSchoolLogo,
    bool? showQrVerification,
    bool? showIntegrityHash,
    List<CertificateElementConfig>? elements,
    int? updatedAtMs,
  }) {
    return CoCurriculumCertificateTemplateModel(
      id: id,
      coCurriculumId: coCurriculumId,
      templateName: templateName ?? this.templateName,
      presetKey: presetKey ?? this.presetKey,
      borderStyle: borderStyle ?? this.borderStyle,
      bgColorHex: bgColorHex ?? this.bgColorHex,
      primaryColorHex: primaryColorHex ?? this.primaryColorHex,
      accentColorHex: accentColorHex ?? this.accentColorHex,
      headerTitle: headerTitle ?? this.headerTitle,
      subtitleText: subtitleText ?? this.subtitleText,
      bodyTemplate: bodyTemplate ?? this.bodyTemplate,
      signerLeftName: signerLeftName ?? this.signerLeftName,
      signerLeftTitle: signerLeftTitle ?? this.signerLeftTitle,
      signerRightName: signerRightName ?? this.signerRightName,
      signerRightTitle: signerRightTitle ?? this.signerRightTitle,
      showSchoolLogo: showSchoolLogo ?? this.showSchoolLogo,
      showQrVerification: showQrVerification ?? this.showQrVerification,
      showIntegrityHash: showIntegrityHash ?? this.showIntegrityHash,
      elements: elements ?? this.elements,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}

/// ============================================================================
/// 5. SERTIFIKAT TERPERCAYA (IMMUTABLE ISSUED CERTIFICATE + QR VERIFICATION)
///    Disimpan permanen saat pembimbing generate -> bisa diunduh siswa kapan saja!
/// ============================================================================
class CoCurriculumCertificateModel {
  final String id;
  final String certificateNumber; // mis. CERT-CC-2026-0001
  final String verificationCode; // mis. VER-A9C4E12B
  final String integrityHash; // Digest 16-hex anti-pemalsuan
  final String coCurriculumId;
  final String coCurriculumName;
  final String coCurriculumCategory;
  final String schoolName;
  final String schoolLogoUrl;

  final String studentId;
  final String studentName;
  final String studentClass;
  final String studentIdNumber;

  final int attendanceRatePct;
  final int completedStepsCount;
  final int totalStepsCount;
  final String predicate; // 'With Distinction' | 'Excellent' | 'Good' | 'Completed'

  /// Tanggal tertera di sertifikat (bisa custom dipilih pembimbing atau otomatis saat generate)
  final int issueDateMs;

  /// Waktu sistem aktual saat sertifikat diterbitkan
  final int issuedAtMs;
  final String issuedById;
  final String issuedByName;

  /// 'valid' | 'revoked'
  final String status;
  final String revokedReason;
  final int revokedAtMs;

  /// Snapshot immutable template saat diterbitkan agar PDF unduhan siswa selalu identik & terpercaya
  final Map<String, dynamic> templateSnapshot;

  const CoCurriculumCertificateModel({
    required this.id,
    required this.certificateNumber,
    required this.verificationCode,
    required this.integrityHash,
    required this.coCurriculumId,
    required this.coCurriculumName,
    this.coCurriculumCategory = '',
    this.schoolName = '',
    this.schoolLogoUrl = '',
    required this.studentId,
    required this.studentName,
    this.studentClass = '',
    this.studentIdNumber = '',
    this.attendanceRatePct = 100,
    this.completedStepsCount = 0,
    this.totalStepsCount = 0,
    this.predicate = 'Completed',
    required this.issueDateMs,
    required this.issuedAtMs,
    this.issuedById = '',
    this.issuedByName = '',
    this.status = 'valid',
    this.revokedReason = '',
    this.revokedAtMs = 0,
    this.templateSnapshot = const {},
  });

  bool get isValid => status == 'valid';
  String get qrPayload => 'SKULHUB-CERT|$certificateNumber|$verificationCode|$integrityHash';

  CoCurriculumCertificateTemplateModel get resolvedTemplate => CoCurriculumCertificateTemplateModel.fromMap(templateSnapshot, fallbackId: 'tpl_$coCurriculumId');

  factory CoCurriculumCertificateModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final rawTpl = data['template_snapshot'];
    return CoCurriculumCertificateModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : doc.id,
      certificateNumber: (data['certificate_number'] ?? '').toString(),
      verificationCode: (data['verification_code'] ?? '').toString(),
      integrityHash: (data['integrity_hash'] ?? '').toString(),
      coCurriculumId: (data['co_curriculum_id'] ?? '').toString(),
      coCurriculumName: (data['co_curriculum_name'] ?? '').toString(),
      coCurriculumCategory: (data['co_curriculum_category'] ?? '').toString(),
      schoolName: (data['school_name'] ?? '').toString(),
      schoolLogoUrl: (data['school_logo_url'] ?? '').toString(),
      studentId: (data['student_id'] ?? '').toString(),
      studentName: (data['student_name'] ?? '').toString(),
      studentClass: (data['student_class'] ?? '').toString(),
      studentIdNumber: (data['student_id_number'] ?? '').toString(),
      attendanceRatePct: (data['attendance_rate_pct'] as num?)?.toInt() ?? 0,
      completedStepsCount: (data['completed_steps_count'] as num?)?.toInt() ?? 0,
      totalStepsCount: (data['total_steps_count'] as num?)?.toInt() ?? 0,
      predicate: (data['predicate'] ?? 'Completed').toString(),
      issueDateMs: (data['issue_date_ms'] as num?)?.toInt() ?? 0,
      issuedAtMs: (data['issued_at_ms'] as num?)?.toInt() ?? 0,
      issuedById: (data['issued_by_id'] ?? '').toString(),
      issuedByName: (data['issued_by_name'] ?? '').toString(),
      status: (data['status'] ?? 'valid').toString(),
      revokedReason: (data['revoked_reason'] ?? '').toString(),
      revokedAtMs: (data['revoked_at_ms'] as num?)?.toInt() ?? 0,
      templateSnapshot: rawTpl is Map ? Map<String, dynamic>.from(rawTpl) : const {},
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'certificate_number': certificateNumber,
      'verification_code': verificationCode,
      'integrity_hash': integrityHash,
      'co_curriculum_id': coCurriculumId,
      'co_curriculum_name': coCurriculumName,
      'co_curriculum_category': coCurriculumCategory,
      'school_name': schoolName,
      if (schoolLogoUrl.isNotEmpty) 'school_logo_url': schoolLogoUrl,
      'student_id': studentId,
      'student_name': studentName,
      'student_class': studentClass,
      'student_id_number': studentIdNumber,
      'attendance_rate_pct': attendanceRatePct,
      'completed_steps_count': completedStepsCount,
      'total_steps_count': totalStepsCount,
      'predicate': predicate,
      'issue_date_ms': issueDateMs,
      'issued_at_ms': issuedAtMs,
      'issued_by_id': issuedById,
      'issued_by_name': issuedByName,
      'status': status,
      'revoked_reason': revokedReason,
      'revoked_at_ms': revokedAtMs,
      'template_snapshot': templateSnapshot,
    };
  }

  CoCurriculumCertificateModel copyWith({
    String? status,
    String? revokedReason,
    int? revokedAtMs,
  }) {
    return CoCurriculumCertificateModel(
      id: id,
      certificateNumber: certificateNumber,
      verificationCode: verificationCode,
      integrityHash: integrityHash,
      coCurriculumId: coCurriculumId,
      coCurriculumName: coCurriculumName,
      coCurriculumCategory: coCurriculumCategory,
      schoolName: schoolName,
      schoolLogoUrl: schoolLogoUrl,
      studentId: studentId,
      studentName: studentName,
      studentClass: studentClass,
      studentIdNumber: studentIdNumber,
      attendanceRatePct: attendanceRatePct,
      completedStepsCount: completedStepsCount,
      totalStepsCount: totalStepsCount,
      predicate: predicate,
      issueDateMs: issueDateMs,
      issuedAtMs: issuedAtMs,
      issuedById: issuedById,
      issuedByName: issuedByName,
      status: status ?? this.status,
      revokedReason: revokedReason ?? this.revokedReason,
      revokedAtMs: revokedAtMs ?? this.revokedAtMs,
      templateSnapshot: templateSnapshot,
    );
  }
}
