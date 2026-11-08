import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

/// Digunakan untuk absensi kegiatan sekolah di luar/pendamping absensi harian gerbang,
/// mendukung 3 frekuensi jadwal:
/// 1. **Satu Tanggal (`single`)**: Seminar, Rapat, Pensi 1 hari.
/// 2. **Rentang Tanggal (`date_range`)**: Pesantren Kilat, LDKS, Kemah, Class Meeting beberapa hari.
/// 3. **Rutin Mingguan (`recurring`)**: Sholat Dzuhur/Dhuha di Musholla, Apel Pagi, Ekskul.
///
/// Serta memiliki:
/// - Daftar **Petugas / Guru Pembimbing Khusus Kegiatan (`assignedOfficerIds`)** yang terpisah dari petugas absensi harian gerbang.
/// - Pengaturan **Verifikasi Wajah Mandiri per Sesi & per Kelas (`enableFacial` & `facialEnabledClassIds`)** yang fleksibel seperti Daily Attendance.
/// - Pengaturan **Perizinan Khusus Kegiatan (`enableCustomPermission`, `enableMenstruationPermit`, `syncInstitutionPermission`, `defaultMenstruationDays`)**
///   yang disimpan di subcollection `custom_attendances/{id}/permissions`.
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
  /// - Jika kosong, maka semua guru/staff (serta Admin & Principal) dapat melakukan absensi.
  /// - Jika ada isinya, maka hanya petugas yang ditugaskan, Admin, dan Principal yang dapat melakukan absensi.
  final List<String> assignedOfficerIds;
  final List<String> assignedOfficerNames;

  /// Apakah Guru Pembimbing yang ditugaskan diizinkan mengubah status kehadiran (Dispensasi / Rekap Manual)?
  final bool allowOfficerStatusOverride;

  /// --- PENGATURAN PERIZINAN KHUSUS KEGIATAN & IZIN HAID ---
  /// Apakah kegiatan ini mengizinkan pencatatan perizinan khusus kegiatan (disimpan di subcollection `permissions`)?
  final bool enableCustomPermission;

  /// Apakah kegiatan ini menyediakan status & perizinan khusus "Izin Haid / Halangan Ibadah"?
  /// Otomatis aktif secara default untuk kategori 'prayer' (Sholat Dzuhur / Dhuha / Ibadah).
  final bool enableMenstruationPermit;

  /// Apakah rekap kegiatan ini otomatis menyinkronkan perizinan siswa dari perizinan institusi/sekolah
  /// (`student_permissions` baik izin seharian maupun izin per jam pelajaran)?
  final bool syncInstitutionPermission;

  /// Durasi rentang hari maksimal/default saat menginput Izin Haid berlanjut (misal 7 hari).
  final int defaultMenstruationDays;

  /// --- VERIFIKASI WAJAH FLEKSIBEL PER SESI & PER KELAS ---
  /// Apakah kegiatan ini mewajibkan verifikasi wajah (Face Recognition)?
  final bool enableFacial;

  /// Daftar ID kelas yang wajib verifikasi wajah pada sesi kegiatan ini:
  /// - Jika [enableFacial] == true dan [facialEnabledClassIds] kosong -> SEMUA kelas peserta wajib verifikasi wajah.
  /// - Jika [enableFacial] == true dan [facialEnabledClassIds] terisi -> HANYA kelas di dalam list ini yang wajib verifikasi wajah.
  final List<String> facialEnabledClassIds;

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
    this.enableCustomPermission = true,
    bool? enableMenstruationPermit,
    this.syncInstitutionPermission = true,
    this.defaultMenstruationDays = 7,
    this.enableFacial = false,
    this.facialEnabledClassIds = const [],
    this.totalExpected = 0,
    this.presentCount = 0,
    this.isClosed = false,
    this.checkInEarlyTolerance,
    this.checkInLateTolerance,
    this.checkOutEarlyTolerance,
    this.checkOutLateTolerance,
    this.createdAt,
    this.updatedAt,
  }) : scheduleType = scheduleType ?? (isRecurring ? 'recurring' : (endDate != null ? 'date_range' : 'single')),
       enableMenstruationPermit = enableMenstruationPermit ?? (category == 'prayer');

  factory CustomAttendanceSessionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    final rawRecurringDays = data['recurring_days'];
    final List<String> parsedRecurringDays = rawRecurringDays is List ? rawRecurringDays.map((e) => e.toString().toLowerCase()).toList() : const ['monday', 'tuesday', 'wednesday', 'thursday', 'friday'];

    final bool parsedIsRecurring = data['is_recurring'] ?? (data['schedule_type'] == 'recurring');
    final Timestamp? parsedEndDate = data['end_date'] is Timestamp ? data['end_date'] as Timestamp : null;
    final String parsedScheduleType = data['schedule_type']?.toString() ?? (parsedIsRecurring ? 'recurring' : (parsedEndDate != null ? 'date_range' : 'single'));
    final String parsedCategory = data['category']?.toString() ?? 'event';

    final int parsedMenstruationDays = data['default_menstruation_days'] is int ? data['default_menstruation_days'] as int : (int.tryParse(data['default_menstruation_days']?.toString() ?? '') ?? 7);

    return CustomAttendanceSessionModel(
      id: doc.id,
      title: data['title'] ?? 'Unknown Event',
      description: data['description'] ?? '',
      category: parsedCategory,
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
      assignedOfficerIds: (data['assigned_officer_ids'] as List?)?.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList() ?? const [],
      assignedOfficerNames: (data['assigned_officer_names'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      allowOfficerStatusOverride: data['allow_officer_status_override'] ?? true,
      enableCustomPermission: data['enable_custom_permission'] ?? true,
      enableMenstruationPermit: data['enable_menstruation_permit'] ?? (parsedCategory == 'prayer'),
      syncInstitutionPermission: data['sync_institution_permission'] ?? true,
      defaultMenstruationDays: parsedMenstruationDays.clamp(1, 30),
      enableFacial: data['enable_facial'] ?? false,
      facialEnabledClassIds: (data['facial_enabled_class_ids'] as List?)?.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList() ?? const [],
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
      'schedule_type': normalizedScheduleType,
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
      'assigned_officer_ids': normalizedAssignedOfficerIds,
      'assigned_officer_names': assignedOfficerNames,
      'allow_officer_status_override': allowOfficerStatusOverride,
      'enable_custom_permission': enableCustomPermission,
      'enable_menstruation_permit': enableMenstruationPermit,
      'sync_institution_permission': syncInstitutionPermission,
      'default_menstruation_days': defaultMenstruationDays,
      'enable_facial': enableFacial,
      'facial_enabled_class_ids': normalizedFacialEnabledClassIds,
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

  /// Mengembalikan kategori tipe jadwal terstandarisasi:
  /// 'recurring' (Rutin Mingguan), 'date_range' (Rentang Tanggal), atau 'single' (Satu Tanggal).
  String get normalizedScheduleType {
    if (isRecurring || scheduleType == 'recurring') return 'recurring';
    if (endDate != null && (scheduleType == 'date_range' || !isSameDay(date.toDate(), endDate!.toDate()))) {
      return 'date_range';
    }
    return 'single';
  }

  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool get isSingleDate => normalizedScheduleType == 'single';

  bool get isDateRange => normalizedScheduleType == 'date_range';

  /// Sesi multi-hari (`isRecurring` maupun `isDateRange`) menyimpan record per tanggal
  /// di dalam subcollection `daily_records/{dd-MM-yyyy}/records` agar tidak bentrok antar-hari.
  bool get usesDateSubcollection => isRecurring || isDateRange;

  bool get allowsStudentScan => scanMethod == 'both' || scanMethod == 'student_scan';
  bool get allowsTeacherScan => scanMethod == 'both' || scanMethod == 'teacher_scan';

  /// Daftar ID petugas yang sudah dibersihkan dari string kosong/spasi
  List<String> get normalizedAssignedOfficerIds => assignedOfficerIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  /// Daftar ID kelas wajib verifikasi wajah yang sudah dibersihkan
  List<String> get normalizedFacialEnabledClassIds => facialEnabledClassIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  /// Mengecek apakah siswa dengan [classId] wajib melakukan verifikasi wajah pada sesi kegiatan ini:
  /// - Jika [enableFacial] == false -> tidak wajib (false).
  /// - Jika [enableFacial] == true dan [facialEnabledClassIds] kosong -> semua kelas peserta wajib (true).
  /// - Jika [enableFacial] == true dan [facialEnabledClassIds] berisi ID kelas -> hanya kelas di dalam list yang wajib.
  bool requiresFacialForClass(String? classId) {
    if (!enableFacial) return false;
    final cleanIds = normalizedFacialEnabledClassIds;
    if (cleanIds.isEmpty) return true;
    if (classId == null || classId.trim().isEmpty) return false;
    return cleanIds.contains(classId.trim());
  }

  /// Mengecek apakah siswa dengan daftar [classIds] wajib melakukan verifikasi wajah pada sesi kegiatan ini.
  bool requiresFacialForClasses(Iterable<String> classIds) {
    if (!enableFacial) return false;
    final cleanIds = normalizedFacialEnabledClassIds;
    if (cleanIds.isEmpty) return true;
    return classIds.any((id) => cleanIds.contains(id.trim()));
  }

  static bool _isAdminOrPrincipalRole(String? role) {
    final r = (role ?? '').trim().toLowerCase();
    return r == 'admin' || r == 'superadmin' || r == 'super_admin' || r == 'principal' || r == 'kepala_sekolah' || r == 'headmaster';
  }

  static bool _isTeacherOrStaffRole(String? role) {
    final r = (role ?? '').trim().toLowerCase();
    return r == 'teacher' || r == 'guru' || r == 'staff' || r == 'staf' || r == 'employee' || r == 'pegawai' || r == 'operator';
  }

  /// Mengecek apakah [userId] termasuk guru/staf yang ditugaskan khusus di kegiatan ini.
  bool isAssignedOfficer(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    return normalizedAssignedOfficerIds.contains(userId.trim());
  }

  /// Mengecek apakah user dengan [userId] dan [role] dapat melakukan absensi/pemindaian pada kegiatan ini:
  /// - Admin & Principal selalu diizinkan.
  /// - Jika [assignedOfficerIds] kosong, maka semua Guru & Staff dapat melakukan absensi.
  /// - Jika [assignedOfficerIds] tidak kosong, hanya Petugas yang ditugaskan (`assignedOfficerIds`), Admin, dan Principal yang dapat melakukan absensi.
  bool canUserActAsOfficer(String? userId, String? role) {
    if (_isAdminOrPrincipalRole(role)) return true;
    final officers = normalizedAssignedOfficerIds;
    if (officers.isNotEmpty) {
      return isAssignedOfficer(userId);
    }
    return _isTeacherOrStaffRole(role);
  }

  /// Mengecek apakah user dapat mengubah status kehadiran (Dispensasi / Terlambat / Rekap)
  /// pada kegiatan ini tanpa bergantung pada tabel `attendanceOfficerRef` harian.
  bool canUserOverrideOrRecap(String? userId, String? role) {
    if (_isAdminOrPrincipalRole(role)) return true;
    final officers = normalizedAssignedOfficerIds;
    if (officers.isNotEmpty) {
      if (!allowOfficerStatusOverride) return false;
      return isAssignedOfficer(userId);
    }
    if (_isTeacherOrStaffRole(role)) {
      return allowOfficerStatusOverride;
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

  /// Label pendek kategori tipe jadwal untuk badge UI
  String get scheduleTypeBadgeLabel {
    switch (normalizedScheduleType) {
      case 'recurring':
        return AppHelper.translate('recurring_short');
      case 'date_range':
        return AppHelper.translate('date_range');
      default:
        return AppHelper.translate('one_time_date');
    }
  }

  /// Label ringkas jadwal untuk ditampilkan di UI
  String get formattedScheduleLabel {
    if (isRecurring) {
      return '${AppHelper.translate("recurring_schedule")} (${recurringDays.length} ${AppHelper.translate("days_label")})';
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

  /// Mengembalikan referensi koleksi rekapitulasi khusus kegiatan per tanggal (`dd-MM-yyyy`)
  CollectionReference getRecapsCollection(
    FirestoreReferences dbRefs,
    String dateStrDdMmYyyy,
  ) {
    return dbRefs.customAttendancesRef.doc(id).collection('daily_records').doc(dateStrDdMmYyyy).collection('recaps');
  }

  /// Mengembalikan referensi subcollection perizinan khusus pada sesi kegiatan ini:
  /// `school/{schoolId}/custom_attendances/{id}/permissions`
  CollectionReference getPermissionsCollection(FirestoreReferences dbRefs) {
    return dbRefs.customAttendancePermissionsRef(sessionId: id);
  }
}
