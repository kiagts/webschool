import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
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
  // Using static rates as placeholders. Ideally, fetch these from your backend settings.
  static const double _idrToNgnRate = 0.10; // 1 IDR ~ 0.10 NGN
  static const double _idrToGhsRate = 0.0008; // 1 IDR ~ 0.0008 GHS
  static const double _usdToNgnRate = 1600.0; // 1 USD ~ 1600 NGN
  static const double _usdToGhsRate = 12.0; // 1 USD ~ 12 GHS

  @override
  void initState() {
    super.initState();
    _initiatePaystackTransaction();
  }

  Future<void> _initiatePaystackTransaction() async {
    try {
      String currencyToSend = widget.invoice.currency.toUpperCase();
      double finalAmount = widget.amount;

      if (currencyToSend == 'IDR') {
        // Default to NGN (Nigeria) if source is IDR, or choose based on preference
        // Here we convert to NGN
        currencyToSend = 'NGN';
        finalAmount = widget.amount * _idrToNgnRate;
      } else if (currencyToSend == 'USD') {
        currencyToSend = 'NGN';
        finalAmount = widget.amount * _usdToNgnRate;
      }
      // If it's already USD, NGN, or GHS, we leave it (or apply specific USD->NGN logic if your Paystack account is NGN-only)

      // 2. Construct the Return URL
      String origin;
      if (kIsWeb) {
        origin = web.window.location.origin;
      } else {
        // Hardcoded origin for mobile deep linking interception
        origin = domainSchemaUrl;
      }

      // Explicitly append ONLY order_id
      final String returnUrl = "$origin$_successPath?order_id=${widget.transactionRef}";

      // 3. Call Cloud Function
      // Using the specific function name and parameters you require
      final result = await paystackCreateTransactionRequest.call({
        'schoolId': widget.invoice.schoolId,
        'userId': widget.student.id,
        'email': widget.student.email ?? 'no-email@example.com',
        'order_id': widget.transactionRef,
        'invoicePaymentId': widget.invoicePaymentId,
        'invoiceId': widget.invoice.id,

        'amount': finalAmount,
        'currency': currencyToSend,

        // Pass original details for Ledger/Reference
        'original_amount': widget.amount,
        'original_currency': widget.invoice.currency,

        'description': "Bill: ${widget.invoice.title}",
        'return_url': returnUrl,
      });

      final data = result.data as Map<String, dynamic>;

      if (data['success'] != true) {
        throw data['error'] ?? "Failed to initialize Paystack transaction.";
      }

      final String authorizationUrl = data['authorization_url'];

      // 4. Handle Navigation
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
            // 1. Detect Success Redirect
            if (request.url.contains(_successPath)) {
              // Construct the path internally for GoRouter
              // This bypasses the need for the mobile browser to handle the custom scheme/domain
              context.go(
                Uri(path: '/payment-status/paystack', queryParameters: {'order_id': widget.transactionRef}).toString(),
              );
              return NavigationDecision.prevent;
            }

            // 2. Detect Cancel Redirect
            if (request.url.contains(_cancelPath) || request.url.contains('close')) {
              context.go(
                Uri(path: '/payment-status/paystack', queryParameters: {'order_id': widget.transactionRef}).toString(),
              );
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
    if (kIsWeb) {
      return const Scaffold(
        body: Center(child: LoadingAnimationWidget()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(AppHelper.translate("paystack_checkout")),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
      body: Stack(
        children: [
          if (_errorMessage != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              ),
            ),

          if (_errorMessage == null && _webViewController != null) WebViewWidget(controller: _webViewController!),

          if (_isLoading && _errorMessage == null) const Center(child: LoadingAnimationWidget()),
        ],
      ),
    );
  }
}
