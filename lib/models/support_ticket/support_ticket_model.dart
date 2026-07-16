// support_ticket_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum SupportTicketStatus { open, inProgress, resolved, closed }

class SupportTicketModel {
  final String? id;
  final String userId; // Diubah dari studentId
  final String userName; // Field denormalisasi
  final String userRole; // Field denormalisasi
  final String? userImage; // Field denormalisasi
  final String? departmentId; // Menjadi nullable
  final String title;
  final String? topicId;
  final String? notice;
  final String? status;
  final Timestamp createdAt;
  final Timestamp? updatedAt;

  SupportTicketModel({
    this.id,
    required this.userId,
    required this.userName,
    required this.userRole,
    this.userImage,
    this.departmentId,
    required this.title,
    this.topicId,
    this.notice,
    this.status = 'open',
    required this.createdAt,
    this.updatedAt,
  });

  factory SupportTicketModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return SupportTicketModel(
      id: document.id,
      userId: data['user_id'] as String? ?? '',
      userName: data['user_name'] as String? ?? 'Unknown',
      userRole: data['user_role'] as String? ?? 'user',
      userImage: data['user_image'] as String?,
      departmentId: data['department_id'] as String?,
      title: data['title'] as String? ?? '',
      topicId: data['topic_id'] as String?,
      notice: data['notice'] as String?,
      status: data['status'] as String? ?? 'open',
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
      updatedAt: data['updated_at'] is Timestamp ? data['updated_at'] as Timestamp : null,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'user_id': userId,
      'user_name': userName,
      'user_role': userRole,
      'user_image': userImage,
      'department_id': departmentId,
      'title': title,
      'topic_id': topicId,
      'notice': notice,
      'status': status,
      'created_at': createdAt,
      'updated_at': updatedAt ?? FieldValue.serverTimestamp(),
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  static SupportTicketStatus? supportTicketStatusEnum(String? value) {
    Map data = EnumHelper.mapStringKey(SupportTicketStatus.values);
    return data[value];
  }

  static String? supportTicketStatusString(SupportTicketStatus? value) {
    Map data = EnumHelper.mapEnumKey(SupportTicketStatus.values);
    return data[value];
  }
}

class SupportMessage {
  final String? id;
  final String senderId;
  final String message;
  final String? imageUrl;
  final Timestamp sentAt;

  SupportMessage({
    this.id,
    required this.senderId,
    required this.message,
    this.imageUrl,
    required this.sentAt,
  });

  factory SupportMessage.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return SupportMessage(
      id: document.id,
      senderId: data['sender_id'] as String? ?? '',
      message: data['message'] as String? ?? '',
      imageUrl: data['image_url'] as String?,
      sentAt: data['sent_at'] is Timestamp ? data['sent_at'] as Timestamp : Timestamp.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'sender_id': senderId,
      'message': message,
      'image_url': imageUrl,
      'sent_at': sentAt,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}

class SupportTopicModel {
  final String? id;
  final String name;
  final String? description;

  SupportTopicModel({
    this.id,
    required this.name,
    this.description,
  });

  factory SupportTopicModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return SupportTopicModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      description: data['description'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> jsonMap = {
      'name': name,
      'description': description,
    };
    jsonMap.removeWhere((key, value) => value == null);
    return jsonMap;
  }
}
