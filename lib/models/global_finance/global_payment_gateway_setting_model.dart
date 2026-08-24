// payment_gateway_settings_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class GlobalPaymentGatewaySettingsModel {
  // PayPal
  final bool paypalEnabled;
  final bool paypalSandbox;
  final String paypalClientId;
  final String paypalSecret;

  // Stripe
  final bool stripeEnabled;
  final bool stripeTestMode;
  final String stripePublishableKey;
  final String stripeSecretKey;
  final String? stripeWebhookSecret;

  // Xendit
  final bool xenditEnabled;
  final bool xenditTestMode;
  final String xenditSecretKey;
  final String? xenditWebhookToken; // Added

  // Paystack (New)
  final bool paystackEnabled;
  final bool paystackTestMode;
  final String paystackPublicKey;
  final String paystackSecretKey;

  // Midtrans (New)
  final bool midtransEnabled;
  final bool midtransTestMode;
  final String midtransServerKey;
  final String midtransClientKey;
  final String midtransMerchantId;

  // Bank Transfer
  final bool bankTransferEnabled;
  final List<BankAccountConfig> bankAccounts;

  // Offline
  final bool offlineEnabled;

  GlobalPaymentGatewaySettingsModel({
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
    this.xenditWebhookToken,
    this.paystackEnabled = false,
    this.paystackTestMode = true,
    this.paystackPublicKey = '',
    this.paystackSecretKey = '',
    this.midtransEnabled = false,
    this.midtransTestMode = true,
    this.midtransServerKey = '',
    this.midtransClientKey = '',
    this.midtransMerchantId = '',
    this.bankTransferEnabled = false,
    this.bankAccounts = const [],
    this.offlineEnabled = false,
  });

  factory GlobalPaymentGatewaySettingsModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return GlobalPaymentGatewaySettingsModel(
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
      xenditWebhookToken: data['xendit_webhook_token'] as String?,

      paystackEnabled: data['paystack_enabled'] as bool? ?? false,
      paystackTestMode: data['paystack_test_mode'] as bool? ?? true,
      paystackPublicKey: data['paystack_public_key'] as String? ?? '',
      paystackSecretKey: data['paystack_secret_key'] as String? ?? '',

      midtransEnabled: data['midtrans_enabled'] as bool? ?? false,
      midtransTestMode: data['midtrans_test_mode'] as bool? ?? true,
      midtransServerKey: data['midtrans_server_key'] as String? ?? '',
      midtransClientKey: data['midtrans_client_key'] as String? ?? '',
      midtransMerchantId: data['midtrans_merchant_id'] as String? ?? '',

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
      if (xenditWebhookToken != null) 'xendit_webhook_token': xenditWebhookToken,

      'paystack_enabled': paystackEnabled,
      'paystack_test_mode': paystackTestMode,
      'paystack_public_key': paystackPublicKey,
      'paystack_secret_key': paystackSecretKey,

      'midtrans_enabled': midtransEnabled,
      'midtrans_test_mode': midtransTestMode,
      'midtrans_server_key': midtransServerKey,
      'midtrans_client_key': midtransClientKey,
      'midtrans_merchant_id': midtransMerchantId,

      'bank_transfer_enabled': bankTransferEnabled,
      'bank_accounts': bankAccounts.map((e) => e.toMap()).toList(),

      'offline_enabled': offlineEnabled,
    };
  }

  List<String> get activeGateways {
    final List<String> list = [];
    if (paypalEnabled) list.add('paypal');
    if (stripeEnabled) list.add('stripe');
    if (xenditEnabled) list.add('xendit');
    if (paystackEnabled) list.add('paystack');
    if (midtransEnabled) list.add('midtrans');
    if (bankTransferEnabled && bankAccounts.isNotEmpty) list.add('bank_transfer');
    if (offlineEnabled) list.add('offline');
    return list;
  }
}

class BankAccountConfig {
  final String bankCode;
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
