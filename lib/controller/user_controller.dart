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
// ---> IMPORT MODEL ATTENDANCE OFFICER <---
import 'package:skulhub/models/institution_attendance/attendance_officer_model.dart';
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

  // ---> STATE UNTUK PETUGAS ABSENSI <---
  final officerData = Rxn<AttendanceOfficerModel>();
  bool get isAttendanceOfficer => officerData.value != null && officerData.value!.isActive;

  final auth = FirebaseAuth.instance;
  final dbRefs = Get.find<FirestoreReferences>();
  final navigationService = NavigationService(AppRoutes.router);

  StreamSubscription? _userSubscription;
  StreamSubscription? _officerSubscription;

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
    _officerSubscription?.cancel();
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
      _subscribeToOfficerUpdates(currentUser.uid); // ---> PANTAU STATUS PETUGAS <---

      if (UniversalPlatform.isMobile) {
        await FcmService.saveUserFcmToken(user: userData.value!, updateData: true);
        FcmService.listenForTokenRefresh(user.id!);

        // ---> SUBSCRIBE KE TOPIC DINAMIS SAAT INIT <---
        _subscribeUserToTopics(user);
      }
    } catch (e, st) {
      debugPrint("❌ initData error: $e\n$st");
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
      final userCredential = await auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

      final doc = await dbRefs.userRef.doc(userCredential.user!.uid).get();

      if (!doc.exists) {
        await auth.signOut();
        throw "User profile not found.";
      }

      final user = UserModel.fromFirestore(doc);

      if (user.schoolId != dbRefs.schoolId.value) {
        await auth.signOut();
        _showErrorNotification(context, 'Email does not exist in this school');
        isLoading.value = false;
        return;
      }

      userData.value = user;
      await _cacheUser(user);

      _subscribeToUserUpdates(user.id!);
      _subscribeToOfficerUpdates(user.id!); // ---> PANTAU STATUS PETUGAS SAAT LOGIN <---

      if (UniversalPlatform.isMobile) {
        await FcmService.saveUserFcmToken(user: userData.value!, updateData: true);
        FcmService.listenForTokenRefresh(user.id!);

        // ---> SUBSCRIBE KE TOPIC DINAMIS SAAT LOGIN <---
        _subscribeUserToTopics(user);
      }

      navigationService.replaceTo(AppUrl.dashboard);
    } on FirebaseAuthException catch (e) {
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

      if (error.toString().contains("google_api_availability") || error.toString().contains("com.google.android.gms")) {
        finalErrorMessage = "Google Play Services are missing or outdated. Please update them.";
      }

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
      // ---> UNSUBSCRIBE DARI TOPIC SEBELUM HAPUS DATA <---
      if (userData.value != null && UniversalPlatform.isMobile) {
        _unsubscribeUserFromTopics(userData.value!);
      }

      await auth.signOut();
      _userSubscription?.cancel();
      _officerSubscription?.cancel();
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

  /// 🔹 Firestore listener (real-time updates) untuk User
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
            debugPrint("❌ Firestore user listener error: $error");
          },
        );
  }

  /// 🔹 Firestore listener (real-time updates) untuk Petugas Absensi
  void _subscribeToOfficerUpdates(String uid) {
    _officerSubscription?.cancel();
    _officerSubscription = dbRefs.attendanceOfficerRef
        .doc(uid)
        .snapshots()
        .listen(
          (snapshot) {
            if (snapshot.exists) {
              officerData.value = AttendanceOfficerModel.fromFirestore(snapshot);
            } else {
              officerData.value = null; // Bukan petugas / telah dihapus
            }
          },
          onError: (error) {
            debugPrint("❌ Firestore officer listener error: $error");
          },
        );
  }

  /// 🔹 Helper FCM Topics Subscribe
  void _subscribeUserToTopics(UserModel user) {
    // 1. TOPIC FORUM GLOBAL (Semua user aplikasi Skulhub)
    FcmService.subscribeToTopic('forum_global');
    FcmService.subscribeToTopic('all_users');
    final schoolId = dbRefs.schoolId.value ?? '';
    if (schoolId.isEmpty) return;

    // 2. Topic Global untuk 1 Sekolah (Semua warga sekolah tsb)
    FcmService.subscribeToTopic('school_${schoolId}_all');

    // 3. Topic Spesifik Role (Misal: hanya untuk 'student' atau 'teacher' di sekolah tsb)
    if (user.role != null && user.role!.isNotEmpty) {
      FcmService.subscribeToTopic('school_${schoolId}_role_${user.role}');
    }
  }

  /// 🔹 Helper FCM Topics Unsubscribe
  void _unsubscribeUserFromTopics(UserModel user) {
    // 1. Unsubscribe Topic Forum Global
    FcmService.unsubscribeFromTopic('forum_global');
    FcmService.unsubscribeFromTopic('all_users');

    final schoolId = dbRefs.schoolId.value ?? '';
    if (schoolId.isEmpty) return;

    // 2. Unsubscribe Topic Global Sekolah
    FcmService.unsubscribeFromTopic('school_${schoolId}_all');

    // 3. Unsubscribe Topic Spesifik Role
    if (user.role != null && user.role!.isNotEmpty) {
      FcmService.unsubscribeFromTopic('school_${schoolId}_role_${user.role}');
    }
  }

  /// 🔹 Helpers
  void _clearUserData() {
    userData.value = null;
    selectedStudent.value = null;
    officerData.value = null;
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
        final format = DateFormat("EEE, dd MMM yyyy HH:mm:ss 'GMT'", 'en_US');

        DateTime serverTime;
        try {
          serverTime = format.parse(response.headers['date']!, true);
        } catch (e) {
          return true;
        }

        final deviceTime = DateTime.now().toUtc();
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
