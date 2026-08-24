import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/models/user/user_subscription_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class UserProfileController extends GetxController {
  final String userId;

  // States
  final isLoading = true.obs;
  final userData = Rxn<UserModel>();
  final subscriptionData = Rxn<UserSubscriptionModel>();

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
      // 1. Ambil data user dari Firestore
      final userDoc = await dbRefs.userRef.doc(userId).get();

      if (!userDoc.exists) {
        debugPrint("❌ User not found!");
        isLoading.value = false;
        return;
      }

      final user = UserModel.fromFirestore(userDoc);
      userData.value = user;

      // 2. Ambil data subscription aktif
      await _fetchUserSubscription(user);
    } catch (e) {
      debugPrint("❌ Error fetching user profile: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchUserSubscription(UserModel user) async {
    // Cek apakah ada relasi ID subscription
    if (user.activeSubscriptionId != null && user.activeSubscriptionId!.isNotEmpty) {
      try {
        final subDoc = await dbRefs.globalUserSubscriptionsRef.doc(user.activeSubscriptionId).get();
        if (subDoc.exists) {
          subscriptionData.value = UserSubscriptionModel.fromFirestore(subDoc);
          return; // Berhenti jika berhasil fetch
        }
      } catch (e) {
        debugPrint("❌ Error fetching user's active subscription: $e");
      }
    }

    // FALLBACK: Jika tidak ada langganan berelasi, muat dari data yang ada di UserModel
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
}
