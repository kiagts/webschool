import 'package:cloud_firestore/cloud_firestore.dart';

/// Detail status per-slot jam pelajaran pada dokumen StudentPermissionModel
class PermissionSlotDetail {
  final int slotNumber;
  final String status; // 'present', 'permission', 'sick', 'absent'
  final String? note;
  final String? subjectId;
  final String? subjectName;
  final String? teacherId;
  final String? teacherName;
  final String? timeRange;

  PermissionSlotDetail({
    required this.slotNumber,
    required this.status,
    this.note,
    this.subjectId,
    this.subjectName,
    this.teacherId,
    this.teacherName,
    this.timeRange,
  });

  factory PermissionSlotDetail.fromMap(Map<String, dynamic> map) {
    return PermissionSlotDetail(
      slotNumber: map['slot_number'] is int ? map['slot_number'] as int : int.tryParse(map['slot_number']?.toString() ?? '0') ?? 0,
      status: map['status'] ?? 'permission',
      note: map['note'],
      subjectId: map['subject_id'],
      subjectName: map['subject_name'],
      teacherId: map['teacher_id'],
      teacherName: map['teacher_name'],
      timeRange: map['time_range'],
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'slot_number': slotNumber,
      'status': status,
      'note': note,
      'subject_id': subjectId,
      'subject_name': subjectName,
      'teacher_id': teacherId,
      'teacher_name': teacherName,
      'time_range': timeRange,
    };
    map.removeWhere((_, v) => v == null);
    return map;
  }

  PermissionSlotDetail copyWith({
    int? slotNumber,
    String? status,
    String? note,
    String? subjectId,
    String? subjectName,
    String? teacherId,
    String? teacherName,
    String? timeRange,
  }) {
    return PermissionSlotDetail(
      slotNumber: slotNumber ?? this.slotNumber,
      status: status ?? this.status,
      note: note ?? this.note,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      teacherId: teacherId ?? this.teacherId,
      teacherName: teacherName ?? this.teacherName,
      timeRange: timeRange ?? this.timeRange,
    );
  }
}

class StudentPermissionModel {
  final String? id;
  final String studentId;
  final String studentName;
  final String classroomId;
  final String className;

  /// Kategori penanganan / izin:
  /// 'sick' (Sakit), 'permission' (Izin), 'dispensation' (Dispensasi),
  /// 'counseling' (Bimbingan / BK), 'problem' (Bermasalah / Pelanggaran),
  /// 'early_leave' (Pulang Cepat), 'suspension' (Skorsing), 'other' (Lainnya)
  final String permissionType;

  /// Status absensi utama: 'present', 'sick', 'permission', 'absent', 'late', 'early'
  final String attendanceStatus;

  final String reason;
  final Timestamp startDate;
  final Timestamp endDate;
  final String issuerId;
  final String issuerName;
  final Timestamp createdAt;

  /// Attachment & Signature (opsional)
  final String? attachment;
  final String? signature;

  // ===========================================================================
  // 🔹 FIELD BARU: DUKUNGAN PER-SLOT JAM PELAJARAN & PENANGANAN KHUSUS
  // ===========================================================================
  /// Jika `true`, berlaku sehari penuh / rentang tanggal (semua jam pelajaran).
  /// Jika `false`, berlaku khusus pada jam pelajaran (`slotNumbers` / `slotDetails`).
  final bool isFullDay;

  /// Jika `isFullDay == false`, apakah status ini juga mengubah status harian global di Rekap?
  final bool affectDailyStatus;

  /// Daftar nomor slot jam pelajaran yang terdampak (mis. [1, 2, 3])
  final List<int> slotNumbers;

  /// Detail status & catatan spesifik per slot (key: nomor slot dalam String, mis. "1", "2")
  final Map<String, PermissionSlotDetail> slotDetails;

  StudentPermissionModel({
    this.id,
    required this.studentId,
    required this.studentName,
    required this.classroomId,
    required this.className,
    required this.permissionType,
    required this.attendanceStatus,
    required this.reason,
    required this.startDate,
    required this.endDate,
    required this.issuerId,
    required this.issuerName,
    required this.createdAt,
    this.attachment,
    this.signature,
    this.isFullDay = true,
    this.affectDailyStatus = true,
    this.slotNumbers = const [],
    this.slotDetails = const {},
  });

  /// Mengecek apakah dokumen izin/penanganan ini aktif pada tanggal `targetDate`
  bool appliesToDate(DateTime targetDate) {
    final dayOnly = DateTime(targetDate.year, targetDate.month, targetDate.day);
    final s = startDate.toDate();
    final e = endDate.toDate();
    final start = DateTime(s.year, s.month, s.day);
    final end = DateTime(e.year, e.month, e.day, 23, 59, 59);
    return !dayOnly.isBefore(start) && !dayOnly.isAfter(end);
  }

  /// Mengambil detail status untuk slot tertentu (mendukung baik mode Full-Day maupun Per-Slot)
  PermissionSlotDetail? resolveForSlot(int slotNum) {
    if (isFullDay) {
      return PermissionSlotDetail(
        slotNumber: slotNum,
        status: attendanceStatus,
        note: reason,
      );
    }
    final key = slotNum.toString();
    if (slotDetails.containsKey(key)) {
      final detail = slotDetails[key]!;
      return PermissionSlotDetail(
        slotNumber: slotNum,
        status: detail.status,
        note: (detail.note != null && detail.note!.trim().isNotEmpty) ? detail.note : reason,
        subjectId: detail.subjectId,
        subjectName: detail.subjectName,
        teacherId: detail.teacherId,
        teacherName: detail.teacherName,
        timeRange: detail.timeRange,
      );
    }
    if (slotNumbers.contains(slotNum)) {
      return PermissionSlotDetail(
        slotNumber: slotNum,
        status: attendanceStatus,
        note: reason,
      );
    }
    return null;
  }

  /// Label kategori yang ramah pengguna untuk tampilan UI
  String get categoryLabel {
    switch (permissionType) {
      case 'sick':
        return 'Sakit';
      case 'permission':
        return 'Izin';
      case 'dispensation':
        return 'Dispensasi';
      case 'counseling':
        return 'Panggilan BK';
      case 'problem':
        return 'Penanganan Kasus';
      case 'early_leave':
        return 'Pulang Cepat';
      case 'suspension':
        return 'Skorsing';
      case 'other':
        return 'Lainnya';
      default:
        return 'Izin';
    }
  }

  factory StudentPermissionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    final parsedSlotDetails = <String, PermissionSlotDetail>{};
    if (data['slot_details'] is Map) {
      (data['slot_details'] as Map).forEach((k, v) {
        if (v is Map) {
          parsedSlotDetails[k.toString()] = PermissionSlotDetail.fromMap(Map<String, dynamic>.from(v));
        }
      });
    }

    final List<int> parsedSlotNumbers = [];
    if (data['slot_numbers'] is List) {
      for (final item in (data['slot_numbers'] as List)) {
        final parsed = item is int ? item : int.tryParse(item?.toString() ?? '');
        if (parsed != null) parsedSlotNumbers.add(parsed);
      }
    } else if (parsedSlotDetails.isNotEmpty) {
      for (final k in parsedSlotDetails.keys) {
        final parsed = int.tryParse(k);
        if (parsed != null) parsedSlotNumbers.add(parsed);
      }
    }
    parsedSlotNumbers.sort();

    final bool fullDay = data['is_full_day'] ?? parsedSlotNumbers.isEmpty;

    return StudentPermissionModel(
      id: doc.id,
      studentId: data['student_id'] ?? '',
      studentName: data['student_name'] ?? 'Unknown',
      classroomId: data['classroom_id'] ?? '',
      className: data['class_name'] ?? '-',
      permissionType: data['permission_type'] ?? 'permission',
      attendanceStatus: data['attendance_status'] ?? 'permission',
      reason: data['reason'] ?? '',
      startDate: data['start_date'] ?? Timestamp.now(),
      endDate: data['end_date'] ?? Timestamp.now(),
      issuerId: data['issuer_id'] ?? '',
      issuerName: data['issuer_name'] ?? '',
      createdAt: data['created_at'] ?? Timestamp.now(),
      attachment: data['attachment'],
      signature: data['signature'],
      isFullDay: fullDay,
      affectDailyStatus: data['affect_daily_status'] ?? fullDay,
      slotNumbers: parsedSlotNumbers,
      slotDetails: parsedSlotDetails,
    );
  }

  Map<String, dynamic> toFirestore() {
    final slotsMap = <String, dynamic>{};
    slotDetails.forEach((k, v) => slotsMap[k] = v.toMap());

    return {
      'student_id': studentId,
      'student_name': studentName,
      'classroom_id': classroomId,
      'class_name': className,
      'permission_type': permissionType,
      'attendance_status': attendanceStatus,
      'reason': reason,
      'start_date': startDate,
      'end_date': endDate,
      'issuer_id': issuerId,
      'issuer_name': issuerName,
      'created_at': createdAt,
      'attachment': attachment,
      'signature': signature,
      'is_full_day': isFullDay,
      'affect_daily_status': isFullDay ? true : affectDailyStatus,
      'slot_numbers': isFullDay ? <int>[] : slotNumbers,
      'slot_details': isFullDay ? <String, dynamic>{} : slotsMap,
    };
  }
}
