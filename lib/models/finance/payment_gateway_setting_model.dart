// payment_gateway_settings_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class PaymentGatewaySettingsModel {
  final bool paypalEnabled;
  final bool paypalSandbox; // true = sandbox, false = live
  final String paypalClientId;
  final String paypalSecret;

  final bool stripeEnabled;
  final bool stripeTestMode;
  final String stripePublishableKey;
  final String stripeSecretKey;
  final String? stripeWebhookSecret;

  final bool xenditEnabled;
  final bool xenditTestMode;
  final String xenditSecretKey; // Xendit uses one API key for both test/live

  final bool bankTransferEnabled;
  final List<BankAccountConfig> bankAccounts; // multiple VA/manual accounts

  final bool offlineEnabled; // cash, receipt upload, etc.

  PaymentGatewaySettingsModel({
    this.paypalEnabled = false,
    this.paypalSandbox = true,
    this.paypalClientId = '',
    this.paypalSecret = '',
    this.stripeEnabled = false,
    this.stripeTestMode = true,
    this.stripePublishableKey = '',
    this.stripeSecretKey = '',
    this.stripeWebhookSecret,
    this.xenditEnabled = false,
    this.xenditTestMode = true,
    this.xenditSecretKey = '',
    this.bankTransferEnabled = false,
    this.bankAccounts = const [],
    this.offlineEnabled = false,
  });

  factory PaymentGatewaySettingsModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return PaymentGatewaySettingsModel(
      paypalEnabled: data['paypal_enabled'] as bool? ?? false,
      paypalSandbox: data['paypal_sandbox'] as bool? ?? true,
      paypalClientId: data['paypal_client_id'] as String? ?? '',
      paypalSecret: data['paypal_secret'] as String? ?? '',

      stripeEnabled: data['stripe_enabled'] as bool? ?? false,
      stripeTestMode: data['stripe_test_mode'] as bool? ?? true,
      stripePublishableKey: data['stripe_publishable_key'] as String? ?? '',
      stripeSecretKey: data['stripe_secret_key'] as String? ?? '',
      stripeWebhookSecret: data['stripe_webhook_secret'] as String?,

      xenditEnabled: data['xendit_enabled'] as bool? ?? false,
      xenditTestMode: data['xendit_test_mode'] as bool? ?? true,
      xenditSecretKey: data['xendit_secret_key'] as String? ?? '',

      bankTransferEnabled: data['bank_transfer_enabled'] as bool? ?? false,
      bankAccounts: (data['bank_accounts'] as List<dynamic>?)?.map((e) => BankAccountConfig.fromMap(e as Map<String, dynamic>)).toList() ?? [],

      offlineEnabled: data['offline_enabled'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'paypal_enabled': paypalEnabled,
      'paypal_sandbox': paypalSandbox,
      'paypal_client_id': paypalClientId,
      'paypal_secret': paypalSecret,

      'stripe_enabled': stripeEnabled,
      'stripe_test_mode': stripeTestMode,
      'stripe_publishable_key': stripePublishableKey,
      'stripe_secret_key': stripeSecretKey,
      if (stripeWebhookSecret != null) 'stripe_webhook_secret': stripeWebhookSecret,

      'xendit_enabled': xenditEnabled,
      'xendit_test_mode': xenditTestMode,
      'xendit_secret_key': xenditSecretKey,

      'bank_transfer_enabled': bankTransferEnabled,
      'bank_accounts': bankAccounts.map((e) => e.toMap()).toList(),

      'offline_enabled': offlineEnabled,
    };
  }

  // Helper: get list of active gateways (for UI dropdowns, etc.)
  List<String> get activeGateways {
    final List<String> list = [];
    if (paypalEnabled) list.add('paypal');
    if (stripeEnabled) list.add('stripe');
    if (xenditEnabled) list.add('xendit');
    if (bankTransferEnabled && bankAccounts.isNotEmpty) list.add('bank_transfer');
    if (offlineEnabled) list.add('offline');
    return list;
  }
}

// Sub-model for multiple bank accounts (BCA, BNI, Mandiri, etc.)
class BankAccountConfig {
  final String bankCode; // "BCA", "BNI", "MANDIRI", etc.
  final String accountNumber;
  final String accountHolderName;
  final bool isActive;

  BankAccountConfig({
    required this.bankCode,
    required this.accountNumber,
    required this.accountHolderName,
    this.isActive = true,
  });

  factory BankAccountConfig.fromMap(Map<String, dynamic> map) {
    return BankAccountConfig(
      bankCode: map['bank_code'] as String? ?? '',
      accountNumber: map['account_number'] as String? ?? '',
      accountHolderName: map['account_holder_name'] as String? ?? '',
      isActive: map['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'bank_code': bankCode,
      'account_number': accountNumber,
      'account_holder_name': accountHolderName,
      'is_active': isActive,
    };
  }
}
