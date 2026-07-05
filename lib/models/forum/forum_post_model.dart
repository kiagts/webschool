// forum_post_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class ForumPostModel {
  String? id;
  String schoolId; // <-- NEW: Untuk analitik global
  String topicId;
  String topicName;
  String authorId;
  String authorName;
  String? authorAvatar;
  String type;
  String title;
  List<Map<String, dynamic>> body;
  List<String> tags;
  List<String>? searchIndex;
  String? attachmentUrl;
  int upvotes;
  int downvotes;
  int? views;
  int? replies;
  int bookmarks;
  bool isPinned;
  bool isLocked;
  bool isAccepted;
  String? acceptedAnswerId;
  Timestamp? createdAt;
  Timestamp? updatedAt;

  ForumPostModel({
    this.id,
    this.schoolId = '',
    required this.topicId,
    this.topicName = '',
    required this.authorId,
    this.authorName = '',
    this.authorAvatar,
    required this.type,
    required this.title,
    required this.body,
    required this.tags,
    this.searchIndex,
    this.attachmentUrl,
    this.upvotes = 0,
    this.downvotes = 0,
    this.views = 0,
    this.replies = 0,
    this.bookmarks = 0,
    this.isPinned = false,
    this.isLocked = false,
    this.isAccepted = false,
    this.acceptedAnswerId,
    this.createdAt,
    this.updatedAt,
  });

  factory ForumPostModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};
    return ForumPostModel(
      id: doc.id,
      schoolId: data['school_id'] as String? ?? '',
      topicId: data['topic_id'] as String? ?? '',
      topicName: data['topic_name'] as String? ?? '',
      authorId: data['author_id'] as String? ?? '',
      authorName: data['author_name'] as String? ?? '',
      authorAvatar: data['author_avatar'] as String?,
      type: data['type'] as String? ?? 'question',
      title: data['title'] as String? ?? '',
      body: data['body'] is List ? List<Map<String, dynamic>>.from(data['body'].map((e) => Map<String, dynamic>.from(e as Map))) : [],
      tags: data['tags'] is List ? List<String>.from(data['tags'].map((e) => e as String? ?? '')) : [],
      searchIndex: data['search_index'] is List ? List<String>.from(data['search_index'].map((e) => e as String? ?? '')) : [],
      attachmentUrl: data['attachment_url'] as String?,
      upvotes: int.tryParse('${data['upvotes']}') ?? 0,
      downvotes: int.tryParse('${data['downvotes']}') ?? 0,
      views: int.tryParse('${data['views']}') ?? 0,
      replies: int.tryParse('${data['replies']}') ?? 0,
      bookmarks: int.tryParse('${data['bookmarks']}') ?? 0,
      isPinned: data['is_pinned'] is bool ? data['is_pinned'] as bool : false,
      isLocked: data['is_locked'] is bool ? data['is_locked'] as bool : false,
      isAccepted: data['is_accepted'] is bool ? data['is_accepted'] as bool : false,
      acceptedAnswerId: data['accepted_answer_id'] as String?,
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
      updatedAt: data['updated_at'] is Timestamp ? data['updated_at'] as Timestamp : null,
    );
  }

  Map<String, dynamic> toFirestore({bool add = true}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'school_id': schoolId,
      'topic_id': topicId,
      'topic_name': topicName,
      'author_id': authorId,
      'author_name': authorName,
      'author_avatar': authorAvatar,
      'type': type,
      'title': title,
      'body': body,
      'tags': tags,
      'search_index': searchIndex,
      'attachment_url': attachmentUrl,
      'upvotes': upvotes,
      'downvotes': downvotes,
      'views': views,
      'replies': replies,
      'bookmarks': bookmarks,
      'is_pinned': isPinned,
      'is_locked': isLocked,
      'is_accepted': isAccepted,
      'accepted_answer_id': acceptedAnswerId,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'updated_at': updatedAt ?? FieldValue.serverTimestamp(),
    };
    if (!add) {
      jsonMap['created_at'] = createdAt;
    }
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  ForumPostModel copyWith({
    String? id,
    String? schoolId,
    String? topicId,
    String? topicName,
    String? authorId,
    String? authorName,
    String? authorAvatar,
    String? type,
    String? title,
    List<Map<String, dynamic>>? body,
    List<String>? tags,
    List<String>? searchIndex,
    String? attachmentUrl,
    int? upvotes,
    int? downvotes,
    int? views,
    int? replies,
    int? bookmarks,
    bool? isPinned,
    bool? isLocked,
    bool? isAccepted,
    String? acceptedAnswerId,
    Timestamp? createdAt,
    Timestamp? updatedAt,
  }) {
    return ForumPostModel(
      id: id ?? this.id,
      schoolId: schoolId ?? this.schoolId,
      topicId: topicId ?? this.topicId,
      topicName: topicName ?? this.topicName,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      authorAvatar: authorAvatar ?? this.authorAvatar,
      type: type ?? this.type,
      title: title ?? this.title,
      body: body ?? this.body,
      tags: tags ?? this.tags,
      searchIndex: searchIndex ?? this.searchIndex,
      attachmentUrl: attachmentUrl ?? this.attachmentUrl,
      upvotes: upvotes ?? this.upvotes,
      downvotes: downvotes ?? this.downvotes,
      views: views ?? this.views,
      replies: replies ?? this.replies,
      bookmarks: bookmarks ?? this.bookmarks,
      isPinned: isPinned ?? this.isPinned,
      isLocked: isLocked ?? this.isLocked,
      isAccepted: isAccepted ?? this.isAccepted,
      acceptedAnswerId: acceptedAnswerId ?? this.acceptedAnswerId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
