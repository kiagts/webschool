import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/routes/navigation_service.dart';
import 'package:skulhub/controller/notification_controller.dart';
import 'package:skulhub/features/backend/classroom/controllers/classroom_controller.dart';
import 'package:skulhub/features/backend/forum/controllers/forum_controller.dart';
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_controller.dart';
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

  /// 🔹 State reaktif GetX khusus untuk memantau perubahan ID atau Role user.
  /// Karena menggunakan RxString, GetX otomatis mengabaikan update jika nilainya sama
  /// (misal saat hanya `online` atau `last_activity` yang berubah di Firestore).
  final authRouteKey = ''.obs;
  String _lastSyncedRouteKey = '';

  final officerData = Rxn<AttendanceOfficerModel>();
  bool get isAttendanceOfficer => officerData.value != null && officerData.value!.isActive;

  final auth = FirebaseAuth.instance;
  final dbRefs = Get.find<FirestoreReferences>();
  late final NavigationService navigationService = NavigationService(AppRoutes.router);

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription? _userSubscription;
  StreamSubscription? _officerSubscription;
  Worker? _userChangeWorker;
  Worker? _routeKeyWorker;

  static const _userCacheKey = 'cached_user';
  static const _deviceUuidKey = 'skulhub_device_uuid';

  // --- IDENTITAS PERANGKAT PERSISTEN (SINGLE WORKING / ANTI MULTI-DEVICE) ---
  final RxString deviceId = ''.obs;
  final RxString deviceInfo = ''.obs;

  static String _generateUuidV4() {
    final rng = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant RFC 4122
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20, 32)}';
  }

  /// Mengembalikan UUID unik perangkat ini dari SharedPreferences (dibuat sekali saat pertama kali jalan,
  /// dan tidak dihapus saat logout agar 1 perangkat selalu punya identitas konsisten).
  Future<String> ensureDeviceId() async {
    if (deviceId.value.trim().isNotEmpty) return deviceId.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      String? saved = prefs.getString(_deviceUuidKey);
      if (saved == null || saved.trim().isEmpty) {
        saved = _generateUuidV4();
        await prefs.setString(_deviceUuidKey, saved);
      }
      deviceId.value = saved;
      return saved;
    } catch (e) {
      debugPrint('⚠️ Failed to load/save device UUID: $e');
      if (deviceId.value.isEmpty) {
        deviceId.value = _generateUuidV4();
      }
      return deviceId.value;
    }
  }

  /// Mengembalikan nama perangkat yang mudah dibaca pengawas (mis. "Samsung SM-A546E" / "Chrome").
  Future<String> ensureDeviceInfo() async {
    if (deviceInfo.value.trim().isNotEmpty) return deviceInfo.value;
    final plugin = DeviceInfoPlugin();
    String info = 'Unknown Device';
    try {
      if (kIsWeb) {
        final webInfo = await plugin.webBrowserInfo;
        info = 'Web (${webInfo.browserName.name})';
      } else if (UniversalPlatform.isAndroid) {
        final androidInfo = await plugin.androidInfo;
        info = '${androidInfo.brand} ${androidInfo.model}'.trim();
      } else if (UniversalPlatform.isIOS) {
        final iosInfo = await plugin.iosInfo;
        info = iosInfo.name.trim().isNotEmpty ? iosInfo.name : iosInfo.model;
      } else if (UniversalPlatform.isWindows) {
        final winInfo = await plugin.windowsInfo;
        info = 'Windows (${winInfo.computerName})';
      } else if (UniversalPlatform.isMacOS) {
        final macInfo = await plugin.macOsInfo;
        info = 'macOS (${macInfo.model})';
      } else if (UniversalPlatform.isLinux) {
        final linuxInfo = await plugin.linuxInfo;
        info = linuxInfo.prettyName;
      }
    } catch (e) {
      debugPrint('⚠️ Failed to fetch deviceInfo: $e');
    }
    deviceInfo.value = info;
    return info;
  }

  Future<void> _initDeviceIdentity() async {
    await Future.wait([
      ensureDeviceId(),
      ensureDeviceInfo(),
    ]);
  }

  // ===========================================================================
  // 🔹 ROLE HELPERS & DYNAMIC ROUTES CONFIGURATION
  // ===========================================================================
  String get currentUserId => (userData.value?.id ?? '').trim();
  String get currentRole => (userData.value?.role ?? '').toLowerCase().trim();

  bool get isAdmin => currentRole == 'admin';
  bool get isPrincipal => currentRole == 'principal' || currentRole == 'headmaster' || currentRole == 'kepala_sekolah';
  bool get isTeacher => currentRole == 'teacher';
  bool get isStudent => currentRole == 'student';
  bool get isParent => currentRole == 'parent';
  bool get isStaff => currentRole == 'staff';
  bool get isPublic {
    final user = userData.value;
    if (user == null) return false;
    return currentRole == 'public' || currentRole == 'general' || user.schoolId == null || user.schoolId!.trim().isEmpty;
  }

  /// 🔹 Hak akses ke modul Laporan & Analitik:
  /// Admin, Kepala Sekolah, atau Guru/Staff yang memiliki `canAccessReport == true`
  bool get canAccessReports {
    final user = userData.value;
    if (user == null) return false;
    if (isAdmin || isPrincipal) return true;
    if ((isTeacher || isStaff) && user.canAccessReport) return true;
    return false;
  }

  /// 🔹 Hak akses ke modul Sarana & Prasarana Sekolah (SARPRAS):
  /// Admin, Kepala Sekolah, atau Guru/Staff yang memiliki `canManageFacilities == true`
  bool get canAccessSchoolFacilities {
    final user = userData.value;
    if (user == null) return false;
    if (isAdmin || isPrincipal) return true;
    if ((isTeacher || isStaff) && user.canManageFacilities) return true;
    return false;
  }

  /// 🔹 Sinkronisasi key GetX berdasarkan kombinasi ID dan Role
  void _syncAuthRouteKey() {
    final u = userData.value;
    if (u == null) {
      authRouteKey.value = isLoading.value ? 'boot_loading' : 'guest';
      return;
    }
    // Hanya berubah jika ID user berubah atau Role (beserta izin route) berubah
    authRouteKey.value = '${u.id ?? ''}:${currentRole}:${isPublic}:${u.canManageTeacherAttendance}:${u.canShowTeacherAttendaceReport}:${u.canAccessReport}:${u.canManageFacilities}';
  }

  /// 🔹 Memastikan `AppRoutes.syncDynamicRoutes` hanya dipanggil sekali untuk setiap perubahan key
  void _syncRoutesIfNeeded() {
    if (_lastSyncedRouteKey == authRouteKey.value) return;
    _lastSyncedRouteKey = authRouteKey.value;
    AppRoutes.syncDynamicRoutes(this);
  }

  /// 🔹 Default landing route setelah login berdasarkan role
  String get defaultRouteByRole {
    if (userData.value == null) return AppUrl.login;
    return AppUrl.dashboard;
  }

  /// 🔹 Daftar route backend yang diizinkan secara dinamis berdasarkan role user
  Set<String> get allowedRoutes {
    final user = userData.value;
    if (user == null) return <String>{};

    // User umum (tanpa sekolah) hanya bisa mengakses Dashboard Umum & fitur global
    if (isPublic) {
      return {
        AppUrl.home,
        AppUrl.dashboard,
        AppUrl.explore,
        AppUrl.forum,
      };
    }

    // Route dasar yang bisa diakses semua role sekolah yang sudah login
    final Set<String> routes = {
      AppUrl.home,
      AppUrl.dashboard,
      AppUrl.explore,
      AppUrl.forum,
      AppUrl.support,
      AppUrl.event,
    };

    if (isAdmin) {
      routes.addAll({
        AppUrl.classroom,
        AppUrl.coCurriculum,
        AppUrl.studyProgram,
        AppUrl.questionBank,
        AppUrl.onlineExamEvent,
        AppUrl.community,
        // Reports & Analytics
        AppUrl.attendanceReport,
        AppUrl.classroomJournalReport,
        AppUrl.learningActivityReport,
        AppUrl.studentMarksOverallReport,
        // Administration - Attendance
        AppUrl.institutionAttendanceReport,
        AppUrl.manageTeacherAttendance,
        AppUrl.subjectAttendanceTeacherReport,
        AppUrl.subjectAttendanceStudentReport,
        // Administration - Leave, Marks, Billing
        AppUrl.studentPermission,
        AppUrl.studentMarksManagement,
        AppUrl.billing,
        // School Facilities & System Management
        AppUrl.schoolFacilities,
        AppUrl.masterManagement,
        AppUrl.setting,
      });
    } else if (isPrincipal) {
      routes.addAll({
        AppUrl.classroom,
        AppUrl.coCurriculum,
        AppUrl.onlineExamEvent,
        // Reports & Analytics
        AppUrl.attendanceReport,
        AppUrl.classroomJournalReport,
        AppUrl.learningActivityReport,
        AppUrl.studentMarksOverallReport,
        AppUrl.userSubscriptionReport,
        // Administration & Facilities
        AppUrl.studentPermission,
        AppUrl.schoolFacilities,
        AppUrl.billing,
      });
    } else if (isTeacher) {
      routes.addAll({
        AppUrl.classroom,
        AppUrl.coCurriculum,
        AppUrl.teacherSchedule,
        AppUrl.studyProgram,
        AppUrl.questionBank,
        AppUrl.onlineExamEvent,
        AppUrl.community,
        // Administration - Attendance
        AppUrl.institutionAttendanceReport,
        AppUrl.teacherAttendance,
        AppUrl.subjectAttendanceTeacherReport,
        AppUrl.subjectAttendanceStudentReport,
        // Administration - Leave & Marks
        AppUrl.studentPermission,
        AppUrl.studentMarksManagement,
      });
      if (user.canManageTeacherAttendance) {
        routes.add(AppUrl.manageTeacherAttendance);
      }
      if (user.canShowTeacherAttendaceReport) {
        routes.add(AppUrl.attendanceReport);
      }
      if (user.canAccessReport) {
        routes.addAll({
          AppUrl.attendanceReport,
          AppUrl.classroomJournalReport,
          AppUrl.learningActivityReport,
          AppUrl.studentMarksOverallReport,
        });
      }
      if (user.canManageFacilities) {
        routes.add(AppUrl.schoolFacilities);
      }
    } else if (isStudent) {
      routes.addAll({
        AppUrl.classroom,
        AppUrl.coCurriculum,
        AppUrl.onlineExamEvent,
        AppUrl.community,
        AppUrl.institutionAttendanceReport,
        AppUrl.studentMarksReport,
        AppUrl.billing,
      });
    } else if (isParent) {
      routes.addAll({
        AppUrl.classroom,
        AppUrl.institutionAttendanceReport,
        AppUrl.billing,
      });
    } else if (isStaff) {
      routes.addAll({
        AppUrl.coCurriculum,
        AppUrl.studentPermission,
      });
      if (user.canManageTeacherAttendance) {
        routes.add(AppUrl.manageTeacherAttendance);
      }
      if (user.canShowTeacherAttendaceReport) {
        routes.add(AppUrl.attendanceReport);
      }
      if (user.canAccessReport) {
        routes.addAll({
          AppUrl.attendanceReport,
          AppUrl.classroomJournalReport,
          AppUrl.learningActivityReport,
          AppUrl.studentMarksOverallReport,
        });
      }
      if (user.canManageFacilities) {
        routes.add(AppUrl.schoolFacilities);
      }
    }

    return routes;
  }

  /// 🔹 Mengecek apakah sebuah path/location cocok dengan prefix route
  bool _matchesRoutePrefix(String location, String routePrefix) {
    if (routePrefix == '/') return location == '/';
    return location == routePrefix || location.startsWith('$routePrefix/') || location.startsWith('$routePrefix?');
  }

  /// 🔹 Mengecek apakah user saat ini berhak mengakses route tertentu
  bool canAccessRoute(String routeLocation) {
    if (userData.value == null) return false;
    final cleanLocation = routeLocation.trim();
    if (cleanLocation.isEmpty) return false;

    for (final allowed in allowedRoutes) {
      if (_matchesRoutePrefix(cleanLocation, allowed)) {
        return true;
      }
    }
    return false;
  }

  /// 🔹 Route guard untuk GoRouter redirect:
  /// Mengembalikan `AppUrl.login` jika belum login, atau `defaultRouteByRole` jika halaman tidak sesuai rolenya
  String? guardRoute(String matchedLocation) {
    if (isLoading.value) return null;
    if (userData.value == null) return AppUrl.login;
    if (canAccessRoute(matchedLocation)) return null;
    return defaultRouteByRole;
  }

  @override
  void onInit() {
    super.onInit();
    // 1. Setiap kali userData atau isLoading berubah, hitung ulang `authRouteKey` (id + role)
    _userChangeWorker = everAll([userData, isLoading], (_) => _syncAuthRouteKey());

    // 2. `ever(authRouteKey)` HANYA terpanggil ketika `id` atau `role` benar-benar berubah!
    // Gunakan addPostFrameCallback agar tidak menabrak siklus build/redirect GoRouter yang sedang berjalan.
    _routeKeyWorker = ever<String>(authRouteKey, (_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncRoutesIfNeeded();
      });
    });

    unawaited(_initDeviceIdentity());
    _bootstrapAuth();
  }

  Future<void> _bootstrapAuth() async {
    await _loadCachedUser();
    await initData();
    _syncAuthRouteKey();
    _syncRoutesIfNeeded();
  }

  @override
  void onClose() {
    _userChangeWorker?.dispose();
    _routeKeyWorker?.dispose();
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
    final currentUser = auth.currentUser;

    if (currentUser == null) {
      if (userData.value != null) {
        userData.value = null;
        await _clearCache();
      }
      isLoading.value = false;
      return;
    }

    isLoading.value = true;

    // 1. Validasi server Firebase Auth
    try {
      await currentUser.reload();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'network-request-failed') {
        debugPrint("⚠️ Offline mode: Tidak ada internet untuk reload(). Lanjut pakai cache.");
      } else if (e.code == 'user-not-found' || e.code == 'user-disabled' || e.code == 'user-token-expired') {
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
    } catch (e) {
      debugPrint("⚠️ initData fetch error (mungkin offline): $e");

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

      if (kIsWeb) {
        if (user.schoolId != dbRefs.schoolId.value) {
          await auth.signOut();
          _showErrorNotification(context, 'Email does not exist in this school');
          isLoading.value = false;
          return;
        }
      } else {
        final bool userHasSchool = user.schoolId != null && user.schoolId!.trim().isNotEmpty;
        if (dbRefs.isPublicMode.value) {
          if (userHasSchool) {
            await auth.signOut();
            _showErrorNotification(context, 'This account belongs to a school. Please switch to your school workspace first.');
            isLoading.value = false;
            return;
          }
        } else {
          if (user.schoolId != dbRefs.schoolId.value) {
            await auth.signOut();
            _showErrorNotification(context, 'Email does not exist in this school');
            isLoading.value = false;
            return;
          }
        }
      }

      userData.value = user;
      await _cacheUser(user);

      // Set isLoading false sebelum sinkronisasi route dan navigasi
      // agar guardRoute langsung aktif dan tidak memicu rebuild ganda di blok finally
      isLoading.value = false;

      // Pastikan authRouteKey (id & role) langsung ter-update sebelum navigasi
      _syncAuthRouteKey();
      _syncRoutesIfNeeded();

      _subscribeToUserUpdates(user.id!);
      _subscribeToOfficerUpdates(user.id!);

      if (UniversalPlatform.isMobile) {
        await FcmService.saveUserFcmToken(user: userData.value!, updateData: true);
        FcmService.listenForTokenRefresh(user.id!);
        _subscribeUserToTopics(user);
      }

      navigationService.replaceTo(defaultRouteByRole);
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

  /// 🔹 Register Public User (Khusus Mobile / Non-Web Public Mode)
  Future<void> registerPublicUser({
    required BuildContext context,
    required String name,
    required String email,
    required String password,
  }) async {
    if (kIsWeb) return;
    isLoading.value = true;

    try {
      final String cleanName = name.trim();
      final String cleanEmail = email.trim().toLowerCase();

      final userCredential = await auth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );

      final firebaseUser = userCredential.user;
      if (firebaseUser == null) {
        throw "Failed to create account.";
      }

      await firebaseUser.updateDisplayName(cleanName);

      final List<String> searchTokens = _buildSearchIndex(cleanName);
      final Timestamp now = Timestamp.now();

      final newUser = UserModel(
        id: firebaseUser.uid,
        name: cleanName,
        email: cleanEmail,
        role: 'public',
        schoolId: null,
        status: UserStatus.active,
        online: true,
        createdAt: now,
        lastActivity: now,
        subscriptionTier: 'free',
        searchIndex: searchTokens,
      );

      await dbRefs.userRef.doc(firebaseUser.uid).set(newUser.toFirestore());

      if (!dbRefs.isPublicMode.value) {
        await dbRefs.setPublicMode();
      }

      userData.value = newUser;
      await _cacheUser(newUser);

      isLoading.value = false;

      _syncAuthRouteKey();
      _syncRoutesIfNeeded();

      _subscribeToUserUpdates(newUser.id!);
      _subscribeToOfficerUpdates(newUser.id!);

      if (UniversalPlatform.isMobile) {
        await FcmService.saveUserFcmToken(user: newUser, updateData: true);
        FcmService.listenForTokenRefresh(newUser.id!);
        _subscribeUserToTopics(newUser);
      }

      navigationService.replaceTo(defaultRouteByRole);
    } on FirebaseAuthException catch (e) {
      String errorMessage = "Registration failed.";
      switch (e.code) {
        case 'email-already-in-use':
          errorMessage = "An account already exists for that email.";
          break;
        case 'invalid-email':
          errorMessage = "The email address is invalid.";
          break;
        case 'weak-password':
          errorMessage = "Password is too weak. Please use at least 6 characters.";
          break;
        case 'network-request-failed':
          errorMessage = "No internet connection. Please try again.";
          break;
        default:
          errorMessage = e.message ?? "Registration error.";
      }
      _showErrorNotification(context, errorMessage);
    } catch (error, st) {
      debugPrint("❌ Register error: $error\n$st");
      _showErrorNotification(context, "Registration failed. Please try again.");
    } finally {
      isLoading.value = false;
    }
  }

  /// 🔹 Reset Password via Firebase Auth email
  Future<bool> resetPassword({
    required BuildContext context,
    required String email,
  }) async {
    final String cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) {
      _showErrorNotification(context, "Please enter your email address.");
      return false;
    }

    try {
      await auth.sendPasswordResetEmail(email: cleanEmail);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Password reset link has been sent to $cleanEmail"),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF10B981),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
      return true;
    } on FirebaseAuthException catch (e) {
      String errorMessage = "Failed to send password reset email.";
      switch (e.code) {
        case 'user-not-found':
          errorMessage = "No user found for that email.";
          break;
        case 'invalid-email':
          errorMessage = "The email address is invalid.";
          break;
        case 'too-many-requests':
          errorMessage = "Too many requests. Please try again later.";
          break;
        case 'network-request-failed':
          errorMessage = "No internet connection. Please try again.";
          break;
        default:
          errorMessage = e.message ?? errorMessage;
      }
      _showErrorNotification(context, errorMessage);
      return false;
    } catch (e) {
      debugPrint("❌ Reset password error: $e");
      _showErrorNotification(context, "Failed to send password reset email.");
      return false;
    }
  }

  List<String> _buildSearchIndex(String name) {
    final Set<String> index = {};
    final String lower = name.toLowerCase().trim();
    if (lower.isEmpty) return [];
    final List<String> parts = lower.split(RegExp(r'\s+'));
    for (final word in parts) {
      String acc = '';
      for (int i = 0; i < word.length; i++) {
        acc += word[i];
        index.add(acc);
      }
    }
    return index.toList();
  }

  bool _isGoogleSignInInitialized = false;

  Future<void> _ensureGoogleSignInInitialized() async {
    if (_isGoogleSignInInitialized) return;
    await GoogleSignIn.instance.initialize();
    _isGoogleSignInInitialized = true;
  }

  /// 🔹 Login / Auto-Register Public User dengan Google Sign-In (google_sign_in ^7.2.0)
  Future<void> loginWithGoogle({required BuildContext context}) async {
    if (kIsWeb) return;
    isLoading.value = true;

    try {
      await _ensureGoogleSignInInitialized();

      final GoogleSignInAccount googleUser = await GoogleSignIn.instance.authenticate();
      final String? idToken = googleUser.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw "Failed to retrieve Google ID token.";
      }

      final OAuthCredential credential = GoogleAuthProvider.credential(idToken: idToken);
      final UserCredential userCredential = await auth.signInWithCredential(credential);
      final User? firebaseUser = userCredential.user;
      if (firebaseUser == null) {
        throw "Google authentication failed.";
      }

      await _completePublicSocialLogin(
        context: context,
        firebaseUser: firebaseUser,
        fallbackName: googleUser.displayName,
        fallbackEmail: googleUser.email,
        fallbackPhotoUrl: googleUser.photoUrl,
        onRejectSchoolAccount: () async {
          try {
            await GoogleSignIn.instance.signOut();
          } catch (_) {}
        },
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        // User menutup popup Google Sign-In secara manual; tidak perlu tampilkan error
        debugPrint("ℹ️ Google Sign-In canceled by user.");
      } else {
        debugPrint("❌ GoogleSignInException: ${e.code} - ${e.description}");
        _showErrorNotification(context, e.description ?? "Google sign-in failed.");
      }
    } on FirebaseAuthException catch (e) {
      debugPrint("❌ FirebaseAuth Google Sign-In error: ${e.code} - ${e.message}");
      _showErrorNotification(context, e.message ?? "Google authentication error.");
    } catch (error, st) {
      debugPrint("❌ Google Sign-In error: $error\n$st");
      _showErrorNotification(context, "Google sign-in failed. Please try again.");
    } finally {
      isLoading.value = false;
    }
  }

  /// 🔹 Login / Auto-Register Public User dengan Sign in with Apple (via FirebaseAuth AppleAuthProvider)
  Future<void> loginWithApple({required BuildContext context}) async {
    if (kIsWeb) return;
    isLoading.value = true;

    try {
      final appleProvider = AppleAuthProvider()
        ..addScope('email')
        ..addScope('name');

      final UserCredential userCredential = await auth.signInWithProvider(appleProvider);
      final User? firebaseUser = userCredential.user;
      if (firebaseUser == null) {
        throw "Apple authentication failed.";
      }

      await _completePublicSocialLogin(
        context: context,
        firebaseUser: firebaseUser,
        fallbackName: firebaseUser.displayName,
        fallbackEmail: firebaseUser.email,
        fallbackPhotoUrl: firebaseUser.photoURL,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'canceled' || e.code == 'user-canceled' || e.code == 'web-context-canceled') {
        debugPrint("ℹ️ Apple Sign-In canceled by user.");
      } else {
        debugPrint("❌ FirebaseAuth Apple Sign-In error: ${e.code} - ${e.message}");
        _showErrorNotification(context, e.message ?? "Apple sign-in failed.");
      }
    } catch (error, st) {
      debugPrint("❌ Apple Sign-In error: $error\n$st");
      _showErrorNotification(context, "Apple sign-in failed. Please try again.");
    } finally {
      isLoading.value = false;
    }
  }

  /// 🔹 Shared post-auth handler untuk Google & Apple Sign-In di Public Mode
  Future<void> _completePublicSocialLogin({
    required BuildContext context,
    required User firebaseUser,
    String? fallbackName,
    String? fallbackEmail,
    String? fallbackPhotoUrl,
    Future<void> Function()? onRejectSchoolAccount,
  }) async {
    final doc = await dbRefs.userRef.doc(firebaseUser.uid).get();
    late final UserModel user;

    if (doc.exists) {
      final existingUser = UserModel.fromFirestore(doc);
      final bool userHasSchool = existingUser.schoolId != null && existingUser.schoolId!.trim().isNotEmpty;
      if (userHasSchool) {
        await auth.signOut();
        if (onRejectSchoolAccount != null) {
          await onRejectSchoolAccount();
        }
        _showErrorNotification(
          context,
          'This account belongs to a school. Please switch to your school workspace first.',
        );
        return;
      }
      user = existingUser;
    } else {
      final String cleanEmail = (firebaseUser.email ?? fallbackEmail ?? '').trim().toLowerCase();
      final String defaultName = cleanEmail.contains('@') ? cleanEmail.split('@').first : 'Public User';
      final String cleanName = (firebaseUser.displayName ?? fallbackName ?? defaultName).trim();
      final Timestamp now = Timestamp.now();

      user = UserModel(
        id: firebaseUser.uid,
        name: cleanName.isNotEmpty ? cleanName : defaultName,
        email: cleanEmail,
        image: firebaseUser.photoURL ?? fallbackPhotoUrl,
        role: 'public',
        schoolId: null,
        status: UserStatus.active,
        online: true,
        createdAt: now,
        lastActivity: now,
        subscriptionTier: 'free',
        searchIndex: _buildSearchIndex(cleanName),
      );

      await dbRefs.userRef.doc(firebaseUser.uid).set(user.toFirestore());
    }

    if (!dbRefs.isPublicMode.value) {
      await dbRefs.setPublicMode();
    }

    userData.value = user;
    await _cacheUser(user);

    isLoading.value = false;

    _syncAuthRouteKey();
    _syncRoutesIfNeeded();

    _subscribeToUserUpdates(user.id!);
    _subscribeToOfficerUpdates(user.id!);

    if (UniversalPlatform.isMobile) {
      await FcmService.saveUserFcmToken(user: user, updateData: true);
      FcmService.listenForTokenRefresh(user.id!);
      _subscribeUserToTopics(user);
    }

    navigationService.replaceTo(defaultRouteByRole);
  }

  /// 🔹 Logout
  Future<void> logOut() async {
    isLoading.value = true;
    try {
      if (userData.value != null && UniversalPlatform.isMobile) {
        _unsubscribeUserFromTopics(userData.value!);
      }

      await auth.signOut();
      if (!kIsWeb) {
        try {
          await _ensureGoogleSignInInitialized();
          await GoogleSignIn.instance.signOut();
        } catch (_) {}
      }

      _authSubscription?.cancel();
      _userSubscription?.cancel();
      _officerSubscription?.cancel();

      _clearUserData();
      await _clearCache();

      // Pindahkan ke halaman login terlebih dahulu sebelum merombak pohon route
      navigationService.replaceTo(AppUrl.login);

      _syncAuthRouteKey();
      _syncRoutesIfNeeded();

      if (UniversalPlatform.isMobile) {
        await FcmService.deleteUserFcmToken();
        await LocalNotificationService.cancelAllNotifications();
      }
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
    if (!dbRefs.hasSchool || isPublic) {
      officerData.value = null;
      return;
    }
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

    // Bersihkan controller sesi backend beserta fenix builder-nya saat logout
    if (Get.isRegistered<ClassroomController>()) {
      Get.delete<ClassroomController>(force: true);
    }
    if (Get.isRegistered<ForumController>()) {
      Get.delete<ForumController>(force: true);
    }
    if (Get.isRegistered<LearningCenterController>()) {
      Get.delete<LearningCenterController>(force: true);
    }
    if (Get.isRegistered<NotificationController>()) {
      Get.delete<NotificationController>(force: true);
    }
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
