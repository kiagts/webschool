import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationItem {
  final String id;
  final String category; // payment, attendance, activity, warning, custom
  final String title;
  final String message;
  final String? referenceType; // "activity", "invoice", "attendance", dll
  final String? referenceId; // ID dokumen terkait
  final Map<String, dynamic>? extraData; // data tambahan
  final Timestamp createdAt;
  final bool read;

  NotificationItem({
    required this.id,
    required this.category,
    required this.title,
    required this.message,
    this.referenceType,
    this.referenceId,
    this.extraData,
    required this.createdAt,
    this.read = false,
  });

  Map<String, dynamic> toFirebase() {
    return {
      'category': category,
      'title': title,
      'message': message,
      'referenceType': referenceType,
      'referenceId': referenceId,
      'extraData': extraData,
      'createdAt': createdAt,
      'read': read,
    };
  }

  factory NotificationItem.fromFirebase(String id, Map<String, dynamic> map) {
    return NotificationItem(
      id: id,
      category: map['category'] ?? '',
      title: map['title'] ?? '',
      message: map['message'] ?? '',
      referenceType: map['referenceType'],
      referenceId: map['referenceId'],
      extraData: map['extraData'],
      createdAt: map['createdAt'] ?? Timestamp.now(),
      read: map['read'] ?? false,
    );
  }
}
