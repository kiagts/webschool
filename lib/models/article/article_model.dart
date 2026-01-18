// article_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

/// Model for blog/news articles (not forum posts)
class ArticleModel {
  String? id;
  String title;

  /// Rich text content in block format (e.g. from Flutter Quill or similar)
  /// Example block: {"insert": "Hello World", "attributes": {"bold": true}}
  List<Map<String, dynamic>> body;

  List<String> tags;

  /// Optional full-text search helper (lowercase keywords, title + body text)
  List<String>? searchIndex;

  /// Optional attachment (PDF, image, video, etc.)
  String? attachmentUrl;

  /// Total views count
  int? views;

  /// When the article was first published
  Timestamp? publishedAt;

  /// Last update timestamp
  Timestamp? updatedAt;

  ArticleModel({
    this.id,
    required this.title,
    required this.body,
    required this.tags,
    this.searchIndex,
    this.attachmentUrl,
    this.views = 0,
    this.publishedAt,
    this.updatedAt,
  });

  /// Create ArticleModel from Firestore document
  factory ArticleModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.exists ? doc.data() as Map<String, dynamic> : <String, dynamic>{};

    return ArticleModel(
      id: doc.id,
      title: data['title'] as String? ?? '',
      body: data['body'] is List
          ? List<Map<String, dynamic>>.from(
              data['body'].map((e) => Map<String, dynamic>.from(e as Map)),
            )
          : <Map<String, dynamic>>[],
      tags: data['tags'] is List ? List<String>.from(data['tags'].map((e) => e as String? ?? '')) : <String>[],
      searchIndex: data['search_index'] is List ? List<String>.from(data['search_index'].map((e) => e as String? ?? '')) : [],
      attachmentUrl: data['attachment_url'] as String?,
      views: (data['views'] is int?) ? data['views'] as int? : 0,
      publishedAt: data['published_at'] is Timestamp ? data['published_at'] as Timestamp : null,
      updatedAt: data['updated_at'] is Timestamp ? data['updated_at'] as Timestamp : null,
    );
  }

  /// Convert model to map for Firestore
  /// Set [forUpdate] = true when updating existing article (preserves publishedAt)
  Map<String, dynamic> toFirestore({bool forUpdate = false}) {
    final map = {
      'title': title,
      'body': body,
      'tags': tags,
      'search_index': searchIndex,
      'attachment_url': attachmentUrl,
      'views': views,
      'published_at': publishedAt ?? FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    };

    // Don't overwrite publishedAt on updates
    if (forUpdate && publishedAt != null) {
      map['published_at'] = publishedAt;
    }

    // Remove null values (Firestore doesn't store null fields)
    map.removeWhere((key, value) => value == null);
    return map;
  }

  /// Create a copy with optional updated values
  ArticleModel copyWith({
    String? id,
    String? title,
    List<Map<String, dynamic>>? body,
    List<String>? tags,
    List<String>? searchIndex,
    String? attachmentUrl,
    int? views,
    Timestamp? publishedAt,
    Timestamp? updatedAt,
  }) {
    return ArticleModel(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      tags: tags ?? this.tags,
      searchIndex: searchIndex ?? this.searchIndex,
      attachmentUrl: attachmentUrl ?? this.attachmentUrl,
      views: views ?? this.views,
      publishedAt: publishedAt ?? this.publishedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
