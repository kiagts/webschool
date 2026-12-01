import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

/// Catatan satu periode izin haid (Menstruation Period Log) untuk riwayat siklus siswi.
class MenstruationPeriodLog {
  final String id;
  final Timestamp startDate;
  final Timestamp endDate;
  final int plannedDays;
  final int actualDays;
  final bool endedEarly;
  final String? sessionId;
  final String? sessionTitle;
  final String? recordedBy;
  final String? notes;
  final Timestamp updatedAt;

  MenstruationPeriodLog({
    required this.id,
    required this.startDate,
    required this.endDate,
    required this.plannedDays,
    required this.actualDays,
    this.endedEarly = false,
    this.sessionId,
    this.sessionTitle,
    this.recordedBy,
    this.notes,
    Timestamp? updatedAt,
  }) : updatedAt = updatedAt ?? Timestamp.now();

  factory MenstruationPeriodLog.fromMap(Map<String, dynamic> map) {
    final Timestamp s = map['start_date'] is Timestamp ? map['start_date'] as Timestamp : Timestamp.now();
    final Timestamp e = map['end_date'] is Timestamp ? map['end_date'] as Timestamp : s;
    final sOnly = DateTime(s.toDate().year, s.toDate().month, s.toDate().day);
    final eOnly = DateTime(e.toDate().year, e.toDate().month, e.toDate().day);
    final int computedDays = (eOnly.difference(sOnly).inDays + 1).clamp(1, 30);

    return MenstruationPeriodLog(
      id: map['id']?.toString() ?? '${sOnly.millisecondsSinceEpoch}',
      startDate: s,
      endDate: e,
      plannedDays: (map['planned_days'] as num?)?.toInt() ?? computedDays,
      actualDays: (map['actual_days'] as num?)?.toInt() ?? computedDays,
      endedEarly: map['ended_early'] == true,
      sessionId: map['session_id']?.toString(),
      sessionTitle: map['session_title']?.toString(),
      recordedBy: map['recorded_by']?.toString(),
      notes: map['notes']?.toString(),
      updatedAt: map['updated_at'] is Timestamp ? map['updated_at'] as Timestamp : Timestamp.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'start_date': startDate,
    'end_date': endDate,
    'planned_days': plannedDays,
    'actual_days': actualDays,
    'ended_early': endedEarly,
    if (sessionId != null) 'session_id': sessionId,
    if (sessionTitle != null) 'session_title': sessionTitle,
    if (recordedBy != null) 'recorded_by': recordedBy,
    if (notes != null) 'notes': notes,
    'updated_at': updatedAt,
  };

  String get formattedRange {
    final s = startDate.toDate();
    final e = endDate.toDate();
    if (s.year == e.year && s.month == e.month && s.day == e.day) {
      return DateFormat('dd MMM yyyy').format(s);
    }
    return '${DateFormat('dd MMM').format(s)} - ${DateFormat('dd MMM yyyy').format(e)}';
  }
}

/// Hasil evaluasi keabsahan / deteksi siklus menstruasi siswi (`MenstruationVerificationResult`).
///
/// Membantu guru piket, pembina ibadah, dan guru BK mendeteksi apakah pengajuan izin haid
/// sesuai pola biologis siswi atau terindikasi terlalu sering / tidak wajar.
class MenstruationVerificationResult {
  /// `'first_record'` | `'active_ongoing'` | `'verified_on_schedule'` |
  /// `'irregular_early_or_late'` | `'suspicious_too_frequent'` | `'duration_exceeds_normal'`
  final String statusCode;

  /// Skor kepercayaan (0 - 100)
  final int trustScore;

  /// Apakah terdapat indikasi anomali yang perlu perhatian petugas (misal jarak < 14 hari)
  final bool isSuspiciousOrWarning;

  /// Hari ke-berapa dalam siklus saat ini (1..averageCycleLength)
  final int currentCycleDay;

  /// Jarak hari sejak hari pertama haid terakhir (`null` jika belum pernah tercatat)
  final int? daysSinceLastPeriodStart;

  /// Total hari izin haid dalam 30 hari terakhir
  final int totalMenstruationDaysLast30Days;

  /// Rekomendasi durasi hari izin berdasarkan rata-rata aktual siswi (misal 5 hari)
  final int recommendedDurationDays;

  /// Prediksi tanggal mulai haid berikutnya
  final DateTime? predictedNextPeriodStart;

  final String badgeLabel;
  final String explanationText;

  MenstruationVerificationResult({
    required this.statusCode,
    required this.trustScore,
    required this.isSuspiciousOrWarning,
    required this.currentCycleDay,
    this.daysSinceLastPeriodStart,
    required this.totalMenstruationDaysLast30Days,
    required this.recommendedDurationDays,
    this.predictedNextPeriodStart,
    required this.badgeLabel,
    required this.explanationText,
  });
}

/// Model Profil & Riwayat Siklus Menstruasi Siswi (`StudentMenstruationCycleModel`).
///
/// Disimpan pada koleksi Firestore:
/// `school/{schoolId}/student_menstruation_cycles/{studentId}`
class StudentMenstruationCycleModel {
  final String studentId;
  final String studentName;
  final String classroomId;
  final String className;

  /// Rata-rata panjang siklus haid siswi (default 28 hari, rentang fisiologis normal 21–35 hari)
  final int averageCycleLength;

  /// Rata-rata durasi hari haid aktual siswi (default 6 hari, normal 3–8 hari)
  final int averagePeriodDuration;

  final Timestamp? lastPeriodStartDate;
  final Timestamp? lastPeriodEndDate;
  final List<MenstruationPeriodLog> periodLogs;
  final Timestamp updatedAt;

  StudentMenstruationCycleModel({
    required this.studentId,
    required this.studentName,
    this.classroomId = '',
    this.className = '-',
    this.averageCycleLength = 28,
    this.averagePeriodDuration = 6,
    this.lastPeriodStartDate,
    this.lastPeriodEndDate,
    this.periodLogs = const [],
    Timestamp? updatedAt,
  }) : updatedAt = updatedAt ?? Timestamp.now();

  factory StudentMenstruationCycleModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final rawLogs = data['period_logs'] as List? ?? const [];
    final logs = rawLogs.whereType<Map>().map((m) => MenstruationPeriodLog.fromMap(Map<String, dynamic>.from(m))).toList()..sort((a, b) => b.startDate.compareTo(a.startDate));

    return StudentMenstruationCycleModel(
      studentId: doc.id,
      studentName: data['student_name']?.toString() ?? '',
      classroomId: data['classroom_id']?.toString() ?? '',
      className: data['class_name']?.toString() ?? '-',
      averageCycleLength: ((data['average_cycle_length'] as num?)?.toInt() ?? 28).clamp(21, 40),
      averagePeriodDuration: ((data['average_period_duration'] as num?)?.toInt() ?? 6).clamp(2, 12),
      lastPeriodStartDate: data['last_period_start_date'] is Timestamp ? data['last_period_start_date'] as Timestamp : (logs.isNotEmpty ? logs.first.startDate : null),
      lastPeriodEndDate: data['last_period_end_date'] is Timestamp ? data['last_period_end_date'] as Timestamp : (logs.isNotEmpty ? logs.first.endDate : null),
      periodLogs: logs,
      updatedAt: data['updated_at'] is Timestamp ? data['updated_at'] as Timestamp : Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'student_id': studentId,
    'student_name': studentName,
    'classroom_id': classroomId,
    'class_name': className,
    'average_cycle_length': averageCycleLength,
    'average_period_duration': averagePeriodDuration,
    'last_period_start_date': lastPeriodStartDate,
    'last_period_end_date': lastPeriodEndDate,
    'period_logs': periodLogs.take(24).map((e) => e.toMap()).toList(),
    'updated_at': Timestamp.now(),
  };

  /// Menghitung ulang rata-rata panjang siklus dan rata-rata durasi haid dari riwayat `periodLogs`
  StudentMenstruationCycleModel upsertPeriodLog(
    MenstruationPeriodLog newLog, {
    String? updatedStudentName,
    String? updatedClassroomId,
    String? updatedClassName,
  }) {
    final List<MenstruationPeriodLog> merged = List.from(periodLogs);
    final newStart = newLog.startDate.toDate();
    final newStartOnly = DateTime(newStart.year, newStart.month, newStart.day);

    // Cari apakah ada log yang sama (id sama atau tanggal mulai berdekatan <= 3 hari)
    final existingIdx = merged.indexWhere((l) {
      if (l.id == newLog.id) return true;
      final ls = l.startDate.toDate();
      final lsOnly = DateTime(ls.year, ls.month, ls.day);
      return (lsOnly.difference(newStartOnly).inDays).abs() <= 3;
    });

    if (existingIdx >= 0) {
      merged[existingIdx] = newLog;
    } else {
      merged.add(newLog);
    }

    // Urutkan dari terbaru ke terlama
    merged.sort((a, b) => b.startDate.compareTo(a.startDate));

    // Hitung rata-rata durasi aktual (3..10 hari)
    double sumDuration = 0;
    int durCount = 0;
    for (final l in merged.take(6)) {
      if (l.actualDays >= 2 && l.actualDays <= 12) {
        sumDuration += l.actualDays;
        durCount++;
      }
    }
    final int calcAvgDuration = durCount > 0 ? (sumDuration / durCount).round().clamp(3, 10) : averagePeriodDuration;

    // Hitung rata-rata panjang siklus antar tanggal mulai haid berurutan (18..42 hari)
    int sumIntervals = 0;
    int intervalCount = 0;
    for (int i = 0; i < merged.length - 1; i++) {
      final curS = merged[i].startDate.toDate();
      final prevS = merged[i + 1].startDate.toDate();
      final diffDays = DateTime(curS.year, curS.month, curS.day).difference(DateTime(prevS.year, prevS.month, prevS.day)).inDays;
      if (diffDays >= 18 && diffDays <= 42) {
        sumIntervals += diffDays;
        intervalCount++;
      }
    }
    final int calcAvgCycle = intervalCount > 0 ? (sumIntervals / intervalCount).round().clamp(21, 35) : averageCycleLength;

    final latest = merged.isNotEmpty ? merged.first : null;

    return StudentMenstruationCycleModel(
      studentId: studentId,
      studentName: updatedStudentName ?? studentName,
      classroomId: updatedClassroomId ?? classroomId,
      className: updatedClassName ?? className,
      averageCycleLength: calcAvgCycle,
      averagePeriodDuration: calcAvgDuration,
      lastPeriodStartDate: latest?.startDate ?? lastPeriodStartDate,
      lastPeriodEndDate: latest?.endDate ?? lastPeriodEndDate,
      periodLogs: merged.take(24).toList(),
      updatedAt: Timestamp.now(),
    );
  }

  /// Mengevaluasi tingkat kepercayaan & status siklus menstruasi siswi pada tanggal [referenceDate]
  MenstruationVerificationResult evaluateTrustVerification({
    required DateTime referenceDate,
    required int requestedDurationDays,
    int maxAllowedDays = 7,
    String? ignoreLogId,
  }) {
    final refOnly = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );

    final validLogs = periodLogs.where((l) => ignoreLogId == null || l.id != ignoreLogId).toList()..sort((a, b) => b.startDate.compareTo(a.startDate));

    final int recDays = averagePeriodDuration.clamp(3, maxAllowedDays);

    if (validLogs.isEmpty) {
      return MenstruationVerificationResult(
        statusCode: 'first_record',
        trustScore: 88,
        isSuspiciousOrWarning: requestedDurationDays > maxAllowedDays,
        currentCycleDay: 1,
        daysSinceLastPeriodStart: null,
        totalMenstruationDaysLast30Days: 0,
        recommendedDurationDays: recDays,
        predictedNextPeriodStart: refOnly.add(Duration(days: averageCycleLength)),
        badgeLabel: AppHelper.translate('menstruation_trust_first_record'),
        explanationText: AppHelper.translate('menstruation_trust_first_record_desc'),
      );
    }

    // Hitung total hari haid dalam 30 hari terakhir sebelum referenceDate
    final window30Start = refOnly.subtract(const Duration(days: 30));
    int daysInLast30 = 0;
    for (final l in validLogs) {
      final s = l.startDate.toDate();
      final e = l.endDate.toDate();
      final sOnly = DateTime(s.year, s.month, s.day);
      final eOnly = DateTime(e.year, e.month, e.day);
      if (eOnly.isBefore(window30Start) || sOnly.isAfter(refOnly)) continue;
      final clipStart = sOnly.isBefore(window30Start) ? window30Start : sOnly;
      final clipEnd = eOnly.isAfter(refOnly) ? refOnly : eOnly;
      daysInLast30 += (clipEnd.difference(clipStart).inDays + 1).clamp(0, 30);
    }

    // Cari catatan haid terakhir pada atau sebelum referenceDate (atau yang terbaru)
    final latestLog = validLogs.first;
    final lastStartDt = latestLog.startDate.toDate();
    final lastEndDt = latestLog.endDate.toDate();
    final lastStartOnly = DateTime(
      lastStartDt.year,
      lastStartDt.month,
      lastStartDt.day,
    );
    final lastEndOnly = DateTime(
      lastEndDt.year,
      lastEndDt.month,
      lastEndDt.day,
    );

    final int diffFromLastStart = refOnly.difference(lastStartOnly).inDays;
    final DateTime nextPredicted = lastStartOnly.add(Duration(days: averageCycleLength));

    // Jika tanggal pengajuan masih berada di dalam periode haid aktif yang sedang berlangsung
    if (!refOnly.isBefore(lastStartOnly) && !refOnly.isAfter(lastEndOnly)) {
      final int dayNum = diffFromLastStart + 1;
      return MenstruationVerificationResult(
        statusCode: 'active_ongoing',
        trustScore: 95,
        isSuspiciousOrWarning: false,
        currentCycleDay: dayNum.clamp(1, averageCycleLength),
        daysSinceLastPeriodStart: diffFromLastStart,
        totalMenstruationDaysLast30Days: daysInLast30,
        recommendedDurationDays: recDays,
        predictedNextPeriodStart: nextPredicted,
        badgeLabel: AppHelper.translate(
          'menstruation_trust_ongoing_day',
          args: [dayNum.toString()],
        ),
        explanationText: AppHelper.translate(
          'menstruation_trust_ongoing_desc',
          args: [
            latestLog.formattedRange,
            DateFormat('dd MMM yyyy').format(nextPredicted),
          ],
        ),
      );
    }

    final int cycleDay = diffFromLastStart >= 0 ? ((diffFromLastStart % averageCycleLength) + 1) : 1;

    // 1. Deteksi Anomali: Jarak antar haid terlalu dekat (< 15 hari sejak mulai terakhir, atau < 9 hari sejak selesai terakhir)
    final int daysSinceLastEnd = refOnly.difference(lastEndOnly).inDays;
    if ((diffFromLastStart > 0 && diffFromLastStart < 15) || (daysSinceLastEnd > 0 && daysSinceLastEnd < 9) || daysInLast30 >= 10) {
      return MenstruationVerificationResult(
        statusCode: 'suspicious_too_frequent',
        trustScore: 25,
        isSuspiciousOrWarning: true,
        currentCycleDay: cycleDay,
        daysSinceLastPeriodStart: diffFromLastStart,
        totalMenstruationDaysLast30Days: daysInLast30,
        recommendedDurationDays: recDays,
        predictedNextPeriodStart: nextPredicted,
        badgeLabel: AppHelper.translate('menstruation_trust_suspicious_badge'),
        explanationText: AppHelper.translate(
          'menstruation_trust_suspicious_desc',
          args: [
            diffFromLastStart.abs().toString(),
            latestLog.formattedRange,
            daysInLast30.toString(),
          ],
        ),
      );
    }

    // 2. Deteksi Durasi Melebihi Batas Maksimal
    if (requestedDurationDays > maxAllowedDays) {
      return MenstruationVerificationResult(
        statusCode: 'duration_exceeds_normal',
        trustScore: 55,
        isSuspiciousOrWarning: true,
        currentCycleDay: cycleDay,
        daysSinceLastPeriodStart: diffFromLastStart,
        totalMenstruationDaysLast30Days: daysInLast30,
        recommendedDurationDays: recDays,
        predictedNextPeriodStart: nextPredicted,
        badgeLabel: AppHelper.translate('menstruation_trust_duration_warning_badge'),
        explanationText: AppHelper.translate(
          'menstruation_trust_duration_warning_desc',
          args: [
            requestedDurationDays.toString(),
            maxAllowedDays.toString(),
            recDays.toString(),
          ],
        ),
      );
    }

    // 3. Terverifikasi Sesuai Siklus Fisiologis Normal (21 - 35 hari)
    if (diffFromLastStart >= 21 && diffFromLastStart <= 36) {
      return MenstruationVerificationResult(
        statusCode: 'verified_on_schedule',
        trustScore: 98,
        isSuspiciousOrWarning: false,
        currentCycleDay: 1,
        daysSinceLastPeriodStart: diffFromLastStart,
        totalMenstruationDaysLast30Days: daysInLast30,
        recommendedDurationDays: recDays,
        predictedNextPeriodStart: refOnly.add(Duration(days: averageCycleLength)),
        badgeLabel: AppHelper.translate('menstruation_trust_verified_badge'),
        explanationText: AppHelper.translate(
          'menstruation_trust_verified_desc',
          args: [
            diffFromLastStart.toString(),
            averageCycleLength.toString(),
            recDays.toString(),
          ],
        ),
      );
    }

    // 4. Siklus Maju / Mundur Ringan (15-20 hari atau > 36 hari)
    return MenstruationVerificationResult(
      statusCode: 'irregular_early_or_late',
      trustScore: 72,
      isSuspiciousOrWarning: true,
      currentCycleDay: cycleDay,
      daysSinceLastPeriodStart: diffFromLastStart,
      totalMenstruationDaysLast30Days: daysInLast30,
      recommendedDurationDays: recDays,
      predictedNextPeriodStart: nextPredicted,
      badgeLabel: AppHelper.translate('menstruation_trust_irregular_badge'),
      explanationText: AppHelper.translate(
        'menstruation_trust_irregular_desc',
        args: [
          diffFromLastStart.abs().toString(),
          latestLog.formattedRange,
          DateFormat('dd MMM yyyy').format(nextPredicted),
        ],
      ),
    );
  }
}

/// Widget Visual Siklus Menstruasi & Panel Deteksi Kepercayaan (`MenstrualCyclePhaseCard`).
///
/// Mengadaptasi konsep visual `MenstrualCyclePhaseView` dari paket `menstrual_cycle_widget`
/// (https://pub.dev/packages/menstrual_cycle_widget) dengan cincin 4 fase siklus:
/// - **Fase Menstruasi** (Hari 1..N, Pink Rose)
/// - **Fase Folikuler** (Biru Indigo)
/// - **Fase Ovulasi** (Hijau Emerald)
/// - **Fase Luteal / Pra-Haid** (Kuning Amber)
///
/// Catatan: Jika Anda menambahkan `menstrual_cycle_widget: ^4.0.2` di `pubspec.yaml`,
/// Anda juga dapat memanggil `MenstrualCyclePhaseView(size: 180, totalCycleDays: cycleLength, ...)`
/// secara langsung. Widget ini sudah self-contained sehingga langsung berjalan tanpa error dependensi.
class MenstrualCyclePhaseCard extends StatelessWidget {
  final StudentMenstruationCycleModel cycleModel;
  final MenstruationVerificationResult verification;
  final int selectedDurationDays;
  final VoidCallback? onApplyRecommendedDuration;
  final bool isDark;

  const MenstrualCyclePhaseCard({
    super.key,
    required this.cycleModel,
    required this.verification,
    required this.selectedDurationDays,
    this.onApplyRecommendedDuration,
    this.isDark = false,
  });

  Color get _statusColor {
    switch (verification.statusCode) {
      case 'verified_on_schedule':
      case 'active_ongoing':
        return const Color(0xFF10B981); // Emerald
      case 'suspicious_too_frequent':
        return const Color(0xFFF43F5E); // Rose
      case 'irregular_early_or_late':
      case 'duration_exceeds_normal':
        return const Color(0xFFF59E0B); // Amber
      case 'first_record':
      default:
        return const Color(0xFF3B82F6); // Blue
    }
  }

  IconData get _statusIcon {
    switch (verification.statusCode) {
      case 'verified_on_schedule':
      case 'active_ongoing':
        return Remix.shield_check_line;
      case 'suspicious_too_frequent':
        return Remix.alarm_warning_line;
      case 'irregular_early_or_late':
      case 'duration_exceeds_normal':
        return Remix.error_warning_line;
      case 'first_record':
      default:
        return Remix.information_line;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textMain = theme.colorScheme.onSurface;
    final textSub = theme.colorScheme.onSurface.withOpacity(0.58);
    final borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFE2E8F0);
    final cardBg = theme.cardColor;
    final statusCol = _statusColor;

    final int cycleLen = cycleModel.averageCycleLength.clamp(21, 35);
    final int periodDays = cycleModel.averagePeriodDuration.clamp(3, 9);
    final int recDays = verification.recommendedDurationDays;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: statusCol.withOpacity(0.04),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: statusCol.withOpacity(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Trust Verification Badge & Trust Score
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: statusCol.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(_statusIcon, size: 16, color: statusCol),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            cycleModel.studentName.isNotEmpty
                                ? "${AppHelper.translate('menstruation_cycle_detector_title')} • ${cycleModel.studentName}"
                                : AppHelper.translate(
                                    'menstruation_cycle_detector_title',
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: statusCol.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        "${verification.badgeLabel} (${verification.trustScore}%)",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: statusCol,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (onApplyRecommendedDuration != null && selectedDurationDays != recDays)
                InkWell(
                  onTap: onApplyRecommendedDuration,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: statusCol.withOpacity(0.40)),
                    ),
                    child: Text(
                      "${AppHelper.translate('use_avg_duration_btn')}: $recDays ${AppHelper.translate('days_label')}",
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: statusCol,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Body: Circular Menstrual Cycle Phase Ring + Cycle Details
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 82,
                height: 82,
                child: CustomPaint(
                  painter: _MenstrualCyclePhaseRingPainter(
                    totalCycleDays: cycleLen,
                    menstruationDays: periodDays,
                    currentCycleDay: verification.currentCycleDay,
                    isDark: isDark,
                    textMain: textMain,
                    textSub: textSub,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      verification.explanationText,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                        color: textMain,
                        height: 1.38,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        _buildInfoPill(
                          icon: Remix.loop_right_line,
                          label: "${AppHelper.translate('avg_cycle_label')}: $cycleLen ${AppHelper.translate('days_label')}",
                          cardBg: cardBg,
                          borderColor: borderColor,
                          textMain: textMain,
                        ),
                        _buildInfoPill(
                          icon: Remix.drop_line,
                          label: "${AppHelper.translate('avg_period_duration_label')}: $periodDays ${AppHelper.translate('days_label')}",
                          cardBg: cardBg,
                          borderColor: borderColor,
                          textMain: textMain,
                        ),
                        if (verification.predictedNextPeriodStart != null)
                          _buildInfoPill(
                            icon: Remix.calendar_event_line,
                            label: "${AppHelper.translate('next_predicted_period_label')}: ${DateFormat('dd MMM yyyy').format(verification.predictedNextPeriodStart!)}",
                            cardBg: cardBg,
                            borderColor: borderColor,
                            textMain: textMain,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Riwayat 3 Catatan Haid Terakhir (Jika Ada)
          if (cycleModel.periodLogs.isNotEmpty) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: borderColor),
            const SizedBox(height: 8),
            Text(
              "${AppHelper.translate('recent_menstruation_history_label')} (${cycleModel.periodLogs.length}):",
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: textSub,
              ),
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 5,
              children: cycleModel.periodLogs.take(3).map((log) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: borderColor),
                  ),
                  child: Text(
                    "${log.formattedRange} (${log.actualDays} ${AppHelper.translate('days_label')}${log.endedEarly ? ' • ${AppHelper.translate("ended_early_short")}' : ''})",
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w500,
                      color: textMain,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoPill({
    required IconData icon,
    required String label,
    required Color cardBg,
    required Color borderColor,
    required Color textMain,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: const Color(0xFFEC4899)),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
              color: textMain,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenstrualCyclePhaseRingPainter extends CustomPainter {
  final int totalCycleDays;
  final int menstruationDays;
  final int currentCycleDay;
  final bool isDark;
  final Color textMain;
  final Color textSub;

  _MenstrualCyclePhaseRingPainter({
    required this.totalCycleDays,
    required this.menstruationDays,
    required this.currentCycleDay,
    required this.isDark,
    required this.textMain,
    required this.textSub,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 6;
    const strokeW = 7.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Track
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = (isDark ? Colors.white : Colors.black).withOpacity(0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW,
    );

    final int total = totalCycleDays.clamp(21, 35);
    final int mDays = menstruationDays.clamp(3, 9);
    final int fDays = ((total * 0.25).round()).clamp(5, 9);
    final int oDays = 4;
    final int lDays = math.max(5, total - mDays - fDays - oDays);

    final phases = [
      (days: mDays, color: const Color(0xFFEC4899)), // Menstruation (Pink)
      (days: fDays, color: const Color(0xFF3B82F6)), // Follicular (Blue)
      (days: oDays, color: const Color(0xFF10B981)), // Ovulation (Emerald)
      (days: lDays, color: const Color(0xFFF59E0B)), // Luteal (Amber)
    ];

    double startAngle = -math.pi / 2;
    const gap = 0.06;
    for (final ph in phases) {
      final sweep = (ph.days / total) * (math.pi * 2) - gap;
      if (sweep > 0) {
        canvas.drawArc(
          rect,
          startAngle + gap / 2,
          sweep,
          false,
          Paint()
            ..color = ph.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeW
            ..strokeCap = StrokeCap.round,
        );
      }
      startAngle += (ph.days / total) * (math.pi * 2);
    }

    // Current day marker dot on ring
    final int clampedDay = currentCycleDay.clamp(1, total);
    final double dayAngle = -math.pi / 2 + ((clampedDay - 0.5) / total) * (math.pi * 2);
    final Offset markerPos = Offset(
      center.dx + radius * math.cos(dayAngle),
      center.dy + radius * math.sin(dayAngle),
    );
    canvas.drawCircle(
      markerPos,
      5.2,
      Paint()..color = isDark ? const Color(0xFF1E293B) : Colors.white,
    );
    canvas.drawCircle(
      markerPos,
      3.6,
      Paint()..color = const Color(0xFFEC4899),
    );

    // Center text: H-X / 28
    final tpDay = TextPainter(
      text: TextSpan(
        text: "H-$clampedDay",
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: textMain,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tpDay.paint(
      canvas,
      Offset(center.dx - tpDay.width / 2, center.dy - tpDay.height + 1),
    );

    final tpSub = TextPainter(
      text: TextSpan(
        text: "/ $total hr",
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w500,
          color: textSub,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tpSub.paint(canvas, Offset(center.dx - tpSub.width / 2, center.dy + 2));
  }

  @override
  bool shouldRepaint(covariant _MenstrualCyclePhaseRingPainter oldDelegate) => true;
}
