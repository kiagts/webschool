import 'package:cloud_firestore/cloud_firestore.dart';

enum SubscriptionStatus {
  trialing, // Uji coba gratis sedang berjalan
  active, // Berlangganan aktif (sudah dibayar / admin grant)
  pastDue, // Masa tenggang (Grace period): Pembayaran gagal, akses masih ada sementara
  canceled, // Dibatalkan pengguna (namun mungkin masih aktif sampai akhir periode)
  expired, // Sudah habis masa berlakunya (Akses ditutup)
}

class UserSubscriptionModel {
  final String id;

  // --- Relasi ---
  final String userId;
  final String? schoolId; // Opsional jika scope global
  final String? packageId; // Referensi ke PackageModel (jika ada)

  // --- Detail Paket (Denormalisasi) ---
  final String packageName;
  final String tier; // e.g., 'premium', 'pro', 'basic'

  // --- Siklus Hidup Berlangganan ---
  final SubscriptionStatus status;
  final Timestamp currentPeriodStart;
  final Timestamp currentPeriodEnd;

  // --- Fitur Trial & Grace Period ---
  final Timestamp? trialStart;
  final Timestamp? trialEnd;
  final bool cancelAtPeriodEnd; // True jika user membatalkan auto-renewal, tapi masih bisa pakai sampai currentPeriodEnd

  // --- Jejak Audit (Audit Trail) ---
  final String grantedBy; // e.g., 'payment_gateway', 'admin_manual', 'system_trial'
  final String? latestTransactionId; // Relasi ke GlobalTransactionModel (jika berbayar)
  final String? notes; // Catatan khusus (e.g., "Diberikan oleh Admin untuk kompensasi down-time")

  final Timestamp createdAt;
  final Timestamp updatedAt;

  UserSubscriptionModel({
    required this.id,
    required this.userId,
    this.schoolId,
    this.packageId,
    required this.packageName,
    required this.tier,
    required this.status,
    required this.currentPeriodStart,
    required this.currentPeriodEnd,
    this.trialStart,
    this.trialEnd,
    this.cancelAtPeriodEnd = false,
    required this.grantedBy,
    this.latestTransactionId,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  // --- Helpers ---

  /// Mengecek apakah pengguna masih memiliki hak akses secara absolut
  bool get hasAccess {
    return status == SubscriptionStatus.active || status == SubscriptionStatus.trialing || status == SubscriptionStatus.pastDue || (status == SubscriptionStatus.canceled && !isPeriodEnded);
  }

  bool get isPeriodEnded {
    return currentPeriodEnd.toDate().isBefore(DateTime.now());
  }

  bool get isTrialing {
    return status == SubscriptionStatus.trialing;
  }

  // --- Factory ---
  factory UserSubscriptionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return UserSubscriptionModel(
      id: doc.id,
      userId: data['user_id'] ?? '',
      schoolId: data['school_id'],
      packageId: data['package_id'],
      packageName: data['package_name'] ?? 'Unknown Package',
      tier: data['tier'] ?? 'basic',
      status: SubscriptionStatus.values.firstWhere((e) => e.name == data['status'], orElse: () => SubscriptionStatus.expired),
      currentPeriodStart: data['current_period_start'] as Timestamp? ?? Timestamp.now(),
      currentPeriodEnd: data['current_period_end'] as Timestamp? ?? Timestamp.now(),
      trialStart: data['trial_start'] as Timestamp?,
      trialEnd: data['trial_end'] as Timestamp?,
      cancelAtPeriodEnd: data['cancel_at_period_end'] ?? false,
      grantedBy: data['granted_by'] ?? 'system',
      latestTransactionId: data['latest_transaction_id'],
      notes: data['notes'],
      createdAt: data['created_at'] as Timestamp? ?? Timestamp.now(),
      updatedAt: data['updated_at'] as Timestamp? ?? Timestamp.now(),
    );
  }

  // --- To Firestore ---
  Map<String, dynamic> toFirestore() {
    return {
      'user_id': userId,
      'school_id': schoolId,
      'package_id': packageId,
      'package_name': packageName,
      'tier': tier,
      'status': status.name,
      'current_period_start': currentPeriodStart,
      'current_period_end': currentPeriodEnd,
      'trial_start': trialStart,
      'trial_end': trialEnd,
      'cancel_at_period_end': cancelAtPeriodEnd,
      'granted_by': grantedBy,
      'latest_transaction_id': latestTransactionId,
      'notes': notes,
      'created_at': createdAt,
      'updated_at': updatedAt,
    }..removeWhere((key, value) => value == null);
  }
}
