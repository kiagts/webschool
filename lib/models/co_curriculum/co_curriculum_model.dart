import 'package:cloud_firestore/cloud_firestore.dart';

class CoCurriculumModel {
  final String? id;
  final String name;
  final String category;
  final int participantsCount;
  final bool isActive;
  final String? schedule;
  final String? location;
  final List<String> adminIds;

  CoCurriculumModel({
    this.id,
    required this.name,
    required this.category,
    this.participantsCount = 0,
    this.isActive = true,
    this.schedule,
    this.location,
    this.adminIds = const [],
  });

  factory CoCurriculumModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.exists ? doc.data() as Map<String, dynamic> : {};
    return CoCurriculumModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      category: data['category'] as String? ?? 'Others',
      participantsCount: data['participants_count'] as int? ?? 0,
      isActive: data['is_active'] as bool? ?? true,
      schedule: data['schedule'] as String?,
      location: data['location'] as String?,
      adminIds: data['admin_ids'] is List ? List<String>.from(data['admin_ids'].map((e) => e as String? ?? '')) : [],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'category': category,
      'participants_count': participantsCount,
      'is_active': isActive,
      'schedule': schedule,
      'location': location,
      'admin_ids': adminIds,
    };

    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }
}
