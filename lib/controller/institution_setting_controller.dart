import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import '../../reference/firebase_reference.dart';

class InstitutionSettingController extends GetxController {
  final schoolSetting = Rxn<InstitutionSettingModel>();
  final homePageSettings = Rxn<Map<String, dynamic>>();
  final featurePageSettings = Rxn<Map<String, dynamic>>();
  final aboutPageSettings = Rxn<Map<String, dynamic>>();
  final contactPageSettings = Rxn<Map<String, dynamic>>();

  final FirestoreReferences _dbRefs = Get.find<FirestoreReferences>();

  StreamSubscription<String?>? _schoolIdSubscription;
  StreamSubscription<DocumentSnapshot>? _schoolSettingsSubscription;
  StreamSubscription<DocumentSnapshot>? _homePageSettingsSubscription;
  StreamSubscription<DocumentSnapshot>? _featurePageSettingsSubscription;
  StreamSubscription<DocumentSnapshot>? _aboutPageSettingsSubscription;
  StreamSubscription<DocumentSnapshot>? _contactPageSettingsSubscription;

  static const _schoolCacheKey = 'cached_school_settings';

  @override
  void onInit() {
    super.onInit();
    _loadCachedSettings().then((hasCache) {
      // kalau tidak ada cache, langsung fetch dari Firestore
      //if (!hasCache) {
      initData();
      //}
    });
  }

  @override
  void onClose() {
    _schoolIdSubscription?.cancel();
    _schoolSettingsSubscription?.cancel();
    _homePageSettingsSubscription?.cancel();
    _featurePageSettingsSubscription?.cancel();
    _aboutPageSettingsSubscription?.cancel();
    _contactPageSettingsSubscription?.cancel();
    super.onClose();
  }

  /// 🔹 Load cached school settings (offline first)
  Future<bool> _loadCachedSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(_schoolCacheKey);
    if (cached != null) {
      try {
        final data = jsonDecode(cached) as Map<String, dynamic>;
        schoolSetting.value = InstitutionSettingModel(
          id: data['id'],
          name: data['name'],
          logo: data['logo'],
          textLogo: data['text_logo'],
          backgroundImage: data['background_image'],
          email: data['email'],
          phone: data['phone'],
          address: data['address'],
          type: data['type'],
          supportsDualPaths: data['supports_dual_paths'],
          description: data['description'],
          runningYear: data['running_year'],
        );
        debugPrint("✅ Loaded school settings from cache: ${schoolSetting.value?.id}");
        return true; // ada cache
      } catch (e) {
        debugPrint("❌ Failed to parse cached school settings: $e");
      }
    }
    return false; // cache kosong
  }

  /// 🔹 Save school settings to cache (exclude sensitive fields)
  Future<void> _cacheSettings(InstitutionSettingModel setting) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonMap = setting.toFirestore();

    jsonMap.remove('gpt_api_key');
    jsonMap.remove('pexel_api_key');
    jsonMap.remove('agency_id');

    // ✅ FIX: Konversi Timestamp dan FieldValue menjadi format yang bisa di-encode oleh jsonEncode
    final encodableMap = jsonMap.map((key, value) {
      if (value is Timestamp) {
        // Ubah Timestamp menjadi integer (milliseconds)
        return MapEntry(key, value.millisecondsSinceEpoch);
      } else if (value is FieldValue) {
        // Jika ada FieldValue.serverTimestamp(), fallback ke waktu lokal saat ini
        return MapEntry(key, DateTime.now().millisecondsSinceEpoch);
      }
      return MapEntry(key, value);
    });

    // Gunakan encodableMap untuk disimpan ke cache
    await prefs.setString(_schoolCacheKey, jsonEncode(encodableMap));
  }

  /// 🔹 Clear cache
  Future<void> _clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_schoolCacheKey);
  }

  Future<void> initData() async {
    if (_dbRefs.schoolId.value != null) {
      getDataAndListen();
    }

    _schoolIdSubscription = _dbRefs.schoolId.listen((schoolId) {
      if (schoolId != null) {
        getDataAndListen();
      } else {
        _cancelAllSubscriptions();
        clearSettings();
        _clearCache();
      }
    });
  }

  void _cancelAllSubscriptions() {
    _schoolSettingsSubscription?.cancel();
    _homePageSettingsSubscription?.cancel();
    _featurePageSettingsSubscription?.cancel();
    _aboutPageSettingsSubscription?.cancel();
    _contactPageSettingsSubscription?.cancel();
  }

  Future<void> getDataAndListen() async {
    try {
      if (_dbRefs.schoolId.value == null) {
        debugPrint('No schoolId available');
        return;
      }

      await _dbRefs.waitForInitialization();

      // Fetch main school settings
      DocumentSnapshot schoolSnapshot = await _dbRefs.schoolsRef.doc(_dbRefs.schoolId.value).get();

      debugPrint('is school exist ${schoolSnapshot.exists}');

      if (schoolSnapshot.exists) {
        final setting = InstitutionSettingModel.fromFirestore(schoolSnapshot);
        schoolSetting.value = setting;
        await _cacheSettings(setting); // cache non-sensitive
      } else {
        schoolSetting.value = null;
        await _clearCache();
      }

      _schoolSettingsSubscription?.cancel();
      _schoolSettingsSubscription = _dbRefs.schoolsRef.doc(_dbRefs.schoolId.value).snapshots().listen(
        (snapshot) async {
          if (snapshot.exists) {
            final setting = InstitutionSettingModel.fromFirestore(snapshot);
            schoolSetting.value = setting;
            await _cacheSettings(setting);
          } else {
            schoolSetting.value = null;
            await _clearCache();
          }
        },
        onError: (e) => debugPrint('Error listening to school settings: $e'),
      );

      /// 🔹 Frontend pages
      await _loadFrontendPage('home_page', homePageSettings, (sub) => _homePageSettingsSubscription = sub);
      await _loadFrontendPage('feature_page', featurePageSettings, (sub) => _featurePageSettingsSubscription = sub);
      await _loadFrontendPage('about_page', aboutPageSettings, (sub) => _aboutPageSettingsSubscription = sub);
      await _loadFrontendPage('contact_page', contactPageSettings, (sub) => _contactPageSettingsSubscription = sub);
    } catch (e) {
      debugPrint('Error in getDataAndListen: $e');
    }
  }

  Future<void> _loadFrontendPage(
    String docId,
    Rxn<Map<String, dynamic>> target,
    Function(StreamSubscription<DocumentSnapshot> sub) assignSub,
  ) async {
    try {
      final snapshot = await _dbRefs.frontendSettingsRef.doc(docId).get();
      target.value = snapshot.exists ? snapshot.data() as Map<String, dynamic> : null;

      final sub = _dbRefs.frontendSettingsRef.doc(docId).snapshots().listen(
        (snap) {
          target.value = snap.exists ? snap.data() as Map<String, dynamic> : null;
        },
        onError: (e) => debugPrint('Error listening to $docId: $e'),
      );
      assignSub(sub);
    } catch (e) {
      debugPrint("Error loading $docId: $e");
    }
  }

  Future<void> updateSettings(InstitutionSettingModel updatedSettings) async {
    try {
      if (_dbRefs.schoolId.value == null) return;
      final docRef = _dbRefs.schoolsRef.doc(_dbRefs.schoolId.value);
      await docRef.set(updatedSettings.toFirestore(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error updating school settings: $e');
    }
  }

  void clearSettings() {
    schoolSetting.value = null;
    homePageSettings.value = null;
    featurePageSettings.value = null;
    aboutPageSettings.value = null;
    contactPageSettings.value = null;
  }
}
