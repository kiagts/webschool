// tag_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class TagModel {
  final String id;
  int postCount;
  int totalUpvotes;
  int totalViews;
  int totalReplies;
  Timestamp lastUpdated;

  TagModel({
    required this.id,
    this.postCount = 0,
    this.totalUpvotes = 0,
    this.totalViews = 0,
    this.totalReplies = 0,
    required this.lastUpdated,
  });

  factory TagModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};
    return TagModel(
      id: doc.id,
      postCount: int.tryParse('${data['post_count']}') ?? 0,
      totalUpvotes: int.tryParse('${data['total_upvotes']}') ?? 0,
      totalViews: int.tryParse('${data['total_views']}') ?? 0,
      totalReplies: int.tryParse('${data['total_replies']}') ?? 0,
      lastUpdated: data['last_updated'] is Timestamp ? data['last_updated'] as Timestamp : Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'post_count': postCount,
      'total_upvotes': totalUpvotes,
      'total_views': totalViews,
      'total_replies': totalReplies,
      'last_updated': lastUpdated,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}

class TagMetric {
  final String id;
  final String tag;
  final String timeframe;
  final String period;
  int postCount;
  int upvotes;
  int views;
  int replies;

  TagMetric({
    required this.id,
    required this.tag,
    required this.timeframe,
    required this.period,
    this.postCount = 0,
    this.upvotes = 0,
    this.views = 0,
    this.replies = 0,
  });

  factory TagMetric.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};
    return TagMetric(
      id: doc.id,
      tag: data['tag'] as String? ?? '',
      timeframe: data['timeframe'] as String? ?? '',
      period: data['period'] as String? ?? '',
      postCount: int.tryParse('${data['post_count']}') ?? 0,
      upvotes: int.tryParse('${data['upvotes']}') ?? 0,
      views: int.tryParse('${data['views']}') ?? 0,
      replies: int.tryParse('${data['replies']}') ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'tag': tag,
      'timeframe': timeframe,
      'period': period,
      'post_count': postCount,
      'upvotes': upvotes,
      'views': views,
      'replies': replies,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  double get score => ((upvotes * 2) + views + replies).toDouble();
}
