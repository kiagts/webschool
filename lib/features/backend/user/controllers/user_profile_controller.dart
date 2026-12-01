import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/finance/e_wallet_model.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/user/badge_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/user/user_profile.dart';
import 'package:skulhub/models/user/user_subscription_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class UserProfileController extends GetxController {
  final String userId;

  // States
  final isLoading = true.obs;
  final userData = Rxn<UserModel>();
  final userProfile = Rxn<UserProfileModel>();
  final userWallet = Rxn<EWalletModel>();
  final subscriptionData = Rxn<UserSubscriptionModel>();
  final transactions = <GlobalTransactionModel>[].obs;
  final allBadges = <BadgeModel>[].obs;

  final dbRefs = FirestoreReferences.instance;

  UserProfileController({required this.userId});

  @override
  void onInit() {
    super.onInit();
    fetchUserProfile();
  }

  Future<void> fetchUserProfile() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchUserData(),
        _fetchUserWallet(),
        _fetchReputationAndBadges(),
        _fetchTransactions(),
      ]);
    } catch (e) {
      debugPrint("❌ Error fetching user profile: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchUserData() async {
    try {
      final userDoc = await dbRefs.userRef.doc(userId).get();
      if (userDoc.exists) {
        final user = UserModel.fromFirestore(userDoc);
        userData.value = user;
        await _fetchUserSubscription(user);
      }
    } catch (e) {
      debugPrint("❌ Error fetching user data: $e");
    }
  }

  Future<void> _fetchUserWallet() async {
    try {
      final walletDoc = await dbRefs.eWalletRef.doc(userId).get();
      if (walletDoc.exists) {
        userWallet.value = EWalletModel.fromFirestore(walletDoc);
      } else {
        userWallet.value = EWalletModel(
          userId: userId,
          balance: 0.0,
          status: EWalletStatus.active,
          createdAt: Timestamp.now(),
          updatedAt: Timestamp.now(),
        );
      }
    } catch (e) {
      debugPrint("❌ Error fetching e-wallet: $e");
    }
  }

  Future<void> _fetchReputationAndBadges() async {
    try {
      // 1. Ambil Profil Reputasi
      final profileDoc = await dbRefs.userProfilesRef.doc(userId).get();
      if (profileDoc.exists) {
        userProfile.value = UserProfileModel.fromFirestore(profileDoc);
      } else {
        userProfile.value = UserProfileModel(
          userId: userId,
          reputationPoints: 0,
          badges: [],
          updatedAt: Timestamp.now(),
        );
      }

      // 2. Ambil Semua Badge dari Koleksi Badges
      final badgesSnapshot = await dbRefs.badgesRef.get();
      allBadges.assignAll(
        badgesSnapshot.docs.map((doc) => BadgeModel.fromFirestore(doc)).toList(),
      );
    } catch (e) {
      debugPrint("❌ Error fetching badges & reputation: $e");
    }
  }

  Future<void> _fetchTransactions() async {
    try {
      final snapshot = await dbRefs.globalTransactionsRef.where('user_id', isEqualTo: userId).orderBy('created_at', descending: true).limit(20).get();

      transactions.assignAll(
        snapshot.docs.map((doc) => GlobalTransactionModel.fromFirestore(doc)).toList(),
      );
    } catch (e) {
      debugPrint("❌ Error fetching transactions: $e");
    }
  }

  Future<void> _fetchUserSubscription(UserModel user) async {
    if (user.activeSubscriptionId != null && user.activeSubscriptionId!.isNotEmpty) {
      try {
        final subDoc = await dbRefs.globalUserSubscriptionsRef.doc(user.activeSubscriptionId).get();
        if (subDoc.exists) {
          subscriptionData.value = UserSubscriptionModel.fromFirestore(subDoc);
          return;
        }
      } catch (e) {
        debugPrint("❌ Error fetching active subscription: $e");
      }
    }

    final isPremium = user.isPremiumActive;
    subscriptionData.value = UserSubscriptionModel(
      id: 'local_fallback',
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

  /// Cek apakah user sudah membuka badge tertentu
  bool isBadgeUnlocked(String? badgeId) {
    if (badgeId == null) return false;
    final ownedBadgeIds = userProfile.value?.badges ?? [];
    return ownedBadgeIds.contains(badgeId);
  }

  /// Daftar badge yang sudah dimiliki user (untuk Story Reel)
  List<BadgeModel> get unlockedBadges => allBadges.where((b) => isBadgeUnlocked(b.id)).toList();

  /// Urutan badge: yang sudah terbuka terlebih dahulu, disusul yang terkunci
  List<BadgeModel> get sortedBadges {
    final unlocked = <BadgeModel>[];
    final locked = <BadgeModel>[];
    for (final badge in allBadges) {
      if (isBadgeUnlocked(badge.id)) {
        unlocked.add(badge);
      } else {
        locked.add(badge);
      }
    }
    return [...unlocked, ...locked];
  }
}
