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

class XenditPaymentScreen extends StatefulWidget {
  final InstitutionInvoiceModel invoice;
  final UserModel student;
  final double amount;
  final String transactionRef;
  final String invoicePaymentId;

  const XenditPaymentScreen({
    super.key,
    required this.invoice,
    required this.student,
    required this.amount,
    required this.transactionRef,
    required this.invoicePaymentId,
  });

  @override
  State<XenditPaymentScreen> createState() => _XenditPaymentScreenState();
}

class _XenditPaymentScreenState extends State<XenditPaymentScreen> {
  WebViewController? _webViewController;
  bool _isLoading = true;
  String? _errorMessage;

  // Base path for the return URL
  final String _returnPath = '/payment-status/xendit';

  @override
  void initState() {
    super.initState();
    _initiateXenditTransaction();
  }

  Future<void> _initiateXenditTransaction() async {
    try {
      // 1. Construct Return URL
      // Determine origin (domain)
      String origin;
      if (kIsWeb) {
        origin = web.window.location.origin;
      } else {
        // Replace with your actual domain for mobile deep linking or fallback
        origin = "https://your-app-domain.com";
      }

      // CRITICAL: We manually append the order_id query parameter here.
      // Xendit will redirect to this exact URL, preserving our query param.
      final String returnUrl = "$origin$_returnPath?order_id=${widget.transactionRef}";

      // 2. Call Cloud Function
      final result = await createXenditInvoice.call({
        'schoolId': widget.invoice.schoolId,
        'userId': widget.student.id,
        'email': widget.student.email ?? 'no-email@example.com',
        'order_id': widget.transactionRef,
        'invoicePaymentId': widget.invoicePaymentId,
        'invoiceId': widget.invoice.id,
        'amount': widget.amount,
        'description': "Bill: ${widget.invoice.title}",
        'return_url': returnUrl, // Pass the constructed URL
      });

      final data = result.data as Map<String, dynamic>;
      if (data['success'] != true) throw data['error'] ?? "Failed to init Xendit";

      final String invoiceUrl = data['invoiceUrl'];
      if (kIsWeb) {
        // WEB: Full page redirect
        web.window.location.href = invoiceUrl;
      } else {
        // MOBILE: Open WebView
        _loadWebView(invoiceUrl);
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
            // Check if we are being redirected to our return path
            // We only check the path part, ignoring query params for the match
            if (request.url.contains(_returnPath)) {
              context.go(
                Uri(path: '/payment-status/xendit', queryParameters: {'order_id': widget.transactionRef}).toString(),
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
    // On Web, we just show a loader while redirecting
    if (kIsWeb) {
      return const Scaffold(
        body: Center(child: LoadingAnimationWidget()),
      );
    }

    // On Mobile, we show the WebView
    return Scaffold(
      appBar: AppBar(
        title: Text(AppHelper.translate("xendit_payment")),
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
                padding: const EdgeInsets.all(kSpacing),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 48),
                    const SizedBox(height: 16),
                    Text(AppHelper.translate("error_label"), style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(_errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    DynamicButton(
                      onTap: () => Navigator.pop(context, false),
                      builder: (_) => Text(AppHelper.translate("close_en"), style: TextStyle(color: Colors.white)),
                    ),
                  ],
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
