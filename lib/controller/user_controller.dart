import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/routes/navigation_service.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/utils/services/fcm_service.dart';
import 'package:skulhub/utils/services/local_notification_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';
import '../reference/firebase_reference.dart';

class UserController extends GetxController {
  final isLoading = false.obs;
  final userData = Rxn<UserModel>();
  final selectedStudent = Rxn<UserModel>();
  final auth = FirebaseAuth.instance;
  final dbRefs = Get.find<FirestoreReferences>();
  final navigationService = NavigationService(AppRoutes.router);
  StreamSubscription? _userSubscription;

  static const _userCacheKey = 'cached_user';

  @override
  void onInit() {
    super.onInit();
    _loadCachedUser();
    initData();
  }

  @override
  void onClose() {
    _userSubscription?.cancel();
    super.onClose();
  }

  /// 🔹 Load cached user (fast startup)
  Future<void> _loadCachedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(_userCacheKey);
    if (cached != null) {
      try {
        userData.value = UserModel.fromJson(cached);
        debugPrint("✅ Loaded user from cache: ${userData.value?.id}");
      } catch (e) {
        debugPrint("❌ Failed to parse cached user: $e");
      }
    }
  }

  /// 🔹 Save user to cache
  Future<void> _cacheUser(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    final userMap = user.toMap();
    await prefs.setString(_userCacheKey, jsonEncode(userMap));
  }

  /// 🔹 Clear cache
  Future<void> _clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userCacheKey);
  }

  /// 🔹 Init User (after Firebase auth ready)
  Future<void> initData() async {
    isLoading.value = true;
    final currentUser = auth.currentUser;

    if (currentUser == null) {
      isLoading.value = false;
      return;
    }

    try {
      final doc = await dbRefs.userRef.doc(currentUser.uid).get();
      if (!doc.exists) {
        await logOut();
        return;
      }

      final user = UserModel.fromFirestore(doc);
      userData.value = user;
      await _cacheUser(user);

      _subscribeToUserUpdates(currentUser.uid);
      if (UniversalPlatform.isMobile) {
        await FcmService.saveUserFcmToken(user: userData.value!, updateData: true);
        FcmService.listenForTokenRefresh(user.id!);
      }
    } catch (e, st) {
      debugPrint("❌ initData error: $e\n$st");
      await logOut();
    } finally {
      isLoading.value = false;
    }
  }

  /// 🔹 Login
  /// 🔹 Login
  Future<void> login({
    required BuildContext context,
    required String email,
    required String password,
  }) async {
    isLoading.value = true;

    try {
      // 1. Check if user exists in your specific school (Your existing logic)
      final checkUser = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('email', isEqualTo: email.trim().toLowerCase()).limit(1).get();

      if (checkUser.size < 1) {
        _showErrorNotification(context, 'Email does not exist in this school');
        return;
      }

      // 2. Attempt Firebase Sign In
      final userCredential = await auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

      // 3. Fetch User Data
      final doc = await dbRefs.userRef.doc(userCredential.user!.uid).get();
      if (!doc.exists) throw "User not found in Firestore";

      final user = UserModel.fromFirestore(doc);
      userData.value = user;
      await _cacheUser(user);

      // 4. Setup Listeners
      _subscribeToUserUpdates(user.id!);
      if (UniversalPlatform.isMobile) {
        await FcmService.saveUserFcmToken(user: userData.value!, updateData: true);
        FcmService.listenForTokenRefresh(user.id!);
      }

      navigationService.replaceTo(AppUrl.dashboard);
    } on FirebaseAuthException catch (e) {
      // 🔹 CUSTOM NOTIFICATION LOGIC HERE
      String errorMessage = "Login failed";

      switch (e.code) {
        case 'user-not-found':
          errorMessage = "No user found for that email.";
          break;
        case 'wrong-password':
          errorMessage = "Incorrect password.";
          break;
        case 'invalid-email':
          errorMessage = "The email address is invalid.";
          break;
        case 'user-disabled':
          errorMessage = "This user account has been disabled.";
          break;
        case 'too-many-requests':
          errorMessage = "Too many login attempts. Please try again later.";
          break;
        case 'network-request-failed':
          errorMessage = "Network error. Please check your connection.";
          break;
        case 'invalid-credential':
          errorMessage = "Invalid credentials provided.";
          break;
        default:
          errorMessage = e.message ?? "An authentication error occurred.";
      }

      debugPrint("❌ FirebaseAuth Error: ${e.code}");
      _showErrorNotification(context, errorMessage);
    } catch (error, st) {
      // 🔹 General Error Catch
      debugPrint("❌ Login error: $error\n$st");
      _showErrorNotification(context, "An unexpected error occurred. Please try again.");
    } finally {
      isLoading.value = false;
    }
  }

  /// 🔹 Logout
  Future<void> logOut() async {
    isLoading.value = true;
    try {
      await auth.signOut();
      _userSubscription?.cancel();
      _clearUserData();
      await _clearCache();
      if (UniversalPlatform.isMobile) {
        await FcmService.deleteUserFcmToken();
        await LocalNotificationService.cancelAllNotifications();
      }
      navigationService.replaceTo(AppUrl.login);
    } catch (e) {
      debugPrint("❌ Logout error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  /// 🔹 Firestore listener (real-time updates)
  void _subscribeToUserUpdates(String uid) {
    _userSubscription?.cancel();
    _userSubscription = dbRefs.userRef
        .doc(uid)
        .snapshots()
        .listen(
          (snapshot) async {
            if (snapshot.exists) {
              final user = UserModel.fromFirestore(snapshot);
              userData.value = user;
              await _cacheUser(user);
            } else {
              await logOut();
            }
          },
          onError: (error) async {
            debugPrint("❌ Firestore listener error: $error");
            await logOut();
          },
        );
  }

  /// 🔹 Helpers
  void _clearUserData() {
    userData.value = null;
    selectedStudent.value = null;
    isLoading.value = false;
  }

  void _showErrorNotification(BuildContext context, String message) {
    if (context.mounted) {
      AppSnackbar.error(context, message);
    }
  }
}
