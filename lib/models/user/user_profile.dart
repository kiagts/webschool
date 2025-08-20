import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfileModel {
  final String userId;
  final int reputationPoints;
  final List<String> badges;
  final List<String> watchedTags;
  final List<String> bookmarkedPosts;
  final List<String> bookmarkedAnswers;
  final Timestamp updatedAt;

  const UserProfileModel({
    required this.userId,
    this.reputationPoints = 0,
    this.badges = const [],
    this.watchedTags = const [],
    this.bookmarkedPosts = const [],
    this.bookmarkedAnswers = const [],
    required this.updatedAt,
  });

  /// 🔹 Firestore → Model
  factory UserProfileModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return UserProfileModel(
      userId: doc.id,
      reputationPoints: (data['reputation_points'] is int) ? data['reputation_points'] as int : int.tryParse(data['reputation_points']?.toString() ?? '') ?? 0,
      badges: (data['badges'] as List?)?.map((e) => e?.toString() ?? '').where((e) => e.isNotEmpty).toList() ?? const [],
      watchedTags: (data['watched_tags'] as List?)?.map((e) => e?.toString() ?? '').where((e) => e.isNotEmpty).toList() ?? const [],
      bookmarkedPosts: (data['bookmarked_posts'] as List?)?.map((e) => e?.toString() ?? '').where((e) => e.isNotEmpty).toList() ?? const [],
      bookmarkedAnswers: (data['bookmarked_answers'] as List?)?.map((e) => e?.toString() ?? '').where((e) => e.isNotEmpty).toList() ?? const [],
      updatedAt: data['updated_at'] is Timestamp ? data['updated_at'] as Timestamp : Timestamp.now(),
    );
  }

  /// 🔹 Model → Firestore
  Map<String, dynamic> toFirestore() {
    final jsonMap = {
      'reputation_points': reputationPoints,
      'badges': badges,
      'watched_tags': watchedTags,
      'bookmarked_posts': bookmarkedPosts,
      'bookmarked_answers': bookmarkedAnswers,
      'updated_at': updatedAt,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  /// 🔹 Copy with modified fields
  UserProfileModel copyWith({
    int? reputationPoints,
    List<String>? badges,
    List<String>? watchedTags,
    List<String>? bookmarkedPosts,
    List<String>? bookmarkedAnswers,
    Timestamp? updatedAt,
  }) {
    return UserProfileModel(
      userId: userId,
      reputationPoints: reputationPoints ?? this.reputationPoints,
      badges: badges ?? this.badges,
      watchedTags: watchedTags ?? this.watchedTags,
      bookmarkedPosts: bookmarkedPosts ?? this.bookmarkedPosts,
      bookmarkedAnswers: bookmarkedAnswers ?? this.bookmarkedAnswers,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// 🔹 Equality
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserProfileModel &&
        other.userId == userId &&
        other.reputationPoints == reputationPoints &&
        _listEquals(other.badges, badges) &&
        _listEquals(other.watchedTags, watchedTags) &&
        _listEquals(other.bookmarkedPosts, bookmarkedPosts) &&
        _listEquals(other.bookmarkedAnswers, bookmarkedAnswers) &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => userId.hashCode ^ reputationPoints.hashCode ^ badges.hashCode ^ watchedTags.hashCode ^ bookmarkedPosts.hashCode ^ bookmarkedAnswers.hashCode ^ updatedAt.hashCode;

  /// 🔹 Debugging
  @override
  String toString() {
    return 'UserProfileModel(userId: $userId, reputationPoints: $reputationPoints, badges: $badges, watchedTags: $watchedTags, bookmarkedPosts: $bookmarkedPosts, bookmarkedAnswers: $bookmarkedAnswers, updatedAt: $updatedAt)';
  }

  /// 🔹 Utility for list equality
  static bool _listEquals(List<String>? a, List<String>? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
