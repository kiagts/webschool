import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/global_checkout_payload.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:universal_web/web.dart' as web;
import 'package:webview_flutter/webview_flutter.dart';

import 'global_midtrans_cancel_screen.dart';
import 'global_midtrans_payment_status_screen.dart';

class GlobalMidtransPaymentScreen extends StatefulWidget {
  final GlobalCheckoutPayload? payload;
  final String orderId;
  final String? existingRedirectUrl; // 🔹 Parameter pendukung Resume Payment

  const GlobalMidtransPaymentScreen({
    super.key,
    this.payload,
    required this.orderId,
    this.existingRedirectUrl,
  });

  @override
  State<GlobalMidtransPaymentScreen> createState() => _GlobalMidtransPaymentScreenState();
}

class _GlobalMidtransPaymentScreenState extends State<GlobalMidtransPaymentScreen> {
  WebViewController? _webViewController;
  bool _isLoading = true;
  String? _errorMessage;

  // Endpoint path return URL untuk callback Midtrans
  final String _statusCallbackPath = '/payment-status/global-midtrans';
  final String _cancelCallbackPath = '/payment-cancel/global-midtrans';

  @override
  void initState() {
    super.initState();
    _initiateGlobalMidtransTransaction();
  }

  Future<void> _initiateGlobalMidtransTransaction() async {
    try {
      // 🔹 1. JIKA RESUME PAYMENT: Langsung muat redirectUrl lama
      if (widget.existingRedirectUrl != null && widget.existingRedirectUrl!.isNotEmpty) {
        if (kIsWeb) {
          web.window.location.href = widget.existingRedirectUrl!;
        } else {
          _loadWebView(widget.existingRedirectUrl!);
        }
        return;
      }

      // 🔹 2. JIKA PEMBUATAN TRANSAKSI BARU
      final userController = Get.find<UserController>();
      final user = userController.userData.value;

      String origin;
      if (kIsWeb) {
        origin = web.window.location.origin;
      } else {
        origin = domainSchemaUrl;
      }
      final String returnUrl = "$origin$_statusCallbackPath?order_id=${widget.orderId}";

      final result = await globalMidtransCreateTransactionRequest.call({
        'amount': widget.payload?.totalAmount ?? 0,
        'userId': user?.id ?? '',
        'email': user?.email ?? 'no-email@example.com',
        'name': user?.name ?? 'User',
        'phone': user?.phone ?? '',
        'order_id': widget.orderId,
        'category': widget.payload?.category.name ?? 'other',
        'itemId': widget.payload?.itemId,
        'itemName': widget.payload?.itemName ?? "Pembayaran Online",
        'return_url': returnUrl,
        'metadata': {
          if (widget.payload != null) ...widget.payload!.metadata,
          'item_name': widget.payload?.itemName,
          'origin': origin,
          'description': widget.payload?.description,
          'price': widget.payload?.price,
          'discount_price': widget.payload?.discountPrice,
          'quantity': widget.payload?.quantity,
        },
      });

      final data = result.data as Map<String, dynamic>;
      if (data['success'] != true) {
        throw data['error'] ?? "Gagal menginisialisasi pembayaran Midtrans.";
      }

      final String redirectUrl = data['redirectUrl'];

      // Tangani Navigasi Web vs Mobile/Desktop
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
          onPageStarted: (_) => setState(() => _isLoading = true),
          onPageFinished: (_) => setState(() => _isLoading = false),
          onNavigationRequest: (NavigationRequest request) {
            // A. Deteksi Transaksi Selesai (Success / Pending settlement)
            if (request.url.contains(_statusCallbackPath) || request.url.contains('status_code=200') || request.url.contains('status_code=201')) {
              _navigateToStatusScreen();
              return NavigationDecision.prevent;
            }

            // B. Deteksi Pembatalan
            if (request.url.contains(_cancelCallbackPath) || request.url.contains('cancel') || request.url.contains('status_code=202')) {
              _navigateToCancelScreen();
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

  void _navigateToStatusScreen() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => GlobalMidtransPaymentStatusScreen(orderId: widget.orderId),
      ),
    );
  }

  void _navigateToCancelScreen() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => GlobalMidtransCancelScreen(orderId: widget.orderId),
      ),
    );
  }

  /// Dialog konfirmasi jika pengguna menutup pembayaran secara manual
  Future<void> _handleManualClose() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(AppHelper.translate("cancel_transaction")),
        content: Text(AppHelper.translate("cancel_transaction_ask")),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppHelper.translate("no_keep_it")),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              "Ya, Batalkan",
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      _navigateToCancelScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (kIsWeb) {
      return const Scaffold(
        body: Center(child: LoadingAnimationWidget()),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleManualClose();
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(
            "Pembayaran Online",
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          leading: IconButton(
            icon: const Icon(Remix.close_line, size: 22),
            onPressed: _handleManualClose,
          ),
        ),
        body: Stack(
          children: [
            // Error State
            if (_errorMessage != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Remix.error_warning_line, color: Colors.red, size: 40),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppHelper.translate("payment_initialization_failed"),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _errorMessage!,
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        ),
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(
                          AppHelper.translate("go_back"),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // WebView
            if (_errorMessage == null && _webViewController != null) WebViewWidget(controller: _webViewController!),

            // Loading Overlay
            if (_isLoading && _errorMessage == null) const Center(child: LoadingAnimationWidget()),
          ],
        ),
      ),
    );
  }
}
