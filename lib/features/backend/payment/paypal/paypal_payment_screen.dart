import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
import 'package:webview_flutter/webview_flutter.dart';

class PaypalPaymentScreen extends StatefulWidget {
  final InstitutionInvoiceModel invoice;
  final UserModel student;
  final double amount;
  final String transactionRef;
  final String invoicePaymentId;

  const PaypalPaymentScreen({
    super.key,
    required this.invoice,
    required this.student,
    required this.amount,
    required this.transactionRef,
    required this.invoicePaymentId,
  });

  @override
  State<PaypalPaymentScreen> createState() => _PaypalPaymentScreenState();
}

class _PaypalPaymentScreenState extends State<PaypalPaymentScreen> {
  final dbRefs = Get.find<FirestoreReferences>();

  final _approvalUrl = RxString('');
  final _paypalOrderId = RxString('');

  bool _isProcessing = false;
  String? _errorMessage;

  static const double _idrToUsdRate = 1 / 16250;

  @override
  void initState() {
    super.initState();
    _initPaypalSequence();

    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkForPaypalReturn();
      });
    }
  }

  // --- 1. SETUP & CURRENCY LOGIC ---

  double _getAmountInUsd() {
    if (widget.invoice.currency.toUpperCase() == 'IDR') {
      double converted = widget.amount * _idrToUsdRate;
      return converted < 1.00 ? 1.00 : converted;
    }
    return widget.amount;
  }

  Future<void> _initPaypalSequence() async {
    try {
      final doc = await dbRefs.settingRef.collection('settings').doc('payment_gateways').get();
      if (!doc.exists) throw "Payment settings not found";

      final gateway = PaymentGatewaySettingsModel.fromFirestore(doc);
      if (!gateway.paypalEnabled) throw "PayPal is currently disabled.";

      await _createPaypalOrder();
    } catch (e) {
      _showError(e.toString());
    }
  }

  Future<void> _createPaypalOrder() async {
    final finalAmount = _getAmountInUsd();

    // --- FIX: Add query parameters to the Return URL so the next screen has data ---
    final String basicReturnUrl = kIsWeb ? "${web.window.location.origin}/payment-status/paypal" : "https://skulhub.com/payment-status/paypal";

    // We attach schoolId and transactionRef so the status screen can verify the payment
    final String returnUrl = "$basicReturnUrl?schoolId=${widget.invoice.schoolId}&transactionRef=${widget.transactionRef}";

    final String cancelUrl = kIsWeb ? "${web.window.location.origin}/payment-cancel/paypal" : "https://skulhub.com/payment-cancel/paypal";
    // -----------------------------------------------------------------------------

    try {
      final result = await paypalCreateOrderRequest.call({
        'schoolId': widget.invoice.schoolId,
        'userId': widget.student.id,
        'email': widget.student.email ?? 'no-email@example.com',
        'order_id': widget.transactionRef,
        'invoicePaymentId': widget.invoicePaymentId,
        'invoiceId': widget.invoice.id,
        'amount': finalAmount,
        'original_amount': widget.amount,
        'original_currency': widget.invoice.currency,
        'return_url': returnUrl,
        'cancel_url': cancelUrl,
        'description': "Bill: ${widget.invoice.title}",
      });

      final data = result.data as Map<String, dynamic>;
      if (data['success'] != true) throw data['error'] ?? "Failed to init PayPal";

      _approvalUrl.value = data['approvalUrl'];
      _paypalOrderId.value = data['paypalOrderId'];
    } catch (e) {
      _showError(e.toString());
    }
  }

  // --- 2. PAYMENT ACTIONS ---

  Future<void> _payWeb() async {
    if (_approvalUrl.value.isEmpty) return;
    web.window.location.href = _approvalUrl.value;
  }

  Future<void> _payMobile() async {
    if (_isProcessing || _approvalUrl.value.isEmpty) return;

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PaypalWebView(
          approvalUrl: _approvalUrl.value,
          // UPDATED HOST MATCHERS
          successUrlHost: "payment-status/paypal",
          cancelUrlHost: "payment-cancel/paypal",
        ),
      ),
    );

    if (result == true) {
      setState(() => _isProcessing = true);
      await _finalizeAndNavigate();
    } else {
      _showError("Payment cancelled or interrupted.");
    }
  }

  // --- 3. FINALIZATION ---

  Future<void> _finalizeAndNavigate() async {
    try {
      final result = await verifyAndFinalizePaypalPayment.call({
        'paypalOrderId': _paypalOrderId.value,
        'schoolId': widget.invoice.schoolId,
        'order_id': widget.transactionRef,
      });

      final data = result.data as Map<String, dynamic>;

      if (data['success'] == true) {
        _goToSuccessScreen();
      } else {
        throw data['error'] ?? "Verification failed. Please check status.";
      }
    } catch (e) {
      _showError("Verification Error: $e");
      setState(() => _isProcessing = false);
    }
  }

  void _goToSuccessScreen() {
    final params = {
      'transactionId': _paypalOrderId.value,
      'amount': widget.amount.toString(),
      'currency': widget.invoice.currency,
      'description': widget.invoice.title,
    };
    final uri = Uri(path: '/payment-success/paypal', queryParameters: params);
    context.go(uri.toString());
  }

  void _checkForPaypalReturn() {
    if (!kIsWeb) return;
    final uri = Uri.parse(web.window.location.href);

    // Check if URL matches the specific PayPal return path
    // Note: Standard PayPal return params are token & PayerID
    if (uri.path.contains('/payment-status/paypal') && uri.queryParameters.containsKey('token')) {
      setState(() => _isProcessing = true);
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
    final isConverting = widget.invoice.currency.toUpperCase() != 'USD';

    return Scaffold(
      appBar: AppBar(title: const Text('PayPal Payment'), centerTitle: true),
      body: Obx(() {
        if (_approvalUrl.value.isEmpty && _errorMessage == null) {
          return const Center(child: LoadingAnimationWidget());
        }

        if (_errorMessage != null && _approvalUrl.value.isEmpty) {
          return Center(
            child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
          );
        }

        final usdAmount = _getAmountInUsd();

        return ListView(
          padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: kSpacing),
          children: [
            CustomCardWidget(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Payment Details', style: Theme.of(context).textTheme.titleMedium),
                    Divider(height: 32, color: Theme.of(context).dividerColor),

                    _buildRow('Amount Due', AppHelper.formatCurrency(widget.amount, widget.invoice.currency), isBold: true),

                    if (isConverting)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.orange.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline, size: 16, color: Colors.orange),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                "Payment will be processed as ~\$${usdAmount.toStringAsFixed(2)} USD.",
                                style: const TextStyle(fontSize: 12, color: Colors.black87),
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 12),
                    _buildRow('Description', widget.invoice.title),
                  ],
                ),
              ),
            ),
            const SizedBox(height: kSpacing * 2),

            Center(
              child: Image.network(
                "https://upload.wikimedia.org/wikipedia/commons/b/b5/PayPal.svg",
                height: 35,
                errorBuilder: (_, __, ___) => const Icon(Icons.payment, size: 50, color: Colors.blue),
              ),
            ),

            const SizedBox(height: kSpacing * 2),

            Align(
              alignment: Alignment.center,
              child: SizedBox(
                width: double.infinity,
                child: DynamicButton(
                  onTap: _isProcessing ? null : (kIsWeb ? _payWeb : _payMobile),
                  backgroundColor: const Color(0xFF0070BA),
                  builder: (_) => Text(
                    _isProcessing ? 'Processing...' : 'Pay with PayPal',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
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

// --- HELPER: Mobile WebView Widget ---
class PaypalWebView extends StatefulWidget {
  final String approvalUrl;
  final String successUrlHost;
  final String cancelUrlHost;

  const PaypalWebView({
    super.key,
    required this.approvalUrl,
    required this.successUrlHost,
    required this.cancelUrlHost,
  });

  @override
  State<PaypalWebView> createState() => _PaypalWebViewState();
}

class _PaypalWebViewState extends State<PaypalWebView> {
  late final WebViewController _controller;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) => setState(() => isLoading = true),
          onPageFinished: (url) => setState(() => isLoading = false),
          onNavigationRequest: (NavigationRequest request) {
            // Detect Success or Cancel
            if (request.url.contains(widget.successUrlHost)) {
              Navigator.pop(context, true); // Return success
              return NavigationDecision.prevent;
            }
            if (request.url.contains(widget.cancelUrlHost)) {
              Navigator.pop(context, false); // Return fail
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.approvalUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("PayPal Checkout"),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (isLoading) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
