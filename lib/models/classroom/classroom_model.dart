import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum ClassroomStatus { active, inactive }

/// Model untuk anggota struktur organisasi kelas (Dewan Pembina Guru & Hierarki Pengurus Inti Siswa)
/// Mendukung:
/// - `key` / `roleKey` standar:
///   - Siswa: `'captain'` (Level 1), `'vice_captain'` (Level 2), `'secretary'` (Level 3), `'treasurer'` (Level 4), `'coordinator'` (Level 5), `'member'` (Level 6)
///   - Guru: `'homeroom_teacher'` (Level 1), `'co_homeroom_teacher'` (Level 2), `'pastoral_advisor'` (Level 3), `'academic_advisor'` (Level 4)
/// - `name` / `roleTitle` bebas/dinamis (contoh: "Ketua Kelas", "Class Captain", "Komti", "Bendahara 1")
/// - `level` hierarki dinamis (1 = tertinggi, 2, 3, 4, dst.)
class ClassroomStructureMember {
  String id;
  String roleTitle; // Nama jabatan bebas/dinamis (contoh: "Ketua Kelas", "Class Captain", "Wali Kelas")
  String roleKey; // Key jenis struktur standar: 'captain' | 'vice_captain' | 'secretary' | 'treasurer' | 'coordinator' | 'member' | 'homeroom_teacher' | 'co_homeroom_teacher' | 'pastoral_advisor' | 'academic_advisor'
  int level; // Level hierarki dinamis (1, 2, 3, 4, 5, 6...)
  String memberType; // 'teacher' | 'student'
  String userId;
  String userName;
  String? userImage;
  String? userIdNumber; // NIP / NISN / regId
  int orderIndex;
  bool isJournalOfficer; // Jika true dan memberType == 'student', otomatis berhak mengisi Jurnal Kelas

  ClassroomStructureMember({
    required this.id,
    required this.roleTitle,
    String? roleKey,
    int? level,
    this.memberType = 'student',
    required this.userId,
    required this.userName,
    this.userImage,
    this.userIdNumber,
    this.orderIndex = 0,
    this.isJournalOfficer = false,
  }) : roleKey = normalizeRoleKey(roleKey, roleTitle, memberType),
       level = (level != null && level > 0)
           ? level
           : defaultLevelForKey(
               normalizeRoleKey(roleKey, roleTitle, memberType),
               memberType,
             );

  /// Alias sesuai skema `{ key, name, level }`
  String get key => roleKey;
  String get name => roleTitle;

  static String normalizeRoleKey(
    String? rawRoleKey,
    String title,
    String memberType,
  ) {
    final cleanKey = (rawRoleKey ?? '').trim().toLowerCase();
    if (memberType == 'teacher') {
      if (cleanKey == 'homeroom_teacher' || cleanKey == 'co_homeroom_teacher' || cleanKey == 'pastoral_advisor' || cleanKey == 'academic_advisor') {
        return cleanKey;
      }
      return inferRoleKey(title, memberType);
    }

    // Normalisasi key siswa standar & kompatibilitas mundur
    switch (cleanKey) {
      case 'captain':
      case 'class_president':
      case 'president':
      case 'leader':
        return 'captain';
      case 'vice_captain':
      case 'vice_president':
      case 'deputy':
        return 'vice_captain';
      case 'secretary':
        return 'secretary';
      case 'treasurer':
        return 'treasurer';
      case 'coordinator':
      case 'section_head':
        return 'coordinator';
      case 'member':
      case 'student_board':
        final inferred = inferRoleKey(title, memberType);
        if (inferred != 'member') return inferred;
        return 'member';
      default:
        if (cleanKey.isNotEmpty) return cleanKey;
        return inferRoleKey(title, memberType);
    }
  }

  static String inferRoleKey(String title, String memberType) {
    final t = title.trim().toLowerCase();
    if (memberType == 'teacher') {
      if (t.contains('wakil wali') || t.contains('co-homeroom') || t.contains('co homeroom') || t.contains('assistant') || t.contains('pendamping')) {
        return 'co_homeroom_teacher';
      }
      if (t.contains('pastoral') || t.contains('karakter') || t.contains('character') || t.contains('bk') || t.contains('wellbeing') || t.contains('keagamaan')) {
        return 'pastoral_advisor';
      }
      if (t.contains('akademik') || t.contains('academic') || t.contains('grade advisor')) {
        return 'academic_advisor';
      }
      return 'homeroom_teacher';
    }

    // Student Hierarchy Inference
    if (t.contains('wakil') || t.contains('vice') || t.contains('deputy')) {
      return 'vice_captain';
    }
    if (t.contains('ketua') || t.contains('president') || t.contains('leader') || t.contains('captain') || t.contains('komti')) {
      return 'captain';
    }
    if (t.contains('sekretaris') || t.contains('secretary')) {
      return 'secretary';
    }
    if (t.contains('bendahara') || t.contains('treasurer')) {
      return 'treasurer';
    }
    if (t.contains('koordinator') || t.contains('coordinator') || t.contains('seksi') || t.contains('head')) {
      return 'coordinator';
    }
    return 'member';
  }

  static int defaultLevelForKey(String roleKey, String memberType) {
    if (memberType == 'teacher') {
      switch (roleKey) {
        case 'homeroom_teacher':
          return 1;
        case 'co_homeroom_teacher':
          return 2;
        case 'pastoral_advisor':
          return 3;
        case 'academic_advisor':
          return 4;
        default:
          return 5;
      }
    } else {
      switch (roleKey) {
        case 'captain':
        case 'class_president':
          return 1;
        case 'vice_captain':
        case 'vice_president':
          return 2;
        case 'secretary':
          return 3;
        case 'treasurer':
          return 4;
        case 'coordinator':
          return 5;
        case 'member':
        case 'student_board':
        default:
          return 6;
      }
    }
  }

  bool get isTeacherRole => memberType == 'teacher';

  bool get isPrimaryHomeroomRole => isTeacherRole && roleKey == 'homeroom_teacher';

  bool get isCoHomeroomRole => isTeacherRole && roleKey == 'co_homeroom_teacher';

  bool get isAdvisorRole => isTeacherRole && (roleKey == 'pastoral_advisor' || roleKey == 'academic_advisor');

  /// Tingkatan hierarki posisi dinamis (1 = Tertinggi di kelompoknya)
  int get hierarchyRank => level > 0 ? level : defaultLevelForKey(roleKey, memberType);

  factory ClassroomStructureMember.fromMap(
    Map<String, dynamic> map, {
    int fallbackOrder = 0,
  }) {
    final String mType = (map['member_type'] as String? ?? 'student').trim().toLowerCase();
    final String resolvedType = mType == 'teacher' ? 'teacher' : 'student';
    final String title = (map['role_title'] as String? ?? map['name'] as String? ?? '').trim();
    final String rKey = (map['role_key'] as String? ?? map['key'] as String? ?? '').trim();
    final String normalizedKey = normalizeRoleKey(rKey, title, resolvedType);

    final dynamic rawLevel = map['level'] ?? map['hierarchy_level'];
    final int? parsedLevel = rawLevel is int ? rawLevel : int.tryParse('${rawLevel ?? ''}');

    return ClassroomStructureMember(
      id: (map['id'] as String?)?.trim().isNotEmpty == true ? map['id'] as String : 'role_${DateTime.now().microsecondsSinceEpoch}_$fallbackOrder',
      roleTitle: title,
      roleKey: normalizedKey,
      level: (parsedLevel != null && parsedLevel > 0) ? parsedLevel : defaultLevelForKey(normalizedKey, resolvedType),
      memberType: resolvedType,
      userId: (map['user_id'] as String? ?? '').trim(),
      userName: (map['user_name'] as String? ?? '').trim(),
      userImage: map['user_image'] as String?,
      userIdNumber: map['user_id_number'] as String?,
      orderIndex: map['order_index'] is int ? map['order_index'] as int : int.tryParse('${map['order_index'] ?? fallbackOrder}') ?? fallbackOrder,
      isJournalOfficer: map['is_journal_officer'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    final normalizedKey = normalizeRoleKey(roleKey, roleTitle, memberType);
    final effectiveLevel = level > 0 ? level : defaultLevelForKey(normalizedKey, memberType);
    return {
      'id': id,
      'key': normalizedKey,
      'role_key': normalizedKey,
      'name': roleTitle.trim(),
      'role_title': roleTitle.trim(),
      'level': effectiveLevel,
      'hierarchy_level': effectiveLevel,
      'member_type': memberType,
      'user_id': userId.trim(),
      'user_name': userName.trim(),
      if (userImage != null && userImage!.trim().isNotEmpty) 'user_image': userImage,
      if (userIdNumber != null && userIdNumber!.trim().isNotEmpty) 'user_id_number': userIdNumber,
      'order_index': orderIndex,
      'is_journal_officer': isJournalOfficer,
    };
  }

  ClassroomStructureMember copyWith({
    String? id,
    String? roleTitle,
    String? roleKey,
    int? level,
    String? memberType,
    String? userId,
    String? userName,
    String? userImage,
    String? userIdNumber,
    int? orderIndex,
    bool? isJournalOfficer,
  }) {
    final nextType = memberType ?? this.memberType;
    final nextTitle = roleTitle ?? this.roleTitle;
    final nextKey = roleKey != null ? normalizeRoleKey(roleKey, nextTitle, nextType) : (roleTitle != null && this.roleKey.isEmpty ? inferRoleKey(nextTitle, nextType) : this.roleKey);
    return ClassroomStructureMember(
      id: id ?? this.id,
      roleTitle: nextTitle,
      roleKey: nextKey,
      level: level ?? this.level,
      memberType: nextType,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userImage: userImage ?? this.userImage,
      userIdNumber: userIdNumber ?? this.userIdNumber,
      orderIndex: orderIndex ?? this.orderIndex,
      isJournalOfficer: isJournalOfficer ?? this.isJournalOfficer,
    );
  }
}

/// Anggota di dalam sebuah Tim / Komite Kelas (`ClassroomTeam`)
class ClassroomTeamMember {
  String userId;
  String userName;
  String? userImage;
  String? userIdNumber;
  bool isLeader; // true = Koordinator / Ketua Tim, false = Anggota Tim

  ClassroomTeamMember({
    required this.userId,
    required this.userName,
    this.userImage,
    this.userIdNumber,
    this.isLeader = false,
  });

  factory ClassroomTeamMember.fromMap(Map<String, dynamic> map) {
    return ClassroomTeamMember(
      userId: (map['user_id'] as String? ?? '').trim(),
      userName: (map['user_name'] as String? ?? '').trim(),
      userImage: map['user_image'] as String?,
      userIdNumber: map['user_id_number'] as String?,
      isLeader: map['is_leader'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'user_id': userId.trim(),
      'user_name': userName.trim(),
      if (userImage != null && userImage!.trim().isNotEmpty) 'user_image': userImage,
      if (userIdNumber != null && userIdNumber!.trim().isNotEmpty) 'user_id_number': userIdNumber,
      'is_leader': isLeader,
    };
  }

  ClassroomTeamMember copyWith({
    String? userId,
    String? userName,
    String? userImage,
    String? userIdNumber,
    bool? isLeader,
  }) {
    return ClassroomTeamMember(
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userImage: userImage ?? this.userImage,
      userIdNumber: userIdNumber ?? this.userIdNumber,
      isLeader: isLeader ?? this.isLeader,
    );
  }
}

/// Model Tim / Seksi / Komite Kelas yang dibentuk oleh Wali Kelas
class ClassroomTeam {
  String id;
  String name; // Nama Tim / Komite Bebas
  String categoryKey; // 'security' | 'religion' | 'cleanliness' | 'logistics' | 'academic' | 'wellbeing' | 'custom'
  String description; // Deskripsi singkat tugas / jadwal tim
  int orderIndex;
  bool isJournalOfficerTeam; // Jika true, anggota tim ini juga diberi akses Petugas Jurnal Kelas
  List<ClassroomTeamMember> members;

  ClassroomTeam({
    required this.id,
    required this.name,
    String? categoryKey,
    this.description = '',
    this.orderIndex = 0,
    this.isJournalOfficerTeam = false,
    List<ClassroomTeamMember>? members,
  }) : categoryKey = (categoryKey != null && categoryKey.trim().isNotEmpty) ? categoryKey.trim() : inferCategoryKey(name),
       members = members ?? <ClassroomTeamMember>[];

  static String inferCategoryKey(String teamName) {
    final lower = teamName.trim().toLowerCase();
    if (lower.contains('keamanan') || lower.contains('ketertiban') || lower.contains('disiplin') || lower.contains('safety') || lower.contains('security') || lower.contains('discipline')) {
      return 'security';
    }
    if (lower.contains('agama') || lower.contains('keagamaan') || lower.contains('rohis') || lower.contains('kerohanian') || lower.contains('ibadah') || lower.contains('faith') || lower.contains('religion')) {
      return 'religion';
    }
    if (lower.contains('kebersihan') || lower.contains('piket') || lower.contains('lingkungan') || lower.contains('clean') || lower.contains('eco') || lower.contains('environment')) {
      return 'cleanliness';
    }
    if (lower.contains('peralatan') || lower.contains('inventaris') || lower.contains('sarpras') || lower.contains('it') || lower.contains('teknologi') || lower.contains('media') || lower.contains('logistics')) {
      return 'logistics';
    }
    if (lower.contains('akademik') || lower.contains('literasi') || lower.contains('belajar') || lower.contains('academic') || lower.contains('tutor')) {
      return 'academic';
    }
    if (lower.contains('sosial') || lower.contains('kesejahteraan') || lower.contains('kesehatan') || lower.contains('uks') || lower.contains('wellbeing') || lower.contains('care') || lower.contains('pastoral')) {
      return 'wellbeing';
    }
    return 'custom';
  }

  ClassroomTeamMember? get leader {
    for (final m in members) {
      if (m.isLeader) return m;
    }
    return members.isNotEmpty ? members.first : null;
  }

  List<ClassroomTeamMember> get regularMembers {
    final l = leader;
    if (l == null) return const [];
    return members.where((m) => m.userId != l.userId).toList();
  }

  bool hasMember(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    final clean = userId.trim();
    return members.any((m) => m.userId == clean);
  }

  bool isUserTeamLeader(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    final l = leader;
    return l != null && l.userId == userId.trim();
  }

  factory ClassroomTeam.fromMap(
    Map<String, dynamic> map, {
    int fallbackOrder = 0,
  }) {
    final List<ClassroomTeamMember> parsedMembers = [];
    if (map['members'] is List) {
      for (final item in (map['members'] as List)) {
        if (item is Map) {
          final m = ClassroomTeamMember.fromMap(Map<String, dynamic>.from(item));
          if (m.userId.isNotEmpty) {
            parsedMembers.add(m);
          }
        }
      }
    }
    final String tName = (map['name'] as String? ?? '').trim();
    final String cKey = (map['category_key'] as String? ?? '').trim();

    return ClassroomTeam(
      id: (map['id'] as String?)?.trim().isNotEmpty == true ? map['id'] as String : 'team_${DateTime.now().microsecondsSinceEpoch}_$fallbackOrder',
      name: tName,
      categoryKey: cKey.isNotEmpty ? cKey : inferCategoryKey(tName),
      description: (map['description'] as String? ?? '').trim(),
      orderIndex: map['order_index'] is int ? map['order_index'] as int : int.tryParse('${map['order_index'] ?? fallbackOrder}') ?? fallbackOrder,
      isJournalOfficerTeam: map['is_journal_officer_team'] == true,
      members: parsedMembers,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name.trim(),
      'category_key': categoryKey.trim().isEmpty ? inferCategoryKey(name) : categoryKey.trim(),
      if (description.trim().isNotEmpty) 'description': description.trim(),
      'order_index': orderIndex,
      'is_journal_officer_team': isJournalOfficerTeam,
      'members': members.map((m) => m.toMap()).toList(),
    };
  }

  ClassroomTeam copyWith({
    String? id,
    String? name,
    String? categoryKey,
    String? description,
    int? orderIndex,
    bool? isJournalOfficerTeam,
    List<ClassroomTeamMember>? members,
  }) {
    final nextName = name ?? this.name;
    return ClassroomTeam(
      id: id ?? this.id,
      name: nextName,
      categoryKey: categoryKey ?? (name != null ? inferCategoryKey(nextName) : this.categoryKey),
      description: description ?? this.description,
      orderIndex: orderIndex ?? this.orderIndex,
      isJournalOfficerTeam: isJournalOfficerTeam ?? this.isJournalOfficerTeam,
      members: members ?? this.members.map((e) => e.copyWith()).toList(),
    );
  }
}

/// Model untuk siswa yang ditugaskan sebagai Petugas Jurnal & Absensi Kelas
class ClassroomJournalOfficer {
  String userId;
  String userName;
  String? userImage;
  String? userIdNumber; // NISN / Student ID
  String roleLabel; // Contoh: "Petugas Jurnal", "Sekretaris Kelas", "Ketua Kelas"
  int assignedAtMs;
  String? assignedById;
  String? assignedByName;

  ClassroomJournalOfficer({
    required this.userId,
    required this.userName,
    this.userImage,
    this.userIdNumber,
    this.roleLabel = 'Petugas Jurnal',
    int? assignedAtMs,
    this.assignedById,
    this.assignedByName,
  }) : assignedAtMs = assignedAtMs ?? DateTime.now().millisecondsSinceEpoch;

  factory ClassroomJournalOfficer.fromMap(Map<String, dynamic> map) {
    return ClassroomJournalOfficer(
      userId: (map['user_id'] as String? ?? '').trim(),
      userName: (map['user_name'] as String? ?? '').trim(),
      userImage: map['user_image'] as String?,
      userIdNumber: map['user_id_number'] as String?,
      roleLabel: (map['role_label'] as String?)?.trim().isNotEmpty == true ? (map['role_label'] as String).trim() : 'Petugas Jurnal',
      assignedAtMs: map['assigned_at_ms'] is int ? map['assigned_at_ms'] as int : int.tryParse('${map['assigned_at_ms'] ?? 0}') ?? DateTime.now().millisecondsSinceEpoch,
      assignedById: map['assigned_by_id'] as String?,
      assignedByName: map['assigned_by_name'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'user_id': userId.trim(),
      'user_name': userName.trim(),
      if (userImage != null && userImage!.trim().isNotEmpty) 'user_image': userImage,
      if (userIdNumber != null && userIdNumber!.trim().isNotEmpty) 'user_id_number': userIdNumber,
      'role_label': roleLabel.trim().isEmpty ? 'Petugas Jurnal' : roleLabel.trim(),
      'assigned_at_ms': assignedAtMs,
      if (assignedById != null && assignedById!.isNotEmpty) 'assigned_by_id': assignedById,
      if (assignedByName != null && assignedByName!.isNotEmpty) 'assigned_by_name': assignedByName,
    };
  }

  ClassroomJournalOfficer copyWith({
    String? userId,
    String? userName,
    String? userImage,
    String? userIdNumber,
    String? roleLabel,
    int? assignedAtMs,
    String? assignedById,
    String? assignedByName,
  }) {
    return ClassroomJournalOfficer(
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userImage: userImage ?? this.userImage,
      userIdNumber: userIdNumber ?? this.userIdNumber,
      roleLabel: roleLabel ?? this.roleLabel,
      assignedAtMs: assignedAtMs ?? this.assignedAtMs,
      assignedById: assignedById ?? this.assignedById,
      assignedByName: assignedByName ?? this.assignedByName,
    );
  }
}

class ClassroomModel {
  String? id;
  String? name;
  String? code;
  String? image;
  String? runningYear;
  String? status;
  String? note;
  List<dynamic>? searchIndex;
  String? departmentId; // Links to DepartmentModel, nullable
  String? facultyId; // Links to FacultyModel, nullable
  String? trackMajorId; // Links to TrackMajorModel, nullable
  String? sectionId; // Links to SectionModel, nullable
  String? studyYearId; // Links to StudyYearModel, nullable

  // --- Dynamic Classroom Structure & Homeroom Teacher ---
  String? homeroomTeacherId;
  String? homeroomTeacherName;
  String? homeroomTeacherImage;
  List<ClassroomStructureMember> structureMembers;

  // --- Dynamic Classroom Teams / Committees (Keamanan, Keagamaan, Kebersihan, Akademik, dll.) ---
  List<ClassroomTeam> classroomTeams;

  // --- Dynamic Class Journal Officers (Student IDs authorized for per-period attendance & teacher journal) ---
  List<String> journalOfficerIds;
  List<ClassroomJournalOfficer> journalOfficers;

  ClassroomModel({
    this.id,
    this.name,
    this.code,
    this.image,
    this.runningYear,
    this.status,
    this.note,
    this.searchIndex,
    this.departmentId,
    this.facultyId,
    this.trackMajorId,
    this.sectionId,
    this.studyYearId,
    this.homeroomTeacherId,
    this.homeroomTeacherName,
    this.homeroomTeacherImage,
    List<ClassroomStructureMember>? structureMembers,
    List<ClassroomTeam>? classroomTeams,
    List<String>? journalOfficerIds,
    List<ClassroomJournalOfficer>? journalOfficers,
  }) : structureMembers = structureMembers ?? <ClassroomStructureMember>[],
       classroomTeams = classroomTeams ?? <ClassroomTeam>[],
       journalOfficerIds = journalOfficerIds ?? <String>[],
       journalOfficers = journalOfficers ?? <ClassroomJournalOfficer>[];

  /// Daftar anggota struktur Guru yang diurutkan sesuai level hierarki (`Wali Kelas` -> `Wakil Wali` -> `Pembina`)
  List<ClassroomStructureMember> get orderedTeacherStructureMembers {
    final list = structureMembers.where((m) => m.memberType == 'teacher' && m.userName.trim().isNotEmpty).toList();
    list.sort((a, b) {
      final cmpLevel = a.level.compareTo(b.level);
      if (cmpLevel != 0) return cmpLevel;
      final cmpDef =
          ClassroomStructureMember.defaultLevelForKey(
            a.roleKey,
            a.memberType,
          ).compareTo(
            ClassroomStructureMember.defaultLevelForKey(b.roleKey, b.memberType),
          );
      if (cmpDef != 0) return cmpDef;
      return a.orderIndex.compareTo(b.orderIndex);
    });
    return list;
  }

  /// Daftar anggota struktur Siswa yang diurutkan sesuai level hierarki (`Level 1 Captain` -> `Level 2 Vice Captain` -> `Level 3 Secretary` -> `Level 4 Treasurer` -> dst.)
  List<ClassroomStructureMember> get orderedStudentStructureMembers {
    final list = structureMembers.where((m) => m.memberType != 'teacher' && m.userName.trim().isNotEmpty).toList();
    list.sort((a, b) {
      final cmpLevel = a.level.compareTo(b.level);
      if (cmpLevel != 0) return cmpLevel;
      final cmpDef =
          ClassroomStructureMember.defaultLevelForKey(
            a.roleKey,
            a.memberType,
          ).compareTo(
            ClassroomStructureMember.defaultLevelForKey(b.roleKey, b.memberType),
          );
      if (cmpDef != 0) return cmpDef;
      return a.orderIndex.compareTo(b.orderIndex);
    });
    return list;
  }

  /// Mengecek apakah seorang siswa (`userId`) adalah Petugas Jurnal Kelas yang sah
  bool isStudentJournalOfficer(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    final cleanId = userId.trim();
    if (journalOfficerIds.contains(cleanId)) return true;
    if (journalOfficers.any((o) => o.userId == cleanId)) return true;
    if (structureMembers.any((m) => m.userId == cleanId && m.isJournalOfficer)) {
      return true;
    }
    if (classroomTeams.any((t) => t.isJournalOfficerTeam && t.hasMember(cleanId))) {
      return true;
    }
    return false;
  }

  /// Mengecek apakah seorang guru (`userId`) adalah Wali Kelas Utama (`homeroom_teacher`)
  bool isPrimaryHomeroomTeacher(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    final cleanId = userId.trim();
    if (homeroomTeacherId != null && homeroomTeacherId!.trim() == cleanId) {
      return true;
    }
    return structureMembers.any(
      (m) => m.userId == cleanId && m.isPrimaryHomeroomRole,
    );
  }

  /// Mengecek apakah seorang guru (`userId`) adalah Wakil Wali Kelas (`co_homeroom_teacher`)
  bool isCoHomeroomTeacher(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    final cleanId = userId.trim();
    return structureMembers.any(
      (m) => m.userId == cleanId && m.isCoHomeroomRole,
    );
  }

  /// Mengecek apakah seorang guru (`userId`) adalah Wakil Wali Kelas (`co_homeroom_teacher`) atau Pembina Kelas (`pastoral_advisor` / `academic_advisor`)
  bool isCoHomeroomOrAdvisorTeacher(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    final cleanId = userId.trim();
    return structureMembers.any(
      (m) => m.userId == cleanId && m.isTeacherRole && !m.isPrimaryHomeroomRole,
    );
  }

  /// Mengecek apakah seorang guru (`userId`) ditugaskan di struktur kelas ini
  /// (baik sebagai Wali Kelas, Wakil Wali Kelas / Co-Wali Kelas, Pembina Karakter/Pastoral, Pembina Akademik, maupun peran guru lainnya di struktur kelas).
  bool isTeacherInClassStructure(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    final cleanId = userId.trim();
    if (homeroomTeacherId != null && homeroomTeacherId!.trim() == cleanId) {
      return true;
    }
    return structureMembers.any(
      (m) => m.isTeacherRole && m.userId.trim() == cleanId,
    );
  }

  /// Mengecek apakah seorang guru (`userId`) adalah Wali Kelas, Wakil Wali Kelas, atau Guru Pembina di struktur kelas
  bool isHomeroomTeacher(String? userId) {
    return isTeacherInClassStructure(userId);
  }

  /// Mengecek apakah seorang guru berhak mengatur struktur pengurus siswa, tim kelas, dan petugas jurnal.
  /// HANYA Wali Kelas atau Co-Wali Kelas yang sudah ditunjuk di kelas ini (TIDAK terbuka untuk sembarang guru mapel).
  bool canTeacherManageClassroom(String? userId) {
    if (userId == null || userId.trim().isEmpty) return false;
    return isPrimaryHomeroomTeacher(userId) || isCoHomeroomTeacher(userId);
  }

  /// Hak Edit Struktur Siswa, Tim Kelas & Petugas Jurnal:
  /// - Admin & Principal: BISA
  /// - Guru / Staff: HANYA Wali Kelas (`homeroom_teacher`) atau Co-Wali Kelas (`co_homeroom_teacher`)
  /// - Guru Mapel biasa, Siswa, Orang Tua: TIDAK BISA (Hanya Mode Lihat)
  bool canUserEditStudentStructure(String? userId, String? role) {
    final r = (role ?? '').trim().toLowerCase();
    if (r == 'admin' || r == 'principal') return true;
    if (r == 'teacher' || r == 'staff') {
      return canTeacherManageClassroom(userId);
    }
    return false;
  }

  /// Hak Menambah / Mengubah / Menghapus Peran Guru (Wali Kelas, Wakil Wali Kelas, Pembina) di Struktur Kelas:
  /// - HANYA Admin & Principal
  bool canUserEditTeacherStructure(String? userId, String? role) {
    final r = (role ?? '').trim().toLowerCase();
    return r == 'admin' || r == 'principal';
  }

  /// Mengambil kode peran guru di kelas ini:
  /// `'homeroom_teacher'` | `'co_homeroom_teacher'` | `'pastoral_advisor'` | `'academic_advisor'` | `'subject_teacher'`
  String getTeacherRoleKeyInClass(String? userId) {
    if (userId == null || userId.trim().isEmpty) return 'subject_teacher';
    final cleanId = userId.trim();
    if (homeroomTeacherId != null && homeroomTeacherId!.trim() == cleanId) {
      return 'homeroom_teacher';
    }
    for (final m in structureMembers) {
      if (m.isTeacherRole && m.userId == cleanId) {
        return m.roleKey.isNotEmpty ? m.roleKey : 'homeroom_teacher';
      }
    }
    return 'subject_teacher';
  }

  /// Mengambil label jabatan khusus guru di struktur kelas (jika Wali Kelas / Co-Homeroom / Advisor)
  String? getTeacherRoleTitleInClass(String? userId) {
    if (userId == null || userId.trim().isEmpty) return null;
    final cleanId = userId.trim();
    for (final m in structureMembers) {
      if (m.isTeacherRole && m.userId == cleanId && m.roleTitle.trim().isNotEmpty) {
        return m.roleTitle.trim();
      }
    }
    return null;
  }

  /// Mengambil seluruh Tim Kelas yang diikuti oleh seorang siswa
  List<ClassroomTeam> getTeamsForStudent(String? userId) {
    if (userId == null || userId.trim().isEmpty) return const [];
    final cleanId = userId.trim();
    return classroomTeams.where((t) => t.hasMember(cleanId)).toList();
  }

  /// Mengecek apakah pengguna saat ini berhak melihat & mengakses Jurnal Kelas:
  /// - Admin (`admin`) & Kepala Sekolah (`principal`)
  /// - Guru / Staff yang ditugaskan di struktur kelas (`isTeacherInClassStructure(userId)` — Wali Kelas, Co-Wali Kelas, Advisor Level 1..6)
  /// - Siswa yang khusus ditugaskan di Petugas Jurnal Kelas (`student` dengan `isStudentJournalOfficer(userId)`)
  /// Selain kelompok di atas, Jurnal Kelas disembunyikan sepenuhnya.
  bool canAccessClassJournal(String? userId, String? role) {
    final r = (role ?? '').trim().toLowerCase();
    if (r == 'admin' || r == 'principal') return true;
    if (userId == null || userId.trim().isEmpty) return false;
    if (r == 'teacher' || r == 'staff') {
      return isTeacherInClassStructure(userId);
    }
    if (r == 'student') {
      return isStudentJournalOfficer(userId);
    }
    return false;
  }

  /// Hak melihat daftar & identitas Petugas Jurnal Kelas di ClassOrganizationComponent (Demi Privasi & Mencegah Intimidasi Siswa):
  /// - HANYA Admin (`admin`), Kepala Sekolah (`principal`), dan Guru/Staff yang masuk di dalam organisasi kelas (`isTeacherInClassStructure(userId)` baik sebagai Wali Kelas, Co-Wali Kelas, maupun Advisor sampai Level 6).
  /// - Siswa (termasuk petugas jurnal sendiri), Orang Tua, dan Guru di luar struktur kelas TIDAK ditampilkan daftar/badge identitas petugas jurnal di komponen organisasi.
  bool canViewJournalOfficersList(String? userId, String? role) {
    final r = (role ?? '').trim().toLowerCase();
    if (r == 'admin' || r == 'principal') return true;
    if (userId == null || userId.trim().isEmpty) return false;
    if (r == 'teacher' || r == 'staff') {
      return isTeacherInClassStructure(userId);
    }
    return false;
  }

  /// Mengambil nama jabatan struktur / tim kelas untuk seorang user (jika ada)
  String? getStructureRoleForUser(String? userId) {
    if (userId == null || userId.trim().isEmpty) return null;
    final cleanId = userId.trim();
    for (final m in structureMembers) {
      if (m.userId == cleanId && m.roleTitle.trim().isNotEmpty) {
        return m.roleTitle.trim();
      }
    }
    for (final t in classroomTeams) {
      if (t.hasMember(cleanId)) {
        if (t.isUserTeamLeader(cleanId)) {
          return 'Ketua ${t.name}';
        }
        return t.name;
      }
    }
    for (final o in journalOfficers) {
      if (o.userId == cleanId && o.roleLabel.trim().isNotEmpty) {
        return o.roleLabel.trim();
      }
    }
    if (isStudentJournalOfficer(cleanId)) {
      return 'Petugas Jurnal';
    }
    return null;
  }

  /// Mengambil daftar gabungan seluruh Petugas Jurnal Kelas (dari `journalOfficers`, `structureMembers`, dan `classroomTeams` yang diberi hak jurnal)
  List<ClassroomJournalOfficer> get effectiveJournalOfficers {
    final Map<String, ClassroomJournalOfficer> map = {};
    for (final o in journalOfficers) {
      if (o.userId.isNotEmpty) {
        map[o.userId] = o;
      }
    }
    for (final m in structureMembers) {
      if (m.isJournalOfficer && m.userId.isNotEmpty && !map.containsKey(m.userId)) {
        map[m.userId] = ClassroomJournalOfficer(
          userId: m.userId,
          userName: m.userName,
          userImage: m.userImage,
          userIdNumber: m.userIdNumber,
          roleLabel: m.roleTitle.isNotEmpty ? m.roleTitle : 'Petugas Jurnal',
        );
      }
    }
    for (final t in classroomTeams) {
      if (t.isJournalOfficerTeam) {
        for (final tm in t.members) {
          if (tm.userId.isNotEmpty && !map.containsKey(tm.userId)) {
            map[tm.userId] = ClassroomJournalOfficer(
              userId: tm.userId,
              userName: tm.userName,
              userImage: tm.userImage,
              userIdNumber: tm.userIdNumber,
              roleLabel: tm.isLeader ? 'Ketua ${t.name}' : t.name,
            );
          }
        }
      }
    }
    return map.values.toList();
  }

  factory ClassroomModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? (document.data() as Map<String, dynamic>? ?? {}) : {};

    final List<ClassroomStructureMember> parsedStructure = [];
    if (data['structure_members'] is List) {
      final rawList = data['structure_members'] as List;
      for (int i = 0; i < rawList.length; i++) {
        final item = rawList[i];
        if (item is Map) {
          parsedStructure.add(
            ClassroomStructureMember.fromMap(
              Map<String, dynamic>.from(item),
              fallbackOrder: i,
            ),
          );
        }
      }
      parsedStructure.sort((a, b) {
        if (a.isTeacherRole != b.isTeacherRole) {
          return a.isTeacherRole ? -1 : 1;
        }
        final cmpLevel = a.level.compareTo(b.level);
        if (cmpLevel != 0) return cmpLevel;
        final cmpDef =
            ClassroomStructureMember.defaultLevelForKey(
              a.roleKey,
              a.memberType,
            ).compareTo(
              ClassroomStructureMember.defaultLevelForKey(b.roleKey, b.memberType),
            );
        if (cmpDef != 0) return cmpDef;
        return a.orderIndex.compareTo(b.orderIndex);
      });
    }

    final List<ClassroomTeam> parsedTeams = [];
    if (data['classroom_teams'] is List) {
      final rawTeams = data['classroom_teams'] as List;
      for (int i = 0; i < rawTeams.length; i++) {
        final item = rawTeams[i];
        if (item is Map) {
          final team = ClassroomTeam.fromMap(
            Map<String, dynamic>.from(item),
            fallbackOrder: i,
          );
          if (team.name.isNotEmpty) {
            parsedTeams.add(team);
          }
        }
      }
      parsedTeams.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    }

    final List<ClassroomJournalOfficer> parsedOfficers = [];
    if (data['journal_officers'] is List) {
      for (final item in (data['journal_officers'] as List)) {
        if (item is Map) {
          final officer = ClassroomJournalOfficer.fromMap(
            Map<String, dynamic>.from(item),
          );
          if (officer.userId.isNotEmpty) {
            parsedOfficers.add(officer);
          }
        }
      }
    }

    final Set<String> officerIdsSet = {};
    if (data['journal_officer_ids'] is List) {
      for (final id in (data['journal_officer_ids'] as List)) {
        final str = id?.toString().trim() ?? '';
        if (str.isNotEmpty) officerIdsSet.add(str);
      }
    }
    for (final o in parsedOfficers) {
      if (o.userId.isNotEmpty) officerIdsSet.add(o.userId);
    }
    for (final m in parsedStructure) {
      if (m.isJournalOfficer && m.userId.isNotEmpty) {
        officerIdsSet.add(m.userId);
      }
    }
    for (final t in parsedTeams) {
      if (t.isJournalOfficerTeam) {
        for (final tm in t.members) {
          if (tm.userId.isNotEmpty) officerIdsSet.add(tm.userId);
        }
      }
    }

    String? resolvedHomeroomId = data['homeroom_teacher_id'] as String?;
    String? resolvedHomeroomName = data['homeroom_teacher_name'] as String?;
    String? resolvedHomeroomImage = data['homeroom_teacher_image'] as String?;

    if ((resolvedHomeroomId == null || resolvedHomeroomId.isEmpty) && parsedStructure.isNotEmpty) {
      final teacherMember = parsedStructure.where((m) => m.isPrimaryHomeroomRole).firstOrNull ?? parsedStructure.where((m) => m.memberType == 'teacher').firstOrNull;
      if (teacherMember != null) {
        resolvedHomeroomId = teacherMember.userId;
        resolvedHomeroomName = teacherMember.userName;
        resolvedHomeroomImage = teacherMember.userImage;
      }
    }

    return ClassroomModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : document.id,
      name: data['name'] as String? ?? '',
      code: data['code'] as String? ?? '',
      image: data['image'] as String?,
      runningYear: data['running_year'] as String? ?? '2024-2025',
      status: data['status'] as String? ?? classroomStatusString(ClassroomStatus.active),
      note: data['note'] as String?,
      searchIndex: data['search_index'] is List ? List<dynamic>.from(data['search_index']) : [],
      departmentId: data['department_id'] as String?,
      facultyId: data['faculty_id'] as String?,
      trackMajorId: data['track_major_id'] as String?,
      sectionId: data['section_id'] as String?,
      studyYearId: data['study_year_id'] as String?,
      homeroomTeacherId: resolvedHomeroomId,
      homeroomTeacherName: resolvedHomeroomName,
      homeroomTeacherImage: resolvedHomeroomImage,
      structureMembers: parsedStructure,
      classroomTeams: parsedTeams,
      journalOfficerIds: officerIdsSet.toList(),
      journalOfficers: parsedOfficers,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Set<String> syncedOfficerIds = {
      ...journalOfficerIds.where((id) => id.trim().isNotEmpty),
      ...journalOfficers.map((o) => o.userId.trim()).where((id) => id.isNotEmpty),
      ...structureMembers.where((m) => m.isJournalOfficer && m.userId.trim().isNotEmpty).map((m) => m.userId.trim()),
      for (final t in classroomTeams)
        if (t.isJournalOfficerTeam) ...t.members.map((tm) => tm.userId.trim()).where((id) => id.isNotEmpty),
    };

    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'code': code,
      'image': image,
      'running_year': runningYear,
      'status': status,
      'note': note,
      'search_index': searchIndex,
      'department_id': departmentId,
      'faculty_id': facultyId,
      'track_major_id': trackMajorId,
      'section_id': sectionId,
      'study_year_id': studyYearId,
      'homeroom_teacher_id': homeroomTeacherId,
      'homeroom_teacher_name': homeroomTeacherName,
      'homeroom_teacher_image': homeroomTeacherImage,
      'structure_members': structureMembers.map((m) => m.toMap()).toList(),
      'classroom_teams': classroomTeams.map((t) => t.toMap()).toList(),
      'journal_officer_ids': syncedOfficerIds.toList(),
      'journal_officers': journalOfficers.map((o) => o.toMap()).toList(),
    };
    if (exceptNull) {
      // Tetap pertahankan field homeroom_teacher_* walaupun bernilai null
      // agar saat wali kelas dihapus dengan SetOptions(merge: true), field di Firestore ikut di-reset ke null
      jsonMap.removeWhere(
        (key, value) => value == null && key != 'homeroom_teacher_id' && key != 'homeroom_teacher_name' && key != 'homeroom_teacher_image',
      );
    }
    return jsonMap;
  }

  ClassroomModel copyWith({
    String? id,
    String? name,
    String? code,
    String? image,
    String? runningYear,
    String? status,
    String? note,
    List<dynamic>? searchIndex,
    String? departmentId,
    String? facultyId,
    String? trackMajorId,
    String? sectionId,
    String? studyYearId,
    String? homeroomTeacherId,
    String? homeroomTeacherName,
    String? homeroomTeacherImage,
    bool clearHomeroomTeacher = false,
    List<ClassroomStructureMember>? structureMembers,
    List<ClassroomTeam>? classroomTeams,
    List<String>? journalOfficerIds,
    List<ClassroomJournalOfficer>? journalOfficers,
  }) {
    return ClassroomModel(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      image: image ?? this.image,
      runningYear: runningYear ?? this.runningYear,
      status: status ?? this.status,
      note: note ?? this.note,
      searchIndex: searchIndex ?? this.searchIndex,
      departmentId: departmentId ?? this.departmentId,
      facultyId: facultyId ?? this.facultyId,
      trackMajorId: trackMajorId ?? this.trackMajorId,
      sectionId: sectionId ?? this.sectionId,
      studyYearId: studyYearId ?? this.studyYearId,
      homeroomTeacherId: clearHomeroomTeacher ? null : (homeroomTeacherId ?? this.homeroomTeacherId),
      homeroomTeacherName: clearHomeroomTeacher ? null : (homeroomTeacherName ?? this.homeroomTeacherName),
      homeroomTeacherImage: clearHomeroomTeacher ? null : (homeroomTeacherImage ?? this.homeroomTeacherImage),
      structureMembers: structureMembers ?? this.structureMembers.map((e) => e.copyWith()).toList(),
      classroomTeams: classroomTeams ?? this.classroomTeams.map((e) => e.copyWith()).toList(),
      journalOfficerIds: journalOfficerIds ?? List<String>.from(this.journalOfficerIds),
      journalOfficers: journalOfficers ?? this.journalOfficers.map((e) => e.copyWith()).toList(),
    );
  }

  static ClassroomStatus? classroomStatusEnum(value) {
    Map data = EnumHelper.mapStringKey(ClassroomStatus.values);
    return data[value];
  }

  static String? classroomStatusString(value) {
    Map data = EnumHelper.mapEnumKey(ClassroomStatus.values);
    return data[value];
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || (other is ClassroomModel && other.id == id);
  }

  @override
  int get hashCode => id.hashCode;
}
