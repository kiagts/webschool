import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/routes/navigation_service.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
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

  /// 🔹 Save user to cache, excluding sensitive data
  Future<void> _cacheUser(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    final userMap = user.toMap(); // Exclude password field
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
      await logOut();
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
      await updateToken();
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
      final checkUser = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('email', isEqualTo: email.trim().toLowerCase()).limit(1).get();

      if (checkUser.size < 1) {
        _showErrorNotification(context, 'Email not exist');
        return;
      }

      final userCredential = await auth.signInWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

      final doc = await dbRefs.userRef.doc(userCredential.user!.uid).get();
      if (!doc.exists) throw "User not found in Firestore";

      final user = UserModel.fromFirestore(doc);
      userData.value = user;
      await _cacheUser(user);

      _subscribeToUserUpdates(user.id!);
      await updateToken();

      navigationService.replaceTo(AppUrl.dashboard);
    } catch (error, st) {
      debugPrint("❌ Login error: $error\n$st");
      _showErrorNotification(context, error.toString());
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
      await deleteToken();
      await _clearCache();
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

  /// 🔹 Token Management
  Future<void> updateToken() async {
    if (kIsWeb || userData.value == null) return;
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null) return;

    await dbRefs.userTokenRef.doc(token).set({
      'user_id': userData.value!.id,
      'token': token,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteToken() async {
    if (kIsWeb) return;
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null) return;
    await dbRefs.userTokenRef.doc(token).delete();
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
