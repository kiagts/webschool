// forum_answer_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class ForumAnswerModel {
  final String? id;
  String authorId;
  String authorName; // <-- DENORMALISASI
  String? authorAvatar; // <-- DENORMALISASI
  String postId;
  List<Map<String, dynamic>> body;
  int upvotes;
  int downvotes;
  int bookmarks;
  bool isAccepted;
  bool isPinned;
  Timestamp createdAt;
  Timestamp? updatedAt;

  ForumAnswerModel({
    this.id,
    required this.authorId,
    this.authorName = '',
    this.authorAvatar,
    required this.postId,
    required this.body,
    this.upvotes = 0,
    this.downvotes = 0,
    this.bookmarks = 0,
    this.isAccepted = false,
    this.isPinned = false,
    required this.createdAt,
    this.updatedAt,
  });

  factory ForumAnswerModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};
    return ForumAnswerModel(
      id: doc.id,
      authorId: data['author_id'] as String? ?? '',
      authorName: data['author_name'] as String? ?? '',
      authorAvatar: data['author_avatar'] as String?,
      postId: data['post_id'] as String? ?? '',
      body: data['body'] is List ? List<Map<String, dynamic>>.from(data['body'].map((e) => Map<String, dynamic>.from(e as Map))) : [],
      upvotes: int.tryParse('${data['upvotes']}') ?? 0,
      downvotes: int.tryParse('${data['downvotes']}') ?? 0,
      bookmarks: int.tryParse('${data['bookmarks']}') ?? 0,
      isAccepted: data['is_accepted'] is bool ? data['is_accepted'] as bool : false,
      isPinned: data['is_pinned'] is bool ? data['is_pinned'] as bool : false,
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
      updatedAt: data['updated_at'] is Timestamp ? data['updated_at'] as Timestamp : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'author_id': authorId,
      'author_name': authorName,
      'author_avatar': authorAvatar,
      'post_id': postId,
      'body': body,
      'upvotes': upvotes,
      'downvotes': downvotes,
      'bookmarks': bookmarks,
      'is_accepted': isAccepted,
      'is_pinned': isPinned,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  ForumAnswerModel copyWith({
    String? id,
    String? authorId,
    String? authorName,
    String? authorAvatar,
    String? postId,
    List<Map<String, dynamic>>? body,
    int? upvotes,
    int? downvotes,
    int? bookmarks,
    bool? isAccepted,
    bool? isPinned,
    Timestamp? createdAt,
    Timestamp? updatedAt,
  }) {
    return ForumAnswerModel(
      id: id ?? this.id,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      authorAvatar: authorAvatar ?? this.authorAvatar,
      postId: postId ?? this.postId,
      body: body ?? this.body,
      upvotes: upvotes ?? this.upvotes,
      downvotes: downvotes ?? this.downvotes,
      bookmarks: bookmarks ?? this.bookmarks,
      isAccepted: isAccepted ?? this.isAccepted,
      isPinned: isPinned ?? this.isPinned,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
