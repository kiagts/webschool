import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

/// Enum Arah Poin Siswa:
/// - [positive]: Poin Positif / Penghargaan / Reward (`+`)
/// - [negative]: Poin Negatif / Pelanggaran / Punishment (`-`)
enum StudentPointDirection {
  positive('positive'),
  negative('negative');

  final String value;
  const StudentPointDirection(this.value);

  static StudentPointDirection fromString(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    if (clean == 'positive' || clean == 'reward' || clean == 'plus' || clean == '+') {
      return StudentPointDirection.positive;
    }
    return StudentPointDirection.negative;
  }

  String get label => this == StudentPointDirection.positive ? AppHelper.translate('positive_point_label') : AppHelper.translate('negative_point_label');
}

/// Enum Tipe / Modul Sumber Poin Siswa yang Dinamis & Fleksibel:
/// [attendance] hanya salah satu tipe di dalam enum ini, berdampingan dengan
/// [achievement], [sanction], [academic], [extracurricular], [competition], dan [custom].
enum StudentPointType {
  attendance('attendance'),
  achievement('achievement'),
  sanction('sanction'),
  academic('academic'),
  extracurricular('extracurricular'),
  competition('competition'),
  custom('custom');

  final String value;
  const StudentPointType(this.value);

  static StudentPointType fromString(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    switch (clean) {
      case 'attendance':
      case 'daily':
      case 'streak_daily':
      case 'streak_custom':
      case 'prayer':
      case 'routine':
      case 'event':
        return StudentPointType.attendance;
      case 'achievement':
      case 'reward':
        return StudentPointType.achievement;
      case 'sanction':
      case 'violation':
      case 'punishment':
        return StudentPointType.sanction;
      case 'academic':
        return StudentPointType.academic;
      case 'extracurricular':
        return StudentPointType.extracurricular;
      case 'competition':
        return StudentPointType.competition;
      case 'custom':
        return StudentPointType.custom;
      default:
        return StudentPointType.attendance;
    }
  }

  String get label {
    switch (this) {
      case StudentPointType.attendance:
        return AppHelper.translate('point_type_attendance');
      case StudentPointType.achievement:
        return AppHelper.translate('point_type_achievement');
      case StudentPointType.sanction:
        return AppHelper.translate('point_type_sanction');
      case StudentPointType.academic:
        return AppHelper.translate('point_type_academic');
      case StudentPointType.extracurricular:
        return AppHelper.translate('point_type_extracurricular');
      case StudentPointType.competition:
        return AppHelper.translate('point_type_competition');
      case StudentPointType.custom:
        return AppHelper.translate('point_type_custom');
    }
  }
}

/// Enum Sub-Tipe Kejadian Poin Siswa (`StudentPointSubType`) untuk klasifikasi detail
/// tanpa mencemari struktur utama `StudentPointModel` dengan field khusus satu modul.
enum StudentPointSubType {
  // --- Sub-Tipe terkait StudentPointType.attendance ---
  dailyAbsent('daily_absent'),
  dailySkippedSlot('daily_skipped_slot'),
  dailyLate('daily_late'),
  dailyEarlyLeave('daily_early_leave'),
  dailyOnTimeReward('daily_on_time_reward'),
  dailyStreakReward('daily_streak_reward'),
  activitySkipped('activity_skipped'),
  activityAbsentFromSchool('activity_absent_from_school'),
  activityLate('activity_late'),
  activityEarlyLeave('activity_early_leave'),
  activityOnTimeReward('activity_on_time_reward'),
  activityStreakReward('activity_streak_reward'),

  // --- Sub-Tipe terkait Prestasi, Sanksi, Akademik, Lomba & Umum ---
  manualAchievement('manual_achievement'),
  manualSanction('manual_sanction'),
  competitionWinner('competition_winner'),
  academicExcellence('academic_excellence'),
  extracurricularActive('extracurricular_active'),
  other('other');

  final String value;
  const StudentPointSubType(this.value);

  static StudentPointSubType fromString(
    String? raw, {
    String? legacySourceType,
  }) {
    final clean = (raw ?? '').trim().toLowerCase();
    final src = (legacySourceType ?? '').trim().toLowerCase();

    switch (clean) {
      case 'daily_absent':
        return StudentPointSubType.dailyAbsent;
      case 'daily_skipped_slot':
      case 'absent_slot':
        return StudentPointSubType.dailySkippedSlot;
      case 'daily_late':
        return StudentPointSubType.dailyLate;
      case 'daily_early_leave':
        return StudentPointSubType.dailyEarlyLeave;
      case 'daily_on_time_reward':
        return StudentPointSubType.dailyOnTimeReward;
      case 'daily_streak_reward':
        return StudentPointSubType.dailyStreakReward;
      case 'activity_skipped':
      case 'skipping_activity':
        return StudentPointSubType.activitySkipped;
      case 'activity_absent_from_school':
        return StudentPointSubType.activityAbsentFromSchool;
      case 'absent_from_school':
        return src == 'custom' ? StudentPointSubType.activityAbsentFromSchool : StudentPointSubType.dailyAbsent;
      case 'activity_late':
        return StudentPointSubType.activityLate;
      case 'activity_early_leave':
        return StudentPointSubType.activityEarlyLeave;
      case 'late':
      case 'late_and_early':
        return src == 'custom' ? StudentPointSubType.activityLate : StudentPointSubType.dailyLate;
      case 'early':
        return src == 'custom' ? StudentPointSubType.activityEarlyLeave : StudentPointSubType.dailyEarlyLeave;
      case 'activity_on_time_reward':
        return StudentPointSubType.activityOnTimeReward;
      case 'reward_on_time':
        return src == 'custom' ? StudentPointSubType.activityOnTimeReward : StudentPointSubType.dailyOnTimeReward;
      case 'activity_streak_reward':
        return StudentPointSubType.activityStreakReward;
      case 'streak_reward':
        return src == 'streak_custom' || src == 'custom' ? StudentPointSubType.activityStreakReward : StudentPointSubType.dailyStreakReward;
      case 'manual_achievement':
        return StudentPointSubType.manualAchievement;
      case 'manual_sanction':
        return StudentPointSubType.manualSanction;
      case 'competition_winner':
        return StudentPointSubType.competitionWinner;
      case 'academic_excellence':
        return StudentPointSubType.academicExcellence;
      case 'extracurricular_active':
        return StudentPointSubType.extracurricularActive;
      default:
        return StudentPointSubType.other;
    }
  }

  StudentPointDirection get defaultDirection {
    switch (this) {
      case StudentPointSubType.dailyOnTimeReward:
      case StudentPointSubType.dailyStreakReward:
      case StudentPointSubType.activityOnTimeReward:
      case StudentPointSubType.activityStreakReward:
      case StudentPointSubType.manualAchievement:
      case StudentPointSubType.competitionWinner:
      case StudentPointSubType.academicExcellence:
      case StudentPointSubType.extracurricularActive:
        return StudentPointDirection.positive;
      default:
        return StudentPointDirection.negative;
    }
  }

  String get label {
    switch (this) {
      case StudentPointSubType.dailyAbsent:
        return AppHelper.translate('absent_from_school_badge');
      case StudentPointSubType.dailySkippedSlot:
        return AppHelper.translate('skipped_subject_slots_badge');
      case StudentPointSubType.dailyLate:
      case StudentPointSubType.activityLate:
        return AppHelper.translate('late');
      case StudentPointSubType.dailyEarlyLeave:
      case StudentPointSubType.activityEarlyLeave:
        return AppHelper.translate('early');
      case StudentPointSubType.dailyOnTimeReward:
      case StudentPointSubType.activityOnTimeReward:
        return AppHelper.translate('on_time_reward_badge');
      case StudentPointSubType.dailyStreakReward:
      case StudentPointSubType.activityStreakReward:
        return AppHelper.translate('streak_reward_badge');
      case StudentPointSubType.activitySkipped:
        return AppHelper.translate('skipping_activity_badge');
      case StudentPointSubType.activityAbsentFromSchool:
        return AppHelper.translate('absent_from_school_badge');
      case StudentPointSubType.manualAchievement:
      case StudentPointSubType.competitionWinner:
      case StudentPointSubType.academicExcellence:
      case StudentPointSubType.extracurricularActive:
        return AppHelper.translate('achievement_reward_badge');
      case StudentPointSubType.manualSanction:
        return AppHelper.translate('discipline_sanction_badge');
      case StudentPointSubType.other:
        return AppHelper.translate('other_reason_label');
    }
  }
}

/// Model Pencatatan Pemberian Poin Siswa (`StudentPointModel`) yang Bersifat General & Dinamis.
/// Disimpan di koleksi: `school/{schoolId}/student_points/{docId}`
///
/// Mendukung penuh pelacakan **Rentang Tanggal Streak (`streakStartDate` s/d `streakEndDate`)**
/// serta **Tanggal Terakhir Siswa Di-Streak (`previousStreakEndDate` / `effectiveStreakEndDate`)**
/// sehingga evaluasi streak berikutnya pasti dimulai setelah tanggal terakhir siswa di-streak
/// (misal: jika sudah di-streak 05–11 Nov, maka streak berikutnya dihitung mulai 12 Nov, tidak pernah tumpang tindih ke 09–15 Nov).
class StudentPointModel {
  final String id;
  final String studentId;
  final String studentName;
  final String? nisn;
  final String classroomId;
  final String className;

  /// Arah pemberian poin: [StudentPointDirection.positive] (`+`) atau [StudentPointDirection.negative] (`-`)
  final StudentPointDirection direction;

  /// Tipe / kategori utama pemberian poin (misal: `attendance`, `achievement`, `sanction`, `academic`, `competition`, dll.)
  final StudentPointType type;

  /// Sub-tipe detail pemberian poin (misal: `activitySkipped`, `dailySkippedSlot`, `dailyStreakReward`, `manualAchievement`, `manualSanction`, dll.)
  final StudentPointSubType subType;

  /// ID referensi opsional dari modul asal (misal `'daily'`, `sessionId` kegiatan, `competitionId`, dll.)
  final String? referenceId;

  /// Judul pemberian poin (misal: `'Sholat Dzuhur'`, `'Absensi Harian'`, `'Juara 1 Olimpiade'`, `'Atribut Tidak Lengkap'`)
  final String title;

  /// Alasan / deskripsi detail pemberian poin
  final String reason;

  /// Besaran poin absolut (selalu `>= 0.0`, tanda `+` / `-` mengikuti [direction])
  final double points;

  /// Tanggal pencatatan poin
  final Timestamp date;

  /// Kunci tanggal format `'dd-MM-yyyy'` atau kunci periode evaluasi (`'yyyyMMdd_yyyyMMdd'`)
  final String dateKey;

  // --- FIELD PELACAKAN RENTANG & RIWAYAT TERAKHIR STREAK (UNTUK ANTI TUMPANG-TINDIH) ---
  /// Tanggal mulai rentang streak yang berhasil dicapai (contoh: `05 Nov 2026`)
  final Timestamp? streakStartDate;

  /// Tanggal berakhir rentang streak yang berhasil dicapai (contoh: `11 Nov 2026`).
  /// Menjadi batas cutoff (`lastStreakEndDate`) sehingga perhitungan streak berikutnya wajib dimulai setelah tanggal ini.
  final Timestamp? streakEndDate;

  /// Tanggal berakhir streak periode sebelumnya (sebelum streak ini diraih), bila ada.
  final Timestamp? previousStreakEndDate;

  /// Jumlah hari/sesi hadir murni berturut-turut yang dicapai pada streak ini (contoh: `7`)
  final int? streakPresentCount;

  /// Target hari/sesi berturut-turut sesuai setting yang berlaku saat evaluasi (contoh: `7` atau `20`)
  final int? streakTargetCount;

  /// Jumlah hari/sesi izin/sakit/haid/dispensasi yang membekukan (Freeze) streak selama rentang ini
  final int? streakFrozenCount;

  /// Keterangan sumber setting poin streak yang menjadi acuan (misal: `'Pengaturan Kehadiran Harian Sekolah'`, `'Override Kelas'`, atau `'Pengaturan Kegiatan'`)
  final String? settingOrigin;

  /// Map opsional untuk menyimpan konteks tambahan dari modul asal secara fleksibel
  /// (misal: `{'absent_slots_count': 2, 'daily_presence_state': 'present_in_school'}`)
  final Map<String, dynamic>? metadata;

  final String? recordedById;
  final String? recordedByName;
  final Timestamp? createdAt;
  final Timestamp updatedAt;

  StudentPointModel({
    required this.id,
    required this.studentId,
    required this.studentName,
    this.nisn,
    required this.classroomId,
    required this.className,
    required this.direction,
    required this.type,
    this.subType = StudentPointSubType.other,
    this.referenceId,
    required this.title,
    required this.reason,
    required this.points,
    required this.date,
    required this.dateKey,
    this.streakStartDate,
    this.streakEndDate,
    this.previousStreakEndDate,
    this.streakPresentCount,
    this.streakTargetCount,
    this.streakFrozenCount,
    this.settingOrigin,
    this.metadata,
    this.recordedById,
    this.recordedByName,
    this.createdAt,
    Timestamp? updatedAt,
  }) : updatedAt = updatedAt ?? Timestamp.now();

  // --- Pembuat ID Dokumen Deterministik (Idempoten / Anti Duplikat) ---
  static String buildDailyDocId(String dateKey, String studentId) => 'daily_${dateKey}_$studentId';

  static String buildCustomDocId(
    String sessionId,
    String dateKey,
    String studentId,
  ) => 'custom_${sessionId}_${dateKey}_$studentId';

  static String buildDailyStreakDocId(String periodKey, String studentId) => 'streak_daily_${periodKey}_$studentId';

  static String buildCustomStreakDocId(
    String sessionId,
    String periodKey,
    String studentId,
  ) => 'streak_custom_${sessionId}_${periodKey}_$studentId';

  // --- Helper Getters ---
  bool get isPositive => direction == StudentPointDirection.positive;
  bool get isNegative => direction == StudentPointDirection.negative;

  double get signedPoints => isPositive ? points : -points;

  String get formattedSignedPoints => '${isPositive ? "+" : "-"}${points.toStringAsFixed(1)}';

  String get typeLabel => type.label;
  String get subTypeLabel => subType.label;
  String get formattedDate => DateFormat('dd MMM yyyy').format(date.toDate());

  bool get isAttendanceType => type == StudentPointType.attendance;
  bool get isAchievementType => type == StudentPointType.achievement;
  bool get isSanctionType => type == StudentPointType.sanction;

  bool get isDailyAttendance =>
      type == StudentPointType.attendance &&
      (subType == StudentPointSubType.dailyAbsent ||
          subType == StudentPointSubType.dailySkippedSlot ||
          subType == StudentPointSubType.dailyLate ||
          subType == StudentPointSubType.dailyEarlyLeave ||
          subType == StudentPointSubType.dailyOnTimeReward ||
          subType == StudentPointSubType.dailyStreakReward ||
          referenceId == 'daily' ||
          referenceId == 'daily_attendance');

  bool get isCustomActivityAttendance => type == StudentPointType.attendance && !isDailyAttendance;

  bool get isSkippingActivity => subType == StudentPointSubType.activitySkipped;

  bool get isAbsentFromSchool => subType == StudentPointSubType.dailyAbsent || subType == StudentPointSubType.activityAbsentFromSchool;

  bool get isSkippedSlot => subType == StudentPointSubType.dailySkippedSlot;

  bool get isStreakReward => subType == StudentPointSubType.dailyStreakReward || subType == StudentPointSubType.activityStreakReward;

  bool get isLateOrEarly => subType == StudentPointSubType.dailyLate || subType == StudentPointSubType.dailyEarlyLeave || subType == StudentPointSubType.activityLate || subType == StudentPointSubType.activityEarlyLeave;

  /// Membaca jumlah jam pelajaran (slot) alpa dari `metadata` jika ada
  int get metadataAbsentSlotsCount {
    final val = metadata?['absent_slots_count'];
    if (val is int) return val;
    if (val is num) return val.toInt();
    return 0;
  }

  /// Mendapatkan ID sumber streak secara konsisten (`'daily'` untuk harian atau `sessionId` untuk kegiatan)
  String get normalizedStreakSourceId {
    if (subType == StudentPointSubType.dailyStreakReward || referenceId == 'daily' || referenceId == 'daily_attendance') {
      return 'daily';
    }
    final ref = (referenceId ?? metadata?['source_id']?.toString() ?? metadata?['session_id']?.toString() ?? '').trim();
    return ref.isNotEmpty ? ref : 'custom';
  }

  static DateTime? _parseFlexibleDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) {
      final d = raw.toDate();
      return DateTime(d.year, d.month, d.day);
    }
    if (raw is DateTime) {
      return DateTime(raw.year, raw.month, raw.day);
    }
    final s = raw.toString().trim();
    if (s.isEmpty) return null;
    final iso = DateTime.tryParse(s);
    if (iso != null) return DateTime(iso.year, iso.month, iso.day);
    if (s.length == 8 && int.tryParse(s) != null) {
      final y = int.parse(s.substring(0, 4));
      final m = int.parse(s.substring(4, 6));
      final d = int.parse(s.substring(6, 8));
      return DateTime(y, m, d);
    }
    return null;
  }

  /// Tanggal mulai rentang streak (`effectiveStreakStartDate`), mendukung pembacaan dari field
  /// `streakStartDate`, `metadata['streak_start_date']`, maupun format `dateKey` (`yyyyMMdd_yyyyMMdd`).
  DateTime? get effectiveStreakStartDate {
    if (!isStreakReward) return null;
    if (streakStartDate != null) {
      final d = streakStartDate!.toDate();
      return DateTime(d.year, d.month, d.day);
    }
    final fromMeta = _parseFlexibleDate(metadata?['streak_start_date']);
    if (fromMeta != null) return fromMeta;

    final periodRaw = (metadata?['period_key']?.toString() ?? dateKey).trim();
    if (periodRaw.contains('_')) {
      final parts = periodRaw.split('_');
      if (parts.isNotEmpty) {
        final parsed = _parseFlexibleDate(parts.first);
        if (parsed != null) return parsed;
      }
    }
    final d = date.toDate();
    return DateTime(d.year, d.month, d.day);
  }

  /// Tanggal akhir rentang streak (`effectiveStreakEndDate` / batas tanggal terakhir siswa di-streak).
  /// Digunakan sebagai cutoff: jika siswa sudah di-streak sampai `11 Nov`, maka seluruh tanggal `<= 11 Nov`
  /// terkunci dan perhitungan streak baru wajib dimulai dari `12 Nov`.
  DateTime? get effectiveStreakEndDate {
    if (!isStreakReward) return null;
    if (streakEndDate != null) {
      final d = streakEndDate!.toDate();
      return DateTime(d.year, d.month, d.day);
    }
    final fromMeta = _parseFlexibleDate(metadata?['streak_end_date']);
    if (fromMeta != null) return fromMeta;

    final periodRaw = (metadata?['period_key']?.toString() ?? dateKey).trim();
    if (periodRaw.contains('_')) {
      final parts = periodRaw.split('_');
      if (parts.length >= 2) {
        final parsed = _parseFlexibleDate(parts[1]);
        if (parsed != null) return parsed;
      }
    }
    final d = date.toDate();
    return DateTime(d.year, d.month, d.day);
  }

  DateTime? get effectivePreviousStreakEndDate {
    if (previousStreakEndDate != null) {
      final d = previousStreakEndDate!.toDate();
      return DateTime(d.year, d.month, d.day);
    }
    return _parseFlexibleDate(metadata?['previous_streak_end_date']);
  }

  /// Label rentang tanggal streak (misal: `'05 Nov 2026 - 11 Nov 2026'`)
  String? get formattedStreakWindow {
    final s = effectiveStreakStartDate;
    final e = effectiveStreakEndDate;
    if (s == null || e == null) return null;
    final fmt = DateFormat('dd MMM yyyy');
    final sStr = fmt.format(s);
    final eStr = fmt.format(e);
    return sStr == eStr ? sStr : '$sStr - $eStr';
  }

  /// Mengecek apakah tanggal `checkDate` sudah terkunci oleh catatan streak ini (`checkDate <= effectiveStreakEndDate`).
  bool locksDateForNextStreak(DateTime checkDate) {
    if (!isStreakReward) return false;
    final endCutoff = effectiveStreakEndDate;
    if (endCutoff == null) return false;
    final c = DateTime(checkDate.year, checkDate.month, checkDate.day);
    return !c.isAfter(endCutoff);
  }

  factory StudentPointModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    double parsePts(dynamic v) {
      if (v is num) return v.toDouble().abs();
      if (v != null) return (double.tryParse(v.toString()) ?? 0.0).abs();
      return 0.0;
    }

    int? parseOptInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v != null) return int.tryParse(v.toString());
      return null;
    }

    Timestamp? parseOptTimestamp(dynamic v) {
      if (v is Timestamp) return v;
      final d = _parseFlexibleDate(v);
      return d != null ? Timestamp.fromDate(d) : null;
    }

    final rawType = (data['type'] ?? data['category'] ?? data['source_type'])?.toString();
    final rawSubType = (data['sub_type'] ?? data['behavior_type'])?.toString();
    final parsedSubType = StudentPointSubType.fromString(
      rawSubType,
      legacySourceType: data['source_type']?.toString(),
    );
    final parsedType = StudentPointType.fromString(rawType);
    final rawDir = (data['direction'] ?? data['point_direction'])?.toString();
    final parsedDir = rawDir != null && rawDir.trim().isNotEmpty ? StudentPointDirection.fromString(rawDir) : parsedSubType.defaultDirection;

    Map<String, dynamic>? parsedMeta;
    if (data['metadata'] is Map) {
      parsedMeta = Map<String, dynamic>.from(data['metadata'] as Map);
    } else if (data['absent_slots_count'] != null || data['daily_presence_state'] != null) {
      parsedMeta = {
        if (data['absent_slots_count'] != null) 'absent_slots_count': data['absent_slots_count'],
        if (data['total_slots_count'] != null) 'total_slots_count': data['total_slots_count'],
        if (data['daily_presence_state'] != null) 'daily_presence_state': data['daily_presence_state'],
      };
    }

    final Timestamp? parsedStreakStart = parseOptTimestamp(
      data['streak_start_date'] ?? parsedMeta?['streak_start_date'],
    );
    final Timestamp? parsedStreakEnd = parseOptTimestamp(
      data['streak_end_date'] ?? parsedMeta?['streak_end_date'],
    );
    final Timestamp? parsedPrevStreakEnd = parseOptTimestamp(
      data['previous_streak_end_date'] ?? parsedMeta?['previous_streak_end_date'],
    );
    final int? parsedStreakPresent = parseOptInt(
      data['streak_present_count'] ?? parsedMeta?['present_streak_count'],
    );
    final int? parsedStreakTarget = parseOptInt(
      data['streak_target_count'] ?? parsedMeta?['target_count'],
    );
    final int? parsedStreakFrozen = parseOptInt(
      data['streak_frozen_count'] ?? parsedMeta?['frozen_excused_count'],
    );
    final String? parsedSettingOrigin = (data['setting_origin'] ?? parsedMeta?['setting_origin'])?.toString();

    return StudentPointModel(
      id: doc.id,
      studentId: data['student_id']?.toString() ?? '',
      studentName: data['student_name']?.toString() ?? 'Unknown',
      nisn: data['nisn']?.toString(),
      classroomId: data['classroom_id']?.toString() ?? '',
      className: data['class_name']?.toString() ?? '-',
      direction: parsedDir,
      type: parsedType,
      subType: parsedSubType,
      referenceId: (data['reference_id'] ?? data['session_id'])?.toString(),
      title: (data['title'] ?? data['session_title'] ?? parsedType.label).toString(),
      reason: data['reason']?.toString() ?? '',
      points: parsePts(data['points']),
      date: data['date'] is Timestamp ? data['date'] as Timestamp : Timestamp.now(),
      dateKey: data['date_key']?.toString() ?? '',
      streakStartDate: parsedStreakStart,
      streakEndDate: parsedStreakEnd,
      previousStreakEndDate: parsedPrevStreakEnd,
      streakPresentCount: parsedStreakPresent,
      streakTargetCount: parsedStreakTarget,
      streakFrozenCount: parsedStreakFrozen,
      settingOrigin: parsedSettingOrigin,
      metadata: parsedMeta,
      recordedById: data['recorded_by_id']?.toString(),
      recordedByName: data['recorded_by_name']?.toString(),
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : null,
      updatedAt: data['updated_at'] is Timestamp ? data['updated_at'] as Timestamp : Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final map = <String, dynamic>{
      'student_id': studentId,
      'student_name': studentName,
      'nisn': nisn,
      'classroom_id': classroomId,
      'class_name': className,
      'direction': direction.value,
      'type': type.value,
      'sub_type': subType.value,
      'reference_id': referenceId,
      'title': title,
      'reason': reason,
      'points': points,
      'date': date,
      'date_key': dateKey,
      'streak_start_date': streakStartDate,
      'streak_end_date': streakEndDate,
      'previous_streak_end_date': previousStreakEndDate,
      'streak_present_count': streakPresentCount,
      'streak_target_count': streakTargetCount,
      'streak_frozen_count': streakFrozenCount,
      'setting_origin': settingOrigin,
      'metadata': metadata,
      'recorded_by_id': recordedById,
      'recorded_by_name': recordedByName,
      'created_at': createdAt ?? updatedAt,
      'updated_at': updatedAt,
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }

  StudentPointModel copyWith({
    String? id,
    String? studentId,
    String? studentName,
    String? nisn,
    String? classroomId,
    String? className,
    StudentPointDirection? direction,
    StudentPointType? type,
    StudentPointSubType? subType,
    String? referenceId,
    String? title,
    String? reason,
    double? points,
    Timestamp? date,
    String? dateKey,
    Timestamp? streakStartDate,
    Timestamp? streakEndDate,
    Timestamp? previousStreakEndDate,
    int? streakPresentCount,
    int? streakTargetCount,
    int? streakFrozenCount,
    String? settingOrigin,
    Map<String, dynamic>? metadata,
    String? recordedById,
    String? recordedByName,
    Timestamp? createdAt,
    Timestamp? updatedAt,
  }) {
    return StudentPointModel(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      nisn: nisn ?? this.nisn,
      classroomId: classroomId ?? this.classroomId,
      className: className ?? this.className,
      direction: direction ?? this.direction,
      type: type ?? this.type,
      subType: subType ?? this.subType,
      referenceId: referenceId ?? this.referenceId,
      title: title ?? this.title,
      reason: reason ?? this.reason,
      points: points ?? this.points,
      date: date ?? this.date,
      dateKey: dateKey ?? this.dateKey,
      streakStartDate: streakStartDate ?? this.streakStartDate,
      streakEndDate: streakEndDate ?? this.streakEndDate,
      previousStreakEndDate: previousStreakEndDate ?? this.previousStreakEndDate,
      streakPresentCount: streakPresentCount ?? this.streakPresentCount,
      streakTargetCount: streakTargetCount ?? this.streakTargetCount,
      streakFrozenCount: streakFrozenCount ?? this.streakFrozenCount,
      settingOrigin: settingOrigin ?? this.settingOrigin,
      metadata: metadata ?? this.metadata,
      recordedById: recordedById ?? this.recordedById,
      recordedByName: recordedByName ?? this.recordedByName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Ringkasan Akumulasi Poin Positif (`+`) & Poin Negatif (`-`) per Siswa (`StudentPointSummaryItem`).
class StudentPointSummaryItem {
  final String studentId;
  final String studentName;
  final String? nisn;
  final String classroomId;
  final String className;

  /// Total Poin Positif / Reward / Prestasi (`+`)
  final double totalPositivePoints;

  /// Total Poin Negatif / Pelanggaran & Sanksi (`-`)
  final double totalNegativePoints;

  /// Skor bersih / saldo poin sesuai mode perhitungan sekolah
  final double netScore;

  /// Breakdown poin per kategori/modul
  final double dailyPoints;
  final double customPoints;
  final double streakAndAchievementPoints;
  final double manualSanctionPoints;

  /// Jumlah kejadian masuk sekolah tetapi bolos kegiatan/sholat (`activitySkipped`)
  final int skippingActivityCount;

  /// Jumlah hari tidak masuk sekolah penuh tanpa izin (`dailyAbsent` / `activityAbsentFromSchool`)
  final int absentFromSchoolDaysCount;

  /// Total akumulasi jam pelajaran (slot) yang alpa
  final int totalAbsentSlotsCount;

  /// Total kejadian terlambat / pulang cepat
  final int lateOrEarlyCount;

  /// Jumlah penghargaan streak / prestasi yang diraih
  final int rewardCount;

  /// Jumlah khusus reward streak kehadiran yang pernah diraih
  final int streakRewardCount;

  /// Tanggal mulai & berakhir dari streak terakhir yang diraih siswa (`lastStreakStartDate` s/d `lastStreakEndDate`)
  final DateTime? lastStreakStartDate;
  final DateTime? lastStreakEndDate;

  /// Kode status evaluasi (`'exemplary'` | `'discipline_star'` | `'safe'` | `'warning'` | `'sp1'` | `'sp2'` | `'sp3'`)
  final String statusCode;
  final String statusLabel;

  /// Riwayat catatan poin siswa (diurutkan dari terbaru)
  final List<StudentPointModel> records;

  const StudentPointSummaryItem({
    required this.studentId,
    required this.studentName,
    this.nisn,
    required this.classroomId,
    required this.className,
    required this.totalPositivePoints,
    required this.totalNegativePoints,
    required this.netScore,
    required this.dailyPoints,
    required this.customPoints,
    this.streakAndAchievementPoints = 0.0,
    this.manualSanctionPoints = 0.0,
    required this.skippingActivityCount,
    required this.absentFromSchoolDaysCount,
    required this.totalAbsentSlotsCount,
    required this.lateOrEarlyCount,
    this.rewardCount = 0,
    this.streakRewardCount = 0,
    this.lastStreakStartDate,
    this.lastStreakEndDate,
    this.statusCode = 'safe',
    this.statusLabel = 'Aman',
    required this.records,
  });

  String? get formattedLastStreakEndDate {
    if (lastStreakEndDate == null) return null;
    return DateFormat('dd MMM yyyy').format(lastStreakEndDate!);
  }

  String? get formattedLastStreakWindow {
    if (lastStreakStartDate == null || lastStreakEndDate == null) return null;
    final fmt = DateFormat('dd MMM yyyy');
    final s = fmt.format(lastStreakStartDate!);
    final e = fmt.format(lastStreakEndDate!);
    return s == e ? s : '$s - $e';
  }
}
