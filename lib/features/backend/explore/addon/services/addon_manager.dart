// ============================================================================
// ADDON MANAGER — pasang, perbarui, hapus, buka paket materi addon
// ----------------------------------------------------------------------------
// • Akses: sama dengan aturan e-book Premium → hanya user dengan langganan
//   aktif (`isPremiumActive`); addon gratis terbuka untuk user login.
// • Unduh dari Firebase Storage (Storage Rules ikut memeriksa langganan).
// • Verifikasi SHA-256 + validasi JSON sebelum disimpan.
// • Disimpan offline per perangkat; daftar terpasang di SharedPreferences.
// • Relasi `user_addons/{uid}_{addonId}` dicatat (pola sama dengan ebook_readers).
// ============================================================================

import 'dart:async';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';
import 'package:skulhub/models/marketplace/addon/addon_pack.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import '../engines/engine_registry.dart';
import 'addon_assets.dart';
import 'addon_storage.dart';
import 'package:skulhub/features/backend/explore/addon/services/net_bytes.dart';

/// Status hak akses sebuah addon untuk user saat ini.
enum AddonAccess {
  granted, // boleh pasang & buka
  needLogin,
  needSubscription, // addon premium, user belum berlangganan
  needAppUpdate, // engine di aplikasi lebih lama dari yang dibutuhkan paket
  unavailable, // engine belum ada / paket belum diunggah
}

class InstalledAddon {
  final String id;
  final String version;
  final int size;
  final int installedAtMs;
  final String? checksum;
  final String? title;
  final String? engine;
  const InstalledAddon({required this.id, required this.version, required this.size, required this.installedAtMs, this.checksum, this.title, this.engine});

  Map<String, dynamic> toJson() => {'id': id, 'version': version, 'size': size, 'installed_at': installedAtMs, 'checksum': checksum, 'title': title, 'engine': engine};
  factory InstalledAddon.fromJson(Map<String, dynamic> j) => InstalledAddon(
        id: '${j['id']}',
        version: '${j['version'] ?? '0.0.0'}',
        size: (j['size'] as num?)?.toInt() ?? 0,
        installedAtMs: (j['installed_at'] as num?)?.toInt() ?? 0,
        checksum: j['checksum'] as String?,
        title: j['title'] as String?,
        engine: j['engine'] as String?,
      );
}

/// Ringkasan progres satu addon untuk rak "Lanjutkan belajar" (disimpan lokal).
class AddonProgress {
  final int pct; // 0–100
  final String label; // mis. "Bab 3" · "Selesai"
  final String next, nextTitle; // materi berikutnya (id & judul)
  final int at;
  const AddonProgress({required this.pct, this.label = '', this.next = '', this.nextTitle = '', this.at = 0});
  Map<String, dynamic> toJson() => {'pct': pct, 'label': label, 'next': next, 'nextTitle': nextTitle, 'at': at};
  factory AddonProgress.fromJson(Map<String, dynamic> j) => AddonProgress(
        pct: (j['pct'] as num?)?.toInt() ?? 0,
        label: '${j['label'] ?? ''}',
        next: '${j['next'] ?? ''}',
        nextTitle: '${j['nextTitle'] ?? ''}',
        at: (j['at'] as num?)?.toInt() ?? 0,
      );
}

class AddonException implements Exception {
  final String message;
  final AddonAccess? access;
  AddonException(this.message, {this.access});
  @override
  String toString() => message;
}

class AddonManager extends GetxService {
  static AddonManager get to => Get.isRegistered<AddonManager>() ? Get.find<AddonManager>() : Get.put(AddonManager(), permanent: true);

  static const String _prefsKey = 'skulhub_installed_addons_v1';
  static const String _legacyPremiumSeenKey = 'skulhub_addon_premium_verified_at';
  static const String _premiumUntilKey = 'skulhub_addon_premium_offline_until_v2';
  static const Duration offlineGrace = Duration(days: 7);
  static const int maxPackageBytes = 250 * 1024 * 1024;

  final AddonStorage _storage = AddonStorage.create();
  final RxMap<String, InstalledAddon> installed = <String, InstalledAddon>{}.obs;

  /// Progres per addon (Paket Materi) — diisi engine saat siswa belajar.
  final RxMap<String, AddonProgress> learnProgress = <String, AddonProgress>{}.obs;
  static const String _progressKey = 'skulhub_addon_progress_v1';

  Future<void> saveProgress(String id, AddonProgress p) async {
    final AddonProgress? old = learnProgress[id];
    if (old != null && old.pct == p.pct && old.next == p.next && old.label == p.label) return;
    learnProgress[id] = p;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_progressKey, jsonEncode({for (final MapEntry<String, AddonProgress> e in learnProgress.entries) e.key: e.value.toJson()}));
    } catch (_) {}
  }

  /// Progres unduh per addon: 0..1, -1 = berjalan tanpa info persen, tidak ada = diam.
  final RxMap<String, double> progress = <String, double>{}.obs;
  final RxBool ready = false.obs;

  /// Sakelar "Gratiskan semua addon" dari teraschool (setting/addon_settings.force_free_all).
  final RxBool forceFreeAll = false.obs;
  StreamSubscription<DocumentSnapshot>? _settingSub;
  StreamSubscription? _userSub;
  bool _hadUser = false;
  int _lastRememberedUntil = -1;

  final Map<String, AddonPack> _packCache = <String, AddonPack>{};
  final List<String> _cacheOrder = <String>[];

  FirestoreReferences get _db => Get.find<FirestoreReferences>();
  UserController get _users => Get.find<UserController>();
  String? get userId => _users.userData.value?.id;

  @override
  void onInit() {
    super.onInit();
    _loadRegistry();
    try {
      _syncUserPremium();
      _userSub = _users.userData.listen((_) => _syncUserPremium());
    } catch (_) {}
    try {
      _settingSub = _db.addonSettingRef.snapshots().listen(
        (d) => forceFreeAll.value = ((d.data() as Map<String, dynamic>?)?['force_free_all'] as bool?) ?? false,
        onError: (_) {},
      );
    } catch (_) {}
  }

  @override
  void onClose() {
    _settingSub?.cancel();
    _userSub?.cancel();
    super.onClose();
  }

  void _syncUserPremium() {
    final user = _users.userData.value;
    if (user == null) {
      if (_hadUser) {
        _hadUser = false;
        _clearPremiumOffline();
      }
      return;
    }
    _hadUser = true;
    if (user.isPremiumActive) {
      _rememberPremium(user.subscriptionEndDate?.millisecondsSinceEpoch);
    } else {
      _clearPremiumOffline();
    }
  }

  // --------------------------------------------------------------- akses
  /// Sama dengan `isCurrentUserPremium` di PublicEbookDetailController:
  /// wajib memeriksa masa aktif (`subscriptionEndDate`) lewat `isPremiumActive`.
  bool get isCurrentUserPremium {
    final user = _users.userData.value;
    if (user == null) return false;
    _hadUser = true;
    final bool p = user.isPremiumActive;
    if (p) {
      _rememberPremium(user.subscriptionEndDate?.millisecondsSinceEpoch);
    } else {
      _clearPremiumOffline();
    }
    return p;
  }

  AddonAccess accessFor(AddonModel a) {
    final AddonEngineInfoLike e = _engine(a.engine);
    if (!e.exists || !e.available) return AddonAccess.unavailable;
    if (a.engineMinVersion > e.version) return AddonAccess.needAppUpdate;
    if (_users.userData.value == null) return AddonAccess.needLogin;
    if (isFreeForEveryone(a)) return AddonAccess.granted;
    return isCurrentUserPremium ? AddonAccess.granted : AddonAccess.needSubscription;
  }

  /// Gratis untuk semua user login (akses "free", "free_until" yang masih berlaku, atau sakelar global).
  bool isFreeForEveryone(AddonModel a) => forceFreeAll.value || a.isFreeNow;

  /// Siap dibuka tanpa unduhan? (lab bawaan selalu siap; materi tambahannya opsional)
  bool isReady(AddonModel a) => a.isBuiltin || isInstalled(a.id);

  /// Paket untuk membuka addon: yang terpasang, atau paket kosong untuk lab bawaan.
  Future<AddonPack> loadForOpen(AddonModel a) async {
    final String id = a.id ?? '';
    if (isInstalled(id)) return load(id);
    if (a.isBuiltin) return AddonPack(manifest: {'id': id, 'engine': a.engine, 'version': a.version, 'title': a.title, 'content_source': 'builtin'}, modules: const []);
    throw AddonException('Materi addon belum dipasang di perangkat ini.');
  }

  /// Boleh membuka paket yang SUDAH terpasang? (dengan masa tenggang offline)
  Future<bool> canOpenInstalled(AddonModel a) async {
    final AddonAccess acc = accessFor(a);
    if (acc == AddonAccess.granted) return true;
    if (acc == AddonAccess.needLogin) {
      // data user belum termuat (offline) → pakai batas masa aktif premium terakhir
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final int until = prefs.getInt(_premiumUntilKey) ?? 0;
      return DateTime.now().millisecondsSinceEpoch < until;
    }
    return false;
  }

  Future<void> _rememberPremium(int? subEndMs) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    final int graceUntil = now + offlineGrace.inMilliseconds;
    final int validUntil = (subEndMs != null && subEndMs < graceUntil) ? subEndMs : graceUntil;
    if (validUntil <= now) {
      await _clearPremiumOffline();
      return;
    }
    if (_lastRememberedUntil > 0 && (validUntil - _lastRememberedUntil).abs() < 60000) return;
    _lastRememberedUntil = validUntil;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_premiumUntilKey, validUntil);
      if (prefs.containsKey(_legacyPremiumSeenKey)) {
        await prefs.remove(_legacyPremiumSeenKey);
      }
    } catch (_) {}
  }

  Future<void> _clearPremiumOffline() async {
    if (_lastRememberedUntil == 0) return;
    _lastRememberedUntil = 0;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_premiumUntilKey);
      await prefs.remove(_legacyPremiumSeenKey);
    } catch (_) {}
  }

  static String accessMessage(AddonAccess a) => const {
        AddonAccess.granted: 'Siap dipakai',
        AddonAccess.needLogin: 'Silakan login terlebih dahulu untuk memakai addon ini.',
        AddonAccess.needSubscription: 'Addon ini khusus untuk member Premium. Aktifkan langganan untuk memasang dan memakainya.',
        AddonAccess.needAppUpdate: 'Addon ini membutuhkan versi aplikasi yang lebih baru. Silakan perbarui aplikasi.',
        AddonAccess.unavailable: 'Addon ini belum tersedia di versi aplikasi Anda.',
      }[a]!;

  // --------------------------------------------------------------- status
  bool isInstalled(String? id) => id != null && installed.containsKey(id);
  bool isBusy(String? id) => id != null && progress.containsKey(id);
  bool hasUpdate(AddonModel a) {
    final InstalledAddon? i = installed[a.id];
    return i != null && AddonModel.compareVersion(a.version, i.version) > 0;
  }

  int get totalSize => installed.values.fold(0, (s, e) => s + e.size);

  // --------------------------------------------------------------- pasang
  /// Unduh & pasang (atau perbarui) addon. Melempar [AddonException] bila gagal.
  Future<void> install(AddonModel a) async {
    final String id = a.id ?? '';
    if (id.isEmpty) throw AddonException('Data addon tidak lengkap.');
    if (isBusy(id)) return;
    final AddonAccess acc = accessFor(a);
    if (acc != AddonAccess.granted) throw AddonException(accessMessage(acc), access: acc);
    if ((a.packagePath ?? '').isEmpty) throw AddonException('Materi addon ini belum diunggah oleh admin.', access: AddonAccess.unavailable);

    progress[id] = 0.01;
    try {
      final Reference ref = FirebaseStorage.instance.ref(a.packagePath!);
      final Uint8List bytes = await _storage.download(
        ref,
        maxSize: maxPackageBytes,
        onProgress: (p) => progress[id] = p < 0 ? 0.02 : (0.01 + p.clamp(0.0, 1.0) * 0.87).clamp(0.01, 0.88),
      );

      // 1. integritas
      if ((a.checksum ?? '').isNotEmpty) {
        final String sum = sha256.convert(bytes).toString();
        if (sum.toLowerCase() != a.checksum!.toLowerCase()) throw AddonException('File materi rusak saat diunduh (checksum tidak cocok). Coba lagi.');
      }
      // 2. format & isi
      progress[id] = 0.90;
      final AddonPack pack = await compute(_parseIsolate, bytes);
      final List<AddonIssue> issues = AddonPackValidator.validate(pack);
      if (AddonPackValidator.hasErrors(issues)) {
        debugPrint('Addon $id tidak valid:\n${issues.join('\n')}');
        final List<AddonIssue> errs = issues.where((e) => e.error).toList();
        final String first = errs.take(2).map((e) => '• ${e.path}: ${e.message}').join('\n');
        throw AddonException('Materi addon tidak valid (${errs.length} kesalahan). Hubungi admin.\n\n$first');
      }
      progress[id] = 0.93;
      // 3. aset (gambar, model 3D, peta) ikut diunduh agar bisa dipakai offline.
      //    Aset "lazy" dilewati — diunduh per level saat game dibuka (AddonAssets).
      Uint8List stored = bytes;
      if (pack.assetUrls.keys.any((k) => !pack.isLazy(k)) && !AddonPack.isZip(bytes)) {
        stored = await _bundleAssets(id, pack);
      }
      // 4. simpan
      progress[id] = 0.97;
      await _storage.write(id, stored);
      progress[id] = 1.0;
      final bool firstInstall = !installed.containsKey(id);
      installed[id] = InstalledAddon(id: id, version: a.version ?? pack.version, size: stored.length, installedAtMs: DateTime.now().millisecondsSinceEpoch, checksum: a.checksum, title: a.title, engine: a.engine);
      _packCache.remove(id);
      _cacheOrder.remove(id);
      await _saveRegistry();
      unawaited(_recordInstall(a, firstInstall));
    } on AddonException {
      rethrow;
    } on FirebaseException catch (e) {
      throw AddonException(e.code == 'unauthorized' || e.code == 'permission-denied' ? 'Akses ditolak server. Pastikan langganan Premium Anda aktif.' : 'Gagal mengunduh materi (${e.code}).');
    } catch (e) {
      throw AddonException('Gagal memasang addon: $e');
    } finally {
      progress.remove(id);
    }
  }

  static AddonPack _parseIsolate(Uint8List b) => AddonPack.parse(b);

  /// Unduh semua aset paket lalu simpan bersama materi sebagai satu zip
  /// (manifest.json berisi modul + folder assets/). Progres 0..1 dibagi rata.
  Future<Uint8List> _bundleAssets(String id, AddonPack pack) async {
    final Archive arc = Archive();
    final List<int> mj = utf8.encode(jsonEncode(pack.bundleManifest()));
    arc.addFile(ArchiveFile('manifest.json', mj.length, mj));
    final List<MapEntry<String, String>> list = pack.assetUrls.entries.where((e) => !pack.isLazy(e.key)).toList();
    for (int i = 0; i < list.length; i++) {
      void subProg(double sp) {
        final double frac = ((i + sp.clamp(0.0, 1.0)) / list.length).clamp(0.0, 1.0);
        progress[id] = (0.20 + frac * 0.75).clamp(0.20, 0.95);
      }

      subProg(0.0);
      Uint8List? b;
      try {
        b = await _storage.download(FirebaseStorage.instance.refFromURL(list[i].value), maxSize: maxPackageBytes, onProgress: subProg);
      } catch (_) {
        try {
          b = await netBytes(list[i].value, maxSize: maxPackageBytes, onProgress: subProg);
        } catch (e) {
          debugPrint('aset ${list[i].key} gagal diunduh: $e'); // tetap bisa dimuat online nanti
        }
      }
      if (b != null) arc.addFile(ArchiveFile(list[i].key, b.length, b));
    }
    final List<int>? z = ZipEncoder().encode(arc);
    return Uint8List.fromList(z ?? const <int>[]);
  }

  Future<void> uninstall(String id) async {
    await _storage.delete(id);
    unawaited(AddonAssets.instance.clear(id));
    installed.remove(id);
    if (learnProgress.remove(id) != null) {
      try {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(_progressKey, jsonEncode({for (final MapEntry<String, AddonProgress> e in learnProgress.entries) e.key: e.value.toJson()}));
      } catch (_) {}
    }
    _packCache.remove(id);
    _cacheOrder.remove(id);
    await _saveRegistry();
    final String? uid = userId;
    if (uid != null) {
      unawaited(_db.userAddonRef.doc('${uid}_$id').set({'installed_version': null, 'updated_at': FieldValue.serverTimestamp()}, SetOptions(merge: true)).catchError((_) {}));
    }
  }

  /// Hapus dari perangkat addon yang sudah DIHAPUS superadmin (dokumennya tidak ada lagi).
  /// Hanya dicek ke server (bukan cache) — saat offline tidak ada yang dihapus.
  /// Mengembalikan judul addon yang dihapus.
  Future<List<String>> pruneDeleted() async {
    final List<String> removed = <String>[];
    for (final InstalledAddon i in installed.values.toList()) {
      try {
        final DocumentSnapshot d = await _db.addonRef.doc(i.id).get(const GetOptions(source: Source.server));
        if (!d.exists) {
          await uninstall(i.id);
          removed.add(i.title ?? i.id);
        }
      } catch (_) {
        return removed; // offline / gagal → coba lagi lain waktu
      }
    }
    return removed;
  }

  // --------------------------------------------------------------- buka
  /// Baca paket yang sudah terpasang (dengan cache memori 3 paket terakhir).
  Future<AddonPack> load(String id) async {
    final AddonPack? hit = _packCache[id];
    if (hit != null) return hit;
    final Uint8List? b = await _storage.read(id);
    if (b == null) {
      installed.remove(id);
      await _saveRegistry();
      throw AddonException('Materi addon tidak ditemukan di perangkat ini. Silakan pasang ulang.');
    }
    final AddonPack pack = await compute(_parseIsolate, b);
    _cachePut(id, pack);
    return pack;
  }

  void _cachePut(String id, AddonPack p) {
    _packCache[id] = p;
    _cacheOrder
      ..remove(id)
      ..add(id);
    while (_cacheOrder.length > 3) {
      _packCache.remove(_cacheOrder.removeAt(0));
    }
  }

  Future<void> markOpened(String id) async {
    final String? uid = userId;
    if (uid == null) return;
    try {
      await _db.userAddonRef.doc('${uid}_$id').set({'last_opened_at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    } catch (_) {}
  }

  // --------------------------------------------------------------- skor (offline + cloud)
  static String _scoreKey(String addonId) => 'skulhub_addon_scores_$addonId';

  Map<String, dynamic> _mergeScores(Map<String, dynamic> a, Map<String, dynamic> b) {
    final Map<String, dynamic> out = Map<String, dynamic>.from(a);
    b.forEach((k, v) {
      final int nb = ((v as Map?)?['best'] as num?)?.toInt() ?? -1;
      final int na = ((out[k] as Map?)?['best'] as num?)?.toInt() ?? -1;
      if (nb >= na) out[k] = v;
    });
    return out;
  }

  /// Skor user untuk satu addon: cache lokal digabung dengan Firestore (ambil nilai terbaik).
  Future<Map<String, dynamic>> loadScores(String addonId) async {
    Map<String, dynamic> local = <String, dynamic>{};
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_scoreKey(addonId));
      if (raw != null) local = (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {}
    final String? uid = userId;
    if (uid == null) return local;
    try {
      final DocumentSnapshot snap = await _db.userAddonRef.doc('${uid}_$addonId').get().timeout(const Duration(seconds: 6));
      final Map<String, dynamic> remote = ((snap.data() as Map<String, dynamic>?)?['scores'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
      return _mergeScores(local, remote);
    } catch (_) {
      return local; // offline
    }
  }

  Future<void> _cacheScore(String addonId, String key, int score, int total) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_scoreKey(addonId));
      final Map<String, dynamic> m = raw == null ? <String, dynamic>{} : (jsonDecode(raw) as Map).cast<String, dynamic>();
      final Map<String, dynamic> prev = Map<String, dynamic>.from(m[key] as Map? ?? const {});
      final int best = (prev['best'] as num?)?.toInt() ?? -1;
      m[key] = {'best': score > best ? score : best, 'total': total, 'last': score, 'played': ((prev['played'] as num?)?.toInt() ?? 0) + 1};
      await prefs.setString(_scoreKey(addonId), jsonEncode(m));
    } catch (_) {}
  }

  /// Simpan skor terbaik sebuah modul + progres (persentase modul yang pernah dikerjakan).
  Future<void> saveScore(AddonModel a, String moduleId, int score, int total) async {
    if (a.id != null) await _cacheScore(a.id!, moduleId, score, total);
    final String? uid = userId;
    if (uid == null || a.id == null) return;
    final DocumentReference ref = _db.userAddonRef.doc('${uid}_${a.id}');
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final DocumentSnapshot snap = await tx.get(ref);
        final Map<String, dynamic> scores = Map<String, dynamic>.from((snap.data() as Map<String, dynamic>?)?['scores'] as Map? ?? const {});
        final Map<String, dynamic> prev = Map<String, dynamic>.from(scores[moduleId] as Map? ?? const {});
        final int best = (prev['best'] as num?)?.toInt() ?? -1;
        scores[moduleId] = {'best': score > best ? score : best, 'total': total, 'last': score, 'played': ((prev['played'] as num?)?.toInt() ?? 0) + 1};
        // progres = modul berbeda yang pernah dikerjakan / jumlah modul (kunci skor: "modul:aktivitas")
        final int touched = scores.keys.map((k) => k.split(':').first).toSet().length;
        final int modules = a.contentCount > 0 ? a.contentCount : touched;
        tx.set(ref, {'scores': scores, 'progress_percentage': (touched / modules * 100).clamp(0, 100).toDouble(), 'updated_at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      });
    } catch (e) {
      debugPrint('saveScore addon: $e');
    }
  }

  // --------------------------------------------------------------- firestore
  Future<void> _recordInstall(AddonModel a, bool first) async {
    final user = _users.userData.value;
    if (user?.id == null) return;
    final String docId = '${user!.id}_${a.id}';
    try {
      await _db.userAddonRef.doc(docId).set({
        'id': docId,
        'addon_id': a.id,
        'user_id': user.id,
        'user_name': user.name,
        'access_type': isFreeForEveryone(a) ? 'free' : 'premium',
        'installed_version': a.version,
        if (first) 'installed_at': FieldValue.serverTimestamp(),
        'last_opened_at': FieldValue.serverTimestamp(),
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      }, SetOptions(merge: true));
      if (first) await _db.addonRef.doc(a.id).update({'total_installs': FieldValue.increment(1)});
    } catch (e) {
      debugPrint('recordInstall addon: $e');
    }
  }

  // --------------------------------------------------------------- registry lokal
  Future<void> _loadRegistry() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_prefsKey);
      if (raw != null) {
        final Map<String, dynamic> m = (jsonDecode(raw) as Map).cast<String, dynamic>();
        installed.assignAll({for (final MapEntry<String, dynamic> e in m.entries) e.key: InstalledAddon.fromJson((e.value as Map).cast<String, dynamic>())});
      }
      final String? pr = prefs.getString(_progressKey);
      if (pr != null) {
        final Map<String, dynamic> m = (jsonDecode(pr) as Map).cast<String, dynamic>();
        learnProgress.assignAll({for (final MapEntry<String, dynamic> e in m.entries) e.key: AddonProgress.fromJson((e.value as Map).cast<String, dynamic>())});
      }
    } catch (e) {
      debugPrint('Addon registry: $e');
    } finally {
      ready.value = true;
    }
  }

  Future<void> _saveRegistry() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode({for (final MapEntry<String, InstalledAddon> e in installed.entries) e.key: e.value.toJson()}));
  }

  AddonEngineInfoLike _engine(String? id) {
    final e = AddonEngineRegistry.of(id);
    return AddonEngineInfoLike(e != null, e?.available ?? false, e?.version ?? 0);
  }
}

/// Ringkasan info engine (agar manager tidak bergantung pada widget engine).
class AddonEngineInfoLike {
  final bool exists, available;
  final int version;
  const AddonEngineInfoLike(this.exists, this.available, this.version);
}
