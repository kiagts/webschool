import 'package:cloud_firestore/cloud_firestore.dart';

class SubjectModel {
  final String? id;
  String? name;
  String? code;
  String? image;
  String? runningYear;
  String? status;
  String? note;
  List<dynamic>? searchIndex;

  SubjectModel({
    this.id,
    this.name,
    this.code,
    this.image,
    this.runningYear,
    this.status,
    this.note,
    this.searchIndex,
  });

  factory SubjectModel.fromFirestore(DocumentSnapshot document) {
    Map<String, dynamic> data = document.exists ? document.data() as Map<String, dynamic> : {};
    return SubjectModel(
      id: data['id'] as String? ?? '',
      name: data['name'] as String? ?? '',
      code: data['code'] as String? ?? '',
      image: data['image'] as String?,
      runningYear: data['running_year'] as String? ?? '',
      status: data['status'] as String? ?? '',
      note: data['note'] as String?,
      searchIndex: data['search_index'] is List ? List<dynamic>.from(data['search_index']) : [],
    );
  }

  Map<String, dynamic> toFirestore({bool exceptNull = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'name': name,
      'code': code,
      'image': image,
      'running_year': runningYear,
      'status': status,
      'note': note,
      'search_index': searchIndex,
    };
    if (exceptNull) {
      jsonMap.removeWhere((key, value) => value == null);
    }
    return jsonMap;
  }
}
