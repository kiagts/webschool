import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
//import 'package:flutter_stripe_web/flutter_stripe_web.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/payment_gateway_setting_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:universal_web/web.dart' as web;

class StripePaymentScreen extends StatefulWidget {
  final InstitutionInvoiceModel invoice;
  final UserModel student;
  final double amount;
  final String transactionRef;
  final String invoicePaymentId;

  const StripePaymentScreen({
    super.key,
    required this.invoice,
    required this.student,
    required this.amount,
    required this.transactionRef,
    required this.invoicePaymentId,
  });

  @override
  State<StripePaymentScreen> createState() => _StripePaymentScreenState();
}

class _StripePaymentScreenState extends State<StripePaymentScreen> {
  final dbRefs = Get.find<FirestoreReferences>();

  final _clientSecret = RxString('');
  final _customerId = RxString('');
  final _ephemeralKey = RxString('');

  bool _isProcessing = false;
  String? _errorMessage;

  // Rate for IDR to USD conversion (approximate)
  static const double _idrToUsdRate = 1 / 15000;

  @override
  void initState() {
    super.initState();
    _initStripeSequence();

    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkForStripeRedirect();
      });
    }
  }

  // --- 1. SETUP & CURRENCY LOGIC ---

  double _getAmountInUsd() {
    // 1. Check Currency
    if (widget.invoice.currency.toUpperCase() == 'IDR') {
      // 2. Convert IDR to USD
      double converted = widget.amount * _idrToUsdRate;
      // Stripe minimum is usually $0.50
      return converted < 0.50 ? 0.50 : converted;
    }
    return widget.amount;
  }

  Future<void> _initStripeSequence() async {
    try {
      final doc = await dbRefs.settingRef.collection('settings').doc('payment_gateways').get();
      if (!doc.exists) throw "Payment settings not found";

      final gateway = PaymentGatewaySettingsModel.fromFirestore(doc);
      if ((gateway.stripePublishableKey ?? '').isEmpty) throw "Stripe is disabled";

      Stripe.publishableKey = gateway.stripePublishableKey;
      await Stripe.instance.applySettings();

      await _createPaymentIntent();
    } catch (e) {
      _showError(e.toString());
    }
  }

  Future<void> _createPaymentIntent() async {
    final finalAmount = _getAmountInUsd();

    try {
      final result = await stripePaymentIntentRequest.call({
        'schoolId': widget.invoice.schoolId,
        'userId': widget.student.id,
        'email': widget.student.email ?? 'no-email@example.com',
        'order_id': widget.transactionRef,
        'invoicePaymentId': widget.invoicePaymentId,
        'invoiceId': widget.invoice.id,

        // Passing both currencies to fix partial payment issue
        'amount': finalAmount,
        'original_amount': widget.amount,
        'original_currency': widget.invoice.currency,

        'description': "Bill: ${widget.invoice.title}",
      });

      final data = result.data as Map<String, dynamic>;
      if (data['success'] != true) throw data['error'] ?? "Failed to init Stripe";

      _clientSecret.value = data['paymentIntent'];
      _ephemeralKey.value = data['ephemeralKey'];
      _customerId.value = data['customer'];
    } catch (e) {
      _showError(e.toString());
    }
  }

  // --- 2. WEB PAYMENT ---

  Future<void> _payWeb() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      // Confirm Payment
      // await WebStripe.instance.confirmPaymentElement(
      //   ConfirmPaymentElementOptions(
      //     confirmParams: ConfirmPaymentParams(
      //       // UPDATED: Include order_id in the return_url
      //       return_url: _getSuccessPageUrlWithParams(),
      //     ),
      //     redirect: PaymentConfirmationRedirect.ifRequired,
      //   ),
      // );

      // If no redirect happened immediately (e.g. no 3DS required), finalize here
      await _finalizeAndNavigate();
    } on StripeException catch (e) {
      _showError(e.error.localizedMessage ?? 'Payment Failed');
      setState(() => _isProcessing = false);
    } catch (e) {
      _showError(e.toString());
      setState(() => _isProcessing = false);
    }
  }

  // --- 3. MOBILE PAYMENT ---

  Future<void> _payMobile() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: _clientSecret.value,
          customerId: _customerId.value,
          customerEphemeralKeySecret: _ephemeralKey.value,
          merchantDisplayName: 'SkulHub School',
          style: ThemeMode.light,
        ),
      );

      await Stripe.instance.presentPaymentSheet();
      await _finalizeAndNavigate();
    } on StripeException catch (e) {
      if (e.error.code != FailureCode.Canceled) {
        _showError(e.error.localizedMessage ?? 'Payment Failed');
      }
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // --- 4. VERIFICATION & NAVIGATION ---

  Future<void> _finalizeAndNavigate() async {
    try {
      final result = await verifyAndFinalizeStripePayment.call({
        'schoolId': widget.invoice.schoolId,
        'order_id': widget.transactionRef,
      });

      final data = result.data as Map<String, dynamic>;

      if (data['success'] == true) {
        _goToSuccessScreen();
      } else {
        throw data['error'] ?? "Payment verification failed";
      }
    } catch (e) {
      _showError("Verification Error: $e");
    }
  }

  void _goToSuccessScreen() {
    // Navigate with order_id in query params so StatusScreen can pick it up
    final uri = Uri(
      path: '/payment-status/stripe',
      queryParameters: {
        'order_id': widget.transactionRef,
      },
    );
    context.go(uri.toString());
  }

  String _getSuccessPageUrlWithParams() {
    String origin;
    if (kIsWeb) {
      origin = web.window.location.origin;
    } else {
      // Hardcoded origin for mobile consistency with other gateways
      origin = domainSchemaUrl;
    }

    // Append order_id to the return URL
    // Stripe will append its own params (payment_intent, redirect_status) after these
    final uri = Uri(
      path: '/payment-status/stripe',
      queryParameters: {
        'order_id': widget.transactionRef,
      },
    );
    return "$origin${uri.toString()}";
  }

  void _checkForStripeRedirect() {
    if (!kIsWeb) return;
    final uri = Uri.parse(web.window.location.href);
    final redirectStatus = uri.queryParameters['redirect_status'];

    // On redirect return, we should see 'redirect_status' AND our 'order_id'
    if (redirectStatus == 'succeeded') {
      if (uri.queryParameters.containsKey('payment_intent_client_secret')) {
        _clientSecret.value = uri.queryParameters['payment_intent_client_secret']!;
      }
      _finalizeAndNavigate();
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
    setState(() => _errorMessage = msg);
  }

  // --- UI ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppHelper.translate("stripe_payment")), centerTitle: true),
      body: Obx(() {
        if (_clientSecret.value.isEmpty) {
          if (_errorMessage != null) {
            return Center(
              child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            );
          }
          return const Center(child: LoadingAnimationWidget());
        }

        final convertedAmt = _getAmountInUsd();
        final isConverting = widget.invoice.currency.toUpperCase() != 'USD';

        return ListView(
          padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: kSpacing),
          children: [
            CustomCardWidget(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppHelper.translate("payment_details"), style: Theme.of(context).textTheme.titleMedium),
                    Divider(height: 32, color: Theme.of(context).dividerColor),

                    _buildRow('Total', AppHelper.formatCurrency(widget.amount, widget.invoice.currency), isBold: true),

                    if (isConverting)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          "Converted to approx \$${convertedAmt.toStringAsFixed(2)} USD for processing",
                          style: const TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic),
                        ),
                      ),

                    const SizedBox(height: 8),
                    _buildRow('Description', widget.invoice.title),
                  ],
                ),
              ),
            ),
            const SizedBox(height: kSpacing),

            // if (kIsWeb)
            //   PaymentElement(
            //     autofocus: true,
            //     clientSecret: _clientSecret.value,
            //     onCardChanged: (details) {},
            //   ),
            if (!kIsWeb)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Icon(Icons.credit_card, size: 80, color: Colors.blueGrey),
              ),

            const SizedBox(height: kSpacing),

            Align(
              alignment: Alignment.centerRight,
              child: DynamicButton(
                onTap: _isProcessing ? null : (kIsWeb ? _payWeb : _payMobile),
                builder: (_) => Text(
                  _isProcessing ? 'Processing...' : 'Pay Now',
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
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
        ],
      ),
    );
  }
}
