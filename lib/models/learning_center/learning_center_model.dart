import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum Visibility { public, private }

class LearningCenter {
  final String? id;
  final String name;
  final List<String> adminIds;
  final String? image;
  final String? description;
  final List<dynamic>? searchIndex;
  final String? visibility;

  // New fields
  final Map<String, int>? unreadMessages;
  final Timestamp? lastActivity;
  final String? lastMessage;
  final String? lastSenderId;
  final bool? onlyAdminCanSend;

  LearningCenter({
    this.id,
    required this.name,
    this.adminIds = const [],
    this.image,
    this.description,
    this.searchIndex,
    this.visibility,
    this.unreadMessages,
    this.lastActivity,
    this.lastMessage,
    this.lastSenderId,
    this.onlyAdminCanSend,
  });

  factory LearningCenter.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return LearningCenter(
      id: document.id,
      name: data['name'] as String? ?? '',
      adminIds: data['admin_ids'] is List ? List<String>.from(data['admin_ids'].map((e) => e as String? ?? '')) : [],
      image: data['image'] as String?,
      description: data['description'] as String?,
      searchIndex: data['search_index'] is List ? List<dynamic>.from(data['search_index']) : [],
      visibility: data['visibility'] as String? ?? visibilityString(Visibility.public),

      // New fields mapping
      unreadMessages: (data['unread_messages'] is Map) ? Map<String, int>.from(data['unread_messages']) : {},
      lastActivity: data['last_activity'] as Timestamp?,
      lastMessage: data['last_message'] as String?,
      lastSenderId: data['last_sender_id'] as String?,
      onlyAdminCanSend: data['only_admin_can_send'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'admin_ids': adminIds,
      'image': image,
      'description': description,
      'search_index': searchIndex,
      'visibility': visibility,

      // New fields
      'unread_messages': unreadMessages,
      'last_activity': lastActivity,
      'last_message': lastMessage,
      'last_sender_id': lastSenderId,
      'only_admin_can_send': onlyAdminCanSend,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }

  static Visibility? visibilityEnum(value) {
    Map data = EnumHelper.mapStringKey(Visibility.values);
    return data[value];
  }

  static String? visibilityString(value) {
    Map data = EnumHelper.mapEnumKey(Visibility.values);
    return data[value];
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) || (other is LearningCenter && other.id == id);
  }

  @override
  int get hashCode => id.hashCode;
}
