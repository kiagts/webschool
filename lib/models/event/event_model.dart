// event_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class EventModel {
  final String? id;
  String? title;
  List<Map<String, dynamic>> body;
  String? image;
  Timestamp? createdAt;
  Timestamp? startAt;
  Timestamp? endAt;
  String? status;
  List<dynamic>? searchIndex;
  bool? isHoliday;
  bool? isAllDay;

  EventModel({
    this.id,
    this.title,
    required this.body,
    this.image,
    this.createdAt,
    this.startAt,
    this.endAt,
    this.status,
    this.searchIndex,
    this.isHoliday,
    this.isAllDay,
  });

  factory EventModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return EventModel(
      id: data['id'] as String? ?? '',
      title: data['title'] as String? ?? '',
      body: data['body'] is List ? List<Map<String, dynamic>>.from(data['body'].map((e) => Map<String, dynamic>.from(e as Map))) : [],
      image: data['image'] as String?,
      createdAt: data['created_at'] is Timestamp ? data['created_at'] as Timestamp : Timestamp.now(),
      startAt: data['start_at'] is Timestamp ? data['start_at'] as Timestamp : null,
      endAt: data['end_at'] is Timestamp ? data['end_at'] as Timestamp : null,
      status: data['status'] as String? ?? '',
      searchIndex: data['search_index'] is List ? List<dynamic>.from(data['search_index']) : [],
      isHoliday: data['is_holiday'] is bool ? data['is_holiday'] as bool : false,
      isAllDay: data['is_allday'] is bool ? data['is_allday'] as bool : false,
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'title': title,
      'body': body,
      'image': image,
      'created_at': createdAt ?? FieldValue.serverTimestamp(),
      'start_at': startAt,
      'end_at': endAt,
      'status': status,
      'search_index': searchIndex,
      'is_holiday': isHoliday,
      'is_allday': isAllDay,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }
}
