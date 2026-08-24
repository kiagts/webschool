import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/package/package_model.dart';
import 'package:skulhub/models/user/user_subscription_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class UserSubscriptionController extends GetxController {
  final isLoading = true.obs;
  final isFetchingMore = false.obs;
  final hasMore = true.obs;

  final subscriptionData = Rxn<UserSubscriptionModel>();
  final transactions = <GlobalTransactionModel>[].obs;
  final packages = <PackageModel>[].obs;

  final dbRefs = FirestoreReferences.instance;
  final String userId;

  DocumentSnapshot? _lastDocument;
  final int _limit = 10;

  UserSubscriptionController({required this.userId});

  @override
  void onInit() {
    super.onInit();
    fetchData();
  }

  Future<void> fetchData() async {
    isLoading.value = true;

    // 1. Ambil data langganan menggunakan ID relasi dari UserModel
    await _fetchActiveSubscription();

    // 2. Ambil Daftar Paket
    await _fetchPackages();

    // 3. Ambil Transaksi Awal
    await _fetchInitialTransactions();

    isLoading.value = false;
  }

  /// Mengambil detail langganan berdasarkan relasi ID dari UserModel
  Future<void> _fetchActiveSubscription() async {
    final userController = Get.find<UserController>();
    final user = userController.userData.value;

    if (user == null) return;

    // Cek apakah user memiliki relasi ID subscription yang aktif
    if (user.activeSubscriptionId != null && user.activeSubscriptionId!.isNotEmpty) {
      try {
        // Direct document fetch (Sangat efisien & hemat cost)
        final doc = await dbRefs.globalUserSubscriptionsRef.doc(user.activeSubscriptionId).get();

        if (doc.exists) {
          subscriptionData.value = UserSubscriptionModel.fromFirestore(doc);
          return; // Berhenti jika berhasil fetch dokumen asli
        }
      } catch (e) {
        debugPrint("❌ Error fetching active subscription document: $e");
      }
    }

    // FALLBACK: Jika tidak ada ID relasi (atau error jaringan), buat data secara lokal (Free/Cache)[cite: 13]
    final isPremium = user.isPremiumActive;

    subscriptionData.value = UserSubscriptionModel(
      id: 'local_cache',
      userId: user.id ?? '',
      packageName: user.subscriptionDetails?.packageName ?? (isPremium ? 'Premium Plan' : 'Free Plan'),
      tier: user.subscriptionTier,
      status: isPremium ? SubscriptionStatus.active : SubscriptionStatus.expired,
      currentPeriodStart: user.subscriptionDetails?.startDate ?? Timestamp.now(),
      currentPeriodEnd: user.subscriptionEndDate ?? Timestamp.now(),
      grantedBy: 'system',
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    );
  }

  Future<void> _fetchPackages() async {
    try {
      final pkgSnapshot = await dbRefs.packageRef.get();
      final fetchedPackages = pkgSnapshot.docs.map((doc) => PackageModel.fromFirestore(doc)).toList();

      final freeTier = PackageModel(
        id: 'free',
        name: 'Free Tier',
        description: 'Basic access to essential features',
        price: 0.0,
        discountPrice: 0.0,
        durationDays: 0,
        isPopular: false,
        features: [
          Feature(name: 'Basic academic tracking', enable: true),
          Feature(name: 'Community forum access', enable: true),
          Feature(name: 'Advanced analytics', enable: false),
          Feature(name: 'Priority support', enable: false),
        ],
      );

      packages.assignAll([freeTier, ...fetchedPackages]);
    } catch (e) {
      debugPrint("❌ Error fetching packages: $e");
    }
  }

  Future<void> _fetchInitialTransactions() async {
    hasMore.value = true;
    _lastDocument = null;
    transactions.clear();

    try {
      Query query = dbRefs.globalTransactionsRef.where('user_id', isEqualTo: userId).where('category', isEqualTo: GlobalTransactionCategory.subscription.name).orderBy('created_at', descending: true).limit(_limit);

      final transSnapshot = await query.get();

      if (transSnapshot.docs.isNotEmpty) {
        _lastDocument = transSnapshot.docs.last;
        transactions.assignAll(transSnapshot.docs.map((doc) => GlobalTransactionModel.fromFirestore(doc)).toList());

        if (transSnapshot.docs.length < _limit) {
          hasMore.value = false;
        }
      } else {
        hasMore.value = false;
      }
    } catch (e) {
      debugPrint("❌ Error fetching transactions: $e");
      hasMore.value = false;
    }
  }

  Future<void> fetchMoreTransactions() async {
    if (isFetchingMore.value || !hasMore.value || _lastDocument == null) return;

    isFetchingMore.value = true;
    try {
      Query query = dbRefs.globalTransactionsRef.where('user_id', isEqualTo: userId).where('category', isEqualTo: GlobalTransactionCategory.subscription.name).orderBy('created_at', descending: true).startAfterDocument(_lastDocument!).limit(_limit);

      final transSnapshot = await query.get();

      if (transSnapshot.docs.isNotEmpty) {
        _lastDocument = transSnapshot.docs.last;
        transactions.addAll(transSnapshot.docs.map((doc) => GlobalTransactionModel.fromFirestore(doc)).toList());

        if (transSnapshot.docs.length < _limit) {
          hasMore.value = false;
        }
      } else {
        hasMore.value = false;
      }
    } catch (e) {
      debugPrint("❌ Error fetching more transactions: $e");
    } finally {
      isFetchingMore.value = false;
    }
  }

  void selectPackage(PackageModel pkg) {
    debugPrint("User selected package: ${pkg.name}");
  }
}
