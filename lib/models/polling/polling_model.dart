import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/utils/helpers/enum_helper.dart';

enum PollingStatus { draft, active, completed, cancelled }

class PollingOption {
  final String id;
  final String name;
  final String? image;
  final String? description;
  final int voteCount;

  PollingOption({
    required this.id,
    required this.name,
    this.image,
    this.description,
    this.voteCount = 0,
  });

  factory PollingOption.fromMap(Map<String, dynamic> data) {
    return PollingOption(
      id: data['id'] ?? '',
      name: data['name'] ?? '',
      image: data['image'],
      description: data['description'],
      voteCount: data['vote_count'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'image': image,
      'description': description,
      'vote_count': voteCount,
    };
  }
}

class PollingModel {
  final String? id;
  final String? title;
  final String? description;
  final String? bannerImage;
  final String? token;
  final Timestamp? startDate;
  final Timestamp? endDate;
  final Timestamp? countedAt; // --- NEW FIELD ---
  final PollingStatus? status;
  final List<PollingOption>? options;
  final String? createdBy;
  final Timestamp? createdAt;

  PollingModel({
    this.id,
    this.title,
    this.description,
    this.bannerImage,
    this.token,
    this.startDate,
    this.endDate,
    this.countedAt, // --- NEW FIELD ---
    this.status = PollingStatus.draft,
    this.options,
    this.createdBy,
    this.createdAt,
  });

  factory PollingModel.fromFirestore(DocumentSnapshot document) {
    final data = document.data() as Map<String, dynamic>? ?? {};

    return PollingModel(
      id: data['id'] as String? ?? document.id,
      title: data['title'] as String?,
      description: data['description'] as String?,
      bannerImage: data['banner_image'] as String?,
      token: data['token'] as String?,
      startDate: data['start_date'] is int ? Timestamp.fromMillisecondsSinceEpoch(data['start_date']) : data['start_date'] as Timestamp?,
      endDate: data['end_date'] is int ? Timestamp.fromMillisecondsSinceEpoch(data['end_date']) : data['end_date'] as Timestamp?,
      countedAt: data['counted_at'] is int ? Timestamp.fromMillisecondsSinceEpoch(data['counted_at']) : data['counted_at'] as Timestamp?, // --- NEW FIELD ---
      status: pollingStatusEnum(data['status'] as String?),
      options: (data['options'] as List<dynamic>?)?.map((e) => PollingOption.fromMap(Map<String, dynamic>.from(e))).toList(),
      createdBy: data['created_by'] as String?,
      createdAt: data['created_at'] is int ? Timestamp.fromMillisecondsSinceEpoch(data['created_at']) : data['created_at'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'banner_image': bannerImage,
      'token': token,
      'start_date': startDate,
      'end_date': endDate,
      'counted_at': countedAt, // --- NEW FIELD ---
      'status': pollingStatusString(status),
      'options': options?.map((e) => e.toMap()).toList(),
      'created_by': createdBy,
      'created_at': createdAt,
    }..removeWhere((_, v) => v == null);
  }

  static PollingStatus? pollingStatusEnum(String? value) {
    Map data = EnumHelper.mapStringKey(PollingStatus.values);
    return data[value];
  }

  static String? pollingStatusString(PollingStatus? value) {
    Map data = EnumHelper.mapEnumKey(PollingStatus.values);
    return data[value];
  }
}
