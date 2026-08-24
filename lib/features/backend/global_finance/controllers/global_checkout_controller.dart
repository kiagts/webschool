import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/e_wallet_model.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/global_finance/global_payment_gateway_setting_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

// Import file payload baru Anda
import 'package:skulhub/models/finance/global_checkout_payload.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class GlobalCheckoutController extends GetxController {
  // ---> PERUBAHAN DI SINI <---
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

  void selectGateway(String gateway) {
    if (gateway == 'e_wallet') {
      final balance = userWallet.value?.balance ?? 0.0;
      if (balance < payload.totalAmount) {
        ScaffoldMessenger.of(Get.context!).showSnackBar(SnackBar(content: Text(AppHelper.translate("insufficient_ewallet_balance")), backgroundColor: Colors.red));
        return;
      }
    }

    selectedGateway.value = gateway;
    if (gateway != 'bank_transfer') {
      selectedBank.value = null;
    }
  }

  Future<void> processCheckout(BuildContext context) async {
    if (selectedGateway.value == null) return;
    if (selectedGateway.value == 'bank_transfer' && selectedBank.value == null) return;

    isProcessing.value = true;
    try {
      await Future.delayed(const Duration(seconds: 2));

      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppHelper.translate("payment_successful_order", args: [payload.itemName.toString()])),
            backgroundColor: Colors.green.shade600,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint("❌ Global checkout error: $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppHelper.translate("error_during_checkout")),
            backgroundColor: Colors.red.shade600,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      isProcessing.value = false;
    }
  }
}
