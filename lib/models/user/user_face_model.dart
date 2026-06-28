import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';

// 🔹 BUAT ENUM UNTUK STATUS WAJAH
enum FaceStatus { pending, confirmed, rejected }

class UserFaceModel {
  final String? userId; // Relasi (Foreign Key) ke UserModel.id
  final String? schoolId; // Untuk multi-tenant
  final String? name; // Denormalisasi agar mudah dibaca di Dashboard
  final String? role; // 'student', 'teacher', 'staff'
  final List<double>? embedding; // Matriks AI
  final String? faceImageUrl; // URL gambar hasil crop (112x112)
  final Timestamp? registeredAt;
  final FaceStatus status;
  final String? runningYear;

  // 🔹 TAMBAHAN BARU: Search Index & Timestamp Pembaruan
  final List<String>? searchIndex;
  final Timestamp? updatedAt;

  UserFaceModel({
    this.userId,
    this.schoolId,
    this.name,
    this.role,
    this.embedding,
    this.faceImageUrl,
    this.registeredAt,
    this.status = FaceStatus.pending,
    this.runningYear,
    this.searchIndex, // 🔹 Inisialisasi searchIndex
    this.updatedAt, // 🔹 Inisialisasi updatedAt
  });

  /// Firestore -> Model
  factory UserFaceModel.fromFirestore(DocumentSnapshot document) {
    final data = document.data() as Map<String, dynamic>? ?? {};

    // Helper untuk mapping string ke enum
    FaceStatus parsedStatus = FaceStatus.pending;
    if (data['status'] == 'confirmed') {
      parsedStatus = FaceStatus.confirmed;
    } else if (data['status'] == 'rejected') {
      parsedStatus = FaceStatus.rejected;
    }

    return UserFaceModel(
      userId: data['user_id'] as String? ?? document.id,
      schoolId: data['school_id'] as String?,
      name: data['name'] as String?,
      role: data['role'] as String?,
      embedding: (data['embedding'] as List?)?.map((e) => (e as num).toDouble()).toList(),
      faceImageUrl: data['face_image_url'] as String?,
      registeredAt: data['registered_at'] is int ? Timestamp.fromMillisecondsSinceEpoch(data['registered_at']) : data['registered_at'] as Timestamp?,
      status: parsedStatus,
      runningYear: data['running_year'] as String?,

      // 🔹 Ambil data baru dari Firestore
      searchIndex: (data['search_index'] as List?)?.map((e) => e.toString()).toList(),
      updatedAt: data['updated_at'] is int ? Timestamp.fromMillisecondsSinceEpoch(data['updated_at']) : data['updated_at'] as Timestamp?,
    );
  }

  /// Model -> Firestore Map
  Map<String, dynamic> toFirestore() {
    return {
      'user_id': userId,
      'school_id': schoolId,
      'name': name,
      'role': role,
      'embedding': embedding,
      'face_image_url': faceImageUrl,
      'registered_at': registeredAt ?? FieldValue.serverTimestamp(),
      'status': status.name,
      'running_year': runningYear,

      // 🔹 Simpan data baru ke Firestore
      'search_index': searchIndex,
      'updated_at': updatedAt ?? FieldValue.serverTimestamp(), // Otomatis pakai waktu server jika null
    }..removeWhere((_, v) => v == null);
  }

  /// Copy with updated values
  UserFaceModel copyWith({
    String? userId,
    String? schoolId,
    String? name,
    String? role,
    List<double>? embedding,
    String? faceImageUrl,
    Timestamp? registeredAt,
    FaceStatus? status,
    String? runningYear,
    List<String>? searchIndex, // 🔹 Tambah parameter copyWith
    Timestamp? updatedAt, // 🔹 Tambah parameter copyWith
  }) {
    return UserFaceModel(
      userId: userId ?? this.userId,
      schoolId: schoolId ?? this.schoolId,
      name: name ?? this.name,
      role: role ?? this.role,
      embedding: embedding ?? this.embedding,
      faceImageUrl: faceImageUrl ?? this.faceImageUrl,
      registeredAt: registeredAt ?? this.registeredAt,
      status: status ?? this.status,
      runningYear: runningYear ?? this.runningYear,
      searchIndex: searchIndex ?? this.searchIndex, // 🔹 Implementasi
      updatedAt: updatedAt ?? this.updatedAt, // 🔹 Implementasi
    );
  }
}
