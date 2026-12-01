import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/subscriptions/views/user_subscription_screen.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import '../services/addon_manager.dart';
import '../views/addon_host_screen.dart';
import '../widgets/addon_notify.dart';
import '../widgets/addon_ui.dart';

/// Pola sama dengan PublicEbookDetailController: dengarkan dokumen addon &
/// relasi user secara real-time, hitung hak akses (khusus user Premium).
class AddonDetailController extends GetxController {
  final String addonId;
  AddonDetailController({required this.addonId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  final AddonManager manager = AddonManager.to;

  String? get userId => userController.userData.value?.id;
  String get relationDocId => '${userId}_$addonId';

  final addon = Rxn<AddonModel>();
  final relation = Rxn<UserAddonModel>();
  final isLoading = true.obs;
  final access = AddonAccess.unavailable.obs;

  StreamSubscription? _addonSub, _relSub, _userSub;

  bool get isCurrentUserPremium => manager.isCurrentUserPremium;
  bool get isInstalled => manager.isInstalled(addonId);
  bool get hasUpdate => addon.value != null && manager.hasUpdate(addon.value!);

  @override
  void onInit() {
    super.onInit();
    _listenAddon();
    _listenRelation();
    // akses dihitung ulang saat status langganan user berubah
    _userSub = userController.userData.listen((_) => _recalc());
  }

  @override
  void onClose() {
    _addonSub?.cancel();
    _relSub?.cancel();
    _userSub?.cancel();
    super.onClose();
  }

  void _recalc() {
    final AddonModel? a = addon.value;
    access.value = a == null ? AddonAccess.unavailable : manager.accessFor(a);
  }

  void _listenAddon() {
    _addonSub = dbRefs.addonRef
        .doc(addonId)
        .snapshots()
        .listen(
          (doc) {
            if (doc.exists) addon.value = AddonModel.fromFirestore(doc);
            _recalc();
            isLoading.value = false;
          },
          onError: (e) {
            debugPrint('Addon detail: $e');
            isLoading.value = false;
          },
        );
  }

  void _listenRelation() {
    if (userId == null) return;
    _relSub = dbRefs.userAddonRef
        .doc(relationDocId)
        .snapshots()
        .listen(
          (doc) => relation.value = doc.exists ? UserAddonModel.fromFirestore(doc) : null,
          onError: (e) => debugPrint('Addon relation: $e'),
        );
  }

  // --------------------------------------------------------------- aksi
  /// Tombol utama: Pasang / Perbarui / Buka, atau tawarkan langganan.
  /// Satu tombol "Mulai/Buka": semua urusan unduh & pembaruan berjalan diam-diam,
  /// lalu addon langsung terbuka. Siswa tidak perlu tahu cara kerja di belakangnya.
  Future<void> primaryAction(BuildContext context) async {
    final AddonModel? a = addon.value;
    if (a == null || manager.progress[addonId] != null) return;
    final AddonAccess acc = manager.accessFor(a);
    final bool installed = manager.isInstalled(addonId);

    // lab bawaan: langsung buka; materi tambahan disiapkan diam-diam di belakang
    if (a.isBuiltin) {
      if (acc == AddonAccess.granted || await manager.canOpenInstalled(a)) {
        open();
        if (acc == AddonAccess.granted && a.hasPackage && (!installed || manager.hasUpdate(a))) {
          unawaited(manager.install(a).catchError((Object _) {}));
        }
      } else if (context.mounted) {
        _explainLocked(context, acc);
      }
      return;
    }

    if (acc != AddonAccess.granted) {
      // akses habis tapi versi di perangkat masih boleh dibuka? buka saja
      if (installed && await manager.canOpenInstalled(a)) {
        open();
      } else if (context.mounted) {
        _explainLocked(context, acc);
      }
      return;
    }

    if (!installed || manager.hasUpdate(a)) {
      final bool ok = await install(context, quiet: installed);
      // gagal memperbarui (mis. offline) → tetap buka versi yang ada
      if (!ok && !installed) return;
    }
    open();
  }

  /// Menyiapkan materi. [quiet] = tidak menampilkan galat (dipakai saat pembaruan
  /// di belakang layar; versi lama tetap dibuka).
  Future<bool> install(BuildContext context, {bool quiet = false}) async {
    final AddonModel? a = addon.value;
    if (a == null) return false;
    try {
      await manager.install(a);
      return true;
    } on AddonException catch (e) {
      if (quiet || !context.mounted) return false;
      if (e.access != null && e.access != AddonAccess.granted) {
        _explainLocked(context, e.access!);
      } else if (e.message.startsWith('Gagal mengunduh')) {
        _simpleDialog(context, 'Belum bisa dibuka', '${e.message}\nPeriksa koneksi internet, lalu coba lagi.', icon: Icons.wifi_off_rounded);
      } else {
        // pesan asli (materi tidak valid, checksum, dsb.) — jangan disamarkan sebagai masalah koneksi
        _simpleDialog(context, 'Belum bisa dibuka', e.message);
      }
      return false;
    } catch (_) {
      if (!quiet && context.mounted) _simpleDialog(context, 'Belum bisa dibuka', 'Periksa koneksi internet, lalu coba lagi.', icon: Icons.wifi_off_rounded);
      return false;
    }
  }

  void open() {
    final AddonModel? a = addon.value;
    if (a == null) return;
    AppRoutes.pushGlobalScreen(
      child: AddonHostScreen(addon: a),
      type: TransitionType.slideFromBottom,
      duration: const Duration(milliseconds: 320),
    );
  }

  Future<void> uninstall(BuildContext context) async {
    final bool ok = await AddonDialog.confirm(
      context,
      title: 'Hapus dari perangkat?',
      message: 'Materi ${addon.value?.title ?? ''} (${AddonModel.formatSize(manager.installed[addonId]?.size)}) akan dihapus dari perangkat ini. Skor & progres belajarmu tetap tersimpan.',
      confirmText: 'Hapus',
      destructive: true,
    );
    if (!ok) return;
    await manager.uninstall(addonId);
    if (context.mounted) AddonNotify.info(context, 'Addon dihapus dari perangkat.');
  }

  void _explainLocked(BuildContext context, AddonAccess acc) {
    if (acc == AddonAccess.needSubscription) {
      AddonDialog.show<void>(
        context,
        title: 'Khusus Member Premium',
        message: AddonManager.accessMessage(acc),
        icon: Icons.workspace_premium_rounded,
        color: AddonUi.gold,
        actions: [
          const AddonDialogAction<void>('Nanti'),
          AddonDialogAction<void>(
            'Langganan',
            icon: Icons.workspace_premium_rounded,
            primary: true,
            color: AddonUi.gold,
            onTap: () => AppRoutes.pushGlobalScreen(child: const UserSubscriptionScreen()),
          ),
        ],
      );
      return;
    }
    _simpleDialog(context, acc == AddonAccess.needLogin ? 'Perlu masuk dulu' : 'Belum bisa dibuka', AddonManager.accessMessage(acc), icon: acc == AddonAccess.needLogin ? Icons.login_rounded : Icons.lock_rounded);
  }

  void _simpleDialog(BuildContext context, String title, String message, {IconData icon = Icons.error_outline_rounded}) {
    AddonDialog.alert(context, title: title, message: message, icon: icon, color: icon == Icons.error_outline_rounded ? AddonUi.rose : AddonUi.indigo);
  }
}
