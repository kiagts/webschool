import 'package:cloud_firestore/cloud_firestore.dart';

enum EWalletStatus { active, frozen, suspended }

class EWalletModel {
  final String userId; // Ini juga akan menjadi Document ID di Firestore
  final double balance;
  final String currency;
  final EWalletStatus status;
  final String? hashedPin; // Opsional: Untuk verifikasi transaksi keluar
  final Timestamp createdAt;
  final Timestamp updatedAt;

  EWalletModel({
    required this.userId,
    this.balance = 0.0,
    this.currency = 'IDR',
    this.status = EWalletStatus.active,
    this.hashedPin,
    required this.createdAt,
    required this.updatedAt,
  });

  // --- copyWith Method ---
  EWalletModel copyWith({
    String? userId,
    double? balance,
    String? currency,
    EWalletStatus? status,
    String? hashedPin,
    Timestamp? createdAt,
    Timestamp? updatedAt,
  }) {
    return EWalletModel(
      userId: userId ?? this.userId,
      balance: balance ?? this.balance,
      currency: currency ?? this.currency,
      status: status ?? this.status,
      hashedPin: hashedPin ?? this.hashedPin,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // --- Factory ---
  factory EWalletModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return EWalletModel(
      userId: doc.id, // ID dokumen selalu merepresentasikan User ID
      balance: (data['balance'] as num?)?.toDouble() ?? 0.0,
      currency: data['currency'] ?? 'IDR',
      status: EWalletStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => EWalletStatus.active,
      ),
      hashedPin: data['hashed_pin'],
      createdAt: data['created_at'] is Timestamp ? data['created_at'] : Timestamp.now(),
      updatedAt: data['updated_at'] is Timestamp ? data['updated_at'] : Timestamp.now(),
    );
  }

  // --- To Firestore ---
  Map<String, dynamic> toFirestore() {
    return {
      'balance': balance,
      'currency': currency,
      'status': status.name,
      'hashed_pin': hashedPin,
      'created_at': createdAt,
      'updated_at': updatedAt,
    }..removeWhere((key, value) => value == null);
  }
}
