// forum_post_view_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class ForumPostViewModel {
  final String? id;
  final String userId;
  final Timestamp viewedAt;

  ForumPostViewModel({
    this.id,
    required this.userId,
    required this.viewedAt,
  });

  factory ForumPostViewModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};
    return ForumPostViewModel(
      id: doc.id,
      userId: data['user_id'] as String? ?? '',
      viewedAt: data['viewed_at'] is Timestamp ? data['viewed_at'] as Timestamp : Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'user_id': userId,
      'viewed_at': viewedAt,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }

  ForumPostViewModel copyWith({
    String? id,
    String? userId,
    Timestamp? viewedAt,
  }) {
    return ForumPostViewModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      viewedAt: viewedAt ?? this.viewedAt,
    );
  }
}
