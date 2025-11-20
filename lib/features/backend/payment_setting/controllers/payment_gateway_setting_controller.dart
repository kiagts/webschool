// controllers/payment_gateway_setting_controller.dart
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/finance/payment_gateway_setting_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class PaymentGatewaySettingController extends GetxController {
  final BuildContext context;
  PaymentGatewaySettingController({required this.context});

  final formKey = GlobalKey<FormBuilderState>();
  final isLoading = true.obs;
  final isSaving = false.obs;
  final firstLoading = true.obs;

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

  // Offline
  final offlineEnabled = false.obs;

  final dbRefs = Get.find<FirestoreReferences>();
  late final DocumentReference settingsRef;

  StreamSubscription? _subscription;

  @override
  void onInit() {
    super.onInit();
    settingsRef = dbRefs.settingRef.collection('settings').doc('payment_gateways');
    _fetchSettings();
  }

  void _fetchSettings() {
    _subscription?.cancel();
    _subscription = settingsRef.snapshots().listen(
      (snapshot) {
        final model = snapshot.exists ? PaymentGatewaySettingsModel.fromFirestore(snapshot) : PaymentGatewaySettingsModel();

        // PayPal
        paypalEnabled.value = model.paypalEnabled;
        paypalSandbox.value = model.paypalSandbox;
        paypalClientIdController.text = model.paypalClientId;
        paypalSecretController.text = model.paypalSecret;

        // Stripe
        stripeEnabled.value = model.stripeEnabled;
        stripeTestMode.value = model.stripeTestMode;
        stripePublishableKeyController.text = model.stripePublishableKey;
        stripeSecretKeyController.text = model.stripeSecretKey;
        stripeWebhookSecretController.text = model.stripeWebhookSecret ?? '';

        // Xendit
        xenditEnabled.value = model.xenditEnabled;
        xenditTestMode.value = model.xenditTestMode;
        xenditSecretKeyController.text = model.xenditSecretKey;

        // Bank & Offline
        bankTransferEnabled.value = model.bankTransferEnabled;
        bankAccounts.assignAll(model.bankAccounts);
        offlineEnabled.value = model.offlineEnabled;

        firstLoading.value = false;
        isLoading.value = false;
      },
      onError: (e) {
        debugPrint('Error loading payment settings: $e');
        AppSnackbar.error(context, 'Failed to load payment settings');
        isLoading.value = false;
      },
    );
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    if (isSaving.value) return;

    isSaving.value = true;
    try {
      final settings = PaymentGatewaySettingsModel(
        paypalEnabled: paypalEnabled.value,
        paypalSandbox: paypalSandbox.value,
        paypalClientId: paypalClientIdController.text.trim(),
        paypalSecret: paypalSecretController.text.trim(),

        stripeEnabled: stripeEnabled.value,
        stripeTestMode: stripeTestMode.value,
        stripePublishableKey: stripePublishableKeyController.text.trim(),
        stripeSecretKey: stripeSecretKeyController.text.trim(),
        stripeWebhookSecret: stripeWebhookSecretController.text.trim().isEmpty ? null : stripeWebhookSecretController.text.trim(),

        xenditEnabled: xenditEnabled.value,
        xenditTestMode: xenditTestMode.value,
        xenditSecretKey: xenditSecretKeyController.text.trim(),

        bankTransferEnabled: bankTransferEnabled.value,
        bankAccounts: bankAccounts.toList(),

        offlineEnabled: offlineEnabled.value,
      );

      await settingsRef.set(settings.toFirestore(), SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('settings_saved'));
    } catch (e) {
      debugPrint('Error saving payment settings: $e');
      AppSnackbar.error(context, AppHelper.translate('error_saving_settings'));
    } finally {
      isSaving.value = false;
    }
  }

  void addBankAccount() {
    bankAccounts.add(BankAccountConfig(bankCode: '', accountNumber: '', accountHolderName: ''));
  }

  void removeBankAccount(int index) {
    bankAccounts.removeAt(index);
  }

  @override
  void onClose() {
    _subscription?.cancel();
    super.onClose();
  }
}
