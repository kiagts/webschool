import 'package:cloud_firestore/cloud_firestore.dart';

class PublicCourseModel {
  final String? id;
  final String? userId; // Instructor/Creator ID
  final String? title;
  final String? description;
  final String? thumbnail;
  final String? instructorName;
  final String? level; // Beginner, Intermediate, Advanced
  final double? price;
  final bool? isFree;
  final int? totalModules;
  final String? estimatedDuration; // e.g., "12 Hours", "4 Weeks"
  final String? category;
  final String? status;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;
  final List? searchIndex;

  PublicCourseModel({
    this.id,
    this.userId,
    this.title,
    this.description,
    this.thumbnail,
    this.instructorName,
    this.level,
    this.price,
    this.isFree = false,
    this.totalModules,
    this.estimatedDuration,
    this.category,
    this.status = 'published',
    this.createdAt,
    this.updatedAt,
    this.searchIndex,
  });

  factory PublicCourseModel.fromFirestore(DocumentSnapshot document) {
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

    return PublicCourseModel(
      id: data['id'] as String? ?? document.id,
      userId: data['user_id'] as String?,
      title: data['title'] as String?,
      description: data['description'] as String?,
      thumbnail: data['thumbnail'] as String?,
      instructorName: data['instructor_name'] as String?,
      level: data['level'] as String?,
      price: (data['price'] as num?)?.toDouble(),
      isFree: data['is_free'] as bool? ?? false,
      totalModules: data['total_modules'] as int?,
      estimatedDuration: data['estimated_duration'] as String?,
      category: data['category'] as String?,
      status: data['status'] as String? ?? 'published',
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
      'description': description,
      'thumbnail': thumbnail,
      'instructor_name': instructorName,
      'level': level,
      'price': price,
      'is_free': isFree,
      'total_modules': totalModules,
      'estimated_duration': estimatedDuration,
      'category': category,
      'status': status,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'updated_at': updatedAt ?? FieldValue.serverTimestamp(),
      'search_index': searchIndex,
    };
    if (exceptNull) jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  PublicCourseModel copyWith({
    String? id,
    String? userId,
    String? title,
    String? description,
    String? thumbnail,
    String? instructorName,
    String? level,
    double? price,
    bool? isFree,
    int? totalModules,
    String? estimatedDuration,
    String? category,
    String? status,
    Timestamp? createdAt,
    Timestamp? updatedAt,
    List? searchIndex,
  }) {
    return PublicCourseModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      description: description ?? this.description,
      thumbnail: thumbnail ?? this.thumbnail,
      instructorName: instructorName ?? this.instructorName,
      level: level ?? this.level,
      price: price ?? this.price,
      isFree: isFree ?? this.isFree,
      totalModules: totalModules ?? this.totalModules,
      estimatedDuration: estimatedDuration ?? this.estimatedDuration,
      category: category ?? this.category,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      searchIndex: searchIndex ?? this.searchIndex,
    );
  }
}
