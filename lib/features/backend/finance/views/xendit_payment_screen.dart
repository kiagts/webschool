// screens/xendit_payment_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/custom_card_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../controllers/payment_controller.dart';
import 'package:skulhub/config/routes/app_url.dart';

class XenditPaymentScreen extends StatefulWidget {
  final PaymentController paymentCtrl;
  const XenditPaymentScreen({super.key, required this.paymentCtrl});

  @override
  State<XenditPaymentScreen> createState() => _XenditPaymentScreenState();
}

class _XenditPaymentScreenState extends State<XenditPaymentScreen> {
  late final PaymentController controller;
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  late final WebViewController _webViewController;

  bool _isProcessing = false;
  String? _orderId;
  String? _invoiceUrl;
  String _paymentStatus = 'pending'; // pending, paid, expired, failed

  @override
  void initState() {
    super.initState();
    controller = widget.paymentCtrl;

    _webViewController = WebViewController()..setJavaScriptMode(JavaScriptMode.unrestricted);
    // ..setNavigationDelegate(
    //   NavigationDelegate(
    //     onPageStarted: (url) => debugPrint('Loading: $url'),
    //     onWebResourceError: (error) => _showError('Gagal memuat halaman'),
    //   ),
    // );
  }

  Stream<DocumentSnapshot>? _transactionStream() {
    if (_orderId == null) return null;
    return dbRefs.transactionsRef.doc(_orderId).snapshots();
  }

  Future<void> _createInvoiceAndPay() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      final orderId = controller.invoiceId.value ?? "ORD-${DateTime.now().millisecondsSinceEpoch}";

      final result = await createXenditInvoice.call({
        'schoolId': dbRefs.schoolId.value,
        'userId': userController.userData.value?.id ?? 'guest',
        'amount': controller.amount.value * 15000,
        'email': userController.userData.value?.email ?? 'parent@example.com',
        'description': controller.description.value,
        'order_id': orderId,
      });

      if (!(result.data['success'] ?? false)) {
        throw Exception(result.data['error'] ?? 'Gagal membuat invoice');
      }

      final invoiceUrl = result.data['invoiceUrl'] as String?;
      if (invoiceUrl == null) throw Exception("Invoice URL tidak ditemukan");

      setState(() {
        _orderId = orderId;
        _invoiceUrl = invoiceUrl;
        _paymentStatus = 'pending';
      });

      await _webViewController.loadRequest(Uri.parse(invoiceUrl));
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isProcessing = false);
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
    return PopScope(
      canPop: _invoiceUrl == null,
      child: Scaffold(
        backgroundColor: Theme.of(context).cardColor,
        appBar: AppBar(
          title: Text(
            'Pembayaran Xendit',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
        ),
        body: _invoiceUrl == null ? _buildPaymentForm() : _buildWebViewWithStatus(), // ← This is the magic
      ),
    );
  }

  // Page 1: Payment Details
  Widget _buildPaymentForm() {
    return ListView(
      padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
      children: [
        CustomCardWidget(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Detail Pembayaran (IDR)', style: Theme.of(context).textTheme.titleMedium),
              const Divider(height: 32),
              _buildRow('Total', AppHelper.formatCurrency(controller.amount * 15000, 'IDR'), isBold: true),
              const SizedBox(height: 8),
              _buildRow('Deskripsi', controller.description.value),
              if (controller.invoiceId.value != null) _buildRow('Order Ref', controller.invoiceId.value!),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          "Pembayaran aman melalui Xendit (VA, E-Wallet, QRIS, Kartu Kredit, dll)",
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 32),
        Align(
          alignment: Alignment.topRight,
          child: DynamicButton(
            onTap: _isProcessing ? null : _createInvoiceAndPay,
            builder: (_) => Text(
              _isProcessing ? 'Memproses...' : 'Bayar Sekarang',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
            ),
          ),
        ),
      ],
    );
  }

  Widget xenditWebView() => Padding(
    padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
    child: Column(
      children: [
        Expanded(
          child: WebViewWidget(controller: _webViewController),
        ),
        Container(
          width: double.infinity,
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: const Text(
            "Jangan tutup halaman ini sampai pembayaran selesai.",
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w500),
          ),
        ),
      ],
    ),
  );

  // THE WINNING SOLUTION: WebView + Overlay with IgnorePointer
  Widget _buildWebViewWithStatus() {
    return StreamBuilder<DocumentSnapshot>(
      stream: _transactionStream(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox();
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;
        final status = (data['status'] as String?)?.toLowerCase() ?? 'pending';

        // // Update local state
        if (status != _paymentStatus) {
          _paymentStatus = status;
        }

        // Show overlay only when final status
        if (status == 'paid' || status == 'completed' || status == 'succeeded') {
          return _buildSuccessWidget();
        } else if (status == 'expired' || status == 'failed') {
          return _buildFailedWidget(status == 'expired' ? "Waktu pembayaran telah habis." : "Pembayaran gagal.");
        }

        return xenditWebView();
      },
    );
  }

  // SUCCESS OVERLAY – Buttons work 100%
  Widget _buildSuccessWidget() {
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: kSpacing * 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 100),
            const SizedBox(height: 24),
            const Text('Pembayaran Berhasil!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Text(
              AppHelper.formatCurrency(controller.amount.value * 15000, 'IDR'),
              style: const TextStyle(fontSize: 36, color: Colors.green),
            ),
            const SizedBox(height: 12),
            Text(controller.description.value, textAlign: TextAlign.center),
            const SizedBox(height: 40),
            ElevatedButton(
              onPressed: () => context.go(AppUrl.dashboard),
              child: const Text('Kembali ke Beranda'),
            ),
          ],
        ),
      ),
    );
  }

  // FAILED / EXPIRED OVERLAY
  Widget _buildFailedWidget(String message) {
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing, vertical: kSpacing * 2),

        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 80),
            const SizedBox(height: 16),
            Text(message, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: () {
                    setState(() {
                      _orderId = null;
                      _invoiceUrl = null;
                      _paymentStatus = 'pending';
                    });
                  },
                  child: const Text('Coba Lagi'),
                ),
                const SizedBox(width: 16),
                ElevatedButton(
                  onPressed: () => context.go('/'),
                  child: const Text('Kembali'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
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
