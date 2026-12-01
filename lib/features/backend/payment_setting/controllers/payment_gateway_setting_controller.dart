// controllers/payment_gateway_setting_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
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
  final xenditWebhookTokenController = TextEditingController(); // Added

  // Paystack
  final paystackEnabled = false.obs;
  final paystackTestMode = true.obs;
  final paystackPublicKeyController = TextEditingController();
  final paystackSecretKeyController = TextEditingController();

  // Midtrans
  final midtransEnabled = false.obs;
  final midtransTestMode = true.obs;
  final midtransServerKeyController = TextEditingController();
  final midtransClientKeyController = TextEditingController();
  final midtransMerchantIdController = TextEditingController();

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
      xenditWebhookTokenController.text = model.xenditWebhookToken ?? '';

      // Paystack
      paystackEnabled.value = model.paystackEnabled;
      paystackTestMode.value = model.paystackTestMode;
      paystackPublicKeyController.text = model.paystackPublicKey;
      paystackSecretKeyController.text = model.paystackSecretKey;

      // Midtrans
      midtransEnabled.value = model.midtransEnabled;
      midtransTestMode.value = model.midtransTestMode;
      midtransServerKeyController.text = model.midtransServerKey;
      midtransClientKeyController.text = model.midtransClientKey;
      midtransMerchantIdController.text = model.midtransMerchantId;

      // Bank Transfer
      bankTransferEnabled.value = model.bankTransferEnabled;
      bankAccounts.assignAll(model.bankAccounts);
      _initBankControllers();

      // Offline
      offlineEnabled.value = model.offlineEnabled;
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate("failed_load_settings"));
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
        // PayPal
        paypalEnabled: paypalEnabled.value,
        paypalSandbox: paypalSandbox.value,
        paypalClientId: paypalEnabled.value ? paypalClientIdController.text.trim() : '',
        paypalSecret: paypalEnabled.value ? paypalSecretController.text.trim() : '',

        // Stripe
        stripeEnabled: stripeEnabled.value,
        stripeTestMode: stripeTestMode.value,
        stripePublishableKey: stripeEnabled.value ? stripePublishableKeyController.text.trim() : '',
        stripeSecretKey: stripeEnabled.value ? stripeSecretKeyController.text.trim() : '',
        stripeWebhookSecret: stripeEnabled.value && stripeWebhookSecretController.text.trim().isNotEmpty ? stripeWebhookSecretController.text.trim() : null,

        // Xendit
        xenditEnabled: xenditEnabled.value,
        xenditTestMode: xenditTestMode.value,
        xenditSecretKey: xenditEnabled.value ? xenditSecretKeyController.text.trim() : '',
        xenditWebhookToken: xenditEnabled.value ? xenditWebhookTokenController.text.trim() : null,

        // Paystack
        paystackEnabled: paystackEnabled.value,
        paystackTestMode: paystackTestMode.value,
        paystackPublicKey: paystackEnabled.value ? paystackPublicKeyController.text.trim() : '',
        paystackSecretKey: paystackEnabled.value ? paystackSecretKeyController.text.trim() : '',

        // Midtrans
        midtransEnabled: midtransEnabled.value,
        midtransTestMode: midtransTestMode.value,
        midtransServerKey: midtransEnabled.value ? midtransServerKeyController.text.trim() : '',
        midtransClientKey: midtransEnabled.value ? midtransClientKeyController.text.trim() : '',
        midtransMerchantId: midtransEnabled.value ? midtransMerchantIdController.text.trim() : '',

        // Bank Transfer
        bankTransferEnabled: bankTransferEnabled.value,
        bankAccounts: bankAccounts.toList(),

        // Offline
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
    xenditWebhookTokenController.dispose();
    paystackPublicKeyController.dispose();
    paystackSecretKeyController.dispose();
    midtransServerKeyController.dispose();
    midtransClientKeyController.dispose();
    midtransMerchantIdController.dispose();

    for (var map in bankControllers.values) {
      map['code']?.dispose();
      map['number']?.dispose();
      map['holder']?.dispose();
    }
    super.onClose();
  }
}
