import 'package:cloud_firestore/cloud_firestore.dart';

/// Mata pelajaran addon (dipakai untuk filter kategori di Explore).
class AddonSubject {
  static const String physics = 'physics';
  static const String chemistry = 'chemistry';
  static const String math = 'math';
  static const String history = 'history';
  static const String english = 'english';
  static const String biology = 'biology';
  static const String geography = 'geography';
  static const String indonesian = 'indonesian';
  static const String informatics = 'informatics';
  static const String general = 'general';
  static const List<String> all = [physics, chemistry, biology, math, history, geography, english, indonesian, informatics, general];
  static String label(String? s) => const {
        physics: 'Fisika',
        chemistry: 'Kimia',
        math: 'Matematika',
        history: 'Sejarah',
        english: 'Bahasa Inggris',
        biology: 'Biologi',
        geography: 'Geografi',
        indonesian: 'Bahasa Indonesia',
        informatics: 'Informatika',
        general: 'Umum',
      }[s] ??
      ((s ?? '').trim().isEmpty ? 'Lainnya' : s!.trim()); // mapel bebas (diketik superadmin)
}

/// Jenis addon (sama dengan teraschool `AddonType`).
class AddonKind {
  static const String chapter = 'chapter'; // Paket Materi: banyak bab, engine per materi
  static const String arena = 'arena'; // Arena: ajang bertanding + papan peringkat
  static const String lab = 'lab';
  static const String game = 'game';
  static const String ecourse = 'ecourse';
  static const String tutorial = 'tutorial';
  static const String quiz = 'quiz';
  static const String flashcard = 'flashcard';
  static const List<String> all = [chapter, arena, lab, game, ecourse, tutorial, quiz, flashcard];
  static String label(String? t) => const {chapter: 'Paket Materi', arena: 'Arena', lab: 'Lab Interaktif', game: 'Game Edukasi', ecourse: 'E-Course', tutorial: 'Tutorial', quiz: 'Kuis & Latihan', flashcard: 'Flashcard'}[t] ?? 'Addon';
  static String short(String? t) => const {chapter: 'Paket', arena: 'Arena', lab: 'Lab', game: 'Game', ecourse: 'E-Course', tutorial: 'Tutorial', quiz: 'Kuis', flashcard: 'Flashcard'}[t] ?? 'Addon';
}

/// Akses addon yang diatur superadmin di teraschool.
class AddonAccessMode {
  static const String free = 'free';
  static const String premium = 'premium';
  static const String freeUntil = 'free_until';
}

/// Satu addon (lab / game) di koleksi `addons`.
/// Kode engine ada di aplikasi; materi (paket JSON / zip) diunduh saat dipasang.
class AddonModel {
  // --- Identitas ---
  final String? id;
  final String? title;
  final String? subtitle;
  final String? description;
  final String? coverImage;
  final List<String> screenshots;

  // --- Jenis & engine ---
  final String? type; // 'lab' | 'game'
  final String? subject; // AddonSubject.*
  final String? engine; // id engine di aplikasi, mis. 'english_vocab'
  final int engineMinVersion; // versi engine minimal yang dibutuhkan paket

  // --- Paket materi ---
  final String? version; // semver paket, mis. '1.2.0'
  final String? packagePath; // path Firebase Storage, mis. 'addons/{id}/1.2.0/package.json'
  final int? packageSize; // byte
  final String? checksum; // sha256 heksadesimal
  final int contentCount; // jumlah modul/materi
  final List<String> contentPreview; // judul-judul modul untuk tab "Isi Materi"
  final List<String> contentIds; // id modul (urutan sama dengan contentPreview) → cocokkan skor
  final String? changelog;
  final List<String> contentCategories; // bab tiap materi (urutan sama dengan contentIds)
  final String contentSource; // 'builtin' (cukup diaktifkan) | 'package' (unduh materi)
  final List<String> disabledBuiltin; // materi bawaan yang disembunyikan superadmin
  final List<String> packageIds; // materi tambahan (paket) pada lab bawaan
  final int chapterCount; // Paket Materi: jumlah bab terbit
  final List<String> chapterTitles; // Paket Materi: judul bab (untuk halaman detail)

  // --- Akses ---
  final String? access; // 'free' | 'premium' | 'free_until' (teraschool); null = pakai is_free/is_premium
  final Timestamp? freeUntil;
  final bool? isPremium; // true = khusus user yang sudah berlangganan
  final bool? isFree; // true = terbuka untuk semua user login (mis. addon contoh)

  // --- Metadata ---
  final List<String> gradeLevels;
  final List<String> tags;
  final String? status; // 'draft' | 'published' | 'archived'
  final int totalInstalls;
  final double? averageRating;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  AddonModel({
    this.id,
    this.title,
    this.subtitle,
    this.description,
    this.coverImage,
    this.screenshots = const [],
    this.type = 'lab',
    this.subject,
    this.engine,
    this.engineMinVersion = 1,
    this.version = '1.0.0',
    this.packagePath,
    this.packageSize,
    this.checksum,
    this.contentCount = 0,
    this.contentPreview = const [],
    this.contentIds = const [],
    this.changelog,
    this.contentCategories = const [],
    this.contentSource = 'package',
    this.disabledBuiltin = const [],
    this.chapterCount = 0,
    this.chapterTitles = const [],
    this.packageIds = const [],
    this.access,
    this.freeUntil,
    this.isPremium = true,
    this.isFree = false,
    this.gradeLevels = const [],
    this.tags = const [],
    this.status = 'draft',
    this.totalInstalls = 0,
    this.averageRating = 0,
    this.createdAt,
    this.updatedAt,
  });

  bool get isGame => type == 'game';
  bool get isChapterPack => engine == 'roadmap';
  bool get isBuiltin => contentSource == 'builtin';
  bool get hasPackage => (packagePath ?? '').isNotEmpty;
  String get typeLabel => AddonKind.label(type);

  /// Gratis saat ini? (tanpa melihat sakelar "gratiskan semua").
  bool get isFreeNow {
    switch (access) {
      case AddonAccessMode.free:
        return true;
      case AddonAccessMode.premium:
        return false;
      case AddonAccessMode.freeUntil:
        final Timestamp? t = freeUntil;
        return t != null && t.toDate().isAfter(DateTime.now());
      default:
        return isFree == true && isPremium != true;
    }
  }
  String get subjectLabel => AddonSubject.label(subject);

  factory AddonModel.fromFirestore(DocumentSnapshot document) {
    final Map<String, dynamic> data = document.exists ? (document.data() as Map<String, dynamic>? ?? {}) : {};
    List<String> strList(dynamic v) => v is List ? v.map((e) => '$e').toList() : const <String>[];
    Timestamp? ts(dynamic v) {
      if (v is Timestamp) return v;
      if (v is int) return Timestamp.fromMillisecondsSinceEpoch(v);
      return null;
    }

    return AddonModel(
      id: data['id'] as String? ?? document.id,
      title: data['title'] as String?,
      subtitle: data['subtitle'] as String?,
      description: data['description'] as String?,
      coverImage: data['cover_image'] as String?,
      screenshots: strList(data['screenshots']),
      type: data['type'] as String? ?? 'lab',
      subject: data['subject'] as String?,
      engine: data['engine'] as String?,
      engineMinVersion: (data['engine_min_version'] as num?)?.toInt() ?? 1,
      version: data['version'] as String? ?? '1.0.0',
      packagePath: data['package_path'] as String?,
      packageSize: (data['package_size'] as num?)?.toInt(),
      checksum: data['checksum_sha256'] as String?,
      contentCount: (data['content_count'] as num?)?.toInt() ?? 0,
      contentPreview: strList(data['content_preview']),
      contentIds: strList(data['content_ids']),
      changelog: data['changelog'] as String?,
      contentCategories: strList(data['content_categories']),
      contentSource: data['content_source'] as String? ?? 'package',
      disabledBuiltin: strList(data['disabled_builtin']),
      packageIds: strList(data['package_ids']),
      chapterCount: (data['chapter_count'] as num?)?.toInt() ?? 0,
      chapterTitles: strList(data['chapter_titles']),
      access: data['access'] as String?,
      freeUntil: ts(data['free_until']),
      isPremium: data['is_premium'] as bool? ?? true,
      isFree: data['is_free'] as bool? ?? false,
      gradeLevels: strList(data['grade_levels']),
      tags: strList(data['tags']),
      status: data['status'] as String? ?? 'draft',
      totalInstalls: (data['total_installs'] as num?)?.toInt() ?? 0,
      averageRating: (data['average_rating'] as num?)?.toDouble() ?? 0,
      createdAt: ts(data['created_at']),
      updatedAt: ts(data['updated_at']),
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> m = {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'description': description,
      'cover_image': coverImage,
      'screenshots': screenshots,
      'type': type,
      'subject': subject,
      'engine': engine,
      'engine_min_version': engineMinVersion,
      'version': version,
      'package_path': packagePath,
      'package_size': packageSize,
      'checksum_sha256': checksum,
      'content_count': contentCount,
      'content_preview': contentPreview,
      'content_ids': contentIds,
      'changelog': changelog,
      'content_categories': contentCategories,
      'content_source': contentSource,
      'disabled_builtin': disabledBuiltin,
      'package_ids': packageIds,
      'chapter_count': chapterCount,
      'chapter_titles': chapterTitles,
      'access': access,
      'free_until': freeUntil,
      'is_premium': isPremium,
      'is_free': isFree,
      'grade_levels': gradeLevels,
      'tags': tags,
      'status': status,
      'total_installs': totalInstalls,
      'average_rating': averageRating,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    };
    if (exceptNull) m.removeWhere((k, v) => v == null);
    return m;
  }

  /// Bandingkan versi semver sederhana: 1 bila [a] > [b], -1 bila lebih kecil.
  static int compareVersion(String? a, String? b) {
    List<int> p(String? v) => (v ?? '0').split('.').map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
    final List<int> x = p(a), y = p(b);
    for (int i = 0; i < 3; i++) {
      final int xi = i < x.length ? x[i] : 0, yi = i < y.length ? y[i] : 0;
      if (xi != yi) return xi > yi ? 1 : -1;
    }
    return 0;
  }

  static String formatSize(int? bytes) {
    if (bytes == null || bytes <= 0) return '—';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// Relasi user ↔ addon di koleksi `user_addons` (id dokumen: `{uid}_{addonId}`).
/// Polanya sama dengan `ebook_readers` pada e-book.
class UserAddonModel {
  final String? id;
  final String? addonId;
  final String? userId;
  final String? userName;
  final String? accessType; // 'premium' | 'free'
  final String? installedVersion; // null = belum/tidak terpasang di perangkat mana pun
  final Timestamp? installedAt;
  final Timestamp? lastOpenedAt;
  final double progressPercentage;
  final Map<String, dynamic> scores; // skor per modul / game

  UserAddonModel({
    this.id,
    this.addonId,
    this.userId,
    this.userName,
    this.accessType,
    this.installedVersion,
    this.installedAt,
    this.lastOpenedAt,
    this.progressPercentage = 0,
    this.scores = const {},
  });

  factory UserAddonModel.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> d = doc.exists ? (doc.data() as Map<String, dynamic>? ?? {}) : {};
    return UserAddonModel(
      id: doc.id,
      addonId: d['addon_id'] as String?,
      userId: d['user_id'] as String?,
      userName: d['user_name'] as String?,
      accessType: d['access_type'] as String?,
      installedVersion: d['installed_version'] as String?,
      installedAt: d['installed_at'] as Timestamp?,
      lastOpenedAt: d['last_opened_at'] as Timestamp?,
      progressPercentage: (d['progress_percentage'] as num?)?.toDouble() ?? 0,
      scores: (d['scores'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
  }

  Map<String, dynamic> toFirestore() => {
        'id': id,
        'addon_id': addonId,
        'user_id': userId,
        'user_name': userName,
        'access_type': accessType,
        'installed_version': installedVersion,
        'installed_at': installedAt ?? FieldValue.serverTimestamp(),
        'last_opened_at': lastOpenedAt ?? FieldValue.serverTimestamp(),
        'progress_percentage': progressPercentage,
        'scores': scores,
      };
}
