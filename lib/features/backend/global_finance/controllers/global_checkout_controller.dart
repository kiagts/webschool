import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/e_wallet_model.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/global_finance/global_payment_gateway_setting_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/models/finance/global_checkout_payload.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../views/global_ewallet_payment_screen.dart';
import '../views/global_midtrans_payment_screen.dart';

class GlobalCheckoutController extends GetxController {
  final GlobalCheckoutPayload payload;

  GlobalCheckoutController({required this.payload});

  final isLoading = true.obs;
  final isProcessing = false.obs;

  final gatewaySettings = Rxn<GlobalPaymentGatewaySettingsModel>();
  final userWallet = Rxn<EWalletModel>();

  final selectedGateway = RxnString();
  final selectedBank = Rxn<BankAccountConfig>();

  final dbRefs = FirestoreReferences.instance;

  @override
  void onInit() {
    super.onInit();
    _initializeCheckoutData();
  }

  Future<void> _initializeCheckoutData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchGatewaySettings(),
        _fetchUserWallet(),
      ]);
      _setDefaultPaymentMethod();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchGatewaySettings() async {
    try {
      final doc = await dbRefs.globalSettingRef.doc('payment_gateways').get();
      if (doc.exists) {
        gatewaySettings.value = GlobalPaymentGatewaySettingsModel.fromFirestore(doc);
      }
    } catch (e) {
      debugPrint('❌ Error loading payment gateway settings: $e');
    }
  }

  Future<void> _fetchUserWallet() async {
    try {
      final userCtrl = Get.find<UserController>();
      final userId = userCtrl.userData.value?.id;

      if (userId != null) {
        final doc = await dbRefs.eWalletRef.doc(userId).get();
        if (doc.exists) {
          userWallet.value = EWalletModel.fromFirestore(doc);
        }
      }
    } catch (e) {
      debugPrint('❌ Error loading e-wallet: $e');
    }
  }

  void _setDefaultPaymentMethod() {
    if (payload.category != GlobalTransactionCategory.topUp && userWallet.value != null && userWallet.value!.balance >= payload.totalAmount) {
      selectedGateway.value = 'e_wallet';
      return;
    }

    final activeList = gatewaySettings.value?.activeGateways ?? [];
    if (activeList.isNotEmpty) {
      selectedGateway.value = activeList.first;
    }
  }

  /// 🔹 Menerima BuildContext dari widget tree (menghindari Get.context yang bernilai null)
  void selectGateway(BuildContext context, String gateway) {
    if (gateway == 'e_wallet') {
      final balance = userWallet.value?.balance ?? 0.0;
      if (balance < payload.totalAmount) {
        showModernDialog(
          context,
          title: AppHelper.translate("insufficient_funds"),
          message: AppHelper.translate("insufficient_ewallet_balance"),
          icon: Remix.wallet_3_line,
          color: AppTheme.red,
        );
        return;
      }
    }

    selectedGateway.value = gateway;
    if (gateway != 'bank_transfer') {
      selectedBank.value = null;
    }
  }

  Future<void> processCheckout(BuildContext context) async {
    // 1. Validasi pemilihan metode pembayaran
    if (selectedGateway.value == null) {
      showModernDialog(
        context,
        title: AppHelper.translate("select_payment_method"),
        message: AppHelper.translate("select_payment_method_global"),
        icon: Remix.bank_card_line,
        color: AppTheme.red,
      );
      return;
    }

    final String gateway = selectedGateway.value!;
    final String orderId = "GLB-${DateTime.now().millisecondsSinceEpoch}";

    // 2. Modular Routing Berdasarkan Gateway
    switch (gateway) {
      case 'midtrans':
        AppRoutes.pushGlobalScreen(
          child: GlobalMidtransPaymentScreen(
            payload: payload,
            orderId: orderId,
          ),
        );
        break;

      case 'e_wallet':
        AppRoutes.pushGlobalScreen(
          child: GlobalEwalletPaymentScreen(
            payload: payload,
            orderId: orderId,
            userWallet: userWallet.value,
          ),
        );
        break;

      case 'bank_transfer':
        showModernDialog(
          context,
          title: "Dalam Pengembangan",
          message: "Metode Transfer Bank Manual sedang dalam pengembangan.",
          icon: Remix.tools_line,
          color: AppTheme.orange,
        );
        break;

      default:
        showModernDialog(
          context,
          title: "Metode Belum Tersedia",
          message: "Metode pembayaran $gateway belum didukung saat ini.",
          icon: Remix.error_warning_line,
          color: Colors.grey,
        );
        break;
    }
  }

  /// 🔹 Dialog Modern Pengganti SnackBar (Maksimal Lebar 600px dengan Backdrop Blur)
  void showModernDialog(
    BuildContext context, {
    required String title,
    required String message,
    IconData icon = Remix.information_line,
    Color color = AppTheme.orange,
    String? buttonText,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (dialogCtx, anim1, anim2) {
        return Center(
          child: Material(
            color: Colors.transparent,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: color.withOpacity(0.3), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: color.withOpacity(0.12),
                        blurRadius: 32,
                        spreadRadius: 4,
                      ),
                      BoxShadow(
                        color: Colors.black.withOpacity(0.18),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color.withOpacity(0.1),
                          boxShadow: [
                            BoxShadow(
                              color: color.withOpacity(0.15),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: Icon(icon, color: color, size: 32),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.white70 : Colors.black54,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: color,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => Navigator.pop(dialogCtx),
                          child: Text(
                            buttonText ?? AppHelper.translate("acknowledge"),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim1, anim2, child) {
        return FadeTransition(
          opacity: anim1,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(
              CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic),
            ),
            child: child,
          ),
        );
      },
    );
  }
}
