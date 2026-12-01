import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:universal_web/web.dart' as web;
import 'package:webview_flutter/webview_flutter.dart';

class MidtransPaymentScreen extends StatefulWidget {
  final InstitutionInvoiceModel invoice;
  final UserModel student;
  final double amount;
  final String transactionRef;
  final String invoicePaymentId;

  const MidtransPaymentScreen({
    super.key,
    required this.invoice,
    required this.student,
    required this.amount,
    required this.transactionRef,
    required this.invoicePaymentId,
  });

  @override
  State<MidtransPaymentScreen> createState() => _MidtransPaymentScreenState();
}

class _MidtransPaymentScreenState extends State<MidtransPaymentScreen> {
  WebViewController? _webViewController;
  bool _isLoading = true;
  String? _errorMessage;

  // These paths match your router setup
  final String _successPath = '/payment-status/midtrans';
  final String _cancelPath = '/payment-cancel/midtrans';

  @override
  void initState() {
    super.initState();
    _initiateMidtransTransaction();
  }

  Future<void> _initiateMidtransTransaction() async {
    try {
      // 1. Construct the Return URL
      String origin;

      if (kIsWeb) {
        // Dynamic origin for Web
        origin = web.window.location.origin;
      } else {
        origin = domainSchemaUrl;
      }

      final String returnUrl = "$origin$_successPath?order_id=${widget.transactionRef}";

      // 2. Call Cloud Function
      final result = await midtransCreateTransactionRequest.call({
        'schoolId': widget.invoice.schoolId,
        'userId': widget.student.id,
        'email': widget.student.email ?? 'no-email@example.com',
        'name': widget.student.name,
        'phone': widget.student.phone,
        'order_id': widget.transactionRef,
        'invoicePaymentId': widget.invoicePaymentId,
        'invoiceId': widget.invoice.id,
        'amount': widget.amount,
        'description': "Bill: ${widget.invoice.title}",
        'return_url': returnUrl,
      });

      final data = result.data as Map<String, dynamic>;
      if (data['success'] != true) throw data['error'] ?? "Failed to init Midtrans";

      final String redirectUrl = data['redirectUrl'];

      // 3. Handle Navigation
      if (kIsWeb) {
        web.window.location.href = redirectUrl;
      } else {
        _loadWebView(redirectUrl);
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
            // DETECT REDIRECTS based on the path
            // The domain doesn't strictly matter for interception here as long
            // as the path matches what we sent in 'returnUrl'.
            if (request.url.contains(_successPath)) {
              context.go('/payment-status/midtrans?order_id=${widget.transactionRef}');
              //Navigator.pop(context, true); // Return TRUE to trigger verification on previous screen
              return NavigationDecision.prevent;
            }
            if (request.url.contains(_cancelPath) || request.url.contains('cancel')) {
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
    if (kIsWeb) {
      return const Scaffold(
        body: Center(child: LoadingAnimationWidget()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(AppHelper.translate("midtrans_checkout")),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
      body: Stack(
        children: [
          // Error State
          if (_errorMessage != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(kSpacing),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 48),
                    const SizedBox(height: 16),
                    Text(
                      AppHelper.translate("payment_initialization_failed"),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(_errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    DynamicButton(
                      onTap: () => Navigator.pop(context, false),
                      builder: (_) => Text(AppHelper.translate("go_back"), style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              ),
            ),

          // WebView
          if (_errorMessage == null && _webViewController != null) WebViewWidget(controller: _webViewController!),

          // Loader
          if (_isLoading && _errorMessage == null) const Center(child: LoadingAnimationWidget()),
        ],
      ),
    );
  }
}
