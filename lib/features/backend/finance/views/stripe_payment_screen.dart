// screens/stripe_payment_screen.dart
import 'package:universal_web/js_interop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
//import 'package:flutter_stripe_web/flutter_stripe_web.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/finance/payment_gateway_setting_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:universal_web/web.dart' as web;
import '../controllers/payment_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:cloud_functions/cloud_functions.dart';

class StripePaymentScreen extends StatefulWidget {
  final PaymentController paymentCtrl;
  const StripePaymentScreen({super.key, required this.paymentCtrl});

  @override
  State<StripePaymentScreen> createState() => _StripePaymentScreenState();
}

class _StripePaymentScreenState extends State<StripePaymentScreen> {
  late final PaymentController controller;
  final dbRefs = Get.find<FirestoreReferences>();

  final paymentIntentClientSecret = RxString('');
  final customerId = RxString('');
  final ephemeralKeySecret = RxString('');
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    controller = widget.paymentCtrl;
    _initStripe();

    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkForStripeRedirectAndNavigate();
      });
    }
  }

  Future<void> _initStripe() async {
    final doc = await dbRefs.settingRef.collection('settings').doc('payment_gateways').get();
    if (!doc.exists) return;

    final gateway = PaymentGatewaySettingsModel.fromFirestore(doc);
    if ((gateway.stripePublishableKey ?? '').isEmpty) return;

    Stripe.publishableKey = gateway.stripePublishableKey;
    await Stripe.instance.applySettings();
    await _createPaymentIntent();
  }

  Future<void> _createPaymentIntent() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      final result = await FirebaseFunctions.instanceFor(region: 'asia-southeast2').httpsCallable('stripePaymentIntentRequest').call({
        'amount': (controller.amount.value * 100).toInt(),
        'email': 'student@example.com',
        'schoolId': dbRefs.schoolId.value,
      });

      if (!result.data['success']) throw Exception(result.data['error']);

      paymentIntentClientSecret.value = result.data['paymentIntent'];
      ephemeralKeySecret.value = result.data['ephemeralKey'];
      customerId.value = result.data['customer'];
    } catch (e) {
      _showError(e.toString());
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // WEB: Pay
  Future<void> _payWeb() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      // await WebStripe.instance.confirmPaymentElement(
      //   ConfirmPaymentElementOptions(
      //     confirmParams: ConfirmPaymentParams(
      //       return_url: _getSuccessPageUrlWithParams(), // ← includes all params
      //     ),
      //   ),
      // );
    } catch (e) {
      _showError(e.toString());
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // MOBILE: Pay
  Future<void> _payMobile() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: paymentIntentClientSecret.value,
          customerId: customerId.value,
          customerEphemeralKeySecret: ephemeralKeySecret.value,
          merchantDisplayName: 'SkulHub',
          returnURL: _getSuccessPageUrlWithParams(),
        ),
      );

      await Stripe.instance.presentPaymentSheet();

      // Go with query params
      //_goToSuccessScreen();
    } on StripeException catch (e) {
      if (e.error.code != FailureCode.Canceled) {
        _showError(e.error.localizedMessage ?? 'Pembayaran gagal');
      }
    } catch (e) {
      _showError(e.toString());
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // Navigate with query parameters
  void _goToSuccessScreen({String? paymentIntentId}) {
    if (!mounted) return;

    final params = {
      'clientSecret': paymentIntentClientSecret.value,
      'paymentIntentId': paymentIntentId ?? '',
      'invoiceId': controller.invoiceId.value ?? '',
      'amount': controller.amount.value.toString(),
      'currency': controller.currency.value,
      'description': controller.description.value, // Add Uri.encodeComponent() if description has spaces/special chars
    };

    // Build full URI with query parameters
    final uri = Uri(
      path: '/payment-success/stripe',
      queryParameters: params,
    );

    // Navigate with the full URI string
    context.go(uri.toString());
  }

  // For web redirect: return_url with all needed params
  String _getSuccessPageUrlWithParams() {
    final base = Uri.parse(web.window.location.origin);
    final uri = Uri(
      path: '/payment-success/stripe',
      queryParameters: {
        'clientSecret': paymentIntentClientSecret.value,
        // 'paymentIntentId': paymentIntentClientSecret.value, // Filled by Stripe
        // 'invoiceId': controller.invoiceId.value ?? '',
        'amount': controller.amount.value.toString(),
        'currency': controller.currency.value,
        'description': Uri.encodeComponent(controller.description.value),
      },
    );
    return base.resolveUri(uri).toString(); // Full absolute URL for Stripe
  }

  // Check if redirected back from Stripe (web only)
  void _checkForStripeRedirectAndNavigate() {
    if (!kIsWeb) return;

    final uri = Uri.parse(web.window.location.href);
    final clientSecret = uri.queryParameters['clientSecret'];
    final pi = uri.queryParameters['payment_intent'];

    if (clientSecret != null && pi != null) {
      // Clean URL (optional but recommended)
      web.window.history.replaceState(null.jsify(), '', '/payment-success/stripe');

      // Already on /payment-success → let success screen handle it
      // Or force refresh state
      if (mounted) setState(() {});
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Stripe Payment',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: Obx(() {
        if (paymentIntentClientSecret.value.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            CustomCardWidget(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Detail Pembayaran', style: Theme.of(context).textTheme.titleMedium),
                    const Divider(height: 32),
                    _buildRow('Total', controller.formattedAmount, isBold: true),
                    const SizedBox(height: 8),
                    _buildRow('Deskripsi', controller.description.value),
                    if (controller.invoiceId.value != null) _buildRow('Invoice', controller.invoiceId.value!),
                  ],
                ),
              ),
            ),
            const SizedBox(height: kSpacing),

            if (kIsWeb)
              // PaymentElement(
              //   onCardChanged: (details) {},
              //   clientSecret: paymentIntentClientSecret.value,
              //   autofocus: true,
              // ),
              const SizedBox(height: kSpacing),

            Align(
              alignment: Alignment.centerRight,
              child: DynamicButton(
                onTap: _isProcessing ? null : (kIsWeb ? _payWeb : _payMobile),
                builder: (_) => Text(
                  _isProcessing ? 'Memproses...' : 'Bayar ${controller.formattedAmount}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: TextStyle(fontWeight: isBold ? FontWeight.bold : null)),
        ],
      ),
    );
  }
}
