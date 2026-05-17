import 'package:cloud_firestore/cloud_firestore.dart';

/// Digunakan khusus untuk absensi acara, ekskul, seminar, atau event sekolah
/// yang berada di luar jam absensi harian normal.
class CustomAttendanceSessionModel {
  final String id;
  final String title; // Contoh: "Persami", "Seminar Anti Narkoba", "Pensi"
  final String description;

  /// Tanggal dan rentang waktu acara
  final Timestamp date;
  final String startTime; // "08:00"
  final String endTime; // "12:00"

  /// Siapa yang wajib absen di acara ini?
  /// 'all', 'student', 'teacher', atau 'selected_groups'
  final String targetParticipants;
  final List<String>? targetGroupIds; // ID Kelas / ID Ekskul jika spesifik

  /// Statistik singkat
  final int totalExpected;
  final int presentCount;

  /// Status apakah sesi absensi acara ini masih dibuka atau sudah ditutup
  final bool isClosed;

  // --- 4 PARAMETER TOLERANSI KHUSUS EVENT (Dalam Menit) ---
  final int? checkInEarlyTolerance;
  final int? checkInLateTolerance;
  final int? checkOutEarlyTolerance;
  final int? checkOutLateTolerance;

  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  CustomAttendanceSessionModel({
    required this.id,
    required this.title,
    this.description = '',
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.targetParticipants,
    this.targetGroupIds,
    this.totalExpected = 0,
    this.presentCount = 0,
    this.isClosed = false,
    this.checkInEarlyTolerance,
    this.checkInLateTolerance,
    this.checkOutEarlyTolerance,
    this.checkOutLateTolerance,
    this.createdAt,
    this.updatedAt,
  });

  factory CustomAttendanceSessionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return CustomAttendanceSessionModel(
      id: doc.id,
      title: data['title'] ?? 'Unknown Event',
      description: data['description'] ?? '',
      date: data['date'] ?? Timestamp.now(),
      startTime: data['start_time'] ?? '00:00',
      endTime: data['end_time'] ?? '23:59',
      targetParticipants: data['target_participants'] ?? 'all',
      targetGroupIds: (data['target_group_ids'] as List?)?.map((e) => e.toString()).toList(),
      totalExpected: data['total_expected'] ?? 0,
      presentCount: data['present_count'] ?? 0,
      isClosed: data['is_closed'] ?? false,
      checkInEarlyTolerance: data['check_in_early_tolerance'],
      checkInLateTolerance: data['check_in_late_tolerance'],
      checkOutEarlyTolerance: data['check_out_early_tolerance'],
      checkOutLateTolerance: data['check_out_late_tolerance'],
      createdAt: data['created_at'],
      updatedAt: data['updated_at'],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final map = {
      'title': title,
      'description': description,
      'date': date,
      'start_time': startTime,
      'end_time': endTime,
      'target_participants': targetParticipants,
      'target_group_ids': targetGroupIds,
      'total_expected': totalExpected,
      'present_count': presentCount,
      'is_closed': isClosed,
      'check_in_early_tolerance': checkInEarlyTolerance,
      'check_in_late_tolerance': checkInLateTolerance,
      'check_out_early_tolerance': checkOutEarlyTolerance,
      'check_out_late_tolerance': checkOutLateTolerance,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
    if (exceptNull) map.removeWhere((_, v) => v == null);
    return map;
  }
}
