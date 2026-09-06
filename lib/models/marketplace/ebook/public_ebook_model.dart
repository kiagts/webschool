import 'package:cloud_firestore/cloud_firestore.dart';

class PublicEbookModel {
  // --- Identifikasi Dasar ---
  final String? id;
  final String? userId; // Uploader/Author ID
  final String? title;
  final String? author;
  final String? publisher;
  final String? description;
  final String? coverImage;

  // --- Format & URL File ---
  final String? format; // Contoh: 'pdf', 'epub', atau 'both'
  final String? pdfUrl;
  final String? epubUrl;
  final String? previewUrl; // URL untuk sample bab pertama / preview gratis
  final int? fileSizeInBytes; // Ukuran file untuk indikator download

  // --- Metadata Buku ---
  final String? isbn;
  final String? language; // Contoh: 'id', 'en'
  final String? edition; // Contoh: 'Cetakan Pertama', '2nd Edition'
  final Timestamp? publicationDate;
  final int? totalPages;

  // --- Harga & Kategori ---
  final double? price;
  final bool? isFree;
  final String? category;
  final String? status; // 'draft', 'published', 'archived'

  // --- Statistik Interaksi ---
  final double? averageRating;
  final int? totalReviews;

  // --- Sistem ---
  final Timestamp? createdAt;
  final Timestamp? updatedAt;
  final List? searchIndex;

  PublicEbookModel({
    this.id,
    this.userId,
    this.title,
    this.author,
    this.publisher,
    this.description,
    this.coverImage,
    this.format,
    this.pdfUrl,
    this.epubUrl,
    this.previewUrl,
    this.fileSizeInBytes,
    this.isbn,
    this.language = 'id',
    this.edition,
    this.publicationDate,
    this.totalPages,
    this.price,
    this.isFree = true,
    this.category,
    this.status = 'published',
    this.averageRating = 0.0,
    this.totalReviews = 0,
    this.createdAt,
    this.updatedAt,
    this.searchIndex,
  });

  factory PublicEbookModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};

    Timestamp? safeTimestamp(dynamic value) {
      if (value is Timestamp) return value;
      if (value is int) return Timestamp.fromMillisecondsSinceEpoch(value);
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null) return Timestamp.fromMillisecondsSinceEpoch(parsed);
      }
      return null;
    }

    return PublicEbookModel(
      id: data['id'] as String? ?? document.id,
      userId: data['user_id'] as String?,
      title: data['title'] as String?,
      author: data['author'] as String?,
      publisher: data['publisher'] as String?,
      description: data['description'] as String?,
      coverImage: data['cover_image'] as String?,

      format: data['format'] as String?,
      pdfUrl: data['pdf_url'] as String?,
      epubUrl: data['epub_url'] as String?,
      previewUrl: data['preview_url'] as String?,
      fileSizeInBytes: data['file_size_in_bytes'] as int?,

      isbn: data['isbn'] as String?,
      language: data['language'] as String? ?? 'id',
      edition: data['edition'] as String?,
      publicationDate: safeTimestamp(data['publication_date']),
      totalPages: data['total_pages'] as int?,

      price: (data['price'] as num?)?.toDouble(),
      isFree: data['is_free'] as bool? ?? true,
      category: data['category'] as String?,
      status: data['status'] as String? ?? 'published',

      averageRating: (data['average_rating'] as num?)?.toDouble() ?? 0.0,
      totalReviews: data['total_reviews'] as int? ?? 0,

      createdAt: safeTimestamp(data['created_at']),
      updatedAt: safeTimestamp(data['updated_at']),
      searchIndex: data['search_index'] as List?,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'user_id': userId,
      'title': title,
      'author': author,
      'publisher': publisher,
      'description': description,
      'cover_image': coverImage,

      'format': format,
      'pdf_url': pdfUrl,
      'epub_url': epubUrl,
      'preview_url': previewUrl,
      'file_size_in_bytes': fileSizeInBytes,

      'isbn': isbn,
      'language': language,
      'edition': edition,
      'publication_date': publicationDate,
      'total_pages': totalPages,

      'price': price,
      'is_free': isFree,
      'category': category,
      'status': status,

      'average_rating': averageRating,
      'total_reviews': totalReviews,

      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'updated_at': updatedAt ?? FieldValue.serverTimestamp(),
      'search_index': searchIndex,
    };
    if (exceptNull) jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  PublicEbookModel copyWith({
    String? id,
    String? userId,
    String? title,
    String? author,
    String? publisher,
    String? description,
    String? coverImage,
    String? format,
    String? pdfUrl,
    String? epubUrl,
    String? previewUrl,
    int? fileSizeInBytes,
    String? isbn,
    String? language,
    String? edition,
    Timestamp? publicationDate,
    int? totalPages,
    double? price,
    bool? isFree,
    String? category,
    String? status,
    double? averageRating,
    int? totalReviews,
    Timestamp? createdAt,
    Timestamp? updatedAt,
    List? searchIndex,
  }) {
    return PublicEbookModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      author: author ?? this.author,
      publisher: publisher ?? this.publisher,
      description: description ?? this.description,
      coverImage: coverImage ?? this.coverImage,
      format: format ?? this.format,
      pdfUrl: pdfUrl ?? this.pdfUrl,
      epubUrl: epubUrl ?? this.epubUrl,
      previewUrl: previewUrl ?? this.previewUrl,
      fileSizeInBytes: fileSizeInBytes ?? this.fileSizeInBytes,
      isbn: isbn ?? this.isbn,
      language: language ?? this.language,
      edition: edition ?? this.edition,
      publicationDate: publicationDate ?? this.publicationDate,
      totalPages: totalPages ?? this.totalPages,
      price: price ?? this.price,
      isFree: isFree ?? this.isFree,
      category: category ?? this.category,
      status: status ?? this.status,
      averageRating: averageRating ?? this.averageRating,
      totalReviews: totalReviews ?? this.totalReviews,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      searchIndex: searchIndex ?? this.searchIndex,
    );
  }
}
