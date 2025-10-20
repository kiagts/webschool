import 'package:cloud_firestore/cloud_firestore.dart';

class AgencyModel {
  final String? id;
  final String? name;
  final bool? registered;
  final String? image;
  final List<String>? searchIndex;

  AgencyModel({
    required this.id,
    required this.name,
    required this.registered,
    required this.image,
    required this.searchIndex,
  });

  /// Safe conversion from Firestore document to AgencyModel
  factory AgencyModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>? ?? {};

    return AgencyModel(
      id: doc.id,
      name: data['name'] is String ? data['name'] as String : null,
      registered: data['registered'] is bool ? data['registered'] as bool : null,
      image: data['image'] is String ? data['image'] as String : null,
      searchIndex: data['search_index'] is List ? List<String>.from((data['search_index'] as List).whereType<String>()) : null,
    );
  }

  /// Convert AgencyModel object to Firestore document (removes null values)
  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> data = {
      'name': name,
      'registered': registered,
      'image': image,
      'search_index': searchIndex,
    };

    /// Remove keys with `null` values
    data.removeWhere((key, value) => value == null);

    return data;
  }
}
