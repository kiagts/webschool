import 'package:cloud_firestore/cloud_firestore.dart';

class UserEbookRelationModel {
  final String? id; // Reader / Enrollment ID (biasanya userId)
  final String? ebookId;
  final String? userId;
  final String? userName;
  final String? userEmail;

  // --- Status Kepemilikan & Akses ---
  // 'free_claimed', 'purchased', 'assigned_by_school'
  final String accessType;
  final bool isOwned;
  final String? invoiceId; // ID transaksi Midtrans / Xendit / Stripe jika beli
  final double? purchasePrice;
  final Timestamp? enrolledAt; // Waktu registrasi / beli pertama kali

  // --- Progres & Sesi Membaca ---
  final int currentPage; // Untuk PDF (1-based)
  final int totalPages;
  final int currentChapterIndex; // Untuk EPUB (0-based)
  final int totalChapters;
  final double progressPercentage; // 0.0 - 100.0%
  // 'not_started', 'reading', 'completed'
  final String readingStatus;
  final Timestamp? lastOpenedAt;
  final int totalReadingSeconds;

  // --- Bookmark ---
  final List<Map<String, dynamic>> bookmarks;

  UserEbookRelationModel({
    this.id,
    this.ebookId,
    this.userId,
    this.userName,
    this.userEmail,
    this.accessType = 'free_claimed',
    this.isOwned = true,
    this.invoiceId,
    this.purchasePrice,
    this.enrolledAt,
    this.currentPage = 1,
    this.totalPages = 1,
    this.currentChapterIndex = 0,
    this.totalChapters = 1,
    this.progressPercentage = 0.0,
    this.readingStatus = 'not_started',
    this.lastOpenedAt,
    this.totalReadingSeconds = 0,
    this.bookmarks = const [],
  });

  factory UserEbookRelationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.exists ? (doc.data() as Map<String, dynamic>) : <String, dynamic>{};

    Timestamp? parseTimestamp(dynamic v) {
      if (v is Timestamp) return v;
      if (v is int) return Timestamp.fromMillisecondsSinceEpoch(v);
      return null;
    }

    return UserEbookRelationModel(
      id: doc.id,
      ebookId: data['ebook_id'] as String?,
      userId: data['user_id'] as String?,
      userName: data['user_name'] as String?,
      userEmail: data['user_email'] as String?,
      accessType: data['access_type'] as String? ?? 'free_claimed',
      isOwned: data['is_owned'] as bool? ?? true,
      invoiceId: data['invoice_id'] as String?,
      purchasePrice: (data['purchase_price'] as num?)?.toDouble(),
      enrolledAt: parseTimestamp(data['enrolled_at']),
      currentPage: (data['current_page'] as num?)?.toInt() ?? 1,
      totalPages: (data['total_pages'] as num?)?.toInt() ?? 1,
      currentChapterIndex: (data['current_chapter_index'] as num?)?.toInt() ?? 0,
      totalChapters: (data['total_chapters'] as num?)?.toInt() ?? 1,
      progressPercentage: (data['progress_percentage'] as num?)?.toDouble() ?? 0.0,
      readingStatus: data['reading_status'] as String? ?? 'not_started',
      lastOpenedAt: parseTimestamp(data['last_opened_at']),
      totalReadingSeconds: (data['total_reading_seconds'] as num?)?.toInt() ?? 0,
      bookmarks: (data['bookmarks'] as List<dynamic>?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'ebook_id': ebookId,
      'user_id': userId,
      'user_name': userName,
      'user_email': userEmail,
      'access_type': accessType,
      'is_owned': isOwned,
      'invoice_id': invoiceId,
      'purchase_price': purchasePrice,
      'enrolled_at': enrolledAt ?? FieldValue.serverTimestamp(),
      'current_page': currentPage,
      'total_pages': totalPages,
      'current_chapter_index': currentChapterIndex,
      'total_chapters': totalChapters,
      'progress_percentage': progressPercentage,
      'reading_status': readingStatus,
      'last_opened_at': lastOpenedAt ?? FieldValue.serverTimestamp(),
      'total_reading_seconds': totalReadingSeconds,
      'bookmarks': bookmarks,
    };
  }

  UserEbookRelationModel copyWith({
    int? currentPage,
    int? totalPages,
    int? currentChapterIndex,
    int? totalChapters,
    double? progressPercentage,
    String? readingStatus,
    Timestamp? lastOpenedAt,
    int? totalReadingSeconds,
    List<Map<String, dynamic>>? bookmarks,
  }) {
    return UserEbookRelationModel(
      id: id,
      ebookId: ebookId,
      userId: userId,
      userName: userName,
      userEmail: userEmail,
      accessType: accessType,
      isOwned: isOwned,
      invoiceId: invoiceId,
      purchasePrice: purchasePrice,
      enrolledAt: enrolledAt,
      currentPage: currentPage ?? this.currentPage,
      totalPages: totalPages ?? this.totalPages,
      currentChapterIndex: currentChapterIndex ?? this.currentChapterIndex,
      totalChapters: totalChapters ?? this.totalChapters,
      progressPercentage: progressPercentage ?? this.progressPercentage,
      readingStatus: readingStatus ?? this.readingStatus,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      totalReadingSeconds: totalReadingSeconds ?? this.totalReadingSeconds,
      bookmarks: bookmarks ?? this.bookmarks,
    );
  }
}
