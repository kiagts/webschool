import 'dart:async';
import 'dart:convert';
import 'package:easy_localization/easy_localization.dart';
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
import 'package:http/http.dart' as http;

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
  Future<void> login({
    required BuildContext context,
    required String email,
    required String password,
  }) async {
    isLoading.value = true;

    try {
      // ---------------------------------------------------------
      // 1. ATTEMPT LOGIN FIRST (Moved from Step 2 to Step 1)
      // ---------------------------------------------------------
      final userCredential = await auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

      // ---------------------------------------------------------
      // 2. FETCH & VALIDATE USER (Moved from Step 1 & 3)
      // ---------------------------------------------------------
      // Now that we are logged in, we have permission to read the DB.
      final doc = await dbRefs.userRef.doc(userCredential.user!.uid).get();

      if (!doc.exists) {
        // User is in Auth but not in Firestore DB
        await auth.signOut();
        throw "User profile not found.";
      }

      final user = UserModel.fromFirestore(doc);

      // 3. CHECK SCHOOL ID MATCH
      // Instead of a query, we just check the document we already fetched.
      if (user.schoolId != dbRefs.schoolId.value) {
        await auth.signOut(); // Kick them out immediately
        _showErrorNotification(context, 'Email does not exist in this school');
        isLoading.value = false;
        return;
      }

      // ---------------------------------------------------------
      // 4. SUCCESS: Cache & Listeners
      // ---------------------------------------------------------
      userData.value = user;
      await _cacheUser(user);

      _subscribeToUserUpdates(user.id!);

      if (UniversalPlatform.isMobile) {
        await FcmService.saveUserFcmToken(user: userData.value!, updateData: true);
        FcmService.listenForTokenRefresh(user.id!);
      }

      navigationService.replaceTo(AppUrl.dashboard);
    } on FirebaseAuthException catch (e) {
      // ... (Your existing Auth error handling stays the same) ...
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
        default:
          errorMessage = e.message ?? "Authentication error.";
      }
      _showErrorNotification(context, errorMessage);
    } catch (error, st) {
      debugPrint("❌ Login error: $error\n$st");

      String finalErrorMessage = "An unexpected error occurred. Please try again.";

      // --- CHECK 1: Google Play Services (Android Specific) ---
      // Often manifests as a PlatformException with code "network_error" or similar
      // when the underlying service is missing.
      if (error.toString().contains("google_api_availability") || error.toString().contains("com.google.android.gms")) {
        finalErrorMessage = "Google Play Services are missing or outdated. Please update them.";
      }

      // --- CHECK 2: Device Time ---
      // If the error is network/SSL related, check the clock.
      // We check this LAST because it requires an async call.
      if (finalErrorMessage.contains("unexpected")) {
        bool isTimeValid = await _isDeviceTimeValid();
        if (!isTimeValid) {
          finalErrorMessage = "Your device time is incorrect. Please enable 'Automatic Date & Time' in Settings.";
        }
      }

      _showErrorNotification(context, finalErrorMessage);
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
              // Only logout if the document actually DOES NOT EXIST (deleted user)
              await logOut();
            }
          },
          onError: (error) async {
            debugPrint("❌ Firestore listener error: $error");
            // CHANGE: Remove await logOut();
            // A listener error (like network loss) should not log the user out.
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

  Future<bool> _isDeviceTimeValid() async {
    try {
      final url = Uri.parse('https://www.google.com');
      final response = await http.head(url);

      if (response.statusCode == 200 && response.headers['date'] != null) {
        // ❌ REMOVED: HttpDate.parse (dart:io)
        // ✅ ADDED: DateFormat (works everywhere)

        // HTTP Date format is always: "Wed, 21 Oct 2015 07:28:00 GMT"
        final format = DateFormat("EEE, dd MMM yyyy HH:mm:ss 'GMT'", 'en_US');

        DateTime serverTime;
        try {
          // We parse it as UTC because HTTP headers are always GMT
          serverTime = format.parse(response.headers['date']!, true);
        } catch (e) {
          // If the format varies slightly, assume valid to avoid blocking user
          return true;
        }

        final deviceTime = DateTime.now().toUtc(); // Compare in UTC
        final diff = deviceTime.difference(serverTime).abs();

        if (diff.inMinutes > 5) {
          debugPrint("❌ Clock Skew: Device is off by ${diff.inMinutes} mins.");
          return false;
        }
      }
      return true;
    } catch (e) {
      return true;
    }
  }
}
