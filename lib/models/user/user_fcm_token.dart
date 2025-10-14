import 'package:cloud_firestore/cloud_firestore.dart';

class UserFcmTokenModel {
  final String id; // this will be the same as the documentId (fcm token)
  final String? userId;
  final String? deviceModel;
  final String? deviceBrand;
  final String? deviceOs;
  final String? deviceVersion;
  final String? appVersion;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;
  final String? token;

  UserFcmTokenModel({
    required this.id,
    this.userId,
    this.deviceModel,
    this.deviceBrand,
    this.deviceOs,
    this.deviceVersion,
    this.appVersion,
    this.createdAt,
    this.updatedAt,
    this.token,
  });

  factory UserFcmTokenModel.fromFirestore(DocumentSnapshot document) {
    final data = document.data() as Map<String, dynamic>? ?? {};
    return UserFcmTokenModel(
      id: data['id'] ?? document.id,
      userId: data['userId'],
      deviceModel: data['deviceModel'],
      deviceBrand: data['deviceBrand'],
      deviceOs: data['deviceOs'],
      deviceVersion: data['deviceVersion'],
      appVersion: data['appVersion'],
      createdAt: data['createdAt'],
      updatedAt: data['updatedAt'],
      token: data['token'],
    );
  }

  Map<String, dynamic> toFirestore({bool update = false}) {
    final Map<String, dynamic> jsonMap = {
      'id': id,
      'userId': userId,
      'deviceModel': deviceModel,
      'deviceBrand': deviceBrand,
      'deviceOs': deviceOs,
      'deviceVersion': deviceVersion,
      'appVersion': appVersion,
      'createdAt': update ? null : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'token': token,
    };

    jsonMap.removeWhere((key, value) => value == null);

    return jsonMap;
  }
}
