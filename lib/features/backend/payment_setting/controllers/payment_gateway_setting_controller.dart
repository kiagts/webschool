// controllers/payment_gateway_setting_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/finance/payment_gateway_setting_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class PaymentGatewaySettingController extends GetxController {
  final BuildContext context;
  PaymentGatewaySettingController({required this.context});

  final isLoading = true.obs;
  final isSaving = false.obs;

  // PayPal
  final paypalEnabled = false.obs;
  final paypalSandbox = true.obs;
  final paypalClientIdController = TextEditingController();
  final paypalSecretController = TextEditingController();

  // Stripe
  final stripeEnabled = false.obs;
  final stripeTestMode = true.obs;
  final stripePublishableKeyController = TextEditingController();
  final stripeSecretKeyController = TextEditingController();
  final stripeWebhookSecretController = TextEditingController();

  // Xendit
  final xenditEnabled = false.obs;
  final xenditTestMode = true.obs;
  final xenditSecretKeyController = TextEditingController();

  // Bank Transfer
  final bankTransferEnabled = false.obs;
  final bankAccounts = <BankAccountConfig>[].obs;
  final bankControllers = <int, Map<String, TextEditingController>>{}.obs;

  // Offline
  final offlineEnabled = false.obs;

  final dbRefs = Get.find<FirestoreReferences>();
  late final DocumentReference settingsRef;

  @override
  void onInit() {
    super.onInit();
    settingsRef = dbRefs.settingRef.collection('settings').doc('payment_gateways');
    fetchSettings();
  }

  Future<void> fetchSettings() async {
    try {
      isLoading.value = true;
      final doc = await settingsRef.get();
      final model = doc.exists ? PaymentGatewaySettingsModel.fromFirestore(doc) : PaymentGatewaySettingsModel();

      paypalEnabled.value = model.paypalEnabled;
      paypalSandbox.value = model.paypalSandbox;
      paypalClientIdController.text = model.paypalClientId;
      paypalSecretController.text = model.paypalSecret;

      stripeEnabled.value = model.stripeEnabled;
      stripeTestMode.value = model.stripeTestMode;
      stripePublishableKeyController.text = model.stripePublishableKey;
      stripeSecretKeyController.text = model.stripeSecretKey;
      stripeWebhookSecretController.text = model.stripeWebhookSecret ?? '';

      xenditEnabled.value = model.xenditEnabled;
      xenditTestMode.value = model.xenditTestMode;
      xenditSecretKeyController.text = model.xenditSecretKey;

      bankTransferEnabled.value = model.bankTransferEnabled;
      bankAccounts.assignAll(model.bankAccounts);
      _initBankControllers();

      offlineEnabled.value = model.offlineEnabled;
    } catch (e) {
      AppSnackbar.error(context, 'Failed to load settings');
    } finally {
      isLoading.value = false;
    }
  }

  void _initBankControllers() {
    bankControllers.clear();
    for (int i = 0; i < bankAccounts.length; i++) {
      final acc = bankAccounts[i];
      bankControllers[i] = {
        'code': TextEditingController(text: acc.bankCode),
        'number': TextEditingController(text: acc.accountNumber),
        'holder': TextEditingController(text: acc.accountHolderName),
      };
    }
  }

  void addBankAccount() {
    final index = bankAccounts.length;
    bankControllers[index] = {
      'code': TextEditingController(),
      'number': TextEditingController(),
      'holder': TextEditingController(),
    };
    bankAccounts.add(BankAccountConfig(bankCode: '', accountNumber: '', accountHolderName: ''));
  }

  void removeBankAccount(int index) {
    // Dispose old controllers
    bankControllers[index]?['code']?.dispose();
    bankControllers[index]?['number']?.dispose();
    bankControllers[index]?['holder']?.dispose();

    // Remove from lists
    bankControllers.remove(index);
    bankAccounts.removeAt(index);

    // Rebuild map with correct indices
    final newMap = <int, Map<String, TextEditingController>>{};
    int newIndex = 0;
    for (final oldIndex in bankControllers.keys.toList()..sort()) {
      if (oldIndex >= index) {
        newMap[newIndex++] = bankControllers[oldIndex]!;
      } else {
        newMap[oldIndex] = bankControllers[oldIndex]!;
        newIndex++;
      }
    }
    bankControllers.clear();
    bankControllers.addAll(newMap);
  }

  Future<void> save() async {
    if (isSaving.value) return;

    // Validate bank accounts
    if (bankTransferEnabled.value) {
      for (int i = 0; i < bankAccounts.length; i++) {
        final ctrls = bankControllers[i]!;
        final code = ctrls['code']!.text.trim();
        final number = ctrls['number']!.text.trim();
        final holder = ctrls['holder']!.text.trim();

        if (code.isEmpty || number.isEmpty || holder.isEmpty) {
          AppSnackbar.error(context, 'Please fill all bank account fields');
          return;
        }

        bankAccounts[i] = BankAccountConfig(
          bankCode: code,
          accountNumber: number,
          accountHolderName: holder,
          isActive: true,
        );
      }
    }

    isSaving.value = true;
    try {
      final settings = PaymentGatewaySettingsModel(
        paypalEnabled: paypalEnabled.value,
        paypalSandbox: paypalSandbox.value,
        paypalClientId: paypalEnabled.value ? paypalClientIdController.text.trim() : '',
        paypalSecret: paypalEnabled.value ? paypalSecretController.text.trim() : '',

        stripeEnabled: stripeEnabled.value,
        stripeTestMode: stripeTestMode.value,
        stripePublishableKey: stripeEnabled.value ? stripePublishableKeyController.text.trim() : '',
        stripeSecretKey: stripeEnabled.value ? stripeSecretKeyController.text.trim() : '',
        stripeWebhookSecret: stripeEnabled.value && stripeWebhookSecretController.text.trim().isNotEmpty ? stripeWebhookSecretController.text.trim() : null,

        xenditEnabled: xenditEnabled.value,
        xenditTestMode: xenditTestMode.value,
        xenditSecretKey: xenditEnabled.value ? xenditSecretKeyController.text.trim() : '',

        bankTransferEnabled: bankTransferEnabled.value,
        bankAccounts: bankAccounts.toList(),

        offlineEnabled: offlineEnabled.value,
      );

      await settingsRef.set(settings.toFirestore(), SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('settings_saved'));
    } catch (e) {
      debugPrint('Save error: $e');
      AppSnackbar.error(context, AppHelper.translate('error_saving_settings'));
    } finally {
      isSaving.value = false;
    }
  }

  @override
  void onClose() {
    paypalClientIdController.dispose();
    paypalSecretController.dispose();
    stripePublishableKeyController.dispose();
    stripeSecretKeyController.dispose();
    stripeWebhookSecretController.dispose();
    xenditSecretKeyController.dispose();

    for (var map in bankControllers.values) {
      map['code']?.dispose();
      map['number']?.dispose();
      map['holder']?.dispose();
    }
    super.onClose();
  }
}
