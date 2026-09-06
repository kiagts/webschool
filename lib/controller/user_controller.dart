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

  final officerData = Rxn<AttendanceOfficerModel>();
  bool get isAttendanceOfficer => officerData.value != null && officerData.value!.isActive;

  final auth = FirebaseAuth.instance;
  final dbRefs = Get.find<FirestoreReferences>();
  final navigationService = NavigationService(AppRoutes.router);

  StreamSubscription<User?>? _authSubscription;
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
    _authSubscription?.cancel();
    _userSubscription?.cancel();
    _officerSubscription?.cancel();
    super.onClose();
  }

  /// 🔹 Load cached user (fast startup & offline fallback)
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

  Future<void> _cacheUser(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    final userMap = user.toMap();
    await prefs.setString(_userCacheKey, jsonEncode(userMap));
  }

  Future<void> _clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userCacheKey);
  }

  /// 🔹 Init User
  Future<void> initData() async {
    isLoading.value = true;
    final currentUser = auth.currentUser;

    if (currentUser == null) {
      isLoading.value = false;
      return;
    }

    // 1. Validasi server Firebase Auth
    try {
      await currentUser.reload();
    } on FirebaseAuthException catch (e) {
      // OFFLINE SUPPORT: Abaikan jika error karena tidak ada internet
      if (e.code == 'network-request-failed') {
        debugPrint("⚠️ Offline mode: Tidak ada internet untuk reload(). Lanjut pakai cache.");
      }
      // Logout jika akun dihapus atau dinonaktifkan di console Auth
      else if (e.code == 'user-not-found' || e.code == 'user-disabled' || e.code == 'user-token-expired') {
        await logOut();
        return;
      }
    } catch (e) {
      debugPrint("❌ Error reloading auth user: $e");
    }

    final updatedUser = auth.currentUser;
    if (updatedUser == null) {
      await logOut();
      return;
    }

    // 2. Pantau perubahan token (ter-trigger jika ganti password/email)
    _authSubscription?.cancel();
    _authSubscription = auth.idTokenChanges().listen((User? user) async {
      if (user == null) {
        debugPrint("⚠️ Token tidak valid (mungkin ganti password/email), logging out.");
        await logOut();
      }
    });

    // 3. Ambil data User dari Firestore
    try {
      final doc = await dbRefs.userRef.doc(updatedUser.uid).get();

      if (doc.exists) {
        final user = UserModel.fromFirestore(doc);
        userData.value = user;
        await _cacheUser(user);
      } else {
        // OFFLINE SUPPORT: Pastikan data tidak kosong karena memori cache offline kosong
        if (!doc.metadata.isFromCache) {
          await logOut();
          return;
        }
      }

      _subscribeToUserUpdates(updatedUser.uid);
      _subscribeToOfficerUpdates(updatedUser.uid);

      if (UniversalPlatform.isMobile && userData.value != null) {
        try {
          await FcmService.saveUserFcmToken(user: userData.value!, updateData: true);
          FcmService.listenForTokenRefresh(userData.value!.id!);
          _subscribeUserToTopics(userData.value!);
        } catch (e) {
          debugPrint("⚠️ FCM Init tertunda karena offline: $e");
        }
      }
    } catch (e, st) {
      debugPrint("⚠️ initData fetch error (mungkin offline): $e");

      // OFFLINE SUPPORT FALLBACK: Jika fetch ke Firestore gagal total (timeout),
      // namun ada data di SharedPreferences, izinkan user lanjut masuk.
      if (userData.value != null) {
        debugPrint("✅ Fallback: Melanjutkan masuk dengan data dari SharedPreferences.");
        _subscribeToUserUpdates(updatedUser.uid);
        _subscribeToOfficerUpdates(updatedUser.uid);
      } else {
        debugPrint("❌ Gagal inisialisasi dan cache kosong.");
      }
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
      _subscribeToOfficerUpdates(user.id!);

      if (UniversalPlatform.isMobile) {
        await FcmService.saveUserFcmToken(user: userData.value!, updateData: true);
        FcmService.listenForTokenRefresh(user.id!);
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
        case 'network-request-failed':
          errorMessage = "No internet connection. Please try again.";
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
      if (userData.value != null && UniversalPlatform.isMobile) {
        _unsubscribeUserFromTopics(userData.value!);
      }

      await auth.signOut();

      _authSubscription?.cancel();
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
              // OFFLINE SUPPORT: Pastikan data benar-benar dihapus dari SERVER,
              // bukan dihapus secara semu karena kehilangan koneksi
              if (!snapshot.metadata.isFromCache) {
                await logOut();
              }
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
              officerData.value = null;
            }
          },
          onError: (error) {
            debugPrint("❌ Firestore officer listener error: $error");
          },
        );
  }

  /// 🔹 Helper FCM Topics Subscribe
  void _subscribeUserToTopics(UserModel user) {
    FcmService.subscribeToTopic('forum_global');
    FcmService.subscribeToTopic('all_users');
    final schoolId = dbRefs.schoolId.value ?? '';
    if (schoolId.isEmpty) return;

    FcmService.subscribeToTopic('school_${schoolId}_all');

    if (user.role != null && user.role!.isNotEmpty) {
      FcmService.subscribeToTopic('school_${schoolId}_role_${user.role}');
    }
  }

  /// 🔹 Helper FCM Topics Unsubscribe
  void _unsubscribeUserFromTopics(UserModel user) {
    FcmService.unsubscribeFromTopic('forum_global');
    FcmService.unsubscribeFromTopic('all_users');

    final schoolId = dbRefs.schoolId.value ?? '';
    if (schoolId.isEmpty) return;

    FcmService.unsubscribeFromTopic('school_${schoolId}_all');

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
