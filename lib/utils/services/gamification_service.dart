import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/user/badge_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../../main.dart';

class GamificationService extends GetxService {
  static GamificationService get to => Get.find();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  void onInit() {
    super.onInit();
    // Mengeksekusi seeder di latar belakang (microtask) tanpa mengganggu render UI
    Future.microtask(() => seedInitialBadges());
  }

  // =========================================================================
  // FUNGSI SEEDER: MENGISI DATA BADGE DENGAN URL GAMBAR PNG
  // =========================================================================
  Future<void> seedInitialBadges() async {
    try {
      final snapshot = await _firestore.collection('gamification_badges').limit(1).get();
      if (snapshot.docs.isNotEmpty) return;

      debugPrint("Seeding Initial Badges with PNG URLs...");

      final List<BadgeModel> initialBadges = [
        BadgeModel(
          name: "First Step",
          description: "Enrolled in your first course.",
          imageUrl: "https://cdn-icons-png.flaticon.com/512/6153/6153434.png",
          triggerAction: "enroll_course",
          targetCount: 1,
          bonusPoints: 50,
          color: "#E56A63", // Menggunakan aksen merah lembut Teranos
        ),
        BadgeModel(
          name: "Course Junkie",
          description: "Enrolled in 5 courses.",
          imageUrl: "https://cdn-icons-png.flaticon.com/512/3308/3308562.png",
          triggerAction: "enroll_course",
          targetCount: 5,
          bonusPoints: 200,
          color: "#9C27B0",
        ),
        BadgeModel(
          name: "Bookworm",
          description: "Acquired 3 E-Books.",
          imageUrl: "https://cdn-icons-png.flaticon.com/512/2436/2436702.png",
          triggerAction: "read_book",
          targetCount: 3,
          bonusPoints: 100,
          color: "#03A9F4",
        ),
        BadgeModel(
          name: "Quiz Master",
          description: "Completed 10 Quizzes.",
          imageUrl: "https://cdn-icons-png.flaticon.com/512/5726/5726678.png",
          triggerAction: "enroll_quiz",
          targetCount: 10,
          bonusPoints: 300,
          color: "#FF9800",
        ),
        BadgeModel(
          name: "Ice Breaker",
          description: "Created your first forum post.",
          imageUrl: "https://cdn-icons-png.flaticon.com/512/2190/2190552.png",
          triggerAction: "forum_post",
          targetCount: 1,
          bonusPoints: 20,
          color: "#00BCD4",
        ),
        BadgeModel(
          name: "Social Butterfly",
          description: "Replied to 20 forum posts.",
          imageUrl: "https://cdn-icons-png.flaticon.com/512/1368/1368028.png",
          triggerAction: "forum_reply",
          targetCount: 20,
          bonusPoints: 150,
          color: "#E91E63",
        ),
      ];

      WriteBatch batch = _firestore.batch();
      for (var badge in initialBadges) {
        DocumentReference docRef = _firestore.collection('gamification_badges').doc();
        batch.set(docRef, badge.toFirestore());
      }
      await batch.commit();
      debugPrint("Successfully seeded initial badges!");
    } catch (e) {
      debugPrint("Error seeding badges: $e");
    }
  }

  // =========================================================================
  // FUNGSI RECORD ACTION & EVALUASI LEVEL/BADGES
  // =========================================================================
  Future<void> recordUserAction(String actionType, {int pointsToAward = 0}) async {
    // final currentUser = UserController.instance.currentUser.value;
    // if (currentUser == null || currentUser.id == null) return;
    //
    // final userId = currentUser.id!;
    // final userRef = _firestore.collection('users').doc(userId);
    //
    // try {
    //   final badgeQuery = await _firestore.collection('gamification_badges').where('trigger_action', isEqualTo: actionType).get();
    //
    //   final availableBadges = badgeQuery.docs.map((doc) => BadgeModel.fromFirestore(doc)).toList();
    //
    //   await _firestore.runTransaction((transaction) async {
    //     final snapshot = await transaction.get(userRef);
    //     if (!snapshot.exists) return;
    //
    //     final data = snapshot.data()!;
    //     Map<String, int> currentStats = Map<String, int>.from(data['user_stats'] ?? {});
    //     List<String> currentBadges = List<String>.from(data['badges'] ?? []);
    //     int currentPoints = data['points'] ?? 0;
    //
    //     int actionCount = (currentStats[actionType] ?? 0) + 1;
    //     currentStats[actionType] = actionCount;
    //     currentPoints += pointsToAward;
    //
    //     List<BadgeModel> newUnlockedBadges = [];
    //     for (var badge in availableBadges) {
    //       if (actionCount >= badge.targetCount && !currentBadges.contains(badge.id)) {
    //         currentBadges.add(badge.id!);
    //         currentPoints += badge.bonusPoints;
    //         newUnlockedBadges.add(badge);
    //       }
    //     }
    //
    //     transaction.update(userRef, {
    //       'user_stats': currentStats,
    //       'badges': currentBadges,
    //       'points': currentPoints,
    //       'current_level': (currentPoints ~/ 1000) + 1,
    //     });
    //
    //     if (newUnlockedBadges.isNotEmpty) {
    //       for (var badge in newUnlockedBadges) {
    //         _showBadgeUnlockedUI(badge);
    //       }
    //     }
    //   });
    //
    //   // Sinkronkan state GetX agar UI profil otomatis diperbarui
    //   //UserController.instance.refreshUserData();
    // } catch (e) {
    //   debugPrint("Gamification Error: $e");
    // }
  }

  // =========================================================================
  // MENAMPILKAN SNACKBAR NATIVE DENGAN GLOBAL KEY (Aman untuk go_router)
  // =========================================================================
  void _showBadgeUnlockedUI(BadgeModel badge) {
    // Parsing warna dari hex string ke objek Color Flutter
    Color badgeColor = const Color(0xFFFFD700);
    if (badge.color.startsWith('#')) {
      try {
        badgeColor = Color(int.parse(badge.color.substring(1, 7), radix: 16) + 0xFF000000);
      } catch (_) {}
    }

    // Desain SnackBar Bawaan Flutter yang Cantik (Native)
    final snackBar = SnackBar(
      backgroundColor: badgeColor.withOpacity(0.95),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: const EdgeInsets.all(16),
      duration: const Duration(seconds: 5),
      elevation: 10,
      content: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Gambar PNG Lencana
          badge.imageUrl.isNotEmpty
              ? Image.network(
                  badge.imageUrl,
                  width: 48,
                  height: 48,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(Icons.workspace_premium, color: Colors.white, size: 40),
                )
              : const Icon(Icons.workspace_premium, color: Colors.white, size: 48),

          const SizedBox(width: 16),

          // Teks Notifikasi
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("new_badge_unlocked"),
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  "You earned the '${badge.name}' badge!\n${badge.description}",
                  style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    // Tampilkan SnackBar menggunakan GlobalKey tanpa butuh BuildContext
    globalMessengerKey.currentState?.showSnackBar(snackBar);
  }
}
