import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:universal_web/web.dart' as web;
import 'package:webview_flutter/webview_flutter.dart';

class PaystackPaymentScreen extends StatefulWidget {
  final InstitutionInvoiceModel invoice;
  final UserModel student;
  final double amount;
  final String transactionRef;
  final String invoicePaymentId;

  const PaystackPaymentScreen({
    super.key,
    required this.invoice,
    required this.student,
    required this.amount,
    required this.transactionRef,
    required this.invoicePaymentId,
  });

  @override
  State<PaystackPaymentScreen> createState() => _PaystackPaymentScreenState();
}

class _PaystackPaymentScreenState extends State<PaystackPaymentScreen> {
  WebViewController? _webViewController;
  bool _isLoading = true;
  String? _errorMessage;

  final String _successPath = '/payment-status/paystack';
  final String _cancelPath = '/payment-cancel/paystack';

  // --- CURRENCY CONVERSION ---
  // NOTE: These rates are static examples. For production, fetch live rates
  // or store them in your database settings to update them dynamically.

  // 1 NGN is approx 11.5 IDR (Rate: ~0.087)
  static const double _idrToNgnRate = 1 / 11.5;

  // 1 USD is approx 1450 NGN
  static const double _usdToNgnRate = 1450.0;

  double _getAmountInNgn() {
    final currency = widget.invoice.currency.toUpperCase();
    double converted = widget.amount;

    if (currency == 'IDR') {
      converted = widget.amount * _idrToNgnRate;
    } else if (currency == 'USD') {
      converted = widget.amount * _usdToNgnRate;
    }

    // If it's already NGN, we use the amount as is.
    // If it's another currency not handled, it defaults to 1:1 (or you can throw an error)

    // Paystack minimum is usually around 100 NGN.
    return converted < 100.0 ? 100.0 : converted;
  }
  // ---------------------------

  @override
  void initState() {
    super.initState();
    _initiatePaystackTransaction();
  }

  Future<void> _initiatePaystackTransaction() async {
    try {
      // Calculate NGN Amount
      final double finalAmount = _getAmountInNgn();

      // We always send 'NGN' to the backend because we performed the conversion here
      // and the backend is configured to process NGN.
      const String currencyToSend = 'NGN';

      final String returnUrl = kIsWeb ? "${web.window.location.origin}$_successPath" : "https://skulhub.com$_successPath";

      // Call Cloud Function
      final result = await paystackCreateTransactionRequest.call({
        'schoolId': widget.invoice.schoolId,
        'userId': widget.student.id,
        'email': widget.student.email ?? 'no-email@example.com',
        'order_id': widget.transactionRef,
        'invoicePaymentId': widget.invoicePaymentId,
        'invoiceId': widget.invoice.id,

        'amount': finalAmount, // Converted Amount in NGN
        'currency': currencyToSend, // Always 'NGN'
        // Pass original details for Ledger/Reference
        'original_amount': widget.amount,
        'original_currency': widget.invoice.currency,

        'description': "Bill: ${widget.invoice.title}",
        'return_url': returnUrl,
      });

      final data = result.data as Map<String, dynamic>;
      if (data['success'] != true) throw data['error'] ?? "Failed to init Paystack";

      final String authorizationUrl = data['authorizationUrl'];

      if (kIsWeb) {
        web.window.location.href = authorizationUrl;
      } else {
        _loadWebView(authorizationUrl);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  void _loadWebView(String url) {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) => setState(() => _isLoading = true),
          onPageFinished: (url) => setState(() => _isLoading = false),
          onNavigationRequest: (NavigationRequest request) {
            if (request.url.contains(_successPath)) {
              Navigator.pop(context, true);
              return NavigationDecision.prevent;
            }
            if (request.url.contains(_cancelPath) || request.url.contains('close')) {
              Navigator.pop(context, false);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(url));

    if (mounted) {
      setState(() {
        _webViewController = controller;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return const Scaffold(body: Center(child: LoadingAnimationWidget()));

    return Scaffold(
      appBar: AppBar(
        title: const Text("Paystack Checkout"),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
      body: Stack(
        children: [
          if (_errorMessage != null)
            Center(
              child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            ),
          if (_errorMessage == null && _webViewController != null) WebViewWidget(controller: _webViewController!),
          if (_isLoading && _errorMessage == null) const Center(child: LoadingAnimationWidget()),
        ],
      ),
    );
  }
}
