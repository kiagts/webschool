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
  });

  factory UserFcmTokenModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    SnapshotOptions? options,
  ) {
    final data = snapshot.data();
    return UserFcmTokenModel(
      id: snapshot.id,
      userId: data?['userId'],
      deviceModel: data?['deviceModel'],
      deviceBrand: data?['deviceBrand'],
      deviceOs: data?['deviceOs'],
      deviceVersion: data?['deviceVersion'],
      appVersion: data?['appVersion'],
      createdAt: data?['createdAt'],
      updatedAt: data?['updatedAt'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'deviceModel': deviceModel,
      'deviceBrand': deviceBrand,
      'deviceOs': deviceOs,
      'deviceVersion': deviceVersion,
      'appVersion': appVersion,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }
}
