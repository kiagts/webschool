import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/reference/firebase_reference.dart';

/// Digunakan untuk absensi kegiatan sekolah di luar/pendamping absensi harian gerbang,
/// mendukung 3 frekuensi jadwal:
/// 1. **Satu Tanggal (`single`)**: Seminar, Rapat, Pensi 1 hari.
/// 2. **Rentang Tanggal (`date_range`)**: Pesantren Kilat, LDKS, Kemah, Class Meeting beberapa hari.
/// 3. **Rutin Mingguan (`recurring`)**: Sholat Dzuhur/Dhuha di Musholla, Apel Pagi, Ekskul.
///
/// Serta memiliki daftar **Petugas / Guru Pembimbing Khusus Kegiatan (`assignedOfficerIds`)**
/// yang terpisah dari petugas absensi harian gerbang.
class CustomAttendanceSessionModel {
  final String id;
  final String title;
  final String description;

  /// Kategori kegiatan untuk ikon & preset:
  /// 'prayer' (Ibadah/Musholla), 'routine' (Pembiasaan/Apel), 'extracurricular' (Ekskul), 'event' (Acara)
  final String category;

  /// Tipe jadwal: 'single' | 'date_range' | 'recurring'
  final String scheduleType;

  /// Tanggal pelaksanaan (untuk 'single') atau Tanggal Mulai (untuk 'date_range')
  final Timestamp date;

  /// Tanggal Selesai (digunakan jika [scheduleType] == 'date_range')
  final Timestamp? endDate;

  final String startTime; // "12:00"
  final String endTime; // "13:00"

  /// Apakah kegiatan ini berlangsung rutin berulang setiap minggu/hari?
  final bool isRecurring;

  /// Daftar hari aktif jika [isRecurring] == true:
  /// ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday']
  final List<String> recurringDays;

  /// Metode Scan QR:
  /// - 'both': Siswa bisa scan QR di Musholla/Lokasi ATAU Guru/Petugas scan kartu QR siswa
  /// - 'student_scan': Hanya siswa yang scan QR dinamis di layar Musholla/HP Guru
  /// - 'teacher_scan': Hanya Guru/Petugas yang scan kartu QR siswa
  final String scanMethod;

  /// Apakah mewajibkan 2 kali scan (Masuk & Pulang)?
  /// Untuk Sholat di Musholla / Apel Pagi / Ekskul biasanya cukup 1x scan kehadiran (requireCheckOut = false).
  final bool requireCheckOut;

  /// Siapa yang wajib absen di kegiatan ini?
  /// 'all', 'student', 'teacher', atau 'selected_groups'
  final String targetParticipants;
  final List<String>? targetGroupIds; // ID Kelas jika spesifik

  /// Daftar Guru Pembimbing / Petugas Absen khusus untuk kegiatan ini
  /// (Terpisah dari Attendance Officer Harian).
  /// Jika kosong, maka semua guru/admin dapat mengakses pemindaian kegiatan ini.
  final List<String> assignedOfficerIds;
  final List<String> assignedOfficerNames;

  /// Apakah Guru Pembimbing yang ditugaskan diizinkan mengubah status kehadiran (Dispensasi / Rekap Manual)?
  final bool allowOfficerStatusOverride;

  /// Statistik singkat
  final int totalExpected;
  final int presentCount;

  /// Status apakah sesi absensi kegiatan ini ditutup sementara/permanen
  final bool isClosed;

  // --- 4 PARAMETER TOLERANSI KHUSUS KEGIATAN (Dalam Menit) ---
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
    this.category = 'event',
    String? scheduleType,
    required this.date,
    this.endDate,
    required this.startTime,
    required this.endTime,
    this.isRecurring = false,
    this.recurringDays = const [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
    ],
    this.scanMethod = 'both',
    this.requireCheckOut = false,
    required this.targetParticipants,
    this.targetGroupIds,
    this.assignedOfficerIds = const [],
    this.assignedOfficerNames = const [],
    this.allowOfficerStatusOverride = true,
    this.totalExpected = 0,
    this.presentCount = 0,
    this.isClosed = false,
    this.checkInEarlyTolerance,
    this.checkInLateTolerance,
    this.checkOutEarlyTolerance,
    this.checkOutLateTolerance,
    this.createdAt,
    this.updatedAt,
  }) : scheduleType = scheduleType ?? (isRecurring ? 'recurring' : (endDate != null ? 'date_range' : 'single'));

  factory CustomAttendanceSessionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    final rawRecurringDays = data['recurring_days'];
    final List<String> parsedRecurringDays = rawRecurringDays is List ? rawRecurringDays.map((e) => e.toString().toLowerCase()).toList() : const ['monday', 'tuesday', 'wednesday', 'thursday', 'friday'];

    final bool parsedIsRecurring = data['is_recurring'] ?? (data['schedule_type'] == 'recurring');
    final Timestamp? parsedEndDate = data['end_date'] is Timestamp ? data['end_date'] as Timestamp : null;
    final String parsedScheduleType = data['schedule_type']?.toString() ?? (parsedIsRecurring ? 'recurring' : (parsedEndDate != null ? 'date_range' : 'single'));

    return CustomAttendanceSessionModel(
      id: doc.id,
      title: data['title'] ?? 'Unknown Event',
      description: data['description'] ?? '',
      category: data['category'] ?? 'event',
      scheduleType: parsedScheduleType,
      date: data['date'] ?? Timestamp.now(),
      endDate: parsedEndDate,
      startTime: data['start_time'] ?? '00:00',
      endTime: data['end_time'] ?? '23:59',
      isRecurring: parsedIsRecurring || parsedScheduleType == 'recurring',
      recurringDays: parsedRecurringDays,
      scanMethod: data['scan_method'] ?? 'both',
      requireCheckOut: data['require_check_out'] ?? false,
      targetParticipants: data['target_participants'] ?? 'all',
      targetGroupIds: (data['target_group_ids'] as List?)?.map((e) => e.toString()).toList(),
      assignedOfficerIds: (data['assigned_officer_ids'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      assignedOfficerNames: (data['assigned_officer_names'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      allowOfficerStatusOverride: data['allow_officer_status_override'] ?? true,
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
    final map = <String, dynamic>{
      'title': title,
      'description': description,
      'category': category,
      'schedule_type': scheduleType,
      'date': date,
      'end_date': isDateRange ? endDate : null,
      'start_time': startTime,
      'end_time': endTime,
      'is_recurring': isRecurring,
      'recurring_days': recurringDays,
      'scan_method': scanMethod,
      'require_check_out': requireCheckOut,
      'target_participants': targetParticipants,
      'target_group_ids': targetGroupIds,
      'assigned_officer_ids': assignedOfficerIds,
      'assigned_officer_names': assignedOfficerNames,
      'allow_officer_status_override': allowOfficerStatusOverride,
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

  bool get isDateRange => !isRecurring && (scheduleType == 'date_range' && endDate != null);

  /// Sesi multi-hari (`isRecurring` maupun `isDateRange`) menyimpan record per tanggal
  /// di dalam subcollection `daily_records/{dd-MM-yyyy}/records` agar tidak bentrok antar-hari.
  bool get usesDateSubcollection => isRecurring || isDateRange;

  bool get allowsStudentScan => scanMethod == 'both' || scanMethod == 'student_scan';
  bool get allowsTeacherScan => scanMethod == 'both' || scanMethod == 'teacher_scan';

  /// Mengecek apakah [userId] termasuk guru/staf yang ditugaskan khusus di kegiatan ini.
  bool isAssignedOfficer(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    return assignedOfficerIds.contains(userId.trim());
  }

  /// Mengecek apakah user dengan [userId] dan [role] dapat mengakses pemindaian/QR kegiatan ini.
  /// - Admin & Principal selalu diizinkan.
  /// - Jika [assignedOfficerIds] diisi, hanya guru/staf yang ditugaskan yang dapat memindai.
  /// - Jika [assignedOfficerIds] kosong, semua guru/staf dapat membantu memindai.
  bool canUserActAsOfficer(String? userId, String? role) {
    final r = (role ?? '').toLowerCase();
    if (r == 'admin' || r == 'principal') return true;
    if (r == 'teacher' || r == 'staff') {
      if (assignedOfficerIds.isEmpty) return true;
      return isAssignedOfficer(userId);
    }
    return false;
  }

  /// Mengecek apakah user dapat mengubah status kehadiran (Dispensasi / Terlambat / Rekap)
  /// pada kegiatan ini tanpa bergantung pada tabel `attendanceOfficerRef` harian.
  bool canUserOverrideOrRecap(String? userId, String? role) {
    final r = (role ?? '').toLowerCase();
    if (r == 'admin' || r == 'principal') return true;
    if (r == 'teacher' || r == 'staff') {
      if (!allowOfficerStatusOverride) return false;
      if (assignedOfficerIds.isEmpty) return true;
      return isAssignedOfficer(userId);
    }
    return false;
  }

  /// Mengecek apakah sesi kegiatan ini terjadwal aktif pada tanggal [checkDate].
  bool isActiveOnDate(DateTime checkDate) {
    if (isClosed) return false;

    final checkOnly = DateTime(checkDate.year, checkDate.month, checkDate.day);

    if (isRecurring) {
      const weekdayNames = [
        'monday',
        'tuesday',
        'wednesday',
        'thursday',
        'friday',
        'saturday',
        'sunday',
      ];
      final dayName = weekdayNames[checkOnly.weekday - 1];
      return recurringDays.contains(dayName);
    } else if (isDateRange && endDate != null) {
      final d = date.toDate();
      final ed = endDate!.toDate();
      final startOnly = DateTime(d.year, d.month, d.day);
      final endOnly = DateTime(ed.year, ed.month, ed.day);
      return !checkOnly.isBefore(startOnly) && !checkOnly.isAfter(endOnly);
    } else {
      final d = date.toDate();
      return d.year == checkOnly.year && d.month == checkOnly.month && d.day == checkOnly.day;
    }
  }

  /// Label ringkas jadwal untuk ditampilkan di UI
  String get formattedScheduleLabel {
    if (isRecurring) {
      return 'Jadwal Rutin (${recurringDays.length} Hari)';
    }
    if (isDateRange && endDate != null) {
      final fmt = DateFormat('dd MMM yyyy');
      return '${fmt.format(date.toDate())} - ${fmt.format(endDate!.toDate())}';
    }
    return DateFormat('EEE, dd MMM yyyy').format(date.toDate());
  }

  /// Mengembalikan referensi koleksi record kehadiran:
  /// - Jika [usesDateSubcollection] == true (Jadwal Rutin atau Rentang Tanggal):
  ///   Disimpan di subcollection per tanggal `custom_attendances/{id}/daily_records/{dd-MM-yyyy}/records`
  ///   agar koleksi tidak membengkak dan tiap tanggal memiliki rekap masing-masing.
  /// - Jika Event 1 Tanggal (`single`):
  ///   Tetap di `dbRefs.customAttendanceRecordsRef(sessionId: id)`.
  CollectionReference getRecordsCollection(
    FirestoreReferences dbRefs,
    String dateStrDdMmYyyy,
  ) {
    if (usesDateSubcollection) {
      return dbRefs.customAttendancesRef.doc(id).collection('daily_records').doc(dateStrDdMmYyyy).collection('records');
    }
    return dbRefs.customAttendanceRecordsRef(sessionId: id);
  }
}
